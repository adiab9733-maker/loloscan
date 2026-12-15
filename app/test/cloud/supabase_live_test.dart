import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:loloscan/core/cloud/authed_http.dart';
import 'package:loloscan/core/cloud/cloud_store.dart';
import 'package:loloscan/core/cloud/supabase_store.dart';
import 'package:loloscan/features/backup/application/cloud_backup.dart';
import 'package:loloscan/features/backup/data/library_snapshot.dart';
import 'package:loloscan/features/documents/data/document_repository.dart';
import 'package:loloscan/features/documents/data/library_database.dart';
import 'package:loloscan/features/sync/application/sync_engine.dart';
import 'package:path/path.dart' as p;

import 'cloud_contract_test.dart' show contract;

/// Runs against a real Supabase stack (backend/supabase/local, started by
/// tools/test/supabase_local.sh): real GoTrue sign-up and sign-in, real
/// Storage with the project's RLS policies, real PostgREST. Skipped when the
/// stack isn't running; never faked.
class _Static implements TokenSource {
  _Static(this.token);
  final String token;
  @override
  Future<String> accessToken({bool refresh = false}) async => token;
}

void main() {
  final url = Platform.environment['LOLOSCAN_TEST_SUPABASE_URL'];
  final anon = Platform.environment['LOLOSCAN_TEST_SUPABASE_ANON_KEY'];
  final service = Platform.environment['LOLOSCAN_TEST_SUPABASE_SERVICE_KEY'];
  if (url == null || anon == null || service == null) {
    test('LoloScan Cloud (Supabase) live tests', () {}, skip: 'start tools/test/supabase_local.sh');
    return;
  }

  Future<({String id, String token})> user(String email) async {
    // Admin creates a confirmed user (as the dashboard would), then the user
    // signs in with a password through the public API like the app does.
    final c = await http.post(Uri.parse('$url/auth/v1/admin/users'),
        headers: {'apikey': service, 'Authorization': 'Bearer $service', 'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': 'Test-password-123', 'email_confirm': true}));
    expect(c.statusCode, 200, reason: c.body);
    final s = await http.post(Uri.parse('$url/auth/v1/token?grant_type=password'),
        headers: {'apikey': anon, 'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': 'Test-password-123'}));
    expect(s.statusCode, 200, reason: s.body);
    final j = jsonDecode(s.body) as Map<String, dynamic>;
    return (id: (j['user'] as Map)['id'] as String, token: j['access_token'] as String);
  }

  final stamp = DateTime.now().microsecondsSinceEpoch;
  late ({String id, String token}) a, b;
  setUpAll(() async {
    a = await user('a$stamp@loloscan.test');
    b = await user('b$stamp@loloscan.test');
  });

  SupabaseStore store(({String id, String token}) u) =>
      SupabaseStore(url: url, publishableKey: anon, userId: u.id, tokens: _Static(u.token));

  contract('Supabase Storage', () => store(a), hasQuota: true);

  test('RLS: another user cannot list, read, overwrite or delete my files', () async {
    final sa = store(a);
    await sa.uploadBytes('private/secret.txt', Uint8List.fromList(utf8.encode('mine')));
    // B uses its own token but aims at A's prefix.
    final spy = SupabaseStore(url: url, publishableKey: anon, userId: a.id, tokens: _Static(b.token));
    expect(await spy.list('private'), isEmpty);
    expect(await spy.readBytes('private/secret.txt'), isNull);
    await expectLater(spy.uploadBytes('private/secret.txt', Uint8List.fromList([1])), throwsA(isA<CloudError>()));
    try {
      await spy.delete('private/secret.txt');
    } on CloudError {
      // refused outright is also fine
    }
    expect(utf8.decode((await sa.readBytes('private/secret.txt'))!), 'mine');
    // Anonymous (no user token) sees nothing either.
    final r = await http.post(Uri.parse('$url/storage/v1/object/list/documents'),
        headers: {'apikey': anon, 'Authorization': 'Bearer $anon', 'Content-Type': 'application/json'},
        body: jsonEncode({'prefix': a.id}));
    expect(jsonDecode(r.body), isEmpty);
  });

  test('expired or invalid token surfaces as CloudAuthExpired', () async {
    final bad = SupabaseStore(url: url, publishableKey: anon, userId: a.id, tokens: _Static('not-a-jwt'));
    await expectLater(bad.list(''), throwsA(isA<CloudAuthExpired>()));
  });

  group('backup, restore and sync on LoloScan Cloud', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('sblive'));
    tearDown(() => tmp.deleteSync(recursive: true));

    (LibraryDatabase, DocumentRepository, Directory) device(String n) {
      final root = Directory(p.join(tmp.path, n))..createSync();
      final ldb = LibraryDatabase.open(p.join(root.path, 'library.sqlite'));
      return (ldb, DocumentRepository(ldb), root);
    }

    String put(Directory root, String name, List<int> bytes) =>
        (File(p.join(root.path, 'originals', name))..createSync(recursive: true)..writeAsBytesSync(bytes)).path;

    test('encrypted incremental backup uploads, then restores on a second device', () async {
      final s = store(a);
      final (ldb, repo, root) = device('phone1');
      final d = repo.createDocument(title: 'عقد إيجار');
      repo.addPage(d.id, originalPath: put(root, '1.jpg', List.generate(400000, (i) => i % 256)));
      final svc = CloudBackupService(ldb: ldb, root: root, deviceId: 'phone1', appVersion: '1.3.0');
      final r1 = await svc.run(s, accountId: 'sb', folder: 'Backups', password: 'كلمة-سر');
      expect(r1.uploadedFiles, 1);
      expect((await svc.run(s, accountId: 'sb', folder: 'Backups', password: 'كلمة-سر')).uploadedFiles, 0);

      final (ldb2, restored, root2) = device('phone2');
      final svc2 = CloudBackupService(ldb: ldb2, root: root2, deviceId: 'phone2', appVersion: '1.3.0');
      final snaps = await svc2.snapshots(s, 'Backups');
      expect(snaps, isNotEmpty);
      expect(await svc2.verify(s, 'Backups', snaps.first, password: 'كلمة-سر'), isEmpty);
      final rep = await svc2.restore(s, 'Backups', snaps.first, const RestoreOptions(), password: 'كلمة-سر');
      expect(rep.restored, 1);
      expect(restored.get(d.id)!.title, 'عقد إيجار');
      expect(File(restored.pages(d.id).single.originalPath).readAsBytesSync(), List.generate(400000, (i) => i % 256));
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('two devices sync through LoloScan Cloud', () async {
      final s = store(b);
      final (ldbA, repoA, rootA) = device('A');
      final (ldbB, repoB, rootB) = device('B');
      final engA = SyncEngine(ldb: ldbA, root: rootA, deviceId: 'A');
      final engB = SyncEngine(ldb: ldbB, root: rootB, deviceId: 'B');
      final d = repoA.createDocument(title: 'Invoice فاتورة');
      repoA.addPage(d.id, originalPath: put(rootA, 'p.jpg', [1, 2, 3, 4]));
      expect((await engA.sync(s, accountId: 'sb')).uploaded, 1);
      expect((await engB.sync(s, accountId: 'sb')).downloaded, 1);
      expect(repoB.get(d.id)!.title, 'Invoice فاتورة');
      repoB.rename(d.id, 'Invoice March');
      expect((await engB.sync(s, accountId: 'sb')).uploaded, 1);
      expect((await engA.sync(s, accountId: 'sb')).downloaded, 1);
      expect(repoA.get(d.id)!.title, 'Invoice March');
      // Cloud-only, then back offline.
      final freed = await engA.makeCloudOnly(s, 'sb', d.id);
      expect(freed, greaterThan(0));
      await engA.makeAvailableOffline(s, d.id);
      expect(File(repoA.pages(d.id).single.originalPath).readAsBytesSync(), [1, 2, 3, 4]);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
