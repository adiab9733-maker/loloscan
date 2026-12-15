# Migration guide: CamScanner and other scanner apps

LoloScan imports **copies** of files that you export or share from another
app. It never opens another app's private storage, never asks for your
CamScanner (or any other) password, and never changes or deletes the
originals. Android's storage rules are respected: LoloScan only sees files
you share to it or a folder you pick in the system picker.

Open it from **Settings → Migration Center**, the Home banner, or by sharing
files to LoloScan from any app.

## From CamScanner (نقل المستندات من CamScanner)
**Method 1, share (fastest).** In CamScanner select documents → Share → PDF
(or JPG) → LoloScan. The import wizard opens with the files.

**Method 2, folder.** Save/export the documents from CamScanner to a folder
(for example `Documents/CamScanner`; internal storage, SD card or USB OTG all
work). In LoloScan choose *Import from CamScanner → Choose folder*. Android
asks once for access to that folder only. Sub-folders become LoloScan folders.

**Method 3, cloud.** Send the PDFs from CamScanner to Google Drive, OneDrive
or Dropbox. In LoloScan connect the same account (Cloud Storage), open the
folder and choose *Import*.

## From other apps
Adobe Scan, Microsoft Lens, Genius Scan, SwiftScan, Tiny Scanner, vFlat,
Scanner Pro, Google Drive scans and others: use their Share/Export as PDF or
images, then share to LoloScan or pick the export folder (usually
`Documents` or `Download`). The source app is recognised from folder and
file names and recorded with each imported document.

## Supported input
PDF (including password-protected: you're asked for the password), JPEG,
PNG, TIFF (multi-page split into pages), WebP, HEIC/HEIF (original kept,
JPEG working copy made on Android 9+), ZIP archives (nested folders kept),
and `.loloscanbackup` (routed to Restore). Files are identified by content
(magic bytes), not by extension.

## The wizard
1. Choose source (share, files, folder, ZIP, cloud).
2. Copy into a private staging area (originals untouched).
3. Analyse: type sniffing, PDF probing (pages, encryption), SHA-256 hashing.
4. Duplicate detection against your library and within the selection.
5. Preview with selection, counts, sizes, free-space check.
6. Options: destination folder, keep folder structure, group images into
   documents, duplicate policy (skip / import anyway / keep both).
7. Passwords for protected PDFs.
8. Import with progress: pause, resume, cancel; survives app restarts.
9. Automatic retry (3 attempts with backoff) for transient errors.
10. Low-storage guard: stops before the device runs out of space.
11. Verification: each kept file is re-read and its SHA-256 compared.
12. Provenance kept: source app, original file name, original dates.
13. Report with imported / duplicates / skipped / failed counts and an
    exportable error log; *Retry failed* re-queues only failures.
14. History in *Migration history*.

Preserved: file names (as titles), page order (natural sort: `2` before
`10`), folder hierarchy, original modification dates, PDF text layer (as
searchable OCR text), and the original bytes of every PDF and image (so
annotations, signatures, watermarks and metadata embedded in the PDF stay
exactly as they were). Not available: CamScanner's private database (tags,
its own OCR edits), because Android does not let other apps read it.
