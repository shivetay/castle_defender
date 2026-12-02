-- Zgłoszenia błędów od graczy (#452, ADR 0056): formularz „Zgłoś błąd” w Ustawieniach gry, odbiór w panelu admina
-- (`castle_defender_admin`, strona `/admin/zgloszenia`).
--
-- Gracz pisze krótki opis (10..500 znaków) i wybiera kategorię; gra dokleja kontekst techniczny: wersję gry,
-- platformę, język UI i tryb (`menu`, `build`, `battle`). Klient woła RPC `public.submit_bug_report` (REST,
-- rola authenticated, także konto gościa). Klient nie jest zaufany, więc wyzwalacz `private.bug_report_fill`
-- (security definer) sam ustawia gracza z `auth.uid()`, nick i epokę z `public.players`, status `new` i czas
-- serwera, wycina JWT i e-maile z opisu i pilnuje limitu: 3 zgłoszenia na godzinę i 10 na dobę na konto
-- (`rate_limited`). Bez seeda: serwer i tak ma zamek gracza po `player_id`.
--
-- Odczyt i zmiana statusu: tylko admin (JWT z `app_metadata.role = 'admin'`, `public.is_admin()`) przez RLS
-- i RPC `admin_bug_reports`, `admin_set_bug_report_status`. Statusy: `new` → `accepted` / `duplicate` /
-- `resolved` (kto i kiedy ustawia wyzwalacz). Gracz nie czyta nawet własnych zgłoszeń.
--
-- Dane gracza: `player_id` i nick z chwili zgłoszenia (do odpowiedzi pocztą z panelu). W opisie gracz może wpisać
-- coś osobistego, dlatego formularz o tym ostrzega, serwer wycina e-maile i JWT, wiersze znikają razem z kontem
-- (cascade), a zamknięte (`duplicate`, `resolved`) usuwa pg_cron 90 dni po zmianie statusu.
-- Testy: `supabase/tests/database/bug_reports_test.sql`.

create table public.bug_reports (
  id bigint generated always as identity primary key,
  player_id uuid not null references public.players (id) on delete cascade,
  -- nick z chwili zgłoszenia (jak `players.nickname`), żeby panel nie czytał tabeli graczy
  nickname text not null check (char_length(nickname) between 1 and 20),
  -- BugReport.CATEGORIES w kliencie
  category text not null default 'other' check (category in ('crash', 'ui', 'battle', 'save', 'other')),
  -- DESCRIPTION_MAX = 500 (po wycięciu JWT i e-maili może być krótszy niż DESCRIPTION_MIN z klienta)
  description text not null check (char_length(description) between 1 and 500),
  game_version text not null check (game_version ~ '^[0-9A-Za-z.+-]{1,32}$'),
  platform text not null check (platform ~ '^[A-Za-z0-9 ._-]{1,32}$'),
  language text not null check (language in ('pl', 'en')),
  mode text not null check (mode in ('menu', 'build', 'battle')),
  age smallint not null check (age between 0 and 9),
  status text not null default 'new' check (status in ('new', 'accepted', 'duplicate', 'resolved')),
  created_at timestamptz not null default now(),
  status_changed_at timestamptz,
  -- admin, który ostatnio zmienił status (bez klucza obcego: konto admina może zniknąć, wpis zostaje)
  status_by uuid
);

comment on table public.bug_reports is
  'Zgłoszenia błędów od graczy (#452, ADR 0056). Zapis gracz przez submit_bug_report (limit 3/h, 10/dobę), odczyt i status tylko admin.';

create index bug_reports_player_created_idx on public.bug_reports (player_id, created_at);
create index bug_reports_created_idx on public.bug_reports (created_at desc, id desc);
create index bug_reports_closed_idx on public.bug_reports (status_changed_at)
  where status in ('duplicate', 'resolved');

alter table public.bug_reports enable row level security;

revoke all on public.bug_reports from public, anon, authenticated, service_role;
-- gracz: tylko kolumny z formularza; resztę ustawia wyzwalacz
grant insert (category, description, game_version, platform, language, mode) on public.bug_reports to authenticated;
-- admin (RLS niżej): odczyt i sam status
grant select on public.bug_reports to authenticated;
grant update (status) on public.bug_reports to authenticated;
-- service_role: odczyt i usuwanie (sprzątanie ręczne)
grant select, delete on public.bug_reports to service_role;

create policy "bug_reports: gracz dodaje własne" on public.bug_reports
  for insert to authenticated
  with check (player_id = (select auth.uid()));

create policy "bug_reports: admin czyta" on public.bug_reports
  for select to authenticated
  using ((select public.is_admin()));

create policy "bug_reports: admin zmienia status" on public.bug_reports
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Wyzwalacze: gracz, nick, epoka, czas i limit przy zapisie; kto i kiedy przy zmianie statusu
-- ---------------------------------------------------------------------------------------------

create function private.bug_report_fill()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_player uuid := auth.uid();
  v_nick text;
  v_age smallint;
begin
  if v_player is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  -- DESCRIPTION_MIN = 10 także przy zapisie prosto do tabeli (bez RPC)
  if char_length(btrim(coalesce(new.description, ''))) < 10 then
    raise exception 'bad_description' using errcode = 'P0001';
  end if;
  -- blokada wiersza gracza: dwa równoległe zgłoszenia nie przekroczą limitu
  select p.nickname, p.age into v_nick, v_age from public.players p where p.id = v_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  -- HOURLY_MAX = 3, DAILY_MAX = 10
  if (select count(*) from public.bug_reports b
        where b.player_id = v_player and b.created_at > now() - interval '1 hour') >= 3
      or (select count(*) from public.bug_reports b
        where b.player_id = v_player and b.created_at > now() - interval '1 day') >= 10 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
  new.player_id := v_player;
  new.nickname := v_nick;
  new.age := v_age;
  new.description := private.scrub_client_text(new.description, 500);
  new.status := 'new';
  new.created_at := now();
  new.status_changed_at := null;
  new.status_by := null;
  if new.description = '' then
    raise exception 'bad_description' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function private.bug_report_fill() from public, anon, authenticated;

create trigger bug_reports_fill
  before insert on public.bug_reports
  for each row execute function private.bug_report_fill();

create function private.bug_report_status_stamp()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    new.status_changed_at := now();
    new.status_by := auth.uid();
  end if;
  return new;
end;
$$;

revoke all on function private.bug_report_status_stamp() from public, anon, authenticated;

create trigger bug_reports_status_stamp
  before update on public.bug_reports
  for each row execute function private.bug_report_status_stamp();

-- ---------------------------------------------------------------------------------------------
-- Gracz (REST: POST /rest/v1/rpc/submit_bug_report)
-- ---------------------------------------------------------------------------------------------

-- Zapis zgłoszenia. Złe pola dają `bad_*`, limit `rate_limited` (z wyzwalacza). Zwraca true po zapisie.
create function public.submit_bug_report(
  p_description text,
  p_category text,
  p_game_version text,
  p_platform text,
  p_language text,
  p_mode text
)
returns boolean
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_description text := btrim(coalesce(p_description, ''));
begin
  -- DESCRIPTION_MIN = 10, DESCRIPTION_MAX = 500
  if char_length(v_description) < 10 or char_length(v_description) > 500 then
    raise exception 'bad_description' using errcode = 'P0001';
  end if;
  if p_category is null or p_category not in ('crash', 'ui', 'battle', 'save', 'other') then
    raise exception 'bad_category' using errcode = 'P0001';
  end if;
  if p_game_version is null or p_game_version !~ '^[0-9A-Za-z.+-]{1,32}$'
      or p_platform is null or p_platform !~ '^[A-Za-z0-9 ._-]{1,32}$'
      or p_language is null or p_language not in ('pl', 'en')
      or p_mode is null or p_mode not in ('menu', 'build', 'battle') then
    raise exception 'bad_context' using errcode = 'P0001';
  end if;
  insert into public.bug_reports (category, description, game_version, platform, language, mode)
  values (p_category, v_description, p_game_version, p_platform, p_language, p_mode);
  return true;
end;
$$;

comment on function public.submit_bug_report(text, text, text, text, text, text) is
  'Zgłoszenia błędów (#452): zapis zgłoszenia gracza z tokenu; limit 3 na godzinę i 10 na dobę (rate_limited).';
revoke all on function public.submit_bug_report(text, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.submit_bug_report(text, text, text, text, text, text) to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Panel admina (/admin/zgloszenia)
-- ---------------------------------------------------------------------------------------------

-- Najwyżej 200 najnowszych zgłoszeń, opcjonalnie jednego statusu i jednej kategorii.
create function public.admin_bug_reports(p_status text default null, p_category text default null)
returns table (
  id bigint,
  player_id uuid,
  nickname text,
  category text,
  description text,
  game_version text,
  platform text,
  language text,
  mode text,
  age smallint,
  status text,
  created_at timestamptz,
  status_changed_at timestamptz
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
  return query
  select b.id, b.player_id, b.nickname, b.category, b.description, b.game_version, b.platform, b.language,
    b.mode, b.age, b.status, b.created_at, b.status_changed_at
  from public.bug_reports b
  where (p_status is null or b.status = p_status)
    and (p_category is null or b.category = p_category)
  order by b.created_at desc, b.id desc
  limit 200;
end;
$$;

comment on function public.admin_bug_reports(text, text) is
  'Zgłoszenia błędów (#452): 200 najnowszych dla panelu admina (/admin/zgloszenia). Tylko admin (app_metadata.role = admin), RLS.';
revoke all on function public.admin_bug_reports(text, text) from public, anon, authenticated;
grant execute on function public.admin_bug_reports(text, text) to authenticated;

-- Zmiana statusu zgłoszenia. Zwraca true, gdy zgłoszenie istnieje.
create function public.admin_set_bug_report_status(p_id bigint, p_status text)
returns boolean
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('new', 'accepted', 'duplicate', 'resolved') then
    raise exception 'bad_status' using errcode = 'P0001';
  end if;
  update public.bug_reports set status = p_status where id = p_id;
  return found;
end;
$$;

comment on function public.admin_set_bug_report_status(bigint, text) is
  'Zgłoszenia błędów (#452): zmiana statusu (new, accepted, duplicate, resolved) w panelu admina. Tylko admin, RLS.';
revoke all on function public.admin_set_bug_report_status(bigint, text) from public, anon, authenticated;
grant execute on function public.admin_set_bug_report_status(bigint, text) to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Retencja: zamknięte (duplikat, rozwiązane) 90 dni po zmianie statusu, raz na dobę paczką
-- ---------------------------------------------------------------------------------------------

create function private.purge_closed_bug_reports(p_limit integer default 5000)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_deleted integer;
begin
  -- CLOSED_RETENTION_DAYS = 90
  delete from public.bug_reports b
  where b.id in (select x.id from public.bug_reports x
    where x.status in ('duplicate', 'resolved') and x.status_changed_at < now() - interval '90 days'
    order by x.status_changed_at limit greatest(p_limit, 1));
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

comment on function private.purge_closed_bug_reports(integer) is
  'Zgłoszenia błędów (#452): usuwa do p_limit zamkniętych zgłoszeń 90 dni po zmianie statusu. Woła go pg_cron raz na dobę.';
revoke all on function private.purge_closed_bug_reports(integer) from public, anon, authenticated;

-- Harmonogram: codziennie o 04:29 (poza purge_inactive_guests o 03:23 i zadaniami co godzinę o :17 i :41).
create extension if not exists pg_cron with schema pg_catalog;
select cron.unschedule(jobid) from cron.job where jobname = 'purge_closed_bug_reports';
select cron.schedule('purge_closed_bug_reports', '29 4 * * *', 'select private.purge_closed_bug_reports()');
