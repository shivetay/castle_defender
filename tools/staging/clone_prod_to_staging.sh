#!/usr/bin/env bash
# Kopia bazy prod → staging (#514, ADR 0036). Uruchamia właścicielka na swoim komputerze.
#
# Co robi:
#   1. Schemat na stagingu z migracji repo (`supabase db push`), więc historia migracji jest taka sama jak na prod.
#   2. Czyści dane, które migracje wstawiły (boty, ustawienia, flagi), żeby kopia była 1:1.
#   3. Przenosi dane: auth.users, auth.identities oraz całe schematy public i private,
#      BEZ public.push_tokens i private.push_token_calls (staging nie wysyła pushy).
#   4. Podmienia e-maile i dane z profilu Google na `user-<id>@staging.invalid`.
#   5. Wyłącza wszystkie zadania pg_cron na stagingu (attack_push, purge_inactive_guests).
#   6. Wypisuje liczby wierszy w obu bazach do porównania.
#
# Sesji i tokenów odświeżania (auth.sessions, auth.refresh_tokens) NIE kopiujemy: telefon musi zalogować się
# na stagingu od nowa.
#
# Wymagania: psql i pg_dump w wersji 17 (serwer to Postgres 17), Supabase CLI, repo na gałęzi z migracjami
# zgodnymi z prod. Adresy baz tylko w zmiennych środowiska, nigdy w pliku, w repo ani w czacie:
#   export PROD_DB_URL='postgresql://postgres.<ref-prod>:<hasło>@<pooler>:5432/postgres'
#   export STAGING_DB_URL='postgresql://postgres.<ref-staging>:<hasło>@<pooler>:5432/postgres'
# Użyj session poolera (port 5432) albo połączenia bezpośredniego, nie transaction poolera (6543).
#
# Uruchomienie z katalogu głównego repo:
#   bash tools/staging/clone_prod_to_staging.sh
# Skrypt pyta o potwierdzenie i odmawia pracy, gdy oba adresy wskazują ten sam projekt albo gdy
# STAGING_DB_URL wskazuje ref prod.
set -euo pipefail

PROD_REF="wabeqpqrllwolhsceycd"
STAGING_REF="rppidrelebcsswhkupml"

die() { echo "BŁĄD: $*" >&2; exit 1; }

[[ -n "${PROD_DB_URL:-}" ]] || die "brak PROD_DB_URL"
[[ -n "${STAGING_DB_URL:-}" ]] || die "brak STAGING_DB_URL"
[[ "$PROD_DB_URL" != "$STAGING_DB_URL" ]] || die "PROD_DB_URL i STAGING_DB_URL są takie same"
[[ "$PROD_DB_URL" == *"$PROD_REF"* ]] || die "PROD_DB_URL nie wskazuje projektu prod ($PROD_REF)"
[[ "$STAGING_DB_URL" == *"$STAGING_REF"* ]] || die "STAGING_DB_URL nie wskazuje projektu staging ($STAGING_REF)"
[[ "$STAGING_DB_URL" != *"$PROD_REF"* ]] || die "STAGING_DB_URL zawiera ref prod: odmowa zapisu do prod"
[[ -d supabase/migrations ]] || die "uruchom z katalogu głównego repo"

for bin in psql pg_dump supabase; do
	command -v "$bin" >/dev/null || die "brak programu: $bin"
done
PG_MAJOR=$(pg_dump --version | sed -E 's/[^0-9]*([0-9]+).*/\1/')
(( PG_MAJOR >= 17 )) || die "pg_dump $PG_MAJOR jest za stary, potrzebny 17 lub nowszy"

echo "Staging ($STAGING_REF) zostanie NADPISANY danymi z prod ($PROD_REF). Prod jest tylko czytany."
read -r -p "Wpisz nazwę refu stagingu, żeby potwierdzić: " answer
[[ "$answer" == "$STAGING_REF" ]] || die "przerwane"

WORK=$(mktemp -d)
chmod 700 "$WORK"
# Zrzut zawiera dane graczy: kasujemy go zawsze, także po błędzie.
trap 'rm -rf "$WORK"' EXIT

