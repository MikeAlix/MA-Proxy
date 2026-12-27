import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing. `key.properties` lives in android/ (module-parent) and points at the
// keystore. It is committed for this delivery build; rotate it before store publication.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.maproxy.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.maproxy.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // 1.1.0's split-per-abi APKs used version codes 2002 (arm64) / 1002
        // (armv7).  Offset the normal build number by 2000 so 1.1.1 (2003)
        // installs as an upgrade over either old APK instead of a downgrade.
        versionCode = 2000 + flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
            // Sign with JAR (v1) + APK Signature Scheme v2 and v3.  Modern
            // Android only needs v2+, but v1 + v2 + v3 is the most compatible
            // combination for OEM installers and security scanners (ColorOS /
            // realme UI "verification" step, sideloading tools, etc.).
            enableV1Signing = true
            enableV2Signing = true
            enableV3Signing = true
            enableV4Signing = false
        }
    }

    buildTypes {
        release {
            signingConfig =
                if (keystorePropertiesFile.exists()) {
                    signingConfigs.getByName("release")
                } else {
                    // Still buildable without the delivery keystore (debug-signed).
                    signingConfigs.getByName("debug")
                }
            // Keep the Go/gomobile bindings untouched: no R8 shrinking of core classes.
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }

    packaging {
        jniLibs {
            // Hiddify-core AAR ships arm64-v8a, armeabi-v7a, x86, x86_64. Flutter builds for
            // arm64-v8a/armeabi-v7a only; drop the emulator/x86 ABIs.
            //
            // `build-android.ps1` builds the primary `arm64` and `universal`
            // APKs with legacy packaging (`useLegacyPackaging=true`): native libs
            // are compressed and extracted at install, keeping the primary
            // download around 58 MB. The optional `arm64-uncompressed` build sets
            // this to false for uncompressed, page-aligned libraries and a faster
            // first start (about 158 MB).
            val legacyPackaging = (
                System.getenv("MA_LEGACY_PACKAGING")
                    ?: (project.findProperty("legacyNativePackaging") as String?)
                    ?: "false"
                ).toBoolean()
            useLegacyPackaging = legacyPackaging
            // The Hiddify-core AAR carries all four ABIs; Flutter's
            // --target-platform only filters Flutter's own engine libs, so the
            // AAR's foreign ABIs are excluded explicitly for single-ABI builds
            // (`-PmaAbi=arm64` / `-PmaAbi=armv7`).  Universal builds keep both.
            val maAbi = (
                System.getenv("MA_ABI")
                    ?: (project.findProperty("maAbi") as String?)
                    ?: ""
                ).trim().lowercase()
            val abiExcludes = when (maAbi) {
                "arm64" -> listOf("lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**")
                "armv7" -> listOf("lib/arm64-v8a/**", "lib/x86/**", "lib/x86_64/**")
                // x86_64 is only used for emulator testing builds.
                "x64" -> listOf("lib/arm64-v8a/**", "lib/armeabi-v7a/**", "lib/x86/**")
                else -> listOf("lib/x86/**", "lib/x86_64/**")
            }
            excludes += abiExcludes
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

dependencies {
    // Hiddify-core 6.2.1 Android library (Kotlin/gomobile bindings, com.hiddify.core), from
    // https://github.com/hiddify/hiddify-core/releases/download/v6.2.1/hiddify-lib-android.tar.gz
    implementation(files("libs/hiddify-core.aar"))
}
