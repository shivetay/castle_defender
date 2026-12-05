# ADR 0101: Powroźnik i lina, pierwszy towar epoki II

- **Status:** przyjęty
- **Data:** 2026-12-05
- **Issue:** #819

## Kontekst

Epoka II nie miała własnego towaru: wszystkie przepisy w `GoodsConfig.RECIPES` działały od poziomu 1, a jedyny próg (łuk refleksyjny od poziomu 3) leży w epoce I. Epoki I–II nie zużywają metalu ([[Klasy jednostek i produkcja]]). Len z Pola lnu szedł tylko na cięciwy i przeszywanice, a Perriera (A36, epoka II), machina naciągowa ciągnięta linami, nie kosztowała żadnego towaru. Temat epoki II to „konnica, taran” ([[Epoki]]).

## Decyzja

- Nowy wytwórca **Powroźnik** (`BuildingTypes.Kind.ROPEMAKER`, wytwórca `"ropemaker"`), budynek epoki II: stawia się od poziomu 6 (II.1, [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]]).
- Technologia **G29 Powroźnictwo**: gałąź Gospodarka, epoka II, wymaga G20 Uprawa lnu, koszt ze wspólnej krzywej.
- Nowy towar **Lina** w zbrojowni. Przepis: **3 lnu → 1 lina**, 2 cykle na godzinę na poziomie 1, czyli 8–15 lin na godzinę na II.1–II.5. Bez złota ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]).
- Budowa: koszt bazowy 80 drewna i 20 żywności, 40 s (jak Cięciwiarz), płacony od poziomu 6, czyli II.1 = 680 drewna i 170 żywności.
- Linę zużywają przy rekrutacji **Perriera (2 liny)** i **Taran (1 lina obok 2 mokrych skór)**. Drabiniarz bez zmian.
- Serwer liczy przepis (górna granica produkcji) i zużycie liny (dolna granica, [[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow|ADR 0035]]). Budynku epoki II nie da się postawić w zamku epoki I ([[ADR/0052-widocznosc-tresci-do-epoki-gracza|ADR 0052]]).
- Wygląd: długa, niska szopa powroźnicza ze zwojem liny, w palecie epoki II ([[ADR/0071-mroczniejsze-budynki-epok-ii-iv|ADR 0071]]).

Wszystkie liczby są TYMCZASOWE.

## Rozważane opcje

- **Osobny budynek Powroźnik** (wybrana): epoka II dostaje własny budynek w łańcuchu produkcji, a Cięciwiarz zostaje przy cięciwach.
- **Przepis Cięciwiarza od poziomu 6**: mniej kodu, ale bez nowego budynku i bez decyzji gracza, czy go stawiać.
- **Odbiorcy**: tylko Perriera (za mało, Taran to główna machina epoki II); Perriera, Taran i Drabiniarz (odrzucone, bo Drabiniarz to tania piechota i nie powinien czekać na nowy budynek).
- **Klej kostny i faszyna**: rozważane jako towar epoki II, odłożone (klej dotyka balansu skóry z #804, faszyna mechaniki fosy).

## Konsekwencje

- Gracz epoki II musi zbadać G29 i postawić Powroźnika, zanim wyszkoli Taran albo Perrierę. Nie ma okresu przejściowego, bo sezony zaczynają zamki od zera ([[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]]).
- Zapis: nowy przepis dopisany na końcu `RECIPES`, więc ułamki cykli starszych przepisów się nie przesuwają.
- Serwer dostaje migrację z przepisem i kosztami oraz testy pgTAP. Wgranie na projekt w chmurze tylko za zgodą właścicielki.
- Poza zakresem: lina dla machin epoki III (Mangonela, Trebusz, Wieża oblężnicza), drugi przepis (ze ścięgien albo łyka), tempo Pola lnu.

## Dotknięte notatki

- [[Klasy jednostek i produkcja]]: Powroźnik w tabeli budynków produkcyjnych.
- [[Drzewko technologiczne]]: G29 Powroźnictwo.
- [[Budynki/Gospodarka]]: Powroźnik, Pole lnu daje też len na liny.
- [[Jednostki]]: Taran i Perriera zużywają linę.
