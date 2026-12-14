-- Zestawy portretu władcy, krok 2 (#60, ADR 0157): trwałe odblokowania, przyznanie za ligę i wybór w Skarbcu.
--
-- - `public.entitlements`: trwałe odblokowania gracza. Jeden wiersz na gracza i przedmiot (`kind`, `item`), ze źródłem
--   (`league` teraz; `admin`, `gold`, `cash` później, ADR 0116). Dziś jedyny rodzaj to `portrait_set`: zestaw portretu
--   (kolor pola tarczy, kształt tarczy i ramka). Id zestawu 0..5 to zestawy ligowe (id = liga, 0 Drewniana..5 Cesarska),
--   wyższe id czekają na zestawy ze sklepu. Pisze tylko serwer, gracz czyta swoje wiersze, admin wszystkie, wiersze
--   kasują się z kontem. Sezon i zerowanie zamku ich nie ruszają: odebrać je może tylko zwrot pieniędzy albo poprawka
--   admina (osobne tickety).
-- - `private.grant_season_rewards`: przy rozliczeniu gracz z minimum udziału dostaje zestaw ligi po spadku i zestawy
--   wszystkich niższych lig (drabinka ADR 0098). Idempotentne (`on conflict do nothing`). Anulowany sezon się nie
--   rozlicza, więc nic nie daje. Backfill z herbów (`crest`) już przyznanych w `player_rewards`.
-- - Wybór: `public.player_showcase_picks` dostaje `portrait_set` (wybrany zestaw) i `portrait_hidden` (świadomie bez
--   zestawu, dzisiejszy wygląd). Bez wyboru: zestaw najwyższej ligi z posiadanych. `public.showcase_pick` dostaje
--   miejsce `portrait` z nowym parametrem `p_set`; zestaw spoza kolekcji to `reward_not_owned`.
-- - Pokaz: `private.player_showcase` i `public.my_showcase` dostają klucz `portrait_set` (brak klucza: bez zestawu),
--   `public.showcase_state` listę `portrait_sets` i wybory `portrait_set`, `portrait_hidden`. Stare klienty pomijają
--   nieznane klucze.
-- - `private.purge_inactive_guests`: konto gościa z odblokowaniem nie znika (zakup albo nadanie przez admina).
--
-- Funkcje w najnowszych wersjach: `grant_season_rewards` z `20261221100000_legacy_units.sql`, `showcase_state`,
-- `showcase_pick`, `player_showcase` i `my_showcase` z `20261223100000_showcase_picks.sql`, `purge_inactive_guests`
-- z `20261125203532_purge_inactive_guests.sql`.
-- Nowe dane gracza: odblokowane zestawy ze źródłem i wybór zestawu (bez danych osobowych), kasują się z kontem.
-- Bez wpływu na symulację. pgTAP: `supabase/tests/database/portrait_sets_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Trwałe odblokowania
-- ---------------------------------------------------------------------------------------------

create table public.entitlements (
  player_id uuid not null references public.players (id) on delete cascade,
  kind text not null check (kind in ('portrait_set')),
  item smallint not null check (item between 0 and 255),
  source text not null check (source in ('league', 'admin', 'gold', 'cash')),
  created_at timestamptz not null default now(),
  primary key (player_id, kind, item)
);
comment on table public.entitlements is
  'Trwałe odblokowania (#60, ADR 0157, ADR 0116): kind portrait_set, item = id zestawu portretu (0..5 zestawy ligowe, id = liga; wyższe na sklep), source league | admin | gold | cash. Sezon i zerowanie zamku ich nie ruszają. Pisze tylko serwer.';

alter table public.entitlements enable row level security;
revoke all on public.entitlements from public, anon, authenticated;
grant select on public.entitlements to authenticated;
grant select, insert, update, delete on public.entitlements to service_role;

create policy "entitlements: odczyt własnych" on public.entitlements
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "entitlements: odczyt admina" on public.entitlements
  for select to authenticated using ((select public.is_admin()));

-- backfill: każdy herb to sezon z minimum udziału z ligą po spadku, więc daje zestawy tej ligi i niższych
insert into public.entitlements (player_id, kind, item, source)
select distinct r.player_id, 'portrait_set', l.item, 'league'
from public.player_rewards r
cross join lateral generate_series(0, r.league::integer) as l(item)
where r.kind = 'crest'
on conflict do nothing;

-- ---------------------------------------------------------------------------------------------
-- Wybór zestawu
-- ---------------------------------------------------------------------------------------------

alter table public.player_showcase_picks
  add column portrait_set smallint check (portrait_set between 0 and 255),
  add column portrait_hidden boolean not null default false,
  add constraint player_showcase_picks_portrait_check check (not (portrait_hidden and portrait_set is not null));
comment on column public.player_showcase_picks.portrait_set is
  'Zestaw portretu (#60, item z entitlements). Null: zestaw najwyższej ligi z posiadanych, chyba że portrait_hidden.';
comment on column public.player_showcase_picks.portrait_hidden is
  'Zestaw portretu (#60): true, gdy gracz wybrał wygląd bez zestawu.';

-- ---------------------------------------------------------------------------------------------
-- Przyznawanie przy rozliczeniu
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261221100000_legacy_units.sql`, plus zestawy portretu ligi i niższych lig.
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
  'Nagrody za ligę (#641, ADR 0108; #822; #817; #60): herb, odznaka, trofeum sezonu, tytuł (od Złotej), jednostka dziedzictwa (private.season_legacy_unit), zestawy portretu ligi i niższych (entitlements), Pionier (Sezon 1) z season_results z minimum udziału i top 10 PvE każdej epoki. Woła private.settle_season.';
revoke all on function private.grant_season_rewards(integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Stan Skarbca
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261223100000_showcase_picks.sql`, plus `portrait_sets` (id posiadanych zestawów rosnąco) i wybory
-- `portrait_set`, `portrait_hidden` w `picks`.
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
    'picks', coalesce((select jsonb_strip_nulls(jsonb_build_object('crest_season', k.crest_season,
        'badge_kind', k.badge_kind, 'badge_season', k.badge_season, 'title_hidden', k.title_hidden,
        'portrait_set', k.portrait_set, 'portrait_hidden', k.portrait_hidden))
      from public.player_showcase_picks k where k.player_id = p_player), '{}'::jsonb),
    'legacy_picks', coalesce((select jsonb_object_agg(lp.unit::text, lp.season)
      from public.player_legacy_picks lp where lp.player_id = p_player), '{}'::jsonb),
    'showcase', private.player_showcase(p_player))
$$;
comment on function public.showcase_state(uuid) is
  'Skarbiec (#832, #60): kolekcja (herby, odznaki, tytuł, który obowiązuje, jednostki dziedzictwa, zestawy portretu), wybory i pokaz gracza. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_state(uuid) from public, anon, authenticated;
grant execute on function public.showcase_state(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis wyboru (nowy parametr `p_set`: drop + create)
-- ---------------------------------------------------------------------------------------------

drop function public.showcase_pick(uuid, text, text, integer, boolean);

-- Jak w `20261223100000_showcase_picks.sql`, plus miejsce `portrait`:
-- - `p_set`: zestaw portretu z kolekcji (`entitlements`);
-- - `p_hidden` true: świadomie bez zestawu;
-- - oba null (albo `p_hidden` false): domyślny, zestaw najwyższej ligi z posiadanych.
-- `p_set` w innym miejscu to `bad_pick`.
create function public.showcase_pick(p_player uuid, p_slot text, p_kind text default null,
  p_season integer default null, p_hidden boolean default null, p_set integer default null)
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
  else
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  return public.showcase_state(p_player);
end;
$$;
comment on function public.showcase_pick(uuid, text, text, integer, boolean, integer) is
  'Skarbiec (#832, #60): wybór herbu, odznaki, tytułu, proporca albo zestawu portretu (p_set; p_hidden: bez zestawu) z kolekcji gracza; nagroda spoza kolekcji to reward_not_owned. Zwraca showcase_state. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_pick(uuid, text, text, integer, boolean, integer) from public, anon, authenticated;
grant execute on function public.showcase_pick(uuid, text, text, integer, boolean, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Pokaz z wyborów
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261223100000_showcase_picks.sql`, plus `portrait_set`: wybrany zestaw, jeśli gracz go ma; inaczej zestaw
-- najwyższej ligi z posiadanych (id 0..5); bez klucza, gdy gracz wybrał wygląd bez zestawu albo nie ma żadnego.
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
    'portrait_set', case when not coalesce(k.portrait_hidden, false) then ps.item end))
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
$$;
comment on function private.player_showcase(uuid) is
  'Nagrody na pokaz (#641, #832, #60): {crest_season, crest_league, badge_league | badge_kind (+ badge_age), pennant_league, title_league, legacy {jednostka: liga}, portrait_set} z wyborów gracza w Skarbcu, klucze bez wartości pominięte.';
