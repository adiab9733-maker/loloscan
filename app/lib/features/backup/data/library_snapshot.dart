import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/backup/backup_archive.dart';
import '../../../core/migration/hashing.dart';
import '../../../core/text/arabic_normalizer.dart';
import '../../documents/data/library_database.dart';

class BackupOptions {
  const BackupOptions({
    this.documentIds,
    this.folderIds,
    this.includeRendered = true,
    this.includeSignatures = false,
    this.preferences = const {},
    this.password,
  });

  /// null = every document (full backup).
  final Set<String>? documentIds;

  /// Back up everything inside these folders (and their sub-folders).
  final Set<String>? folderIds;
  final bool includeRendered;

  /// Signatures are personal; only stored when the archive is encrypted.
  final bool includeSignatures;
  final Map<String, Object?> preferences;
  final String? password;

  bool get selective => documentIds != null || folderIds != null;
}

class BackupResult {
  const BackupResult(this.header, this.file);
  final BackupHeader header;
  final File file;
}

enum ConflictPolicy { keepBoth, skip, replace }

class RestoreOptions {
  const RestoreOptions({this.documentIds, this.policy = ConflictPolicy.keepBoth, this.confirmedReplace = false});
  final Set<String>? documentIds;
  final ConflictPolicy policy;

  /// [ConflictPolicy.replace] only runs when the user explicitly confirmed it.
  /// Even then the local version goes to the recycle bin, never deleted.
  final bool confirmedReplace;
}

class RestoreReport {
  int restored = 0;
  int duplicates = 0;
  int keptBoth = 0;
  int replaced = 0;
  int skipped = 0;
  final damaged = <String>[];
  Map<String, Object?> preferences = {};
}

/// Entry in a backup listing, shown for selective restore.
class BackupDocumentEntry {
  const BackupDocumentEntry(this.id, this.title, this.pages, this.folderId);
  final String id;
  final String title;
  final int pages;
  final String? folderId;
}

/// Builds and restores `.loloscanbackup` archives from the live library.
/// File paths in the database are absolute; in the archive they are
/// relative to the storage root, so a backup restores on any device.
class LibrarySnapshot {
  LibrarySnapshot(this._ldb, this.root, {required this.appVersion});

  final LibraryDatabase _ldb;
  final Directory root;
  final String appVersion;
  static const _uuid = Uuid();

  List<Map<String, Object?>> _rows(String sql, [List<Object?> args = const []]) =>
      _ldb.db.select(sql, args).map((r) => {for (final k in r.keys) k: r[k]}).toList();

  Set<String> _folderTree(Set<String> roots) {
    final out = <String>{...roots};
    var frontier = roots;
    while (frontier.isNotEmpty) {
      final next = <String>{};
      for (final id in frontier) {
        for (final r in _ldb.db.select('SELECT id FROM folders WHERE parent_id = ?', [id])) {
          if (out.add(r['id'] as String)) next.add(r['id'] as String);
        }
      }
      frontier = next;
    }
    return out;
  }

  String? _rel(String? abs) {
    if (abs == null) return null;
    if (!p.isWithin(root.path, abs)) return null;
    return p.relative(abs, from: root.path).replaceAll('\\', '/');
  }

  // ------------------------------------------------------------------ backup

