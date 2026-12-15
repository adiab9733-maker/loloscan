# LoloScan architecture

```
loloscan/
├── app/                      Flutter app (Android + iOS; desktop/web-ready core)
│   ├── lib/core/             Pure Dart, no Flutter UI: reusable on every platform
│   │   ├── vision/           geometry, detector, image ops, filters, edit recipes
│   │   ├── pdf/              PDF builder, AES-256 handler, PDFium toolkit, layouts
│   │   ├── ocr/              OCR models, hOCR parser
│   │   ├── text/             Arabic search normalisation
│   │   ├── migration/        file sniffing, hashing, natural sort, import planner, source apps
│   │   ├── backup/           AES-256-GCM stream crypto, .loloscanbackup container
│   │   ├── cloud/            CloudStore + WebDAV, S3 (SigV4), Drive, OneDrive, Dropbox, Box, Supabase
│   │   ├── platform/         FilesBridge (SAF, share intents, StatFs, HEIC) Dart side
│   │   ├── config/ theme/ router/ providers.dart
│   ├── lib/features/         One folder per module (data / domain / presentation)
│   │   ├── scanner/ documents/ tools/ ocr/ qr/ ai/ security/ settings/ billing/ home/
│   │   ├── migration/ cloud/ backup/ sync/ storage/ account/
│   ├── lib/l10n/             app_en.arb, app_ar.arb (generated localizations)
│   ├── assets/               Noto Sans Arabic (OFL), Tesseract ara/eng models
│   └── test/                 unit + widget tests (run on the host, no device)
├── backend/
│   ├── supabase/migrations/  Postgres schema, RLS, storage policies
│   └── api/                  FastAPI: /v1/pdf, /v1/ocr, /v1/convert, /v1/ai, /v1/oauth/box, /v1/account
└── docs/
```

## Key decisions

**Migration, cloud, backup, sync (1.2.0).** Imports go through a planner
(sniff → probe → hash → dedupe) and a resumable runner that writes to the
library through an `ImportSink`, with job state in SQLite. Every cloud
provider implements one path-based `CloudStore` interface; backup and sync
are written once against it. Backups are content-addressed snapshots
(optionally AES-256-GCM); sync is a three-way hash merge with conflict copies.
Background runs use WorkManager (`background_jobs.dart`). Secrets live in the
Keystore (`SecretStore`), never in SQLite. Native Android pieces (SAF, share
intents, HEIC) are in `FilesBridge.kt`.

**Brand layer.** `core/theme/brand.dart` holds names, colours and fonts;
`features/splash/` draws the animated splash with the same vector geometry as
the icon generator. The splash overlays the app instead of gating it, so
startup is never delayed.

**Offline first.** Everything a user does with their own documents runs on
the device. The server is optional and only adds what phones can't do well:
lossless rewriting of arbitrary PDFs, Office conversion and AI.

**Non-destructive pages.** A page is `original file + EditRecipe` (crop quad,
rotation, filter, adjustments). The rendered JPEG and thumbnail are caches.
Originals are copied byte-for-byte and never re-encoded, so quality is never
silently reduced and every edit can be undone.

**Heavy work off the UI thread.** Rendering and detection run through
`compute()` isolates; camera frames are throttled to ~6 analyses/s on a
200 px luma plane.

**Pure-Dart vision, swappable.** The detector and filters use the `image`
package so they run in unit tests and on every platform. `opencv_dart` can be
added behind the same interfaces for harder scenes (P3) without touching UI.

**OCR engines.** Tesseract (bundled `ara`, `eng`) for Arabic and mixed pages;
ML Kit for Latin-only pages (fast; ML Kit has no Arabic model). Results are
normalised to `OcrPageResult` with boxes and confidences.

**PDF.** `pdf` (dart_pdf) writes new PDFs, with our own AES-256 R6 security
handler because the package ships only the hook. PDFium through `pdfrx`
reads, renders, merges, splits and rotates existing PDFs.

**Local data.** SQLite via the `sqlite3` package (bundled build with FTS5).
Search text is normalised for Arabic (tashkeel, alef/yaa/taa-marbuta forms).

**State.** Riverpod 3. Repositories are synchronous; a `libraryRevision`
counter invalidates list providers after mutations.

**Security model.** The app holds no secret beyond the public Supabase anon
key. The API verifies Supabase JWTs against the project's JWKS. RLS limits
every row and storage object to its owner; no admin policy reads documents.
AI requests carry OCR text only, after a Settings switch and a per-use
confirmation.

**Scaling the API.** Single worker per container (in-process rate limiter).
For horizontal scale, move rate limiting to Redis and run LibreOffice
conversions in a job queue.
