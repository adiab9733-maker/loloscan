import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:loloscan/core/backup/backup_crypto.dart';
import 'package:loloscan/features/backup/application/cloud_backup.dart';
import 'package:loloscan/features/backup/data/library_snapshot.dart';
import 'package:loloscan/features/documents/data/document_repository.dart';
import 'package:loloscan/features/documents/data/library_database.dart';
import 'package:path/path.dart' as p;

import '../cloud/memory_store.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('cloudbk'));
  tearDown(() => tmp.deleteSync(recursive: true));

  (LibraryDatabase, DocumentRepository, Directory) device(String n) {
    final root = Directory(p.join(tmp.path, n))..createSync();
    final ldb = LibraryDatabase.open(p.join(root.path, 'library.sqlite'));
    return (ldb, DocumentRepository(ldb), root);
  }

  String put(Directory root, String name, List<int> bytes) =>
      (File(p.join(root.path, 'originals', name))..createSync(recursive: true)..writeAsBytesSync(bytes)).path;

  for (final password in [null, 'سر-قوي']) {
    test('incremental ${password == null ? 'plain' : 'encrypted'} backup uploads only new files and restores elsewhere',
        () async {
      final store = MemoryStore();
      final (ldb, repo, root) = device('a');
      final d = repo.createDocument(title: 'عقد Contract');
      repo.addPage(d.id, originalPath: put(root, '1.jpg', List.filled(3000, 7)));
      repo.addPage(d.id, originalPath: put(root, '2.jpg', List.filled(3000, 8)));
      final svc = CloudBackupService(ldb: ldb, root: root, deviceId: 'phone-a', appVersion: '1.2.0');

      final r1 = await svc.run(store, accountId: 'acc', folder: 'Backups', password: password);
      expect(r1.uploadedFiles, 2);
      // Second run, nothing changed: zero file uploads.
      final r2 = await svc.run(store, accountId: 'acc', folder: 'Backups', password: password);
      expect(r2.uploadedFiles, 0);
      expect(r2.skippedFiles, 2);
      // One new page: one upload.
      repo.addPage(d.id, originalPath: put(root, '3.jpg', List.filled(3000, 9)));
      final r3 = await svc.run(store, accountId: 'acc', folder: 'Backups', password: password);
      expect(r3.uploadedFiles, 1);

      if (password != null) {
        // Nothing readable in the cloud.
        for (final b in store.files.values) {
          expect(String.fromCharCodes(b).contains('Contract'), isFalse);
          expect(b.length >= 3000 && b.every((x) => x == 7), isFalse);
        }
      }

      // New device restores the latest snapshot.
      final (ldbB, repoB, rootB) = device('b');
      final svcB = CloudBackupService(ldb: ldbB, root: rootB, deviceId: 'phone-b', appVersion: '1.2.0');
      final snaps = await svcB.snapshots(store, 'Backups');
      expect(snaps.length, 3);
      expect(await svcB.verify(store, 'Backups', snaps.first, password: password), isEmpty);
      if (password != null) {
        await expectLater(svcB.restore(store, 'Backups', snaps.first, const RestoreOptions(), password: 'wrong'),
            throwsA(isA<BackupAuthError>()));
      }
      final rep = await svcB.restore(store, 'Backups', snaps.first, const RestoreOptions(), password: password);
      expect(rep.restored, 1);
      expect(rep.damaged, isEmpty);
      final pages = repoB.pages(d.id);
      expect(pages.length, 3);
      expect(File(pages[2].originalPath).readAsBytesSync(), List.filled(3000, 9));

      // History recorded.
      expect(ldb.db.select("SELECT COUNT(*) AS n FROM backup_runs WHERE status = 'succeeded'").first['n'], 3);
    });
  }

  test('interrupted upload leaves no snapshot; the retry finishes and reuses uploaded objects', () async {
    final store = MemoryStore()..failUploadsAfter = 3; // key.json? no: plain -> 3 objects ok then fail
    final (ldb, repo, root) = device('c');
    final d = repo.createDocument(title: 'x');
    for (var i = 0; i < 6; i++) {
      repo.addPage(d.id, originalPath: put(root, '$i.jpg', List.filled(100, i)));
    }
    final svc = CloudBackupService(ldb: ldb, root: root, deviceId: 'c', appVersion: '1');
    await expectLater(svc.run(store, accountId: 'a', folder: 'B'), throwsA(isA<SocketException>()));
    expect((await svc.snapshots(store, 'B')), isEmpty);
    expect(ldb.db.select("SELECT status FROM backup_runs").single['status'], 'failed');
    store.failUploadsAfter = -1;
    final r = await svc.run(store, accountId: 'a', folder: 'B');
    expect(r.uploadedFiles, 3); // the other 3 were already there
    expect((await svc.snapshots(store, 'B')).length, 1);
  });

  test('prune keeps the newest snapshots and garbage-collects unreferenced objects', () async {
    final store = MemoryStore();
    final (ldb, repo, root) = device('d');
    final d = repo.createDocument(title: 'x');
    final svc = CloudBackupService(ldb: ldb, root: root, deviceId: 'd', appVersion: '1');
    for (var i = 0; i < 3; i++) {
      final pg = repo.addPage(d.id, originalPath: put(root, '$i.jpg', List.filled(50, i)));
      await svc.run(store, accountId: 'a', folder: 'B');
      repo.deletePage(pg.id);
      await Future<void>.delayed(const Duration(milliseconds: 1100)); // distinct snapshot names
    }
    expect((await svc.snapshots(store, 'B')).length, 3);
    final removed = await svc.prune(store, 'a', 'B', keep: 1);
    expect(removed, 2);
    expect((await svc.snapshots(store, 'B')).length, 1);
  });
}
