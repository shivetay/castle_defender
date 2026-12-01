# ADR 0051: Obronę do ataku zapisuje serwer razem z zamkiem

- **Status:** przyjęty
- **Data:** 2026-12-01
- **Issue:** brak (błąd `defense_invalid` w logach Supabase z 1.12.2026)

## Kontekst

[[ADR/0020-uklad-obrony-tylko-z-zamku|ADR 0020]] wymaga, by `defense_layouts.data` było równe `castles.data.defense`,
a `begin_attack` odrzuca rozjechany układ kodem `defense_invalid`. Klient wysyła zamek i obronę dwoma żądaniami po
kolei (`SupabaseClient`: PATCH `castles`, po odpowiedzi PATCH `defense_layouts`). Przy zejściu gry do tła
(`main.gd`, `NOTIFICATION_APPLICATION_PAUSED` → `net.flush()`) zamek zdąży dojść, a Android usypia albo zabija
aplikację przed drugim żądaniem.

1.12.2026 w logach `castle_defender` było 9 odrzuceń `defense_invalid` w ciągu 50 minut. Obrońca zapisał zamek
(rewizja 87) bez zapisu obrony i zamknął grę. Przez prawie dwie godziny, aż do ponownego otwarcia gry, nie był celem
ataku. Trafia to dokładnie w chwilę, gdy gracz jest celem: po wyjściu z gry.

## Decyzja

1. Po każdym zapisie `castles.data` (INSERT i UPDATE) wyzwalacz `castles_sync_defense_layout` (AFTER,
   `private.sync_defense_layout`, security definer) ustawia w tej samej transakcji `defense_layouts.data` na
   `castles.data -> 'defense'` (brak obrony to `{}`) i `save_version` zamku. Brakujący wiersz zakłada. Gdy obrona się
   nie zmieniła, wiersz zostaje bez nowej rewizji.
2. Zasady z ADR 0020 zostają: źródłem prawdy jest zamek, kształt sprawdza `castles_check_defense` (BEFORE), więc
   wyzwalacz kopiuje tylko obronę, która przeszła reguły. `defense_layouts_check_castle` dalej odrzuca zapis gracza
   inny niż obrona z zamku, a `begin_attack` dalej sprawdza równość.
3. Drugie żądanie klienta zostaje (stare APK). Wysyła tę samą obronę, więc przechodzi. Klienta nie zmieniamy.
4. Migracja raz wyrównuje rozjechane i brakujące wiersze.

## Rozważane opcje

- **Wyzwalacz na `castles`** (wybrana): naprawia też stare APK, bo nie wymaga zmiany klienta. Jeden zapis zamku to
  spójny zamek i obrona. Zwiad, siła celu i dobór dalej czytają `defense_layouts`.
- **Jedno RPC na zamek i obronę**: odrzucone. Wymaga nowego APK, a stare wersje dalej gubiłyby obronę.
- **`begin_attack` bierze obronę z `castles.data`**: odrzucone z tych samych powodów co w ADR 0020 (zwiad, siła celu
  i dobór czytają `defense_layouts`).
- **Klient zapisuje obronę przed zamkiem albo czeka z zejściem do tła**: odrzucone. Kolejność nie pomaga, bo
  `defense_mismatch` wymaga zamku już na serwerze, a Android nie gwarantuje czasu w tle.

## Konsekwencje

- Obrońca, który zamknie grę zaraz po zmianie obrony, nadal jest celem, z nową obroną.
- Konsekwencja ADR 0020 „obrońca, którego zapis obrony nie doszedł, chwilowo nie jest celem” przestaje dotyczyć
  uczciwych klientów. `defense_invalid` zostaje jako ochrona przed układem spoza zamku.
- Każdy zapis zamku ze zmianą obrony zapisuje też wiersz `defense_layouts`. Drugie żądanie klienta podbija jego
  rewizję jeszcze raz, ale nikt jej nie czyta.
- Testy pgTAP, które same zakładają wiersz obrony po zamku, robią to teraz upsertem.
- Nowych danych o graczu nie ma.

## Dotknięte notatki

- [[Backend PvP]]: obronę do ataku zapisuje serwer razem z zamkiem.
- [[Otwarte pytania]]: wpis w „Ustalone”.
