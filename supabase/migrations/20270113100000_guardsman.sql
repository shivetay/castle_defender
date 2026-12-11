-- Gwardzista z partyzaną (#962, ADR 0134): ciężka piechota epoki V (4), klasa ciężka (1), rodzaj jednostki 40
-- (GUARDSMAN = 40), ewolucja Pikiniera.
--
-- Szkoli go Dwór drużyny (WARBAND_HOUSE = 19) po A57 Gwardia; A57 jest już w drzewku (`private.tech_tree` z
-- `*_age_five_techs.sql`, epoka V, wymaga A49 i A24), więc drzewko się nie zmienia. Koszt: 20 żywności, kirys
-- (CUIRASS = 38) i partyzana (PARTISAN = 39); utrzymanie 1 żywności na godzinę i udźwig 5 jak piechota, szkolenie 80 s,
-- siła obrony 27 (w garnizonie 30). Liczby TYMCZASOWE. Zamek epoki niższej niż V i zamek bez A57 dostaje odmowę tych
-- samych reguł co dotąd (epoka i technologia z `private.unit_rules`). Partyzana to drzewce (×2 przeciw konnicy), co
-- liczy na serwerze ten sam kod GDScript, więc wydanie dostaje nowy `sim_version`.
--
-- Dwa nowe towary (GoodsConfig.Good) od poziomu 21 (V.1), po 18–22 na godzinę na V.1–V.5:
-- - kirys (38): Płatnerz (ARMORER = 37) z 3 żelaza (23) i 1 wyprawionej skóry (1), bez surowców;
-- - partyzana (39): Kuźnia (FORGE = 36) z 2 żelaza i 4 drewna.
-- Razem 5 żelaza na Gwardzistę, najwięcej w grze. Bez złota (ADR 0033). Przepisy stoją na końcu (ułamki cykli w zapisie
-- są indeksowane pozycją przepisu). Zmienia się:
-- - przepisy wytwórców (`private.goods_recipes`, kolejność GoodsConfig.RECIPES):
--   GOODS_RECIPES = [[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [44, 1, 1, {"35": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}], [37, 21, 1, {"38": 1}], [36, 21, 1, {"39": 1}]]
--   Pojemność zbrojowni bez zmian: ARMORY_CAPACITY = 1000 na każdy towar;
-- - liczba towarów (`private.castle_goods_problem`, `private.goods_amounts`, `private.goods_plan`,
--   `private.goods_balance`): GOODS_COUNT = 40, a zapis starszego klienta z OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38
--   dalej przechodzi (brakujące towary to 0), żeby gracz bez aktualizacji nie dostał `bad_goods`. Starszy klient nie
--   zna Gwardzisty, więc go nie zapisuje;
-- - górna granica zużycia surowców (`private.consumption_max`): dochodzi drewno partyzany:
--   GOODS_INPUTS = [[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [44, 1, 1, {"1": 1}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}]]
-- - bilans zużycia towarów (`private.goods_recipe_inputs`, `private.goods_balance`): kirys albo partyzana bez żelaza
--   (i kirys bez skóry) dostaje `goods_no_inputs`:
--   GOODS_RECIPE_INPUTS = [{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {"22": 2}, {"23": 2}, {"5": 3}, {"1": 1, "23": 3}, {"23": 2}]
-- - tabele jednostek z dopisanym Gwardzistą (niżej).
-- Produkcja surowców (`private.production_max`) i koszty zależne od epoki (`private.unit_goods_cost_at`) się nie
-- zmieniają. Nowych danych o graczu nie ma.
--
-- Antycheat: klient nie wyszkoli Gwardzisty bez A57, w zamku epoki niższej niż V ani bez kirysu i partyzany w zbrojowni
-- (`unit_rules`, `unit_no_goods`), a kirysów i partyzan nie wyprodukuje szybciej niż Płatnerz i Kuźnia na poziomie 21+
-- (`goods_too_fast`) ani bez żelaza (`goods_no_inputs`).
--
-- Funkcje to najnowsze wersje z `20270112100000_hajduk.sql` (jednostki, siła obrony), `20261210100000_ropemaker.sql`
-- (przepisy, wejścia, zapas, poprawność zbrojowni), `20270107100000_age_five_balance.sql` (zużycie surowców)
-- i `20270111100000_foundry.sql` (plan i bilans towarów z mnożnikiem Odlewni) z dopisanym Gwardzistą i towarami.
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla
-- service_role tylko tam, gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry (`tests/test_guardsman.gd`
-- i testy zgodności tabel) po znacznikach, a pgTAP `supabase/tests/database/guardsman_test.sql`. Migrację wgrywa się
-- PO `*_hajduk.sql` i PRZED wydaniem klienta z #962: nowy klient zapisuje 40 towarów, a serwer bez migracji odrzuci
-- taki zapis (`bad_goods`).
--
-- Tablice jednostek (indeks = UnitTypes.Unit):
--   UNIT_COUNT = 41
--   CARRY = [5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5]
--   UPKEEP = [1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 3, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1, 1, 3, 1, 1, 4, 6, 8, 4, 2, 2, 1, 1]
--   UNIT_CLASS = [0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0, 1]
--   UNIT_COST = [[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0], [0, 0, 20, 0]]
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}, {"38": 1, "39": 1}]
--   UNIT_RULES = [[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18], [4, "A57", 19]]
--   TRAIN_TIME_S = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80]
--   UNIT_POWER = [11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27]
--   GARRISON_UNIT_POWER = [12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30]