  /// The library index (paths relative to the storage root) and the set of
  /// files it references. Shared by archive backups, cloud backups and sync.
  (Map<String, dynamic>, Set<String>) collect(BackupOptions o) {
    var docs = _rows('SELECT * FROM documents WHERE deleted_at IS NULL');
    if (o.selective) {
      final folders = o.folderIds == null ? <String>{} : _folderTree(o.folderIds!);
      docs = docs
          .where((d) => (o.documentIds?.contains(d['id']) ?? false) || folders.contains(d['folder_id']))
          .toList();
    }
    final docIds = docs.map((d) => d['id'] as String).toSet();
    final pages = _rows('SELECT * FROM pages ORDER BY document_id, position')
        .where((r) => docIds.contains(r['document_id']))
        .toList();
    final folders = _rows('SELECT * FROM folders WHERE deleted_at IS NULL');
    final docTags = _rows('SELECT * FROM document_tags').where((r) => docIds.contains(r['document_id'])).toList();
    final tagIds = docTags.map((r) => r['tag_id']).toSet();
    final tags = _rows('SELECT * FROM tags').where((r) => tagIds.contains(r['id'])).toList();
    final hashes = _rows('SELECT * FROM file_hashes').where((r) => docIds.contains(r['document_id'])).toList();

    final files = <String>{};
    for (final d in docs) {
      final rel = _rel(d['source_pdf_path'] as String?);
      d['source_pdf_path'] = rel;
      if (rel != null) files.add(rel);
    }
    for (final pg in pages) {
      for (final k in ['original_path', 'rendered_path', 'thumb_path']) {
        if (!o.includeRendered && k != 'original_path') {
          pg[k] = null;
          continue;
        }
        final rel = _rel(pg[k] as String?);
        pg[k] = rel;
        if (rel != null) files.add(rel);
      }
    }
    if (o.includeSignatures && (o.password?.isNotEmpty ?? false)) {
      final sig = Directory(p.join(root.path, 'signatures'));
      if (sig.existsSync()) {
        for (final f in sig.listSync(recursive: true).whereType<File>()) {
          files.add(_rel(f.path)!);
        }
      }
    }

    final library = {
      'schema': LibraryDatabase.schemaVersion,
      'folders': folders,
      'documents': docs,
      'pages': pages,
      'tags': tags,
      'document_tags': docTags,
      'file_hashes': hashes,
    };

    return (library, files);
  }

  Future<BackupResult> backup(File dest, BackupOptions o, {void Function(int done, int total)? onProgress}) async {
    final (library, files) = collect(o);
    final docs = (library['documents'] as List);
    final pages = (library['pages'] as List);
    final folders = (library['folders'] as List);
    final work = Directory(p.join(root.path, 'tmp', 'backup_${_uuid.v4()}'))..createSync(recursive: true);
    try {
      final zipFile = File(p.join(work.path, 'payload.zip'));
      final enc = ZipFileEncoder()..create(zipFile.path, level: 0); // pages are already compressed
      final manifestFiles = <Map<String, Object?>>[];
      var i = 0;
      var bytes = 0;
      for (final rel in files) {
        final f = File(p.join(root.path, rel));
        onProgress?.call(i++, files.length);
        if (!f.existsSync()) continue;
        final size = f.lengthSync();
        bytes += size;
        manifestFiles.add({'path': 'files/$rel', 'sha256': await sha256OfFile(f.path), 'size': size});
        await enc.addFile(f, 'files/$rel');
      }
      final libJson = utf8.encode(jsonEncode(library));
      enc.addArchiveFile(ArchiveFile.bytes('library.json', libJson));
      final summary = {
        'documents': docs.length,
        'pages': pages.length,
        'folders': folders.length,
        'bytes': bytes,
        'scope': o.selective ? 'selective' : 'full',
        'signatures': o.includeSignatures && (o.password?.isNotEmpty ?? false),
      };
      final manifest = {
        'format': BackupHeader.currentFormat,
        'appVersion': appVersion,
        'created': DateTime.now().toUtc().toIso8601String(),
        'summary': summary,
        'library': {'path': 'library.json', 'sha256': sha256OfBytes(libJson)},
        'files': manifestFiles,
        'preferences': o.preferences,
      };
      enc.addArchiveFile(ArchiveFile.bytes('manifest.json', utf8.encode(jsonEncode(manifest))));
      await enc.close();
      onProgress?.call(files.length, files.length);
      final header = await BackupArchive.write(
        payload: zipFile,
        dest: dest,
        appVersion: appVersion,
        summary: summary,
        password: o.password,
      );
      return BackupResult(header, dest);
    } finally {
      work.deleteSync(recursive: true);
    }
  }

  // ----------------------------------------------------------------- verify

