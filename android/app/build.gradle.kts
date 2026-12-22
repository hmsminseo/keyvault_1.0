import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

fun signingValue(envName: String, propertyName: String): String? {
    val fromEnv = System.getenv(envName)?.trim()?.takeIf { it.isNotEmpty() }
    if (fromEnv != null) {
        return fromEnv
    }
    return keystoreProperties.getProperty(propertyName)?.trim()?.takeIf { it.isNotEmpty() }
}

val releaseStorePath = signingValue("KEYVAULT_KEYSTORE_PATH", "storeFile")
val releaseStorePassword = signingValue("KEYVAULT_KEYSTORE_PASSWORD", "storePassword")
val releaseKeyAlias = signingValue("KEYVAULT_KEY_ALIAS", "keyAlias")
val releaseKeyPassword = signingValue("KEYVAULT_KEY_PASSWORD", "keyPassword")
val releaseStoreFile = releaseStorePath?.let { raw ->
    val candidate = file(raw)
    if (candidate.isFile) candidate else null
}
val releaseSigningReady =
    releaseStoreFile != null &&
        releaseStorePassword != null &&
        releaseKeyAlias != null &&
        releaseKeyPassword != null

android {
    namespace = "app.keyvault.keyvault"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.keyvault.keyvault"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    signingConfigs {
        val store = releaseStoreFile
        val storePassword = releaseStorePassword
        val alias = releaseKeyAlias
        val keyPassword = releaseKeyPassword
        if (store != null && storePassword != null && alias != null && keyPassword != null) {
            create("release") {
                storeFile = store
                this.storePassword = storePassword
                keyAlias = alias
                this.keyPassword = keyPassword
                val name = store.name.lowercase()
                if (name.endsWith(".p12") || name.endsWith(".pfx")) {
                    storeType = "PKCS12"
                }
            }
        }
    }

    buildTypes {
        release {
            // R8 shrinks Java/Kotlin only. The Rust core stays an un-obfuscated
            // arm64 library built with opt-level 3, so this does not trade speed.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            if (!releaseSigningReady) {
                throw GradleException(
                    "Keyvault release builds require a release keystore. Set key.properties or KEYVAULT_KEYSTORE_*.",
                )
            }
            signingConfig = signingConfigs.getByName("release")
        }
    }

    packaging {
        jniLibs {
            excludes += setOf(
                "lib/armeabi-v7a/**",
                "lib/x86/**",
                "lib/x86_64/**",
            )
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

dependencies {
    implementation("androidx.autofill:autofill:1.1.0")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.credentials:credentials:1.5.0")
    testImplementation("junit:junit:4.13.2")
}
