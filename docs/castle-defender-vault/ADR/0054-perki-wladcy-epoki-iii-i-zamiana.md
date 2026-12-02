# ADR 0054: Perki władcy epoki III i zamiana perka zamiast kolejnych miejsc

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #39

## Kontekst

[[ADR/0002-perki-wladcy-z-technologii|ADR 0002]] dał władcy 1 miejsce na perk z technologii: 4 linie po 2 poziomy
(epoki I i II), a pierwsza technologia perkowa wybiera linię na stałe. Notatka [[Władca i generałowie]] i
[[Roadmapa do 1.0]] zapowiadały 2. miejsce na perk w epoce III i 3. w epoce V. Ticket #39 („Perki władcy: 2. miejsce
i nowe perki”) chciał dwóch perków naraz.

Właścicielka zmieniła zakres przy grillowaniu: miejsce zostaje jedno, za to perki rosną z epoką, a w epoce III
technologia pozwala raz wymienić perk na silniejszy, łączący dwie kategorie.

Fakty z kodu:

- W grze są epoki I–III. Złota nie produkuje żaden budynek ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]),
  a nagrody za boty i fale PvE oraz budżet złota liczy serwer.
- W bitwie nie było leczenia: Cyrulik (U13) ma tylko „efekt wkrótce”.
- Serwer liczy perk z `research.done` (`private.castle_ruler_perk`), a opłaty w złocie (zmiana doktryny,
  [[ADR/0047-doktryny-zamku-s5|ADR 0047]]) przyjmuje wyzwalacz z pokryciem w budżecie złota.

## Decyzja

1. Miejsce na perk z technologii zostaje jedno. 2. i 3. miejsce znikają z planu.
2. Każda linia dostaje **poziom 3 w epoce III** (wymaga poziomu 2, dokłada efekt do poziomu 2):

| Linia | Poziom 3 (epoka III) | Efekt |
| --- | --- | --- |
| Zdobywca | A62 Oblegający | Łupieżca i machiny (klasa inżynierii) atakującego +15% HP |
| Gospodarz grodu | O28 Gospodarz grodu III | budynki +20% wytrzymałości (było 15%) |
| Gospodarny | G27 Kupiec | Budowniczy i +10% złota z zamku-bota i z fal PvE (liczy serwer) |
| Ukochany władca | U16 Ukochany władca III | +20 morale załogi (było 15) |

3. **S14 Kancelaria władcy** (epoka III, gałąź Specjalne, wymaga S5 Doktryna, bez ★) kosztuje i trwa **3 razy**
   więcej niż zwykła technologia epoki III (4800 drewna, 3600 kamienia, 2400 żywności, 6 h).
4. S14 odblokowuje dwa **perki zamiany** (epoka III, jeden poziom, koszt zwykłej technologii epoki III):
   - **A63 Wódz-uzdrowiciel**: +10% obrażeń w ataku i co 2 s bitwy każda żywa jednostka atakującego odzyskuje
     1% pełnej wytrzymałości (co najmniej 1), do pełnej;
   - **O29 Pan na zamku**: budynki +15% wytrzymałości i +15 morale załogi.
5. Perk zamiany zastępuje perk z linii **na stałe**. Badania linii zostają, ale nie działają. Po zamianie wszystkie
   linie i drugi perk zamiany są zablokowane, a powrotu nie ma.
6. Zamiana perka z linii kosztuje **500 zł** (doliczane do kosztu badania A63 albo O29). Zamek bez perka z linii
   bierze perk zamiany bez opłaty.
7. Kupiec i doktryna Kupiecka się mnożą: najpierw Kupiec, potem Kupiecka, w dół do całych sztuk (jak Łupieżca
   i Kupiecka w łupie z PvP).
8. Serwer jest źródłem prawdy. Perk liczy z badań (poziom 3 i perk zamiany od epoki III zamku, dwa perki zamiany to
   brak perka), koszt i czas S14 sprawdza w bilansie badań, a opłatę za zamianę przyjmuje wyzwalacz tylko z pokryciem
   500 zł w budżecie złota. Stan zamiany nie maleje, więc usunięcie badań linii z zapisu nie omija opłaty.
9. Bez flagi z panelu admina. Liczby (poziom 3, perki zamiany, mnożnik S14, opłata) są tymczasowe, do [[Balans]].

## Rozważane opcje

- **Poziom 3 linii, S14 i perki zamiany za opłatą** (wybrana): każdy gracz z wybraną linią coś dostaje w epoce III,
  a zamiana daje wybór bez pay-to-win, bo kosztuje drogą technologię i złoto do zdobycia grą.
- **2. miejsce na perk w epoce III** (pierwotny zakres #39): odrzucone przez właścicielkę.
- **2. miejsce kupowane tylko za złoto i drogą technologię**: odrzucone, bo drugi perk bojowy za złoto łamie zasadę
  „złoto nie kupuje zwycięstwa” ([[Ekonomia i złoto]]).
- **Nowe linie zamiast poziomu 3**: odrzucone, bo gracze z wybraną linią nic by nie dostali.
- **Zamiana bez opłaty albo wielokrotna (jak doktryna)**: odrzucone; jedna zamiana za 500 zł, bez przełączania
  perka pod atak i obronę.
- **Charyzma (+10 morale oddziałów ataku) w Ukochanym władcy III**: odrzucone przy grillowaniu na rzecz prostego +20.

## Konsekwencje

- Klient: `TechTree` zna 7 nowych technologii i mnożnik kosztu (`COST_FACTOR`), `Research.cost_of` dolicza opłatę
  za zamianę, `RulerPerks` ma 14 stanów (`SIEGER` … `LORD`), linie po 3 poziomy i perki zamiany (`SWAP_CODES`),
  `Battle` liczy HP machin z Oblegającym i leczenie Wodza-uzdrowiciela, a panel władcy ma wiersz zamiany. Panel
  badań ma 12 kolumn kafelków (Atak ma 35 technologii).
- Serwer (migracja `20261202150000_ruler_perks_age_three.sql`): drzewko, koszt i czas S14, `castle_ruler_perk`
  z 3 poziomami i perkami zamiany, Gospodarny na poziomie 3 w produkcji, Łupieżca na poziomie 3 w łupie, Kupiec
  w `end_attack`, `attack_loot` i `end_wave`, kolumna `castles.ruler_perk_swap` (zmienia tylko wyzwalacz
  `castles_check_ruler_swap`), opłata w bilansie zapisu i w budżecie złota. Migrację wgrywa się przed wydaniem klienta.
- Bitwa liczy się inaczej, więc wydanie z #39 to nowa `sim_version` i nowy pack weryfikacji
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).
- Dane gracza: stan zamiany perka (0–2) w `castles`; kasuje się z kontem i przy resecie zamku.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Perki władcy”.
- [[Drzewko technologiczne]]: technologie perków władcy i S14.
- [[Roadmapa do 1.0]]: bez 2. i 3. miejsca na perk.
- [[Plan MVP]]: wiersz „Perki władcy”.
- [[Ekonomia i złoto]]: zamiana perka jako wydatek złota.
- [[Balans]]: liczby perków epoki III.