PSQL_STAGING=(psql "$STAGING_DB_URL" --no-psqlrc --quiet --set ON_ERROR_STOP=1)

echo "1/6 Schemat z migracji repo (supabase db push)"
supabase db push --db-url "$STAGING_DB_URL" --include-all

echo "2/6 Czyszczenie danych z migracji na stagingu"
"${PSQL_STAGING[@]}" <<'SQL'
do $$
declare
	tables text;
begin
	select string_agg(format('%I.%I', schemaname, tablename), ', ')
	into tables
	from pg_tables
	where schemaname in ('public', 'private');
	if tables is not null then
		execute 'truncate table ' || tables || ' restart identity cascade';
	end if;
end $$;
delete from auth.identities;
delete from auth.users;
SQL

echo "3/6 Zrzut danych z prod (tylko odczyt)"
pg_dump "$PROD_DB_URL" --data-only --no-owner --no-privileges \
	--table=auth.users --table=auth.identities \
	--file="$WORK/auth.sql"
pg_dump "$PROD_DB_URL" --data-only --no-owner --no-privileges \
	--schema=public --schema=private \
	--exclude-table-data=public.push_tokens \
	--exclude-table-data=private.push_token_calls \
	--file="$WORK/game.sql"

echo "4/6 Wczytanie danych na staging (bez wyzwalaczy i kluczy obcych w trakcie)"
psql "$STAGING_DB_URL" --no-psqlrc --quiet --set ON_ERROR_STOP=1 --single-transaction --output=/dev/null \
	--command='set session_replication_role = replica' \
	--file="$WORK/auth.sql" \
	--file="$WORK/game.sql"

echo "5/6 Podmiana e-maili, profilu Google i wyłączenie crona"
"${PSQL_STAGING[@]}" <<'SQL'
begin;
update auth.users
set email = 'user-' || id || '@staging.invalid',
	phone = null,
	raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
		- 'email' - 'name' - 'full_name' - 'avatar_url' - 'picture' - 'phone'
where email is not null or phone is not null or raw_user_meta_data is not null;
update auth.identities
set identity_data = (coalesce(identity_data, '{}'::jsonb)
		- 'name' - 'full_name' - 'avatar_url' - 'picture' - 'phone')
	|| jsonb_build_object('email', 'user-' || user_id || '@staging.invalid')
where identity_data ? 'email';
do $$ begin perform cron.unschedule(jobid) from cron.job; end $$;
commit;
SQL

echo "6/6 Porównanie liczby wierszy (prod | staging)"
COUNT_SQL="select format('%s.%s', schemaname, relname) as t, n
from (
	select n.nspname as schemaname, c.relname,
		(xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', n.nspname, c.relname), false, true, '')))[1]::text::bigint as n
	from pg_class c join pg_namespace n on n.oid = c.relnamespace
	where c.relkind = 'r' and (n.nspname in ('public', 'private') or (n.nspname = 'auth' and c.relname in ('users', 'identities')))
) s order by 1"
psql "$PROD_DB_URL" --no-psqlrc --quiet --tuples-only --no-align --field-separator=' ' --command="$COUNT_SQL" | LC_ALL=C sort > "$WORK/prod_counts.txt"
psql "$STAGING_DB_URL" --no-psqlrc --quiet --tuples-only --no-align --field-separator=' ' --command="$COUNT_SQL" | LC_ALL=C sort > "$WORK/staging_counts.txt"
printf '%-40s %10s %10s\n' tabela prod staging
LC_ALL=C join -a1 -a2 -e0 -o 0,1.2,2.2 "$WORK/prod_counts.txt" "$WORK/staging_counts.txt" | awk '{ printf "%-40s %10s %10s\n", $1, $2, $3 }'
echo "Różnice są oczekiwane tylko dla public.push_tokens i private.push_token_calls (na stagingu 0)."
echo "Zadania crona na stagingu: $("${PSQL_STAGING[@]}" --tuples-only --no-align --command='select count(*) from cron.job')"
echo "Gotowe. Dalej: lista kontrolna w docs/SRODOWISKA.md (sekcja „Po kopii”)."
