# ADR 0074: Reklamy z nagrodą: AdMob, SSV i oferty z panelu admina

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #33 (ustalenia w komentarzu „Ustalenia” w #33)

## Kontekst

[[Model wydania]] zakłada, że jedyne reklamy w grze to reklamy z nagrodą, które gracz włącza sam. Nagrodę
przyznaje serwer po weryfikacji AdMob SSV ([[Backend PvP]]). Tabela `ad_rewards` z RLS istniała od migracji init,
ale nic do niej nie pisało. Sklep w Targu ma już oferty z panelu admina z odbiorem przez serwer
([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]], [[ADR/0053-sklep-pakiety-i-skrocenie-budowy|ADR 0053]]),
w tym kredyt czasu budowy `private.castle_build_bonus`. Serwer liczy górną granicę produkcji przy każdym zapisie
zamku (`economy_growth`), więc ×2 surowca musi znać ten bilans. Klient nie jest zaufany ([[Serwer]]).

## Decyzja

1. **Usługi**: Google Mobile Ads SDK (tylko format rewarded) i Google UMP (okno zgód RODO), uprawnienie `AD_ID`.
   Do Google trafia identyfikator reklamowy urządzenia oraz w SSV `user_id` (UUID gracza) i `custom_data` (nonce).
   Opis danych idzie do PR i polityki prywatności.
2. **Przepływ**: gra prosi Edge Function `ad_reward` (POST z JWT) o jednorazowy nonce. `ad_start` sprawdza flagę
   `ads`, ofertę, limity, zamek i warunek rodzaju. Potem gra pokazuje reklamę z `user_id` i `custom_data`. AdMob woła
   `ad_reward` (GET), a funkcja sprawdza podpis ECDSA kluczami Google i woła `ad_grant`. Nagroda przechodzi jeden raz
   na `transaction_id` i na nonce. Nonce należy do gracza i oferty i żyje 60 minut. Gra czyta własny wiersz
   `ad_rewards` przez około 30 s i niczego nie dolicza sama. Obejrzenie bez potwierdzenia i odmowa nie zużywają limitu.
3. **Oferty z panelu admina**: ofertami za reklamę są wiersze `shop_offers` z `ad = true` i `daily_limit` (od 1)
   zamiast odnowienia (`cooldown_minutes` puste). Leżą w grupach jak zwykłe oferty. Zwykły sklep ich nie pokazuje
   i nie odbiera (`shop_catalog`, `claim_offer`), a gra czyta je z `ad_catalog`. Od
   [[ADR/0202-reklama-skrocenie-budowy-raz-na-7-dni|ADR 0202]] oferta Targu za reklamę może mieć też odnowienie.
4. **Rodzaje** (`kind`):
   - 0: surowiec, także złoto;
   - 1: pakiet;
   - 2: skrócenie o N minut;
   - 3: skrócenie o `build_percent` procent pozostałego czasu zlecenia w toku, najmniej `build_minutes` minut (tylko
     reklama);
   - 4: ×2 produkcji surowca przez `boost_minutes` minut; surowiec z oferty albo wybór gracza: drewno, kamień albo
     żywność (tylko reklama).

   Kopia nagrody trafia do `shop_claims`, więc złoto z reklam wlicza się do `ruler_gold_left`.
5. **×2 produkcji**: okna w `public.castle_boosts`. Kolejna reklama na ten sam surowiec przedłuża okno od jego
   końca, a mnożnik się nie kumuluje. Okno działa offline. Wyzwalacz zapisu zamku dolicza produkcję jeszcze raz
   za część czasu od poprzedniego zapisu, która wypada w oknie.
6. **Skrócenie budowy** działa tylko na zlecenie w toku, przez `castle_build_bonus`; nadmiar przepada. Pozostały
   czas serwer liczy z zapisanego zamku: czas zlecenia w toku minus kredyt czasu budowy i czas od zapisu.
   Skrócenie badań to osobny ticket.
7. **Limity**: `daily_limit` na ofertę i łącznie 15 reklam na gracza w dobie (od [[ADR/0149-lacznie-30-reklam-na-dobe|ADR 0149]]: 30). Doba to doba kalendarzowa
   Europe/Warsaw na zegarze serwera. Najwyżej 10 nonce bez rozstrzygnięcia w 10 minut.
8. **Bez górnych granic wartości** w ofertach, także zwykłych (zmiana ADR 0014 i 0053). Zostają dolne granice,
   procent 1..100, odnowienie zwykłej oferty 60..43200 minut i skrócenie zwykłej oferty nie dłuższe niż jej odnowienie.
