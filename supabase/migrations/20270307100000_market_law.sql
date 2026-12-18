-- #449 (ADR 0148): technologia G7 Prawo targowe (Gospodarka, epoka III, bez ★, wymaga G5). Liczby TYMCZASOWE.
--
-- - zbadana G7 dokłada MARKET_PERCENT = 2 punkty procentowe do złota Poborcy podatkowego i Kopalni złota, dodawane do
--   podatku i premii Banku. Serwer trzyma sumę premii Banku i Prawa targowego w `castle_tax.bank_percent` (0, 2, 20 albo
--   22), więc `tax_status`, `claim_tax` i `set_tax_percent` liczą ją bez zmian. Łup z zamku z Bankiem dalej zależy tylko
--   od `private.bank_percent`;
-- - zbadanie G7 zamyka pełne doby i cykle po starej premii, a rozpoczęte liczą się dalej (nic nie przepada); zmiany
--   budynków zamykają okresy jak dotąd;
-- - G15 Bank i weksle wymaga też G7; koszt i czas G15 się nie zmieniają. Epoka V jest jeszcze zamknięta dla graczy,
--   więc żaden zamek gracza nie ma G15 i nie trzeba poprawiać zapisów.
--
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O17": [4, ["O14"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
--
-- Antycheat: premię serwer bierze z badań w zapisie zamku, który przeszedł `castle_research_problem` (epoka, wymagania)
-- i bilans kosztu badań. Telefon nie ustawia premii i nie dopisuje złota. Nowych danych gracza nie ma.
-- Zgodność: starsza gra nie zna G7, więc jej zapisy przechodzą jak dotąd. Migrację wgrywa CI przed wydaniem gry.
-- Liczb pilnują `tests/test_market_law.gd`, `tests/test_research_tree_cost.gd` i pgTAP `market_law_test.sql`.

alter table public.castle_tax drop constraint castle_tax_bank_percent_check;
alter table public.castle_tax add constraint castle_tax_bank_percent_check check (bank_percent in (0, 2, 20, 22));
comment on column public.castle_tax.bank_percent is
  'Stała premia skrzyni w punktach procentowych: Bank 20 (#1041) i Prawo targowe 2 (#449). Pisze tylko wyzwalacz castles_tax.';

