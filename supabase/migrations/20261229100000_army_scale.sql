-- Skala armii (#862, ADR 0121): jedno miejsce w oddziale to kilku ludzi według klasy (RecruitmentConfig.men_per_unit:
-- strzelecka 20, lekka 15, ciężka 10, szybka 5, specjalna 2, inżynierowie 2, machiny 1). To tylko prezentacja w kliencie:
-- symulacja, limity, armia w `public.castles` i weryfikacja bitew liczą miejsca jak dotąd, więc ta migracja nie rusza
-- danych graczy ani symulacji. Zmienia tylko lekki rebalans kosztów, który z tej skali wynika:
--   koszt × (1 + (ludzi / 10 − 1) / 2), najmniej ×1, czyli strzelcy ×1,5 i lekka piechota ×1,25, reszta bez zmian.
-- Żywność zaokrąglona do całości, towary i utrzymanie w połowie w dół, ale nie do zera:
--   - żywność: Topornik, Oszczepnik, Włócznik i Drab 13 (było 10), Kmieć 6 (5), Łucznik i Strzelec z łukiem refleksyjnym
--     15 (10), Kusznik i Hakownik 23 (15), Puklerznik 19 (15);
--   - towary: strzały (17) Łucznika i Strzelca z łukiem refleksyjnym 30 (20), bełty (29) Kusznika 15 (10), kule (34)
--     Hakownika 15 (10), proch (35) Hakownika 3 (2);
--   - utrzymanie: Kusznik i Hakownik 3 Ży/h (2).
-- Funkcje to najnowsze wersje z `20261222100000_harcownik.sql` z nowymi liczbami. `private.unit_goods_cost_at`, bilans
-- zbrojowni, plan szkolenia (`private.train_plan`) i limity armii biorą dane z tych funkcji, więc się nie zmieniają.
-- Zlecenia szkolenia z zapisu sprzed migracji są już opłacone, więc niczego nie przeliczamy wstecz.
--
-- Nowych danych o graczu nie ma. `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla
-- wszystkich, a grant dla service_role tylko tam, gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry
-- (testy zgodności tabel) po znacznikach, a pgTAP `supabase/tests/database/army_scale_test.sql`.
--
-- Tablice jednostek (indeks = UnitTypes.Unit):
--   UPKEEP = [1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 3, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1, 1, 3, 1, 1, 4, 6, 8, 4, 2, 2]
--   UNIT_COST = [[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0]]
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}]

-- Utrzymanie jednej jednostki w żywności na godzinę (UnitTypes.UPKEEP).
create or replace function private.unit_upkeep(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 3, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1, 1, 3, 1, 1, 4, 6, 8, 4, 2, 2])[unit + 1], 0)
$$;

-- Koszt jednostki `p_unit` w surowcach (UnitTypes.resource_cost).
create or replace function private.unit_res_cost(p_unit integer)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array(select (e #>> '{}')::bigint from jsonb_array_elements(coalesce(
    '[[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0]]'::jsonb
      -> p_unit, '[0, 0, 0, 0]'::jsonb)) e)
$$;

-- Towary za jedną jednostkę rodzaju `p_unit` (UnitTypes.goods_cost) jako {towar: ilość}; spoza tablicy {}.
create or replace function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;

revoke all on function private.unit_upkeep(integer) from public, anon, authenticated;
revoke all on function private.unit_res_cost(integer) from public, anon, authenticated;
revoke all on function private.unit_goods_cost(integer) from public, anon, authenticated;
grant execute on function private.unit_upkeep(integer) to service_role;
