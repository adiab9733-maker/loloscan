import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../core/migration/file_kind.dart';
import '../../../core/migration/import_plan.dart';
import '../../documents/data/library_database.dart';

enum JobStatus { planned, running, paused, completed, cancelled, failed }

enum ItemStatus { pending, imported, duplicate, skipped, failed }

enum DuplicatePolicy { skip, keepBoth }

class MigrationOptions {
  const MigrationOptions({
    this.destinationFolderId,
    this.preserveHierarchy = true,
    this.groupImagesByFolder = false,
    this.duplicatePolicy = DuplicatePolicy.skip,
  });

  final String? destinationFolderId;
  final bool preserveHierarchy;
  final bool groupImagesByFolder;
  final DuplicatePolicy duplicatePolicy;

  Map<String, dynamic> toJson() => {
        'destinationFolderId': destinationFolderId,
        'preserveHierarchy': preserveHierarchy,
        'groupImagesByFolder': groupImagesByFolder,
        'duplicatePolicy': duplicatePolicy.name,
      };

  factory MigrationOptions.fromJson(Map<String, dynamic> j) => MigrationOptions(
        destinationFolderId: j['destinationFolderId'] as String?,
        preserveHierarchy: j['preserveHierarchy'] as bool? ?? true,
        groupImagesByFolder: j['groupImagesByFolder'] as bool? ?? false,
        duplicatePolicy: DuplicatePolicy.values.asNameMap()[j['duplicatePolicy']] ?? DuplicatePolicy.skip,
      );
}

class MigrationJob {
  const MigrationJob({
    required this.id,
    required this.source,
    required this.status,
    required this.options,
    required this.total,
    required this.imported,
    required this.duplicates,
    required this.skipped,
    required this.failed,
    required this.bytes,
    required this.pages,
    required this.createdAt,
    this.finishedAt,
  });

  final String id;
  final String source;
  final JobStatus status;
  final MigrationOptions options;
  final int total, imported, duplicates, skipped, failed, bytes, pages;
  final DateTime createdAt;
  final DateTime? finishedAt;

  int get processed => imported + duplicates + skipped + failed;
  bool get resumable => status == JobStatus.paused || status == JobStatus.planned;

  static MigrationJob fromRow(Map<String, Object?> r) => MigrationJob(
        id: r['id']! as String,
        source: r['source']! as String,
        status: JobStatus.values.asNameMap()[r['status']] ?? JobStatus.failed,
        options: MigrationOptions.fromJson(jsonDecode(r['options_json']! as String) as Map<String, dynamic>),
        total: r['total']! as int,
        imported: r['imported']! as int,
        duplicates: r['duplicates']! as int,
        skipped: r['skipped']! as int,
        failed: r['failed']! as int,
        bytes: r['bytes']! as int,
        pages: r['pages']! as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at']! as int),
        finishedAt: r['finished_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['finished_at']! as int),
      );
}

class MigrationItem {
  const MigrationItem({
    required this.id,
    required this.jobId,
    required this.position,
    required this.path,
    required this.relPath,
    required this.kind,
    required this.size,
    required this.pages,
    required this.groupKey,
    required this.status,
    required this.attempts,
    this.sha256,
    this.modifiedAt,
    this.decision,
    this.error,
    this.documentId,
  });

  final String id, jobId, path, relPath, groupKey;
  final int position, size, pages, attempts;
  final FileKind kind;
  final String? sha256;
  final DateTime? modifiedAt;
  final ItemStatus status;
  final String? decision, error, documentId;

