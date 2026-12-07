-- Sala chwały i nagroda top 4 na serwerze (#876, #825, ADR 0100, ADR 0114).
--
-- - `public.hall_of_fame (season, place, player_id, league)`: top 4 od Złotej każdego sezonu na zawsze. Wpis powstaje
--   po 48 h od zamknięcia sezonu, razem z rozliczeniem draftu, już po wykluczeniach. Brak wiersza to puste miejsce
--   (nikt nie spełnił progu). Usunięcie konta ustawia `player_id` na null: wpis zostaje jako „Gracz usunięty”, bez
--   nicku i herbu. Gracz czyta swój wiersz, admin wszystkie, pisze tylko serwer. Całą Salę (nick, liga, bez id) gra
--   dostaje przez `public.hall_of_fame_list(gracz)` w Edge Function `ranking` (`{"kind": "hall"}`).
-- - Trofeum zwycięzcy: `player_rewards` dostaje rodzaj `top_trophy` z ligą i miejscem (kolumna `place`), przyznawany
--   razem z wpisem w Sali chwały. Na zamku to trofeum (rodzaj 50) z 10. polem: miejscem
--   (`[id, 50, 1, x, y, 1, 1, sezon, liga, miejsce]`). Nadal najwyżej jedno trofeum na sezon.
-- - Wykluczenie z top 4: `season_results.top_excluded`. Admin ustawia je przez `public.admin_season_top4_exclude`
--   do `settled_at + 48 h` (przed rozliczeniem draftu) i może je cofnąć. Serwer przelicza wtedy `top_place`
--   (miejsca przesuwają się w górę, kolejny gracz od progu wchodzi i dostaje list o drafcie), a wykluczony nie
--   bierze udziału w drafcie, także jako zastępca. Nagrody lig zostają. Oba kroki trafiają do `season_audit`.
-- - Rodzaj nagrody głównej: klucz `top_reward` w ustawieniach sezonu (na razie tylko `ruler`), zamrażany przy starcie
--   jak reszta ustawień. Klucz jest opcjonalny, bo starszy panel admina zapisuje ustawienia bez niego; bez klucza
--   nagrodą są władcy. Gra pokazuje go jako „O co gramy”.
--
-- Nowe dane gracza: miejsce w Sali chwały i trofeum zwycięzcy (bez danych osobowych; nick jest bieżący z `players`,
-- jak w rankingu). pgTAP: `supabase/tests/database/hall_of_fame_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Ustawienia: rodzaj nagrody głównej
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261216120000_season_chest.sql`, plus `top_reward` (ADR 0100, 0114).
create or replace function private.season_default_settings()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"league_min": [900, 1050, 1150, 1250, 1400], "min_attacks": 10, "target_cap": 3,
    "activity_attacks": 3, "activity_days": 7, "top_league": 4, "top_count": 4, "elo_pair_cap": 3,
    "flag_wins": 5, "soft_reset": 0.3, "week_wins": 5, "week_crate_res": 300, "week_crate_gold": 20,
    "week_crate_days": 7, "league_gold": [0, 20, 30, 40, 50], "chest_res": 400, "chest_gold": 30,
    "chest_mult": [100, 120, 140, 160, 180, 200], "chest_days": 14, "general_league": 2, "slot_league": 3,
    "slot_days": 14, "top_reward": "ruler"}'::jsonb
$$;
revoke all on function private.season_default_settings() from public, anon, authenticated;

-- Rodzaje nagrody głównej z draftem. `general` (unikalni generałowie, ADR 0100) dojdzie z ich ticketem.
create function private.top_reward_kinds()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['ruler']
$$;
revoke all on function private.top_reward_kinds() from public, anon, authenticated;

-- Dotychczasowe sprawdzenie zostaje bez zmian pod nową nazwą; nowe dokłada opcjonalny `top_reward`.
alter function private.season_settings_ok(jsonb) rename to season_settings_base_ok;

create function private.season_settings_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p is not null and jsonb_typeof(p) = 'object'
    and private.season_settings_base_ok(p - 'top_reward')
    and (not p ? 'top_reward'
      or (jsonb_typeof(p -> 'top_reward') = 'string' and (p ->> 'top_reward') = any (private.top_reward_kinds())))
