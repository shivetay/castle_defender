-- Pomocnicy oddziałów (#1343, ADR 0234): Drabiniarz (21), Cyrulik (43), Cieśla (20), Kopacz (12) i Kot (22) idą w ataku jak
-- Dobosz (62): wpis armii [rodzaj, 1] zaraz za oddziałem, któremu pomagają, w tej samej fali, poza limitem oddziałów.
--
-- 1. Układ armii. Najwyżej jeden pomocnik na oddział, 4 na falę (MAX_WAVE_HELPERS), a wśród nich 2 Doboszów
--    (`private.army_waves_ok`, jak AttackPlan.helpers_ok). Kto komu pomaga: `private.helper_fits` (AttackPlan.helper_fits).
--    Starsza gra (symulacja poniżej 3000) wysyła te jednostki jako zwykłe oddziały i liczy bitwę swoim packiem, więc dla niej
--    zostaje dawny limit. `begin_attack` wersji nie zna i przyjmuje oba układy, a `attacks_check_helpers` przy
--    zapisie `sim_version` żąda właściwego (`bad_army`): nowa gra nie wyśle oddziału Cieśli, a stara nie ominie limitu fali.
-- 2. Kilku pomocników może zejść z jednego oddziału zamku. `attacks_attacker_squads` przypisuje im ten sam oddział, dopóki
--    ktoś w nim został, a `attacks_army_losses` sumuje poległych w oddziale. Czy starczy jednostek, dalej pilnuje
--    `begin_attack` (`army_not_owned`).
-- 3. Łup: pomocnicy stoją na polu ponad limitem oddziałów, więc ich udźwig liczy się zawsze (po 1 jednostce, najwyżej 4 na falę).
-- 4. Rozkazu w planie pomocnik nie ma (`bad_plan`).
--
-- Bezpieczeństwo: klient dalej wysyła tylko skład; układ, własność jednostek, straty i łup liczy serwer. Nowe funkcje są
-- w schemacie private, bez uprawnień dla `anon` i `authenticated`.

-- HELPERS (BattleConfig.HELPERS)
create function private.helper_units()
returns integer[]
language sql
immutable
set search_path = ''
as $$ select array[12, 20, 21, 22, 43, 62] $$;
revoke all on function private.helper_units() from public, anon, authenticated;
grant execute on function private.helper_units() to service_role;

-- Czy pomocnik `p_helper` może iść przy oddziale jednostek `p_host` (AttackPlan.helper_fits): Drabiniarz przy piechocie
-- lekkiej i ciężkiej (klasy 0 i 1), Kot przy MANTLET_UNITS, reszta przy ludziach (nie PIECE_UNITS). Null to nieznana jednostka.
create function private.helper_fits(p_helper integer, p_host integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_helper = any (private.helper_units()) and p_host <> all (private.helper_units())
    and case p_helper
      when 21 then private.unit_class(p_host) in (0, 1)
      when 22 then p_host = any (array[11, 12, 20, 28, 58, 59])
      else p_host <> all (array[11, 15, 22, 23, 24, 25, 26, 27, 33, 34, 35, 36, 47, 48, 49, 50, 51, 56, 57]) end, false)
$$;
revoke all on function private.helper_fits(integer, integer) from public, anon, authenticated;
grant execute on function private.helper_fits(integer, integer) to service_role;

-- Czy pomocnicy stoją dobrze w falach armii (AttackPlan.helpers_ok, slots_in): `p_sizes` to liczby wpisów w falach, `p_limit`
-- limit oddziałów epoki.
create or replace function private.army_waves_ok(p_army jsonb, p_sizes integer[], p_limit integer)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_at integer := 0;
  v_size integer;
  v_squads integer;
  v_helpers integer;
  v_drums integer;
  v_host integer;
  v_unit integer;
begin
  foreach v_size in array p_sizes loop
    v_squads := 0;
    v_helpers := 0;
    v_drums := 0;
    v_host := null;  -- pomocnik nie stoi na początku fali
    for i in v_at .. v_at + v_size - 1 loop
      v_unit := private.json_int(p_army -> i -> 0, 0, 1000)::integer;
      if v_unit = any (private.helper_units()) then
        if not private.helper_fits(v_unit, v_host) or private.json_int(p_army -> i -> 1, 1, 1) is null then
          return false;
        end if;
        v_helpers := v_helpers + 1;
        v_drums := v_drums + case when v_unit = 62 then 1 else 0 end;
      else
        v_squads := v_squads + 1;
      end if;
      v_host := v_unit;
    end loop;
    if v_squads > p_limit or v_helpers > 4 or v_drums > 2 then  -- MAX_WAVE_HELPERS = 4, MAX_WAVE_DRUMMERS = 2
      return false;
    end if;
    v_at := v_at + v_size;
  end loop;
  return true;
end;
$$;
comment on function private.army_waves_ok(jsonb, integer[], integer) is
  'Fale armii w limicie oddziałów epoki bez pomocników, a pomocnicy najwyżej 4 na falę (w tym 2 Doboszów), każdy zaraz za oddziałem, do którego pasuje (#1091, #1343). Tylko dla private.army_layout_ok.';
revoke all on function private.army_waves_ok(jsonb, integer[], integer) from public, anon, authenticated;
grant execute on function private.army_waves_ok(jsonb, integer[], integer) to service_role;

-- Liczby wpisów w falach ataku: `p_waves` przy 3 i 4 falach, inaczej 1. fala `p_front` i reszta, a bez rezerw jedna fala.
create function private.army_wave_sizes(p_squads integer, p_front smallint, p_waves smallint[])
returns integer[]
language sql
immutable
set search_path = ''
as $$
  select case when p_waves is not null then p_waves::integer[]
    when p_front is null or p_front = p_squads then array[p_squads]
    else array[p_front::integer, p_squads - p_front] end
$$;
revoke all on function private.army_wave_sizes(integer, smallint, smallint[]) from public, anon, authenticated;
grant execute on function private.army_wave_sizes(integer, smallint, smallint[]) to service_role;

-- Układ armii dla wersji symulacji `p_sim` (HELPERS_SIM_VERSION = 3000): nowa z pomocnikami, starsza ze zwykłymi oddziałami
-- w limicie epoki i bez Dobosza. Null: wersji jeszcze nie znamy, wystarczy jeden z układów.
create function private.army_layout_ok(p_army jsonb, p_sizes integer[], p_limit integer, p_sim integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select (coalesce(p_sim, 3000) >= 3000 and private.army_waves_ok(p_army, p_sizes, p_limit))
    or (coalesce(p_sim, 0) < 3000 and p_limit >= all (p_sizes)
      and not exists (select 1 from jsonb_array_elements(p_army) as x
        where jsonb_typeof(x.value) = 'array' and private.json_int(x.value -> 0, 0, 1000) = 62))
$$;
comment on function private.army_layout_ok(jsonb, integer[], integer, integer) is
  'Układ armii ataku w falach: od symulacji 3000 z pomocnikami za oddziałami (#1343), wcześniej same oddziały w limicie epoki. Tylko dla begin_attack i attacks_check_helpers.';
revoke all on function private.army_layout_ok(jsonb, integer[], integer, integer) from public, anon, authenticated;
grant execute on function private.army_layout_ok(jsonb, integer[], integer, integer) to service_role;

-- 1. fala z pomocnikami: do 8 oddziałów i 4 pomocników.
alter table public.attacks
  drop constraint attacks_attacker_front_check,
  drop constraint attacks_waves_check,
  add constraint attacks_attacker_front_check check (attacker_front between 1 and 12),
  add constraint attacks_waves_check check ((attacker_front is null) = (attacker_squad_limit is null)
    and (attacker_front is null or attacker_front <= attacker_squad_limit + 4));

-- Capacity łupu ataku z falami (z `20270610100000_drummer.sql`): do limitu epoki oddziałów o największym udźwigu dochodzą
-- wszyscy pomocnicy. Po śmierci oddziału pomocnik zostaje na polu, a z rezerwą wchodzi następny, więc na koniec może ich
-- stać więcej niż 4. W ataku starszej gry pomocnicy (poza Doboszem) to zwykłe oddziały.
create or replace function private.attack_field_capacity(a public.attacks, p_survivors jsonb)
returns bigint
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(q.c), 0)::bigint from (
    select s.c, s.helper, row_number() over (partition by s.helper order by s.c desc) as n from (
      select least(greatest(coalesce(private.json_int(p_survivors -> (x.i - 1)::integer, 0, 2147483647), 0), 0),
          coalesce(private.json_int(x.squad -> 1, 0, 10), 0))
        * private.unit_carry(coalesce(private.json_int(x.squad -> 0, 0, 1000), -1)::integer) as c,
        coalesce(private.json_int(x.squad -> 0, 0, 1000) = any (private.helper_units())
          and coalesce(a.sim_version, 3000) >= 3000 and private.json_int(x.squad -> 1, 1, 1) is not null, false) as helper
      from jsonb_array_elements(a.attacker_army) with ordinality as x(squad, i)
    ) s
  ) q
  where q.helper or q.n <= coalesce(a.attacker_squad_limit, jsonb_array_length(a.attacker_army))
$$;
revoke all on function private.attack_field_capacity(public.attacks, jsonb) from public, anon, authenticated;
grant execute on function private.attack_field_capacity(public.attacks, jsonb) to service_role;

-- Oddziały zamku za wpisami armii: wersja z `20261203120000_attack_squad_choice.sql` z pomocnikami z jednego oddziału.
create or replace function private.attacks_attacker_squads()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_own jsonb;
  v_squads jsonb;
  v_garrison bigint[];
  v_used integer[] := '{}';
  v_ids integer[] := '{}';
  v_found integer;
  v_kind bigint;
  v_count bigint;
  v_exact boolean;
  v_id integer;
  v_taken bigint;
  e jsonb;
  s jsonb;
begin
  select c.data into v_own from public.castles c where c.player_id = new.attacker_id;
  v_squads := case when jsonb_typeof(v_own -> 'recruitment' -> 'squads') = 'array'
    then v_own -> 'recruitment' -> 'squads' else '[]'::jsonb end;
  -- garnizon Dworu (zadanie GARRISON = 6) nie idzie do ataku, jak w begin_attack
  select coalesce(array_agg(private.json_int(o.value -> 0, 1, 2147483647)), '{}'::bigint[]) into v_garrison
  from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'defense' -> 'orders') = 'array'
        then v_own -> 'defense' -> 'orders' else '[]'::jsonb end) as o
  where case when jsonb_typeof(o.value) <> 'array' then false
      when jsonb_array_length(o.value) < 4 then false
      else private.json_int(o.value -> 1, 0, 100) = 6
        and private.json_int(o.value -> 0, 1, 2147483647) is not null end;
  -- wpis armii i to pierwszy wolny oddział tego rodzaju w kolejności zamku: najpierw o tej samej liczbie
  -- jednostek (wybór składu, #653), potem dowolny (Recruitment.attack_ids, AttackPick.canonical). Pomocnik (#1343), którego
  -- oddziału o 1 jednostce już nie ma, schodzi z pierwszego oddziału swojego rodzaju, w którym ktoś jeszcze został.
  for e in select x.value from jsonb_array_elements(
      case when jsonb_typeof(new.attacker_army) = 'array' then new.attacker_army else '[]'::jsonb end) as x loop
    v_found := null;
    v_kind := case when jsonb_typeof(e) = 'array' then private.json_int(e -> 0, 0, 1000) end;
    v_count := case when jsonb_typeof(e) = 'array' then private.json_int(e -> 1, 0, 10) end;
    foreach v_exact in array array[true, false] loop
      for s in select y.value from jsonb_array_elements(v_squads) as y loop
        v_id := case when jsonb_typeof(s) = 'array' and jsonb_array_length(s) >= 3
          then private.json_int(s -> 0, 1, 2147483647)::integer end;
        if v_id is null or private.json_int(s -> 1, 0, 1000) is distinct from v_kind
            or coalesce(private.json_int(s -> 2, 0, 10), 0) = 0 or v_id = any (v_garrison)
            or (v_exact and private.json_int(s -> 2, 0, 10) is distinct from v_count) then
          continue;
        end if;
        v_taken := coalesce(cardinality(array_positions(v_used, v_id)), 0);
        if v_taken = 0 or (v_count = 1 and v_kind = any (private.helper_units()) and v_taken < private.json_int(s -> 2, 0, 10)) then
          v_found := v_id;
          exit;
        end if;
      end loop;
      exit when v_found is not null;
    end loop;
    v_ids := v_ids || v_found;
    if v_found is not null then
      v_used := v_used || v_found;
    end if;
  end loop;
  new.attacker_squads := v_ids;
  new.server_losses := false;
  return new;
end;
$$;
revoke all on function private.attacks_attacker_squads() from public, anon, authenticated, service_role;

-- Straty ataku: wersja z `20270505100000_medic_tent.sql` z poległymi zsumowanymi w oddziale zamku.
create or replace function private.attacks_army_losses()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_alive jsonb;
  v_won boolean;
  v_pct integer;
begin
  if new.outcome_applied_at is not null and new.verified_result is not null
      and new.verification in ('verified', 'mismatch') then
    v_alive := new.verified_result -> 'survivors';
    v_won := coalesce(new.verified_result -> 'won' = 'true'::jsonb, false);
  else
    -- shadow (skutki z wyniku telefonu) albo failed w enforce; porzucony atak bez wyniku telefonu: wszyscy polegli
    v_alive := new.claimed_result -> 'survivors';
    v_won := coalesce(new.claimed_result -> 'won' = 'true'::jsonb, false);
  end if;
  -- #642 (ADR 0194): namiot medyka po wygranej dodaje 15 punktów (RecruitmentConfig.TENT_WOUNDED_PERCENT)
  v_pct := least(100, new.attacker_wounded_pct + case when new.attacker_tent and v_won then 15 else 0 end);
  -- #1343: pomocnicy z jednego oddziału to osobne wpisy armii, więc polegli sumują się w oddziale zamku. Jedno polecenie,
  -- bo `on conflict do nothing` pilnuje, żeby ten sam atak nie odjął strat dwa razy.
  -- #108: ranni wracają, w dół, osobno w każdym oddziale (jak Recruitment.wounded_back)
  insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
  select new.id, new.attacker_id, q.squad_id, q.fallen - (q.fallen * v_pct) / 100
  from (
    select x.squad_id, least(sum(x.sent - x.back), 10)::integer as fallen
    from (
      select s.squad_id, c.sent,
        case when jsonb_typeof(v_alive) = 'array'
          then least(greatest(coalesce(private.json_int(v_alive -> (s.i - 1)::integer, 0, 10), 0), 0), c.sent) else 0 end as back
      from unnest(new.attacker_squads) with ordinality as s(squad_id, i)
      cross join lateral (select coalesce(private.json_int(new.attacker_army -> (s.i - 1)::integer -> 1, 0, 10), 0) as sent) c
      where s.squad_id is not null and s.i <= coalesce(jsonb_array_length(new.attacker_army), 0)
    ) x
    group by x.squad_id
  ) q
  on conflict (attack_id, squad_id) do nothing;
  -- przegrana niszczy namiot; wpis powstaje też po wygranej (0), żeby telefon wiedział, że namiot wrócił
  if new.attacker_tent and new.attacker_tent_squad is not null then
    insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
    values (new.id, new.attacker_id, new.attacker_tent_squad, case when v_won then 0 else 1 end)
    on conflict (attack_id, squad_id) do nothing;
  end if;
  return null;
end;
$$;
revoke all on function private.attacks_army_losses() from public, anon, authenticated, service_role;

-- Start ataku: wersja z `20270610100000_drummer.sql` z pomocnikami w falach.
create or replace function public.begin_attack(p_attacker uuid, p_defender uuid, p_bot smallint, p_army jsonb,
  p_battle_seed bigint, p_front smallint default null, p_revenge uuid default null,
  p_waves smallint[] default null, p_tent boolean default false)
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
  -- #1343 (ADR 0234): w każdej fali do limitu epoki dochodzi najwyżej 4 pomocników (MAX_WAVE_HELPERS), każdy zaraz za
  -- swoim oddziałem; dokładnie sprawdza to niżej private.army_layout_ok
  if v_squads < 1 or (p_front is null and v_squads > v_limit + 4)
      or (p_front is not null and (p_front < 1 or p_front > v_limit + 4 or p_front > v_squads
        or (p_waves is null and v_squads - p_front > v_limit + 4))) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  if p_waves is not null and (p_front is null or array_ndims(p_waves) is distinct from 1
      or array_length(p_waves, 1) not between 3 and 4 or p_waves[1] is distinct from p_front
      or exists (select 1 from unnest(p_waves) as w(size) where w.size is null or w.size < 1 or w.size > v_limit + 4)
      or (select sum(w.size) from unnest(p_waves) as w(size)) is distinct from v_squads::bigint) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  -- wersji symulacji jeszcze nie ma, więc przechodzi układ nowy albo starszej gry; właściwy sprawdza attacks_check_helpers
  if not private.army_layout_ok(p_army, private.army_wave_sizes(v_squads, p_front, p_waves), v_limit, null) then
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
    -- #642: namiot medyka (MEDIC_TENT = 51) nie wchodzi do armii, jedzie przez `p_tent`
    if u is null or n is null or u = 51 then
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
    attacker_waves, attacker_tent)
  values (p_attacker, p_defender, p_bot, v_seed, p_battle_seed, p_army, v_defense, v_castle, p_front,
    case when p_front is not null then v_limit end, p_revenge, p_waves,
    -- #642: wolny namiot w zamku sprawdza i zapisuje wyzwalacz attacks_attacker_tent
    coalesce(p_tent, false))
  returning id into v_id;

  return query select v_id, v_seed, p_battle_seed, v_castle, v_defense, p_front,
    case when p_front is not null then v_limit end, p_waves;
