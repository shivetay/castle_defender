-- Władcy na serwerze (#870, #816, ADR 0096, 0099, 0100, 0112): odblokowania, draft top 4 na preferencjach,
-- wybór władcy na sezon i odmowa `ruler_locked` przy zapisie zamku.
--
-- - `public.player_rulers`: trwałe odblokowania z draftu (władca, sezon, miejsce w drafcie). Zerowanie sezonu ich
--   nie dotyka, kasują się z kontem.
-- - `public.season_rulers`: wybór władcy na sezon, jeden na sezon, bez zmiany. Bez wiersza gracz gra Kasztelanem.
-- - `public.season_draft_prefs`: kolejność wariantów nagrody, którą gracz z top 4 ustawia przez 48 h po zamknięciu
--   sezonu.
-- - Gracz czyta swoje wiersze, admin wszystkie. Nikt z klienta nie pisze: zapis tylko przez RPC dla service_role
--   (Edge Function `rulers`).
-- - `private.season_draft_tick` (pg_cron co minutę): po rozliczeniu sezonu list „Draft władców” do graczy z top 4,
--   po `settled_at + 48 h` rozliczenie draftu (`private.top4_draft`) i list „Nowy władca” do każdego zwycięzcy.
--   Osobno od `season_tick`, bo ten nic nie robi, gdy żaden sezon nie jest otwarty (przerwa).
-- - `private.check_castle_ruler` (wyzwalacz na `castles`): zapis gracza z `profile.ruler` równym władcy sezonowemu
--   innemu niż jego wybór na sezon zamku to `ruler_locked`. Kasztelan i starsze, nieznane identyfikatory przechodzą
--   jak dotąd (klient pokazuje je jako Kasztelana bez perka).
-- - `private.player_ruler(gracz, sezon)`: władca z wyboru (domyślnie Kasztelan), do perka w symulacji (#872).
--
-- Rodzaj nagrody top 4 to na razie zawsze `ruler` (`private.season_top_reward`); plan nagród i wykluczenie gracza
-- dokłada #825. Nowe dane gracza: odblokowani władcy, wybór na sezon i kolejność w drafcie (bez danych osobowych).
-- pgTAP: `supabase/tests/database/season_rulers_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Władcy
-- ---------------------------------------------------------------------------------------------

-- Władcy sezonowi w stałej kolejności draftu (ADR 0096, 0112). Kasztelan (`kasztelan`) jest zawsze dostępny.
create function private.season_ruler_ids()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['wojewoda', 'starosta', 'komes', 'wodz']
$$;
revoke all on function private.season_ruler_ids() from public, anon, authenticated;
grant execute on function private.season_ruler_ids() to service_role;

-- Nazwa władcy do listów w poczcie (jak `Rulers.NAMES` w kliencie).
create function private.ruler_title(p_ruler text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_ruler
    when 'wojewoda' then 'Wojewoda' when 'starosta' then 'Starosta' when 'komes' then 'Komes'
    when 'wodz' then 'Wódz' else 'Kasztelan' end
$$;
revoke all on function private.ruler_title(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Tabele
-- ---------------------------------------------------------------------------------------------

create table public.player_rulers (
  player_id uuid not null references public.players (id) on delete cascade,
  ruler text not null check (ruler in ('wojewoda', 'starosta', 'komes', 'wodz')),
  season integer not null references public.seasons (number),
  place smallint not null check (place >= 1),
  unlocked_at timestamptz not null default now(),
  primary key (player_id, ruler)
);
comment on table public.player_rulers is
  'Władcy odblokowani na stałe w drafcie top 4 (#816, ADR 0112): sezon i miejsce w drafcie. Zerowanie sezonu ich nie dotyka. Pisze tylko serwer.';
create index player_rulers_season_idx on public.player_rulers (season);

create table public.season_rulers (
  player_id uuid not null references public.players (id) on delete cascade,
  season integer not null references public.seasons (number),
  ruler text not null check (ruler in ('kasztelan', 'wojewoda', 'starosta', 'komes', 'wodz')),
  chosen_at timestamptz not null default now(),
  primary key (player_id, season)
);
comment on table public.season_rulers is
  'Wybór władcy na sezon (#816, ADR 0112): jeden na sezon, bez zmiany; bez wiersza Kasztelan. Pisze tylko serwer (ruler_choose).';
create index season_rulers_season_idx on public.season_rulers (season, ruler);

create table public.season_draft_prefs (
  season integer not null references public.seasons (number),
  player_id uuid not null references public.players (id) on delete cascade,
  kind text not null check (kind in ('ruler')),
  prefs text[] not null check (array_ndims(prefs) = 1 and cardinality(prefs) between 1 and 4
    and array_position(prefs, null) is null),
  updated_at timestamptz not null default now(),
  primary key (season, player_id, kind)
);
comment on table public.season_draft_prefs is
  'Kolejność wariantów nagrody top 4 ustawiona przez gracza w drafcie (#816, ADR 0112). Pisze tylko serwer (ruler_draft_prefs).';
create index season_draft_prefs_player_idx on public.season_draft_prefs (player_id);

-- Stan draftu sezonu: list do top 4 wysłany (`announced_at`), draft rozliczony (`resolved_at`).
create table private.season_drafts (
  season integer primary key references public.seasons (number),
  kind text not null check (kind in ('ruler')),
  announced_at timestamptz not null default now(),
  resolved_at timestamptz
);

alter table public.player_rulers enable row level security;
alter table public.season_rulers enable row level security;
alter table public.season_draft_prefs enable row level security;
alter table private.season_drafts enable row level security;

revoke all on public.player_rulers, public.season_rulers, public.season_draft_prefs from public, anon, authenticated;
revoke all on private.season_drafts from public, anon, authenticated;
grant select on public.player_rulers, public.season_rulers, public.season_draft_prefs to authenticated;
grant select, insert, update, delete on public.player_rulers, public.season_rulers, public.season_draft_prefs,
  private.season_drafts to service_role;

create policy "player_rulers: odczyt własnych" on public.player_rulers
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "player_rulers: odczyt admina" on public.player_rulers
  for select to authenticated using ((select public.is_admin()));
create policy "season_rulers: odczyt własnych" on public.season_rulers
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "season_rulers: odczyt admina" on public.season_rulers
  for select to authenticated using ((select public.is_admin()));
create policy "season_draft_prefs: odczyt własnych" on public.season_draft_prefs
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "season_draft_prefs: odczyt admina" on public.season_draft_prefs
  for select to authenticated using ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Władca gracza w sezonie i zapis zamku
-- ---------------------------------------------------------------------------------------------

-- Władca gracza w sezonie: z wyboru, domyślnie Kasztelan. Perk do symulacji bierze się stąd, nie z zapisu (#872).
create function private.player_ruler(p_player uuid, p_season integer)
returns text
language sql
stable
set search_path = ''
as $$
  select coalesce((select r.ruler from public.season_rulers r where r.player_id = p_player and r.season = p_season),
    'kasztelan')
$$;
revoke all on function private.player_ruler(uuid, integer) from public, anon, authenticated;
grant execute on function private.player_ruler(uuid, integer) to service_role;

create function private.check_castle_ruler()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_ruler text;
  v_season integer;
begin
  -- serwer (service_role, migracje) pisze stan zaufany
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  v_ruler := case when jsonb_typeof(new.data -> 'profile') = 'object' then new.data -> 'profile' ->> 'ruler' end;
  if v_ruler is null or not (v_ruler = any (private.season_ruler_ids())) then
    return new;
  end if;
  select p.castle_season into v_season from public.players p where p.id = new.player_id;
  if v_season is null or private.player_ruler(new.player_id, v_season) <> v_ruler then
    raise exception 'ruler_locked' using errcode = 'PT422';
  end if;
  return new;
end;
$$;
comment on function private.check_castle_ruler() is
  'Władcy (#816, ADR 0112): zapis gracza z władcą sezonowym innym niż jego wybór na sezon zamku to ruler_locked.';
revoke all on function private.check_castle_ruler() from public, anon, authenticated;

create trigger castles_check_ruler
  before insert or update of data on public.castles
  for each row execute function private.check_castle_ruler();

-- ---------------------------------------------------------------------------------------------
-- Draft top 4
-- ---------------------------------------------------------------------------------------------

-- Rodzaj nagrody głównej top 4 sezonu. Plan nagród (S2 generałowie, ADR 0100) dokłada #825.
create function private.season_top_reward(p_season integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select 'ruler'::text
$$;
revoke all on function private.season_top_reward(integer) from public, anon, authenticated;

-- Warianty nagrody danego rodzaju w stałej kolejności (bez preferencji gracz dostaje pierwszy wolny).
create function private.draft_variants(p_kind text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case p_kind when 'ruler' then private.season_ruler_ids() else '{}'::text[] end
$$;
revoke all on function private.draft_variants(text) from public, anon, authenticated;

-- Warianty, które gracz już ma.
create function private.draft_owned(p_player uuid, p_kind text)
returns text[]
language sql
stable
set search_path = ''
as $$
  select case p_kind
    when 'ruler' then coalesce((select array_agg(r.ruler) from public.player_rulers r where r.player_id = p_player),
      '{}'::text[])
    else '{}'::text[] end
$$;
revoke all on function private.draft_owned(uuid, text) from public, anon, authenticated;

-- Przydział draftu (ADR 0096, 0099, 0100, 0112): gracze z minimum udziału i ligą od progu `top_league` po kolei
-- (top_place, potem Elo, przy remisie id). Każdy bierze pierwszy wolny wariant ze swojej listy, a bez listy
-- pierwszy wolny w kolejności `p_variants`. Gracz, który ma wszystkie wolne warianty, odpada, a wariant przechodzi
-- na kolejne miejsce. Wariantów nie przyznaje się ponad ich liczbę. Niczego nie zapisuje.
create function private.top4_draft(p_season integer, p_kind text, p_variants text[])
returns table (winner uuid, variant text, place integer)
language plpgsql
stable
set search_path = ''
as $$
declare
  c record;
  v_remaining text[] := p_variants;
  v_owned text[];
  v_avail text[];
  v_pick text;
  v_place integer := 0;
begin
  for c in
    select r.player_id as pid
    from public.season_results r
    join public.seasons s on s.number = r.season
    where r.season = p_season and r.eligible
      and r.league >= coalesce(private.json_int(s.settings -> 'top_league', 0, 5), 4)
    order by r.top_place asc nulls last, r.rating desc, r.player_id
  loop
    exit when cardinality(v_remaining) = 0;
    v_place := v_place + 1;
    v_owned := private.draft_owned(c.pid, p_kind);
    v_avail := array(select u.v from unnest(v_remaining) with ordinality as u(v, i)
      where not (u.v = any (v_owned)) order by u.i);
    continue when cardinality(v_avail) = 0;
    select u.v into v_pick
    from public.season_draft_prefs d, unnest(d.prefs) with ordinality as u(v, i)
    where d.season = p_season and d.player_id = c.pid and d.kind = p_kind and u.v = any (v_avail)
    order by u.i
    limit 1;
    if v_pick is null then
      v_pick := v_avail[1];
    end if;
    v_remaining := array_remove(v_remaining, v_pick);
    winner := c.pid;
    variant := v_pick;
    place := v_place;
    return next;
    v_pick := null;
  end loop;
end;
$$;
comment on function private.top4_draft(integer, text, text[]) is
  'Draft nagrody głównej top 4 (#816, ADR 0112): przydział wariantów po kolei według miejsca, z preferencji gracza, z pominięciem posiadanych. Niczego nie zapisuje.';
revoke all on function private.top4_draft(integer, text, text[]) from public, anon, authenticated;

-- Ostatni rozliczony sezon i jego draft: list do top 4 po rozliczeniu, przydział po 48 h.
create function private.season_draft_tick()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  d private.season_drafts;
  a record;
  v_kind text;
begin
  -- jedno przebiegnięcie naraz (pg_cron co minutę)
  if not pg_try_advisory_xact_lock(hashtext('season_draft_tick')) then
    return;
  end if;
  select * into s from public.seasons x where x.status = 'settled' order by x.number desc limit 1;
  if not found then
    return;
  end if;
  v_kind := private.season_top_reward(s.number);
  select * into d from private.season_drafts x where x.season = s.number for update;
  if not found then
    insert into private.season_drafts (season, kind) values (s.number, v_kind);
    insert into public.mail_messages (recipient_id, batch_id, title, body, expires_at)
    select r.player_id, b.id, 'Draft władców',
      format('Jesteś w top 4 Sezonu %s. Przez 48 h od końca sezonu ustaw w panelu władcy kolejność władców. '
        || 'Serwer przydzieli ich według miejsc. Nowy władca dołączy od kolejnego sezonu.', s.number),
      now() + interval '30 days'
    from public.season_results r, (select gen_random_uuid() as id) b
    where r.season = s.number and r.top_place is not null;
    return;
  end if;
  if d.resolved_at is not null or now() < s.settled_at + interval '48 hours' then
    return;
  end if;
  for a in select * from private.top4_draft(s.number, d.kind, private.draft_variants(d.kind)) loop
    if d.kind = 'ruler' then
      insert into public.player_rulers (player_id, ruler, season, place)
      values (a.winner, a.variant, s.number, a.place)
      on conflict do nothing;
      insert into public.mail_messages (recipient_id, batch_id, title, body, expires_at)
      values (a.winner, gen_random_uuid(), 'Nowy władca',
        format('W drafcie Sezonu %s dostajesz władcę: %s. Wybierzesz go na starcie kolejnego sezonu.',
          s.number, private.ruler_title(a.variant)),
        now() + interval '30 days');
    end if;
  end loop;
  update private.season_drafts x set resolved_at = now() where x.season = s.number;
end;
$$;
comment on function private.season_draft_tick() is
  'Draft top 4 (#816, ADR 0112): po rozliczeniu sezonu list do top 4, po settled_at + 48 h przydział (top4_draft) i list do zwycięzców. pg_cron co minutę.';
revoke all on function private.season_draft_tick() from public, anon, authenticated;

select cron.schedule('season_draft', '* * * * *', 'select private.season_draft_tick()');

-- ---------------------------------------------------------------------------------------------
-- RPC dla Edge Function `rulers` (tylko service_role, gracz z tokenu)
-- ---------------------------------------------------------------------------------------------

-- Stan władców gracza: odblokowani, sezon trwający i wybór, a także draft, w którym gracz jest (ostatni rozliczony
-- sezon, gracz z top_place). Czasy w sekundach Unix.
create function public.ruler_state(p_player uuid)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_season integer := private.castle_season_now();
  v_starts timestamptz;
  v_draft jsonb;
  s public.seasons;
  d private.season_drafts;
  v_place smallint;
begin
  select x.starts_at into v_starts from public.seasons x where x.number = v_season;
  select * into s from public.seasons x where x.status = 'settled' order by x.number desc limit 1;
  if found then
    select r.top_place into v_place from public.season_results r where r.season = s.number and r.player_id = p_player;
    select * into d from private.season_drafts x where x.season = s.number;
    if v_place is not null and d.season is not null then
      v_draft := jsonb_build_object(
        'season', s.number,
        'kind', d.kind,
        'place', v_place,
        'closes_at', floor(extract(epoch from s.settled_at + interval '48 hours'))::bigint,
        'resolved', d.resolved_at is not null,
        'prefs', coalesce((select to_jsonb(p.prefs) from public.season_draft_prefs p
          where p.season = s.number and p.player_id = p_player and p.kind = d.kind), '[]'::jsonb),
        'variants', to_jsonb(private.draft_variants(d.kind)));
    end if;
  end if;
  return jsonb_build_object(
    'now', floor(extract(epoch from now()))::bigint,
    'unlocked', coalesce((select jsonb_agg(jsonb_build_object('ruler', r.ruler, 'season', r.season,
      'usable', v_starts is not null and r.unlocked_at <= v_starts) order by r.season, r.ruler)
      from public.player_rulers r where r.player_id = p_player), '[]'::jsonb),
    'season', v_season,
    'chosen', case when v_season is null then null
      else (select r.ruler from public.season_rulers r where r.player_id = p_player and r.season = v_season) end,
    'draft', v_draft);
end;
$$;
comment on function public.ruler_state(uuid) is
  'Władcy (#816, ADR 0112): odblokowani, wybór w trwającym sezonie i draft gracza. Tylko service_role (Edge Function rulers).';
revoke all on function public.ruler_state(uuid) from public, anon, authenticated;
grant execute on function public.ruler_state(uuid) to service_role;
grant execute on function private.castle_season_now() to service_role;
grant execute on function private.draft_variants(text) to service_role;

-- Wybór władcy na trwający sezon: Kasztelan albo władca odblokowany przed startem sezonu, raz na sezon.
create function public.ruler_choose(p_player uuid, p_ruler text)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  s public.seasons;
begin
  if p_ruler is null or not (p_ruler = 'kasztelan' or p_ruler = any (private.season_ruler_ids())) then
    raise exception 'bad_ruler' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.players p where p.id = p_player) then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select * into s from public.seasons x
  where x.number = private.castle_season_now() and now() >= x.starts_at and now() < x.ends_at;
  if not found then
    raise exception 'no_season' using errcode = 'P0001';
  end if;
  if p_ruler <> 'kasztelan' and not exists (select 1 from public.player_rulers r
      where r.player_id = p_player and r.ruler = p_ruler and r.unlocked_at <= s.starts_at) then
    raise exception 'ruler_locked' using errcode = 'P0001';
  end if;
  insert into public.season_rulers (player_id, season, ruler) values (p_player, s.number, p_ruler)
  on conflict do nothing;
  if not found then
    raise exception 'ruler_chosen' using errcode = 'P0001';
  end if;
  return jsonb_build_object('season', s.number, 'ruler', p_ruler);
end;
$$;
comment on function public.ruler_choose(uuid, text) is
  'Władcy (#816, ADR 0112): wybór władcy na trwający sezon, raz, tylko odblokowany przed startem sezonu. Tylko service_role (Edge Function rulers).';
revoke all on function public.ruler_choose(uuid, text) from public, anon, authenticated;
grant execute on function public.ruler_choose(uuid, text) to service_role;

-- Kolejność wariantów w drafcie: gracz z top_place ostatniego rozliczonego sezonu, przed rozliczeniem draftu
-- i przed settled_at + 48 h. Lista: 1–4 różne warianty rodzaju draftu.
create function public.ruler_draft_prefs(p_player uuid, p_prefs text[])
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  s public.seasons;
  d private.season_drafts;
begin
  select * into s from public.seasons x where x.status = 'settled' order by x.number desc limit 1;
  if found then
    select * into d from private.season_drafts x where x.season = s.number;
  end if;
  if d.season is null or d.resolved_at is not null or now() >= s.settled_at + interval '48 hours' then
    raise exception 'draft_closed' using errcode = 'P0001';
  end if;
  if p_prefs is null or array_ndims(p_prefs) is distinct from 1 or cardinality(p_prefs) not between 1 and 4
      or array_position(p_prefs, null) is not null
      or (select count(distinct u.v) from unnest(p_prefs) as u(v)) <> cardinality(p_prefs)
      or exists (select 1 from unnest(p_prefs) as u(v) where not (u.v = any (private.draft_variants(d.kind)))) then
    raise exception 'bad_prefs' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.season_results r
      where r.season = s.number and r.player_id = p_player and r.top_place is not null) then
    raise exception 'not_in_draft' using errcode = 'P0001';
  end if;
  insert into public.season_draft_prefs (season, player_id, kind, prefs) values (s.number, p_player, d.kind, p_prefs)
  on conflict (season, player_id, kind) do update set prefs = excluded.prefs, updated_at = now();
  return jsonb_build_object('season', s.number, 'prefs', to_jsonb(p_prefs));
end;
$$;
comment on function public.ruler_draft_prefs(uuid, text[]) is
  'Draft top 4 (#816, ADR 0112): kolejność wariantów gracza z top 4 przez 48 h po zamknięciu sezonu. Tylko service_role (Edge Function rulers).';
revoke all on function public.ruler_draft_prefs(uuid, text[]) from public, anon, authenticated;
grant execute on function public.ruler_draft_prefs(uuid, text[]) to service_role;
grant execute on function private.season_ruler_ids() to service_role;

-- ---------------------------------------------------------------------------------------------
-- Admin
-- ---------------------------------------------------------------------------------------------

-- Rozkład wyborów władców w sezonie, bez graczy (ADR 0096).
create function public.admin_ruler_choices(p_season integer)
returns table (ruler text, players bigint)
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
  select r.ruler, count(*)::bigint from public.season_rulers r where r.season = p_season
  group by r.ruler order by count(*) desc, r.ruler;
end;
$$;
comment on function public.admin_ruler_choices(integer) is
  'Władcy (#816, ADR 0096, 0112): liczba wyborów każdego władcy w sezonie, bez graczy. Tylko admin.';
revoke all on function public.admin_ruler_choices(integer) from public, anon;
grant execute on function public.admin_ruler_choices(integer) to authenticated;
