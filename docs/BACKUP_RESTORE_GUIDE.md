# Backup and restore

Open **Settings → Backup & Restore**.

## Cloud backup (automatic)
1. Connect an account in Cloud Storage (Google Drive, OneDrive, Dropbox, Box,
   WebDAV/Nextcloud, S3-compatible, or LoloScan Cloud).
2. Choose it as destination and turn on **Allow uploading documents to my
   cloud**. Nothing is uploaded before this consent.
3. Pick a schedule: manual, after each scan, hourly, daily or weekly
   (Android WorkManager; exact times are chosen by Android to save battery).
4. Conditions: Wi-Fi only (default), allow mobile data, only while charging.
5. Optional encryption with your own password (needed to include
   signatures). The password is kept in the Android Keystore so scheduled
   backups can run; LoloScan cannot recover it if you forget it.

Backups are incremental and content-addressed: each file is uploaded once
(`objects/<sha256>`), each run writes a snapshot listing the files, and the
snapshot is verified against the cloud after upload. Old snapshots beyond the
retention count are pruned, and unreferenced objects are garbage-collected.
Failures raise a notification and retry automatically.

## Portable backup file (`.loloscanbackup`)
*Export backup file* creates one file with all documents, folders, tags and
OCR text, verified after writing, and opens the share sheet.

Format: `LOLOSCANBK` magic, container version, header JSON (readable without
the password, authenticated), then a ZIP payload. With a password the payload
is AES-256-GCM in 1 MiB chunks; key from PBKDF2-HMAC-SHA256 with 600,000
iterations and a random salt. Tampering, truncation or a wrong password are
detected and reported; nothing is restored from a damaged file.

## Restore
From a file or from a cloud snapshot (any device's). You choose which
documents to restore and what happens when a document already exists:
- **Keep both** (default): the backup copy is added as a new document.
- **Skip**.
- **Replace**: needs a second confirmation; the current copy moves to the
  recycle bin first, so nothing is lost.
Restored files always get new file names; existing files are never
overwritten. App preferences can optionally be restored; security settings
(PIN, app lock) never are.

## What is not in backups
Cloud sign-in tokens and passwords, the app-lock PIN, and signatures unless
encryption is on.
