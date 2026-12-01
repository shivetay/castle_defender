-- #107 (ADR 0047): doktryny zamku z technologii S5 Doktryna.
--
-- S5 Doktryna to zwykła technologia epoki III gałęzi Specjalne (wymaga S3, koszt i czas jak inne technologie epoki III;
-- nie należy do doktryn z poziomami z `*_doctrine_levels.sql`). Po jej zbadaniu zamek ma naraz jedną aktywną doktrynę
-- w `castles.data -> doctrine` (CastleDoctrine.Doctrine):
--   KNIGHTLY = 0, WALLS = 1, MERCHANT = 2, brak doktryny -1, DOCTRINE_TECH = "S5"
-- - Rycerska: konnica (klasa FAST) atakującego KNIGHTLY_SPEED_PERCENT = 120 szybkości i KNIGHTLY_DAMAGE_PERCENT = 120
--   obrażeń, razem z A7. Liczy ją bitwa (telefon i worker weryfikacji), serwer tylko podaje doktrynę atakującego;
-- - Murów: wał, palisada / mur kurtynowy, pomost strzelecki, baszta i strażnica obrońcy WALLS_HP_PERCENT = 115
--   wytrzymałości, razem z Gospodarzem grodu; brama bez premii. Bitwa bierze ją z kopii zamku obrońcy;
-- - Kupiecka: MERCHANT_LOOT_PERCENT = 115 łupu z każdego surowca tylko z ataku na gracza (po Łupieżcy, jak on)
--   i MERCHANT_GOLD_PERCENT = 110 złota z łupu z zamku-bota i z nagrody za falę PvE. Wszystko liczy serwer.
--   Złota nie produkuje żaden budynek, więc doktryna nie zmienia produkcji.
--
-- Wybór i zmiana (wyzwalacz `castles_check_doctrine`, przed `castles_resources` w kolejności nazw):
-- - doktryna z zapisu liczy się tylko przy zbadanym S5 (`private.castle_doctrine`), inaczej -1. Liczba spoza 0..2
--   albo zły typ to brak doktryny. Przy zbadanym S5 doktryny nie da się zdjąć (brak wraca do poprzedniej);
-- - pierwszy wybór jest darmowy i nie uruchamia blokady (`castles.doctrine_changed_at` dostaje chwilę wyboru);
-- - każda kolejna zmiana kosztuje CHANGE_GOLD = 100 złota z górnej granicy złota (`private.ruler_gold_left`, minus
--   kupione miejsca kolejki jak w `*_queue_slots.sql`) i liczy się w `castles.doctrine_paid`. Po płatnej zmianie
--   następna jest możliwa po CHANGE_COOLDOWN_H = 8 godzinach według zegara serwera. Zmiana bez pokrycia albo
--   w blokadzie wraca do poprzedniej doktryny (jak dawny perk władcy z `*_ruler_perk.sql`);
-- - opłata jest wydatkiem złota w bilansie zapisu (`check_castle_resources`) i zmniejsza budżet złota
--   (`ruler_gold_left`, `checked_generals`).
-- Obie kolumny zmienia tylko wyzwalacz: gracz ma uprawnienia do zapisu wyłącznie `save_version` i `data`.
-- Telefon czyta je w odpowiedzi na zapis zamku (CastleSync.SELECT_PUSH), żeby liczyć blokadę zegarem serwera.
--
-- Atak: `launch_attack` (PvP i zamek-bot przez `begin_bot_attack`) bierze doktrynę z zamku atakującego na serwerze,
-- zapisuje ją w `attacks.attacker_doctrine` i oddaje klientowi (`doctrine`), a `attack_replay` i job workera
-- (`claim_verification`) oddają tę samą doktrynę do powtórki i weryfikacji. Doktrynę obrońcy bitwa bierze z kopii jego
-- zamku (`castle_snapshot`). `end_attack` i `attack_loot` liczą Kupiecką w limicie łupu, a `end_wave` w nagrodzie
-- fali (PveWaves.REWARDS = [[100, 50, 100, 10], [150, 100, 150, 15], [200, 150, 200, 20], [300, 200, 300, 30], [500, 300, 500, 50]],
-- skarbiec zamku-bota GOLD_BASE = 20, GOLD_STEP = 10). Dodatek z fal wchodzi do budżetu złota z `pve_wave_runs.reward`.
--
-- Funkcje to najnowsze wersje z dopisaną doktryną: `private.tech_tree` z `*_buckler_swordsman.sql`,
-- `private.ruler_gold_left` z `*_mail.sql`, `private.checked_generals`, `public.attack_replay` z `*_ruler_perk.sql`,
-- `private.check_castle_resources` z `*_castle_push_speed.sql`, `public.launch_attack` i `public.begin_bot_attack`
-- z `*_army_losses.sql`, `public.end_attack` z `*_finish_failed_status.sql`, `private.attack_loot`
-- z `*_bot_verification.sql`, `private.claim_verification` z `*_abandoned_attack_verification.sql`
-- i `public.end_wave` z `*_pve_wave_results.sql`. Zmiana symulacji wymaga nowego packa weryfikacji (ADR 0008).
-- Migrację wgrywa się PRZED wydaniem klienta z #107. Nowe dane o graczu: numer doktryny w zapisie zamku, chwila
-- ostatniej zmiany i liczba płatnych zmian; kasują się z kontem (castles, attacks).
-- Liczby pilnuje test gry `tests/test_castle_doctrine.gd` (po znacznikach), drzewko
-- `tests/test_army_research_goods_sanity.gd`, a pgTAP `supabase/tests/database/castle_doctrine_test.sql`.
--
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]]}

