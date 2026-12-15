import java.util.Properties

// Release signing: read from android/key.properties (git-ignored). When it is
// absent the release build falls back to the debug key (not Play-uploadable).
val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.loloscan.app"
    // flutter_local_notifications 23 and androidx.core 1.19 need API 37 to
    // compile against; targetSdk (runtime behaviour) stays at Flutter's default.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    // Ship ARM only (arm64-v8a + armeabi-v7a). Release builds are made with
    // --target-platform android-arm,android-arm64, but plugins still bundle
    // x86 .so files without the Flutter engine for those ABIs, which would
    // let an x86 device install a build that cannot start. (Flutter's Gradle
    // plugin resets ndk.abiFilters, so exclude the files instead.)
    packaging {
        jniLibs {
            excludes += listOf("lib/x86_64/**", "lib/x86/**")
            // Store native libraries compressed in the APK (download size
            // roughly halves). Android extracts them once at install time.
            // Play Store builds from the AAB choose their own packaging.
            useLegacyPackaging = true
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.loloscan.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Android 8.0+. Adaptive icons, ImageDecoder fallbacks and WorkManager
        // constraints all behave consistently from API 26.
        minSdk = 26
        // OAuth redirect for flutter_appauth (Google Drive, OneDrive, Dropbox, Box).
        manifestPlaceholders["appAuthRedirectScheme"] = "com.loloscan.app"
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystoreProperties.containsKey("storeFile")) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            // Keep native symbol tables for crash reports (shipped as a
            // separate file inside the AAB, not in the installed app).
            ndk { debugSymbolLevel = "SYMBOL_TABLE" }
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// ML Kit text recognition through Google Play services ("thin" variant):
// same API and model, but the model is downloaded and shared by Play
// services instead of being bundled (~12 MB per ABI). Offline English OCR
// stays available from first launch through the bundled Tesseract model.
configurations.all {
    exclude(group = "com.google.mlkit", module = "text-recognition")
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation("com.google.android.gms:play-services-mlkit-text-recognition:19.0.1")
}
