# ADR 0144: Nagrody PvP za reklamę: talon na zwiad i ochrona magazynu

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Zmienia:** [[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]] (rodzaje ofert za reklamę),
  [[ADR/0128-wlasna-oferta-pieczeci-reklamy|ADR 0128]] (oferty poza łącznym limitem doby)

## Kontekst

[[Model wydania]] od początku planował nagrody PvP za reklamę. Ticket #44 dzieli je na cztery części; ten ADR
obejmuje dwie z nich: wywiad (#636) i ochronę magazynu (#638). Ustalenia właścicielki są w komentarzu do #44.
Nagrody działają w PvP, więc klient nie może ich ustawić: liczy je serwer, jak łup i wynik ataku.

## Decyzja

1. Dwa nowe rodzaje `shop_offers.kind` tylko za reklamę (`ad = true`, bez pól nagrody, bez `seal`):
   **6 = talon na zwiad**, **7 = ochrona magazynu**. Migracja wstawia grupę „Nagrody PvP” z ofertami: talon 3 na
   dobę, ochrona 1 na dobę. Obie nie liczą się do łącznego limitu 15 reklam na dobę (jak pieczęć) i nie trafiają do
   Targu: `AdNet.parse_catalog` odkłada je do `Catalog.scout_offer` i `Catalog.guard_offer`.
2. **Talon na zwiad.** Po dotknięciu Zwiadu w Wyprawie obok czasu zwiadu stoi pieczęć reklamy. Nagroda po SSV to
   wiersz `ad_rewards` z `used_at = null`. Najwyżej jeden niezużyty talon: `ad_start` odmawia kodem
   `voucher_waiting`. Następny zwiad na gracza (`begin_scout`) zużywa talon (`used_at`): pewny sukces (bez strat,
   pełny raport) i zwrot kosztu zwiadu przez `castle_loot_pending`. Gra dalej zdejmuje koszt przy wysyłce, więc
   bilans zapisu się nie zmienia, a koszt wraca z najbliższym zapisem. Wymagania zwiadu (Chata tropicieli, S1,
   zwiadowcy, zasięg, jedna misja naraz) zostają. Wysyłka, która się nie udała, nie zużywa talonu. Talon nie działa
   na zamek-bota.
3. **Ochrona magazynu.** Na karcie Magazynu (poziom 1+) w prawym dolnym rogu, w ramce przy przyciskach, stoi pieczęć reklamy. Nagroda po SSV
   chroni przez GUARD_HOURS = 8 od przyznania GUARD_PROTECTED_PERCENT = 60% zapasów zamiast
   BattleResult.PROTECTED_PERCENT = 50%. W trakcie ochrony karta pokazuje czas do końca, a `ad_start` odmawia kodem
   `protection_active`. Atak zapisuje przy starcie, czy obrońca ma ochronę (`attacks.defender_guarded`, wyzwalacz,
   bez uprawnień dla gracza), więc `end_attack`, worker weryfikacji i ponowienia liczą ten sam stan. Atakujący
   ochrony nie widzi: szacunek łupu w doborze celu się nie zmienia, telefon liczy łup z 50%, a `end_attack` sprawdza
   go z 50% i przycina do limitu z 60% (dzielenie całkowite jak `BattleResult.compute_loot`). `private.attack_loot`
   liczy łup z wyniku workera od razu z 60%.
4. Nowa flaga nie powstaje: wszystko jest za flagą `ads`. Stan nagród gracz czyta z katalogu (`ad_catalog`:
   `voucher_ready`, `guard_ends_at`), tylko własny.

## Wdrożenie

Migracja `20270121100000_ad_scout_and_guard.sql` wymaga zgody właścicielki na wgranie. Edge Functions `ad_reward`
(nowe kody odmów) i `scout` (pole `voucher`) trzeba wdrożyć razem z migracją. Starsza gra nie zna rodzajów 6 i 7
(`ShopNet._reward_into` je odrzuca), więc ich nie pokaże. Panel admina (`castle_defender_admin`) potrzebuje obsługi
rodzajów 6 i 7 (nazwa, limit doby, aktywność, bez pól nagrody); kontrakt opisuje nagłówek migracji.

Gdy wejdzie G11 „Spichlerz chroniony” (65% zamiast 50%, [[Drzewko technologiczne]]), trzeba ustalić, jak łączy się
z ochroną za reklamę.

## Rozważane opcje

- **Stan nagrody w wierszu `ad_rewards`** (wybrana): bez nowej tabeli, RLS i odczyt własnych wierszy już są.
- **Osobna tabela talonów i ochron**: odrzucona, bo dubluje `ad_rewards` i wymaga nowych polityk.
- **Odrzucanie łupu ponad limit z 60%**: odrzucone, bo atakujący nie zna ochrony i jego uczciwy wynik byłby błędem.
- **Talon bez zdejmowania kosztu w grze**: odrzucone, bo bilans zapisu na serwerze liczy koszt każdego zwiadu;
  zwrot przez `castle_loot_pending` nie zmienia bilansu.

## Konsekwencje

- [[Backend PvP]]: katalog reklam ma nagrody PvP poza Targiem; łup z PvP zależy od ochrony obrońcy przy starcie ataku.
- [[Model wydania]]: wywiad i ochrona magazynu działają; sabotaż i skrócenie do ataku dalej w #44.
- Testy: `supabase/tests/database/ad_scout_guard_test.sql`, `tests/test_rewarded_ads.gd`, `tests/test_scouting.gd`,
  `tests/test_scout_server.gd`.