-- Liczba rodzajów jednostek (UnitTypes.count()).
create or replace function private.unit_count()
returns integer
language sql
immutable
set search_path = ''
as $$ select 41 $$;

-- Capacity łupu jednej jednostki (UnitTypes.CARRY).
create or replace function private.unit_carry(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5])[unit + 1], 0)
$$;

-- Utrzymanie jednej jednostki w żywności na godzinę (UnitTypes.UPKEEP).
create or replace function private.unit_upkeep(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 3, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1, 1, 3, 1, 1, 4, 6, 8, 4, 2, 2, 1, 1])[unit + 1], 0)
$$;

-- Klasa jednostki (UnitTypes.unit_class).
create or replace function private.unit_class(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0, 1])[unit + 1], -1)
$$;

-- Koszt jednostki `p_unit` w surowcach (UnitTypes.resource_cost).
create or replace function private.unit_res_cost(p_unit integer)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array(select (e #>> '{}')::bigint from jsonb_array_elements(coalesce(
    '[[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0], [0, 0, 20, 0]]'::jsonb
      -> p_unit, '[0, 0, 0, 0]'::jsonb)) e)
$$;

-- Towary za jedną jednostkę rodzaju `p_unit` (UnitTypes.goods_cost) jako {towar: ilość}; spoza tablicy {}. Gwardzista (40):
-- kirys (38) i partyzana (39).
create or replace function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}, {"38": 1, "39": 1}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;

-- Jednostki: [epoka, technologia ("" = bez), budynek rekrutacji (BuildingTypes.Kind)], indeks = UnitTypes.Unit.
create or replace function private.unit_rules()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18], [4, "A57", 19]]'::jsonb
$$;

-- Czas szkolenia jednostki `p_unit` w budynku na poziomie `p_level` w ms (RecruitmentConfig.train_ms), poziomy do 25.
create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790])[least(greatest(p_level, 1), 25)]
$$;

-- Siła obrony zamku (Strength.defense) jak w `*_hajduk.sql`, z Gwardzistą (40).
create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30];
  trap_power constant integer[] := array[6, 4, 4, 4, 7];
  fort_power constant integer[] := array[3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291];
  castle jsonb := case when jsonb_typeof(p_castle) = 'object' then p_castle else '{}'::jsonb end;
  layout jsonb;
  garrison bigint[];
  total bigint := 0;
