import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:loloscan/core/migration/file_kind.dart';
import 'package:loloscan/core/migration/hashing.dart';
import 'package:loloscan/core/migration/import_plan.dart';
import 'package:loloscan/core/migration/natural_sort.dart';
import 'package:loloscan/core/migration/source_apps.dart';
import 'package:loloscan/features/documents/data/document_repository.dart';
import 'package:loloscan/features/documents/data/library_database.dart';
import 'package:loloscan/features/migration/application/import_runner.dart';
import 'package:loloscan/features/migration/data/migration_store.dart';
import 'package:path/path.dart' as p;

List<int> pdfBytes(int pages, {String tag = ''}) {
  final b = StringBuffer('%PDF-1.4\n%$tag\n');
  for (var i = 0; i < pages; i++) {
    b.write('${i + 3} 0 obj << /Type /Page >> endobj\n');
  }
  b.write('%%EOF');
  return b.toString().codeUnits;
}

List<int> jpegBytes(int seed) => img.encodeJpg(img.Image(width: 8 + seed, height: 8)..clear(img.ColorRgb8(seed, 0, 0)));

/// Counts /Type /Page objects; the app uses PDFium instead.
Future<PdfProbe> regexProbe(String path) async {
  final s = String.fromCharCodes(await File(path).readAsBytes());
  if (!s.contains('%%EOF')) return const PdfProbe(pages: 0, corrupt: true);
  return PdfProbe(pages: RegExp(r'/Type /Page\b').allMatches(s).length, encrypted: s.contains('/Encrypt'));
}

class FakeSink implements ImportSink {
  FakeSink(this.repo, {this.failTimes = 0});
  final DocumentRepository repo;
  int failTimes;
  final calls = <String>[];
  final verifyResult = true;

  @override
  Future<String> importPdf(MigrationItem item, {required String title, String? folderId}) async {
    if (String.fromCharCodes(File(item.path).readAsBytesSync()).contains('/Encrypt')) {
      throw const PdfPasswordRequired();
    }
    if (failTimes-- > 0) throw const FileSystemException('flaky');
    calls.add('pdf:$title');
    return repo.createDocument(title: title, folderId: folderId).id;
  }

  @override
  Future<String> importImages(List<MigrationItem> items, {required String title, String? folderId}) async {
    calls.add('img:$title:${items.map((i) => p.basename(i.relPath)).join(',')}');
    return repo.createDocument(title: title, folderId: folderId).id;
  }