  /// Decrypts, unpacks and checks every file checksum. Returns the unpacked
  /// folder (caller deletes it) and the list of damaged entries.
  Future<(Directory, Map<String, dynamic>, List<String>)> _open(File archive, String? password) async {
    final work = Directory(p.join(root.path, 'tmp', 'restore_${_uuid.v4()}'))..createSync(recursive: true);
    try {
      final zip = File(p.join(work.path, 'payload.zip'));
      await BackupArchive.extractPayload(archive, zip, password: password);
      final out = Directory(p.join(work.path, 'x'))..createSync();
      final input = InputFileStream(zip.path);
      try {
        for (final e in ZipDecoder().decodeStream(input)) {
          if (!e.isFile) continue;
          final name = p.normalize(e.name);
          if (p.isAbsolute(name) || name.split('/').contains('..')) continue;
          final target = File(p.join(out.path, name))..parent.createSync(recursive: true);
          final os = OutputFileStream(target.path);
          e.writeContent(os);
          await os.close();
        }
      } finally {
        await input.close();
      }
      await zip.delete();
      final manifestFile = File(p.join(out.path, 'manifest.json'));
      if (!manifestFile.existsSync()) throw const BackupFormatError('manifest missing');
      final manifest = jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
      final damaged = <String>[];
      final lib = manifest['library'] as Map<String, dynamic>;
      final libFile = File(p.join(out.path, lib['path'] as String));
      if (!libFile.existsSync() || await sha256OfFile(libFile.path) != lib['sha256']) {
        throw const BackupFormatError('library index damaged');
      }
      for (final f in (manifest['files'] as List).cast<Map<String, dynamic>>()) {
        final file = File(p.join(out.path, f['path'] as String));
        if (!file.existsSync() || await sha256OfFile(file.path) != f['sha256']) damaged.add(f['path'] as String);
      }
      return (work, manifest, damaged);
    } catch (_) {
      if (work.existsSync()) work.deleteSync(recursive: true);
      rethrow;
    }
  }

  /// Full integrity check, as run after every backup and before restore.
  Future<List<String>> verify(File archive, {String? password}) async {
    final (work, _, damaged) = await _open(archive, password);
    work.deleteSync(recursive: true);
    return damaged;
  }

  Future<List<BackupDocumentEntry>> listDocuments(File archive, {String? password}) async {
    final (work, _, _) = await _open(archive, password);
    try {
      final lib = jsonDecode(File(p.join(work.path, 'x', 'library.json')).readAsStringSync()) as Map<String, dynamic>;
      final pages = (lib['pages'] as List).cast<Map<String, dynamic>>();
      return [
        for (final d in (lib['documents'] as List).cast<Map<String, dynamic>>())
          BackupDocumentEntry(
            d['id'] as String,
            d['title'] as String,
            pages.where((x) => x['document_id'] == d['id']).length,
            d['folder_id'] as String?,
          ),
      ];
    } finally {
      work.deleteSync(recursive: true);
    }
  }

  // ----------------------------------------------------------------- restore

  Future<RestoreReport> restore(
    File archive,
    RestoreOptions o, {
    String? password,
    void Function(int, int)? onProgress,
  }) async {
    final (work, manifest, damaged) = await _open(archive, password);
    final report = RestoreReport()..damaged.addAll(damaged);
    report.preferences = (manifest['preferences'] as Map?)?.cast<String, Object?>() ?? {};
    try {
      final lib = jsonDecode(File(p.join(work.path, 'x', 'library.json')).readAsStringSync()) as Map<String, dynamic>;
      await restoreFromFolder(p.join(work.path, 'x'), lib, o, report, onProgress: onProgress);
      return report;
    } finally {
      work.deleteSync(recursive: true);
    }
  }