begin
  -- układ obrony z defense_layouts, a bez wiersza obrona z zapisu zamku (jak w grze)
  layout := case
    when jsonb_typeof(p_layout) = 'object' then p_layout
    when jsonb_typeof(castle -> 'defense') = 'object' then castle -> 'defense'
    else '{}'::jsonb end;

  -- garnizon: ostatni poprawny rozkaz oddziału [id, zadanie, x, y, …] decyduje (DefensePlan.from_dict)
  select coalesce(array_agg(o.id), '{}') into garrison
  from (
    select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 0) as id, private.json_trunc_int(e.v -> 1) as task
    from jsonb_array_elements(case when jsonb_typeof(layout -> 'orders') = 'array'
      then layout -> 'orders' else '[]'::jsonb end) with ordinality as e(v, ord)
    where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 4 else false end
      and private.json_trunc_int(e.v -> 0) > 0
      and private.json_trunc_int(e.v -> 1) between 0 and 6
    order by private.json_trunc_int(e.v -> 0), e.ord desc
  ) o
  where o.task = 6;

  -- załoga: oddziały [id, rodzaj, liczba], pierwszy wpis danego id, liczba 0..SQUAD_SIZE (Recruitment.load_data)
  total := total + coalesce((
    select sum(least(greatest(s.n, 0), 10)
      * case when s.id = any (garrison) then garrison_power[s.unit + 1] else unit_power[s.unit + 1] end)
    from (
      select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 0) as id,
        private.json_trunc_int(e.v -> 1) as unit, private.json_trunc_int(e.v -> 2) as n
      from jsonb_array_elements(case when jsonb_typeof(castle -> 'recruitment' -> 'squads') = 'array'
        then castle -> 'recruitment' -> 'squads' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 3 else false end
        and private.json_trunc_int(e.v -> 0) > 0
        and private.json_trunc_int(e.v -> 1) between 0 and 40
        and private.json_trunc_int(e.v -> 2) is not null
      order by private.json_trunc_int(e.v -> 0), e.ord
    ) s
  ), 0);

  -- pułapki [rodzaj, x, y, …]: pierwsza na danej kratce (DefensePlan.from_dict)
  total := total + coalesce((
    select sum(trap_power[t.kind + 1])
    from (
      select distinct on (private.json_trunc_int(e.v -> 1), private.json_trunc_int(e.v -> 2)) private.json_trunc_int(e.v -> 0) as kind
      from jsonb_array_elements(case when jsonb_typeof(layout -> 'traps') = 'array'
        then layout -> 'traps' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 3 else false end
        and private.json_trunc_int(e.v -> 0) between 0 and 4
        and private.json_trunc_int(e.v -> 1) is not null
        and private.json_trunc_int(e.v -> 2) is not null
      order by private.json_trunc_int(e.v -> 1), private.json_trunc_int(e.v -> 2), e.ord
    ) t
  ), 0);

  -- umocnienia: budynki [id, rodzaj, poziom, x, y, szer., wys.], pierwszy wpis danego id; poziom
  -- powyżej 25 liczy się jak 25 (BattleConfig.building_hp), plac budowy (poziom 0) nie liczy się;
  -- Pomost strzelecki (PLATFORM = 40) ma w tablicy piąte miejsce (Strength.FORTS), za wieżą, a Baszta okrągła
  -- (ROUND_TOWER = 41) szóste
  total := total + coalesce((
    select sum(fort_power[(case when b.kind = 40 then 4 when b.kind = 41 then 5 else b.kind end) * 25 + least(b.lv, 25)])
    from (
      select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 1) as kind,
        private.json_trunc_int(e.v -> 2) as lv
      from jsonb_array_elements(case when jsonb_typeof(castle -> 'grid' -> 'buildings') = 'array'
        then castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
        and private.json_trunc_int(e.v -> 0) is not null
      order by private.json_trunc_int(e.v -> 0), e.ord
    ) b
    where (b.kind between 0 and 3 or b.kind in (40, 41)) and b.lv >= 1
  ), 0);

  return least(total, 2147483647)::integer;
end;
$$;

revoke all on function private.unit_count() from public, anon, authenticated;
revoke all on function private.unit_carry(integer) from public, anon, authenticated;
revoke all on function private.unit_upkeep(integer) from public, anon, authenticated;
revoke all on function private.unit_class(integer) from public, anon, authenticated;
revoke all on function private.unit_res_cost(integer) from public, anon, authenticated;
revoke all on function private.unit_goods_cost(integer) from public, anon, authenticated;
revoke all on function private.unit_rules() from public, anon, authenticated;
revoke all on function private.train_ms(integer, bigint) from public, anon, authenticated;
revoke all on function private.defense_strength(jsonb, jsonb) from public, anon, authenticated;
grant execute on function private.unit_count() to service_role;
grant execute on function private.unit_carry(integer) to service_role;
grant execute on function private.unit_upkeep(integer) to service_role;
grant execute on function private.unit_class(integer) to service_role;
grant execute on function private.unit_rules() to service_role;
grant execute on function private.defense_strength(jsonb, jsonb) to service_role;


-- Przepisy wytwórców (GoodsConfig.RECIPES), z kirysem Płatnerza i partyzaną Kuźni (od 21) na końcu.
create or replace function private.goods_recipes()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [44, 1, 1, {"35": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}], [37, 21, 1, {"38": 1}], [36, 21, 1, {"39": 1}]]'::jsonb
$$;

