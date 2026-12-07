-- Nagrody kosmetyczne za ligę (#641, ADR 0108).
--
-- - `public.player_rewards`: kolekcja nagród gracza z rozliczonych sezonów: herb (`crest`, wzór według ligi, kolor
--   według sezonu), odznaka ligi (`league_badge`), „Pionier” (`pioneer`, Sezon 1), top 10 PvE epoki (`pve_top10`)
--   i tytuł „Złoty”/„Cesarski” (`title`). Pisze tylko serwer, gracz czyta swoje wiersze, kasowanie z kontem.
-- - `private.grant_season_rewards`: przyznaje nagrody przy rozliczeniu (`private.settle_season`), w tej samej
--   transakcji co `season_results`. Herb, odznaka, tytuł i „Pionier” tylko z minimum udziału (`eligible`); top 10 PvE
--   bez wymogu PvP, przed zerowaniem zamków następnego sezonu.
-- - `private.player_showcase`: co gracz pokazuje innym (do Skarbca, #832, automatycznie): herb i odznaka ligi
--   z ostatniego sezonu z minimum udziału, proporzec ligi na Dworze, tytuł z ostatniego rozliczonego sezonu.
--   Pole `showcase` dochodzi do rankingu PvP i PvE, karty celu (także Odwetu) i historii obron;
--   `public.my_showcase()` zwraca własne.
--
-- Bez wpływu na symulację. pgTAP: `supabase/tests/database/league_rewards_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Kolekcja nagród
-- ---------------------------------------------------------------------------------------------

create table public.player_rewards (
  player_id uuid not null references public.players (id) on delete cascade,
  season integer not null references public.seasons (number),
  kind text not null check (kind in ('crest', 'league_badge', 'pioneer', 'pve_top10', 'title')),
  league smallint check (league between 0 and 5),
  age smallint check (age >= 0),
  granted_at timestamptz not null default now(),
  primary key (player_id, season, kind),
  check ((kind in ('crest', 'league_badge', 'title')) = (league is not null)),
  check ((kind = 'pve_top10') = (age is not null))
);
comment on table public.player_rewards is
  'Nagrody za sezon (#641, ADR 0108): herb, odznaka ligi, Pionier, top 10 PvE epoki, tytuł. league 0 Drewniana..5 Cesarska, age: epoka top 10 PvE. Pisze tylko serwer przy rozliczeniu.';

alter table public.player_rewards enable row level security;
revoke all on public.player_rewards from public, anon, authenticated;
grant select on public.player_rewards to authenticated;
grant select, insert, update, delete on public.player_rewards to service_role;

create policy "player_rewards: odczyt własnych" on public.player_rewards
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "player_rewards: odczyt admina" on public.player_rewards
  for select to authenticated using ((select public.is_admin()));

create index player_rewards_season_idx on public.player_rewards (season);

-- ---------------------------------------------------------------------------------------------
-- Przyznawanie przy rozliczeniu
-- ---------------------------------------------------------------------------------------------

create function private.grant_season_rewards(p_season integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- herb i odznaka ligi: każdy z minimum udziału, liga po spadku za brak aktywności
  insert into public.player_rewards (player_id, season, kind, league)
  select r.player_id, p_season, k.kind, r.league
  from public.season_results r
  cross join (values ('crest'), ('league_badge')) as k(kind)
  where r.season = p_season and r.eligible
  on conflict do nothing;

  -- tytuł: Złota (4) i Cesarska (5), obowiązuje do rozliczenia następnego sezonu
  insert into public.player_rewards (player_id, season, kind, league)
  select r.player_id, p_season, 'title', r.league
  from public.season_results r
  where r.season = p_season and r.eligible and r.league >= 4
  on conflict do nothing;

  -- „Pionier”: uczestnicy Sezonu 1 z minimum udziału
  if p_season = 1 then
    insert into public.player_rewards (player_id, season, kind)
    select r.player_id, p_season, 'pioneer'
    from public.season_results r
    where r.season = p_season and r.eligible
    on conflict do nothing;
  end if;

  -- top 10 PvE w każdej epoce (remis: to samo miejsce, jak w `pve_ranking`), z zamkiem z tego sezonu
  insert into public.player_rewards (player_id, season, kind, age)
  select t.id, p_season, 'pve_top10', t.age
  from (
    select p.id, p.age, rank() over (partition by p.age order by p.pve_points desc) as place
    from public.players p
    join public.castles c on c.player_id = p.id
    where p.castle_season = p_season
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
      and p.pve_wins > 0 and p.pve_points > 0
  ) t
  where t.place <= 10
  on conflict do nothing;
end;
$$;
comment on function private.grant_season_rewards(integer) is
  'Nagrody za ligę (#641, ADR 0108): herb, odznaka, tytuł (od Złotej), Pionier (Sezon 1) z season_results z minimum udziału i top 10 PvE każdej epoki. Woła private.settle_season.';
revoke all on function private.grant_season_rewards(integer) from public, anon, authenticated;

-- Jak w `20261215100000_season_standings.sql`, plus nagrody za ligę zaraz po zapisie wyników.
create or replace function private.settle_season(p_season integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  v_keep numeric;
begin
  select * into s from public.seasons x where x.number = p_season and x.status = 'open' for update;
  if not found or now() < s.ends_at then
    return;
  end if;
  v_keep := (s.settings ->> 'soft_reset')::numeric;

  insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted,
    attacks, eligible, top_place)
  select p_season, r.player_id, r.rating, r.attack_rating, r.defense_rating, r.league, r.demoted, r.attacks,
    r.eligible, r.top_place
  from private.season_standing_rows(p_season, s.ends_at) r;

  perform private.grant_season_rewards(p_season);

  update public.players p
  set attack_rating = round(1000 + v_keep * (p.attack_rating - 1000))::integer,
    defense_rating = round(1000 + v_keep * (p.defense_rating - 1000))::integer,
    attack_games = 0, defense_games = 0
  where p.attack_rating <> 1000 or p.defense_rating <> 1000 or p.attack_games > 0 or p.defense_games > 0;

  update public.seasons x set status = 'settled', settled_at = now() where x.number = p_season;
end;
$$;
revoke all on function private.settle_season(integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Co gracz pokazuje
-- ---------------------------------------------------------------------------------------------

-- Do Skarbca (#832) bez wyboru: herb, odznaka i proporzec z ostatniego sezonu, w którym gracz miał minimum udziału;
-- tytuł tylko z ostatniego rozliczonego sezonu (do rozliczenia następnego). Bez nagród: pusty obiekt.
create function private.player_showcase(p_player uuid)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'crest_season', c.season,
    'crest_league', c.league,
    'badge_league', c.league,
    'pennant_league', c.league,
    'title_league', t.league))
  from (select 1) as one
  left join lateral (
    select r.season, r.league from public.player_rewards r
    where r.player_id = p_player and r.kind = 'crest'
    order by r.season desc
    limit 1
  ) c on true
  left join lateral (
    select r.league from public.player_rewards r
    where r.player_id = p_player and r.kind = 'title'
      and r.season = (select max(s.number) from public.seasons s where s.status = 'settled')
  ) t on true
$$;
comment on function private.player_showcase(uuid) is
  'Nagrody za ligę (#641, ADR 0108): {crest_season, crest_league, badge_league, pennant_league, title_league}, klucze bez wartości pominięte.';
revoke all on function private.player_showcase(uuid) from public, anon, authenticated;
grant execute on function private.player_showcase(uuid) to service_role;

-- Własne nagrody na pokaz (panel władcy, proporzec na własnym Dworze). Id gracza z tokenu.
create function public.my_showcase()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when (select auth.uid()) is null then '{}'::jsonb else private.player_showcase((select auth.uid())) end
$$;
comment on function public.my_showcase() is
  'Nagrody za ligę (#641): to, co gracz z tokenu pokazuje innym (private.player_showcase).';
revoke all on function public.my_showcase() from public, anon, authenticated;
grant execute on function public.my_showcase() to authenticated, service_role;

-- ---------------------------------------------------------------------------------------------
-- Pole `showcase` w rankingu, karcie celu i historii obron (zwracane kolumny się zmieniają: drop + create)
-- ---------------------------------------------------------------------------------------------

drop function public.pvp_ranking(uuid, text);

create function public.pvp_ranking(p_player uuid, p_kind text)
returns table (
  place integer,
  nickname text,
  castle_name text,
  ruler text,
  points integer,
  is_me boolean,
  showcase jsonb
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_age smallint;
begin
  if p_player is null or p_kind is null or p_kind not in ('attack', 'defense') then
    raise exception 'bad_kind' using errcode = 'P0001';
  end if;
  select p.age into v_age from public.players p where p.id = p_player;
  if not found then
    return;
  end if;

  return query
  with ranked as (
    select
      p.id,
      p.nickname,
      left(c.data -> 'profile' ->> 'castle_name', 16) as castle_name,
      left(coalesce(c.data -> 'profile' ->> 'ruler', ''), 20) as ruler,
      case when p_kind = 'attack' then p.attack_rating else p.defense_rating end as points,
      -- remis: to samo miejsce; kolejność w remisie stała (id), żeby lista nie skakała
      rank() over (order by case when p_kind = 'attack' then p.attack_rating else p.defense_rating end desc)::integer
        as place,
      row_number() over (order by case when p_kind = 'attack' then p.attack_rating else p.defense_rating end desc,
        p.id) as ord
    from public.players p
    join public.castles c on c.player_id = p.id
    where p.age = v_age
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
      and case when p_kind = 'attack' then p.attack_games else p.defense_games end > 0
  )
  -- RANKING_TOP = 20
  select r.place, r.nickname, r.castle_name, r.ruler, r.points, r.id = p_player, private.player_showcase(r.id)
  from ranked r
  where r.ord <= 20 or r.id = p_player
  order by r.ord;
end;
$$;

comment on function public.pvp_ranking(uuid, text) is
  'Ranking PvP (#27): 20 najlepszych graczy z epoki p_player w ataku albo obronie i jego własny wiersz, z nagrodami za ligę (showcase, #641). Tylko dla service_role (Edge Function ranking).';
revoke all on function public.pvp_ranking(uuid, text) from public, anon, authenticated;
grant execute on function public.pvp_ranking(uuid, text) to service_role;

drop function public.pve_ranking(uuid);

create function public.pve_ranking(p_player uuid)
returns table (
  place integer,
  nickname text,
  castle_name text,
  ruler text,
  points integer,
  is_me boolean,
  showcase jsonb
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_age smallint;
begin
  if p_player is null then
    return;
  end if;
  select p.age into v_age from public.players p where p.id = p_player;
  if not found then
    return;
  end if;

  return query
  with ranked as (
    select
      p.id,
      p.nickname,
      left(c.data -> 'profile' ->> 'castle_name', 16) as castle_name,
      left(coalesce(c.data -> 'profile' ->> 'ruler', ''), 20) as ruler,
      p.pve_points as points,
      -- remis: to samo miejsce; kolejność w remisie stała (id), żeby lista nie skakała
      rank() over (order by p.pve_points desc)::integer as place,
      row_number() over (order by p.pve_points desc, p.id) as ord
    from public.players p
    join public.castles c on c.player_id = p.id
    where p.age = v_age
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
      and p.pve_wins > 0
  )
  -- RANKING_TOP = 20
  select r.place, r.nickname, r.castle_name, r.ruler, r.points, r.id = p_player, private.player_showcase(r.id)
  from ranked r
  where r.ord <= 20 or r.id = p_player
  order by r.ord;
end;
$$;

comment on function public.pve_ranking(uuid) is
  'Ranking PvE (#242): 20 najlepszych graczy z epoki p_player według punktów za zamki-boty i jego własny wiersz, z nagrodami za ligę (showcase, #641). Tylko dla service_role (Edge Function ranking).';
revoke all on function public.pve_ranking(uuid) from public, anon, authenticated;
grant execute on function public.pve_ranking(uuid) to service_role;

-- karta celu i oba RPC, które ją zwracają
drop function public.revenge_card(uuid, uuid);
drop function public.match_targets(uuid);
drop function private.target_card(uuid);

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
  strength integer,
  showcase jsonb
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
      (select d.data from public.defense_layouts d where d.player_id = p.id))),
    -- #641: nagrody za ligę (herb, odznaka, tytuł, proporzec na Dworze)
    private.player_showcase(p.id)
  from public.players p
  join public.castles c on c.player_id = p.id
  where p.id = p_id
    and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
$$;

revoke all on function private.target_card(uuid) from public, anon, authenticated;
grant execute on function private.target_card(uuid) to service_role;

create function public.match_targets(p_attacker uuid)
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
  'Dobór przeciwnika (#24): do 3 graczy bez tarczy i bez ataku w weryfikacji (#284), ta sama epoka (#383), Elo obrony celu ±100 od Elo ataku (#811), bez ataku od p_attacker w 24 h; najwyżej 20 wywołań na 10 minut; karta (private.target_card) pokazuje ranking obrony (#27), przedział siły obrony (#293) i nagrody za ligę (#641). Tylko dla service_role (Edge Function find_targets).';
revoke all on function public.match_targets(uuid) from public, anon, authenticated;
grant execute on function public.match_targets(uuid) to service_role;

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
  strength integer,
  showcase jsonb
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
    k.loot[1:3] || array[0], k.strength, k.showcase
  from private.target_card(private.revenge_target(p_player, p_attack)) k;
end;
$$;

comment on function public.revenge_card(uuid, uuid) is
  'Odwet (#41, ADR 0105): karta celu napastnika z ataku p_attack na p_player (jak match_targets, szacowany łup bez złota, nagrody za ligę), gdy p_player może go teraz pomścić; inaczej revenge_not_found, revenge_taken albo revenge_cooldown. Tylko dla service_role (Edge Function find_targets).';
revoke all on function public.revenge_card(uuid, uuid) from public, anon, authenticated;
grant execute on function public.revenge_card(uuid, uuid) to service_role;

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
  was_revenge boolean,
  showcase jsonb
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
    a.revenge_of is not null,
    -- #641: nagrody za ligę napastnika; konto usunięte: null
    case when p.id is not null then private.player_showcase(p.id) end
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
  'Historia obron (#328): 10 ostatnich zakończonych ataków na p_player ze skutkami (outcome_applied_at, #431) z nickiem napastnika, jego armią i przedziałem siły obrony jego zamku (#293); has_replay tylko z planem i kopiami (#484); revenge_s: za ile sekund można pomścić atak (0 teraz, null wcale) i was_revenge: atak był Odwetem (#41); showcase: nagrody za ligę napastnika (#641). Tylko dla service_role (Edge Function defense_history).';

revoke all on function public.defense_history(uuid) from public, anon, authenticated;
grant execute on function public.defense_history(uuid) to service_role;