  /// Restores from an unpacked backup: `[x]/files/<relative path>` holds the
  /// files that [lib] (library.json) references. Used for archives and for
  /// cloud snapshots alike.
  Future<void> restoreFromFolder(
    String x,
    Map<String, dynamic> lib,
    RestoreOptions o,
    RestoreReport report, {
    void Function(int, int)? onProgress,
  }) async {
    final damaged = report.damaged;
    List<Map<String, dynamic>> list(String k) => (lib[k] as List? ?? const []).cast<Map<String, dynamic>>();
    final db = _ldb.db;

    // Folders: reuse by id, otherwise create with the same id so the
    // hierarchy is identical to the source device.
    final folders = list('folders');
    final pending = [...folders];
    var guard = 0;
    while (pending.isNotEmpty && guard++ < 1000) {
      for (final f in [...pending]) {
        final parent = f['parent_id'] as String?;
        final parentReady = parent == null || db.select('SELECT 1 FROM folders WHERE id = ?', [parent]).isNotEmpty;
        if (!parentReady) continue;
        db.execute(
          'INSERT OR IGNORE INTO folders(id, parent_id, name, color, locked, created_at, updated_at) VALUES (?,?,?,?,?,?,?)',
          [f['id'], parent, f['name'], f['color'], f['locked'] ?? 0, f['created_at'], f['updated_at']],
        );
        pending.remove(f);
      }
    }

    final pages = list('pages');
    final tags = {for (final t in list('tags')) t['id']: t['name']};
    final docTags = list('document_tags');
    final hashes = list('file_hashes');
    final docs = list('documents').where((d) => o.documentIds?.contains(d['id']) ?? true).toList();
    var n = 0;
    for (final d in docs) {
      onProgress?.call(n++, docs.length);
      final srcId = d['id'] as String;
      final docPages = pages.where((pg) => pg['document_id'] == srcId).toList();
      final missing = docPages.any((pg) => damaged.contains('files/${pg['original_path']}'));
      if (missing) {
        report.skipped++;
        continue;
      }
      final existing = db.select('SELECT id, content_hash, deleted_at FROM documents WHERE id = ?', [srcId]);
      final sameContent =
          d['content_hash'] != null &&
          db.select('SELECT 1 FROM documents WHERE content_hash = ? AND deleted_at IS NULL', [
            d['content_hash'],
          ]).isNotEmpty;
      var newId = srcId;
      if (sameContent) {
        report.duplicates++;
        continue;
      }
      if (existing.isNotEmpty) {
        switch (o.policy) {
          case ConflictPolicy.skip:
            report.skipped++;
            continue;
          case ConflictPolicy.replace when o.confirmedReplace:
            // Local version goes to the recycle bin under a new id.
            final keepId = _uuid.v4();
            _reassign(srcId, keepId);
            db.execute('UPDATE documents SET deleted_at = ? WHERE id = ?', [
              DateTime.now().millisecondsSinceEpoch,
              keepId,
            ]);
            report.replaced++;
          case _:
            newId = _uuid.v4();
            d['title'] = '${d['title']} (restored)';
            report.keptBoth++;
        }
      }
      await _insertDocument(d, newId, docPages, x, docTags, tags, hashes);
      report.restored++;
    }
    onProgress?.call(docs.length, docs.length);
  }

