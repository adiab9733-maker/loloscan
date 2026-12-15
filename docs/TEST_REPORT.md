# Test report — LoloScan 1.2.0 (build 3)

Run on 2026-12-15 in the build container (Linux, Flutter 3.50.3, Dart 3.14.3,
Python 3.12). These are the actual results of the commands below; nothing is
estimated.

| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | **0 issues** |
| App tests | `flutter test` | **52 passed, 2 skipped**, 0 failed |
| Cloud contract with real servers | `tools/test/cloud_servers.sh` (wsgidav 4 + moto S3) | **9 passed**, 0 skipped |
| Backend lint | `ruff check app tests` | **clean** |
| Backend tests | `pytest` | **14 passed** |
| Release APK | `apksigner verify` | **signature valid (v2)**, release certificate |

The 2 skipped app tests are the WebDAV/S3 contract tests, which need the local
servers; they pass in the cloud-server run above.

## Not tested (needs real accounts or a device)
- Google Drive, OneDrive, Dropbox, Box, LoloScan Cloud sign-in and transfers
  against the live services (client ids not configured in this build; the
  store code is tested against mocked HTTP that follows each provider's API).
- Installing and running the APK on a phone or emulator (none available in
  the build environment): share-to-LoloScan, SAF folder picker, HEIC
  conversion, notifications, WorkManager scheduling, camera.
- iOS build.

## App test cases

### test/app_smoke_test.dart
- animated splash shows brand, then gets out of the way — success
- boots in Arabic with right-to-left layout — success
- boots in English with five-tab navigation and empty state — success

### test/backup/backup_test.dart
- chunked AES-GCM round-trips and rejects tampering, truncation and wrong passwords — success
- full encrypted backup restores on a new device with folders, tags, OCR and identical files — success
- rejects non-backup files and newer formats — success
- selective folder backup, conflict policies and damaged-file detection — success

### test/backup/cloud_backup_test.dart
- incremental encrypted backup uploads only new files and restores elsewhere — success
- incremental plain backup uploads only new files and restores elsewhere — success
- interrupted upload leaves no snapshot; the retry finishes and reuses uploaded objects — success
- prune keeps the newest snapshots and garbage-collects unreferenced objects — success

### test/cloud/cloud_contract_test.dart
- S3 contract — skipped (needs local servers)
- SigV4 matches the AWS documentation example (GET object, Range header) — success
- WebDAV contract — skipped (needs local servers)

### test/cloud/oauth_stores_test.dart
- Dropbox: ASCII-safe API args, not_found -> null, session upload with offset correction — success
- Google Drive maps storageQuotaExceeded — success
- Google Drive: resumable upload resumes from the confirmed offset after a drop — success
- OneDrive: app-folder paths and upload session fragments — success
- expired token is refreshed once, then reported as expired — success

### test/documents/repository_test.dart
- create, page, reorder, delete page — success
- folders, tags, favorites, sorting, stats, duplicates — success
- full-text search finds Arabic without diacritics and English prefixes — success
- interrupted scan session survives and can be cleared — success
- trash, restore, purge, and trashed docs are hidden from search — success

### test/migration/import_test.dart
- detects source apps from export names — success
- handles thousands of files without blowing up — success
- low storage pauses before writing anything — success
- natural sort orders page numbers — success
- plans folders and ZIPs: hierarchy, Arabic names, duplicates, unsafe paths — success
- runner imports with hierarchy, skips duplicates, retries, survives interruption — success
- schema upgrade from v1 keeps existing documents — success
- sniffs formats by content, not extension — success

### test/ocr/hocr_test.dart
- parses lines, boxes and confidence from hOCR — success

### test/pdf/encryption_test.dart
- writes an AES-256 encrypted PDF — success

### test/pdf/pdf_builder_test.dart
- 4 images per page tiles pages — success
- ID card front/back on A4 — success
- searchable PDF with Arabic + English invisible text layer — success

### test/sync_engine_test.dart
- a network failure while downloading changes nothing locally — success
- local deletion does not delete the cloud copy unless enabled; mass deletion is blocked — success
- selective folder sync and cloud-only documents with integrity check — success
- simultaneous edits keep both versions (conflict copy) — success
- two devices converge, edits flow both ways, unchanged runs transfer nothing — success

### test/vision/vision_test.dart
- detector blur lowers sharpness — success
- detector finds the paper corners on a synthetic scan — success
- detector reports no document on an empty frame — success
- detector stability tracker fires after steady frames — success
- enhancement every filter renders without changing dimensions — success
- enhancement full render with crop and rotation in isolate entry point — success
- enhancement illumination normalisation flattens a shadow gradient — success
- enhancement magic B&W produces only black and white — success
- enhancement perspective warp keeps physical proportions — success
- geometry fromUnordered orders corners clockwise from top-left — success
- geometry homography maps corners exactly — success
- geometry recipe round-trips through JSON — success


## Backend test cases
- tests/test_account.py::test_box_code_exchange_adds_secret_server_side
- tests/test_account.py::test_box_rejects_foreign_redirect_and_hides_errors
- tests/test_account.py::test_box_rate_limited
- tests/test_account.py::test_delete_account_only_touches_own_prefix
- tests/test_api.py::test_health
- tests/test_api.py::test_auth_required_without_override
- tests/test_api.py::test_merge
- tests/test_api.py::test_protect_then_unlock_is_lossless
- tests/test_api.py::test_rejects_non_pdf
- tests/test_api.py::test_convert_command_uses_writer_import_for_pdf_to_docx
- tests/test_api.py::test_convert_txt_to_pdf
- tests/test_api.py::test_ai_ask_returns_cited_pages
- tests/test_api.py::test_ai_refusal_maps_to_422
- tests/test_api.py::test_rate_limit
