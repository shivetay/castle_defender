# ADR 0167: Płatności na serwerze: zgoda przed zapłatą, nowe limity, zakup w każdej chwili, retencja

- **Status:** przyjęty
- **Uściślenie (19.12.2026, #1217):** pkt 2, 4 i 5 dotyczą złota. Władca za pieniądze nie ma limitu tygodnia ani sezonu
  (kupuje się go raz), a zwrot go zabiera ([[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]])
- **Zmiana (28.12.2026, #1204):** limit sezonu z pkt 2 i produkty z pkt 8 zmienia [[ADR/0249-paczki-zlota-500-i-1000-limit-3000|ADR 0249]]
- **Data:** 2026-12-15
- **Issue:** #893

Zmienia część [[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]: pkt 3 (limit tygodnia),
pkt 4 (limit sezonu) i pkt 5 (przerwa 48 h). Doprecyzowuje pkt 8–11. Reszta ADR 0116 obowiązuje.

## Kontekst

ADR 0116 ustalił weryfikację zakupu na serwerze, ale zostawił pytania: co z zapłatą, która przyszła po
przekroczeniu limitu albo po wyłączeniu flagi, jak policzyć limit między sezonami, jak sprawdzić płatności przed
włączeniem ich dla wszystkich i jak pogodzić dowód księgowy z usunięciem konta. Tabela `entitlements` już istnieje
([[ADR/0157-kosmetyka-proporzec-ligi-i-zestawy-portretu|ADR 0157]]). Google sam zwraca pieniądze, gdy zakup nie
zostanie potwierdzony w 3 dni.

## Decyzja

1. **Kupować można w każdej chwili**, także bez trwającego sezonu i w ostatnich 48 h. Przerwa z ADR 0116 znika. Karta
   oferty ostrzega, że złoto przepadnie z końcem sezonu (#894).
2. **Limity:** najwyżej **1000 kupionego złota na sezon** i **każda paczka najwyżej 6 razy w tygodniu**. Obie liczby
   zmienia panel admina. Tydzień zaczyna się w poniedziałek o 00:00 czasu polskiego. Sezon liczy się od końca
   poprzedniego, więc zakupy między sezonami wchodzą do limitu następnego. Zwrot nie oddaje limitu.
3. **Zgoda przed zapłatą.** Serwer sprawdza flagę, logowanie Google, blokadę i limity, zanim gracz zapłaci, i zapisuje
   zgodę. Jej id idzie do Google jako `obfuscatedProfileId`, obok `obfuscatedAccountId`. **Opłacony zakup ze zgodą
   zawsze daje złoto**, także po wyłączeniu flagi. Zakup bez zgody nie daje złota ani potwierdzenia, więc Google zwraca
   pieniądze po 3 dniach; taki zwrot nie liczy się do blokady.
4. **Złoto raz na token.** Przyznaje je telefon albo powiadomienie Google (RTDN), co pierwsze. Płatność w toku nic nie
   daje do zaksięgowania; zaksięgowana w nowym sezonie idzie do nowego zamku i nowego limitu. Złoto kupione już
   w nowym sezonie przechodzi przez zerowanie zamku, które czekało na koniec ataku. Do tego zerowania Targ nie
   przyjmuje złota (`season_reset_pending`), bo cena obciążyłaby nowy zamek.
5. **Zwroty.** 3 zwroty w sezonie blokują zakupy, dopóki admin nie zdejmie blokady. Zwrot za złoto nie zabiera złota.
6. **Konta testowe.** Lista kont, którą widzi tylko admin, może kupować przy wyłączonej fladze `purchases`. Zakup testowy
   Google daje złoto i jest oznaczony jako testowy.
7. **Usunięcie konta.** Wiersz zakupu zostaje bez id gracza (produkt, numer zamówienia, token, daty, status) i znika
   5 lat po końcu roku zakupu. Ten okres właścicielka potwierdza z księgową przed startem sprzedaży. Ceny, waluty
   i kraju nie zapisujemy.
8. **Produkty w Play Console:** `gold_50`, `gold_150`, `gold_400`.
9. **Po sezonie i „Zacznij od nowa”** zostają elementy dekoracyjne władcy i kupiony generał. Złoto i surowce, także
   kupione, przepadają, a zakup dalej liczy się do limitów.

## Rozważane opcje

- **Zgoda przed zapłatą** (wybrana): gracz dowiaduje się o limicie, zanim zapłaci, a serwer wie, komu i ile dać.
- **Sprawdzanie limitów dopiero po zapłacie** (dosłownie ADR 0116, pkt 4): odrzucone; gracz płaciłby i czekał 3 dni na zwrot.
- **Przerwa 48 h przed końcem sezonu**: odrzucona przez właścicielkę; wystarczy ostrzeżenie na karcie.
- **500 złota na sezon i 3 razy w tygodniu**: podniesione przez właścicielkę do 1000 i 6.
- **Płatne oferty w zwykłym katalogu Targu**: odrzucone; starsza gra pokazałaby przy nich „Odbierz”.
- **Kasowanie zakupów razem z kontem**: odrzucone; zakup jest dowodem sprzedaży.
- **Lista kont testowych we fladze**: odrzucona; flagi czyta każdy gracz.

## Konsekwencje

- Migracja `*_purchases.sql`, funkcje `purchase` (gracz) i `play_rtdn` (Google). Złoto z zakupów wchodzi do budżetu złota
  (`private.gold_budget`), więc zapis zamku z kupionym złotem przechodzi.
- Na jedną paczkę jest jedna otwarta zgoda. Świeża zgoda (10 minut) na inną paczkę zajmuje limit sezonu. Kto otworzy
  kilka paczek w odstępach i zapłaci za wszystkie, może przekroczyć limit o tyle, ile kosztują otwarte zgody;
  to cena zasady „opłacony zakup zawsze daje złoto”.
- Limity i blokada po zwrotach należą do konta gry, nie do konta Google: po usunięciu konta i założeniu nowego liczą
  się od zera. Gracz traci przy tym cały zamek, więc godzimy się na to.
- Nowe dane gracza: zakupy, zgody (do 30 dni), blokady, konta testowe. Usuwanie opisuje pkt 7; polityka prywatności (#65)
  musi to wymienić.
- Sekrety funkcji: `GOOGLE_PLAY_SA`, `RTDN_AUDIENCE`, `RTDN_SERVICE_ACCOUNT` (#889).
- Panel admina (#895): zakładka „Zakupy” czyta tabele przez RLS, a nicki z `public.admin_player_names` (tylko admin,
  najwyżej 200 id naraz). Panel nie miesza w jednej grupie ofert płatnych z darmowymi i za reklamę.
- Dalej: klient (#894), panel admina (#895), próba na żywo po #889. Wersja testowa gry ma inny pakiet niż Play, więc
  prawdziwy zakup da się sprawdzić tylko na produkcji, z konta testowego.

## Dotknięte notatki

- [[Ekonomia i złoto]]: limity, zakup w każdej chwili, zgoda przed zapłatą.
- [[Otwarte pytania]]: wpis w „Ustalone”.
- [[Serwer]]: sekrety i powiadomienia Google.
