import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'file_kind.dart';
import 'hashing.dart';
import 'natural_sort.dart';

/// Something the user picked: a file or a folder already copied (or
/// readable) on local disk. [relPath] keeps the original hierarchy, e.g.
/// `CamScanner/Invoices/March.pdf`.
class ImportSourceEntry {
  const ImportSourceEntry({required this.path, required this.relPath, this.modified, this.created});
  final String path;
  final String relPath;
  final DateTime? modified;
  final DateTime? created;
}

/// Result of probing a PDF without importing it.
class PdfProbe {
  const PdfProbe({required this.pages, this.encrypted = false, this.corrupt = false});
  final int pages;
  final bool encrypted;
  final bool corrupt;
}

enum DuplicateKind { none, inLibrary, inBatch }

class ImportCandidate {
  ImportCandidate({
    required this.path,
    required this.relPath,
    required this.kind,
    required this.size,
    required this.sha256,
    required this.pages,
    required this.groupKey,
    this.modified,
    this.created,
    this.encrypted = false,
    this.duplicate = DuplicateKind.none,
    this.duplicateOfDocument,
  });

  final String path;
  final String relPath;
  final FileKind kind;
  final int size;
  final String sha256;
  final int pages;

  /// Candidates sharing a key become one document (page order = natural
  /// sort of their names). Defaults to the file's own relPath.
  final String groupKey;
  final DateTime? modified;
  final DateTime? created;
  final bool encrypted;
  DuplicateKind duplicate;
  final String? duplicateOfDocument;

  String get name => p.basename(relPath);
  String get folder => p.dirname(relPath) == '.' ? '' : p.dirname(relPath);
}

class SkippedEntry {
  const SkippedEntry(this.relPath, this.reason);
  final String relPath;
  final SkipReason reason;
}

enum SkipReason { unsupportedType, corrupt, backupArchive, unsafeArchivePath, unreadable }

class ImportPlan {
  ImportPlan(this.items, this.skipped);
  final List<ImportCandidate> items;
  final List<SkippedEntry> skipped;

  int get documentCount => items.map((c) => c.groupKey).toSet().length;
  int get pageCount => items.fold(0, (a, c) => a + c.pages);
  int get totalBytes => items.fold(0, (a, c) => a + c.size);
  int get duplicateCount => items.where((c) => c.duplicate != DuplicateKind.none).length;
  int get encryptedCount => items.where((c) => c.encrypted).length;

  /// Distinct folder paths, for "preserve folder hierarchy".
  Set<String> get folders => items.map((c) => c.folder).where((f) => f.isNotEmpty).toSet();
}

class PlanProgress {
  const PlanProgress(this.done, this.total, this.current);
  final int done;
  final int total;
  final String current;
}

/// Expands folders and ZIP archives, identifies file types by content,
/// hashes every file with SHA-256 and flags duplicates — before anything is
/// written to the library. Pure Dart so it runs in tests and isolates.
class ImportPlanner {
  ImportPlanner({
    required this.staging,
    required this.probePdf,
    required this.existingDocumentForHash,
    this.maxArchiveDepth = 2,
  });

  /// Where ZIP contents are extracted. Cleared by the caller after import.
  final Directory staging;
  final Future<PdfProbe> Function(String path) probePdf;

  /// Returns the id of a library document already holding this file, if any.
  final String? Function(String sha256) existingDocumentForHash;
  final int maxArchiveDepth;

