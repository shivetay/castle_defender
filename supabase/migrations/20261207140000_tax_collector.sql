-- #372: Poborca podatkowy (TAX_COLLECTOR = 47, ADR 0090) i technologia G28 Podatki (epoka I, bez wymagań). Budynek
-- 2×2 od epoki I, bez poziomów (poziom 0 albo 1), najwyżej jeden na zamek, koszt i czas jak Koszary. Za każdą pełną dobę
-- od chwili, gdy gotowy Poborca pierwszy raz pojawi się w zapisie zamku, do skrzyni wpada TAX_RATE = epoka zamku + 1
-- złota (I: 1, II: 2, III: 3, IV: 4), najwyżej TAX_CAP_DAYS = 7 dób. Gracz odbiera skrzynię przyciskiem w grze:
-- Edge Function `tax_claim` woła `public.claim_tax`, która liczy doby zegarem serwera, dopisuje złoto do
-- `castle_loot_pending` (telefon dolicza je z najbliższym zapisem zamku, `loot_applied`, jak pocztę) i do sumy
-- `castle_tax.paid`, którą `private.ruler_gold_left` dolicza do pokrycia złota. Stan skrzyni podaje `public.tax_status`.
-- Liczby TYMCZASOWE.
--
-- Stan skrzyni leży w osobnej tabeli `public.castle_tax`, a nie w `castles`: zmiana wiersza zamku podbija
-- `castles.revision`, więc odbiór skrzyni zepsułby następny zapis z telefonu. Tabelę pisze tylko wyzwalacz po zapisie
-- zamku (`castles_tax`, SECURITY DEFINER jak `sync_player_age`) i `claim_tax` (service_role); gracz czyta własny wiersz.
-- Klucz obcy do `castles` z `on delete cascade`: reset zamku (`castle_reset`) i usunięcie konta kasują skrzynię.
-- Nowe dane to stan budynku zamku (czas startu zegara, epoka stawki, doby i złoto w skrzyni, suma wypłat), bez danych
-- osobowych.
--
-- Wyzwalacz po zapisie zamku:
-- - gotowy Poborca (poziom 1, także w ruinie) bez zegara: zegar startuje teraz po stawce epoki zamku;
-- - zegar chodzi, a Poborcy nie ma albo zmieniła się epoka zamku: pełne doby do teraz idą do skrzyni po starej stawce
--   (w granicy 7 dób), niepełna doba przepada, a zegar staje albo startuje od nowa po nowej stawce.
-- Telefon nie zna zegara serwera, więc nie dopisuje złota sam: każdą złotówkę daje serwer, a zapis z większym złotem
-- dalej kończy się `gold_unbacked`.
--
-- Najnowsze wersje funkcji z nowymi tablicami (koszt i czas z `*_siege_workshop.sql`, wymagana technologia
-- z `*_powder_house.sql`, drzewko z `*_cavalry_hunt.sql`, pokrycie złota z `*_shop_general.sql`):
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0]}
--   BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60]
--   REQUIRED_TECH = {"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28"}
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G10": [3, ["A12"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}
--   FORT_KINDS = [0, 1, 26, 2, 39, 40] (Poborca nie jest umocnieniem)
--   TAX_RATE = epoka + 1, TAX_CAP_DAYS = 7, TAX_DAY_S = 86400
-- Starszy klient nie zna budynku 47 ani G28, więc jego zapisy przechodzą jak dotąd. Poborca jest w bitwie zwykłym
-- budynkiem do zburzenia, więc wydanie dostaje nowy `sim_version` (ADR 0008). Na projekt w chmurze wgrywa ją
-- właścicielka PRZED wydaniem klienta z #372 i przed wdrożeniem Edge Function `tax_claim`.
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie. Liczby pilnują testy gry
-- (`tests/test_tax_collector.gd` i testy zgodności z serwerem) po znacznikach, a pgTAP
-- `supabase/tests/database/tax_collector_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Skrzynia Poborcy
-- ---------------------------------------------------------------------------------------------

create table public.castle_tax (
  player_id uuid primary key references public.castles (player_id) on delete cascade,
  -- początek bieżącego okresu liczenia dób (null: brak gotowego Poborcy, zegar stoi)
  since timestamptz,
  -- epoka zamku (0 = I), po której stawce liczy się bieżący okres
  age smallint not null default 0 check (age between 0 and 5),
  -- doby i złoto z okresów zamkniętych (zmiana epoki, wyburzenie), jeszcze nieodebrane
  banked_days smallint not null default 0 check (banked_days between 0 and 7),
  banked_gold integer not null default 0 check (banked_gold >= 0),
  -- złoto odebrane ze skrzyni od założenia zamku (pokrycie złota, ruler_gold_left)
  paid bigint not null default 0 check (paid >= 0),
  updated_at timestamptz not null default now()
);

comment on table public.castle_tax is
  'Skrzynia Poborcy podatkowego (#372, ADR 0090). Pisze tylko wyzwalacz castles_tax i public.claim_tax; gracz czyta własny wiersz.';

alter table public.castle_tax enable row level security;
revoke all on public.castle_tax from anon, authenticated;
grant select on public.castle_tax to authenticated;
grant select, insert, update, delete on public.castle_tax to service_role;

create policy "castle_tax: odczyt własnej skrzyni" on public.castle_tax
  for select to authenticated
  using ((select auth.uid()) = player_id);

-- Złoto za dobę w epoce `p_age` (0 = I): TAX_RATE = epoka + 1 (TaxCollector.rate).
create function private.tax_rate(p_age integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(coalesce(p_age, 0), 0) + 1
$$;

-- Pełne doby bieżącego okresu od `p_since` do `p_at`, które jeszcze mieszczą się w skrzyni (TAX_CAP_DAYS = 7 razem
-- z dobami zamkniętymi `p_banked_days`). Zegar stoi (null) albo cofnięty: 0.
create function private.tax_open_days(p_since timestamptz, p_banked_days integer, p_at timestamptz)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_since is null or p_at <= p_since then 0
    else least(floor(extract(epoch from (p_at - p_since)) / 86400)::integer, greatest(7 - coalesce(p_banked_days, 0), 0))
  end
$$;

-- Po zapisie zamku: start, zamknięcie albo przestawienie zegara Poborcy (opis na górze pliku). SECURITY DEFINER, bo gracz
-- zapisuje zamek jako `authenticated`, a ta rola nie pisze `castle_tax`; zmienia tylko wiersz właściciela zapisanego
-- zamku (new.player_id, którego RLS i bump_revision nie pozwalają zmienić).
create function private.track_castle_tax()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_has boolean := exists (select 1 from private.castle_levels(new.data) b where b.kind = 47 and b.level >= 1);
  v_age smallint := private.castle_age(new.data);
  t public.castle_tax%rowtype;
  v_open integer;
begin
  select * into t from public.castle_tax c where c.player_id = new.player_id for update;
  if not found then
    if v_has then
      insert into public.castle_tax (player_id, since, age) values (new.player_id, now(), v_age);
    end if;
    return null;
  end if;
  if t.since is not null and (not v_has or v_age <> t.age) then
    v_open := private.tax_open_days(t.since, t.banked_days, now());
    t.banked_days := t.banked_days + v_open;
    t.banked_gold := t.banked_gold + v_open * private.tax_rate(t.age);
    t.since := null;
  end if;
  if v_has and t.since is null then
    t.since := now();
    t.age := v_age;
  end if;
  update public.castle_tax c set since = t.since, age = t.age, banked_days = t.banked_days,
    banked_gold = t.banked_gold, updated_at = now()
  where c.player_id = new.player_id
    and (c.since, c.age, c.banked_days, c.banked_gold) is distinct from (t.since, t.age, t.banked_days, t.banked_gold);
  return null;
end;
$$;

revoke all on function private.tax_rate(integer) from public, anon, authenticated;
revoke all on function private.tax_open_days(timestamptz, integer, timestamptz) from public, anon, authenticated;
revoke all on function private.track_castle_tax() from public, anon, authenticated;
grant execute on function private.tax_rate(integer) to service_role;
grant execute on function private.tax_open_days(timestamptz, integer, timestamptz) to service_role;

create trigger castles_tax
  after insert or update of data on public.castles
  for each row execute function private.track_castle_tax();

-- Stan własnej skrzyni (REST RPC z telefonu): złoto i doby do odebrania, stawka bieżącego okresu, sekundy do
-- następnej doby (null, gdy zegar stoi albo skrzynia pełna) i czas serwera. Bez wiersza (brak Poborcy) pusto.
create function public.tax_status()
returns table (
  gold integer,
  days integer,
  cap_days integer,
  rate integer,
  next_in_s integer,
  server_now timestamptz
)
language sql
stable
security invoker
set search_path = ''
as $$
  -- rachunek jak private.tax_rate i private.tax_open_days, wpisany wprost: rola `authenticated` nie ma dostępu
  -- do schematu private
  select t.banked_gold + o.open * (t.age + 1),
    t.banked_days + o.open,
    7,
    t.age + 1,
    case when t.since is null or t.banked_days + o.open >= 7 then null
      else (86400 - floor(extract(epoch from (now() - t.since)))::bigint % 86400)::integer end,
    now()
  from public.castle_tax t
  cross join lateral (select case when t.since is null or now() <= t.since then 0
    else least(floor(extract(epoch from (now() - t.since)) / 86400)::integer, greatest(7 - t.banked_days, 0))
    end as open) o
  where t.player_id = (select auth.uid())
$$;

comment on function public.tax_status() is
  'Skrzynia Poborcy podatkowego (#372): złoto i doby do odebrania według zegara serwera. Gracz widzi tylko swoją (RLS).';
revoke all on function public.tax_status() from public, anon, authenticated;
grant execute on function public.tax_status() to authenticated;

-- Odbiór skrzyni (Edge Function `tax_claim`, rola service_role; id gracza wyłącznie z tokenu): pełne doby zegarem
-- serwera w granicy 7 dób, zegar przesunięty o wszystkie pełne doby (reszta doby zostaje, doby ponad limit przepadają),
-- złoto do `castle_loot_pending` i do `castle_tax.paid`. Pusta skrzynia: `tax_empty`.
create function public.claim_tax(p_player uuid)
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
  v_gold integer;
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
  v_open := least(v_full, greatest(7 - t.banked_days, 0));
  v_gold := t.banked_gold + v_open * private.tax_rate(t.age);
  if v_gold <= 0 then
    raise exception 'tax_empty' using errcode = 'P0001';
  end if;
  update public.castle_tax c set banked_days = 0, banked_gold = 0,
    since = case when c.since is null then null else c.since + make_interval(days => v_full) end,
    paid = c.paid + v_gold, updated_at = v_at
  where c.player_id = p_player;
  perform private.add_loot_pending(p_player, array[0, 0, 0, v_gold]::bigint[]);
  return query select v_gold, t.banked_days + v_open, v_at;
end;
$$;

comment on function public.claim_tax(uuid) is
  'Odbiór skrzyni Poborcy podatkowego (#372, ADR 0090): złoto za pełne doby (najwyżej 7) do castle_loot_pending. Tylko dla service_role (Edge Function tax_claim).';
revoke all on function public.claim_tax(uuid) from public, anon, authenticated;
grant execute on function public.claim_tax(uuid) to service_role;

-- Zamki z Poborcą sprzed tej migracji nie istnieją (starszy klient nie zna budynku 47), więc tabela startuje pusta.

-- ---------------------------------------------------------------------------------------------
-- Budynek, technologia i pokrycie złota (najnowsze wersje z nowymi tablicami)
-- ---------------------------------------------------------------------------------------------

create or replace function private.build_cost(p_kind bigint, p_level bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_lv integer := least(greatest(p_level, 1), 20)::integer;
  v_base jsonb;
  v_percent bigint;
begin
  if p_kind = 5 then
    return array(select (e #>> '{}')::bigint from jsonb_array_elements(
      ('[[0, 0, 0, 0], [300, 200, 200, 0], [500, 350, 350, 0], [750, 550, 550, 0], [1000, 800, 800, 0], [1000, 1000, 1000, 0], [1300, 1100, 1100, 0], [1700, 1400, 1400, 0], [2200, 1800, 1800, 0], [2800, 2300, 2300, 0], [3500, 2900, 2900, 0], [4300, 3600, 3600, 0], [5300, 4400, 4400, 0], [6500, 5400, 5400, 0], [8000, 6600, 6600, 0], [9800, 8100, 8100, 0], [12000, 9900, 9900, 0], [14600, 12000, 12000, 0], [17700, 14600, 14600, 0], [21400, 17600, 17600, 0]]'::jsonb
        -> (v_lv - 1))) e);
  end if;
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 from generate_series(0, 3) i order by i);
end;
$$;

create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 20 then 0::bigint
    when p_kind = 5 then (array[0, 600, 3600, 14400, 43200, 50400, 64800, 86400, 108000, 144000, 172800, 201600, 230400, 259200, 302400, 302400, 302400, 302400, 302400, 302400])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] end * 1000
  end
$$;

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
  -- Warsztat oblężniczy (SIEGE_WORKSHOP = 46, #662, ADR 0088): najwyżej jeden, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 46) > 1 then
    return 'bad_building';
  end if;
  -- Poborca podatkowy (TAX_COLLECTOR = 47, #372, ADR 0090): najwyżej jeden, z placem budowy i ruiną; bez poziomów
  -- (poziom 0 albo 1, wyżej `building_over_manor` niżej)
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 47) > 1 then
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
        and b.level > case when b.kind in (23, 33, 45, 47) then 1 when b.kind = 21 then v_keep else v_manor end) then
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

create or replace function private.locked_new_building(p_old jsonb, p_new jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select exists (
    select 1
    from private.castle_levels(p_new) n
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28"}'::jsonb ->> n.kind::text) as tech) r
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
$$;

create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G10": [3, ["A12"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}'::jsonb
$$;

create or replace function private.ruler_gold_left(p_player uuid, p_generals jsonb, p_paid integer)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select 50 + 125
    -- Kupiecka (#107): dodatek do złota z fal PvE ponad PveWaves.REWARDS, tyle, ile naprawdę dał end_wave
    + coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(coalesce(a.loot[4], 0)) from public.attacks a
        where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player)), 0)
    -- sklep: oferta złota (kind 0, resource 3) i złoto z pakietu (kind 1, bundle[4]), #577
    + coalesce((select sum(case when c.kind = 1 then coalesce(c.bundle[4], 0)
          when c.resource = 3 then c.amount else 0 end) from public.shop_claims c
        where c.player_id = p_player and c.claimed_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(m.reward[4]) from public.mail_messages m
        where m.recipient_id = p_player and m.claimed_at >= private.castle_epoch(p_player)), 0)
    -- Poborca podatkowy (#372, ADR 0090): złoto wypłacone ze skrzyni przez claim_tax; reset zamku kasuje wiersz
    -- zamku razem z sumą, więc liczy się od nowa
    + coalesce((select t.paid from public.castle_tax t where t.player_id = p_player), 0)
    -- rekrutacja 50 tylko zwykłego generała: sklepowy jest opłacony ceną z odbioru (#599)
    - coalesce((select sum(case when private.general_is_shop(private.json_int(g -> 'kind', 0, private.general_max())::integer)
          then 0 else 50 end
          + case when private.json_int(g -> 'level', 1, 3) >= 2 then 80 else 0 end
          + case when private.json_int(g -> 'level', 1, 3) >= 3 then 150 else 0 end)
        from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
          then p_generals -> 'roster' else '[]'::jsonb end) g), 0)
    - 50 * coalesce(p_paid, 0)
    -- generał ze sklepu (#599): cena w złocie z odbioru oferty (kind 5) od początku liczenia
    - coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.claimed_at >= private.castle_epoch(p_player)), 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500 raz, stan zapisany przez wyzwalacz
    - 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    -- szybka bitwa (#260): QUICK_BATTLE_GOLD = 5 za każdy szybki atak (PvP i zamek-bot) i każdą szybką falę PvE
    -- od początku liczenia; po resecie zamku liczy się od nowa
    - 5 * (select count(*) from public.attacks a
        where a.attacker_id = p_player and a.quick and a.started_at >= private.castle_epoch(p_player))
    - 5 * (select count(*) from public.pve_wave_runs r
        where r.player_id = p_player and r.quick and r.started_at >= private.castle_epoch(p_player))
$$;

revoke all on function private.build_cost(bigint, bigint) from public, anon, authenticated;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;
revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;
revoke all on function private.locked_new_building(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.tech_tree() from public, anon, authenticated;
revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.castle_buildings_problem(jsonb) to service_role;
grant execute on function private.tech_tree() to service_role;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;
