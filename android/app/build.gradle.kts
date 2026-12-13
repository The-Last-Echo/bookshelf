import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingPropertyFile = rootProject.file("key.properties")
val signingPropertyNames = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val signingEnvironmentNames = mapOf(
    "storeFile" to "ANDROID_KEYSTORE_FILE",
    "storePassword" to "ANDROID_KEYSTORE_PASSWORD",
    "keyAlias" to "ANDROID_KEY_ALIAS",
    "keyPassword" to "ANDROID_KEY_PASSWORD",
)
val releaseSigningValues =
    if (signingPropertyFile.isFile) {
        val properties =
            Properties().apply {
                signingPropertyFile.inputStream().use { load(it) }
            }
        signingPropertyNames.associateWith { properties.getProperty(it) }
    } else {
        signingEnvironmentNames.mapValues { (_, environmentName) ->
            System.getenv(environmentName)
        }
    }
val hasReleaseSigningSource =
    signingPropertyFile.isFile || releaseSigningValues.values.any { !it.isNullOrBlank() }
val missingSigningValues =
    signingPropertyNames.filter { releaseSigningValues[it].isNullOrBlank() }

if (hasReleaseSigningSource && missingSigningValues.isNotEmpty()) {
    val missingNames =
        if (signingPropertyFile.isFile) {
            missingSigningValues.joinToString()
        } else {
            missingSigningValues.joinToString { signingEnvironmentNames.getValue(it) }
        }
    throw GradleException("Incomplete release signing configuration; missing: $missingNames")
}

android {
    namespace = "io.github.thelastecho.bookshelf"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    val releaseSigningConfig =
        if (hasReleaseSigningSource) {
            signingConfigs.create("release") {
                storeFile = file(releaseSigningValues.getValue("storeFile")!!)
                storePassword = releaseSigningValues.getValue("storePassword")
                keyAlias = releaseSigningValues.getValue("keyAlias")
                keyPassword = releaseSigningValues.getValue("keyPassword")
            }
        } else {
            null
        }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.thelastecho.bookshelf"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
        }
        release {
            if (releaseSigningConfig != null) {
                signingConfig = releaseSigningConfig
            }
        }
    }
}

if (!hasReleaseSigningSource) {
    tasks.matching { it.name == "assembleRelease" }.configureEach {
        doFirst {
            logger.quiet("WARNING: Release APK will be unsigned: no release signing credentials are configured.")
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
