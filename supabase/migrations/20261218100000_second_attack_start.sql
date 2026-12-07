-- #834 (ADR 0110): pierwszy start ataku bez zwiadu, drugi start tylko po zwiadzie.
--
-- Pierwsza strona startu (`attacks.attack_side`, #601) przestaje wymagać zwiadu: gracz wybiera ją na każdej krawędzi
-- (0..3). Zwiad daje drugi start: plan może mieć `side2` (osobna kolumna `attacks.attack_side2`), a rozkaz oddziału
-- klucz `second: true`, czyli „ten oddział wchodzi z drugiego startu” (AttackPlan.side2 i Order.second w grze;
-- numery stron jak w #601: NORTH = 0, EAST = 1, SOUTH = 2, WEST = 3). Bez `side2` plan i bitwa są jak dotąd.
--
-- Serwer:
-- - `public.launch_attack` przyjmuje `p_side2` (0..3, inaczej `bad_side`). Drugi start wymaga wersji symulacji, która
--   go zna (SECOND_SIM_VERSION = 1101, czyli wydanie po 0.11.0; starszy pack nie zna pola, więc to
--   `unsupported_version`), ataku na gracza (na zamku-bocie drugiego startu nie ma: `bad_side`), strony innej niż
--   pierwsza (`bad_side`) i odsłoniętej zwiadem atakującego zapisanym na serwerze (`side_hidden`, ta sama reguła
--   `private.attack_side_scouted` co w #601: zwiad z danymi z doby przed startem). Strony domyślnej (null) serwer nie
--   zna, więc drugi start równy domyślnej przejdzie, ale niczego nie daje: obie grupy wchodzą z tej samej krawędzi
--   (bitwa w grze wtedy w ogóle go nie używa, AttackSide.second_cell).
-- - Pierwsza strona (`p_side`) bez zwiadu: znika `side_hidden` dla niej; zostaje sprawdzenie wersji symulacji (1001).
-- - `private.check_second_plan`: klucz `second` w rozkazie tylko jako `true` i tylko z `p_side2`, inaczej `bad_plan`;
--   resztę rozkazu sprawdza jak dotąd `private.check_plan` (bez klucza `second`). `check_plan` się nie zmienia, więc
--   `begin_bot_attack` (zamek-bot) nadal odrzuca `second` jako `bad_plan`.
-- - Drugi start oddają `launch_attack` (klient liczy bitwę z planu zapisanego na serwerze), `public.attack_replay`
--   (powtórka u obrońcy) i job workera (`private.claim_verification`).
--
-- Funkcje to najnowsze wersje z dopisanym drugim startem: `public.launch_attack` z `*_generals_catalog.sql`,
-- `public.attack_replay` i `private.claim_verification` z `*_attack_side.sql`. `launch_attack` dostaje nowy parametr
-- z wartością domyślną (Edge Functions sprzed #834 wołają ją tak samo), a z `launch_attack` i `attack_replay` mają nową
-- kolumnę wyniku, więc powstają od nowa. Zmiana symulacji wymaga nowego packa weryfikacji (ADR 0008). Migrację wgrywa
-- się PRZED wydaniem klienta z #834. Nowych danych o graczu nie ma: jedna liczba przy ataku, która kasuje się z nim;
-- gracz jej nie czyta (uprawnienia kolumnowe na `attacks` jej nie obejmują).
-- Testy: gra `tests/test_second_start.gd` (po znacznikach), pgTAP `supabase/tests/database/second_attack_start_test.sql`
-- i poprawiony `attack_side_test.sql` (pierwsza strona bez zwiadu).

-- ---------------------------------------------------------------------------------------------
-- Kolumna
-- ---------------------------------------------------------------------------------------------

alter table public.attacks
  add column attack_side2 smallint check (attack_side2 between 0 and 3);

comment on column public.attacks.attack_side2 is
  'Drugi start ataku (#834, ADR 0110): 0 północ, 1 wschód, 2 południe, 3 zachód; tylko po zwiadzie tej strony; null bez drugiego startu. Tylko dla serwera.';

-- ---------------------------------------------------------------------------------------------
-- Plan z drugim startem
-- ---------------------------------------------------------------------------------------------

-- Plan z klienta z kluczem `second` (#834): w rozkazie tylko `true` i tylko z drugim startem `p_side2`, inaczej
-- `bad_plan`. Resztę sprawdza `private.check_plan` na planie bez tego klucza. Zwraca plan bez zmian (z `second`).
create function private.check_second_plan(p_plan jsonb, p_squads integer, p_side2 smallint)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  e jsonb;
  v_plain jsonb := '[]'::jsonb;
begin
  if p_plan is null or jsonb_typeof(p_plan) <> 'array' then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  for e in select value from jsonb_array_elements(p_plan) loop
    if jsonb_typeof(e) = 'object' and e ? 'second' then
      if p_side2 is null or e -> 'second' <> 'true'::jsonb then
        raise exception 'bad_plan' using errcode = 'P0001';
      end if;
      e := e - 'second';
    end if;
    v_plain := v_plain || jsonb_build_array(e);
  end loop;
  perform private.check_plan(v_plain, p_squads);
  return p_plan;
end;
$$;

revoke all on function private.check_second_plan(jsonb, integer, smallint) from public, anon, authenticated;
grant execute on function private.check_second_plan(jsonb, integer, smallint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zatwierdzenie planu
-- ---------------------------------------------------------------------------------------------

drop function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint);

-- Zatwierdzenie planu (jak w `*_generals_catalog.sql`): pierwsza strona bez zwiadu, drugi start (#834) tylko po
-- zwiadzie, w `attacks.attack_side2` i w odpowiedzi (`side2`).
create function public.launch_attack(p_attacker uuid, p_attack uuid, p_plan jsonb, p_general integer,
  p_sim_version integer default null, p_side smallint default null, p_side2 smallint default null)
returns table (
  castle jsonb,
  defense jsonb,
  plan jsonb,
  techs text[],
  general jsonb,
  ruler_perk smallint,
  server_losses boolean,
  doctrine smallint,
  side smallint,
  side2 smallint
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
  if p_general is not null and (p_general < 0 or p_general > private.general_max()) then
    raise exception 'bad_general' using errcode = 'P0001';
  end if;
  if (p_side is not null and (p_side < 0 or p_side > 3)) or (p_side2 is not null and (p_side2 < 0 or p_side2 > 3))
      or (p_side2 is not null and p_side2 = p_side) then
    raise exception 'bad_side' using errcode = 'P0001';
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
    -- #834: klucz `second` tylko z drugim startem; reszta jak w check_plan
    a.orders := private.check_second_plan(p_plan, jsonb_array_length(a.attacker_army), p_side2);
    -- #601, #834: pierwsza strona tylko z wersją symulacji, która ją zna, ale bez zwiadu
    if p_side is not null and coalesce(a.sim_version, 0) < 1001 then
      raise exception 'unsupported_version' using errcode = 'P0001';
    end if;
    -- #834: drugi start tylko z wersją, która go zna, na gracza i na stronie odsłoniętej zwiadem z serwera
    if p_side2 is not null then
      if coalesce(a.sim_version, 0) < 1101 then
        raise exception 'unsupported_version' using errcode = 'P0001';
      end if;
      if a.bot_idx is not null then
        raise exception 'bad_side' using errcode = 'P0001';
      end if;
      if not private.attack_side_scouted(a, p_side2) then
        raise exception 'side_hidden' using errcode = 'P0001';
      end if;
    end if;
    a.attack_side := p_side;
    a.attack_side2 := p_side2;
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
      attacker_doctrine = a.attacker_doctrine, sim_version = a.sim_version, attack_side = a.attack_side,
      attack_side2 = a.attack_side2,
      -- #427 (ADR 0019): straty tego ataku odejmie serwer (telefon dostaje to w odpowiedzi)
      server_losses = private.army_losses_on(a.defender_id, a.sim_version)
    where t.id = a.id;
    a.server_losses := private.army_losses_on(a.defender_id, a.sim_version);
  end if;
  -- ponowienie oddaje strony zapisane za pierwszym razem (jak plan i generała)
  return query select a.castle_snapshot - 'scout', a.defense_snapshot, a.orders,
    coalesce(a.attacker_techs, '{}'), a.attacker_general, coalesce(a.attacker_ruler_perk, -1::smallint),
    a.server_losses, coalesce(a.attacker_doctrine, -1::smallint), a.attack_side, a.attack_side2;
end;
$$;

comment on function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint, smallint) is
  'Zatwierdzenie planu ataku (#28): pełne kopie zamku i obrony obrońcy z chwili startu (przy zamku-bocie puste, #413); zapisuje plan, badania, generała ataku, perk władcy (#29, #31, #32), doktrynę zamku (#107), wersję symulacji dla weryfikacji (#284, unsupported_version bez packa), czy straty armii odejmie serwer (#427), stronę startu (#601, bez zwiadu) i drugi start (#834: na gracza tylko odsłonięty zwiadem, side_hidden). Tylko dla service_role (Edge Functions launch_attack i start_attack).';
revoke all on function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint, smallint)
  from public, anon, authenticated;
grant execute on function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint, smallint)
  to service_role;

-- ---------------------------------------------------------------------------------------------
-- Powtórka i weryfikacja
-- ---------------------------------------------------------------------------------------------

drop function public.attack_replay(uuid, uuid);

-- Powtórka obrony (jak w `*_attack_side.sql`) z drugim startem (#834).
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
  front smallint,
  squad_limit smallint,
  side smallint,
  side2 smallint,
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
    coalesce(a.attacker_doctrine, -1::smallint), a.attacker_front, a.attacker_squad_limit, a.attack_side,
    a.attack_side2, a.result, a.loot, a.finished_at;
end;
$$;

comment on function public.attack_replay(uuid, uuid) is
  'Dane do powtórki zakończonej obrony (#29): kopie z chwili startu, armia, plan, badania, generał (#31), perk władcy (#32), doktryna zamku (#107), fale (#691), strona startu (#601) i drugi start (#834) atakującego. Tylko obrońca; tylko dla service_role (Edge Function attack_replay).';
revoke all on function public.attack_replay(uuid, uuid) from public, anon, authenticated;
grant execute on function public.attack_replay(uuid, uuid) to service_role;

-- Job workera (jak w `*_attack_side.sql`) z drugim startem (#834).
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
    'doctrine', coalesce(a.attacker_doctrine, -1::smallint),
    -- #691: fale ataku (null bez rezerw: bitwa jak dotąd)
    'front', a.attacker_front, 'squad_limit', a.attacker_squad_limit,
    -- #601: strona startu (null: strona domyślna, bitwa jak dotąd)
    'side', a.attack_side,
    -- #834: drugi start (null: bez drugiego startu, bitwa jak dotąd)
    'side2', a.attack_side2);
end;
$$;

comment on function private.claim_verification(text) is
  'Worker weryfikacji (#284, #413, #425): porzuca wygasłe ataki w toku, potem bierze jeden job z kolejki, najpierw PvP, potem zamki-boty (SKIP LOCKED, lease 5 min, max 3 próby); job niesie też doktrynę (#107), fale ataku (#691), stronę startu (#601) i drugi start (#834). Tylko dla roli verifier.';
