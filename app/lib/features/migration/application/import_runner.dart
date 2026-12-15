import 'dart:async';

import 'package:path/path.dart' as p;

import '../../../core/migration/file_kind.dart';
import '../../../core/migration/natural_sort.dart';
import '../data/migration_store.dart';

/// Writes imported files into the library. The app implementation lives in
/// `library_import_sink.dart`; tests use a fake.
abstract class ImportSink {
  /// Imports one PDF unchanged (annotations, signatures and watermarks stay
  /// inside the kept file). Throws [PdfPasswordRequired] for locked PDFs.
  Future<String> importPdf(MigrationItem item, {required String title, String? folderId});

  /// Imports images as pages of one document, in the given order.
  Future<String> importImages(List<MigrationItem> items, {required String title, String? folderId});

  /// Re-hashes the copies kept by the library and compares them with the
  /// source hashes. False means the copy is not byte-identical.
  Future<bool> verify(String documentId, List<MigrationItem> items);
}

class PdfPasswordRequired implements Exception {
  const PdfPasswordRequired();
}

class LowStorage implements Exception {
  const LowStorage(this.neededBytes, this.freeBytes);
  final int neededBytes;
  final int freeBytes;
}

class ImportProgress {
  const ImportProgress({
    required this.job,
    required this.groupsDone,
    required this.groupsTotal,
    this.current,
    this.lowStorage,
  });

  final MigrationJob job;
  final int groupsDone;
  final int groupsTotal;
  final String? current;
  final LowStorage? lowStorage;

  double get fraction => groupsTotal == 0 ? 1 : groupsDone / groupsTotal;
}

/// Executes a persisted migration job group by group. Pause and cancel take
/// effect between documents, so nothing is ever half-written; every result
/// is committed to SQLite before the next file starts.
class ImportRunner {
  ImportRunner(
    this._store,
    this._sink, {
    this.sourceApp = 'other',
    this.freeBytes,
    this.maxAttempts = 3,
    this.backoff = const Duration(milliseconds: 400),
  });

  final MigrationStore _store;
  final ImportSink _sink;
  final String sourceApp;
  final Future<int?> Function()? freeBytes;
  final int maxAttempts;
  final Duration backoff;

  bool _pause = false;
  bool _cancel = false;

  void pause() => _pause = true;
  void cancel() => _cancel = true;

  static const _safetyMargin = 50 * 1024 * 1024;

  Stream<ImportProgress> run(String jobId) async* {
    _pause = false;
    _cancel = false;
    var job = _store.job(jobId)!;
    final opts = job.options;
    _store.setStatus(jobId, JobStatus.running);

    final groups = <String, List<MigrationItem>>{};
    for (final it in _store.items(jobId)) {
      if (it.status == ItemStatus.skipped && it.path.isEmpty) continue; // planner skips
      groups.putIfAbsent(it.groupKey, () => []).add(it);
    }
    final keys = groups.keys.toList();
    var done = keys.where((k) => groups[k]!.every((i) => i.status != ItemStatus.pending)).length;
    yield ImportProgress(job: _store.job(jobId)!, groupsDone: done, groupsTotal: keys.length);

    for (final key in keys) {
      final pending = groups[key]!.where((i) => i.status == ItemStatus.pending).toList();
      if (pending.isEmpty) continue;
      if (_cancel) {
        _store.setStatus(jobId, JobStatus.cancelled);
        yield ImportProgress(job: _store.job(jobId)!, groupsDone: done, groupsTotal: keys.length);
        return;
      }
      if (_pause) {
        _store.setStatus(jobId, JobStatus.paused);
        yield ImportProgress(job: _store.job(jobId)!, groupsDone: done, groupsTotal: keys.length);
        return;
      }

      // Low-storage guard: copies + rendered pages need roughly 2x the source.
      final need = pending.fold<int>(0, (a, i) => a + i.size) * 2 + _safetyMargin;
      final free = await freeBytes?.call();
      if (free != null && free < need) {
        _store.setStatus(jobId, JobStatus.paused);
        yield ImportProgress(
            job: _store.job(jobId)!, groupsDone: done, groupsTotal: keys.length, lowStorage: LowStorage(need, free));
        return;
      }

      yield ImportProgress(
          job: _store.job(jobId)!, groupsDone: done, groupsTotal: keys.length, current: pending.first.relPath);

      // Duplicates the user chose to skip.
      final toImport = <MigrationItem>[];
      for (final it in pending) {
        if (it.decision == 'skip') {
          _store.setItem(it.id, ItemStatus.duplicate);
        } else {
          toImport.add(it);
        }
      }
      if (toImport.isNotEmpty) await _importGroup(toImport, opts);
      _store.refreshCounters(jobId);
      done++;
      job = _store.job(jobId)!;
      yield ImportProgress(job: job, groupsDone: done, groupsTotal: keys.length);
    }

    _store.setStatus(jobId, JobStatus.completed);
    yield ImportProgress(job: _store.job(jobId)!, groupsDone: done, groupsTotal: keys.length);
  }

  Future<void> _importGroup(List<MigrationItem> items, MigrationOptions opts) async {
    items.sort((a, b) => naturalCompare(a.relPath, b.relPath));
    final first = items.first;
    final relFolder = p.dirname(first.relPath) == '.' ? '' : p.dirname(first.relPath);
    final isFolderGroup = first.groupKey.startsWith('folder:');
    // A folder of page images becomes one document named after the folder,
    // placed in that folder's parent.
    final parentOfGroup = p.dirname(relFolder) == '.' ? '' : p.dirname(relFolder);
    final targetFolder = !opts.preserveHierarchy ? '' : (isFolderGroup ? parentOfGroup : relFolder);
    final folderId = _store.ensureFolderPath(opts.destinationFolderId, targetFolder);
    final title = isFolderGroup && relFolder.isNotEmpty
        ? p.basename(relFolder)
        : p.basenameWithoutExtension(first.relPath);

    Object? lastError;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final docId = first.kind == FileKind.pdf
            ? await _sink.importPdf(first, title: title, folderId: folderId)
            : await _sink.importImages(items, title: title, folderId: folderId);
        if (!await _sink.verify(docId, items)) {
          throw StateError('integrity check failed');
        }
        for (final it in items) {
          if (it.sha256 != null) _store.recordHash(it.sha256!, docId);
          _store.setItem(it.id, ItemStatus.imported, documentId: docId, countAttempt: true);
        }
        _store.recordProvenance(docId,
            sourceApp: sourceApp, sourceName: first.relPath, modified: first.modifiedAt, created: first.modifiedAt);
        return;
      } on PdfPasswordRequired {
        for (final it in items) {
          _store.setItem(it.id, ItemStatus.failed, error: 'password_required', countAttempt: true);
        }
        return;
      } catch (e) {
        lastError = e;
        if (attempt < maxAttempts) await Future<void>.delayed(backoff * attempt);
      }
    }
    for (final it in items) {
      _store.setItem(it.id, ItemStatus.failed, error: '$lastError', countAttempt: true);
    }
  }
}
