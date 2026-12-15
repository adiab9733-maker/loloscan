# CLAUDE.md — LoloScan

Guidance for Claude (and other coding agents) working in this repository.
Read AGENTS.md too; it holds the shared rules.

## Commands
- App: `cd app && flutter analyze && flutter test` (must stay at 0 issues, all green)
- Backend: `cd backend/api && ruff check app tests && pytest`
- Regenerate localizations: `flutter gen-l10n` (runs on `pub get`)

## Where things live
- Pure logic (testable on host): `app/lib/core/**`. Keep Flutter UI imports out of it.
- Features: `app/lib/features/<module>/{data,domain,application,presentation}`.
- Strings: `app/lib/l10n/app_en.arb` + `app_ar.arb` — always add both.
- Schema: `backend/supabase/migrations` (new file per change, never edit an applied one).

## Brand (official, do not change without the owner)
- Name: **LoloScan** (exact capitalisation) · Arabic: **لولو سكان** · store name: LoloScan – AI Scanner & PDF
- Tagline: Scan Smart. Live Paperless. · امسح بذكاء، وعِش بلا أوراق.
- IDs: `com.loloscan.app` (Android applicationId, iOS bundle id). Dart package: `loloscan`.
- Colours and fonts only via `app/lib/core/theme/brand.dart`. Icons/logos: edit
  `tools/brand/generate.py` and re-run it; never hand-edit generated PNGs.
- Dart-defines and env vars use the `LOLOSCAN_` prefix.

## Rules that matter here
- Flutter 3.50+: import `package:material_ui/material_ui.dart`, not `flutter/material.dart`.
- Never re-encode or overwrite `originals/`; edits go into `EditRecipe`.
- Pixel work runs in `compute()`; never on the UI isolate.
- No secrets in the app. Only `--dart-define` public values.
- Anything that uploads a document needs `confirmCloudUse` first.
- Filters must not synthesise content; restoration features flag uncertain areas.
- `pdf` is pinned `<3.14` because `pdf_aes256_encryption.dart` imports `src/` types;
  re-run `test/pdf/encryption_test.dart` and decrypt with pikepdf when bumping.
- Update docs/FEATURES.md, PROGRESS.md and CHANGELOG.md in the same change as a feature.
- Cloud providers implement `CloudStore` (`app/lib/core/cloud`); tokens and passwords only via `SecretStore`.
- Library schema changes: bump `LibraryDatabase.schemaVersion` and add an additive `_vN()` step with a test.
- Cloud contract tests: `tools/test/cloud_servers.sh` (real WebDAV + S3).
- Release builds: `--target-platform android-arm,android-arm64`; compileSdk 37 is required by plugins.
