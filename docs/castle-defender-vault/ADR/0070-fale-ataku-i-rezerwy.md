# ADR 0070: Fale ataku i rezerwy ponad limit epoki

- **Status:** przyjęty, pułap 2 fal zmieniony przez [[ADR/0172-cztery-fale-ataku|ADR 0172]], rozkazy rezerw przez [[ADR/0176-rozkazy-kazdej-fali|ADR 0176]]
- **Data:** 2026-12-03
- **Issue:** #691

## Kontekst

Atak ma limit oddziałów epoki (`AttackPlan.MAX_SQUADS_BY_AGE` = 3, 4, 5, 6; oddział to najwyżej
`RecruitmentConfig.SQUAD_SIZE` = 10 jednostek) oraz limit miejsc i utrzymania
([[ADR/0063-gracz-wybiera-sklad-wyprawy|ADR 0063]]). Obrońca wystawia wszystkie oddziały
(`Recruitment.defense_squads`), ograniczone tylko limitem armii z Dworu i Koszar. Wychodzi z tego:

| Epoka | Atak: najwięcej jednostek | Obrona: najwięcej armii | Atak / obrona |
|---|---|---|---|
| I | 30 | ~60 | ~50% |
| II | 40 | ~110 | ~36% |
| III | 50 | ~140 | ~36% |
| IV | 60 | ~165 | ~36% |

Obrońca ma do tego mury, wieże, pułapki, +20% HP garnizonu i premie morale. Ten sam gracz broni się
całą armią, a atakuje jej częścią, a różnica rośnie z epoką, bo limit armii rośnie szybciej niż limit
oddziałów. Bitwa trwa 180 s (`BattleConfig.TIME_LIMIT_S`), a strzały obrońcy się nie zużywają (`set_ammo`).

## Decyzja

- **Cel balansu:** pełna armia atakującego z dobrym planem wygrywa z zamkiem tej samej epoki przy
  podobnych inwestycjach w ok. 40–50%. Przewaga obrony bierze się z umocnień, a nie z liczebności.
  Rezerwy wyrównują liczbę jednostek bez nowych premii.
- **Fale:** gracz układa skład wyprawy w najwyżej 2 falach. Każda fala ma najwyżej limit epoki oddziałów,
  więc razem najwyżej 2× limit epoki (6, 8, 10, 12). Miejsca w armii i utrzymanie dotyczą sumy obu fal.
  Na polu walczy naraz najwyżej limit epoki oddziałów.
- **Wejście rezerwy:** w symulacji fale to jedna kolejka. Gdy oddział z pola zginie w całości albo się
  wycofa (morale poniżej `MORALE_ROUT` albo odwrót z planu), następny oddział z kolejki wchodzi
  w punkcie startu atakującego po 6 s (TYMCZASOWE; najpierw 3 s, zmiana właścicielki 04.12.2026 po pomiarze). Gdy 1. fala ma mniej oddziałów niż limit, rezerwa wchodzi
  od razu na wolne miejsca. Czas bitwy zostaje 180 s.
- **Rozkazy rezerwy:** rezerwa dostaje rozkaz pierwszego oddziału 1. fali tego samego rodzaju jednostek
  (z kratką celu). Gdy takiego nie ma, bierze rozkaz pierwszego oddziału 1. fali tej samej klasy, jeśli
  może go wykonać (`AttackPlan.unit_can`), a w ostateczności `default_manoeuvre`. Rozkaz rusza od razu
  (opóźnienia z 1. fali nie przechodzą). Eskorta trafia do żywego oddziału, a gdy go nie ma, rezerwa
  idzie bez eskorty. Plan ataku dalej ma tylko oddziały 1. fali, a ekran planu pokazuje „Rezerwa: M oddz.”.
- **Ekran Skład wyprawy:** zakładki „Fala 1” i „Fala 2”. Dotknięcie oddziału dodaje go do aktywnej fali
  albo z niej wyjmuje, a oddział może być tylko w jednej fali. Kolejność w fali to kolejność dotknięć.
  Licznik pokazuje oddziały fali względem limitu epoki oraz łączne jednostki i żywność względem limitów.
  Przed kodem powstaje makieta do akceptacji właścicielki.
- **Domyślny skład i zapis:** bez wyboru 1. fala to kolejne oddziały w kolejności zamku do limitu, potem
  tak samo 2. fala, w limitach miejsc i żywności. Zapis `attack.squads` dostaje listę `waves`. Stary
  `chosen` to 1. fala. Oddział, którego gracz jeszcze nie widział, dochodzi na koniec 2. fali, jeśli się mieści.