end;
$$;
comment on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean) is
  'Start ataku (#25, #249, #81, #274, #383, #386, #691, #608, #811, #41): zamek-bot tylko odblokowany (bot_idx <= players.bots_beaten) i nie z epoki wyższej niż atakujący (ADR 0082), cel-gracz z tej samej epoki i w zasięgu doboru (private.match_open: co najmniej 10% siły atakującego, Elo ±100, a gdy takich celów jest mniej niż 3, do trzeciego o najbliższej sile, jak match_targets, ADR 0181), limit 10 startów na 10 minut, zamek atakującego i obrońcy w limitach surowców (#274), obrona celu równa obronie z zamku (#421), armia z zamku atakującego bez garnizonu Dworu w limicie miejsc i utrzymania żywności, w limicie oddziałów epoki albo w dwóch falach po limit epoki (p_front, #691), a z p_waves w 3 albo 4 (#1147), pomocnicy poza limitem oddziałów, najwyżej 4 na falę (w tym 2 Doboszów) i każdy zaraz za swoim oddziałem (#1091, #1343), cel bez tarczy (Odwet p_revenge: mimo tarczy i Elo, kopia zamku z 0 złota, #41), bez innego ataku w toku i bez ataku w weryfikacji (#284); zwraca seedy, kopię zamku z czekającym łupem, obronę i fale. Z p_tent z atakiem jedzie wolny namiot medyka z zamku (#642). Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean)
  from public, anon, authenticated;
