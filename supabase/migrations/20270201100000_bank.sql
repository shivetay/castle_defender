-- #1041 (spec #1035, ADR 0148): Bank i technologia G15 Bank i weksle (Gospodarka, epoka V, bez ★, wymaga G33 i G13,
-- dopłata 400 zł). Bank to Kantor (EXCHANGE = 55) od poziomu BANK_LEVEL = 13 (V.1 budynku złota), jak Odlewnia złota →
-- Mennica: przebudowa na poziom 13 wymaga G15, a granica poziomu 12 znika (Bank rośnie dalej jak każdy budynek złota,
-- 3 poziomy na epokę Dworu; złoto za poziom 13–15 już jest w `private.build_cost`: 1167/2342/3512). Liczby TYMCZASOWE.
--
-- Decyzje właścicielki (#1035, „Ustalenia” Q8, Q16, Q17) i wykonanie:
-- - gotowy Bank (Kantor na poziomie 13+, także w ruinie, jak Kantor i Kopalnia) daje BANK_PERCENT = 20% więcej złota
--   Kopalni złota i Poborcy podatkowego. Serwer trzyma premię okresu w `castle_tax.bank_percent` (0 albo 20, z zapisu
--   zamku przez `private.bank_percent`), a `tax_status`, `claim_tax`, `set_tax_percent` i wyzwalacz `castles_tax`
--   liczą nią złoto;
-- - z podatkiem Poborcy premia składa się dodawaniem: Poborca daje doby × stawka epoki × (100 + podatek + premia Banku)
--   setnych złotego (+10% podatku i Bank to +30%), w setnych z resztą `tax_cents` jak dotąd;
-- - Kopalnia liczy złoto cykli w setnych: cykle × złoto cyklu × (100 + premia Banku), wypłata i zamknięcie okresu biorą
--   całe złote w dół, a resztę (0..99) przenoszą do następnego rachunku w nowej kolumnie `mine_cents` (jak `tax_cents`),
--   więc częsty odbiór nie zjada premii. Bez Banku rachunek jest dokładnie taki jak dotąd (reszta zawsze 0);
-- - pojawienie się albo zniknięcie Banku zamyka okresy Poborcy i Kopalni po starej premii (pełne doby i cykle do skrzyni,
--   niepełne przepadają, zegary od nowa), jak zmiana pojemności Kantora;
-- - łup złota z zamku gracza z gotowym Bankiem: BANK_GOLD_LOOT_PERCENT = 90% tego, co atakujący wziąłby bez Banku,
--   liczone z kopii zamku obrońcy z chwili startu ataku (`attacks.castle_snapshot`, ta sama kopia, z której liczy się
--   limit łupu), przed perkami i doktryną atakującego (BattleResult.compute_player_loot). `public.end_attack` sprawdza łup
--   z telefonu bez Banku (starszy klient Banku nie zna, więc go nie odrzucamy), a potem przycina złoto do limitu z Bankiem
--   (jak ochronę magazynu, #638); `private.attack_loot` (wynik workera) liczy złoto z Bankiem wprost;
-- - dopłata w złocie do technologii łańcucha złota: GOLD_TECH_SURCHARGE = [20, 50, 100, 200, 400], G15 z epoki V: 400 zł
--   (`private.research_tech`).
--
-- Najnowsze wersje funkcji z nowymi tablicami (koszt, czas i poziomy startowe bez zmian z `*_exchange.sql`, drzewko z G15):
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0]}
--   BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60, 50, 55, 60]
--   REQUIRED_TECH = {"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33"}
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O17": [4, ["O14"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
--   MANOR_COST = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0]], MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600] i FORT_KINDS = [0, 1, 26, 2, 39, 40, 48] bez zmian
--
-- Nowe dane to stan budynku zamku (premia Banku i reszta setnych złota Kopalni w `castle_tax`), bez danych osobowych;
-- kasują się z zamkiem (`on delete cascade`). Tabelę dalej pisze tylko wyzwalacz `castles_tax` (SECURITY DEFINER),
-- `public.claim_tax` i `public.set_tax_percent` (service_role); gracz czyta własny wiersz (RLS bez zmian).
--
-- Antycheat: telefon nie zna zegara serwera i nie dopisuje złota sam; premię serwer bierze z zapisu zamku, który przeszedł
-- wszystkie sprawdzenia: Banku nie postawi się bez G15 (`private.locked_new_building`, także zlecenie w kolejce i pierwszy
-- zapis), poziomu 13+ nie postawi się przed epoką V Dworu (`building_over_manor`), a złoto za poziom wymusza bilans kosztu
-- budowy (`private.build_flow`). Przełączanie Banku tam i z powrotem nie daje złota: każda zmiana zamyka okres (niepełne doby
-- i cykle przepadają). Obniżkę łupu liczy serwer z kopii zamku obrońcy; atakujący jej nie ominie, bo łup ponad limit
-- z Bankiem serwer przycina.
--
-- Zgodność: starszy klient nie zna G15 ani poziomów 13+ Kantora, więc jego zapisy przechodzą jak dotąd. `tax_status` ma te
-- same kolumny; `gold` i `mine_gold` bywają większe o premię Banku (starszy klient ma granice bez Banku i przy pełnej
-- skrzyni z Bankiem odrzuci jej stan, a odbiór liczy i wypłaca serwer jak dotąd); `rate` i `mine_rate` zostają stawkami
-- bez Banku. Bitwa się nie zmienia (Bank to dla symulacji ten sam Kantor, łup liczy serwer), więc Bank sam nie wymaga nowego
-- `sim_version`; starszy klient atakującego liczy łup bez Banku, a serwer go przycina. Migrację wgrywa CI („Wdrożenie
-- Supabase”, ADR 0124) PRZED wydaniem klienta z #1041.
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie. Liczby pilnują testy gry (`tests/test_bank.gd`
-- i testy zgodności z serwerem) po znacznikach, a pgTAP `supabase/tests/database/bank_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Skrzynia: premia Banku
-- ---------------------------------------------------------------------------------------------
alter table public.castle_tax
  -- premia Banku bieżących okresów w punktach procentowych: 0, z gotowym Bankiem BANK_PERCENT = 20
  add column bank_percent smallint not null default 0 check (bank_percent in (0, 20)),
  -- reszta złota Kopalni w setnych złotego (0..99), przenoszona do następnego rachunku (jak `tax_cents` Poborcy)
  add column mine_cents smallint not null default 0 check (mine_cents between 0 and 99);
comment on table public.castle_tax is
  'Skrzynia złota: Poborca podatkowy (#372, ADR 0090) z podatkiem (#1037), Kopalnia złota (#1036, ADR 0148) z premią Odlewni i Mennicy, pojemność z Kantorem (#1040) i premia Banku (#1041). Pisze tylko wyzwalacz castles_tax, public.claim_tax i public.set_tax_percent; gracz czyta własny wiersz.';
revoke all on public.castle_tax from anon, authenticated;
grant select on public.castle_tax to authenticated;
grant select, insert, update, delete on public.castle_tax to service_role;

-- Premia Banku w zapisie zamku (TaxCollector.bank_percent, GoldMine.has_bank): BANK_PERCENT = 20, gdy stoi gotowy Bank
-- (Kantor EXCHANGE = 55 na poziomie BANK_LEVEL = 13 lub wyżej, także w ruinie), inaczej 0.
create function private.bank_percent(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select (case when exists (select 1 from private.castle_levels(p_castle) b where b.kind = 55 and b.level >= 13)
    then 20 else 0 end)::smallint
$$;
revoke all on function private.bank_percent(jsonb) from public, anon, authenticated;
grant execute on function private.bank_percent(jsonb) to service_role;

-- Złoto Kopalni w setnych złotego za `p_cycles` pełnych cykli po `p_gold` zł z premią Banku `p_bank`
-- (GoldMine.gold_cents): cykle × złoto cyklu × (100 + premia Banku).
create function private.mine_gold_cents(p_cycles integer, p_gold integer, p_bank integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(coalesce(p_cycles, 0), 0) * coalesce(p_gold, 0) * (100 + coalesce(p_bank, 0))
$$;
revoke all on function private.mine_gold_cents(integer, integer, integer) from public, anon, authenticated;
grant execute on function private.mine_gold_cents(integer, integer, integer) to service_role;

-- Po zapisie zamku: jak w `*_exchange.sql`, a zmiana premii Banku (Kantor przebudowany na Bank albo Bank zburzony) najpierw
-- zamyka okresy Poborcy i Kopalni po starej premii (pełne doby i cykle do skrzyni, niepełne przepadają) i uruchamia zegary
-- od nowa po nowej. Złoto Poborcy liczy się z podatkiem i premią Banku (100 + podatek + premia), a złoto Kopalni z premią
-- Banku w setnych z resztą `mine_cents`.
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
  v_bank smallint := private.bank_percent(new.data);
  t public.castle_tax%rowtype;
  v_open integer;
  v_cents integer;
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

-- Stan własnej skrzyni: jak w `*_exchange.sql`, a złoto Poborcy i Kopalni z premią Banku (`bank_percent`, Kopalnia z resztą
-- `mine_cents`). Typ wyniku bez zmian: `rate` i `mine_rate` to dalej stawki bez Banku (zł na dobę i na cykl).
create or replace function public.tax_status()
returns table (
  gold integer,
  days integer,
  cap_days integer,
  rate integer,
  next_in_s integer,
  server_now timestamptz,
  mine_gold integer,
  mine_rate integer,
  mine_next_in_s integer,
  tax_percent integer,
  tax_change_in_s integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  -- rachunek jak private.tax_rate, private.tax_open_days, private.tax_gold_cents, private.mine_cycle_s,
  -- private.mine_gold (z premią Odlewni złota `mine_bonus`), private.mine_open_cycles (pojemność `chest_days`)
  -- i private.mine_gold_cents (premia Banku `bank_percent`), wpisany wprost: rola `authenticated` nie ma dostępu do schematu
  -- private; TAX_COOLDOWN_S = 86400
  select t.banked_gold + (t.tax_cents + o.open * (t.age + 1) * (100 + t.tax_percent + t.bank_percent)) / 100,
    t.banked_days + o.open,
    t.chest_days::integer,
    t.age + 1,
    case when t.since is null or t.banked_days + o.open >= t.chest_days then null
      else (86400 - floor(extract(epoch from (now() - t.since)))::bigint % 86400)::integer end,
    now(),
    t.mine_banked_gold + (t.mine_cents + m.open * m.gold * (100 + t.bank_percent)) / 100,
    case when t.mine_since is null then 0 else m.gold end,
    case when t.mine_since is null or m.cycle = 0 or m.open >= m.room then null
      else (m.cycle - floor(extract(epoch from (now() - t.mine_since)))::bigint % m.cycle)::integer end,
    -- bez gotowego Poborcy stawka nie działa (jak w private.attacks_tax): Statystyki i fale PvE bez kary
    case when t.since is null then 0 else t.tax_percent::integer end,
    case when t.tax_changed_at is null or now() >= t.tax_changed_at + interval '86400 seconds' then null
      else ceil(extract(epoch from (t.tax_changed_at + interval '86400 seconds' - now())))::integer end
  from public.castle_tax t
  cross join lateral (select case when t.since is null or now() <= t.since then 0
    else least(floor(extract(epoch from (now() - t.since)) / 86400)::integer, greatest(t.chest_days - t.banked_days, 0))
    end as open) o
  cross join lateral (select c.cycle, c.gold, c.room,
      case when t.mine_since is null or c.cycle = 0 or now() <= t.mine_since then 0
        else least(floor(extract(epoch from (now() - t.mine_since)) / c.cycle)::integer, c.room) end as open
    from (select k.cycle, k.gold,
        case when k.cycle = 0 then 0 else greatest(t.chest_days * 86400 - t.mine_banked_s, 0) / k.cycle end as room
      from (select case when t.mine_level < 1 then 0 when t.mine_level = 1 then 86400 when t.mine_level = 2 then 57600
          else 28800 end as cycle,
        case when t.mine_level < 1 then 0 else 2 + greatest(t.mine_level - 3, 0) + t.mine_bonus end as gold) k) c) m
  where t.player_id = (select auth.uid())
$$;
comment on function public.tax_status() is
  'Skrzynia złota (#372, #1036, #1037, #1038, #1040, #1041): złoto Poborcy podatkowego (z podatkiem i premią Banku) i Kopalni złota (z premią Odlewni złota i Banku) do odebrania według zegara serwera, pojemność skrzyni (z Kantorem 10 dób), stawka podatku i czas do jej zmiany. Gracz widzi tylko swoją (RLS).';
revoke all on function public.tax_status() from public, anon, authenticated;
grant execute on function public.tax_status() to authenticated;

-- Odbiór skrzyni: jak w `*_exchange.sql`, z premią Banku; reszty setnych Poborcy i Kopalni przechodzą dalej.
create or replace function public.claim_tax(p_player uuid)
returns table (
  gold integer,
  days integer,
  claimed_at timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  t public.castle_tax%rowtype;
  v_at timestamptz := now();
  v_full integer;
  v_open integer;
  v_cents integer;
  v_gold integer;
  v_cycle integer;
  v_mine_full integer;
  v_mine_cents integer;
  v_mine_gold integer;
begin
  -- jeden odbiór naraz na gracza: blokada wiersza gracza (jak claim_mail)
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select * into t from public.castle_tax c where c.player_id = p_player for update;
  if not found then
    raise exception 'tax_empty' using errcode = 'P0001';
  end if;
  v_full := case when t.since is null or v_at <= t.since then 0
    else floor(extract(epoch from (v_at - t.since)) / 86400)::integer end;
  v_open := least(v_full, greatest(t.chest_days - t.banked_days, 0));
  v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent);
  v_gold := t.banked_gold + v_cents / 100;
  v_cycle := private.mine_cycle_s(t.mine_level);
  v_mine_full := case when t.mine_since is null or v_cycle = 0 or v_at <= t.mine_since then 0
    else floor(extract(epoch from (v_at - t.mine_since)) / v_cycle)::integer end;
  v_mine_cents := t.mine_cents + private.mine_gold_cents(
    private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, v_at, t.chest_days * 86400),
    private.mine_gold(t.mine_level) + t.mine_bonus, t.bank_percent);
  v_mine_gold := t.mine_banked_gold + v_mine_cents / 100;
  if v_gold + v_mine_gold <= 0 then
    raise exception 'tax_empty' using errcode = 'P0001';
  end if;
  update public.castle_tax c set banked_days = 0, banked_gold = 0, tax_cents = v_cents % 100,
    since = case when c.since is null then null else c.since + make_interval(days => v_full) end,
    mine_banked_s = 0, mine_banked_gold = 0, mine_cents = v_mine_cents % 100,
    mine_since = case when c.mine_since is null then null else c.mine_since + make_interval(secs => v_mine_full * v_cycle) end,
    paid = c.paid + v_gold + v_mine_gold, updated_at = v_at
  where c.player_id = p_player;
  perform private.add_loot_pending(p_player, array[0, 0, 0, v_gold + v_mine_gold]::bigint[]);
  return query select v_gold + v_mine_gold, t.banked_days + v_open, v_at;
end;
$$;
comment on function public.claim_tax(uuid) is
  'Odbiór skrzyni złota (#372, #1036, #1037, #1038, #1040, #1041): złoto Poborcy podatkowego (z podatkiem i premią Banku) i Kopalni złota (z premią Odlewni i Banku) do castle_loot_pending, w pojemności skrzyni (z Kantorem 10 dób). Tylko dla service_role (Edge Function tax_claim).';
revoke all on function public.claim_tax(uuid) from public, anon, authenticated;
grant execute on function public.claim_tax(uuid) to service_role;

-- Zmiana podatku: jak w `*_exchange.sql`, a złoto zamykanego okresu Poborcy z premią Banku.
create or replace function public.set_tax_percent(p_player uuid, p_percent integer)
returns table (
  tax_percent integer,
  changed_at timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  t public.castle_tax%rowtype;
  v_at timestamptz := now();
  v_open integer;
  v_cents integer;
begin
  if p_percent is null or p_percent not in (0, 5, 10) then
    raise exception 'bad_tax_percent' using errcode = 'P0001';
  end if;
  -- jedna zmiana naraz na gracza i bez wyścigu z odbiorem skrzyni: blokada wiersza gracza (jak claim_tax)
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select * into t from public.castle_tax c where c.player_id = p_player for update;
  if not found or t.since is null then
    raise exception 'no_tax_collector' using errcode = 'P0001';
  end if;
  if t.tax_percent = p_percent then
    raise exception 'tax_unchanged' using errcode = 'P0001';
  end if;
  if t.tax_changed_at is not null and v_at < t.tax_changed_at + interval '86400 seconds' then
    raise exception 'tax_cooldown' using errcode = 'P0001';
  end if;
  v_open := private.tax_open_days(t.since, t.banked_days, v_at, t.chest_days);
  v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent);
  update public.castle_tax c set banked_days = c.banked_days + v_open, banked_gold = c.banked_gold + v_cents / 100,
    tax_cents = v_cents % 100, since = v_at, tax_percent = p_percent, tax_changed_at = v_at, updated_at = v_at
  where c.player_id = p_player;
  return query select p_percent, v_at;
end;
$$;
comment on function public.set_tax_percent(uuid, integer) is
  'Podatek Poborcy (#1037, ADR 0148): stawka 0, 5 albo 10%, zmiana raz na 24 h zamyka okres skrzyni (w pojemności skrzyni, #1040, z premią Banku, #1041). Tylko dla service_role (Edge Function tax_set).';
revoke all on function public.set_tax_percent(uuid, integer) from public, anon, authenticated;
grant execute on function public.set_tax_percent(uuid, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Budynek, technologia i drzewko (najnowsze wersje)
-- ---------------------------------------------------------------------------------------------

-- Nowy budynek bez technologii z BuildConfig.REQUIRED_TECH, Kapliczka na Kaplicę bez U3, Odlewnia złota na Mennicę bez G32,
-- Kantor na Bank bez G15 (#1041) i nowe przejścia I → II bez G30, II → III bez G31, III → IV bez G32 i IV → V bez G33
-- (tylko przejścia, których zamek jeszcze nie zrobił).
create or replace function private.locked_new_building(p_old jsonb, p_new jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select exists (
    select 1
    from private.castle_levels(p_new) n
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33"}'::jsonb ->> n.kind::text) as tech) r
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
  -- Kantor (EXCHANGE = 55) na poziomie 13+ to Bank (#1041, ADR 0148): nowy poziom 13+ (w zabudowie albo w kolejce) wymaga G15
  -- (BuildConfig.BANK_LEVEL_TECHS), jak Mennica G32; także przy pierwszym zapisie (INSERT: stary zapis z `private.start_buildings`)
  or exists (
    select 1
    from private.build_paid(p_new) n
    where n.kind = 55 and n.level >= 13
      and not exists (select 1 from private.build_paid(p_old) o where o.id = n.id and o.kind = n.kind and o.level = n.level)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> '["G15"]'::jsonb, false))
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
  -- Kantor (#1040, ADR 0148): G33 to warunek przejścia IV → V (TRANSITION_TECHS IV → V = ["O14", "G33"]), tak samo tylko
  -- przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 21+ (w zabudowie albo w kolejce), gdy stary zapis nie
  -- miał Dworu 21+, wymaga G33. Zamek już w epoce V nic nie traci (`age_locked` bez G33).
  or (exists (select 1 from private.build_paid(p_new) n where n.kind = 5 and n.level >= 21)
    and not exists (select 1 from private.build_paid(p_old) o where o.kind = 5 and o.level >= 21)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G33"]'::jsonb, false))
$$;
revoke all on function private.locked_new_building(jsonb, jsonb) from public, anon, authenticated;

-- Poprawność zabudowy: jak w `*_exchange.sql`, a Kantor (55) bez granicy poziomu 12: od 13 to Bank (#1041), który jak każdy
-- budynek złota rośnie 3 poziomy na epokę Dworu.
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
  -- Kantor (EXCHANGE = 55, #1040) stoi od poziomu 10 (pierwszy poziom budynku złota epoki IV); od poziomu 13 to Bank
  -- (#1041), który rośnie dalej jak każdy budynek złota (granica z epoki Dworu niżej)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 55 and b.level between 1 and 9) then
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
  -- Kantor (EXCHANGE = 55, #1040): najwyżej jeden, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 55) > 1 then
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
        -- budynki złota (`private.gold_building`: GOLD_MINE = 53, GOLD_FOUNDRY = 54, EXCHANGE = 55): GOLD_LEVELS_PER_AGE = 3
        -- poziomy na epokę Dworu (3, 6, 9, 12, 15)
        and b.level > case when b.kind in (23, 33, 45, 47) then 1 when b.kind = 21 then v_keep
          when private.gold_building(b.kind) then 3 * ((v_manor - 1) / 5 + 1) else v_manor end) then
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
  -- przejście IV → V: tu tylko O14 (ADR 0126); G33 (#1040) sprawdza `locked_new_building` tylko dla nowego przejścia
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

-- Koszt i czas technologii (ResearchConfig) z G15 Bank i weksle i dopłatą w złocie (GOLD_TECH_SURCHARGE, epoka V: 400 zł).
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 405, 135, 3060000], "A6": [565, 185, 375, 125, 2790000], "A22": [725, 240, 485, 160, 3870000], "A46": [685, 225, 455, 150, 3600000], "A47": [565, 185, 375, 125, 2790000], "A36": [605, 200, 405, 135, 3060000], "A64": [725, 240, 485, 160, 3870000], "A48": [3725, 1240, 2480, 825, 20160000], "A49": [3885, 1295, 2590, 860, 21240000], "A50": [3885, 1295, 2590, 860, 21240000], "A51": [4695, 1565, 3130, 1040, 26640000], "A8": [4050, 1350, 2700, 900, 22320000], "A23": [4210, 1400, 2805, 935, 23400000], "A11": [2915, 970, 1940, 645, 15480000], "A9": [2430, 810, 1620, 540, 12240000], "A12": [4615, 1535, 3075, 1025, 24264000], "A10": [2590, 860, 1725, 575, 13320000], "A30": [2430, 810, 1620, 540, 12240000], "A24": [13605, 4535, 9070, 3020, 37440000], "A52": [11660, 3885, 7775, 2590, 30960000], "A53": [14900, 4965, 9935, 3310, 41760000], "A54": [12960, 4320, 8640, 2880, 35280000], "A55": [14255, 4750, 9500, 3165, 39600000], "A13": [11015, 3670, 7340, 2445, 28800000], "A14": [13605, 4535, 9070, 3020, 36720000], "A25": [11015, 3670, 7340, 2445, 28800000], "A56": [59615, 19870, 39740, 13245, 52200000], "A57": [59615, 19870, 39740, 13245, 52200000], "A15": [46655, 15550, 31100, 10365, 38700000], "A58": [57020, 19005, 38015, 12670, 48600000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 375, 125, 2790000], "A62": [2430, 810, 1620, 540, 12240000], "A63": [3725, 1240, 2480, 825, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 185, 60, 2790000], "O28": [1620, 2700, 810, 270, 12240000], "O29": [2480, 4140, 1240, 410, 20160000], "O4": [405, 675, 200, 65, 3060000], "O5": [375, 630, 185, 60, 2790000], "O30": [375, 630, 185, 60, 2790000], "O6": [1725, 2880, 860, 285, 13320000], "O7": [2160, 3600, 1080, 360, 17280000], "O8": [2160, 3600, 1080, 360, 17280000], "O9": [2375, 3960, 1185, 395, 19440000], "O10": [2375, 3960, 1185, 395, 19440000], "O26": [2160, 3600, 1080, 360, 17280000], "O27": [2590, 4320, 1295, 430, 21240000], "O11": [7340, 12240, 3670, 1220, 28800000], "O12": [7775, 12960, 3885, 1295, 30960000], "O13": [9070, 15120, 4535, 1510, 36720000], "O14": [16200, 27000, 8100, 2700, 66960000], "O15": [34560, 57600, 17280, 5760, 44100000], "O17": [34560, 57600, 17280, 5760, 44100000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 20, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 0, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 50, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 100, 35064000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 200, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G15": [74880, 37440, 37440, 400, 59400000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 630, 185, 2790000], "U13": [1150, 860, 2880, 860, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 630, 185, 2790000], "U16": [1080, 810, 2700, 810, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 375, 375, 2790000], "S5": [1350, 810, 1620, 1620, 12240000], "S14": [5130, 3075, 6155, 6155, 48600000], "S8": [5760, 3455, 6910, 6910, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- Drzewko technologii (TechTree.TECHS) z G15 Bank i weksle (epoka V, wymaga G33 i G13) za G13.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O17": [4, ["O14"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

-- ---------------------------------------------------------------------------------------------
-- Łup z Bankiem obrońcy (#1041). Reszta jak w `*_ad_scout_and_guard.sql`.
-- ---------------------------------------------------------------------------------------------

create or replace function public.end_attack(p_attacker uuid, p_attack uuid, p_result jsonb, p_loot jsonb,
  p_survivors jsonb)
returns table (
  status text,
  result jsonb,
  loot integer[],
  shield_until timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  a public.attacks%rowtype;
  v_won boolean;
  v_percent bigint;
  v_stars jsonb;
  v_loot_pct bigint;
  v_loot integer[] := array[0, 0, 0, 0];
  v_capacity bigint := 0;
  v_sum bigint := 0;
  v_field_cap bigint;
  v_stash bigint;
  v_cap bigint;
  v_protected integer;
  -- Bank obrońcy (#1041): z kopii zamku przy starcie ataku
  v_bank boolean := false;
  v_squad jsonb;
  v_alive bigint;
  v_count bigint;
  v_shield timestamptz;
  v_mode text := 'off';
  x bigint;
begin
  select * into a from public.attacks t
  where t.id = p_attack and t.attacker_id = p_attacker
  for update;
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;

  if a.status = 'finished' then
    -- #284: atak w weryfikacji (enforce) nie ma jeszcze skutków ani łupu
    -- #417 (ADR 0022): job po 3 nieudanych próbach (verification = 'failed') bez skutków już nic nie da
    return query select case
        when a.outcome_applied_at is null and a.verification = 'failed' then 'failed'::text
        when a.outcome_applied_at is null then 'verifying'::text
        else a.status end,
      a.result, case when a.outcome_applied_at is null then null::integer[] else a.loot end,
      (select s.until from public.shields s where s.player_id = a.defender_id);
    return;
  end if;
  -- wygasły atak: zapis porzucenia bez wyjątku, żeby się nie cofnął
  if a.status = 'started' and a.started_at < now() - interval '10 minutes' then
    update public.attacks t set status = 'abandoned' where t.id = a.id;
    a.status := 'abandoned';
  end if;
  if a.status <> 'started' then
    return query select a.status, null::jsonb, null::integer[], null::timestamptz;
    return;
  end if;

  -- wynik: dokładnie {won, percent, stars}; STAR_PERCENT = 50
  if p_result is null or jsonb_typeof(p_result) <> 'object'
      or (select count(*) from jsonb_object_keys(p_result)) <> 3
      or jsonb_typeof(p_result -> 'won') is distinct from 'boolean'
      or jsonb_typeof(p_result -> 'stars') is distinct from 'array' then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;
  v_won := (p_result ->> 'won')::boolean;
  v_percent := private.json_int(p_result -> 'percent', 0, 100);
  v_stars := p_result -> 'stars';
  if v_percent is null or jsonb_array_length(v_stars) <> 3
      or jsonb_typeof(v_stars -> 0) <> 'boolean' or jsonb_typeof(v_stars -> 1) <> 'boolean'
      or jsonb_typeof(v_stars -> 2) <> 'boolean'
      or (v_stars ->> 1)::boolean <> (v_percent >= 50)
      or (v_stars ->> 2)::boolean <> v_won then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;

  -- ocaleli: liczba na każdy oddział z armii zapisanej przy starcie
  if p_survivors is null or jsonb_typeof(p_survivors) <> 'array'
      or jsonb_array_length(p_survivors) <> jsonb_array_length(a.attacker_army) then
    raise exception 'bad_survivors' using errcode = 'P0001';
  end if;
  for i in 0 .. jsonb_array_length(a.attacker_army) - 1 loop
    v_squad := a.attacker_army -> i;
    v_count := private.json_int(v_squad -> 1, 0, 10);
    v_alive := private.json_int(p_survivors -> i, 0, coalesce(v_count, 0));
    if v_alive is null then
      raise exception 'bad_survivors' using errcode = 'P0001';
    end if;
    v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
  end loop;

  -- łup: 4 liczby w kolejności EconomyConfig.Res (drewno, kamień, żywność, złoto)
  if p_loot is null or jsonb_typeof(p_loot) <> 'array' or jsonb_array_length(p_loot) <> 4 then
    raise exception 'bad_loot' using errcode = 'P0001';
  end if;
  -- WIN_LOOT_PERCENT = 50: wygrana liczy łup co najmniej jak przy połowie zniszczeń
  v_loot_pct := case when v_won then greatest(v_percent, 50) else 0 end;
  -- Bank obrońcy (#1041, ADR 0148): gotowy Kantor na poziomie 13+ w kopii zamku z chwili startu (`private.bank_percent`)
  v_bank := a.defender_id is not null and jsonb_typeof(a.castle_snapshot) = 'object'
    and private.bank_percent(a.castle_snapshot) > 0;
  for i in 0 .. 3 loop
    x := private.json_int(p_loot -> i, 0, 10000000);
    if x is null then
      raise exception 'bad_loot' using errcode = 'P0001';
    end if;
    if a.defender_id is not null then
      v_stash := coalesce(private.json_int(a.castle_snapshot -> 'economy' -> 'amounts' -> i, 0, 10000000), 0);
    elsif i = 3 then
      -- skarbiec zamku-bota (BotRoster): GOLD_BASE = 20, GOLD_STEP = 10
      v_stash := 20 + 10 * a.bot_idx;
    else
      -- STASH_BASE = 1000, STASH_STEP = 500
      v_stash := 1000 + 500 * a.bot_idx;
    end if;
    -- przebieg 1: limit z PROTECTED_PERCENT = 50 bez Banku sprawdza łup z telefonu (starszy klient nie zna Banku); przebieg 2:
    -- ochrona magazynu obrońcy (#638, ADR 0144, attacks.defender_guarded, GUARD_PROTECTED_PERCENT = 60) i Bank obrońcy
    -- (#1041, złoto BANK_GOLD_LOOT_PERCENT = 90) liczą go jeszcze raz i przycinają
    for v_pass in 1 .. (case when a.defender_guarded or (i = 3 and v_bank) then 2 else 1 end) loop
      v_protected := case when v_pass = 2 and a.defender_guarded then 60 else 50 end;
      -- PROTECTED_PERCENT = 50, LOOT_PERCENT = 20; dzielenie całkowite jak BattleResult.compute_loot
      v_cap := v_stash * (100 - v_protected) / 100 * 20 / 100 * v_loot_pct / 100;
      -- Bank obrońcy (#1041): złoto ×90% przed perkami i doktryną atakującego; dzielenie całkowite jak
      -- BattleResult.compute_player_loot
      if v_pass = 2 and i = 3 and v_bank then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Łupieżca (#32): LOOTER_LOOT_PERCENT = 115 tylko przy ataku na gracza, z perkiem zapisanym przy
      -- zatwierdzeniu planu (attacks.attacker_ruler_perk); dzielenie całkowite jak RulerPerks.pvp_loot
      if a.defender_id is not null and a.attacker_ruler_perk in (1, 8) then
        v_cap := v_cap * 115 / 100;
      end if;
      -- Wódz (#872): WODZ_LOOT_PERCENT = 90 tylko przy ataku na gracza (po Łupieżcy, przed Kupiecką), z władcą zapisanym
      -- przy starcie (attacks.attacker_ruler); dzielenie całkowite jak Rulers.pvp_loot
      if a.defender_id is not null and a.attacker_ruler = 'wodz' then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Kupiec (#39): MERCHANT = 10, MERCHANT_GOLD_PERCENT = 110 złota z zamku-bota (przed Kupiecką); jak RulerPerks.reward_gold
      if a.defender_id is null and i = 3 and a.attacker_ruler_perk = 10 then
        v_cap := v_cap * 110 / 100;
      end if;
      -- Kupiecka (#107): MERCHANT_LOOT_PERCENT z ataku na gracza (po Łupieżcy) i MERCHANT_GOLD_PERCENT złota z zamku-bota,
      -- z doktryną zapisaną przy zatwierdzeniu planu (attacks.attacker_doctrine); dzielenie całkowite jak CastleDoctrine
      if a.attacker_doctrine = 2 and a.defender_id is not null then
        v_cap := v_cap * 115 / 100;
      elsif a.attacker_doctrine = 2 and i = 3 then
        v_cap := v_cap * 110 / 100;
      end if;
      if v_pass = 1 and x > v_cap then
        raise exception 'loot_too_high' using errcode = 'P0001';
      elsif v_pass = 2 then
        -- atakujący nie widzi ochrony, a starszy klient nie zna Banku, więc łup z telefonu serwer przycina, a nie odrzuca
        x := least(x, v_cap);
      end if;
    end loop;
    v_loot[i + 1] := x::integer;
    v_sum := v_sum + x;
  end loop;
  if v_sum > v_capacity then
    raise exception 'loot_too_high' using errcode = 'P0001';
  end if;

  -- #284, #413: atak na gracza i na zamek-bota idzie do weryfikacji na serwerze (worker z tym samym GDScript). Wynik telefonu zostaje
  -- w claimed_result tylko do porównania.
  if a.defender_id is not null then
    v_mode := private.verification_mode();
  else
    -- #413 (ADR 0016): atak na zamek-bota ma własny przełącznik
    v_mode := private.bot_verification_mode();
  end if;
  if v_mode = 'enforce' and a.defender_id is null and a.sim_version is null then
    -- bez planu zatwierdzonego na serwerze (stary klient) worker nie policzy bitwy: wynik bez łupu, punktów
    -- PvE i postępu kampanii (wyzwalacze pomijają verification = 'failed')
    update public.attacks t set status = 'finished', result = p_result, loot = array[0, 0, 0, 0],
      finished_at = now(), outcome_applied_at = now(), verification = 'failed', verified_at = now(),
      claimed_result = jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
        'loot', to_jsonb(v_loot), 'survivors', p_survivors)
    where t.id = a.id;
    return query select 'finished'::text, p_result, array[0, 0, 0, 0]::integer[], null::timestamptz;
    return;
  end if;
  if v_mode = 'enforce' then
    -- bez łupu, rankingu, tarczy i ruin: wszystko policzy apply_attack_outcome z wyniku workera. Cel zostaje
    -- zablokowany (begin_attack, match_targets), więc nikt nie złupi tych samych zapasów drugi raz.
    update public.attacks t set status = 'finished', result = p_result, loot = null, finished_at = now(),
      claimed_result = jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
        'loot', to_jsonb(v_loot), 'survivors', p_survivors),
      verification = 'pending'
    where t.id = a.id;
    perform private.enqueue_verification(a.id);
    if a.defender_id is null then
      perform private.verification_ready(a.id);  -- zamek-bot nie ma ruin, job od razu (#413)
    end if;
    return query select 'verifying'::text, p_result, null::integer[],
      (select s.until from public.shields s where s.player_id = a.defender_id);
    return;
  end if;

  -- #691 (ADR 0070): survivors od klienta mają pełny stan rezerw, które nie weszły, więc sama suma pozwoliłaby
  -- zmienionemu klientowi unieść łup rezerwami spoza pola. Naraz na polu jest najwyżej limit epoki oddziałów, a uczciwy
  -- oddział 1. fali, który zginął, ma 0, więc capacity liczy limit oddziałów o największym udźwigu
  -- (`private.attack_field_capacity`), czyli najwyżej tyle, ile atak bez rezerw. Łup ponad to serwer przycina
  -- (jak `private.attack_loot`), a nie odrzuca: oddział wycofany z pola żyje i jego miejsce zajmuje rezerwa, więc
  -- uczciwy klient rzadko może policzyć więcej. Atak bez fal (attacker_front is null) bez zmian.
  if a.attacker_front is not null then
    v_field_cap := private.attack_field_capacity(a, p_survivors);
    if v_sum > v_field_cap then
      for i in 1 .. 4 loop
        v_loot[i] := (v_loot[i]::bigint * v_field_cap / v_sum)::integer;
      end loop;
      v_sum := v_loot[1]::bigint + v_loot[2] + v_loot[3] + v_loot[4];
    end if;
  end if;

  update public.attacks t set status = 'finished', result = p_result, loot = v_loot, finished_at = now(),
    outcome_applied_at = now(),
    claimed_result = case when v_mode = 'shadow' then jsonb_build_object('won', v_won, 'percent', v_percent,
      'stars', v_stars, 'loot', to_jsonb(v_loot), 'survivors', p_survivors) end,
    verification = case when v_mode = 'shadow' and a.sim_version is not null then 'pending' end
  where t.id = a.id;
  -- tryb shadow: skutki już weszły z wyniku telefonu, worker tylko porówna (attacks.verification)
  if v_mode = 'shadow' and a.sim_version is not null then
    perform private.enqueue_verification(a.id);
    if a.defender_id is null then
      perform private.verification_ready(a.id);
    end if;
  end if;

  -- #274: łup przenosi serwer w tej samej transakcji: atakujący zyskuje, a obrońca-gracz traci. Od #282 także
  -- łup z zamku-bota (bez obrońcy). Zmiana czeka w castle_loot_pending i wchodzi do `castles.data` przy
  -- najbliższym zapisie zamku każdego z nich (wyzwalacz castles_resources, po bilansie surowców). Ponowienie
  -- wraca wyżej (status 'finished'), więc łup liczy się raz.
  if v_sum > 0 then
    perform private.add_loot_pending(a.attacker_id,
      array[v_loot[1], v_loot[2], v_loot[3], v_loot[4]]::bigint[]);
  end if;
  if a.defender_id is not null and v_sum > 0 then
    perform private.add_loot_pending(a.defender_id,
      array[-v_loot[1], -v_loot[2], -v_loot[3], -v_loot[4]]::bigint[]);
  end if;

  -- SHIELD_PERCENT = 30, SHIELD_HOURS = 8
  if a.defender_id is not null and v_percent >= 30 then
    insert into public.shields as s (player_id, until) values (a.defender_id, now() + interval '8 hours')
    on conflict (player_id) do update set until = greatest(s.until, excluded.until);
  end if;
  if a.defender_id is not null then
    select s.until into v_shield from public.shields s where s.player_id = a.defender_id;
  end if;

  return query select 'finished'::text, p_result, v_loot, v_shield;
end;
$$;

revoke all on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) to service_role;

-- Łup z wyniku workera z Bankiem obrońcy (#1041). Reszta jak w `*_ad_scout_and_guard.sql`.
create or replace function private.attack_loot(a public.attacks, p_won boolean, p_percent bigint, p_survivors jsonb)
returns integer[]
language plpgsql
stable
set search_path = ''
as $$
declare
  v_loot bigint[] := array[0, 0, 0, 0];
  v_pct bigint := case when p_won then greatest(p_percent, 50) else 0 end;
  v_capacity bigint := 0;
  v_total bigint := 0;
  v_stash bigint;
  v_squad jsonb;
  v_alive bigint;
  -- REPEAT_PERCENT = 50: zamek-bot zdobyty już wcześniej (BattleResult.compute_loot, BotRoster.is_beaten)
  v_repeat boolean := a.defender_id is null
    and coalesce((select p.bots_beaten from public.players p where p.id = a.attacker_id), 0) > a.bot_idx;
  -- Bank obrońcy (#1041, ADR 0148): gotowy Kantor na poziomie 13+ w kopii zamku z chwili startu, jak w end_attack
  v_bank boolean := a.defender_id is not null and jsonb_typeof(a.castle_snapshot) = 'object'
    and private.bank_percent(a.castle_snapshot) > 0;
begin
  for i in 0 .. 3 loop
    if a.defender_id is not null then
      v_stash := coalesce(private.json_int(a.castle_snapshot -> 'economy' -> 'amounts' -> i, 0, 10000000), 0);
    elsif i = 3 then
      -- skarbiec zamku-bota (BattleResult.stash): GOLD_BASE = 20, GOLD_STEP = 10
      v_stash := 20 + 10 * a.bot_idx;
    else
      -- STASH_BASE = 1000, STASH_STEP = 500
      v_stash := 1000 + 500 * a.bot_idx;
    end if;
    -- PROTECTED_PERCENT = 50, a z ochroną magazynu obrońcy (#638, ADR 0144) GUARD_PROTECTED_PERCENT = 60
    v_loot[i + 1] := v_stash * (100 - case when a.defender_guarded then 60 else 50 end) / 100 * 20 / 100 * v_pct / 100;
    if v_repeat then
      v_loot[i + 1] := v_loot[i + 1] * 50 / 100;
    end if;
    -- Bank obrońcy (#1041): BANK_GOLD_LOOT_PERCENT = 90 złota, przed perkami i doktryną atakującego (jak w end_attack)
    if i = 3 and v_bank then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Łupieżca (#32) tylko przy ataku na gracza
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8) then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    end if;
    -- Wódz (#872): jak w end_attack
    if a.defender_id is not null and a.attacker_ruler = 'wodz' then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Kupiec (#39): jak w end_attack
    if a.defender_id is null and i = 3 and a.attacker_ruler_perk = 10 then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    -- Kupiecka (#107): jak w end_attack
    if a.attacker_doctrine = 2 and a.defender_id is not null then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    elsif a.attacker_doctrine = 2 and i = 3 then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    v_total := v_total + v_loot[i + 1];
  end loop;
  -- #691 (ADR 0070): łup unoszą tylko oddziały, które weszły do bitwy (`fielded` z wyniku workera); rezerwa, która
  -- nie weszła, ma pełny stan w survivors (bez strat), ale nie dokłada capacity. Atak z falami bez `fielded` (wynik
  -- starszego packa) liczy najwyżej limit epoki oddziałów jak end_attack, a nie całą armię (review PR #722).
  if a.attacker_front is not null and private.json_int(a.verified_result -> 'fielded', 0, 2147483647) is null then
    v_capacity := private.attack_field_capacity(a, p_survivors);
  else
    for i in 0 .. least(jsonb_array_length(a.attacker_army),
        coalesce(private.json_int(a.verified_result -> 'fielded', 0, 2147483647),
          jsonb_array_length(a.attacker_army))) - 1 loop
      v_squad := a.attacker_army -> i;
      v_alive := least(greatest(coalesce(private.json_int(p_survivors -> i, 0, 2147483647), 0), 0),
        coalesce(private.json_int(v_squad -> 1, 0, 10), 0));
      v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
    end loop;
  end if;
  if v_total > v_capacity then
    for i in 1 .. 4 loop
      v_loot[i] := v_loot[i] * v_capacity / v_total;
    end loop;
  end if;
  return v_loot::integer[];
end;
$$;

revoke all on function private.attack_loot(public.attacks, boolean, bigint, jsonb) from public, anon, authenticated;
