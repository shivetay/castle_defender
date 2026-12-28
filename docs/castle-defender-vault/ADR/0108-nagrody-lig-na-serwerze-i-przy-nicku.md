# ADR 0108: Nagrody lig na serwerze i przy nicku

- **Status:** przyjęty
- **Data:** 2026-12-07
- **Issue:** #641 (epik #45)

## Kontekst

[[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]] i [[ADR/0098-drabinka-nagrod-lig|ADR 0098]]
ustaliły nagrody kosmetyczne za ligę: herb gracza, odznakę ligi, proporzec na Dworze, „Pioniera”, odznakę top 10 PvE
i tytuł „Złoty”/„Cesarski”. Nie ustaliły, jak je zapisać, kiedy przyznać, co widać, zanim powstanie Skarbiec (#832),
ani jak wyglądają.

Fakty z kodu:

- `private.settle_season` zapisuje `season_results` z ligą po spadku (0 Drewniana..5 Cesarska) i minimum udziału
  (`eligible`) ([[ADR/0106-sezony-na-serwerze|ADR 0106]]).
- Start następnego sezonu zeruje ranking PvE (`season_reset_castles`,
  [[ADR/0107-zerowanie-zamkow-na-start-sezonu|ADR 0107]]).
- Cudze dane (ranking, karta celu, historia obron) przychodzą tylko z RPC wołanych przez Edge Functions z jawną listą pól.
- `PixelUi.crest` rysuje tarczę w kolorze epoki, bez godeł. Flagi na budynkach migają przez indeks w
  `Palette.BUILDING_FLAGS`.

## Decyzja

**Podział:** dwa PR-y w stosie. A to serwer: tabela, przyznawanie, pole w RPC i pgTAP. B to klient: rysunki,
wyświetlanie i Wiki. B odbija od A.

**Dane**

- `public.player_rewards (player_id, season, kind, league, age)`. Rodzaje to `crest`, `league_badge`, `pioneer`,
  `pve_top10` (z epoką) i `title`. Pisze tylko serwer. Gracz czyta swoje wiersze, admin wszystkie. Wiersze kasują się
  z kontem. Kolumny wyboru dojdą w #832.

**Przyznawanie** przy rozliczeniu sezonu, w tej samej transakcji co `season_results`:

- herb i odznaka ligi: każdy z minimum udziału, liga po spadku;
- tytuł: z minimum udziału w Złotej i Cesarskiej;
- „Pionier”: Sezon 1 z minimum udziału (na stałe w kodzie; pierwszy nieanulowany sezon, LEKCJE L35);
- top 10 PvE: w każdej epoce (`players.age`) top 10 punktów PvE (remis: to samo miejsce), punkty > 0, zamek z tego
  sezonu, bez wymogu PvP; zapis przed zerowaniem zamków;
- sezon anulowany nic nie daje.

**Co widać przed Skarbcem** (`showcase`)

- Herb, odznaka ligi i proporzec na Dworze: z ostatniego rozliczonego sezonu, w którym gracz miał minimum udziału.
- Tytuł: tylko z ostatniego rozliczonego sezonu, czyli od rozliczenia sezonu N do rozliczenia N+1, także w przerwie.
- „Pionier” i top 10 PvE są zapisane, ale pokazują się dopiero po wyborze w #832.
- Pole `showcase` dostają ranking PvP i PvE, karta celu (także Odwetu) i historia obron. `public.my_showcase()` daje
  własne (panel władcy, własny Dwór). Edge Functions przepuszczają tylko znane klucze z ligą 0–5 i sezonem ≥ 1.

**Wygląd** (makieta przed kodem PR B)

- Herb: ramka w kolorze epoki, pole w kolorze sezonu, godło według ligi (gładki, pas, krzyż, szachownica, korona,
  orzeł). Kolory sezonów to `Palette.SEASON_CRESTS`: 6 kolorów cyklicznie, Sezon 1 czerwień. Bez herbu tarcza jak dziś.
- Kolory lig (`Palette.LEAGUES`): drewno, kamień, ciemne żelazo, stal z niebieskim, złoto, purpura.
- Odznaka 7×7 px przy nicku, bez celu dotyku.
- Tytuł to słowo w kolorze ligi przed nickiem. Gdy wiersz się nie mieści, tytuł znika, a nick zostaje.
- Proporzec ligi to dodatkowa flaga na Dworze w każdej epoce i na każdym poziomie. Miga jak inne flagi. Widzi ją
  atakujący.
- Miejsca: ranking PvP i PvE, karta celu, raport obrony, panel władcy. HUD należy do #640, Sala chwały do #825.

**Offline:** klient trzyma kopię własnego `showcase` w pliku ustawień, nie w zapisie zamku, bo ten zeruje się
z sezonem. Prawdą jest serwer.

Bez flagi funkcji (sezon istnieje dopiero, gdy admin go utworzy) i bez wpływu na symulację.

## Rozważane opcje

- **Jedna tabela z rodzajem** (wybrana): jedno miejsce na kolekcję dla Skarbca. **Tabela na każdy rodzaj**: odrzucone,
  bo pięć tabel z tymi samymi politykami.
- **Pole `showcase` w istniejących RPC** (wybrane): jedno zapytanie na ekran. **Osobne RPC po id graczy**: odrzucone,
  bo ranking i historia obron celowo nie zwracają cudzych id.
- **Automatycznie ostatni sezon do #832** (wybrane). **Bez pokazu do #832**: odrzucone, bo nagroda byłaby niewidoczna.
- **Top 10 PvE tylko z minimum PvP**: odrzucone, to nagroda za PvE.
- **Tytuł tylko w trwającym sezonie N+1**: odrzucone, bo w przerwie zniknąłby od razu po zdobyciu.

## Konsekwencje

- Nowe dane gracza: kolekcja nagród (sezon, rodzaj, liga albo epoka). Kasuje się z kontem.
- Zmienione zwracane kolumny `pvp_ranking`, `pve_ranking`, `match_targets`, `revenge_card`, `defense_history`
  (drop + create). Stary klient pole ignoruje.
- #832 dodaje wybór i zmienia `private.player_showcase`, a #822 dodaje trofea do tej samej tabeli.

## Dotknięte notatki

- [[Backend PvP]]: nagrody za ligę przy rozliczeniu i pole `showcase`.
- [[Roadmapa do 1.0]]: zakres nagród za ligę w kodzie.
- [[Otwarte pytania]]: co widać przed Skarbcem, top 10 PvE bez PvP, czas tytułu.
