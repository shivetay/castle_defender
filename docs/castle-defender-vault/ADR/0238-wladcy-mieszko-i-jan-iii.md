# ADR 0238: Władcy Mieszko I i Jan III: polski styl, perki „Cedynia” i „Odsiecz”, imiona postaci historycznych

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur|ADR 0250]] (trzecia para: Saladyn i Al-Mansur, styl arabski)
- **Uściślenie (24.12.2026, #1357):** pkt 10. Każdy portret ma w Google Play dwa produkty: pełny (`ruler_mieszko_a`, `_b`,
  `ruler_jan_a`, `_b`) i tańszy (`portrait_mieszko_a`, `_b`, `portrait_jan_a`, `_b`). W Targu są nadal cztery oferty, a
  produkt wybiera serwer: tańszy dostaje każdy, kto ma już władcę. Znane i przyjęte: po zakupie obu portretów zwrot
  droższego zostawia władcę za niższą cenę; chroni blokada po 3 zwrotach. Płatność w toku za jeden portret wstrzymuje
  zakup drugiego u tego samego władcy. Po angielsku zostaje „Jan III”. Ceny nadal otwarte
- **Data:** 2026-12-24
- **Issue:** #270

## Kontekst

#270 chce frakcji: wiking, arabski, krzyżowcy, słowiański. Pierwszą parą władców ze stylem są Jarl i Konung
([[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]]); ich perki, portrety, nazwy i budynki są już w kodzie, a sprzedaż
jest w #1217. Właścicielka wybrała jako drugą parę dwóch polskich władców: Mieszka I i Jana III.

Fakty z kodu i vaultu:

- Władca ze stylem ma perk z plusem i minusem, portret 22×22, zestaw portretu, ozdobę, nowe nazwy i ikony części jednostek
  oraz wygląd budynków. Statystyki jednostek się nie zmieniają.
- [[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]] i ADR 0192 dają władcom same tytuły, bez imion.
- Konnicę wzmacniają już generałowie: Evar (szarża +15% obrażeń) i Jarosz (jazda +15% obrażeń).
- Jeździec z epoki I nie szarżuje, więc perk na szarżę nic by w tej epoce nie dawał.
- Od Sezonu 1 zmiana symulacji wchodzi tylko na start sezonu ([[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]]).

## Decyzja

**1. Zakres.** Powstają dwaj władcy ze stylem: **Mieszko I** (obrońca) i **Jan III** (atak konnicą). To frakcja słowiańska
z #270. Arabski i krzyżowcy zostają na później. Zasady z ADR 0192 obowiązują, chyba że punkty niżej mówią inaczej.

**2. Imiona.** Władca będący postacią historyczną może mieć imię. Kasztelan, władcy sezonowi i wikingowie zostają przy
tytułach. Wariantów płci nadal nie ma.

**3. Perki** (liczby TYMCZASOWE), na klasy jednostek, więc działają we wszystkich epokach:

| Władca | Plus | Minus |
|---|---|---|
| Mieszko I, „Cedynia” | lekka i ciężka piechota w obronie +10% obrażeń | oddziały ataku −10 morale na start |
| Jan III, „Odsiecz” | konnica w ataku −15% obrażeń od strzał | własna ciężka piechota −10% obrażeń, w ataku i w obronie |

„Strzały” znaczą to samo co u Konunga: strzały i kule jednostek oraz strzały wież, bez dział na wieżach.

