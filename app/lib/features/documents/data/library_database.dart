import 'package:sqlite3/sqlite3.dart';

/// Local library schema. SQLite is bundled by the `sqlite3` package build
/// hook, so FTS5 is available on every platform (system SQLite on some
/// Android versions lacks it).
class LibraryDatabase {
  LibraryDatabase._(this.db);

  factory LibraryDatabase.open(String path) => LibraryDatabase._(sqlite3.open(path))..migrate();
  factory LibraryDatabase.inMemory() => LibraryDatabase._(sqlite3.openInMemory())..migrate();

  final Database db;

  static const schemaVersion = 1;

  void migrate() {
    db.execute('PRAGMA foreign_keys = ON;');
    db.execute('PRAGMA journal_mode = WAL;');
    final v = db.select('PRAGMA user_version').first.columnAt(0) as int;
    if (v < 1) _v1();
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

  void close() => db.close();
}