grant execute on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean)
  to service_role;

-- ---- układ armii dla wersji symulacji ----

-- `begin_attack` nie zna wersji gry, więc układ z pomocnikami albo bez sprawdza się, gdy wersja trafia do ataku. Armia bez
-- jednostek z HELPERS ma w obu wersjach ten sam limit i jest już sprawdzona.
create function private.attacks_check_helpers()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_age integer;
begin
  if (new.sim_version is null and tg_op = 'INSERT') or jsonb_typeof(new.attacker_army) <> 'array' or not exists (
      select 1 from jsonb_array_elements(new.attacker_army) as x
      where jsonb_typeof(x.value) = 'array' and private.json_int(x.value -> 0, 0, 1000) = any (private.helper_units())) then
    return new;
  end if;
  select p.age into v_age from public.players p where p.id = new.attacker_id;
  if not private.army_layout_ok(new.attacker_army,
      private.army_wave_sizes(jsonb_array_length(new.attacker_army), new.attacker_front, new.attacker_waves),
      coalesce(new.attacker_squad_limit, (array[5, 6, 7, 8, 8, 8])[least(greatest(coalesce(v_age, 0), 0), 5) + 1]),
      coalesce(new.sim_version, 0)) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_check_helpers() is
  'Atak z pomocnikami (#1343): układ armii inny niż w tej wersji symulacji to bad_army.';