  void _reassign(String from, String to) {
    final db = _ldb.db;
    db.execute('PRAGMA defer_foreign_keys = ON');
    db.execute('BEGIN');
    try {
      db.execute(
        'INSERT INTO documents SELECT ? AS id, folder_id, title, kind, scan_mode, favorite, archived, source_pdf_path, '
        'size_bytes, content_hash, version, sync_state, remote_id, created_at, updated_at, deleted_at, category, '
        'source_app, source_name, original_created_at, original_modified_at, offline FROM documents WHERE id = ?',
        [to, from],
      );
      for (final t in ['pages', 'document_tags', 'document_versions', 'file_hashes']) {
        db.execute('UPDATE $t SET document_id = ? WHERE document_id = ?', [to, from]);
      }
      db.execute('UPDATE search_index SET document_id = ? WHERE document_id = ?', [to, from]);
      db.execute('DELETE FROM documents WHERE id = ?', [from]);
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  String? _place(String? rel, String x) {
    if (rel == null) return null;
    final src = File(p.join(x, 'files', rel));
    if (!src.existsSync()) return null;
    // New file name so nothing already on the device is overwritten.
    final dir = p.dirname(rel);
    final dest = p.join(root.path, dir, '${_uuid.v4()}${p.extension(rel)}');
    Directory(p.dirname(dest)).createSync(recursive: true);
    src.copySync(dest);
    return dest;
  }

  Future<void> _insertDocument(
    Map<String, dynamic> d,
    String id,
    List<Map<String, dynamic>> docPages,
    String x,
    List<Map<String, dynamic>> docTags,
    Map<Object?, Object?> tags,
    List<Map<String, dynamic>> hashes,
  ) async {
    final db = _ldb.db;
    final folderOk =
        d['folder_id'] == null || db.select('SELECT 1 FROM folders WHERE id = ?', [d['folder_id']]).isNotEmpty;
    db.execute('BEGIN');
    try {
      db.execute(
        'INSERT INTO documents(id, folder_id, title, kind, scan_mode, favorite, archived, source_pdf_path, size_bytes, '
        'content_hash, version, sync_state, created_at, updated_at, category, source_app, source_name, '
        'original_created_at, original_modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
        [
          id,
          folderOk ? d['folder_id'] : null,
          d['title'],
          d['kind'],
          d['scan_mode'],
          d['favorite'] ?? 0,
          d['archived'] ?? 0,
          _place(d['source_pdf_path'] as String?, x),
          d['size_bytes'] ?? 0,
          d['content_hash'],
          d['version'] ?? 1,
          'local',
          d['created_at'],
          d['updated_at'],
          d['category'],
          d['source_app'],
          d['source_name'],
          d['original_created_at'],
          d['original_modified_at'],
        ],
      );
      db.execute('INSERT INTO search_index(document_id, page_id, title, body) VALUES (?,?,?,?)', [
        id,
        null,
        ArabicNormalizer.normalize(d['title'] as String),
        '',
      ]);
      for (final pg in docPages) {
        final pid = _uuid.v4();
        db.execute(
          'INSERT INTO pages(id, document_id, position, original_path, rendered_path, thumb_path, recipe_json, width, '
          'height, ocr_json, ocr_engine, created_at, updated_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)',
          [
            pid,
            id,
            pg['position'],
            _place(pg['original_path'] as String?, x),
            _place(pg['rendered_path'] as String?, x),
            _place(pg['thumb_path'] as String?, x),
            pg['recipe_json'],
            pg['width'],
            pg['height'],
            pg['ocr_json'],
            pg['ocr_engine'],
            pg['created_at'],
            pg['updated_at'],
          ],
        );
        final ocr = pg['ocr_json'] as String?;
        if (ocr != null) {
          final text = _ocrText(ocr);
          db.execute('INSERT INTO search_index(document_id, page_id, title, body) VALUES (?,?,?,?)', [
            id,
            pid,
            ArabicNormalizer.normalize(d['title'] as String),
            ArabicNormalizer.normalize(text),
          ]);
        }
      }
      for (final dt in docTags.where((r) => r['document_id'] == d['id'])) {
        final name = tags[dt['tag_id']];
        if (name == null) continue;
        db.execute('INSERT OR IGNORE INTO tags(id, name) VALUES (?, ?)', [_uuid.v4(), name]);
        db.execute('INSERT OR IGNORE INTO document_tags(document_id, tag_id) SELECT ?, id FROM tags WHERE name = ?', [
          id,
          name,
        ]);
      }
      for (final h in hashes.where((r) => r['document_id'] == d['id'])) {
        db.execute('INSERT OR IGNORE INTO file_hashes(sha256, document_id) VALUES (?, ?)', [h['sha256'], id]);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  static String _ocrText(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    return [
      for (final b in (j['blocks'] as List? ?? const []))
        for (final l in ((b as Map)['lines'] as List? ?? const [])) (l as Map)['text'] as String,
    ].join('\n');
  }
}
