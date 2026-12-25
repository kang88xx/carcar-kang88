import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.kang88.carcar"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.kang88.carcar"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The upload key stays outside Git. android/key.properties (ignored) points at it:
    //   storeFile=<absolute path to the .jks>, storePassword, keyAlias, keyPassword
    // Write storeFile with forward slashes; a properties file treats backslashes as escapes.
    // Without that file a release build stays unsigned; it never falls back to the debug certificate.
    val keystoreProperties = Properties()
    val keystorePropertiesFile = rootProject.file("key.properties")
    val hasReleaseKey = keystorePropertiesFile.exists()
    if (hasReleaseKey) {
        keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
        for (name in listOf("storeFile", "storePassword", "keyAlias", "keyPassword")) {
            require(!keystoreProperties.getProperty(name).isNullOrBlank()) {
                "android/key.properties is missing $name"
            }
        }
        require(file(keystoreProperties.getProperty("storeFile")).exists()) {
            "The keystore named in android/key.properties does not exist"
        }
    }

    signingConfigs {
        if (hasReleaseKey) {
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
            signingConfig = if (hasReleaseKey) signingConfigs.getByName("release") else null
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("com.google.mlkit:text-recognition-korean:16.0.1")
    implementation("com.google.firebase:firebase-messaging:26.0.1")
}
