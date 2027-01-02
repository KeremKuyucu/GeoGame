import java.util.Properties
import org.gradle.api.GradleException
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.keremkuyucu.geogame"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.keremkuyucu.geogame"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = "ca-app-pub-3940256099942544~3347511713"
    }

    // Keystore configuration:
    // In CI/CD (GitHub Actions), android/key.properties is created from GitHub Secrets.
    // In local development, if key.properties does not exist or is invalid, builds produce an unsigned release.
    val keystorePropertiesFile = rootProject.file("key.properties")
    val keystoreProperties = Properties()
    val resolvedStoreFile = if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
        val configuredStore = keystoreProperties.getProperty("storeFile")
        if (!configuredStore.isNullOrEmpty()) {
            listOf(
                file(configuredStore),
                keystorePropertiesFile.parentFile.resolve(configuredStore),
                rootProject.file(configuredStore),
            ).firstOrNull { it.exists() }
        } else {
            null
        }
    } else {
        null
    }
    val hasValidKeystore = resolvedStoreFile != null && resolvedStoreFile.exists() && resolvedStoreFile.length() > 0

    signingConfigs {
        if (hasValidKeystore) {
            create("release") {
                storeFile = resolvedStoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        getByName("debug") {
            signingConfig = signingConfigs.getByName("debug")
        }
        getByName("release") {
            manifestPlaceholders["admobAppId"] = "ca-app-pub-4674396016131447~3913856200"
            if (hasValidKeystore) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                if (System.getenv("CI") == "true") {
                    throw GradleException("Release keystore is missing or invalid in CI environment. Check key.properties and GitHub Secrets.")
                }
                signingConfig = null
                println("WARNING: No valid keystore found. Building unsigned release.")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation("androidx.work:work-runtime:2.10.5")
}

configurations.all {
    resolutionStrategy {
        force("androidx.browser:browser:1.10.0")
        force("androidx.core:core-ktx:1.18.0")
        force("androidx.core:core:1.18.0")
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}