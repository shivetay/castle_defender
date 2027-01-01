-- Małe koszty w złocie (#1424, ADR 0255): przebudowa Dworu na nową epokę, technologie przejścia epok II–V dwa razy
-- droższe i „Odbuduj od razu” wszystkich ruin po ataku. Liczby TYMCZASOWE, takie same jak w grze (pilnują tego testy).
--    MANOR_COST = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 20], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 40], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 60], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 80], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [368000, 303000, 303000, 100]]
--    BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0], "56": [60, 20, 20, 0], "57": [80, 40, 20, 0], "58": [10, 20, 5, 0], "59": [150, 150, 100, 12], "60": [130, 90, 60, 6], "61": [140, 110, 70, 8], "62": [100, 60, 30, 0], "63": [100, 60, 40, 0], "64": [100, 120, 40, 0], "65": [80, 150, 40, 0], "66": [120, 100, 60, 6], "67": [15, 20, 10, 0], "68": [150, 140, 100, 12], "69": [120, 150, 40, 6], "70": [80, 20, 40, 0]}
--    GATE_GOLD = [0, 10, 20, 30, 40]
--    REBUILD_GOLD_PER_AGE = 3
--
-- Stare ceny (L19). Dopóki `client_versions.min_code` wpuszcza grę sprzed 0.34.0 (kod 3400), i 2 dni po jego podniesieniu,
-- zlecenie opłacone po starej cenie przechodzi. Cenę zapłaconą za zlecenie, które da się jeszcze anulować, serwer czyta
-- z zapisu (`cost` zlecenia Dworu, `queue_gold` kolejki badań): zwrot jest równy tej cenie, a podniesienie jej w kolejnym
-- zapisie kosztuje różnicę, więc dodawanie i anulowanie w pętli nie daje złota. Nowa ulga zastępuje ulgę z ADR 0175,
-- która skończyła się 19.12.2026.

drop trigger client_versions_research_price_grace on public.client_versions;
drop function private.start_research_price_grace();
drop function private.research_old_price_ok();
drop function private.research_old_price_diff(jsonb, jsonb);
drop function private.research_old_price();
delete from private.settings where key = 'research_old_price_until';

-- Koniec ulgi: 2 dni od chwili, gdy `min_code` pierwszy raz odcina starą grę. Kolejne podniesienia jej nie wznawiają.
create function private.start_gold_price_grace()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into private.settings (key, value) values ('old_gold_price_until', (now() + interval '2 days')::text)
  on conflict (key) do update set value = excluded.value;
  return null;
end;
$$;
revoke all on function private.start_gold_price_grace() from public, anon, authenticated;

create trigger client_versions_gold_price_grace
  after update of min_code on public.client_versions
  for each row when (old.min_code < 3400 and new.min_code >= 3400)
  execute function private.start_gold_price_grace();

create function private.old_gold_price_ok()
returns boolean
language sql
stable
set search_path = ''
as $$
  select private.client_min_code() < 3400
    or now() < coalesce((select s.value::timestamptz from private.settings s where s.key = 'old_gold_price_until'),
      '-infinity'::timestamptz)
$$;
revoke all on function private.old_gold_price_ok() from public, anon, authenticated;

