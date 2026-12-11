# ADR 0135: Muszkieter to strzelec epoki V z Placu łuczniczego i następca Hakownika, salwy przyjdą osobno, a muszkiet jest nowym towarem Puszkarza

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #963

## Kontekst

Notatka [[Jednostki]] podaje Muszkietera epoki V: strzelcy, HP 55, atak 30, zasięg 6, szybkość 2, „salwy, dobra obrona
drogi krytej”, A15 Muszkiet (wymaga A13), budynek Arsenał. Arsenału w grze nie ma. Strzelców szkoli Plac łuczniczy,
gdzie stoi łańcuch Kusznik → Hakownik. Salwa istnieje tylko jako pierwszy strzał Hajduka
([[ADR/0131-hajduk-salwa-potem-szabla|ADR 0131]]), a salwa całego oddziału byłaby nową mechaniką bitwy. Puszkarz robi
hakownice od epoki IV.

## Decyzja

- **Ewolucja na Placu łuczniczym:** Hakownik → Muszkieter od A15 (`UnitTypes.EVOLUTIONS`), więc Kusznik → Hakownik →
  Muszkieter. Hakownik zostaje do szkolenia ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]), Muszkieter
  stoi zaraz za nim. Zamiast Arsenału Plac łuczniczy.
- **Statystyki z notatki** (TYMCZASOWE): klasa strzelecka, epoka V, HP 55, atak 30, zasięg 6, szybkość 2. Wolne
  przeładowanie i pocisk jak Hakownik (`BattleConfig.SLOW_RELOAD_UNITS`, bełt w efektach).
- **Bez salw na razie:** salwa oddziału to osobny ticket (#1001). Muszkieter nie jest w `BattleConfig.VOLLEY_UNITS`.
- **A15 Muszkiet:** gałąź Atak, epoka V, wymaga A13; koszt i czas ze wzoru drzewka
  ([[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]]).
- **Nowy towar od poziomu 21 (V.1):** muszkiet (`MUSKET` = 40) z Puszkarza z 3 żelaza i 1 drewna, 18–22 na godzinę na
  V.1–V.5, bez złota ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]). Towar i przepis stoją na końcu list, bo
  zapis indeksuje je pozycją. TYMCZASOWE.
- **Koszt** (TYMCZASOWE): 24 żywności, muszkiet, 15 kul i 3 prochu (skala armii jak Hakownik). Utrzymanie 1 Ży/h,
  udźwig 5, szkolenie 80 s (liczba dobrana w implementacji, jak Gwardzista), ludzie na miejsce jak strzelcy.
- **Rysunek:** ikona jednostki z kapeluszem z fioletowym piórem nad muszkietem i ikona muszkietu w zbrojowni, z fioletem
  epoki V (`Palette.AGE_V_ACCENT`).
- **Serwer:** migracja `20270114100000_musketeer.sql` zna 42 rodzaje jednostek (epoka V, A15, Plac łuczniczy, towary,
  udźwig, utrzymanie, czas, siła obrony 20, w garnizonie 21), 41 towarów (przepisy, wejścia, zapas, plan, bilans,
  drewno muszkietu w zużyciu surowców) oraz A15 w `private.tech_tree` i `private.research_tech`. Zapis starszego klienta
  z 40 towarami dalej przechodzi. Muszkieter strzela w symulacji, więc wydanie dostaje nowy `sim_version`.

## Rozważane opcje

- **Następca Hakownika na Placu łuczniczym** (wybrana): bez nowego budynku, łańcuch strzelców z bronią palną w jednym miejscu.
- **Arsenał z notatki:** odrzucony na teraz. Nowy budynek tylko dla jednej jednostki; wraca, gdy przyjdą inne jednostki Arsenału.
- **Salwa od razu:** odrzucona w tym tickecie. Nowa mechanika bitwy, osobny ticket #1001.
- **Muszkiet z hakownicy:** odrzucony. Epoka V potrzebuje własnego popytu na żelazo (Odlewnia, #960), a jednostka dostaje
  własny towar jak Gwardzista ([[ADR/0134-gwardzista-z-partyzana-nastepca-pikiniera|ADR 0134]]).

## Konsekwencje

- Serwer potrzebuje migracji przed klientem z #963: nowy klient zapisuje 41 towarów i może badać A15, a serwer bez
  migracji odrzuci zapis (`bad_goods`). Starszy klient nie zna jednostki 41, towaru 40 ani A15, więc
  jego zapisy przechodzą.
- Udźwig 5 jak Hakownik (decyzja właścicielki). Utrzymanie 1 odbiega od Hakownika (3); do sprawdzenia w balansie epoki V.
- #1001 doda salwę Muszkieterowi i zmieni opis „salwy” w notatce na zgodny z grą.

## Dotknięte notatki

- [[Jednostki]]: Muszkieter w grze, następca Hakownika, Plac łuczniczy.
- [[Klasy jednostek i produkcja]]: muszkiet z Puszkarza od V.1.
- [[Drzewko technologiczne]]: A15 odblokowuje Muszkietera.
- [[ADR/README|ADR]]: wiersz 0135.
