# ADR 0044: Puklerznik to lekka epoki III z mieczem i na razie drewnianą tarczą

- **Status:** przyjęty
- **Data:** 2026-12-01
- **Issue:** #468

## Kontekst

Epoka III ma mieć jednostkę w każdej z 5 klas ([[Klasy jednostek i produkcja]]), a klasa lekka nie miała żadnej.
Notatka [[Jednostki]] daje Puklerznikowi HP 60, atak 13, zasięg 1, szybkość 4 i koszt „miecz (Kuźnia, żelazo),
puklerz (Wytwórca zbroi skórzanych)”. Miecz robi Kuźnia od #463. Osobnego towaru „puklerz” nie było, a A50
Szermierka z puklerzem stała w drzewku z dopiskiem „efekt wkrótce”. Rolę „×1,5 obrażeń przeciw strzelcom w zwarciu”
klasa lekka ma już w tabeli przewag.

## Decyzja

- **Puklerznik to nowa jednostka** (klasa lekka, epoka III, A50, Koszary). Nikogo nie zastępuje: Topornik rąbie
  bramy, a Włócznik kontruje konnicę. Koszary w epoce III mają Topornika, Oszczepnika, Włócznika i Puklerznika
  (plus Taran i Kopacz).
- **Puklerz na razie drewniany:** Puklerznik zużywa zwykłą Tarczę (`SHIELD`) od Wytwórcy zbroi skórzanych, bez
  nowego towaru. W późniejszej epoce puklerz ma być metalowy, z Kuźni (#534).
- **Bez własnej mechaniki.** Wyróżnia go szybkość 4, najwyższa wśród piechoty, i atak 13. Przewagę nad strzelcami
  daje mu klasa lekka.
- Liczby (TYMCZASOWE): 1 miecz + 1 tarcza + 15 żywności (1 żelazo pośrednio), utrzymanie 1/h, udźwig 5, szkolenie
  30 s na poziomie 1.

## Rozważane opcje

- **Nowy towar „Puklerz” u Wytwórcy:** odrzucony na teraz, bo dokłada towar, ikonę i tabele serwera, a gra nic na nim
  nie zyskuje przed metalowym puklerzem.
- **Puklerz z Kuźni już teraz** i **dwa przepisy obok siebie:** odłożone do #534.
- **Puklerz odbija ciosy (−20% obrażeń wręcz):** odrzucone; jednostkę wyróżnia szybkość.
- **Ewolucja Topornika albo Włócznika w Puklerznika:** odrzucona, obaj mają osobne role.

## Konsekwencje

- Serwer zna 20 rodzajów jednostek (migracja `*_buckler_swordsman.sql`). Bez niej zapis zamku z Puklerznikiem
  odpada, więc migracja musi wejść na projekt przed klientem z #468. Starszy klient działa dalej.
- Miecz i tarcza za Puklerznika wchodzą do dolnej granicy zużycia towarów ([[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow|ADR 0035]]).
  Tarczę zużywają teraz Tarczownik, Drużynnik, Pawężnik i Puklerznik.
- Boty i fale PvE nie dostają Puklerznika w tym tickecie.
- Metalowy puklerz (#534) zmieni koszt Puklerznika w nowej migracji.

## Dotknięte notatki

- [[Jednostki]]: Puklerznik w grze, puklerz na razie z Tarczy.
- [[Klasy jednostek i produkcja]]: koszt Puklerznika.
- [[Drzewko technologiczne]]: A50 odblokowuje Puklerznika.
- [[Otwarte pytania]]: ustalenie z #468 i metalowy puklerz (#534).
- [[ADR/README|ADR]]: wiersz 0044.
