#!/usr/bin/env bash
# Benchmark zapisu zamku (#483) na świeżym, tymczasowym klastrze Postgres 16 (jak .github/scripts/run_pgtap.sh).
# Ręcznie, poza CI: wynik zależy od maszyny, więc porównuj tylko przebiegi na tym samym komputerze.
#
#   bash tools/bench_castle_push.sh                    # wszystkie migracje
#   BENCH_UNTIL=20261201090000 bash tools/bench_castle_push.sh   # tylko migracje do tego znacznika (porównanie)
#   BENCH_PUSHES=100 bash tools/bench_castle_push.sh   # liczba zwykłych zapisów (domyślnie 50)
#
# Wymaga: postgresql-16, postgresql-16-cron (jak testy pgTAP). Bez sieci, bez sekretów, bez projektu w chmurze.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
PG_BIN="${PG_BIN:-/usr/lib/postgresql/16/bin}"
PG_PORT="${PG_PORT:-54331}"
UNTIL="${BENCH_UNTIL:-99999999999999}"
PUSHES="${BENCH_PUSHES:-50}"
export LC_COLLATE=C

as_pg=()
if [ "$(id -u)" = "0" ]; then
	as_pg=(runuser -u postgres --)
fi

WORK="$(mktemp -d)"
chmod 755 "$WORK"
DATA="$WORK/data"
SOCK="$WORK/sock"
mkdir -p "$DATA" "$SOCK"
cp "$ROOT/tools/bench_castle_push.sql" "$WORK/bench.sql"
if [ "${#as_pg[@]}" -gt 0 ]; then
	chown -R postgres:postgres "$WORK"
fi
chmod 700 "$SOCK"

cleanup() {
	"${as_pg[@]}" "$PG_BIN/pg_ctl" -D "$DATA" -m immediate stop >/dev/null 2>&1 || true
	rm -rf "$WORK"
}
trap cleanup EXIT

"${as_pg[@]}" "$PG_BIN/initdb" -D "$DATA" -U postgres --auth=trust --encoding=UTF8 --locale=C.UTF-8 >/dev/null
# track_functions: czas każdej funkcji wyzwalaczy (pg_stat_user_functions)
"${as_pg[@]}" "$PG_BIN/pg_ctl" -D "$DATA" -l "$WORK/postgres.log" -w \
	-o "-c listen_addresses='' -k $SOCK -p $PG_PORT -c shared_preload_libraries=pg_cron -c cron.database_name=postgres -c cron.use_background_workers=on -c track_functions=all" start >/dev/null

psql_run() {  # psql_run <plik.sql> [argumenty psql]
	local f="$1"
	shift
	"${as_pg[@]}" env PGHOST="$SOCK" PGPORT="$PG_PORT" PGUSER=postgres PGDATABASE=postgres \
		PGOPTIONS="-c client_min_messages=warning" psql -X -q -v ON_ERROR_STOP=1 "$@" -f "$f"
}

psql_run "$ROOT/.github/scripts/pgtap_supabase_stub.sql" >/dev/null
shopt -s nullglob
for f in "$ROOT"/supabase/migrations/*.sql; do
	stamp="$(basename "$f")"
	stamp="${stamp%%_*}"
	if [[ "$stamp" > "$UNTIL" ]]; then
		continue
	fi
	psql_run "$f" >/dev/null
done
echo "Migracje do: $(ls "$ROOT"/supabase/migrations/*.sql | sed 's#.*/##' | awk -F_ -v u="$UNTIL" '$1 <= u' | tail -1)"
psql_run "$WORK/bench.sql" -v n="$PUSHES"