-- ---------------------------------------------------------------------------------------------
-- Kolumny
-- ---------------------------------------------------------------------------------------------

alter table public.castles
  add column doctrine_changed_at timestamptz,
  add column doctrine_paid integer not null default 0 check (doctrine_paid >= 0);

comment on column public.castles.doctrine_changed_at is
  'Chwila ostatniego wyboru albo zmiany doktryny zamku (#107, ADR 0047), zegar serwera; null: doktryny jeszcze nie wybrano. Zmienia tylko wyzwalacz.';
comment on column public.castles.doctrine_paid is
  'Liczba płatnych zmian doktryny zamku (#107, po 100 złota) do budżetu złota. Zmienia tylko wyzwalacz.';

alter table public.attacks
  add column attacker_doctrine smallint check (attacker_doctrine between -1 and 2);

comment on column public.attacks.attacker_doctrine is
  'Doktryna zamku atakującego z zamku na serwerze w chwili zatwierdzenia planu (#107). Tylko dla serwera.';

-- ---------------------------------------------------------------------------------------------
-- Drzewko i doktryna z zapisu
-- ---------------------------------------------------------------------------------------------

-- Drzewko technologii: {kod: [epoka, [wymagane]]} (TechTree.TECHS), z S5 Doktryna (#107).
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]]}'::jsonb
$$;