  @override
  Future<bool> verify(String documentId, List<MigrationItem> items) async => verifyResult;
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('import_test'));
  tearDown(() => tmp.deleteSync(recursive: true));

  File write(String rel, List<int> bytes) =>
      File(p.join(tmp.path, 'src', rel))..createSync(recursive: true)..writeAsBytesSync(bytes);

  test('sniffs formats by content, not extension', () {
    expect(sniffBytes(pdfBytes(1)), FileKind.pdf);
    expect(sniffBytes(jpegBytes(1)), FileKind.jpeg);
    expect(sniffBytes(img.encodePng(img.Image(width: 2, height: 2))), FileKind.png);
    expect(sniffBytes(img.encodeTiff(img.Image(width: 2, height: 2))), FileKind.tiff);
    expect(sniffBytes([0, 0, 0, 24, ...'ftypheic'.codeUnits, 0, 0, 0, 0]), FileKind.heic);
    expect(sniffBytes([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits]), FileKind.webp);
    expect(sniffBytes('PK\x03\x04'.codeUnits), FileKind.zip);
    expect(sniffBytes('hello'.codeUnits), FileKind.unsupported);
  });

  test('natural sort orders page numbers', () {
    final l = ['p10.jpg', 'p2.jpg', 'p1.jpg']..sort(naturalCompare);
    expect(l, ['p1.jpg', 'p2.jpg', 'p10.jpg']);
  });

  test('detects source apps from export names', () {
    expect(SourceApp.detect('CamScanner/Invoices/a.pdf'), SourceApp.camScanner);
    expect(SourceApp.detect('Download/CamScanner 03-14-2024 10.21.pdf'), SourceApp.camScanner);
    expect(SourceApp.detect('Adobe Scan/x.pdf'), SourceApp.adobeScan);
    expect(SourceApp.detect('Download/report.pdf'), isNull);
  });

  test('plans folders and ZIPs: hierarchy, Arabic names, duplicates, unsafe paths', () async {
    write('CamScanner/فواتير/فاتورة مارس.pdf', pdfBytes(3, tag: 'a'));
    write('CamScanner/Receipts/r1.jpg', jpegBytes(1));
    write('CamScanner/Receipts/r1 copy.jpg', jpegBytes(1)); // same bytes
    write('CamScanner/notes.txt', 'not a document'.codeUnits);
    write('CamScanner/broken.pdf', '%PDF-1.4 truncated'.codeUnits);
    final zipPath = p.join(tmp.path, 'export.zip');
    final arc = Archive()
      ..add(ArchiveFile.bytes('Mixed مختلط/page 2.png', img.encodePng(img.Image(width: 3, height: 3))))
      ..add(ArchiveFile.bytes('Mixed مختلط/page 10.png', img.encodePng(img.Image(width: 4, height: 4))))
      ..add(ArchiveFile.bytes('../evil.pdf', pdfBytes(1)));
    File(zipPath).writeAsBytesSync(ZipEncoder().encode(arc));

    final ldb = LibraryDatabase.inMemory();
    final store = MigrationStore(ldb);
    final planner = ImportPlanner(
      staging: Directory(p.join(tmp.path, 'staging'))..createSync(),
      probePdf: regexProbe,
      existingDocumentForHash: store.documentForHash,
    );
    final plan = await planner.plan([
      ImportSourceEntry(path: p.join(tmp.path, 'src', 'CamScanner'), relPath: 'CamScanner'),
      ImportSourceEntry(path: zipPath, relPath: 'export.zip'),
    ]);

    expect(plan.items.map((c) => c.relPath), containsAll([
      'CamScanner/فواتير/فاتورة مارس.pdf',
      'CamScanner/Receipts/r1.jpg',
      'export/Mixed مختلط/page 2.png',
      'export/Mixed مختلط/page 10.png',
    ]));
    expect(plan.pageCount, 3 + 1 + 1 + 1 + 1);
    expect(plan.duplicateCount, 1);
    expect(plan.skipped.map((s) => s.reason),
        containsAll([SkipReason.unsupportedType, SkipReason.corrupt, SkipReason.unsafeArchivePath]));
    expect(plan.folders, contains('CamScanner/فواتير'));
    // Nothing escaped the staging folder.
    expect(File(p.join(tmp.path, 'evil.pdf')).existsSync(), isFalse);
    expect(plan.items.first.sha256, await sha256OfFile(plan.items.first.path));
  });

  test('runner imports with hierarchy, skips duplicates, retries, survives interruption', () async {
    write('Scans/Work/a.pdf', pdfBytes(2, tag: 'a'));
    write('Scans/Work/b.pdf', pdfBytes(1, tag: 'b'));
    write('Scans/Work/b-again.pdf', pdfBytes(1, tag: 'b'));
    write('Scans/Locked/secret.pdf', [...pdfBytes(1, tag: 'c'), ...'/Encrypt'.codeUnits]);
    write('Scans/Album/2.jpg', jpegBytes(2));
    write('Scans/Album/10.jpg', jpegBytes(3));
    write('Scans/Album/1.jpg', jpegBytes(4));

    final ldb = LibraryDatabase.inMemory();
    final repo = DocumentRepository(ldb);
    final store = MigrationStore(ldb);
    final dest = repo.createFolder('Imported');
    final planner = ImportPlanner(
      staging: Directory(p.join(tmp.path, 'staging'))..createSync(),
      probePdf: regexProbe,
      existingDocumentForHash: store.documentForHash,
    );
    final plan = await planner.plan(
      [ImportSourceEntry(path: p.join(tmp.path, 'src', 'Scans'), relPath: 'Scans')],
      groupImagesByFolder: true,
    );
    final jobId = store.createJob('camScanner', MigrationOptions(destinationFolderId: dest.id, groupImagesByFolder: true), plan);
    final sink = FakeSink(repo, failTimes: 1);

    // Pause after the first document, as if the user tapped Pause.
    final runner = ImportRunner(store, sink, backoff: Duration.zero);
    await for (final prog in runner.run(jobId)) {
      if (prog.job.imported >= 1) runner.pause();
    }
    expect(store.job(jobId)!.status, JobStatus.paused);

    // The app is killed mid-run and restarted: running jobs become paused.
    store.setStatus(jobId, JobStatus.running);
    expect(store.recoverInterrupted().map((j) => j.id), contains(jobId));

    await ImportRunner(store, sink, backoff: Duration.zero).run(jobId).drain<void>();
    final job = store.job(jobId)!;
    expect(job.status, JobStatus.completed);
    expect(job.imported, 5); // a, b, 3 album images
    expect(job.duplicates, 1); // b-again
    expect(job.failed, 1); // secret.pdf needs a password
    expect(store.items(jobId, status: ItemStatus.failed).single.error, 'password_required');
    expect(sink.calls, contains('img:Album:1.jpg,2.jpg,10.jpg'));

    // Folder hierarchy recreated under the destination.
    final scans = repo.folders(parentId: dest.id).single;
    expect(scans.name, 'Scans');
    expect(repo.folders(parentId: scans.id).map((f) => f.name), containsAll(['Work', 'Locked']));

    // A second migration of the same files finds them all as duplicates.
    final again = await planner.plan([ImportSourceEntry(path: p.join(tmp.path, 'src', 'Scans', 'Work'), relPath: 'Work')]);
    expect(again.items.where((c) => c.duplicate == DuplicateKind.inLibrary).length, 3);

    // Retry failed files puts them back in the queue.
    expect(store.requeueFailed(jobId), 1);
    expect(store.job(jobId)!.status, JobStatus.paused);
  });

  test('low storage pauses before writing anything', () async {
    write('x/a.pdf', pdfBytes(1));
    final ldb = LibraryDatabase.inMemory();
    final repo = DocumentRepository(ldb);
    final store = MigrationStore(ldb);
    final plan = await ImportPlanner(
      staging: Directory(p.join(tmp.path, 'staging'))..createSync(),
      probePdf: regexProbe,
      existingDocumentForHash: store.documentForHash,
    ).plan([ImportSourceEntry(path: p.join(tmp.path, 'src', 'x'), relPath: 'x')]);
    final id = store.createJob('other', const MigrationOptions(), plan);
    final events = await ImportRunner(store, FakeSink(repo), freeBytes: () async => 1024).run(id).toList();
    expect(events.last.lowStorage, isNotNull);
    expect(store.job(id)!.status, JobStatus.paused);
    expect(repo.stats().documents, 0);
  });

  test('handles thousands of files without blowing up', () async {
    for (var i = 0; i < 2000; i++) {
      write('bulk/doc_$i.pdf', pdfBytes(1, tag: '$i'));
    }
    final ldb = LibraryDatabase.inMemory();
    final repo = DocumentRepository(ldb);
    final store = MigrationStore(ldb);
    final plan = await ImportPlanner(
      staging: Directory(p.join(tmp.path, 'staging'))..createSync(),
      probePdf: regexProbe,
      existingDocumentForHash: store.documentForHash,
    ).plan([ImportSourceEntry(path: p.join(tmp.path, 'src', 'bulk'), relPath: 'bulk')]);
    expect(plan.items.length, 2000);
    final id = store.createJob('other', const MigrationOptions(), plan);
    await ImportRunner(store, FakeSink(repo)).run(id).drain<void>();
    expect(store.job(id)!.imported, 2000);
    expect(repo.stats().documents, 2000);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('schema upgrade from v1 keeps existing documents', () {
    final ldb = LibraryDatabase.inMemory();
    // Simulate a 1.1.0 database: only v1 tables, user_version 1.
    final db = ldb.db;
    final repo = DocumentRepository(ldb);
    final d = repo.createDocument(title: 'keep me');
    db.execute('PRAGMA user_version = 1');
    for (final t in ['file_hashes', 'migration_items', 'migration_jobs', 'cloud_accounts', 'backup_runs',
      'backup_objects', 'file_hash_cache', 'sync_records', 'sync_runs']) {
      db.execute('DROP TABLE $t');
    }
    // Recreate documents without the v2 columns, keeping rows.
    db.execute('CREATE TABLE d_old AS SELECT id, folder_id, title, kind, scan_mode, favorite, archived, source_pdf_path, '
        'size_bytes, content_hash, version, sync_state, remote_id, created_at, updated_at, deleted_at FROM documents');
    db.execute('PRAGMA foreign_keys = OFF');
    db.execute('DROP TABLE documents');
    db.execute('ALTER TABLE d_old RENAME TO documents');
    ldb.migrate();
    expect(db.select('PRAGMA user_version').first.columnAt(0), LibraryDatabase.schemaVersion);
    expect(repo.get(d.id)!.title, 'keep me');
  });
}
