import java.io.File
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services") apply false
}

// Local development/CI builds require no Firebase credentials.
if (file("google-services.json").isFile) {
    apply(plugin = "com.google.gms.google-services")
}

// Explicit store-build mode; ordinary local builds retain the old identity.
// Never read a signing secret for a normal development/CI build.
val storeMode = providers.environmentVariable("SAIL_STORE_BUILD").orElse("false").get()
require(storeMode == "true" || storeMode == "false") { "Invalid SAIL_STORE_BUILD" }
val storeBuild = storeMode == "true"
val storeProperties = Properties()
if (storeBuild) {
    val propertiesFile = rootProject.file("key.properties")
    require(propertiesFile.isFile) { "Store build requires private android/key.properties" }
    propertiesFile.inputStream().use { storeProperties.load(it) }
}
fun requiredStoreProperty(name: String): String =
    storeProperties.getProperty(name)?.takeIf { it.isNotBlank() }
        ?: error("Store signing configuration missing: $name")
val storeApplicationId = if (storeBuild) requiredStoreProperty("applicationId") else "com.example.mobile"
val uploadKeystore = if (storeBuild) {
    require(Regex("[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)+").matches(storeApplicationId) &&
        !storeApplicationId.startsWith("com.example.")) { "Store build requires an approved application ID" }
    val key = File(requiredStoreProperty("storeFile"))
    require(key.isAbsolute && key.isFile && !key.name.equals("debug.keystore", ignoreCase = true)) {
        "Store build requires an existing absolute upload-keystore path"
    }
    require(!requiredStoreProperty("keyAlias").equals("androiddebugkey", ignoreCase = true)) {
        "Debug signing alias forbidden in store mode"
    }
    key
} else null

android {
    namespace = "com.example.mobile"
    // flutter_local_notifications 23 requires API 37; Flutter's default is 36.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Namespace stays stable; store identity is explicitly provisioned.
        applicationId = storeApplicationId
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        multiDexEnabled = true
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (storeBuild) {
            create("storeUpload") {
                storeFile = requireNotNull(uploadKeystore)
                storePassword = requiredStoreProperty("storePassword")
                keyAlias = requiredStoreProperty("keyAlias")
                keyPassword = requiredStoreProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Debug-signed local release is NOT a distributable store artifact.
            // An explicit store build never falls back to debug signing.
            signingConfig = signingConfigs.getByName(if (storeBuild) "storeUpload" else "debug")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    constraints {
        implementation("com.google.guava:guava:33.7.2-android") {
            because("Fix CVE-2020-8908, CVE-2023-2976 and CVE-2026-102554 in the transitive Android dependency")
        }
    }
}
