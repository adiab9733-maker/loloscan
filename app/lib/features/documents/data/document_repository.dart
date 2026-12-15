import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../core/ocr/ocr_models.dart';
import '../../../core/text/arabic_normalizer.dart';
import '../../../core/vision/enhancement.dart';
import '../domain/models.dart';
import 'library_database.dart';

/// All local document-management operations. Synchronous SQLite calls are
/// cheap (sub-millisecond for indexed queries) and the API is paginated so
/// libraries with thousands of documents stay fast.
class DocumentRepository {
  DocumentRepository(this._ldb, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final LibraryDatabase _ldb;
  final DateTime Function() _now;
  static const _uuid = Uuid();

  int get _ts => _now().millisecondsSinceEpoch;

  // ---------------------------------------------------------------- folders

  Folder createFolder(String name, {String? parentId, int? color}) {
    final id = _uuid.v4();
    final t = _ts;
    _ldb.db.execute(
      'INSERT INTO folders(id, parent_id, name, color, created_at, updated_at) VALUES (?,?,?,?,?,?)',
      [id, parentId, name.trim(), color, t, t],
    );
    return Folder(id: id, name: name.trim(), parentId: parentId, color: color, createdAt: _now());
  }

  List<Folder> folders({String? parentId}) => _ldb.db
      .select(
        'SELECT * FROM folders WHERE deleted_at IS NULL AND parent_id IS ? ORDER BY name COLLATE NOCASE',
        [parentId],
      )
      .map((r) => Folder(
            id: r['id'] as String,
            name: r['name'] as String,
            parentId: r['parent_id'] as String?,
            color: r['color'] as int?,
            locked: r['locked'] == 1,
            createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
          ))
      .toList();

  void renameFolder(String id, String name) =>
      _ldb.db.execute('UPDATE folders SET name=?, updated_at=? WHERE id=?', [name.trim(), _ts, id]);

  void setFolderLocked(String id, bool locked) =>
      _ldb.db.execute('UPDATE folders SET locked=?, updated_at=? WHERE id=?', [locked ? 1 : 0, _ts, id]);

  // -------------------------------------------------------------- documents

  Document createDocument({
    required String title,
    DocumentKind kind = DocumentKind.scan,
    String? folderId,
    String? scanMode,
    String? sourcePdfPath,
  }) {
    final id = _uuid.v4();
    final t = _ts;
    _ldb.db.execute(
      'INSERT INTO documents(id, folder_id, title, kind, scan_mode, source_pdf_path, created_at, updated_at) '
      'VALUES (?,?,?,?,?,?,?,?)',
      [id, folderId, title, kind.name, scanMode, sourcePdfPath, t, t],
    );
    _index(id, null, title, '');
    return get(id)!;
  }

  static const _docSelect = '''
    SELECT d.*,
      (SELECT COUNT(*) FROM pages p WHERE p.document_id = d.id) AS page_count,
      (SELECT p.thumb_path FROM pages p WHERE p.document_id = d.id ORDER BY p.position LIMIT 1) AS cover_thumb
    FROM documents d
  ''';

  Document? get(String id) {
    final rows = _ldb.db.select('$_docSelect WHERE d.id = ?', [id]);
    if (rows.isEmpty) return null;
    return Document.fromRow(rows.first, tags: tagsOf(id));
  }

  /// Paginated listing. [folderId] null + [allFolders] true lists everything.
  List<Document> list({
    String? folderId,
    bool allFolders = true,
    bool favoritesOnly = false,
    bool includeArchived = false,
    bool trash = false,
    String? tag,
    SortBy sort = SortBy.updated,
    bool descending = true,
    int limit = 50,
    int offset = 0,
  }) {
    final where = <String>[trash ? 'd.deleted_at IS NOT NULL' : 'd.deleted_at IS NULL'];
    final args = <Object?>[];
    if (!allFolders) {
      where.add('d.folder_id IS ?');
      args.add(folderId);
    }
    if (favoritesOnly) where.add('d.favorite = 1');
    if (!includeArchived && !trash) where.add('d.archived = 0');
    if (tag != null) {
      where.add('d.id IN (SELECT dt.document_id FROM document_tags dt JOIN tags t ON t.id = dt.tag_id WHERE t.name = ?)');
      args.add(tag);
    }
    final order = switch (sort) {
      SortBy.updated => 'd.updated_at',
      SortBy.created => 'd.created_at',
      SortBy.name => 'd.title COLLATE NOCASE',
      SortBy.size => 'd.size_bytes',
    };
    final rows = _ldb.db.select(
      '$_docSelect WHERE ${where.join(' AND ')} ORDER BY $order ${descending ? 'DESC' : 'ASC'} LIMIT ? OFFSET ?',
      [...args, limit, offset],
    );
    return rows.map((r) => Document.fromRow(r, tags: tagsOf(r['id'] as String))).toList();
  }

  List<Document> recent({int limit = 10}) => list(limit: limit);

  /// The untouched PDF kept for an imported PDF document.
  String? sourcePdfPath(String id) {
    final r = _ldb.db.select('SELECT source_pdf_path FROM documents WHERE id = ?', [id]);
    return r.isEmpty ? null : r.first['source_pdf_path'] as String?;
  }

  void rename(String id, String title) {
    _touch(id, 'title = ?', [title.trim()]);
    _ldb.db.execute('UPDATE search_index SET title = ? WHERE document_id = ?',
        [ArabicNormalizer.normalize(title.trim()), id]);
  }

  void setFavorite(String id, bool v) => _touch(id, 'favorite = ?', [v ? 1 : 0]);
  void setArchived(String id, bool v) => _touch(id, 'archived = ?', [v ? 1 : 0]);
  void move(String id, String? folderId) => _touch(id, 'folder_id = ?', [folderId]);

  /// Soft delete into the recycle bin.
  void trash(Iterable<String> ids) {
    for (final id in ids) {
      _touch(id, 'deleted_at = ?', [_ts]);
    }
  }

  void restore(Iterable<String> ids) {
    for (final id in ids) {
      _touch(id, 'deleted_at = NULL', const []);
    }
  }

  /// Returns file paths the caller must delete from disk.
  List<String> deletePermanently(Iterable<String> ids) {
    final paths = <String>[];
    for (final id in ids) {
      for (final p in pages(id)) {
        paths.addAll([p.originalPath, if (p.renderedPath != null) p.renderedPath!, if (p.thumbPath != null) p.thumbPath!]);
      }
      _ldb.db.execute('DELETE FROM search_index WHERE document_id = ?', [id]);
      _ldb.db.execute('DELETE FROM documents WHERE id = ?', [id]);
    }
    return paths;
  }

  /// Empties trash items older than [olderThan] (default 30 days).
  List<String> purgeTrash({Duration olderThan = const Duration(days: 30)}) {
    final cutoff = _ts - olderThan.inMilliseconds;
    final ids = _ldb.db
        .select('SELECT id FROM documents WHERE deleted_at IS NOT NULL AND deleted_at < ?', [cutoff])
        .map((r) => r['id'] as String)
        .toList();
    return deletePermanently(ids);
  }

  /// Copies metadata and page rows; caller copies files and passes a path map.
  Document duplicate(String id, {required String Function(String path) copyFile}) {
    final src = get(id)!;
    final copy = createDocument(
        title: '${src.title} (copy)', kind: src.kind, folderId: src.folderId, scanMode: src.scanMode);
    for (final p in pages(id)) {
      addPage(copy.id,
          originalPath: copyFile(p.originalPath),
          recipe: p.recipe,
          renderedPath: p.renderedPath == null ? null : copyFile(p.renderedPath!),
          thumbPath: p.thumbPath == null ? null : copyFile(p.thumbPath!),
          width: p.width,
          height: p.height);
    }
    for (final t in src.tags) {
      addTag(copy.id, t);
    }
    return get(copy.id)!;
  }

  void _touch(String id, String set, List<Object?> args) => _ldb.db.execute(
      'UPDATE documents SET $set, updated_at = ?, version = version + 1, '
      "sync_state = CASE sync_state WHEN 'local' THEN 'local' ELSE 'pending' END WHERE id = ?",
      [...args, _ts, id]);

  // ------------------------------------------------------------------ pages

  List<DocPage> pages(String documentId) => _ldb.db
      .select('SELECT * FROM pages WHERE document_id = ? ORDER BY position', [documentId])
      .map(DocPage.fromRow)
      .toList();

  DocPage addPage(
    String documentId, {
    required String originalPath,
    EditRecipe recipe = const EditRecipe(),
    String? renderedPath,
    String? thumbPath,
    int? width,
    int? height,
    int? position,
  }) {
    final id = _uuid.v4();
    final t = _ts;
    final pos = position ??
        (_ldb.db.select('SELECT COALESCE(MAX(position) + 1, 0) AS n FROM pages WHERE document_id = ?',
            [documentId]).first['n'] as int);
    if (position != null) {
      _ldb.db.execute('UPDATE pages SET position = position + 1 WHERE document_id = ? AND position >= ?',
          [documentId, position]);
    }
    _ldb.db.execute(
      'INSERT INTO pages(id, document_id, position, original_path, rendered_path, thumb_path, recipe_json, '
      'width, height, created_at, updated_at) VALUES (?,?,?,?,?,?,?,?,?,?,?)',
      [id, documentId, pos, originalPath, renderedPath, thumbPath, jsonEncode(recipe.toJson()), width, height, t, t],
    );
    _touch(documentId, 'size_bytes = size_bytes', const []);
    return pages(documentId).firstWhere((p) => p.id == id);
  }

  void updatePage(String pageId, {EditRecipe? recipe, String? renderedPath, String? thumbPath, int? width, int? height}) {
    final sets = <String>[], args = <Object?>[];
    if (recipe != null) {
      sets.add('recipe_json = ?');
      args.add(jsonEncode(recipe.toJson()));
    }
    if (renderedPath != null) {
      sets.add('rendered_path = ?');
      args.add(renderedPath);
    }
    if (thumbPath != null) {
      sets.add('thumb_path = ?');
      args.add(thumbPath);
    }
    if (width != null) {
      sets.add('width = ?');
      args.add(width);
    }
    if (height != null) {
      sets.add('height = ?');
      args.add(height);
    }
    if (sets.isEmpty) return;
    _ldb.db.execute('UPDATE pages SET ${sets.join(', ')}, updated_at = ? WHERE id = ?', [...args, _ts, pageId]);
  }

  /// Reorders pages to match [pageIds].
  void reorderPages(String documentId, List<String> pageIds) {
    final stmt = _ldb.db.prepare('UPDATE pages SET position = ? WHERE id = ? AND document_id = ?');
    try {
      _ldb.db.execute('BEGIN');
      for (var i = 0; i < pageIds.length; i++) {
        stmt.execute([i, pageIds[i], documentId]);
      }
      _ldb.db.execute('COMMIT');
    } catch (_) {
      _ldb.db.execute('ROLLBACK');
      rethrow;
    } finally {
      stmt.close();
    }
    _touch(documentId, 'size_bytes = size_bytes', const []);
  }

  /// Returns the removed page's files for the caller to delete.
  List<String> deletePage(String pageId) {
    final rows = _ldb.db.select('SELECT * FROM pages WHERE id = ?', [pageId]);
    if (rows.isEmpty) return const [];
    final p = DocPage.fromRow(rows.first);
    _ldb.db.execute('DELETE FROM pages WHERE id = ?', [pageId]);
    _ldb.db.execute('UPDATE pages SET position = position - 1 WHERE document_id = ? AND position > ?',
        [p.documentId, p.position]);
    _ldb.db.execute('DELETE FROM search_index WHERE page_id = ?', [pageId]);
    _touch(p.documentId, 'size_bytes = size_bytes', const []);
    return [p.originalPath, if (p.renderedPath != null) p.renderedPath!, if (p.thumbPath != null) p.thumbPath!];
  }

  void setSize(String documentId, int bytes) => _touch(documentId, 'size_bytes = ?', [bytes]);

  // -------------------------------------------------------------------- OCR

  void saveOcr(String pageId, OcrPageResult r) {
    final row = _ldb.db.select('SELECT document_id FROM pages WHERE id = ?', [pageId]);
    if (row.isEmpty) return;
    final docId = row.first['document_id'] as String;
    _ldb.db.execute('UPDATE pages SET ocr_json = ?, ocr_engine = ?, updated_at = ? WHERE id = ?',
        [jsonEncode(r.toJson()), r.engine, _ts, pageId]);
    _ldb.db.execute('DELETE FROM search_index WHERE page_id = ?', [pageId]);
    _index(docId, pageId, get(docId)!.title, r.text);
  }

  void _index(String docId, String? pageId, String title, String body) => _ldb.db.execute(
      'INSERT INTO search_index(document_id, page_id, title, body) VALUES (?,?,?,?)',
      [docId, pageId, ArabicNormalizer.normalize(title), ArabicNormalizer.normalize(body)]);

  /// Full-text search over titles and OCR text. Each term is matched as a
  /// prefix so partial words find results while typing.
  List<SearchHit> search(String query, {int limit = 50}) {
    final terms = ArabicNormalizer.normalize(query)
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .map((t) => '"${t.replaceAll('"', '""')}"*')
        .join(' ');
    if (terms.isEmpty) return const [];
    final rows = _ldb.db.select('''
      SELECT s.document_id, s.page_id, d.title,
             snippet(search_index, 3, '[', ']', '…', 12) AS snip
      FROM search_index s JOIN documents d ON d.id = s.document_id
      WHERE search_index MATCH ? AND d.deleted_at IS NULL
      ORDER BY bm25(search_index) LIMIT ?
    ''', [terms, limit]);
    final seen = <String>{};
    return [
      for (final r in rows)
        if (seen.add('${r['document_id']}:${r['page_id']}'))
          SearchHit(
            documentId: r['document_id'] as String,
            pageId: r['page_id'] as String?,
            title: r['title'] as String,
            snippet: r['snip'] as String? ?? '',
          ),
    ];
  }

  // ------------------------------------------------------------------- tags

  void addTag(String documentId, String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    _ldb.db.execute('INSERT OR IGNORE INTO tags(id, name) VALUES (?, ?)', [_uuid.v4(), n]);
    final tagId = _ldb.db.select('SELECT id FROM tags WHERE name = ?', [n]).first['id'];
    _ldb.db.execute('INSERT OR IGNORE INTO document_tags(document_id, tag_id) VALUES (?, ?)', [documentId, tagId]);
  }

  void removeTag(String documentId, String name) => _ldb.db.execute(
      'DELETE FROM document_tags WHERE document_id = ? AND tag_id = (SELECT id FROM tags WHERE name = ?)',
      [documentId, name]);

  List<String> tagsOf(String documentId) => _ldb.db
      .select(
          'SELECT t.name FROM tags t JOIN document_tags dt ON dt.tag_id = t.id WHERE dt.document_id = ? ORDER BY t.name',
          [documentId])
      .map((r) => r['name'] as String)
      .toList();

  List<String> allTags() =>
      _ldb.db.select('SELECT name FROM tags ORDER BY name COLLATE NOCASE').map((r) => r['name'] as String).toList();

  // ------------------------------------------------------ duplicates, stats

  void setContentHash(String documentId, String hash) =>
      _ldb.db.execute('UPDATE documents SET content_hash = ? WHERE id = ?', [hash, documentId]);

  /// Groups of document ids sharing the same content hash.
  List<List<String>> duplicateGroups() {
    final rows = _ldb.db.select('''
      SELECT content_hash, group_concat(id) AS ids FROM documents
      WHERE content_hash IS NOT NULL AND deleted_at IS NULL
      GROUP BY content_hash HAVING COUNT(*) > 1
    ''');
    return rows.map((r) => (r['ids'] as String).split(',')).toList();
  }

  StorageStats stats() {
    final r = _ldb.db.select('''
      SELECT
        (SELECT COUNT(*) FROM documents WHERE deleted_at IS NULL) AS docs,
        (SELECT COUNT(*) FROM pages p JOIN documents d ON d.id = p.document_id WHERE d.deleted_at IS NULL) AS pages,
        (SELECT COALESCE(SUM(size_bytes), 0) FROM documents) AS bytes,
        (SELECT COUNT(*) FROM documents WHERE deleted_at IS NOT NULL) AS trash
    ''').first;
    return StorageStats(
      documents: r['docs'] as int,
      pages: r['pages'] as int,
      bytes: r['bytes'] as int,
      inTrash: r['trash'] as int,
    );
  }

  // --------------------------------------------------------------- versions

  void snapshot(String documentId) {
    final d = get(documentId)!;
    final ps = pages(documentId);
    _ldb.db.execute(
      'INSERT INTO document_versions(id, document_id, version, snapshot_json, created_at) VALUES (?,?,?,?,?)',
      [
        _uuid.v4(),
        documentId,
        d.version,
        jsonEncode({
          'title': d.title,
          'pages': [
            for (final p in ps) {'original': p.originalPath, 'recipe': p.recipe.toJson()},
          ],
        }),
        _ts,
      ],
    );
  }

  List<(int, DateTime)> versions(String documentId) => _ldb.db
      .select('SELECT version, created_at FROM document_versions WHERE document_id = ? ORDER BY version DESC',
          [documentId])
      .map((r) => (r['version'] as int, DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int)))
      .toList();

  // --------------------------------------------------- interrupted sessions

  void saveScanSession(String id, String mode, Map<String, dynamic> state) => _ldb.db.execute(
      'INSERT OR REPLACE INTO scan_sessions(id, mode, state_json, updated_at) VALUES (?,?,?,?)',
      [id, mode, jsonEncode(state), _ts]);

  Map<String, dynamic>? pendingScanSession() {
    final r = _ldb.db.select('SELECT * FROM scan_sessions ORDER BY updated_at DESC LIMIT 1');
    if (r.isEmpty) return null;
    return {
      'id': r.first['id'],
      'mode': r.first['mode'],
      ...jsonDecode(r.first['state_json'] as String) as Map<String, dynamic>,
    };
  }

  /// Every stored text that can point at a file in app storage: page files,
  /// imported PDFs, version snapshots and unsaved scan sessions. Used by the
  /// orphan cleanup, which keeps any file whose name appears here.
  Iterable<String> fileReferences() sync* {
    for (final r in _ldb.db.select('SELECT original_path, rendered_path, thumb_path FROM pages')) {
      for (final v in r.values) {
        if (v is String) yield v;
      }
    }
    for (final r in _ldb.db.select('SELECT source_pdf_path FROM documents WHERE source_pdf_path IS NOT NULL')) {
      yield r['source_pdf_path'] as String;
    }
    for (final r in _ldb.db.select('SELECT snapshot_json FROM document_versions')) {
      yield r['snapshot_json'] as String;
    }
    for (final r in _ldb.db.select('SELECT state_json FROM scan_sessions')) {
      yield r['state_json'] as String;
    }
  }

  void clearScanSession(String id) => _ldb.db.execute('DELETE FROM scan_sessions WHERE id = ?', [id]);

  // ---------------------------------------------------------------- QR log

  void logQr(String format, String value) => _ldb.db.execute(
      'INSERT INTO qr_history(id, format, value, created_at) VALUES (?,?,?,?)', [_uuid.v4(), format, value, _ts]);

  List<(String, String, DateTime)> qrHistory({int limit = 100}) => _ldb.db
      .select('SELECT * FROM qr_history ORDER BY created_at DESC LIMIT ?', [limit])
      .map((r) => (
            r['format'] as String,
            r['value'] as String,
            DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
          ))
      .toList();
}
