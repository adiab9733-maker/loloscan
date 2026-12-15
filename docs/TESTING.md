# Testing

```bash
cd app && flutter analyze && flutter test          # unit, widget and integration-style tests
tools/test/cloud_servers.sh                        # + real WebDAV (wsgidav) and S3 (moto) servers
cd backend/api && ruff check app tests && pytest   # backend
```

| Area | Tests | What they prove |
|---|---|---|
| Migration (`test/migration`) | 8 | Magic-byte sniffing, ZIP expansion with zip-slip rejection, natural page order, SHA-256 duplicates (library and batch), password-protected PDF handling, pause/cancel/resume, 2,000-file job, v1 → v2 schema upgrade keeps documents |
| Backup (`test/backup`) | 8 | `.loloscanbackup` round trip (plain and AES-256), wrong password, tampering and truncation detected, Arabic names, selective restore, keep-both/skip/confirmed replace (to trash), restore on a new device; incremental cloud backup plain and encrypted, interrupted run retried, pruning with garbage collection |
| Cloud (`test/cloud`) | 9 | WebDAV and S3 against real servers (17 MiB multipart, Arabic names, wrong password → `CloudAuthExpired`), SigV4 against the AWS test vector, token refresh once then expiry, Drive resumable upload resume, Drive quota error mapping, Dropbox ASCII-safe args and session offset correction, OneDrive app-folder paths and upload sessions |
| Sync (`test/sync_engine_test.dart`) | 5 | Two-device round trip, conflict copies, deletions not propagated by default, mass-deletion guard, cloud-only/offline documents |
| Existing core | 25 | Scanner geometry, filters, OCR normalisation, PDF engine and AES-256 encryption, library, app smoke tests in English and Arabic (RTL) |
| Backend | 14 | Auth, PDF ops, Box token exchange (secret server-side, redirect allow-list, rate limit), account deletion limited to the caller's own prefix (recursive) |

The WebDAV and S3 contract tests are skipped unless `LOLOSCAN_TEST_WEBDAV_URL` /
`LOLOSCAN_TEST_S3_URL` point at servers; `cloud_servers.sh` starts both and
runs all 9 cloud tests. A plain `flutter test` reports 52 passed, 2 skipped.

## Not covered by automated tests
Live Google Drive / OneDrive / Dropbox / Box / Supabase accounts (need client
ids, see CLOUD_SETUP.md), the Android share sheet and SAF folder picker,
WorkManager timing, HEIC decoding (needs a device), and real-device UI.
See TEST_REPORT.md for the latest run.
