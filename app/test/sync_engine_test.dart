import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:loloscan/features/documents/data/document_repository.dart';
import 'package:loloscan/features/documents/data/library_database.dart';
import 'package:loloscan/features/sync/application/sync_engine.dart';
import 'package:path/path.dart' as p;

import 'cloud/memory_store.dart';

void main() {
  late Directory tmp;
  late MemoryStore cloud;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('sync');
    cloud = MemoryStore();
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  (DocumentRepository, SyncEngine, LibraryDatabase, Directory) device(String n) {
    final root = Directory(p.join(tmp.path, n))..createSync();
    final ldb = LibraryDatabase.open(p.join(root.path, 'db.sqlite'));
    return (DocumentRepository(ldb), SyncEngine(ldb: ldb, root: root, deviceId: n), ldb, root);
  }

  String file(Directory root, List<int> bytes) {
    final f = File(p.join(root.path, 'originals', '${DateTime.now().microsecondsSinceEpoch}.jpg'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    return f.path;
  }

  test('two devices converge, edits flow both ways, unchanged runs transfer nothing', () async {
    final (repoA, a, _, rootA) = device('A');
    final (repoB, b, _, _) = device('B');
    final f = repoA.createFolder('مالية');
    final d = repoA.createDocument(title: 'فاتورة', folderId: f.id);
    repoA.addPage(d.id, originalPath: file(rootA, [1, 2, 3]));
    repoA.addTag(d.id, 'ضرائب');

    expect((await a.sync(cloud, accountId: 'x')).uploaded, 1);
    expect((await b.sync(cloud, accountId: 'x')).downloaded, 1);
    expect(repoB.get(d.id)!.title, 'فاتورة');
    expect(repoB.get(d.id)!.tags, ['ضرائب']);
    expect(repoB.folders().single.name, 'مالية');

    final uploadsBefore = cloud.uploads;
    final r = await a.sync(cloud, accountId: 'x');
    expect(r.uploaded + r.downloaded, 0);
    expect(cloud.uploads, uploadsBefore);

    // Offline edit on B, synced back to A.
    repoB.rename(d.id, 'فاتورة مارس');
    expect((await b.sync(cloud, accountId: 'x')).uploaded, 1);
    expect((await a.sync(cloud, accountId: 'x')).downloaded, 1);
    expect(repoA.get(d.id)!.title, 'فاتورة مارس');
    expect(repoA.versions(d.id), isNotEmpty); // previous version kept
  });

  test('simultaneous edits keep both versions (conflict copy)', () async {
    final (repoA, a, _, rootA) = device('A');
    final (repoB, b, _, _) = device('B');
    final d = repoA.createDocument(title: 'Report');
    repoA.addPage(d.id, originalPath: file(rootA, [9]));
    await a.sync(cloud, accountId: 'x');
    await b.sync(cloud, accountId: 'x');

    repoA.rename(d.id, 'Report (A)');
    repoB.rename(d.id, 'Report (B)');
    await a.sync(cloud, accountId: 'x');
    final rb = await b.sync(cloud, accountId: 'x');
    expect(rb.conflicts, 1);
    final titles = repoB.list().map((x) => x.title).toSet();
    expect(titles, containsAll(['Report (B)', 'Report (A) (conflict copy · A)']));
    // A gets B's version plus the conflict copy, nothing is lost.
    await b.sync(cloud, accountId: 'x'); // uploads the conflict copy
    await a.sync(cloud, accountId: 'x');
    expect(repoA.list().map((x) => x.title).toSet(), containsAll(['Report (B)', 'Report (A) (conflict copy · A)']));
  });

  test('local deletion does not delete the cloud copy unless enabled; mass deletion is blocked', () async {
    final (repoA, a, _, rootA) = device('A');
    final (repoB, b, _, _) = device('B');
    final ids = <String>[];
    for (var i = 0; i < 20; i++) {
      final d = repoA.createDocument(title: 'doc $i');
      repoA.addPage(d.id, originalPath: file(rootA, [i]));
      ids.add(d.id);
    }
    await a.sync(cloud, accountId: 'x');
    await b.sync(cloud, accountId: 'x');

    repoA.trash([ids.first]);
    await a.sync(cloud, accountId: 'x'); // default: deletion stays local
    await b.sync(cloud, accountId: 'x');
    expect(repoB.get(ids.first)!.inTrash, isFalse);

    repoA.trash(ids.skip(1));
    await expectLater(a.sync(cloud, accountId: 'x', o: const SyncOptions(propagateDeletions: true)),
        throwsA(isA<MassDeletionBlocked>()));
    expect(repoB.list().length, 20); // nothing happened

    await a.sync(cloud, accountId: 'x', o: const SyncOptions(propagateDeletions: true, allowMassDeletion: true));
    await b.sync(cloud, accountId: 'x', o: const SyncOptions(propagateDeletions: true, allowMassDeletion: true));
    // Deletions arrive as recycle-bin moves, restorable on B.
    expect(repoB.list(trash: true).length, 20);
  });

  test('selective folder sync and cloud-only documents with integrity check', () async {
    final (repoA, a, ldbA, rootA) = device('A');
    final (repoB, b, _, _) = device('B');
    final work = repoA.createFolder('Work');
    final home = repoA.createFolder('Home');
    final w = repoA.createDocument(title: 'w', folderId: work.id);
    repoA.addPage(w.id, originalPath: file(rootA, List.filled(500, 1)));
    final h = repoA.createDocument(title: 'h', folderId: home.id);
    repoA.addPage(h.id, originalPath: file(rootA, [2]));

    await a.sync(cloud, accountId: 'x', o: SyncOptions(folderIds: {work.id}));
    await b.sync(cloud, accountId: 'x');
    expect(repoB.list().map((d) => d.title), ['w']);

    final freed = await a.makeCloudOnly(cloud, 'x', w.id);
    expect(freed, greaterThanOrEqualTo(500));
    expect(File(repoA.pages(w.id).single.originalPath).existsSync(), isFalse);
    // A cloud-only document is not mistaken for a deletion.
    final r = await a.sync(cloud, accountId: 'x', o: const SyncOptions(propagateDeletions: true));
    expect(r.deleted, 0);
    await a.makeAvailableOffline(cloud, w.id);
    expect(File(repoA.pages(w.id).single.originalPath).readAsBytesSync(), List.filled(500, 1));
    expect(ldbA.db.select('SELECT offline FROM documents WHERE id = ?', [w.id]).first['offline'], 1);
  });

  test('a network failure while downloading changes nothing locally', () async {
    final (repoA, a, _, rootA) = device('A');
    final (repoB, b, _, _) = device('B');
    final d = repoA.createDocument(title: 'x');
    repoA.addPage(d.id, originalPath: file(rootA, [5]));
    await a.sync(cloud, accountId: 'x');
    // Corrupt the object in the cloud.
    final key = cloud.files.keys.firstWhere((k) => k.contains('/objects/'));
    cloud.files[key]![0] ^= 0xFF;
    await expectLater(b.sync(cloud, accountId: 'x'), throwsA(isA<StateError>()));
    expect(repoB.list(), isEmpty);
  });
}