create or replace function private.build_cost(p_kind bigint, p_level bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_lv integer := least(greatest(p_level, 1), 30)::integer;
  v_base jsonb;
  v_percent bigint;
  -- złoto za poziom budynku złota (#1036, ADR 0148): GOLD_LEVEL_GOLD, poziomy 1..18 (3 na epokę)
  v_gold bigint := case when p_kind = 53 then coalesce((array[10, 20, 30, 25, 50, 75, 62, 125, 187, 155, 312, 467, 387, 780, 1167, 967, 1950, 2917])[v_lv], 0)
    when p_kind = 54 then coalesce((array[20, 40, 60, 50, 100, 150, 125, 250, 375, 312, 625, 937, 780, 1562, 2342, 1950, 3905, 5855])[v_lv], 0)
    when p_kind = 55 then coalesce((array[30, 60, 90, 75, 150, 225, 187, 375, 562, 467, 937, 1405, 1167, 2342, 3512, 2917, 5855, 8780])[v_lv], 0) else 0 end;
begin
  if p_kind = 5 then
    return array(select (e #>> '{}')::bigint from jsonb_array_elements(
      ('[[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 20], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 40], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 60], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 80], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [368000, 303000, 303000, 100]]'::jsonb
        -> (v_lv - 1))) e);
  end if;
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0], "56": [60, 20, 20, 0], "57": [80, 40, 20, 0], "58": [10, 20, 5, 0], "59": [150, 150, 100, 12], "60": [130, 90, 60, 6], "61": [140, 110, 70, 8], "62": [100, 60, 30, 0], "63": [100, 60, 40, 0], "64": [100, 120, 40, 0], "65": [80, 150, 40, 0], "66": [120, 100, 60, 6], "67": [15, 20, 10, 0], "68": [150, 140, 100, 12], "69": [120, 150, 40, 6], "70": [80, 20, 40, 0]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800, 23800, 28600, 34300, 41200, 49400, 59300, 71200, 85400, 102500, 123000])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 + case when i = 3 then v_gold else 0 end
    from generate_series(0, 3) i order by i);
end;
$$;
revoke all on function private.build_cost(bigint, bigint) from public, anon, authenticated;

