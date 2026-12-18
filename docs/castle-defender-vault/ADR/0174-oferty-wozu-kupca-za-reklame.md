# ADR 0174: Oferty wozu kupca za reklamę

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** brak (prośba właścicielki)
- **Zmienia:** [[ADR/0120-woz-kupca-wizyta-z-panelu-admina|ADR 0120]] (punkt 2: wóz bez ofert za reklamę)

## Kontekst

Wóz kupca sprzedawał trzy oferty tylko za złoto z gry, a baza odrzucała w jego grupie ofertę za reklamę
(`merchant_no_ads`). Właścicielka chce, żeby oferty wozu były za reklamę. Reklamy z nagrodą mają już swoją drogę:
nonce, SSV AdMob i nagrodę z serwera ([[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]]).

## Decyzja

1. Każda oferta wozu jest albo za złoto, albo za reklamę; wybiera to panel admina bez nowego APK. Docelowo wszystkie
   trzy oferty są za reklamę.
2. Za reklamę wóz daje surowiec, pakiet albo skrócenie budowy (rodzaje 0, 1, 2), bez pieczęci, ×2, talonu i ochrony.
3. Każdą ofertę bierze się **raz na wizytę**, wspólnie dla złota i reklamy (odbiór w `shop_claims` od `starts_at`).
   Nonce serwer wydaje tylko w czasie wizyty. Reklama obejrzana po odjeździe wozu daje nagrodę, ale z kilku nonce
   przechodzi tylko jedna.
4. Reklamy z wozu są poza limitem doby: `daily_limit` oferty w wozie się nie liczy (panel wpisuje 1, bo wymaga go CHECK),
   a łączny limit doby ich nie obejmuje, jak przy pieczęci ([[ADR/0128-wlasna-oferta-pieczeci-reklamy|ADR 0128]]).
5. Gracz bez reklam (flaga `ads` wyłączona, brak wtyczki) widzi ofertę z przygaszonym „Niedostępne”.
6. Starsza gra nie widzi ofert wozu za reklamę: `merchant_catalog` podaje je tylko z `p_ads = true`, a `ad_catalog`
   nie podaje ich nigdy.

## Rozważane opcje

- **Reklama zamiast złota, wybór w panelu** (wybrana): prosta karta z jednym przyciskiem i zmiana bez APK.
- **Złoto i reklama na jednej karcie**: odrzucone, bo przycisk ma 86 px, a dwa wyjścia komplikują „raz na wizytę”.
- **Limit doby jak w Targu**: odrzucony; „raz na wizytę” już ogranicza gracza do 3 reklam na wizytę.
- **Liczenie do łącznego limitu doby**: odrzucone, bo wóz odbierałby graczowi reklamy z Targu.
- **Ukrywanie ofert bez reklam**: odrzucone, bo wóz stałby pusty.

## Konsekwencje

- Migracja `20270227110000_merchant_ads.sql`: `shop_offer_merchant_check`, `ads_used_today`, `ad_start`, `ad_grant`,
  `ad_catalog` i `merchant_catalog(p_ads)`. Edge Function `ad_reward` zna błąd `bought`.
- **Kolejność:** migracja i funkcja `ad_reward`, panel admina, wydanie gry, a dopiero na końcu przełączenie ofert na
  reklamę. Kto nie zaktualizuje gry, po przełączeniu wszystkich ofert nie znajdzie w wozie żadnej.
- Przy prawie pełnym magazynie serwer przycina nagrodę do wolnego miejsca (jak w ADR 0074), a oferta i tak jest
  odebrana do końca wizyty.
- Złoto przestaje być wydatkiem w wozie, gdy wszystkie oferty są za reklamę.
- Dane gracza: bez nowych pól.

## Dotknięte notatki

- [[Ekonomia i złoto]]: wiersz „Wóz kupca”.
- [[Backend PvP]]: oferty wozu w opisie reklam.
- [[Otwarte pytania]]: wpis w „Ustalone”.
