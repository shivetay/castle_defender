# ADR 0166: Ochrona nowego gracza przez 24 h

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0181-slabe-zamki-i-ochrona-do-gotowosci|ADR 0181]] (ochrona do gotowości zamku, 5. fala jej nie kończy)
- **Data:** 2026-12-15
- **Issue:** #1124, #329

## Kontekst

Nowy gracz mógł zostać zaatakowany zaraz po nazwaniu zamku. Tarcza (`shields`) daje 8 h dopiero po przegranej
obronie, a #329 prosiło o brak ataków do końca samouczka. Właścicielka chce też, żeby gracz, który wyłącza
samouczek, wiedział, że traci ochronę, i musiał się na to zgodzić.

## Decyzja

1. Ochrona trwa 24 h od pierwszego zapisu zamku na serwerze, raz na konto. Reset zamku i nowy sezon jej nie odnawiają.
2. Kończy się wcześniej, gdy gracz wygra 5. falę samouczka, wyłączy samouczek albo zacznie atak na innego gracza
   (także Odwet). Ataki na zamki-boty jej nie kończą, bo prowadzi do nich samouczek.
3. Chroniony gracz nie jest celem doboru, zwiadu ani startu ataku. Odwet omija ochronę jak tarczę.
4. Wyłączenie samouczka (okno po onboardingu i Ustawienia) pokazuje ostrzeżenie. Odmowa zostawia samouczek włączony.
   Ponowne włączenie nie przywraca ochrony. Ostrzeżenia nie ma, gdy serwer mówi, że ochrona już się skończyła.
5. Atak na gracza (także Odwet) też najpierw ostrzega, dopóki trwa ochrona: „Wróć” niczego nie startuje i ochrona zostaje.
6. Gracze, którzy mieli zamek przed migracją, ochrony nie dostają.

## Rozważane opcje

- **Osobna tabela `newcomer_protection`** (wybrana): koniec ochrony nie rusza 8 h tarczy po obronie, a wiersz
  zostaje po resecie, więc ochrony nie da się odnowić.
- **Wpis w `shields`**: odrzucone. Wyłączenie samouczka kasowałoby też tarczę po ataku, a sezon kasuje wiersze.
- **Do końca samouczka bez limitu czasu** (dosłownie #329): odrzucone. Gracz, który nie kończy samouczka, byłby
  chroniony na zawsze.
- **Pełne 24 h także po ukończeniu samouczka**: odrzucone przez właścicielkę.
- **Samo ostrzeżenie bez ochrony**: odrzucone, mówiłoby nieprawdę.

## Konsekwencje

- Kod: migracja `20270218100000_newcomer_protection.sql` (tabela, wyzwalacze na `castles`, `attacks`
  i `pve_wave_runs`, dwa RPC, `private.match_candidates`), `NewcomerNet`, `TutorialPrompt`, `SettingsPanel`.
- Bezpieczeństwo: klient może ochronę tylko skończyć i tylko własną (polityki RLS wymagają `until <= now()`).
- Koniec ochrony po wyłączeniu albo ukończeniu samouczka (także 5. falą bez sieci) czeka w profilu telefonu
  z id konta, aż serwer go potwierdzi. Nie cofa go ponowne włączenie samouczka i nie działa na inne konto.
- Migracja musi być na produkcji przed wydaniem gry: bez niej ostrzeżenie mówi o ochronie, której nie ma.
- Dane gracza: chwila końca ochrony, znika z kontem.

## Dotknięte notatki

- [[Backend PvP]]: warunki doboru.
- [[Otwarte pytania]]: wpis w „Ustalone”.
