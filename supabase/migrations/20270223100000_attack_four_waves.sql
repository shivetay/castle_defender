-- #1147 (ADR 0172): atak do 4 fal.
--
-- Gra wysyła przy 3 i 4 falach także wielkości fal (`waves`, liczby oddziałów), bo sam `front` opisuje najwyżej dwie,
-- a z obozu 2 wchodzą parzyste fale (ADR 0171). Serwer:
-- - `public.begin_attack` i `public.begin_bot_attack` przyjmują `p_waves` i zapisują je w `attacks.attacker_waves`;
--   miejsca w armii, utrzymanie, własność oddziałów i garnizon sprawdzają dalej dla całej armii. Bez `p_waves` jak dotąd;
-- - taki atak wymaga wersji symulacji po 0.21.0 (wyzwalacz `attacks_check_plan_front`, `unsupported_version`);
-- - worker i powtórka obrońcy dostają `waves`.
-- Łup bez wyniku workera liczy się dalej najwyżej z limitu epoki oddziałów (`private.attack_field_capacity`).
--
-- Dane: `attacker_waves` to dane rozgrywki przy ataku, które kasują się z nim; kolumny nie widzi żaden gracz.
-- Liczb pilnuje test gry `tests/test_attack_waves.gd`, a reguł pgTAP `supabase/tests/database/attack_wave_sizes_test.sql`.
-- Funkcje poza opisanymi zmianami są przepisane z `20270222110000_attack_squads_per_wave.sql` (begin_attack),
-- `20261206100000_attack_side.sql` (begin_bot_attack), `20261203210000_attack_waves.sql` (attacks_check_plan_front),
-- `20261218100000_second_attack_start.sql` (attack_replay) i `20261220100000_ruler_innate_perks.sql` (claim_verification).

alter table public.attacks
  add column attacker_waves smallint[],
  add constraint attacks_wave_sizes_check check (attacker_waves is null
    or (attacker_front is not null and array_length(attacker_waves, 1) between 3 and 4
      and attacker_waves[1] = attacker_front));

comment on column public.attacks.attacker_waves is
  'Wielkości fal ataku przy 3 i 4 falach (#1147, ADR 0172): liczby oddziałów w kolejności wejścia; null: najwyżej dwie fale. Tylko dla serwera.';

drop function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint);
drop function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid);

-- Start ataku z wielkościami fal.
create function public.begin_attack(p_attacker uuid, p_defender uuid, p_bot smallint, p_army jsonb,
  p_battle_seed bigint, p_front smallint default null, p_revenge uuid default null,
  p_waves smallint[] default null)
