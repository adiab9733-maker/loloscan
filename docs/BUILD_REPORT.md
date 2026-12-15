# Build report — LoloScan 1.2.0 (build 3)

Built 2026-12-15 in the build container: Flutter 3.50.3 · Dart 3.14.3 ·
Gradle 9.5 · JDK 21 · Android build-tools 36.0.0 · platform android-37.0.
Every value below was read from the actual files with aapt2, apksigner,
keytool, unzip and sha256sum.

## Universal APK
| Field | Value |
|---|---|
| File | `LoloScan-v1.2.0-Universal-Release.apk` |
| Size | 112020997 bytes (107MB) |
| SHA-256 | `cd9f6a87823b75c040a8162d1c16fc12c5fe70d666585b1f90b685e45b037d0a` |
| Package | `com.loloscan.app` |
| Version | 1.2.0 (versionCode 3) |
| minSdk / targetSdk / compileSdk | 26 (Android 8.0) / 36 / 37 |
| ABIs | arm64-v8a, armeabi-v7a (libflutter.so + libapp.so present in both) |
| Signing | Release key, APK Signature Scheme v2 verified |
| Certificate | CN=LoloScan, O=LoloScan, C=EG · RSA 4096 |
| Cert SHA-256 | `AE:32:A5:C4:16:81:2F:92:AF:1D:18:96:2F:6E:7E:FD:26:87:BB:B4:0E:D7:E0:22:63:A8:C4:12:17:7A:84:AC` |
| Cert SHA-1 | `05:40:08:D7:77:07:87:B6:23:D4:8A:F8:C5:38:CE:EE:A4:9E:AE:46` |
| Edition define | `LOLOSCAN_EDITION=personal` (all on-device features, no billing) |
| Cloud defines | none (providers needing client ids show "Not configured in this build") |

## App bundle
| Field | Value |
|---|---|
| File | `LoloScan-v1.2.0.aab` |
| Size | 86285596 bytes (83MB) |
| SHA-256 | `c5b6af85986fd7c1dc085600f556cec6a6e293fea213d2da9fa6a0c634481a95` |
| ABIs | arm64-v8a, armeabi-v7a |
| Signing | Same release key (jarsigner certificate matches) |

## Commands
```bash
flutter build apk --release --target-platform android-arm,android-arm64 --dart-define=LOLOSCAN_EDITION=personal
flutter build appbundle --release --target-platform android-arm,android-arm64 --dart-define=LOLOSCAN_EDITION=personal
```

## Build fixes made for this release
- compileSdk raised to 37 and core library desugaring enabled
  (flutter_local_notifications 23 and androidx.core 1.19 require them).
- x86/x86_64 native libraries excluded: plugins ship them without the Flutter
  engine for those ABIs, which would install but crash on x86 devices.

## Permissions (from the manifest)
CAMERA, INTERNET, ACCESS_NETWORK_STATE, POST_NOTIFICATIONS,
RECEIVE_BOOT_COMPLETED, USE_BIOMETRIC, USE_FINGERPRINT, VIBRATE, WAKE_LOCK,
FOREGROUND_SERVICE, FOREGROUND_SERVICE_SHORT_SERVICE (WorkManager),
READ_EXTERNAL_STORAGE, WRITE_EXTERNAL_STORAGE (≤ API 28), RECORD_AUDIO
(declared by the camera plugin; never used).

## Feature verification
| Area | Implemented | Verified by automated tests | Not verified (reason) |
|---|---|---|---|
| Migration Center and wizard | Yes | Planner, runner, duplicates, resume, 2,000 files, schema upgrade | Share sheet, SAF picker, HEIC on device (no device) |
| WebDAV / Nextcloud, S3 | Yes | Real servers (wsgidav, moto) | Commercial endpoints |
| Google Drive, OneDrive, Dropbox, Box | Yes | Mocked provider APIs (upload resume, sessions, refresh) | Live accounts (no client ids) |
| LoloScan Cloud | Yes | Backend deletion and Box exchange | Live Supabase project |
| Backup (cloud + file) | Yes | Encryption, tamper, incremental, prune, restore | WorkManager schedules on device |
| Sync | Yes | Conflicts, deletions, mass-delete guard, cloud-only | Multi-device on real phones |
| Storage Manager, Account, Privacy screens | Yes | Analyzer + smoke test of Settings | On-device UI |
| iCloud | No | — | Not available on Android |

## Known limitations
- Cloud providers other than WebDAV/S3 need client ids at build time.
- No phone or emulator was available, so the APK was verified structurally
  (manifest, signature, ABIs, alignment) but not run.
- Background schedules are approximate; Android may defer them (Doze).
- CamScanner's internal database (tags, OCR edits) cannot be read by other
  apps; documents come over through its PDF/image export.
- 1.1.0 test installs were signed with a development key: uninstall once.
