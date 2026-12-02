# ADR 0057: Epoka IV: szkielet, przejście III → IV i krzywa poziomów 16–20

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #43 (epoka IV), #607 (szkielet epoki IV)

## Kontekst

Na `main` działają epoki I–III ([[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]). Kod zna trzy epoki
(`Ages.COUNT` = 3), a poziomy budynków i Dworu kończą się na 15. Wersja 0.3 (#43) to epoka IV: proch, pierwsza
broń palna i artyleria. Jej zakres podzielono na zadania (#43, komentarz z 02.12.2026). Pierwsze z nich to wąski
szkielet, na którym stoją budynki (#109), jednostki (#94), artyleria (#110) i generałowie (#111). Wzorem jest
szkielet epoki III (#104).

W #43 ustalono już, że przejście III → IV wymaga Dworu 15 i A12 (bez warunków budynkowych), że epoka IV nie idzie
za flagą i jak wygląda paleta. Otwarte zostały lata na pasku i liczby krzywej 16–20. Grillowanie z właścicielką
zamknięto 02.12.2026 w #607.

Stan przed decyzją: [[Progresja budowy]] miała przy III → IV wpis „Dwór 5, A12 i druga technologia (do dopięcia)”,
[[Epoki]] podają dla epoki IV lata 1400–1550, a rok III.5 to już 1400. Technologii A12 nie było w kodzie, tylko
w [[Drzewko technologiczne]].

## Decyzja

1. **Szkielet bez nowych budynków (#607).** `Ages.COUNT` = 4. Poziomy narastająco 16–20 to epoka IV, czyli
   IV.1–IV.5, z rokiem na pasku: **1430, 1460, 1490, 1520, 1550**. Epoka dostaje paletę `AGE_IV`, przejście
   III → IV przy Dworze i migrację serwera z testami pgTAP. Nowy `sim_version` przychodzi z wersją wydania
   ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). `min_code` podnosi się w dniu, w którym migracja
   trafia na produkcję.
2. **Przejście III → IV:** Dwór na poziomie 15 (III.5) i technologia **A12 ★ Proch strzelniczy**. Nic więcej.
   A12 to technologia epoki III (gałąź Atak, wymaga A9, koszt i czas zwykłej technologii III). Na razie jej
   jedynym skutkiem jest przejście. Broń palną odblokują zadania #94 i #110.
3. **Bez flagi**, jak przy III. Epoka IV wchodzi zwykłą ścieżką ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]).
4. **Krzywa poziomów 16–20** (tymczasowa, ciąg dalszy [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]];
   na przejściu 15 → 16 nic nie tanieje):
   - koszt w % kosztu poziomu 1: **9300, 11300, 13700, 16500, 19800**;
   - czas razy czas poziomu 1: **1650, 2000, 2400, 2900, 3500** (Wieża IV.5 trwa 58 h);
   - umocnienia: mnożnik z poziomu 15 (×720) plus połowa przyrostu krzywej ponad ten poziom, czyli
     ×870, 1045, 1245, 1495, 1795;
   - Dwór 16–20 (Dr/Ka/Ży): 9800/8100/8100, 12000/9900/9900, 14600/12000/12000, 17700/14600/14600,
     21400/17600/17600. Czas każdego poziomu to **84 h**, bo górna granica z ADR 0022 zostaje;
   - premie poziomów 16–20 rosną w tempie 11–15: produkcja (drwal i pole 890 … 1290, rybak i kamieniołom
     630 … 930), Magazyn 17500, 20000, 23000, 26000, 29500, tempo wytwórców 1350 … 1750%, wytrzymałość
     2210, 2430, 2660, 2900, 3150%, kolejka szkolenia 17 … 21, tempo szkolenia 820, 910, 1000, 1100, 1200%,
     kolce w fosie 17 … 21, zasięg z Kopca 4, 4, 4, 5, 5, Młyn +44 … +60%. Test pilnuje, że koszt każdego
     poziomu mieści się w grodzie z jednym Magazynem.
5. **Badania epoki IV:** 6400/4800/3200 (×4 jak przy II → III) i 4 h.
6. **Limit armii za poziom Dworu w IV:** 5, czyli najwyżej 10 × 5 + 8 × 5 + 6 × 5 + 5 × 5 = 145 z Dworu.
7. **Najwyższy poziom doktryn:** 5 w epokach II, III i IV. Klient i serwer mają jawny wpis na każdą epokę
   (`[3, 5, 5, 5]`).
8. **Donżon** skacze na poziom 16 po przebudowie Dworu na IV ([[ADR/0027-donzon-rosnie-z-epoka|ADR 0027]]).
9. **Wygląd:** paleta `AGE_IV`, czyli trawa, ciemne brązy i cień jak w I–III, chłodny szary kamień (4 odcienie),
   łupkowe dachy (3) i ceglana czerwień jako akcent proporców. Dwór IV ma własny rysunek na każdym poziomie:
   niższy i grubszy mur, przysadziste wieżyczki ze strzelnicami. Pozostałe budynki na poziomach 16–20
   wyglądają jak na III.5, dopóki #610 nie da im rysunków epoki IV.
10. **Brak celów w IV:** dobór PvP idzie w tej samej epoce ([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]]),
    a botów epoki IV jeszcze nie ma. Gracz, który wejdzie do IV przed #608, nie znajdzie celów. Akceptujemy to,
    bo dojście do Dworu 15 trwa tygodnie. #608 musi być gotowe przed wydaniem 0.3.

## Rozważane opcje

- **Szkielet z przejściem, paletą i Dworem, reszta w zadaniach #43** (wybrana): jak przy III, mały krok,
  na którym stoją pozostałe zadania.
- **Przejście z warunkami budynkowymi (Zamek 5, Kuźnia 5, Mur kurtynowy 4, wpis z #109)**: odrzucone w #43,
  zostaje Dwór 15 i A12.
- **Druga technologia przejścia** (wpis „A12 + druga tech” w [[Progresja budowy]]): odrzucona, wystarczy A12.
- **Lata IV od 1400** (jak w tabeli [[Epoki]]): odrzucone, bo III.5 to już 1400, a rok nie może stać w miejscu
  na przejściu.
- **Czas Dworu ponad 84 h**: odrzucony, granica z ADR 0022 zostaje.
- **Doktryny do poziomu 6 w IV**: odrzucone. Szkielet nie zmienia balansu doktryn.
- **Flaga epoki IV w panelu**: odrzucona w #43.

## Konsekwencje

- **Gra i balans:** na początku epoka IV to tylko droższa krzywa, nowy rok na pasku i nowy Dwór. Liczby są
  tymczasowe i pójdą w passę po playteście.
- **Kod:** `Ages`, `BuildConfig`, `EconomyConfig`, `GoodsConfig`, `RecruitmentConfig`, `ResearchConfig`,
  `BattleConfig`, `TechTree` i `Palette` mają wpisy do poziomu 20 i dla czterech epok. Klucz cache tekstur
  budynków mieści 21 poziomów. Podzakładki epok w panelu budowy są przy czterech epokach niższe
  (12 px, odstęp 1 px), ale cel dotyku dalej ma 12×12.
- **Serwer:** migracja `*_age_four_balance.sql` przenosi tablice kosztu, czasu i premii do poziomu 20.
  `private.castle_age` daje 3 przy Dworze 16+ i A12, a zapis z Dworem 16+ bez A12 to `age_locked`.
  Donżon może stać na 1, 6, 11 albo 16, a drzewko ma A12. Funkcje zostają w schemacie `private`.
  Testy pgTAP: właściciel tak, obcy nie, przejście bez A12 odrzucone. Migrację na projekt w chmurze wgrywa
  się tylko za zgodą właścicielki.
- **Dane gracza:** decyzja nie dodaje pól o graczu. Epokę liczy serwer, klient jej nie ustawia.
- **Co dalej:** #610 (rysunki budynków od poziomu 16), #609 (pozostałe technologie IV), #608 (boty epoki IV,
  przed wydaniem 0.3).

## Dotknięte notatki

- [[Epoki]]: reguła przejścia III → IV (Dwór 15 i A12), lata IV.1–IV.5.
- [[Progresja budowy]]: poziomy narastająco do 20, przejście III → IV, donżon 16, krzywa i czasy epoki IV.
- [[Balans]]: krzywa 16–20 i Dwór 16–20 (tymczasowe).
- [[Widok zamku]]: paleta `AGE_IV`.
- [[Otwarte pytania]]: wpis w „Ustalone” z 02.12.2026.
