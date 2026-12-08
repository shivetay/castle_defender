# ADR 0120: Wóz kupca: wizyta z panelu admina i sprzedaż przez serwer

- **Status:** przyjęty
- **Data:** 2026-12-08
- **Issue:** #268 (ustalenia w komentarzu „Ustalenia” w #268; panel admina #269)

## Kontekst

Ticket #268 chce okazjonalnego handlu poza Targiem: wóz kupca przyjeżdża do zamku, ma oferty specjalne i odjeżdża.
Harmonogram, asortyment, ceny i to, czy handel jest lokalny czy na serwerze, były otwarte. [[ADR/0021-flagi-z-panelu-admina|ADR 0021]]
już przewidział dla wozu flagę `offer.merchant_wagon` z oknem czasu na zegarze serwera. Targ ([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]])
sprzedaje przez serwer (`shop_claim` → `claim_offer`) grupy po 3 oferty z panelu admina, a cenę w złocie ma dziś tylko
generał ze sklepu ([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]]). Klient nie jest zaufany ([[Serwer]]).

## Decyzja

1. **Wizytę ustawia właścicielka** w nowej zakładce „Wóz” panelu admina: flaga `offer.merchant_wagon` włączona i z OBOMA
   końcami okna (`starts_at`, `ends_at`). Wizyta trwa, gdy czas serwera jest w oknie (oba końce włącznie). Flaga bez
   końca okna to nie wizyta. Losowego harmonogramu z seeda ani powiązania z eventami (#58) na razie nie ma.
2. **Oferty wozu to jedna grupa sklepu** z `shop_groups.merchant = true` (najwyżej jedna żywa), miejsca 1–3, te same
   rodzaje co w Targu (surowiec, pakiet, skrócenie budowy, generał), bez ofert za reklamę. Treść, ceny i ilości ustawia
   zakładka „Wóz”; w kodzie nie ma liczb balansu. Grupa nie przechodzi między wozem a Targiem (`merchant` bez UPDATE).
3. **Cena w złocie z gry jest opcjonalna przy każdej ofercie wozu** (`price_gold` null albo od 1). Poza generałem cenę
   może mieć tylko oferta wozu (`price_merchant_only`), więc Targ działa jak dotąd.
4. **Każdą ofertę wozu kupuje się raz na wizytę**: odbiór tej oferty od `starts_at` wizyty kończy się `bought`.
   Odnowienie oferty (`cooldown_minutes`) w wozie się nie liczy; panel wpisuje tam 43200.
5. **Sprzedaje serwer**, tą samą drogą co Targ (`shop_claim` → `claim_offer`): oferta wozu tylko w czasie wizyty
   (`offer_unavailable`), złoto sprawdzone w zapisie zamku razem z łupem czekającym (`no_gold`), towar i cena (jako
   ujemne złoto) w `castle_loot_pending`, jak przy generale ze sklepu. Gra czyta wóz przez `public.merchant_catalog()`
   (oferty, cena, „kupione w tej wizycie”, koniec wizyty, czas serwera), Targ (`shop_catalog`) grupy wozu nie pokazuje.
6. **W grze** na czas wizyty przy Targu stoi narysowany w kodzie wóz z kupcem. Dotknięcie wozu otwiera panel Targu
   w trybie wozu: wstęga „Wóz kupca”, bez zakładek i pinezek, „Odjeżdża za …”, „Kup N Zł” albo „Kupione”.
   Po odjeździe lista znika. Wiki dopisuje wóz w haśle Targu.

## Rozważane opcje

- **Wizyta z flagi i panelu admina** (wybrana): czas serwera, zmiana zegara telefonu nic nie daje, bez wymyślania
  harmonogramu.
- **Losowe wizyty z seeda gracza i dnia**: odrzucona na teraz; trzeba by ustalić częstotliwość i sprawdzać ją na serwerze.
- **Tylko z eventem (#58)**: odrzucona; eventów jeszcze nie ma.
- **Handel lokalny w kliencie**: odrzucona; klient nie jest zaufany, a nagrody liczy serwer.
- **Osobna tabela ofert wozu**: odrzucona; grupa sklepu z kolumną `merchant` używa tego samego odbioru, RLS i panelu.
- **3 stałe oferty w kodzie gry**: odrzucona; zmiana oferty wymagałaby nowego APK.
- **Cena zawsze albo nigdy**: odrzucona; opcjonalna cena daje i okazje za darmo, i handel.
- **Odnowienie jak w Targu**: odrzucona; gracz kupowałby to samo w kółko przez całą długą wizytę.

## Konsekwencje

- Migracja `20261228100000_merchant_wagon.sql`: kolumna `merchant`, wyzwalacz `shop_offers_merchant`, `price_gold` przy
  każdym rodzaju (tylko w wozie), `private.merchant_visit()`, `public.merchant_catalog()`, nowe `shop_catalog()`,
  `claim_offer()` i `private.ruler_gold_left()`. Edge Function `shop_claim` zna błąd `bought`. Migrację wgrywa się przed panelem z zakładką „Wóz”.
- Panel admina (`castle_defender_admin`): zakładka „Wóz” z terminem wizyty (flaga) i 3 ofertami; flaga wozu znika
  z listy flag, żeby nie było dwóch miejsc do jednej rzeczy.
- Gracz bez nowej wersji gry nie widzi wozu i Targ działa jak dotąd.
- Górna granica złota (`private.ruler_gold_left`) odejmuje każdą zapłaconą cenę (generał i wóz), więc zapis zamku
  nie odda sobie złota wydanego u kupca. Tę samą funkcję zmienia otwarty PR #913 (Dar władcy): kto wchodzi na `main`
  drugi, składa obie zmiany w jednej wersji funkcji. Bilans generałów (`private.checked_generals`) dalej liczy tylko
  cenę generała; całego złota pilnuje górna granica.
- Dane gracza: bez nowych pól; zakup zapisuje się w `shop_claims` jak w Targu i kasuje się z kontem.

## Dotknięte notatki

- [[Ekonomia i złoto]]: wiersz „Wóz kupca” w wydatkach złota.
- [[Otwarte pytania]]: wpis w „Ustalone” z datą 08.12.2026 i #268.
