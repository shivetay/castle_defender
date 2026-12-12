-- #1040 (spec #1035, ADR 0148): Kantor (EXCHANGE = 55) i technologia G33 Bankowość (Gospodarka, epoka IV, ★ IV → V,
-- wymaga G32 i G12, dopłata 200 zł). Czwarty budynek złota: jeden na zamek, 2×2, od epoki IV na poziomie 10
-- (GOLD_LEVELS_PER_AGE = 3 poziomy na epokę: IV 10–12), każdy poziom kosztuje też złoto. Na razie do poziomu 12: w epoce V
-- ten sam budynek stanie się Bankiem (#1041, G15), który zdejmie tę granicę (jak Mennica granicę Odlewni złota). G33 to
-- drugi warunek przejścia IV → V, sprawdzany tylko dla przejścia, którego zamek jeszcze nie zrobił (jak G30–G32).
-- Liczby TYMCZASOWE.
--
-- Decyzje właścicielki (#1035, „Ustalenia” Q3, Q8, Q16–Q19):
-- - gotowy Kantor (poziom 1+, także w ruinie, jak Kopalnia i Poborca) powiększa wspólną skrzynię Poborcy i Kopalni złota
--   z TAX_CAP_DAYS = 7 do EXCHANGE_CAP_DAYS = 10 dób (MINE_CAP_S = 604800 → 864000); pojemność trzyma serwer
--   (`private.chest_days`, kolumna `castle_tax.chest_days`) i podaje w `tax_status.cap_days`;
-- - zmiana pojemności (postawienie albo rozbiórka Kantora) zamyka bieżący okres Poborcy i Kopalni po STAREJ pojemności:
--   pełne doby i cykle do skrzyni, niepełne przepadają, zegary od nowa (jak zmiana epoki albo podatku). Pojemność liczy
--   się w chwili rachunku, więc Kantor nie dopisuje wstecz dób, które przepadły w pełnej skrzyni, a jego utrata nie zabiera
--   tego, co już wpadło: zamknięte doby i czas ponad 7 dób zostają do odbioru (ograniczenia kolumn do 10 dób), tylko
--   nic nowego nie dochodzi, póki skrzynia nie zejdzie poniżej pojemności (odbiór ją opróżnia);
-- - złoto za poziom budynku złota: GOLD_LEVEL_GOLD Kantora = [30, 60, 90] w skali epoki I, ×2,5 na epokę (poziomy 10–12:
--   467/937/1405), doliczane w `private.build_cost`;
-- - dopłata w złocie do technologii łańcucha złota: GOLD_TECH_SURCHARGE = [20, 50, 100, 200, 400], G33 z epoki IV: 200 zł
--   (`private.research_tech`);
-- - TRANSITION_TECHS IV → V = ["O14", "G33"], a `age_locked` dalej tylko z O14: zamek już w epoce V nic nie traci.
--
-- Najnowsze wersje funkcji z nowymi tablicami (koszt, czas, poziomy startowe i bilans z `*_gold_foundry.sql`, blokady,
-- zabudowa i drzewko z `*_mint.sql`, skrzynia z `*_gold_foundry.sql`):
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0]}
--   BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60, 50, 55, 60]
--   REQUIRED_TECH = {"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33"}
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O17": [4, ["O14"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
--   MANOR_COST = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0]], MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600] i FORT_KINDS = [0, 1, 26, 2, 39, 40, 48] bez zmian
--
-- Nowe dane to stan budynku zamku (pojemność skrzyni w `castle_tax.chest_days`), bez danych osobowych; kasują się
-- z zamkiem (`on delete cascade`). Tabelę dalej pisze tylko wyzwalacz `castles_tax` (SECURITY DEFINER), `public.claim_tax`
-- i `public.set_tax_percent` (service_role); gracz czyta własny wiersz (RLS bez zmian).
--
-- Antycheat: telefon nie zna zegara serwera i nie dopisuje złota sam; pojemność serwer bierze z zapisu zamku, który przeszedł
-- wszystkie sprawdzenia: Kantora nie postawi się bez G33 (`private.locked_new_building`), drugiego, poniżej poziomu 10 ani
-- ponad 12 (`private.castle_buildings_problem`), poziomu 10+ nie postawi się przed epoką IV Dworu (`building_over_manor`),
-- a złoto za poziom wymusza bilans kosztu budowy (`private.build_flow`). Postawienie i zburzenie Kantora tam i z powrotem
-- nie daje złota: każda zmiana zamyka okres po starej pojemności (niepełne doby przepadają).
--
-- Zgodność: starszy klient nie zna rodzaju 55 ani G33, więc jego zapisy przechodzą jak dotąd, poza przejściem IV → V:
-- nowy Dwór 21+ bez G33 to `building_locked`. `tax_status` ma te same kolumny; `cap_days` bywa teraz 10. Starszy klient
-- przyjmuje najwyżej 7 dób i 7 dób złota w skrzyni, więc przy pełnej skrzyni z Kantorem odrzuci jej stan (nie pokaże go),
-- a odbiór liczy i wypłaca serwer jak dotąd. Kantor jest w bitwie zwykłym budynkiem do zburzenia, więc wydanie dostaje nowy
-- `sim_version` (ADR 0008). Migrację wgrywa CI („Wdrożenie Supabase”, ADR 0124) PRZED wydaniem klienta z #1040.
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie. Liczby pilnują testy gry
-- (`tests/test_exchange.gd` i testy zgodności z serwerem) po znacznikach, a pgTAP
-- `supabase/tests/database/exchange_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Skrzynia: pojemność z Kantorem
-- ---------------------------------------------------------------------------------------------
alter table public.castle_tax
  -- ile dób mieści skrzynia bieżącego okresu: TAX_CAP_DAYS = 7, z gotowym Kantorem EXCHANGE_CAP_DAYS = 10
  add column chest_days smallint not null default 7 check (chest_days in (7, 10));
-- doby i czas cykli zamknięte z Kantorem zostają po jego utracie, więc granice kolumn to pojemność z Kantorem
alter table public.castle_tax drop constraint castle_tax_banked_days_check;
alter table public.castle_tax add constraint castle_tax_banked_days_check check (banked_days between 0 and 10);
alter table public.castle_tax drop constraint castle_tax_mine_banked_s_check;
alter table public.castle_tax add constraint castle_tax_mine_banked_s_check check (mine_banked_s between 0 and 864000);
revoke all on public.castle_tax from anon, authenticated;
grant select on public.castle_tax to authenticated;
grant select, insert, update, delete on public.castle_tax to service_role;

-- Pojemność skrzyni w zapisie zamku (TaxCollector.cap_days, GoldMine.has_exchange): EXCHANGE_CAP_DAYS = 10, gdy stoi
-- gotowy Kantor (EXCHANGE = 55, poziom 1+, także w ruinie), inaczej TAX_CAP_DAYS = 7.
create function private.chest_days(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select (case when exists (select 1 from private.castle_levels(p_castle) b where b.kind = 55 and b.level >= 1)
    then 10 else 7 end)::smallint
$$;
revoke all on function private.chest_days(jsonb) from public, anon, authenticated;
grant execute on function private.chest_days(jsonb) to service_role;

-- Pełne doby bieżącego okresu Poborcy, które mieszczą się w skrzyni na `p_cap_days` dób razem z dobami zamkniętymi
-- `p_banked_days` (zamknięte ponad pojemność po utracie Kantora zostają, tylko nic nie dochodzi). Zastępuje wersję bez
-- pojemności (stałe 7 dób).
drop function private.tax_open_days(timestamptz, integer, timestamptz);
create function private.tax_open_days(p_since timestamptz, p_banked_days integer, p_at timestamptz, p_cap_days integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_since is null or p_at <= p_since then 0
    else least(floor(extract(epoch from (p_at - p_since)) / 86400)::integer,
      greatest(coalesce(p_cap_days, 7) - coalesce(p_banked_days, 0), 0))
  end
$$;
revoke all on function private.tax_open_days(timestamptz, integer, timestamptz, integer) from public, anon, authenticated;
grant execute on function private.tax_open_days(timestamptz, integer, timestamptz, integer) to service_role;

-- Pełne cykle bieżącego okresu Kopalni, które mieszczą się w skrzyni na `p_cap_s` sekund (MINE_CAP_S = 604800, z Kantorem
-- 864000) razem z czasem okresów zamkniętych `p_banked_s`. Zastępuje wersję ze stałym 604800.
drop function private.mine_open_cycles(timestamptz, integer, integer, timestamptz);
create function private.mine_open_cycles(p_since timestamptz, p_level integer, p_banked_s integer, p_at timestamptz,
  p_cap_s integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_since is null or private.mine_cycle_s(p_level) = 0 or p_at <= p_since then 0
    else least(floor(extract(epoch from (p_at - p_since)) / private.mine_cycle_s(p_level))::integer,
      greatest(coalesce(p_cap_s, 604800) - coalesce(p_banked_s, 0), 0) / private.mine_cycle_s(p_level))
  end
$$;
revoke all on function private.mine_open_cycles(timestamptz, integer, integer, timestamptz, integer)
  from public, anon, authenticated;
grant execute on function private.mine_open_cycles(timestamptz, integer, integer, timestamptz, integer) to service_role;

-- Po zapisie zamku: jak w `*_gold_foundry.sql`, a zmiana pojemności skrzyni (Kantor postawiony albo zburzony) najpierw
-- zamyka okresy Poborcy i Kopalni po starej pojemności (pełne doby i cykle do skrzyni, niepełne przepadają) i uruchamia
-- zegary od nowa po nowej pojemności.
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
  t public.castle_tax%rowtype;
  v_open integer;
  v_cents integer;
begin
  select * into t from public.castle_tax c where c.player_id = new.player_id for update;
  if not found then
    if v_has or v_mine >= 1 then
      insert into public.castle_tax (player_id, since, age, mine_since, mine_level, mine_bonus, chest_days)
      values (new.player_id, case when v_has then now() end, v_age, case when v_mine >= 1 then now() end, v_mine, v_bonus,
        v_chest);
    end if;
    return null;
  end if;
  -- Kantor (#1040): zmiana pojemności zamyka oba okresy po starej pojemności
  if v_chest <> t.chest_days then
    if t.since is not null then
      v_open := private.tax_open_days(t.since, t.banked_days, now(), t.chest_days);
      v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent);
      t.banked_days := t.banked_days + v_open;
      t.banked_gold := t.banked_gold + v_cents / 100;
      t.tax_cents := v_cents % 100;
      t.since := null;
    end if;
    if t.mine_since is not null then
      v_open := private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, now(), t.chest_days * 86400);
      t.mine_banked_s := t.mine_banked_s + v_open * private.mine_cycle_s(t.mine_level);
      t.mine_banked_gold := t.mine_banked_gold + v_open * (private.mine_gold(t.mine_level) + t.mine_bonus);
      t.mine_since := null;
    end if;
    t.chest_days := v_chest;
  end if;
  if t.since is not null and (not v_has or v_age <> t.age) then
    v_open := private.tax_open_days(t.since, t.banked_days, now(), t.chest_days);
    v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent);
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
    t.mine_banked_s := t.mine_banked_s + v_open * private.mine_cycle_s(t.mine_level);
    t.mine_banked_gold := t.mine_banked_gold + v_open * (private.mine_gold(t.mine_level) + t.mine_bonus);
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
    chest_days = t.chest_days, updated_at = now()
  where c.player_id = new.player_id
    and (c.since, c.age, c.banked_days, c.banked_gold, c.tax_cents, c.mine_since, c.mine_level, c.mine_bonus,
        c.mine_banked_s, c.mine_banked_gold, c.chest_days)
      is distinct from (t.since, t.age, t.banked_days, t.banked_gold, t.tax_cents, t.mine_since, t.mine_level,
        t.mine_bonus, t.mine_banked_s, t.mine_banked_gold, t.chest_days);
  return null;
end;
$$;
revoke all on function private.track_castle_tax() from public, anon, authenticated;

-- Stan własnej skrzyni: jak w `*_gold_foundry.sql`, a pojemność (`cap_days`, doby Poborcy i czas cykli Kopalni) z kolumny
-- `chest_days`. Typ wyniku bez zmian.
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
  -- private.mine_gold (z premią Odlewni złota `mine_bonus`) i private.mine_open_cycles (pojemność `chest_days`), wpisany
  -- wprost: rola `authenticated` nie ma dostępu do schematu private; TAX_COOLDOWN_S = 86400
  select t.banked_gold + (t.tax_cents + o.open * (t.age + 1) * (100 + t.tax_percent)) / 100,
    t.banked_days + o.open,
    t.chest_days::integer,
    t.age + 1,
    case when t.since is null or t.banked_days + o.open >= t.chest_days then null
      else (86400 - floor(extract(epoch from (now() - t.since)))::bigint % 86400)::integer end,
    now(),
    t.mine_banked_gold + m.open * m.gold,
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
  'Skrzynia złota (#372, #1036, #1037, #1038, #1040): złoto Poborcy podatkowego (z podatkiem) i Kopalni złota (z premią Odlewni złota) do odebrania według zegara serwera, pojemność skrzyni (z Kantorem 10 dób), stawka podatku i czas do jej zmiany. Gracz widzi tylko swoją (RLS).';
revoke all on function public.tax_status() from public, anon, authenticated;
grant execute on function public.tax_status() to authenticated;

-- Odbiór skrzyni: jak w `*_gold_foundry.sql`, z pojemnością `chest_days`.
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
  v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent);
  v_gold := t.banked_gold + v_cents / 100;
  v_cycle := private.mine_cycle_s(t.mine_level);
  v_mine_full := case when t.mine_since is null or v_cycle = 0 or v_at <= t.mine_since then 0
    else floor(extract(epoch from (v_at - t.mine_since)) / v_cycle)::integer end;
  v_mine_gold := t.mine_banked_gold
    + private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, v_at, t.chest_days * 86400)
      * (private.mine_gold(t.mine_level) + t.mine_bonus);
  if v_gold + v_mine_gold <= 0 then
    raise exception 'tax_empty' using errcode = 'P0001';
  end if;
  update public.castle_tax c set banked_days = 0, banked_gold = 0, tax_cents = v_cents % 100,
    since = case when c.since is null then null else c.since + make_interval(days => v_full) end,
    mine_banked_s = 0, mine_banked_gold = 0,
    mine_since = case when c.mine_since is null then null else c.mine_since + make_interval(secs => v_mine_full * v_cycle) end,
    paid = c.paid + v_gold + v_mine_gold, updated_at = v_at
  where c.player_id = p_player;
  perform private.add_loot_pending(p_player, array[0, 0, 0, v_gold + v_mine_gold]::bigint[]);
  return query select v_gold + v_mine_gold, t.banked_days + v_open, v_at;
end;
$$;
comment on function public.claim_tax(uuid) is
  'Odbiór skrzyni złota (#372, #1036, #1037, #1038, #1040): złoto Poborcy podatkowego (z podatkiem) i Kopalni złota (z premią Odlewni) do castle_loot_pending, w pojemności skrzyni (z Kantorem 10 dób). Tylko dla service_role (Edge Function tax_claim).';
revoke all on function public.claim_tax(uuid) from public, anon, authenticated;
grant execute on function public.claim_tax(uuid) to service_role;

-- Zmiana podatku: jak w `*_tax_rate.sql`, a doby zamykanego okresu w pojemności skrzyni `chest_days`.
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
  v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent);
  update public.castle_tax c set banked_days = c.banked_days + v_open, banked_gold = c.banked_gold + v_cents / 100,
    tax_cents = v_cents % 100, since = v_at, tax_percent = p_percent, tax_changed_at = v_at, updated_at = v_at
  where c.player_id = p_player;
  return query select p_percent, v_at;
end;
$$;
comment on function public.set_tax_percent(uuid, integer) is
  'Podatek Poborcy (#1037, ADR 0148): stawka 0, 5 albo 10%, zmiana raz na 24 h zamyka okres skrzyni (w pojemności skrzyni, #1040). Tylko dla service_role (Edge Function tax_set).';
revoke all on function public.set_tax_percent(uuid, integer) from public, anon, authenticated;
grant execute on function public.set_tax_percent(uuid, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Budynek, technologia, przejście IV → V i drzewko (najnowsze wersje)
-- ---------------------------------------------------------------------------------------------

-- Budynek złota (BuildConfig.is_gold_building, klucze GOLD_LEVEL_GOLD): Kopalnia złota (53), Odlewnia złota (54) i Kantor
-- (55). Jedno miejsce na listę rodzajów: 3 poziomy na epokę Dworu i bez ulgowego wejścia od wyższej epoki.
create function private.gold_building(p_kind bigint)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_kind in (53, 54, 55), false)
$$;
revoke all on function private.gold_building(bigint) from public, anon, authenticated;
grant execute on function private.gold_building(bigint) to service_role;

-- Koszt poziomu (BuildConfig.cost) z Kantorem (55) i jego złotem za poziom (GOLD_LEVEL_GOLD).
create or replace function private.build_cost(p_kind bigint, p_level bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_lv integer := least(greatest(p_level, 1), 25)::integer;
  v_base jsonb;
  v_percent bigint;
  -- złoto za poziom budynku złota (#1036, ADR 0148): GOLD_LEVEL_GOLD, poziomy 1..15 (3 na epokę)
  v_gold bigint := case when p_kind = 53 then coalesce((array[10, 20, 30, 25, 50, 75, 62, 125, 187, 155, 312, 467, 387, 780, 1167])[v_lv], 0)
    when p_kind = 54 then coalesce((array[20, 40, 60, 50, 100, 150, 125, 250, 375, 312, 625, 937, 780, 1562, 2342])[v_lv], 0)
    when p_kind = 55 then coalesce((array[30, 60, 90, 75, 150, 225, 187, 375, 562, 467, 937, 1405, 1167, 2342, 3512])[v_lv], 0) else 0 end;
begin
  if p_kind = 5 then
    return array(select (e #>> '{}')::bigint from jsonb_array_elements(
      ('[[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0]]'::jsonb
        -> (v_lv - 1))) e);
  end if;
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800, 23800, 28600, 34300, 41200, 49400])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 + case when i = 3 then v_gold else 0 end
    from generate_series(0, 3) i order by i);
end;
$$;
revoke all on function private.build_cost(bigint, bigint) from public, anon, authenticated;

-- Czas poziomu (BuildConfig.time_ms): Kantor 60 s na poziomie 1.
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 25 then 0::bigint
    when p_kind = 5 then (array[0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60, 50, 55, 60])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 20
          then 1795 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 3500) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] end * 1000
  end
$$;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;

-- Czas nowego budynku od wybranej epoki (#950): Kantor (55) startuje od poziomu 10 i jak każdy budynek złota
-- (`private.gold_building`) bez ulgowego wejścia od wyższej epoki.
create or replace function private.new_building_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(min(case when e.lvl = s.start then private.build_time_ms(p_kind, e.lvl)
        else private.build_time_ms(p_kind, e.lvl) * 200 / 100 end
      + coalesce((select sum(private.build_time_ms(p_kind, l)) from generate_series(e.lvl + 1, least(p_level, 25)) as l), 0)),
    0)::bigint
  from (select case when p_kind in (32, 48, 49) then 6 when p_kind in (34, 35, 36, 37, 38, 39, 41) then 11
      when p_kind in (43, 44) then 16 when p_kind in (51, 52) then 21 when p_kind = 54 then 4 when p_kind = 55 then 10 else 1 end as start) s
  cross join lateral (select s.start as lvl union select a from unnest(array[6, 11, 16, 21]) a
      where a > s.start and not private.gold_building(p_kind)) e
  where e.lvl <= least(p_level, 25)
$$;
revoke all on function private.new_building_ms(bigint, bigint) from public, anon, authenticated;

-- Zlecenie w toku: Kantor wchodzi na poziomie 10 (jak w `*_bastion.sql` dla reszty rodzajów).
create or replace function private.queue_head_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
    select case
        -- nowy budynek (plac budowy): czas poziomu zlecenia, ×200% ponad poziom startowy rodzaju (#664, #950)
        when b.level <= 0 then private.build_time_ms(b.kind, v.level)
          * case when v.level > case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11
            when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end then 200 else 100 end / 100
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 25) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;

-- Czas budowy między zapisami: poziomy Kantora od 10.
create or replace function private.build_need_ms(p_old jsonb, p_new jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(case
      -- nowy budynek albo plac budowy: wejście od wybranej epoki (#950)
      when coalesce(o.level, 0) <= 0 then private.new_building_ms(n.kind, n.level)
      else (select coalesce(sum(private.build_time_ms(n.kind, l)), 0)
        -- donżon rośnie z epoką za darmo i od razu (ADR 0027): jego poziomy nie mają czasu budowy
        from generate_series(greatest(o.level + 1,
          case when n.kind in (32, 48, 49) then 6 when n.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when n.kind in (43, 44) then 16 when n.kind in (51, 52) then 21 when n.kind = 54 then 4 when n.kind = 55 then 10 else 1 end),
          least(n.level, 25)) as l) end), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  where n.kind <> 21
$$;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;

-- Opłacone poziomy: Kantor od 10.
create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, least(greatest(b.level, 0), 25)) as l
  -- donżon rośnie z epoką za darmo (ADR 0027): jego poziomy nie wchodzą do bilansu kosztu budowy
  where b.kind <> 21
  union
  -- zlecenie nowego budynku (plac budowy, poziom 0) płaci wszystkie poziomy od startu rodzaju do swojego (#664),
  -- ulepszenie tylko swój poziom
  select b.id, b.kind, l::bigint, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 25) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
    where jsonb_typeof(o) = 'object'
  ) q
  join private.castle_levels(p_castle) b on b.id = q.id
  cross join lateral generate_series(case when b.level <= 0
      then least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, q.level)
      else q.level end, q.level) as l
  where q.level is not null
  union
  -- kratki odcinka wału i palisady (start rodzaju 1): na placu budowy poziomy 1..poziom zlecenia
  select x.id, s.kind, l::bigint, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
  join private.castle_levels(p_castle) xb on xb.id = x.id
  cross join lateral generate_series(case when xb.level <= 0 then 1 else s.level end, s.level) as l
$$;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;

-- Nowy budynek bez technologii z BuildConfig.REQUIRED_TECH (Kantor po G33), Kapliczka na Kaplicę bez U3, Odlewnia złota
-- na Mennicę bez G32 i nowe przejścia I → II bez G30, II → III bez G31, III → IV bez G32 i IV → V bez G33 (tylko
-- przejścia, których zamek jeszcze nie zrobił).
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

-- Poprawność zabudowy: jak w `*_mint.sql`, a Kantor (55) najwyżej jeden, poziomy 10–12, i jak każdy budynek złota 3 poziomy
-- na epokę Dworu.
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
  -- Kantor (EXCHANGE = 55, #1040) stoi od poziomu 10 (pierwszy poziom budynku złota epoki IV) i na razie rośnie do 12
  -- (BuildConfig.LAST_LEVEL); od 13 stanie się Bankiem (#1041), który zdejmie tę granicę
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 55 and (b.level between 1 and 9 or b.level > 12)) then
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

-- Koszt i czas technologii (ResearchConfig) z G33 Bankowość i dopłatą w złocie (GOLD_TECH_SURCHARGE, epoka IV: 200 zł).
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 405, 135, 3060000], "A6": [565, 185, 375, 125, 2790000], "A22": [725, 240, 485, 160, 3870000], "A46": [685, 225, 455, 150, 3600000], "A47": [565, 185, 375, 125, 2790000], "A36": [605, 200, 405, 135, 3060000], "A64": [725, 240, 485, 160, 3870000], "A48": [3725, 1240, 2480, 825, 20160000], "A49": [3885, 1295, 2590, 860, 21240000], "A50": [3885, 1295, 2590, 860, 21240000], "A51": [4695, 1565, 3130, 1040, 26640000], "A8": [4050, 1350, 2700, 900, 22320000], "A23": [4210, 1400, 2805, 935, 23400000], "A11": [2915, 970, 1940, 645, 15480000], "A9": [2430, 810, 1620, 540, 12240000], "A12": [4615, 1535, 3075, 1025, 24264000], "A10": [2590, 860, 1725, 575, 13320000], "A30": [2430, 810, 1620, 540, 12240000], "A24": [13605, 4535, 9070, 3020, 37440000], "A52": [11660, 3885, 7775, 2590, 30960000], "A53": [14900, 4965, 9935, 3310, 41760000], "A54": [12960, 4320, 8640, 2880, 35280000], "A55": [14255, 4750, 9500, 3165, 39600000], "A13": [11015, 3670, 7340, 2445, 28800000], "A14": [13605, 4535, 9070, 3020, 36720000], "A25": [11015, 3670, 7340, 2445, 28800000], "A56": [59615, 19870, 39740, 13245, 52200000], "A57": [59615, 19870, 39740, 13245, 52200000], "A15": [46655, 15550, 31100, 10365, 38700000], "A58": [57020, 19005, 38015, 12670, 48600000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 375, 125, 2790000], "A62": [2430, 810, 1620, 540, 12240000], "A63": [3725, 1240, 2480, 825, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 185, 60, 2790000], "O28": [1620, 2700, 810, 270, 12240000], "O29": [2480, 4140, 1240, 410, 20160000], "O4": [405, 675, 200, 65, 3060000], "O5": [375, 630, 185, 60, 2790000], "O30": [375, 630, 185, 60, 2790000], "O6": [1725, 2880, 860, 285, 13320000], "O7": [2160, 3600, 1080, 360, 17280000], "O8": [2160, 3600, 1080, 360, 17280000], "O9": [2375, 3960, 1185, 395, 19440000], "O10": [2375, 3960, 1185, 395, 19440000], "O26": [2160, 3600, 1080, 360, 17280000], "O27": [2590, 4320, 1295, 430, 21240000], "O11": [7340, 12240, 3670, 1220, 28800000], "O12": [7775, 12960, 3885, 1295, 30960000], "O13": [9070, 15120, 4535, 1510, 36720000], "O14": [16200, 27000, 8100, 2700, 66960000], "O15": [34560, 57600, 17280, 5760, 44100000], "O17": [34560, 57600, 17280, 5760, 44100000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 20, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 0, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 50, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 100, 35064000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 200, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 630, 185, 2790000], "U13": [1150, 860, 2880, 860, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 630, 185, 2790000], "U16": [1080, 810, 2700, 810, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 375, 375, 2790000], "S5": [1350, 810, 1620, 1620, 12240000], "S14": [5130, 3075, 6155, 6155, 48600000], "S8": [5760, 3455, 6910, 6910, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- Drzewko technologii (TechTree.TECHS) z G33 Bankowość (epoka IV, wymaga G32 i G12) za G12.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O17": [4, ["O14"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;
