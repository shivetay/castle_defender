# ADR 0047: Doktryny zamku z technologii S5

- **Status:** przyjęty
- **Data:** 2026-12-01
- **Issue:** #107

## Kontekst

[[Drzewko technologiczne]] ma w gałęzi Specjalne S5 Doktryna (epoka III, wymaga S3): wybór 1 z 3 doktryn,
zmiana za opłatą. Rycerska daje konnicy +20% obrażeń i szybkości, Murów daje murom i basztom +15% wytrzymałości,
a Kupiecka +15% łupu i +10% produkcji złota. S13 Sztab generalny (epoka VI) dokłada drugą aktywną doktrynę.

Fakty z kodu:

- W grze są epoki I–III, więc S13 nie da się teraz zrobić.
- Słowo „doktryna” jest w kodzie zajęte. `TechTree.DOCTRINES` (A1, A2, G1, G2, O25) to technologie z samą
  procentową premią, z poziomami i z kosztem rosnącym w epoce.
- Złota nie produkuje żaden budynek ([[Ekonomia i złoto]], [[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]),
  więc „+10% produkcji złota” nie miałoby na co działać.
- Łup, nagrody i budżet złota liczy serwer. Łupieżca ([[ADR/0002-perki-wladcy-z-technologii|ADR 0002]]) daje
  +15% łupu tylko z PvP, z perkiem odczytanym na serwerze.

## Decyzja

1. Ticket #107 obejmuje tylko S5. S13 przechodzi do #538.
2. S5 Doktryna to zwykła technologia epoki III gałęzi Specjalne, wymaga S3 i kosztuje jak każda technologia
   epoki III. Nie należy do `TechTree.DOCTRINES` i nie drożeje. Klasa w kodzie nazywa się `CastleDoctrine`.
3. Po zbadaniu S5 gracz ma naraz jedną aktywną doktrynę:
   - **Rycerska**: jednostki klasy FAST atakującego mają ×1,20 szybkości i ×1,20 obrażeń. Premia mnoży się
     z A7 Strzemię (szybkość ×1,25 × 1,20).
   - **Murów**: odcinki linii murów (wał, palisada / mur kurtynowy, pomost strzelecki) oraz baszty i strażnice
     mają ×1,15 wytrzymałości. Premia mnoży się z Gospodarzem grodu. Brama jej nie dostaje. Działa w każdej
     obronie zamku: PvP i falach PvE.
   - **Kupiecka**: +15% łupu z każdego surowca, tylko z ataku na gracza (jak Łupieżca, mnoży się z nim),
     oraz +10% złota z nagród za boty i fale PvE.
4. Pierwszy wybór doktryny jest darmowy. Każda kolejna zmiana kosztuje **100 zł** (liczba tymczasowa,
   do [[Balans]]). Po zmianie następna jest możliwa dopiero po **8 h** według zegara serwera. Pierwszy
   wybór blokady nie uruchamia. Wybranej doktryny nie da się zdjąć: zapis bez doktryny wraca do poprzedniej
   (decyzja właścicielki po review, bo zdjęcie i ponowny wybór dawałyby darmową zmianę).
5. Serwer jest źródłem prawdy. Doktrynę w zapisie zamku przyjmuje tylko z zbadanym S5. Zmianę przyjmuje
   tylko z pokryciem 100 zł w budżecie złota i poza blokadą 8 h. Doktrynę atakującego zapisuje przy starcie
   ataku, a doktrynę obrońcy bierze z jego zamku na serwerze. Nagrody za boty i fale PvE z Kupiecką liczy
   sam.
6. Zwiad nie pokazuje doktryny przeciwnika (ewentualnie osobny ticket, razem z S10 Szyfr).
7. Wybór jest w panelu badań: zbadany kafelek S5 otwiera okno z 3 doktrynami (efekt, cena zmiany i czas do
   końca blokady), a aktywna doktryna jest podpisana na kafelku. Bez flagi z panelu admina. Wersja
   symulacji idzie w górę ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).

## Rozważane opcje

- **Kupiecka: +10% złota z nagród za boty i fale PvE** (wybrana): złota nikt nie produkuje, a te nagrody
  serwer i tak liczy sam.
- **Kupiecka: +10% produkcji wszystkich surowców**: odrzucone, bo zmienia gospodarkę, a nie złoto.
- **Kupiecka: dodatkowe +10% do złota w łupie**: odrzucone, bo dubluje +15% łupu.
- **Zmiana za opłatą bez blokady czasu**: odrzucone, bo gracz przełączałby Rycerską do ataku i Murów do obrony.
- **Zwykła zmiana jak perk władcy z oknem 24 h**: odrzucone, bo ADR 0002 zrezygnował z okna dla perków, a tu
  wystarcza krótsza blokada z opłatą.
- **S5 jako kolejna z `TechTree.DOCTRINES`**: odrzucone, bo to inny mechanizm (wybór, nie poziomy).

## Konsekwencje

- Klient: `TechTree` zna S5, `CastleDoctrine` trzyma wybór i premie, a zapis zamku dostaje pole
  `doctrine` (numer doktryny albo brak) i `doctrine_at` (szacunek blokady na telefonie, serwer go nie czyta).
  `Battle` stosuje Rycerską po stronie atakującego i Murów po stronie obrońcy, a panel badań ma okno wyboru.
  Na kafelku S5 mieści się tylko skrót doktryny (Ryc, Mur, Kup); pełna nazwa jest w szczegółach i w oknie.
  Blokadę telefon liczy z `doctrine_changed_at` i `doctrine_paid` z odpowiedzi na zapis zamku (późniejsza z chwil
  serwera i telefonu).
- Serwer (migracja `20261201235000_castle_doctrine.sql`): drzewko zna S5, wyzwalacz `castles_check_doctrine`
  przy zapisie zamku sprawdza doktrynę, opłatę i blokadę (kolumny `doctrine_changed_at` i `doctrine_paid`
  zmienia tylko on). Pierwszy wybór ustawia `doctrine_changed_at` bez opłaty, a blokada działa tylko po płatnej
  zmianie. Zmiana bez pokrycia albo w blokadzie wraca do poprzedniej doktryny, a przy zbadanym S5 doktryny nie da
  się zdjąć. Opłata jest wydatkiem w bilansie zapisu (`check_castle_resources`) i zmniejsza budżet złota
  (`ruler_gold_left`, `checked_generals`). Atak zapisuje doktrynę atakującego (`attacks.attacker_doctrine`,
  `launch_attack`, `begin_bot_attack`, `attack_replay`, job workera), a `end_attack`, `attack_loot` i `end_wave`
  liczą Kupiecką. Migrację wgrywa się przed wydaniem klienta.
- Dane gracza: numer doktryny, chwila ostatniej zmiany i liczba płatnych zmian. Wszystko kasuje się z kontem.
- Dalej: #538 (S13), ewentualnie doktryna w zwiadzie.

## Dotknięte notatki

- [[Drzewko technologiczne]]: S5 i opis doktryn z liczbami z tego ADR-a.
- [[Ekonomia i złoto]]: zmiana doktryny jako wydatek złota.
- [[Balans]]: liczby doktryn (tymczasowe).
