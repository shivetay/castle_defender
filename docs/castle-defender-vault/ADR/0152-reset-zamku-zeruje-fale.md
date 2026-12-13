# ADR 0152: „Zacznij od nowa” zeruje fale Oblężenia

- **Status:** przyjęty
- **Data:** 2026-12-13
- **Rozszerza:** [[ADR/0050-reset-zamku-na-serwerze|ADR 0050]] (zmienia zdanie o nagrodach za fale raz na konto)

## Kontekst

[[ADR/0050-reset-zamku-na-serwerze|ADR 0050]] zostawiał wygrane fale po resecie: nagrody były raz na konto. Telefon
po resecie zaczynał od fali 1, a serwer (`private.pve_progress`) dalej pamiętał wygrane i odrzucał start (`wave_done`).
Właścicielka zgłosiła to jako błąd: po resecie fale też mają się zerować. Start sezonu już tak działa
([[ADR/0107-zerowanie-zamkow-na-start-sezonu|ADR 0107]]).

## Decyzja

1. Po „Zacznij od nowa” postęp fal liczy się od resetu: Oblężenie od fali 1, z nagrodami.
2. Licznik nagradzanych fal po samouczku ([[ADR/0104-nagrody-fal-po-samouczku|ADR 0104]]) zaczyna od zera, a fala
   w toku przepada.
3. Limity zostają: 10 startów na 10 minut, 5 nagrodzonych fal po samouczku na 24 h, reset raz na 10 minut.

## Rozważane opcje

- **Zerowanie fal razem z zamkiem** (wybrana): jak przy starcie sezonu.
- **Nagrody raz na konto, jak dotąd:** odrzucona, bo nowy zamek nie może grać w Oblężenie od początku.

## Konsekwencje

- Gracz może po każdym resecie zebrać nagrody pięciu fal samouczka jeszcze raz. Nie kumuluje ich: kolejny reset
  kasuje zamek z surowcami i złotem.
- Ryzyko konta-farmy ([[ADR/0024-fale-pve-limit-ekonomiczny|ADR 0024]]): surowce z fal po resecie może złupić inne
  konto, a reset da się powtarzać co 10 minut. Cel w PvP jest losowany, więc nie da się go wskazać wprost. Właścicielka
  przyjęła to ryzyko: bez dodatkowej blokady nagród (13.12.2026).
- Serwer: migracja `20270205100000_reset_waves.sql`. Przebiegi fal zostają w bazie, więc limity liczą się dalej.
  Nowych kolumn ani danych gracza nie ma.

## Dotknięte notatki

- [[Ekonomia i złoto]]: nagrody fal liczą się od resetu.
- [[Serwer]]: reset zaczyna Oblężenie od pierwszej fali.
