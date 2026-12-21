# ADR 0201: Generałowie epoki IV, od epoki IV dwóch zwykłych i dwóch ze sklepu

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #111

## Kontekst

[[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]] dał każdej epoce 3 zwykłych generałów i 1 ze sklepu.
Plan epoki IV z #589 miał Puszkarza, Hetmana taboru i Starostę barbakanu jako zwykłych i Kondotiera w sklepie. Przy
pracy nad #111 właścicielka zdecydowała, że epoka IV ma 2 zwykłych i 2 ze sklepu. Barbakan jest w grze od #615
([[ADR/0200-barbakan-szyja-przed-brama|ADR 0200]]), Wóz wojenny od #627, a perki epoki IV (Zimna krew, Artylerzysta)
od #1184 ([[ADR/0178-perki-generalow-wedlug-tematu|ADR 0178]]).

## Decyzja

1. **Od epoki IV każda epoka ma 2 zwykłych generałów i 2 ze sklepu.** Epoki I–III zostają przy 3 + 1. To zmienia
   punkt 1 ADR 0055 dla epok IV–VI.
2. **Zwykli epoki IV** (rekrutacja w Dworze): **Działomistrz** (Radomir, atak i obrona) i **Hetman taboru** (Zbyszko,
   atak). „Puszkarz” z planu to już budynek epoki V, a tłumaczenia mają klucz po polskim tekście, więc generał
   nazywa się Działomistrz.
3. **Ze sklepu epoki IV**: **Kondotier** (Odo, atak) i **Starosta barbakanu** (Mirosz, obrona). Kupuje się ich za złoto
   z gry przez ofertę sklepu (`claim_offer`), jak Wieszcza, Rycerza najemnego i Komtura. Oferty i cenę dodaje
   właścicielka w panelu admina, migracja ich nie tworzy.
4. **Bonusy** (TYMCZASOWE):
   - Działomistrz: artyleria strony, którą dowodzi, i działa w basztach komendanta obrony +15% zasięgu, zaokrąglone
     w dół do pełnych kratek, ale co najmniej +1 kratka.
   - Hetman taboru: strzelcy osłaniani przez Wóz wojenny (te same najwyżej 4 oddziały, które Wóz osłania) +20% obrażeń.
   - Starosta barbakanu: tylko jako komendant obrony, Barbakan i Brama +20% wytrzymałości.
   - Kondotier: wszystkie oddziały ataku +1 szybkości, piechota +5% obrażeń.
5. **Tematy perków** ([[ADR/0178-perki-generalow-wedlug-tematu|ADR 0178]]): Działomistrz oblężenie, Hetman taboru strzelcy,
   Starosta barbakanu obrona, Kondotier rajd.
6. **Imiona od epoki IV są słowiańskie albo frankijskie** (Radomir, Zbyszko, Mirosz; najemny Kondotier frankijski Odo).
   To zastępuje punkt 2 [[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]] (imiona neutralne, bez
   narodowości). Imiona epok I–III i unikalnych zmienia osobny ticket.
7. Rodzaje 16–19 są dopisane na końcu `Generals.Kind`. Katalog serwera (`private.generals_catalog()`) i lista perków
   rodzaju (`private.general_kind_perks()`) dostają je w nowej migracji.

## Rozważane opcje

- **2 zwykłych i 2 ze sklepu od epoki IV** (wybrana): decyzja właścicielki. Każda późna epoka ma więcej do kupienia.
- **3 zwykłych i 1 ze sklepu jak dotąd**: odrzucone przez właścicielkę.
- **Starosta barbakanu zwykły, Hetman taboru w sklepie**: odrzucone. Tytuł ticketu i plan stawiały Puszkarza
  i Hetmana jako zwykłych, a Działomistrz w obronie i tak zostaje darmowym obrońcą.
- **Nazwa Puszkarz**: odrzucona, bo to budynek epoki V; „Mistrz puszkarzy” też rozważany, wybrany Działomistrz.
- **Imiona neutralne z planu (Merin, Nevan, Pell, Orin)**: odrzucone przez właścicielkę na rzecz słowiańskich
  i frankijskich. **Zmiana imion wszystkich generałów w tym PR**: odrzucona, osobny ticket.
- **Kondotier: wszystkie oddziały +1 szybkości i +5% obrażeń** (plan z #589): odrzucone. Bonus na każdą armię
  robiłby z niego obowiązkowy zakup i łamał punkt 5 ADR 0055 (sklepowy nie jest silniejszy). Obrażenia tylko piechocie.
- **Generałowie za PLN** ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]): nie teraz, to osobne tickety.

## Konsekwencje

- Gra: 4 nowe rodzaje z imieniem, portretem 22×22 (`PortraitArt`), perkiem głównym i tematem. Wiki liczy hasła
  z `Generals`; regułę „za wozem” Hetmana opisuje ręcznie.
- Bitwa: zasięg Działomistrza, obrażenia za Wozem, wytrzymałość Barbakanu i Bramy, szybkość Kondotiera. `sim_version`
  bierze się z kodu wersji gry, więc premie ma pack tej wersji, a stara gra i jej pack liczą bitwę bez nich (zgodnie
  ze sobą). Bitwy bez generałów epoki IV liczą się jak dotąd.
- Serwer: migracja katalogu z testem pgTAP. Rodzaj epoki IV na zamku epoki III serwer pomija, sklepowego bez zakupu też.
- Dalej: generałowie epok V–VI według reguły 2 + 2 (#114, #117 i kolejne), plan w [[Władca i generałowie]] do dopasowania.

## Dotknięte notatki

- [[Władca i generałowie]]: reguła 2 + 2 od epoki IV, wiersze epoki IV.
- [[Otwarte pytania]]: wpis w „Ustalone”.
