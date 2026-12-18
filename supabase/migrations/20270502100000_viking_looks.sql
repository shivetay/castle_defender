-- Dekoracje wikingów razem z władcą (#1212, ADR 0192; wzór: katalog kosmetyki, ADR 0158).
--
-- - Katalog `public.cosmetic_items` dostaje po zestawie portretu i ozdobie: Jarl (zestaw 16, ozdoba 3) i Konung
--   (zestaw 17, ozdoba 4). Sposób zdobycia `ruler`: element idzie tylko z władcą, więc `cosmetics_grant` (wymaga
--   `admin`) daje `not_grantable`, a oferta w Targu (wymaga `shop`) `cosmetic_not_for_sale`.
-- - Wyzwalacz na `entitlements` daje oba elementy razem z władcą z dowolnego źródła (dziś admin, od #1217 zakup)
--   i zabiera je razem z nim. Źródło `ruler`: samej dekoracji nie da się cofnąć (`not_revocable`).
-- - Obecni posiadacze władców dostają dekoracje od razu. Nic nie zakłada się samo.
-- - Wybór wyglądu cofniętej dekoracji znika sam: `showcase_state` i `player_showcase` czytają tylko posiadane.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): nowa wartość `ruler` w `obtained` katalogu i w `source`
-- odblokowań; takich elementów panel nie proponuje do przyznania ani cofnięcia.
-- Dane gracza: bez nowych pól, tylko wiersze w `entitlements` (bez danych osobowych), kasują się z kontem.

alter table public.cosmetic_items
  drop constraint cosmetic_items_obtained_check,
  add constraint cosmetic_items_obtained_check check (cardinality(obtained) >= 1
    and obtained <@ array['league', 'shop', 'admin', 'ruler']);
alter table public.entitlements
  drop constraint entitlements_source_check,
  add constraint entitlements_source_check check (source in ('league', 'admin', 'gold', 'cash', 'ruler'));
comment on table public.cosmetic_items is
  'Katalog kosmetyki (#60, ADR 0158) i władców (#1211, #1212, ADR 0192) dla panelu admina: kind portrait_set | portrait_ornament | ruler, item = id (jak w entitlements), kategoria, podkategoria, nazwa PL/EN, obtained: league | shop | admin | ruler (tylko razem z władcą). Admin tylko czyta; nowy element dodaje migracja razem z rysunkiem w kodzie.';
comment on table public.entitlements is
  'Trwałe odblokowania (#60, ADR 0157, ADR 0158, ADR 0116, ADR 0192): kind portrait_set (item = id zestawu portretu, 0..5 zestawy ligowe, id = liga), portrait_ornament (item = id ozdoby pod portretem) albo ruler (0 Jarl, 1 Konung), zawsze z katalogu public.cosmetic_items; source league | admin | gold | cash | ruler (dekoracja dana i zabierana razem z władcą). Sezon i zerowanie zamku ich nie ruszają. Pisze tylko serwer.';

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained) values
  ('portrait_set', 16, 'Zestawy portretu', 'Wikingowie', 'Okrągła tarcza Jarla', 'Jarl''s round shield', '{ruler}'),
  ('portrait_set', 17, 'Zestawy portretu', 'Wikingowie', 'Okrągła tarcza Konunga', 'Konung''s round shield', '{ruler}'),
  ('portrait_ornament', 3, 'Ozdoby pod portretem', 'Wikingowie', 'Skrzyżowane topory', 'Crossed axes', '{ruler}'),
  ('portrait_ornament', 4, 'Ozdoby pod portretem', 'Wikingowie', 'Skrzyżowane włócznie', 'Crossed spears', '{ruler}');

-- Dekoracje władcy `p_ruler` (id z katalogu, kind `ruler`).
create function private.ruler_looks(p_ruler integer)
returns table (kind text, item smallint)
language sql
immutable
set search_path = ''
as $$
  select l.kind, l.item::smallint
  from (values (0, 'portrait_set', 16), (0, 'portrait_ornament', 3),
    (1, 'portrait_set', 17), (1, 'portrait_ornament', 4)) as l (ruler, kind, item)
  where l.ruler = p_ruler
$$;
revoke all on function private.ruler_looks(integer) from public, anon, authenticated;

create function private.entitlement_ruler_looks()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.entitlements (player_id, kind, item, source)
    select new.player_id, l.kind, l.item, 'ruler' from private.ruler_looks(new.item) l
    on conflict do nothing;
  else
    delete from public.entitlements e using private.ruler_looks(old.item) l
    where e.player_id = old.player_id and e.kind = l.kind and e.item = l.item and e.source = 'ruler';
  end if;
  return null;
end;
$$;
comment on function private.entitlement_ruler_looks() is
  'Dekoracje wikinga (#1212, ADR 0192): zestaw portretu i ozdoba przychodzą z odblokowaniem władcy i znikają razem z nim. Tylko wyzwalacze na entitlements.';
revoke all on function private.entitlement_ruler_looks() from public, anon, authenticated;

create trigger entitlements_ruler_looks_granted
  after insert on public.entitlements
  for each row when (new.kind = 'ruler') execute function private.entitlement_ruler_looks();
create trigger entitlements_ruler_looks_revoked
  after delete on public.entitlements
  for each row when (old.kind = 'ruler') execute function private.entitlement_ruler_looks();

-- obecni posiadacze
insert into public.entitlements (player_id, kind, item, source)
select e.player_id, l.kind, l.item, 'ruler'
from public.entitlements e cross join lateral private.ruler_looks(e.item) l
where e.kind = 'ruler'
on conflict do nothing;
