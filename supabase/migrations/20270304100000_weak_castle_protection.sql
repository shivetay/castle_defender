-- Słabsze zamki poza zasięgiem mocnych graczy i ochrona nowego gracza do gotowości zamku (#1185, ADR 0181).
--
-- 1. Dobór patrzy na siłę zamku. Cel ma co najmniej 10% siły obrony atakującego, a braki do 3 celów z Elo ±100
--    uzupełniają zamki o najbliższej sile, nie o najbliższym Elo (zmienia ADR 0154): przy Elo pierwsi szli gracze,
--    których nikt jeszcze nie atakował. Rozbudowany zamek (15 budynków albo epoka II) liczy się do progu jak siła 50,
--    żeby brak obrony nie chronił przed atakami. Dobór, zwiad i start ataku liczą to tymi samymi funkcjami w `private`.
--    Odwet (#41) bez zmian.
-- 2. Ochrona nowego gracza (zmienia ADR 0166) trwa co najmniej 24 h, a potem do gotowości zamku: siła obrony 50,
--    15 budynków albo epoka II. Do tego czasu `until` to `infinity`, więc dobór i wyzwalacz `attacks_newcomer`
--    działają bez zmian. Gotowość liczy się raz. Wygrana 5. fala samouczka już ochrony nie kończy.
--
-- Siła zamku (`private.defense_strength`, ok. 1 ms) liczy się przy zapisie zamku i czeka w `private.castle_strength`,
-- bo dobór porównuje wszystkie zamki epoki. Migracja, która zmienia wagi siły albo próg rozbudowy, musi ją przeliczyć.
-- Nowe dane gracza: siła obrony zamku (liczba z jego zapisu) i najwcześniejszy koniec ochrony; znikają z kontem.
-- pgTAP: `supabase/tests/database/weak_castle_protection_test.sql`, `elo_matching_test.sql`,
-- `newcomer_protection_test.sql`.
-- `match_targets` przepisane z `20270215100000_scouted_target.sql`, a `begin_attack`
-- z `20270223100000_attack_four_waves.sql`; zmienił się tylko warunek zasięgu.

-- ---------------------------------------------------------------------------------------------
-- Siła zamku
-- ---------------------------------------------------------------------------------------------

create function private.castle_grown(p_castle jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  -- GROWN_BUILDINGS = 15 albo epoka II. CASE, bo długość skalara rzuca błąd, a epoka ma się liczyć dopiero na końcu.
  select case
    when case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
      then jsonb_array_length(p_castle -> 'grid' -> 'buildings') >= 15 else false end then true
    else private.castle_age(p_castle) >= 1 end
$$;
comment on function private.castle_grown(jsonb) is
  'Czy zamek jest rozbudowany (ADR 0181): 15 budynków albo epoka II. Kończy ochronę nowego gracza i ogranicza próg siły w doborze.';
revoke all on function private.castle_grown(jsonb) from public, anon, authenticated, service_role;

create table private.castle_strength (
  player_id uuid primary key references public.players (id) on delete cascade,
  strength integer not null check (strength >= 0),
  grown boolean not null
);
comment on table private.castle_strength is
  'Siła obrony zamku (private.defense_strength) i czy jest rozbudowany (private.castle_grown), do doboru (ADR 0181). Zapisuje tylko wyzwalacz castles_strength.';
alter table private.castle_strength enable row level security;
revoke all on private.castle_strength from public, anon, authenticated, service_role;
grant select on private.castle_strength to service_role;

insert into private.castle_strength (player_id, strength, grown)
select c.player_id, private.defense_strength(c.data, null), private.castle_grown(c.data) from public.castles c;

-- ---------------------------------------------------------------------------------------------
-- Ochrona nowego gracza
-- ---------------------------------------------------------------------------------------------

alter table public.newcomer_protection add column min_until timestamptz not null default now();
comment on column public.newcomer_protection.min_until is
  'Ochrona z gotowości zamku nie skończy się wcześniej niż tu (24 h od pierwszego zapisu, ADR 0181).';
comment on table public.newcomer_protection is
  'Ochrona nowego gracza (ADR 0166, ADR 0181): do `until` nikt go nie zaatakuje; `infinity`: aż zamek będzie gotowy. Jeden wiersz na konto; klient może ją tylko skończyć.';

-- Trwające ochrony przechodzą na nową regułę. Skończone zostają skończone.
update public.newcomer_protection set min_until = until;
update public.newcomer_protection n set until = 'infinity'
from private.castle_strength s
-- READY_STRENGTH = 50
where s.player_id = n.player_id and n.until > now() and s.strength < 50 and not s.grown;

create or replace function private.castles_newcomer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- NEWCOMER_HOURS = 24
  insert into public.newcomer_protection (player_id, until, min_until)
  values (new.player_id, 'infinity', now() + interval '24 hours')
  on conflict (player_id) do nothing;
  return null;
end;
$$;
comment on function private.castles_newcomer() is
  'Pierwszy zapis zamku przez gracza zaczyna ochronę, raz na konto: co najmniej 24 h i do gotowości zamku (ADR 0181).';

-- Nazwa po `castles_newcomer`: wyzwalacze idą alfabetycznie, więc pierwszy zapis ma już wiersz ochrony.
-- SECURITY DEFINER, bo klient zapisujący zamek nie ma prawa do obu tabel w tym zakresie.
create function private.castles_strength()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_strength integer;
  v_grown boolean;
begin
  -- zwykły zapis zmienia tylko zapasy i czas, a siła dużego zamku liczy się ok. 24 ms
  if tg_op = 'UPDATE'
      and old.data -> 'grid' -> 'buildings' is not distinct from new.data -> 'grid' -> 'buildings'
      and old.data -> 'recruitment' -> 'squads' is not distinct from new.data -> 'recruitment' -> 'squads'
      and old.data -> 'defense' is not distinct from new.data -> 'defense'
      and old.data -> 'research' -> 'done' is not distinct from new.data -> 'research' -> 'done'
      and exists (select 1 from private.castle_strength s where s.player_id = new.player_id) then
    return null;
  end if;
  v_strength := private.defense_strength(new.data, null);
  v_grown := private.castle_grown(new.data);
  insert into private.castle_strength as s (player_id, strength, grown) values (new.player_id, v_strength, v_grown)
  on conflict (player_id) do update set strength = excluded.strength, grown = excluded.grown
    where (s.strength, s.grown) is distinct from (excluded.strength, excluded.grown);
  -- READY_STRENGTH = 50
  if v_strength >= 50 or v_grown then
    update public.newcomer_protection n set until = greatest(n.min_until, now())
    where n.player_id = new.player_id and n.until = 'infinity';
  end if;
  return null;
end;
$$;
comment on function private.castles_strength() is
  'Po zapisie, który zmienia budynki, wojsko, obronę albo badania: siła obrony do doboru i koniec ochrony nowego gracza, gdy zamek jest gotowy (ADR 0181).';
revoke all on function private.castles_strength() from public, anon, authenticated, service_role;

create trigger castles_strength
  after insert or update of data on public.castles
  for each row
  execute function private.castles_strength();

-- Koniec samouczka nie kończy już ochrony.
drop trigger pve_wave_runs_newcomer on public.pve_wave_runs;
drop function private.pve_wave_runs_newcomer();

create or replace function public.newcomer_protection_left()
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  -- najwyżej 24 h: ochrona do gotowości zamku nie ma końca, a starsze wersje gry znają tylko tyle
  select coalesce(
    (select greatest(0, ceil(extract(epoch from least(n.until, now() + interval '24 hours') - now())))::integer
      from public.newcomer_protection n where n.player_id = (select auth.uid())),
    -- bez wiersza i bez zamku ochrona dopiero się zacznie
    case when exists (select 1 from public.castles c where c.player_id = (select auth.uid())) then 0 else 86400 end)
$$;
comment on function public.newcomer_protection_left() is
  'Ile sekund ochrony nowego gracza zostało wołającemu (ADR 0166, ADR 0181), najwyżej 86400; tyle jest też przed pierwszym zapisem zamku i dopóki ochrona czeka na gotowość zamku.';

-- ---------------------------------------------------------------------------------------------
-- Dobór
-- ---------------------------------------------------------------------------------------------

create function private.match_gap(p_elo integer, p_strength integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  -- MATCH_ELO_RANGE = 100
  select case when abs(p_elo) <= 100 then abs(p_elo) else least(101 + abs(p_strength)::bigint, 2147483646)::integer end
$$;
comment on function private.match_gap(integer, integer) is
  'Odległość celu w doborze (ADR 0181) z różnicy Elo i różnicy siły: w ±100 różnica Elo (0..100), dalej 101 i różnica siły zamków.';
revoke all on function private.match_gap(integer, integer) from public, anon, authenticated;
grant execute on function private.match_gap(integer, integer) to service_role;

create function private.match_fair(p_attacker_strength integer, p_target_strength integer, p_target_grown boolean)
returns boolean
language sql
immutable
set search_path = ''
as $$
  -- MIN_TARGET_PERCENT = 10, GROWN_STRENGTH = 50
  select greatest(p_target_strength, case when p_target_grown then 50 else 0 end)::bigint * 100 >= p_attacker_strength::bigint * 10
$$;
comment on function private.match_fair(integer, integer, boolean) is
  'Czy cel nie jest za słaby dla atakującego (ADR 0181): co najmniej 10% jego siły obrony, a rozbudowany zamek (private.castle_grown) liczy się jak siła 50.';
revoke all on function private.match_fair(integer, integer, boolean) from public, anon, authenticated;
grant execute on function private.match_fair(integer, integer, boolean) to service_role;

create or replace function private.match_candidates(p_attacker uuid)
returns table (id uuid, gap integer)
language sql
stable
set search_path = ''
as $$
  select p.id, private.match_gap(p.defense_rating - me.attack_rating, coalesce(ps.strength, 0) - coalesce(ms.strength, 0))
  from public.players me
  left join private.castle_strength ms on ms.player_id = me.id
  join public.players p on p.age = me.age and p.id <> me.id
  join public.castles c on c.player_id = p.id
  left join private.castle_strength ps on ps.player_id = p.id
  where me.id = p_attacker
    and private.match_fair(coalesce(ms.strength, 0), coalesce(ps.strength, 0), coalesce(ps.grown, false))
    and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
    and not exists (
      select 1 from public.shields s where s.player_id = p.id and s.until > now()
    )
    -- ADR 0166: nowy gracz w ochronie nie jest celem
    and not exists (
      select 1 from public.newcomer_protection n where n.player_id = p.id and n.until > now()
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
$$;
comment on function private.match_candidates(uuid) is
  'Dostępne cele doboru (#24, ADR 0181): gracze z tej samej epoki (#383) z nazwanym zamkiem i co najmniej 10% siły p_attacker, bez tarczy, bez ochrony nowego gracza (ADR 0166), bez ataku w weryfikacji (#284) i bez ataku od p_attacker w 24 h; gap z private.match_gap.';
comment on function private.match_reach(uuid) is
  'Zasięg doboru atakującego (ADR 0154, ADR 0181): największa odległość (private.match_gap), którą dobór może pokazać i start ataku przyjmie: 100 (Elo ±100) albo trzecia najmniejsza, gdy w ±100 jest mniej niż 3 dostępnych celów, bez limitu przy mniej niż 3 celach.';

create function private.match_open(p_attacker uuid, p_defender uuid)
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce((
    select private.match_fair(coalesce(ms.strength, 0), coalesce(ps.strength, 0), coalesce(ps.grown, false))
      and private.match_gap(p.defense_rating - me.attack_rating, coalesce(ps.strength, 0) - coalesce(ms.strength, 0))
        <= private.match_reach(p_attacker)
    from public.players me
    left join private.castle_strength ms on ms.player_id = me.id
    join public.players p on p.id = p_defender
    left join private.castle_strength ps on ps.player_id = p.id
    where me.id = p_attacker), false)
$$;
comment on function private.match_open(uuid, uuid) is
  'Czy siła i odległość p_defender mieszczą się w doborze p_attacker (ADR 0181). Tarczę, epokę i inne warunki begin_attack sprawdza osobno, bo mają własne kody błędów.';
revoke all on function private.match_open(uuid, uuid) from public, anon, authenticated;
grant execute on function private.match_open(uuid, uuid) to service_role;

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
  strength integer,
  showcase jsonb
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
  v_scouted uuid;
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

  -- ADR 0162: ostatnio zwiadowany gracz ma pierwszą kartę; następny zwiad na gracza go zastępuje
  select m.defender_id into v_scouted from private.scout_missions m
  where m.attacker_id = p_attacker
  order by m.started_at desc
  limit 1;

  return query
  with picked as (
    -- cele z Elo ±100 losowo i pierwsze, potem najbliższa siła (ADR 0181, remis losowo), tylko z zasięgu;
    -- zasięg w podzapytaniu, żeby policzył się raz, a nie dla każdego celu
    select c.id, row_number() over (
      order by case when c.id = v_scouted then 0 else 1 end, case when c.gap <= 100 then 0 else c.gap end, random()) as ord
    from private.match_candidates(p_attacker) c
    where c.gap <= (select private.match_reach(p_attacker))
    order by ord
    limit 3
  )
  select k.* from picked x cross join lateral private.target_card(x.id) k order by x.ord;
end;
$$;

comment on function public.match_targets(uuid) is
  'Dobór przeciwnika (#24): do 3 graczy z private.match_candidates w zasięgu private.match_reach; pierwszy jest ostatnio zwiadowany gracz (ADR 0162), potem losowo z Elo obrony ±100 od Elo ataku (#811), reszta o najbliższej sile zamku (ADR 0181); najwyżej 20 wywołań na 10 minut; karta: private.target_card. Tylko dla service_role (Edge Function find_targets).';

create or replace function public.begin_attack(p_attacker uuid, p_defender uuid, p_bot smallint, p_army jsonb,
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
  v_beaten smallint;
  v_bot_age smallint;
  v_own jsonb;
  d_age smallint;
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

  select p.age, p.bots_beaten into v_age, v_beaten from public.players p where p.id = p_attacker;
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
    select p.age into d_age from public.players p where p.id = p_defender;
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
    -- #1185 (ADR 0181): cel nie za słaby i w zasięgu doboru (private.match_open), ta sama reguła co w match_targets
    if d_age <> v_age or (p_revenge is null and not private.match_open(p_attacker, p_defender)) then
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
  'Start ataku (#25, #249, #81, #274, #383, #386, #691, #608, #811, #41): zamek-bot tylko odblokowany (bot_idx <= players.bots_beaten) i nie z epoki wyższej niż atakujący (ADR 0082), cel-gracz z tej samej epoki i w zasięgu doboru (private.match_open: co najmniej 10% siły atakującego, Elo ±100, a gdy takich celów jest mniej niż 3, do trzeciego o najbliższej sile, jak match_targets, ADR 0181), limit 10 startów na 10 minut, zamek atakującego i obrońcy w limitach surowców (#274), obrona celu równa obronie z zamku (#421), armia z zamku atakującego bez garnizonu Dworu w limicie miejsc i utrzymania żywności, w limicie oddziałów epoki albo w dwóch falach po limit epoki (p_front, #691), a z p_waves w 3 albo 4 (#1147), cel bez tarczy (Odwet p_revenge: mimo tarczy i Elo, kopia zamku z 0 złota, #41), bez innego ataku w toku i bez ataku w weryfikacji (#284); zwraca seedy, kopię zamku z czekającym łupem, obronę i fale. Tylko dla service_role (Edge Function start_attack).';
