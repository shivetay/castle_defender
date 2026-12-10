# ADR 0128: Własna oferta pieczęci reklamy, poza Targiem i łącznym limitem doby

- **Status:** przyjęty
- **Data:** 2026-12-10
- **Zmienia:** [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]] (łączny limit 15 reklam na dobę)

## Kontekst

Pieczęć reklamy pod portretem władcy (#921, „wesprzyj twórcę”) pokazywała reklamę za pierwszą wolną ofertę z katalogu
reklam Targu. Właścicielka obejrzała dwie reklamy z pieczęci i zobaczyła, że limit doby oferty złota w Targu spadł
o dwa. Pieczęć nie może zużywać ofert z Targu.

## Decyzja

1. Pieczęć ma własne oferty: wiersze `shop_offers` z `ad = true` i nową kolumną `seal = true` (CHECK: `seal` tylko
   przy `ad`). Ustawia je panel admina jak inne oferty za reklamę; nagroda i własny `daily_limit` są jak w ADR 0074.
2. Targ nie pokazuje ofert pieczęci: `ad_catalog` podaje `seal`, a `AdNet.parse_catalog` odkłada je do
   `Catalog.seal_offers`, poza grupy Targu. Pieczęć (`ShopPanel.quick_ad_offer`) bierze tylko oferty pieczęci.
3. Osobny limit (decyzja właścicielki): reklamy z pieczęci nie liczą się do łącznego limitu AD_DAILY_TOTAL = 15
   (`private.ads_used_today(..., null)`, `total_today` w `ad_catalog`), a łączny limit Targu nie blokuje pieczęci
   (`ad_start`, `ad_grant`). Pieczęć ogranicza tylko `daily_limit` jej oferty.
4. Bez oferty pieczęci w katalogu pieczęć jest ukryta (nie przygaszona), żeby nie świeciła pusta przed
   konfiguracją w panelu admina.

## Wdrożenie

Migracja `20270110100000_ad_seal_offer.sql` wymaga zgody właścicielki na wgranie. Starsza gra nie zna `seal`:
pokaże oferty pieczęci w Targu i może wziąć ofertę Targu do pieczęci, dopóki gracz nie zaktualizuje gry. Panel admina
(`castle_defender_admin`) potrzebuje przełącznika „Pieczęć” przy ofercie za reklamę.

Drobna niespójność: zarchiwizowanej dziś oferty pieczęci RLS nie pokazuje graczowi, więc `total_today` w katalogu
policzy jej dzisiejsze reklamy do łącznego licznika. Serwer (`ads_used_today`, SECURITY DEFINER) liczy poprawnie,
a licznik wraca do normy następnej doby.

## Rozważane opcje

- **Własna oferta pieczęci w panelu admina** (wybrana): Targ nietknięty, nagroda i limit ustawiane bez APK.
- **Reklama bez nagrody, samo wsparcie**: odrzucone przez właścicielkę.
- **Tylko klient, pieczęć pomija oferty z Targu**: odrzucone, bo zależy od układu grup w panelu i nie rozdziela
  limitów na serwerze.

## Konsekwencje

- [[Backend PvP]]: katalog reklam ma oferty pieczęci poza Targiem.
- Testy: `supabase/tests/database/ad_seal_offer_test.sql`, `tests/test_rewarded_ads.gd`.
