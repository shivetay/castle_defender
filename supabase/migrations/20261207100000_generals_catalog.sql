-- Katalog generałów na serwerze i blokada generała z wyższej epoki (#596, ADR 0055).
--
-- Serwer zna rodzaje generałów i perki z jednego miejsca zamiast stałych 0..2 i 0..1 w kilku funkcjach:
-- - `private.generals_catalog()`: rodzaj → epoka (0 = I) i czy jest ze sklepu. KONTRAKT z grą: `Generals.KIND_AGE`
--   i `Generals.SHOP` (test Godota `test_generals_catalog` porównuje stałe gry z tym plikiem). Nowe rodzaje
--   dopisujemy na końcu numeracji, w kolejnej migracji, razem z grą.
-- - `private.general_perks_catalog()`: perk → epoka. KONTRAKT z `Generals.PERK_AGE`.
-- - `private.general_max()`, `private.general_perk_max()`, `private.general_age()`, `private.general_perk_age()`:
--   zakresy i epoki z katalogu.
--
-- Zmiany (najnowsze wersje funkcji z dopisanym katalogiem):
-- - `private.checked_generals(uuid, jsonb, integer)` (z `*_ruler_perks_age_three.sql`, nowy parametr: epoka zamku):
--   generał spoza katalogu albo z epoki wyższej niż zamek odpada przy zapisie jak zły wpis; perk z wyższej epoki
--   jest zdejmowany, a generał zostaje. Wyzwalacz `castles_check_generals` podaje epokę z `private.castle_age`.
--   Stara wersja z dwoma parametrami znika.
-- - `private.castle_general` (generał ataku z zamku): zakres z katalogu, rodzaj i perk z wyższej epoki pominięte
--   (atak idzie bez generała albo bez perka, bez błędu).
-- - `public.launch_attack` (z `*_attack_side.sql`): `bad_general` dla rodzaju spoza katalogu.
-- - `private.defense_problem` (z `*_defense_sanity.sql`): komendant obrony -1..general_max(). Komendant z wyższej
--   epoki nie ma się czym odezwać w bitwie: grą rządzi skład generałów zamku, z którego taki generał odpadł.
--
-- Edge Functions `launch_attack` i `start_attack` biorą zakres z `_shared/generals.ts` (MAX_GENERAL), a epokę
-- sprawdza baza.

-- ---------------------------------------------------------------------------------------------
-- Katalog
-- ---------------------------------------------------------------------------------------------

create function private.generals_catalog()
returns table (kind integer, age integer, shop boolean)
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, epoka (0 = I), ze sklepu; KONTRAKT: Generals.KIND_AGE, Generals.SHOP
  values (0, 0, false), (1, 0, false), (2, 0, false)
$$;

create function private.general_perks_catalog()
returns table (perk integer, age integer)
language sql
immutable
set search_path = ''
as $$
  -- perk, epoka (0 = I); KONTRAKT: Generals.PERK_AGE
  values (0, 0), (1, 1)
$$;

create function private.general_max()
returns integer
language sql
immutable
set search_path = ''
as $$
  select max(c.kind) from private.generals_catalog() c
$$;

create function private.general_perk_max()
returns integer
language sql
immutable
set search_path = ''
as $$
  select max(c.perk) from private.general_perks_catalog() c
$$;

-- Epoka rodzaju `p_kind` albo 2147483647 (spoza katalogu: nigdy dostępny).
create function private.general_age(p_kind integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((select c.age from private.generals_catalog() c where c.kind = p_kind), 2147483647)
$$;

create function private.general_perk_age(p_perk integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((select c.age from private.general_perks_catalog() c where c.perk = p_perk), 2147483647)
$$;

comment on function private.generals_catalog() is
  'Katalog generałów (#596, ADR 0055): rodzaj, epoka i czy ze sklepu. Kontrakt z Generals.KIND_AGE i Generals.SHOP.';
comment on function private.general_perks_catalog() is
  'Katalog perków generałów (#596): perk i epoka. Kontrakt z Generals.PERK_AGE.';

revoke all on function private.generals_catalog() from public, anon, authenticated;
revoke all on function private.general_perks_catalog() from public, anon, authenticated;
revoke all on function private.general_max() from public, anon, authenticated;
revoke all on function private.general_perk_max() from public, anon, authenticated;
revoke all on function private.general_age(integer) from public, anon, authenticated;
revoke all on function private.general_perk_age(integer) from public, anon, authenticated;
grant execute on function private.generals_catalog() to service_role;
grant execute on function private.general_perks_catalog() to service_role;
grant execute on function private.general_max() to service_role;
grant execute on function private.general_perk_max() to service_role;
grant execute on function private.general_age(integer) to service_role;
grant execute on function private.general_perk_age(integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Generałowie przy zapisie zamku
-- ---------------------------------------------------------------------------------------------

-- Generałowie z zapisu przycięci do złota i PD (jak w `*_ruler_perks_age_three.sql`), do katalogu i do epoki zamku.
create function private.checked_generals(p_player uuid, p_generals jsonb, p_age integer)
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
  v_seen integer[] := '{}';
  e jsonb;
  v_kind integer;
  v_level integer;
  v_xp bigint;
  v_perk integer;
  v_attack integer;
  v_cost bigint;
begin
  if p_generals is null or jsonb_typeof(p_generals) <> 'object' then
    return jsonb_build_object('roster', '[]'::jsonb, 'attack', -1);
  end if;
  select coalesce(sum(coalesce(a.loot[4], 0)), 0),
    coalesce(sum(coalesce(a.loot[4], 0)) filter (where a.defender_id is not null), 0),
    count(*), count(*) filter (where a.defender_id is not null)
  into v_gold, v_pvp_gold, v_battles, v_pvp_battles
  from public.attacks a
  where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player);
  v_gold := v_gold + 50 + 125;
  -- płatne zmiany perka władcy (#32) zużyły już złoto z tej samej górnej granicy
  v_spent := 50 * coalesce((select c.ruler_perk_paid from public.castles c where c.player_id = p_player), 0)
    -- płatne zmiany doktryny (#107) i dodatek Kupieckiej z fal PvE: ta sama górna granica co ruler_gold_left
    + 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500, ta sama górna granica co ruler_gold_left
    + 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    - coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0);
  v_xp_cap := (v_battles + 5) * 40;
  v_pvp_xp_cap := v_pvp_battles * 40;

  for e in
    select x.v from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
        then p_generals -> 'roster' else '[]'::jsonb end) with ordinality as x(v, ord)
    order by x.ord
  loop
    exit when jsonb_array_length(v_out) >= 3;
    if jsonb_typeof(e) <> 'object' then
      continue;
    end if;
    -- #596: rodzaj z katalogu i z epoki nie wyższej niż epoka zamku, inaczej wpis odpada jak zły wpis
    v_kind := private.json_int(e -> 'kind', 0, private.general_max())::integer;
    if v_kind is null or v_kind = any (v_seen) or private.general_age(v_kind) > p_age then
      continue;
    end if;
    -- rekrutacja: bez złota na nią ten i kolejni generałowie odpadają
    exit when v_spent + 50 > v_gold;
    v_cost := 50;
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
    -- niewydane PD: na poziomie 1 z dowolnych bitew, wyżej boty już ich nie dają (tylko PvP)
    v_xp := coalesce(private.json_int(e -> 'xp', 0, 300), 0);
    if v_level = 1 then
      v_xp := least(v_xp, v_xp_cap);
    else
      v_xp := least(v_xp, v_pvp_xp_cap, v_xp_cap);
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
    v_out := v_out || jsonb_build_array(jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp,
      'perk', v_perk));
  end loop;

  v_attack := private.json_int(p_generals -> 'attack', 0, private.general_max())::integer;
  if v_attack is null or not (v_attack = any (v_seen)) then
    v_attack := -1;
  end if;
  return jsonb_build_object('roster', v_out, 'attack', v_attack, 'pvp_gold',
    least(coalesce(private.json_int(p_generals -> 'pvp_gold', 0, 10000000), 0), greatest(0, v_pvp_gold - v_pvp_spent)));
end;
$$;

comment on function private.checked_generals(uuid, jsonb, integer) is
  'Generałowie z zapisu zamku przycięci do złota i PD, które gracz mógł zdobyć według serwera (#31), do katalogu i do epoki zamku p_age (#596).';
revoke all on function private.checked_generals(uuid, jsonb, integer) from public, anon, authenticated;

create or replace function private.check_castle_generals()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.data ? 'generals' then
    new.data := jsonb_set(new.data, '{generals}',
      private.checked_generals(new.player_id, new.data -> 'generals', private.castle_age(new.data)::integer));
  end if;
  return new;
end;
$$;

revoke all on function private.check_castle_generals() from public, anon, authenticated;

drop function private.checked_generals(uuid, jsonb);

-- ---------------------------------------------------------------------------------------------
-- Generał ataku
-- ---------------------------------------------------------------------------------------------

-- Generał rodzaju `p_kind` z danych zamku (jak w `*_attack_general.sql`): pierwszy pasujący wpis listy, poziom
-- i perk w zakresach katalogu; rodzaj i perk z epoki wyższej niż zamek pominięte.
create or replace function private.castle_general(p_data jsonb, p_kind integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  with g as (
    select e.v
    from jsonb_array_elements(case when jsonb_typeof(p_data -> 'generals' -> 'roster') = 'array'
        then p_data -> 'generals' -> 'roster' else '[]'::jsonb end) with ordinality as e(v, ord)
    where jsonb_typeof(e.v) = 'object' and private.json_int(e.v -> 'kind', 0, private.general_max()) = p_kind
      and private.general_age(p_kind) <= private.castle_age(p_data)
    order by e.ord
    limit 1
  ), l as (
    select g.v, coalesce(private.json_int(g.v -> 'level', 1, 3), 1)::integer as level,
      coalesce(private.json_int(g.v -> 'perk', 0, private.general_perk_max()), -1)::integer as perk from g
  )
  select jsonb_build_object('kind', p_kind, 'level', l.level,
    'perk', case when l.level >= 3 and l.perk >= 0 and private.general_perk_age(l.perk) <= private.castle_age(p_data)
      then l.perk else -1 end)
  from l
$$;

revoke all on function private.castle_general(jsonb, integer) from public, anon, authenticated;
grant execute on function private.castle_general(jsonb, integer) to service_role;

-- Zatwierdzenie planu (jak w `*_attack_side.sql`) z zakresem generała z katalogu.
create or replace function public.launch_attack(p_attacker uuid, p_attack uuid, p_plan jsonb, p_general integer,
  p_sim_version integer default null, p_side smallint default null)
returns table (
  castle jsonb,
  defense jsonb,
  plan jsonb,
  techs text[],
  general jsonb,
  ruler_perk smallint,
  server_losses boolean,
  doctrine smallint,
  side smallint
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  a public.attacks%rowtype;
  v_data jsonb;
  v_done jsonb;
begin
  if p_general is not null and (p_general < 0 or p_general > private.general_max()) then
    raise exception 'bad_general' using errcode = 'P0001';
  end if;
  if p_side is not null and (p_side < 0 or p_side > 3) then
    raise exception 'bad_side' using errcode = 'P0001';
  end if;
  select * into a from public.attacks t
  where t.id = p_attack and t.attacker_id = p_attacker
  for update;
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;
  if a.status <> 'started' or a.started_at < now() - interval '10 minutes' then
    raise exception 'attack_expired' using errcode = 'P0001';
  end if;
  if a.launched_at is null then
    -- #284 §2: wersja symulacji klienta musi mieć pack na workerze (unsupported_version → aktualizacja gry)
    a.sim_version := private.checked_sim_version(p_sim_version);
    a.orders := private.check_plan(p_plan, jsonb_array_length(a.attacker_army));
    -- #601: strona startu tylko z wersją symulacji, która ją zna; na gracza tylko odsłonięta zwiadem z serwera
    if p_side is not null then
      if coalesce(a.sim_version, 0) < 1001 then
        raise exception 'unsupported_version' using errcode = 'P0001';
      end if;
      if a.bot_idx is null and not private.attack_side_scouted(a, p_side) then
        raise exception 'side_hidden' using errcode = 'P0001';
      end if;
    end if;
    a.attack_side := p_side;
    select c.data into v_data from public.castles c where c.player_id = p_attacker;
    v_done := v_data -> 'research' -> 'done';
    a.attacker_techs := array(
      select code from unnest(array['A1', 'A2', 'A7']) as code
      where jsonb_typeof(v_done) = 'array' and v_done @> jsonb_build_array(code))
      -- poziomy doktryn ataku od 2 jako „A1:3” (sprawdzone przy zapisie zamku, castle_research_problem)
      || array(
        select code || ':' || private.tech_level(v_data, code) from unnest(array['A1', 'A2']) as code
        where private.tech_level(v_data, code) >= 2);
    a.attacker_general := case when p_general is null then null else private.castle_general(v_data, p_general) end;
    -- perk władcy (#32) z zamku na serwerze, sprawdzony przy zapisie (castles_check_ruler_perk); epokę
    -- sprawdzamy jeszcze raz, bo zamek zapisany przed tą migracją nie przeszedł przez wyzwalacz
    a.attacker_ruler_perk := private.castle_ruler_perk(v_data);
    if a.attacker_ruler_perk in (1, 4) and greatest(
        coalesce((select p.age from public.players p where p.id = p_attacker), 0),
        private.castle_age(v_data)) < 1 then
      a.attacker_ruler_perk := -1;
    end if;
    -- doktryna zamku (#107) z zamku na serwerze, sprawdzona przy zapisie (castles_check_doctrine) i jeszcze raz
    -- tu z S5 w badaniach (zamek zapisany przed tą migracją nie przeszedł przez wyzwalacz)
    a.attacker_doctrine := private.castle_doctrine(v_data);
    update public.attacks t set launched_at = now(), orders = a.orders, attacker_techs = a.attacker_techs,
      attacker_general = a.attacker_general, attacker_ruler_perk = a.attacker_ruler_perk,
      attacker_doctrine = a.attacker_doctrine, sim_version = a.sim_version, attack_side = a.attack_side,
      -- #427 (ADR 0019): straty tego ataku odejmie serwer (telefon dostaje to w odpowiedzi)
      server_losses = private.army_losses_on(a.defender_id, a.sim_version)
    where t.id = a.id;
    a.server_losses := private.army_losses_on(a.defender_id, a.sim_version);
  end if;
  -- ponowienie oddaje stronę zapisaną za pierwszym razem (jak plan i generała)
  return query select a.castle_snapshot - 'scout', a.defense_snapshot, a.orders,
    coalesce(a.attacker_techs, '{}'), a.attacker_general, coalesce(a.attacker_ruler_perk, -1::smallint),
    a.server_losses, coalesce(a.attacker_doctrine, -1::smallint), a.attack_side;
end;
$$;


revoke all on function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint)
  from public, anon, authenticated;
grant execute on function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Komendant obrony
-- ---------------------------------------------------------------------------------------------

-- Kod problemu z obroną w zapisie zamku (jak w `*_defense_sanity.sql`) z zakresem komendanta z katalogu.
create or replace function private.defense_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_def jsonb := p_castle -> 'defense';
  v_squads bigint[];
  e jsonb;
begin
  if v_def is null or jsonb_typeof(v_def) = 'null' then
    return null;
  end if;
  if jsonb_typeof(v_def) <> 'object' then
    return 'bad_defense';
  end if;
  -- TOWER_PRIORITIES = 4; komendant -1..general_max() z katalogu (#596)
  if v_def ? 'tower_priority' and private.json_int(v_def -> 'tower_priority', 0, 3) is null then
    return 'bad_defense';
  end if;
  if v_def ? 'commander' and private.json_int(v_def -> 'commander', -1, private.general_max()) is null then
    return 'bad_defense';
  end if;
  if v_def ? 'orders' then
    if jsonb_typeof(v_def -> 'orders') <> 'array' then
      return 'bad_defense';
    end if;
    v_squads := private.squad_ids(p_castle);
    for e in select x from jsonb_array_elements(v_def -> 'orders') x loop
      if not private.defense_order_ok(e, v_squads) then
        return 'bad_defense';
      end if;
    end loop;
    if (select count(distinct x -> 0) <> count(*) from jsonb_array_elements(v_def -> 'orders') x) then
      return 'bad_defense';
    end if;
  end if;
  if v_def ? 'traps' then
    if jsonb_typeof(v_def -> 'traps') <> 'array' or jsonb_array_length(v_def -> 'traps') > private.trap_limit(p_castle) then
      return 'bad_defense';
    end if;
    for e in select x from jsonb_array_elements(v_def -> 'traps') x loop
      if not private.defense_trap_ok(e, p_castle) then
        return 'bad_defense';
      end if;
    end loop;
    if (select count(distinct jsonb_build_array(x -> 1, x -> 2)) <> count(*)
        from jsonb_array_elements(v_def -> 'traps') x) then
      return 'bad_defense';
    end if;
  end if;
  return null;
end;
$$;

revoke all on function private.defense_problem(jsonb) from public, anon, authenticated;
grant execute on function private.defense_problem(jsonb) to service_role;
