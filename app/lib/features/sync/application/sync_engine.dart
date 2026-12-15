import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/cloud/cloud_store.dart';
import '../../../core/migration/hashing.dart';
import '../../../core/text/arabic_normalizer.dart';
import '../../documents/data/library_database.dart';

class SyncOptions {
  const SyncOptions({
    this.folderIds,
    this.propagateDeletions = false,
    this.allowMassDeletion = false,
    this.massDeletionThreshold = 0.2,
  });

  /// null = whole library; otherwise only these folders (and sub-folders).
  final Set<String>? folderIds;

  /// Off by default: deleting a document on one device does not delete it
  /// in the cloud or on other devices. When on, deletions travel as
  /// recycle-bin moves, never as permanent deletes.
  final bool propagateDeletions;
  final bool allowMassDeletion;
  final double massDeletionThreshold;
}

class SyncReport {
  int uploaded = 0;
  int downloaded = 0;
  int conflicts = 0;
  int deleted = 0;
  int unchanged = 0;
  final changedDocuments = <String>{};
}

/// Raised before anything is changed when a sync would delete more than the
/// threshold; the UI asks the user to confirm.
class MassDeletionBlocked implements Exception {
  const MassDeletionBlocked(this.count, this.total);
  final int count;
  final int total;
}

enum _Action { none, upload, download, conflict, deleteRemote, deleteLocal, adopt }

/// Offline-first two-way sync over any [CloudStore].
///
/// Each document is one JSON record (`docs/<id>.json`) plus content-addressed
/// files (`objects/<ab>/<sha256>`). For every document the engine compares
/// the local content hash (L), the remote record hash (R) and the hash both
/// sides agreed on at the last sync (B, in `sync_records`):
///
/// * L == R            → in sync
/// * R == B, L != B     → upload local change
/// * L == B, R != B     → apply remote change (previous local version is kept
///                        in version history)
/// * both changed       → conflict: the remote version becomes a separate
///                        "conflict copy", the local one is uploaded; nothing
///                        is lost
///
/// Sync is distinct from backup: backup keeps restore points; sync keeps
/// devices' libraries equal.
class SyncEngine {
  SyncEngine({required this.ldb, required this.root, required this.deviceId, this.onDocumentChanged});

  final LibraryDatabase ldb;
  final Directory root;
  final String deviceId;

  /// Called after a document was created/updated from the cloud, so the app
  /// can re-render page images.
  final Future<void> Function(String documentId)? onDocumentChanged;
  static const _uuid = Uuid();

  String _rel(String? abs) => abs == null || !p.isWithin(root.path, abs) ? '' : p.relative(abs, from: root.path);

  // ------------------------------------------------------------ local model

  Set<String>? _folderScope(Set<String>? roots) {
    if (roots == null) return null;
    final out = {...roots};
    var frontier = roots;
    while (frontier.isNotEmpty) {
      final next = <String>{};
      for (final id in frontier) {
        for (final r in ldb.db.select('SELECT id FROM folders WHERE parent_id = ?', [id])) {
          if (out.add(r['id'] as String)) next.add(r['id'] as String);
        }
      }
      frontier = next;
    }
    return out;
  }

  List<Map<String, Object?>> _folderChain(String? folderId) {
    final chain = <Map<String, Object?>>[];
    var id = folderId;
    while (id != null) {
      final r = ldb.db.select('SELECT id, parent_id, name FROM folders WHERE id = ?', [id]);
      if (r.isEmpty) break;
      chain.insert(0, {'id': r.first['id'], 'parent': r.first['parent_id'], 'name': r.first['name']});
      id = r.first['parent_id'] as String?;
    }
    return chain;
  }

  static const _docFields = [
    'title',
    'kind',
    'scan_mode',
    'favorite',
    'archived',
    'category',
    'folder_id',
    'created_at',
    'source_app',
    'source_name',
    'original_created_at',
    'original_modified_at',
  ];