returns table (
  attack_id uuid,
  map_seed bigint,
  battle_seed bigint,
  castle jsonb,
  defense jsonb,
  front smallint,
  squad_limit smallint,
  waves smallint[]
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
  v_bot_age smallint;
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
  -- #41 (ADR 0105): Odwet tylko na gracza
  if p_revenge is not null and p_defender is null then
    raise exception 'bad_target' using errcode = 'P0001';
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

  select p.age, p.attack_rating, p.bots_beaten into v_age, v_rating, v_beaten from public.players p where p.id = p_attacker;
  if not found then
    raise exception 'attacker_not_found' using errcode = 'P0001';
  end if;
  -- #41 (ADR 0105): Odwet na napastnika z ataku p_revenge; po blokadzie wiersza atakującego, więc dwa równoległe
  -- starty Odwetu tego samego gracza nie przejdą obok limitu raz na 24 h
  if p_revenge is not null and private.revenge_target(p_attacker, p_revenge) is distinct from p_defender then
    raise exception 'bad_target' using errcode = 'P0001';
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

  -- armia: [[rodzaj, liczba], ...] w kolejności wejścia; MAX_SQUADS_BY_AGE = [5, 6, 7, 8, 8, 8], SQUAD_SIZE = 10.
  -- #691 (ADR 0070): z samym `p_front` armia ma najwyżej 2 fale, 1. fala to `p_front` pierwszych oddziałów
  -- (1..limit epoki), a 2. fala reszta (do limitu epoki). Bez `p_front` (starszy klient) cała armia w limicie epoki.
  -- #1147 (ADR 0172): przy 3 i ATTACK_WAVES = 4 falach `p_waves` to liczby oddziałów w falach: każda 1..limit epoki,
  -- pierwsza równa `p_front`, a razem cała armia.
  if p_army is null or jsonb_typeof(p_army) <> 'array' then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  v_limit := (array[5, 6, 7, 8, 8, 8])[least(greatest(v_age, 0), 5) + 1];
  v_squads := jsonb_array_length(p_army);
  if v_squads < 1 or (p_front is null and v_squads > v_limit)
      or (p_front is not null and (p_front < 1 or p_front > v_limit or p_front > v_squads
        or (p_waves is null and v_squads - p_front > v_limit))) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  if p_waves is not null and (p_front is null or array_ndims(p_waves) is distinct from 1
      or array_length(p_waves, 1) not between 3 and 4 or p_waves[1] is distinct from p_front
      or exists (select 1 from unnest(p_waves) as w(size) where w.size is null or w.size < 1 or w.size > v_limit)
      or (select sum(w.size) from unnest(p_waves) as w(size)) is distinct from v_squads::bigint) then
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

  -- #249: limit miejsc i utrzymania z kopii zamku atakującego na serwerze (#691: suma wszystkich fal) (Recruitment.army_limit,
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
    -- #608 (ADR 0082): i nie z epoki wyższej niż gracza (BotRoster.last_visible), także przez API
    select b.map_seed, b.age into v_seed, v_bot_age from public.bot_castles b where b.idx = p_bot;
    if p_bot > v_beaten or v_bot_age > v_age then
      raise exception 'bot_locked' using errcode = 'P0001';
    end if;
    if v_seed is null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
  else
    select p.age, p.defense_rating into d_age, d_rating from public.players p where p.id = p_defender;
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
    -- #41 (ADR 0105): Odwet omija tarczę i zasięg Elo, ale nie epokę; złota nie daje, więc kopia zamku do bitwy
    -- ma 0 złota (łup liczony z kopii w end_attack, attack_loot i na telefonie daje wtedy 0 złota)
    if p_revenge is null
        and exists (select 1 from public.shields s where s.player_id = p_defender and s.until > now()) then
      raise exception 'target_shielded' using errcode = 'P0001';
    end if;
    -- #383: tylko ta sama epoka (ADR 0010)
    -- #811 (ADR 0095, ADR 0154): Elo obrony celu w zasięgu Elo ataku atakującego (±100 albo dalej, gdy w ±100 jest
    -- mniej niż 3 dostępnych celów), ten sam co w match_targets; d_rating jest z players, więc nie null
    if d_age <> v_age or (p_revenge is null and abs(d_rating - v_rating) > private.match_reach(p_attacker)) then
      raise exception 'target_out_of_range' using errcode = 'P0001';
    end if;
    if p_revenge is not null and jsonb_typeof(v_castle -> 'economy' -> 'amounts') = 'array'
        and jsonb_array_length(v_castle -> 'economy' -> 'amounts') >= 4 then
      v_castle := jsonb_set(v_castle, '{economy,amounts,3}', '0'::jsonb);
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
    defense_snapshot, castle_snapshot, attacker_front, attacker_squad_limit, revenge_of,
    attacker_waves)
  values (p_attacker, p_defender, p_bot, v_seed, p_battle_seed, p_army, v_defense, v_castle, p_front,
    case when p_front is not null then v_limit end, p_revenge, p_waves)
  returning id into v_id;

  return query select v_id, v_seed, p_battle_seed, v_castle, v_defense, p_front,
    case when p_front is not null then v_limit end, p_waves;
end;
$$;

comment on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[]) is
  'Start ataku (#25, #249, #81, #274, #383, #386, #691, #608, #811, #41): zamek-bot tylko odblokowany (bot_idx <= players.bots_beaten) i nie z epoki wyższej niż atakujący (ADR 0082), cel-gracz z tej samej epoki i Elo obrony w zasięgu Elo ataku (private.match_reach: ±100, a gdy w ±100 jest mniej niż 3 dostępnych celów, do trzeciego najbliższego, jak match_targets, ADR 0154), limit 10 startów na 10 minut, zamek atakującego i obrońcy w limitach surowców (#274), obrona celu równa obronie z zamku (#421), armia z zamku atakującego bez garnizonu Dworu w limicie miejsc i utrzymania żywności, w limicie oddziałów epoki albo w dwóch falach po limit epoki (p_front, #691), a z p_waves w 3 albo 4 (#1147), cel bez tarczy (Odwet p_revenge: mimo tarczy i Elo, kopia zamku z 0 złota, #41), bez innego ataku w toku i bez ataku w weryfikacji (#284); zwraca seedy, kopię zamku z czekającym łupem, obronę i fale. Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[]) from public, anon, authenticated;
