#!/usr/bin/env bash
# Osłona środowiska buildu (#514, ADR 0036): build stagingu nie dostanie adresu prod i odwrotnie.
# Wejście (env): SUPABASE_ENV = staging | production, SUPABASE_URL z GitHub Environment o tej nazwie.
# Użycie w workflow przed supabase_config.sh:
#   bash .github/scripts/check_supabase_env.sh
# Pusty SUPABASE_URL przepuszcza (gra offline, jak dziś w supabase_config.sh), ale tylko dla stagingu:
# AAB produkcji bez serwera to błąd.
set -euo pipefail

PROD_REF="wabeqpqrllwolhsceycd"
STAGING_REF="rppidrelebcsswhkupml"

env_name="${SUPABASE_ENV:-}"
url="${SUPABASE_URL:-}"

case "$env_name" in
	staging) want="$STAGING_REF"; forbidden="$PROD_REF" ;;
	production) want="$PROD_REF"; forbidden="$STAGING_REF" ;;
	*) echo "::error::SUPABASE_ENV musi być staging albo production (jest: '${env_name}')"; exit 1 ;;
esac

if [ -z "$url" ]; then
	if [ "$env_name" = "production" ]; then
		echo "::error::Brak SUPABASE_URL w Environment production: AAB produkcji nie może być offline"
		exit 1
	fi
	echo "Brak SUPABASE_URL w Environment staging: build bez serwera"
	exit 0
fi

case "$url" in
	*"$forbidden"*) echo "::error::Build $env_name dostał adres drugiego środowiska ($forbidden). Sprawdź zmienne Environment."; exit 1 ;;
esac
case "$url" in
	"https://$want.supabase.co"|"https://$want.supabase.co/") ;;
	*) echo "::error::SUPABASE_URL w Environment $env_name ma wskazywać https://$want.supabase.co"; exit 1 ;;
esac
echo "OK: build $env_name → projekt $want"
