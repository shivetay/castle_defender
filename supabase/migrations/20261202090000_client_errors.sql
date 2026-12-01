-- Raporty błędów z gry (#500, ADR 0048): błędy skryptów i silnika z loggera Godota, podgląd w panelu admina
-- (`castle_defender_admin`, strona `/admin/bledy`, shivetay/castle_defender_admin#9).
--
-- Klient zbiera błędy (`ErrorLogger`, `ErrorReports`), skleja powtórzenia w sesji w jeden wpis z licznikiem i co
-- ok. 60 s wysyła paczkę przez Edge Function `client_errors`. Funkcja bierze id gracza wyłącznie z tokenu i woła
-- `public.report_client_errors` (tylko service_role). Klient nie ma żadnych uprawnień do tabeli.
--
-- Wiersz: jeden wpis z paczki. `kind` (error, script, shader; ostrzeżeń nie zbieramy), `message` do 300 znaków,
-- `stack` do 1500, `count` 1..10 000 (ile razy błąd wystąpił w sesji), wersja gry i platforma z klienta, epoka
-- z `public.players.age` (serwer, nie klient), `created_at` z zegara serwera.
--
-- Limity (klient nie jest zaufany):
-- - paczka 1..20 wpisów (BATCH_MAX), inaczej `bad_errors`;
-- - najwyżej 100 wierszy na gracza na godzinę (HOURLY_MAX); nadmiar odpada po cichu, żeby klient nie ponawiał;
-- - serwer przycina pola i jeszcze raz wycina z nich JWT i adresy e-mail (klient robi to wcześniej, szerzej).
--
-- Odczyt: tylko admin (JWT z `app_metadata.role = 'admin'`, `public.is_admin()`) przez RLS i RPC z grupami
-- `admin_client_error_groups`. Gracz i anon nie czytają nic. Zmian i usuwania nie ma nikt: retencja 30 dni
-- (`private.purge_old_client_errors`, pg_cron co godzinę), a wiersze gracza znikają razem z kontem (cascade).
--
-- Dane gracza: `player_id` (do liczby dotkniętych graczy i do poczty w panelu). Komunikaty i stosy nie mają
-- danych osobowych ani tokenów. Testy: `supabase/tests/database/client_errors_test.sql`.

create table public.client_errors (
  id bigint generated always as identity primary key,
  player_id uuid not null references public.players (id) on delete cascade,
  kind text not null check (kind in ('error', 'script', 'shader')),
  -- MESSAGE_MAX = 300, STACK_MAX = 1500, COUNT_MAX = 10000 (ErrorReports w kliencie)
  message text not null check (char_length(message) between 1 and 300),
  stack text not null default '' check (char_length(stack) <= 1500),
  count integer not null default 1 check (count between 1 and 10000),
  game_version text not null check (game_version ~ '^[0-9A-Za-z.+-]{1,32}$'),
  age smallint not null check (age between 0 and 9),
  platform text not null check (platform ~ '^[A-Za-z0-9 ._-]{1,32}$'),
  created_at timestamptz not null default now()
);

comment on table public.client_errors is
  'Raporty błędów z gry (#500, ADR 0048). Zapis tylko service_role (Edge Function client_errors), odczyt tylko admin.';

create index client_errors_player_created_idx on public.client_errors (player_id, created_at);
create index client_errors_created_idx on public.client_errors (created_at);

alter table public.client_errors enable row level security;

revoke all on public.client_errors from public, anon, authenticated, service_role;
grant select on public.client_errors to authenticated;
-- service_role: tylko odczyt i usuwanie (sprzątanie ręczne); zapis idzie przez funkcję niżej
grant select, delete on public.client_errors to service_role;

create policy "client_errors: admin czyta" on public.client_errors
  for select to authenticated
  using ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Czyszczenie tekstu: JWT i adresy e-mail na `[…]`
-- ---------------------------------------------------------------------------------------------

create function private.scrub_client_text(p_text text, p_max integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select left(btrim(regexp_replace(regexp_replace(coalesce(p_text, ''),
    'eyJ[A-Za-z0-9_-]{4,}\.[A-Za-z0-9_-]{4,}(\.[A-Za-z0-9_-]+)?', '[…]', 'g'),
    '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}', '[…]', 'g')), p_max)
$$;

revoke all on function private.scrub_client_text(text, integer) from public, anon, authenticated;
-- woła ją `report_client_errors` (security invoker) w roli service_role
grant execute on function private.scrub_client_text(text, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis paczki (Edge Function `client_errors`, rola service_role; id gracza wyłącznie z tokenu)
-- ---------------------------------------------------------------------------------------------

create function public.report_client_errors(p_player uuid, p_version text, p_platform text, p_errors jsonb)
returns integer
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_age smallint;
  v_room integer;
  v_saved integer := 0;
  v_item jsonb;
  v_kind text;
  v_message text;
  v_stack text;
  v_count integer;
begin
  if p_errors is null or jsonb_typeof(p_errors) <> 'array'
      or jsonb_array_length(p_errors) < 1 or jsonb_array_length(p_errors) > 20 then  -- BATCH_MAX = 20
    raise exception 'bad_errors' using errcode = 'P0001';
  end if;
  if p_version is null or p_version !~ '^[0-9A-Za-z.+-]{1,32}$' then
    raise exception 'bad_version' using errcode = 'P0001';
  end if;
  if p_platform is null or p_platform !~ '^[A-Za-z0-9 ._-]{1,32}$' then
    raise exception 'bad_platform' using errcode = 'P0001';
  end if;
  -- blokada wiersza gracza: dwie równoległe paczki nie przekroczą limitu godzinowego
  select p.age into v_age from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  -- HOURLY_MAX = 100
  v_room := 100 - (select count(*)::integer from public.client_errors e
    where e.player_id = p_player and e.created_at > now() - interval '1 hour');
  for v_item in select value from jsonb_array_elements(p_errors) loop
    exit when v_saved >= v_room;
    continue when jsonb_typeof(v_item) <> 'object';
    v_kind := v_item ->> 'kind';
    continue when v_kind is null or v_kind not in ('error', 'script', 'shader');
    v_message := private.scrub_client_text(v_item ->> 'message', 300);
    continue when v_message = '';
    v_stack := private.scrub_client_text(v_item ->> 'stack', 1500);
    v_count := case when jsonb_typeof(v_item -> 'count') = 'number'
      then least(greatest(floor((v_item ->> 'count')::numeric), 1), 10000)::integer else 1 end;
    insert into public.client_errors (player_id, kind, message, stack, count, game_version, age, platform)
    values (p_player, v_kind, v_message, v_stack, v_count, p_version, v_age, p_platform);
    v_saved := v_saved + 1;
  end loop;
  return v_saved;
end;
$$;

comment on function public.report_client_errors(uuid, text, text, jsonb) is
  'Raporty błędów z gry (#500): zapis paczki do 20 wpisów, najwyżej 100 wierszy na gracza na godzinę (nadmiar odpada). Tylko service_role (Edge Function client_errors).';
revoke all on function public.report_client_errors(uuid, text, text, jsonb) from public, anon, authenticated;
grant execute on function public.report_client_errors(uuid, text, text, jsonb) to service_role;
-- funkcja jest security invoker, więc service_role potrzebuje INSERT; `id` i `created_at` ustawia baza
grant insert (player_id, kind, message, stack, count, game_version, age, platform)
  on public.client_errors to service_role;

-- ---------------------------------------------------------------------------------------------
-- Grupy błędów dla panelu admina
-- ---------------------------------------------------------------------------------------------

-- Grupa to rodzaj i komunikat w oknie [p_from, p_to) i opcjonalnie w jednej wersji gry: liczba zdarzeń (suma
-- `count`), liczba graczy, wersje, pierwsze i ostatnie wystąpienie i najnowszy stos. Najwyżej 200 grup,
-- najczęstsze pierwsze.
create function public.admin_client_error_groups(p_from timestamptz, p_to timestamptz, p_version text default null)
returns table (
  kind text,
  message text,
  events bigint,
  players bigint,
  versions text[],
  first_at timestamptz,
  last_at timestamptz,
  sample_stack text
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_from is null or p_to is null or p_from >= p_to then
    raise exception 'bad_range' using errcode = 'P0001';
  end if;
  return query
  select e.kind, e.message, sum(e.count)::bigint, count(distinct e.player_id)::bigint,
    array_agg(distinct e.game_version order by e.game_version), min(e.created_at), max(e.created_at),
    (array_agg(e.stack order by e.created_at desc, e.id desc))[1]
  from public.client_errors e
  where e.created_at >= p_from and e.created_at < p_to
    and (p_version is null or e.game_version = p_version)
  group by e.kind, e.message
  order by 3 desc, 7 desc
  limit 200;
end;
$$;

comment on function public.admin_client_error_groups(timestamptz, timestamptz, text) is
  'Raporty błędów z gry (#500): grupy po rodzaju i komunikacie dla panelu admina (/admin/bledy). Tylko admin (app_metadata.role = admin), RLS.';
revoke all on function public.admin_client_error_groups(timestamptz, timestamptz, text) from public, anon, authenticated;
grant execute on function public.admin_client_error_groups(timestamptz, timestamptz, text) to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Retencja: 30 dni, co godzinę paczką (jak ADR 0039)
-- ---------------------------------------------------------------------------------------------

create function private.purge_old_client_errors(p_limit integer default 5000)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_deleted integer;
begin
  -- RETENTION_DAYS = 30
  delete from public.client_errors e
  where e.id in (select x.id from public.client_errors x
    where x.created_at < now() - interval '30 days' order by x.created_at limit greatest(p_limit, 1));
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

comment on function private.purge_old_client_errors(integer) is
  'Raporty błędów z gry (#500): usuwa do p_limit wierszy starszych niż 30 dni. Woła go pg_cron co godzinę.';
revoke all on function private.purge_old_client_errors(integer) from public, anon, authenticated;

-- Harmonogram: co godzinę o :17 (poza :00, purge_old_attack_data o :41 i purge_inactive_guests o 03:23).
create extension if not exists pg_cron with schema pg_catalog;
select cron.unschedule(jobid) from cron.job where jobname = 'purge_old_client_errors';
select cron.schedule('purge_old_client_errors', '17 * * * *', 'select private.purge_old_client_errors()');