  /// Builds the record for a local document (null if it doesn't exist).
  Future<Map<String, dynamic>?> localRecord(String id) async {
    final d = ldb.db.select('SELECT * FROM documents WHERE id = ?', [id]);
    if (d.isEmpty) return null;
    final row = d.first;
    final pages = <Map<String, Object?>>[];
    for (final pg in ldb.db.select('SELECT * FROM pages WHERE document_id = ? ORDER BY position', [id])) {
      final f = File(pg['original_path'] as String);
      if (!f.existsSync()) return null; // cloud-only copy: nothing local to compare
      pages.add({
        'original': await sha256OfFile(f.path),
        'ext': p.extension(f.path),
        'recipe': pg['recipe_json'],
        'width': pg['width'],
        'height': pg['height'],
        'ocr': pg['ocr_json'],
        'ocrEngine': pg['ocr_engine'],
      });
    }
    String? pdfSha;
    final pdf = row['source_pdf_path'] as String?;
    if (pdf != null && File(pdf).existsSync()) pdfSha = await sha256OfFile(pdf);
    final tags = ldb.db
        .select(
          'SELECT t.name FROM tags t JOIN document_tags dt ON dt.tag_id = t.id WHERE dt.document_id = ? ORDER BY t.name',
          [id],
        )
        .map((r) => r['name'] as String)
        .toList();
    final content = {
      'doc': {for (final k in _docFields) k: row[k]},
      'tags': tags,
      'pages': pages,
      'sourcePdf': pdfSha,
    };
    return {
      'id': id,
      'hash': sha256OfBytes(utf8.encode(jsonEncode(content))),
      'deleted': row['deleted_at'] != null,
      'device': deviceId,
      'updatedAt': row['updated_at'],
      'folders': _folderChain(row['folder_id'] as String?),
      ...content,
    };
  }

  // ----------------------------------------------------------------- remote

  static String _obj(String base, String sha) => joinPath(base, 'objects/${sha.substring(0, 2)}/$sha');
  static String _docPath(String base, String id) => joinPath(base, 'docs/$id.json');

  Future<void> _putObject(CloudStore s, String base, String accountId, String sha, File f) async {
    final known = ldb.db.select("SELECT 1 FROM backup_objects WHERE account_id = ? AND area = 'sync' AND sha256 = ?", [
      accountId,
      sha,
    ]);
    if (known.isNotEmpty) return;
    final path = _obj(base, sha);
    if (await s.stat(path) == null) {
      await s.ensureFolders(parentOf(path));
      await s.upload(path, f);
    }
    ldb.db.execute('INSERT OR REPLACE INTO backup_objects(account_id, area, sha256, size) VALUES (?,?,?,?)', [
      accountId,
      'sync',
      sha,
      f.lengthSync(),
    ]);
  }

  Future<String> _getObject(CloudStore s, String base, String sha, String dir, String ext) async {
    final dest = p.join(root.path, dir, '${_uuid.v4()}$ext');
    Directory(p.dirname(dest)).createSync(recursive: true);
    await s.download(_obj(base, sha), File(dest));
    if (await sha256OfFile(dest) != sha) {
      File(dest).deleteSync();
      throw StateError('object $sha corrupted in transit');
    }
    return dest;
  }

  // ------------------------------------------------------------------- sync

