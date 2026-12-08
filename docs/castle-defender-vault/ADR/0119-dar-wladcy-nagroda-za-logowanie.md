# ADR 0119: Dar władcy, nagroda za codzienne logowanie z kołem jarmarcznym

- **Status:** przyjęty
- **Data:** 2026-12-08
- **Issue:** #49, panel admina #911

## Kontekst

Roadmapa do 1.0 ma w retencji „nagrodę za codzienne logowanie przez 7 dni”, a w [[Ekonomia i złoto]] wiersz
„Logowanie dzienne” był tylko propozycją. Nagroda daje surowce, złoto, towary i przyspieszenie budowy, więc dotyka
ekonomii i pokrycia złota władcy (`private.ruler_gold_left`). Klient nie jest zaufany: telefon z cofniętym zegarem
albo zmienioną odpowiedzią nie może odbierać daru częściej ani wybierać wyniku koła.

## Decyzja

- **Doba i seria na serwerze.** Gracz odbiera dar online, raz na dobę. Doba zaczyna się o północy Europe/Warsaw
  według zegara serwera (`private.ad_day_start`, jak limity reklam). Opuszczony dzień cofa serię do dnia 1, po dniu 7
  cykl zaczyna się od nowa. Seria przechodzi przez sezony (`login_reward_streaks` nie zależy od zamku).
- **Nagrody.** Dzień 1 to stała paczka (10 zł, 200 drewna, 200 kamienia). Dni 2–7 losuje serwer (`random()` w
  `public.login_reward_claim`) i zapisuje wynik w `login_reward_claims`. Telefon dostaje pola dnia bez wag i animuje
  koło do pola z odpowiedzi. Gdy dzień ma jedno pole, okno pokazuje paczkę z przyciskiem „Odbierz” zamiast koła.
  Surowce rosną razem z numerem epoki zamku. Towary pochodzą z puli epoki zamku i wcześniejszych. Amunicja liczy się
  ×3. Płatnego dodatkowego zakręcenia nie ma.
- **Dostarczenie.** Surowce, złoto i towary trafiają do `castle_loot_pending` (towary w kolumnie `goods`). Telefon
  dolicza je przy najbliższym zapisie zamku, a nadmiar ponad magazyn i zbrojownię przepada. Okno ostrzega o tym przed
  odbiorem. Złoto daru wchodzi do `private.ruler_gold_left`, liczone od początku zamku (`castle_epoch`).
- **Przyspieszenie budowy** to procent pozostałego czasu budowy w toku, tak jak reklama `BUILD_PERCENT`, i idzie przez
  `castle_build_bonus`. Bez budowy na serwerze czeka do 7 dni. Kolejne czekające przyspieszenia sumują się, najwyżej
  do 100%. Gdy gracz zleci budowę, telefon po zapisie zamku woła akcję `build`.
- **Konfiguracja** to jeden wiersz jsonb w `login_reward_settings`. Twarde granice pilnuje funkcja
  `private.login_reward_config_problem`:
  - złoto 0–100, surowiec 0–5000, towar 0–100;
  - przyspieszenie 5–50%, waga 1–100;
  - 2–8 pól koła na dzień.

  Gracz nie czyta ustawień (wagi są tajne). Flagi admina nie ma.
- **Panel admina (#911).** Zakładka „Dar władcy” w `castle_defender_admin` zmienia ustawienia przez RPC
  `admin_login_reward_*` (odczyt, pola dnia, mnożnik epoki, log), wzorem sezonów: funkcje są `security invoker`,
  sprawdzają `public.is_admin()`, a admin pisze kolumnę `config` przez RLS. Granic nie pilnuje już `CHECK`, tylko
  wyzwalacz BEFORE `security definer` w `private` (ten sam kod błędu `23514`, także dla `service_role`), bo `CHECK`
  woła funkcję z `private` uprawnieniami piszącego, a `authenticated` nie ma dostępu do tego schematu. Funkcji
  `security definer` wołanej przez klienta nie dodajemy (doradca Supabase, #858). Dzień 1 to w panelu zawsze jedna
  paczka surowców i złota. Każda zmiana trafia do `login_reward_audit` (kto, kiedy, dzień, przed i po), który czyta
  tylko admin. Zmiana działa od następnego zakręcenia; wylosowane nagrody zostają.
- **Dostęp.** Wszystkie trzy funkcje (`login_reward_status`, `login_reward_claim`, `login_reward_build`) są tylko dla
  `service_role` i działają przez Edge Function `login_reward`, która bierze id gracza z tokenu. Odbiór blokuje
  wiersz gracza (`for update`), więc dwa równoległe żądania nie dadzą dwóch nagród. Unikalny klucz
  `(player_id, day_key)` w `login_reward_claims` pilnuje tego samego na poziomie bazy. Gracz czyta przez RLS swoją
  serię i swoje odbiory, ale nie może do nich pisać.
- **Okno w grze.** Otwiera się samo przy pierwszym wejściu online w dobie serwera (doba zapisana w profilu konta,
  `gift_day`). Na górze jest pasek 7 dni. Pod nim stoi drewniane koło jarmarczne na stojaku, lekko zniszczone
  (obręcz z desek, żelazne kołki, wskaźnik u góry, wyblakła farba pól, pęknięcia i odpryski z `PixelCanvas.hash2`).
  Na polach są ikony nagród, a obok koła ikony z ilościami zamiast tekstu. Sprite'a się nie obraca: każda klatka
  obrotu jest osobną teksturą liczoną raz z kąta (`FairWheel`), a animacja zwalnia i staje na polu z serwera pod
  wskaźnikiem. Dzień z jednym polem pokazuje drewnianą skrzynkę z ikonami. Komunikaty:
  - stale: „Odbierz codziennie, inaczej wracasz do dnia 1”;
  - raz po przerwie: „Seria przerwana, zaczynasz od dnia 1”.

  Przy portrecie władcy stoi ikona daru, z kropką, gdy dar czeka.

- **Szczegóły potwierdzone przez właścicielkę (08.12.2026, komentarz w #49).** Liczby zostają TYMCZASOWE do balansu.
  - Dzień 5 ma cztery paczki o równych wagach (po 25), a dzień 7 trzy (34/33/33).
  - Dni 3 i 4 mają jedno pole losowe, więc zamiast koła okno pokazuje paczkę z przyciskiem „Odbierz”.
  - Czekające przyspieszenia budowy sumują się, najwyżej do 100%.
  - Amunicja ×3 dotyczy tylko towarów losowanych z puli (dzień 4, Arsenał), nie stałych towarów w paczkach.
  - Pule towarów epok (do produkcji i broń) są jak w migracji.
  - Konta gości też dostają dar.

## Konsekwencje

- Pule i szanse na start (dni 2–7) są **tymczasowe**. Właścicielka zmienia je w panelu admina (#911)
  bez nowej wersji aplikacji, a hasło Wiki jest bez liczb.
- Gdy gracz dostanie dar bez zapisanego zamku, dostaje `no_castle` i okno prosi o zapis. Nowy gracz odbiera dar po
  pierwszym zapisie.
- Usunięcie konta kasuje serię i odbiory kaskadą z `players`. Reset zamku i nowy sezon kasują odbiory sprzed
  `castle_epoch`, a seria zostaje.
- Losowanie na serwerze nie jest deterministyczne. Wynik jest jednak zapisany, a stan go zwraca, więc telefon pokazuje
  zawsze to samo pole.
- Zadania dzienne (#912) są osobnym systemem i mogą korzystać z tej samej doby (`login_reward_today`).
