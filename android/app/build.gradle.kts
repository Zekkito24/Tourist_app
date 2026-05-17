plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.android.libraries.mapsplatform.secrets-gradle-plugin")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.tourist_app"
    compileSdk = 36

    ndkVersion = flutter.ndkVersion

    defaultConfig {
        applicationId = "com.example.tourist_app"
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        
        // Handled dynamically via secrets-gradle-plugin using local.properties
        // Only retain this block if local.properties mapping is completely absent
        manifestPlaceholders["MAPS_API_KEY"] = "AIzaSyCHSq6ITZdGYydce409Zbc16Bmp5sNME40"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    
    kotlinOptions {
        jvmTarget = "17"
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}