#!/usr/bin/env bash
# Buduje AAR wtyczki Androida DunholdIcon (ADR 0155) z tools/android/icon_plugin i kopiuje go do
# addons/dunhold_icon/bin/, skąd bierze go eksport (addons/dunhold_icon/export_plugin.gd).
# Bez sekretów. Bez tego AAR nie wolno wydać APK ani AAB (check_launcher_icons.sh), więc błąd budowy
# kończy skrypt błędem.
# Wymaga: JDK 17, Gradle 8.9+ i Android SDK ($ANDROID_HOME).
set -euo pipefail

cd "$(dirname "$0")/../.."

(cd tools/android/icon_plugin && gradle --no-daemon --console=plain assembleRelease)
mkdir -p addons/dunhold_icon/bin
cp tools/android/icon_plugin/build/outputs/aar/dunhold_icon-release.aar addons/dunhold_icon/bin/dunhold_icon.aar
test -s addons/dunhold_icon/bin/dunhold_icon.aar || { echo "::error::Brak AAR DunholdIcon"; exit 1; }
ls -la addons/dunhold_icon/bin/
