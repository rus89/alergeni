import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val checkGovernmentDisclosure by tasks.registering(Exec::class) {
    group = "verification"
    description = "Verify the Serbian Play listing and the reachable in-app disclaimer."
    workingDir(rootProject.projectDir.parentFile)
    val properties = Properties().apply {
        rootProject.file("local.properties").inputStream().use { load(it) }
    }
    val windows = System.getProperty("os.name").startsWith("Windows", ignoreCase = true)
    val flutterBin = File(properties.getProperty("flutter.sdk"), if (windows) "bin/flutter.bat" else "bin/flutter")
    commandLine(
        flutterBin.absolutePath, "test", "--no-pub", "--reporter", "expanded",
        "test/android_listing_disclosure_test.dart", "test/government_disclosure_test.dart",
    )
}

tasks.named("preBuild") {
    dependsOn(checkGovernmentDisclosure)
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
val hasReleaseKeystore = keystorePropertiesFile.exists() &&
    keystoreProperties.getProperty("storeFile") != null &&
    keystoreProperties.getProperty("keyAlias") != null

android {
    namespace = "com.serbiaOpenData.udahni"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    dependencies {
        implementation("com.google.android.material:material:1.13.0")
        implementation("com.google.android.gms:play-services-location:21.0.1")
    }

    defaultConfig {
        applicationId = "com.serbiaOpenData.udahni"
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (hasReleaseKeystore) {
        signingConfigs {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = System.getenv("RELEASE_KEY_PASSWORD")
                    ?: keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = System.getenv("RELEASE_STORE_PASSWORD")
                    ?: keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}
