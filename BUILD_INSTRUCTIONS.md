# Build instructions — LoloScan

## Requirements
- Flutter 3.50.x (Dart 3.14), Android SDK 36 + NDK (installed by Gradle), JDK 17
- Xcode 26+ for iOS
- Python 3.12+ for the backend and brand tools

## Run
```bash
cd app
flutter pub get
flutter run                                          # guest mode, all offline features
flutter run --dart-define=LOLOSCAN_EDITION=personal  # unlock every on-device feature
```
Cloud features (optional):
```bash
flutter run --dart-define=SUPABASE_URL=https://<project>.supabase.co \
            --dart-define=SUPABASE_ANON_KEY=<publishable key> \
            --dart-define=LOLOSCAN_API_URL=https://api.example.com
```
Only public values go in dart-defines. Never pass a service-role key.

## Android release
1. Create an upload key once (keep it and its passwords outside the repo):
   `keytool -genkey -v -keystore ~/loloscan-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
2. Create `app/android/key.properties` (git-ignored):
   ```
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=/home/you/loloscan-upload.jks
   ```
3. Build:
   ```bash
   flutter build apk --release          # sideloadable APK
   flutter build appbundle --release    # AAB for Google Play
   ```
Without `key.properties` the release build is signed with the debug key: fine
for testing, rejected by Google Play.

## iOS
Open `app/ios/Runner.xcworkspace`, set your Team, bundle id `com.loloscan.app`,
then `flutter build ipa`.

## Brand assets
`python3 tools/brand/generate.py` regenerates `branding/`, Android mipmaps,
adaptive/monochrome icons, splash marks and the iOS icon set.

## Tests
```bash
cd app && flutter analyze && flutter test
cd backend/api && pip install -e ".[dev]" ruff && ruff check app tests && pytest
```
