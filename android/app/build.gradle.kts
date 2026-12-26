import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
}

// ---------------------------------------------------------------------------
// Auto-incrementing versionCode
//
// `flutter build appbundle --release` (and assembleRelease) bumps the counter in
// android/version.properties, so every release artifact gets a fresh versionCode
// that Play will accept — no manual pubspec edit needed. Debug/profile builds
// reuse the current value so they don't burn numbers.
//
// versionName still comes from pubspec.yaml: bump that only when you want a new
// public version. Keep version.properties committed so the counter stays in sync
// across machines.
// ---------------------------------------------------------------------------
val versionPropsFile = rootProject.file("version.properties")
val versionProps = Properties()
if (versionPropsFile.exists()) {
    FileInputStream(versionPropsFile).use { versionProps.load(it) }
}

val storedVersionCode = versionProps.getProperty("versionCode")?.trim()?.toIntOrNull()
    ?: flutter.versionCode

val isReleaseBuild = gradle.startParameter.taskNames.any { taskName ->
    val name = taskName.lowercase()
    name.contains("bundlerelease") || name.contains("assemblerelease")
}

val nextVersionCode = if (isReleaseBuild) storedVersionCode + 1 else storedVersionCode

if (isReleaseBuild) {
    // Written explicitly rather than via Properties.store() so the explanatory
    // comments survive every release build.
    versionPropsFile.writeText(
        """
        # Android versionCode counter - auto-incremented by release builds.
        #
        # Set this to the versionCode currently live on Google Play; the next
        # release build uses this value + 1. Keep this file committed so the
        # counter stays in sync across machines.
        versionCode=$nextVersionCode
        """.trimIndent() + "\n"
    )
    println("versionCode auto-incremented to $nextVersionCode")
}

android {
    namespace = "com.ahmed.hisn"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    defaultConfig {
        applicationId = "com.ahmed.hisn"
        minSdk = flutter.minSdkVersion // Firebase requires minSdk >= 19 (for some features) or 21. Standard 23 covers all.
        targetSdk = 36
        versionCode = nextVersionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            val storeFileString = keystoreProperties["storeFile"] as String?
            if (storeFileString != null) {
                storeFile = file(storeFileString)
            }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    aaptOptions {
        noCompress.add("mp3")
    }
}

dependencies {
    constraints {
        // shared_preferences pulls androidx.datastore in transitively, and its
        // prebuilt libdatastore_shared_counter.so is what Play Console flags for
        // 16 KB page support. 1.2.0 aligned PT_LOAD but was built with NDK r20 and
        // left GNU_RELRO ending off a 16 KB boundary; 1.3.0 (NDK r27) fixes both.
        // This floor stops a transitive downgrade from bringing that back.
        implementation("androidx.datastore:datastore-core:1.3.0") {
            because("16 KB page alignment for libdatastore_shared_counter.so")
        }
        implementation("androidx.datastore:datastore-preferences:1.3.0") {
            because("16 KB page alignment for libdatastore_shared_counter.so")
        }
    }

    // Google Play Services for Location
    implementation("com.google.android.gms:play-services-location:21.0.1")
    implementation("androidx.work:work-runtime-ktx:2.9.0")
    implementation("androidx.activity:activity-ktx:1.9.0")
    
    // Firebase Cloud Messaging (Native)
    implementation(platform("com.google.firebase:firebase-bom:33.7.0")) // Updated BOM
    implementation("com.google.firebase:firebase-messaging")

    testImplementation("junit:junit:4.13.2")
}

flutter {
    source = "../.."
}
