import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: android/key.properties (never committed). Without it,
// release builds are signed with the debug key so they still install.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

android {
    namespace = "com.essdeegroups.hr"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.essdeegroups.hr"
        minSdk = 24 // Android 7.0; pinned so a Flutter upgrade can't drop phones silently
        targetSdk = flutter.targetSdkVersion
        // From pubspec.yaml "version: x.y.z+code".
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The flavors set the app name with resValue (off by default since AGP 8).
    buildFeatures {
        resValues = true
    }

    // Run / build with --flavor staging or --flavor prod (see README).
    flavorDimensions += "env"
    productFlavors {
        create("staging") {
            dimension = "env"
            applicationIdSuffix = ".staging" // installs next to prod
            resValue("string", "app_name", "Essdee HR (Staging)")
            manifestPlaceholders["usesCleartextTraffic"] = "true" // http:// dev server
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Essdee HR")
            manifestPlaceholders["usesCleartextTraffic"] = "false" // HTTPS only
        }
    }

    signingConfigs {
        if (keyProperties.isNotEmpty()) {
            create("release") {
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
        // Same key as release, so `flutter run` installs over a release APK
        // (and back) without "signatures do not match".
        debug {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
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
