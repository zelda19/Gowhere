import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val requiredSigningKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")

val missingSigningReason: String? = if (!keystorePropertiesFile.exists()) {
    "mobile/android/key.properties is missing."
} else {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
    val missingKeys = requiredSigningKeys.filter {
        keystoreProperties.getProperty(it).isNullOrBlank()
    }
    if (missingKeys.isNotEmpty()) {
        "mobile/android/key.properties is missing required key(s): ${missingKeys.joinToString(", ")}."
    } else {
        val storePath = keystoreProperties.getProperty("storeFile")
        val resolvedStore = file(storePath)
        if (!resolvedStore.exists()) {
            "Release keystore file not found: $storePath"
        } else {
            null
        }
    }
}

val hasReleaseKeystore = missingSigningReason == null
val isReleaseBuildRequested = gradle.startParameter.taskNames.any { task ->
    task.contains("Release", ignoreCase = true)
}

if (isReleaseBuildRequested && !hasReleaseKeystore) {
    throw GradleException(
        "Release signing is required and debug signing fallback is disabled. " +
            "$missingSigningReason Configure mobile/android/key.properties before building a release artifact."
    )
}

android {
    namespace = "app.gowhere.gowhere_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.gowhere.gowhere_mobile"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKeystore) {
                signingConfig = signingConfigs.getByName("release")
            }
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