**4. Portrety.** Każdy z nich ma dwa portrety, które gracz posiada osobno (#1352):

| Władca | Portret A | Portret B |
|---|---|---|
| Mieszko I | złocony hełm z diademem, krótka broda, kolczuga i jasny płaszcz | długa broda i laska z krzyżem |
| Jan III | korona, sumiaste wąsy, gronostajowy kołnierz i karmazynowy płaszcz | wieniec laurowy i łuskowa zbroja |

Portret to element katalogu (`ruler_portrait`). Pierwszy portret daje władcę, perk, tarczę i ozdobę, a drugi dokłada tylko
siebie. Kto ma oba, przełącza je na ekranie „Wygląd władcy”. Wybór zapisuje serwer i widzą go rywale. Inni władcy mają jeden
portret.

**5. Dekoracje.** Mieszko: tarcza w kształcie migdała, biało-czerwona, ze złotym umbem, i skrzyżowane miecze. Jan: karmazynowy
kartusz barokowy ze złotą listwą i małą tarczką oraz skrzydła husarskie. Bez czerwonego krzyża na bieli, bo to znak
krzyżowców. Dekoracje działają z każdym władcą, jak w ADR 0192.

**6. Jednostki.** Każdy władca ma własne cztery nazwy i ikony. Statystyki, koszty i wymagania się nie zmieniają.

| Władca | Jednostka | Nazwa | Epoka |
|---|---|---|---|
| Mieszko I | Topornik | Woj | I |
| Mieszko I | Jeździec | Konny woj | I |
| Mieszko I | Drużynnik | Pancerny | II |
| Mieszko I | Kopijnik | Witeź | II |
| Jan III | Drab | Wybraniec | IV |
| Jan III | Muszkieter | Janczar | V |
| Jan III | Gwardzista z partyzaną | Drabant | V |
| Jan III | Rajtar | Arkebuzer | V |

**7. Budynki.** Pełny styl jest w epokach władcy, a w pozostałych tylko akcenty: proporce, tarcze i drobne ozdoby.

- Mieszko, pełny styl w epokach I–III: strzecha i gont, skrzyżowane deski na szczytach, biało-czerwone tarcze na wale
  i bramie, w epoce III kamienny Dwór z rotundą. Kapliczka epoki I to drewniany posąg, a od epoki II kamienna rotunda.
- Jan, pełny styl w epokach IV–VI: czerwone dachówki ze złotą kalenicą, Dwór jako pałac z wieżami o cebulastych hełmach,
  barokowa Kaplica.

**8. Nazwa Dworu.** U Mieszka „Palatium”, u Jana „Pałac”, na karcie z dopiskiem „(Dwór)”. Warunki typu „wymaga Dworu 5”
i nazwy innych budynków się nie zmieniają.

**9. Ostrokół zostaje.** Obaj budują wszystko. Zakaz ostrokołu z ADR 0192 dotyczy tylko wikingów.

**10. Sprzedaż** jak w ADR 0192: prawdziwe pieniądze, trwałe produkty, raz na konto, wybór tylko przy nowym zamku. Oferty są
cztery: Mieszko A, Mieszko B, Jan A i Jan B. Każda daje władcę z tym samym perkiem, dekoracje i jeden portret. Kto ma już
władcę, dostaje z drugiej oferty tylko portret, więc powinna kosztować go mniej. Zwrot zabiera kupiony portret, a władcę
dopiero wtedy, gdy nie zostaje żaden; wtedy zamek dostaje Kasztelana. **Ceny są otwarte.** Do czasu ofert z panelu admina
gracz ich nie widzi.

**11. Balans.** Próg jak u wikingów: najwyżej 5 punktów procentowych wygranych ponad najlepszego władcę sezonowego, osobno
w ataku i w obronie. Osobno liczy się Jan z Evarem i z Jaroszem oraz Mieszko z perkiem Charyzma, który znosi jego minus.

## Rozważane opcje

- **Imiona postaci historycznych** (wybrana): sam tytuł „Książę” albo „Król” nie mówi, kto to jest.
- **Same tytuły jak dotąd**: odrzucone z tego powodu.
- **Jan: mocniejsza pierwsza szarża**: odrzucona, bo w epoce I nic nie daje.
- **Jan: konnica +obrażenia**: odrzucone, sumuje się z Evarem i Jaroszem.
- **Dwa portrety na władcę, każdy w osobnej ofercie** (wybrana): właścicielka chce obu wersji z makiet i czterech ofert.
- **Oba portrety razem z władcą**: odrzucone, bo wtedy są tylko dwie oferty.
- **Tylko jeden portret, wersja A**: tak było w pierwszej wersji tej decyzji, zmienione przy #1352.
- **Pełny styl we wszystkich epokach**: odrzucony. Pałac barokowy w epoce I i gród w epoce VI nie pasują do epok.
- **Bez ostrokołu jak u wikingów**: odrzucone, nie ma powodu w stylu ani w balansie.

## Konsekwencje

- Kod zakłada, że płatny władca to wiking: zakaz ostrokołu, wspólne nazwy jednostek, wygląd budynków i zestawy portretu.
  Te założenia trzeba rozdzielić, zanim dojdą nowi władcy.
- Perki zmieniają bitwę: nowa `sim_version` i pack weryfikacji. Jeśli nie zdążą na start Sezonu 1, czekają na start
  Sezonu 2.
- Ryzyko „pay to win” jest takie samo jak u wikingów. Chronią minus perka, symulacje i udział wyborów w panelu admina.
- Serwer: dwaj nowi władcy i ich dekoracje w katalogu, wybór przy nowym zamku i perk w ataku. Klient nie przyznaje władcy.
  Nowe dane gracza to posiadane i wybrane portrety, kasowane razem z kontem.
- Każda kolejna epoka i jednostka musi odpowiedzieć, jak wygląda u czterech władców ze stylem.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Mieszko I i Jan III (plan)” i wyjątek od zasady bez imion.
- [[Roadmapa do 1.0]]: druga para władców ze stylem.
- [[Otwarte pytania]]: wpis w „Ustalone”; cena otwarta.
- [[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]] i [[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]]: linia
  „Zmieniony przez”.
