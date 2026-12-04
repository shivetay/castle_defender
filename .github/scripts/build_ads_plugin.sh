#!/usr/bin/env bash
# Buduje AAR wtyczki Androida DunholdAds (#33, ADR 0074) z tools/android/ads_plugin i kopiuje go do
# addons/dunhold_ads/bin/, skąd bierze go eksport (addons/dunhold_ads/export_plugin.gd).
# Ze zmiennych ADMOB_APP_ID i ADMOB_REWARDED_UNIT (zmienne repozytorium, to nie sekrety) zapisuje
# config/admob.cfg (w .gitignore, poza paczką gry). Bez nich eksport bierze testowe id Google: reklamy działają,
# ale bez nagród z serwera.
# Wymaga: JDK 17, Gradle 8.9+ i Android SDK ($ANDROID_HOME).
set -euo pipefail

cd "$(dirname "$0")/../.."

if [ -n "${ADMOB_APP_ID:-}" ] && [ -n "${ADMOB_REWARDED_UNIT:-}" ]; then
	[[ "$ADMOB_APP_ID" =~ ^ca-app-pub-[0-9]{16}~[0-9]{10}$ ]] \
		|| { echo "::error::ADMOB_APP_ID nie ma formatu ca-app-pub-…~…"; exit 1; }
	[[ "$ADMOB_REWARDED_UNIT" =~ ^ca-app-pub-[0-9]{16}/[0-9]{10}$ ]] \
		|| { echo "::error::ADMOB_REWARDED_UNIT nie ma formatu ca-app-pub-…/…"; exit 1; }
	printf '[admob]\napp_id="%s"\nrewarded_unit="%s"\n' "$ADMOB_APP_ID" "$ADMOB_REWARDED_UNIT" > config/admob.cfg
	echo "Zapisano config/admob.cfg"
else
	echo "Brak ADMOB_APP_ID albo ADMOB_REWARDED_UNIT: testowe id AdMob (reklamy bez nagród)"
fi

(cd tools/android/ads_plugin && gradle --no-daemon --console=plain assembleRelease)
mkdir -p addons/dunhold_ads/bin
cp tools/android/ads_plugin/build/outputs/aar/dunhold_ads-release.aar addons/dunhold_ads/bin/dunhold_ads.aar
ls -la addons/dunhold_ads/bin/
