# LoloScan feature status

This file is the honest map from the master specification to the code.
**Built** = implemented and covered by tests or manual flow in this repo.
**Partial** = works, with a stated limit. **Planned** = not yet written.
Update it in the same commit as the feature.

Phase 1 (this repo today) is the foundation: the offline scanner, the image
engine, the PDF engine, the local library, Arabic/English UI and the backend
skeleton. Full parity with the master spec is a multi-phase programme; the
phases below are sized so each ships a usable app.

## 3–4. Scanner and scan modes

| Feature | Status | Where / notes |
|---|---|---|
| Live edge detection, 4 corners, overlay | Built | `core/vision/document_detector.dart` (pure Dart, isolate). Paper must be brighter than background; OpenCV backend planned for harder scenes |
| Auto-capture when stable | Built | `StabilityTracker` |
| Manual capture, flash/torch, zoom, tap-to-focus | Built | `scanner_screen.dart` |
| Review unsaved pages (tap the thumbnail): reorder, delete, zoom | Built | `capture_review_screen.dart` |
| Unsaved scan draft kept until the document exists; save errors shown on Home with Resume | Built | `scanner_screen.dart`, `home_screen.dart` |
| Confirm before discarding a scan with X/back; orphaned files cleaned (unreferenced, older than 24 h) | Built | `ScanService.cleanOrphans` |
| Camera at `veryHigh`; saved page renders capped at 3000 px (originals untouched); one decode per page render | Built | `renderPageInIsolate` |
| Crop corners shown on every capture before saving; editor reachable from the camera | Built | `capture_review_screen.dart`, `PageEditorScreen.capture` |
| No crop when the page fills/hugs the frame or no edges are found (told to the user) | Built | `DocumentDetector.coversFrame`, `ScanService.detectCrop` |
| Live overlay: page guide in every mode, dark+light outline, corner dots | Built | `quad_painter.dart` |
| Blur / low-light detection | Built | Laplacian variance, mean luma |
| Motion detection | Partial | Implied by stability tracker |
| Multi-page batch, import gallery images, import PDF | Built | |
| Interrupted session recovery | Built | `scan_sessions` table + prompt on Home |
| Perspective correction, manual crop with magnifier | Built | `ImageOps.warpPerspective`, `page_editor_screen.dart` |
| Auto orientation (text-direction detection) | Planned (P2) | Manual rotate is built |
| Modes: document, book (spread split), ID card (front/back → A4), passport, receipt, whiteboard, business card, photo, QR | Built | `scan_mode.dart` |
| Modes: international IDs, licences, permits, bank cards, invoices, contracts, certificates, notes, historical docs, presentations, handwriting, Mega Scan | Planned (P2) | Mostly presets over existing modes; Mega Scan needs streaming export |
| Book curvature dewarping, finger removal | Planned (P3) | Needs a model (ONNX); will flag reconstructed areas |

## 5. Image enhancement

| Feature | Status |
|---|---|
| 14 filters (Original … Night) | Built — `enhancement.dart` |
| Adaptive threshold, background whitening, illumination/shadow normalisation, sharpening, brightness/contrast/saturation/exposure/gamma | Built |
| Non-destructive recipes, before/after (press and hold), apply to all pages | Built |
| Glare, moiré, bleed-through, stain/crease reduction, photo restoration | Planned (P3) |

## 6. OCR

| Feature | Status |
|---|---|
| Offline Arabic + English (+ mixed) | Built — Tesseract `ara+eng` bundled (`ocr_service.dart`) |
| Offline Latin languages (fast) | Built — ML Kit (has no Arabic model) |
| Confidence scores, uncertain-line list, reading order incl. RTL columns | Built — `ocr_models.dart`, `hocr_parser.dart` |
| Searchable PDF (invisible text layer, Arabic font embedded) | Built — `pdf_builder.dart`; verified extractable with pdfminer |
| Full-text search across OCR, Arabic diacritics-insensitive | Built — FTS5 + `arabic_normalizer.dart` |
| Server OCR fallback | Built — `POST /v1/ocr` |
| 40+ languages | Partial — add `*.traineddata` per language (docs/OCR.md); download-on-demand planned (P2) |
| Table recognition, DOCX/XLSX/HTML/JSON/CSV OCR export | Planned (P2) — TXT/share and searchable PDF are built |
| Handwriting | Planned (P3) |

## 7–8. PDF editor and conversion

| Feature | Status |
|---|---|
| Create PDF from scans: A3–A6, Letter, Legal, business card, custom, margins, 1/2/4/6 per page, grayscale, size estimate, print | Built |
| AES-256 password PDFs, print/copy permissions, offline | Built — own R6 handler (`pdf_aes256_encryption.dart`), verified with pikepdf |
| Merge, split, extract, delete, duplicate, reorder, rotate pages | Built — PDFium via pdfrx (`pdf_toolkit.dart`) |
| Unlock with correct password | Built |
| Compression (lossless + 3 lossy levels) with size estimate | Built |
| PDF → JPG/PNG, images → PDF | Built |
| Lossless protect / optimise / metadata on server | Built — `/v1/pdf/*` (pikepdf) |
| Office ↔ PDF, PDF → Word | Built (server, LibreOffice). PDF→Word layout fidelity is limited |
| PDF viewer with zoom, text editing, forms, bookmarks, links, headers/footers, page numbers, redaction, PDF/A | Planned (P2: viewer, page numbers, headers, redaction, PDF/A via server; P3: text editing, forms) |
| HEIC/WebP/TIFF → PDF | Partial — accepted by importer where the platform decodes them |

