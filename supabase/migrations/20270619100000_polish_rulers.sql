-- Władcy Mieszko I i Jan III na serwerze (#1351, #270, ADR 0238): posiadanie, wybór przy nowym zamku i cofnięcie.
--
-- - `private.castle_ruler_ids`: wszyscy władcy ze stylem na jeden zamek (Jarl, Konung, Mieszko I, Jan III). Od tej
--   migracji to ona decyduje o posiadaniu, wyborze, zapisie zamku i cofnięciu. `private.viking_ruler_ids` zostaje dla
--   tego, co dotyczy samych wikingów: zakazu ostrokołu, perku w ataku i sprzedaży (`shop_offer_cosmetic_check`).
-- - Katalog: władcy 2 i 3 tylko od admina (`cash` dołoży #1357), a z nimi zestawy portretu 18, 19 i ozdoby 5, 6
--   (sposób zdobycia `ruler`, jak u wikingów). Gra bez ich rysunków (#1352) pomija nieznane id.
-- - `private.check_castle_ruler`: zamek Mieszka i Jana przyjmuje tylko swojego władcę, ale może mieć ostrokół.
-- - `private.season_ruler_of` bez zmian: do ataku Mieszko i Jan idą jak Kasztelan, dopóki #1353 nie dołoży perków.
-- - `ruler_state`: klucz `vikings` niesie wszystkich posiadanych władców ze stylem. Nazwa zostaje, bo czytają ją wydane
--   wersje gry, a nieznane id pomijają.
--
-- Funkcje jak w `20270311100000_viking_rulers.sql`, a `check_castle_ruler` jak w `20270506110000_viking_perks.sql`;
-- `create or replace` zostawia uprawnienia. Bez nowych tabel i nowych rodzajów danych gracza, bez wpływu na symulację.
-- pgTAP: `supabase/tests/database/polish_rulers_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog
-- ---------------------------------------------------------------------------------------------

-- Władcy na jeden zamek w kolejności id w katalogu: pozycja w tablicy - 1 = `item`.
create function private.castle_ruler_ids()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['jarl', 'konung', 'mieszko', 'jan']
$$;
revoke all on function private.castle_ruler_ids() from public, anon, authenticated;
grant execute on function private.castle_ruler_ids() to service_role;

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained) values
  ('ruler', 2, 'Władcy', 'Słowianie', 'Mieszko I', 'Mieszko I', '{admin}'),
  ('ruler', 3, 'Władcy', 'Słowianie', 'Jan III', 'Jan III', '{admin}'),
  ('portrait_set', 18, 'Zestawy portretu', 'Słowianie', 'Tarcza Mieszka', 'Mieszko''s shield', '{ruler}'),
  ('portrait_set', 19, 'Zestawy portretu', 'Słowianie', 'Kartusz Jana', 'Jan''s cartouche', '{ruler}'),
  ('portrait_ornament', 5, 'Ozdoby pod portretem', 'Słowianie', 'Skrzyżowane miecze', 'Crossed swords', '{ruler}'),
  ('portrait_ornament', 6, 'Ozdoby pod portretem', 'Słowianie', 'Skrzydła husarskie', 'Hussar wings', '{ruler}');

comment on table public.entitlements is
  'Trwałe odblokowania (#60, ADR 0157, ADR 0158, ADR 0116, ADR 0192, ADR 0208, ADR 0238): kind portrait_set (item = id zestawu portretu, 0..5 zestawy ligowe, id = liga), portrait_ornament (item = id ozdoby pod portretem), ruler (0 Jarl, 1 Konung, 2 Mieszko I, 3 Jan III) albo player_title (item = id tytułu gracza, 0..5 ligowe, id = liga; 100+ od admina), zawsze z katalogu public.cosmetic_items; source league | admin | gold | cash | ruler (dekoracja dana i zabierana razem z władcą). Sezon i zerowanie zamku ich nie ruszają. Pisze tylko serwer.';

-- Dekoracje władcy `p_ruler` (id z katalogu, kind `ruler`), jak w `20270502100000_viking_looks.sql`, plus Mieszko i Jan.
create or replace function private.ruler_looks(p_ruler integer)
returns table (kind text, item smallint)
language sql
immutable
set search_path = ''
as $$
  select l.kind, l.item::smallint
  from (values (0, 'portrait_set', 16), (0, 'portrait_ornament', 3),
    (1, 'portrait_set', 17), (1, 'portrait_ornament', 4),
    (2, 'portrait_set', 18), (2, 'portrait_ornament', 5),
    (3, 'portrait_set', 19), (3, 'portrait_ornament', 6)) as l (ruler, kind, item)
  where l.ruler = p_ruler
$$;

-- ---------------------------------------------------------------------------------------------
-- Władca obecnego zamku
-- ---------------------------------------------------------------------------------------------

alter table public.castle_rulers
  drop constraint castle_rulers_ruler_check,
  add constraint castle_rulers_ruler_check check (ruler in ('kasztelan', 'jarl', 'konung', 'mieszko', 'jan'));
comment on table public.castle_rulers is
  'Władca wybrany do obecnego zamku (#1211, ADR 0192; #1351, ADR 0238): jarl | konung | mieszko | jan, a kasztelan po cofnięciu odblokowania w trakcie zamku. Bez wiersza obowiązuje wybór na sezon (season_rulers). Znika z zamkiem. Pisze tylko serwer (ruler_choose, wyzwalacze).';

create or replace function private.entitlement_ruler_revoked()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ruler text := (private.castle_ruler_ids())[old.item + 1];
begin
  if exists (select 1 from public.castles c where c.player_id = old.player_id) then
    update public.castle_rulers r set ruler = 'kasztelan' where r.player_id = old.player_id and r.ruler = v_ruler;
  else
    delete from public.castle_rulers r where r.player_id = old.player_id and r.ruler = v_ruler;
  end if;
  return null;
end;
$$;

-- Zakaz ostrokołu tylko u wikingów.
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
  if v_castle = any (private.castle_ruler_ids()) then
    -- zamek władcy ze stylem: dokładnie ten władca, brak władcy albo Kasztelan też odpada
    if v_ruler is distinct from v_castle then
      raise exception 'ruler_locked' using errcode = 'PT422';
    end if;
    if v_castle = any (private.viking_ruler_ids()) and private.has_palisade(new.data) then
      raise exception 'viking_palisade' using errcode = 'PT422';
    end if;
    return new;
  end if;
  if v_ruler = any (private.castle_ruler_ids()) then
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
  'Władcy (#816, ADR 0112; #1211, #1213, ADR 0192; #1351, ADR 0238): zapis gracza z władcą sezonowym albo władcą ze stylem innym niż jego wybór to ruler_locked; zamek władcy ze stylem przyjmuje tylko jego, a zamek wikinga nie ma ostrokołu na poziomie 1–10 (viking_palisade).';

-- ---------------------------------------------------------------------------------------------
-- RPC dla Edge Function `rulers` (tylko service_role, gracz z tokenu)
-- ---------------------------------------------------------------------------------------------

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
    'vikings', coalesce((select jsonb_agg((private.castle_ruler_ids())[e.item + 1] order by e.item)
      from public.entitlements e where e.player_id = p_player and e.kind = 'ruler'), '[]'::jsonb),
    'castle', (select c.ruler from public.castle_rulers c where c.player_id = p_player),
    'new_castle', not exists (select 1 from public.castles c where c.player_id = p_player),
    'draft', v_draft);
end;
$$;
comment on function public.ruler_state(uuid) is
  'Władcy (#816, ADR 0112; #1211, ADR 0192; #1351, ADR 0238) i unikalni generałowie (#826): odblokowani władcy, posiadani władcy ze stylem (klucz vikings), zdobyci generałowie, wybór w trwającym sezonie, władca obecnego zamku i draft gracza. Tylko service_role (Edge Function rulers).';

create or replace function public.ruler_choose(p_player uuid, p_ruler text)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  s public.seasons;
  v_paid integer := array_position(private.castle_ruler_ids(), p_ruler);
  v_castle boolean;
  v_had_paid boolean;
begin
  if p_ruler is null or not (p_ruler = 'kasztelan' or v_paid is not null
      or p_ruler = any (private.season_ruler_ids())) then
    raise exception 'bad_ruler' using errcode = 'P0001';
  end if;
  -- blokada gracza: zamek zakładany w tej samej chwili (klucz obcy do players) czeka albo jest już widoczny niżej
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  v_castle := exists (select 1 from public.castles c where c.player_id = p_player);
  if v_paid is not null then
    -- blokada odblokowania: cofnięcie w tej samej chwili czeka i zastaje już ten wybór
    perform 1 from public.entitlements e
    where e.player_id = p_player and e.kind = 'ruler' and e.item = v_paid - 1 for share;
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
  v_had_paid := exists (select 1 from public.castle_rulers r where r.player_id = p_player);
  if v_had_paid then
    if v_castle then
      raise exception 'castle_running' using errcode = 'P0001';
    end if;
    delete from public.castle_rulers r where r.player_id = p_player;
  end if;
  select * into s from public.seasons x
  where x.number = private.castle_season_now() and now() >= x.starts_at and now() < x.ends_at;
  if not found then
    if v_had_paid and p_ruler = 'kasztelan' then
      return jsonb_build_object('season', null, 'ruler', p_ruler);
    end if;
    raise exception 'no_season' using errcode = 'P0001';
  end if;
  if v_had_paid and exists (select 1 from public.season_rulers r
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
  'Władcy (#816, ADR 0112; #1211, ADR 0192; #1351, ADR 0238): wybór na trwający sezon, raz, tylko odblokowany przed startem sezonu; posiadany władca ze stylem do nowego zamku, tylko bez zamku na serwerze (castle_running). Tylko service_role (Edge Function rulers).';
