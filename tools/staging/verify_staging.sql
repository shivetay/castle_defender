-- Sprawdzenie stagingu po kopii z prod (#514, ADR 0036). Tylko odczyt.
-- psql "$STAGING_DB_URL" --no-psqlrc --set ON_ERROR_STOP=1 --file tools/staging/verify_staging.sql
-- Każdy wiersz ma kolumnę ok; jedno false = kopia niegotowa (opis w docs/SRODOWISKA.md, § Po kopii).
select 'brak tokenów push' as check, count(*) = 0 as ok, count(*)::text as detail from public.push_tokens
union all
select 'brak limitów tokenów push', count(*) = 0, count(*)::text from private.push_token_calls
union all
select 'brak zadań pg_cron', count(*) = 0, coalesce(string_agg(jobname, ', '), '') from cron.job
union all
select 'e-maile podmienione', count(*) = 0, count(*)::text || ' adresów spoza @staging.invalid'
	from auth.users where email is not null and email not like '%@staging.invalid'
union all
select 'profile Google bez danych', count(*) = 0, count(*)::text || ' kont z imieniem/zdjęciem'
	from auth.users where raw_user_meta_data ?| array['name', 'full_name', 'avatar_url', 'picture', 'email']
union all
select 'tożsamości bez prawdziwych e-maili', count(*) = 0, count(*)::text
	from auth.identities where identity_data ? 'email' and identity_data->>'email' not like '%@staging.invalid'
union all
select 'gracze mają konta auth', count(*) = 0, count(*)::text || ' graczy bez auth.users'
	from public.players p where not exists (select 1 from auth.users u where u.id = p.id)
union all
select 'sim_versions obecne', count(*) > 0, count(*)::text from private.sim_versions
union all
select 'vault bez sekretów pusha', count(*) = 0, coalesce(string_agg(name, ', '), '')
	from vault.secrets where name in ('push_cron_secret', 'project_url')
order by 1;
