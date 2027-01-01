-- Mniej złota za reklamy (#1424, ADR 0255): oferty z panelu admina dają razem 125 zamiast 240 złota na dobę.
-- Sama zmiana danych. Oferta jest rozpoznana po nazwie i dotychczasowej ilości złota, więc stawki zmienionej w panelu
-- przed wdrożeniem migracja nie ruszy, a na projekcie bez tych ofert nic nie robi. Odebrane nagrody zostają, bo
-- `shop_claims` trzyma własną ilość. Liczby TYMCZASOWE, dalej do zmiany w panelu.

-- Samo złoto (kind 0, surowiec 3)
update public.shop_offers o set amount = n.new_gold
from (values ('Złota szkatuła', 50, 25), ('Mieszek', 20, 10), ('Sakwa', 30, 15), ('Sakiewka', 10, 4))
  as n(name, old_gold, new_gold)
where o.ad and not o.seal and o.archived_at is null and o.kind = 0 and o.resource = 3
  and o.name = n.name and o.amount = n.old_gold;

-- Złoto w pakiecie (kind 1, bundle[4]); surowce pakietu bez zmian
update public.shop_offers o set bundle = o.bundle[1:3] || n.new_gold
from (values ('Królewski skarb', 40, 20), ('Skrzynia kupiecka', 15, 10)) as n(name, old_gold, new_gold)
where o.ad and not o.seal and o.archived_at is null and o.kind = 1
  and o.name = n.name and o.bundle[4] = n.old_gold;
