// Wtyczka Android v2 „DunholdGoogle” (#292, ADR 0032): logowanie kontem Google dla Godota.
// Budowa: bash .github/scripts/build_google_plugin.sh (AAR trafia do addons/dunhold_google/bin/).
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

rootProject.name = "dunhold_google"