  Future<SyncReport> sync(
    CloudStore s, {
    required String accountId,
    String folder = 'Sync',
    SyncOptions o = const SyncOptions(),
  }) async {
    final runId = _uuid.v4();
    final report = SyncReport();
    ldb.db.execute("INSERT INTO sync_runs(id, account_id, status, started_at) VALUES (?,?,'running',?)", [
      runId,
      accountId,
      DateTime.now().millisecondsSinceEpoch,
    ]);
    try {
      await s.ensureFolders(joinPath(folder, 'docs'));
      await s.ensureFolders(joinPath(folder, 'objects'));
      final scope = _folderScope(o.folderIds);

      // Remote listing; download only records whose revision changed.
      final remoteEntries = {
        for (final e in await s.list(joinPath(folder, 'docs')))
          if (!e.isFolder && e.name.endsWith('.json')) e.name.substring(0, e.name.length - 5): e,
      };
      final base = {
        for (final r in ldb.db.select('SELECT * FROM sync_records WHERE account_id = ?', [accountId]))
          r['document_id'] as String: (hash: r['base_hash'] as String, rev: r['remote_rev'] as String?),
      };
      final remote = <String, Map<String, dynamic>?>{};
      for (final e in remoteEntries.entries) {
        final rev = _rev(e.value);
        final b = base[e.key];
        if (b != null && rev != null && b.rev == rev) {
          remote[e.key] = {'hash': b.hash, '_cached': true, '_rev': rev};
        } else {
          final raw = await s.readBytes(_docPath(folder, e.key));
          if (raw == null) continue;
          remote[e.key] = {...jsonDecode(utf8.decode(raw)) as Map<String, dynamic>, '_rev': rev};
        }
      }

      final localIds = ldb.db
          .select('SELECT id, folder_id FROM documents')
          .where((r) => scope == null || scope.contains(r['folder_id']))
          .map((r) => r['id'] as String)
          .toSet();
      final ids = {
        ...localIds,
        ...remote.keys.where((id) {
          final r = remote[id]!;
          if (scope == null || r['_cached'] == true) return true;
          final chain = (r['folders'] as List? ?? const []).cast<Map<String, dynamic>>();
          return chain.any((f) => o.folderIds!.contains(f['id']));
        }),
      };

      // Plan.
      final plan = <String, (_Action, Map<String, dynamic>?, Map<String, dynamic>?)>{};
      for (final id in ids) {
        final l = await localRecord(id);
        final r = remote[id];
        final b = base[id]?.hash;
        final lh = l?['hash'] as String?;
        final rh = r?['hash'] as String?;
        final localDeleted = l?['deleted'] == true;
        final remoteDeleted = r?['deleted'] == true;
        _Action a;
        if (l == null && r == null) {
          a = _Action.none;
        } else if (l == null && _exists(id)) {
          a = _Action.none; // cloud-only copy on this device: nothing local changed
        } else if (l != null && r == null) {
          a = localDeleted ? _Action.none : _Action.upload; // never-synced trash stays local
        } else if (l == null && r != null) {
          if (b != null) {
            a = o.propagateDeletions && !remoteDeleted ? _Action.deleteRemote : _Action.none; // deleted here
          } else {
            a = remoteDeleted ? _Action.none : _Action.download;
          }
        } else if (lh == rh && localDeleted == remoteDeleted) {
          a = _Action.adopt;
        } else if (localDeleted != remoteDeleted && lh == rh) {
          if (!o.propagateDeletions) {
            a = _Action.none;
          } else {
            a = localDeleted ? _Action.deleteRemote : _Action.deleteLocal;
          }
        } else if (rh == b) {
          a = localDeleted ? (o.propagateDeletions ? _Action.deleteRemote : _Action.none) : _Action.upload;
        } else if (lh == b) {
          a = remoteDeleted ? (o.propagateDeletions ? _Action.deleteLocal : _Action.none) : _Action.download;
        } else {
          a = _Action.conflict;
        }
        plan[id] = (a, l, r);
      }

      final deletions = plan.values.where((x) => x.$1 == _Action.deleteLocal || x.$1 == _Action.deleteRemote).length;
      final synced = base.length;
      if (!o.allowMassDeletion && deletions > 10 && deletions > synced * o.massDeletionThreshold) {
        throw MassDeletionBlocked(deletions, synced);
      }

      for (final e in plan.entries) {
        final (a, l, r) = e.value;
        switch (a) {
          case _Action.none:
            break;
          case _Action.adopt:
            _record(accountId, e.key, l!['hash'] as String, r!['_rev'] as String?);
            report.unchanged++;
          case _Action.upload:
            await _upload(s, folder, accountId, l!);
            report.uploaded++;
          case _Action.download:
            final full = r!['_cached'] == true ? await _fetch(s, folder, e.key) : r;
            await _apply(s, folder, full, e.key);
            _record(accountId, e.key, full['hash'] as String, r['_rev'] as String?);
            report.downloaded++;
            report.changedDocuments.add(e.key);
          case _Action.conflict:
            final full = r!['_cached'] == true ? await _fetch(s, folder, e.key) : r;
            final copyId = _uuid.v4();
            await _apply(s, folder, full, copyId, conflictFrom: full['device'] as String?);
            report.changedDocuments.add(copyId);
            await _upload(s, folder, accountId, l!);
            report.conflicts++;
          case _Action.deleteRemote:
            final tomb = {...?l, 'id': e.key, 'deleted': true, 'hash': l?['hash'] ?? 'deleted', 'device': deviceId};
            await s.uploadBytes(_docPath(folder, e.key), Uint8List.fromList(utf8.encode(jsonEncode(tomb))));
            final st = await s.stat(_docPath(folder, e.key));
            _record(
              accountId,
              e.key,
              tomb['hash'] as String,
              _rev(st),
            );
            report.deleted++;
          case _Action.deleteLocal:
            // Recycle bin, never a permanent delete.
            ldb.db.execute('UPDATE documents SET deleted_at = ? WHERE id = ? AND deleted_at IS NULL', [
              DateTime.now().millisecondsSinceEpoch,
              e.key,
            ]);
            final now = await localRecord(e.key);
            _record(accountId, e.key, now!['hash'] as String, r!['_rev'] as String?);
            report.deleted++;
        }
      }
      for (final id in report.changedDocuments) {
        await onDocumentChanged?.call(id);
      }
      ldb.db.execute(
        "UPDATE sync_runs SET status = 'succeeded', uploaded = ?, downloaded = ?, conflicts = ?, deleted = ?, finished_at = ? WHERE id = ?",
        [
          report.uploaded,
          report.downloaded,
          report.conflicts,
          report.deleted,
          DateTime.now().millisecondsSinceEpoch,
          runId,
        ],
      );
      return report;
    } catch (e) {
      ldb.db.execute("UPDATE sync_runs SET status = 'failed', error = ?, finished_at = ? WHERE id = ?", [
        '$e',
        DateTime.now().millisecondsSinceEpoch,
        runId,
      ]);
      rethrow;
    }
  }

