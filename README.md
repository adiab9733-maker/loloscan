# Waraqa · ورقة

An offline-first document scanner, OCR and PDF suite for Android and iOS,
with first-class Arabic and English. Original brand and code; no third-party
proprietary assets.

**Status:** phase 1 foundation. See [docs/ROADMAP.md](docs/ROADMAP.md) for
exactly what is built, partial and planned against the full specification.

## What works today (offline)
- Camera scanning with live edge detection, auto-capture, blur and low-light
  warnings, batch mode, and modes for documents, books (spread split), ID
  cards (front + back on one A4 at true size), passports, receipts,
  whiteboards, business cards, photos and QR codes.
- Perspective crop with magnifier, rotation, 14 filters, manual adjustments,
  before/after, all non-destructive.
- Arabic + English OCR on device, searchable PDFs, full-text search that
  ignores Arabic diacritics.
- PDF export (paper sizes, layouts, margins, grayscale, size estimate),
  AES-256 passwords, merge, split, compress, unlock, PDF ↔ images, print, share.
- Library with folders, tags, favourites, recycle bin, duplicates, stats.
- App lock (biometrics + PIN), screenshot blocking, AMOLED theme, RTL.

Online (optional backend): lossless PDF protect/optimise, Office conversion,
server OCR, and document Q&A with Claude (consent required each time).

## Run the app
```bash
cd app
flutter pub get
flutter run                                     # guest mode, everything offline
flutter run --dart-define=WARAQA_EDITION=personal   # unlock all on-device features
# with cloud features:
flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... \
            --dart-define=WARAQA_API_URL=https://api.example.com
```
Requires Flutter 3.50+ (Material is the `material_ui` package).

## Tests
```bash
cd app && flutter analyze && flutter test
cd backend/api && pip install -e ".[dev]" && ruff check app tests && pytest
```

## Backend
```bash
supabase db push                          # applies backend/supabase/migrations
cd backend/api && cp .env.example .env    # fill in values, never commit .env
docker build -t waraqa-api . && docker run --env-file .env -p 8080:8080 waraqa-api
```

## Licences of bundled components
Noto Sans Arabic / Noto Sans (SIL OFL 1.1), Tesseract models (Apache-2.0),
PDFium (BSD-3), dart_pdf (Apache-2.0), pikepdf (MPL-2.0), LibreOffice (MPL-2.0,
server only). ML Kit is used under Google's ML Kit terms.
