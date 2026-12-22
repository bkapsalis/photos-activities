import java.util.Properties

// Maps key: android/local.properties on a developer's machine (git ignores
// it, so the key is never committed), or the MAPS_API_KEY_ANDROID variable
// on Codemagic. Missing key -> empty placeholder -> map tiles fail to load
// with a clear log message rather than a build error; the staging workflow
// checks the variable first so CI cannot ship that by accident.
val mapsApiKey: String = Properties().apply {
    val f = rootProject.file("local.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}.getProperty("MAPS_API_KEY")?.takeIf { it.isNotBlank() }
    ?: System.getenv("MAPS_API_KEY_ANDROID")?.takeIf { it.isNotBlank() }
    ?: ""

// Release signing: the upload key, from android/key.properties on a
// developer's machine (git ignores it) or, on Codemagic, from the variables
// its android_signing setup provides. With neither, release builds fall back
// to the debug key, which installs locally but cannot go to Google Play.
val keyProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
fun signingValue(property: String, env: String): String? =
    keyProperties.getProperty(property) ?: System.getenv(env)
val releaseStoreFile = signingValue("storeFile", "CM_KEYSTORE_PATH")

// AdMob app ids. Not secrets: they ship inside the app. Dev and staging use
// Google's sample id, which goes with its test ads. Production's comes from
// the AdMob console (Apps > View all apps); until it is filled in here, every
// prod build stops, because Google's SDK crashes the app at launch without a
// real one.
val sampleAdmobAppId = "ca-app-pub-3940256099942544~3347511713"
val prodAdmobAppId = "ca-app-pub-8333145066927720~7141235093"

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    id("com.google.firebase.firebase-perf")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.billsbayarea.bills_bay_area"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        applicationId = "com.billsbayarea.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = mapsApiKey
    }

    flavorDimensions += "environment"
    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Bay Area Fun")
            manifestPlaceholders["ADMOB_APP_ID"] = sampleAdmobAppId
        }
        create("staging") {
            dimension = "environment"
            applicationIdSuffix = ".staging"
            resValue("string", "app_name", "Bay Area Fun")
            manifestPlaceholders["ADMOB_APP_ID"] = sampleAdmobAppId
        }
        create("prod") {
            dimension = "environment"
            resValue("string", "app_name", "Bay Area Fun")
            manifestPlaceholders["ADMOB_APP_ID"] = prodAdmobAppId
        }
    }

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                storeFile = file(releaseStoreFile)
                storePassword = signingValue("storePassword", "CM_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "CM_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "CM_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseStoreFile != null) {
                signingConfigs.getByName("release")
            } else {
                logger.warn("No upload key found; release builds are signed with the debug key.")
                signingConfigs.getByName("debug")
            }
        }
        debug {
            // Performance Monitoring rewrites every class to time network
            // calls; for Flutter's debug engine that ran Codemagic's Dev
            // Build out of memory. Release builds keep it.
            configure<com.google.firebase.perf.plugin.FirebasePerfExtension> {
                setInstrumentationEnabled(false)
            }
        }
    }
}

// The first task of every prod build, so nothing is built before this stops it.
tasks.matching { it.name.matches(Regex("preProd\\w+Build")) }.configureEach {
    val appId = prodAdmobAppId
    doFirst {
        if (!appId.matches(Regex("ca-app-pub-\\d{16}~\\d{10}"))) {
            throw GradleException(
                "The production AdMob app id is not set. Put the real one in " +
                    "prodAdmobAppId, in android/app/build.gradle.kts (now: $appId).",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}

flutter {
    source = "../.."
}