-- Premia Prawa targowego w zapisie zamku (TaxCollector.MARKET_PERCENT): 2, gdy G7 zbadana, inaczej 0.
create function private.market_percent(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select (case when p_castle -> 'research' -> 'done' @> '["G7"]'::jsonb then 2 else 0 end)::smallint
$$;
revoke all on function private.market_percent(jsonb) from public, anon, authenticated;
grant execute on function private.market_percent(jsonb) to service_role;

-- Po zapisie zamku: jak w `*_bank.sql`, a `bank_percent` to premia Banku i Prawa targowego.
create or replace function private.track_castle_tax()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_has boolean := exists (select 1 from private.castle_levels(new.data) b where b.kind = 47 and b.level >= 1);
  v_age smallint := private.castle_age(new.data);
  v_mine smallint := least(coalesce((select max(b.level) from private.castle_levels(new.data) b
    where b.kind = 53 and b.level >= 1), 0), 15);
  v_bonus smallint := private.mine_bonus(new.data);
  v_chest smallint := private.chest_days(new.data);
  v_market smallint := private.market_percent(new.data);
  v_bank smallint := private.bank_percent(new.data) + v_market;
  t public.castle_tax%rowtype;
  v_open integer;
  v_cents integer;
  v_cycle integer;
begin
  select * into t from public.castle_tax c where c.player_id = new.player_id for update;
  if not found then
    if v_has or v_mine >= 1 then
      insert into public.castle_tax (player_id, since, age, mine_since, mine_level, mine_bonus, chest_days, bank_percent)
      values (new.player_id, case when v_has then now() end, v_age, case when v_mine >= 1 then now() end, v_mine, v_bonus,
        v_chest, v_bank);
    end if;
    return null;
  end if;
  -- Prawo targowe (#449): pełne doby i cykle do skrzyni po starej premii, a zegary idą o nie do przodu (jak w claim_tax),
  -- więc rozpoczęta doba i cykl nie przepadają. Część Prawa targowego w `bank_percent` to reszta z dzielenia przez 20
  if v_market <> t.bank_percent % 20 then
    if t.since is not null then
      v_open := private.tax_open_days(t.since, t.banked_days, now(), t.chest_days);
      v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent);
      t.banked_days := t.banked_days + v_open;
      t.banked_gold := t.banked_gold + v_cents / 100;
      t.tax_cents := v_cents % 100;
      t.since := t.since + make_interval(days => greatest(floor(extract(epoch from (now() - t.since)) / 86400)::integer, 0));
    end if;
    if t.mine_since is not null then
      v_cycle := private.mine_cycle_s(t.mine_level);
      v_open := private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, now(), t.chest_days * 86400);
      v_cents := t.mine_cents + private.mine_gold_cents(v_open, private.mine_gold(t.mine_level) + t.mine_bonus, t.bank_percent);
      t.mine_banked_s := t.mine_banked_s + v_open * v_cycle;
      t.mine_banked_gold := t.mine_banked_gold + v_cents / 100;
      t.mine_cents := v_cents % 100;
      t.mine_since := t.mine_since
        + make_interval(secs => greatest(floor(extract(epoch from (now() - t.mine_since)) / v_cycle)::integer, 0) * v_cycle);
    end if;
    t.bank_percent := t.bank_percent - t.bank_percent % 20 + v_market;
  end if;
  -- Kantor (#1040) i Bank (#1041): zmiana pojemności albo premii zamyka oba okresy po starych liczbach
  if v_chest <> t.chest_days or v_bank <> t.bank_percent then
    if t.since is not null then
      v_open := private.tax_open_days(t.since, t.banked_days, now(), t.chest_days);
      v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent);
      t.banked_days := t.banked_days + v_open;
      t.banked_gold := t.banked_gold + v_cents / 100;
      t.tax_cents := v_cents % 100;
      t.since := null;
    end if;
    if t.mine_since is not null then
      v_open := private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, now(), t.chest_days * 86400);
      v_cents := t.mine_cents + private.mine_gold_cents(v_open, private.mine_gold(t.mine_level) + t.mine_bonus, t.bank_percent);
      t.mine_banked_s := t.mine_banked_s + v_open * private.mine_cycle_s(t.mine_level);
      t.mine_banked_gold := t.mine_banked_gold + v_cents / 100;
      t.mine_cents := v_cents % 100;
      t.mine_since := null;
    end if;
    t.chest_days := v_chest;
    t.bank_percent := v_bank;
  end if;
  if t.since is not null and (not v_has or v_age <> t.age) then
    v_open := private.tax_open_days(t.since, t.banked_days, now(), t.chest_days);
    v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent);
    t.banked_days := t.banked_days + v_open;
    t.banked_gold := t.banked_gold + v_cents / 100;
    t.tax_cents := v_cents % 100;
    t.since := null;
  end if;
  if v_has and t.since is null then
    t.since := now();
    t.age := v_age;
  end if;
  -- zmiana poziomu Kopalni albo premii Odlewni złota (#1038) zamyka okres po starej stawce
  if t.mine_since is not null and (v_mine <> t.mine_level or v_bonus <> t.mine_bonus) then
    v_open := private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, now(), t.chest_days * 86400);
    v_cents := t.mine_cents + private.mine_gold_cents(v_open, private.mine_gold(t.mine_level) + t.mine_bonus, t.bank_percent);
    t.mine_banked_s := t.mine_banked_s + v_open * private.mine_cycle_s(t.mine_level);
    t.mine_banked_gold := t.mine_banked_gold + v_cents / 100;
    t.mine_cents := v_cents % 100;
    t.mine_since := null;
  end if;
  if t.mine_since is null then
    t.mine_level := v_mine;
    t.mine_bonus := v_bonus;
    if v_mine >= 1 then
      t.mine_since := now();
    end if;
  end if;
  update public.castle_tax c set since = t.since, age = t.age, banked_days = t.banked_days,
    banked_gold = t.banked_gold, tax_cents = t.tax_cents, mine_since = t.mine_since, mine_level = t.mine_level,
    mine_bonus = t.mine_bonus, mine_banked_s = t.mine_banked_s, mine_banked_gold = t.mine_banked_gold,
    mine_cents = t.mine_cents, chest_days = t.chest_days, bank_percent = t.bank_percent, updated_at = now()
  where c.player_id = new.player_id
    and (c.since, c.age, c.banked_days, c.banked_gold, c.tax_cents, c.mine_since, c.mine_level, c.mine_bonus,
        c.mine_banked_s, c.mine_banked_gold, c.mine_cents, c.chest_days, c.bank_percent)
      is distinct from (t.since, t.age, t.banked_days, t.banked_gold, t.tax_cents, t.mine_since, t.mine_level,
        t.mine_bonus, t.mine_banked_s, t.mine_banked_gold, t.mine_cents, t.chest_days, t.bank_percent);
  return null;
end;
$$;
revoke all on function private.track_castle_tax() from public, anon, authenticated;

-- Koszt i czas technologii (ResearchConfig) z G7.
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O17": [34560, 57600, 23040, 0, 44100000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G15": [74880, 37440, 37440, 0, 59400000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U13": [1150, 860, 3740, 0, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000], "S8": [5760, 3455, 13820, 0, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- Drzewko technologii (TechTree.TECHS) z G7 i G15 wymagającą G7.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O17": [4, ["O14"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;
