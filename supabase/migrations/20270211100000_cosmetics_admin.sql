-- Kosmetyka w panelu admina, krok „serwer” (#1068, ADR 0157, ADR 0158): katalog z liczbą graczy, karta gracza,
-- przyznawanie i cofanie odblokowań z obowiązkowym powodem w logu.
--
-- - `public.entitlement_audit`: log przyznań i cofnięć admina. Kto (id admina z JWT, null: serwer), kiedy, gracz,
--   rodzaj, id, akcja (`grant`, `revoke`) i powód (1..120 znaków, bez znaków sterujących). Czyta tylko admin, pisze
--   tylko serwer; wiersze kasują się z kontem gracza. Wzór: `season_audit` i `login_reward_audit`.
-- - Funkcje `public.cosmetics_*` (SECURITY INVOKER, tylko service_role): woła je Edge Function `admin_cosmetics` po
--   sprawdzeniu roli admina w tokenie (`app_metadata.role`), z id admina z tokenu jako `p_actor`.
--   - `cosmetics_catalog`: katalog `cosmetic_items` z liczbą graczy, którzy mają element;
--   - `cosmetics_player`: nick i odblokowania gracza ze źródłem i datą;
--   - `cosmetics_grant`: tylko element z `admin` w sposobie zdobycia, jeszcze nieposiadany (z żadnego źródła),
--     źródło `admin`;
--   - `cosmetics_revoke`: tylko odblokowanie od admina (poprawka pomyłki); liga i zakupy zostają (zwrot: #1069).
--     Wybór w `player_showcase_picks` może dalej wskazywać cofnięty element: pokaz i stan Skarbca biorą tylko
--     posiadane, więc element znika z pokazu sam;
--   - `cosmetics_audit`: 50 najnowszych wpisów logu z nickiem gracza.
-- - Odblokowania: `source = 'admin'` dopuszcza już CHECK z `20270209100000_portrait_sets.sql`, element spoza
--   katalogu odrzuca klucz obcy z `20270210100000_portrait_ornaments.sql`. `private.purge_inactive_guests` już
--   chroni konto z odblokowaniem (bez zmian).
--
-- Nowe dane gracza: wpisy logu (id gracza, element, akcja, powód wpisany przez admina; bez danych osobowych),
-- kasują się z kontem. Bez wpływu na symulację. pgTAP: `supabase/tests/database/cosmetics_admin_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Log przyznań i cofnięć
-- ---------------------------------------------------------------------------------------------

create table public.entitlement_audit (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  actor uuid,
  player_id uuid not null references public.players (id) on delete cascade,
  kind text not null,
  item smallint not null,
  action text not null check (action in ('grant', 'revoke')),
  reason text not null check (char_length(reason) between 1 and 120 and reason !~ '[[:cntrl:]]')
);
comment on table public.entitlement_audit is
  'Log kosmetyki (#1068): admin (actor = id admina z JWT) albo serwer (actor null) przyznał (grant) albo cofnął (revoke) odblokowanie (kind, item) graczowi, z powodem 1..120 znaków. Czyta tylko admin, pisze serwer, kasuje się z kontem gracza.';
-- indeks pod klucz obcy (kasowanie konta)
create index entitlement_audit_player_idx on public.entitlement_audit (player_id);

alter table public.entitlement_audit enable row level security;
revoke all on public.entitlement_audit from public, anon, authenticated, service_role;
grant select on public.entitlement_audit to authenticated;
grant select, insert on public.entitlement_audit to service_role;
create policy "entitlement_audit: odczyt admina" on public.entitlement_audit
  for select to authenticated using ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Katalog z liczbą graczy
-- ---------------------------------------------------------------------------------------------

create function public.cosmetics_catalog()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('kind', c.kind, 'item', c.item, 'category', c.category,
      'subcategory', c.subcategory, 'name_pl', c.name_pl, 'name_en', c.name_en, 'obtained', to_jsonb(c.obtained),
      'owners', o.owners)
    order by c.category, c.subcategory, c.kind, c.item), '[]'::jsonb)
  from public.cosmetic_items c
  cross join lateral (
    select count(*)::integer as owners from public.entitlements e where e.kind = c.kind and e.item = c.item
  ) o
$$;
comment on function public.cosmetics_catalog() is
  'Kosmetyka w panelu admina (#1068): katalog cosmetic_items (kind, item, kategoria, podkategoria, nazwy, obtained) z liczbą graczy, którzy mają element (owners). Tylko dla service_role (Edge Function admin_cosmetics).';
revoke all on function public.cosmetics_catalog() from public, anon, authenticated;
grant execute on function public.cosmetics_catalog() to service_role;

-- ---------------------------------------------------------------------------------------------
-- Karta gracza
-- ---------------------------------------------------------------------------------------------

create function public.cosmetics_player(p_player uuid)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_nickname text;
begin
  select p.nickname into v_nickname from public.players p where p.id = p_player;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'id', p_player,
    'nickname', v_nickname,
    'entitlements', coalesce((select jsonb_agg(jsonb_build_object('kind', e.kind, 'item', e.item,
        'source', e.source, 'created_at', e.created_at) order by e.kind, e.item)
      from public.entitlements e where e.player_id = p_player), '[]'::jsonb));
end;
$$;
comment on function public.cosmetics_player(uuid) is
  'Kosmetyka w panelu admina (#1068): {id, nickname, entitlements: [{kind, item, source, created_at}]} gracza; brak gracza to player_not_found. Tylko dla service_role (Edge Function admin_cosmetics).';
revoke all on function public.cosmetics_player(uuid) from public, anon, authenticated;
grant execute on function public.cosmetics_player(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Przyznanie
-- ---------------------------------------------------------------------------------------------

create function public.cosmetics_grant(p_actor uuid, p_player uuid, p_kind text, p_item integer, p_reason text)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_reason text := btrim(coalesce(p_reason, ''));
  v_count integer;
begin
  if char_length(v_reason) not between 1 and 120 or v_reason ~ '[[:cntrl:]]' then
    raise exception 'bad_reason' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.players p where p.id = p_player) then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.cosmetic_items c
      where c.kind = p_kind and c.item = p_item and 'admin' = any (c.obtained)) then
    raise exception 'not_grantable' using errcode = 'P0001';
  end if;
  -- posiadany z dowolnego źródła (liga, sklep, admin): bez zmian
  insert into public.entitlements (player_id, kind, item, source)
  values (p_player, p_kind, p_item, 'admin')
  on conflict do nothing;
  get diagnostics v_count = row_count;
  if v_count = 0 then
    raise exception 'already_owned' using errcode = 'P0001';
  end if;
  insert into public.entitlement_audit (actor, player_id, kind, item, action, reason)
  values (p_actor, p_player, p_kind, p_item, 'grant', v_reason);
  return public.cosmetics_player(p_player);
end;
$$;
comment on function public.cosmetics_grant(uuid, uuid, text, integer, text) is
  'Kosmetyka w panelu admina (#1068): przyznaje graczowi element katalogu z admin w obtained (inaczej not_grantable), źródło admin, wpis w entitlement_audit z powodem 1..120 znaków (bad_reason); posiadany to already_owned, brak gracza player_not_found. Zwraca cosmetics_player. Tylko dla service_role (Edge Function admin_cosmetics).';
revoke all on function public.cosmetics_grant(uuid, uuid, text, integer, text) from public, anon, authenticated;
grant execute on function public.cosmetics_grant(uuid, uuid, text, integer, text) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Cofnięcie (tylko odblokowanie od admina)
-- ---------------------------------------------------------------------------------------------

create function public.cosmetics_revoke(p_actor uuid, p_player uuid, p_kind text, p_item integer, p_reason text)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_reason text := btrim(coalesce(p_reason, ''));
  v_source text;
begin
  if char_length(v_reason) not between 1 and 120 or v_reason ~ '[[:cntrl:]]' then
    raise exception 'bad_reason' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.players p where p.id = p_player) then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  -- blokada wiersza: równoległe cofnięcie czeka i dostaje not_owned
  select e.source into v_source from public.entitlements e
  where e.player_id = p_player and e.kind = p_kind and e.item = p_item
  for update;
  if not found then
    raise exception 'not_owned' using errcode = 'P0001';
  end if;
  if v_source <> 'admin' then
    raise exception 'not_revocable' using errcode = 'P0001';
  end if;
  delete from public.entitlements e where e.player_id = p_player and e.kind = p_kind and e.item = p_item;
  insert into public.entitlement_audit (actor, player_id, kind, item, action, reason)
  values (p_actor, p_player, p_kind, p_item, 'revoke', v_reason);
  return public.cosmetics_player(p_player);
end;
$$;
comment on function public.cosmetics_revoke(uuid, uuid, text, integer, text) is
  'Kosmetyka w panelu admina (#1068): cofa odblokowanie ze źródłem admin (poprawka pomyłki; liga i zakupy to not_revocable, brak to not_owned), wpis w entitlement_audit z powodem 1..120 znaków (bad_reason). Zwraca cosmetics_player. Tylko dla service_role (Edge Function admin_cosmetics).';
revoke all on function public.cosmetics_revoke(uuid, uuid, text, integer, text) from public, anon, authenticated;
grant execute on function public.cosmetics_revoke(uuid, uuid, text, integer, text) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Log w panelu
-- ---------------------------------------------------------------------------------------------

create function public.cosmetics_audit()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('at', a.at, 'actor', a.actor, 'player_id', a.player_id,
      'nickname', a.nickname, 'kind', a.kind, 'item', a.item, 'action', a.action, 'reason', a.reason)
    order by a.at desc, a.id desc), '[]'::jsonb)
  from (
    select l.id, l.at, l.actor, l.player_id, p.nickname, l.kind, l.item, l.action, l.reason
    from public.entitlement_audit l
    left join public.players p on p.id = l.player_id
    order by l.at desc, l.id desc
    limit 50
  ) a
$$;
comment on function public.cosmetics_audit() is
  'Kosmetyka w panelu admina (#1068): 50 najnowszych wpisów entitlement_audit (at, actor, player_id, nickname, kind, item, action, reason), od najnowszego. Tylko dla service_role (Edge Function admin_cosmetics).';
revoke all on function public.cosmetics_audit() from public, anon, authenticated;
grant execute on function public.cosmetics_audit() to service_role;
