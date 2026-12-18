# ADR 0112: Władcy na serwerze: odblokowania, draft na preferencjach i wybór na sezon

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]] (płatnego władcę wybiera się przy każdym nowym zamku, także po „Zacznij od nowa”)
- **Data:** 2026-12-07
- **Issue:** #816, #870 (epik #45)

## Kontekst

[[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]], [[ADR/0099-progi-sezonu|ADR 0099]] i
[[ADR/0100-nagroda-top-4-sala-chwaly|ADR 0100]] ustaliły, kto dostaje władców: top 4 od Złotej w drafcie,
wydanie 48 h po zamknięciu sezonu. Otwarte zostało, jak i kiedy top 4 wybiera, gdzie serwer trzyma
odblokowania i wybór oraz jak pilnuje zapisu zamku.

Fakty z kodu:

- Władca jest w zapisie zamku jako `data.profile.ruler`. Ranking, wyszukiwarka celów i Odwet czytają go
  z JSON-a. Klient zna tylko Kasztelana, a nieznany identyfikator wyświetla jako Kasztelana.
- `season_results.top_place` przechowuje miejsce w top 4 (od Złotej, z minimum udziału) z rozliczenia sezonu.
- `admin_season_create` zakłada nowy sezon najwcześniej 7 dni po końcu poprzedniego, więc 48 h na draft zawsze
  mija przed startem kolejnego sezonu.
- `season_tick` nic nie robi, gdy żaden sezon nie jest otwarty, czyli w przerwie przed założeniem kolejnego.
- Zapis zamku z nowym `revision` (podbija go wyzwalacz) wywołuje u klienta konflikt, więc serwer nie powinien
  zmieniać zamku gracza poza zerowaniem sezonu.
- Poczta ma tytuł do 24 znaków i treść do 240, bez rodzaju listu.

## Decyzja

**Prace w trzech krokach** (#870 serwer, #871 klient, #872 perki w symulacji). `Closes #816` dopiero w ostatnim.

**Dane**

- `public.player_rulers (player_id, ruler, season, place, unlocked_at)` to trwałe odblokowania z draftu.
  Zerowanie sezonu ich nie dotyka, a usunięcie konta je kasuje.
- `public.season_rulers (player_id, season, ruler, chosen_at)` to wybór władcy na sezon, jeden na sezon.
- `public.season_draft_prefs (player_id, season, kind, prefs)` to kolejność wariantów ustawiona przez gracza
  w drafcie.
- Gracz czyta swoje wiersze, admin czyta wszystkie. Nikt z klienta nie pisze. Zapisuje tylko serwer, przez
  Edge Function `rulers` (service_role).

**Draft równoległy na preferencjach**

- Po rozliczeniu sezonu serwer wysyła list „Draft władców” do graczy z `top_place`. Przez 48 h od `settled_at`
  każdy z nich może ustawić kolejność władców.
- Po 48 h serwer rozlicza draft (`private.season_draft_tick`, pg_cron co minutę, niezależnie od `season_tick`).
  Kolejność jest taka: `top_place`, potem pozostali z minimum udziału i ligą od progu (`top_league`), według Elo,
  a przy remisie według id. Każdy dostaje pierwszy wolny wariant ze swojej listy. Bez listy dostaje pierwszy wolny
  w stałej kolejności: Wojewoda, Starosta, Komes, Wódz.
- Gracz, który ma już wszystkie wolne warianty, odpada, a wariant przechodzi na kolejne miejsce z progiem
  (ADR 0100). Wariantów nie przyznaje się ponad ich liczbę. Bez graczy z progiem zostają nieprzyznane (ADR 0099).
- Mechanizm jest ogólny: `private.top4_draft(sezon, rodzaj, warianty)` zwraca przydział, a rodzaj `ruler` zapisuje
  go do `player_rulers`. Rodzaj nagrody sezonu podaje `private.season_top_reward(sezon)`. Na razie zawsze
  zwraca `ruler`, a plan nagród i wykluczenie gracza w ciągu 48 h dokłada #825.
- Zwycięzca dostaje list „Nowy władca” z nazwą władcy.

**Wybór na sezon**

- Władcę z draftu wybiera się od kolejnego sezonu: liczy się tylko odblokowanie sprzed `starts_at` sezonu.
- Gracz wybiera raz na sezon, w trwającym sezonie, i nie zmienia wyboru do końca. Kasztelan jest zawsze dostępny,
  a bez wyboru gracz gra Kasztelanem.
- Zapis zamku przez gracza z `profile.ruler` równym jednemu z władców sezonowych innemu niż jego wybór na sezon
  zamku (`players.castle_season`) kończy się odmową `ruler_locked`. Kasztelan i starsze, nieznane identyfikatory
  przechodzą jak dotąd, bo klient i serwer traktują je jak Kasztelana bez perka.
- Perk w symulacji serwer bierze z `season_rulers` (`private.player_ruler`, #872), nie z JSON-a.
- Serwer nie zmienia zamku przy wyborze. Klient po udanym wyborze sam zapisuje `profile.ruler` (#871).
  Ranking i wyszukiwarka czytają dalej JSON. Wyzwalacz gwarantuje, że nie pokażą władcy spoza wyboru.
  Do pierwszego zapisu po wyborze mogą pokazywać Kasztelana.

**Admin**

- `public.admin_ruler_choices(sezon)` zwraca liczbę wyborów każdego władcy w sezonie, bez graczy.

## Rozważane opcje

- **Draft równoległy na preferencjach** (wybrana): nikt na nikogo nie czeka i draft kończy się zawsze po 48 h.
- **Draft kolejny z czasem na wybór**: odrzucone. Trwa do 4 razy dłużej i staje, gdy ktoś nie wchodzi do gry.
- **Nowy władca od razu, wybór blokowany przy pierwszym ataku**: odrzucone przez właścicielkę na rzecz prostszego
  wariantu. Przy przerwie co najmniej 7 dni i tak nie ma to znaczenia.
- **Ranking i wyszukiwarka czytają władcę z `season_rulers`**: odrzucone w tym kroku. Wymaga przepisania 6 funkcji,
  a wyzwalacz `ruler_locked` już nie pozwala pokazać władcy spoza wyboru.
- **Serwer wpisuje władcę do zamku przy wyborze**: odrzucone, bo podbija `revision` i u klienta wywołuje konflikt
  zapisu.
- **Rodzaj nagrody top 4 w ustawieniach sezonu już teraz**: odłożone do #825, które dodaje plan nagród.

## Konsekwencje

- Nowa migracja z 3 tabelami (RLS, odczyt własnych i admina, pisze tylko serwer), wyzwalaczem `ruler_locked`,
  draftem i zadaniem pg_cron, testy pgTAP oraz Edge Function `rulers` (stan, wybór, preferencje).
- #871: klient pokazuje władców, wybór na ekranie „Nowy sezon” i okno kolejności w drafcie.
- #872: perk z `private.player_ruler` w symulacji i sprawdzeniach gospodarki.
- #825: rodzaj nagrody z planu sezonu i wykluczenie gracza przed rozliczeniem draftu.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Władcy z perkiem wrodzonym (sezony)”.
- [[Otwarte pytania]]: sposób i termin draftu ustalone.
