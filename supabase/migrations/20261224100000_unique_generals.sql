-- Unikalni generałowie Sezonu 2 (#826, ADR 0100, ADR 0115): nagroda główna top 4, draft `general`.
--
-- - Rodzaje 12 Mistrz łuku, 13 Mistrz ognia, 14 Strażnik bramy, 15 Mistrz tarcz: `private.unique_general_kinds()`
--   (Generals.UNIQUE w grze). Do katalogu (`private.generals_catalog`, epoka I, nie ze sklepu) dopisze je migracja
--   klienta z danymi, perkami i portretami; do tego czasu zapis zamku i atak ich nie przyjmują (poza katalogiem).
-- - `private.general_is_shop` znaczy od teraz „nie werbuje się w Dworze”: generał ze sklepu albo unikalny. Tak jak
--   generał ze sklepu unikalny nie płaci 50 zł rekrutacji (`private.other_spend`, `private.general_spend`), może stać
--   w rezerwie i wraca do niej, gdy zniknie z zapisu (`private.generals_kept`). Ofertę Targu z unikalnym generałem
--   odrzuca ograniczenie `shop_offers_general_not_unique`, więc nie da się go kupić.
-- - `public.player_generals`: unikalni generałowie zdobyci w drafcie, na stałe (zerowanie sezonu ich nie dotyka,
--   kasują się z kontem). Gracz czyta swoje, admin wszystkie, pisze tylko serwer. Generał dołącza od razu po
--   rozliczeniu draftu i w każdym sezonie startuje od poziomu 1 (zerowanie zamku).
-- - Zapis zamku (`private.checked_generals`): unikalny generał bez wiersza w `player_generals` odpada po cichu, jak
--   generał ze sklepu bez odbioru oferty.
-- - Atak (wyzwalacz na `public.attacks`): generał ataku unikalny bez wiersza w `player_generals` to
--   `general_not_owned`, a z wersją symulacji poniżej UNIQUE_GENERALS_SIM_VERSION = 1200 (BattleConfig, wydanie
--   0.12.0: starszy pack nie zna perków 12–15) `unsupported_version`.
-- - Draft: `general` dochodzi do `private.top_reward_kinds()`. Warianty to rodzaje jako tekst ('12'..'15'). List
--   „Draft generałów” po rozliczeniu sezonu, a po 48 h „Nowy generał” do zwycięzców. RPC Edge Function `rulers`
--   obsługują oba rodzaje; `ruler_state` oddaje też zdobytych generałów.
--
-- Starszy klient nie zna rodzajów 12–15: pomija takiego generała przy wczytaniu, więc w jego bitwie komendant obrony
-- z unikalnym perkiem nie staje (jak Harcownik obrońcy, `*_harcownik.sql`); wynik liczy worker nowym packiem.
-- KONTRAKT: UNIQUE_GENERALS w Edge Function `rulers` (i Generals.UNIQUE, gdy rodzaje dojdą do gry).
-- Nowe dane gracza: zdobyci unikalni generałowie (rodzaj, sezon, miejsce w drafcie), bez danych osobowych.
-- pgTAP: `supabase/tests/database/unique_generals_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog
-- ---------------------------------------------------------------------------------------------

-- Unikalni generałowie (nagroda top 4); KONTRAKT: UNIQUE_GENERALS w Edge Function `rulers`.
create function private.unique_general_kinds()
returns integer[]
language sql
immutable
set search_path = ''
as $$
  select array[12, 13, 14, 15]
$$;
revoke all on function private.unique_general_kinds() from public, anon, authenticated;
grant execute on function private.unique_general_kinds() to service_role;

create function private.general_is_unique(p_kind integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_kind = any (private.unique_general_kinds()), false)
$$;
revoke all on function private.general_is_unique(integer) from public, anon, authenticated;
grant execute on function private.general_is_unique(integer) to service_role;

-- Czy rodzaj `p_kind` nie werbuje się w Dworze: generał ze sklepu albo unikalny (spoza katalogu: nie).
create or replace function private.general_is_shop(p_kind integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce((select c.shop from private.generals_catalog() c where c.kind = p_kind), false)
    or private.general_is_unique(p_kind)
$$;
revoke all on function private.general_is_shop(integer) from public, anon, authenticated;
grant execute on function private.general_is_shop(integer) to service_role;

-- Unikalnego generała nie da się kupić: oferta Targu z nim nie powstanie.
-- Rodzaje wpisane wprost (jak `player_generals`), bo ograniczenie z funkcją wymagałoby jej uprawnień u admina.
alter table public.shop_offers add constraint shop_offers_general_not_unique
  check (general is null or general not between 12 and 15);

-- Imię unikalnego generała do listów w poczcie (Generals.NAMES i GIVEN_NAMES w grze).
create function private.unique_general_title(p_kind integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_kind
    when 12 then 'Mistrz łuku Maren' when 13 then 'Mistrz ognia Nolt' when 14 then 'Strażnik bramy Osric'
    when 15 then 'Mistrz tarcz Piran' else 'Generał' end
$$;
revoke all on function private.unique_general_title(integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Zdobyci generałowie
-- ---------------------------------------------------------------------------------------------

create table public.player_generals (
  player_id uuid not null references public.players (id) on delete cascade,
  kind smallint not null check (kind between 12 and 15),
  season integer not null references public.seasons (number),
  place smallint not null check (place >= 1),
  unlocked_at timestamptz not null default now(),
  primary key (player_id, kind)
);
comment on table public.player_generals is
  'Unikalni generałowie zdobyci w drafcie top 4 (#826, ADR 0115): rodzaj, sezon i miejsce w drafcie. Zerowanie sezonu ich nie dotyka. Pisze tylko serwer.';
create index player_generals_season_idx on public.player_generals (season);

alter table public.player_generals enable row level security;
revoke all on public.player_generals from public, anon, authenticated;
grant select on public.player_generals to authenticated;
grant select, insert, update, delete on public.player_generals to service_role;

create policy "player_generals: odczyt własnych" on public.player_generals
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "player_generals: odczyt admina" on public.player_generals
  for select to authenticated using ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Zapis zamku
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_generals_reserve.sql`, plus unikalny generał tylko z wierszem w `player_generals`.
create or replace function private.checked_generals(p_player uuid, p_generals jsonb, p_age integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_gold bigint;
  v_pvp_gold bigint;
  v_battles bigint;
  v_pvp_battles bigint;
  v_xp_cap bigint;
  v_pvp_xp_cap bigint;
  v_spent bigint := 0;
  v_pvp_spent bigint := 0;
  v_out jsonb := '[]'::jsonb;
  v_reserve jsonb := '[]'::jsonb;
  v_seen integer[] := '{}';
  v_roster integer[] := '{}';
  v_dropped bigint[] := '{0, 0, 0, 0}';
  v_restored integer := 0;
  e jsonb;
  v_in_reserve boolean;
  v_kind integer;
  v_level integer;
  v_xp bigint;
  v_perk integer;
  v_attack integer;
  v_cost bigint;
  v_old jsonb;
begin
  -- kupieni z zamku na serwerze, których brak w zapisie, wracają do rezerwy (#788)
  select c.data -> 'generals' into v_old from public.castles c where c.player_id = p_player;
  p_generals := private.generals_kept(v_old, p_generals);
  select coalesce(sum(coalesce(a.loot[4], 0)), 0),
    coalesce(sum(coalesce(a.loot[4], 0)) filter (where a.defender_id is not null), 0),
    count(*), count(*) filter (where a.defender_id is not null)
  into v_gold, v_pvp_gold, v_battles, v_pvp_battles
  from public.attacks a
  where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player);
  v_gold := v_gold + 50 + 125;
  -- zwolnieni i przywróceni (#788): zapisani przez wyzwalacz i zmiana względem zamku na serwerze w tym zapisie
  select array[c.generals_dropped[1] + ch.dropped[1], c.generals_dropped[2] + ch.dropped[2],
      c.generals_dropped[3] + ch.dropped[3], c.generals_dropped[4] + ch.dropped[4]],
    c.generals_restored + ch.restored
  into v_dropped, v_restored
  from public.castles c cross join private.generals_change(c.data -> 'generals', p_generals) ch
  where c.player_id = p_player;
  v_dropped := coalesce(v_dropped, '{0, 0, 0, 0}');
  -- płatne zmiany perka władcy (#32) zużyły już złoto z tej samej górnej granicy
  v_spent := 50 * coalesce((select c.ruler_perk_paid from public.castles c where c.player_id = p_player), 0)
    -- płatne zmiany doktryny (#107) i dodatek Kupieckiej z fal PvE: ta sama górna granica co ruler_gold_left
    + 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500, ta sama górna granica co ruler_gold_left
    + 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    - coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0)
    -- generał ze sklepu (#599): cena w złocie z odbioru, ta sama górna granica co ruler_gold_left
    + coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.claimed_at >= private.castle_epoch(p_player)), 0)
    -- zwolnieni (#788) i RESTORE_GOLD = 50 za przywrócenie z rezerwy
    + v_dropped[1] + 50 * coalesce(v_restored, 0);
  v_pvp_spent := v_dropped[2];
  v_xp_cap := (v_battles + 5) * 40 - v_dropped[3];
  v_pvp_xp_cap := v_pvp_battles * 40 - v_dropped[4];

  for e, v_in_reserve in
    select x.v, s.reserve
    from (values (false, 'roster', 0), (true, 'reserve', 1)) as s(reserve, key, part)
    cross join lateral jsonb_array_elements(case when jsonb_typeof(p_generals -> s.key) = 'array'
        then p_generals -> s.key else '[]'::jsonb end) with ordinality as x(v, ord)
    order by s.part, x.ord
  loop
    if jsonb_typeof(e) <> 'object' or (not v_in_reserve and jsonb_array_length(v_out) >= 3) then
      continue;
    end if;
    -- #596: rodzaj z katalogu i z epoki nie wyższej niż epoka zamku, inaczej wpis odpada jak zły wpis
    v_kind := private.json_int(e -> 'kind', 0, private.general_max())::integer;
    if v_kind is null or v_kind = any (v_seen) or private.general_age(v_kind) > p_age then
      continue;
    end if;
    -- #788: w rezerwie tylko generał ze sklepu (#826: albo unikalny, `general_is_shop` obejmuje oba)
    if v_in_reserve and not private.general_is_shop(v_kind) then
      continue;
    end if;
    -- #599: generał ze sklepu tylko z odbiorem oferty od początku liczenia; jego rekrutacja to cena z odbioru
    -- (już w v_spent), więc nie płaci 50
    if private.general_is_shop(v_kind) and not private.general_is_unique(v_kind) and not exists (
        select 1 from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.general = v_kind
          and c.claimed_at >= private.castle_epoch(p_player)) then
      continue;
    end if;
    -- #826: unikalny generał tylko zdobyty w drafcie top 4 (na stałe, bez względu na sezon), bez opłaty
    if private.general_is_unique(v_kind) and not exists (select 1 from public.player_generals g
        where g.player_id = p_player and g.kind = v_kind) then
      continue;
    end if;
    v_cost := case when private.general_is_shop(v_kind) then 0 else 50 end;
    -- rekrutacja: bez złota na nią ten i kolejni generałowie odpadają
    exit when v_spent + v_cost > v_gold;
    v_level := coalesce(private.json_int(e -> 'level', 1, 3), 1)::integer;
    -- v_xp_cap i v_pvp_xp_cap to PD jeszcze nieprzydzielone: każdy przyjęty generał je zmniejsza (review #273),
    -- bo PD z jednej bitwy dostaje jeden generał. PD z PvP liczą się w obu pulach.
    -- poziom 2: złoto ogółem i 100 PD z dowolnych bitew
    if v_level >= 2 and (v_spent + v_cost + 80 > v_gold or v_xp_cap < 100) then
      v_level := 1;
    elsif v_level >= 2 then
      v_cost := v_cost + 80;
    end if;
    -- poziom 3: 150 złota z PvP (też w złocie ogółem) i 300 PD z PvP (też w PD ogółem, po poziomie 2)
    if v_level >= 3 and (v_spent + v_cost + 150 > v_gold or v_pvp_spent + 150 > v_pvp_gold
        or v_pvp_xp_cap < 300 or v_xp_cap - 100 < 300) then
      v_level := 2;
    elsif v_level >= 3 then
      v_cost := v_cost + 150;
      v_pvp_spent := v_pvp_spent + 150;
    end if;
    v_xp_cap := v_xp_cap - case when v_level >= 2 then 100 else 0 end - case when v_level >= 3 then 300 else 0 end;
    v_pvp_xp_cap := v_pvp_xp_cap - case when v_level >= 3 then 300 else 0 end;
    -- niewydane PD: na poziomie 1 z dowolnych bitew, wyżej boty już ich nie dają (tylko PvP); PD zwolnionych
    -- (#788) mogą zejść pule poniżej zera, więc PD nie mniej niż 0
    v_xp := coalesce(private.json_int(e -> 'xp', 0, 300), 0);
    if v_level = 1 then
      v_xp := greatest(least(v_xp, v_xp_cap), 0);
    else
      v_xp := greatest(least(v_xp, v_pvp_xp_cap, v_xp_cap), 0);
      v_pvp_xp_cap := v_pvp_xp_cap - v_xp;
    end if;
    v_xp_cap := v_xp_cap - v_xp;
    -- #596: perk z katalogu i z epoki nie wyższej niż epoka zamku, inaczej generał zostaje bez perka
    v_perk := case when v_level >= 3 then coalesce(private.json_int(e -> 'perk', 0, private.general_perk_max()), -1)::integer
      else -1 end;
    if v_perk >= 0 and private.general_perk_age(v_perk) > p_age then
      v_perk := -1;
    end if;
    v_spent := v_spent + v_cost;
    v_seen := v_seen || v_kind;
    if v_in_reserve then
      v_reserve := v_reserve || jsonb_build_array(jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp,
        'perk', v_perk));
    else
      v_roster := v_roster || v_kind;
      v_out := v_out || jsonb_build_array(jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp,
        'perk', v_perk));
    end if;
  end loop;

  -- generał ataku tylko ze składu: rezerwa nie dowodzi (#788)
  v_attack := private.json_int(p_generals -> 'attack', 0, private.general_max())::integer;
  if v_attack is null or not (v_attack = any (v_roster)) then
    v_attack := -1;
  end if;
  -- pusta rezerwa bez klucza: zapis bez kupionych w rezerwie jak przed #788
  return jsonb_build_object('roster', v_out, 'attack', v_attack, 'pvp_gold',
    least(coalesce(private.json_int(p_generals -> 'pvp_gold', 0, 10000000), 0), greatest(0, v_pvp_gold - v_pvp_spent)))
    || case when jsonb_array_length(v_reserve) > 0 then jsonb_build_object('reserve', v_reserve) else '{}'::jsonb end;
end;
$$;

comment on function private.checked_generals(uuid, jsonb, integer) is
  'Generałowie z zapisu zamku (skład i rezerwa kupionych, #788) przycięci do złota i PD, które gracz mógł zdobyć według serwera (#31), bez wydatków na zwolnionych, do katalogu i do epoki zamku p_age (#596).';
comment on function private.checked_generals(uuid, jsonb, integer) is
  'Generałowie z zapisu zamku (skład i rezerwa kupionych i unikalnych, #788, #826) przycięci do złota i PD, które gracz mógł zdobyć według serwera (#31), bez wydatków na zwolnionych, do katalogu, do epoki zamku p_age (#596) i do zdobytych unikalnych.';
revoke all on function private.checked_generals(uuid, jsonb, integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Atak
-- ---------------------------------------------------------------------------------------------

-- Generał ataku unikalny tylko zdobyty i tylko z wersją symulacji, która zna jego perk. `launch_attack` bierze
-- generała ze składu zamku na serwerze (już przyciętego przez `checked_generals`), więc to druga linia obrony.
create function private.attacks_check_unique_general()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_kind integer;
begin
  if new.attacker_general is null or jsonb_typeof(new.attacker_general) <> 'object' then
    return new;
  end if;
  v_kind := private.json_int(new.attacker_general -> 'kind', 0, 1000)::integer;
  if not private.general_is_unique(v_kind) then
    return new;
  end if;
  if not exists (select 1 from public.player_generals g where g.player_id = new.attacker_id and g.kind = v_kind) then
    raise exception 'general_not_owned' using errcode = 'P0001';
  end if;
  -- UNIQUE_GENERALS_SIM_VERSION: generała ataku i wersję zapisuje ten sam update w launch_attack
  if new.sim_version is null or new.sim_version < 1200 then
    raise exception 'unsupported_version' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_check_unique_general() is
  'Atak z unikalnym generałem (#826): bez wiersza w player_generals to general_not_owned, z wersją symulacji poniżej 1200 unsupported_version.';
revoke all on function private.attacks_check_unique_general() from public, anon, authenticated, service_role;

create trigger attacks_check_unique_general
  before insert or update of attacker_general, sim_version on public.attacks
  for each row execute function private.attacks_check_unique_general();

-- ---------------------------------------------------------------------------------------------
-- Draft generałów
-- ---------------------------------------------------------------------------------------------

create or replace function private.top_reward_kinds()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['ruler', 'general']
$$;
revoke all on function private.top_reward_kinds() from public, anon, authenticated;
grant execute on function private.top_reward_kinds() to service_role;

alter table public.season_draft_prefs drop constraint season_draft_prefs_kind_check;
alter table public.season_draft_prefs add constraint season_draft_prefs_kind_check check (kind in ('ruler', 'general'));
alter table private.season_drafts drop constraint season_drafts_kind_check;
alter table private.season_drafts add constraint season_drafts_kind_check check (kind in ('ruler', 'general'));

create or replace function private.draft_variants(p_kind text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case p_kind
    when 'ruler' then private.season_ruler_ids()
    when 'general' then array(select k::text from unnest(private.unique_general_kinds()) as k)
    else '{}'::text[] end
$$;
revoke all on function private.draft_variants(text) from public, anon, authenticated;
grant execute on function private.draft_variants(text) to service_role;

create or replace function private.draft_owned(p_player uuid, p_kind text)
returns text[]
language sql
stable
set search_path = ''
as $$
  select case p_kind
    when 'ruler' then coalesce((select array_agg(r.ruler) from public.player_rulers r where r.player_id = p_player),
      '{}'::text[])
    when 'general' then coalesce((select array_agg(g.kind::text) from public.player_generals g
      where g.player_id = p_player), '{}'::text[])
    else '{}'::text[] end
$$;
revoke all on function private.draft_owned(uuid, text) from public, anon, authenticated;

-- Tytuł listu o drafcie rodzaju nagrody (gra rozpoznaje list po tytule).
create function private.draft_title(p_kind text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_kind when 'general' then 'Draft generałów' else 'Draft władców' end
$$;
revoke all on function private.draft_title(text) from public, anon, authenticated;

-- Jak w `*_hall_of_fame.sql`, z tytułem i treścią według rodzaju draftu sezonu.
create or replace function private.draft_announce(p_season integer)
returns void
language plpgsql
set search_path = ''
as $$
declare
  s public.seasons;
  v_kind text;
  v_title text;
begin
  select * into s from public.seasons x where x.number = p_season;
  v_kind := coalesce((select d.kind from private.season_drafts d where d.season = p_season),
    private.season_top_reward(p_season));
  v_title := private.draft_title(v_kind);
  insert into public.mail_messages (recipient_id, batch_id, title, body, expires_at)
  select r.player_id, b.id, v_title,
    case v_kind
      when 'general' then format('Jesteś w top 4 Sezonu %s. Przez 48 h od końca sezonu ustaw kolejność '
        || 'unikalnych generałów. Serwer przydzieli ich według miejsc. Nowy generał dołączy od razu po drafcie.',
        s.number)
      else format('Jesteś w top 4 Sezonu %s. Przez 48 h od końca sezonu ustaw w panelu władcy kolejność władców. '
        || 'Serwer przydzieli ich według miejsc. Nowy władca dołączy od kolejnego sezonu.', s.number) end,
    now() + interval '30 days'
  from public.season_results r, (select gen_random_uuid() as id) b
  where r.season = s.number and r.top_place is not null
    and not exists (select 1 from public.mail_messages m
      where m.recipient_id = r.player_id and m.title = v_title and m.created_at >= s.settled_at);
end;
$$;
revoke all on function private.draft_announce(integer) from public, anon, authenticated;

-- Jak w `*_hall_of_fame.sql`, plus przydział unikalnych generałów.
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
    elsif d.kind = 'general' then
      insert into public.player_generals (player_id, kind, season, place)
      values (a.winner, a.variant::smallint, s.number, a.place)
      on conflict do nothing;
      insert into public.mail_messages (recipient_id, batch_id, title, body, expires_at)
      values (a.winner, gen_random_uuid(), 'Nowy generał',
        format('W drafcie Sezonu %s dostajesz generała: %s. Czeka w rezerwie w Dworze i zostaje z Tobą na stałe.',
          s.number, private.unique_general_title(a.variant::integer)),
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
  'Draft top 4 (#816, ADR 0112; #825; #826): po rozliczeniu sezonu list do top 4, po settled_at + 48 h przydział (top4_draft) władców albo unikalnych generałów, list do zwycięzców, Sala chwały i trofeum zwycięzcy. pg_cron co minutę.';
revoke all on function private.season_draft_tick() from public, anon, authenticated;

-- Jak w `*_season_rulers.sql`, plus zdobyci unikalni generałowie (`generals`).
create or replace function public.ruler_state(p_player uuid)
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
    'generals', coalesce((select jsonb_agg(jsonb_build_object('kind', g.kind, 'season', g.season)
      order by g.season, g.kind) from public.player_generals g where g.player_id = p_player), '[]'::jsonb),
    'season', v_season,
    'chosen', case when v_season is null then null
      else (select r.ruler from public.season_rulers r where r.player_id = p_player and r.season = v_season) end,
    'draft', v_draft);
end;
$$;
comment on function public.ruler_state(uuid) is
  'Władcy (#816, ADR 0112) i unikalni generałowie (#826): odblokowani władcy, zdobyci generałowie, wybór w trwającym sezonie i draft gracza. Tylko service_role (Edge Function rulers).';
revoke all on function public.ruler_state(uuid) from public, anon, authenticated;
grant execute on function public.ruler_state(uuid) to service_role;
