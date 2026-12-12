-- #1039 (spec #1035, ADR 0148): Mennica i technologia G32 Mennica (Gospodarka, epoka III, ★ III → IV, wymaga G31 i G23,
-- dopłata 100 zł). Mennica to ta sama Odlewnia złota (GOLD_FOUNDRY = 54) od poziomu 7 (pierwszy poziom budynku złota
-- epoki III, BuildingTypes.MINT_LEVEL), jak Kapliczka → Kaplica: przebudowa na poziom 7 wymaga G32, a budynek rośnie dalej
-- jak każdy budynek złota (3 poziomy na epokę Dworu), więc znika granica poziomu 6 z `*_gold_foundry.sql`. G32 to drugi
-- warunek przejścia III → IV, sprawdzany tylko dla przejścia, którego zamek jeszcze nie zrobił (jak G30 i G31).
-- Liczby TYMCZASOWE.
--
-- Decyzje właścicielki (#1035, „Ustalenia” Q7, Q16–Q19):
-- - gotowa Mennica (Odlewnia złota na poziomie 7+, także w ruinie) podnosi złoto Kopalni złota o MINT_GOLD = 2 zł na cykl
--   zamiast FOUNDRY_GOLD = 1 zł Odlewni (4 zł zamiast 2 na poziomach 1–3 Kopalni); premię liczy serwer
--   (`private.mine_bonus`, kolumna `castle_tax.mine_bonus`, teraz 0..2), a jej zmiana (także przebudowa Odlewni
--   na Mennicę) zamyka okres Kopalni jak zmiana poziomu (wyzwalacz `castles_tax` z `*_gold_foundry.sql` bez zmian);
-- - złoto za poziom Mennicy jak każdego budynku złota: GOLD_LEVEL_GOLD Odlewni ×2,5 na epokę (poziomy 7–9: 125/250/375),
--   bez zmian w `private.build_cost` (tabela z `*_gold_foundry.sql` ma już poziomy 1..15);
-- - dopłata w złocie do technologii łańcucha złota: GOLD_TECH_SURCHARGE = [20, 50, 100, 200, 400], G32 z epoki III: 100 zł
--   (`private.research_tech`);
-- - TRANSITION_TECHS III → IV = ["A12", "G32"], a `age_locked` dalej tylko z A12: zamek już w epoce IV nic nie traci.
--
-- Najnowsze wersje funkcji z nowymi tablicami (wymagana technologia bez zmian, drzewko z G32):
--   REQUIRED_TECH = {"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31"}
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O17": [4, ["O14"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G13": [4, ["G10", "G23"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
--
-- Nowe dane to tylko szerszy zakres istniejącej kolumny `castle_tax.mine_bonus` (stan budynku zamku), bez danych
-- osobowych; kasują się z zamkiem (`on delete cascade`). Tabelę dalej pisze tylko wyzwalacz `castles_tax`
-- (SECURITY DEFINER), `public.claim_tax` i `public.set_tax_percent` (service_role); gracz czyta własny wiersz (RLS bez
-- zmian).
--
-- Antycheat: telefon nie zna zegara serwera i nie dopisuje złota sam; premię serwer bierze z zapisu zamku, który przeszedł
-- wszystkie sprawdzenia: Mennicy nie zbuduje się bez G32 (`private.locked_new_building`, także zlecenie w kolejce),
-- poziomu 7+ nie postawi się przed epoką III Dworu (`building_over_manor`), a złoto za poziom wymusza bilans kosztu
-- budowy (`private.build_flow`).
--
-- Zgodność: starszy klient zna Odlewnię tylko do poziomu 6 i nie zna G32, więc jego zapisy przechodzą jak dotąd, poza
-- przejściem III → IV: nowy Dwór 16+ bez G32 to `building_locked`. `tax_status` ma te same kolumny; starszy klient
-- z #1038 przyjmuje stawkę Kopalni najwyżej 15 zł (poziom 15 z Odlewnią), więc z Mennicą odrzuci skrzynię dopiero
-- na poziomie 15 Kopalni (epoka V) i wtedy tylko nie pokaże jej stanu; złoto i odbiór liczy serwer. Mennica jest
-- w bitwie tym samym budynkiem co Odlewnia (bez zmian w symulacji). Migrację wgrywa CI („Wdrożenie Supabase”, ADR 0124)
-- PRZED wydaniem klienta z #1039.
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie. Liczby pilnują testy gry
-- (`tests/test_mint.gd` i testy zgodności z serwerem) po znacznikach, a pgTAP `supabase/tests/database/mint_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Skrzynia: premia Mennicy do Kopalni
-- ---------------------------------------------------------------------------------------------
-- złoto ponad stawkę poziomu Kopalni za cykl bieżącego okresu: FOUNDRY_GOLD = 1 z gotową Odlewnią złota, MINT_GOLD = 2
-- z Mennicą (Odlewnia na poziomie 7+), inaczej 0
alter table public.castle_tax drop constraint castle_tax_mine_bonus_check;
alter table public.castle_tax add constraint castle_tax_mine_bonus_check check (mine_bonus between 0 and 2);
revoke all on public.castle_tax from anon, authenticated;
grant select on public.castle_tax to authenticated;
grant select, insert, update, delete on public.castle_tax to service_role;

-- Premia budynków złota do cyklu Kopalni w zapisie zamku (GoldMine.bonus_of, GoldMine.foundry_bonus): najwyższa Odlewnia
-- złota (GOLD_FOUNDRY = 54, także w ruinie) daje MINT_GOLD = 2 na poziomie 7+ (Mennica), FOUNDRY_GOLD = 1 na poziomie
-- 1–6, a bez gotowej Odlewni 0.
create or replace function private.mine_bonus(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select coalesce(max(case when b.level >= 7 then 2 when b.level >= 1 then 1 else 0 end), 0)::smallint
  from private.castle_levels(p_castle) b where b.kind = 54
$$;
revoke all on function private.mine_bonus(jsonb) from public, anon, authenticated;
grant execute on function private.mine_bonus(jsonb) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Przebudowa na Mennicę, przejście III → IV i drzewko (najnowsze wersje)
-- ---------------------------------------------------------------------------------------------

-- Nowy budynek bez technologii z BuildConfig.REQUIRED_TECH, Kapliczka na Kaplicę bez U3, Odlewnia złota na Mennicę
-- bez G32 i nowe przejścia I → II bez G30, II → III bez G31 i III → IV bez G32 (tylko przejścia, których zamek jeszcze
-- nie zrobił).
create or replace function private.locked_new_building(p_old jsonb, p_new jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select exists (
    select 1
    from private.castle_levels(p_new) n
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31"}'::jsonb ->> n.kind::text) as tech) r
    where r.tech is not null
      and not exists (select 1 from private.castle_levels(p_old) o where o.id = n.id and o.kind = n.kind)
      -- coalesce: zapis bez `research` to brak technologii (null nie może przepuścić budynku)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> jsonb_build_array(r.tech), false))
  -- Kapliczka (CHAPEL = 42) na poziomie 6+ to Kaplica: nowy poziom 6+ (w zabudowie albo w kolejce) wymaga U3
  or exists (
    select 1
    from private.build_paid(p_new) n
    where n.kind = 42 and n.level >= 6
      and not exists (select 1 from private.build_paid(p_old) o where o.id = n.id and o.kind = n.kind and o.level = n.level)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> '["U3"]'::jsonb, false))
  -- Odlewnia złota (GOLD_FOUNDRY = 54) na poziomie 7+ to Mennica (#1039, ADR 0148): nowy poziom 7+ (w zabudowie albo
  -- w kolejce) wymaga G32 (BuildConfig.MINT_LEVEL_TECHS), jak Kaplica U3
  or exists (
    select 1
    from private.build_paid(p_new) n
    where n.kind = 54 and n.level >= 7
      and not exists (select 1 from private.build_paid(p_old) o where o.id = n.id and o.kind = n.kind and o.level = n.level)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> '["G32"]'::jsonb, false))
  -- Kopalnia złota (#1036, ADR 0148): G30 to warunek przejścia I → II (TRANSITION_TECHS I → II = ["O1", "G1", "A7", "G30"]),
  -- ale tylko przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 6+ (w zabudowie albo w kolejce), gdy stary
  -- zapis nie miał Dworu 6+, wymaga G30. Zamek już w epoce II lub dalej nic nie traci (`age_locked` bez G30).
  -- Także przy pierwszym zapisie (INSERT): stary zapis to `private.start_buildings` z Dworem 1
  or (exists (select 1 from private.build_paid(p_new) n where n.kind = 5 and n.level >= 6)
    and not exists (select 1 from private.build_paid(p_old) o where o.kind = 5 and o.level >= 6)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G30"]'::jsonb, false))
  -- Odlewnia złota (#1038, ADR 0148): G31 to warunek przejścia II → III (TRANSITION_TECHS II → III = ["G6", "G31"]),
  -- tak samo tylko przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 11+ (w zabudowie albo w kolejce), gdy
  -- stary zapis nie miał Dworu 11+, wymaga G31. Zamek już w epoce III lub dalej nic nie traci (`age_locked` bez G31).
  or (exists (select 1 from private.build_paid(p_new) n where n.kind = 5 and n.level >= 11)
    and not exists (select 1 from private.build_paid(p_old) o where o.kind = 5 and o.level >= 11)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G31"]'::jsonb, false))
  -- Mennica (#1039, ADR 0148): G32 to warunek przejścia III → IV (TRANSITION_TECHS III → IV = ["A12", "G32"]), tak samo
  -- tylko przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 16+ (w zabudowie albo w kolejce), gdy stary zapis
  -- nie miał Dworu 16+, wymaga G32. Zamek już w epoce IV lub dalej nic nie traci (`age_locked` bez G32).
  or (exists (select 1 from private.build_paid(p_new) n where n.kind = 5 and n.level >= 16)
    and not exists (select 1 from private.build_paid(p_old) o where o.kind = 5 and o.level >= 16)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G32"]'::jsonb, false))
$$;
revoke all on function private.locked_new_building(jsonb, jsonb) from public, anon, authenticated;

-- Poprawność zabudowy: jak w `*_gold_foundry.sql`, ale Odlewnia złota bez granicy poziomu 6 (od 7 to Mennica, #1039).
create or replace function private.castle_buildings_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_manor_id bigint;
  v_manor bigint;
  -- najwyższy poziom donżonu: pierwszy poziom epoki zamku liczonej przez serwer (1 / 6 / 11 / 16 / 21)
  v_keep bigint := (array[1, 6, 11, 16, 21])[private.castle_age(p_castle) + 1];
begin
  if exists (select 1 from private.castle_levels(p_castle) b where b.level < 0 or b.level > 25) then
    return 'bad_building';
  end if;
  -- Młyn (MILL = 32), Częstokół (STAKES = 48, #390) i Powroźnik (ROPEMAKER = 49, #819) stoją od poziomu 6
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (32, 48, 49) and b.level between 1 and 5) then
    return 'bad_building';
  end if;
  -- Częstokół (STAKES = 48, #390, ADR 0092) ulepsza się tylko do poziomu 10 (BuildConfig.LAST_LEVEL)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 48 and b.level > 10) then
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
  -- Odlewnia złota (GOLD_FOUNDRY = 54, #1038) stoi od poziomu 4 (pierwszy poziom budynku złota epoki II); od poziomu 7
  -- to Mennica (#1039), która rośnie dalej jak każdy budynek złota (granica z epoki Dworu niżej)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 54 and b.level between 1 and 3) then
    return 'bad_building';
  end if;
  -- Odlewnia dział (FOUNDRY = 51, #960) i Bastion (BASTION = 52, #959) stoją od poziomu 21 (V.1)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (51, 52) and b.level between 1 and 20) then
    return 'bad_building';
  end if;
  -- Bastion (#959, ADR 0139): dokładnie 8 pól [id, rodzaj, poziom, x, y, 2, 2, grot], grot 0..7 (BuildingTypes.Facing)
  if exists (select 1 from jsonb_array_elements(
        case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
          then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
      -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
        and private.json_int(x.e -> 1, 0, 2147483647) = 52
        and not (jsonb_array_length(x.e) = 8 and private.json_int(x.e -> 5, 2, 2) is not null
          and private.json_int(x.e -> 6, 2, 2) is not null and private.json_int(x.e -> 7, 0, 7) is not null)) then
    return 'bad_building';
  end if;
  -- Bastion (#959): jego 2×2 nie zachodzi na żaden inny wpis zabudowy (BuildGrid.place stawia tylko na wolnych kratkach,
  -- a mury pod spodem zastępuje, więc ich wpisów już nie ma)
  if exists (
      with r as (
        select x.ord,
          private.json_int(x.e -> 1, 0, 2147483647) as kind,
          private.json_int(x.e -> 3, 0, 63) as x0, private.json_int(x.e -> 4, 0, 63) as y0,
          private.json_int(x.e -> 5, 1, 64) as w, private.json_int(x.e -> 6, 1, 64) as h
        from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as x(e, ord)
        -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
        where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end)
      select 1 from r b join r o on o.ord <> b.ord
      where b.kind = 52 and b.x0 is not null and b.y0 is not null
        and o.x0 is not null and o.y0 is not null and o.w is not null and o.h is not null
        and o.x0 < b.x0 + 2 and o.x0 + o.w > b.x0 and o.y0 < b.y0 + 2 and o.y0 + o.h > b.y0) then
    return 'bad_building';
  end if;
  -- donżon (KEEP = 21) stoi tylko na pierwszym poziomie epoki: 1, 6, 11, 16 albo 21 (ADR 0027)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 21 and b.level not in (1, 6, 11, 16, 21)) then
    return 'bad_building';
  end if;
  -- Targ: jeden, poziom 1 (bez placu budowy, bez poziomów)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 33 and b.level <> 1)
      or (select count(*) from private.castle_levels(p_castle) b where b.kind = 33) > 1 then
    return 'bad_building';
  end if;
  -- Warsztat oblężniczy (SIEGE_WORKSHOP = 46, #662, ADR 0088): najwyżej jeden, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 46) > 1 then
    return 'bad_building';
  end if;
  -- Poborca podatkowy (TAX_COLLECTOR = 47, #372, ADR 0090): najwyżej jeden, z placem budowy i ruiną; bez poziomów
  -- (poziom 0 albo 1, wyżej `building_over_manor` niżej)
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 47) > 1 then
    return 'bad_building';
  end if;
  -- Odlewnia dział (FOUNDRY = 51, #960, ADR 0130): najwyżej jedna, z placem budowy i ruiną (druga nie podwaja żelaza)
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 51) > 1 then
    return 'bad_building';
  end if;
  -- Kopalnia złota (GOLD_MINE = 53, #1036, ADR 0148): najwyżej jedna, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 53) > 1 then
    return 'bad_building';
  end if;
  -- Odlewnia złota (GOLD_FOUNDRY = 54, #1038): najwyżej jedna, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 54) > 1 then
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
  -- Bastion (#959, BuildConfig.count_limit): BASTION_LIMIT_FIRST = 2 przy Dworze V.1 i o jeden więcej na każdy kolejny
  -- poziom Dworu, z placami budowy i ruinami; przed epoką V żadnego. Case w nawiasie, bo warunek `if` kończy się
  -- na pierwszym `then` poza nawiasami
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 52)
      > (case when v_manor >= 21 then 2 + (v_manor - 21) else 0 end) then
    return 'bad_building';
  end if;
  if exists (select 1 from private.castle_levels(p_castle) b
      where b.id is distinct from v_manor_id
        -- budynki złota (GOLD_MINE = 53, GOLD_FOUNDRY = 54): GOLD_LEVELS_PER_AGE = 3 poziomy na epokę Dworu (3, 6, 9, 12, 15)
        and b.level > case when b.kind in (23, 33, 45, 47) then 1 when b.kind = 21 then v_keep
          when b.kind in (53, 54) then 3 * ((v_manor - 1) / 5 + 1) else v_manor end) then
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
  -- przejście III → IV: tu tylko A12 (ADR 0060); G32 (#1039) sprawdza `locked_new_building` tylko dla nowego przejścia
  if v_manor >= 16 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["A12"]'::jsonb) then
    return 'age_locked';
  end if;
  -- TRANSITION_TECHS IV → V = ["O14"] (ADR 0126)
  if v_manor >= 21 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["O14"]'::jsonb) then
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

-- Koszt i czas technologii (ResearchConfig) z G32 Mennica i dopłatą w złocie (GOLD_TECH_SURCHARGE, epoka III: 100 zł).
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 405, 135, 3060000], "A6": [565, 185, 375, 125, 2790000], "A22": [725, 240, 485, 160, 3870000], "A46": [685, 225, 455, 150, 3600000], "A47": [565, 185, 375, 125, 2790000], "A36": [605, 200, 405, 135, 3060000], "A64": [725, 240, 485, 160, 3870000], "A48": [3725, 1240, 2480, 825, 20160000], "A49": [3885, 1295, 2590, 860, 21240000], "A50": [3885, 1295, 2590, 860, 21240000], "A51": [4695, 1565, 3130, 1040, 26640000], "A8": [4050, 1350, 2700, 900, 22320000], "A23": [4210, 1400, 2805, 935, 23400000], "A11": [2915, 970, 1940, 645, 15480000], "A9": [2430, 810, 1620, 540, 12240000], "A12": [4615, 1535, 3075, 1025, 24264000], "A10": [2590, 860, 1725, 575, 13320000], "A30": [2430, 810, 1620, 540, 12240000], "A24": [13605, 4535, 9070, 3020, 37440000], "A52": [11660, 3885, 7775, 2590, 30960000], "A53": [14900, 4965, 9935, 3310, 41760000], "A54": [12960, 4320, 8640, 2880, 35280000], "A55": [14255, 4750, 9500, 3165, 39600000], "A13": [11015, 3670, 7340, 2445, 28800000], "A14": [13605, 4535, 9070, 3020, 36720000], "A25": [11015, 3670, 7340, 2445, 28800000], "A56": [59615, 19870, 39740, 13245, 52200000], "A57": [59615, 19870, 39740, 13245, 52200000], "A15": [46655, 15550, 31100, 10365, 38700000], "A58": [57020, 19005, 38015, 12670, 48600000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 375, 125, 2790000], "A62": [2430, 810, 1620, 540, 12240000], "A63": [3725, 1240, 2480, 825, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 185, 60, 2790000], "O28": [1620, 2700, 810, 270, 12240000], "O29": [2480, 4140, 1240, 410, 20160000], "O4": [405, 675, 200, 65, 3060000], "O5": [375, 630, 185, 60, 2790000], "O30": [375, 630, 185, 60, 2790000], "O6": [1725, 2880, 860, 285, 13320000], "O7": [2160, 3600, 1080, 360, 17280000], "O8": [2160, 3600, 1080, 360, 17280000], "O9": [2375, 3960, 1185, 395, 19440000], "O10": [2375, 3960, 1185, 395, 19440000], "O26": [2160, 3600, 1080, 360, 17280000], "O27": [2590, 4320, 1295, 430, 21240000], "O11": [7340, 12240, 3670, 1220, 28800000], "O12": [7775, 12960, 3885, 1295, 30960000], "O13": [9070, 15120, 4535, 1510, 36720000], "O14": [16200, 27000, 8100, 2700, 66960000], "O15": [34560, 57600, 17280, 5760, 44100000], "O17": [34560, 57600, 17280, 5760, 44100000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 20, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 0, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 50, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 100, 35064000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G13": [63360, 31680, 31680, 0, 49500000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 630, 185, 2790000], "U13": [1150, 860, 2880, 860, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 630, 185, 2790000], "U16": [1080, 810, 2700, 810, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 375, 375, 2790000], "S5": [1350, 810, 1620, 1620, 12240000], "S14": [5130, 3075, 6155, 6155, 48600000], "S8": [5760, 3455, 6910, 6910, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- Drzewko technologii (TechTree.TECHS) z G32 Mennica (epoka III, wymaga G31 i G23) za G23.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O17": [4, ["O14"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G13": [4, ["G10", "G23"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;