-- Wejścia towarów przepisów, z 3 żelaza i skórą na kirys oraz 2 żelaza na partyzanę.
create or replace function private.goods_recipe_inputs()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {"22": 2}, {"23": 2}, {"5": 3}, {"1": 1, "23": 3}, {"23": 2}]'::jsonb
$$;

-- Zapas zbrojowni: 40 towarów (brakujące w zapisie starszego klienta to 0).
create or replace function private.goods_amounts(p_castle jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array_agg(coalesce(case when jsonb_typeof(p_castle -> 'goods' -> 'amounts') = 'array'
      then private.json_int(p_castle -> 'goods' -> 'amounts' -> g, 0, 10000000) end, 0) order by g)
  from generate_series(0, 39) g
$$;


-- Poprawność zapasu zbrojowni: 40 towarów albo starsza liczba ze starszego klienta.
create or replace function private.castle_goods_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_amounts jsonb := p_castle -> 'goods' -> 'amounts';
  x bigint;
begin
  if p_castle -> 'goods' is null then
    return null;
  end if;
  if jsonb_typeof(p_castle -> 'goods') <> 'object' then
    return 'bad_goods';
  end if;
  if v_amounts is null then
    return null;
  end if;
  -- GOODS_COUNT = 40; OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38 (klient sprzed #462 bez węgla i żelaza, sprzed
  -- #463 bez broni, sprzed #464 bez pancerzy, sprzed #465 bez kusz i bełtów, sprzed #620 bez hakownic, sprzed #621 bez
  -- toporów żelaznych, pik, napierśników i kul, sprzed #616 bez prochu, sprzed #534 bez puklerzy żelaznych,
  -- sprzed #819 bez liny, sprzed #962 bez kirysów i partyzan)
  if jsonb_typeof(v_amounts) <> 'array' or jsonb_array_length(v_amounts) not in (22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40) then
    return 'bad_goods';
  end if;
  for i in 0 .. jsonb_array_length(v_amounts) - 1 loop
    x := private.json_int(v_amounts -> i, 0, 10000000);
    if x is null then
      return 'bad_goods';
    end if;
    -- ARMORY_CAPACITY = 1000
    if x > 1000 then
      return 'goods_over_capacity';
    end if;
  end loop;
  return null;
end;
$$;

-- Górna granica zużycia surowców, z drewnem partyzany (Kuźnia od 21).
create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [44, 1, 1, {"1": 1}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}]]'::jsonb) e
  )
  select array(
    select coalesce((select sum(rec.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[b.level] / 100 * (rec.ins ->> r::text)::bigint)
        from rec join b on b.kind = rec.kind and b.level >= rec.min_level
        where rec.ins ? r::text), 0)
      + case when r = 2 then greatest(private.upkeep_all(p_old), private.upkeep_all(p_new)) else 0 end
    from generate_series(0, 3) r order by r)::bigint[]
