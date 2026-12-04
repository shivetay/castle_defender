# ADR 0081: Działa obrońcy w Basztach artyleryjskich

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #629 (część #110)

## Kontekst

Baszta okrągła od poziomu 16 to Baszta artyleryjska (#614), która z O11 Otwory strzelnicze ma w bitwie jedno miejsce
na działo (`Battle.gun_slots`), ale działo nie strzelało. Pre-mortem z [[ADR/0076-tabela-obrazen-kul|ADR 0076]]
i [[ADR/0078-dziala-epoki-iv|ADR 0078]]: działa atakującego (Taraśnica, Kolubryna, Bombarda) unieważniają obronę, więc
działa obrońcy wchodzą w tej samej wersji. Tabela materiałów z ADR 0076 dotyczy budynków, a atakujący ma tylko
jednostki. Ustalenia z grillowania są w komentarzu w #629.

## Decyzja

- **Kiedy strzela:** Baszta okrągła od poziomu 16 z O11 obrońcy (`gun_slots`, jedno miejsce), tylko gdy obrońca ma
  żywą Prochownię (`BattleConfig.TOWER_GUN_SUPPLY_KINDS`). Prochu nie zużywa. Zburzona Prochownia ucisza działa.
- **Obok strzał:** baszta dalej strzela strzałami jak Baszta okrągła; działo ma osobne przeładowanie
  (`Structure.gun_cooldown`).
- **Cel:** najbliższa machina atakującego w zasięgu (`TOWER_GUN_PRIORITY`: artyleria I–IV, Taran, Kot, Wieża
  oblężnicza, Wóz bojowy), a bez niej najbliższy atakujący. Jadący w Wieży oblężniczej są nie do trafienia. Osłona
  (#106) przejmuje kulę jak strzałę wieży. Priorytet celów z ustawień obrony działa nie dotyczy.
- **Liczby (TYMCZASOWE):** kula 40 obrażeń z rozrzutem 90–110%, zasięg 10 kratek od środka baszty (bez premii Kopca),
  przeładowanie 5 s. Inni atakujący na kwadracie 3×3 wokół kratki celu dostają 50% (`AREA_UNIT_PERCENT`).
- **Osłony:** Kot i Wóz bojowy osłaniają przed kulą tak jak przed strzałą (`mantlet_damage`).
- **Efekt:** zdarzenie `SHOT` ze strzelcem `Battle.FX_GUN`, rysowane jako kula z dymem i pyłem (`Missile.BALL`).
- **Serwer:** bez migracji. O11 jest już w katalogu serwera, a bitwę liczy ten sam kod w weryfikatorze, więc wydanie
  potrzebuje nowego `sim_version` (podbija je wersja projektu). Bez flagi w panelu admina.

## Rozważane opcje

- **Machiny najpierw** (wybrane): kontrbateria odpowiada na pre-mortem z ADR 0076.
- **Najbliższy wróg z priorytetem z ustawień obrony**: odrzucone, bo działa nie odpowiadałyby na działa atakującego.
- **Tylko machiny**: odrzucone, bo bez machin działo stałoby bezczynnie.
- **Liczby jak Taraśnica (30/9/3 s) albo Kolubryna (45/13/5 s) bez obszaru**: odrzucone na rzecz 40/10/5 s z obszarem
  3×3: dalej niż Taraśnica i Bombarda, krócej niż Kolubryna, więc Kolubryna wciąż może bić basztę spoza zasięgu.
- **Bez warunku Prochowni** albo **działo zamiast strzał**: odrzucone (decyzja właścicielki): działo potrzebuje
  zaplecza prochowego, a baszta nie traci łuczników.

## Konsekwencje

- Prochownia staje się celem wartym ataku: jej zburzenie ucisza wszystkie działa (i wybucha, ADR 0077).
- Liczby są TYMCZASOWE. Zmiana po pierwszych powtórkach wymaga nowego `sim_version`.
- Testy: `tests/test_tower_guns.gd` (warunki strzału, cel, obrażenia i obszar, osłony, przeładowanie, determinizm).

## Dotknięte notatki

- [[Budynki/Obrona]]: Baszta artyleryjska strzela z działa.
- [[Drzewko technologiczne]]: efekt O11.
- [[Balans]]: liczby działa w baszcie.
- [[ADR/README|ADR]]: wiersz 0081.
