# ADR 0151: Łączny limit reklam na dobę ustawiany w panelu admina

- **Status:** przyjęty
- **Data:** 2026-12-13
- **Issue:** brak

## Kontekst

Łączny limit reklam z nagrodą na gracza w dobie ([[ADR/0149-lacznie-30-reklam-na-dobe|ADR 0149]]: 30) był wpisany na
stałe w `ad_start`, `ad_grant` i `ad_catalog`. Każda zmiana wymagała migracji. Właścicielka chce podawać tę liczbę
w panelu admina.

## Decyzja

- Limit leży w tabeli `public.ad_settings` (jeden wiersz), kolumna `daily_total_limit`, zakres **1–100**, na start 30.
  Zakres pilnuje CHECK w bazie, nie tylko formularz.
- Liczbę zmienia tylko admin (`app_metadata.role = admin`); gracz ją czyta, nie zmienia.
- Jeden limit dla wszystkich graczy. Pieczęć, talon na zwiad i ochrona magazynu dalej są poza nim, a `daily_limit`
  każdej oferty bez zmian.
- Zmiana działa od razu, także w trakcie doby. Obejrzane reklamy i przyznane nagrody zostają; kto przekroczył nową
  liczbę, nie zacznie kolejnej, a reklama w toku zostanie odrzucona przy przyznaniu.

## Rozważane opcje

- **Liczba 1–100 w osobnej tabeli** (wybrana): typ i zakres pilnowane w bazie.
- **Brak limitu albo dowolna liczba**: odrzucone jak w ADR 0149 (nagrody bez górnej granicy, ryzyko ze strony AdMob).
- **`metadata` flagi `ads`**: jsonb bez typu i zakresu; literówka w panelu po cichu zmieniłaby limit.

## Konsekwencje

- Zmiana limitu nie wymaga wydawania gry ani migracji; klient bierze liczbę z `ad_catalog`, a `AdNet.TOTAL_LIMIT`
  to tylko zapas.
- Panel `castle_defender_admin` dostaje pole na tę liczbę; działa po wdrożeniu migracji na dany projekt.

## Dotknięte notatki

- [[Ekonomia i złoto]]: łączny limit ustawia panel.
- [[Model wydania]]: jak wyżej.
