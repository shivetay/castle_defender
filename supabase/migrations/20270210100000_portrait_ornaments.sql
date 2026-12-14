-- Ozdoby pod portretem władcy i katalog kosmetyki, krok „serwer” (#60, ADR 0158).
--
-- - `public.cosmetic_items`: katalog elementów kosmetyki dla panelu admina (#1068). Rodzaj (`portrait_set`,
--   `portrait_ornament`), id, kategoria, podkategoria, nazwa PL/EN i sposoby zdobycia (`league`, `shop`, `admin`).
--   Admin tylko czyta, gracz i anon nic. Nowy element dodaje migracja razem z rysunkiem w kodzie klienta.
--   Startowo: zestawy ligowe 0..5 i trzy ozdoby (rogi, flagi, trąby). Bez danych osobowych.
-- - `public.entitlements`: rodzaj `portrait_ornament` i klucz obcy (`kind`, `item`) do katalogu, więc odblokowanie
--   spoza katalogu się nie zapisze (zestaw sklepu najpierw potrzebuje wiersza w katalogu). Ozdoby daje tylko sklep
--   (#1069) i admin (#1068); rozliczenie sezonu ich nie przyznaje i nie rusza.
-- - Wybór: `public.player_showcase_picks.portrait_ornament` (null: bez ozdoby; ozdoba nie ma domyślnej).
--   `public.showcase_pick` dostaje miejsce `ornament` z nowym parametrem `p_ornament`; ozdoba spoza kolekcji to
--   `reward_not_owned`, `p_hidden` true zdejmuje ozdobę.
-- - Pokaz: `private.player_showcase` i `public.my_showcase` dostają klucz `portrait_ornament` (brak klucza: bez
--   ozdoby, także gdy odblokowanie zostało odebrane), `public.showcase_state` listę `portrait_ornaments` i wybór
--   `portrait_ornament`. Stare klienty pomijają nieznane klucze.
-- - `public.showcase_state` oddaje w `picks` zestaw i ozdobę tylko wtedy, gdy gracz je ma. Po odebraniu (zwrot)
--   wybór znika także ze stanu, więc ekran wyboru nie wskazuje elementu spoza kolekcji.
-- - `private.purge_inactive_guests` z `20270209100000_portrait_sets.sql` już chroni konto z dowolnym odblokowaniem,
--   więc gość z samą ozdobą nie znika (bez zmian w funkcji).
--
-- Funkcje w najnowszych wersjach: `showcase_state`, `showcase_pick`, `player_showcase` i `my_showcase`
-- z `20270209100000_portrait_sets.sql`.
-- Nowe dane gracza: odblokowane ozdoby ze źródłem (`entitlements`) i wybrana ozdoba (bez danych osobowych),
-- kasują się z kontem. Bez wpływu na symulację. pgTAP: `supabase/tests/database/portrait_ornaments_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog kosmetyki
-- ---------------------------------------------------------------------------------------------

create table public.cosmetic_items (
  kind text not null check (kind in ('portrait_set', 'portrait_ornament')),
  item smallint not null check (item between 0 and 255),
  category text not null check (char_length(category) between 1 and 64),
  subcategory text not null check (char_length(subcategory) between 1 and 64),
  name_pl text not null check (char_length(name_pl) between 1 and 64),
  name_en text not null check (char_length(name_en) between 1 and 64),
  obtained text[] not null check (cardinality(obtained) >= 1 and obtained <@ array['league', 'shop', 'admin']),
  primary key (kind, item)
);
comment on table public.cosmetic_items is
  'Katalog kosmetyki (#60, ADR 0158) dla panelu admina: kind portrait_set | portrait_ornament, item = id (jak w entitlements), kategoria, podkategoria, nazwa PL/EN, obtained: league | shop | admin. Admin tylko czyta; nowy element dodaje migracja razem z rysunkiem w kodzie.';

alter table public.cosmetic_items enable row level security;
revoke all on public.cosmetic_items from public, anon, authenticated, service_role;
grant select on public.cosmetic_items to authenticated, service_role;

create policy "cosmetic_items: odczyt admina" on public.cosmetic_items
  for select to authenticated using ((select public.is_admin()));

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained) values
  ('portrait_set', 0, 'Zestawy portretu', 'Ligowe', 'Zestaw ligi Drewnianej', 'Wooden League set', '{league,admin}'),
  ('portrait_set', 1, 'Zestawy portretu', 'Ligowe', 'Zestaw ligi Kamiennej', 'Stone League set', '{league,admin}'),
  ('portrait_set', 2, 'Zestawy portretu', 'Ligowe', 'Zestaw ligi Żelaznej', 'Iron League set', '{league,admin}'),
  ('portrait_set', 3, 'Zestawy portretu', 'Ligowe', 'Zestaw ligi Stalowej', 'Steel League set', '{league,admin}'),
  ('portrait_set', 4, 'Zestawy portretu', 'Ligowe', 'Zestaw ligi Złotej', 'Golden League set', '{league,admin}'),
  ('portrait_set', 5, 'Zestawy portretu', 'Ligowe', 'Zestaw ligi Cesarskiej', 'Imperial League set', '{league,admin}'),
  ('portrait_ornament', 0, 'Ozdoby pod portretem', 'Rogi', 'Skrzyżowane rogi', 'Crossed horns', '{shop,admin}'),
  ('portrait_ornament', 1, 'Ozdoby pod portretem', 'Flagi', 'Skrzyżowane flagi', 'Crossed flags', '{shop,admin}'),
  ('portrait_ornament', 2, 'Ozdoby pod portretem', 'Trąby', 'Skrzyżowane trąby', 'Crossed trumpets', '{shop,admin}');

-- ---------------------------------------------------------------------------------------------
-- Odblokowania: ozdoby i tylko elementy z katalogu
-- ---------------------------------------------------------------------------------------------

alter table public.entitlements
  drop constraint entitlements_kind_check,
  add constraint entitlements_kind_check check (kind in ('portrait_set', 'portrait_ornament')),
  add constraint entitlements_item_fkey foreign key (kind, item) references public.cosmetic_items (kind, item);
-- indeks pod klucz obcy (kontrola przy zmianie katalogu, zestawienia admina po elemencie)
create index entitlements_kind_item_idx on public.entitlements (kind, item);
comment on table public.entitlements is
  'Trwałe odblokowania (#60, ADR 0157, ADR 0158, ADR 0116): kind portrait_set (item = id zestawu portretu, 0..5 zestawy ligowe, id = liga) albo portrait_ornament (item = id ozdoby pod portretem, tylko sklep i admin), zawsze z katalogu public.cosmetic_items; source league | admin | gold | cash. Sezon i zerowanie zamku ich nie ruszają. Pisze tylko serwer.';

-- ---------------------------------------------------------------------------------------------
-- Wybór ozdoby
-- ---------------------------------------------------------------------------------------------

alter table public.player_showcase_picks
  add column portrait_ornament smallint check (portrait_ornament between 0 and 255);
comment on column public.player_showcase_picks.portrait_ornament is
  'Ozdoba pod portretem (#60, ADR 0158, item z entitlements). Null: bez ozdoby (ozdoba nie ma domyślnej).';

-- ---------------------------------------------------------------------------------------------
-- Stan Skarbca
-- ---------------------------------------------------------------------------------------------

-- Jak w `20270209100000_portrait_sets.sql`, plus `portrait_ornaments` (id posiadanych ozdób rosnąco) i wybór
-- `portrait_ornament` w `picks`. Wybór zestawu i ozdoby tylko z posiadanych (po zwrocie znika, jak w pokazie).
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
    'picks', coalesce((select jsonb_strip_nulls(jsonb_build_object('crest_season', k.crest_season,
        'badge_kind', k.badge_kind, 'badge_season', k.badge_season, 'title_hidden', k.title_hidden,
        'portrait_set', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'portrait_set' and e.item = k.portrait_set),
        'portrait_hidden', k.portrait_hidden,
        'portrait_ornament', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'portrait_ornament' and e.item = k.portrait_ornament)))
      from public.player_showcase_picks k where k.player_id = p_player), '{}'::jsonb),
    'legacy_picks', coalesce((select jsonb_object_agg(lp.unit::text, lp.season)
      from public.player_legacy_picks lp where lp.player_id = p_player), '{}'::jsonb),
    'showcase', private.player_showcase(p_player))
$$;
comment on function public.showcase_state(uuid) is
  'Skarbiec (#832, #60): kolekcja (herby, odznaki, tytuł, który obowiązuje, jednostki dziedzictwa, zestawy portretu, ozdoby pod portretem), wybory i pokaz gracza. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_state(uuid) from public, anon, authenticated;
grant execute on function public.showcase_state(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis wyboru (nowy parametr `p_ornament`: drop + create)
-- ---------------------------------------------------------------------------------------------

drop function public.showcase_pick(uuid, text, text, integer, boolean, integer);

-- Jak w `20270209100000_portrait_sets.sql`, plus miejsce `ornament`:
-- - `p_ornament`: ozdoba pod portretem z kolekcji (`entitlements`);
-- - `p_hidden` true: bez ozdoby.
-- Dokładnie jedno z nich; `p_ornament` w innym miejscu to `bad_pick`.
create function public.showcase_pick(p_player uuid, p_slot text, p_kind text default null,
  p_season integer default null, p_hidden boolean default null, p_set integer default null,
  p_ornament integer default null)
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
  else
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  return public.showcase_state(p_player);
end;
$$;
comment on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer) is
  'Skarbiec (#832, #60): wybór herbu, odznaki, tytułu, proporca, zestawu portretu (p_set; p_hidden: bez zestawu) albo ozdoby pod portretem (p_ornament; p_hidden: bez ozdoby) z kolekcji gracza; nagroda spoza kolekcji to reward_not_owned. Zwraca showcase_state. Tylko dla service_role (Edge Function showcase).';
revoke all on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer)
  from public, anon, authenticated;
grant execute on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Pokaz z wyborów
-- ---------------------------------------------------------------------------------------------

-- Jak w `20270209100000_portrait_sets.sql`, plus `portrait_ornament`: wybrana ozdoba, jeśli gracz ją ma; bez klucza,
-- gdy nie wybrał ozdoby albo odblokowanie zostało odebrane.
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
    'portrait_ornament', po.item))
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
$$;
comment on function private.player_showcase(uuid) is
  'Nagrody na pokaz (#641, #832, #60): {crest_season, crest_league, badge_league | badge_kind (+ badge_age), pennant_league, title_league, legacy {jednostka: liga}, portrait_set, portrait_ornament} z wyborów gracza w Skarbcu, klucze bez wartości pominięte.';
revoke all on function private.player_showcase(uuid) from public, anon, authenticated;
grant execute on function private.player_showcase(uuid) to service_role;

-- Te same reguły z RLS gracza z tokenu (SECURITY INVOKER). Test w `portrait_ornaments_test.sql` porównuje ją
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
    'portrait_ornament', po.item))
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
$$;
comment on function public.my_showcase() is
  'Nagrody na pokaz (#641, #832, #60): to, co gracz z tokenu pokazuje innym; te same reguły co private.player_showcase, z RLS gracza.';
revoke all on function public.my_showcase() from public, anon, authenticated;
grant execute on function public.my_showcase() to authenticated, service_role;
