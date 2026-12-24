# ADR 0236: Boty epoki VI z dziełami zewnętrznymi i fale z artylerią

- **Status:** przyjęty
- **Data:** 2026-12-24
- **Issue:** #1092

## Kontekst

Epoka VI ma już budynki obrony ([[ADR/0180-obrona-epoki-vi-stok-kazamata-reduta-fort|ADR 0180]]), piechotę, jazdę i artylerię, ale Wyprawa kończyła się
na zamku 100, a fale epoki VI były kopią epoki V. Boty nie miały dotąd badań, więc ich działa milczały
([[ADR/0141-boty-epoki-v-z-bastionami-i-fale-z-prochem|ADR 0141]]); badania obrony botów ADR 0211 zostawił poza zakresem.

## Decyzja

1. Dochodzi 20 zamków-botów epoki VI (numery 101–120, `idx` 100–119) na poziomach 26–30 (26 + ranga/4).
2. Od pierwszego zamku każdy ma 6 Bastionów, Fosę wodną, Drogę krytą z Muszkieterami, Rawelin i 3 kratki Stoku przed nią.
3. Kazamaty stoją na narożnikach zewnętrznego wału: 2 na VI.1, 3 na VI.2, 4 od VI.3. Fortów zewnętrznych i Redut jest tyle,
   ile limit gracza: po 1, od VI.3 po 2, na VI.5 po 3.
4. Załoga ma badanie O11 Otwory strzelnicze. Prochowni nie ma, więc strzelają tylko Reduty, które mają własny proch.
   Boty epok I–V zostają bez badań i bez zmian.
5. Załoga to tło epoki V rangi 10 i Woltyżerzy od pierwszego zamku, Fizylierzy od rangi 3, Grenadierzy od 6 i Kirasjerzy
   od 10. Bez artylerii w garnizonie.
6. Fala epoki VI ma skład bazowy 8 Woltyżerów, 3 Fizylierów, 3 Grenadierów, Kirasjer, Ułan, Działo 12-funtowe i Haubica.
   Towary to lista epoki V i saletra.
7. Łup liczy dotychczasowy wzór. Wszystkie liczby są tymczasowe.

## Rozważane opcje

- **Tylko O11, bez Prochowni** (wybrana): strzela Reduta, a siła ognia rośnie z rangą razem z liczbą Redut.
- **O11 i Prochownia**: odrzucona, bo naraz strzelałyby Bastiony, Kazamaty, Rawelin i Forty.
- **Bez badań, jak w epoce V**: odrzucona, bo Reduta byłaby tylko przeszkodą.
- **Artyleria w garnizonie**: odrzucona, bo machin nie ma w obronie.

## Konsekwencje

- Migracja `20270616100000_age_six_bots_and_waves.sql` i `start_attack` (`bot_idx` 0–119) idą przed wydaniem klienta.
- Epoka VI jest zamknięta (`Ages.OPEN_COUNT`, `private.open_ages`), więc gracz zobaczy te zamki i fale dopiero po otwarciu.
- Worker weryfikacji liczy zamek z tego samego kodu, więc potrzebuje packa z tą zmianą.
- Bitwa z zamkiem epoki VI jest ciężka obliczeniowo tak jak w epoce V.

## Dotknięte notatki

- [[Otwarte pytania]]
- [[Stan prac]]
- [[Backend PvP]]
- [[Słownik]]
