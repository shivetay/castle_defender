# ADR 0075: Drab to ewolucja Wojownika z toporem i wspina się w 70% czasu

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #623

## Kontekst

Epoka IV dostaje lekką jednostkę z notatki [[Jednostki]]: Draba, taniego najemnika z Koszar (A52 Zaciąg drabów),
który „wspina się po drabinach o 30% szybciej”. Topór żelazny robi Kuźnia od #621. Wspinanie trwa dziś 3 s, a obok
żywego Drabiniarza 2 s ([[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]). Koszary mają już cztery lekkie
jednostki (Wojownik z toporem, Oszczepnik, Włócznik, Puklerznik) i inżynierię, więc lista kafelków rośnie.

## Decyzja

- **Ewolucja:** Wojownik z toporem → Drab od A52 (`UnitTypes.EVOLUTIONS`). Ta sama broń i rola, ten sam budynek.
  Topornik zostaje do szkolenia ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]), Drab stoi zaraz za nim.
- **Statystyki z notatki** (TYMCZASOWE): klasa lekka, HP 70, atak 14, zasięg 1, szybkość 4.
- **Koszt** (TYMCZASOWE): 10 żywności + 1 topór żelazny (1 żelazo pośrednio), utrzymanie 1 Ży/h, udźwig 5,
  szkolenie 25 s.
- **Wspinanie ×0,7 zawsze:** czas wspinania Draba to 70% czasu, który miałby bez tej cechy
  (`BattleConfig.CLIMBER_PERCENT`): 3 s → 2,1 s (63 ticki), a obok Drabiniarza 2 s → 1,4 s (42 ticki). Premie się
  składają, rachunek jest całkowity w tickach.
- **Topór:** Drab bije drewniane budynki ×1,5 jak Wojownik z toporem i dostaje premię A1 Hartowane topory
  (`BattleConfig.AXE_UNITS`).
- **Serwer:** migracja `20261204180000_mercenary.sql` zna 32 rodzaje jednostek (epoka IV, A52, Koszary, topór
  w koszcie, udźwig, utrzymanie, czas, siła obrony). Zachowanie w bitwie liczy ten sam kod GDScript, więc wydanie
  dostaje nowy `sim_version`. Boty i fale PvE Draba nie dostają.

## Rozważane opcje

- **Topornik → Drab** (wybrana): ta sama broń i klasa, więc kafelek Draba nie dubluje roli w Koszarach.
- **Bez ewolucji** (osobny kafelek jak Puklerznik): odrzucona. Dwie jednostki z toporem bez związku na liście.
- **Puklerznik → Drab:** odrzucona. Inna broń (miecz i puklerz) i inna rola (dopada strzelców).
- **×0,7 tylko bez Drabiniarza** (lepsza z dwóch premii): odrzucona. Drab z Drabiniarzem nie zyskiwałby nic,
  a składanie premii nagradza wspólny szturm.
- **Bez premii topora:** odrzucona przez właścicielkę. Drab nosi topór, więc dziedziczy jego reguły.

## Konsekwencje

- Serwer potrzebuje migracji przed klientem z #623. Starszy klient działa dalej.
- Koszary mają 13 kafelków. Kolejne ewolucje lekkiej piechoty trzeba pilnować z wytycznymi w #519.
- Opis A1 mówi teraz o wojownikach z toporem i drabach.

## Dotknięte notatki

- [[Jednostki]]: Drab jako następca Wojownika z toporem.
- [[Klasy jednostek i produkcja]]: ewolucja i koszt Draba.
- [[Drzewko technologiczne]]: A52 odblokowuje Draba, A1 działa też na niego.
- [[Otwarte pytania]]: ustalenie z #623 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0075.
