#!/usr/bin/env bash
# Sprawdza po eksporcie Gradle (APK albo AAB), że scalony manifest ma obie ikony gry (ADR 0155):
# alias Godota GodotAppLauncher i alias zimy z wtyczki DunholdIcon, oba wskazujące GodotApp, a GodotApp
# zadeklarowaną przed aliasem zimy (Android pomija alias zadeklarowany przed aktywnością docelową).
# Telefon z zimową ikoną ma wyłączony GodotAppLauncher, więc wydanie bez aliasu zimy zostawiłoby go bez
# ikony gry: brak aliasu to błąd, nie ostrzeżenie.
# Użycie: bash .github/scripts/check_launcher_icons.sh [katalog projektu Gradle, domyślnie android/build]
set -euo pipefail

cd "$(dirname "$0")/../.."

BUILD_DIR="${1:-android/build}"
WINTER='com.shivetay.dunhold.icon.WinterLauncher'

mapfile -t manifests < <(find "$BUILD_DIR/build/intermediates" -type f -name AndroidManifest.xml \
	-path '*merged_manifest*' 2>/dev/null | sort)
if [ "${#manifests[@]}" -eq 0 ]; then
	echo "::error::Brak scalonego manifestu w $BUILD_DIR/build/intermediates (eksport bez Gradle?)"
	exit 1
fi

fail=0
for m in "${manifests[@]}"; do
	# jeden element w linii, żeby kolejność dało się sprawdzić numerem linii
	flat=$(tr '\r\n\t' '   ' < "$m" | sed 's/</\n</g')
	app_line=$(grep -nE '^<activity [^>]*android:name="(com\.godot\.game)?\.GodotApp"' <<< "$flat" | head -1 | cut -d: -f1 || true)
	normal_line=$(grep -nE '^<activity-alias [^>]*android:name="(com\.godot\.game)?\.GodotAppLauncher"' <<< "$flat" \
		| head -1 | cut -d: -f1 || true)
	winter=$(grep -nE "^<activity-alias [^>]*android:name=\"$WINTER\"" <<< "$flat" | head -1 || true)
	winter_line=${winter%%:*}
	if [ -z "$app_line" ] || [ -z "$normal_line" ]; then
		echo "::error::$m: brak GodotApp albo GodotAppLauncher"
		fail=1
	elif [ -z "$winter_line" ]; then
		echo "::error::$m: brak aliasu $WINTER (AAR DunholdIcon nie trafił do eksportu)"
		fail=1
	elif [ "$winter_line" -lt "$app_line" ]; then
		echo "::error::$m: alias zimy jest przed GodotApp"
		fail=1
	elif ! grep -qE 'android:targetActivity="com\.godot\.game\.GodotApp"' <<< "${winter#*:}"; then
		echo "::error::$m: alias zimy nie wskazuje com.godot.game.GodotApp"
		fail=1
	else
		echo "OK $m: GodotApp ($app_line), GodotAppLauncher ($normal_line), zima ($winter_line)"
	fi
done
exit "$fail"
