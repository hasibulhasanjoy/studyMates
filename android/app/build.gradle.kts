import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing material lives in the git-ignored android/key.properties.
// Never commit it or the keystore; see docs/RELEASE.md. Debug and profile
// builds never read these values.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
val releaseStoreFile: File? = keystoreProperties.getProperty("storeFile")?.let { file(it) }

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

    signingConfigs {
        // Only the values from key.properties: there is deliberately no debug
        // fallback. The task-graph check below fails a release build with a
        // clear message when the file or the keystore is missing.
        create("release") {
            if (keystorePropertiesFile.exists()) {
                storeFile = releaseStoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            // R8 stays on. Flutter adds proguard-android-optimize.txt and its
            // own flutter_proguard_rules.pro; proguard-rules.pro adds the app
            // keeps needed by flutter_local_notifications (see the file).
            proguardFiles("proguard-rules.pro")
        }
    }
}

// Fail release builds with a clear message when signing material is absent.
// The check runs only when a release task is in the graph, so debug/profile
// builds, analyze and tests keep working without key.properties.
gradle.taskGraph.whenReady {
    val buildingRelease = allTasks.any { task ->
        val name = task.name
        (name.startsWith("assemble") || name.startsWith("bundle") ||
            name.startsWith("package") || name.startsWith("install")) &&
            name.endsWith("Release")
    }
    if (buildingRelease) {
        if (!keystorePropertiesFile.exists()) {
            throw GradleException("android/key.properties not found; release builds must be signed")
        }
        if (releaseStoreFile == null || !releaseStoreFile.exists()) {
            val path = releaseStoreFile?.absolutePath ?: "<storeFile unset>"
            throw GradleException("Release keystore not found at $path; release builds must be signed")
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