  /// A provider revision for change detection; null means "can't tell",
  /// in which case the record is always fetched.
  static String? _rev(CloudEntry? e) {
    if (e == null) return null;
    if (e.etag != null) return e.etag;
    if (e.modified != null) return '${e.size}:${e.modified!.microsecondsSinceEpoch}';
    return null;
  }

  bool _exists(String id) => ldb.db.select('SELECT 1 FROM documents WHERE id = ?', [id]).isNotEmpty;

  void _record(String accountId, String id, String hash, String? rev) => ldb.db.execute(
    'INSERT OR REPLACE INTO sync_records(document_id, account_id, base_hash, remote_rev, synced_at) VALUES (?,?,?,?,?)',
    [id, accountId, hash, rev, DateTime.now().millisecondsSinceEpoch],
  );

  Future<Map<String, dynamic>> _fetch(CloudStore s, String folder, String id) async {
    final raw = await s.readBytes(_docPath(folder, id));
    if (raw == null) throw CloudNotFound(id);
    return jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
  }

  Future<void> _upload(CloudStore s, String folder, String accountId, Map<String, dynamic> l) async {
    final id = l['id'] as String;
    final pagesDb = ldb.db.select('SELECT original_path FROM pages WHERE document_id = ? ORDER BY position', [id]);
    final pages = (l['pages'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < pages.length; i++) {
      await _putObject(
        s,
        folder,
        accountId,
        pages[i]['original'] as String,
        File(pagesDb[i]['original_path'] as String),
      );
    }
    if (l['sourcePdf'] != null) {
      final pdf =
          ldb.db.select('SELECT source_pdf_path FROM documents WHERE id = ?', [id]).first['source_pdf_path'] as String;
      await _putObject(s, folder, accountId, l['sourcePdf'] as String, File(pdf));
    }
    await s.uploadBytes(_docPath(folder, id), Uint8List.fromList(utf8.encode(jsonEncode(l))));
    final st = await s.stat(_docPath(folder, id));
    _record(accountId, id, l['hash'] as String, _rev(st));
    ldb.db.execute("UPDATE documents SET sync_state = 'synced' WHERE id = ?", [id]);
  }

  /// Writes a remote record into the local library as document [id].
  Future<void> _apply(CloudStore s, String folder, Map<String, dynamic> r, String id, {String? conflictFrom}) async {
    // Folders: same ids as on the other device.
    for (final f in (r['folders'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      ldb.db.execute('INSERT OR IGNORE INTO folders(id, parent_id, name, created_at, updated_at) VALUES (?,?,?,?,?)', [
        f['id'],
        f['parent'],
        f['name'],
        DateTime.now().millisecondsSinceEpoch,
        DateTime.now().millisecondsSinceEpoch,
      ]);
    }
    // Download everything first so a network failure changes nothing.
    final pages = (r['pages'] as List).cast<Map<String, dynamic>>();
    final paths = <String>[];
    for (final pg in pages) {
      paths.add(await _getObject(s, folder, pg['original'] as String, 'originals', pg['ext'] as String? ?? '.jpg'));
    }
    String? pdfPath;
    if (r['sourcePdf'] != null) pdfPath = await _getObject(s, folder, r['sourcePdf'] as String, 'imports', '.pdf');

    final d = (r['doc'] as Map).cast<String, dynamic>();
    final now = DateTime.now().millisecondsSinceEpoch;
    final title = conflictFrom == null ? d['title'] as String : '${d['title']} (conflict copy · $conflictFrom)';
    final db = ldb.db;
    db.execute('BEGIN');
    try {
      final exists = _exists(id);
      if (exists) {
        // Keep the replaced local version in version history.
        final old = db.select('SELECT version, title FROM documents WHERE id = ?', [id]).first;
        final oldPages = db.select(
          'SELECT original_path, recipe_json FROM pages WHERE document_id = ? ORDER BY position',
          [id],
        );
        db.execute(
          'INSERT INTO document_versions(id, document_id, version, snapshot_json, created_at) VALUES (?,?,?,?,?)',
          [
            _uuid.v4(),
            id,
            old['version'],
            jsonEncode({
              'title': old['title'],
              'pages': [
                for (final op in oldPages)
                  {'original': op['original_path'], 'recipe': jsonDecode(op['recipe_json'] as String)},
              ],
            }),
            now,
          ],
        );
        db.execute('DELETE FROM pages WHERE document_id = ?', [id]);
        db.execute('DELETE FROM search_index WHERE document_id = ?', [id]);
        db.execute('DELETE FROM document_tags WHERE document_id = ?', [id]);
        db.execute(
          'UPDATE documents SET title = ?, kind = ?, scan_mode = ?, favorite = ?, archived = ?, category = ?, folder_id = ?, '
          "source_pdf_path = COALESCE(?, source_pdf_path), updated_at = ?, version = version + 1, sync_state = 'synced', "
          'deleted_at = NULL WHERE id = ?',
          [
            title,
            d['kind'],
            d['scan_mode'],
            d['favorite'],
            d['archived'],
            d['category'],
            d['folder_id'],
            pdfPath,
            now,
            id,
          ],
        );
      } else {
        db.execute(
          'INSERT INTO documents(id, folder_id, title, kind, scan_mode, favorite, archived, category, source_pdf_path, '
          'source_app, source_name, original_created_at, original_modified_at, created_at, updated_at, sync_state) '
          "VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,'synced')",
          [
            id,
            d['folder_id'],
            title,
            d['kind'],
            d['scan_mode'],
            d['favorite'] ?? 0,
            d['archived'] ?? 0,
            d['category'],
            pdfPath,
            d['source_app'],
            d['source_name'],
            d['original_created_at'],
            d['original_modified_at'],
            d['created_at'] ?? now,
            now,
          ],
        );
      }
      db.execute('INSERT INTO search_index(document_id, page_id, title, body) VALUES (?,?,?,?)', [
        id,
        null,
        ArabicNormalizer.normalize(title),
        '',
      ]);
      for (var i = 0; i < pages.length; i++) {
        final pg = pages[i];
        final pid = _uuid.v4();
        db.execute(
          'INSERT INTO pages(id, document_id, position, original_path, recipe_json, width, height, ocr_json, ocr_engine, '
          'created_at, updated_at) VALUES (?,?,?,?,?,?,?,?,?,?,?)',
          [pid, id, i, paths[i], pg['recipe'], pg['width'], pg['height'], pg['ocr'], pg['ocrEngine'], now, now],
        );
        final ocr = pg['ocr'] as String?;
        if (ocr != null) {
          final text = [
            for (final b in ((jsonDecode(ocr) as Map)['blocks'] as List? ?? const []))
              for (final ln in ((b as Map)['lines'] as List? ?? const [])) (ln as Map)['text'] as String,
          ].join('\n');
          db.execute('INSERT INTO search_index(document_id, page_id, title, body) VALUES (?,?,?,?)', [
            id,
            pid,
            ArabicNormalizer.normalize(title),
            ArabicNormalizer.normalize(text),
          ]);
        }
        db.execute('INSERT OR IGNORE INTO file_hashes(sha256, document_id) VALUES (?, ?)', [pg['original'], id]);
      }
      for (final t in (r['tags'] as List? ?? const []).cast<String>()) {
        db.execute('INSERT OR IGNORE INTO tags(id, name) VALUES (?, ?)', [_uuid.v4(), t]);
        db.execute('INSERT OR IGNORE INTO document_tags(document_id, tag_id) SELECT ?, id FROM tags WHERE name = ?', [
          id,
          t,
        ]);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  // ------------------------------------------------- cloud-only / offline

  /// Frees local space for a synced document after checking every one of its
  /// files exists in the cloud with the same size. Thumbnails stay so the
  /// library still shows it.
  Future<int> makeCloudOnly(CloudStore s, String accountId, String id, {String folder = 'Sync'}) async {
    final l = await localRecord(id);
    if (l == null) return 0;
    final rec = ldb.db.select('SELECT base_hash FROM sync_records WHERE document_id = ? AND account_id = ?', [
      id,
      accountId,
    ]);
    if (rec.isEmpty || rec.first['base_hash'] != l['hash']) throw StateError('document has unsynced changes');
    final pagesDb = ldb.db.select(
      'SELECT original_path, rendered_path FROM pages WHERE document_id = ? ORDER BY position',
      [id],
    );
    final pages = (l['pages'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < pages.length; i++) {
      final st = await s.stat(_obj(folder, pages[i]['original'] as String));
      if (st == null || (st.size != null && st.size != File(pagesDb[i]['original_path'] as String).lengthSync())) {
        throw StateError('cloud copy missing or different; keeping local files');
      }
    }
    var freed = 0;
    for (final r in pagesDb) {
      for (final k in ['original_path', 'rendered_path']) {
        final f = File(r[k] as String? ?? '');
        if (f.path.isNotEmpty && f.existsSync()) {
          freed += f.lengthSync();
          f.deleteSync();
        }
      }
    }
    ldb.db.execute('UPDATE documents SET offline = 0 WHERE id = ?', [id]);
    return freed;
  }

  /// Downloads a cloud-only document's files again.
  Future<void> makeAvailableOffline(CloudStore s, String id, {String folder = 'Sync'}) async {
    final r = await _fetch(s, folder, id);
    final pages = (r['pages'] as List).cast<Map<String, dynamic>>();
    final rows = ldb.db.select('SELECT id FROM pages WHERE document_id = ? ORDER BY position', [id]);
    for (var i = 0; i < pages.length && i < rows.length; i++) {
      final path = await _getObject(
        s,
        folder,
        pages[i]['original'] as String,
        'originals',
        pages[i]['ext'] as String? ?? '.jpg',
      );
      ldb.db.execute('UPDATE pages SET original_path = ?, rendered_path = NULL WHERE id = ?', [path, rows[i]['id']]);
    }
    ldb.db.execute('UPDATE documents SET offline = 1 WHERE id = ?', [id]);
    await onDocumentChanged?.call(id);
  }

  int pendingUploads(String accountId) =>
      ldb.db
              .select(
                '''
    SELECT COUNT(*) AS n FROM documents d LEFT JOIN sync_records s ON s.document_id = d.id AND s.account_id = ?
    WHERE d.deleted_at IS NULL AND (s.document_id IS NULL OR d.sync_state = 'pending')
  ''',
                [accountId],
              )
              .first['n']
          as int;

  String relPath(String abs) => _rel(abs);
}
