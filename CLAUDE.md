# CLAUDE.md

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

## Rules that matter here
- Flutter 3.50+: import `package:material_ui/material_ui.dart`, not `flutter/material.dart`.
- Never re-encode or overwrite `originals/`; edits go into `EditRecipe`.
- Pixel work runs in `compute()`; never on the UI isolate.
- No secrets in the app. Only `--dart-define` public values.
- Anything that uploads a document needs `confirmCloudUse` first.
- Filters must not synthesise content; restoration features flag uncertain areas.
- `pdf` is pinned `<3.14` because `pdf_aes256_encryption.dart` imports `src/` types;
  re-run `test/pdf/encryption_test.dart` and decrypt with pikepdf when bumping.
- Update docs/ROADMAP.md status in the same change as a feature.
