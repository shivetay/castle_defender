// Wtyczka Android v2 „DunholdIcon” (ADR 0155): zimowa ikona gry na ekranie telefonu w motywie zimy.
// Budowa: bash .github/scripts/build_icon_plugin.sh (AAR trafia do addons/dunhold_icon/bin/).
pluginManagement {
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

rootProject.name = "dunhold_icon"