9. **Pełny magazyn**: gra nie pokazuje reklamy, a nonce wymaga miejsca. Gdy przy SSV miejsca brakuje, serwer
   przycina ilość. Gdy nie mieści się nic, odmowa `storage_full`.
10. **Startowe oferty** z migracji: grupa „Reklamy” z „Przyspieszeniem budowy” (−25%, min. 15 min, 6 dziennie)
    i „Podwójnymi zbiorami” (×2 na 60 min z wyborem surowca, 3 dziennie).
11. **Flaga `ads`** z panelu admina (rodzaj feature) jest domyślnie wyłączona. Bez niej gra nie pokazuje reklam,
    a serwer nie wydaje nonce. Nagroda za reklamę obejrzaną przed wyłączeniem flagi i tak przechodzi.
12. **Konfiguracja AdMob**: App ID i id jednostki są w `config/admob.cfg` (w `.gitignore`). Bez tego pliku eksport
    używa testowych id Google. Jedna jednostka rewarded obsługuje wszystkie oferty. Sekret `ADMOB_AD_UNITS`
    w Edge Function pomija callbacki z cudzych jednostek.
13. **Kolejność PR-ów** (stos gałęzi): serwer, wtyczka Androida `dunhold_ads`, klient (Targ i ekonomia), formularz
    w `castle_defender_admin`. Migracja wchodzi przed panelem i klientem.

## Rozważane opcje

- **Nonce przed reklamą i odpytywanie wyniku** (wybrana): AdMob woła serwer, nie telefon, więc gra musi się
  dowiedzieć o nagrodzie. Nonce wiąże callback z graczem i ofertą, a limit sprawdzony przy wydaniu nonce nie pokazuje
  reklamy, która niczego nie da.
- **Nagroda z callbacku SDK w telefonie**: odrzucona, bo klient nie jest zaufany.
- **Oferty za reklamę w osobnej tabeli**: odrzucona. Grupy, sloty, ikony, archiwum i kopia nagrody w `shop_claims`
  (złoto w budżecie złota) już są w sklepie. Wystarczy kolumna `ad` i limit doby.
- **Na sztywno tylko dwie nagrody z ticketu**: odrzucona przez właścicielkę. Nagrody za reklamy dodaje się w panelu
  admina, także sztywną ilość złota albo surowca.
- **Górne granice wartości (złoto 100, surowce 2000, skrócenie 240 min)**: zniesione przez właścicielkę. Sklep ma
  móc dać nawet „kosmiczną” ofertę.
- **Skrócenie budowy i badań**: na razie tylko budowa, jak w ADR 0053; badania osobnym ticketem.
- **Kumulacja ×2 przy kolejnej reklamie (×4)**: odrzucona. Kolejna reklama przedłuża okno.
- **Doba UTC albo ruchome 24 h**: odrzucone, bo gracze są głównie w Polsce. Doba Europe/Warsaw resetuje się
  o północy gracza.
- **Odmowa `storage_full` przy SSV zamiast przycięcia**: odrzucona, bo gracz już obejrzał reklamę.

## Konsekwencje

- Migracja `20261204170000_ad_rewards.sql` z testami `ad_rewards_test.sql`; testy sklepu i flag pomijają
  startową grupę i flagę z migracji.
- Edge Function `ad_reward` ma `verify_jwt = false`, bo GET woła AdMob. Ochroną jest podpis Google, nonce gracza
  i unikalny `transaction_id`.
- Starszy klient nie widzi ofert za reklamę (`shop_catalog` je pomija), więc wydanie nie podnosi `min_code`.
  Do aktualizacji klienta stary `ShopNet` przycina w widoku ilości ponad 100 złota i 2000 surowca, choć serwer daje
  pełną ilość.
- Nowe dane o graczu: nonce z ofertą, wybranym surowcem, statusem, powodem odmowy i `transaction_id` AdMob oraz
  okna ×2. Kasują się z kontem. Nonce bez nagrody starsze niż doba kasuje kolejne `ad_start` gracza.
- Migracje i funkcje na projekt w chmurze wgrywa się tylko za zgodą właścicielki. W konsoli AdMob trzeba ustawić
  adres SSV `…/functions/v1/ad_reward` i włączyć flagę `ads` dopiero po wydaniu klienta z reklamami.

## Dotknięte notatki

- [[Model wydania]]: nagrody MVP i zasady z linkiem do tego ADR-a.
- [[Backend PvP]]: przepływ SSV z nonce i `ad_catalog`.
- [[Ekonomia i złoto]]: złoto z reklam z panelu admina, bez stałej z propozycji.
- [[Balans]]: wiersz Sklep bez górnych granic, reklamy w sklepie.
- [[Otwarte pytania]]: wpis w „Ustalone”.
