-- Dar władcy: zakładka w panelu admina (#911, #49, ADR 0119).
--
-- Właścicielka zmienia pola dni (ilości, wagi, pule) i mnożnik epoki bez nowej wersji gry. Wzór jak w sezonach
-- (`*_seasons.sql`): RPC `admin_login_reward_*` są SECURITY INVOKER i sprawdzają `public.is_admin()`, admin pisze
-- przez RLS (kolumna `config`), a twarde granice i log zmian pilnują wyzwalacze SECURITY DEFINER w `private`.
--
-- Dlaczego wyzwalacz zamiast CHECK: CHECK `login_reward_settings_config` z migracji `login_reward` woła
-- `private.login_reward_config_problem` z uprawnieniami roli, która pisze wiersz. `authenticated` nie ma dostępu do
-- schematu `private` (i mieć nie powinien), więc zapis admina z JWT kończyłby się błędem uprawnień. Wyzwalacz BEFORE
-- woła tę samą funkcję jako właściciel i rzuca ten sam kod `23514` (check_violation), także dla `service_role`
-- i migracji. Granice bez zmian: złoto 0..100, drewno, kamień i żywność 0..5000, towary 0..100 sztuk, przyspieszenie
-- 5..50 %, waga 1..100, dzień ma 1 pole (paczka albo jedno losowanie) albo 2..8 pól koła.
--
-- Zmiana działa od następnego zakręcenia: `login_reward_claim` czyta ustawienia przy odbiorze, a wylosowane nagrody
-- leżą w `login_reward_claims` i się nie zmieniają.
--
-- Log `public.login_reward_audit`: kto (id admina z JWT, null dla serwera), kiedy, dzień (1..7, null: ustawienia
-- spoza dni), przed i po. Czyta tylko admin; gracz nie widzi ani ustawień (wag), ani logu, ani id admina.
-- pgTAP: `supabase/tests/database/login_reward_admin_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Twarde granice: wyzwalacz zamiast CHECK
-- ---------------------------------------------------------------------------------------------

alter table public.login_reward_settings drop constraint login_reward_settings_config;

create function private.login_reward_settings_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
begin
  v_problem := private.login_reward_config_problem(new.config);
  if v_problem is not null then
    raise exception 'bad_config' using errcode = '23514', detail = v_problem;
  end if;
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end;
$$;
revoke all on function private.login_reward_settings_guard() from public, anon, authenticated;

create trigger login_reward_settings_guard
  before insert or update on public.login_reward_settings
  for each row execute function private.login_reward_settings_guard();

-- ---------------------------------------------------------------------------------------------
-- Log zmian
-- ---------------------------------------------------------------------------------------------

create table public.login_reward_audit (
  id bigint generated always as identity primary key,
  actor uuid,
  -- dzień 1..7 (before/after: tablica pól dnia); null: reszta ustawień (mnożnik epoki, amunicja, pule)
  day smallint check (day is null or day between 1 and 7),
  before jsonb,
  after jsonb not null,
  at timestamptz not null default now()
);
comment on table public.login_reward_audit is
  'Log zmian Daru władcy (#911): admin (actor = auth.uid()) albo serwer (actor null), dzień albo reszta ustawień, przed i po. Czyta tylko admin.';
create index login_reward_audit_at_idx on public.login_reward_audit (at desc);

alter table public.login_reward_audit enable row level security;
revoke all on public.login_reward_audit from public, anon, authenticated;
grant select on public.login_reward_audit to authenticated;
grant select, insert, update, delete on public.login_reward_audit to service_role;
create policy "login_reward_audit: odczyt admina" on public.login_reward_audit
  for select to authenticated using ((select public.is_admin()));

create function private.login_reward_settings_log()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  for i in 0 .. 6 loop
    if (old.config -> 'days' -> i) is distinct from (new.config -> 'days' -> i) then
      insert into public.login_reward_audit (actor, day, before, after)
      values (auth.uid(), i + 1, old.config -> 'days' -> i, new.config -> 'days' -> i);
    end if;
  end loop;
  if (old.config - 'days') is distinct from (new.config - 'days') then
    insert into public.login_reward_audit (actor, day, before, after)
    values (auth.uid(), null, old.config - 'days', new.config - 'days');
  end if;
  return null;
end;
$$;
revoke all on function private.login_reward_settings_log() from public, anon, authenticated;

create trigger login_reward_settings_log
  after update on public.login_reward_settings
  for each row execute function private.login_reward_settings_log();

-- ---------------------------------------------------------------------------------------------
-- Uprawnienia admina do ustawień (RLS)
-- ---------------------------------------------------------------------------------------------

-- Gracz ma te same granty co admin, ale bez polityki nic nie widzi i nic nie zmienia (UPDATE trafia w 0 wierszy).
grant select, update (config) on public.login_reward_settings to authenticated;
create policy "login_reward_settings: odczyt admina" on public.login_reward_settings
  for select to authenticated using ((select public.is_admin()));
create policy "login_reward_settings: admin zmienia" on public.login_reward_settings
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Panel admina (/admin/dar)
-- ---------------------------------------------------------------------------------------------

-- Całe ustawienia z wagami i czas ostatniej zmiany.
create function public.admin_login_reward_settings()
returns table (config jsonb, updated_at timestamptz)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  return query select s.config, s.updated_at from public.login_reward_settings s where s.id = 1;
end;
$$;

-- Pola jednego dnia (1..7). Dzień 1 to stała paczka: jedno pole z samymi surowcami i złotem. Granice pól sprawdza
-- wyzwalacz (`23514 bad_config`, szczegół: klucz pola). Zwraca czas zmiany.
create function public.admin_login_reward_set_day(p_day integer, p_fields jsonb)
returns timestamptz
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_at timestamptz;
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_day is null or p_day not between 1 and 7 then
    raise exception 'bad_day' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_fields) is distinct from 'array' then
    raise exception 'bad_config' using errcode = '23514', detail = 'fields';
  end if;
  -- osobne IF-y, bo SQL nie gwarantuje kolejności warunków w OR (jsonb_object_keys rzuca błąd na nie-obiekcie)
  if p_day = 1 then
    if jsonb_array_length(p_fields) <> 1 or jsonb_typeof(p_fields -> 0) is distinct from 'object' then
      raise exception 'bad_day_one' using errcode = 'P0001';
    end if;
    if exists (select 1 from jsonb_object_keys(p_fields -> 0) k where k not in ('weight', 'wood', 'stone', 'food', 'gold')) then
      raise exception 'bad_day_one' using errcode = 'P0001';
    end if;
  end if;
  update public.login_reward_settings s set config = jsonb_set(s.config, array['days', (p_day - 1)::text], p_fields)
  where s.id = 1
  returning s.updated_at into v_at;
  if v_at is null then
    raise exception 'reward_unavailable' using errcode = 'P0001';
  end if;
  return v_at;
end;
$$;

-- Mnożnik epoki (drewno, kamień i żywność razy numer epoki zamku) dla wszystkich pól. Zwraca czas zmiany.
create function public.admin_login_reward_set_age_multiplier(p_on boolean)
returns timestamptz
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_at timestamptz;
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_on is null then
    raise exception 'bad_config' using errcode = '23514', detail = 'age_multiplier';
  end if;
  update public.login_reward_settings s set config = jsonb_set(s.config, '{age_multiplier}', to_jsonb(p_on))
  where s.id = 1
  returning s.updated_at into v_at;
  if v_at is null then
    raise exception 'reward_unavailable' using errcode = 'P0001';
  end if;
  return v_at;
end;
$$;

-- Najnowsze wpisy logu (1..200).
create function public.admin_login_reward_audit(p_limit integer default 50)
returns table (id bigint, actor uuid, day smallint, before jsonb, after jsonb, at timestamptz)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_limit is null or p_limit not between 1 and 200 then
    raise exception 'bad_args' using errcode = 'P0001';
  end if;
  return query select a.id, a.actor, a.day, a.before, a.after, a.at from public.login_reward_audit a
  order by a.at desc, a.id desc
  limit p_limit;
end;
$$;

comment on function public.admin_login_reward_settings() is
  'Dar władcy (#911): ustawienia z wagami dla panelu admina (/admin/dar). Tylko admin, RLS.';
comment on function public.admin_login_reward_set_day(integer, jsonb) is
  'Dar władcy (#911): pola dnia 1..7 (dzień 1: jedna paczka surowców i złota); granice pilnuje wyzwalacz, zmiana w logu. Tylko admin, RLS.';
comment on function public.admin_login_reward_set_age_multiplier(boolean) is
  'Dar władcy (#911): mnożnik epoki dla surowców wszystkich pól; zmiana w logu. Tylko admin, RLS.';
comment on function public.admin_login_reward_audit(integer) is
  'Dar władcy (#911): najnowsze wpisy logu zmian ustawień (1..200). Tylko admin, RLS.';

revoke all on function public.admin_login_reward_settings() from public, anon, authenticated;
revoke all on function public.admin_login_reward_set_day(integer, jsonb) from public, anon, authenticated;
revoke all on function public.admin_login_reward_set_age_multiplier(boolean) from public, anon, authenticated;
revoke all on function public.admin_login_reward_audit(integer) from public, anon, authenticated;
grant execute on function public.admin_login_reward_settings() to authenticated;
grant execute on function public.admin_login_reward_set_day(integer, jsonb) to authenticated;
grant execute on function public.admin_login_reward_set_age_multiplier(boolean) to authenticated;
grant execute on function public.admin_login_reward_audit(integer) to authenticated;