- **Serwer:** armia idzie na serwer w kolejności wejścia ([rodzaj, liczba]) z polem `front` (liczba
  oddziałów 1. fali). `begin_attack` sprawdza `front` i rozmiar 2. fali względem limitu epoki, pułap
  2× limit epoki oraz sumę względem miejsc i utrzymania. Rezerwy i ich rozkazy serwer wyprowadza
  z kolejności armii i planu, więc klient nie wysyła osobnych rozkazów dla rezerw. Straty przypisuje się
  jak dziś (pierwszy wolny oddział tego rodzaju i tej samej liczby). Z oddziałów o tym samym rodzaju
  i liczbie klient bierze najwcześniejsze.
- **Straty i łup:** rezerwa, która nie weszła do bitwy, nie ma strat. Łup i dobór przeciwnika
  ([[ADR/0004-sila-celu-pvp-przedzial-z-serwera|ADR 0004]]) bez zmian.
- **Obrońca bez zmian:** wystawia całą armię jak dziś.
- Zmiana symulacji podbija `sim_version`. Bez flagi w panelu admina. Pułap fal i 6 s wejścia są TYMCZASOWE
  w `BattleConfig`. PR dołącza pomiar headless: odsetek wygranych na epokę z rezerwami i bez nich.

## Rozważane opcje

- **Rezerwy w falach wybieranych przez gracza** (wybrana): wyrównuje liczbę jednostek, a szerokość frontu
  zostaje ograniczona. Gracz decyduje, kto wchodzi kiedy.
- **Rezerwy w kolejności zamku bez wyboru fal:** odrzucona przez właścicielkę, bo gracz ma ustalać fale.
- **Rozkaz „fala czeka” (wejście 2. fali dopiero po całej 1.):** odrzucona, bo rezerwa ma wchodzić, gdy
  tylko zwolni się miejsce.
- **Limit oddziałów także dla obrońcy:** odrzucona w issue (obrońca bez zmian).
- **Premie jakościowe dla ataku:** nie usuwają przyczyny, czyli różnicy liczebności, i trudniej je wyważyć.
- **Wyższy limit epoki:** ekran planu mieści 8 kafelków, a ADR 0063 zostawił limity bez zmian.
- **Rozkazy planowane dla każdej fali osobno:** poza zakresem #691.

## Konsekwencje

- Nowa wersja symulacji: klient, weryfikator i powtórki liczą rezerwy tak samo, a stare powtórki idą
  starą wersją.
- Migracja `begin_attack` (pole `front`, limity fal) musi trafić na projekt przed klientem z tą wersją.
  Wgrywanie tylko za zgodą właścicielki.
- Zapis gry: `attack.squads.waves`. Stary zapis daje 1. falę z `chosen`.
- Ryzyko dominacji ataku ograniczają pułap 2 fal, wejście z punktu startu, stały czas bitwy, straty rezerw
  i utrzymanie. Liczby koryguje się po pomiarze.
- Trzecia fala i planowanie osobno dla każdej fali to osobne decyzje.
- Doprecyzowanie przy wdrożeniu (#691): rezerwa, która nie weszła na pole, nie unosi łupu (`Battle.carriers`),
  a worker weryfikacji oddaje `fielded`, więc serwer liczy łup tylko z oddziałów, które walczyły. Plan z rozkazem
  dla rezerwy (oddział, eskorta albo „po oddziale” spoza 1. fali) serwer odrzuca. Fale wymagają `sim_version`
  ≥ 1001 (wydanie ≥ 0.10.1). Napis rezerwy na ekranie planu skraca się, gdy kafelków jest dużo
  („Rezerwa: M” w epoce III, „Rez. M” od IV).
- Doprecyzowanie po review PR #722: bez wyniku workera (tryb shadow/off, `end_attack` z łupem telefonu) i przy
  wyniku bez `fielded` serwer liczy capacity łupu ataku z falami najwyżej z limitu epoki oddziałów o największym
  udźwigu, czyli nie więcej niż atak bez rezerw. Łup ponad to przycina, a nie odrzuca, bo oddział wycofany z pola
  żyje, a jego miejsce zajmuje rezerwa.

## Dotknięte notatki

- [[Manewry i zadania]]: fale i rezerwy w ataku, dziedziczenie rozkazów.
- [[Interfejs]]: ekran Skład wyprawy z falami, linijka rezerwy na ekranie planu.
- [[Balans]]: stosunek sił atak/obrona i cel balansu.
- [[Otwarte pytania]]: wpis w „Ustalone”.