revoke all on function private.player_showcase(uuid) from public, anon, authenticated;
grant execute on function private.player_showcase(uuid) to service_role;

-- Te same reguły z RLS gracza z tokenu (SECURITY INVOKER). Test w `portrait_sets_test.sql` i
-- `showcase_picks_test.sql` porównuje ją z `private.player_showcase`.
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
    'portrait_set', case when not coalesce(k.portrait_hidden, false) then ps.item end))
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
$$;
comment on function public.my_showcase() is
  'Nagrody na pokaz (#641, #832, #60): to, co gracz z tokenu pokazuje innym; te same reguły co private.player_showcase, z RLS gracza.';
revoke all on function public.my_showcase() from public, anon, authenticated;
grant execute on function public.my_showcase() to authenticated, service_role;

-- ---------------------------------------------------------------------------------------------
-- Czyszczenie gości nie kasuje odblokowań
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261125203532_purge_inactive_guests.sql`, plus warunek: konto z trwałym odblokowaniem zostaje. Zestaw
-- za ligę wymaga dziś nicku, ale admin (#1068) albo sklep (#1069) mogą dać zestaw gościowi „Gracz”.
create or replace function private.purge_inactive_guests(
  p_idle interval default interval '7 days',
  p_limit integer default 1000
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  if p_idle < interval '1 day' then
    raise exception 'p_idle must be at least 1 day';
  end if;
  with doomed as (
    select u.id
    from auth.users u
    join public.players p on p.id = u.id
    where u.is_anonymous
      and p.nickname = 'Gracz'
      and greatest(
            u.created_at, u.last_sign_in_at, u.updated_at, p.updated_at,
            (select max(s.updated_at) from auth.sessions s where s.user_id = u.id),
            (select max(rt.updated_at) from auth.refresh_tokens rt where rt.user_id = u.id::text)
          ) < now() - p_idle
      and not exists (select 1 from public.castles c where c.player_id = u.id)
      and not exists (select 1 from public.defense_layouts d where d.player_id = u.id)
      and not exists (select 1 from public.attacks a where a.attacker_id = u.id or a.defender_id = u.id)
      and not exists (select 1 from public.pve_wave_runs w where w.player_id = u.id)
      and not exists (select 1 from private.pve_awards pa where pa.player_id = u.id)
      and not exists (select 1 from private.scout_missions m where m.attacker_id = u.id or m.defender_id = u.id)
      and not exists (select 1 from public.shields sh where sh.player_id = u.id)
      and not exists (select 1 from public.ad_rewards ar where ar.player_id = u.id)
      and not exists (select 1 from public.castle_loot_pending lp where lp.player_id = u.id)
      and not exists (select 1 from private.target_searches ts where ts.player_id = u.id)
      and not exists (select 1 from public.entitlements e where e.player_id = u.id)
    order by u.created_at
    limit greatest(p_limit, 0)
  )
  delete from auth.users u using doomed where u.id = doomed.id;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;
revoke all on function private.purge_inactive_guests(interval, integer) from public, anon, authenticated, service_role;
