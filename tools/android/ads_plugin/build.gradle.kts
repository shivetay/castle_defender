// Biblioteka AAR wtyczki DunholdAds (#33, ADR 0073). Godot, Google Mobile Ads i UMP są `compileOnly`: Godot daje
// swoją bibliotekę w szablonie budowy, a Mobile Ads i UMP dokłada eksport (addons/dunhold_ads/export_plugin.gd,
// _get_android_dependencies), więc wersje trzymamy w dwóch miejscach: tu i w MOBILE_ADS / UMP tam.
plugins {
    id("com.android.library") version "8.7.3"
    id("org.jetbrains.kotlin.android") version "2.0.21"
}

android {
    namespace = "com.shivetay.dunhold.ads"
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
    compileOnly("com.google.android.gms:play-services-ads:24.4.0")
    compileOnly("com.google.android.ump:user-messaging-platform:3.2.0")
}
