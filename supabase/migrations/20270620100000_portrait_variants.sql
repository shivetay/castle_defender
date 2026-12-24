-- Drugi wygląd Mieszka I i Jana III (#1352, ADR 0238): gracz wybiera jeden z dwóch portretów swojego władcy.
--
-- - Wybór: `public.player_showcase_picks.portrait_variant` (0: pierwszy wygląd, domyślny; 1: drugi). Jeden wybór na
--   konto, bo gracz ma naraz jednego władcę. Kasuje się z kontem jak reszta wiersza.
-- - `showcase_pick` dostaje miejsce `variant` i parametr `p_variant`. Wybiera tylko gracz, który ma Mieszka albo Jana
--   (`reward_not_owned`); inne wartości niż 0 i 1 to `bad_pick`.
-- - Stan i pokaz (`private.player_showcase`, `public.my_showcase`) dostają klucz `portrait_variant` tylko dla drugiego
--   wyglądu, a przez pokaz widzą go rywale. Gra bez tej wersji pomija klucz, a przy władcy bez drugiego wyglądu klucz nic nie zmienia.
--
-- Funkcje jak w `20270518100000_player_titles.sql`. Bez nowych tabel i uprawnień klienta: kolumnę pisze tylko serwer,
-- a gracz czyta swój wiersz jak dotąd. Bez wpływu na symulację bitwy.
-- pgTAP: `supabase/tests/database/portrait_variants_test.sql`.

alter table public.player_showcase_picks
  add column portrait_variant smallint not null default 0 check (portrait_variant in (0, 1));
comment on column public.player_showcase_picks.portrait_variant is
  'Wygląd portretu Mieszka I i Jana III (#1352, ADR 0238): 0 pierwszy, 1 drugi. U innych władców bez znaczenia.';

-- ---------------------------------------------------------------------------------------------
-- Stan Skarbca z wyborem wyglądu
-- ---------------------------------------------------------------------------------------------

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
        'portrait_hidden', k.portrait_hidden, 'portrait_variant', nullif(k.portrait_variant, 0),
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
  'Skarbiec (#832, #60, #1292, #1352): kolekcja (herby, odznaki, tytuł, który obowiązuje, jednostki dziedzictwa, zestawy portretu, ozdoby pod portretem, tytuły gracza), wybory i pokaz gracza. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_state(uuid) from public, anon, authenticated;
grant execute on function public.showcase_state(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis wyboru (nowy parametr `p_variant`: drop + create)
-- ---------------------------------------------------------------------------------------------

drop function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer);

create function public.showcase_pick(p_player uuid, p_slot text, p_kind text default null,
  p_season integer default null, p_hidden boolean default null, p_set integer default null,
  p_ornament integer default null, p_title integer default null,
  p_variant integer default null)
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
  if p_variant is not null and p_slot is distinct from 'variant' then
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
  elsif p_slot = 'variant' then
    if p_kind is not null or p_season is not null or p_hidden is not null or p_variant is null
        or p_variant not in (0, 1) then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    -- drugi wygląd mają tylko Mieszko I (2) i Jan III (3)
    if not exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = 'ruler' and e.item in (2, 3)) then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    insert into public.player_showcase_picks (player_id, portrait_variant) values (p_player, p_variant)
    on conflict (player_id) do update set portrait_variant = excluded.portrait_variant, updated_at = now();
  else
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  return public.showcase_state(p_player);
end;
$$;
comment on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer, integer) is
  'Skarbiec (#832, #60, #1292, #1352): wybór herbu, odznaki, tytułu, proporca, zestawu portretu (p_set; p_hidden: bez zestawu), ozdoby pod portretem (p_ornament; p_hidden: bez ozdoby), tytułu gracza (p_title; p_hidden: bez tytułu) albo wyglądu władcy (p_variant 0 | 1, Mieszko I i Jan III) z kolekcji gracza; nagroda spoza kolekcji to reward_not_owned. Zwraca showcase_state. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer, integer)
  from public, anon, authenticated;
grant execute on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Pokaz z wyborów
-- ---------------------------------------------------------------------------------------------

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
    'player_title', pt.item,
    'portrait_variant', nullif(k.portrait_variant, 0)))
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
  'Nagrody na pokaz (#641, #832, #60, #1292, #1352): {crest_season, crest_league, badge_league | badge_kind (+ badge_age), pennant_league, title_league, legacy {jednostka: liga}, portrait_set, portrait_ornament, player_title, portrait_variant} z wyborów gracza w Skarbcu, klucze bez wartości pominięte.';
revoke all on function private.player_showcase(uuid) from public, anon, authenticated;
grant execute on function private.player_showcase(uuid) to service_role;

-- Te same reguły z RLS gracza z tokenu (SECURITY INVOKER). Test w `portrait_variants_test.sql` porównuje ją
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
    'player_title', pt.item,
    'portrait_variant', nullif(k.portrait_variant, 0)))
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
  'Nagrody na pokaz (#641, #832, #60, #1292, #1352): to, co gracz z tokenu pokazuje innym; te same reguły co private.player_showcase, z RLS gracza.';
revoke all on function public.my_showcase() from public, anon, authenticated;
grant execute on function public.my_showcase() to authenticated, service_role;
