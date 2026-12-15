import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';

import '../../../core/migration/import_plan.dart';
import '../../../core/platform/files_bridge.dart';
import '../../../core/providers.dart';
import '../../scanner/application/scan_service.dart';
import '../data/migration_store.dart';
import 'import_runner.dart';
import 'library_import_sink.dart';

final migrationStoreProvider = Provider<MigrationStore>((ref) => MigrationStore(ref.watch(libraryDatabaseProvider)));

/// PDFium probe used by the planner: page count, password, corruption.
Future<PdfProbe> probePdfWithPdfium(String path) async {
  try {
    final doc = await PdfDocument.openFile(path);
    final n = doc.pages.length;
    await doc.dispose();
    return PdfProbe(pages: n);
  } on PdfPasswordException {
    return const PdfProbe(pages: 0, encrypted: true);
  } catch (_) {
    return const PdfProbe(pages: 0, corrupt: true);
  }
}

class MigrationService {
  MigrationService(this.ref);
  final Ref ref;

  AppStorage get _storage => ref.read(appStorageProvider);
  MigrationStore get store => ref.read(migrationStoreProvider);

  /// Per-job staging folder (ZIP extraction, SAF copies, shared files).
  Directory staging(String tag) =>
      Directory(p.join(_storage.root.path, 'tmp', 'import_$tag'))..createSync(recursive: true);

  ImportPlanner planner(Directory staging) =>
      ImportPlanner(staging: staging, probePdf: probePdfWithPdfium, existingDocumentForHash: store.documentForHash);

  ImportRunner? _active;
  String? activeJobId;
  final _progress = StreamController<ImportProgress>.broadcast();
  Stream<ImportProgress> get progress => _progress.stream;

  /// Starts (or resumes) a job; progress is broadcast so any screen can show it.
  Future<void> run(String jobId, {String sourceApp = 'other'}) async {
    if (_active != null) return;
    final runner = ImportRunner(
      store,
      LibraryImportSink(_storage, ref.read(scanServiceProvider)),
      sourceApp: sourceApp,
      freeBytes: () => FilesBridge.instance.freeBytes(_storage.root.path),
    );
    _active = runner;
    activeJobId = jobId;
    try {
      await for (final pr in runner.run(jobId)) {
        _progress.add(pr);
      }
    } finally {
      _active = null;
      activeJobId = null;
      ref.read(libraryRevisionProvider.notifier).bump();
    }
  }

  void pause() => _active?.pause();
  void cancel() => _active?.cancel();
  bool get running => _active != null;

  /// Deletes LoloScan's own staging copies once no job can resume from them.
  /// The user's original files elsewhere on the device are never touched.
  void cleanStagingIfIdle() {
    if (running || store.jobs().any((j) => j.resumable)) return;
    final tmp = Directory(p.join(_storage.root.path, 'tmp'));
    if (!tmp.existsSync()) return;
    for (final d in tmp.listSync().whereType<Directory>()) {
      if (p.basename(d.path).startsWith('import_')) d.deleteSync(recursive: true);
    }
  }
}

final migrationServiceProvider = Provider<MigrationService>(MigrationService.new);
