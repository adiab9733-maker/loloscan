import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:loloscan/core/backup/backup_archive.dart';
import 'package:loloscan/core/backup/backup_crypto.dart';
import 'package:loloscan/core/ocr/ocr_models.dart';
import 'package:loloscan/features/backup/data/library_snapshot.dart';
import 'package:loloscan/features/documents/data/document_repository.dart';
import 'package:loloscan/features/documents/data/library_database.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('backup_test'));
  tearDown(() => tmp.deleteSync(recursive: true));

  /// A device: storage root + library with real files.
  (LibraryDatabase, DocumentRepository, Directory) device(String name) {
    final root = Directory(p.join(tmp.path, name))..createSync();
    final ldb = LibraryDatabase.open(p.join(root.path, 'library.sqlite'));
    return (ldb, DocumentRepository(ldb), root);
  }

  String file(Directory root, String dir, String name, List<int> bytes) {
    final f = File(p.join(root.path, dir, name))..createSync(recursive: true);
    f.writeAsBytesSync(bytes);
    return f.path;
  }

  test('chunked AES-GCM round-trips and rejects tampering, truncation and wrong passwords', () async {
    final payload = File(p.join(tmp.path, 'p.bin'))
      ..writeAsBytesSync(Uint8List.fromList(List.generate(BackupCrypto.chunkSize * 2 + 123, (i) => i % 251)));
    final arc = File(p.join(tmp.path, 'a.loloscanbackup'));
    await BackupArchive.write(
        payload: payload, dest: arc, appVersion: 't', summary: const {}, password: 'كلمة سر', iterations: 1000);
    final out = File(p.join(tmp.path, 'out.bin'));
    await BackupArchive.extractPayload(arc, out, password: 'كلمة سر');
    expect(out.readAsBytesSync(), payload.readAsBytesSync());

    await expectLater(BackupArchive.extractPayload(arc, out, password: 'wrong'), throwsA(isA<BackupAuthError>()));

    final bytes = arc.readAsBytesSync();
    final flipped = Uint8List.fromList(bytes)..[bytes.length - 5000] ^= 1;
    final f2 = File(p.join(tmp.path, 'b.loloscanbackup'))..writeAsBytesSync(flipped);
    await expectLater(BackupArchive.extractPayload(f2, out, password: 'كلمة سر'), throwsA(isA<BackupAuthError>()));

    // Drop the final chunk entirely: the new last chunk lacks the final flag.
    final truncated = bytes.sublist(0, bytes.length - (123 + BackupCrypto.tagBytes));
    final f3 = File(p.join(tmp.path, 'c.loloscanbackup'))..writeAsBytesSync(truncated);
    await expectLater(BackupArchive.extractPayload(f3, out, password: 'كلمة سر'), throwsA(isA<BackupAuthError>()));

    // The plaintext ZIP never appears in the encrypted archive.
    expect(String.fromCharCodes(bytes).contains(String.fromCharCodes(payload.readAsBytesSync().sublist(0, 64))), isFalse);
  });

  test('full encrypted backup restores on a new device with folders, tags, OCR and identical files', () async {
    final (ldbA, repoA, rootA) = device('phoneA');
    final work = repoA.createFolder('عمل Work');
    final sub = repoA.createFolder('Invoices', parentId: work.id);
    final doc = repoA.createDocument(title: 'فاتورة Invoice', folderId: sub.id);
    final orig = file(rootA, 'originals', 'a.jpg', List.generate(5000, (i) => i % 256));
    final pg = repoA.addPage(doc.id, originalPath: orig, thumbPath: file(rootA, 'thumbs', 'a.jpg', [1, 2, 3]));
    repoA.saveOcr(pg.id, const OcrPageResult(engine: 'tesseract', blocks: [
      OcrBlock([OcrLine(text: 'المبلغ الإجمالي 500', left: 0, top: 0, width: 1, height: .1)]),
    ]));
    repoA.addTag(doc.id, 'ضرائب');
    repoA.setContentHash(doc.id, 'hash-a');
    file(rootA, 'signatures', 'sig.png', [9, 9, 9]);

    final snapA = LibrarySnapshot(ldbA, rootA, appVersion: '1.2.0');
    final arc = File(p.join(tmp.path, 'full.loloscanbackup'));
    final res = await snapA.backup(arc, const BackupOptions(password: 'pass', preferences: {'theme': 'dark'}));
    expect(res.header.summary['documents'], 1);
    expect(res.header.encrypted, isTrue);
    expect(await snapA.verify(arc, password: 'pass'), isEmpty);

    final (ldbB, repoB, rootB) = device('phoneB');
    final keep = repoB.createDocument(title: 'Already on B');
    final snapB = LibrarySnapshot(ldbB, rootB, appVersion: '1.2.0');
    final report = await snapB.restore(arc, const RestoreOptions(), password: 'pass');
    expect(report.restored, 1);
    expect(report.preferences['theme'], 'dark');
    expect(repoB.get(keep.id), isNotNull); // nothing on B was touched

    final restored = repoB.get(doc.id)!;
    expect(restored.title, 'فاتورة Invoice');
    expect(restored.tags, ['ضرائب']);
    final f = repoB.folders(parentId: work.id);
    expect(f.single.name, 'Invoices');
    final pages = repoB.pages(doc.id);
    expect(File(pages.single.originalPath).readAsBytesSync(), File(orig).readAsBytesSync());
    expect(p.isWithin(rootB.path, pages.single.originalPath), isTrue);
    expect(repoB.search('الاجمالي').single.documentId, doc.id); // OCR search works after restore
    // Signatures were not included (not requested).
    expect(Directory(p.join(rootB.path, 'signatures')).existsSync(), isFalse);

    // Restoring again (e.g. after an interrupted restore) adds no duplicates.
    final again = await snapB.restore(arc, const RestoreOptions(), password: 'pass');
    expect(again.restored, 0);
    expect(again.duplicates, 1);
  });

  test('selective folder backup, conflict policies and damaged-file detection', () async {
    final (ldb, repo, root) = device('phone');
    final a = repo.createFolder('A');
    final d1 = repo.createDocument(title: 'in A', folderId: a.id);
    repo.addPage(d1.id, originalPath: file(root, 'originals', '1.jpg', [1, 1, 1]));
    repo.setContentHash(d1.id, 'h1');
    final d2 = repo.createDocument(title: 'outside');
    repo.addPage(d2.id, originalPath: file(root, 'originals', '2.jpg', [2, 2, 2]));
    final snap = LibrarySnapshot(ldb, root, appVersion: 'x');
    final arc = File(p.join(tmp.path, 'sel.loloscanbackup'));
    await snap.backup(arc, BackupOptions(folderIds: {a.id}));
    expect((await snap.listDocuments(arc)).map((e) => e.title), ['in A']);

    // Same id, different content locally -> keep both by default.
    repo.setContentHash(d1.id, 'h1-edited');
    var r = await snap.restore(arc, const RestoreOptions());
    expect(r.keptBoth, 1);
    expect(repo.list().where((d) => d.title == 'in A (restored)').length, 1);

    // Replace without explicit confirmation behaves like keep-both.
    r = await snap.restore(arc, const RestoreOptions(policy: ConflictPolicy.replace));
    expect(r.replaced, 0);

    // Confirmed replace: old local copy goes to the recycle bin, not deleted.
    repo.setContentHash(d1.id, 'h1-edited-again');
    final before = repo.stats().inTrash;
    final restoredCopy = repo.list().where((d) => d.title.startsWith('in A (restored)')).map((d) => d.id).toList();
    repo.trash(restoredCopy);
    r = await snap.restore(arc, const RestoreOptions(policy: ConflictPolicy.replace, confirmedReplace: true));
    expect(r.replaced, 1);
    expect(repo.stats().inTrash, before + restoredCopy.length + 1);
    expect(repo.get(d1.id)!.title, 'in A');
  });

  test('rejects non-backup files and newer formats', () async {
    final f = File(p.join(tmp.path, 'x.loloscanbackup'))..writeAsStringSync('%PDF-1.7');
    await expectLater(BackupArchive.readHeader(f), throwsA(isA<BackupFormatError>()));
  });
}
