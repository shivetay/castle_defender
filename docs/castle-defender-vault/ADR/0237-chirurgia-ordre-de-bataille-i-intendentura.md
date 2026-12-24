# ADR 0237: Chirurgia polowa, Ordre de bataille i Intendentura

- **Status:** przyjęty
- **Data:** 2026-12-24
- **Issue:** #794

## Kontekst

Drzewko zapowiadało trzy badania wojska epoki VI: U11, U12 i G17. Opis G17 mówił o uzupełnianiu oddziałów, a w grze nie ma
osobnego uzupełniania: dobieranie do oddziału to zwykłe szkolenie. Limit oddziałów liczy się na falę
([[ADR/0168-limit-armii-z-budynkow-klas|ADR 0168]]), a plan ataku mieścił 8 kafelków.

## Decyzja

1. **G17 Intendentura** (Gospodarka, po G14) skraca każde szkolenie do 70% czasu, także nowych oddziałów i machin. Mnoży się
   z Wojewodą (razem 56%). Zlecenia z kolejki zachowują swój czas.
2. **U12 Ordre de bataille** (Użyteczne, po U9) daje +1 oddział w każdej fali: 9 zamiast 8, do 36 w 4 falach. Pomocnicy
   zostają poza limitem, a miejsca w armii i żywność dalej ograniczają całość.
3. **U11 Chirurgia polowa** (Użyteczne, po U7) zwraca 50% rannych. Liczy się najwyższy procent z U2, Szpitala i U11, bez
   sumowania. Namiot medyka dalej dodaje 15 punktów po wygranej, razem 65%.
4. Pasek planu ataku mieści 9 kafelków na ekranie 320 px. Gdy się nie mieszczą, na końcu stoi mała strzałka, która go
   przewija. Ta sama strzałka zastępuje kafelek „Dalej” na ekranie Obrona.
5. Koszt i czas badań wychodzą ze wzoru drzewka. Wszystkie liczby są tymczasowe.

## Rozważane opcje

- **G17 tylko dla dobierania do istniejących oddziałów**: odrzucona, bo wystarczyłoby założyć oddział z jedną jednostką.
- **U12 tylko w 1. fali**: odrzucona, bo limit jest wspólny dla wszystkich fal.
- **Sumowanie procentów rannych**: odrzucona, bo ze Szpitalem i namiotem wracałoby ponad 90% poległych.

## Konsekwencje

- Migracja `20270617100000_age_six_army.sql` i funkcje `launch_attack`, `start_attack` i `finish_attack` idą przed wydaniem
  klienta. Limit, procent i tempo serwer liczy z własnej kopii zamku.
- Worker weryfikacji potrzebuje packa z tą zmianą: starszy odrzuca limit 9.
- W bitwie 9. oddział z pełną rezerwą schodzi do drugiego wiersza plakietek.
- Epoka VI jest zamknięta, więc gracz zobaczy te badania dopiero po jej otwarciu.

## Dotknięte notatki

- [[Drzewko technologiczne]]
- [[Otwarte pytania]]
- [[Stan prac]]
