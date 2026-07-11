plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val rootGoogleServicesFile = file("google-services.json")
val developmentGoogleServicesFile = file("src/development/google-services.json")
val productionGoogleServicesFile = file("src/production/google-services.json")
val hasRootGoogleServicesConfig = rootGoogleServicesFile.isFile
val hasCompleteFlavorGoogleServicesConfig =
    developmentGoogleServicesFile.isFile && productionGoogleServicesFile.isFile
val hasAnyFlavorGoogleServicesConfig =
    developmentGoogleServicesFile.isFile || productionGoogleServicesFile.isFile
val hasPartialFlavorGoogleServicesConfig =
    hasAnyFlavorGoogleServicesConfig && !hasCompleteFlavorGoogleServicesConfig
val shouldApplyFirebasePlugins =
    hasRootGoogleServicesConfig || hasCompleteFlavorGoogleServicesConfig

check(!hasPartialFlavorGoogleServicesConfig || hasRootGoogleServicesConfig) {
    "Firebase Android setup requires either android/app/google-services.json " +
        "or both development and production flavor files."
}

if (shouldApplyFirebasePlugins) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

android {
    namespace = "com.example.launchkit"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.launchkit"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "environment"
    productFlavors {
        create("development") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appName"] = "LaunchKit Dev"
            manifestPlaceholders["admobAppId"] =
                "ca-app-pub-3940256099942544~3347511713"
        }
        create("production") {
            dimension = "environment"
            manifestPlaceholders["appName"] = "LaunchKit"
            // Replace before enabling production ads.
            manifestPlaceholders["admobAppId"] =
                "ca-app-pub-0000000000000000~0000000000"
        }
    }

    buildTypes {
        release {
            // Debug signing keeps local release-flavor builds credential-free.
            signingConfig = signingConfigs.getByName("debug")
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
