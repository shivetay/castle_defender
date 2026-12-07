# ADR 0113: Sala chwały na serwerze: wpis po 48 h, wykluczenie z top 4 i trofeum zwycięzcy

- **Status:** przyjęty
- **Data:** 2026-12-07
- **Issue:** #825, #876, #877, #878 (epik #45)

## Kontekst

[[ADR/0100-nagroda-top-4-sala-chwaly|ADR 0100]] ustalił Salę chwały, trofeum zwycięzcy, plan nagrody głównej
i przegląd 48 h z wykluczeniem gracza. [[ADR/0112-wladcy-odblokowania-draft-wybor-na-sezon|ADR 0112]] zbudował
ogólny draft (`private.top4_draft`), rozliczany przez `private.season_draft_tick` po `settled_at + 48 h`.
Rodzaj nagrody (`private.season_top_reward`) zostawił stały (`ruler`), a wykluczenie i Salę chwały oddał do #825.

Fakty z kodu:

- `season_results.top_place` przechowuje miejsce w top 4 z rozliczenia sezonu: gracze z minimum udziału i ligą od
  `top_league`, według Elo, przy remisie według wcześniejszej ostatniej zmiany Elo, potem według id.
- Trofeum sezonu to `player_rewards.kind = trophy` z ligą. Na zamku to budynek rodzaju 50 o 9 polach
  (`[id, 50, 1, x, y, 1, 1, sezon, liga]`), sprawdzany wyzwalaczem `check_castle_trophies`.
- Panel admina woła akcje sezonu przez RPC `admin_season_*` z JWT admina, a log zmian to `season_audit`.
- Panel admina zapisuje ustawienia sezonu z listy znanych kluczy.

## Decyzja

**Prace w trzech krokach:** #876 serwer, #877 klient, #878 panel admina. `Closes #825` dopiero w ostatnim.

**Sala chwały**

- `public.hall_of_fame (season, place, player_id, league)`. Wpis powstaje w tej samej chwili co rozliczenie draftu,
  czyli po 48 h i już po wykluczeniach. Wcześniej sezonu w Sali nie ma.
- Brak wiersza to puste miejsce, gdy nikt nie spełnił progu. Usunięcie konta ustawia `player_id` na null, a wpis
  pokazuje się jako „Gracz usunięty”, bez nicku i herbu.
- Nick jest bieżący z `players`, jak w rankingu. Herb pochodzi z ligi gracza w tym sezonie.
- Gra czyta Salę przez Edge Function `ranking` (`{"kind": "hall"}`, RPC `hall_of_fame_list`), bez id graczy.
  W tabeli gracz czyta swój wiersz, admin wszystkie, a pisze tylko serwer.

**Wykluczenie z top 4**

- `season_results.top_excluded`. Admin ustawia je i cofa przez `public.admin_season_top4_exclude` w ostatnim
  rozliczonym sezonie, do `settled_at + 48 h` i przed rozliczeniem draftu (inaczej `review_closed`). Wykluczyć
  można tylko gracza z minimum udziału i ligą od progu (`not_top_candidate`).
- Serwer przelicza wtedy `top_place`: miejsca przesuwają się w górę, a kolejny gracz od progu wchodzi na zwolnione
  miejsce i dostaje list o drafcie (najwyżej raz na sezon). Wykluczony nie bierze udziału w drafcie, także jako
  zastępca. Nagrody lig zostają mu bez zmian.
- Oba kroki trafiają do `season_audit` (`top4_exclude`, `top4_restore`) z adminem jako autorem.

**Trofeum zwycięzcy**

- `player_rewards.kind = top_trophy` z ligą i miejscem (`place`), przyznawany razem z wpisem w Sali chwały.
- Na zamku to trofeum (rodzaj 50) z 10. polem: miejscem (`[id, 50, 1, x, y, 1, 1, sezon, liga, miejsce]`).
  Na sezon nadal stoi najwyżej jedno trofeum, ligowe albo zwycięzcy. Wyzwalacz sprawdza miejsce z kolekcji.

**Rodzaj nagrody głównej**

- Klucz `top_reward` w ustawieniach sezonu, zamrażany przy starcie jak reszta. Na razie dozwolony jest tylko
  `ruler`, a `general` dojdzie z ticketem unikalnych generałów. Klucz jest opcjonalny, bo panel admina zapisuje
  ustawienia bez niego; bez klucza nagrodą są władcy.
- Gra pokazuje rodzaj nagrody otwartego sezonu jako „O co gramy”. Plan na 3 sezony naprzód żyje w vaulcie,
  nie w bazie.

**Bez flagi** z `feature_flags`.

## Rozważane opcje

- **Wpis po 48 h, razem z draftem** (wybrana): gracze nie zobaczą w Sali kogoś, kto potem zostanie wykluczony.
- **Wpis od razu po zamknięciu**: odrzucone, bo wykluczenie podmieniałoby widoczny wpis.
- **Tabela i odczyt przez Edge Function bez id** (wybrana): każdy widzi Salę, a id graczy nie wychodzą do klienta.
- **Nick zamrożony we wpisie**: odrzucone. Historia nie zmieniałaby się przy zmianie nicku, ale kopię trzeba by
  osobno czyścić przy usunięciu konta.
- **Tabela czytelna wprost dla każdego**: odrzucone, bo pokazuje id graczy.
- **Wykluczenie ostateczne, bez cofania**: odrzucone, bo pomyłkę admina da się naprawić tylko przed draftem.
- **Wykluczenie zabiera też nagrody lig**: odrzucone, sprzeczne z ADR 0100.
- **Trofeum zwycięzcy zamiast ligowego**: odrzucone, bo gracz z top 4 straciłby wariant ligowy.
- **Osobna tabela planu nagród**: odrzucone. Plan na 3 sezony to zapowiedź, a wiąże tylko ustawienie zamrożone
  przy starcie.
- **`general` w ustawieniach już teraz**: odrzucone, bo draft nie miałby czego przydzielić.

## Konsekwencje

- Migracja `20261221100000_hall_of_fame.sql`: tabela z RLS, `top_excluded` z wyzwalaczami, `top_trophy`, 10. pole
  trofeum, klucz `top_reward`, Sala chwały i trofeum w `season_draft_tick`, testy pgTAP.
- Edge Function `ranking` dostaje rodzaj `hall`.
- #877: zakładka Sala chwały w ekranie rankingu, „O co gramy”, trofeum zwycięzcy na zamku i wiki.
- #878: w panelu admina top 4 z oznaczonymi parami, wykluczenie i cofnięcie, wybór `top_reward`.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Nagroda top 4 sezonu”.
- [[Serwer]]: Sala chwały i wykluczenie z top 4.
