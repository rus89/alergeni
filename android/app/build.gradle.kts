import java.util.Properties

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
if (keystorePropertiesFile.isFile) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

val releaseKeystore = keystoreProperties.getProperty("storeFile")
    ?.takeUnless { it.isBlank() }
    ?.let { file(it) }
val releaseKeyAlias = keystoreProperties.getProperty("keyAlias")
val releaseStorePassword = System.getenv("RELEASE_STORE_PASSWORD")
    ?: keystoreProperties.getProperty("storePassword")
val releaseKeyPassword = System.getenv("RELEASE_KEY_PASSWORD")
    ?: keystoreProperties.getProperty("keyPassword")
val missingReleaseSigningInputs = listOfNotNull(
    "storeFile".takeIf { releaseKeystore == null },
    "keyAlias".takeIf { releaseKeyAlias.isNullOrBlank() },
    "RELEASE_STORE_PASSWORD (or storePassword)".takeIf { releaseStorePassword.isNullOrBlank() },
    "RELEASE_KEY_PASSWORD (or keyPassword)".takeIf { releaseKeyPassword.isNullOrBlank() },
)

val checkReleaseUploadSigning by tasks.registering {
    doLast {
        if (missingReleaseSigningInputs.isNotEmpty()) {
            throw GradleException(
                "Release upload signing is missing ${missingReleaseSigningInputs.joinToString()}. " +
                    "Configure android/key.properties and run ./scripts/build-release.sh."
            )
        }
        if (releaseKeystore?.isFile != true) {
            throw GradleException("Release upload keystore not found. Check storeFile in android/key.properties.")
        }
    }
}

tasks.configureEach {
    if (name == "preReleaseBuild") {
        dependsOn(checkReleaseUploadSigning)
    }
}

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

    signingConfigs {
        create("release") {
            keyAlias = releaseKeyAlias
            keyPassword = releaseKeyPassword
            storeFile = releaseKeystore
            storePassword = releaseStorePassword
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
