-- Trofeum sezonu na zamku (#822, ADR 0098, ADR 0109): serwer.
--
-- - `public.player_rewards` dostaje rodzaj `trophy` z ligą (wariant trofeum według ligi po spadku). Przyznaje je
--   `private.grant_season_rewards` przy rozliczeniu sezonu, każdemu z minimum udziału, razem z herbem i odznaką.
--   Kolekcja zostaje na stałe (zerowanie zamków jej nie dotyka) i kasuje się z kontem jak reszta nagród.
-- - Na zamku trofeum to budynek TROPHY = 50 (BuildingTypes.Kind), 1×1, poziom 1, z dwoma polami więcej:
--   `[id, 50, 1, x, y, 1, 1, sezon, liga]`. Nie ma kosztu ani czasu budowy (rodzaju 50 nie ma w tablicach
--   `private.build_cost` i `private.build_time_ms`, więc oba dają 0) i nie wymaga technologii.
-- - `private.check_castle_trophies` (wyzwalacz na `castles`): zapis gracza z trofeum spoza jego kolekcji
--   (`trophy_not_owned`), z dwoma trofeami tego samego sezonu albo ze złym wpisem (`bad_trophy`) jest odrzucany.
--   Serwer (service_role, migracje) pisze bez tej reguły.
--
-- W bitwie trofeum jest przechodnie i nie jest celem (klient, PR B), więc symulacja i weryfikator się nie zmieniają.
-- Starszy klient nie zna rodzaju 50 i pomija taki wpis przy wczytaniu. Wariant top 4 z numerem miejsca dojdzie
-- z #825. pgTAP: `supabase/tests/database/season_trophies_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Rodzaj `trophy` w kolekcji
-- ---------------------------------------------------------------------------------------------

alter table public.player_rewards drop constraint player_rewards_kind_check;
alter table public.player_rewards add constraint player_rewards_kind_check
  check (kind in ('crest', 'league_badge', 'pioneer', 'pve_top10', 'title', 'trophy'));
alter table public.player_rewards drop constraint player_rewards_check;
alter table public.player_rewards add constraint player_rewards_league_kind_check
  check ((kind in ('crest', 'league_badge', 'title', 'trophy')) = (league is not null));
comment on table public.player_rewards is
  'Nagrody za sezon (#641, ADR 0108; #822): herb, odznaka ligi, Pionier, top 10 PvE epoki, tytuł, trofeum sezonu. league 0 Drewniana..5 Cesarska, age: epoka top 10 PvE. Pisze tylko serwer przy rozliczeniu.';

-- Jak w `20261216100000_league_rewards.sql`, plus trofeum sezonu obok herbu i odznaki.
create or replace function private.grant_season_rewards(p_season integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- herb, odznaka ligi i trofeum sezonu: każdy z minimum udziału, liga po spadku za brak aktywności
  insert into public.player_rewards (player_id, season, kind, league)
  select r.player_id, p_season, k.kind, r.league
  from public.season_results r
  cross join (values ('crest'), ('league_badge'), ('trophy')) as k(kind)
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
  'Nagrody za ligę (#641, ADR 0108; #822): herb, odznaka, trofeum sezonu, tytuł (od Złotej), Pionier (Sezon 1) z season_results z minimum udziału i top 10 PvE każdej epoki. Woła private.settle_season.';
revoke all on function private.grant_season_rewards(integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Trofea w zapisie zamku
-- ---------------------------------------------------------------------------------------------

-- Wpisy trofeów (TROPHY = 50) z zapisu: sezon i liga z pól 7 i 8 (null, gdy brak albo zła liczba) i czy wpis ma
-- kształt trofeum (poziom 1, 1×1, dokładnie 9 pól).
create function private.castle_trophies(p_castle jsonb)
returns table (season bigint, league bigint, well_formed boolean)
language sql
immutable
set search_path = ''
as $$
  select private.json_int(x.e -> 7, 1, 2147483647),
    private.json_int(x.e -> 8, 0, 5),
    jsonb_array_length(x.e) = 9 and private.json_int(x.e -> 2, 1, 1) is not null
      and private.json_int(x.e -> 5, 1, 1) is not null and private.json_int(x.e -> 6, 1, 1) is not null
  from jsonb_array_elements(
      case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
        then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
  -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
  where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
    and private.json_int(x.e -> 1, 0, 2147483647) = 50
$$;
revoke all on function private.castle_trophies(jsonb) from public, anon, authenticated;

create function private.check_castle_trophies()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
begin
  -- serwer (service_role, migracje) pisze stan zaufany
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if exists (select 1 from private.castle_trophies(new.data) t
      where not t.well_formed or t.season is null or t.league is null) then
    raise exception 'bad_trophy' using errcode = 'PT422';
  end if;
  -- najwyżej jedno trofeum danego sezonu na zamku
  if exists (select 1 from private.castle_trophies(new.data) t group by t.season having count(*) > 1) then
    raise exception 'bad_trophy' using errcode = 'PT422';
  end if;
  if exists (select 1 from private.castle_trophies(new.data) t
      where not exists (select 1 from public.player_rewards r
        where r.player_id = new.player_id and r.kind = 'trophy' and r.season = t.season and r.league = t.league)) then
    raise exception 'trophy_not_owned' using errcode = 'PT422';
  end if;
  return new;
end;
$$;
comment on function private.check_castle_trophies() is
  'Trofeum sezonu (#822): gracz stawia na zamku tylko trofea ze swojej kolekcji (player_rewards, kind trophy, ten sam sezon i liga), najwyżej jedno na sezon.';
revoke all on function private.check_castle_trophies() from public, anon, authenticated;

create trigger castles_check_trophies
  before insert or update of data on public.castles
  for each row execute function private.check_castle_trophies();
