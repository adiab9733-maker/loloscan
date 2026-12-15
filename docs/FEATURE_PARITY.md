# Feature parity: migration, cloud, backup (1.2.0)

Status words: **Implemented and tested** (automated tests run in this
release), **Implemented, not verified live** (code complete, tested against
mocks or not testable without accounts/device), **Not available** (with reason).

## Import and migration
| Requirement | Status |
|---|---|
| Share intent (single and multiple) from CamScanner and any app | Implemented, not verified live (needs device) |
| PDF / JPG / PNG / TIFF / WebP / HEIC detection by content | Implemented and tested (HEIC conversion needs Android 9+ device) |
| Multiple files, folders, ZIP (nested), zip-slip protection | Implemented and tested |
| Internal storage, SD card, USB OTG, cloud document providers via SAF | Implemented, not verified live |
| CamScanner Cloud downloads / Drive / OneDrive / Dropbox import | Implemented via Cloud Storage browser (live accounts not verified) |
| Preserve names, hierarchy, page order, dates, original bytes, PDF text layer | Implemented and tested |
| CamScanner's private database (tags, its OCR edits), account passwords | Not available: Android sandboxing forbids it, and LoloScan never asks for passwords |
| 14-step wizard, pause/resume/cancel, retry, SHA-256 duplicates, history, error log, low-storage guard, thousands of files | Implemented and tested (2,000-file test) |
| Other apps (Adobe Scan, Lens, Genius Scan, SwiftScan, Tiny Scanner, vFlat, Scanner Pro, Drive scans) | Implemented through their PDF/image export |
| Never modify/delete source files | Implemented and tested (copies into staging only) |

## Cloud Storage Center
| Provider | Status |
|---|---|
| WebDAV, Nextcloud | Implemented and tested against a real WebDAV server |
| S3-compatible (AWS, MinIO, R2, Wasabi, B2) | Implemented and tested against a real S3 server (moto), SigV4 vector |
| Google Drive (drive.file) | Implemented, not verified live (needs client id) |
| OneDrive (app folder) | Implemented, not verified live (needs client id) |
| Dropbox (app folder) | Implemented, not verified live (needs app key) |
| Box | Implemented, not verified live (needs client id + backend secret) |
| LoloScan Cloud (Supabase Storage, RLS) | Implemented, not verified live (needs Supabase project) |
| iCloud | Not available on Android |
| Multiple accounts, browse, create folders, upload, download, import, share link, quota, disconnect, token refresh, expiry recovery | Implemented (refresh/expiry tested) |

## LoloScan Cloud account
Email magic link, Google and Apple via Supabase OAuth, guest mode, sign out,
sign out everywhere, account deletion (backend, tested): Implemented, not
verified live. Device management beyond "this device" and server-side version
history UI: not in this release (sync keeps local version history).

## Backup
| Requirement | Status |
|---|---|
| Schedules (after scan, hourly, daily, weekly, manual) via WorkManager | Implemented, not verified on device |
| Incremental, verification, retention/pruning | Implemented and tested |
| Wi-Fi only, mobile data, charging conditions | Implemented (WorkManager constraints) |
| Failure notifications | Implemented, not verified on device |
| Signatures excluded unless encrypted | Implemented |
| `.loloscanbackup` AES-256-GCM + PBKDF2, selective restore, duplicates, no overwrite without confirmation | Implemented and tested |

## Sync
Offline-first three-way merge, conflict copies, version history on remote
change, selective folders, cloud-only and re-download, mass-deletion guard,
deletions not propagated by default: Implemented and tested.

## Storage Manager
Usage by area, free space, temp cleanup, recycle bin, duplicates to recycle
bin, largest documents, free up space via cloud-only, links to PDF compression,
backup and accounts: Implemented, not verified on device.
