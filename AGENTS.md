# AGENTS.md — LoloScan

Shared instructions for any AI agent or contributor working on LoloScan.

1. **Scope:** one feature or fix per change. Update `docs/FEATURES.md`.
2. **Tests first-class:** add unit tests for `lib/core` logic and widget tests
   for new screens. Backend endpoints get pytest coverage with auth overridden.
3. **Arabic and RTL:** every user-facing string in both ARB files; use
   `EdgeInsetsDirectional`/`PositionedDirectional`; test with `locale: 'ar'`.
4. **Privacy:** offline by default; no analytics; no document text in logs;
   explicit consent before any upload; RLS on every new table.
5. **Quality:** never silently downscale exports; originals are immutable.
6. **Licences:** check licence + maintenance before adding a dependency.
   No GPL/AGPL in the app binary.
7. **Security:** no hardcoded keys, no service-role key outside the server,
   validate uploads (size, type), keep the rate limiter on new endpoints.
8. **Honesty in UI:** features not built yet say so; cloud features are
   labelled "Needs internet"; AI tamper checks are probabilistic.
9. **Brand:** always "LoloScan" (Arabic "لولو سكان"), ids `com.loloscan.app`,
   colours/fonts from `Brand`. Generated brand assets come from
   `tools/brand/generate.py`.