$$;

-- Górna granica przyrostu 40 towarów: wyjście przepisów z mnożnikiem Odlewni.
create or replace function private.goods_plan(p_old jsonb, p_new jsonb)
returns table (good integer, inc bigint, rate bigint, cap bigint)
language sql
immutable
set search_path = ''
as $$
  with b as (
    select x.id, x.kind, max(x.level) as lvl
    from (select * from private.castle_levels(p_old) union all select * from private.castle_levels(p_new)) x
    where x.level >= 1
    group by x.id, x.kind
  ), r as (
    select e.ord, (e.v ->> 0)::bigint as kind, (e.v ->> 1)::bigint as min_level, (e.v ->> 2)::bigint as cph, e.v -> 3 as outs
    from jsonb_array_elements(private.goods_recipes_for(p_old, p_new)) with ordinality as e(v, ord)
  ), p as (
    select r.ord, r.outs, sum(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[least(b.lvl, 25)] / 100) as per_hour
    from r join b on b.kind = r.kind and b.lvl >= r.min_level
    group by r.ord, r.outs
  ), g as (
    select o.key::integer as good, sum(p.per_hour * (o.value #>> '{}')::bigint) as rate,
      sum((o.value #>> '{}')::bigint) * 3600000 as cap
    from p cross join lateral jsonb_each(p.outs) o
    where p.per_hour > 0
    group by 1
  ), a as materialized (
    select private.goods_amounts(p_new) as n, private.goods_amounts(p_old) as o
  )
  select s.g, a.n[s.g + 1] - a.o[s.g + 1], coalesce(g.rate, 0)::bigint, coalesce(g.cap, 0)::bigint
  from generate_series(0, 39) s(g)
  cross join a
  left join g on g.good = s.g
  order by s.g
$$;

-- Bilans 40 towarów (#493, ADR 0035): wejścia liczone z żelaza na cykl z mnożnikiem Odlewni (mniej węgla na żelazo).
create or replace function private.goods_balance(p_old jsonb, p_new jsonb, p_credit jsonb, p_elapsed numeric)
returns table (good integer, rate bigint, cap bigint, avail numeric, need_inc bigint, need_units bigint,
  need_traps bigint, need_all bigint)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_n constant integer := 40;
  v_inc bigint[] := array_fill(0::bigint, array[v_n]);
  v_rate bigint[] := array_fill(0::bigint, array[v_n]);
  v_cap bigint[] := array_fill(0::bigint, array[v_n]);
  v_avail numeric[] := array_fill(0::numeric, array[v_n]);
  v_units bigint[] := array_fill(0::bigint, array[v_n]);
  v_traps bigint[] := array_fill(0::bigint, array[v_n]);
  v_need bigint[];
  v_old_army bigint[] := private.army_paid(p_old);
  v_new_army bigint[] := private.army_paid(p_new);
  v_old_age integer := private.castle_age(p_old);
  v_new_age integer := private.castle_age(p_new);
  v_old_traps bigint[] := private.trap_counts(p_old);
  v_new_traps bigint[] := private.trap_counts(p_new);
  v_recipes jsonb := private.goods_recipes_for(p_old, p_new);
  v_inputs jsonb := private.goods_recipe_inputs();
  v_out record;
  v_rec record;
  v_left bigint;
  v_cycles bigint;
  v_free bigint;
  i record;
  r record;
  d bigint;
begin
  for r in select * from private.goods_plan(p_old, p_new) loop
    v_inc[r.good + 1] := r.inc;
    v_rate[r.good + 1] := r.rate;
    v_cap[r.good + 1] := r.cap;
    v_avail[r.good + 1] := coalesce(case when jsonb_typeof(p_credit -> r.good) = 'number'
      then (p_credit ->> r.good)::numeric end, 0) + r.rate * p_elapsed;
  end loop;

  -- rekrutacja: jednostki ponad poprzedni zapis, w koszcie epoki zamku (w zapisie ze zmianą epoki część wspólna)
  for u in 0 .. private.unit_count() - 1 loop
    d := v_new_army[u + 1] - v_old_army[u + 1];
    if d > 0 then
      for i in select a.key::integer as g, least((a.value #>> '{}')::bigint, (b.value #>> '{}')::bigint) as q
          from jsonb_each(private.unit_goods_cost_at(u, v_old_age)) a
          join jsonb_each(private.unit_goods_cost_at(u, v_new_age)) b on b.key = a.key loop
        v_units[i.g + 1] := v_units[i.g + 1] + d * i.q;
      end loop;
    end if;
  end loop;
  -- pułapki: ponad poprzedni zapis każdego rodzaju
  for k in 0 .. 4 loop
    d := v_new_traps[k + 1] - v_old_traps[k + 1];
    if d > 0 then
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(private.trap_goods_cost(k)) e loop
        v_traps[i.g + 1] := v_traps[i.g + 1] + d * i.q;
      end loop;
    end if;
  end loop;

  v_need := array(select v_inc[g] + v_units[g] + v_traps[g] from generate_series(1, v_n) g order by g);

  -- wejścia wytwórców: wyjścia przepisów z wejściami towarów, od końca łańcucha (najpóźniejszy przepis wyjścia)
  for v_out in
    select o.key::integer as g, max(e.ord) as last_ord
    from jsonb_array_elements(v_inputs) with ordinality as e(v, ord)
    cross join lateral jsonb_object_keys(v_recipes -> (e.ord::integer - 1) -> 3) as o(key)
    where e.v <> '{}'::jsonb
    group by o.key
    order by 2 desc
  loop
    v_left := greatest(v_need[v_out.g + 1], 0);
    -- przepisy tego wyjścia od pierwszego: każdy poza ostatnim bierze cykle do wolnego zapasu swoich wejść
    for v_rec in
      select e.ord, e.v as ins, ((v_recipes -> (e.ord::integer - 1) -> 3) ->> v_out.g::text)::bigint as q
      from jsonb_array_elements(v_inputs) with ordinality as e(v, ord)
      where e.v <> '{}'::jsonb and (v_recipes -> (e.ord::integer - 1) -> 3) ? v_out.g::text
      order by e.ord
    loop
      exit when v_left <= 0;
      v_cycles := (v_left + v_rec.q - 1) / v_rec.q;
      if v_rec.ord < v_out.last_ord then
        for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_rec.ins) e loop
          -- wolny zapas wejścia: dostępna produkcja z tolerancją 5 minut minus jego dotychczasowa potrzeba
          v_free := greatest(floor((v_avail[i.g + 1] + v_rate[i.g + 1] * 5 * 60 * 1000) / 3600000)::bigint
            - v_need[i.g + 1], 0);
          v_cycles := least(v_cycles, v_free / i.q);
        end loop;
      end if;
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_rec.ins) e loop
        v_need[i.g + 1] := v_need[i.g + 1] + v_cycles * i.q;
      end loop;
      v_left := v_left - v_cycles * v_rec.q;
    end loop;
  end loop;

  return query
  select g - 1, v_rate[g], v_cap[g], v_avail[g], greatest(v_inc[g], 0), greatest(v_inc[g] + v_units[g], 0),
    greatest(v_inc[g] + v_units[g] + v_traps[g], 0), greatest(v_need[g], 0)
  from generate_series(1, v_n) g
  order by g;
end;
$$;

revoke all on function private.goods_recipes() from public, anon, authenticated;
revoke all on function private.goods_recipe_inputs() from public, anon, authenticated;
revoke all on function private.goods_amounts(jsonb) from public, anon, authenticated;
revoke all on function private.castle_goods_problem(jsonb) from public, anon, authenticated;
revoke all on function private.consumption_max(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.goods_plan(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.goods_balance(jsonb, jsonb, jsonb, numeric) from public, anon, authenticated;
grant execute on function private.castle_goods_problem(jsonb) to service_role;
