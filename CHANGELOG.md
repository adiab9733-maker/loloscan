# Changelog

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