create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A67": [90, 30, 80, 0, 60000], "A68": [90, 30, 80, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 20, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A26": [49245, 16415, 43775, 0, 41400000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A27": [57020, 19005, 50685, 0, 48600000], "A17": [57020, 19005, 50685, 0, 48600000], "A16": [49245, 16415, 43775, 0, 41400000], "A32": [59615, 19870, 52990, 0, 51300000], "A19": [207360, 69120, 184320, 0, 52920000], "A29": [207360, 69120, 184320, 0, 52920000], "A28": [207360, 69120, 184320, 0, 52920000], "A33": [217725, 72575, 193535, 0, 56160000], "A34": [207360, 69120, 184320, 0, 52920000], "A59": [176255, 58750, 156670, 0, 43200000], "A18": [207360, 69120, 184320, 0, 52920000], "A20": [248830, 82940, 221180, 0, 64800000], "A37": [248830, 82940, 221180, 0, 64800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "A65": [10365, 3455, 9215, 0, 26640000], "A66": [44060, 14685, 39165, 0, 36000000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O33": [60, 100, 40, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O31": [6910, 11520, 4605, 0, 26640000], "O32": [29375, 48960, 19580, 0, 36000000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O34": [405, 675, 270, 0, 3060000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 30, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O18": [41470, 69120, 27645, 0, 54000000], "O19": [67390, 112320, 44925, 40, 89100000], "O20": [158975, 264960, 105980, 0, 62640000], "O21": [145150, 241920, 96765, 0, 56160000], "O22": [158975, 264960, 105980, 0, 62640000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G36": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 10, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 10, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 20, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G9": [3420, 1710, 1710, 0, 16200000], "G10": [12240, 6120, 6120, 0, 28800000], "G11": [11520, 5760, 5760, 0, 26640000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 30, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G14": [48960, 24480, 24480, 0, 36000000], "G15": [112320, 56160, 56160, 40, 89100000], "G16": [195840, 97920, 97920, 0, 43200000], "G17": [207360, 103680, 103680, 0, 46440000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "G34": [11520, 5760, 5760, 0, 26640000], "G35": [48960, 24480, 24480, 0, 36000000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U4": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U6": [3240, 2430, 10530, 0, 36720000], "U10": [4100, 3075, 13335, 0, 48600000], "U13": [1150, 860, 3740, 0, 13320000], "U7": [1440, 1080, 4680, 0, 17280000], "U8": [4605, 3455, 14975, 0, 26640000], "U9": [19580, 14685, 63645, 0, 36000000], "U11": [82940, 62205, 269565, 0, 46440000], "U12": [82940, 62205, 269565, 0, 46440000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "U17": [4605, 3455, 14975, 0, 26640000], "U18": [19580, 14685, 63645, 0, 36000000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- Zlecenia i poziomy ze zmienioną ceną w złocie: nowa cena, cena zapłacona (nie mniej niż stara, nie więcej niż nowa)
-- i czy zlecenie da się jeszcze anulować. Dla gotowych zapłaconej ceny już nie widać, więc liczy się stara.
--    OLD_GATE_GOLD = {"G6": 5, "G31": 5, "A12": 10, "G32": 10, "O14": 15, "G33": 15, "O19": 20, "G15": 20}
create function private.gold_price_rows(p_castle jsonb)
returns table (code text, price bigint, paid bigint, refundable boolean)
language sql
immutable
set search_path = ''
as $$
  with manor as materialized (
    select private.json_int(b.e -> 0, 1, 2147483647) as id, private.json_int(b.e -> 2, -2147483648, 2147483647) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
        then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as b(e)
    where jsonb_typeof(b.e) = 'array' and b.e -> 1 = '5'::jsonb
  ), prices as (
    select t.key as code, (private.research_tech() -> t.key ->> 3)::bigint as price, t.value::bigint as was
    from jsonb_each_text('{"G6": 5, "G31": 5, "A12": 10, "G32": 10, "O14": 15, "G33": 15, "O19": 20, "G15": 20}'::jsonb) t
  ), found as (
    select 'manor'::text || l as code, (private.build_cost(5, l))[4] as price, 0::bigint as was, null::bigint as saved, false as refundable
    from manor cross join unnest(array[10, 15, 20, 25, 30]) l
    where manor.level >= l
    union all
    select 'manor'::text || q.level, (private.build_cost(5, q.level))[4], 0, private.json_int(q.e -> 'cost' -> 3, 0, 1000000), true
    from (
      select o.e, private.json_int(o.e -> 'building_id', 1, 2147483647) as id, private.json_int(o.e -> 'level', 1, 30) as level
      from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
          then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) as o(e)
      where jsonb_typeof(o.e) = 'object'
    ) q
    join manor on manor.id = q.id and manor.level < q.level
    where q.level in (10, 15, 20, 25, 30)
    union all
    select p.code, p.price, p.was, null, false from prices p
    where jsonb_typeof(p_castle -> 'research' -> 'done') = 'array' and p_castle -> 'research' -> 'done' ? p.code
    union all
    select p.code, p.price, p.was, private.json_int(a.e -> 'cost' -> 3, 0, 1000000), false
    from prices p
    join (values (p_castle -> 'research' -> 'active'), (p_castle -> 'research' -> 'active2')) a(e) on a.e ->> 'code' = p.code
    union all
    select p.code, p.price, p.was, private.json_int(p_castle -> 'research' -> 'queue_gold' -> p.code, 0, 1000000), true
    from prices p
    where jsonb_typeof(p_castle -> 'research' -> 'queue') = 'array' and p_castle -> 'research' -> 'queue' ? p.code
  )
  select distinct on (f.code) f.code, f.price, least(greatest(coalesce(f.saved, f.was), f.was), f.price), f.refundable
  from found f
  order by f.code, f.refundable desc, coalesce(f.saved, f.was)
$$;
revoke all on function private.gold_price_rows(jsonb) from public, anon, authenticated;

-- O ile mniej złota niż po nowych cenach ma ubyć między zapisami (ujemne: o ile więcej). Przy zleceniu cena zapłacona
-- zamiast nowej, tylko gdy `p_old_ok`; przy anulowaniu zwrot ceny zapłaconej; podniesiona cena zapłacona to dopłata.
create function private.gold_price_change(p_old jsonb, p_new jsonb, p_old_ok boolean)
returns bigint
language sql
immutable
set search_path = ''
as $$
  with o as materialized (select * from private.gold_price_rows(p_old)),
  n as materialized (select * from private.gold_price_rows(p_new))
  select (coalesce((select sum(n.price - n.paid) from n
      where p_old_ok and not exists (select 1 from o where o.code = n.code)), 0)
    - coalesce((select sum(o.price - o.paid) from o
      where o.refundable and not exists (select 1 from n where n.code = o.code)), 0)
    - coalesce((select sum(greatest(n.paid - o.paid, 0)) from n join o on o.code = n.code), 0))::bigint
$$;
revoke all on function private.gold_price_change(jsonb, jsonb, boolean) from public, anon, authenticated;

-- „Odbuduj od razu”: najwięcej złota, które gracz mógł wydać między zapisami. Zapis trzyma chwilę ostatniego ataku, po
-- którym odbudował ruiny (`ruins.rebuilt_ms`). Liczą się tylko prawdziwe ataki ze zniszczeniami, zakończone po poprzedniej
-- odbudowie i nie dawniej niż najdłuższa odbudowa (REBUILD_MIN_BY_AGE: 6 h), po 3 zł razy numer epoki. Tłumaczy spadek
-- złota, nie wymaga go: ruina tylko obniża produkcję w grze, a serwer i tak liczy ją w całości.
create function private.ruin_gold_max(p_player uuid, p_old jsonb, p_new jsonb)
returns bigint
language sql
stable
set search_path = ''
as $$
  with r as (
    select coalesce(private.json_int(p_old -> 'ruins' -> 'rebuilt_ms', 0, 9007199254740991), 0) as was,
      private.json_int(p_new -> 'ruins' -> 'rebuilt_ms', 0, 9007199254740991) as now
  )
  select case when r.now > r.was then 3 * (private.castle_age(p_new) + 1) * (select count(*) from public.attacks a
      where a.defender_id = p_player and a.status = 'finished' and cardinality(a.destroyed) > 0
        -- telefon czyta czas ataku z dokładnością do sekundy (DefenseLog)
        and floor(extract(epoch from a.finished_at)) * 1000 > greatest(r.was, r.now - 6 * 3600 * 1000)
        and floor(extract(epoch from a.finished_at)) * 1000 <= r.now)
    else 0 end::bigint
  from r
$$;
revoke all on function private.ruin_gold_max(uuid, jsonb, jsonb) from public, anon, authenticated;

create or replace function private.check_castle_resources()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_pending bigint[];
  v_pending_goods jsonb;
  v_goods_applied jsonb := '{}';
  v_goods_amounts jsonb;
  v_cur bigint;
  v_add bigint;
  v_put bigint;
  g record;
  v_before jsonb;
  v_after jsonb;
  v_applied integer[] := array[0, 0, 0, 0];
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_old jsonb;
  v_elapsed numeric;
  v_new_amounts bigint[];
  v_old_amounts bigint[];
  v_credit numeric[] := array[0, 0, 0, 0];
  v_hide bigint[] := array[0, 0, 0, 0];
  v_prod bigint[];
  v_use bigint[];
  v_build_spend bigint[] := array[0, 0, 0, 0];
  v_build_refund bigint[] := array[0, 0, 0, 0];
  v_other bigint[] := array[0, 0, 0, 0];
  v_merge bigint := 0;
  v_price_cut bigint := 0;
  v_refund bigint[] := array[0, 0, 0, 0];
  v_paid_gold bigint := 0;
  v_gold bigint := 0;
  v_cap bigint;
  v_spend numeric;
  v_tol numeric;
  v_slack numeric;
  v_hide_tol numeric;
  v_base numeric;
  v_out_credit numeric[] := array[0, 0, 0, 0];
  v_out_hide bigint[] := array[0, 0, 0, 0];
  v_has_old boolean := false;
  v_boost numeric[] := array[0, 0, 0, 0];
  -- zamek z armią wysłaną przez telefon, przed odjęciem poległych (castles_army_losses działa wcześniej)
  v_sent jsonb;
  -- nadmiar obcięty przy założeniu zamku
  v_cut bigint;
  v_trim bigint[] := array[0, 0, 0, 0];
begin
  -- PUSH_LIMIT = 90 zapisów w 10 minut; odrzucony zapis cofa też licznik
  if tg_op = 'UPDATE' then
    if old.push_window_at is null or old.push_window_at <= now() - interval '10 minutes' then
      new.push_window_at := now();
      new.push_count := 1;
    else
      new.push_window_at := old.push_window_at;
      new.push_count := old.push_count + 1;
      if new.push_count > 90 then
        raise exception 'castle_rate_limited' using errcode = 'PT429';
      end if;
    end if;
  end if;

  -- zapasy z telefonu: kształt i pojemność; złoto sprawdzamy dopiero po scaleniu łupu
  v_problem := private.castle_stock_problem(new.data);
  if v_problem is not null then
    raise exception '%', v_problem using errcode = 'PT422';
  end if;

  -- #282: bilans surowców od poprzedniego zapisu, tylko zapisy gracza (serwer pisze stan zaufany).
  -- #288: bez nagród fal PvE: nagrodę za wygraną falę dopisuje `end_wave` do `castle_loot_pending`,
  -- a ta wchodzi niżej, po bilansie, jak łup z ataku. `pve.cleared` z telefonu nic tu nie daje.
  if v_role in ('authenticated', 'anon') then
    v_new_amounts := private.economy_amounts(new.data);
    -- INSERT: kredyt z nowego wiersza, czyli domyślne 0 (klient wstawia tylko player_id, map_seed, save_version i data)
    v_credit := new.economy_credit;
    if tg_op = 'UPDATE' then
      v_old_amounts := private.economy_amounts(old.data);
      v_credit := old.economy_credit;
      v_hide := old.hide_credit;
    end if;
    -- gra zawsze zapisuje `economy`; zamek gracza, który traci zapasy w kolejnym zapisie, nie dałby łupu w PvP.
    -- Pierwszy zapis (INSERT) bez `economy` przechodzi bez bilansu: liczy się od pierwszego zapisu z zapasami.
    if v_new_amounts is null and tg_op = 'UPDATE' then
      raise exception 'economy_missing' using errcode = 'PT422';
    end if;
    if v_new_amounts is not null then
      if v_old_amounts is null then
        -- pierwszy zapis z zapasami: od nowej gry (EconomyConfig.START) i czasu od założenia konta; INSERT_GRACE = 6 godzin
        v_old := private.start_buildings(new.data);
        v_old_amounts := array[500, 300, 300, 50];
        select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_elapsed
        from public.players p where p.id = new.player_id;
        v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
      else
        v_has_old := true;
        v_old := old.data;
        v_elapsed := greatest(extract(epoch from now() - old.updated_at) * 1000, 0);
      end if;
      v_prod := private.production_max(v_old, new.data);
      -- #33: okna ×2 z reklam (BOOST_FACTOR = 2): produkcja jeszcze raz za czas w oknie od poprzedniego zapisu
      for i in 1 .. 3 loop
        v_boost[i] := private.boost_overlap_ms(new.player_id, i - 1, now() - make_interval(secs => v_elapsed / 1000.0), now());
      end loop;
      v_use := private.consumption_max(v_old, new.data);
      -- bez zmiany siatki i kolejki budowy wydatek i zwrot budowy są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data, array['grid', 'queue'])) then
        select f.spend, f.refund into v_build_spend, v_build_refund from private.build_flow(v_old, new.data) f;
      end if;
      -- bez zmiany badań, wojska, obrony, zwiadu i generałów pozostałe wydatki są zerowe (#483)
      v_sent := private.castle_with_fallen(new.data, new.army_applied);
      if not (v_has_old and private.castle_parts_same(v_old, v_sent,
          array['research', 'recruitment', 'defense', 'scout', 'generals'])) then
        v_other := private.other_spend(v_old, v_sent);
        v_merge := private.merge_food_max(v_old, v_sent);
        if v_has_old and cardinality(private.research_queue(v_old)) > 0 then
          v_refund := private.research_refund(v_old, new.data);
        end if;
      end if;
      -- ADR 0255: nowe ceny w złocie (Dwór, technologie przejścia) a cena zapisana przy zleceniu
      if not (v_has_old and private.castle_parts_same(v_old, new.data, array['grid', 'queue', 'research'])) then
        v_price_cut := private.gold_price_change(v_old, new.data, private.old_gold_price_ok());
      end if;
      if v_has_old and v_new_amounts[4] < v_old_amounts[4] then
        v_gold := private.refresh_gold_max(v_old, new.data)
          + private.ruin_gold_max(new.player_id, v_old, new.data)
          + private.quick_battle_gold_max(new.player_id, old.updated_at);
      end if;
      v_cap := private.castle_capacity(new.data);
      if tg_op = 'UPDATE' then
        v_paid_gold := 50 * greatest(new.ruler_perk_paid - old.ruler_perk_paid, 0)
          -- zmiana doktryny (#107) przyjęta w tym zapisie przez castles_check_doctrine
          + 100 * greatest(new.doctrine_paid - old.doctrine_paid, 0);
      end if;
      -- zamiana perka władcy (#39) przyjęta w tym zapisie przez castles_check_ruler_swap: SWAP_GOLD = 500
      if new.ruler_perk_swap = 2 and (tg_op = 'INSERT' or old.ruler_perk_swap < 2) then
        v_paid_gold := v_paid_gold + 500;
      end if;
      for i in 1 .. 4 loop
        v_spend := v_build_spend[i] + v_other[i] + case when i = 4 then v_paid_gold else 0 end;
        -- przyrost: TOLERANCE = 5 minut produkcji plus ROUND_SLACK = 2 łącznie
        v_tol := v_prod[i] * 5 * 60 * 1000 / 3600000.0 + 2;
        v_slack := v_credit[i] + v_prod[i] * (v_elapsed + v_boost[i]) / 3600000.0 + v_build_refund[i]
          - (v_new_amounts[i] - v_old_amounts[i]) - v_spend
          + case when i = 4 then v_price_cut else 0 end;
        -- założenie zamku: nadmiar znika do limitu bez tolerancji, zamiast odmowy całego zamku. Gdy zapasu nie
        -- wystarcza (zamek kosztował więcej, niż gracz mógł mieć), zostaje odmowa niżej.
        if tg_op = 'INSERT' and v_slack < -v_tol then
          v_cut := ceil(-v_slack)::bigint;
          if v_cut <= v_new_amounts[i] then
            v_trim[i] := v_cut;
            v_slack := v_slack + v_cut;
          end if;
        end if;
        if v_slack < -v_tol then
          -- res: 0 drewno, 1 kamień, 2 żywność, 3 złoto (EconomyConfig.Res); gained = przyrost z telefonu
          -- szczegóły tylko do logu serwera (LOG nie idzie do klienta, a log zostaje mimo wycofania zapisu)
          raise log 'economy_too_fast res=% slack=% tol=% elapsed_ms=% prod_per_h=% boost_ms=% credit=% gained=% '
              'spend=% refund=% shop_bonus_ms=% op=%',
            i - 1, round(v_slack, 2), round(v_tol, 2), round(v_elapsed), v_prod[i], round(v_boost[i]),
            round(v_credit[i], 2), v_new_amounts[i] - v_old_amounts[i], v_spend, v_build_refund[i],
            coalesce(nullif(current_setting('castle.shop_bonus_ms', true), ''), '0'), lower(tg_op);
          raise exception 'economy_too_fast' using errcode = 'PT422';
        end if;
        -- #515: kredyt dokładnie, bez floor: telefon przenosi ułamki produkcji (economy.remainder), więc ucinanie
        -- ich co zapis zabierało ~0,5 sztuki na zapis, aż uczciwy zapis spadał poniżej -v_tol
        v_out_credit[i] := round(least(v_slack, v_tol), 6);
        -- spadek (bez pierwszego zapisu): HIDE_SLACK = [100, 100, 100, 20] plus 5 minut produkcji i zużycia,
        -- odnawiane w godzinę
        if v_has_old then
          v_hide_tol := (v_prod[i] + v_use[i]) * 5 * 60 * 1000 / 3600000.0 + (array[100, 100, 100, 20])[i];
          v_base := case when i < 4 then least(v_old_amounts[i], v_cap) else v_old_amounts[i] end;
          v_slack := v_hide[i] + least(v_hide_tol * v_elapsed / 3600000.0, v_hide_tol)
            + v_new_amounts[i] - (v_base - v_spend - v_use[i] * v_elapsed / 3600000.0)
            -- łączenie oddziałów, odświeżenie celów, szybka bitwa i odbudowa ruin tylko tłumaczą spadek; przy przyroście nie są
            -- wymaganym wydatkiem
            + case i when 3 then v_merge when 4 then v_gold else 0 end
            -- zwrot za anulowane badanie ponad pojemność przepada w grze, więc nie jest ukrytym spadkiem
            + case when i < 4 then greatest(least(v_refund[i], v_base + v_refund[i] - v_cap), 0) else 0 end;
          if v_slack < -v_hide_tol then
            -- szczegóły tylko do logu serwera, jak przy economy_too_fast; dropped = spadek z telefonu
            raise log 'economy_hidden res=% slack=% tol=% elapsed_ms=% use_per_h=% hide=% dropped=% spend=% merge=% '
                'extra_gold=%',
              i - 1, round(v_slack, 2), round(v_hide_tol, 2), round(v_elapsed), v_use[i], v_hide[i],
              v_old_amounts[i] - v_new_amounts[i], v_spend, case when i = 3 then v_merge else 0 end,
              case when i = 4 then v_gold else 0 end;
            raise exception 'economy_hidden' using errcode = 'PT422';
          end if;
          v_out_hide[i] := ceil(least(v_slack, 0))::bigint;
        end if;
      end loop;
      new.economy_credit := v_out_credit;
      new.hide_credit := v_out_hide;
      if v_trim <> array[0, 0, 0, 0]::bigint[] then
        -- po bilansie wszystkich surowców: wpis nie powstaje, gdy inny surowiec odrzuca zamek
        raise log 'first_save_trimmed cut=% amounts=% elapsed_ms=% prod_per_h=% spend=%',
          v_trim, v_new_amounts, round(v_elapsed), v_prod, v_build_spend;
        for i in 1 .. 4 loop
          new.data := jsonb_set(new.data, array['economy', 'amounts', (i - 1)::text], to_jsonb(v_new_amounts[i] - v_trim[i]));
          v_applied[i] := -v_trim[i]::integer;
        end loop;
      end if;
    end if;
  end if;

  if new.data ? 'economy' then
    delete from public.castle_loot_pending l where l.player_id = new.player_id
    returning l.amounts, l.goods into v_pending, v_pending_goods;
    if v_pending is not null then
      v_before := new.data -> 'economy' -> 'amounts';
      v_after := private.amounts_with_delta(new.data, v_pending);
      new.data := jsonb_set(new.data, '{economy,amounts}', v_after);
      for i in 0 .. 3 loop
        v_applied[i + 1] := v_applied[i + 1] + ((v_after ->> i)::numeric - (v_before ->> i)::numeric)::integer;
      end loop;
    end if;
    -- #843 (ADR 0104): towary z nagród fal po samouczku do zbrojowni; ARMORY_CAPACITY = 1000, nadmiar przepada.
    -- Po kontroli towarów (`castles_check_army` działa przed `castles_resources`), więc nie liczą się do
    -- `goods_too_fast`; następny zapis liczy przyrost od tej kopii. Zapis bez listy towarów oddaje je do kolejki.
    if v_pending_goods is not null and v_pending_goods <> '{}'::jsonb then
      v_goods_amounts := new.data -> 'goods' -> 'amounts';
      if jsonb_typeof(v_goods_amounts) = 'array' then
        for g in select e.key::integer as good, e.value::text::bigint as n from jsonb_each(v_pending_goods) e loop
          if g.good >= 0 and g.good < jsonb_array_length(v_goods_amounts) and g.n > 0 then
            v_cur := coalesce(private.json_int(v_goods_amounts -> g.good, 0, 10000000), 0);
            v_put := greatest(v_cur, least(v_cur + g.n, 1000));
            v_add := v_put - v_cur;
            if v_add > 0 then
              v_goods_amounts := jsonb_set(v_goods_amounts, array[g.good::text], to_jsonb(v_put));
              v_goods_applied := v_goods_applied || jsonb_build_object(g.good::text, v_add);
            end if;
          end if;
        end loop;
        new.data := jsonb_set(new.data, '{goods,amounts}', v_goods_amounts);
      else
        perform private.add_goods_pending(new.player_id, v_pending_goods);
      end if;
    end if;
    v_problem := private.castle_economy_problem(new.player_id, new.data, new.ruler_perk_paid);
    if v_problem is not null then
      raise exception '%', v_problem using errcode = 'PT422';
    end if;
  end if;
  new.loot_applied := v_applied;
  new.goods_applied := v_goods_applied;
  return new;
end;
$$;
revoke all on function private.check_castle_resources() from public, anon, authenticated;