grant execute on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[]) to service_role;

-- Start ataku na zamek-bota z planem i wielkościami fal.
create function public.begin_bot_attack(p_attacker uuid, p_bot smallint, p_army jsonb, p_battle_seed bigint,
  p_plan jsonb, p_general integer, p_sim_version integer, p_front smallint default null, p_side smallint default null,
  p_waves smallint[] default null)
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
  side smallint,
  waves smallint[]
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
  from public.begin_attack(p_attacker, null, p_bot, p_army, p_battle_seed, p_front, null, p_waves) b;
  return query select v_id, v_seed, v_battle, l.plan, l.techs, l.general, l.ruler_perk, l.server_losses,
    l.doctrine, v_front, v_limit, l.side, p_waves
  from public.launch_attack(p_attacker, v_id, p_plan, p_general, p_sim_version, p_side) l;
end;
$$;

comment on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint, smallint[]) is
  'Start ataku na zamek-bota z zatwierdzonym planem (#413, ADR 0016): begin_attack (z falami, #691) i launch_attack w jednej transakcji; zwraca seedy oraz plan, badania, generała, perk, server_losses (#427), doktrynę (#107), fale (z p_waves 3 albo 4, #1147) i stronę startu (#601, na bocie każda) z serwera do bitwy i weryfikacji. Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint, smallint[])
  from public, anon, authenticated;
grant execute on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint, smallint[])
  to service_role;

-- Plan ataku z falami: wersja symulacji, która zna wielkości fal.
create or replace function private.attacks_check_plan_front()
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
  -- #1147 (ADR 0172): 3 i 4 fale zna dopiero pack po 0.21.0 (WAVE_SIZES_SIM_VERSION = 2101)
  if new.attacker_waves is not null and new.sim_version is not null and new.sim_version < 2101 then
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
  'Plan ataku z falami (#691, ADR 0070) tylko dla oddziałów 1. fali (rozkaz, osłona, start po oddziale) i z wersją symulacji, która zna rezerwy, a przy 3 i 4 falach (#1147) ich wielkości.';
revoke all on function private.attacks_check_plan_front() from public, anon, authenticated, service_role;

-- Powtórka obrony z wielkościami fal.
drop function public.attack_replay(uuid, uuid);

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
  waves smallint[],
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
    coalesce(a.attacker_doctrine, -1::smallint), a.attacker_front, a.attacker_squad_limit, a.attacker_waves, a.attack_side,
    a.attack_side2, a.result, a.loot, a.finished_at;
end;
$$;

comment on function public.attack_replay(uuid, uuid) is
  'Dane do powtórki zakończonej obrony (#29): kopie z chwili startu, armia, plan, badania, generał (#31), perk władcy (#32), doktryna zamku (#107), fale (#691, #1147), strona startu (#601) i drugi start (#834) atakującego. Tylko obrońca; tylko dla service_role (Edge Function attack_replay).';
revoke all on function public.attack_replay(uuid, uuid) from public, anon, authenticated;
grant execute on function public.attack_replay(uuid, uuid) to service_role;

-- Job workera z wielkościami fal.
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
    -- #1147: wielkości fal przy 3 i 4 falach (null: najwyżej dwie)
    'waves', to_jsonb(a.attacker_waves),
    -- #601: strona startu (null: strona domyślna, bitwa jak dotąd)
    'side', a.attack_side,
    -- #834: drugi start (null: bez drugiego startu, bitwa jak dotąd)
    'side2', a.attack_side2,
    -- #872: władcy sezonowi z chwili startu (null: Kasztelan albo atak sprzed migracji, bitwa jak dotąd)
    'attacker_ruler', a.attacker_ruler, 'defender_ruler', a.defender_ruler);
end;
$$;

revoke all on function private.claim_verification(text) from public, anon, authenticated;
grant execute on function private.claim_verification(text) to verifier;
