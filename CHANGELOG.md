# Changelog

## 1.3.2 (build 7) — 2026-12-15 · Visible crops and a stricter detector
### Added
- Crop button on the camera opens the page editor for the last unsaved capture.
- Every capture goes through the review screen before saving, with its crop corners drawn on the photo; tap a page to adjust the crop.
- "No crop" notice when the page fills the frame or no edges are found; the whole photo is kept instead of a wrong crop.
- Camera overlay: static page guide in every mode, two-pass outline (dark under light), and corner dots.
### Changed
- Detector: one dilation pass reconnects paper split by text lines; area floor 12% → 4%; still-photo detection runs at 512 px; quads that fill or hug the frame are declined.
- Unsaved captures keep their edited recipe in the scan draft.

## 1.3.1 (build 6) — 2026-12-15 · Scanner reliability
### Added
- Tap the capture thumbnail to review unsaved pages: reorder, delete, zoom.
- Confirmation before leaving a scan with unsaved pages (X or back).
- Cleanup of orphaned page files (not referenced by any page, version, imported PDF or unsaved scan, and older than 24 hours).
### Fixed
- A failed save is no longer swallowed: the reason is shown on Home with a Resume button, and the scan draft is kept until the document is created (a resumed scan no longer deletes its draft on open).
### Changed
- Camera resolution preset `max` → `veryHigh`; saved page renders are capped at 3000 px on the longest side. Originals are still kept untouched.
- Page render decodes the original once and makes the thumbnail from that render; edge detection shrinks before rotating.

## 1.3.0 (build 5) — 2026-12-15 · OCR languages, cloud fixes, smaller ARM64 APK
### Added
- **OCR languages** screen: Arabic and English stay bundled; French, German, Spanish, Italian, Portuguese, Turkish, Persian, Urdu, Russian and Hindi models download on demand with progress, cancel and SHA-256 verification.
- Local Supabase test stack (`backend/supabase/local`, `tools/test/supabase_local.sh`) with live contract, RLS, backup/restore, sync and account-deletion tests.
### Fixed
- LoloScan Cloud: file names with Arabic or other non-ASCII characters are now stored correctly; expired tokens are refreshed when Storage reports them as HTTP 400; uploads stream from disk.
### Changed
- Android release: R8 and resource shrinking, compressed native libraries, Play-services ML Kit text recognition (offline Tesseract remains the fallback), x86 excluded. ARM64 APK 66.0 MB → 26.8 MB.

## 1.2.0 (build 3) — 2026-12-15 · Migration, cloud storage, backup and sync
### Added
- **Migration Center** with Import from CamScanner (نقل المستندات من CamScanner) and from other scanner apps: share intent, files, folders (SAF: internal, SD, USB, cloud providers), ZIP, cloud import; PDF/JPEG/PNG/TIFF/WebP/HEIC detected by content; 14-step wizard with preview, duplicate detection (SHA-256), pause/resume/cancel, retries, low-storage guard, verification, provenance, report, error log and history. Originals are never modified.
- **Cloud Storage Center**: Google Drive, OneDrive, Dropbox, Box, LoloScan Cloud (Supabase), Nextcloud/WebDAV, S3-compatible. Multiple accounts, browse, folders, upload, download, import, share links, quota, reconnect, disconnect with token revocation. Providers without a client id show "Not configured in this build".
- **Backup & Restore**: incremental, content-addressed cloud backups with schedules (after scan, hourly, daily, weekly), Wi-Fi/mobile data/charging conditions, optional AES-256 encryption, verification, retention, notifications; portable `.loloscanbackup` files; selective restore with keep both / skip / confirmed replace.
- **Sync Center**: offline-first two-way sync with conflict copies, selected folders, cloud-only documents, mass-deletion guard; local deletion does not delete cloud copies unless enabled.
- **Storage Manager**, **LoloScan Cloud account** (magic link, Google, Apple, sign out everywhere, delete account), **Privacy & Security** screen.
- Backend: `POST /v1/oauth/box/token`, `POST /v1/oauth/box/revoke`, `DELETE /v1/account`.
### Changed
- Library database schema v2 (additive migration, existing documents kept).
- Android: minSdk 26, compileSdk 37 (targetSdk 36), core library desugaring, ARM-only packaging (arm64-v8a + armeabi-v7a).
- Release builds are signed with the permanent LoloScan release key (1.1.0 test installs must be uninstalled once).
- LoloScan Cloud sign-in redirect is now `loloscan://login-callback` (add it in Supabase Auth).
- CI uses Java 21.

## 1.1.0 (build 2) — 2026-12-15 · Rebrand to LoloScan
### Changed
- App renamed **LoloScan** (Arabic **لولو سكان**), store name "LoloScan – AI Scanner & PDF", tagline "Scan Smart. Live Paperless."
- Android `applicationId`/namespace and iOS bundle id: `app.waraqa.waraqa` → `com.loloscan.app`.
- Dart package `waraqa` → `loloscan`; dart-defines/env vars `WARAQA_*` → `LOLOSCAN_*`.
- Brand palette (dark teal, emerald, mint) for light, dark and AMOLED themes; Manrope + Cairo fonts.
- Android screenshot channel `app.waraqa/secure` → `com.loloscan.app/secure`; sign-in deep link `com.loloscan.app://login-callback`.
- PDF metadata (creator/producer), share message and About screen carry the LoloScan brand.
### Added
- Original icon and logo system: master 1024 icon, Android adaptive + monochrome icons, iOS icon set, transparent mark, light/dark horizontal and vertical logos (SVG + PNG), Play Store 512 icon.
- Animated splash (scan beam, glowing corners, logo reveal, tagline; ~1.7 s, non-blocking) and branded native launch screens (Android 12+ splash API included).
- Branded bilingual magic-link email template; bilingual store listing.
### Migration
- On first launch, app data in the old `waraqa` folder is moved to `loloscan` (documents, database, settings kept).
- The app was never published, so the id change has no store impact. If any test install exists, it installs side by side; export documents from the old build first if needed.
- Backend: rename env vars to `LOLOSCAN_*`; add `com.loloscan.app://login-callback` to Supabase Auth redirect URLs.

## 1.0.0 (build 1) — 2026-12-15
- Phase 1 foundation: offline scanner, enhancement engine, OCR, PDF engine, library, Arabic/English UI, Supabase schema, FastAPI service.
