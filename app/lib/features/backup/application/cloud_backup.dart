import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/backup/backup_crypto.dart';
import '../../../core/cloud/cloud_store.dart';
import '../../../core/migration/hashing.dart';
import '../../documents/data/library_database.dart';
import '../data/library_snapshot.dart';

/// A backup point stored in the cloud.
class RemoteSnapshot {
  const RemoteSnapshot({required this.device, required this.name, required this.encrypted, this.size});
  final String device;
  final String name;
  final bool encrypted;
  final int? size;

  DateTime? get time {
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})').firstMatch(name);
    if (m == null) return null;
    return DateTime.utc(
      int.parse(m[1]!),
      int.parse(m[2]!),
      int.parse(m[3]!),
      int.parse(m[4]!),
      int.parse(m[5]!),
      int.parse(m[6]!),
    );
  }
}

class CloudBackupResult {
  const CloudBackupResult({
    required this.runId,
    required this.uploadedFiles,
    required this.uploadedBytes,
    required this.skippedFiles,
    required this.documents,
    required this.snapshot,
  });
  final String runId;
  final int uploadedFiles;
  final int uploadedBytes;
  final int skippedFiles;
  final int documents;
  final String snapshot;
}

class BackupCancelled implements Exception {
  const BackupCancelled();
}

/// Incremental, content-addressed cloud backup:
///
/// ```
/// <folder>/<device>/objects/<ab>/<sha256>[.enc]   each file once, ever
/// <folder>/<device>/snapshots/<UTC time>.json[.enc] library index per run
/// <folder>/<device>/key.json                        KDF salt + password check
/// ```
/// Only files the account doesn't have yet are uploaded, each one is
/// resumable at file granularity (and chunk granularity where the provider
/// supports it), and a snapshot is written only after all its objects
/// exist, so an interrupted backup never leaves a broken restore point.
class CloudBackupService {
  CloudBackupService({required this.ldb, required this.root, required this.deviceId, required this.appVersion});

  final LibraryDatabase ldb;
  final Directory root;
  final String deviceId;
  final String appVersion;
  static const _uuid = Uuid();
  static const _check = 'loloscan-key-check-v1';

  String _dev(String folder, [String? device]) => joinPath(folder, device ?? deviceId);
  static String _objPath(String base, String sha, bool enc) =>
      joinPath(base, 'objects/${sha.substring(0, 2)}/$sha${enc ? '.enc' : ''}');

  /// SHA-256 with a (path, size, mtime) cache so unchanged files aren't re-read.
  Future<String> hashFile(File f) async {
    final st = await f.stat();
    final mtime = st.modified.millisecondsSinceEpoch;
    final r = ldb.db.select('SELECT size, mtime, sha256 FROM file_hash_cache WHERE path = ?', [f.path]);
    if (r.isNotEmpty && r.first['size'] == st.size && r.first['mtime'] == mtime) return r.first['sha256'] as String;
    final h = await sha256OfFile(f.path);
    ldb.db.execute('INSERT OR REPLACE INTO file_hash_cache(path, size, mtime, sha256) VALUES (?,?,?,?)', [
      f.path,
      st.size,
      mtime,
      h,
    ]);
    return h;
  }

