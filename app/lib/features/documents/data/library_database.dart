import 'package:sqlite3/sqlite3.dart';

/// Local library schema. SQLite is bundled by the `sqlite3` package build
/// hook, so FTS5 is available on every platform (system SQLite on some
/// Android versions lacks it).
class LibraryDatabase {
  LibraryDatabase._(this.db);

  factory LibraryDatabase.open(String path) => LibraryDatabase._(sqlite3.open(path))..migrate();
  factory LibraryDatabase.inMemory() => LibraryDatabase._(sqlite3.openInMemory())..migrate();

  final Database db;

  static const schemaVersion = 2;

  void migrate() {
    db.execute('PRAGMA foreign_keys = ON;');
    db.execute('PRAGMA journal_mode = WAL;');
    final v = db.select('PRAGMA user_version').first.columnAt(0) as int;
    if (v < 1) _v1();
    if (v < 2) _v2();
    db.execute('PRAGMA user_version = $schemaVersion');
  }

  void _v1() {
    db.execute('''
      CREATE TABLE folders (
        id TEXT PRIMARY KEY,
        parent_id TEXT REFERENCES folders(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        color INTEGER,
        locked INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      );
      CREATE TABLE documents (
        id TEXT PRIMARY KEY,
        folder_id TEXT REFERENCES folders(id) ON DELETE SET NULL,
        title TEXT NOT NULL,
        kind TEXT NOT NULL DEFAULT 'scan',      -- scan | pdf | image | idcard
        scan_mode TEXT,
        favorite INTEGER NOT NULL DEFAULT 0,
        archived INTEGER NOT NULL DEFAULT 0,
        source_pdf_path TEXT,                  -- for imported PDFs
        size_bytes INTEGER NOT NULL DEFAULT 0,
        content_hash TEXT,                     -- for duplicate detection
        version INTEGER NOT NULL DEFAULT 1,
        sync_state TEXT NOT NULL DEFAULT 'local', -- local | pending | synced | conflict
        remote_id TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      );
      CREATE INDEX documents_folder ON documents(folder_id, deleted_at);
      CREATE INDEX documents_updated ON documents(updated_at DESC);
      CREATE INDEX documents_hash ON documents(content_hash);

      CREATE TABLE pages (
        id TEXT PRIMARY KEY,
        document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        original_path TEXT NOT NULL,           -- untouched capture
        rendered_path TEXT,                    -- cache of render(original, recipe)
        thumb_path TEXT,
        recipe_json TEXT NOT NULL,
        width INTEGER,
        height INTEGER,
        ocr_json TEXT,
        ocr_engine TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      );
      CREATE INDEX pages_doc ON pages(document_id, position);

      CREATE TABLE tags (id TEXT PRIMARY KEY, name TEXT NOT NULL UNIQUE COLLATE NOCASE);
      CREATE TABLE document_tags (
        document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        tag_id TEXT NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
        PRIMARY KEY (document_id, tag_id)
      );

      CREATE TABLE document_versions (
        id TEXT PRIMARY KEY,
        document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        version INTEGER NOT NULL,
        snapshot_json TEXT NOT NULL,
        created_at INTEGER NOT NULL
      );

      -- Full-text search over titles and OCR text. unicode61 with diacritics
      -- removal makes Arabic search ignore tashkeel.
      CREATE VIRTUAL TABLE search_index USING fts5(
        document_id UNINDEXED,
        page_id UNINDEXED,
        title,
        body,
        tokenize = "unicode61 remove_diacritics 2"
      );

      CREATE TABLE scan_sessions (
        id TEXT PRIMARY KEY,
        mode TEXT NOT NULL,
        state_json TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      );

      CREATE TABLE qr_history (
        id TEXT PRIMARY KEY,
        format TEXT NOT NULL,
        value TEXT NOT NULL,
        created_at INTEGER NOT NULL
      );
    ''');
  }

