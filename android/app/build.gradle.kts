plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.hasibul.studymates"
    // flutter_local_notifications 23.x requires compileSdk 37 at a minimum
    // (this does not change minSdk or targetSdk).
    compileSdk = 37
    // Pinned to the NDK installed on the build machine; the Flutter default
    // (28.2.13676358) is a broken stub here and sdkmanager cannot fetch it.
    // Restore `ndkVersion = flutter.ndkVersion` once the Android SDK is repaired.
    ndkVersion = "30.0.16248370"

    compileOptions {
        // Required by flutter_local_notifications (core library desugaring).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Package id suggested by the spec; the owner confirms it before publishing anywhere.
        // Kept through the StudyMate rename: changing it would install a separate app
        // and cut the new install off from existing data.
        applicationId = "com.hasibul.studymates"
        // Spec A2: minSdk 26, targetSdk the latest stable (Flutter tracks the latest stable SDK).
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // Version asked for by the flutter_local_notifications 23.0.1 README.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
