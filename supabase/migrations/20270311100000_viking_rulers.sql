-- Władcy wikingowie Jarl i Konung na serwerze (#1211, #270, ADR 0192): posiadanie, wybór przy nowym zamku i cofnięcie.
--
-- - Posiadanie: nowy rodzaj `ruler` w katalogu `cosmetic_items` i w `entitlements` (0 Jarl, 1 Konung), na razie tylko
--   od admina. Nadaje i cofa Edge Function `admin_cosmetics` (`cosmetics_grant`, `cosmetics_revoke`) z wpisem w logu.
--   Bez `shop` w sposobie zdobycia żadna oferta za złoto ich nie sprzeda (`shop_offers_cosmetic`, `claim_offer`).
-- - `public.castle_rulers`: władca wybrany do obecnego zamku. Wiersz jest tylko wtedy, gdy gracz wybrał wikinga; bez
--   niego obowiązuje wybór na sezon (`season_rulers`, ADR 0112). Znika razem z zamkiem (reset, start sezonu) i z kontem.
--   Pisze tylko serwer, gracz czyta swój wiersz, admin wszystkie.
-- - `public.ruler_choose`: wikinga wybiera się tylko bez zamku na serwerze (inaczej `castle_running`), także bez sezonu.
--   Do założenia zamku wybór można zmienić. Nie zużywa wyboru na sezon.
-- - Cofnięcie odblokowania (wyzwalacz na `entitlements`, więc także przyszły zwrot pieniędzy): przy istniejącym zamku
--   wiersz zmienia się na Kasztelana do końca tego zamku, bez zamku wybór znika.
-- - `private.check_castle_ruler`: z wikingiem w `castle_rulers` zapis gracza musi mieć dokładnie tego władcę; Kasztelan
--   też odpada (inaczej oszust ominąłby reguły wikinga z #1213). Serwer zapisu zamku nie zmienia, bo nowa `revision`
--   dałaby konflikt na telefonie.
-- - `private.season_ruler_of`: do ataku idą tylko władcy z draftu. Perk wikinga i kolumny ataku dokłada #1213, do tego
--   czasu atak z wikingiem liczy się jak z Kasztelanem.
--
-- Nowe dane gracza: odblokowany władca i władca obecnego zamku (bez danych osobowych), kasują się z kontem.
-- Bez wpływu na symulację. pgTAP: `supabase/tests/database/viking_rulers_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Posiadanie
-- ---------------------------------------------------------------------------------------------

-- Wikingowie w kolejności id w katalogu: pozycja w tablicy - 1 = `item`.
create function private.viking_ruler_ids()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['jarl', 'konung']
$$;
revoke all on function private.viking_ruler_ids() from public, anon, authenticated;
grant execute on function private.viking_ruler_ids() to service_role;

alter table public.cosmetic_items
  drop constraint cosmetic_items_kind_check,
  add constraint cosmetic_items_kind_check check (kind in ('portrait_set', 'portrait_ornament', 'ruler'));
alter table public.entitlements
  drop constraint entitlements_kind_check,
  add constraint entitlements_kind_check check (kind in ('portrait_set', 'portrait_ornament', 'ruler'));
comment on table public.cosmetic_items is
  'Katalog kosmetyki (#60, ADR 0158) i władców (#1211, ADR 0192) dla panelu admina: kind portrait_set | portrait_ornament | ruler, item = id (jak w entitlements), kategoria, podkategoria, nazwa PL/EN, obtained: league | shop | admin. Admin tylko czyta; nowy element dodaje migracja.';
comment on table public.entitlements is
  'Trwałe odblokowania (#60, ADR 0157, ADR 0158, ADR 0116, ADR 0192): kind portrait_set (item = id zestawu portretu, 0..5 zestawy ligowe, id = liga), portrait_ornament (item = id ozdoby pod portretem) albo ruler (0 Jarl, 1 Konung), zawsze z katalogu public.cosmetic_items; source league | admin | gold | cash. Sezon i zerowanie zamku ich nie ruszają. Pisze tylko serwer.';

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained) values
  ('ruler', 0, 'Władcy', 'Wikingowie', 'Jarl', 'Jarl', '{admin}'),
  ('ruler', 1, 'Władcy', 'Wikingowie', 'Konung', 'Konung', '{admin}');

-- ---------------------------------------------------------------------------------------------
-- Władca obecnego zamku
-- ---------------------------------------------------------------------------------------------

create table public.castle_rulers (
  player_id uuid primary key references public.players (id) on delete cascade,
  ruler text not null check (ruler in ('kasztelan', 'jarl', 'konung')),
  chosen_at timestamptz not null default now()
);
comment on table public.castle_rulers is
  'Władca wybrany do obecnego zamku (#1211, ADR 0192): jarl | konung, a kasztelan po cofnięciu odblokowania w trakcie zamku. Bez wiersza obowiązuje wybór na sezon (season_rulers). Znika z zamkiem. Pisze tylko serwer (ruler_choose, wyzwalacze).';

alter table public.castle_rulers enable row level security;
revoke all on public.castle_rulers from public, anon, authenticated, service_role;
grant select on public.castle_rulers to authenticated;
grant select, insert, update, delete on public.castle_rulers to service_role;

create policy "castle_rulers: odczyt własnych" on public.castle_rulers
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "castle_rulers: odczyt admina" on public.castle_rulers
  for select to authenticated using ((select public.is_admin()));

-- Zamek znika (reset, start sezonu): wybór do niego też. Wyzwalacz, a nie reset_castle_rows i season_reset_castles,
-- żeby żadna droga usunięcia zamku go nie pominęła.
create function private.castle_rulers_clear()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.castle_rulers r using old_rows o where r.player_id = o.player_id;
  return null;
end;
$$;
revoke all on function private.castle_rulers_clear() from public, anon, authenticated;

create trigger castles_clear_ruler
  after delete on public.castles
  referencing old table as old_rows
  for each statement execute function private.castle_rulers_clear();

-- Cofnięte odblokowanie władcy: zamek zostaje z Kasztelanem, a wybór bez zamku znika.
create function private.entitlement_ruler_revoked()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ruler text := (private.viking_ruler_ids())[old.item + 1];
begin
  if exists (select 1 from public.castles c where c.player_id = old.player_id) then
    update public.castle_rulers r set ruler = 'kasztelan' where r.player_id = old.player_id and r.ruler = v_ruler;
  else
    delete from public.castle_rulers r where r.player_id = old.player_id and r.ruler = v_ruler;
  end if;
  return null;
end;
$$;
revoke all on function private.entitlement_ruler_revoked() from public, anon, authenticated;

create trigger entitlements_ruler_revoked
  after delete on public.entitlements
  for each row when (old.kind = 'ruler') execute function private.entitlement_ruler_revoked();

-- ---------------------------------------------------------------------------------------------
-- Władca gracza i zapis zamku (`create or replace` zostawia uprawnienia)
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261219100000_season_rulers.sql`, plus władca obecnego zamku przed wyborem na sezon.
create or replace function private.player_ruler(p_player uuid, p_season integer)
returns text
language sql
stable
set search_path = ''
as $$
  select coalesce(
    (select c.ruler from public.castle_rulers c where c.player_id = p_player),
    (select r.ruler from public.season_rulers r where r.player_id = p_player and r.season = p_season),
    'kasztelan')
$$;

-- Jak w `20261220100000_ruler_innate_perks.sql`, ale tylko władcy z draftu: kolumny ataku i bitwa nie znają jeszcze
-- wikingów (#1213).
create or replace function private.season_ruler_of(p_player uuid)
returns text
language sql
stable
set search_path = ''
as $$
  select x.ruler
  from (select private.player_ruler(p.id, p.castle_season) as ruler
    from public.players p where p.id = p_player and p.castle_season is not null) x
  where x.ruler = any (private.season_ruler_ids())
$$;

-- Jak w `20261219100000_season_rulers.sql`, plus wikingowie.
create or replace function private.check_castle_ruler()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_ruler text;
  v_castle text;
  v_season integer;
begin
  -- serwer (service_role, migracje) pisze stan zaufany
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  v_ruler := case when jsonb_typeof(new.data -> 'profile') = 'object' then new.data -> 'profile' ->> 'ruler' end;
  select r.ruler into v_castle from public.castle_rulers r where r.player_id = new.player_id;
  if v_castle = any (private.viking_ruler_ids()) then
    -- zamek wikinga: dokładnie ten władca, brak władcy albo Kasztelan też odpada
    if v_ruler is distinct from v_castle then
      raise exception 'ruler_locked' using errcode = 'PT422';
    end if;
    return new;
  end if;
  if v_ruler = any (private.viking_ruler_ids()) then
    raise exception 'ruler_locked' using errcode = 'PT422';
  end if;
  if v_ruler is null or not (v_ruler = any (private.season_ruler_ids())) then
    return new;
  end if;
  select p.castle_season into v_season from public.players p where p.id = new.player_id;
  if v_season is null or private.player_ruler(new.player_id, v_season) <> v_ruler then
    raise exception 'ruler_locked' using errcode = 'PT422';
  end if;
  return new;
end;
$$;
comment on function private.check_castle_ruler() is
  'Władcy (#816, ADR 0112; #1211, ADR 0192): zapis gracza z władcą sezonowym albo wikingiem innym niż jego wybór to ruler_locked; zamek wikinga przyjmuje tylko tego wikinga.';

-- ---------------------------------------------------------------------------------------------
-- RPC dla Edge Function `rulers` (tylko service_role, gracz z tokenu)
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261224100000_unique_generals.sql`, plus `vikings` (posiadani wikingowie), `castle` (władca wybrany do
-- zamku albo null) i `new_castle` (bez zamku na serwerze: wikinga można wybrać).
create or replace function public.ruler_state(p_player uuid)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_season integer := private.castle_season_now();
  v_starts timestamptz;
  v_draft jsonb;
  s public.seasons;
  d private.season_drafts;
  v_place smallint;
begin
  select x.starts_at into v_starts from public.seasons x where x.number = v_season;
  select * into s from public.seasons x where x.status = 'settled' order by x.number desc limit 1;
  if found then
    select r.top_place into v_place from public.season_results r where r.season = s.number and r.player_id = p_player;
    select * into d from private.season_drafts x where x.season = s.number;
    if v_place is not null and d.season is not null then
      v_draft := jsonb_build_object(
        'season', s.number,
        'kind', d.kind,
        'place', v_place,
        'closes_at', floor(extract(epoch from s.settled_at + interval '48 hours'))::bigint,
        'resolved', d.resolved_at is not null,
        'prefs', coalesce((select to_jsonb(p.prefs) from public.season_draft_prefs p
          where p.season = s.number and p.player_id = p_player and p.kind = d.kind), '[]'::jsonb),
        'variants', to_jsonb(private.draft_variants(d.kind)));
    end if;
  end if;
  return jsonb_build_object(
    'now', floor(extract(epoch from now()))::bigint,
    'unlocked', coalesce((select jsonb_agg(jsonb_build_object('ruler', r.ruler, 'season', r.season,
      'usable', v_starts is not null and r.unlocked_at <= v_starts) order by r.season, r.ruler)
      from public.player_rulers r where r.player_id = p_player), '[]'::jsonb),
    'generals', coalesce((select jsonb_agg(jsonb_build_object('kind', g.kind, 'season', g.season)
      order by g.season, g.kind) from public.player_generals g where g.player_id = p_player), '[]'::jsonb),
    'season', v_season,
    'chosen', case when v_season is null then null
      else (select r.ruler from public.season_rulers r where r.player_id = p_player and r.season = v_season) end,
    'vikings', coalesce((select jsonb_agg((private.viking_ruler_ids())[e.item + 1] order by e.item)
      from public.entitlements e where e.player_id = p_player and e.kind = 'ruler'), '[]'::jsonb),
    'castle', (select c.ruler from public.castle_rulers c where c.player_id = p_player),
    'new_castle', not exists (select 1 from public.castles c where c.player_id = p_player),
    'draft', v_draft);
end;
$$;
comment on function public.ruler_state(uuid) is
  'Władcy (#816, ADR 0112; #1211, ADR 0192) i unikalni generałowie (#826): odblokowani władcy, posiadani wikingowie, zdobyci generałowie, wybór w trwającym sezonie, władca obecnego zamku i draft gracza. Tylko service_role (Edge Function rulers).';

-- Jak w `20261219100000_season_rulers.sql`, plus wiking do nowego zamku. Władca z draftu albo Kasztelan wybrany po
-- wikingu, zanim powstał zamek, zastępuje go; powrót do wyboru na sezon nie jest drugim wyborem.
create or replace function public.ruler_choose(p_player uuid, p_ruler text)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  s public.seasons;
  v_viking integer := array_position(private.viking_ruler_ids(), p_ruler);
  v_castle boolean;
  v_had_viking boolean;
begin
  if p_ruler is null or not (p_ruler = 'kasztelan' or v_viking is not null
      or p_ruler = any (private.season_ruler_ids())) then
    raise exception 'bad_ruler' using errcode = 'P0001';
  end if;
  -- blokada gracza: zamek zakładany w tej samej chwili (klucz obcy do players) czeka albo jest już widoczny niżej
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  v_castle := exists (select 1 from public.castles c where c.player_id = p_player);
  if v_viking is not null then
    -- blokada odblokowania: cofnięcie w tej samej chwili czeka i zastaje już ten wybór
    perform 1 from public.entitlements e
    where e.player_id = p_player and e.kind = 'ruler' and e.item = v_viking - 1 for share;
    if not found then
      raise exception 'ruler_locked' using errcode = 'P0001';
    end if;
    if v_castle then
      raise exception 'castle_running' using errcode = 'P0001';
    end if;
    insert into public.castle_rulers (player_id, ruler) values (p_player, p_ruler)
    on conflict (player_id) do update set ruler = excluded.ruler, chosen_at = now();
    return jsonb_build_object('season', private.castle_season_now(), 'ruler', p_ruler);
  end if;
  v_had_viking := exists (select 1 from public.castle_rulers r where r.player_id = p_player);
  if v_had_viking then
    if v_castle then
      raise exception 'castle_running' using errcode = 'P0001';
    end if;
    delete from public.castle_rulers r where r.player_id = p_player;
  end if;
  select * into s from public.seasons x
  where x.number = private.castle_season_now() and now() >= x.starts_at and now() < x.ends_at;
  if not found then
    if v_had_viking and p_ruler = 'kasztelan' then
      return jsonb_build_object('season', null, 'ruler', p_ruler);
    end if;
    raise exception 'no_season' using errcode = 'P0001';
  end if;
  if v_had_viking and exists (select 1 from public.season_rulers r
      where r.player_id = p_player and r.season = s.number and r.ruler = p_ruler) then
    return jsonb_build_object('season', s.number, 'ruler', p_ruler);
  end if;
  if p_ruler <> 'kasztelan' and not exists (select 1 from public.player_rulers r
      where r.player_id = p_player and r.ruler = p_ruler and r.unlocked_at <= s.starts_at) then
    raise exception 'ruler_locked' using errcode = 'P0001';
  end if;
  insert into public.season_rulers (player_id, season, ruler) values (p_player, s.number, p_ruler)
  on conflict do nothing;
  if not found then
    raise exception 'ruler_chosen' using errcode = 'P0001';
  end if;
  return jsonb_build_object('season', s.number, 'ruler', p_ruler);
end;
$$;
comment on function public.ruler_choose(uuid, text) is
  'Władcy (#816, ADR 0112; #1211, ADR 0192): wybór na trwający sezon, raz, tylko odblokowany przed startem sezonu; posiadany wiking do nowego zamku, tylko bez zamku na serwerze (castle_running). Tylko service_role (Edge Function rulers).';
