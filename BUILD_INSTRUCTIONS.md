# Build instructions — LoloScan

## Requirements
- Flutter 3.50.x (Dart 3.14), Android SDK platform 37 (compileSdk) and 36 (targetSdk), build-tools 36, NDK (installed by Gradle), JDK 21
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
3. Build (ARM only: arm64-v8a + armeabi-v7a; x86 libraries are excluded in Gradle):
   ```bash
   flutter build apk --release --target-platform android-arm,android-arm64 \
     --dart-define=LOLOSCAN_EDITION=personal            # universal ARM APK
   flutter build appbundle --release --target-platform android-arm,android-arm64 \
     --dart-define=LOLOSCAN_EDITION=personal            # AAB for Google Play
   ```
   Add the cloud dart-defines from `.env.example` / `docs/CLOUD_SETUP.md` to enable providers.
4. Verify:
   ```bash
   BT=$ANDROID_HOME/build-tools/36.0.0
   $BT/aapt2 dump badging build/app/outputs/flutter-apk/app-release.apk | grep -E "package|Sdk|native-code"
   $BT/apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
   sha256sum build/app/outputs/flutter-apk/app-release.apk
   ```
Never overwrite or delete an existing release keystore: an app signed with a
new key cannot update installs signed with the old one.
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
pip install wsgidav cheroot "moto[server]" && tools/test/cloud_servers.sh   # real WebDAV + S3
```
See docs/TESTING.md.
