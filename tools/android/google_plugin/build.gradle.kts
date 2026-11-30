// Biblioteka AAR wtyczki DunholdGoogle (#292, ADR 0032). Godot i Credential Manager są `compileOnly`:
// Godot daje swoją bibliotekę w szablonie budowy, a Credential Manager i Google ID dokłada eksport
// (addons/dunhold_google/export_plugin.gd, _get_android_dependencies), więc wersje trzymamy w dwóch
// miejscach: tu i w DEPENDENCIES tam.
plugins {
    id("com.android.library") version "8.7.3"
    id("org.jetbrains.kotlin.android") version "2.0.21"
}

android {
    namespace = "com.shivetay.dunhold.google"
    compileSdk = 35

    defaultConfig {
        minSdk = 24
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }
}

kotlin {
    jvmToolchain(17)
}

dependencies {
    // ta sama wersja co silnik (config/features w project.godot)
    compileOnly("org.godotengine:godot:4.7.2.stable")
    compileOnly("androidx.credentials:credentials:1.3.0")
    compileOnly("androidx.credentials:credentials-play-services-auth:1.3.0")
    compileOnly("com.google.android.libraries.identity.googleid:googleid:1.1.1")
}
