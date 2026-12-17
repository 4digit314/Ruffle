plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("org.jetbrains.kotlin.plugin.compose")
}

val m8Target = providers.gradleProperty("target").orNull?.replace('\\', '/')
if (m8Target?.endsWith("integration_test/m8_winter_test.dart") == true ||
    m8Target?.endsWith("integration_test/m8_winter_probe.dart") == true) {
    check(providers.environmentVariable("RUFFLE_M8_ISOLATED").orNull == "1") {
        "M8 test entry points require RUFFLE_M8_ISOLATED=1; do not replace the main/M6 application."
    }
}

android {
    namespace = "com.example.ruffle"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    buildFeatures { compose = true }
    androidResources { noCompress += listOf("gif", "png", "mp4", "wav") }
    if (providers.environmentVariable("RUFFLE_M6_RELEASE_ISOLATED").orNull == "1") {
        sourceSets.getByName("release").java.srcDir("src/m6/kotlin")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.ruffle"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 29
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        getByName("profile") {
            if (providers.environmentVariable("RUFFLE_M8_ISOLATED").orNull == "1") {
                check(System.getenv().none { (key, value) ->
                    (key.startsWith("RUFFLE_WP") || key == "RUFFLE_M5_ISOLATED") && value == "1"
                })
                applicationIdSuffix = ".m8test"
            }
            if (providers.environmentVariable("RUFFLE_M5_ISOLATED").orNull == "1") {
                check(System.getenv().none { (key, value) -> key.startsWith("RUFFLE_WP") && value == "1" })
                applicationIdSuffix = ".m5test"
            }
            if (providers.environmentVariable("RUFFLE_WP13_ISOLATED").orNull == "1") {
                check(listOf("RUFFLE_WP11_ISOLATED", "RUFFLE_WP12_ISOLATED", "RUFFLE_WP09_RECOVERY_ISOLATED", "RUFFLE_WP09_FIX_ISOLATED", "RUFFLE_WP09_ISOLATED", "RUFFLE_WP08_INVALIDATION_PROFILE", "RUFFLE_WP08_VAULT_PROFILE", "RUFFLE_WP02_ISOLATED").none { providers.environmentVariable(it).orNull == "1" })
                applicationIdSuffix = ".wp13test"
            }
            if (providers.environmentVariable("RUFFLE_WP11_ISOLATED").orNull == "1") {
                check(listOf("RUFFLE_WP13_ISOLATED", "RUFFLE_WP12_ISOLATED", "RUFFLE_WP09_RECOVERY_ISOLATED", "RUFFLE_WP09_FIX_ISOLATED", "RUFFLE_WP09_ISOLATED", "RUFFLE_WP08_INVALIDATION_PROFILE", "RUFFLE_WP08_VAULT_PROFILE", "RUFFLE_WP02_ISOLATED").none { providers.environmentVariable(it).orNull == "1" })
                applicationIdSuffix = ".wp11test"
            }
            if (providers.environmentVariable("RUFFLE_WP12_ISOLATED").orNull == "1") {
                check(listOf("RUFFLE_WP09_RECOVERY_ISOLATED", "RUFFLE_WP09_FIX_ISOLATED", "RUFFLE_WP09_ISOLATED", "RUFFLE_WP08_INVALIDATION_PROFILE", "RUFFLE_WP08_VAULT_PROFILE", "RUFFLE_WP02_ISOLATED").none { providers.environmentVariable(it).orNull == "1" })
                applicationIdSuffix = ".wp12test"
            }
            if (providers.environmentVariable("RUFFLE_WP09_RECOVERY_ISOLATED").orNull == "1") {
                check(providers.environmentVariable("RUFFLE_WP09_FIX_ISOLATED").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP09_ISOLATED").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP08_INVALIDATION_PROFILE").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP08_VAULT_PROFILE").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP02_ISOLATED").orNull != "1")
                applicationIdSuffix = ".wp09recovery"
            }
            if (providers.environmentVariable("RUFFLE_WP09_FIX_ISOLATED").orNull == "1") {
                check(providers.environmentVariable("RUFFLE_WP09_ISOLATED").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP08_INVALIDATION_PROFILE").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP08_VAULT_PROFILE").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP02_ISOLATED").orNull != "1")
                applicationIdSuffix = ".wp09fix"
            }
            if (providers.environmentVariable("RUFFLE_WP09_ISOLATED").orNull == "1") {
                check(providers.environmentVariable("RUFFLE_WP08_INVALIDATION_PROFILE").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP08_VAULT_PROFILE").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP02_ISOLATED").orNull != "1")
                applicationIdSuffix = ".wp09test"
            }
            if (providers.environmentVariable("RUFFLE_WP08_INVALIDATION_PROFILE").orNull == "1") {
                check(providers.environmentVariable("RUFFLE_WP08_VAULT_PROFILE").orNull != "1")
                check(providers.environmentVariable("RUFFLE_WP02_ISOLATED").orNull != "1")
                applicationIdSuffix = ".wp08invalid"
            }
            if (providers.environmentVariable("RUFFLE_WP08_VAULT_PROFILE").orNull == "1") {
                check(providers.environmentVariable("RUFFLE_WP02_ISOLATED").orNull != "1")
                applicationIdSuffix = ".wp08vault"
            }
            if (providers.environmentVariable("RUFFLE_WP02_ISOLATED").orNull == "1") {
                applicationIdSuffix = ".wp02test"
            }
        }
        release {
            if (providers.environmentVariable("RUFFLE_M6_RELEASE_ISOLATED").orNull == "1") {
                check(System.getenv().none { (key, value) ->
                    key != "RUFFLE_M6_RELEASE_ISOLATED" &&
                        key.startsWith("RUFFLE_") && key.endsWith("_ISOLATED") && value == "1"
                })
                applicationIdSuffix = ".m6release"
            }
            if (providers.environmentVariable("RUFFLE_WP08_STARTUP_ISOLATED").orNull == "1") {
                applicationIdSuffix = ".wp08startup"
            }
            if (providers.environmentVariable("RUFFLE_WP08_ISOLATED").orNull == "1") {
                applicationIdSuffix = ".wp08test"
            }
            if (providers.environmentVariable("RUFFLE_WP07_ISOLATED").orNull == "1") {
                applicationIdSuffix = ".wp07test"
            }
            if (providers.environmentVariable("RUFFLE_WP03_ISOLATED").orNull == "1") {
                applicationIdSuffix = ".wp03test"
            }
            if (providers.environmentVariable("RUFFLE_WP05_ISOLATED").orNull == "1") {
                applicationIdSuffix = ".wp05test"
            }
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
    implementation(platform("androidx.compose:compose-bom:2025.08.01"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.media3:media3-exoplayer:1.11.1")
    implementation("androidx.media3:media3-ui:1.11.1")
    testImplementation("junit:junit:4.13.2")
}

// Lock the resolved application dependency graph for repeatable Android builds.
dependencyLocking {
    lockAllConfigurations()
}
