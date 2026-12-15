# ADR 0162: Zwiadowany gracz zostaje w celach Wyprawy, zwiad tylko na gracza, którego można zaatakować

- **Status:** przyjęty
- **Data:** 2026-12-15
- **Issue:** brak (prośba właścicielki)

## Kontekst

Cele Wyprawy losują się przy każdym szukaniu ([[ADR/0154-dobor-najblizsze-elo|ADR 0154]]), więc gracz, na którego
poszedł zwiad, po „Losuj” mógł zniknąć z listy, a raport przepadał. Zwiad sprawdzał tylko epokę: dało się go wysłać
na gracza z tarczą, niedawno zaatakowanego albo spoza zasięgu Elo, czyli na kogoś, kogo nie da się zaatakować.

## Decyzja

1. Pierwsza karta gracza w Wyprawie to ostatnio zwiadowany gracz, także gdy zwiad jest w drodze i po „Losuj”.
   Pozostałe dwa miejsca losują się jak dotąd. Zastępuje go dopiero następny zwiad na gracza.
2. Zwiad na gracza przyjmuje tylko cel, którego start ataku teraz przyjmie: ta sama epoka, bez tarczy, bez ataku
   w weryfikacji, bez mojego ataku w 24 h, w zasięgu Elo. Wyjątek: napastnik z otwartym Odwetem
   ([[ADR/0105-odwet|ADR 0105]]), bo jego można zaatakować mimo tarczy i Elo. Odmowa nic nie kosztuje i nie zużywa talonu.
3. Zwiad niczego nie omija. Gdy zwiadowany dostanie tarczę albo przestanie być dostępny z innego powodu już po zwiadzie,
   jego karty nie ma, a wraca, gdy znów można go zaatakować.
4. Pamięcią jest ostatnia misja w `private.scout_missions`. Misje znikają po 7 dniach
   ([[ADR/0039-retencja-danych-atakow|ADR 0039]]), więc bez nowego zwiadu pierwsza karta trwa najdłużej tyle.

Zmienia zdanie ADR 0154, że zwiad nie sprawdza Elo.

## Rozważane opcje

- **Pierwsza karta z serwera, tylko wśród dostępnych celów** (wybrana): dane karty są świeże, działa na obecnych
  wersjach gry, a start ataku dalej przyjmuje dokładnie to, co dobór może pokazać.
- **Cel zapamiętany w telefonie**: odrzucone. Karta miałaby stare dane, a start ataku i tak mógłby ją odrzucić.
- **Zwiadowany omija zasięg Elo**: odrzucone. Klient sam podaje id celu zwiadu, więc mógłby wybrać najsłabszy zamek epoki.
- **Wszyscy zwiadowani z ostatnich 24 h**: odrzucone. Trzy zwiady zajęłyby całą listę i „Losuj” nic by nie zmieniało.
- **Osobna tabela bez limitu 7 dni**: odrzucone. Nowe dane o graczu dla rzadkiego przypadku tygodnia bez zwiadu.

## Konsekwencje

- Kod: migracja `20270215100000_scouted_target.sql` (`private.scout_target_open`, `begin_scout`, `match_targets`),
  testy `scouted_target_test.sql`. Klient bez zmian poza Wiki: odmowa to znany kod `target_out_of_range`.
- Bezpieczeństwo: warunki liczy serwer, funkcja w `private` jest tylko dla `service_role`.
- Dane graczy: bez nowych pól.

## Dotknięte notatki

- [[Backend PvP]]: wiersz „Dobór przeciwnika”.
- [[Otwarte pytania]]: wpis w „Ustalone”.
- [[ADR/0154-dobor-najblizsze-elo|ADR 0154]]: linia „Zmieniony przez”.
