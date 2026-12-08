-- Dar władcy: nagroda za codzienne logowanie przez 7 dni z kołem jarmarcznym (#49, ADR 0119).
--
-- Gracz odbiera dar online, raz na dobę. Doba zaczyna się o północy Europe/Warsaw na zegarze serwera (jak limity
-- reklam, `private.ad_day_start`). Kolejny dzień serii daje odbiór w dobie zaraz po poprzednim odbiorze; opuszczona
-- doba cofa serię do dnia 1, a po dniu 7 seria zaczyna się od nowa. Seria leży w `public.login_reward_streaks`
-- i przechodzi przez sezony (nie znika z resetem zamku).
--
-- Konfiguracja (dni, pola, ilości, wagi, mnożnik epoki, pule towarów) to jeden wiersz `public.login_reward_settings`
-- z jsonb pod twardymi granicami (CHECK `private.login_reward_config_problem`): złoto 0..100, drewno, kamień
-- i żywność 0..5000, towary 0..100 sztuk, przyspieszenie budowy 5..50 %, waga 1..100, dzień ma 1 pole (stała
-- paczka albo jedno losowanie) albo 2..8 pól koła. Gracz nie czyta ustawień: widzi pola dnia bez wag przez
-- `login_reward_status`. Panel admina (#911) dołoży RPC `admin_login_reward_*` z `public.is_admin()` i log zmian;
-- wiersz ma już `updated_at` i `updated_by`.
--
-- Kształt `config`:
--   days: 7 tablic pól; pole: weight (wymagana), name i name_en (napis 1..24), wood, stone, food, gold, goods
--     ({towar: sztuki}, do 4 towarów), production i weapons ([min, max] sztuk losowego towaru z puli), build (procent
--     pozostałego czasu zlecenia budowy w toku);
--   age_multiplier: drewno, kamień i żywność razy numer epoki zamku (I = 1); złoto i towary bez mnożnika;
--   ammo, ammo_multiplier: towary-amunicja z puli liczone razy mnożnik (1..5);
--   pools: production i weapons, po 4 tablice towarów (GoodsConfig.Good) nowych w epokach I..IV; losuje się z epoki
--     zamku albo wcześniejszej.
--
-- Przepływ (Edge Function `login_reward`, id gracza z tokenu, tylko service_role):
-- - `login_reward_status`: dzień serii, czy dziś odebrane, czy seria przerwana, pola dnia (bez wag, surowce już
--   z mnożnikiem), wynik dzisiejszego odbioru i przyspieszenie czekające na budowę;
-- - `login_reward_claim`: blokada wiersza gracza i serii, losowanie na serwerze (wynik zapisany), nagroda do
--   `castle_loot_pending` (surowce, złoto i towary; nadmiar ponad magazyn i zbrojownię przepada przy scaleniu),
--   przyspieszenie od razu do `private.castle_build_bonus`, a bez budowy w toku czeka do 7 dni;
-- - `login_reward_build`: czekające przyspieszenie do zlecenia w toku.
-- Złoto z daru wlicza się do `private.ruler_gold_left` (odbiory od początku liczenia zamku).
--
-- Dane gracza: seria (dzień, data ostatniego odbioru, czekające przyspieszenie) i odbiory (dzień, pole, nagroda).
-- Obie tabele kasują się z kontem (on delete cascade przez `public.players`); odbiory sprzed początku liczenia zamku
-- (reset, nowy sezon) kasuje kolejny odbiór gracza, bo nic ich już nie liczy. Gracz czyta własne, nic nie zapisuje.
-- pgTAP: `supabase/tests/database/login_reward_test.sql`. Wartości startowe są TYMCZASOWE (balans).

-- ---------------------------------------------------------------------------------------------
-- Walidacja ustawień
-- ---------------------------------------------------------------------------------------------

-- Liczba całkowita z jsonb w granicach; null, gdy to nie liczba całkowita albo poza granicami.
-- (`private.json_int` robi to samo, ale ma grant tylko dla service_role, a CHECK woła rola, która pisze wiersz.)
create function private.login_reward_int(j jsonb, lo integer, hi integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  -- zagnieżdżony CASE, bo SQL nie gwarantuje kolejności warunków w AND (rzutowanie napisu rzuca błąd)
  select case when jsonb_typeof(j) = 'number' then
    case when (j #>> '{}')::numeric = trunc((j #>> '{}')::numeric) and (j #>> '{}')::numeric between lo and hi
      then (j #>> '{}')::integer end end
$$;

-- Długość tablicy jsonb albo liczba kluczy obiektu; -1 dla innego typu (CASE zamiast OR, bo SQL nie gwarantuje
-- kolejności warunków, a jsonb_array_length rzuca błąd na nie-tablicy).
create function private.login_reward_len(j jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case jsonb_typeof(j) when 'array' then jsonb_array_length(j)
    when 'object' then (select count(*)::integer from jsonb_object_keys(j)) else -1 end
$$;

-- Powód, dla którego pole koła jest złe (null: dobre).
create function private.login_reward_field_problem(f jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  k text;
  v jsonb;
  g record;
  v_gives boolean := false;
begin
  if jsonb_typeof(f) is distinct from 'object' then
    return 'field';
  end if;
  if private.login_reward_int(f -> 'weight', 1, 100) is null then
    return 'weight';
  end if;
  for k, v in select e.key, e.value from jsonb_each(f) e loop
    case k
      when 'weight' then
        null;
      when 'name', 'name_en' then
        if jsonb_typeof(v) is distinct from 'string' or char_length(v #>> '{}') not between 1 and 24 then
          return k;
        end if;
      when 'wood', 'stone', 'food' then
        if private.login_reward_int(v, 0, 5000) is null then
          return k;
        end if;
        v_gives := v_gives or (v #>> '{}')::integer > 0;
      when 'gold' then
        if private.login_reward_int(v, 0, 100) is null then
          return k;
        end if;
        v_gives := v_gives or (v #>> '{}')::integer > 0;
      when 'goods' then
        if jsonb_typeof(v) is distinct from 'object' or private.login_reward_len(v) not between 1 and 4 then
          return k;
        end if;
        for g in select e.key, e.value from jsonb_each(v) e loop
          if g.key !~ '^[0-9]{1,2}$' or private.login_reward_int(g.value, 0, 100) is null then
            return k;
          end if;
          v_gives := v_gives or (g.value #>> '{}')::integer > 0;
        end loop;
      when 'production', 'weapons' then
        if private.login_reward_len(v) <> 2 or jsonb_typeof(v) <> 'array'
            or private.login_reward_int(v -> 0, 0, 100) is null or private.login_reward_int(v -> 1, 0, 100) is null then
          return k;
        end if;
        if (v ->> 0)::integer > (v ->> 1)::integer then
          return k;
        end if;
        v_gives := v_gives or (v ->> 1)::integer > 0;
      when 'build' then
        if private.login_reward_int(v, 5, 50) is null then
          return k;
        end if;
        v_gives := true;
      else
        return 'unknown_key';
    end case;
  end loop;
  if not v_gives then
    return 'empty';
  end if;
  return null;
end;
$$;

-- Powód, dla którego całe ustawienia są złe (null: dobre). Twarde granice z #49: 7 dni, 1 pole (paczka albo jedno
-- losowanie) albo 2..8 pól koła, pola z `login_reward_field_problem`, pule 4 epok po 0..20 towarów 0..99,
-- amunicja do 10 towarów z mnożnikiem 1..5.
create function private.login_reward_config_problem(c jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  k text;
  d jsonb;
  f jsonb;
  v_problem text;
  v_pool jsonb;
  v_age jsonb;
  x jsonb;
begin
  if jsonb_typeof(c) is distinct from 'object' then
    return 'config';
  end if;
  for k in select jsonb_object_keys(c) loop
    if k not in ('days', 'age_multiplier', 'ammo', 'ammo_multiplier', 'pools') then
      return 'unknown_key';
    end if;
  end loop;
  if jsonb_typeof(c -> 'age_multiplier') is distinct from 'boolean' then
    return 'age_multiplier';
  end if;
  if private.login_reward_int(c -> 'ammo_multiplier', 1, 5) is null then
    return 'ammo_multiplier';
  end if;
  if jsonb_typeof(c -> 'ammo') is distinct from 'array' or private.login_reward_len(c -> 'ammo') > 10 then
    return 'ammo';
  end if;
  for x in select e.value from jsonb_array_elements(c -> 'ammo') e loop
    if private.login_reward_int(x, 0, 99) is null then
      return 'ammo';
    end if;
  end loop;
  if jsonb_typeof(c -> 'pools') is distinct from 'object' or private.login_reward_len(c -> 'pools') <> 2 then
    return 'pools';
  end if;
  foreach k in array array['production', 'weapons'] loop
    v_pool := c -> 'pools' -> k;
    if jsonb_typeof(v_pool) is distinct from 'array' or private.login_reward_len(v_pool) <> 4 then
      return 'pools';
    end if;
    for v_age in select e.value from jsonb_array_elements(v_pool) e loop
      if jsonb_typeof(v_age) is distinct from 'array' or private.login_reward_len(v_age) > 20 then
        return 'pools';
      end if;
      for x in select e.value from jsonb_array_elements(v_age) e loop
        if private.login_reward_int(x, 0, 99) is null then
          return 'pools';
        end if;
      end loop;
    end loop;
  end loop;
  if jsonb_typeof(c -> 'days') is distinct from 'array' or private.login_reward_len(c -> 'days') <> 7 then
    return 'days';
  end if;
  for d in select e.value from jsonb_array_elements(c -> 'days') e loop
    if jsonb_typeof(d) is distinct from 'array' or private.login_reward_len(d) not between 1 and 8 then
      return 'fields';
    end if;
    for f in select e.value from jsonb_array_elements(d) e loop
      v_problem := private.login_reward_field_problem(f);
      if v_problem is not null then
        return v_problem;
      end if;
    end loop;
  end loop;
  return null;
end;
$$;

revoke all on function private.login_reward_int(jsonb, integer, integer) from public, anon, authenticated;
revoke all on function private.login_reward_len(jsonb) from public, anon, authenticated;
revoke all on function private.login_reward_field_problem(jsonb) from public, anon, authenticated;
revoke all on function private.login_reward_config_problem(jsonb) from public, anon, authenticated;
grant execute on function private.login_reward_int(jsonb, integer, integer) to service_role;
grant execute on function private.login_reward_len(jsonb) to service_role;
grant execute on function private.login_reward_field_problem(jsonb) to service_role;
grant execute on function private.login_reward_config_problem(jsonb) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Tabele
-- ---------------------------------------------------------------------------------------------

create table public.login_reward_settings (
  id smallint primary key default 1 check (id = 1),
  config jsonb not null constraint login_reward_settings_config check (private.login_reward_config_problem(config) is null),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);
comment on table public.login_reward_settings is
  'Dar władcy (#49, ADR 0119): jeden wiersz z pulami, ilościami i wagami pól na 7 dni, z twardymi granicami. Gracz nie czyta (wagi są tajne); zmienia panel admina (#911).';
create index login_reward_settings_updated_by_idx on public.login_reward_settings (updated_by);

alter table public.login_reward_settings enable row level security;
revoke all on public.login_reward_settings from public, anon, authenticated;
grant select, insert, update on public.login_reward_settings to service_role;

create table public.login_reward_streaks (
  player_id uuid primary key references public.players (id) on delete cascade,
  -- dzień serii ostatniego odbioru (1..7) i jego data w dobie Europe/Warsaw
  streak smallint not null check (streak between 1 and 7),
  last_day date not null,
  -- przyspieszenie budowy z daru, które czeka na zlecenie w toku (procent, do 100 po zsumowaniu)
  build_percent smallint not null default 0 check (build_percent between 0 and 100),
  build_until timestamptz,
  updated_at timestamptz not null default now(),
  constraint login_reward_streaks_build check ((build_percent = 0) = (build_until is null))
);
comment on table public.login_reward_streaks is
  'Seria Daru władcy (#49, ADR 0119): dzień i data ostatniego odbioru, przyspieszenie czekające do 7 dni na budowę. Pisze tylko serwer; gracz czyta własną.';

alter table public.login_reward_streaks enable row level security;
revoke all on public.login_reward_streaks from public, anon, authenticated;
grant select on public.login_reward_streaks to authenticated;
grant select, insert, update, delete on public.login_reward_streaks to service_role;
create policy "login_reward_streaks: gracz czyta własną" on public.login_reward_streaks
  for select to authenticated
  using ((select auth.uid()) = player_id);

create table public.login_reward_claims (
  id bigint generated always as identity primary key,
  player_id uuid not null references public.players (id) on delete cascade,
  day_key date not null,
  day smallint not null check (day between 1 and 7),
  -- pole koła (0..7), na którym staje animacja; przy jednym polu 0
  slot smallint not null check (slot between 0 and 7),
  -- drewno, kamień, żywność, złoto przyznane do castle_loot_pending (przed przycięciem do magazynu)
  reward integer[] not null check (array_ndims(reward) = 1 and cardinality(reward) = 4
    and array_position(reward, null) is null and 0 <= all (reward)),
  goods jsonb not null default '{}'::jsonb check (jsonb_typeof(goods) = 'object'),
  build_percent smallint check (build_percent is null or build_percent between 5 and 50),
  -- minuty przyspieszenia od razu przy odbiorze (0: przyspieszenie czeka na budowę albo go nie było)
  build_minutes integer not null default 0 check (build_minutes >= 0),
  claimed_at timestamptz not null default now(),
  constraint login_reward_claims_once unique (player_id, day_key)
);
comment on table public.login_reward_claims is
  'Odbiory Daru władcy (#49, ADR 0119): wynik losowania zapisany na serwerze, raz na dobę. Złoto liczy ruler_gold_left. Pisze tylko serwer; gracz czyta własne.';
create index login_reward_claims_player_idx on public.login_reward_claims (player_id, claimed_at desc);

alter table public.login_reward_claims enable row level security;
revoke all on public.login_reward_claims from public, anon, authenticated;
grant select on public.login_reward_claims to authenticated;
grant select, insert, update, delete on public.login_reward_claims to service_role;
create policy "login_reward_claims: gracz czyta własne" on public.login_reward_claims
  for select to authenticated
  using ((select auth.uid()) = player_id);

-- Wartości startowe (TYMCZASOWE, #49): D1 paczka, D2 koło surowców i przyspieszenia, D3 towar do produkcji 5..15,
-- D4 broń albo oporządzenie 3..10 (amunicja ×3), D5 koło 4 paczek, D6 koło przyspieszeń, D7 koło dużych paczek.
-- Pule (GoodsConfig.Good): produkcja I Surowe skóry 0, Kość 2, Ścięgna 3, Pióra 4, Len 5; III Węgiel drzewny 22,
-- Żelazo 23. Broń i oporządzenie I: 6, 7, 8, 10, 11, 12, 13, 15, 16, 17, 18, 19; III: 24..29; IV: 30..34, 36.
-- Amunicja: Oszczep 11, Strzały 17, Bełty 29.
insert into public.login_reward_settings (id, config) values (1, $json$
{
  "age_multiplier": true,
  "ammo": [11, 17, 29],
  "ammo_multiplier": 3,
  "pools": {
    "production": [[0, 2, 3, 4, 5], [], [22, 23], []],
    "weapons": [[6, 7, 8, 10, 11, 12, 13, 15, 16, 17, 18, 19], [], [24, 25, 26, 27, 28, 29], [30, 31, 32, 33, 34, 36]]
  },
  "days": [
    [{"weight": 1, "gold": 10, "wood": 200, "stone": 200}],
    [{"weight": 20, "wood": 300}, {"weight": 20, "stone": 300}, {"weight": 20, "food": 300}, {"weight": 10, "gold": 15},
      {"weight": 10, "wood": 500, "stone": 500}, {"weight": 20, "build": 10}],
    [{"weight": 1, "production": [5, 15]}],
    [{"weight": 1, "weapons": [3, 10]}],
    [{"weight": 25, "name": "Paczka Myśliwego", "name_en": "Hunter's pack", "goods": {"0": 10}, "wood": 400},
      {"weight": 25, "name": "Paczka Kamieniarza", "name_en": "Mason's pack", "goods": {"2": 10}, "stone": 400},
      {"weight": 25, "name": "Paczka Tkacza", "name_en": "Weaver's pack", "goods": {"5": 10}, "food": 400},
      {"weight": 25, "name": "Paczka Zbrojmistrza", "name_en": "Armourer's pack", "weapons": [5, 5], "wood": 200}],
    [{"weight": 30, "build": 5}, {"weight": 30, "build": 10}, {"weight": 20, "build": 15}, {"weight": 15, "build": 20},
      {"weight": 5, "build": 25}],
    [{"weight": 34, "name": "Skarbiec", "name_en": "Treasury", "gold": 50, "wood": 300, "stone": 300},
      {"weight": 33, "name": "Spichlerz", "name_en": "Granary", "wood": 1000, "stone": 1000, "food": 1000, "gold": 20},
      {"weight": 33, "name": "Arsenał", "name_en": "Arsenal", "weapons": [20, 20], "production": [20, 20], "gold": 20}]
  ]
}
$json$::jsonb);

-- ---------------------------------------------------------------------------------------------
-- Pomocnicze
-- ---------------------------------------------------------------------------------------------

-- Data doby Europe/Warsaw chwili `p_at` (doba od północy, jak `private.ad_day_start`).
create function private.login_reward_today(p_at timestamptz)
returns date
language sql
stable
set search_path = ''
as $$
  select (private.ad_day_start(p_at) at time zone 'Europe/Warsaw')::date
$$;

-- Dzień serii do odbioru w dobie `p_today` po ostatnim odbiorze `p_last` (dzień `p_streak`): następny po odbiorze
-- wczoraj (po 7 znowu 1), inaczej 1.
create function private.login_reward_next_day(p_last date, p_streak integer, p_today date)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_last = p_today - 1 then p_streak % 7 + 1 else 1 end
$$;

-- Pole koła wylosowane z wag: `p_roll` z [0, 1) (random() przy odbiorze, stała w testach).
create function private.login_reward_pick(p_fields jsonb, p_roll double precision)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_total integer;
  v_at integer;
begin
  select coalesce(sum((e.value ->> 'weight')::integer), 0) into v_total from jsonb_array_elements(p_fields) e;
  if v_total <= 0 then
    return null;
  end if;
  v_at := least(floor(greatest(p_roll, 0) * v_total)::integer, v_total - 1);
  for i in 0 .. jsonb_array_length(p_fields) - 1 loop
    v_at := v_at - (p_fields -> i ->> 'weight')::integer;
    if v_at < 0 then
      return i;
    end if;
  end loop;
  return jsonb_array_length(p_fields) - 1;
end;
$$;

-- Towar z puli `p_pool` (4 tablice epok) z epoki `p_age` (0 = I) albo wcześniejszej, w kolejności puli; null, gdy
-- pula pusta.
create function private.login_reward_pool_good(p_pool jsonb, p_age integer, p_roll double precision)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_goods integer[];
begin
  select array_agg((e.value #>> '{}')::integer order by a.ord, e.ord) into v_goods
  from jsonb_array_elements(p_pool) with ordinality a(value, ord)
  cross join lateral jsonb_array_elements(a.value) with ordinality e(value, ord)
  where a.ord <= greatest(p_age, 0) + 1;
  if v_goods is null then
    return null;
  end if;
  return v_goods[least(floor(greatest(p_roll, 0) * cardinality(v_goods))::integer, cardinality(v_goods) - 1) + 1];
end;
$$;

-- Towary {towar: sztuki} z dopisanym `p_n` sztuk towaru `p_good`.
create function private.login_reward_add_good(p_goods jsonb, p_good integer, p_n integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select p_goods || jsonb_build_object(p_good::text, coalesce((p_goods ->> p_good::text)::integer, 0) + p_n)
$$;

-- Mnożnik surowców: numer epoki zamku (I = 1), gdy ustawienia go włączają.
create function private.login_reward_mult(p_cfg jsonb, p_age integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when coalesce((p_cfg ->> 'age_multiplier')::boolean, false) then greatest(p_age, 0) + 1 else 1 end
$$;

-- Pole do pokazania graczowi: bez wagi, drewno, kamień i żywność już z mnożnikiem epoki.
create function private.login_reward_shown(p_field jsonb, p_mult integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select (p_field - 'weight') || coalesce((select jsonb_object_agg(k, (p_field ->> k)::integer * p_mult)
    from unnest(array['wood', 'stone', 'food']) k where p_field ? k), '{}'::jsonb)
$$;

-- Nagroda z pola: surowce z mnożnikiem, złoto, stałe towary i towary losowane z pul (amunicja razy mnożnik),
-- procent przyspieszenia. Losuje random(), więc wynik zapisuje odbiór.
create function private.login_reward_draw(p_field jsonb, p_cfg jsonb, p_age integer,
  out reward integer[], out goods jsonb, out build smallint)
language plpgsql
volatile
set search_path = ''
as $$
declare
  v_mult integer := private.login_reward_mult(p_cfg, p_age);
  v_range jsonb;
  v_good integer;
  v_n integer;
  k text;
  g record;
begin
  reward := array[coalesce((p_field ->> 'wood')::integer, 0) * v_mult, coalesce((p_field ->> 'stone')::integer, 0) * v_mult,
    coalesce((p_field ->> 'food')::integer, 0) * v_mult, coalesce((p_field ->> 'gold')::integer, 0)];
  goods := '{}'::jsonb;
  if jsonb_typeof(p_field -> 'goods') = 'object' then
    for g in select e.key::integer as good, (e.value #>> '{}')::integer as n from jsonb_each(p_field -> 'goods') e loop
      if g.n > 0 then
        goods := private.login_reward_add_good(goods, g.good, g.n);
      end if;
    end loop;
  end if;
  foreach k in array array['production', 'weapons'] loop
    v_range := p_field -> k;
    if jsonb_typeof(v_range) = 'array' and (v_range ->> 1)::integer > 0 then
      v_good := private.login_reward_pool_good(p_cfg -> 'pools' -> k, p_age, random());
      if v_good is not null then
        v_n := (v_range ->> 0)::integer
          + floor(random() * ((v_range ->> 1)::integer - (v_range ->> 0)::integer + 1))::integer;
        if (p_cfg -> 'ammo') @> to_jsonb(v_good) then
          v_n := v_n * coalesce((p_cfg ->> 'ammo_multiplier')::integer, 1);
        end if;
        if v_n > 0 then
          goods := private.login_reward_add_good(goods, v_good, v_n);
        end if;
      end if;
    end if;
  end loop;
  build := (p_field ->> 'build')::smallint;
end;
$$;

revoke all on function private.login_reward_today(timestamptz) from public, anon, authenticated;
revoke all on function private.login_reward_next_day(date, integer, date) from public, anon, authenticated;
revoke all on function private.login_reward_pick(jsonb, double precision) from public, anon, authenticated;
revoke all on function private.login_reward_pool_good(jsonb, integer, double precision) from public, anon, authenticated;
revoke all on function private.login_reward_add_good(jsonb, integer, integer) from public, anon, authenticated;
revoke all on function private.login_reward_mult(jsonb, integer) from public, anon, authenticated;
revoke all on function private.login_reward_shown(jsonb, integer) from public, anon, authenticated;
revoke all on function private.login_reward_draw(jsonb, jsonb, integer) from public, anon, authenticated;
grant execute on function private.login_reward_today(timestamptz), private.login_reward_next_day(date, integer, date),
  private.login_reward_pick(jsonb, double precision), private.login_reward_pool_good(jsonb, integer, double precision),
  private.login_reward_add_good(jsonb, integer, integer), private.login_reward_mult(jsonb, integer),
  private.login_reward_shown(jsonb, integer), private.login_reward_draw(jsonb, jsonb, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Stan daru (Edge Function login_reward, akcja status)
-- ---------------------------------------------------------------------------------------------

-- `day`: dzień serii do odbioru albo odebrany dziś; `broken`: seria przerwana (ostatni odbiór przed wczoraj);
-- `fields`: pola dnia bez wag (surowce z mnożnikiem epoki zamku); `slot` i nagroda: dzisiejszy odbiór;
-- `build_percent` i `build_until`: przyspieszenie czekające na budowę; `next_in_s`: sekundy do następnej doby.
create function public.login_reward_status(p_player uuid)
returns table (
  day smallint,
  claimed boolean,
  broken boolean,
  fields jsonb,
  slot smallint,
  reward integer[],
  goods jsonb,
  build_minutes integer,
  build_percent smallint,
  build_until timestamptz,
  day_key date,
  next_in_s integer
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_now timestamptz := now();
  v_today date := private.login_reward_today(v_now);
  s public.login_reward_streaks%rowtype;
  c public.login_reward_claims%rowtype;
  v_cfg jsonb;
  v_age integer;
  v_day integer;
  v_mult integer;
begin
  if not exists (select 1 from public.players p where p.id = p_player) then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select t.config into v_cfg from public.login_reward_settings t where t.id = 1;
  if v_cfg is null then
    raise exception 'reward_unavailable' using errcode = 'P0001';
  end if;
  select t.* into s from public.login_reward_streaks t where t.player_id = p_player;
  select t.* into c from public.login_reward_claims t where t.player_id = p_player and t.day_key = v_today;
  v_day := case when c.id is not null then c.day else private.login_reward_next_day(s.last_day, s.streak, v_today) end;
  v_age := coalesce((select private.castle_age(x.data) from public.castles x where x.player_id = p_player), 0);
  v_mult := private.login_reward_mult(v_cfg, v_age);
  return query select v_day::smallint, c.id is not null,
    c.id is null and s.last_day is not null and s.last_day < v_today - 1,
    (select coalesce(jsonb_agg(private.login_reward_shown(e.value, v_mult) order by e.ord), '[]'::jsonb)
      from jsonb_array_elements(v_cfg -> 'days' -> (v_day - 1)) with ordinality e(value, ord)),
    c.slot, c.reward, c.goods, c.build_minutes,
    case when s.build_until > v_now then s.build_percent else 0 end::smallint,
    case when s.build_until > v_now then s.build_until end,
    v_today,
    ceil(extract(epoch from ((v_today + 1)::timestamp at time zone 'Europe/Warsaw') - v_now))::integer;
end;
$$;

comment on function public.login_reward_status(uuid) is
  'Dar władcy (#49): dzień serii, odbiór dziś, przerwana seria, pola dnia bez wag, dzisiejszy wynik i czekające przyspieszenie. Tylko service_role (Edge Function login_reward).';
revoke all on function public.login_reward_status(uuid) from public, anon, authenticated;
grant execute on function public.login_reward_status(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Odbiór (Edge Function login_reward, akcja claim)
-- ---------------------------------------------------------------------------------------------

-- Losowanie i nagroda raz na dobę: blokada wiersza gracza (jedno żądanie naraz) i unikat (gracz, doba).
-- Przyspieszenie przy budowie w toku idzie od razu (`build_minutes`), bez budowy czeka do 7 dni (`build_pending`).
create function public.login_reward_claim(p_player uuid)
returns table (
  day smallint,
  slot smallint,
  fields smallint,
  reward integer[],
  goods jsonb,
  build_percent smallint,
  build_minutes integer,
  build_pending boolean
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_now timestamptz := now();
  v_today date := private.login_reward_today(v_now);
  s public.login_reward_streaks%rowtype;
  v_cfg jsonb;
  v_castle jsonb;
  v_fields jsonb;
  v_day integer;
  v_slot integer;
  v_reward integer[];
  v_goods jsonb;
  v_build smallint;
  v_minutes integer := 0;
  v_pending boolean := false;
  v_left smallint;
begin
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select x.data into v_castle from public.castles x where x.player_id = p_player;
  if v_castle is null then
    raise exception 'no_castle' using errcode = 'P0001';
  end if;
  select t.* into s from public.login_reward_streaks t where t.player_id = p_player for update;
  if s.last_day = v_today then
    raise exception 'already_claimed' using errcode = 'P0001';
  end if;
  select t.config into v_cfg from public.login_reward_settings t where t.id = 1;
  if v_cfg is null then
    raise exception 'reward_unavailable' using errcode = 'P0001';
  end if;
  v_day := private.login_reward_next_day(s.last_day, s.streak, v_today);
  v_fields := v_cfg -> 'days' -> (v_day - 1);
  v_slot := private.login_reward_pick(v_fields, random());
  select d.reward, d.goods, d.build into v_reward, v_goods, v_build
  from private.login_reward_draw(v_fields -> v_slot, v_cfg, private.castle_age(v_castle)) d;

  if v_reward <> array[0, 0, 0, 0] then
    perform private.add_loot_pending(p_player, v_reward::bigint[]);
  end if;
  if v_goods <> '{}'::jsonb then
    perform private.add_goods_pending(p_player, v_goods);
  end if;
  -- przyspieszenie: jak reklama BUILD_PERCENT (ADR 0074), procent pozostałego czasu zlecenia w toku, najmniej
  -- 1 minuta; bez budowy czeka do 7 dni (czekające z wcześniejszego daru sumuje się do 100 %)
  v_left := case when s.build_until > v_now then s.build_percent else 0 end;
  if v_build is not null and private.castle_building_now(v_castle) then
    v_minutes := private.ad_build_minutes(p_player, v_build, 1);
    perform private.add_build_bonus(p_player, v_minutes::bigint * 60 * 1000);
  elsif v_build is not null then
    v_pending := true;
    v_left := least(v_left + v_build, 100);
  end if;

  insert into public.login_reward_claims (player_id, day_key, day, slot, reward, goods, build_percent, build_minutes,
    claimed_at)
  values (p_player, v_today, v_day, v_slot, v_reward, v_goods, v_build, v_minutes, v_now);
  insert into public.login_reward_streaks as t (player_id, streak, last_day, build_percent, build_until, updated_at)
  values (p_player, v_day, v_today, v_left, case when v_left > 0 then v_now + interval '7 days' end, v_now)
  on conflict (player_id) do update set streak = excluded.streak, last_day = excluded.last_day,
    build_percent = excluded.build_percent,
    build_until = case when v_pending then excluded.build_until when excluded.build_percent > 0 then t.build_until end,
    updated_at = excluded.updated_at;
  -- odbiory sprzed początku liczenia zamku nic już nie liczą (ruler_gold_left): kasujemy je
  delete from public.login_reward_claims t where t.player_id = p_player and t.claimed_at < private.castle_epoch(p_player);

  return query select v_day::smallint, v_slot::smallint, jsonb_array_length(v_fields)::smallint, v_reward, v_goods,
    v_build, v_minutes, v_pending;
end;
$$;

comment on function public.login_reward_claim(uuid) is
  'Dar władcy (#49): losowanie na serwerze raz na dobę Europe/Warsaw, nagroda do castle_loot_pending, przyspieszenie do castle_build_bonus albo czeka 7 dni. Tylko service_role (Edge Function login_reward).';
revoke all on function public.login_reward_claim(uuid) from public, anon, authenticated;
grant execute on function public.login_reward_claim(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Czekające przyspieszenie (Edge Function login_reward, akcja build)
-- ---------------------------------------------------------------------------------------------

create function public.login_reward_build(p_player uuid)
returns table (build_minutes integer, build_percent smallint)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  s public.login_reward_streaks%rowtype;
  v_castle jsonb;
  v_minutes integer;
begin
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select t.* into s from public.login_reward_streaks t where t.player_id = p_player for update;
  if s.player_id is null or s.build_percent = 0 or s.build_until <= now() then
    raise exception 'no_pending' using errcode = 'P0001';
  end if;
  select x.data into v_castle from public.castles x where x.player_id = p_player;
  if v_castle is null or not private.castle_building_now(v_castle) then
    raise exception 'no_build' using errcode = 'P0001';
  end if;
  v_minutes := private.ad_build_minutes(p_player, s.build_percent, 1);
  perform private.add_build_bonus(p_player, v_minutes::bigint * 60 * 1000);
  update public.login_reward_streaks t set build_percent = 0, build_until = null, updated_at = now()
  where t.player_id = p_player;
  return query select v_minutes, s.build_percent;
end;
$$;

comment on function public.login_reward_build(uuid) is
  'Dar władcy (#49): przyspieszenie czekające do 7 dni idzie do zlecenia budowy w toku (castle_build_bonus). Tylko service_role (Edge Function login_reward).';
revoke all on function public.login_reward_build(uuid) from public, anon, authenticated;
grant execute on function public.login_reward_build(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Górna granica złota: złoto z Daru władcy
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_generals_reserve.sql`, z odbiorami Daru władcy (#49) od początku liczenia zamku.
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
    -- Poborca podatkowy (#372): złoto wypłacone ze skrzyni przez claim_tax; reset zamku kasuje wiersz
    -- zamku razem z sumą, więc liczy się od nowa
    + coalesce((select t.paid from public.castle_tax t where t.player_id = p_player), 0)
    -- Dar władcy (#49): złoto z odbiorów od początku liczenia zamku
    + coalesce((select sum(l.reward[4]) from public.login_reward_claims l
        where l.player_id = p_player and l.claimed_at >= private.castle_epoch(p_player)), 0)
    -- generałowie w składzie i w rezerwie (#788, kupieni z zamku na serwerze zostają): rekrutacja 50 tylko
    -- zwykłego, sklepowy jest opłacony ceną z odbioru
    - coalesce((select sum((private.general_spend(e.kind, e.level, e.xp))[1])
        from private.general_entries(private.generals_kept(
          (select c.data -> 'generals' from public.castles c where c.player_id = p_player), p_generals)) e), 0)
    -- zwolnieni i przywróceni z rezerwy (#788): zapisani przez wyzwalacz i zmiana w tym zapisie, RESTORE_GOLD = 50
    - coalesce((select c.generals_dropped[1] + 50 * c.generals_restored + ch.dropped[1] + 50 * ch.restored
        from public.castles c cross join private.generals_change(c.data -> 'generals',
          private.generals_kept(c.data -> 'generals', p_generals)) ch
        where c.player_id = p_player), 0)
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

revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;
