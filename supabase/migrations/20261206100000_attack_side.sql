-- #601 (ADR 0084): wybór strony startu ataku po zwiadzie.
--
-- Plan ataku może mieć stronę startu `side`, czyli krawędź mapy, z której wchodzi armia atakującego (AttackSide.Side
-- w grze): NORTH = 0, EAST = 1, SOUTH = 2, WEST = 3. Strona dotyczy całego planu, więc nie siedzi w rozkazach
-- (`attacks.orders`), tylko w osobnej kolumnie `attacks.attack_side`. Brak strony (null) to strona domyślna: krawędź
-- z drogą wejścia (BotCastle.edge_road), z której atak startował dotąd. Serwer nie liczy terenu, więc strony domyślnej
-- nie zna; klient wysyła `side` tylko po wyborze strony innej niż domyślna, a stare klienty go nie wysyłają.
--
-- Serwer:
-- - `public.launch_attack` przyjmuje `p_side` (0..3, inaczej `bad_side`). Strona wymaga wersji symulacji ze stroną
--   (SIDE_SIM_VERSION = 1001, czyli wydanie po 0.10.0; starszy pack nie zna pola, więc taki plan to
--   `unsupported_version`). Przy ataku na gracza strona musi być odsłonięta zwiadem zapisanym na serwerze, inaczej
--   `side_hidden`: zwiad tego atakującego na ten cel z danymi (`percent` > 0, czyli sukces albo częściowy) zakończony
--   przed zatwierdzeniem i nie wcześniej niż interval '24 hours' przed startem ataku. To ten raport, który
--   `public.attack_preview` pokazał przy starcie (ostatni z doby); późniejszy zwiad w czasie planu może tylko dodać
--   strony, które atakujący naprawdę zbadał. Odsłonięcie liczy `private.side_revealed` tak samo jak gra
--   (AttackSide.revealed): prostokąt zabudowy z kopii zamku z chwili startu (`private.castle_box`, ten sam zarys co
--   `footprint` w `start_attack`) dzielą przekątne na 4 trójkąty, a strona jest odsłonięta, gdy obszar zwiadu
--   (`intel -> region`) zachodzi na jej trójkąt polem większym od zera. Liczby całkowite w podwojonych współrzędnych;
--   te same przypadki sprawdzają `tests/test_attack_side.gd` (AttackSide.SERVER_CASES) i pgTAP.
-- - Strona domyślna podana jawnie też musi być odsłonięta (serwer jej nie rozpozna), ale gra jej nie wysyła.
--   Gdy strona z serwera nie ma lądu na krawędzi (cała krawędź to woda), bitwa (telefon i worker) startuje z drogi,
--   jak bez wyboru, więc taki wybór nic nie daje.
-- - `public.begin_bot_attack` (zamek-bot) przyjmuje każdą stronę 0..3 bez zwiadu (ADR 0084: na botach strony są wolne).
-- - Stronę oddają `launch_attack` i `begin_bot_attack` (klient liczy bitwę ze strony zapisanej na serwerze),
--   `public.attack_replay` (powtórka u obrońcy) i job workera (`private.claim_verification`).
-- Fale PvE na własnym zamku się nie zmieniają.
--
-- Funkcje to najnowsze wersje z dopisaną stroną: `public.launch_attack` z `*_castle_doctrine.sql`,
-- `public.begin_bot_attack`, `public.attack_replay` i `private.claim_verification` z `*_attack_waves.sql`.
-- `launch_attack` i `begin_bot_attack` dostają nowy parametr z wartością domyślną (Edge Functions sprzed #601 wołają
-- je tak samo), a z `attack_replay` mają nową kolumnę wyniku, więc powstają od nowa. Zmiana symulacji wymaga nowego
-- packa weryfikacji (ADR 0008). Migrację wgrywa się PRZED wydaniem klienta z #601. Nowych danych o graczu nie ma: jedna
-- liczba przy ataku, która kasuje się z nim; gracz jej nie czyta (uprawnienia kolumnowe na `attacks` jej nie obejmują).
-- Testy: gra `tests/test_attack_side.gd` (po znacznikach), pgTAP `supabase/tests/database/attack_side_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Kolumna
-- ---------------------------------------------------------------------------------------------

alter table public.attacks
  add column attack_side smallint check (attack_side between 0 and 3);

comment on column public.attacks.attack_side is
  'Strona startu ataku (#601, ADR 0084): 0 północ, 1 wschód, 2 południe, 3 zachód; null to strona domyślna (droga wejścia). Tylko dla serwera.';

-- ---------------------------------------------------------------------------------------------
-- Strony odsłonięte zwiadem
-- ---------------------------------------------------------------------------------------------

-- Prostokąt zabudowy [x, y, szer., wys.] z kopii zamku (wszystkie budynki `castle_rects`, jak zarys w attack_preview)
-- albo null bez budynków.
create function private.castle_box(p_castle jsonb)
returns integer[]
language sql
immutable
set search_path = ''
as $$
  select case when min(r.x) is null then null
    else array[min(r.x), min(r.y), max(r.x + r.w) - min(r.x), max(r.y + r.h) - min(r.y)] end
  from private.castle_rects(p_castle) r
$$;

-- Czy obszar zwiadu `p_region` (JSON [x, y, szer., wys.]) odsłania stronę `p_side` zabudowy `p_box` (AttackSide.revealed):
-- obszar przycięty do zabudowy, a dla strony punkt obszaru najgłębiej w jej trójkącie (brzeg od strony krawędzi
-- i współrzędna najbliższa środka wzdłuż krawędzi) musi leżeć ściśle po jej stronie obu przekątnych.
create function private.side_revealed(p_box integer[], p_region jsonb, p_side integer)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  rx integer; ry integer; rw integer; rh integer;
  w integer; h integer;
  x0 integer; x1 integer; y0 integer; y1 integer;
  cx integer; cy integer; nx integer; ny integer;
begin
  if p_box is null or array_length(p_box, 1) <> 4 or p_side is null or p_region is null
      or jsonb_typeof(p_region) <> 'array' or jsonb_array_length(p_region) <> 4 then
    return false;
  end if;
  rx := private.json_int(p_region -> 0, 0, 63)::integer;
  ry := private.json_int(p_region -> 1, 0, 63)::integer;
  rw := private.json_int(p_region -> 2, 1, 64)::integer;
  rh := private.json_int(p_region -> 3, 1, 64)::integer;
  w := p_box[3];
  h := p_box[4];
  if rx is null or ry is null or rw is null or rh is null or w is null or h is null or w < 1 or h < 1 then
    return false;
  end if;
  x0 := greatest(rx, p_box[1]);
  x1 := least(rx + rw, p_box[1] + w);
  y0 := greatest(ry, p_box[2]);
  y1 := least(ry + rh, p_box[2] + h);
  if x0 >= x1 or y0 >= y1 then
    return false;
  end if;
  cx := 2 * p_box[1] + w;
  cy := 2 * p_box[2] + h;
  nx := least(greatest(cx, 2 * x0), 2 * x1) - cx;
  ny := least(greatest(cy, 2 * y0), 2 * y1) - cy;
  return case p_side
    when 0 then (cy - 2 * y0) * w - abs(nx) * h > 0
    when 1 then (2 * x1 - cx) * h - abs(ny) * w > 0
    when 2 then (2 * y1 - cy) * w - abs(nx) * h > 0
    when 3 then (cx - 2 * x0) * h - abs(ny) * w > 0
    else false
  end;
end;
$$;

-- Czy zwiad atakującego z ataku `a` odsłonił stronę `p_side` (zwiad z danymi z doby przed startem do teraz).
create function private.attack_side_scouted(a public.attacks, p_side integer)
returns boolean
language sql
stable
set search_path = ''
as $$
  select a.defender_id is not null and exists (
    select 1 from private.scout_missions m
    where m.attacker_id = a.attacker_id and m.defender_id = a.defender_id and m.percent > 0
      and m.ends_at <= now() and m.ends_at > a.started_at - interval '24 hours'
      and private.side_revealed(private.castle_box(a.castle_snapshot), m.intel -> 'region', p_side))
$$;

revoke all on function private.castle_box(jsonb) from public, anon, authenticated;
revoke all on function private.side_revealed(integer[], jsonb, integer) from public, anon, authenticated;
revoke all on function private.attack_side_scouted(public.attacks, integer) from public, anon, authenticated;
grant execute on function private.castle_box(jsonb) to service_role;
grant execute on function private.side_revealed(integer[], jsonb, integer) to service_role;
grant execute on function private.attack_side_scouted(public.attacks, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zatwierdzenie planu
-- ---------------------------------------------------------------------------------------------

drop function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint);
drop function public.launch_attack(uuid, uuid, jsonb, integer, integer);

-- Zatwierdzenie planu (jak w `*_castle_doctrine.sql`) ze stroną startu (#601) w `attacks.attack_side` i w odpowiedzi
-- (`side`). Zwiad sprawdza tylko atak na gracza; atak na zamek-bota (`bot_idx`) przyjmuje każdą stronę.
create function public.launch_attack(p_attacker uuid, p_attack uuid, p_plan jsonb, p_general integer,
  p_sim_version integer default null, p_side smallint default null)
returns table (
  castle jsonb,
  defense jsonb,
  plan jsonb,
  techs text[],
  general jsonb,
  ruler_perk smallint,
  server_losses boolean,
  doctrine smallint,
  side smallint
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
  if p_side is not null and (p_side < 0 or p_side > 3) then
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
    a.orders := private.check_plan(p_plan, jsonb_array_length(a.attacker_army));
    -- #601: strona startu tylko z wersją symulacji, która ją zna; na gracza tylko odsłonięta zwiadem z serwera
    if p_side is not null then
      if coalesce(a.sim_version, 0) < 1001 then
        raise exception 'unsupported_version' using errcode = 'P0001';
      end if;
      if a.bot_idx is null and not private.attack_side_scouted(a, p_side) then
        raise exception 'side_hidden' using errcode = 'P0001';
      end if;
    end if;
    a.attack_side := p_side;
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
      -- #427 (ADR 0019): straty tego ataku odejmie serwer (telefon dostaje to w odpowiedzi)
      server_losses = private.army_losses_on(a.defender_id, a.sim_version)
    where t.id = a.id;
    a.server_losses := private.army_losses_on(a.defender_id, a.sim_version);
  end if;
  -- ponowienie oddaje stronę zapisaną za pierwszym razem (jak plan i generała)
  return query select a.castle_snapshot - 'scout', a.defense_snapshot, a.orders,
    coalesce(a.attacker_techs, '{}'), a.attacker_general, coalesce(a.attacker_ruler_perk, -1::smallint),
    a.server_losses, coalesce(a.attacker_doctrine, -1::smallint), a.attack_side;
end;
$$;

comment on function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint) is
  'Zatwierdzenie planu ataku (#28): pełne kopie zamku i obrony obrońcy z chwili startu (przy zamku-bocie puste, #413); zapisuje plan, badania, generała ataku, perk władcy (#29, #31, #32), doktrynę zamku (#107), wersję symulacji dla weryfikacji (#284, unsupported_version bez packa), czy straty armii odejmie serwer (#427) i stronę startu (#601: na gracza tylko odsłoniętą zwiadem, side_hidden). Tylko dla service_role (Edge Functions launch_attack i start_attack).';
revoke all on function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint)
  from public, anon, authenticated;
grant execute on function public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint) to service_role;

-- Start ataku na zamek-bota z planem (jak w `*_attack_waves.sql`) ze stroną startu (#601): na bocie każda strona.
create function public.begin_bot_attack(p_attacker uuid, p_bot smallint, p_army jsonb, p_battle_seed bigint,
  p_plan jsonb, p_general integer, p_sim_version integer, p_front smallint default null, p_side smallint default null)
returns table (
  attack_id uuid,
  map_seed bigint,
  battle_seed bigint,
  plan jsonb,
  techs text[],
  general jsonb,
  ruler_perk smallint,
  server_losses boolean,
  doctrine smallint,
  front smallint,
  squad_limit smallint,
  side smallint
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
  v_front smallint;
  v_limit smallint;
begin
  if p_bot is null then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  -- zakres strony przed startem: zła strona niczego nie zapisuje
  if p_side is not null and (p_side < 0 or p_side > 3) then
    raise exception 'bad_side' using errcode = 'P0001';
  end if;
  select b.attack_id, b.map_seed, b.battle_seed, b.front, b.squad_limit into v_id, v_seed, v_battle, v_front, v_limit
  from public.begin_attack(p_attacker, null, p_bot, p_army, p_battle_seed, p_front) b;
  return query select v_id, v_seed, v_battle, l.plan, l.techs, l.general, l.ruler_perk, l.server_losses,
    l.doctrine, v_front, v_limit, l.side
  from public.launch_attack(p_attacker, v_id, p_plan, p_general, p_sim_version, p_side) l;
end;
$$;

comment on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint) is
  'Start ataku na zamek-bota z zatwierdzonym planem (#413, ADR 0016): begin_attack (z falami, #691) i launch_attack w jednej transakcji; zwraca seedy oraz plan, badania, generała, perk, server_losses (#427), doktrynę (#107), fale i stronę startu (#601, na bocie każda) z serwera do bitwy i weryfikacji. Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint)
  from public, anon, authenticated;
grant execute on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint)
  to service_role;

-- ---------------------------------------------------------------------------------------------
-- Powtórka i weryfikacja
-- ---------------------------------------------------------------------------------------------

drop function public.attack_replay(uuid, uuid);

-- Powtórka obrony (jak w `*_attack_waves.sql`) ze stroną startu (#601).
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
    coalesce(a.attacker_doctrine, -1::smallint), a.attacker_front, a.attacker_squad_limit, a.attack_side, a.result,
    a.loot, a.finished_at;
end;
$$;

comment on function public.attack_replay(uuid, uuid) is
  'Dane do powtórki zakończonej obrony (#29): kopie z chwili startu, armia, plan, badania, generał (#31), perk władcy (#32), doktryna zamku (#107), fale (#691) i strona startu (#601) atakującego. Tylko obrońca; tylko dla service_role (Edge Function attack_replay).';
revoke all on function public.attack_replay(uuid, uuid) from public, anon, authenticated;
grant execute on function public.attack_replay(uuid, uuid) to service_role;

-- Job workera (jak w `*_attack_waves.sql`) ze stroną startu (#601).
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
    'side', a.attack_side);
end;
$$;

comment on function private.claim_verification(text) is
  'Worker weryfikacji (#284, #413, #425): porzuca wygasłe ataki w toku, potem bierze jeden job z kolejki, najpierw PvP, potem zamki-boty (SKIP LOCKED, lease 5 min, max 3 próby); job niesie też doktrynę (#107), fale ataku (#691) i stronę startu (#601). Tylko dla roli verifier.';
