-- Tytuły gracza, krok „serwer” (#1292, #1293, ADR 0207).
--
-- - `public.cosmetic_items` i `public.entitlements`: nowy rodzaj `player_title`. Katalog: tytuły ligowe 0..5
--   (id = liga, z ligi i od admina) i trzy od admina: 100 Wielki Tester, 101 Pionier (też za Sezon 1), 102 Kronikarz.
--   Tytuł nie zmienia statystyk; sezon i zerowanie zamku go nie ruszają. To co innego niż stary tytuł ligi
--   (`player_rewards.kind = 'title'`, klucz `title_league`, ADR 0108), który zostaje bez zmian.
-- - `private.grant_season_rewards`: z minimum udziału tytuł ligi po spadku i wszystkich niższych (jak zestawy portretu),
--   a w Sezonie 1 także tytuł Pionier (101). Idempotentne. Backfill z herbów (`crest`) i odznak Pioniera już
--   przyznanych w `player_rewards`.
-- - Wybór: `public.player_showcase_picks.player_title` (null: bez tytułu, tytuł nie ma domyślnego).
--   `public.showcase_pick` dostaje miejsce `player_title` z nowym parametrem `p_title`; tytuł spoza kolekcji to
--   `reward_not_owned`, `p_hidden` true zdejmuje tytuł.
-- - Pokaz: `private.player_showcase` i `public.my_showcase` dostają klucz `player_title` (brak klucza: bez tytułu,
--   także gdy odblokowanie zostało odebrane), `public.showcase_state` listę `player_titles` i wybór `player_title`.
--   Stare klienty pomijają nieznane klucze.
--
-- Funkcje w najnowszych wersjach: `grant_season_rewards` z `20270209100000_portrait_sets.sql`, `showcase_state`,
-- `showcase_pick`, `player_showcase` i `my_showcase` z `20270210100000_portrait_ornaments.sql`. Ograniczenia
-- `cosmetic_items_kind_check` i `entitlements_kind_check` z `20270311100000_viking_rulers.sql`.
-- Nowe dane gracza: odblokowane tytuły ze źródłem (`entitlements`) i wybrany tytuł (bez danych osobowych), kasują się
-- z kontem. Bez wpływu na symulację. pgTAP: `supabase/tests/database/player_titles_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog i odblokowania
-- ---------------------------------------------------------------------------------------------

alter table public.cosmetic_items
  drop constraint cosmetic_items_kind_check,
  add constraint cosmetic_items_kind_check check (kind in ('portrait_set', 'portrait_ornament', 'ruler', 'player_title'));
alter table public.entitlements
  drop constraint entitlements_kind_check,
  add constraint entitlements_kind_check check (kind in ('portrait_set', 'portrait_ornament', 'ruler', 'player_title'));
comment on table public.cosmetic_items is
  'Katalog kosmetyki (#60, ADR 0158, ADR 0192, ADR 0207) dla panelu admina: kind portrait_set | portrait_ornament | ruler | player_title, item = id (jak w entitlements), kategoria, podkategoria, nazwa PL/EN, obtained: league | shop | admin. Admin tylko czyta; nowy element dodaje migracja razem z rysunkiem albo tekstem w kodzie.';
comment on table public.entitlements is
  'Trwałe odblokowania (#60, ADR 0157, ADR 0158, ADR 0116, ADR 0192, ADR 0207): kind portrait_set (item = id zestawu portretu, 0..5 zestawy ligowe, id = liga), portrait_ornament (item = id ozdoby pod portretem), ruler (0 Jarl, 1 Konung) albo player_title (item = id tytułu gracza, 0..5 ligowe, id = liga; 100+ od admina), zawsze z katalogu public.cosmetic_items; source league | admin | gold | cash. Sezon i zerowanie zamku ich nie ruszają. Pisze tylko serwer.';

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained) values
  ('player_title', 0, 'Tytuły', 'Ligowe', 'Pan Palisady', 'Lord of the Palisade', '{league,admin}'),
  ('player_title', 1, 'Tytuły', 'Ligowe', 'Kamieniarz Grodu', 'Stonewright', '{league,admin}'),
  ('player_title', 2, 'Tytuły', 'Ligowe', 'Żelazna Brama', 'The Iron Gate', '{league,admin}'),
  ('player_title', 3, 'Tytuły', 'Ligowe', 'Postrach Oblężeń', 'Terror of Sieges', '{league,admin}'),
  ('player_title', 4, 'Tytuły', 'Ligowe', 'Złoty Kasztelan', 'Golden Castellan', '{league,admin}'),
  ('player_title', 5, 'Tytuły', 'Ligowe', 'Władca Twierdz', 'Master of Fortresses', '{league,admin}'),
  ('player_title', 100, 'Tytuły', 'Specjalne', 'Wielki Tester', 'Grand Tester', '{admin}'),
  ('player_title', 101, 'Tytuły', 'Specjalne', 'Pionier', 'Pioneer', '{league,admin}'),
  ('player_title', 102, 'Tytuły', 'Specjalne', 'Kronikarz', 'Chronicler', '{admin}');

-- backfill: każdy herb to sezon z minimum udziału z ligą po spadku, więc daje tytuły tej ligi i niższych;
-- odznaka Pioniera daje tytuł Pionier
insert into public.entitlements (player_id, kind, item, source)
select distinct r.player_id, 'player_title', l.item, 'league'
from public.player_rewards r
cross join lateral generate_series(0, r.league::integer) as l(item)
where r.kind = 'crest'
on conflict do nothing;

insert into public.entitlements (player_id, kind, item, source)
select distinct r.player_id, 'player_title', 101, 'league'
from public.player_rewards r
where r.kind = 'pioneer'
on conflict do nothing;

-- ---------------------------------------------------------------------------------------------
-- Wybór tytułu
-- ---------------------------------------------------------------------------------------------

alter table public.player_showcase_picks
  add column player_title smallint check (player_title between 0 and 255);
comment on column public.player_showcase_picks.player_title is
  'Tytuł gracza (#1292, ADR 0207, item z entitlements). Null: bez tytułu (tytuł nie ma domyślnego).';

-- ---------------------------------------------------------------------------------------------
-- Przyznawanie przy rozliczeniu
-- ---------------------------------------------------------------------------------------------

-- Jak w `20270209100000_portrait_sets.sql`, plus tytuły gracza ligi i niższych lig oraz tytuł Pionier w Sezonie 1.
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

  -- jednostka dziedzictwa sezonu (#817): z minimum udziału, od ligi progowej sezonu, wariant według ligi
  insert into public.player_rewards (player_id, season, kind, league, unit)
  select r.player_id, p_season, 'legacy_unit', r.league, l.unit
  from public.season_results r
  cross join private.season_legacy_unit(p_season) l
  where r.season = p_season and r.eligible and r.league >= l.min_league
  on conflict do nothing;

  -- zestawy portretu (#60, ADR 0157): z minimum udziału zestaw ligi po spadku i wszystkich niższych, na stałe
  insert into public.entitlements (player_id, kind, item, source)
  select r.player_id, 'portrait_set', l.item, 'league'
  from public.season_results r
  cross join lateral generate_series(0, r.league::integer) as l(item)
  where r.season = p_season and r.eligible
  on conflict do nothing;

  -- tytuły gracza (#1292, ADR 0207): z minimum udziału tytuł ligi po spadku i wszystkich niższych, na stałe
  insert into public.entitlements (player_id, kind, item, source)
  select r.player_id, 'player_title', l.item, 'league'
  from public.season_results r
  cross join lateral generate_series(0, r.league::integer) as l(item)
  where r.season = p_season and r.eligible
  on conflict do nothing;

  -- „Pionier”: uczestnicy Sezonu 1 z minimum udziału (odznaka i tytuł gracza 101, #1292)
  if p_season = 1 then
    insert into public.player_rewards (player_id, season, kind)
    select r.player_id, p_season, 'pioneer'
    from public.season_results r
    where r.season = p_season and r.eligible
    on conflict do nothing;

    insert into public.entitlements (player_id, kind, item, source)
    select r.player_id, 'player_title', 101, 'league'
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
  'Nagrody za ligę (#641, ADR 0108; #822; #817; #60; #1292): herb, odznaka, trofeum sezonu, tytuł (od Złotej), jednostka dziedzictwa (private.season_legacy_unit), zestawy portretu i tytuły gracza ligi i niższych (entitlements), Pionier (Sezon 1, odznaka i tytuł gracza) z season_results z minimum udziału i top 10 PvE każdej epoki. Woła private.settle_season.';
revoke all on function private.grant_season_rewards(integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Stan Skarbca
-- ---------------------------------------------------------------------------------------------

-- Jak w `20270210100000_portrait_ornaments.sql`, plus `player_titles` (id posiadanych tytułów rosnąco) i wybór
-- `player_title` w `picks` (tylko z posiadanych, po odebraniu znika).
create or replace function public.showcase_state(p_player uuid)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'crests', coalesce((select jsonb_agg(jsonb_build_array(r.season, r.league) order by r.season desc)
      from public.player_rewards r where r.player_id = p_player and r.kind = 'crest'), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('kind', r.kind, 'season', r.season,
        'league', r.league, 'age', r.age)) order by r.season desc, r.kind)
      from public.player_rewards r
      where r.player_id = p_player and r.kind in ('league_badge', 'pioneer', 'pve_top10')), '[]'::jsonb),
    'title', (select jsonb_build_object('season', r.season, 'league', r.league) from public.player_rewards r
      where r.player_id = p_player and r.kind = 'title'
        and r.season = (select max(s.number) from public.seasons s where s.status = 'settled')),
    'legacy', coalesce((select jsonb_agg(jsonb_build_object('season', r.season, 'unit', r.unit, 'league', r.league)
        order by r.season desc, r.unit)
      from public.player_rewards r where r.player_id = p_player and r.kind = 'legacy_unit'), '[]'::jsonb),
    'portrait_sets', coalesce((select jsonb_agg(e.item order by e.item)
      from public.entitlements e where e.player_id = p_player and e.kind = 'portrait_set'), '[]'::jsonb),
    'portrait_ornaments', coalesce((select jsonb_agg(e.item order by e.item)
      from public.entitlements e where e.player_id = p_player and e.kind = 'portrait_ornament'), '[]'::jsonb),
    'player_titles', coalesce((select jsonb_agg(e.item order by e.item)
      from public.entitlements e where e.player_id = p_player and e.kind = 'player_title'), '[]'::jsonb),
    'picks', coalesce((select jsonb_strip_nulls(jsonb_build_object('crest_season', k.crest_season,
        'badge_kind', k.badge_kind, 'badge_season', k.badge_season, 'title_hidden', k.title_hidden,
        'portrait_set', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'portrait_set' and e.item = k.portrait_set),
        'portrait_hidden', k.portrait_hidden,
        'portrait_ornament', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'portrait_ornament' and e.item = k.portrait_ornament),
        'player_title', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'player_title' and e.item = k.player_title)))
      from public.player_showcase_picks k where k.player_id = p_player), '{}'::jsonb),
    'legacy_picks', coalesce((select jsonb_object_agg(lp.unit::text, lp.season)
      from public.player_legacy_picks lp where lp.player_id = p_player), '{}'::jsonb),
    'showcase', private.player_showcase(p_player))
$$;
comment on function public.showcase_state(uuid) is
  'Skarbiec (#832, #60, #1292): kolekcja (herby, odznaki, tytuł, który obowiązuje, jednostki dziedzictwa, zestawy portretu, ozdoby pod portretem, tytuły gracza), wybory i pokaz gracza. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_state(uuid) from public, anon, authenticated;
grant execute on function public.showcase_state(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis wyboru (nowy parametr `p_title`: drop + create)
-- ---------------------------------------------------------------------------------------------

drop function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer);

-- Jak w `20270210100000_portrait_ornaments.sql`, plus miejsce `player_title`:
-- - `p_title`: tytuł gracza z kolekcji (`entitlements`);
-- - `p_hidden` true: bez tytułu.
-- Dokładnie jedno z nich; `p_title` w innym miejscu to `bad_pick`. Miejsce `title` (ukrycie tytułu ligi) bez zmian.
create function public.showcase_pick(p_player uuid, p_slot text, p_kind text default null,
  p_season integer default null, p_hidden boolean default null, p_set integer default null,
  p_ornament integer default null, p_title integer default null)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_unit smallint;
begin
  if not exists (select 1 from public.players p where p.id = p_player) then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  if p_set is not null and p_slot is distinct from 'portrait' then
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  if p_ornament is not null and p_slot is distinct from 'ornament' then
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  if p_title is not null and p_slot is distinct from 'player_title' then
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  if p_slot = 'crest' then
    if p_kind is not null or p_hidden is not null then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    if p_season is not null and not exists (select 1 from public.player_rewards r
        where r.player_id = p_player and r.kind = 'crest' and r.season = p_season) then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    insert into public.player_showcase_picks (player_id, crest_season) values (p_player, p_season)
    on conflict (player_id) do update set crest_season = excluded.crest_season, updated_at = now();
  elsif p_slot = 'badge' then
    if p_hidden is not null or (p_kind is null) <> (p_season is null)
        or (p_kind is not null and p_kind not in ('league_badge', 'pioneer', 'pve_top10')) then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    if p_kind is not null and not exists (select 1 from public.player_rewards r
        where r.player_id = p_player and r.kind = p_kind and r.season = p_season) then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    insert into public.player_showcase_picks (player_id, badge_kind, badge_season) values (p_player, p_kind, p_season)
    on conflict (player_id) do update set badge_kind = excluded.badge_kind, badge_season = excluded.badge_season,
      updated_at = now();
  elsif p_slot = 'title' then
    if p_hidden is null or p_kind is not null or p_season is not null then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    insert into public.player_showcase_picks (player_id, title_hidden) values (p_player, p_hidden)
    on conflict (player_id) do update set title_hidden = excluded.title_hidden, updated_at = now();
  elsif p_slot = 'pennant' then
    if p_season is null or p_kind is not null or p_hidden is not null then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    select r.unit into v_unit from public.player_rewards r
    where r.player_id = p_player and r.kind = 'legacy_unit' and r.season = p_season;
    if v_unit is null then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    insert into public.player_legacy_picks (player_id, unit, season) values (p_player, v_unit, p_season)
    on conflict (player_id, unit) do update set season = excluded.season, updated_at = now();
  elsif p_slot = 'portrait' then
    if p_kind is not null or p_season is not null or (p_set is not null and p_hidden is not null) then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    if p_set is not null and not exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = 'portrait_set' and e.item = p_set) then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    insert into public.player_showcase_picks (player_id, portrait_set, portrait_hidden)
    values (p_player, p_set, coalesce(p_hidden, false))
    on conflict (player_id) do update set portrait_set = excluded.portrait_set,
      portrait_hidden = excluded.portrait_hidden, updated_at = now();
  elsif p_slot = 'ornament' then
    if p_kind is not null or p_season is not null
        or not ((p_ornament is not null and p_hidden is null) or (p_ornament is null and p_hidden is true)) then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    if p_ornament is not null and not exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = 'portrait_ornament' and e.item = p_ornament) then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    insert into public.player_showcase_picks (player_id, portrait_ornament) values (p_player, p_ornament)
    on conflict (player_id) do update set portrait_ornament = excluded.portrait_ornament, updated_at = now();
  elsif p_slot = 'player_title' then
    if p_kind is not null or p_season is not null
        or not ((p_title is not null and p_hidden is null) or (p_title is null and p_hidden is true)) then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    if p_title is not null and not exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = 'player_title' and e.item = p_title) then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    insert into public.player_showcase_picks (player_id, player_title) values (p_player, p_title)
    on conflict (player_id) do update set player_title = excluded.player_title, updated_at = now();
  else
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  return public.showcase_state(p_player);
end;
$$;
comment on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer) is
  'Skarbiec (#832, #60, #1292): wybór herbu, odznaki, tytułu, proporca, zestawu portretu (p_set; p_hidden: bez zestawu) ozdoby pod portretem (p_ornament; p_hidden: bez ozdoby) albo tytułu gracza (p_title; p_hidden: bez tytułu) z kolekcji gracza; nagroda spoza kolekcji to reward_not_owned. Zwraca showcase_state. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer)
  from public, anon, authenticated;
grant execute on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Pokaz z wyborów
-- ---------------------------------------------------------------------------------------------

-- Jak w `20270210100000_portrait_ornaments.sql`, plus `player_title`: wybrany tytuł, jeśli gracz go ma; bez klucza,
-- gdy nie wybrał tytułu albo odblokowanie zostało odebrane.
create or replace function private.player_showcase(p_player uuid)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'crest_season', c.season,
    'crest_league', c.league,
    'badge_league', case when b.kind = 'league_badge' then b.league end,
    'badge_kind', case when b.kind <> 'league_badge' then b.kind end,
    'badge_age', case when b.kind = 'pve_top10' then b.age end,
    'pennant_league', pn.league,
    'title_league', case when not coalesce(k.title_hidden, false) then t.league end,
    'legacy', l.units,
    'portrait_set', case when not coalesce(k.portrait_hidden, false) then ps.item end,
    'portrait_ornament', po.item,
    'player_title', pt.item))
  from (select 1) as one
  left join public.player_showcase_picks k on k.player_id = p_player
  left join lateral (
    select r.season, r.league from public.player_rewards r
    where r.player_id = p_player and r.kind = 'crest'
    order by (r.season = k.crest_season) desc nulls last, r.season desc
    limit 1
  ) c on true
  left join lateral (
    select r.kind, r.league, r.age from public.player_rewards r
    where r.player_id = p_player
      and (r.kind = 'league_badge' or (r.kind = k.badge_kind and r.season = k.badge_season))
    order by (r.kind = k.badge_kind and r.season = k.badge_season) desc nulls last, r.season desc
    limit 1
  ) b on true
  left join lateral (
    select r.league from public.player_rewards r
    where r.player_id = p_player and r.kind = 'crest'
    order by r.season desc
    limit 1
  ) pn on true
  left join lateral (
    select r.league from public.player_rewards r
    where r.player_id = p_player and r.kind = 'title'
      and r.season = (select max(s.number) from public.seasons s where s.status = 'settled')
  ) t on true
  left join lateral (
    select jsonb_object_agg(u.unit::text, u.league) as units
    from (
      select distinct on (r.unit) r.unit, r.league
      from public.player_rewards r
      left join public.player_legacy_picks lp on lp.player_id = r.player_id and lp.unit = r.unit
      where r.player_id = p_player and r.kind = 'legacy_unit'
      order by r.unit, (lp.season = r.season) desc nulls last, r.league desc, r.season desc
    ) u
  ) l on true
  left join lateral (
    select e.item from public.entitlements e
    where e.player_id = p_player and e.kind = 'portrait_set'
      and (e.item = k.portrait_set or e.item between 0 and 5)
    order by (e.item = k.portrait_set) desc nulls last, e.item desc
    limit 1
  ) ps on true
  left join lateral (
    select e.item from public.entitlements e
    where e.player_id = p_player and e.kind = 'portrait_ornament' and e.item = k.portrait_ornament
  ) po on true
  left join lateral (
    select e.item from public.entitlements e
    where e.player_id = p_player and e.kind = 'player_title' and e.item = k.player_title
  ) pt on true
$$;
comment on function private.player_showcase(uuid) is
  'Nagrody na pokaz (#641, #832, #60, #1292): {crest_season, crest_league, badge_league | badge_kind (+ badge_age), pennant_league, title_league, legacy {jednostka: liga}, portrait_set, portrait_ornament, player_title} z wyborów gracza w Skarbcu, klucze bez wartości pominięte.';
revoke all on function private.player_showcase(uuid) from public, anon, authenticated;
grant execute on function private.player_showcase(uuid) to service_role;

-- Te same reguły z RLS gracza z tokenu (SECURITY INVOKER). Test w `player_titles_test.sql` porównuje ją
-- z `private.player_showcase`.
create or replace function public.my_showcase()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'crest_season', c.season,
    'crest_league', c.league,
    'badge_league', case when b.kind = 'league_badge' then b.league end,
    'badge_kind', case when b.kind <> 'league_badge' then b.kind end,
    'badge_age', case when b.kind = 'pve_top10' then b.age end,
    'pennant_league', pn.league,
    'title_league', case when not coalesce(k.title_hidden, false) then t.league end,
    'legacy', l.units,
    'portrait_set', case when not coalesce(k.portrait_hidden, false) then ps.item end,
    'portrait_ornament', po.item,
    'player_title', pt.item))
  from (select 1) as one
  left join public.player_showcase_picks k on k.player_id = (select auth.uid())
  left join lateral (
    select r.season, r.league from public.player_rewards r
    where r.player_id = (select auth.uid()) and r.kind = 'crest'
    order by (r.season = k.crest_season) desc nulls last, r.season desc
    limit 1
  ) c on true
  left join lateral (
    select r.kind, r.league, r.age from public.player_rewards r
    where r.player_id = (select auth.uid())
      and (r.kind = 'league_badge' or (r.kind = k.badge_kind and r.season = k.badge_season))
    order by (r.kind = k.badge_kind and r.season = k.badge_season) desc nulls last, r.season desc
    limit 1
  ) b on true
  left join lateral (
    select r.league from public.player_rewards r
    where r.player_id = (select auth.uid()) and r.kind = 'crest'
    order by r.season desc
    limit 1
  ) pn on true
  left join lateral (
    select r.league from public.player_rewards r
    where r.player_id = (select auth.uid()) and r.kind = 'title'
      and r.season = (select max(s.number) from public.seasons s where s.status = 'settled')
  ) t on true
  left join lateral (
    select jsonb_object_agg(u.unit::text, u.league) as units
    from (
      select distinct on (r.unit) r.unit, r.league
      from public.player_rewards r
      left join public.player_legacy_picks lp on lp.player_id = r.player_id and lp.unit = r.unit
      where r.player_id = (select auth.uid()) and r.kind = 'legacy_unit'
      order by r.unit, (lp.season = r.season) desc nulls last, r.league desc, r.season desc
    ) u
  ) l on true
  left join lateral (
    select e.item from public.entitlements e
    where e.player_id = (select auth.uid()) and e.kind = 'portrait_set'
      and (e.item = k.portrait_set or e.item between 0 and 5)
    order by (e.item = k.portrait_set) desc nulls last, e.item desc
    limit 1
  ) ps on true
  left join lateral (
    select e.item from public.entitlements e
    where e.player_id = (select auth.uid()) and e.kind = 'portrait_ornament' and e.item = k.portrait_ornament
  ) po on true
  left join lateral (
    select e.item from public.entitlements e
    where e.player_id = (select auth.uid()) and e.kind = 'player_title' and e.item = k.player_title
  ) pt on true
$$;
comment on function public.my_showcase() is
  'Nagrody na pokaz (#641, #832, #60, #1292): to, co gracz z tokenu pokazuje innym; te same reguły co private.player_showcase, z RLS gracza.';
revoke all on function public.my_showcase() from public, anon, authenticated;
grant execute on function public.my_showcase() to authenticated, service_role;
