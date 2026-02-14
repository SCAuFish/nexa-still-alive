pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.11.1" apply false
    id("com.android.library") version "8.11.1" apply false
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
}

// ── Local nexasdk-bridge detection ──
val bridgeLibDir = File("/Users/paulzhu/nexa/code/nexasdk-bridge/bindings/android/app")
if (bridgeLibDir.exists()) {
    gradle.extra["bridgePathExist"] = true
    include(":bridgeLib")
    project(":bridgeLib").projectDir = bridgeLibDir
    print("bridgeLibDir: ${bridgeLibDir.absolutePath} - FOUND, using local build\n")
} else {
    gradle.extra["bridgePathExist"] = false
    print("bridgeLibDir: ${bridgeLibDir.absolutePath} - NOT FOUND, using Maven\n")
}

include(":app")
