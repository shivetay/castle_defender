-- Władcy Japonii Nobunaga i Ieyasu na serwerze (#1451, #270, ADR 0254): posiadanie, wybór przy nowym zamku i cofnięcie.
--
-- - Katalog: władcy 11 i 12 od admina (`cash` dołoży #1457), a z nimi zestawy portretu 53, 54 i ozdoby 40, 41 (sposób
--   zdobycia `ruler`, jak u pozostałych). Po jednym portrecie, więc bez pozycji `ruler_portrait`.
-- - Wybór, zapis zamku i cofnięcie bez zmian: decyduje `private.castle_ruler_ids`. Ostrokół jest dozwolony, bo zakaz
--   dotyczy tylko `private.viking_ruler_ids`.
-- - Atak zapisuje ich jak pozostałych władców (`private.season_ruler_of`). Serwer nie liczy im żadnego perku w zamku
--   (`private.castle_ruler` bez zmian).
--
-- Funkcje jak w `20270710100000_crusader_rulers.sql`; `create or replace` zostawia uprawnienia. Bez nowych tabel i nowych
-- rodzajów danych gracza. pgTAP: `supabase/tests/database/japan_rulers_test.sql`.

create or replace function private.castle_ruler_ids()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['jarl', 'konung', 'mieszko', 'jan', 'straznik', 'zegarmistrz', 'alchemik', 'saladyn', 'mansur', 'molay', 'jungingen',
    'nobunaga', 'ieyasu']
$$;

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained) values
  ('ruler', 11, 'Władcy', 'Władcy Japonii', 'Nobunaga', 'Nobunaga', '{admin}'),
  ('ruler', 12, 'Władcy', 'Władcy Japonii', 'Ieyasu', 'Ieyasu', '{admin}'),
  ('portrait_set', 53, 'Zestawy portretu', 'Władcy Japonii', 'Tarcza Nobunagi', 'Nobunaga''s shield', '{ruler}'),
  ('portrait_set', 54, 'Zestawy portretu', 'Władcy Japonii', 'Tarcza Ieyasu', 'Ieyasu''s shield', '{ruler}'),
  ('portrait_ornament', 40, 'Ozdoby pod portretem', 'Władcy Japonii', 'Skrzyżowane wachlarze', 'Crossed fans', '{ruler}'),
  ('portrait_ornament', 41, 'Ozdoby pod portretem', 'Władcy Japonii', 'Skrzyżowane katany', 'Crossed katanas', '{ruler}');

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
    (3, 'portrait_set', 19), (3, 'portrait_ornament', 6),
    (4, 'portrait_set', 46), (4, 'portrait_ornament', 33),
    (5, 'portrait_set', 47), (5, 'portrait_ornament', 34),
    (6, 'portrait_set', 48), (6, 'portrait_ornament', 35),
    (7, 'portrait_set', 49), (7, 'portrait_ornament', 36),
    (8, 'portrait_set', 50), (8, 'portrait_ornament', 37),
    (9, 'portrait_set', 51), (9, 'portrait_ornament', 38),
    (10, 'portrait_set', 52), (10, 'portrait_ornament', 39),
    (11, 'portrait_set', 53), (11, 'portrait_ornament', 40),
    (12, 'portrait_set', 54), (12, 'portrait_ornament', 41)) as l (ruler, kind, item)
  where l.ruler = p_ruler
$$;

comment on table public.entitlements is
  'Trwałe odblokowania (#60, ADR 0157, ADR 0158, ADR 0116, ADR 0192, ADR 0208, ADR 0238, ADR 0247, ADR 0250, ADR 0252, ADR 0254): kind portrait_set (item = id zestawu portretu, 0..5 zestawy ligowe, id = liga), portrait_ornament (item = id ozdoby pod portretem), ruler (item = pozycja w private.castle_ruler_ids licząc od 0, np. 11 Nobunaga, 12 Ieyasu) albo player_title (item = id tytułu gracza, 0..5 ligowe, id = liga; 100+ od admina), zawsze z katalogu public.cosmetic_items; source league | admin | gold | cash | ruler (dekoracja dana i zabierana razem z władcą). Sezon i zerowanie zamku ich nie ruszają. Pisze tylko serwer.';

alter table public.castle_rulers
  drop constraint castle_rulers_ruler_check,
  add constraint castle_rulers_ruler_check
    check (ruler in ('kasztelan', 'jarl', 'konung', 'mieszko', 'jan', 'straznik', 'zegarmistrz', 'alchemik',
      'saladyn', 'mansur', 'molay', 'jungingen', 'nobunaga', 'ieyasu'));
comment on table public.castle_rulers is
  'Władca wybrany do obecnego zamku (#1211, ADR 0192; #1351, ADR 0238; #1390, ADR 0247; #1405, ADR 0250; #1427, ADR 0252; #1451, ADR 0254): identyfikator z private.castle_ruler_ids, a kasztelan po cofnięciu odblokowania w trakcie zamku. Bez wiersza obowiązuje wybór na sezon (season_rulers). Znika z zamkiem. Pisze tylko serwer (ruler_choose, wyzwalacze).';

-- `private.season_ruler_of` oddaje każdego z `castle_ruler_ids`, więc atak musi ich przyjąć.
alter table public.attacks
  drop constraint attacks_attacker_ruler_check,
  drop constraint attacks_defender_ruler_check,
  add constraint attacks_attacker_ruler_check
    check (attacker_ruler in ('wojewoda', 'starosta', 'komes', 'wodz', 'jarl', 'konung', 'mieszko', 'jan',
      'straznik', 'zegarmistrz', 'alchemik', 'saladyn', 'mansur', 'molay', 'jungingen', 'nobunaga', 'ieyasu')),
  add constraint attacks_defender_ruler_check
    check (defender_ruler in ('wojewoda', 'starosta', 'komes', 'wodz', 'jarl', 'konung', 'mieszko', 'jan',
      'straznik', 'zegarmistrz', 'alchemik', 'saladyn', 'mansur', 'molay', 'jungingen', 'nobunaga', 'ieyasu'));