  static MigrationItem fromRow(Map<String, Object?> r) => MigrationItem(
        id: r['id']! as String,
        jobId: r['job_id']! as String,
        position: r['position']! as int,
        path: r['path']! as String,
        relPath: r['rel_path']! as String,
        kind: FileKind.values.asNameMap()[r['kind']] ?? FileKind.unsupported,
        size: r['size']! as int,
        pages: r['pages']! as int,
        groupKey: r['group_key'] as String? ?? r['rel_path']! as String,
        status: ItemStatus.values.asNameMap()[r['status']] ?? ItemStatus.pending,
        attempts: r['attempts']! as int,
        sha256: r['sha256'] as String?,
        modifiedAt: r['modified_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['modified_at']! as int),
        decision: r['decision'] as String?,
        error: r['error'] as String?,
        documentId: r['document_id'] as String?,
      );
}

/// Which document a file becomes part of: a folder of page images can be
/// merged into one document; everything else is one document per file.
String groupKeyFor(ImportCandidate c, MigrationOptions o) =>
    o.groupImagesByFolder && c.kind.isImage ? 'folder:${c.folder}' : 'file:${c.relPath}';

/// Persists migration jobs item by item, so an import killed by the OS (or
/// a crash, or a reboot) resumes exactly where it stopped.
class MigrationStore {
  MigrationStore(this._ldb, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;
  final LibraryDatabase _ldb;
  final DateTime Function() _now;
  static const _uuid = Uuid();

  int get _ts => _now().millisecondsSinceEpoch;

  String createJob(String source, MigrationOptions options, ImportPlan plan) {
    final id = _uuid.v4();
    final t = _ts;
    final db = _ldb.db;
    db.execute('BEGIN');
    try {
      db.execute(
        'INSERT INTO migration_jobs(id, source, status, options_json, total, bytes, pages, created_at, updated_at) '
        'VALUES (?,?,?,?,?,?,?,?,?)',
        [id, source, JobStatus.planned.name, jsonEncode(options.toJson()), plan.items.length, plan.totalBytes,
          plan.pageCount, t, t],
      );
      final stmt = db.prepare(
        'INSERT INTO migration_items(id, job_id, position, path, rel_path, kind, size, sha256, pages, modified_at, '
        'group_key, status, decision) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)',
      );
      try {
        for (var i = 0; i < plan.items.length; i++) {
          final c = plan.items[i];
          final dup = c.duplicate != DuplicateKind.none;
          stmt.execute([
            _uuid.v4(), id, i, c.path, c.relPath, c.kind.name, c.size, c.sha256, c.pages,
            c.modified?.millisecondsSinceEpoch, groupKeyFor(c, options), ItemStatus.pending.name,
            dup ? (options.duplicatePolicy == DuplicatePolicy.skip ? 'skip' : 'keep_both') : 'import',
          ]);
        }
        for (final s in plan.skipped) {
          stmt.execute([
            _uuid.v4(), id, plan.items.length, '', s.relPath, FileKind.unsupported.name, 0, null, 0, null,
            'skip:${s.relPath}', ItemStatus.skipped.name, s.reason.name,
          ]);
        }
      } finally {
        stmt.close();
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
    refreshCounters(id);
    return id;
  }

  MigrationJob? job(String id) {
    final r = _ldb.db.select('SELECT * FROM migration_jobs WHERE id = ?', [id]);
    return r.isEmpty ? null : MigrationJob.fromRow(r.first);
  }

  List<MigrationJob> jobs({int limit = 100}) => _ldb.db
      .select('SELECT * FROM migration_jobs ORDER BY created_at DESC LIMIT ?', [limit])
      .map(MigrationJob.fromRow)
      .toList();

  List<MigrationItem> items(String jobId, {ItemStatus? status}) => _ldb.db
      .select(
        'SELECT * FROM migration_items WHERE job_id = ? ${status == null ? '' : 'AND status = ?'} ORDER BY position, rel_path',
        [jobId, if (status != null) status.name],
      )
      .map(MigrationItem.fromRow)
      .toList();

  void setItem(String id, ItemStatus status, {String? error, String? documentId, bool countAttempt = false}) =>
      _ldb.db.execute(
        'UPDATE migration_items SET status = ?, error = ?, document_id = COALESCE(?, document_id), '
        'attempts = attempts + ? WHERE id = ?',
        [status.name, error, documentId, countAttempt ? 1 : 0, id],
      );

  void setDecision(String itemId, String decision) =>
      _ldb.db.execute('UPDATE migration_items SET decision = ? WHERE id = ?', [decision, itemId]);

  void setStatus(String jobId, JobStatus status) {
    final done = status == JobStatus.completed || status == JobStatus.cancelled || status == JobStatus.failed;
    _ldb.db.execute(
      'UPDATE migration_jobs SET status = ?, updated_at = ?, finished_at = ? WHERE id = ?',
      [status.name, _ts, done ? _ts : null, jobId],
    );
  }

  void refreshCounters(String jobId) => _ldb.db.execute('''
    UPDATE migration_jobs SET
      imported = (SELECT COUNT(*) FROM migration_items WHERE job_id = ?1 AND status = 'imported'),
      duplicates = (SELECT COUNT(*) FROM migration_items WHERE job_id = ?1 AND status = 'duplicate'),
      skipped = (SELECT COUNT(*) FROM migration_items WHERE job_id = ?1 AND status = 'skipped'),
      failed = (SELECT COUNT(*) FROM migration_items WHERE job_id = ?1 AND status = 'failed'),
      updated_at = ?2
    WHERE id = ?1
  ''', [jobId, _ts]);

  /// Puts failed items back in the queue (the "retry failed files" action).
  int requeueFailed(String jobId) {
    _ldb.db.execute(
        "UPDATE migration_items SET status = 'pending', error = NULL, attempts = 0 WHERE job_id = ? AND status = 'failed'",
        [jobId]);
    final n = _ldb.db.updatedRows;
    refreshCounters(jobId);
    if (n > 0) setStatus(jobId, JobStatus.paused);
    return n;
  }

  /// Jobs left "running" when the app died are interrupted, not finished.
  List<MigrationJob> recoverInterrupted() {
    _ldb.db.execute("UPDATE migration_jobs SET status = 'paused', updated_at = ? WHERE status = 'running'", [_ts]);
    return _ldb.db
        .select("SELECT * FROM migration_jobs WHERE status = 'paused' ORDER BY updated_at DESC")
        .map(MigrationJob.fromRow)
        .toList();
  }

  // ------------------------------------------------------------ library glue

  String? documentForHash(String sha256) {
    final r = _ldb.db.select(
      'SELECT h.document_id FROM file_hashes h JOIN documents d ON d.id = h.document_id '
      'WHERE h.sha256 = ? AND d.deleted_at IS NULL LIMIT 1',
      [sha256],
    );
    return r.isEmpty ? null : r.first['document_id'] as String;
  }

  void recordHash(String sha256, String documentId) =>
      _ldb.db.execute('INSERT OR IGNORE INTO file_hashes(sha256, document_id) VALUES (?, ?)', [sha256, documentId]);

  void recordProvenance(String documentId,
      {required String sourceApp, required String sourceName, DateTime? created, DateTime? modified}) {
    _ldb.db.execute(
      'UPDATE documents SET source_app = ?, source_name = ?, original_created_at = ?, original_modified_at = ?, '
      'created_at = COALESCE(?, created_at) WHERE id = ?',
      [sourceApp, sourceName, created?.millisecondsSinceEpoch, modified?.millisecondsSinceEpoch,
        (created ?? modified)?.millisecondsSinceEpoch, documentId],
    );
  }

  /// Finds or creates the folder chain `A/B/C` under [rootId].
  String? ensureFolderPath(String? rootId, String relFolder) {
    if (relFolder.isEmpty || relFolder == '.') return rootId;
    var parent = rootId;
    for (final name in relFolder.split('/').where((s) => s.isNotEmpty)) {
      final r = _ldb.db.select(
          'SELECT id FROM folders WHERE parent_id IS ? AND name = ? AND deleted_at IS NULL LIMIT 1', [parent, name]);
      if (r.isNotEmpty) {
        parent = r.first['id'] as String;
      } else {
        final id = _uuid.v4();
        _ldb.db.execute('INSERT INTO folders(id, parent_id, name, created_at, updated_at) VALUES (?,?,?,?,?)',
            [id, parent, name, _ts, _ts]);
        parent = id;
      }
    }
    return parent;
  }
}
