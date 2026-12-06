-- #41 (ADR 0105): Odwet. Raz na 24 h gracz może zaatakować gracza, który go napadł, mimo jego tarczy.
--
-- - `attacks.revenge_of`: atak, który ten atak mści. Każdy atak można pomścić raz (indeks unikalny), a limit
--   raz na 24 h liczy się od startu ataku odwetowego (także porzuconego).
-- - Pomścić można zakończony atak gracza na mój zamek ze skutkami, zakończony w ostatnich 24 h, który sam nie był
--   Odwetem, gdy napastnik ma zamek i jest w mojej epoce (ADR 0010). Klient wskazuje Odwet id ataku z historii,
--   a nie id gracza; napastnika ustala serwer (`private.revenge_target`).
-- - `begin_attack` dostaje `p_revenge`: omija tarczę i Elo ±100, reszta warunków bez zmian. Odwet nie daje złota:
--   kopia zamku do bitwy ma 0 złota, więc łup liczony z kopii (end_attack, attack_loot, telefon) ma 0 złota.
--   Ciało skopiowane z `20261212100000_elo_matching.sql`.
-- - `revenge_card`: karta celu Odwetu (jak w `match_targets`, szacowany łup bez złota). Karta liczy się we wspólnej
--   `private.target_card`, z której korzysta też `match_targets` (ciało z `20261212100000_elo_matching.sql`).
-- - `defense_history` dostaje `revenge_s` (za ile sekund można pomścić ten atak: 0 teraz, null wcale) i
--   `was_revenge` (ten atak był Odwetem). Ciało z `20261201150000_attack_retention.sql`.

alter table public.attacks add column revenge_of uuid references public.attacks (id) on delete set null;
comment on column public.attacks.revenge_of is 'Odwet (#41, ADR 0105): atak, który ten atak mści; null dla zwykłego ataku.';
create unique index attacks_revenge_of_key on public.attacks (revenge_of) where revenge_of is not null;
create index attacks_revenge_attacker_idx on public.attacks (attacker_id, started_at) where revenge_of is not null;

-- REVENGE_COOLDOWN = 24 h: za ile sekund gracz może zacząć następny Odwet (0: teraz)
create function private.revenge_wait_s(p_player uuid)
returns integer
language sql
stable
set search_path = ''
as $$
  select coalesce(greatest(0, ceil(extract(epoch from
    max(a.started_at) + interval '24 hours' - now())))::integer, 0)
  from public.attacks a
  where a.attacker_id = p_player and a.revenge_of is not null and a.started_at > now() - interval '24 hours'
$$;

revoke all on function private.revenge_wait_s(uuid) from public, anon, authenticated;
grant execute on function private.revenge_wait_s(uuid) to service_role;

-- Czy atak `a` gracz `p_player` (obrońca) może pomścić, pomijając limit raz na 24 h i to, czy ktoś już go pomścił.
-- REVENGE_WINDOW = 24 h od końca ataku.
create function private.revenge_open(a public.attacks, p_player uuid)
returns boolean
language sql
stable
set search_path = ''
as $$
  select p_player is not null
    and a.defender_id = p_player
    and a.attacker_id is not null
    and a.status = 'finished'
    -- jak w defense_history: atak bez skutków (weryfikacja w toku albo nieudana) nie liczy się
    and (a.outcome_applied_at is not null or a.verification is null)
    and a.finished_at > now() - interval '24 hours'
    -- Odwetu nie da się pomścić (bez ataków w kółko mimo tarcz)
    and a.revenge_of is null
    -- napastnik ma zamek i jest w epoce obrońcy (ADR 0010)
    and exists (select 1 from public.players p, public.players me, public.castles c
      where p.id = a.attacker_id and me.id = p_player and p.age = me.age and c.player_id = p.id
        and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0)
$$;

revoke all on function private.revenge_open(public.attacks, uuid) from public, anon, authenticated;
grant execute on function private.revenge_open(public.attacks, uuid) to service_role;

-- Napastnik z ataku `p_attack`, którego Odwet gracz `p_player` może teraz zacząć; inaczej wyjątek:
-- revenge_not_found (nie ten atak, za stary, bez napastnika w epoce), revenge_taken (już pomszczony),
-- revenge_cooldown (Odwet w ostatnich 24 h).
create function private.revenge_target(p_player uuid, p_attack uuid)
returns uuid
language plpgsql
stable
set search_path = ''
as $$
declare
  a public.attacks;
