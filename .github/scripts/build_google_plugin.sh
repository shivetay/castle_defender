#!/usr/bin/env bash
# Buduje AAR wtyczki Androida DunholdGoogle (#292, ADR 0032) z tools/android/google_plugin i kopiuje go do
# addons/dunhold_google/bin/, skąd bierze go eksport (addons/dunhold_google/export_plugin.gd).
# Bez sekretów: identyfikator klienta Web idzie do config/supabase.json (supabase_config.sh).
# Wymaga: JDK 17, Gradle 8.9+ i Android SDK ($ANDROID_HOME).
set -euo pipefail

cd "$(dirname "$0")/../.."

(cd tools/android/google_plugin && gradle --no-daemon --console=plain assembleRelease)
mkdir -p addons/dunhold_google/bin
cp tools/android/google_plugin/build/outputs/aar/dunhold_google-release.aar addons/dunhold_google/bin/dunhold_google.aar
ls -la addons/dunhold_google/bin/
