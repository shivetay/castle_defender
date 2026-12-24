-- Dekoracje za pieniądze (#1069, #60, ADR 0241): 26 chorągwi, 26 ozdób pod portretem i 221 flag zamku (20 wzorów,
-- 195 państw i 6 wikingów); w każdym rodzaju jest 6 elementów z zestawu wikingów.
--
-- - Katalog: nowy rodzaj `castle_flag` (flaga na Dworze; proporzec ligi zostaje obok) i kolumna `on_sale`: przełącznik
--   sprzedaży z panelu admina. Zestawy portretu 20-45, ozdoby 7-32, flagi 0-220. Sposób zdobycia `cash` i `admin`.
-- - Cena: jeden produkt Google Play na rodzaj (`deco_banner`, `deco_ornament`, `deco_flag`), a zgoda pamięta, który
--   element gracz kupuje. Bez oferty w Targu: wszystkie elementy z `on_sale` idą w `purchase_catalog` pod kluczem
--   `decorations`. Flaga `purchases` i konta testowe działają jak przy złocie.
-- - Zgoda: osobna na każdy element, więc płatność zawsze daje to, co gracz wybrał, także z dwóch telefonów. Posiadany to
--   `already_owned`, płatność w toku za ten sam produkt `purchase_pending` (Google i tak nie sprzeda go drugi raz).
--   Wyłączenie sprzedaży nie odbiera nic temu, kto ma już zgodę albo element.
-- - Przyznanie raz na token, źródło `cash`. Zwrot zabiera element z zakupu, a ten od admina zostaje. Limity złota
--   dekoracji nie dotyczą.
-- - Wybór flagi: `player_showcase_picks.castle_flag`, miejsce `castle_flag` z parametrem `p_flag` w `showcase_pick`;
--   klucz `castle_flag` w pokazie.
--
-- KONTRAKT z grą (Edge Function `purchase`): `decorations` to lista {kind, product_id, items, owned, pending}; zgoda
-- `{"action": "start", "kind", "item"}` ma `gold` 0. Starsza gra pomija nieznany klucz.
-- KONTRAKT z panelem admina: `on_sale` w katalogu i akcja `sale` (`cosmetics_sale`).
--
-- Dane gracza: kupiony element przy zgodzie i zakupie oraz wybrana flaga (bez danych osobowych), retencja i kasowanie jak
-- w `*_purchases.sql` i `*_showcase_picks.sql`. Bez wpływu na symulację bitwy.
-- Funkcje zakupów jak w `20270623100000_polish_sales.sql`, pokazu jak w `20270620100000_ruler_portraits.sql`.
-- pgTAP: `supabase/tests/database/paid_decorations_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog
-- ---------------------------------------------------------------------------------------------

alter table public.cosmetic_items
  drop constraint cosmetic_items_kind_check,
  add constraint cosmetic_items_kind_check
    check (kind in ('portrait_set', 'portrait_ornament', 'ruler', 'player_title', 'ruler_portrait', 'castle_flag'));
alter table public.entitlements
  drop constraint entitlements_kind_check,
  add constraint entitlements_kind_check
    check (kind in ('portrait_set', 'portrait_ornament', 'ruler', 'player_title', 'ruler_portrait', 'castle_flag'));

alter table public.cosmetic_items
  add column on_sale boolean not null default false,
  add column on_sale_at timestamptz,
  add column on_sale_by uuid,
  add constraint cosmetic_items_on_sale check (not on_sale
    or (kind in ('portrait_set', 'portrait_ornament', 'castle_flag') and 'cash' = any (obtained)));
comment on column public.cosmetic_items.on_sale is
  'Czy Targ sprzedaje tę dekorację za pieniądze (ADR 0241). Zmienia tylko admin przez cosmetics_sale.';
comment on column public.cosmetic_items.on_sale_by is 'Id admina, który ostatnio zmienił on_sale; null: migracja.';
grant update (on_sale, on_sale_at, on_sale_by) on public.cosmetic_items to service_role;

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained, on_sale) values
  ('portrait_set', 40, 'Zestawy portretu', 'Wikingowie', 'Tarcza: drakkar', 'Shield: longship', '{cash,admin}', true),
  ('portrait_set', 41, 'Zestawy portretu', 'Wikingowie', 'Tarcza: młot Thora', 'Shield: Thor''s hammer', '{cash,admin}', true),
  ('portrait_set', 42, 'Zestawy portretu', 'Wikingowie', 'Tarcza: runy', 'Shield: runes', '{cash,admin}', true),
  ('portrait_set', 43, 'Zestawy portretu', 'Wikingowie', 'Tarcza: wilk Fenrir', 'Shield: Fenrir the wolf', '{cash,admin}', true),
  ('portrait_set', 44, 'Zestawy portretu', 'Wikingowie', 'Tarcza: wąż morski', 'Shield: sea serpent', '{cash,admin}', true),
  ('portrait_set', 45, 'Zestawy portretu', 'Wikingowie', 'Tarcza: kruk Odyna', 'Shield: Odin''s raven', '{cash,admin}', true),
  ('portrait_ornament', 27, 'Ozdoby pod portretem', 'Wikingowie', 'Brodate topory', 'Bearded axes', '{cash,admin}', true),
  ('portrait_ornament', 28, 'Ozdoby pod portretem', 'Wikingowie', 'Młoty Thora', 'Thor''s hammers', '{cash,admin}', true),
  ('portrait_ornament', 29, 'Ozdoby pod portretem', 'Wikingowie', 'Smocze dzioby', 'Dragon prows', '{cash,admin}', true),
  ('portrait_ornament', 30, 'Ozdoby pod portretem', 'Wikingowie', 'Włócznie runiczne', 'Runic spears', '{cash,admin}', true),
  ('portrait_ornament', 31, 'Ozdoby pod portretem', 'Wikingowie', 'Wiosła drakkaru', 'Longship oars', '{cash,admin}', true),
  ('portrait_ornament', 32, 'Ozdoby pod portretem', 'Wikingowie', 'Okrągłe tarcze', 'Round shields', '{cash,admin}', true),
  ('castle_flag', 215, 'Flagi zamku', 'Wikingowie', 'Kruczy sztandar', 'Raven banner', '{cash,admin}', true),
  ('castle_flag', 216, 'Flagi zamku', 'Wikingowie', 'Młot Thora', 'Thor''s hammer', '{cash,admin}', true),
  ('castle_flag', 217, 'Flagi zamku', 'Wikingowie', 'Żagiel drakkaru', 'Longship sail', '{cash,admin}', true),
  ('castle_flag', 218, 'Flagi zamku', 'Wikingowie', 'Wilk Fenrir', 'Fenrir the wolf', '{cash,admin}', true),
  ('castle_flag', 219, 'Flagi zamku', 'Wikingowie', 'Runa', 'Rune', '{cash,admin}', true),
  ('castle_flag', 220, 'Flagi zamku', 'Wikingowie', 'Wąż morski', 'Sea serpent', '{cash,admin}', true),
  ('portrait_set', 20, 'Zestawy portretu', 'Chorągwie', 'Królewska lilia', 'Royal lily', '{cash,admin}', true),
  ('portrait_set', 21, 'Zestawy portretu', 'Chorągwie', 'Płomień', 'Flame', '{cash,admin}', true),
  ('portrait_set', 22, 'Zestawy portretu', 'Chorągwie', 'Nocne niebo', 'Night sky', '{cash,admin}', true),
  ('portrait_set', 23, 'Zestawy portretu', 'Chorągwie', 'Wschód słońca', 'Sunrise', '{cash,admin}', true),
  ('portrait_set', 24, 'Zestawy portretu', 'Chorągwie', 'Piracka czaszka', 'Pirate skull', '{cash,admin}', true),
  ('portrait_set', 25, 'Zestawy portretu', 'Chorągwie', 'Smocza łuska', 'Dragon scale', '{cash,admin}', true),
  ('portrait_set', 26, 'Zestawy portretu', 'Chorągwie', 'Orle pióra', 'Eagle feathers', '{cash,admin}', true),
  ('portrait_set', 27, 'Zestawy portretu', 'Chorągwie', 'Róża ogrodów', 'Garden rose', '{cash,admin}', true),
  ('portrait_set', 28, 'Zestawy portretu', 'Chorągwie', 'Morska fala', 'Sea wave', '{cash,admin}', true),
  ('portrait_set', 29, 'Zestawy portretu', 'Chorągwie', 'Szachownica', 'Chequered', '{cash,admin}', true),
  ('portrait_set', 30, 'Zestawy portretu', 'Chorągwie', 'Kamienna baszta', 'Stone tower', '{cash,admin}', true),
  ('portrait_set', 31, 'Zestawy portretu', 'Chorągwie', 'Dębowy liść', 'Oak leaf', '{cash,admin}', true),
  ('portrait_set', 32, 'Zestawy portretu', 'Chorągwie', 'Gronostaj', 'Ermine', '{cash,admin}', true),
  ('portrait_set', 33, 'Zestawy portretu', 'Chorągwie', 'Burza', 'Storm', '{cash,admin}', true),
  ('portrait_set', 34, 'Zestawy portretu', 'Chorągwie', 'Lodowe sople', 'Icicles', '{cash,admin}', true),
  ('portrait_set', 35, 'Zestawy portretu', 'Chorągwie', 'Rycerski krzyż', 'Knight''s cross', '{cash,admin}', true),
  ('portrait_set', 36, 'Zestawy portretu', 'Chorągwie', 'Plaster miodu', 'Honeycomb', '{cash,admin}', true),
  ('portrait_set', 37, 'Zestawy portretu', 'Chorągwie', 'Pasy turniejowe', 'Tournament stripes', '{cash,admin}', true),
  ('portrait_set', 38, 'Zestawy portretu', 'Chorągwie', 'Koronny szkarłat', 'Crown scarlet', '{cash,admin}', true),
  ('portrait_set', 39, 'Zestawy portretu', 'Chorągwie', 'Kruk', 'Raven', '{cash,admin}', true),
  ('portrait_ornament', 7, 'Ozdoby pod portretem', 'Płatne', 'Miecze', 'Swords', '{cash,admin}', true),
  ('portrait_ornament', 8, 'Ozdoby pod portretem', 'Płatne', 'Szable', 'Sabres', '{cash,admin}', true),
  ('portrait_ornament', 9, 'Ozdoby pod portretem', 'Płatne', 'Berdysze', 'Bardiches', '{cash,admin}', true),
  ('portrait_ornament', 10, 'Ozdoby pod portretem', 'Płatne', 'Halabardy', 'Halberds', '{cash,admin}', true),
  ('portrait_ornament', 11, 'Ozdoby pod portretem', 'Płatne', 'Buzdygany', 'Maces', '{cash,admin}', true),
  ('portrait_ornament', 12, 'Ozdoby pod portretem', 'Płatne', 'Kiścienie', 'Flails', '{cash,admin}', true),
  ('portrait_ornament', 13, 'Ozdoby pod portretem', 'Płatne', 'Młoty wojenne', 'War hammers', '{cash,admin}', true),
  ('portrait_ornament', 14, 'Ozdoby pod portretem', 'Płatne', 'Trójzęby', 'Tridents', '{cash,admin}', true),
  ('portrait_ornament', 15, 'Ozdoby pod portretem', 'Płatne', 'Strzały', 'Arrows', '{cash,admin}', true),
  ('portrait_ornament', 16, 'Ozdoby pod portretem', 'Płatne', 'Kopie turniejowe', 'Tournament lances', '{cash,admin}', true),
  ('portrait_ornament', 17, 'Ozdoby pod portretem', 'Płatne', 'Pochodnie', 'Torches', '{cash,admin}', true),
  ('portrait_ornament', 18, 'Ozdoby pod portretem', 'Płatne', 'Klucze do bram', 'Gate keys', '{cash,admin}', true),
  ('portrait_ornament', 19, 'Ozdoby pod portretem', 'Płatne', 'Berła', 'Sceptres', '{cash,admin}', true),
  ('portrait_ornament', 20, 'Ozdoby pod portretem', 'Płatne', 'Gęsie pióra', 'Goose quills', '{cash,admin}', true),
  ('portrait_ornament', 21, 'Ozdoby pod portretem', 'Płatne', 'Gałązki laurowe', 'Laurel branches', '{cash,admin}', true),
  ('portrait_ornament', 22, 'Ozdoby pod portretem', 'Płatne', 'Kłosy zboża', 'Ears of wheat', '{cash,admin}', true),
  ('portrait_ornament', 23, 'Ozdoby pod portretem', 'Płatne', 'Kości', 'Bones', '{cash,admin}', true),
  ('portrait_ornament', 24, 'Ozdoby pod portretem', 'Płatne', 'Muszkiety', 'Muskets', '{cash,admin}', true),
  ('portrait_ornament', 25, 'Ozdoby pod portretem', 'Płatne', 'Kosy', 'Scythes', '{cash,admin}', true),
  ('portrait_ornament', 26, 'Ozdoby pod portretem', 'Płatne', 'Orle skrzydła', 'Eagle wings', '{cash,admin}', true),
  ('castle_flag', 0, 'Flagi zamku', 'Wzory', 'Husarska', 'Hussar', '{cash,admin}', true),
  ('castle_flag', 1, 'Flagi zamku', 'Wzory', 'Czarna z czaszką', 'Black with skull', '{cash,admin}', true),
  ('castle_flag', 2, 'Flagi zamku', 'Wzory', 'Złoty krzyż', 'Golden cross', '{cash,admin}', true),
  ('castle_flag', 3, 'Flagi zamku', 'Wzory', 'Biały krzyż', 'White cross', '{cash,admin}', true),
  ('castle_flag', 4, 'Flagi zamku', 'Wzory', 'Szachownica', 'Chequered', '{cash,admin}', true),
  ('castle_flag', 5, 'Flagi zamku', 'Wzory', 'Trójpas zielony', 'Green stripes', '{cash,admin}', true),
  ('castle_flag', 6, 'Flagi zamku', 'Wzory', 'Płomienny jęzor', 'Tongue of flame', '{cash,admin}', true),
  ('castle_flag', 7, 'Flagi zamku', 'Wzory', 'Nocne niebo', 'Night sky', '{cash,admin}', true),
  ('castle_flag', 8, 'Flagi zamku', 'Wzory', 'Słońce', 'Sun', '{cash,admin}', true),
  ('castle_flag', 9, 'Flagi zamku', 'Wzory', 'Skos błękitny', 'Blue bend', '{cash,admin}', true),
  ('castle_flag', 10, 'Flagi zamku', 'Wzory', 'Proporzec czerwony', 'Red pennon', '{cash,admin}', true),
  ('castle_flag', 11, 'Flagi zamku', 'Wzory', 'Proporzec morski', 'Sea pennon', '{cash,admin}', true),
  ('castle_flag', 12, 'Flagi zamku', 'Wzory', 'Złote romby', 'Golden lozenges', '{cash,admin}', true),
  ('castle_flag', 13, 'Flagi zamku', 'Wzory', 'Krzyż ukośny', 'Saltire', '{cash,admin}', true),
  ('castle_flag', 14, 'Flagi zamku', 'Wzory', 'Lodowa', 'Ice', '{cash,admin}', true),
  ('castle_flag', 15, 'Flagi zamku', 'Wzory', 'Purpura z koroną', 'Purple with crown', '{cash,admin}', true),
  ('castle_flag', 16, 'Flagi zamku', 'Wzory', 'Leśna', 'Forest', '{cash,admin}', true),
  ('castle_flag', 17, 'Flagi zamku', 'Wzory', 'Cztery pola', 'Quartered', '{cash,admin}', true),
  ('castle_flag', 18, 'Flagi zamku', 'Wzory', 'Postrzępiona', 'Tattered', '{cash,admin}', true),
  ('castle_flag', 19, 'Flagi zamku', 'Wzory', 'Cesarski orzeł', 'Imperial eagle', '{cash,admin}', true),
  ('castle_flag', 20, 'Flagi zamku', 'Państwa', 'Afganistan', 'Afghanistan', '{cash,admin}', true),
  ('castle_flag', 21, 'Flagi zamku', 'Państwa', 'Albania', 'Albania', '{cash,admin}', true),
  ('castle_flag', 22, 'Flagi zamku', 'Państwa', 'Algieria', 'Algeria', '{cash,admin}', true),
  ('castle_flag', 23, 'Flagi zamku', 'Państwa', 'Andora', 'Andorra', '{cash,admin}', true),
  ('castle_flag', 24, 'Flagi zamku', 'Państwa', 'Angola', 'Angola', '{cash,admin}', true),
  ('castle_flag', 25, 'Flagi zamku', 'Państwa', 'Antigua i Barbuda', 'Antigua and Barbuda', '{cash,admin}', true),
  ('castle_flag', 26, 'Flagi zamku', 'Państwa', 'Arabia Saudyjska', 'Saudi Arabia', '{cash,admin}', true),
  ('castle_flag', 27, 'Flagi zamku', 'Państwa', 'Argentyna', 'Argentina', '{cash,admin}', true),
  ('castle_flag', 28, 'Flagi zamku', 'Państwa', 'Armenia', 'Armenia', '{cash,admin}', true),
  ('castle_flag', 29, 'Flagi zamku', 'Państwa', 'Australia', 'Australia', '{cash,admin}', true),
  ('castle_flag', 30, 'Flagi zamku', 'Państwa', 'Austria', 'Austria', '{cash,admin}', true),
  ('castle_flag', 31, 'Flagi zamku', 'Państwa', 'Azerbejdżan', 'Azerbaijan', '{cash,admin}', true),
  ('castle_flag', 32, 'Flagi zamku', 'Państwa', 'Bahamy', 'Bahamas', '{cash,admin}', true),
  ('castle_flag', 33, 'Flagi zamku', 'Państwa', 'Bahrajn', 'Bahrain', '{cash,admin}', true),
  ('castle_flag', 34, 'Flagi zamku', 'Państwa', 'Bangladesz', 'Bangladesh', '{cash,admin}', true),
  ('castle_flag', 35, 'Flagi zamku', 'Państwa', 'Barbados', 'Barbados', '{cash,admin}', true),
  ('castle_flag', 36, 'Flagi zamku', 'Państwa', 'Belgia', 'Belgium', '{cash,admin}', true),
  ('castle_flag', 37, 'Flagi zamku', 'Państwa', 'Belize', 'Belize', '{cash,admin}', true),
  ('castle_flag', 38, 'Flagi zamku', 'Państwa', 'Benin', 'Benin', '{cash,admin}', true),
  ('castle_flag', 39, 'Flagi zamku', 'Państwa', 'Bhutan', 'Bhutan', '{cash,admin}', true),
  ('castle_flag', 40, 'Flagi zamku', 'Państwa', 'Białoruś', 'Belarus', '{cash,admin}', true),
  ('castle_flag', 41, 'Flagi zamku', 'Państwa', 'Boliwia', 'Bolivia', '{cash,admin}', true),
  ('castle_flag', 42, 'Flagi zamku', 'Państwa', 'Bośnia i Hercegowina', 'Bosnia and Herzegovina', '{cash,admin}', true),
  ('castle_flag', 43, 'Flagi zamku', 'Państwa', 'Botswana', 'Botswana', '{cash,admin}', true),
  ('castle_flag', 44, 'Flagi zamku', 'Państwa', 'Brazylia', 'Brazil', '{cash,admin}', true),
  ('castle_flag', 45, 'Flagi zamku', 'Państwa', 'Brunei', 'Brunei', '{cash,admin}', true),
  ('castle_flag', 46, 'Flagi zamku', 'Państwa', 'Bułgaria', 'Bulgaria', '{cash,admin}', true),
  ('castle_flag', 47, 'Flagi zamku', 'Państwa', 'Burkina Faso', 'Burkina Faso', '{cash,admin}', true),
  ('castle_flag', 48, 'Flagi zamku', 'Państwa', 'Burundi', 'Burundi', '{cash,admin}', true),
  ('castle_flag', 49, 'Flagi zamku', 'Państwa', 'Chile', 'Chile', '{cash,admin}', true),
  ('castle_flag', 50, 'Flagi zamku', 'Państwa', 'Chiny', 'China', '{cash,admin}', true),
  ('castle_flag', 51, 'Flagi zamku', 'Państwa', 'Chorwacja', 'Croatia', '{cash,admin}', true),
  ('castle_flag', 52, 'Flagi zamku', 'Państwa', 'Cypr', 'Cyprus', '{cash,admin}', true),
  ('castle_flag', 53, 'Flagi zamku', 'Państwa', 'Czad', 'Chad', '{cash,admin}', true),
  ('castle_flag', 54, 'Flagi zamku', 'Państwa', 'Czarnogóra', 'Montenegro', '{cash,admin}', true),
  ('castle_flag', 55, 'Flagi zamku', 'Państwa', 'Czechy', 'Czechia', '{cash,admin}', true),
  ('castle_flag', 56, 'Flagi zamku', 'Państwa', 'Dania', 'Denmark', '{cash,admin}', true),
  ('castle_flag', 57, 'Flagi zamku', 'Państwa', 'Demokratyczna Republika Konga', 'DR Congo', '{cash,admin}', true),
  ('castle_flag', 58, 'Flagi zamku', 'Państwa', 'Dominika', 'Dominica', '{cash,admin}', true),
  ('castle_flag', 59, 'Flagi zamku', 'Państwa', 'Dominikana', 'Dominican Republic', '{cash,admin}', true),
  ('castle_flag', 60, 'Flagi zamku', 'Państwa', 'Dżibuti', 'Djibouti', '{cash,admin}', true),
  ('castle_flag', 61, 'Flagi zamku', 'Państwa', 'Egipt', 'Egypt', '{cash,admin}', true),
  ('castle_flag', 62, 'Flagi zamku', 'Państwa', 'Ekwador', 'Ecuador', '{cash,admin}', true),
  ('castle_flag', 63, 'Flagi zamku', 'Państwa', 'Erytrea', 'Eritrea', '{cash,admin}', true),
  ('castle_flag', 64, 'Flagi zamku', 'Państwa', 'Estonia', 'Estonia', '{cash,admin}', true),
  ('castle_flag', 65, 'Flagi zamku', 'Państwa', 'Eswatini', 'Eswatini', '{cash,admin}', true),
  ('castle_flag', 66, 'Flagi zamku', 'Państwa', 'Etiopia', 'Ethiopia', '{cash,admin}', true),
  ('castle_flag', 67, 'Flagi zamku', 'Państwa', 'Fidżi', 'Fiji', '{cash,admin}', true),
  ('castle_flag', 68, 'Flagi zamku', 'Państwa', 'Filipiny', 'Philippines', '{cash,admin}', true),
  ('castle_flag', 69, 'Flagi zamku', 'Państwa', 'Finlandia', 'Finland', '{cash,admin}', true),
  ('castle_flag', 70, 'Flagi zamku', 'Państwa', 'Francja', 'France', '{cash,admin}', true),
  ('castle_flag', 71, 'Flagi zamku', 'Państwa', 'Gabon', 'Gabon', '{cash,admin}', true),
  ('castle_flag', 72, 'Flagi zamku', 'Państwa', 'Gambia', 'Gambia', '{cash,admin}', true),
  ('castle_flag', 73, 'Flagi zamku', 'Państwa', 'Ghana', 'Ghana', '{cash,admin}', true),
  ('castle_flag', 74, 'Flagi zamku', 'Państwa', 'Grecja', 'Greece', '{cash,admin}', true),
  ('castle_flag', 75, 'Flagi zamku', 'Państwa', 'Grenada', 'Grenada', '{cash,admin}', true),
  ('castle_flag', 76, 'Flagi zamku', 'Państwa', 'Gruzja', 'Georgia', '{cash,admin}', true),
  ('castle_flag', 77, 'Flagi zamku', 'Państwa', 'Gujana', 'Guyana', '{cash,admin}', true),
  ('castle_flag', 78, 'Flagi zamku', 'Państwa', 'Gwatemala', 'Guatemala', '{cash,admin}', true),
  ('castle_flag', 79, 'Flagi zamku', 'Państwa', 'Gwinea', 'Guinea', '{cash,admin}', true),
  ('castle_flag', 80, 'Flagi zamku', 'Państwa', 'Gwinea Bissau', 'Guinea-Bissau', '{cash,admin}', true),
  ('castle_flag', 81, 'Flagi zamku', 'Państwa', 'Gwinea Równikowa', 'Equatorial Guinea', '{cash,admin}', true),
  ('castle_flag', 82, 'Flagi zamku', 'Państwa', 'Haiti', 'Haiti', '{cash,admin}', true),
  ('castle_flag', 83, 'Flagi zamku', 'Państwa', 'Hiszpania', 'Spain', '{cash,admin}', true),
  ('castle_flag', 84, 'Flagi zamku', 'Państwa', 'Holandia', 'Netherlands', '{cash,admin}', true),
  ('castle_flag', 85, 'Flagi zamku', 'Państwa', 'Honduras', 'Honduras', '{cash,admin}', true),
  ('castle_flag', 86, 'Flagi zamku', 'Państwa', 'Indie', 'India', '{cash,admin}', true),
  ('castle_flag', 87, 'Flagi zamku', 'Państwa', 'Indonezja', 'Indonesia', '{cash,admin}', true),
  ('castle_flag', 88, 'Flagi zamku', 'Państwa', 'Irak', 'Iraq', '{cash,admin}', true),
  ('castle_flag', 89, 'Flagi zamku', 'Państwa', 'Iran', 'Iran', '{cash,admin}', true),
  ('castle_flag', 90, 'Flagi zamku', 'Państwa', 'Irlandia', 'Ireland', '{cash,admin}', true),
  ('castle_flag', 91, 'Flagi zamku', 'Państwa', 'Islandia', 'Iceland', '{cash,admin}', true),
  ('castle_flag', 92, 'Flagi zamku', 'Państwa', 'Izrael', 'Israel', '{cash,admin}', true),
  ('castle_flag', 93, 'Flagi zamku', 'Państwa', 'Jamajka', 'Jamaica', '{cash,admin}', true),
  ('castle_flag', 94, 'Flagi zamku', 'Państwa', 'Japonia', 'Japan', '{cash,admin}', true),
  ('castle_flag', 95, 'Flagi zamku', 'Państwa', 'Jemen', 'Yemen', '{cash,admin}', true),
  ('castle_flag', 96, 'Flagi zamku', 'Państwa', 'Jordania', 'Jordan', '{cash,admin}', true),
  ('castle_flag', 97, 'Flagi zamku', 'Państwa', 'Kambodża', 'Cambodia', '{cash,admin}', true),
  ('castle_flag', 98, 'Flagi zamku', 'Państwa', 'Kamerun', 'Cameroon', '{cash,admin}', true),
  ('castle_flag', 99, 'Flagi zamku', 'Państwa', 'Kanada', 'Canada', '{cash,admin}', true),
  ('castle_flag', 100, 'Flagi zamku', 'Państwa', 'Katar', 'Qatar', '{cash,admin}', true),
  ('castle_flag', 101, 'Flagi zamku', 'Państwa', 'Kazachstan', 'Kazakhstan', '{cash,admin}', true),
  ('castle_flag', 102, 'Flagi zamku', 'Państwa', 'Kenia', 'Kenya', '{cash,admin}', true),
  ('castle_flag', 103, 'Flagi zamku', 'Państwa', 'Kirgistan', 'Kyrgyzstan', '{cash,admin}', true),
  ('castle_flag', 104, 'Flagi zamku', 'Państwa', 'Kiribati', 'Kiribati', '{cash,admin}', true),
  ('castle_flag', 105, 'Flagi zamku', 'Państwa', 'Kolumbia', 'Colombia', '{cash,admin}', true),
  ('castle_flag', 106, 'Flagi zamku', 'Państwa', 'Komory', 'Comoros', '{cash,admin}', true),
  ('castle_flag', 107, 'Flagi zamku', 'Państwa', 'Kongo', 'Congo', '{cash,admin}', true),
  ('castle_flag', 108, 'Flagi zamku', 'Państwa', 'Korea Południowa', 'South Korea', '{cash,admin}', true),
  ('castle_flag', 109, 'Flagi zamku', 'Państwa', 'Korea Północna', 'North Korea', '{cash,admin}', true),
  ('castle_flag', 110, 'Flagi zamku', 'Państwa', 'Kostaryka', 'Costa Rica', '{cash,admin}', true),
  ('castle_flag', 111, 'Flagi zamku', 'Państwa', 'Kuba', 'Cuba', '{cash,admin}', true),
  ('castle_flag', 112, 'Flagi zamku', 'Państwa', 'Kuwejt', 'Kuwait', '{cash,admin}', true),
  ('castle_flag', 113, 'Flagi zamku', 'Państwa', 'Laos', 'Laos', '{cash,admin}', true),
  ('castle_flag', 114, 'Flagi zamku', 'Państwa', 'Lesotho', 'Lesotho', '{cash,admin}', true),
  ('castle_flag', 115, 'Flagi zamku', 'Państwa', 'Liban', 'Lebanon', '{cash,admin}', true),
  ('castle_flag', 116, 'Flagi zamku', 'Państwa', 'Liberia', 'Liberia', '{cash,admin}', true),
  ('castle_flag', 117, 'Flagi zamku', 'Państwa', 'Libia', 'Libya', '{cash,admin}', true),
  ('castle_flag', 118, 'Flagi zamku', 'Państwa', 'Liechtenstein', 'Liechtenstein', '{cash,admin}', true),
  ('castle_flag', 119, 'Flagi zamku', 'Państwa', 'Litwa', 'Lithuania', '{cash,admin}', true),
  ('castle_flag', 120, 'Flagi zamku', 'Państwa', 'Luksemburg', 'Luxembourg', '{cash,admin}', true),
  ('castle_flag', 121, 'Flagi zamku', 'Państwa', 'Łotwa', 'Latvia', '{cash,admin}', true),
  ('castle_flag', 122, 'Flagi zamku', 'Państwa', 'Macedonia Północna', 'North Macedonia', '{cash,admin}', true),
  ('castle_flag', 123, 'Flagi zamku', 'Państwa', 'Madagaskar', 'Madagascar', '{cash,admin}', true),
  ('castle_flag', 124, 'Flagi zamku', 'Państwa', 'Malawi', 'Malawi', '{cash,admin}', true),
  ('castle_flag', 125, 'Flagi zamku', 'Państwa', 'Malediwy', 'Maldives', '{cash,admin}', true),
  ('castle_flag', 126, 'Flagi zamku', 'Państwa', 'Malezja', 'Malaysia', '{cash,admin}', true),
  ('castle_flag', 127, 'Flagi zamku', 'Państwa', 'Mali', 'Mali', '{cash,admin}', true),
  ('castle_flag', 128, 'Flagi zamku', 'Państwa', 'Malta', 'Malta', '{cash,admin}', true),
  ('castle_flag', 129, 'Flagi zamku', 'Państwa', 'Maroko', 'Morocco', '{cash,admin}', true),
  ('castle_flag', 130, 'Flagi zamku', 'Państwa', 'Mauretania', 'Mauritania', '{cash,admin}', true),
  ('castle_flag', 131, 'Flagi zamku', 'Państwa', 'Mauritius', 'Mauritius', '{cash,admin}', true),
  ('castle_flag', 132, 'Flagi zamku', 'Państwa', 'Meksyk', 'Mexico', '{cash,admin}', true),
  ('castle_flag', 133, 'Flagi zamku', 'Państwa', 'Mikronezja', 'Micronesia', '{cash,admin}', true),
  ('castle_flag', 134, 'Flagi zamku', 'Państwa', 'Mjanma', 'Myanmar', '{cash,admin}', true),
  ('castle_flag', 135, 'Flagi zamku', 'Państwa', 'Mołdawia', 'Moldova', '{cash,admin}', true),
  ('castle_flag', 136, 'Flagi zamku', 'Państwa', 'Monako', 'Monaco', '{cash,admin}', true),
  ('castle_flag', 137, 'Flagi zamku', 'Państwa', 'Mongolia', 'Mongolia', '{cash,admin}', true),
  ('castle_flag', 138, 'Flagi zamku', 'Państwa', 'Mozambik', 'Mozambique', '{cash,admin}', true),
  ('castle_flag', 139, 'Flagi zamku', 'Państwa', 'Namibia', 'Namibia', '{cash,admin}', true),
  ('castle_flag', 140, 'Flagi zamku', 'Państwa', 'Nauru', 'Nauru', '{cash,admin}', true),
  ('castle_flag', 141, 'Flagi zamku', 'Państwa', 'Nepal', 'Nepal', '{cash,admin}', true),
  ('castle_flag', 142, 'Flagi zamku', 'Państwa', 'Niemcy', 'Germany', '{cash,admin}', true),
  ('castle_flag', 143, 'Flagi zamku', 'Państwa', 'Niger', 'Niger', '{cash,admin}', true),
  ('castle_flag', 144, 'Flagi zamku', 'Państwa', 'Nigeria', 'Nigeria', '{cash,admin}', true),
  ('castle_flag', 145, 'Flagi zamku', 'Państwa', 'Nikaragua', 'Nicaragua', '{cash,admin}', true),
  ('castle_flag', 146, 'Flagi zamku', 'Państwa', 'Norwegia', 'Norway', '{cash,admin}', true),
  ('castle_flag', 147, 'Flagi zamku', 'Państwa', 'Nowa Zelandia', 'New Zealand', '{cash,admin}', true),
  ('castle_flag', 148, 'Flagi zamku', 'Państwa', 'Oman', 'Oman', '{cash,admin}', true),
  ('castle_flag', 149, 'Flagi zamku', 'Państwa', 'Pakistan', 'Pakistan', '{cash,admin}', true),
  ('castle_flag', 150, 'Flagi zamku', 'Państwa', 'Palau', 'Palau', '{cash,admin}', true),
  ('castle_flag', 151, 'Flagi zamku', 'Państwa', 'Palestyna', 'Palestine', '{cash,admin}', true),
  ('castle_flag', 152, 'Flagi zamku', 'Państwa', 'Panama', 'Panama', '{cash,admin}', true),
  ('castle_flag', 153, 'Flagi zamku', 'Państwa', 'Papua-Nowa Gwinea', 'Papua New Guinea', '{cash,admin}', true),
  ('castle_flag', 154, 'Flagi zamku', 'Państwa', 'Paragwaj', 'Paraguay', '{cash,admin}', true),
  ('castle_flag', 155, 'Flagi zamku', 'Państwa', 'Peru', 'Peru', '{cash,admin}', true),
  ('castle_flag', 156, 'Flagi zamku', 'Państwa', 'Polska', 'Poland', '{cash,admin}', true),
  ('castle_flag', 157, 'Flagi zamku', 'Państwa', 'Portugalia', 'Portugal', '{cash,admin}', true),
  ('castle_flag', 158, 'Flagi zamku', 'Państwa', 'Republika Południowej Afryki', 'South Africa', '{cash,admin}', true),
  ('castle_flag', 159, 'Flagi zamku', 'Państwa', 'Republika Środkowoafrykańska', 'Central African Republic', '{cash,admin}', true),
  ('castle_flag', 160, 'Flagi zamku', 'Państwa', 'Republika Zielonego Przylądka', 'Cape Verde', '{cash,admin}', true),
  ('castle_flag', 161, 'Flagi zamku', 'Państwa', 'Rosja', 'Russia', '{cash,admin}', true),
  ('castle_flag', 162, 'Flagi zamku', 'Państwa', 'Rumunia', 'Romania', '{cash,admin}', true),
  ('castle_flag', 163, 'Flagi zamku', 'Państwa', 'Rwanda', 'Rwanda', '{cash,admin}', true),
  ('castle_flag', 164, 'Flagi zamku', 'Państwa', 'Saint Kitts i Nevis', 'Saint Kitts and Nevis', '{cash,admin}', true),
  ('castle_flag', 165, 'Flagi zamku', 'Państwa', 'Saint Lucia', 'Saint Lucia', '{cash,admin}', true),
  ('castle_flag', 166, 'Flagi zamku', 'Państwa', 'Saint Vincent i Grenadyny', 'Saint Vincent and the Grenadines', '{cash,admin}', true),
  ('castle_flag', 167, 'Flagi zamku', 'Państwa', 'Salwador', 'El Salvador', '{cash,admin}', true),
  ('castle_flag', 168, 'Flagi zamku', 'Państwa', 'Samoa', 'Samoa', '{cash,admin}', true),
  ('castle_flag', 169, 'Flagi zamku', 'Państwa', 'San Marino', 'San Marino', '{cash,admin}', true),
  ('castle_flag', 170, 'Flagi zamku', 'Państwa', 'Senegal', 'Senegal', '{cash,admin}', true),
  ('castle_flag', 171, 'Flagi zamku', 'Państwa', 'Serbia', 'Serbia', '{cash,admin}', true),
  ('castle_flag', 172, 'Flagi zamku', 'Państwa', 'Seszele', 'Seychelles', '{cash,admin}', true),
  ('castle_flag', 173, 'Flagi zamku', 'Państwa', 'Sierra Leone', 'Sierra Leone', '{cash,admin}', true),
  ('castle_flag', 174, 'Flagi zamku', 'Państwa', 'Singapur', 'Singapore', '{cash,admin}', true),
  ('castle_flag', 175, 'Flagi zamku', 'Państwa', 'Słowacja', 'Slovakia', '{cash,admin}', true),
  ('castle_flag', 176, 'Flagi zamku', 'Państwa', 'Słowenia', 'Slovenia', '{cash,admin}', true),
  ('castle_flag', 177, 'Flagi zamku', 'Państwa', 'Somalia', 'Somalia', '{cash,admin}', true),
  ('castle_flag', 178, 'Flagi zamku', 'Państwa', 'Sri Lanka', 'Sri Lanka', '{cash,admin}', true),
  ('castle_flag', 179, 'Flagi zamku', 'Państwa', 'Stany Zjednoczone', 'United States', '{cash,admin}', true),
  ('castle_flag', 180, 'Flagi zamku', 'Państwa', 'Sudan', 'Sudan', '{cash,admin}', true),
  ('castle_flag', 181, 'Flagi zamku', 'Państwa', 'Sudan Południowy', 'South Sudan', '{cash,admin}', true),
  ('castle_flag', 182, 'Flagi zamku', 'Państwa', 'Surinam', 'Suriname', '{cash,admin}', true),
  ('castle_flag', 183, 'Flagi zamku', 'Państwa', 'Syria', 'Syria', '{cash,admin}', true),
  ('castle_flag', 184, 'Flagi zamku', 'Państwa', 'Szwajcaria', 'Switzerland', '{cash,admin}', true),
  ('castle_flag', 185, 'Flagi zamku', 'Państwa', 'Szwecja', 'Sweden', '{cash,admin}', true),
  ('castle_flag', 186, 'Flagi zamku', 'Państwa', 'Tadżykistan', 'Tajikistan', '{cash,admin}', true),
  ('castle_flag', 187, 'Flagi zamku', 'Państwa', 'Tajlandia', 'Thailand', '{cash,admin}', true),
  ('castle_flag', 188, 'Flagi zamku', 'Państwa', 'Tanzania', 'Tanzania', '{cash,admin}', true),
  ('castle_flag', 189, 'Flagi zamku', 'Państwa', 'Timor Wschodni', 'East Timor', '{cash,admin}', true),
  ('castle_flag', 190, 'Flagi zamku', 'Państwa', 'Togo', 'Togo', '{cash,admin}', true),
  ('castle_flag', 191, 'Flagi zamku', 'Państwa', 'Tonga', 'Tonga', '{cash,admin}', true),
  ('castle_flag', 192, 'Flagi zamku', 'Państwa', 'Trynidad i Tobago', 'Trinidad and Tobago', '{cash,admin}', true),
  ('castle_flag', 193, 'Flagi zamku', 'Państwa', 'Tunezja', 'Tunisia', '{cash,admin}', true),
  ('castle_flag', 194, 'Flagi zamku', 'Państwa', 'Turcja', 'Turkey', '{cash,admin}', true),
  ('castle_flag', 195, 'Flagi zamku', 'Państwa', 'Turkmenistan', 'Turkmenistan', '{cash,admin}', true),
  ('castle_flag', 196, 'Flagi zamku', 'Państwa', 'Tuvalu', 'Tuvalu', '{cash,admin}', true),
  ('castle_flag', 197, 'Flagi zamku', 'Państwa', 'Uganda', 'Uganda', '{cash,admin}', true),
  ('castle_flag', 198, 'Flagi zamku', 'Państwa', 'Ukraina', 'Ukraine', '{cash,admin}', true),
  ('castle_flag', 199, 'Flagi zamku', 'Państwa', 'Urugwaj', 'Uruguay', '{cash,admin}', true),
  ('castle_flag', 200, 'Flagi zamku', 'Państwa', 'Uzbekistan', 'Uzbekistan', '{cash,admin}', true),
  ('castle_flag', 201, 'Flagi zamku', 'Państwa', 'Vanuatu', 'Vanuatu', '{cash,admin}', true),
  ('castle_flag', 202, 'Flagi zamku', 'Państwa', 'Watykan', 'Vatican City', '{cash,admin}', true),
  ('castle_flag', 203, 'Flagi zamku', 'Państwa', 'Wenezuela', 'Venezuela', '{cash,admin}', true),
  ('castle_flag', 204, 'Flagi zamku', 'Państwa', 'Węgry', 'Hungary', '{cash,admin}', true),
  ('castle_flag', 205, 'Flagi zamku', 'Państwa', 'Wielka Brytania', 'United Kingdom', '{cash,admin}', true),
  ('castle_flag', 206, 'Flagi zamku', 'Państwa', 'Wietnam', 'Vietnam', '{cash,admin}', true),
  ('castle_flag', 207, 'Flagi zamku', 'Państwa', 'Włochy', 'Italy', '{cash,admin}', true),
  ('castle_flag', 208, 'Flagi zamku', 'Państwa', 'Wybrzeże Kości Słoniowej', 'Ivory Coast', '{cash,admin}', true),
  ('castle_flag', 209, 'Flagi zamku', 'Państwa', 'Wyspy Marshalla', 'Marshall Islands', '{cash,admin}', true),
  ('castle_flag', 210, 'Flagi zamku', 'Państwa', 'Wyspy Salomona', 'Solomon Islands', '{cash,admin}', true),
  ('castle_flag', 211, 'Flagi zamku', 'Państwa', 'Wyspy Świętego Tomasza i Książęca', 'Sao Tome and Principe', '{cash,admin}', true),
  ('castle_flag', 212, 'Flagi zamku', 'Państwa', 'Zambia', 'Zambia', '{cash,admin}', true),
  ('castle_flag', 213, 'Flagi zamku', 'Państwa', 'Zimbabwe', 'Zimbabwe', '{cash,admin}', true),
  ('castle_flag', 214, 'Flagi zamku', 'Państwa', 'Zjednoczone Emiraty Arabskie', 'United Arab Emirates', '{cash,admin}', true);

-- Produkt Google Play dla rodzaju dekoracji: cena jest jedna na rodzaj.
create function private.decoration_product(p_kind text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_kind when 'portrait_set' then 'deco_banner' when 'portrait_ornament' then 'deco_ornament'
    when 'castle_flag' then 'deco_flag' end
$$;
revoke all on function private.decoration_product(text) from public, anon, authenticated;
grant execute on function private.decoration_product(text) to service_role;

-- Produkt dekoracji nie może trafić do zwykłej oferty (złoto albo władca w cenie dekoracji).
alter table public.shop_offers add constraint shop_offers_no_decoration_product
  check (play_product_id is null or play_product_id not like 'deco\_%');

-- ---------------------------------------------------------------------------------------------
-- Panel admina: katalog z on_sale i przełącznik sprzedaży
-- ---------------------------------------------------------------------------------------------

create or replace function public.cosmetics_catalog()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('kind', c.kind, 'item', c.item, 'category', c.category,
      'subcategory', c.subcategory, 'name_pl', c.name_pl, 'name_en', c.name_en, 'obtained', to_jsonb(c.obtained),
      'on_sale', c.on_sale, 'owners', o.owners)
    order by c.category, c.subcategory, c.kind, c.item), '[]'::jsonb)
  from public.cosmetic_items c
  cross join lateral (
    select count(*)::integer as owners from public.entitlements e where e.kind = c.kind and e.item = c.item
  ) o
$$;

create function public.cosmetics_sale(p_actor uuid, p_kind text, p_items integer[], p_on_sale boolean)
returns jsonb
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if p_on_sale is null or coalesce(cardinality(p_items), 0) not between 1 and 256
      or exists (select 1 from unnest(p_items) as x (item) where not exists (select 1 from public.cosmetic_items c
        where c.kind = p_kind and c.item = x.item and private.decoration_product(c.kind) is not null
          and 'cash' = any (c.obtained))) then
    raise exception 'not_for_sale' using errcode = 'P0001';
  end if;
  update public.cosmetic_items c set on_sale = p_on_sale, on_sale_at = now(), on_sale_by = p_actor
  where c.kind = p_kind and c.item = any (p_items) and c.on_sale <> p_on_sale;
  return public.cosmetics_catalog();
end;
$$;
comment on function public.cosmetics_sale(uuid, text, integer[], boolean) is
  'Kosmetyka w panelu admina (ADR 0241): włącza albo wyłącza sprzedaż dekoracji za pieniądze (1..256 elementów jednego rodzaju z cash w obtained, inaczej not_for_sale). Zwraca cosmetics_catalog. Tylko service_role (Edge Function admin_cosmetics).';
revoke all on function public.cosmetics_sale(uuid, text, integer[], boolean) from public, anon, authenticated;
grant execute on function public.cosmetics_sale(uuid, text, integer[], boolean) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zgody i zakupy: złoto, władca, portret władcy albo dekoracja
-- ---------------------------------------------------------------------------------------------

alter table private.purchase_intents
  alter column offer_id drop not null,
  add column decoration_kind text check (decoration_kind in ('portrait_set', 'portrait_ornament', 'castle_flag')),
  add column decoration_item smallint check (decoration_item between 0 and 255),
  drop constraint purchase_intents_gold_check,
  add constraint purchase_intents_gold_check check (
    (num_nonnulls(ruler, ruler_portrait, decoration_item) = 0 and gold > 0)
    or (num_nonnulls(ruler, ruler_portrait, decoration_item) = 1 and gold = 0)),
  add constraint purchase_intents_decoration check ((decoration_kind is null) = (decoration_item is null)
    and (offer_id is null) = (decoration_item is not null));
alter table public.purchases
  add column decoration_kind text check (decoration_kind in ('portrait_set', 'portrait_ornament', 'castle_flag')),
  add column decoration_item smallint check (decoration_item between 0 and 255),
  drop constraint purchases_gold_check,
  add constraint purchases_gold_check check (
    (num_nonnulls(ruler, ruler_portrait, decoration_item) = 0 and gold > 0)
    or (num_nonnulls(ruler, ruler_portrait, decoration_item) = 1 and gold = 0)),
  add constraint purchases_decoration check ((decoration_kind is null) = (decoration_item is null));
comment on column private.purchase_intents.decoration_item is
  'Kupowana dekoracja (ADR 0241): item z cosmetic_items, rodzaj w decoration_kind; wtedy bez oferty i gold = 0.';
comment on column public.purchases.decoration_item is
  'Kupiona dekoracja (ADR 0241): item z cosmetic_items, rodzaj w decoration_kind; wtedy gold = 0.';
grant select (decoration_kind, decoration_item) on public.purchases to authenticated;

-- jedna otwarta zgoda na produkt, a przy dekoracjach na element: produkt jest wspólny dla całego rodzaju
drop index private.purchase_intents_open;
create unique index purchase_intents_open on private.purchase_intents
  (player_id, product_id, (coalesce(decoration_item, -1))) where status = 'open';

create or replace function public.purchase_catalog(p_player uuid)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select case when not private.purchases_open(p_player) then jsonb_build_object('open', false, 'offers', '[]'::jsonb)
  else jsonb_build_object(
    'open', true,
    'google', private.google_linked(p_player),
    'blocked', private.purchases_blocked(p_player),
    'season_used', private.purchase_gold(p_player, private.purchase_season_start(), null),
    'season_limit', (select s.season_gold_limit from public.purchase_settings s),
    'week_ends_in', ceil(extract(epoch from
      private.purchase_week_start(private.purchase_week_start(now()) + interval '8 days') - now()))::integer,
    'offers', coalesce((select jsonb_agg(jsonb_build_object(
        'offer_id', o.id, 'group_id', g.id, 'group_name', g.name, 'group_name_en', g.name_en, 'group_icon', g.icon,
        'slot', o.slot, 'name', o.name, 'name_en', o.name_en, 'icon', o.icon,
        'product_id', private.offer_product(p_player, o.cosmetic_kind, o.cosmetic_item, o.play_product_id),
        'gold', o.amount, 'weekly_limit', o.weekly_limit,
        'weekly_used', private.purchase_count(p_player, o.play_product_id, private.purchase_week_start(now())))
        || case when o.cosmetic_kind = 'ruler' then jsonb_build_object(
          'ruler', (private.viking_ruler_ids())[o.cosmetic_item + 1],
          'owned', exists (select 1 from public.entitlements e
            where e.player_id = p_player and e.kind = 'ruler' and e.item = o.cosmetic_item),
          'pending', private.purchase_pending(p_player, o.play_product_id))
        when o.cosmetic_kind = 'ruler_portrait' then jsonb_build_object(
          'ruler', (private.castle_ruler_ids())[o.cosmetic_item / 2 + 1],
          'portrait', o.cosmetic_item % 2,
          'owned', private.owns_item(p_player, 'ruler_portrait', o.cosmetic_item),
          'pending', private.portrait_pending(p_player, o.cosmetic_item / 2)) else '{}'::jsonb end
      order by g.sort_order, g.id, o.slot)
      from public.shop_offers o join public.shop_groups g on g.id = o.group_id
      where o.play_product_id is not null and o.active and o.archived_at is null
        and g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
        and (g.ends_at is null or g.ends_at > now())), '[]'::jsonb),
    'decorations', (select jsonb_agg(jsonb_build_object(
        'kind', k.kind, 'product_id', private.decoration_product(k.kind),
        'items', coalesce((select jsonb_agg(c.item order by c.item) from public.cosmetic_items c
          where c.kind = k.kind and c.on_sale), '[]'::jsonb),
        'owned', coalesce((select jsonb_agg(e.item order by e.item) from public.entitlements e
          join public.cosmetic_items c on c.kind = e.kind and c.item = e.item
          where e.player_id = p_player and e.kind = k.kind and 'cash' = any (c.obtained)), '[]'::jsonb),
        'pending', private.purchase_pending(p_player, private.decoration_product(k.kind)))
      order by k.sort)
      from (values (1, 'portrait_set'), (2, 'portrait_ornament'), (3, 'castle_flag')) as k (sort, kind))) end
$$;

-- Wspólny początek każdej zgody: blokada gracza (jedno żądanie naraz, jak claim_offer), flaga, Google, zwroty.
create function private.purchase_gate(p_player uuid)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  if not private.purchases_open(p_player) then
    raise exception 'purchases_disabled' using errcode = 'P0001';
  end if;
  if not private.google_linked(p_player) then
    raise exception 'google_required' using errcode = 'P0001';
  end if;
  if private.purchases_blocked(p_player) then
    raise exception 'purchases_blocked' using errcode = 'P0001';
  end if;
end;
$$;
revoke all on function private.purchase_gate(uuid) from public, anon, authenticated;
grant execute on function private.purchase_gate(uuid) to service_role;

create or replace function public.purchase_start(p_player uuid, p_offer bigint)
returns table (intent_id uuid, product_id text, account_id text, gold integer)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  o public.shop_offers%rowtype;
  v_intent uuid;
  v_product text;
begin
  perform private.purchase_gate(p_player);
  select t.* into o from public.shop_offers t join public.shop_groups g on g.id = t.group_id
  where t.id = p_offer and t.play_product_id is not null and t.active and t.archived_at is null
    and g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now());
  if not found then
    raise exception 'offer_unavailable' using errcode = 'P0001';
  end if;
  v_product := private.offer_product(p_player, o.cosmetic_kind, o.cosmetic_item, o.play_product_id);
  if o.cosmetic_kind = 'ruler_portrait' then
    -- portret: raz na konto; płatność w toku za drugi portret też wstrzymuje, bo po niej ten będzie tańszy
    if private.owns_item(p_player, 'ruler_portrait', o.cosmetic_item) then
      raise exception 'already_owned' using errcode = 'P0001';
    end if;
    if private.portrait_pending(p_player, o.cosmetic_item / 2) then
      raise exception 'purchase_pending' using errcode = 'P0001';
    end if;
  elsif o.kind = 8 then
    -- władca: raz na konto, bez limitów złota
    if exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = 'ruler' and e.item = o.cosmetic_item) then
      raise exception 'already_owned' using errcode = 'P0001';
    end if;
    if private.purchase_pending(p_player, o.play_product_id) then
      raise exception 'purchase_pending' using errcode = 'P0001';
    end if;
  else
    if private.purchase_count(p_player, o.play_product_id, private.purchase_week_start(now())) >= o.weekly_limit then
      raise exception 'weekly_limit' using errcode = 'P0001';
    end if;
    if private.purchase_gold(p_player, private.purchase_season_start(), o.play_product_id) + o.amount
        > (select s.season_gold_limit from public.purchase_settings s) then
      raise exception 'season_limit' using errcode = 'P0001';
    end if;
  end if;
  insert into private.purchase_intents as i (player_id, offer_id, product_id, gold, ruler, ruler_portrait)
  values (p_player, o.id, v_product, coalesce(o.amount, 0),
    case when o.cosmetic_kind = 'ruler' then o.cosmetic_item end,
    case when o.cosmetic_kind = 'ruler_portrait' then o.cosmetic_item end)
  on conflict (player_id, product_id, (coalesce(decoration_item, -1))) where status = 'open'
    do update set offer_id = excluded.offer_id, gold = excluded.gold, ruler = excluded.ruler,
      ruler_portrait = excluded.ruler_portrait, updated_at = now()
  returning i.id into v_intent;
  return query select v_intent, v_product, private.purchase_account(p_player), coalesce(o.amount, 0);
end;
$$;

-- Zgoda na dekorację: raz na konto, bez limitów złota. Cenę zna Google (produkt rodzaju), a zgoda element.
create function public.purchase_start_decoration(p_player uuid, p_kind text, p_item integer)
returns table (intent_id uuid, product_id text, account_id text, gold integer)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_product text := private.decoration_product(p_kind);
  v_intent uuid;
begin
  perform private.purchase_gate(p_player);
  if v_product is null or not exists (select 1 from public.cosmetic_items c
      where c.kind = p_kind and c.item = p_item and c.on_sale) then
    raise exception 'offer_unavailable' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.entitlements e
      where e.player_id = p_player and e.kind = p_kind and e.item = p_item) then
    raise exception 'already_owned' using errcode = 'P0001';
  end if;
  if private.purchase_pending(p_player, v_product) then
    raise exception 'purchase_pending' using errcode = 'P0001';
  end if;
  insert into private.purchase_intents as i (player_id, product_id, gold, decoration_kind, decoration_item)
  values (p_player, v_product, 0, p_kind, p_item)
  on conflict (player_id, product_id, (coalesce(decoration_item, -1))) where status = 'open'
    do update set updated_at = now()
  returning i.id into v_intent;
  return query select v_intent, v_product, private.purchase_account(p_player), 0;
end;
$$;
comment on function public.purchase_start_decoration(uuid, text, integer) is
  'Zgoda na zakup dekoracji (ADR 0241): purchases_disabled, google_required, purchases_blocked, offer_unavailable, already_owned, purchase_pending. Tylko service_role (Edge Function purchase).';
revoke all on function public.purchase_start_decoration(uuid, text, integer) from public, anon, authenticated;
grant execute on function public.purchase_start_decoration(uuid, text, integer) to service_role;

create or replace function public.purchase_apply(
  p_product text,
  p_token text,
  p_order text,
  p_intent uuid,
  p_account text,
  p_state text,
  p_test boolean,
  p_purchased_at timestamptz
)
returns table (status text, gold integer, consume boolean)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  i private.purchase_intents%rowtype;
  p public.purchases%rowtype;
begin
  if p_state is null or p_state not in ('purchased', 'pending', 'canceled') or p_token is null or p_token = '' then
    raise exception 'bad_state' using errcode = 'P0001';
  end if;
  select t.* into i from private.purchase_intents t where t.id = p_intent;
  if i.id is not null then
    -- telefon i powiadomienie naraz idą po kolei; po blokadzie stan zgody czytamy jeszcze raz
    perform 1 from public.players x where x.id = i.player_id for update;
    select t.* into i from private.purchase_intents t where t.id = p_intent;
  end if;
  select t.* into p from public.purchases t where t.purchase_token = p_token;
  if found then
    return query select case p.status when 'granted' then 'already' else p.status end, p.gold,
      p.status = 'granted' and p.consumed_at is null and p_state = 'purchased';
    return;
  end if;
  if i.id is null or i.product_id is distinct from p_product
      or private.purchase_account(i.player_id) is distinct from p_account
      or not (i.status = 'open' or (i.status = 'pending' and i.purchase_token = p_token)) then
    return query select case when p_state = 'canceled' then 'canceled' else 'no_consent' end, 0, false;
    return;
  end if;
  if p_state <> 'purchased' then
    -- odwołana płatność przy otwartej zgodzie niczego nie zmienia: gracz może zapłacić jeszcze raz
    if p_state = 'pending' or i.status = 'pending' then
      update private.purchase_intents t set status = p_state, purchase_token = p_token,
        updated_at = case when t.status = 'open' then now() else t.updated_at end
      where t.id = i.id;
    end if;
    return query select p_state, 0, false;
    return;
  end if;
  if i.ruler is not null then
    insert into public.entitlements (player_id, kind, item, source)
    values (i.player_id, 'ruler', i.ruler, 'cash')
    on conflict do nothing;
    if not found then
      -- gracz dostał władcę już po zgodzie (np. od admina): bez consume Google sam odda pieniądze
      return query select 'no_consent'::text, 0, false;
      return;
    end if;
  end if;
  if i.ruler_portrait is not null then
    -- produkt musi być ten, który należy się teraz: tańszy nie po zwrocie władcy, a pełny nie po zakupie drugiego
    -- portretu (dwie zgody naraz); pieniądze oddaje Google, a gracz może kupić jeszcze raz we właściwej cenie
    if i.product_id is distinct from private.offer_product(i.player_id, 'ruler_portrait', i.ruler_portrait, null) then
      return query select 'no_consent'::text, 0, false;
      return;
    end if;
    insert into public.entitlements (player_id, kind, item, source)
    values (i.player_id, 'ruler_portrait', i.ruler_portrait, 'cash')
    on conflict do nothing;
    if not found then
      return query select 'no_consent'::text, 0, false;
      return;
    end if;
  end if;
  if i.decoration_item is not null then
    insert into public.entitlements (player_id, kind, item, source)
    values (i.player_id, i.decoration_kind, i.decoration_item, 'cash')
    on conflict do nothing;
    if not found then
      -- dekoracja zdobyta już po zgodzie (np. od admina): bez consume Google sam odda pieniądze
      return query select 'no_consent'::text, 0, false;
      return;
    end if;
  end if;
  -- czas po blokadzie gracza, nie z początku transakcji: reset, który ją wyprzedził, ma wcześniejszą epokę zamku,
  -- więc `gold_budget` liczy to złoto
  insert into public.purchases (player_id, offer_id, product_id, gold, ruler, ruler_portrait, decoration_kind,
    decoration_item, purchase_token, order_id, test, purchased_at, granted_at)
  values (i.player_id, i.offer_id, i.product_id, i.gold, i.ruler, i.ruler_portrait, i.decoration_kind,
    i.decoration_item, p_token, p_order, coalesce(p_test, false), coalesce(p_purchased_at, now()), clock_timestamp());
  update private.purchase_intents t set status = 'used', purchase_token = null, updated_at = now() where t.id = i.id;
  if i.gold > 0 then
    perform private.add_loot_pending(i.player_id, array[0, 0, 0, i.gold]::bigint[]);
  end if;
  return query select 'granted'::text, i.gold, true;
end;
$$;

create or replace function public.purchase_refund(p_token text)
returns text
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_player uuid;
  v_ruler smallint;
  v_portrait smallint;
  v_kind text;
  v_item smallint;
  v_from timestamptz;
begin
  select p.player_id into v_player from public.purchases p where p.purchase_token = p_token;
  if not found then
    return 'unknown';
  end if;
  perform 1 from public.players x where x.id = v_player for update;
  update public.purchases p set status = 'refunded', refunded_at = now()
  where p.purchase_token = p_token and p.status = 'granted'
  returning p.ruler, p.ruler_portrait, p.decoration_kind, p.decoration_item
  into v_ruler, v_portrait, v_kind, v_item;
  if not found then
    return 'already';
  end if;
  -- dekoracje i władcę obecnego zamku cofają wyzwalacze na `entitlements`; władca nadany przez admina zostaje
  if v_ruler is not null then
    delete from public.entitlements e
    where e.player_id = v_player and e.kind = 'ruler' and e.item = v_ruler and e.source = 'cash';
  end if;
  -- władcę zabiera wyzwalacz na `entitlements`, gdy to był ostatni portret
  if v_portrait is not null then
    delete from public.entitlements e
    where e.player_id = v_player and e.kind = 'ruler_portrait' and e.item = v_portrait and e.source = 'cash';
  end if;
  -- wybór w `player_showcase_picks` może zostać: pokaz bierze tylko posiadane
  if v_item is not null then
    delete from public.entitlements e
    where e.player_id = v_player and e.kind = v_kind and e.item = v_item and e.source = 'cash';
  end if;
  select greatest(private.purchase_season_start(), coalesce((select b.lifted_at from public.purchase_blocks b
    where b.player_id = v_player), '-infinity'::timestamptz)) into v_from;
  if (select count(*) from public.purchases p where p.player_id = v_player and p.status = 'refunded'
      and p.consumed_at is not null and p.refunded_at > v_from) >= 3 then
    insert into public.purchase_blocks as b (player_id) values (v_player)
    on conflict (player_id) do update set blocked_at = now(), lifted_at = null, lifted_by = null
    where b.lifted_at is not null;
  end if;
  return 'refunded';
end;
$$;

comment on function public.purchase_apply(text, text, text, uuid, text, text, boolean, timestamptz) is
  'Złoto, władca (#1217), portret władcy (#1357) albo dekoracja (ADR 0241) za zakup sprawdzony w Google, raz na token (#893). Tylko service_role (Edge Functions purchase i play_rtdn).';
comment on function public.purchase_refund(text) is
  'Zwrot zakupu i blokada po 3 zwrotach w sezonie (#893); złoto zostaje, a kupiony władca (#1217), portret (#1357) i dekoracja (ADR 0241) znikają. Z ostatnim portretem znika jego władca. Tylko service_role (Edge Function play_rtdn).';

-- ---------------------------------------------------------------------------------------------
-- Flaga zamku: wybór i pokaz
-- ---------------------------------------------------------------------------------------------

alter table public.player_showcase_picks
  add column castle_flag smallint check (castle_flag between 0 and 255);
comment on column public.player_showcase_picks.castle_flag is
  'Flaga zamku (ADR 0241, item z entitlements). Null: bez flagi. Flaga, której gracz już nie ma, się nie liczy.';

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
    'castle_flag', cf.item,
    'ruler_portraits', (select jsonb_agg(s.item order by s.item) from (
      select coalesce(max(e.item) filter (where e.item = any (k.ruler_portraits)), min(e.item)) as item
      from public.entitlements e where e.player_id = p_player and e.kind = 'ruler_portrait'
      group by e.item / 2) s where s.item % 2 = 1)))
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
  left join lateral (
    select e.item from public.entitlements e
    where e.player_id = p_player and e.kind = 'castle_flag' and e.item = k.castle_flag
  ) cf on true
$$;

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
    'castle_flag', cf.item,
    'ruler_portraits', (select jsonb_agg(s.item order by s.item) from (
      select coalesce(max(e.item) filter (where e.item = any (k.ruler_portraits)), min(e.item)) as item
      from public.entitlements e where e.player_id = (select auth.uid()) and e.kind = 'ruler_portrait'
      group by e.item / 2) s where s.item % 2 = 1)))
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
  left join lateral (
    select e.item from public.entitlements e
    where e.player_id = (select auth.uid()) and e.kind = 'castle_flag' and e.item = k.castle_flag
  ) cf on true
$$;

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
    'ruler_portraits', coalesce((select jsonb_agg(e.item order by e.item)
      from public.entitlements e where e.player_id = p_player and e.kind = 'ruler_portrait'), '[]'::jsonb),
    'castle_flags', coalesce((select jsonb_agg(e.item order by e.item)
      from public.entitlements e where e.player_id = p_player and e.kind = 'castle_flag'), '[]'::jsonb),
    'picks', coalesce((select jsonb_strip_nulls(jsonb_build_object('crest_season', k.crest_season,
        'badge_kind', k.badge_kind, 'badge_season', k.badge_season, 'title_hidden', k.title_hidden,
        'portrait_set', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'portrait_set' and e.item = k.portrait_set),
        'portrait_hidden', k.portrait_hidden,
        'portrait_ornament', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'portrait_ornament' and e.item = k.portrait_ornament),
        'player_title', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'player_title' and e.item = k.player_title),
        'castle_flag', (select e.item from public.entitlements e where e.player_id = p_player
          and e.kind = 'castle_flag' and e.item = k.castle_flag)))
      from public.player_showcase_picks k where k.player_id = p_player), '{}'::jsonb),
    'legacy_picks', coalesce((select jsonb_object_agg(lp.unit::text, lp.season)
      from public.player_legacy_picks lp where lp.player_id = p_player), '{}'::jsonb),
    'showcase', private.player_showcase(p_player))
$$;

-- nowy parametr `p_flag`: drop + create
drop function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer, integer);
create function public.showcase_pick(p_player uuid, p_slot text, p_kind text default null,
  p_season integer default null, p_hidden boolean default null, p_set integer default null,
  p_ornament integer default null, p_title integer default null,
  p_portrait integer default null, p_flag integer default null)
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
  if p_portrait is not null and p_slot is distinct from 'ruler_portrait' then
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  if p_flag is not null and p_slot is distinct from 'castle_flag' then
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
  elsif p_slot = 'ruler_portrait' then
    if p_kind is not null or p_season is not null or p_hidden is not null or p_portrait is null
        or p_portrait not between 4 and 7 then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    if not exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = 'ruler_portrait' and e.item = p_portrait) then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    -- `p_portrait # 1` to drugi portret tego samego władcy: nowy wybór go zastępuje
    insert into public.player_showcase_picks as k (player_id, ruler_portraits)
    values (p_player, array[p_portrait]::smallint[])
    on conflict (player_id) do update set updated_at = now(),
      ruler_portraits = array_remove(array_remove(k.ruler_portraits, p_portrait::smallint), (p_portrait # 1)::smallint)
        || excluded.ruler_portraits;
  elsif p_slot = 'castle_flag' then
    if p_kind is not null or p_season is not null
        or not ((p_flag is not null and p_hidden is null) or (p_flag is null and p_hidden is true)) then
      raise exception 'bad_pick' using errcode = 'P0001';
    end if;
    if p_flag is not null and not exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = 'castle_flag' and e.item = p_flag) then
      raise exception 'reward_not_owned' using errcode = 'P0001';
    end if;
    insert into public.player_showcase_picks (player_id, castle_flag) values (p_player, p_flag)
    on conflict (player_id) do update set castle_flag = excluded.castle_flag, updated_at = now();
  else
    raise exception 'bad_pick' using errcode = 'P0001';
  end if;
  return public.showcase_state(p_player);
end;
$$;
comment on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer, integer, integer) is
  'Skarbiec (#832, #60, #1292, #1352, ADR 0241): wybór herbu, odznaki, tytułu, proporca, zestawu portretu (p_set), ozdoby (p_ornament), tytułu gracza (p_title), portretu władcy (p_portrait) albo flagi zamku (p_flag; p_hidden: bez flagi) z kolekcji gracza; nagroda spoza kolekcji to reward_not_owned, zły wybór bad_pick. Tylko service_role (Edge Function showcase).';
revoke all on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer, integer, integer)
  from public, anon, authenticated;
grant execute on function public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer, integer, integer)
  to service_role;