revoke all on function private.attacks_check_helpers() from public, anon, authenticated, service_role;

-- nazwa po `attacks_check_drummer`: Dobosz w starszej wersji dalej daje `unsupported_version`, a nie `bad_army`
create trigger attacks_check_helpers
  before insert or update of attacker_army, sim_version on public.attacks
  for each row execute function private.attacks_check_helpers();

-- Rozkaz dla pomocnika: następca `attacks_check_drummer_orders` dla wszystkich pomocników. W ataku starszej gry Drabiniarz,
-- Cyrulik, Cieśla, Kopacz i Kot mają swoje rozkazy.
drop trigger attacks_check_drummer_orders on public.attacks;
drop function private.attacks_check_drummer_orders();
create function private.attacks_check_helper_orders()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if jsonb_typeof(new.orders) = 'array' and exists (
      select 1 from jsonb_array_elements(new.orders) as o
      cross join lateral (select private.json_int(new.attacker_army
        -> (private.json_int(o.value -> 'squad', 1, 1000) - 1)::integer -> 0, 0, 1000) as unit) as t
      where t.unit = 62 or (new.sim_version >= 3000 and t.unit = any (private.helper_units()))) then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_check_helper_orders() is
  'Plan ataku z rozkazem dla pomocnika (#1091, #1343): bad_plan.';
revoke all on function private.attacks_check_helper_orders() from public, anon, authenticated, service_role;

create trigger attacks_check_helper_orders
  before insert or update of orders on public.attacks
  for each row execute function private.attacks_check_helper_orders();
