# ADR 0085: Tablica przy Dworze i Wieści z heroldem

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #707 (ustalenia w komentarzu „Ustalenia” w #707), dalej #761

## Kontekst

Właścicielka chce mieć w zamku budynek, który pokazuje graczom informacje o grze, a nowość sygnalizuje
heroldem przy budynku. Gra nie ma żadnego ekranu „co nowego”: `CHANGELOG.md` powstaje z tytułów PR-ów i jest
pisany dla deweloperów, a tekst dla graczy opisuje #450. Poczta władcy ([[ADR/0025-poczta-wladcy|ADR 0025]]) jest
kanałem z nagrodami i działa tylko online. Targ ([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]]) to gotowy
wzorzec budynku startowego: stoi od startu przy Dworze, jest jeden, nie ma poziomów, nie da się go rozebrać ani
przenieść, a w bitwie jest przeszkodą. Klient nie jest zaufany ([[Serwer]]), a serwer sprawdza zabudowę zamku
w `private.castle_buildings_problem`.

## Decyzja

1. **Tablica** to budynek 2×2 (`BuildingTypes.Kind.NOTICE_BOARD` = 45, na końcu rodzajów, więc numery starych
   zapisów się nie zmieniają). Stoi od startu, jest jedna na zamek, nie ma poziomów (zawsze poziom 1), kosztu ani
   czasu budowy. Nie da się jej rozebrać ani przenieść, a w panelu budowy jej nie ma. Nazwa we wszystkich epokach
   to „Tablica”. Nie ma flagi z panelu admina.
2. **Miejsce:** nowa gra stawia Tablicę po Targu na najbliższym wolnym 2×2 przy Dworze, z kratką odstępu, w stałej
   kolejności (`BuildGrid.notice_board_spot`), więc ten sam zamek dostaje zawsze to samo miejsce. Stary zapis
   dostaje ją tak samo przy wczytaniu. Bez miejsca HUD mówi „Zrób miejsce 2×2 na Tablicę”, a Tablica staje sama
   po rozbiórce albo anulowaniu budowy.
3. **Bitwa:** Tablica jest **przeszkodą**, tak jak Targ (`BuildingTypes.is_obstacle`). Blokuje drogę, nie jest
   celem, nie ma wytrzymałości i nie wchodzi do hasha stanu bitwy. Zmienia drogę atakujących, więc wydanie
   dostaje nowy `sim_version` i nowy pack weryfikatora ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).
4. **Serwer:** zapis z Tablicą na poziomie innym niż 1 albo z dwiema Tablicami jest odrzucany (`bad_building`).
   Wyzwalacz `castles_check_market` pilnuje także Tablicy: przeniesiona albo usunięta Tablica daje
   `notice_board_moved` (HTTP 422), bo niezniszczalna przeszkoda w dowolnym miejscu byłaby murem za darmo.
   Rodzaje startu to `START_KINDS = (5, 21, 23, 33, 45)`, więc „Zacznij od nowa” stawia Tablicę od nowa.
   Koszt i czas budowy (`private.build_cost`, `private.build_time_ms`) to 0, bo rodzaj 45 jest spoza tablic.
5. **Dotknięcie Tablicy** otwiera od razu modal (`NewsPanel`), bez karty budynku. Modal ma ramkę epoki i rząd
   zakładek; na razie jedna zakładka: **Wieści**. Tablica **nie otwiera poczty**: poczta zostaje przy portrecie
   i w panelu władcy (ADR 0025 bez zmian).
6. **Wieści:** lista wpisów, najnowszy na górze, wiersz to tytuł i data. Dotknięcie wpisu pokazuje treść, lista
   się przewija, Wróć zamyka modal. Tytuł ma najwyżej 24 znaki, treść najwyżej 240 (jak poczta).
7. **Źródło Wieści na teraz:** wpisy w kodzie gry (`NewsBoard.ENTRIES`: id, data, tytuł, treść), dopisywane przy
   wydaniu z notki dla graczy (#450). Gra czyta je przez parser danych (`NewsBoard.parse`), żeby źródło dało się
   podmienić. **Docelowo Wieści pisze się w panelu admina** (#761).
8. **Herold:** postać w warstwie „Życie zamku” (`AmbientView`), a nie w teksturze budynku. Stoi przy Tablicy
   i czyta zwój (dwie klatki), gdy jest wieść o id wyższym niż ostatnio obejrzane. Otwarcie zakładki Wieści
   zapisuje najwyższe id i herold znika. W bitwie herolda nie ma. Obejrzane id leży w `user://news.json`,
   osobno od zapisu zamku: nie jedzie na serwer i „Zacznij od nowa” go nie kasuje.

## Rozważane opcje

- **Tablica stawiana sama przy Dworze** (wybrana przez właścicielkę): jak Targ, bez kosztu i decyzji gracza.
- **Tablica z panelu budowy za surowce, jedna na zamek**: odrzucona; to punkt informacji, nie inwestycja.
- **Zakładka z pocztą na Tablicy**: odrzucona przez właścicielkę; Tablica to Wieści, poczta zostaje u władcy.
- **Herold od nowej poczty**: odrzucony razem z pocztą na Tablicy.
- **Wieści z Supabase od razu**: odłożone do #761 (migracja z RLS, odczyt dla graczy, formularz w panelu admina).
- **Herold wpieczony w teksturę Tablicy**: odrzucony; każda zmiana stanu przebudowywałaby teksturę w cache.
- **Obejrzane id w zapisie zamku**: odrzucone; zapis zamku idzie na serwer i jest sprawdzany, a obejrzane
  Wieści to stan tego telefonu.
- **Tablica jako zwykły budynek z wytrzymałością**: odrzucona; tani cel w bitwie zmieniałby balans gwiazdek.

## Konsekwencje

- Każdy zamek ma o jedną przeszkodę 2×2 więcej, więc wyniki bitew na zamkach z Tablicą różnią się od tych sprzed
  zmiany. Bitwa jest dalej deterministyczna (ten sam seed, ta sama Tablica).
- Serwer nie zna terenu, więc pierwszego miejsca Tablicy nie sprawdza (stawia je gra deterministycznie), tak jak
  przy Targu.
- Starszy klient nie zna rodzaju 45 i pomija go przy wczytaniu zamku z serwera; jego zapis bez Tablicy serwer
  odrzuci (`notice_board_moved`). Po wydaniu trzeba podnieść minimalną wersję klienta ([[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]]).
- Migrację wgrywa się przed wydaniem klienta z #707, tylko za zgodą właścicielki.
- Dane gracza: nowych danych na serwerze nie ma. W telefonie dochodzi `user://news.json` z jedną liczbą.
- Nowa wieść wymaga na razie wydania; #761 przenosi Wieści do panelu admina.

## Dotknięte notatki

- [[Budynki/Gospodarka|Gospodarka]]: wiersz Tablica (od epoki I, stoi od startu, Wieści z heroldem).
- [[Władca i generałowie]]: w „Poczta władcy” dopisek, że Tablica poczty nie otwiera.
