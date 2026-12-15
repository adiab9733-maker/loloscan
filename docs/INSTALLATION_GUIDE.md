# Installation guide (Android)

**File:** `LoloScan-v1.2.0-Universal-Release.apk` · Android 8.0 (API 26) or
newer · ARM phones and tablets (arm64-v8a and armeabi-v7a; nearly every
Android device). x86 Chromebooks/emulators are not supported by this APK.

1. Copy the APK to the phone (or download it there).
2. Open it. If Android asks, allow *Install unknown apps* for the app you
   opened it from (Files, Chrome, Drive…).
3. Tap **Install**, then **Open**.

**Upgrading from 1.1.0:** 1.1.0 was signed with a development key and 1.2.0
with the permanent release key, so Android will refuse to update in place
("App not installed" / "package conflicts"). Before uninstalling 1.1.0, if it
holds documents you want, export them (share as PDF) or create a backup file.
Then uninstall 1.1.0, install 1.2.0 and import/restore. Future versions
signed with the same release key will update normally.

Check the file before installing (optional):
```
sha256sum LoloScan-v1.2.0-Universal-Release.apk
```
and compare with BUILD_REPORT.md.

## First steps
- Scan, OCR and PDF tools work offline with no account.
- **Settings → Migration Center** to bring documents from CamScanner or other apps.
- **Settings → Cloud Storage** to connect WebDAV/Nextcloud or S3 right away.
  Google Drive, OneDrive, Dropbox, Box and LoloScan Cloud show "Not configured
  in this build" until the build is made with their client ids (CLOUD_SETUP.md).
- **Settings → Backup & Restore** for automatic or file backups.

## Permissions
Camera (scanning), notifications (backup/sync results), network state (Wi-Fi
only option), run at startup (re-schedule backups after reboot), biometrics
(app lock). Microphone appears in the manifest because the camera plugin
declares it; LoloScan never records audio. Read-storage permissions come from
the file and image picker plugins (older Android versions); LoloScan never asks
for all-files access and reaches files through the system pickers and share.
