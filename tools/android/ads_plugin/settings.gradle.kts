// Wtyczka Android v2 „DunholdAds” (#33, ADR 0073): reklamy z nagrodą AdMob i zgody UMP dla Godota.
// Budowa: bash .github/scripts/build_ads_plugin.sh (AAR trafia do addons/dunhold_ads/bin/).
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

rootProject.name = "dunhold_ads"
