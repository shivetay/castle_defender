# ADR 0182: Epoka VI: szkielet, Cytadela, krzywa poziomów 26–30 i otwarte epoki na serwerze

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** #1084 (szkielet epoki VI), #51 (epoka VI, zadanie zbiorcze)

## Kontekst

[[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]] ustalił zakres epoki VI i przejście V → VI, ale kazał czekać z kodem
na otwarcie epoki V, a liczby krzywej, kolory i rok zostawił do tego ticketu. Epoka V zostaje zamknięta do 06.01.2027.

Przy okazji wyszło, że zamkniętej epoki pilnował tylko klient (`Ages.OPEN_COUNT`). Serwer przyjąłby zapis z Dworem
epoki V od każdego, kto ma O14 i G33, więc przerobiony klient mógł wejść do epoki przed innymi.

## Decyzja

1. **Kolejność.** Kod epoki VI powstaje, gdy epoka V jest jeszcze zamknięta. To zmienia punkt 1 ADR 0160. Otwarte zostają
   epoki I–IV (`Ages.OPEN_COUNT` = 4), więc gracz nic z epoki VI nie zobaczy.
2. **Szkielet bez nowych budynków i jednostek.** `Ages.COUNT` = 6, poziomy 26–30 to VI.1–VI.5, na pasku **1730** r.
3. **Przejście V → VI:** Dwór 25, **O19 ★ System fortów zewnętrznych** i **G15 ★ Bank i weksle**. Do drzewka wchodzi też
   **O16 Rawelin** (po O12 i O14), bo O19 wymaga O16 i O17. Sam budynek Rawelin zostaje w #112, a opis O16 mówi „wkrótce”.
   O19 sprawdza zapis zawsze (`age_locked`), a G15 tylko nowe przejście, jak G30–G33.
4. **Złoto:** O19 i G15 kosztują po **20 zł** ([[ADR/0175-badania-bez-zlota-poza-przejsciem-epoki|ADR 0175]]: 5/10/15, teraz 20).
   Zastępuje to „400 zł za G15” z ADR 0160.
5. **Serwer sam zamyka epoki.** `private.open_ages()` = 4: nowy poziom Dworu zamkniętej epoki, w zabudowie albo w kolejce,
   to odrzucony zapis (`building_locked`). Ta sama liczba ogranicza fale po samouczku. Otwarcie epoki to migracja, która
   podnosi `private.open_ages`, razem z `OPEN_COUNT` w grze.
6. **Krzywa 26–30** (TYMCZASOWA, na przejściu 25 → 26 nic nie tanieje):
   - koszt: **59300, 71200, 85400, 102500, 123000%** kosztu poziomu 1 (ok. +20% na poziom);
   - czas: **×9000, 10300, 11700, 13300, 15000** (Wieża VI.5 trwa 250 h);
   - umocnienia: ×4395 i połowa przyrostu, czyli ×4545, 5195, 5895, 6695, 7545;
   - przebudowa Dworu na VI: **368000/303000/303000** (Dr/Ka/Ży) i **140 h**, tyle mieści gród z 5 Magazynami V.5;
   - premie w tempie 21–25: Magazyn 88500 … 184500, wytrzymałość 4860 … 6200%, tempo wytwórców 2350 … 2750%, kolejka
     szkolenia 27 … 31, tempo szkolenia 1920 … 2500%, kolce 27 … 31, zasięg z Kopca 6, 6, 6, 7, 7, Młyn +84 … +100%;
   - limity budynków: produkcja surowców 14, Magazyny 10, wytwórcy 4, Bastiony dalej 6; budynki złota do poziomu 18.
7. **Badania i armia:** baza badań epoki VI 102400/76800/51200 i 6 h, doktryny do poziomu 5, 3 miejsca armii za poziom
   Dworu (najwyżej 180).
8. **Cytadela** to Dwór epoki VI, z własnym rysunkiem na każdym poziomie (od pałacu komendanta po dwa bastiony i rawelin
   przed bramą). Donżon dalej nazywa się **Donżon** i staje na poziomie 26.
9. **Paleta `AGE_VI`** (wariant A): ciepły wapień, świeższa darń, łupek z granatem, cegła i piaskowiec z epoki V oraz
   granatowy proporzec. Proporzec na budynkach jest jaśniejszy, bo ciemny granat ginie na łupku. Inne budynki na 26–30
   wyglądają jak na V.5.
10. **Fale po samouczku** mają wiersz epoki VI, na razie taki sam jak V. Jednostki VI i boty dojdą w #1092.

## Rozważane opcje

- **Czekać z kodem do 06.01.2027**: odrzucone, epoka V jest w kodzie gotowa i szkielet VI jej nie zmienia.
- **Zamknięta epoka tylko w grze**: odrzucona, bo wystarczy przerobiony klient.
- **Serwer wymaga G15 w każdym zapisie epoki VI**: odrzucone, jak przy G30–G33 sprawdza tylko nowe przejście.
- **Chłodny jasny kamień albo więcej cegły w palecie**: odrzucone na makiecie, zlewały się z epoką IV i V.
- **Flaga epoki VI**: odrzucona już w ADR 0160.

## Konsekwencje

- **Gra i balans:** dla gracza bez zmian, dopóki epoki V i VI są zamknięte. Liczby są tymczasowe, do strojenia w #812.
- **Kod:** wszystkie tabele „po epoce” i „po poziomie” mają wpisy dla sześciu epok i 30 poziomów. Pilnuje tego
  `tests/test_age_six.gd`.
- **Serwer:** migracja `*_age_six_balance.sql` przenosi tablice do poziomu 30 i dodaje `private.open_ages`. Przed wgraniem
  trzeba sprawdzić, czy na projekcie nie ma już zamku z Dworem ponad 20: taki zamek zostaje i dalej się zapisuje, ale
  znaczyłoby to, że ktoś obszedł blokadę w grze.
- **Otwarcie epoki V (#1082):** poza `OPEN_COUNT` = 5 potrzebna jest migracja z `private.open_ages` = 5. Bez niej serwer
  cofnie graczom przebudowę Dworu.
- **Dane gracza:** decyzja nie dodaje pól o graczu.

## Dotknięte notatki

- [[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]]: punkty 1 i 4.
- [[Progresja budowy]], [[Epoki]], [[Balans]]: krzywa 26–30, rok 1730, donżon VI.
- [[Drzewko technologiczne]]: O16 i złoto G15.
- [[Widok zamku]]: paleta `AGE_VI`.
- [[Otwarte pytania]]: wpis w „Ustalone” z 17.12.2026.
