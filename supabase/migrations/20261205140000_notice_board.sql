-- #707: Tablica (NOTICE_BOARD = 45, ADR 0084), budynek Wieści. Stoi od startu przy Dworze jak Targ, jedna na zamek, bez
-- poziomów, bez rozbiórki i przenoszenia, bez produkcji i bez kosztu. W bitwie jest przeszkodą bez wytrzymałości (nie cel),
-- więc wydanie z Tablicą dostaje nowy `sim_version` (ADR 0008).
--
-- Serwer musi to znać w zabudowie zamku:
-- - `private.castle_buildings_problem` (najnowsza wersja z `*_powder_house.sql`): Tablica najwyżej jedna i tylko na
--   poziomie 1 (`bad_building`), jak Targ; budynki bez poziomów to KEEP = 21 (poziom epoki), WATCHTOWER = 23,
--   MARKET = 33 i NOTICE_BOARD = 45 (`b.kind in (23, 33, 45)`, `building_over_manor`);
-- - wyzwalacz `castles_check_market` (z `*_market.sql`) pilnuje też Tablicy: z poprzedniego zapisu zostaje w tym samym
--   prostokącie (x, y, w, h), kod `notice_board_moved` (HTTP 422, SQLSTATE PT422). Niezniszczalna przeszkoda w dowolnym
--   miejscu byłaby murem za darmo. Wyjątek: zapis, w którym stoją same budynki startu, czyli „Zacznij od nowa” (#23):
--   START_KINDS = (5, 21, 23, 33, 45). Bez Tablicy w liście reset zamku z Tablicą kończyłby się `market_moved`;
-- - czasu budowy i kosztu Tablica nie ma: `private.build_time_ms` i `private.build_cost` dają 0 dla rodzaju spoza
--   tablic, a wymaganej technologii nie ma (`private.locked_new_building`), więc te funkcje się nie zmieniają.
-- Starszy klient nie zna rodzaju 45 i pomija go przy wczytaniu, więc jego zapis bez Tablicy dostanie
-- `notice_board_moved`; po wydaniu podnosi się minimalną wersję klienta (ADR 0006). Nowych danych o graczu nie ma.
-- Migrację wgrywa się PRZED wydaniem klienta z #707. Liczby pilnują `tests/test_notice_board.gd`,
-- `tests/test_building_sanity.gd` i pgTAP `supabase/tests/database/notice_board_test.sql`.

-- Reguły poziomów i kolejki zamku, z Tablicą (jedna, poziom 1).
create or replace function private.castle_buildings_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_manor_id bigint;
  v_manor bigint;
  -- najwyższy poziom donżonu: pierwszy poziom epoki zamku liczonej przez serwer (1 / 6 / 11 / 16)
  v_keep bigint := (array[1, 6, 11, 16])[private.castle_age(p_castle) + 1];
begin
  if exists (select 1 from private.castle_levels(p_castle) b where b.level < 0 or b.level > 20) then
    return 'bad_building';
  end if;
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 32 and b.level between 1 and 5) then
    return 'bad_building';
  end if;
  -- Węglarz, Kopalnia rudy, Kuźnia, Płatnerz, Warsztat kuszniczy i Fosa wodna (CHARCOAL_BURNER = 34, ORE_MINE = 35,
  -- FORGE = 36, ARMORER = 37, CROSSBOW_WORKSHOP = 38, WATER_MOAT = 39) i Baszta okrągła (ROUND_TOWER = 41)
  -- stoją od poziomu 11
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (34, 35, 36, 37, 38, 39, 41) and b.level between 1 and 10) then
    return 'bad_building';
  end if;
  -- Rusznikarnia (GUNSMITH = 43, #620) i Prochownia (POWDER_HOUSE = 44, #616) stoją od poziomu 16 (IV.1)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (43, 44) and b.level between 1 and 15) then
    return 'bad_building';
  end if;
  -- donżon (KEEP = 21) stoi tylko na pierwszym poziomie epoki: 1, 6, 11 albo 16 (ADR 0027)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 21 and b.level not in (1, 6, 11, 16)) then
    return 'bad_building';
  end if;
  -- Targ: jeden, poziom 1 (bez placu budowy, bez poziomów)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 33 and b.level <> 1)
      or (select count(*) from private.castle_levels(p_castle) b where b.kind = 33) > 1 then
    return 'bad_building';
  end if;
  -- Tablica (NOTICE_BOARD = 45, #707): jedna, poziom 1 (bez placu budowy, bez poziomów)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 45 and b.level <> 1)
      or (select count(*) from private.castle_levels(p_castle) b where b.kind = 45) > 1 then
    return 'bad_building';
  end if;
  select b.id, greatest(b.level, 1) into v_manor_id, v_manor
  from private.castle_levels(p_castle) b where b.kind = 5 order by b.id limit 1;
  v_manor := coalesce(v_manor, 1);
  if exists (select 1 from private.castle_levels(p_castle) b
      where b.id is distinct from v_manor_id
        and b.level > case when b.kind in (23, 33, 45) then 1 when b.kind = 21 then v_keep else v_manor end) then
    return 'building_over_manor';
  end if;
  if v_manor >= 6 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7"]'::jsonb) then
    return 'age_locked';
  end if;
  -- TRANSITION_TECHS II → III = ["G6"]
  if v_manor >= 11 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["G6"]'::jsonb) then
    return 'age_locked';
  end if;
  -- TRANSITION_TECHS III → IV = ["A12"] (ADR 0060)
  if v_manor >= 16 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["A12"]'::jsonb) then
    return 'age_locked';
  end if;
  -- miejsca kolejki za złoto (#447, ADR 0042): 0..MAX_EXTRA_SLOTS, a zleceń najwyżej BUILDERS + MAX_WAITING + miejsca
  if p_castle -> 'queue' ? 'extra_slots'
      and private.json_int(p_castle -> 'queue' -> 'extra_slots', 0, 4) is null then
    return 'bad_queue';
  end if;
  if jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
      and jsonb_array_length(p_castle -> 'queue' -> 'orders') > 4 + private.queue_extra_slots(p_castle) then
    return 'queue_full';
  end if;
  return null;
end;
$$;

revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;
grant execute on function private.castle_buildings_problem(jsonb) to service_role;

-- Prostokąt pierwszego budynku rodzaju `p_kind` z zapisu jako [x, y, w, h] (kolejność jak w `private.castle_levels`)
-- albo null. Uogólnia `private.market_rect` na Targ i Tablicę.
create function private.fixed_rect(p_castle jsonb, p_kind integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_array(x.e -> 3, x.e -> 4, x.e -> 5, x.e -> 6)
  from jsonb_array_elements(
      case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
        then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end)
    with ordinality as x(e, ord)
  where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
    and private.json_int(x.e -> 1, 0, 2147483647) = p_kind
  order by x.ord
  limit 1
$$;

revoke all on function private.fixed_rect(jsonb, integer) from public, anon, authenticated;

-- Przed zapisem zamku przez gracza: Targ (`market_moved`) i Tablica (`notice_board_moved`) zostają tam, gdzie stały,
-- chyba że w zapisie stoją same budynki startu (nowa gra). Budynek, którego nie było w poprzednim zapisie, może stanąć
-- (stary zamek dostaje go przy wczytaniu; serwer nie zna terenu). SECURITY DEFINER jak w `*_market.sql`: funkcje
-- pomocnicze są w schemacie private, a gracz zapisuje jako `authenticated`; czyta tylko `old` i `new` tego wiersza.
create or replace function private.check_castle_market()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_market jsonb := private.fixed_rect(old.data, 33);
  v_board jsonb := private.fixed_rect(old.data, 45);
begin
  -- serwer (service_role, migracje) pisze stan zaufany
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  -- START_KINDS = (5, 21, 23, 33, 45): „Zacznij od nowa” stawia Targ i Tablicę od nowa
  if not exists (select 1 from private.castle_levels(new.data) b where b.kind not in (5, 21, 23, 33, 45)) then
    return new;
  end if;
  if v_market is not null and private.fixed_rect(new.data, 33) is distinct from v_market then
    raise exception 'market_moved' using errcode = 'PT422';
  end if;
  if v_board is not null and private.fixed_rect(new.data, 45) is distinct from v_board then
    raise exception 'notice_board_moved' using errcode = 'PT422';
  end if;
  return new;
end;
$$;

revoke all on function private.check_castle_market() from public, anon, authenticated;