  Future<ImportPlan> plan(
    List<ImportSourceEntry> entries, {
    bool groupImagesByFolder = false,
    void Function(PlanProgress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final files = <ImportSourceEntry>[];
    final skipped = <SkippedEntry>[];
    for (final e in entries) {
      await _expand(e, files, skipped, 0);
    }
    files.sort((a, b) => naturalCompare(a.relPath, b.relPath));

    final items = <ImportCandidate>[];
    final seen = <String>{};
    for (var i = 0; i < files.length; i++) {
      if (isCancelled?.call() ?? false) break;
      final f = files[i];
      onProgress?.call(PlanProgress(i, files.length, f.relPath));
      try {
        final kind = await sniffFile(f.path);
        if (kind == FileKind.loloscanBackup) {
          skipped.add(SkippedEntry(f.relPath, SkipReason.backupArchive));
          continue;
        }
        if (!kind.isDocument) {
          skipped.add(SkippedEntry(f.relPath, SkipReason.unsupportedType));
          continue;
        }
        var pages = 1;
        var encrypted = false;
        if (kind == FileKind.pdf) {
          final probe = await probePdf(f.path);
          if (probe.corrupt) {
            skipped.add(SkippedEntry(f.relPath, SkipReason.corrupt));
            continue;
          }
          pages = probe.pages;
          encrypted = probe.encrypted;
        }
        final hash = await sha256OfFile(f.path);
        final existing = existingDocumentForHash(hash);
        final dup = existing != null
            ? DuplicateKind.inLibrary
            : (seen.contains(hash) ? DuplicateKind.inBatch : DuplicateKind.none);
        seen.add(hash);
        final folder = p.dirname(f.relPath);
        items.add(ImportCandidate(
          path: f.path,
          relPath: f.relPath,
          kind: kind,
          size: await File(f.path).length(),
          sha256: hash,
          pages: pages,
          encrypted: encrypted,
          modified: f.modified,
          created: f.created,
          groupKey: groupImagesByFolder && kind.isImage ? 'folder:$folder' : 'file:${f.relPath}',
          duplicate: dup,
          duplicateOfDocument: existing,
        ));
      } on FileSystemException {
        skipped.add(SkippedEntry(f.relPath, SkipReason.unreadable));
      }
    }
    onProgress?.call(PlanProgress(files.length, files.length, ''));
    return ImportPlan(items, skipped);
  }

  Future<void> _expand(ImportSourceEntry e, List<ImportSourceEntry> out, List<SkippedEntry> skipped, int depth) async {
    final type = await FileSystemEntity.type(e.path);
    if (type == FileSystemEntityType.directory) {
      await for (final child in Directory(e.path).list(recursive: true, followLinks: false)) {
        if (child is! File) continue;
        final rel = p.join(e.relPath, p.relative(child.path, from: e.path));
        if (p.basename(rel).startsWith('.')) continue; // .nomedia, .DS_Store
        final st = await child.stat();
        await _expand(ImportSourceEntry(path: child.path, relPath: rel, modified: st.modified), out, skipped, depth);
      }
      return;
    }
    if (type != FileSystemEntityType.file) {
      skipped.add(SkippedEntry(e.relPath, SkipReason.unreadable));
      return;
    }
    if (depth < maxArchiveDepth && await sniffFile(e.path) == FileKind.zip) {
      await _extractZip(e, out, skipped, depth);
      return;
    }
    out.add(e);
  }

  Future<void> _extractZip(ImportSourceEntry e, List<ImportSourceEntry> out, List<SkippedEntry> skipped, int depth) async {
    final dest = Directory(p.join(staging.path, 'zip_${DateTime.now().microsecondsSinceEpoch}_$depth'))
      ..createSync(recursive: true);
    final input = InputFileStream(e.path);
    try {
      final archive = ZipDecoder().decodeStream(input);
      final base = p.withoutExtension(e.relPath);
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final name = p.normalize(entry.name.replaceAll('\\', '/'));
        // Zip-slip guard: never write outside the staging folder.
        if (p.isAbsolute(name) || name.split('/').contains('..')) {
          skipped.add(SkippedEntry(p.join(e.relPath, entry.name), SkipReason.unsafeArchivePath));
          continue;
        }
        if (p.basename(name).startsWith('.') || name.startsWith('__MACOSX')) continue;
        final target = p.join(dest.path, name);
        Directory(p.dirname(target)).createSync(recursive: true);
        final output = OutputFileStream(target);
        try {
          entry.writeContent(output);
        } finally {
          await output.close();
        }
        final modified = entry.lastModTime > 0 ? entry.lastModDateTime : e.modified;
        await _expand(
            ImportSourceEntry(path: target, relPath: p.join(base, name), modified: modified), out, skipped, depth + 1);
      }
    } on Object {
      skipped.add(SkippedEntry(e.relPath, SkipReason.corrupt));
    } finally {
      await input.close();
    }
  }
}
