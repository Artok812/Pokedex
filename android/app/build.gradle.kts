import com.android.build.gradle.internal.api.ApkVariantOutputImpl
import java.io.File

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.pokedex_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.pokedex_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // Configure the release APK output file name to "pokedex.apk"
    applicationVariants.all {
        val variant = this
        if (variant.buildType.name == "release") {
            outputs.all {
                if (this is ApkVariantOutputImpl) {
                    val abi = getFilter(com.android.build.VariantOutput.FilterType.ABI)
                    outputFileName = if (abi.isNullOrEmpty()) "pokedex.apk" else "pokedex-$abi.apk"
                }
            }
            val apkDirProvider = variant.packageApplicationProvider.flatMap { it.outputDirectory }
            val flutterApkDirProvider = layout.buildDirectory.dir("outputs/flutter-apk")
            val copyPokedexApk = tasks.register(
                "copy${variant.name.replaceFirstChar { it.uppercase() }}PokedexApk"
            ) {
                doLast {
                    val sourceDir = apkDirProvider.get().asFile
                    val targetDir = flutterApkDirProvider.get().asFile
                    targetDir.mkdirs()
                    sourceDir.listFiles { file -> file.extension == "apk" }?.forEach { apk ->
                        apk.copyTo(File(targetDir, apk.name), overwrite = true)
                    }
                }
            }
            variant.assembleProvider.configure {
                finalizedBy(copyPokedexApk)
            }
        }
    }
}

flutter {
    source = "../.."
}