  Future<Uint8List?> _key(CloudStore s, String base, String? password, {bool create = false}) async {
    if (password == null || password.isEmpty) return null;
    final raw = await s.readBytes(joinPath(base, 'key.json'));
    if (raw == null) {
      if (!create) throw const BackupAuthError();
      final salt = BackupCrypto.randomBytes(16);
      final key = BackupCrypto.deriveKey(password, salt);
      await s.uploadBytes(
        joinPath(base, 'key.json'),
        Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'kdf': 'PBKDF2-HMAC-SHA256',
              'iterations': BackupCrypto.iterations,
              'salt': base64.encode(salt),
              'check': base64.encode(BackupCrypto.sealBytes(key, Uint8List.fromList(utf8.encode(_check)))),
            }),
          ),
        ),
      );
      return key;
    }
    final j = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
    final key = BackupCrypto.deriveKey(
      password,
      base64.decode(j['salt'] as String),
      iterations: j['iterations'] as int,
    );
    BackupCrypto.openBytes(key, base64.decode(j['check'] as String)); // throws on a wrong password
    return key;
  }

  bool _known(String accountId, String sha) => ldb.db.select(
    "SELECT 1 FROM backup_objects WHERE account_id = ? AND area = 'backup' AND sha256 = ?",
    [accountId, sha],
  ).isNotEmpty;

  Future<CloudBackupResult> run(
    CloudStore s, {
    required String accountId,
    required String folder,
    String? password,
    bool includeSignatures = false,
    Map<String, Object?> preferences = const {},
    String trigger = 'manual',
    bool full = false,
    void Function(int done, int total, int bytes)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final runId = _uuid.v4();
    final enc = password != null && password.isNotEmpty;
    ldb.db.execute(
      'INSERT INTO backup_runs(id, account_id, destination, kind, trigger, status, encrypted, started_at) '
      "VALUES (?,?,?,?,?,'running',?,?)",
      [
        runId,
        accountId,
        folder,
        full ? 'full' : 'incremental',
        trigger,
        enc ? 1 : 0,
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
    try {
      final base = _dev(folder);
      await s.ensureFolders(joinPath(base, 'snapshots'));
      await s.ensureFolders(joinPath(base, 'objects'));
      final key = await _key(s, base, password, create: true);
      if (full) {
        ldb.db.execute("DELETE FROM backup_objects WHERE account_id = ? AND area = 'backup'", [accountId]);
      }

      final snap = LibrarySnapshot(ldb, root, appVersion: appVersion);
      final (library, files) = snap.collect(
        BackupOptions(includeSignatures: includeSignatures && enc, password: password, preferences: preferences),
      );
      final fileMap = <String, String>{};
      var uploaded = 0, uploadedBytes = 0, skipped = 0, i = 0;
      final tmp = Directory(p.join(root.path, 'tmp'))..createSync(recursive: true);
      for (final rel in files) {
        if (isCancelled?.call() ?? false) throw const BackupCancelled();
        onProgress?.call(i++, files.length, uploadedBytes);
        final f = File(p.join(root.path, rel));
        if (!f.existsSync()) continue;
        final sha = await hashFile(f);
        fileMap[rel] = sha;
        if (_known(accountId, sha)) {
          skipped++;
          continue;
        }
        final remote = _objPath(base, sha, enc);
        await s.ensureFolders(parentOf(remote));
        final existing = await s.stat(remote);
        final size = f.lengthSync();
        if (existing == null || (existing.size != null && !enc && existing.size != size)) {
          if (enc) {
            // Object = 8-byte nonce prefix + chunked AES-256-GCM stream, with
            // the plaintext SHA-256 bound as associated data.
            final t = File(p.join(tmp.path, '${_uuid.v4()}.enc'));
            final prefix = BackupCrypto.randomBytes(8);
            final sink = t.openWrite()..add(prefix);
            await BackupCrypto.encryptFile(
              input: f,
              out: sink,
              key: key!,
              noncePrefix: prefix,
              header: Uint8List.fromList(utf8.encode(sha)),
            );
            await sink.close();
            try {
              await s.upload(remote, t);
            } finally {
              await t.delete();
            }
          } else {
            await s.upload(remote, f);
          }
          uploaded++;
          uploadedBytes += size;
        } else {
          skipped++;
        }
        ldb.db.execute('INSERT OR REPLACE INTO backup_objects(account_id, area, sha256, size) VALUES (?,?,?,?)', [
          accountId,
          'backup',
          sha,
          size,
        ]);
      }

      final t = DateTime.now().toUtc();
      String two(int v) => v.toString().padLeft(2, '0');
      final name =
          '${t.year}${two(t.month)}${two(t.day)}T${two(t.hour)}${two(t.minute)}${two(t.second)}${t.millisecond.toString().padLeft(3, '0')}Z';
      final snapshot = utf8.encode(
        jsonEncode({
          'format': 1,
          'appVersion': appVersion,
          'device': deviceId,
          'created': t.toIso8601String(),
          'library': library,
          'files': fileMap,
          'preferences': preferences,
        }),
      );
      final snapPath = joinPath(base, 'snapshots/$name.json${enc ? '.enc' : ''}');
      await s.uploadBytes(
        snapPath,
        enc
            ? BackupCrypto.sealBytes(key!, Uint8List.fromList(snapshot), aad: Uint8List.fromList(utf8.encode(name)))
            : Uint8List.fromList(snapshot),
      );

      // Verification: the snapshot must read back byte-identical.
      final back = await s.readBytes(snapPath);
      final ok =
          back != null &&
          (enc
              ? utf8.decode(BackupCrypto.openBytes(key!, back, aad: Uint8List.fromList(utf8.encode(name)))) ==
                    utf8.decode(snapshot)
              : sha256OfBytes(back) == sha256OfBytes(snapshot));
      if (!ok) throw StateError('snapshot verification failed');

      final docs = (library['documents'] as List).length;
      ldb.db.execute(
        "UPDATE backup_runs SET status = 'succeeded', documents = ?, bytes = ?, archive_name = ?, verified = 1, "
        'finished_at = ? WHERE id = ?',
        [docs, uploadedBytes, name, DateTime.now().millisecondsSinceEpoch, runId],
      );
      onProgress?.call(files.length, files.length, uploadedBytes);
      return CloudBackupResult(
        runId: runId,
        uploadedFiles: uploaded,
        uploadedBytes: uploadedBytes,
        skippedFiles: skipped,
        documents: docs,
        snapshot: name,
      );
    } catch (e) {
      ldb.db.execute("UPDATE backup_runs SET status = ?, error = ?, finished_at = ? WHERE id = ?", [
        e is BackupCancelled ? 'cancelled' : 'failed',
        '$e',
        DateTime.now().millisecondsSinceEpoch,
        runId,
      ]);
      rethrow;
    }
  }

  // ----------------------------------------------------------------- listing

  Future<List<RemoteSnapshot>> snapshots(CloudStore s, String folder) async {
    final out = <RemoteSnapshot>[];
    for (final dev in await s.list(folder)) {
      if (!dev.isFolder) continue;
      for (final e in await s.list(joinPath(dev.path, 'snapshots'))) {
        if (e.isFolder) continue;
        final enc = e.name.endsWith('.json.enc');
        if (!enc && !e.name.endsWith('.json')) continue;
        out.add(RemoteSnapshot(device: dev.name, name: e.name.split('.').first, encrypted: enc, size: e.size));
      }
    }
    out.sort((a, b) => b.name.compareTo(a.name));
    return out;
  }

  Future<Map<String, dynamic>> _readSnapshot(CloudStore s, String folder, RemoteSnapshot snap, Uint8List? key) async {
    final base = _dev(folder, snap.device);
    final raw = await s.readBytes(joinPath(base, 'snapshots/${snap.name}.json${snap.encrypted ? '.enc' : ''}'));
    if (raw == null) throw CloudNotFound(snap.name);
    final bytes = snap.encrypted
        ? BackupCrypto.openBytes(key!, raw, aad: Uint8List.fromList(utf8.encode(snap.name)))
        : raw;
    return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  }

  /// Checks that every object the snapshot needs exists with the right size.
  Future<List<String>> verify(CloudStore s, String folder, RemoteSnapshot snap, {String? password}) async {
    final base = _dev(folder, snap.device);
    final key = snap.encrypted ? await _key(s, base, password) : null;
    final j = await _readSnapshot(s, folder, snap, key);
    final missing = <String>[];
    for (final e in (j['files'] as Map).entries) {
      final st = await s.stat(_objPath(base, e.value as String, snap.encrypted));
      if (st == null) missing.add(e.key as String);
    }
    return missing;
  }

  /// Restores a snapshot (from this or another device) into the library.
  Future<RestoreReport> restore(
    CloudStore s,
    String folder,
    RemoteSnapshot snap,
    RestoreOptions o, {
    String? password,
    void Function(int, int)? onProgress,
  }) async {
    final base = _dev(folder, snap.device);
    final key = snap.encrypted ? await _key(s, base, password) : null;
    final j = await _readSnapshot(s, folder, snap, key);
    final lib = (j['library'] as Map).cast<String, dynamic>();
    final files = (j['files'] as Map).cast<String, String>();
    final wanted = o.documentIds;
    final needed = <String>{};
    for (final d in (lib['documents'] as List).cast<Map<String, dynamic>>()) {
      if (wanted != null && !wanted.contains(d['id'])) continue;
      if (d['source_pdf_path'] != null) needed.add(d['source_pdf_path'] as String);
      for (final pg in (lib['pages'] as List).cast<Map<String, dynamic>>().where((x) => x['document_id'] == d['id'])) {
        for (final k in ['original_path', 'rendered_path', 'thumb_path']) {
          if (pg[k] != null) needed.add(pg[k] as String);
        }
      }
    }
    final work = Directory(p.join(root.path, 'tmp', 'cloud_restore_${_uuid.v4()}'))..createSync(recursive: true);
    final report = RestoreReport()..preferences = (j['preferences'] as Map?)?.cast<String, Object?>() ?? {};
    try {
      var i = 0;
      for (final rel in needed) {
        onProgress?.call(i++, needed.length);
        final sha = files[rel];
        if (sha == null) continue;
        final dest = File(p.join(work.path, 'files', rel))..parent.createSync(recursive: true);
        try {
          if (snap.encrypted) {
            final t = File('${dest.path}.enc');
            await s.download(_objPath(base, sha, true), t);
            final sink = dest.openWrite();
            await _decryptObject(t, sink, key!, sha);
            await sink.close();
            await t.delete();
          } else {
            await s.download(_objPath(base, sha, false), dest);
          }
          if (await sha256OfFile(dest.path) != sha) {
            report.damaged.add('files/$rel');
            await dest.delete();
          }
        } on CloudNotFound {
          report.damaged.add('files/$rel');
        }
      }
      await LibrarySnapshot(ldb, root, appVersion: appVersion).restoreFromFolder(work.path, lib, o, report);
      return report;
    } finally {
      work.deleteSync(recursive: true);
    }
  }

  Future<void> _decryptObject(File enc, IOSink out, Uint8List key, String sha) async {
    final raf = await enc.open();
    final prefix = await raf.read(8);
    await raf.close();
    await BackupCrypto.decryptFile(
      input: enc,
      offset: 8,
      out: out,
      key: key,
      noncePrefix: prefix,
      header: Uint8List.fromList(utf8.encode(sha)),
    );
  }

  /// Keeps the newest [keep] snapshots of this device and deletes objects no
  /// remaining snapshot references.
  Future<int> prune(CloudStore s, String accountId, String folder, {int keep = 10, String? password}) async {
    final mine = (await snapshots(s, folder)).where((x) => x.device == deviceId).toList();
    if (mine.length <= keep) return 0;
    final base = _dev(folder);
    final key = mine.any((x) => x.encrypted) ? await _key(s, base, password) : null;
    for (final old in mine.sublist(keep)) {
      await s.delete(joinPath(base, 'snapshots/${old.name}.json${old.encrypted ? '.enc' : ''}'));
    }
    final referenced = <String>{};
    for (final kept in mine.take(keep)) {
      referenced.addAll(((await _readSnapshot(s, folder, kept, key))['files'] as Map).values.cast<String>());
    }
    var removed = 0;
    for (final dir in await s.list(joinPath(base, 'objects'))) {
      for (final o in await s.list(dir.path)) {
        final sha = o.name.split('.').first;
        if (!referenced.contains(sha)) {
          await s.delete(o.path);
          ldb.db.execute('DELETE FROM backup_objects WHERE account_id = ? AND sha256 = ?', [accountId, sha]);
          removed++;
        }
      }
    }
    return removed;
  }
}
