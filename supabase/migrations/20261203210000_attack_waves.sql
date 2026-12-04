-- #691 (ADR 0070): fale ataku i rezerwy ponad limit epoki.
--
-- Gra wysyła armię w kolejności wejścia z polem `front` (liczba oddziałów 1. fali), gdy armia ma rezerwy. Serwer:
-- - `public.begin_attack` przyjmuje `p_front`: 1. fala 1..limit epoki, 2. fala (reszta armii) do limitu epoki, więc
--   razem najwyżej ATTACK_WAVES = 2 × limit epoki (MAX_SQUADS_BY_AGE = [3, 4, 5, 6, 7, 8]); miejsca w armii, utrzymanie,
--   własność oddziałów i zwiad sprawdza jak dotąd dla całej armii. Bez `p_front` (starszy klient) cała armia musi się
--   zmieścić w limicie epoki jak dotąd. Fale zapisuje w `attacks.attacker_front` i `attacks.attacker_squad_limit`
--   (limit epoki w chwili startu) i oddaje w odpowiedzi; `public.begin_bot_attack` tak samo;
-- - plan ataku dotyczy tylko 1. fali: wyzwalacz `attacks_check_plan_front` odrzuca (`bad_plan`) rozkaz oddziału
--   rezerwy, osłonę rezerwy i start po rezerwie; rozkazy rezerw wyprowadza bitwa. Atak z falami wymaga wersji
--   symulacji z rezerwami (WAVES_SIM_VERSION = 1001, czyli wydanie po 0.10.0); starszy pack liczyłby całą armię
--   naraz, więc taki plan to `unsupported_version`;
-- - worker weryfikacji dostaje `front` i `squad_limit` w jobie (`private.claim_verification`), a obrońca w powtórce
--   (`public.attack_replay`);
-- - wynik workera niesie `fielded` (ile oddziałów armii weszło na pole, `private.checked_verified_result`), a łup
--   (`private.attack_loot`) unoszą tylko te oddziały. Rezerwa, która nie weszła, nie ma strat (pełny stan
--   w survivors), więc przypisanie strat (`private.attacks_attacker_squads`) się nie zmienia.
-- - `public.end_attack` (tryb shadow/off, łup z telefonu) i `private.attack_loot` bez `fielded` liczą capacity łupu
--   ataku z falami najwyżej z limitu epoki oddziałów o największym udźwigu (`private.attack_field_capacity`), bo
--   survivors od klienta mają pełny stan rezerw, które nie weszły (review PR #722).
--
-- Funkcje to najnowsze wersje z dopisanymi falami: `public.begin_attack` z `*_defense_sanity.sql`,
-- `public.begin_bot_attack`, `public.attack_replay` i `private.claim_verification` z `*_castle_doctrine.sql`,
-- `private.checked_verified_result` z `*_bot_verification.sql`, `private.attack_loot` i `public.end_attack`
-- z `*_ruler_perks_age_three.sql`.
-- `begin_attack` i `begin_bot_attack` dostają nowy parametr z wartością domyślną (Edge Functions sprzed #691 wołają je
-- tak samo), a `attack_replay` nowe kolumny wyniku, więc powstają od nowa. Zmiana symulacji wymaga nowego packa
-- weryfikacji (ADR 0008). Migrację wgrywa się PRZED wydaniem klienta z #691. Nowych danych osobowych nie ma: dwie liczby
-- przy ataku, które kasują się z nim. Liczby pilnuje test gry `tests/test_attack_waves.gd` (po znacznikach),
-- a pgTAP `supabase/tests/database/attack_waves_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Kolumny
-- ---------------------------------------------------------------------------------------------

alter table public.attacks
  add column attacker_front smallint check (attacker_front between 1 and 8),
  add column attacker_squad_limit smallint check (attacker_squad_limit between 1 and 8),
  add constraint attacks_waves_check check ((attacker_front is null) = (attacker_squad_limit is null)
    and (attacker_front is null or attacker_front <= attacker_squad_limit));

comment on column public.attacks.attacker_front is
  'Fale ataku (#691, ADR 0070): liczba oddziałów 1. fali w armii (reszta to rezerwy); null bez rezerw. Tylko dla serwera.';
comment on column public.attacks.attacker_squad_limit is
  'Fale ataku (#691): limit oddziałów epoki atakującego w chwili startu, tyle walczy naraz; null bez rezerw. Tylko dla serwera.';

-- ---------------------------------------------------------------------------------------------
-- Start ataku
-- ---------------------------------------------------------------------------------------------

drop function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer);
drop function public.begin_attack(uuid, uuid, smallint, jsonb, bigint);

-- Start ataku (jak w `*_defense_sanity.sql`) z falami (#691): `p_front` oddziałów 1. fali, reszta armii to rezerwy.
create function public.begin_attack(p_attacker uuid, p_defender uuid, p_bot smallint, p_army jsonb,
  p_battle_seed bigint, p_front smallint default null)
returns table (
  attack_id uuid,
  map_seed bigint,
  battle_seed bigint,
  castle jsonb,
  defense jsonb,
  front smallint,
  squad_limit smallint
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_age smallint;
  v_rating integer;
  v_beaten smallint;
  v_own jsonb;
  d_age smallint;
  d_rating integer;
  v_seed bigint;
  v_castle jsonb;
  v_defense jsonb;
  v_id uuid;
  e jsonb;
  u bigint;
  n bigint;
  want integer[];
  have integer[];
  v_units integer;
  v_upkeep integer;
  v_garrison bigint[];
  v_paid integer;
  d_paid integer;
  v_limit smallint;
  v_squads integer;
begin
  if p_attacker is null or (p_defender is null) = (p_bot is null) then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  if p_defender = p_attacker then
    raise exception 'self_attack' using errcode = 'P0001';
  end if;
  if p_battle_seed is null or p_battle_seed < 0 or p_battle_seed > 2147483647 then
    raise exception 'bad_seed' using errcode = 'P0001';
  end if;

  -- blokada wierszy graczy w stałej kolejności: równoległe starty tego samego atakującego albo na
  -- tego samego obrońcę idą po kolei, a wzajemny atak dwóch graczy się nie zakleszczy
  perform 1 from public.players p
  where p.id = p_attacker or p.id = p_defender
  order by p.id
  for update;

  select p.age, p.rating, p.bots_beaten into v_age, v_rating, v_beaten from public.players p where p.id = p_attacker;
  if not found then
    raise exception 'attacker_not_found' using errcode = 'P0001';
  end if;
  select c.data, c.ruler_perk_paid into v_own, v_paid from public.castles c where c.player_id = p_attacker;
  if not found then
    raise exception 'attacker_no_castle' using errcode = 'P0001';
  end if;
  -- #274: zamek z surowcami spoza limitów (zapis sprzed tej migracji) nie wchodzi do PvP. Nic nie przycinamy:
  -- gracz poprawia zamek zwykłym zapisem z gry, który przechodzi przez wyzwalacz castles_resources.
  if private.castle_resources_problem(p_attacker, v_own, v_paid) is not null then
    raise exception 'castle_invalid' using errcode = 'P0001';
  end if;

  -- limit sprawdzany przed zapisem; START_LIMIT = 10
  if (select count(*) from public.attacks a
      where a.attacker_id = p_attacker and a.started_at > now() - interval '10 minutes') >= 10 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;

  -- armia: [[rodzaj, liczba], ...] w kolejności wejścia; MAX_SQUADS_BY_AGE = [3, 4, 5, 6, 7, 8], SQUAD_SIZE = 10.
  -- #691 (ADR 0070): z `p_front` armia ma najwyżej ATTACK_WAVES = 2 fale, 1. fala to `p_front` pierwszych oddziałów
  -- (1..limit epoki), a 2. fala reszta (do limitu epoki). Bez `p_front` (starszy klient) cała armia w limicie epoki.
  if p_army is null or jsonb_typeof(p_army) <> 'array' then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  v_limit := (array[3, 4, 5, 6, 7, 8])[least(greatest(v_age, 0), 5) + 1];
  v_squads := jsonb_array_length(p_army);
  if v_squads < 1 or (p_front is null and v_squads > v_limit)
      or (p_front is not null and (p_front < 1 or p_front > v_limit or p_front > v_squads
        or v_squads - p_front > v_limit)) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  want := array_fill(0, array[private.unit_count()]);
  have := array_fill(0, array[private.unit_count()]);
  for e in select x.value from jsonb_array_elements(p_army) as x loop
    if jsonb_typeof(e) <> 'array' or jsonb_array_length(e) <> 2 then
      raise exception 'bad_army' using errcode = 'P0001';
    end if;
    u := private.json_int(e -> 0, 0, private.unit_count() - 1);
    n := private.json_int(e -> 1, 1, 10);
    if u is null or n is null then
      raise exception 'bad_army' using errcode = 'P0001';
    end if;
    want[u + 1] := want[u + 1] + n;
  end loop;
  -- #81: garnizon Dworu nie idzie do ataku. Oddziały z zadaniem obrony GARRISON = 6 w zapisie zamku
  -- (`defense.orders` = [[id oddziału, zadanie, x, y, trasa], ...], DefensePlan.to_dict) nie liczą się
  -- do wojska, którym atakujący może zaatakować. Zły wpis to brak garnizonu (jak w DefensePlan.from_dict).
  select coalesce(array_agg(private.json_int(o.value -> 0, 1, 2147483647)), '{}'::bigint[]) into v_garrison
  from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'defense' -> 'orders') = 'array'
        then v_own -> 'defense' -> 'orders' else '[]'::jsonb end) as o
  -- `case`, bo `and` w SQL nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
  where case when jsonb_typeof(o.value) <> 'array' then false
      when jsonb_array_length(o.value) < 4 then false
      else private.json_int(o.value -> 1, 0, 100) = 6
        and private.json_int(o.value -> 0, 1, 2147483647) is not null end;
  -- oddziały w zapisie zamku: [id, rodzaj, liczba]; złe wpisy się nie liczą, garnizon też nie
  for e in select x.value from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'recruitment' -> 'squads') = 'array'
        then v_own -> 'recruitment' -> 'squads' else '[]'::jsonb end) as x loop
    if jsonb_typeof(e) = 'array' and jsonb_array_length(e) >= 3
        and coalesce(private.json_int(e -> 0, 1, 2147483647) <> all (v_garrison), true) then
      u := private.json_int(e -> 1, 0, private.unit_count() - 1);
      n := private.json_int(e -> 2, 0, 10);
      if u is not null and n is not null then
        have[u + 1] := have[u + 1] + n;
      end if;
    end if;
  end loop;
  for i in 1 .. private.unit_count() loop
    if want[i] > have[i] then
      raise exception 'army_not_owned' using errcode = 'P0001';
    end if;
  end loop;

  -- #249: limit miejsc i utrzymania z kopii zamku atakującego na serwerze (#691: suma obu fal) (Recruitment.army_limit,
  -- Recruitment.upkeep_limit). Liczy się armia z żądania, nie cały zamek: po rozbiórce Koszar albo
  -- Rybaka zamek może chwilowo mieć więcej wojska, niż utrzyma, a do ataku idzie tylko tyle, ile się mieści.
  v_units := 0;
  v_upkeep := 0;
  for i in 1 .. private.unit_count() loop
    v_units := v_units + want[i];
    v_upkeep := v_upkeep + want[i] * private.unit_upkeep(i - 1);
  end loop;
  if v_units > private.army_limit(v_own) then
    raise exception 'army_over_limit' using errcode = 'P0001';
  end if;
  if v_upkeep > private.food_production(v_own) then
    raise exception 'army_over_upkeep' using errcode = 'P0001';
  end if;

  -- wygasłe ataki w toku zwalniają cele (ATTACK_TIMEOUT = 10 minut), a nowy start atakującego
  -- porzuca jego poprzedni atak
  update public.attacks a set status = 'abandoned'
  where a.status = 'started'
    and (a.started_at < now() - interval '10 minutes' or a.attacker_id = p_attacker);

  if p_bot is not null then
    -- #386: zamki-boty po kolei (BotRoster.is_unlocked); postęp tylko z serwera (ADR 0015)
    if p_bot > v_beaten then
      raise exception 'bot_locked' using errcode = 'P0001';
    end if;
    select b.map_seed into v_seed from public.bot_castles b where b.idx = p_bot;
    if not found then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
  else
    select p.age, p.rating into d_age, d_rating from public.players p where p.id = p_defender;
    select c.map_seed, c.data, c.ruler_perk_paid into v_seed, v_castle, d_paid from public.castles c
    where c.player_id = p_defender
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0;
    if d_age is null or v_seed is null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
    -- #274: obrońca z nierealnym zapisem nie jest celem, a kopia zamku do bitwy ma już łup z wcześniejszych
    -- ataków, którego telefon obrońcy jeszcze nie scalił (castle_loot_pending): nie da się złupić dwa razy
    -- tych samych zapasów
    if private.castle_resources_problem(p_defender, v_castle, d_paid) is not null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
    v_castle := private.castle_with_pending(p_defender, v_castle);
    if exists (select 1 from public.shields s where s.player_id = p_defender and s.until > now()) then
      raise exception 'target_shielded' using errcode = 'P0001';
    end if;
    -- #383: tylko ta sama epoka (ADR 0010)
    if d_age <> v_age or abs(d_rating - v_rating) > 100 then
      raise exception 'target_out_of_range' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.attacks a
        where a.attacker_id = p_attacker and a.defender_id = p_defender
          and a.started_at > now() - interval '24 hours') then
      raise exception 'target_recent' using errcode = 'P0001';
    end if;
    -- #284: atak w weryfikacji (enforce) blokuje cel jak atak w toku, aż wejdą jego skutki
    if exists (select 1 from public.attacks a where a.defender_id = p_defender
        and (a.status = 'started' or (a.verification = 'pending' and a.outcome_applied_at is null))) then
      raise exception 'target_busy' using errcode = 'P0001';
    end if;
    select coalesce((select d.data from public.defense_layouts d where d.player_id = p_defender),
      '{}'::jsonb) into v_defense;
    -- #421 (ADR 0020): do ataku tylko obrona taka jak w zamku i w regułach kształtu; bez cichej podmiany
    if v_defense is distinct from coalesce(v_castle -> 'defense', '{}'::jsonb)
        or private.defense_problem(v_castle) is not null then
      raise exception 'defense_invalid' using errcode = 'P0001';
    end if;
  end if;

  -- #691: fale ataku zostają przy ataku (bitwa, powtórka i worker liczą z nich rezerwy)
  insert into public.attacks (attacker_id, defender_id, bot_idx, map_seed, battle_seed, attacker_army,
    defense_snapshot, castle_snapshot, attacker_front, attacker_squad_limit)
  values (p_attacker, p_defender, p_bot, v_seed, p_battle_seed, p_army, v_defense, v_castle, p_front,
    case when p_front is not null then v_limit end)
  returning id into v_id;

  return query select v_id, v_seed, p_battle_seed, v_castle, v_defense, p_front,
    case when p_front is not null then v_limit end;
end;
$$;

comment on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint) is
  'Start ataku (#25, #249, #81, #274, #383, #386, #691): zamek-bot tylko odblokowany (bot_idx <= players.bots_beaten), cel-gracz z tej samej epoki i rankingu ±100, limit 10 startów na 10 minut, zamek atakującego i obrońcy w limitach surowców (#274), obrona celu równa obronie z zamku (#421), armia z zamku atakującego bez garnizonu Dworu w limicie miejsc i utrzymania żywności, w limicie oddziałów epoki albo w dwóch falach po limit epoki (p_front, #691), cel bez tarczy, bez innego ataku w toku i bez ataku w weryfikacji (#284); zwraca seedy, kopię zamku z czekającym łupem, obronę i fale. Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint) from public, anon, authenticated;
grant execute on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint) to service_role;

-- Start ataku na zamek-bota z planem (jak w `*_castle_doctrine.sql`) z falami (#691).
create function public.begin_bot_attack(p_attacker uuid, p_bot smallint, p_army jsonb, p_battle_seed bigint,
  p_plan jsonb, p_general integer, p_sim_version integer, p_front smallint default null)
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
  squad_limit smallint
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
  select b.attack_id, b.map_seed, b.battle_seed, b.front, b.squad_limit into v_id, v_seed, v_battle, v_front, v_limit
  from public.begin_attack(p_attacker, null, p_bot, p_army, p_battle_seed, p_front) b;
  return query select v_id, v_seed, v_battle, l.plan, l.techs, l.general, l.ruler_perk, l.server_losses,
    l.doctrine, v_front, v_limit
  from public.launch_attack(p_attacker, v_id, p_plan, p_general, p_sim_version) l;
end;
$$;

comment on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint) is
  'Start ataku na zamek-bota z zatwierdzonym planem (#413, ADR 0016): begin_attack (z falami, #691) i launch_attack w jednej transakcji; zwraca seedy oraz plan, badania, generała, perk, server_losses (#427), doktrynę (#107) i fale z serwera do bitwy i weryfikacji. Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint)
  from public, anon, authenticated;
grant execute on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint)
  to service_role;

-- ---------------------------------------------------------------------------------------------
-- Plan tylko dla 1. fali
-- ---------------------------------------------------------------------------------------------

-- Atak z falami (#691): rozkazy planu (kształt sprawdza check_plan) tylko dla oddziałów 1. fali, osłona i start po
-- oddziale (Start.AFTER_SQUAD = 2) też tylko w 1. fali, a wersja symulacji z rezerwami (WAVES_SIM_VERSION = 1001).
create function private.attacks_check_plan_front()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  e jsonb;
begin
  if new.attacker_front is null or new.orders is null then
    return new;
  end if;
  if new.sim_version is not null and new.sim_version < 1001 then
    raise exception 'unsupported_version' using errcode = 'P0001';
  end if;
  if jsonb_typeof(new.orders) <> 'array' then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  for e in select x.value from jsonb_array_elements(new.orders) as x loop
    if jsonb_typeof(e) <> 'object'
        or private.json_int(e -> 'squad', 1, new.attacker_front) is null
        or (e ? 'escort' and private.json_int(e -> 'escort', 1, new.attacker_front) is null)
        or (private.json_int(e -> 'start', 0, 2) = 2
          and private.json_int(e -> 'start_value', 1, new.attacker_front) is null) then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
  end loop;
  return new;
end;
$$;
comment on function private.attacks_check_plan_front() is
  'Plan ataku z falami (#691, ADR 0070) tylko dla oddziałów 1. fali (rozkaz, osłona, start po oddziale) i z wersją symulacji z rezerwami.';
revoke all on function private.attacks_check_plan_front() from public, anon, authenticated, service_role;

create trigger attacks_check_plan_front
  before insert or update of orders, sim_version on public.attacks
  for each row execute function private.attacks_check_plan_front();

-- ---------------------------------------------------------------------------------------------
-- Powtórka i weryfikacja
-- ---------------------------------------------------------------------------------------------

drop function public.attack_replay(uuid, uuid);

-- Powtórka obrony (jak w `*_castle_doctrine.sql`) z falami ataku (#691).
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
    coalesce(a.attacker_doctrine, -1::smallint), a.attacker_front, a.attacker_squad_limit, a.result, a.loot,
    a.finished_at;
end;
$$;

comment on function public.attack_replay(uuid, uuid) is
  'Dane do powtórki zakończonej obrony (#29): kopie z chwili startu, armia, plan, badania, generał (#31), perk władcy (#32), doktryna zamku (#107) i fale (#691) atakującego. Tylko obrońca; tylko dla service_role (Edge Function attack_replay).';
revoke all on function public.attack_replay(uuid, uuid) from public, anon, authenticated;
grant execute on function public.attack_replay(uuid, uuid) to service_role;

-- Job workera (jak w `*_castle_doctrine.sql`) z falami ataku (#691).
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
    'front', a.attacker_front, 'squad_limit', a.attacker_squad_limit);
end;
$$;

comment on function private.claim_verification(text) is
  'Worker weryfikacji (#284, #413, #425): porzuca wygasłe ataki w toku, potem bierze jeden job z kolejki, najpierw PvP, potem zamki-boty (SKIP LOCKED, lease 5 min, max 3 próby); job niesie też doktrynę (#107) i fale ataku (#691). Tylko dla roli verifier.';

-- Wynik workera (jak w `*_bot_verification.sql`) z opcjonalnym `fielded` (#691).
create or replace function private.checked_verified_result(a public.attacks, p_result jsonb)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  v_won boolean;
  v_percent bigint;
  v_stars jsonb;
  v_ids integer[] := '{}';
  v_alive jsonb := '[]'::jsonb;
  v_total bigint;
  v_ticks bigint;
  v_checksum bigint;
  v_sim bigint;
  v_fielded bigint;
  x bigint;
  e jsonb;
begin
  if p_result is null or jsonb_typeof(p_result) <> 'object'
      or jsonb_typeof(p_result -> 'won') is distinct from 'boolean'
      or jsonb_typeof(p_result -> 'stars') is distinct from 'array'
      or jsonb_typeof(p_result -> 'destroyed_ids') is distinct from 'array'
      or jsonb_typeof(p_result -> 'survivors') is distinct from 'array' then
    return null;
  end if;
  v_won := (p_result ->> 'won')::boolean;
  v_percent := private.json_int(p_result -> 'percent', 0, 100);
  v_stars := p_result -> 'stars';
  v_ticks := private.json_int(p_result -> 'ticks', 0, 2147483647);
  v_checksum := private.json_int(p_result -> 'checksum', -9223372036854775808, 9223372036854775807);
  v_sim := private.json_int(p_result -> 'sim_version', 1, 2147483647);
  -- STAR_PERCENT = 50: druga gwiazdka od połowy zniszczeń, trzecia za wygraną
  if v_percent is null or v_ticks is null or v_checksum is null or v_sim is null
      or v_sim is distinct from a.sim_version::bigint
      or jsonb_array_length(v_stars) <> 3
      or jsonb_typeof(v_stars -> 0) <> 'boolean' or jsonb_typeof(v_stars -> 1) <> 'boolean'
      or jsonb_typeof(v_stars -> 2) <> 'boolean'
      or (v_stars ->> 1)::boolean <> (v_percent >= 50)
      or (v_stars ->> 2)::boolean <> v_won then
    return null;
  end if;

  -- zniszczone budynki: gotowe budynki z kopii zamku bez wału i palisady (jak record_destroyed), bez powtórzeń
  if jsonb_array_length(p_result -> 'destroyed_ids') > 200 then
    return null;
  end if;
  for e in select y.value from jsonb_array_elements(p_result -> 'destroyed_ids') as y loop
    x := private.json_int(e, 1, 2147483647);
    if x is null or x::integer = any (v_ids) then
      return null;
    end if;
    v_ids := v_ids || x::integer;
  end loop;
  -- #413: zamek-bot nie ma kopii zamku w bazie; budynki z BotRoster zna tylko worker
  if a.defender_id is not null then
    if exists (
      select 1 from unnest(v_ids) as d(id)
      where not exists (
        select 1 from private.castle_buildings(a.castle_snapshot) b
        where b.id = d.id and b.level >= 1 and b.kind not in (0, 1))) then
      return null;
    end if;
    select count(*) into v_total from private.castle_buildings(a.castle_snapshot) b
    where b.level >= 1 and b.kind not in (0, 1);
    if cardinality(v_ids) > 0 and cardinality(v_ids)::bigint * 100 / greatest(v_total, 1) > v_percent then
      return null;
    end if;
  end if;

  -- ocaleli: liczba na każdy oddział armii z chwili startu
  if jsonb_array_length(p_result -> 'survivors') <> jsonb_array_length(a.attacker_army) then
    return null;
  end if;
  for i in 0 .. jsonb_array_length(a.attacker_army) - 1 loop
    x := private.json_int(p_result -> 'survivors' -> i, 0,
      coalesce(private.json_int(a.attacker_army -> i -> 1, 0, 10), 0));
    if x is null then
      return null;
    end if;
    v_alive := v_alive || to_jsonb(x);
  end loop;

  -- #691: ile oddziałów armii weszło na pole (rezerwy wchodzą po kolei); pack sprzed fal tego nie podaje
  if p_result ? 'fielded' then
    v_fielded := private.json_int(p_result -> 'fielded', 0, jsonb_array_length(a.attacker_army));
    if v_fielded is null then
      return null;
    end if;
  end if;

  return jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
    'destroyed_ids', to_jsonb(array(select i from unnest(v_ids) as i order by i)),
    'survivors', v_alive, 'ticks', v_ticks, 'checksum', v_checksum, 'sim_version', v_sim)
    || case when v_fielded is null then '{}'::jsonb else jsonb_build_object('fielded', v_fielded) end;
end;
$$;

-- Capacity łupu ataku z falami bez wyniku workera (#691, review PR #722): najwyżej `attacker_squad_limit` oddziałów,
-- tych o największym udźwigu (żywi z `p_survivors`, przycięci do liczebności oddziału). Naraz na polu walczy najwyżej
-- limit epoki oddziałów, a oddział 1. fali, który zginął, ma 0, więc rezerwy, które weszły, zajmują jego miejsce.
-- Wynik nie przekracza capacity ataku bez rezerw, więc klient nie podbije nim łupu.
create function private.attack_field_capacity(a public.attacks, p_survivors jsonb)
returns bigint
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(q.c), 0)::bigint from (
    select least(greatest(coalesce(private.json_int(p_survivors -> (s.i - 1)::integer, 0, 2147483647), 0), 0),
        coalesce(private.json_int(s.squad -> 1, 0, 10), 0))
      * private.unit_carry(coalesce(private.json_int(s.squad -> 0, 0, 1000), -1)::integer) as c
    from jsonb_array_elements(a.attacker_army) with ordinality as s(squad, i)
    order by c desc
    limit coalesce(a.attacker_squad_limit, jsonb_array_length(a.attacker_army))
  ) q
$$;

comment on function private.attack_field_capacity(public.attacks, jsonb) is
  'Capacity łupu ataku z falami: najwyżej limit epoki oddziałów o największym udźwigu (#691, ADR 0070).';
revoke all on function private.attack_field_capacity(public.attacks, jsonb) from public, anon, authenticated;
grant execute on function private.attack_field_capacity(public.attacks, jsonb) to service_role;

-- Koniec ataku (jak w `*_ruler_perks_age_three.sql`): przy ataku z falami capacity łupu w trybie shadow/off liczy
-- najwyżej `attacker_squad_limit` oddziałów (#691, review PR #722).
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
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8) then
      v_cap := v_cap * 115 / 100;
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

-- Łup ataku z wyniku workera (jak w `*_ruler_perks_age_three.sql`): capacity tylko z oddziałów, które weszły (#691).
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
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8) then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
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