  /// v2 (LoloScan 1.2): migration, backup, cloud and sync bookkeeping.
  /// Additive only: existing rows are untouched, so upgrading keeps every
  /// document, page and setting.
  void _v2() {
    db.execute('BEGIN');
    try {
      db.execute('''
        ALTER TABLE documents ADD COLUMN category TEXT;
        ALTER TABLE documents ADD COLUMN source_app TEXT;
        ALTER TABLE documents ADD COLUMN source_name TEXT;
        ALTER TABLE documents ADD COLUMN original_created_at INTEGER;
        ALTER TABLE documents ADD COLUMN original_modified_at INTEGER;
        ALTER TABLE documents ADD COLUMN offline INTEGER NOT NULL DEFAULT 1;

        -- SHA-256 of every source file that became (part of) a document.
        CREATE TABLE file_hashes (
          sha256 TEXT NOT NULL,
          document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
          PRIMARY KEY (sha256, document_id)
        );

        CREATE TABLE migration_jobs (
          id TEXT PRIMARY KEY,
          source TEXT NOT NULL,
          status TEXT NOT NULL,            -- planned|running|paused|completed|cancelled|failed
          options_json TEXT NOT NULL,
          total INTEGER NOT NULL DEFAULT 0,
          imported INTEGER NOT NULL DEFAULT 0,
          duplicates INTEGER NOT NULL DEFAULT 0,
          skipped INTEGER NOT NULL DEFAULT 0,
          failed INTEGER NOT NULL DEFAULT 0,
          bytes INTEGER NOT NULL DEFAULT 0,
          pages INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          finished_at INTEGER
        );
        CREATE TABLE migration_items (
          id TEXT PRIMARY KEY,
          job_id TEXT NOT NULL REFERENCES migration_jobs(id) ON DELETE CASCADE,
          position INTEGER NOT NULL,
          path TEXT NOT NULL,
          rel_path TEXT NOT NULL,
          kind TEXT NOT NULL,
          size INTEGER NOT NULL,
          sha256 TEXT,
          pages INTEGER NOT NULL DEFAULT 1,
          modified_at INTEGER,
          group_key TEXT,
          status TEXT NOT NULL,            -- pending|imported|duplicate|skipped|failed
          decision TEXT,                   -- import|skip|keep_both for duplicates
          error TEXT,
          attempts INTEGER NOT NULL DEFAULT 0,
          document_id TEXT
        );
        CREATE INDEX migration_items_job ON migration_items(job_id, position);

        CREATE TABLE cloud_accounts (
          id TEXT PRIMARY KEY,
          provider TEXT NOT NULL,
          label TEXT NOT NULL,
          config_json TEXT NOT NULL,       -- non-secret settings only; secrets live in secure storage
          created_at INTEGER NOT NULL,
          last_used_at INTEGER
        );

        CREATE TABLE backup_runs (
          id TEXT PRIMARY KEY,
          account_id TEXT,
          destination TEXT NOT NULL,
          kind TEXT NOT NULL,              -- full|incremental
          trigger TEXT NOT NULL,           -- manual|scheduled|after_scan
          status TEXT NOT NULL,            -- running|succeeded|failed|cancelled
          encrypted INTEGER NOT NULL DEFAULT 0,
          documents INTEGER NOT NULL DEFAULT 0,
          bytes INTEGER NOT NULL DEFAULT 0,
          archive_name TEXT,
          verified INTEGER NOT NULL DEFAULT 0,
          error TEXT,
          started_at INTEGER NOT NULL,
          finished_at INTEGER
        );

        -- Content-addressed objects already stored in each cloud account,
        -- so incremental backups upload only what is new.
        CREATE TABLE backup_objects (
          account_id TEXT NOT NULL,
          area TEXT NOT NULL,              -- backup | sync
          sha256 TEXT NOT NULL,
          size INTEGER NOT NULL,
          PRIMARY KEY (account_id, area, sha256)
        );
        -- Avoids re-hashing unchanged files on every backup.
        CREATE TABLE file_hash_cache (
          path TEXT PRIMARY KEY,
          size INTEGER NOT NULL,
          mtime INTEGER NOT NULL,
          sha256 TEXT NOT NULL
        );

        CREATE TABLE sync_records (
          document_id TEXT NOT NULL,
          account_id TEXT NOT NULL,
          base_hash TEXT NOT NULL,         -- content hash both sides agreed on at last sync
          remote_rev TEXT,
          synced_at INTEGER NOT NULL,
          PRIMARY KEY (document_id, account_id)
        );
        CREATE TABLE sync_runs (
          id TEXT PRIMARY KEY,
          account_id TEXT NOT NULL,
          status TEXT NOT NULL,
          uploaded INTEGER NOT NULL DEFAULT 0,
          downloaded INTEGER NOT NULL DEFAULT 0,
          conflicts INTEGER NOT NULL DEFAULT 0,
          deleted INTEGER NOT NULL DEFAULT 0,
          error TEXT,
          started_at INTEGER NOT NULL,
          finished_at INTEGER
        );
      ''');
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  void close() => db.close();
}
