#!/usr/bin/env bash
# Wgranie migracji i Edge Functions na wybrane środowisko (#514, ADR 0036). Uruchamia właścicielka.
#   bash tools/staging/deploy.sh staging                 # migracje + wszystkie funkcje na staging
#   bash tools/staging/deploy.sh staging launch_attack   # migracje + jedna funkcja
#   bash tools/staging/deploy.sh prod finish_attack      # prod: tylko z czystego drzewa na tagu v*
# Kolejność zawsze: najpierw staging i testy, potem prod (docs/SRODOWISKA.md, § Przepływ zmiany).
# Supabase CLI musi być zalogowane (`supabase login`). Hasło do bazy CLI pyta samo albo bierze
# z SUPABASE_DB_PASSWORD. Skrypt nie wypisuje sekretów.
set -euo pipefail

PROD_REF="wabeqpqrllwolhsceycd"
STAGING_REF="rppidrelebcsswhkupml"
die() { echo "BŁĄD: $*" >&2; exit 1; }

target="${1:-}"
shift || true
case "$target" in
	staging) ref="$STAGING_REF" ;;
	prod) ref="$PROD_REF" ;;
	*) die "użycie: deploy.sh staging|prod [funkcja ...]" ;;
esac
[[ -d supabase/migrations ]] || die "uruchom z katalogu głównego repo"
command -v supabase >/dev/null || die "brak Supabase CLI"

if [[ "$target" == "prod" ]]; then
	[[ -z "$(git status --porcelain)" ]] || die "prod tylko z czystego drzewa (git status)"
	tag=$(git describe --tags --exact-match 2>/dev/null || true)
	[[ "$tag" == v* ]] || die "prod tylko z commita z tagiem v* (git checkout v<wersja>)"
	echo "PROD ($PROD_REF), tag $tag. Najpierw sekcja „Historia migracji na produkcji” w supabase/README.md."
	read -r -p "Wpisz ref prod, żeby potwierdzić: " answer
	[[ "$answer" == "$PROD_REF" ]] || die "przerwane"
fi

echo "1/3 Projekt $target ($ref)"
supabase link --project-ref "$ref"

echo "2/3 Migracje (podgląd, potem wgranie)"
supabase db push --dry-run
read -r -p "Wgrać te migracje na $target? [t/N] " ok
if [[ "$ok" == "t" ]]; then
	supabase db push
else
	echo "Migracje pominięte."
fi

echo "3/3 Edge Functions"
# attack_push woła tylko pg_cron, bez JWT (ADR 0029). Na stagingu cron jest wyłączony, ale funkcja może być wgrana.
deploy_fn() {
	if [[ "$1" == "attack_push" ]]; then
		supabase functions deploy "$1" --project-ref "$ref" --no-verify-jwt
	else
		supabase functions deploy "$1" --project-ref "$ref"
	fi
}
if (( $# > 0 )); then
	for fn in "$@"; do
		[[ "$fn" != _shared ]] || die "_shared to nie funkcja: uruchom bez nazw, żeby wgrać wszystkie"
		[[ -d "supabase/functions/$fn" ]] || die "brak supabase/functions/$fn"
		deploy_fn "$fn"
	done
else
	for dir in supabase/functions/*/; do
		fn=$(basename "$dir")
		[[ "$fn" == _shared ]] && continue
		deploy_fn "$fn"
	done
fi

echo "Gotowe: $target ($ref). Dalej: Advisors w dashboardzie (Security i Performance)."
if [[ "$target" == "staging" ]]; then
	echo "Na stagingu crony mają być wyłączone: psql \"\$STAGING_DB_URL\" -f tools/staging/verify_staging.sql"
fi
