# ADR 0022: Epoka III: szkielet, przejście II → III i krzywa poziomów 11–15

- **Status:** przyjęty
- **Data:** 2026-11-28
- **Issue:** #38 (epoka III), #104 (szkielet epoki III)

## Kontekst

Na `main` działają epoki I i II ([[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]],
[[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]]). Kod zna dwie epoki (`Ages.COUNT` = 2), a poziomy
budynków i Dworu kończą się na 10. Epoki III–VI są w planie (#93–#96), ale poza MVP
([[Otwarte pytania]]). Budynki epoki III (#103) to duży zakres: nowe nazwy, rysunki i mechaniki.
Żeby gracz mógł przejść do III bez czekania na cały zakres, właścicielka chce najpierw wąski
szkielet, a budynki i rysunki dołożyć osobno.

Przed szkieletem trzeba było ustalić: jak liczy się poziom w III, czego wymaga przejście, jak
wygląda krzywa i co zmienia się wizualnie bez nowych budynków, czy epoka idzie za flagą oraz
w jakiej kolejności idą prace w wersji 0.2. Wywiad (grillowanie) z właścicielką zamknięto
28.11.2026 w #38 i #104.

Stan kodu i vaultu przed decyzją: [[Progresja budowy]] i [[Epoki]] opisują przejście II → III tylko
jako „do dopięcia”; [[Balans]] ma liczby do poziomu 10.

## Decyzja

1. **Szkielet bez nowych budynków (#104).** `Ages.COUNT` = 3. Poziomy narastająco 11–15 to epoka
   III, czyli III.1–III.5, z rokiem na pasku: 1230, 1270, 1310, 1350, 1400. Epoka dostaje paletę
   `AGE_III`, przejście II → III przy Dworze i migrację serwera z testami pgTAP. Szkielet dostaje
   nowy `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). `min_code` podnosi
   się tego dnia, gdy migracja trafia na produkcję.
2. **Przejście II → III:** Dwór na poziomie 10 (II.5) i technologia **G6 ★ Zaprawa wapienna**.
   Nic więcej. Odrzucono dodatkowe wymagania z #103 (Kamieniołom 4 i Wieża 4) i dodatkowe
   technologie w gałęziach, jak przy I → II.
3. **Bez flagi i bez ukrywania.** Epoka III wchodzi zwykłą ścieżką, bez flagi z panelu admina i
   bez trzymania II jako ostatniej epoki w kodzie. Odrzucono flagę `age_three`
   ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]] zostaje dla ofert, eventów i funkcji, które
   właścicielka wskaże wprost). Świadomy koszt: na początku epoka III to tylko droższa krzywa i
   nowy wygląd. Cele ataku to boty, dopóki nie dołączą inni gracze ([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]]).
   Boty: #433.
4. **Krzywa poziomów 11–15** (tymczasowa, ciąg dalszy [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]];
   na przejściu 10 → 11 nic nie tanieje):
   - koszt w % kosztu poziomu 1: **3200, 4000, 5000, 6200, 7600**;
   - czas razy czas poziomu 1: **550, 700, 880, 1100, 1350**;
   - umocnienia: mnożnik z poziomu 10 plus połowa przyrostu krzywej ponad ten poziom;
   - Dwór 11–15 (Dr/Ka/Ży i czas): 3500/2900/2900 i 48 h; 4300/3600/3600 i 56 h; 5300/4400/4400
     i 64 h; 6500/5400/5400 i 72 h; 8000/6600/6600 i 84 h (84 h to górna granica);
   - premie poziomów 11–15 rosną w tym samym tempie co 6–10. Pełna tabela idzie w PR wdrażającym;
     test pilnuje, że koszt każdego poziomu mieści się w Magazynie.
5. **Wygląd bez nowych budynków.** Typ budynku (`Kind`) zostaje ten sam. Od poziomu 11 zmienia się
   nazwa i rysunek: Palisada → **Mur kurtynowy**; Wieża → **Baszta czworoboczna**; Brama →
   **Brama z broną**; Wieża grodowa → **Donżon**. Wał i Fosa sucha dostają tylko kamienny rysunek.
   Nie ma ścieżki „Zastępuje” z przebudową (#104). Nowe budynki z #103: **Baszta okrągła, Fosa
   wodna, Machikuły, Pałac kasztelana, Fałszywe stanowiska**. Rysunki budynków epoki III idą w #103;
   szkielet robi paletę i Dwór.
6. **Targ nie jest budynkiem.** Prowadzi do sklepu i jest dostępny od początku gry
   ([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]]). Badania gospodarki zostają w Dworze.
   Efekt G7 Prawo targowe jest otwarty, do ustalenia w #103.
7. **Paleta `AGE_III`:** trawa, ziemia i cień jak w I–II; wapienna rampa (4 odcienie); ciemnoczerwona
   dachówka (3); ciemnoczerwony akcent na chorągiewkach.
8. **Technologie epoki III** są dostępne tylko w epoce III. Druga szczelina na perk władcy zostaje
   w #39 ([[ADR/0002-perki-wladcy-z-technologii|ADR 0002]]).
9. **Kolejność prac w 0.2** (zapisana w #38): #104 → #102 → #103 → #93 → #105/#106 →
   #39/#40/#107/#108 → #433 przed wydaniem. #41 i #42 można zrobić w dowolnym momencie.

## Rozważane opcje

- **Szkielet z przejściem i paletą, budynki w #103** (wybrana): gracz dostaje epokę III wcześnie,
  a duży zakres budynków idzie osobno.
- **Pełna epoka III od razu (budynki i rysunki w jednym PR)**: odrzucona, zbyt duży zakres na jeden
  wdrożeniowy krok.
- **Przejście z dodatkowymi budynkami (Kamieniołom 4, Wieża 4 z #103)**: odrzucone, właścicielka
  zostawiła tylko Dwór 10 i G6.
- **Przebudowa „Zastępuje” (budynek znika i stawia się nowy)**: odrzucona, bo łamie zasadę
  „nie niszczymy postępu” ([[Progresja budowy]]). Zmiana nazwy i rysunku to ta sama budowla.
- **Flaga `age_three` w panelu admina**: odrzucona. Epoka III to zwykła progresja, a flagi służą do
  ofert i eventów ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]).
- **Trzymanie II jako ostatniej epoki w kodzie do czasu gotowości III**: odrzucone, bo podwaja
  ścieżki w kodzie i testach.
- **Krzywa z mnożnikiem epoki**: odrzucona już w [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]].

## Konsekwencje

- **Gra i balans:** epoka III to na początku tylko droższa krzywa i nowy wygląd. Liczby są
  tymczasowe i pójdą w kolejną passę po playteście.
- **Serwer:** migracja zmienia przejście II → III (Dwór 10 i G6) i tablice kosztów oraz czasu
  do poziomu 15. Funkcje zostają w schemacie `private`, jak przy II. Migracja idzie z testami pgTAP
  (właściciel tak, obcy gracz nie); zmiana bez zielonych testów RLS nie jest gotowa.
- **Wersja:** nowy `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Stary klient
  nie przejdzie do III, a serwer odrzuci jego zapis; `min_code` podnosi się tego samego dnia, co
  migracja ([[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]], [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]).
- **Dane gracza:** ta decyzja nie dodaje pól o graczu. Przejście liczy serwer, a klient nie ustawia epoki.
- **Co dalej:** #104 (szkielet, Dwór, paleta), potem #102 i #103 (budynki i rysunki), #433 (boty
  dla celów ataku przed wydaniem).
- **Testy:** test krzywej sprawdza, że każdy poziom 11–15 mieści się w Magazynie; testy determinizmu
  (ten sam seed daje ten sam zamek).

## Dotknięte notatki

- [[Epoki]]: reguła przejścia II → III (Dwór 10 i G6), lata III.1–III.5.
- [[Progresja budowy]]: poziomy narastająco do 15, przejście II → III, czasy epoki III.
- [[Balans]]: krzywa 11–15 i Dwór 11–15 (tymczasowe).
- [[Budynki/Obrona]]: kolumna „Zastępuje” zmieniona na nazwę od poziomu 11 bez przebudowy; nowe budynki z #103.
- [[Budynki/Gospodarka]] i [[Drzewko technologiczne]]: Targ nie jest budynkiem; badania gospodarki w Dworze; G7 bez efektu do #103.
- [[Otwarte pytania]]: wpis w „Ustalone” z 28.11.2026 i G7 jako otwarte.
- [[Widok zamku]]: paleta `AGE_III`.
