# ADR 0126: Epoka V: szkielet, przejście IV → V i krzywa poziomów 21–25

- **Status:** przyjęty
- **Data:** 2026-12-10
- **Issue:** #46 (epoka V), #956 (szkielet epoki V)

## Kontekst

Na `main` działają epoki I–IV ([[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]). Kod zna cztery epoki
(`Ages.COUNT` = 4), a poziomy budynków i Dworu kończą się na 20. Dwór ma jeden poziom na epokę
([[ADR/0123-dwor-jeden-poziom-na-epoke|ADR 0123]]), więc stoi na 5, 10, 15 albo 20. Epoka V (#46) to twierdza
bastionowa: wały ziemne obłożone darnią, ceglane kurtyny i bastiony. Jej zakres podzielono na zadania. Pierwsze
z nich to wąski szkielet (#956), na którym staną budynki, jednostki i boty epoki V (#966). Wzorem jest szkielet
epoki IV (#607, ADR 0060).

Grillowanie z właścicielką zamknięto w #46 (komentarz „Ustalenia”) i w #956: przejście z Dworu IV.5 ze Szkołą
włoską, lata 1580–1700, paleta, badania i limity. Otwarte zostały tylko liczby krzywej 21–25, które mają iść
w tempie ADR 0060.

## Decyzja

1. **Szkielet bez nowych budynków i jednostek (#956).** `Ages.COUNT` = 5. Poziomy narastająco 21–25 to epoka V,
   czyli V.1–V.5, z latami **1580, 1610, 1640, 1670, 1700**. Pasek pokazuje jeden rok na epokę (ADR 0123), więc
   w grze widać 1580; lata V.2–V.5 zostają w tej notatce na czas, gdy Dwór znów dostanie poziomy w epoce. Epoka
   dostaje paletę `AGE_V`, przejście IV → V przy Dworze i migrację serwera z testami pgTAP. Nowy `sim_version`
   przychodzi z wersją wydania ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). `min_code` podnosi się
   w dniu, w którym migracja trafia na produkcję.
2. **Przejście IV → V:** Dwór na poziomie 20 (IV.5) i technologia **O14 ★ Szkoła włoska**. O14 to nowa technologia
   epoki IV w gałęzi Obrona, wymaga O11 i O13, ma zwykły koszt i czas technologii IV. Na razie jej jedynym
   skutkiem jest przejście (bastiony przyjdą z budynkami epoki V). Przebudowa Dworu prowadzi od razu z 20 na 25.
3. **Bez flagi**, jak przy III i IV ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]).
4. **Krzywa poziomów 21–25** (TYMCZASOWA, ciąg dalszy [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]
   w tempie ADR 0060; na przejściu 20 → 21 nic nie tanieje):
   - koszt w % kosztu poziomu 1: **23800, 28600, 34300, 41200, 49400** (ok. +20% na poziom);
   - czas razy czas poziomu 1: **4200, 5050, 6050, 7250, 8700** (Wieża V.5 trwa 145 h);
   - umocnienia: mnożnik z poziomu 20 (×1795) plus połowa przyrostu krzywej ponad ten poziom, czyli
     ×2145, 2570, 3070, 3670, 4395;
   - Dwór: poziomy 21–24 za darmo i bez czasu, przebudowa na V (poziom 25) kosztuje **148000/122000/122000**
     (Dr/Ka/Ży) i trwa **84 h** (górna granica z [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]).
     Suma pięciu dalszych poziomów w tempie +20% (ok. 191000/157000) nie zmieściłaby się w grodzie, więc koszt
     to tyle, ile mieści gród z 5 Magazynami IV.5 (1000 + 5 × 29500 = 148500);
   - nowy budynek od epoki V wchodzi na poziomie 21, z czasem ×2 jak od II–IV (#950);
   - premie poziomów 21–25 rosną w tempie 16–20: produkcja (drwal i pole 1400, 1520, 1640, 1770, 1900, rybak
     i kamieniołom 1010, 1100, 1190, 1290, 1390), Magazyn 35000, 42500, 51000, 61500, 74000, tempo wytwórców
     1850 … 2250%, wytrzymałość 3410, 3680, 3960, 4250, 4550%, kolejka szkolenia 22 … 26, tempo szkolenia
     1310, 1420, 1540, 1660, 1790%, kolce w fosie 22 … 26, zasięg z Kopca 5, 5, 5, 6, 6, Młyn +64 … +80%.
     Test pilnuje, że koszt każdego poziomu mieści się w grodzie z jednym Magazynem tego poziomu.
5. **Badania epoki V:** baza epoki 25600/19200/12800 (suma 57600, ×4 jak przy III → IV) i 5 h. Według
   [[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]] to wspólny koszt doktryn epoki V oraz suma i czas
   technologii bez wymagań; reszta technologii V drożeje z miejscem w drzewku. O14 (epoka IV) ma wiersz w tabeli
   serwera `private.research_tech` z kosztem i czasem z tego samego wzoru.
6. **Limit armii za poziom Dworu w V:** 4, czyli najwyżej 145 + 4 × 5 = 165 z Dworu.
7. **Najwyższy poziom doktryn:** 5 także w epoce V. Klient i serwer mają jawny wpis na każdą epokę
   (`[3, 5, 5, 5, 5]`).
8. **Donżon** skacze na poziom 21 po przebudowie Dworu na V ([[ADR/0027-donzon-rosnie-z-epoka|ADR 0027]]).
9. **Wygląd:** paleta `AGE_V`, czyli trawa, ciemne brązy i cień jak w I–IV, darń na okładzinach wałów
   (2 odcienie), ceglana czerwień kurtyn (3), jasny piaskowiec narożników (2) i fiolet proporców. Budowle mają
   przygaszone rampy piaskowca, cegły i darni w `BUILDING_AGES`, a ramki UI epoki V są z cegły i piaskowca.
   Dwór V ma własny rysunek na każdym poziomie: niski i szeroki, z ceglaną kurtyną od frontu, narożnikami
   z piaskowca, a od V.4 z bastionami. Pozostałe budynki na poziomach 21–25 wyglądają jak na IV.5, dopóki
   budowle epoki V nie dostaną rysunków. Droga i most epoki V są jak w IV.
10. **Fale po samouczku:** `PveWaves.AGE_BASES` i `ENDLESS_GOODS` mają piąty wiersz, więc pułap wzrostu fal
    przechodzi na epokę V ([[ADR/0103-nieskonczone-fale-oblezenia|ADR 0103]]), a nagroda fali epoki V to ×5.
    Do czasu jednostek epoki V skład i towary fal V są jak w IV.
11. **Brak celów i botów w V:** dobór PvP idzie w tej samej epoce
    ([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]]), a botów epoki V jeszcze nie ma (#966). Gracz
    w epoce V widzi wszystkie boty do epoki IV (`BotRoster` zostaje przy czterech epokach). Akceptujemy to,
    bo dojście do Dworu 20 trwa miesiące.
12. **Podzakładki epok** w panelach budowy i badań kończą się na ostatniej epoce, która ma budynki albo
    technologie. Epoka V nie ma ich jeszcze, więc nie dostaje pustej podzakładki, a kolumna mieści się jak przy IV.

## Rozważane opcje

- **Szkielet z przejściem, paletą i Dworem, reszta w zadaniach #46** (wybrana): jak przy III i IV.
- **Przejście z warunkami budynkowymi**: odrzucone w #46, zostaje Dwór IV.5 i O14.
- **Przebudowa Dworu na V jako suma pięciu poziomów w tempie +20%** (ok. 191000/157000/157000): odrzucona, bo nie
  mieści się w grodzie z 5 Magazynami IV.5; koszt przycięty do pojemności.
- **Czas Dworu ponad 84 h**: odrzucony, granica z ADR 0022 zostaje.
- **Pusta podzakładka V w panelach**: odrzucona, bo pięć podzakładek nie mieści się w kolumnie przy celu 12×12,
  a w V nie ma jeszcze czego pokazać.
- **Flaga epoki V w panelu**: odrzucona w #46.

## Konsekwencje

- **Gra i balans:** na początku epoka V to tylko droższa krzywa, nowy rok na pasku i nowy Dwór. Liczby są
  tymczasowe i pójdą w passę po playteście.
- **Kod:** `Ages`, `BuildConfig`, `EconomyConfig`, `GoodsConfig`, `RecruitmentConfig`, `ResearchConfig`,
  `BattleConfig`, `TechTree`, `PveWaves` i `Palette` mają wpisy do poziomu 25 i dla pięciu epok. Klucz cache
  tekstur budynków mieści 26 poziomów, a budynki poza Dworem biorą na 21–25 teksturę IV.5.
- **Serwer:** migracja `*_age_five_balance.sql` przenosi tablice kosztu, czasu i premii do poziomu 25.
  `private.castle_age` daje 4 przy Dworze 21+ i O14, a zapis z Dworem 21+ bez O14 to `age_locked`.
  Donżon może stać na 1, 6, 11, 16 albo 21, a drzewko ma O14. Znaczniki progresji przyjmują Dwór do 25.
  Funkcje zostają w schemacie `private`. Testy pgTAP: właściciel tak, obcy nie, przejście bez O14 i poziom 26
  odrzucone. Migrację na projekt w chmurze wgrywa się tylko za zgodą właścicielki.
- **Dane gracza:** decyzja nie dodaje pól o graczu. Epokę liczy serwer, klient jej nie ustawia.
- **Co dalej:** budynki, jednostki, rysunki i boty epoki V (#46, #966).

## Dotknięte notatki

- [[Epoki]]: reguła przejścia IV → V (Dwór 20 i O14), lata V.1–V.5.
- [[Progresja budowy]]: poziomy narastająco do 25, przejście IV → V, donżon 21, krzywa i czasy epoki V.
- [[Balans]]: krzywa 21–25 i Dwór V (tymczasowe).
- [[Widok zamku]]: paleta `AGE_V`.
- [[Drzewko technologiczne]]: O14 Szkoła włoska jako warunek przejścia.
- [[Otwarte pytania]]: wpis w „Ustalone” z 10.12.2026.
