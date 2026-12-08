# ADR 0118: Nazwy grup i ofert Targu po polsku i angielsku

- **Status:** przyjęty
- **Data:** 2026-12-08
- **Issue:** #451

## Kontekst

Gra ma interfejs po polsku i angielsku (#64), ale nazwy grup i ofert Targu przychodzą z panelu admina jako jeden tekst
(`shop_groups.name`, `shop_offers.name`), zwykle po polsku. Gracz z językiem EN widziałby polskie nazwy ofert.
Poczta i newsy też są treścią z panelu, ale właścicielka będzie je wklejać od razu po angielsku, więc na razie ich nie
tłumaczymy.

## Decyzja

- Grupa i oferta dostają opcjonalną kolumnę `name_en` (null albo 1–24 znaki, jak `name`). Nazwa polska zostaje wymagana.
- `shop_catalog()` zwraca obie nazwy (`group_name_en`, `name_en`), a gra wybiera według swojego języka: EN, potem PL,
  potem nazwa domyślna z danych gry. Serwer nie zna języka gracza; zmiana języka działa po restarcie, jak w #64.
- Istniejące oferty zostają z pustym `name_en`; właścicielka uzupełnia je w panelu. Migracja niczego nie tłumaczy.
- Panel admina ma drugie pole „Nazwa EN” w formularzach grupy i oferty i znaczek „brak EN” przy karcie bez tłumaczenia.
- Zapis jak pozostałe kolumny sklepu: tylko admin (RLS `public.is_admin()`), gracz czyta przez katalog.
- Poczta i newsy bez zmian (zostają w #451 na później).

## Konsekwencje

- Migrację wgrywa się przed panelem z polem EN. Starszy klient ignoruje nowe kolumny katalogu.
- Nowy język to kolejna kolumna i kolejna wersja `shop_catalog()`; przy wielu językach warto przejść na tabelę tłumaczeń.
- Brak EN nie psuje sklepu: gracz EN widzi nazwę polską.
