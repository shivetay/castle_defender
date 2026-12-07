# ADR 0107: Zerowanie zamków na start sezonu

- **Status:** przyjęty
- **Data:** 2026-12-07
- **Issue:** #813 (epik #45)

## Kontekst

[[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]] (pkt 6) ustalił, że start sezonu zeruje zamki,
a seed terenu liczy serwer z numeru sezonu i id gracza. Nie ustalił, jak to zrobić w bazie i w kliencie.

Fakty z kodu:

- `private.reset_castle_rows` ([[ADR/0050-reset-zamku-na-serwerze|ADR 0050]]) usuwa zamek, obronę, łup i armię
  w drodze, zwiad i znaczniki progresji, zeruje `age` i `bots_beaten`, ustawia `castle_reset_at` i trzyma stary seed
  w `reset_map_seed` (strażnik `map_seed_changed`). Odmawia przy ataku w toku albo w weryfikacji, bo łup musi trafić
  w stary zamek.
- `private.season_tick` ([[ADR/0106-sezony-na-serwerze|ADR 0106]]) co minutę przetwarza start sezonu (`begun_at`).
  W przerwie między sezonami PvP działa, więc przy starcie mogą trwać ataki.
- Klient bierze pierwszy grywalny seed z łańcucha `WorldSeed.first_playable(base)`: `base`,
  `next_candidate(base, 1..31)` z `PixelCanvas.hash2`, a gdy żaden nie jest grywalny, 1337. SQL nie wygeneruje
  terenu, więc nie sprawdzi grywalności.
- `CastleSync.decide` na pusty wiersz zamku robi INSERT zamku z telefonu. Po zerowaniu na serwerze strażnicy
  odrzuciliby stary zamek, a gracz by utknął.
- Ranking PvE (`pve_points`, `pve_wins`, `private.pve_awards`), licznik fal Oblężenia (`private.pve_endless_progress`),
  boosty z reklam, bonus budowy ze sklepu, tarcze i paczki w poczcie nie znikają przy resecie z ADR 0050.

## Decyzja

**Kiedy i kogo**

- Start każdego sezonu, także pierwszego, zeruje zamki w `season_tick`, w tej samej transakcji co `begun_at`.
- Nowa kolumna `players.castle_season` mówi, z którego sezonu jest zamek gracza. Pisze ją tylko serwer.
  Gracz z atakiem w toku albo w weryfikacji (warunek jak `attack_in_progress`) zostaje wyzerowany w kolejnym ticku
  po końcu ataku. Pozostali od razu.
- `castle_reset_at` = `begun_at`. Od tej chwili liczy się pokrycie złota, budżet generałów, czas pierwszego zapisu
  i nagrody fal PvE.

**Co znika** (poza tym, co usuwa `reset_castle_rows`)

- Ranking PvE: `pve_points`, `pve_wins`, `private.pve_awards` (punkty za boty można zdobyć od nowa).
- `private.pve_endless_progress`, `public.castle_boosts`, `private.castle_build_bonus`, `public.shields`.
- Nieodebrane paczki w poczcie z nagrodą, wysłane przed `begun_at`, wygasają (`expires_at = begun_at`). Listy bez
  nagrody zostają.

**Co zostaje:** konto, nick, Elo i wyniki sezonów, historia ataków, poczta bez nagród, odznaki, odblokowani władcy,
generałowie i jednostki dziedzictwa (ich tabele dojdą w #641, #816, #817; zerowanie ich nie dotyka).

**Seed**

- `base` = pierwsze 31 bitów `md5(numer sezonu || ':' || id gracza)`, a 0 zamienia się na 1337. Serwer zapisuje go
  w nowej kolumnie `players.season_seed` (`reset_map_seed` zostaje dla „Zacznij od nowa”).
- Gdy `season_seed` jest ustawiony, INSERT zamku przechodzi tylko z seedem z łańcucha `base`:
  `base`, `next_candidate(base, 1..31)` albo 1337 (`map_seed_changed`). `hash2` jest w SQL z zawijaniem 64-bitowym
  jak w GDScript. Zgodność pilnują te same wektory w testach GDScript i pgTAP.
- „Zacznij od nowa” w trakcie sezonu działa jak dotąd: ten sam seed, raz na 10 minut. Reset zamku założonego
  po zerowaniu kasuje `season_seed`, a bez zamku na serwerze łańcuch sezonu zostaje.

**Klient**

- Gdy serwer nie ma zamku, `CastleSync` przed INSERT czyta `castle_season` i `season_seed` z wiersza gracza.
  Gdy `season_seed` jest ustawiony, a numer sezonu różni się od zapisanego na telefonie, synchronizacja stoi,
  a gra dostaje sygnał `season_reset`.
- Gra pokazuje okienko „Sezon N”, a po jego zamknięciu zapisuje `base` jako seed gracza w profilu, kasuje lokalny
  zapis i zakłada nowy zamek z `first_playable(base)`. Komunikat to miejsce na ekran „Nowy sezon” z #640.

## Rozważane opcje

- **Zerowanie per gracz z `castle_season`** (wybrane): jeden zawieszony atak nie blokuje startu sezonu,
  a klient dostaje pewny sygnał, z którego sezonu jest jego zamek.
- **Start sezonu czeka, aż nigdzie nie trwa atak**: odrzucone. Jedna zawieszona weryfikacja blokuje wszystkich.
- **Zerowanie od razu, skutki trwającego ataku przepadają**: odrzucone. Łup trafiłby w nowy zamek albo zniknął.
- **Łańcuch seedów sprawdzany w SQL** (wybrane): oszust może wybrać inny z 33 seedów zamiast pierwszego
  grywalnego, ale nie losuje terenu bez końca.
- **Sprawdzanie grywalności w weryfikatorze Godota**: odrzucone. Za ciężkie jak na tak małą lukę.
- **Paczki w poczcie zostają**: odrzucone. Gracz chomikowałby paczki (do 5000 na surowiec) na start sezonu.
- **Cała logika klienta w #640**: odrzucone. Do czasu #640 nie dałoby się wystartować sezonu.

## Konsekwencje

- `players` ma dwie nowe kolumny serwerowe, `castle_season` i `season_seed` (kasują się z kontem).
- Gracz czekający na zerowanie (atak w toku przy starcie) nie zaczyna ataku i nie jest celem (`season_reset_pending`,
  409 w `start_attack`). Anulowanie sezonu po starcie nie przywraca zamków.
- Gracz po starcie sezonu traci zamek, ranking PvE, boosty, tarczę i nieodebrane paczki. Elo i ligi liczy #639.
- `season_tick` robi więcej w jednej transakcji. Przy dużej liczbie graczy trzeba będzie dzielić zerowanie na partie.
- Skrzynia na nowy sezon (#815) wysyła paczki po `begun_at`, więc nie wygasają.
- Ekran „Nowy sezon” (#640) zastępuje komunikat.

## Dotknięte notatki

- [[Backend PvP]]: zerowanie zamków na start sezonu, `castle_season`, seed z łańcucha.
- [[Serwer]]: reset zamku przez sezon obok „Zacznij od nowa”.
