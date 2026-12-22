plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    // The package id Hassan has not chosen yet. It is the one value to change the
    // day he picks a real one - here, in the manifest's relative activity name it
    // does not appear, and in the kotlin source directory.
    namespace = "com.example.movzi_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.movzi_app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // One place for the version: pubspec.yaml's `version: 1.0.0+2001`. A split
        // build would add 1000 * the ABI index on top of this, which is why the
        // pilot ships one arm64 APK instead.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // The pilot phones are arm64. Building only that ABI keeps the APK to one
        // engine instead of three.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    // Two products, one codebase (spec section 2, smallest safe migration).
    // The flavor decides the application id, the name and the icon; the Dart
    // entry point and MOVZI_PRODUCT are passed on the command line, because
    // Gradle cannot pick a Dart target. Both can be installed side by side on
    // one phone, which is what Hassan needs for the demo.
    flavorDimensions += "product"
    productFlavors {
        create("customer") {
            dimension = "product"
            applicationId = "com.example.movzi_app"
        }
        create("driver") {
            dimension = "product"
            // A suffix, so the driver build never collides with the customer
            // build already installed on the same phone.
            applicationId = "com.example.movzi_app.driver"
        }
    }

    buildTypes {
        release {
            // The pilot signs with the debug key: no keystore lives in this repo and
            // none should. Release signing steps are in docs/BUILD.md - swap this one
            // line for a signingConfigs.release block once Hassan owns an upload key.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    packaging {
        jniLibs {
            // Legacy packaging extracts the native libraries at install time instead
            // of mapping them from the APK. It is the setting the pilot builds were
            // made with, and it is the one that keeps working on the older phones in
            // the field.
            useLegacyPackaging = true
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
