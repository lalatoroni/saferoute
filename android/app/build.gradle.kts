plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.saferoute.saferoute"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.saferoute.saferoute"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // valhalla-mobile braucht mindestens API 24 (Spike #13).
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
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

flutter {
    source = "../.."
}

dependencies {
    // On-Device-Routing (#17): Valhalla auf dem Gerät, MIT-Lizenz.
    // https://github.com/Rallista/valhalla-mobile
    // Kachelformat muss zu appValhallaVersion (Valhalla 3.9.2) passen.
    implementation("io.github.rallista:valhalla-mobile:0.6.6")
    // valhalla-mobile zieht die Konfig-/Modellklassen nur als runtime-Abhängigkeit
    // mit; MainActivity braucht ValhallaConfigFactory aber zur Compile-Zeit.
    implementation("io.github.rallista:valhalla-models-config:0.6.0")
    implementation("io.github.rallista:valhalla-models:0.6.0")
}