## 9–11. Annotation, signatures, watermarks — Planned (P2)
Tool tiles exist and say "planned". Signature capture + placement and text/image
watermarks (non-destructive, stored as page overlays in the recipe) are the
first P2 items. Visual signatures will be clearly distinguished from
certificate-based digital signatures (PAdES, server-side, P3).

## 12. AI assistant

| Feature | Status |
|---|---|
| Ask questions about a document, answers cite pages | Built — `POST /v1/ai/ask` (Claude), app flow with two-step consent |
| Summaries, extraction, classification, naming, tags, dates, flashcards, translation, comparison, tamper assessment (probabilistic) | Planned (P2) — same endpoint pattern with a task-specific schema |

## 13. ID photo studio — Planned (P2)

## 14. Document management

| Feature | Status |
|---|---|
| Home dashboard, recent, favourites, all docs, folders (nested in schema), tags, list/grid, multi-select bulk actions, rename, duplicate, move, recycle bin with restore/purge, sorting, storage stats, duplicate detection (SHA-256), version snapshots | Built |
| Password-locked folders | Built (biometric/PIN gate) |
| Archive UI, version history UI | Partial — repository supports both |

## 15–16. Cloud, sharing, collaboration, migration

| Feature | Status |
|---|---|
| Supabase schema, RLS on every table, private storage bucket with per-user policies | Built |
| LoloScan Cloud account: magic link, Google, Apple, guest mode, sign out everywhere, account deletion | Built (needs Supabase project) |
| Migration Center: CamScanner and other apps, share/files/folders/ZIP/cloud, 14-step wizard | Built — see docs/MIGRATION_GUIDE.md |
| Cloud Storage Center: Google Drive, OneDrive, Dropbox, Box, Supabase, Nextcloud/WebDAV, S3 | Built — WebDAV and S3 tested on real servers; others need client ids (docs/CLOUD_SETUP.md) |
| Automatic incremental backup, encryption, `.loloscanbackup`, selective restore | Built — docs/BACKUP_RESTORE_GUIDE.md |
| Two-way sync, conflicts, cloud-only documents, mass-deletion guard | Built |
| Storage Manager | Built |
| Native share sheet, print | Built |
| Team folders, comments | Planned (P3) |
| iCloud | Not available on Android |

Full status by requirement: docs/FEATURE_PARITY.md.

## 18. QR & barcodes — Built
Scan with history, copy/share, never auto-open links; generate text/URL/Wi-Fi/email/contact codes.

## 19. UI/UX — Built
Material 3, light/dark/AMOLED, 6 accents, Arabic + English with full RTL,
5-tab nav with raised Scan, one-handed camera controls, empty states,
skeleton-free fast local queries. Tablet layouts: responsive grids; split
views planned (P2).

## 20. Security

| Feature | Status |
|---|---|
| App lock (fingerprint/face + PIN, PBKDF2 210k, Keystore/Keychain, backoff), auto-lock, app-switcher hiding, Android screenshot blocking | Built |
| No secrets in the app (dart-define, anon key only), server JWT verification via JWKS, rate limiting, upload size limits | Built |
| Encrypted local vault for locked folders (AES-256-GCM files) | Planned (P2) |
| Account deletion (`DELETE /v1/account`), portable encrypted export | Built |
| 2FA, device revocation UI | Planned (P2) |

## 21. Offline — every Built item in sections 3–8, 14, 18–20 works without internet.
Tiles that need a server are labelled "Needs internet" in the UI.

## 22. Monetisation

| Feature | Status |
|---|---|
| Plans, feature gates, `personal` edition unlocking all on-device features | Built — `entitlements.dart`, `--dart-define=LOLOSCAN_EDITION=personal` |
| Play Billing / StoreKit, restore, server receipt verification webhook | Planned (P2) |

## 23–24. Admin dashboard, desktop/web — Planned (P3)
The architecture keeps core logic in pure Dart (`lib/core`) so Windows,
macOS and web builds reuse it.

## Phases
- **P1 (done):** foundation above.
- **P2:** signatures, watermarks, annotations, PDF viewer, OCR exports (DOCX/XLSX/TXT/HTML), more scan presets, sync engine + Google/Apple sign-in, billing, encrypted vault, AI tasks, ID photo studio, account export/deletion.
- **P3:** OpenCV/ONNX vision (dewarp, glare, finger removal), handwriting, PDF text editing/forms, share links & teams, cloud drives, admin dashboard, desktop/web.
