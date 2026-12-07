-- Skarbiec (#832, ADR 0098, 0108): gracz wybiera, którą z posiadanych nagród pokazuje innym.
--
-- - `public.player_showcase_picks`: jeden wiersz na gracza: herb (`crest_season`), odznaka (`badge_kind`
--   i `badge_season`: odznaka ligi, „Pionier” albo top 10 PvE) i ukrycie tytułu (`title_hidden`). Pole puste:
--   jak dotąd, czyli herb i odznaka ligi z ostatniego sezonu z minimum udziału, tytuł pokazany.
-- - `public.player_legacy_picks`: wariant proporca jednostki dziedzictwa (sezon wiersza `legacy_unit`), jeden na
--   jednostkę. Bez wiersza: najwyższa liga, jak dotąd w kliencie.
-- - Gracz czyta swoje wybory, admin wszystkie. Nikt z klienta nie pisze: zapis tylko przez `public.showcase_pick`
--   dla service_role (Edge Function `showcase`, id gracza z tokenu). Funkcja odrzuca nagrodę spoza kolekcji
--   (`reward_not_owned`). `public.showcase_state` (też tylko service_role) daje Skarbcowi kolekcję, wybory i pokaz.
-- - `private.player_showcase` i `public.my_showcase` liczą pokaz z wyborów. Nowe klucze: `badge_kind` („pioneer”,
--   „pve_top10”) zamiast `badge_league`, gdy odznaką nie jest liga, `badge_age` (epoka top 10 PvE) i `legacy`
--   (jednostka → liga wariantu proporca). Proporzec ligi na Dworze (`pennant_league`) zostaje z ostatniego sezonu.
--
-- Nowe dane gracza: wybór nagród na pokaz (bez danych osobowych), kasują się z kontem. Bez wpływu na symulację.
-- pgTAP: `supabase/tests/database/showcase_picks_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Tabele
-- ---------------------------------------------------------------------------------------------

create table public.player_showcase_picks (
  player_id uuid primary key references public.players (id) on delete cascade,
  crest_season integer check (crest_season >= 1),
  badge_kind text check (badge_kind in ('league_badge', 'pioneer', 'pve_top10')),
  badge_season integer check (badge_season >= 1),
  title_hidden boolean not null default false,
  updated_at timestamptz not null default now(),
  check ((badge_kind is null) = (badge_season is null))
);
comment on table public.player_showcase_picks is
  'Skarbiec (#832): który herb i którą odznakę gracz pokazuje (sezon wiersza player_rewards) i czy ukrywa tytuł. Puste pole: domyślny pokaz. Pisze tylko serwer (showcase_pick).';

create table public.player_legacy_picks (
  player_id uuid not null references public.players (id) on delete cascade,
  unit smallint not null check (unit >= 0),
  season integer not null check (season >= 1),
  updated_at timestamptz not null default now(),
  primary key (player_id, unit)
);
comment on table public.player_legacy_picks is
  'Skarbiec (#832): wariant proporca jednostki dziedzictwa (sezon wiersza legacy_unit w player_rewards). Bez wiersza najwyższa liga. Pisze tylko serwer (showcase_pick).';

alter table public.player_showcase_picks enable row level security;
alter table public.player_legacy_picks enable row level security;

revoke all on public.player_showcase_picks, public.player_legacy_picks from public, anon, authenticated;
grant select on public.player_showcase_picks, public.player_legacy_picks to authenticated;
grant select, insert, update, delete on public.player_showcase_picks, public.player_legacy_picks to service_role;

create policy "player_showcase_picks: odczyt własnych" on public.player_showcase_picks
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "player_showcase_picks: odczyt admina" on public.player_showcase_picks
  for select to authenticated using ((select public.is_admin()));
create policy "player_legacy_picks: odczyt własnych" on public.player_legacy_picks
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "player_legacy_picks: odczyt admina" on public.player_legacy_picks
  for select to authenticated using ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Stan Skarbca
-- ---------------------------------------------------------------------------------------------

-- Kolekcja gracza do Skarbca, jego wybory i pokaz w jednym obiekcie (Edge Function `showcase`, akcja `state`):
-- `crests` [[sezon, liga]], `badges` [{kind, season, league | age}], `title` {season, league} (tylko tytuł, który
-- obowiązuje: z ostatniego rozliczonego sezonu), `legacy` [{season, unit, league}], wszystko od najnowszego sezonu;
-- `picks` {crest_season, badge_kind, badge_season, title_hidden}, `legacy_picks` {jednostka: sezon} i `showcase`.
-- Trofea i władców klient ma z innych źródeł (`player_rewards` przez REST, funkcja `rulers`).
create function public.showcase_state(p_player uuid)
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
    'picks', coalesce((select jsonb_strip_nulls(jsonb_build_object('crest_season', k.crest_season,
        'badge_kind', k.badge_kind, 'badge_season', k.badge_season, 'title_hidden', k.title_hidden))
      from public.player_showcase_picks k where k.player_id = p_player), '{}'::jsonb),
    'legacy_picks', coalesce((select jsonb_object_agg(lp.unit::text, lp.season)
      from public.player_legacy_picks lp where lp.player_id = p_player), '{}'::jsonb),
    'showcase', private.player_showcase(p_player))
$$;
comment on function public.showcase_state(uuid) is
  'Skarbiec (#832): kolekcja (herby, odznaki, tytuł, który obowiązuje, jednostki dziedzictwa), wybory i pokaz gracza. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_state(uuid) from public, anon, authenticated;
grant execute on function public.showcase_state(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis wyboru
-- ---------------------------------------------------------------------------------------------

-- Wybór gracza `p_player` (id z tokenu w Edge Function) w miejscu `p_slot`:
-- - `crest`: herb z sezonu `p_season`; null wraca do domyślnego.
-- - `badge`: odznaka `p_kind` (league_badge, pioneer, pve_top10) z sezonu `p_season`; oba null wracają do domyślnej.
-- - `title`: `p_hidden` ukrywa albo pokazuje tytuł.
-- - `pennant`: proporzec jednostki dziedzictwa z sezonu `p_season` (jednostka z wiersza nagrody).
-- Zwraca nowy stan Skarbca (`public.showcase_state`).
create function public.showcase_pick(p_player uuid, p_slot text, p_kind text default null,
  p_season integer default null, p_hidden boolean default null)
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
  else
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  return public.showcase_state(p_player);
end;
$$;
comment on function public.showcase_pick(uuid, text, text, integer, boolean) is
  'Skarbiec (#832): wybór herbu, odznaki, tytułu albo proporca z kolekcji gracza; nagroda spoza kolekcji to reward_not_owned. Zwraca showcase_state. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_pick(uuid, text, text, integer, boolean) from public, anon, authenticated;
grant execute on function public.showcase_pick(uuid, text, text, integer, boolean) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Pokaz z wyborów
-- ---------------------------------------------------------------------------------------------

-- Herb: wybrany, inaczej z ostatniego sezonu. Odznaka: wybrana, inaczej odznaka ligi z ostatniego sezonu („Pionier”
-- i top 10 PvE tylko z wyboru, jak dotąd). Proporzec na Dworze: liga ostatniego herbu. Tytuł: z ostatniego rozliczonego sezonu, chyba że
-- ukryty. Jednostki dziedzictwa: wybrany wariant, inaczej najwyższa liga. Bez nagród: pusty obiekt.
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
    'legacy', l.units))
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
$$;
comment on function private.player_showcase(uuid) is
  'Nagrody na pokaz (#641, #832): {crest_season, crest_league, badge_league | badge_kind (+ badge_age), pennant_league, title_league, legacy {jednostka: liga}} z wyborów gracza w Skarbcu, klucze bez wartości pominięte.';
revoke all on function private.player_showcase(uuid) from public, anon, authenticated;
grant execute on function private.player_showcase(uuid) to service_role;

-- Te same reguły z RLS gracza z tokenu (SECURITY INVOKER, jak w `*_my_showcase_invoker.sql`). Test w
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
    'legacy', l.units))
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
$$;
comment on function public.my_showcase() is
  'Nagrody na pokaz (#641, #832): to, co gracz z tokenu pokazuje innym; te same reguły co private.player_showcase, z RLS gracza.';
revoke all on function public.my_showcase() from public, anon, authenticated;
grant execute on function public.my_showcase() to authenticated, service_role;
