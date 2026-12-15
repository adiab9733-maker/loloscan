# Database schema

## On-device library (SQLite, `library.sqlite`)

Schema version is kept in `PRAGMA user_version` (currently **2**). Upgrades are
additive and run in a transaction (`LibraryDatabase.migrate`): v1 → v2 adds
columns to `documents` and the migration, cloud, backup and sync tables.
Existing rows are never rewritten. Full-text search uses an FTS5 table
`search_index` with Arabic normalisation.

### `folders`

```sql
id TEXT PRIMARY KEY,
        parent_id TEXT REFERENCES folders(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        color INTEGER,
        locked INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
```

### `documents`

```sql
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
```

### `pages`

```sql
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
```

### `tags`

```sql
id TEXT PRIMARY KEY, name TEXT NOT NULL UNIQUE COLLATE NOCASE);
      CREATE TABLE document_tags (
        document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        tag_id TEXT NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
        PRIMARY KEY (document_id, tag_id)
```

### `document_versions`

```sql
id TEXT PRIMARY KEY,
        document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        version INTEGER NOT NULL,
        snapshot_json TEXT NOT NULL,
        created_at INTEGER NOT NULL
```

### `scan_sessions`

```sql
id TEXT PRIMARY KEY,
        mode TEXT NOT NULL,
        state_json TEXT NOT NULL,
        updated_at INTEGER NOT NULL
```

### `qr_history`

```sql
id TEXT PRIMARY KEY,
        format TEXT NOT NULL,
        value TEXT NOT NULL,
        created_at INTEGER NOT NULL
```

### `file_hashes`

```sql
sha256 TEXT NOT NULL,
          document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
          PRIMARY KEY (sha256, document_id)
```

### `migration_jobs`

```sql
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
```

### `migration_items`

```sql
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
```

### `cloud_accounts`

```sql
id TEXT PRIMARY KEY,
          provider TEXT NOT NULL,
          label TEXT NOT NULL,
          config_json TEXT NOT NULL,       -- non-secret settings only; secrets live in secure storage
          created_at INTEGER NOT NULL,
          last_used_at INTEGER
```

### `backup_runs`

```sql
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
```

### `backup_objects`

```sql
account_id TEXT NOT NULL,
          area TEXT NOT NULL,              -- backup | sync
          sha256 TEXT NOT NULL,
          size INTEGER NOT NULL,
          PRIMARY KEY (account_id, area, sha256)
```

### `file_hash_cache`

```sql
path TEXT PRIMARY KEY,
          size INTEGER NOT NULL,
          mtime INTEGER NOT NULL,
          sha256 TEXT NOT NULL
```

### `sync_records`

```sql
document_id TEXT NOT NULL,
          account_id TEXT NOT NULL,
          base_hash TEXT NOT NULL,         -- content hash both sides agreed on at last sync
          remote_rev TEXT,
          synced_at INTEGER NOT NULL,
          PRIMARY KEY (document_id, account_id)
```

### `sync_runs`

```sql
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
```

### `document_tags`

```sql
document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        tag_id TEXT NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
        PRIMARY KEY (document_id, tag_id)
```

### v2 columns added to `documents`

```sql
ALTER TABLE documents ADD COLUMN category TEXT
ALTER TABLE documents ADD COLUMN source_app TEXT
ALTER TABLE documents ADD COLUMN source_name TEXT
ALTER TABLE documents ADD COLUMN original_created_at INTEGER
ALTER TABLE documents ADD COLUMN original_modified_at INTEGER
ALTER TABLE documents ADD COLUMN offline INTEGER NOT NULL DEFAULT 1
```

## Server (Supabase Postgres)

Defined in `backend/supabase/migrations/20261215000000_init.sql`: `profiles`,
`entitlements`, `devices`, `folders`, `documents`, `document_versions`,
`share_links`, `audit_log`, `ai_usage`, `feature_flags`, plus the private
storage bucket `documents`. Every table has row-level security limited to
`auth.uid()`; storage objects are limited to the `<uid>/` prefix. 1.2.0 adds
no server schema change: cloud backup and sync metadata live as files in the
user's own storage (`Backups/…`, `Sync/…`).

## Cloud layout (any provider)
```
<root>/Backups/<device>/objects/<ab>/<sha256>     content-addressed files (optionally encrypted)
<root>/Backups/<device>/snapshots/<timestamp>.json snapshot manifests
<root>/Backups/<device>/key.json                  KDF salt/params when encrypted
<root>/Sync/docs/<document-id>.json               one record per document
<root>/Sync/objects/<ab>/<sha256>                 shared content store
```