begin
  select * into a from public.attacks t where t.id = p_attack;
  if not found or not private.revenge_open(a, p_player) then
    raise exception 'revenge_not_found' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.attacks r where r.revenge_of = p_attack) then
    raise exception 'revenge_taken' using errcode = 'P0001';
  end if;
  if private.revenge_wait_s(p_player) > 0 then
    raise exception 'revenge_cooldown' using errcode = 'P0001';
  end if;
  return a.attacker_id;
end;
$$;

revoke all on function private.revenge_target(uuid, uuid) from public, anon, authenticated;
grant execute on function private.revenge_target(uuid, uuid) to service_role;

-- Karta celu (#24, #27, #293): wspólna dla doboru (match_targets) i Odwetu (revenge_card)
create function private.target_card(p_id uuid)
returns table (
  player_id uuid,
  nickname text,
  castle_name text,
  ruler text,
  age smallint,
  rating integer,
  map_seed bigint,
  footprint jsonb,
  loot integer[],
  strength integer
)
language sql
stable
set search_path = ''
as $$
  select
    p.id,
    p.nickname,
    left(c.data -> 'profile' ->> 'castle_name', 16),
    left(coalesce(c.data -> 'profile' ->> 'ruler', ''), 20),
    p.age,
    -- karta celu pokazuje ranking obrony (#27): atakujący mierzy się z obroną celu
    p.defense_rating,
    c.map_seed,
    -- zarys budynków: wpis zapisu [id, rodzaj, poziom, x, y, szer., wys.] → [x, y, szer., wys.]
    coalesce((
      select jsonb_agg(jsonb_build_array(e.v -> 3, e.v -> 4, e.v -> 5, e.v -> 6) order by e.ord)
      from jsonb_array_elements(
        case when jsonb_typeof(c.data -> 'grid' -> 'buildings') = 'array'
          then c.data -> 'grid' -> 'buildings' else '[]'::jsonb end
      ) with ordinality as e(v, ord)
      -- CASE, bo SQL nie gwarantuje kolejności warunków w AND (długość skalara rzuca błąd)
      where e.ord <= 400
        and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
    ), '[]'::jsonb),
    -- szacowany łup: LOOT_ESTIMATE_PERCENT = 5 procent zapasów (połowa chroniona × 20 procent łupu
    -- × co najmniej 50 procent zniszczeń po wygranej, jak BattleResult), w dół do pełnych dziesiątek,
    -- żeby karta nie zdradzała dokładnego stanu magazynu
    array(
      select (greatest(0, least(coalesce(
        case when jsonb_typeof(c.data -> 'economy' -> 'amounts' -> i) = 'number'
          then floor((c.data -> 'economy' -> 'amounts' ->> i)::numeric) end, 0), 10000000))::integer
        * 5 / 100 / 10 * 10)
      from generate_series(0, 3) as i
      order by i
    ),
    -- #293: siła obrony z kopii zamku i obrony na serwerze, tylko jako dolna granica przedziału
    private.strength_range_low(private.defense_strength(c.data,
      (select d.data from public.defense_layouts d where d.player_id = p.id)))
  from public.players p
  join public.castles c on c.player_id = p.id
  where p.id = p_id
    and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
$$;

revoke all on function private.target_card(uuid) from public, anon, authenticated;
grant execute on function private.target_card(uuid) to service_role;

create or replace function public.match_targets(p_attacker uuid)
returns table (
  player_id uuid,
  nickname text,
  castle_name text,
  ruler text,
  age smallint,
  rating integer,
  map_seed bigint,
  footprint jsonb,
  loot integer[],
  strength integer
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  w timestamptz;
  n integer;
begin
  if p_attacker is null then
    return;
  end if;
  -- limit sprawdzany przed zapisem: odrzucone szukanie niczego nie zmienia, więc nie zależy od tego,
  -- czy wyjątek cofnie transakcję (licznik zostaje na 20 do końca okna)
  select t.window_start, t.searches into w, n
  from private.target_searches t where t.player_id = p_attacker for update;
  if found and w >= now() - interval '10 minutes' and n >= 20 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
  insert into private.target_searches as t (player_id, window_start, searches)
  values (p_attacker, now(), 1)
  on conflict (player_id) do update set
    window_start = case when t.window_start < now() - interval '10 minutes' then now() else t.window_start end,
    searches = case when t.window_start < now() - interval '10 minutes' then 1 else t.searches + 1 end;

  return query
  with me as (
    select p.age, p.attack_rating from public.players p where p.id = p_attacker
  ), picked as (
    select p.id, row_number() over (order by random()) as ord
    from me, public.players p
    join public.castles c on c.player_id = p.id
    where p.id <> p_attacker
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
      -- #383: tylko ta sama epoka (ADR 0010)
      and p.age = me.age
      -- #811 (ADR 0095): Elo ataku atakującego wobec Elo obrony celu
      and abs(p.defense_rating - me.attack_rating) <= 100
      and not exists (
        select 1 from public.shields s where s.player_id = p.id and s.until > now()
      )
      -- #284: cel z atakiem w weryfikacji (enforce) czeka, aż wejdą skutki tamtego ataku
      and not exists (
        select 1 from public.attacks a
        where a.defender_id = p.id and a.verification = 'pending' and a.outcome_applied_at is null
      )
      and not exists (
        select 1 from public.attacks a
        where a.attacker_id = p_attacker and a.defender_id = p.id
          and a.started_at > now() - interval '24 hours'
      )
    order by random()
    limit 3
  )
  select k.* from picked x cross join lateral private.target_card(x.id) k order by x.ord;
end;
$$;

comment on function public.match_targets(uuid) is
  'Dobór przeciwnika (#24): do 3 graczy bez tarczy i bez ataku w weryfikacji (#284), ta sama epoka (#383), Elo obrony celu ±100 od Elo ataku (#811), bez ataku od p_attacker w 24 h; najwyżej 20 wywołań na 10 minut; karta (private.target_card) pokazuje ranking obrony (#27) i przedział siły obrony (#293). Tylko dla service_role (Edge Function find_targets).';
revoke all on function public.match_targets(uuid) from public, anon, authenticated;
grant execute on function public.match_targets(uuid) to service_role;

-- #41 (ADR 0105): karta celu Odwetu za atak p_attack; wyjątki jak private.revenge_target. Szacowany łup bez złota,
-- bo Odwet złota nie daje.
create function public.revenge_card(p_player uuid, p_attack uuid)
returns table (
  player_id uuid,
  nickname text,
  castle_name text,
  ruler text,
  age smallint,
  rating integer,
  map_seed bigint,
  footprint jsonb,
  loot integer[],
  strength integer
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
begin
  return query
  select k.player_id, k.nickname, k.castle_name, k.ruler, k.age, k.rating, k.map_seed, k.footprint,
    k.loot[1:3] || array[0], k.strength
  from private.target_card(private.revenge_target(p_player, p_attack)) k;
end;
$$;

comment on function public.revenge_card(uuid, uuid) is
  'Odwet (#41, ADR 0105): karta celu napastnika z ataku p_attack na p_player (jak match_targets, szacowany łup bez złota), gdy p_player może go teraz pomścić; inaczej revenge_not_found, revenge_taken albo revenge_cooldown. Tylko dla service_role (Edge Function find_targets).';
revoke all on function public.revenge_card(uuid, uuid) from public, anon, authenticated;
grant execute on function public.revenge_card(uuid, uuid) to service_role;

drop function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint);

create function public.begin_attack(p_attacker uuid, p_defender uuid, p_bot smallint, p_army jsonb,
  p_battle_seed bigint, p_front smallint default null, p_revenge uuid default null)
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
    -- #41 (ADR 0105): Odwet omija tarczę i Elo ±100, ale nie epokę; złota nie daje, więc kopia zamku do bitwy
    -- ma 0 złota (łup liczony z kopii w end_attack, attack_loot i na telefonie daje wtedy 0 złota)
    if p_revenge is null
        and exists (select 1 from public.shields s where s.player_id = p_defender and s.until > now()) then
      raise exception 'target_shielded' using errcode = 'P0001';
    end if;
    -- #383: tylko ta sama epoka (ADR 0010)
    -- #811 (ADR 0095): Elo obrony celu ±100 od Elo ataku atakującego, jak w match_targets
    if d_age <> v_age or (p_revenge is null and abs(d_rating - v_rating) > 100) then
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
    defense_snapshot, castle_snapshot, attacker_front, attacker_squad_limit, revenge_of)
  values (p_attacker, p_defender, p_bot, v_seed, p_battle_seed, p_army, v_defense, v_castle, p_front,
    case when p_front is not null then v_limit end, p_revenge)
  returning id into v_id;

  return query select v_id, v_seed, p_battle_seed, v_castle, v_defense, p_front,
    case when p_front is not null then v_limit end;
end;
$$;

comment on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid) is
  'Start ataku (#25, #249, #81, #274, #383, #386, #691, #608, #811, #41): zamek-bot tylko odblokowany (bot_idx <= players.bots_beaten) i nie z epoki wyższej niż atakujący (ADR 0082), cel-gracz z tej samej epoki i Elo obrony ±100 od Elo ataku (#811), limit 10 startów na 10 minut, zamek atakującego i obrońcy w limitach surowców (#274), obrona celu równa obronie z zamku (#421), armia z zamku atakującego bez garnizonu Dworu w limicie miejsc i utrzymania żywności, w limicie oddziałów epoki albo w dwóch falach po limit epoki (p_front, #691), cel bez tarczy (Odwet p_revenge: mimo tarczy i Elo, kopia zamku z 0 złota, #41), bez innego ataku w toku i bez ataku w weryfikacji (#284); zwraca seedy, kopię zamku z czekającym łupem, obronę i fale. Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid) from public, anon, authenticated;
grant execute on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid) to service_role;