-- Doktryna z danych zamku: 0..2 przy zbadanym S5, inaczej -1 (CastleDoctrine.from_save).
create function private.castle_doctrine(p_data jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select case when jsonb_typeof(p_data -> 'research' -> 'done') = 'array'
      and (p_data -> 'research' -> 'done') @> '["S5"]'::jsonb
    then coalesce(private.json_int(p_data -> 'doctrine', 0, 2), -1)
    else -1 end::smallint
$$;

revoke all on function private.tech_tree() from public, anon, authenticated;
revoke all on function private.castle_doctrine(jsonb) from public, anon, authenticated;
-- jak w `*_buckler_swordsman.sql`: drzewko czyta też begin_attack (service_role)
grant execute on function private.tech_tree() to service_role;
-- doktrynę czytają launch_attack i end_wave (service_role)
grant execute on function private.castle_doctrine(jsonb) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Budżet złota
-- ---------------------------------------------------------------------------------------------

-- Złoto, które gracz mógł jeszcze wydać (jak w `*_mail.sql`), z dodatkiem Kupieckiej z fal PvE i płatnymi zmianami
-- doktryny. Złoto z łupu (PvP i boty, z Kupiecką) jest już w `attacks.loot`. W wyzwalaczu zapisu tabela ma jeszcze
-- liczbę zmian sprzed zapisu; zmianę z tego zapisu łapie bilans (`check_castle_resources`).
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
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'), 0)
    + coalesce((select sum(coalesce(a.loot[4], 0)) from public.attacks a
        where a.attacker_id = p_player and a.status = 'finished'), 0)
    + coalesce((select sum(c.amount) from public.shop_claims c
        where c.player_id = p_player and c.resource = 3), 0)
    + coalesce((select sum(m.reward[4]) from public.mail_messages m
        where m.recipient_id = p_player and m.claimed_at is not null), 0)
    - coalesce((select sum(50
          + case when private.json_int(g -> 'level', 1, 3) >= 2 then 80 else 0 end
          + case when private.json_int(g -> 'level', 1, 3) >= 3 then 150 else 0 end)
        from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
          then p_generals -> 'roster' else '[]'::jsonb end) g), 0)
    - 50 * coalesce(p_paid, 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
$$;

revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;

-- Generałowie (jak w `*_ruler_perk.sql`) z płatnymi zmianami doktryny i dodatkiem Kupieckiej w złocie. Reszta bez zmian.
create or replace function private.checked_generals(p_player uuid, p_generals jsonb)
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
  where a.attacker_id = p_player and a.status = 'finished';
  v_gold := v_gold + 50 + 125;
  -- płatne zmiany perka władcy (#32) zużyły już złoto z tej samej górnej granicy
  v_spent := 50 * coalesce((select c.ruler_perk_paid from public.castles c where c.player_id = p_player), 0)
    -- płatne zmiany doktryny (#107) i dodatek Kupieckiej z fal PvE: ta sama górna granica co ruler_gold_left
    + 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    - coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'), 0);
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
    v_kind := private.json_int(e -> 'kind', 0, 2)::integer;
    if v_kind is null or v_kind = any (v_seen) then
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
    v_perk := case when v_level >= 3 then coalesce(private.json_int(e -> 'perk', 0, 1), -1)::integer else -1 end;
    v_spent := v_spent + v_cost;
    v_seen := v_seen || v_kind;
    v_out := v_out || jsonb_build_array(jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp,
      'perk', v_perk));
  end loop;

  v_attack := private.json_int(p_generals -> 'attack', 0, 2)::integer;
  if v_attack is null or not (v_attack = any (v_seen)) then
    v_attack := -1;
  end if;
  return jsonb_build_object('roster', v_out, 'attack', v_attack, 'pvp_gold',
    least(coalesce(private.json_int(p_generals -> 'pvp_gold', 0, 10000000), 0), greatest(0, v_pvp_gold - v_pvp_spent)));
end;
$$;

revoke all on function private.checked_generals(uuid, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Wybór i zmiana doktryny przy zapisie zamku
-- ---------------------------------------------------------------------------------------------

-- Przed zapisem zamku: doktryna tylko przy zbadanym S5, pierwszy wybór darmowy, każda zmiana za 100 złota z pokryciem
-- i poza blokadą 8 h. SECURITY DEFINER, bo gracz zapisuje jako `authenticated` i nie czyta wszystkich kolumn
-- `attacks`; dotyczy tylko właściciela zapisywanego zamku (new.player_id).
create function private.check_castle_doctrine()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_new smallint := private.castle_doctrine(new.data);
  v_old smallint := -1;
  v_at timestamptz;
  v_paid integer := 0;
begin
  if tg_op = 'UPDATE' then
    v_old := private.castle_doctrine(old.data);
    v_at := old.doctrine_changed_at;
    v_paid := old.doctrine_paid;
  end if;
  -- przy zbadanym S5 doktryny nie da się zdjąć (inaczej druga zmiana przez brak byłaby darmowa)
  if v_new = -1 and v_old <> -1 and private.castle_doctrine(jsonb_set(new.data, '{doctrine}', to_jsonb(v_old))) = v_old then
    v_new := v_old;
  end if;
  if v_new <> -1 and v_new <> v_old then
    if v_at is null then
      -- pierwszy wybór: darmowy i bez blokady
      new.doctrine_changed_at := now();
    elsif v_paid > 0 and v_at > now() - interval '8 hours' then
      -- CHANGE_COOLDOWN_H = 8 po płatnej zmianie
      v_new := v_old;
    elsif private.ruler_gold_left(new.player_id, new.data -> 'generals', new.ruler_perk_paid)
        - private.queue_slots_gold(private.queue_extra_slots(new.data)) >= 100 then
      -- CHANGE_GOLD = 100 z pokryciem w budżecie złota
      new.doctrine_paid := v_paid + 1;
      new.doctrine_changed_at := now();
    else
      v_new := v_old;
    end if;
  end if;
  -- zawsze zapisujemy doktrynę, którą przyjął serwer (także cofniętą albo bez S5)
  if new.data ? 'doctrine' or v_new <> -1 then
    new.data := jsonb_set(new.data, '{doctrine}', to_jsonb(v_new));
  end if;
  return new;
end;
$$;

revoke all on function private.check_castle_doctrine() from public, anon, authenticated;

create trigger castles_check_doctrine
  before insert or update of data on public.castles
  for each row execute function private.check_castle_doctrine();

-- Bilans zapisu (jak w `*_castle_push_speed.sql`) z opłatą za zmianę doktryny jako wydatkiem złota. Wyzwalacz
-- `castles_check_doctrine` biegnie przed `castles_resources` (kolejność nazw), więc `new.doctrine_paid` jest już
-- policzone. Zmiana bez odjętych 100 zł daje `economy_too_fast`, a odjęte złoto bez przyjętej zmiany
-- `economy_hidden`: zapis z błędną opłatą wraca z PT422, a telefon przywraca zamek z serwera.
create or replace function private.check_castle_resources()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_pending bigint[];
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
  v_cap bigint;
  v_spend numeric;
  v_tol numeric;
  v_slack numeric;
  v_hide_tol numeric;
  v_base numeric;
  v_out_credit numeric[] := array[0, 0, 0, 0];
  v_out_hide bigint[] := array[0, 0, 0, 0];
  v_has_old boolean := false;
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
  v_problem := private.castle_economy_problem(new.player_id, new.data, new.ruler_perk_paid);
  if v_problem in ('bad_economy', 'over_capacity') then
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
        select extract(epoch from now() - p.created_at) * 1000 + 6 * 3600 * 1000 into v_elapsed
        from public.players p where p.id = new.player_id;
        v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
      else
        v_has_old := true;
        v_old := old.data;
        v_elapsed := greatest(extract(epoch from now() - old.updated_at) * 1000, 0);
      end if;
      v_prod := private.production_max(v_old, new.data);
      v_use := private.consumption_max(v_old, new.data);
      -- bez zmiany siatki i kolejki budowy wydatek i zwrot budowy są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data, array['grid', 'queue'])) then
        select f.spend, f.refund into v_build_spend, v_build_refund from private.build_flow(v_old, new.data) f;
      end if;
      -- bez zmiany badań, wojska, obrony, zwiadu i generałów pozostałe wydatki są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data,
          array['research', 'recruitment', 'defense', 'scout', 'generals'])) then
        v_other := private.other_spend(v_old, new.data);
      end if;
      v_cap := private.castle_capacity(new.data);
      for i in 1 .. 4 loop
        v_spend := v_build_spend[i] + v_other[i] + case when i = 4 and tg_op = 'UPDATE'
          then 50 * greatest(new.ruler_perk_paid - old.ruler_perk_paid, 0)
            -- zmiana doktryny (#107) przyjęta w tym zapisie przez castles_check_doctrine
            + 100 * greatest(new.doctrine_paid - old.doctrine_paid, 0) else 0 end;
        -- przyrost: TOLERANCE = 5 minut produkcji plus ROUND_SLACK = 2 łącznie
        v_tol := v_prod[i] * 5 * 60 * 1000 / 3600000.0 + 2;
        v_slack := v_credit[i] + v_prod[i] * v_elapsed / 3600000.0 + v_build_refund[i]
          - (v_new_amounts[i] - v_old_amounts[i]) - v_spend;
        if v_slack < -v_tol then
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
            + v_new_amounts[i] - (v_base - v_spend - v_use[i] * v_elapsed / 3600000.0);
          if v_slack < -v_hide_tol then
            raise exception 'economy_hidden' using errcode = 'PT422';
          end if;
          v_out_hide[i] := ceil(least(v_slack, 0))::bigint;
        end if;
      end loop;
      new.economy_credit := v_out_credit;
      new.hide_credit := v_out_hide;
    end if;
  end if;

  if new.data ? 'economy' then
    delete from public.castle_loot_pending l where l.player_id = new.player_id returning l.amounts into v_pending;
    if v_pending is not null then
      v_before := new.data -> 'economy' -> 'amounts';
      v_after := private.amounts_with_delta(new.data, v_pending);
      new.data := jsonb_set(new.data, '{economy,amounts}', v_after);
      for i in 0 .. 3 loop
        v_applied[i + 1] := ((v_after ->> i)::numeric - (v_before ->> i)::numeric)::integer;
      end loop;
    end if;
    v_problem := private.castle_economy_problem(new.player_id, new.data, new.ruler_perk_paid);
    if v_problem is not null then
      raise exception '%', v_problem using errcode = 'PT422';
    end if;
  end if;
  new.loot_applied := v_applied;
  return new;
end;
$$;

revoke all on function private.check_castle_resources() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Atak: doktryna atakującego przy zatwierdzeniu planu, powtórka i weryfikacja
-- ---------------------------------------------------------------------------------------------

drop function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer);
drop function public.launch_attack(uuid, uuid, jsonb, integer, integer);

