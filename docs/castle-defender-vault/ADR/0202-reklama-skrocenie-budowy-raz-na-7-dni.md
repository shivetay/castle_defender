# ADR 0202: Oferta Targu za reklamę z odnowieniem: skrócenie budowy o 4 h raz na 7 dni

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** brak (prośba właścicielki)
- **Zmienia:** [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]] (punkt 3: oferta za reklamę bez odnowienia)

## Kontekst

Właścicielka chce w Targu oferty skracającej budowę o 4 h za reklamę, która odnawia się raz na 7 dni. Skrócenie o N minut
za reklamę już jest (rodzaj 2, bez górnej granicy, [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]]),
ale oferta za reklamę miała tylko limit doby, a CHECK wymagał pustego `cooldown_minutes`.

## Decyzja

1. **Odnowienie przy reklamie**: oferta Targu za reklamę może mieć `cooldown_minutes` (60..43200) obok `daily_limit`.
   Liczy się od ostatniej nagrody (`ad_rewards.granted_at`), na zegarze serwera, a nie od stałego dnia tygodnia.
2. **Startowa oferta** z migracji: grupa „Raz w tygodniu” z ofertą „Przyspieszenie tygodnia” (rodzaj 2, 240 min,
   `daily_limit` 1, odnowienie 10080 min). Panel admina może ją zmienić albo dodać kolejne takie oferty.
3. **Łączny limit doby**: reklama liczy się do niego jak każda oferta Targu.
4. **Jedna nagroda**: odnowienie sprawdza `ad_start` (błąd `cooldown`) i jeszcze raz `ad_grant` pod blokadą wiersza
   gracza, więc z kilku nonce wydanych przed pierwszą nagrodą przechodzi jedna.
5. **Bez odnowienia**: pieczęć, nagrody PvP (rodzaje 6, 7) i wóz kupca (`merchant_no_cooldown`).
6. **Ostrzeżenie w grze**: gdy budowie w toku zostało mniej, niż daje skrócenie z odnowieniem, przed reklamą
   okienko „Do końca budowy: …, reszta skrócenia przepadnie”. Nadmiar dalej przepada (ADR 0053). Przycisk
   Reklama w Kolejce bierze tylko oferty bez odnowienia.
7. **Bez nowej flagi**: działa pod flagą `ads`, a ofertę włącza i wyłącza panel admina.

## Rozważane opcje

- **Odnowienie przy ofercie za reklamę** (wybrana): ogólne, ustawiane w panelu bez APK, ten sam model co zwykłe oferty.
- **Jedna stała oferta w kodzie**: odrzucona, bo każda zmiana wymagałaby wydania.
- **Reset w poniedziałek**: odrzucony; „7 dni od odbioru” jest prostsze i takie samo jak w zwykłych ofertach.
- **Poza łącznym limitem doby**: odrzucone; to zwykła oferta Targu, a raz w tygodniu prawie nic z limitu nie bierze.

## Konsekwencje

- Migracja `20270512100000_ad_weekly_build.sql`: CHECK `shop_offers_ad`, wyzwalacz wozu, `private.ad_ready_at`,
  `ad_start`, `ad_grant` i `ad_catalog` z kolumnami `cooldown_minutes` i `ready_at`. Edge Function `ad_reward` zna
  błąd `cooldown`. Testy: `supabase/tests/database/ad_weekly_build_test.sql`, `tests/test_rewarded_ads.gd`.
- Starsza gra nie zna odnowienia: pokaże ofertę jak reklamę z limitem 1 na dobę, a serwer odmówi z `cooldown`.
- Panel admina (`castle_defender_admin`) potrzebuje pola odnowienia przy ofercie za reklamę (osobny PR).
- Dane gracza: bez nowych pól.

## Dotknięte notatki

- [[Backend PvP]]: oferty za reklamę z odnowieniem.
- [[Otwarte pytania]]: wpis w „Ustalone”.