-- zwracane kolumny się zmieniają, więc drop + create
drop function public.defense_history(uuid);

create function public.defense_history(p_player uuid)
returns table (
  id uuid,
  finished_at timestamptz,
  result jsonb,
  attacker_army jsonb,
  has_replay boolean,
  nickname text,
  defense integer,
  revenge_s integer,
  was_revenge boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  -- HISTORY_LIMIT = 10
  select a.id, a.finished_at, a.result, a.attacker_army,
    a.orders <> '[]'::jsonb and a.castle_snapshot is not null and a.defense_snapshot is not null, p.nickname,
    -- aktualna siła obrony zamku napastnika, tylko jako dolna granica przedziału; bez zamku null
    case when c.player_id is not null then private.strength_range_low(private.defense_strength(c.data,
      (select d.data from public.defense_layouts d where d.player_id = c.player_id))) end,
    -- #41: za ile sekund można pomścić ten atak (limit raz na 24 h); null, gdy nie można albo okno minie wcześniej
    case when private.revenge_open(a, p_player)
        and not exists (select 1 from public.attacks r where r.revenge_of = a.id)
        and w.s < extract(epoch from a.finished_at + interval '24 hours' - now())
      then w.s end,
    a.revenge_of is not null
  from public.attacks a
  cross join (select private.revenge_wait_s(p_player) as s) w
  left join public.players p on p.id = a.attacker_id
  left join public.castles c on c.player_id = a.attacker_id
  where p_player is not null
    and a.defender_id = p_player
    and a.status = 'finished'
    -- #431: atak w weryfikacji (enforce) albo z nieudaną weryfikacją nie ma skutków, więc go nie pokazujemy;
    -- atak bez weryfikacji (off, sprzed #284) skutki ma zawsze
    and (a.outcome_applied_at is not null or a.verification is null)
  order by a.finished_at desc, a.id
  limit 10
$$;

comment on function public.defense_history(uuid) is
  'Historia obron (#328): 10 ostatnich zakończonych ataków na p_player ze skutkami (outcome_applied_at, #431) z nickiem napastnika, jego armią i przedziałem siły obrony jego zamku (#293); has_replay tylko z planem i kopiami (#484); revenge_s: za ile sekund można pomścić atak (0 teraz, null wcale) i was_revenge: atak był Odwetem (#41). Tylko dla service_role (Edge Function defense_history).';

revoke all on function public.defense_history(uuid) from public, anon, authenticated;
grant execute on function public.defense_history(uuid) to service_role;