-- Zatwierdzenie planu (jak w `*_army_losses.sql`) z doktryną zamku atakującego (#107) w `attacks.attacker_doctrine`
-- i w odpowiedzi (`doctrine`). Typ wyniku się zmienia, więc obie funkcje powstają od nowa; Edge Functions sprzed #107
-- wołają je tak samo i nową kolumnę pomijają.
create function public.launch_attack(p_attacker uuid, p_attack uuid, p_plan jsonb, p_general integer,
  p_sim_version integer default null)
returns table (
  castle jsonb,
  defense jsonb,
  plan jsonb,
  techs text[],
  general jsonb,
  ruler_perk smallint,
  server_losses boolean,
  doctrine smallint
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
  if p_general is not null and (p_general < 0 or p_general > 2) then
    raise exception 'bad_general' using errcode = 'P0001';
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
      attacker_doctrine = a.attacker_doctrine, sim_version = a.sim_version,
      -- #427 (ADR 0019): straty tego ataku odejmie serwer (telefon dostaje to w odpowiedzi)
      server_losses = private.army_losses_on(a.defender_id, a.sim_version)
    where t.id = a.id;
    a.server_losses := private.army_losses_on(a.defender_id, a.sim_version);
  end if;
  return query select a.castle_snapshot - 'scout', a.defense_snapshot, a.orders,
    coalesce(a.attacker_techs, '{}'), a.attacker_general, coalesce(a.attacker_ruler_perk, -1::smallint),
    a.server_losses, coalesce(a.attacker_doctrine, -1::smallint);
end;
$$;

create function public.begin_bot_attack(p_attacker uuid, p_bot smallint, p_army jsonb, p_battle_seed bigint,
  p_plan jsonb, p_general integer, p_sim_version integer)
returns table (
  attack_id uuid,
  map_seed bigint,
  battle_seed bigint,
  plan jsonb,
  techs text[],
  general jsonb,
  ruler_perk smallint,
  server_losses boolean,
  doctrine smallint
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_id uuid;
  v_seed bigint;
  v_battle bigint;
begin
  if p_bot is null then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  select b.attack_id, b.map_seed, b.battle_seed into v_id, v_seed, v_battle
  from public.begin_attack(p_attacker, null, p_bot, p_army, p_battle_seed) b;
  return query select v_id, v_seed, v_battle, l.plan, l.techs, l.general, l.ruler_perk, l.server_losses,
    l.doctrine
  from public.launch_attack(p_attacker, v_id, p_plan, p_general, p_sim_version) l;
end;
$$;

comment on function public.launch_attack(uuid, uuid, jsonb, integer, integer) is
  'Zatwierdzenie planu ataku (#28): pełne kopie zamku i obrony obrońcy z chwili startu (przy zamku-bocie puste, #413); zapisuje plan, badania, generała ataku, perk władcy (#29, #31, #32), doktrynę zamku (#107), wersję symulacji dla weryfikacji (#284, unsupported_version bez packa) i czy straty armii odejmie serwer (#427). Tylko dla service_role (Edge Functions launch_attack i start_attack).';
revoke all on function public.launch_attack(uuid, uuid, jsonb, integer, integer) from public, anon, authenticated;
grant execute on function public.launch_attack(uuid, uuid, jsonb, integer, integer) to service_role;
comment on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer) is
  'Start ataku na zamek-bota z zatwierdzonym planem (#413, ADR 0016): begin_attack i launch_attack w jednej transakcji; zwraca seedy oraz plan, badania, generała, perk, server_losses (#427) i doktrynę (#107) z serwera do bitwy i weryfikacji. Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer)
  from public, anon, authenticated;
grant execute on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer)
  to service_role;

drop function public.attack_replay(uuid, uuid);

-- Powtórka obrony (jak w `*_ruler_perk.sql`) z doktryną zamku atakującego (#107). Doktryna obrońcy jest w kopii
-- jego zamku (`castle_snapshot -> doctrine`, sprawdzona przy zapisie).
create function public.attack_replay(p_player uuid, p_attack uuid)
returns table (
  map_seed bigint,
  battle_seed bigint,
  castle jsonb,
  defense jsonb,
  army jsonb,
  plan jsonb,
  techs text[],
  general jsonb,
  ruler_perk smallint,
  doctrine smallint,
  result jsonb,
  loot integer[],
  finished_at timestamptz
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  a public.attacks%rowtype;
begin
  select * into a from public.attacks t
  where t.id = p_attack and t.defender_id = p_player and t.status = 'finished';
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;
  if a.attacker_techs is null or a.castle_snapshot is null or a.defense_snapshot is null then
    raise exception 'replay_missing' using errcode = 'P0001';
  end if;
  return query select a.map_seed, a.battle_seed, a.castle_snapshot - 'scout', a.defense_snapshot,
    a.attacker_army, a.orders, a.attacker_techs, a.attacker_general, coalesce(a.attacker_ruler_perk, -1::smallint),
    coalesce(a.attacker_doctrine, -1::smallint), a.result, a.loot, a.finished_at;
end;
$$;

comment on function public.attack_replay(uuid, uuid) is
  'Dane do powtórki zakończonej obrony (#29): kopie z chwili startu, armia, plan, badania, generał (#31), perk władcy (#32) i doktryna zamku (#107) atakującego. Tylko obrońca; tylko dla service_role (Edge Function attack_replay).';
revoke all on function public.attack_replay(uuid, uuid) from public, anon, authenticated;
grant execute on function public.attack_replay(uuid, uuid) to service_role;

-- Koniec ataku (jak w `*_finish_failed_status.sql`) z Kupiecką w limicie łupu. Reszta bez zmian.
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
  v_stash bigint;
  v_cap bigint;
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
    -- PROTECTED_PERCENT = 50, LOOT_PERCENT = 20; dzielenie całkowite jak BattleResult.compute_loot
    v_cap := v_stash * (100 - 50) / 100 * 20 / 100 * v_loot_pct / 100;
    -- Łupieżca (#32): LOOTER_LOOT_PERCENT = 115 tylko przy ataku na gracza, z perkiem zapisanym przy
    -- zatwierdzeniu planu (attacks.attacker_ruler_perk); dzielenie całkowite jak RulerPerks.pvp_loot
    if a.defender_id is not null and a.attacker_ruler_perk = 1 then
      v_cap := v_cap * 115 / 100;
    end if;
    -- Kupiecka (#107): MERCHANT_LOOT_PERCENT z ataku na gracza (po Łupieżcy) i MERCHANT_GOLD_PERCENT złota z zamku-bota,
    -- z doktryną zapisaną przy zatwierdzeniu planu (attacks.attacker_doctrine); dzielenie całkowite jak CastleDoctrine
    if a.attacker_doctrine = 2 and a.defender_id is not null then
      v_cap := v_cap * 115 / 100;
    elsif a.attacker_doctrine = 2 and i = 3 then
      v_cap := v_cap * 110 / 100;
    end if;
    if x > v_cap then
      raise exception 'loot_too_high' using errcode = 'P0001';
    end if;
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

comment on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) is
  'Koniec ataku (#25): wynik i łup w limitach (zapasy obrońcy albo skarbiec zamku-bota, capacity ocalałych, Łupieżca #32, Kupiecka #107). Atak na gracza (verification_mode) i na zamek-bota z sim_version (bot_verification_mode, #413) idzie do weryfikacji (#284): w trybie shadow skutki od razu i porównanie przez worker, w enforce status verifying bez łupu, rankingu, tarczy, ruin, punktów PvE i postępu kampanii, które da wynik workera; po nieudanej weryfikacji (3 próby) ponowienie zwraca status failed bez łupu (#417). Łup przez castle_loot_pending (#274, #282); ponowienie zwraca zapisany wynik. Tylko dla service_role (Edge Function finish_attack).';
revoke all on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) to service_role;

-- Łup z wyniku workera (jak w `*_bot_verification.sql`) z Kupiecką, w tej samej kolejności co telefon
-- (BattleResult: skarbiec, procent, powtórka, Łupieżca, Kupiecka, capacity).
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
    v_loot[i + 1] := v_stash * (100 - 50) / 100 * 20 / 100 * v_pct / 100;
    if v_repeat then
      v_loot[i + 1] := v_loot[i + 1] * 50 / 100;
    end if;
    -- Łupieżca (#32) tylko przy ataku na gracza
    if a.defender_id is not null and a.attacker_ruler_perk = 1 then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    end if;
    -- Kupiecka (#107): jak w end_attack
    if a.attacker_doctrine = 2 and a.defender_id is not null then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    elsif a.attacker_doctrine = 2 and i = 3 then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    v_total := v_total + v_loot[i + 1];
  end loop;
  for i in 0 .. jsonb_array_length(a.attacker_army) - 1 loop
    v_squad := a.attacker_army -> i;
    v_alive := least(greatest(coalesce(private.json_int(p_survivors -> i, 0, 2147483647), 0), 0),
      coalesce(private.json_int(v_squad -> 1, 0, 10), 0));
    v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
  end loop;
  if v_total > v_capacity then
    for i in 1 .. 4 loop
      v_loot[i] := v_loot[i] * v_capacity / v_total;
    end loop;
  end if;
  return v_loot::integer[];
end;
$$;

revoke all on function private.attack_loot(public.attacks, boolean, bigint, jsonb) from public, anon, authenticated;

-- Job workera (jak w `*_abandoned_attack_verification.sql`) z doktryną atakującego (#107): worker liczy bitwę
-- tą samą drogą co telefon (BattleReplay, BotBattle.from_start).
create or replace function private.claim_verification(p_worker text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  q private.attack_verifications%rowtype;
  a public.attacks%rowtype;
begin
  if p_worker is null or p_worker !~ '^[A-Za-z0-9_.-]{1,64}$' then
    raise exception 'bad_worker' using errcode = 'P0001';
  end if;

  -- #425: wygasłe ataki w toku (jak w begin_attack); te z planem trafiają przy tym do kolejki
  update public.attacks t set status = 'abandoned'
  where t.status = 'started' and t.started_at < now() - interval '10 minutes';

  with dead as (
    select v.attack_id from private.attack_verifications v
    where v.attempts >= 3 and v.leased_until <= now()
    for update skip locked
  ), gone as (
    delete from private.attack_verifications v using dead where v.attack_id = dead.attack_id
    returning v.attack_id
  )
  update public.attacks t set verification = 'failed', verified_at = now()
  from gone where t.id = gone.attack_id and t.verification = 'pending';

  -- #413 (ADR 0016): najpierw PvP (w enforce atak blokuje cel), potem zamki-boty; w każdej grupie FIFO
  select v.* into q from private.attack_verifications v
  join public.attacks t on t.id = v.attack_id
  where v.attempts < 3 and (v.leased_until is null or v.leased_until <= now()) and v.not_before <= now()
  order by (t.defender_id is null), v.created_at, v.attack_id
  limit 1
  for update of v skip locked;
  if not found then
    return null;
  end if;

  update private.attack_verifications v set
    attempts = v.attempts + 1,
    leased_until = now() + interval '5 minutes',
    leased_by = p_worker,
    -- poprzedni lease wygasł bez wyniku (timeout, crash albo błąd Godota po stronie workera)
    last_error = case when v.attempts > 0 then 'lease_expired' else v.last_error end
  where v.attack_id = q.attack_id;

  select * into a from public.attacks t where t.id = q.attack_id;
  return jsonb_build_object(
    'attack_id', a.id, 'id', a.id, 'sim_version', a.sim_version, 'bot_idx', a.bot_idx,
    'map_seed', a.map_seed, 'battle_seed', a.battle_seed,
    'castle', coalesce(a.castle_snapshot - 'scout', '{}'::jsonb), 'defense', coalesce(a.defense_snapshot, '{}'::jsonb),
    'army', a.attacker_army, 'plan', a.orders, 'techs', to_jsonb(coalesce(a.attacker_techs, '{}')),
    'general', a.attacker_general, 'ruler_perk', coalesce(a.attacker_ruler_perk, -1::smallint),
    'doctrine', coalesce(a.attacker_doctrine, -1::smallint));
end;
$$;

comment on function private.claim_verification(text) is
  'Worker weryfikacji (#284, #413, #425): porzuca wygasłe ataki w toku, potem bierze jeden job z kolejki, najpierw PvP, potem zamki-boty (SKIP LOCKED, lease 5 min, max 3 próby); job niesie też doktrynę atakującego (#107). Tylko dla roli verifier.';

-- ---------------------------------------------------------------------------------------------
-- Fale PvE: złoto z Kupiecką
-- ---------------------------------------------------------------------------------------------

-- Koniec fali (jak w `*_pve_wave_results.sql`) z Kupiecką: +10% złota z nagrody. Dodatek wlicza się do budżetu złota
-- (`ruler_gold_left`) z `pve_wave_runs.reward`.
create or replace function public.end_wave(p_player uuid, p_run uuid, p_won boolean)
returns table (
  status text,
  wave smallint,
  reward integer[]
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r public.pve_wave_runs%rowtype;
  v_reward integer[] := array[0, 0, 0, 0];
begin
  -- blokada gracza przed falą: ta sama kolejność co w begin_wave
  perform 1 from public.players p where p.id = p_player for update;
  select * into r from public.pve_wave_runs t
  where t.id = p_run and t.player_id = p_player
  for update;
  if not found then
    raise exception 'wave_not_found' using errcode = 'P0001';
  end if;
  -- ponowienie po błędzie sieci: zapisany wynik
  if r.status <> 'started' then
    return query select r.status, r.wave, r.reward;
    return;
  end if;
  -- WAVE_DEADLINE_S = 600
  if now() - r.started_at > interval '600 seconds' then
    update public.pve_wave_runs t set status = 'abandoned', finished_at = now() where t.id = r.id;
    return query select 'abandoned'::text, r.wave, null::integer[];
    return;
  end if;
  if p_won is null then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;
  if p_won then
    -- WAVE_MIN_S = 5
    if now() - r.started_at < interval '5 seconds' then
      raise exception 'wave_too_fast' using errcode = 'P0001';
    end if;
    -- fala poniżej postępu (nagrodzona w międzyczasie) wygrywa bez nagrody
    if r.wave >= private.pve_progress(p_player) then
      v_reward := private.pve_wave_reward(r.wave);
      -- Kupiecka (#107): MERCHANT_GOLD_PERCENT złota z nagrody, z doktryną z zamku na serwerze w chwili końca fali
      if private.castle_doctrine((select c.data from public.castles c where c.player_id = p_player)) = 2 then
        v_reward[4] := v_reward[4] * 110 / 100;
      end if;
      perform private.add_loot_pending(p_player, v_reward::bigint[]);
    end if;
  end if;
  update public.pve_wave_runs t
  set status = case when p_won then 'won' else 'lost' end, reward = v_reward, finished_at = now()
  where t.id = r.id;
  return query select case when p_won then 'won' else 'lost' end::text, r.wave, v_reward;
end;
$$;

comment on function public.end_wave(uuid, uuid, boolean) is
  'Koniec fali PvE (#288): nagroda za wygraną falę raz na konto (z Kupiecką +10% złota, #107), do castle_loot_pending; ponowienie zwraca zapisany wynik.';
revoke all on function public.end_wave(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.end_wave(uuid, uuid, boolean) to service_role;
