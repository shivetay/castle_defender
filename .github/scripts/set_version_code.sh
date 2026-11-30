#!/usr/bin/env bash
# versionCode z kanałem (#514, ADR 0036): versionCode = kod_wersji × 10 + kanał (production 0, staging 1).
# Przykład 0.7.0: kod 700, production 7000, staging 7001. Staging w tej samej aplikacji Play ma zawsze
# wyższy kod niż prod z tego samego tagu, więc testerzy na ścieżce testów zamkniętych dostają staging.
# Nieparzysty versionCode = staging: takiego buildu NIGDY nie promujesz do produkcji.
#
# Zmienia export_presets.cfg tylko na runnerze, przed eksportem (repo zostaje z kodem z tools/version.py).
#   bash .github/scripts/set_version_code.sh staging
#   bash .github/scripts/set_version_code.sh production
set -euo pipefail

case "${1:-}" in
	production) channel=0 ;;
	staging) channel=1 ;;
	*) echo "::error::użycie: set_version_code.sh production|staging"; exit 1 ;;
esac

file="${PRESETS_FILE:-export_presets.cfg}"
base=$(python3 tools/version.py current | python3 -c 'import sys; a, b, c = sys.stdin.read().strip().split("."); print(int(a) * 10000 + int(b) * 100 + int(c))')
code=$(( base * 10 + channel ))
sed -i -E "s/^version\/code=[0-9]+$/version\/code=${code}/" "$file"
count=$(grep -c "^version/code=${code}$" "$file")
[ "$count" -ge 1 ] || { echo "::error::Nie udało się ustawić version/code w $file"; exit 1; }
echo "version/code=${code} ($1) w ${count} presetach"
echo "VERSION_CODE=${code}" >> "${GITHUB_ENV:-/dev/null}"