$$;
revoke all on function private.season_settings_ok(jsonb) from public, anon, authenticated;

-- Rodzaj nagrody głównej top 4 sezonu z jego ustawień (bez klucza: władcy).
create or replace function private.season_top_reward(p_season integer)
returns text
language sql
stable
set search_path = ''
as $$
  select coalesce((select s.settings ->> 'top_reward' from public.seasons s where s.number = p_season
    and (s.settings ->> 'top_reward') = any (private.top_reward_kinds())), 'ruler')
$$;
revoke all on function private.season_top_reward(integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Tabela Sali chwały i trofeum zwycięzcy
-- ---------------------------------------------------------------------------------------------

create table public.hall_of_fame (
  season integer not null references public.seasons (number),
  place smallint not null check (place >= 1),
  player_id uuid references public.players (id) on delete set null,
  league smallint not null check (league between 0 and 5),
  added_at timestamptz not null default now(),
  primary key (season, place)
);
comment on table public.hall_of_fame is
  'Sala chwały (#825, ADR 0100, 0114): top 4 od Złotej każdego sezonu, po 48 h przeglądu. player_id null: konto usunięte. Pisze tylko serwer.';
create index hall_of_fame_player_idx on public.hall_of_fame (player_id);

alter table public.hall_of_fame enable row level security;
revoke all on public.hall_of_fame from public, anon, authenticated;
grant select on public.hall_of_fame to authenticated;
grant select, insert, update, delete on public.hall_of_fame to service_role;

create policy "hall_of_fame: odczyt własnego" on public.hall_of_fame
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "hall_of_fame: odczyt admina" on public.hall_of_fame
  for select to authenticated using ((select public.is_admin()));

-- Jak w `20261221100000_legacy_units.sql` (#817), plus `top_trophy`.
alter table public.player_rewards add column place smallint check (place between 1 and 100);
alter table public.player_rewards drop constraint player_rewards_kind_check;
alter table public.player_rewards add constraint player_rewards_kind_check
  check (kind in ('crest', 'league_badge', 'pioneer', 'pve_top10', 'title', 'trophy', 'legacy_unit', 'top_trophy'));
alter table public.player_rewards drop constraint player_rewards_league_kind_check;
alter table public.player_rewards add constraint player_rewards_league_kind_check
  check ((kind in ('crest', 'league_badge', 'title', 'trophy', 'legacy_unit', 'top_trophy')) = (league is not null));
alter table public.player_rewards add constraint player_rewards_place_kind_check
  check ((kind = 'top_trophy') = (place is not null));
comment on table public.player_rewards is
  'Nagrody za sezon (#641, ADR 0108; #822; #817; #825): herb, odznaka ligi, Pionier, top 10 PvE epoki, tytuł, trofeum sezonu, jednostka dziedzictwa, trofeum zwycięzcy. league 0 Drewniana..5 Cesarska, age: epoka top 10 PvE, unit: jednostka dziedzictwa, place: miejsce w top 4. Pisze tylko serwer.';

-- ---------------------------------------------------------------------------------------------
-- Wykluczenie z top 4
-- ---------------------------------------------------------------------------------------------

alter table public.season_results add column top_excluded boolean not null default false;
comment on column public.season_results.top_excluded is
  'Wykluczenie z top 4 przez admina w ciągu 48 h po zamknięciu sezonu (#825, ADR 0100, 0114). Nagrody lig bez zmian.';

grant update (top_excluded) on public.season_results to authenticated;
create policy "season_results: admin wyklucza" on public.season_results
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

alter table public.season_audit drop constraint season_audit_action_check;
alter table public.season_audit add constraint season_audit_action_check
  check (action in ('create', 'set_end', 'end_now', 'settings', 'cancel', 'begin', 'settle', 'top4_exclude',
    'top4_restore'));

-- Miejsca w top 4 od nowa: jak w rozliczeniu sezonu (`private.season_standing_rows`: minimum udziału, liga od progu,
-- Elo, przy remisie wcześniejsza ostatnia zmiana Elo, potem id), bez wykluczonych.
create function private.season_assign_top(p_season integer)
returns void
language plpgsql
set search_path = ''
as $$
declare
  s public.seasons;
  v_league integer;
  v_count integer;
begin
  select * into s from public.seasons x where x.number = p_season;
  v_league := coalesce(private.json_int(s.settings -> 'top_league', 0, 5), 4);
  v_count := coalesce(private.json_int(s.settings -> 'top_count', 0, 100), 4);
  with c as (
    select x.player_id, row_number() over (order by x.rating desc, e.at asc nulls last, x.player_id) as place
    from public.season_results x
    left join private.season_elo_at e on e.season = x.season and e.player_id = x.player_id
    where x.season = p_season and x.eligible and not x.top_excluded and x.league >= v_league
  ), t as (
    select r.player_id, (select c.place from c where c.player_id = r.player_id and c.place <= v_count) as place
    from public.season_results r
    where r.season = p_season
  )
  update public.season_results r set top_place = t.place
  from t
  where r.season = p_season and r.player_id = t.player_id and r.top_place is distinct from t.place;
end;
$$;
revoke all on function private.season_assign_top(integer) from public, anon, authenticated;

-- List o drafcie do graczy z top 4 rozliczonego sezonu, którzy go jeszcze nie dostali (ogłoszenie draftu i nowi
-- w top 4 po wykluczeniu).
create function private.draft_announce(p_season integer)
returns void
language plpgsql
set search_path = ''
as $$
declare
  s public.seasons;
begin
  select * into s from public.seasons x where x.number = p_season;
  insert into public.mail_messages (recipient_id, batch_id, title, body, expires_at)
  select r.player_id, b.id, 'Draft władców',
    format('Jesteś w top 4 Sezonu %s. Przez 48 h od końca sezonu ustaw w panelu władcy kolejność władców. '
      || 'Serwer przydzieli ich według miejsc. Nowy władca dołączy od kolejnego sezonu.', s.number),
    now() + interval '30 days'
  from public.season_results r, (select gen_random_uuid() as id) b
  where r.season = s.number and r.top_place is not null
    and not exists (select 1 from public.mail_messages m
      where m.recipient_id = r.player_id and m.title = 'Draft władców' and m.created_at >= s.settled_at);
end;
$$;
revoke all on function private.draft_announce(integer) from public, anon, authenticated;

-- Reguły wykluczenia (admin z tokenu; serwer bez nich): ostatni rozliczony sezon, przed rozliczeniem draftu
-- i przed `settled_at + 48 h`, tylko gracz z minimum udziału i ligą od progu.
create function private.season_results_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  s public.seasons;
begin
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  select * into s from public.seasons x where x.status = 'settled' order by x.number desc limit 1;
  if s.number is distinct from new.season or now() >= s.settled_at + interval '48 hours'
      or exists (select 1 from private.season_drafts d where d.season = s.number and d.resolved_at is not null) then
    raise exception 'review_closed' using errcode = 'P0001';
  end if;
  if not new.eligible or new.league < coalesce(private.json_int(s.settings -> 'top_league', 0, 5), 4) then
    raise exception 'not_top_candidate' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.season_results_guard() is
  'Wykluczenie z top 4 (#825, ADR 0114): tylko ostatni rozliczony sezon, do settled_at + 48 h i przed draftem, tylko kandydat do top 4.';
revoke all on function private.season_results_guard() from public, anon, authenticated;

create trigger season_results_guard
  before update of top_excluded on public.season_results
  for each row when (old.top_excluded is distinct from new.top_excluded)
  execute function private.season_results_guard();

-- Po wykluczeniu albo cofnięciu: miejsca od nowa, wpis w logu i list o drafcie do nowych w top 4.
create function private.season_results_excluded()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.season_assign_top(new.season);
  insert into public.season_audit (season, actor, action, after)
  values (new.season, (select auth.uid()), case when new.top_excluded then 'top4_exclude' else 'top4_restore' end,
    jsonb_build_object('player', new.player_id, 'excluded', new.top_excluded));
  if exists (select 1 from private.season_drafts d where d.season = new.season) then
    perform private.draft_announce(new.season);
  end if;
  return null;
end;
$$;
comment on function private.season_results_excluded() is
  'Wykluczenie z top 4 (#825, ADR 0114): przeliczenie top_place, log w season_audit i list o drafcie do nowych w top 4.';
revoke all on function private.season_results_excluded() from public, anon, authenticated;

create trigger season_results_excluded
  after update of top_excluded on public.season_results
  for each row when (old.top_excluded is distinct from new.top_excluded)
  execute function private.season_results_excluded();

-- Wykluczenie gracza z top 4 albo jego cofnięcie (panel admina, JWT admina).
create function public.admin_season_top4_exclude(p_season integer, p_player uuid, p_excluded boolean)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_excluded is null then
    raise exception 'bad_args' using errcode = 'P0001';
  end if;
  update public.season_results set top_excluded = p_excluded where season = p_season and player_id = p_player;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
end;
$$;
comment on function public.admin_season_top4_exclude(integer, uuid, boolean) is
  'Nagroda top 4 (#825, ADR 0100, 0114): wykluczenie gracza z top 4 albo cofnięcie, do settled_at + 48 h. Tylko admin.';
revoke all on function public.admin_season_top4_exclude(integer, uuid, boolean) from public, anon;
grant execute on function public.admin_season_top4_exclude(integer, uuid, boolean) to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Draft bez wykluczonych, Sala chwały i trofeum zwycięzcy po 48 h
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261219100000_season_rulers.sql`, bez wykluczonych z top 4.
create or replace function private.top4_draft(p_season integer, p_kind text, p_variants text[])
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
    where r.season = p_season and r.eligible and not r.top_excluded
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
  'Draft nagrody głównej top 4 (#816, ADR 0112; #825): przydział wariantów po kolei według miejsca, z preferencji gracza, z pominięciem posiadanych i wykluczonych. Niczego nie zapisuje.';
revoke all on function private.top4_draft(integer, text, text[]) from public, anon, authenticated;

-- Jak w `20261219100000_season_rulers.sql`; ogłoszenie przez `private.draft_announce`, a po 48 h obok draftu
-- Sala chwały i trofeum zwycięzcy dla top 4 (już po wykluczeniach).
create or replace function private.season_draft_tick()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  d private.season_drafts;
  a record;
begin
  -- jedno przebiegnięcie naraz (pg_cron co minutę)
  if not pg_try_advisory_xact_lock(hashtext('season_draft_tick')) then
    return;
  end if;
  select * into s from public.seasons x where x.status = 'settled' order by x.number desc limit 1;
  if not found then
    return;
  end if;
  select * into d from private.season_drafts x where x.season = s.number for update;
  if not found then
    insert into private.season_drafts (season, kind) values (s.number, private.season_top_reward(s.number));
    perform private.draft_announce(s.number);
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

  insert into public.hall_of_fame (season, place, player_id, league)
  select r.season, r.top_place, r.player_id, r.league
  from public.season_results r
  where r.season = s.number and r.top_place is not null
  on conflict do nothing;

  insert into public.player_rewards (player_id, season, kind, league, place)
  select r.player_id, r.season, 'top_trophy', r.league, r.top_place
  from public.season_results r
  where r.season = s.number and r.top_place is not null
  on conflict do nothing;

  update private.season_drafts x set resolved_at = now() where x.season = s.number;
end;
$$;
comment on function private.season_draft_tick() is
  'Draft top 4 (#816, ADR 0112; #825): po rozliczeniu sezonu list do top 4, po settled_at + 48 h przydział (top4_draft), list do zwycięzców, Sala chwały i trofeum zwycięzcy. pg_cron co minutę.';
revoke all on function private.season_draft_tick() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Trofeum zwycięzcy w zapisie zamku
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261217100000_season_trophies.sql`, plus miejsce z pola 9 (wpis z 10 polami; null przy 9 polach albo
-- złej liczbie). Zwracane kolumny się zmieniają: drop + create.
drop function private.castle_trophies(jsonb);
create function private.castle_trophies(p_castle jsonb)
returns table (season bigint, league bigint, place bigint, well_formed boolean)
language sql
immutable
set search_path = ''
as $$
  select private.json_int(x.e -> 7, 1, 2147483647),
    private.json_int(x.e -> 8, 0, 5),
    private.json_int(x.e -> 9, 1, 100),
    jsonb_array_length(x.e) in (9, 10) and private.json_int(x.e -> 2, 1, 1) is not null
      and private.json_int(x.e -> 5, 1, 1) is not null and private.json_int(x.e -> 6, 1, 1) is not null
      and (jsonb_array_length(x.e) = 9 or private.json_int(x.e -> 9, 1, 100) is not null)
  from jsonb_array_elements(
      case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
        then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
  -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
  where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
    and private.json_int(x.e -> 1, 0, 2147483647) = 50
$$;
revoke all on function private.castle_trophies(jsonb) from public, anon, authenticated;

create or replace function private.check_castle_trophies()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
begin
  -- serwer (service_role, migracje) pisze stan zaufany
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if exists (select 1 from private.castle_trophies(new.data) t
      where not t.well_formed or t.season is null or t.league is null) then
    raise exception 'bad_trophy' using errcode = 'PT422';
  end if;
  -- najwyżej jedno trofeum danego sezonu na zamku (ligowe albo zwycięzcy)
  if exists (select 1 from private.castle_trophies(new.data) t group by t.season having count(*) > 1) then
    raise exception 'bad_trophy' using errcode = 'PT422';
  end if;
  if exists (select 1 from private.castle_trophies(new.data) t
      where not exists (select 1 from public.player_rewards r
        where r.player_id = new.player_id and r.season = t.season and r.league = t.league
          and ((t.place is null and r.kind = 'trophy') or (r.kind = 'top_trophy' and r.place = t.place)))) then
    raise exception 'trophy_not_owned' using errcode = 'PT422';
  end if;
  return new;
end;
$$;
comment on function private.check_castle_trophies() is
  'Trofeum sezonu (#822) i zwycięzcy (#825): gracz stawia na zamku tylko trofea ze swojej kolekcji (player_rewards, trophy albo top_trophy z miejscem), najwyżej jedno na sezon.';
revoke all on function private.check_castle_trophies() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odczyt dla gry (Edge Function `ranking`, service_role)
-- ---------------------------------------------------------------------------------------------

-- Sala chwały (sezony od najnowszego, miejsca rosnąco, najwyżej 50 sezonów) i rodzaj nagrody głównej sezonu
-- otwartego („O co gramy”, null bez sezonu). Bez id graczy: nick bieżący i liga, a po usunięciu konta `deleted`.
create function public.hall_of_fame_list(p_player uuid)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'top_reward', (select private.season_top_reward(s.number) from public.seasons s where s.status = 'open'),
    'rows', coalesce((
      select jsonb_agg(jsonb_build_object(
          'season', h.season,
          'place', h.place,
          'nickname', p.nickname,
          'league', case when h.player_id is null then null else h.league end,
          'deleted', h.player_id is null,
          'is_me', coalesce(h.player_id = p_player, false))
        order by h.season desc, h.place)
      from public.hall_of_fame h
      left join public.players p on p.id = h.player_id
      where h.season > coalesce((select max(x.season) from public.hall_of_fame x), 0) - 50
    ), '[]'::jsonb))
$$;
comment on function public.hall_of_fame_list(uuid) is
  'Sala chwały (#825, ADR 0100, 0114): wpisy z nickiem i ligą (bez id), własny wpis i rodzaj nagrody głównej otwartego sezonu. Tylko service_role (Edge Function ranking).';
revoke all on function public.hall_of_fame_list(uuid) from public, anon, authenticated;
grant execute on function public.hall_of_fame_list(uuid) to service_role;
grant execute on function private.season_top_reward(integer) to service_role;
grant execute on function private.top_reward_kinds() to service_role;
