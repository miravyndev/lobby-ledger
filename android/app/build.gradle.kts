plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.miravyndev.lobbyledger"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.miravyndev.lobbyledger"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // No ndk.abiFilters here on purpose: the Flutter Gradle Plugin sets
        // them to the ABIs Flutter actually ships an engine for
        // (armeabi-v7a, arm64-v8a, x86_64) for universal builds, and AGP
        // rejects abiFilters next to the splits used by --split-per-abi.
    }

    sourceSets {
        getByName("main") {
            java.srcDirs("src/main/kotlin")
        }
    }

    buildTypes {
        release {
            // Debug signing keeps sideloaded CI artifacts installable; swap in
            // a release keystore when this goes to a store.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.biometric:biometric:1.1.0")
}

flutter {
    source = "../.."
}
