// Biblioteka AAR wtyczki DunholdIcon (ADR 0155). Godot jest `compileOnly`: daje swoją bibliotekę w szablonie
// budowy. Innych zależności nie ma (PackageManager jest w systemie).
plugins {
    id("com.android.library") version "8.7.3"
    id("org.jetbrains.kotlin.android") version "2.0.21"
}

android {
    namespace = "com.shivetay.dunhold.icon"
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
}
