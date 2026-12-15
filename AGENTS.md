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
10. **Data safety:** imports never touch source files; restores never
    overwrite (replace = recycle bin + explicit confirmation); sync never
    propagates deletions unless the user enabled it; never delete the only copy.
11. **Cloud honesty:** a provider without a configured client id must say
    "Not configured in this build"; never simulate a connection or success.
12. **Release signing:** never overwrite or delete the release keystore; keep
    `key.properties` and `*.jks` out of git (the repo is public).
