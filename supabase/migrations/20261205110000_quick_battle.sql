-- Szybka bitwa za złoto (#260, ADR 0082 „Szybka bitwa za złoto”).
--
-- Gracz może zapłacić złotem, żeby nie oglądać bitwy: telefon liczy tę samą deterministyczną symulację do końca
-- bez rysowania i od razu wysyła wynik. Dotyczy ataku na gracza (PvP), wyprawy na zamek-bota i fali PvE. Koszt to
-- QUICK_BATTLE_GOLD = 5 złota za bitwę (TYMCZASOWE, BattleConfig.QUICK_BATTLE_GOLD), taki sam dla każdej z nich.
-- Telefon odejmuje złoto u siebie przy potwierdzeniu, a serwer liczy je jako znany wydatek w górnej granicy złota,
-- więc zmieniony klient nie dostanie pominięcia bitwy za darmo.
--
-- - Kolumny `public.attacks.quick` i `public.pve_wave_runs.quick` (domyślnie false). Pisze je tylko serwer:
--   gracz nie ma UPDATE na `attacks` ani żadnego uprawnienia do `pve_wave_runs`, a kolumny nie wchodzą do grantu
--   SELECT gracza na `attacks` (klient ich nie potrzebuje).
-- - `public.mark_quick_attack(p_attacker, p_attack)` i `public.mark_quick_wave(p_player, p_run)`: tylko dla
--   service_role (Edge Functions `finish_attack` i `pve_wave` z `"quick": true`, przed `end_attack`/`end_wave`).
--   Oznaczają własną bitwę w toku; własna już zakończona zostaje bez zmian (ponowienie żądania), cudza albo nieznana
--   to `attack_not_found` / `wave_not_found`.
-- - `private.ruler_gold_left` (najnowsza wersja z `*_ruler_perks_age_three.sql`) odejmuje 5 złota za każdy szybki
--   atak i każdą szybką falę od początku liczenia (`private.castle_epoch`, chwila resetu zamku). Reset zaczyna
--   liczenie od nowa, więc szybkie bitwy sprzed resetu nie obniżają granicy nowego zamku.
-- - Reguła czasu w `private.submit_verification` (najnowsza wersja z `*_abandoned_attack_verification.sql`): wynik
--   ataku bez szybkiej bitwy, który przyszedł szybciej niż oglądanie w najwyższym tempie ×4, nie jest honorowany.
--   TICK_HZ = 30, tempo ×4, więc bitwa trwa co najmniej `ticks / 120` sekund od zatwierdzenia planu (`launched_at`:
--   PvP w `launch_attack`, zamek-bot w `begin_bot_attack`), z zapasem 3 sekund. Za szybki wynik kończy job jako
--   `failed` bez skutków (jak 3 nieudane próby workera), a funkcja zwraca `too_fast`. W trybie enforce gracz dostaje
--   wtedy `failed` z `end_attack` i `attack_status`; w trybie shadow skutki weszły już z wyniku telefonu, a `failed`
--   służy tylko obserwacji. Porzucony atak (bez `finished_at`) i szybka bitwa reguły nie mają; uczciwy klient,
--   który ogląda w tempie ×1, ×2 albo ×4, zawsze ją spełnia.
--
-- Nowe dane o graczu: znacznik szybkiej bitwy przy ataku i fali; kasuje się z kontem razem z wierszem (cascade)
-- i podlega retencji ataków i fal jak reszta wiersza.

-- ---------------------------------------------------------------------------------------------
-- Kolumny
-- ---------------------------------------------------------------------------------------------

alter table public.attacks add column quick boolean not null default false;
comment on column public.attacks.quick is
  'Szybka bitwa za złoto (#260, ADR 0082): wynik bez oglądania, QUICK_BATTLE_GOLD = 5 złota w ruler_gold_left. Pisze tylko serwer (mark_quick_attack).';

alter table public.pve_wave_runs add column quick boolean not null default false;
comment on column public.pve_wave_runs.quick is
  'Szybka fala za złoto (#260, ADR 0082): QUICK_BATTLE_GOLD = 5 złota w ruler_gold_left. Pisze tylko serwer (mark_quick_wave).';

-- ---------------------------------------------------------------------------------------------
-- Oznaczenie szybkiej bitwy (Edge Functions, rola service_role; id gracza wyłącznie z tokenu)
-- ---------------------------------------------------------------------------------------------

create function public.mark_quick_attack(p_attacker uuid, p_attack uuid)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_status text;
begin
  -- kolejność blokad jak w end_attack: najpierw atak
  select t.status into v_status from public.attacks t
  where t.id = p_attack and t.attacker_id = p_attacker
  for update;
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;
  -- ponowienie po zakończeniu (albo porzuceniu) nic nie zmienia: wynik już przyjęty z tym, co wtedy wiedział serwer
  if v_status = 'started' then
    update public.attacks t set quick = true where t.id = p_attack;
  end if;
end;
$$;

comment on function public.mark_quick_attack(uuid, uuid) is
  'Szybka bitwa za złoto (#260, ADR 0082): oznacza własny atak w toku; zakończony bez zmian, cudzy albo nieznany attack_not_found. Tylko dla service_role (Edge Function finish_attack).';

create function public.mark_quick_wave(p_player uuid, p_run uuid)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_status text;
begin
  -- kolejność blokad jak w end_wave: najpierw gracz, potem fala
  perform 1 from public.players p where p.id = p_player for update;
  select r.status into v_status from public.pve_wave_runs r
  where r.id = p_run and r.player_id = p_player
  for update;
  if not found then
    raise exception 'wave_not_found' using errcode = 'P0001';
  end if;
  if v_status = 'started' then
    update public.pve_wave_runs r set quick = true where r.id = p_run;
  end if;
end;
$$;

comment on function public.mark_quick_wave(uuid, uuid) is
  'Szybka fala za złoto (#260, ADR 0082): oznacza własną falę w toku; zakończona bez zmian, cudza albo nieznana wave_not_found. Tylko dla service_role (Edge Function pve_wave).';

revoke all on function public.mark_quick_attack(uuid, uuid) from public, anon, authenticated;
revoke all on function public.mark_quick_wave(uuid, uuid) from public, anon, authenticated;
grant execute on function public.mark_quick_attack(uuid, uuid) to service_role;
grant execute on function public.mark_quick_wave(uuid, uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Górna granica złota (jak w `*_ruler_perks_age_three.sql`) z opłaconymi szybkimi bitwami
-- ---------------------------------------------------------------------------------------------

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
    - coalesce((select sum(50
          + case when private.json_int(g -> 'level', 1, 3) >= 2 then 80 else 0 end
          + case when private.json_int(g -> 'level', 1, 3) >= 3 then 150 else 0 end)
        from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
          then p_generals -> 'roster' else '[]'::jsonb end) g), 0)
    - 50 * coalesce(p_paid, 0)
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

revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Wynik workera (jak w `*_abandoned_attack_verification.sql`) z regułą czasu bitwy
-- ---------------------------------------------------------------------------------------------

create or replace function private.submit_verification(p_attack uuid, p_result jsonb)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  a public.attacks%rowtype;
  c jsonb;
  v jsonb;
  v_status text;
begin
  -- kolejność blokad jak w end_attack: najpierw atak, potem kolejka
  select * into a from public.attacks t where t.id = p_attack for update;
  if not found or a.verification is distinct from 'pending' then
    raise exception 'not_pending' using errcode = 'P0001';
  end if;
  perform 1 from private.attack_verifications v
  where v.attack_id = p_attack and v.leased_until > now()
  for update;
  if not found then
    raise exception 'lease_expired' using errcode = 'P0001';
  end if;

  v := private.checked_verified_result(a, p_result);
  if v is null then
    update private.attack_verifications q set last_error = 'bad_result', leased_until = now()
    where q.attack_id = p_attack;
    return 'rejected';
  end if;

  -- #260 (ADR 0082): bez szybkiej bitwy wynik nie przychodzi szybciej niż oglądanie w tempie ×4 od zatwierdzenia
  -- planu. TICK_HZ = 30, tempo ×4: ticks / 120 sekund, zapas 3 sekund. Za szybki wynik: job `failed` bez skutków,
  -- jak po 3 nieudanych próbach (end_attack i attack_status zwracają wtedy `failed`). Porzucony atak nie ma
  -- `finished_at`, więc reguła go nie dotyczy.
  if not a.quick and a.status = 'finished' and a.launched_at is not null and a.finished_at is not null
      and a.finished_at < a.launched_at + make_interval(secs => (v ->> 'ticks')::bigint / 120.0) - interval '3 seconds' then
    -- szczegóły tylko do logu serwera, bez identyfikatorów graczy
    raise log 'attack_too_fast ticks=% need_s=% took_s=%', v ->> 'ticks',
      round((v ->> 'ticks')::numeric / 120.0, 1), round(extract(epoch from a.finished_at - a.launched_at), 1);
    update public.attacks t set verification = 'failed', verified_at = now() where t.id = p_attack;
    delete from private.attack_verifications q where q.attack_id = p_attack;
    return 'too_fast';
  end if;

  c := a.claimed_result;
  v_status := case
    -- #425: porzucony atak nie ma wyniku z telefonu, więc nie ma z czym się nie zgadzać
    when c is null and a.status = 'abandoned' then 'verified'
    when c is null then 'mismatch'
    -- ocaleli decydują o capacity łupu, więc też muszą się zgadzać
    when c -> 'won' = v -> 'won' and c -> 'percent' = v -> 'percent' and c -> 'stars' = v -> 'stars'
      and c -> 'survivors' is not distinct from v -> 'survivors'
      and (c -> 'destroyed_ids' is null
        or to_jsonb(array(select (x.value #>> '{}')::integer from jsonb_array_elements(c -> 'destroyed_ids') as x
          order by 1)) = v -> 'destroyed_ids')
      then 'verified'
    else 'mismatch'
  end;

  update public.attacks t set verified_result = v, verification = v_status, verified_at = now()
  where t.id = p_attack;
  delete from private.attack_verifications q where q.attack_id = p_attack;
  -- tryb enforce i porzucony atak: skutki dopiero teraz; w trybie shadow już weszły w end_attack i to nic nie robi
  perform private.apply_attack_outcome(p_attack);
  return v_status;
end;
$$;

comment on function private.submit_verification(uuid, jsonb) is
  'Worker weryfikacji (#284, #425, #260): wynik przeliczonej bitwy, porównanie z wynikiem telefonu (porzucony atak bez wyniku z telefonu: verified) i skutki ataku; wynik bez szybkiej bitwy szybszy niż oglądanie w tempie ×4 to too_fast (failed, bez skutków). Tylko dla roli verifier.';

revoke all on function private.submit_verification(uuid, jsonb) from public, anon, authenticated, service_role;
grant execute on function private.submit_verification(uuid, jsonb) to verifier;
