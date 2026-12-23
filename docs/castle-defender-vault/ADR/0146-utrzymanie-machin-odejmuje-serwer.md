# ADR 0146: Utrzymanie machin odejmuje serwer przy zapisie zamku

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #535
- **Uzupełniony przez:** [[ADR/0227-oplata-machin-na-zadanie|ADR 0227]] (opłata zaległej doby od razu)

## Kontekst

[[ADR/0045-utrzymanie-machin-w-zlocie|ADR 0045]] ustalił stawki utrzymania machin w złocie (małe 1, duże 3 na dobę)
i że serwer oraz klient liczą je osobno. Przy implementacji wyszły dwa fakty z kodu:

- Serwer bilansuje złoto przy każdym zapisie zamku (`private.check_castle_resources`). Wydatek naliczony na serwerze,
  którego telefon nie odjął w tym samym zapisie, kończy się odmową `economy_too_fast` i cofnięciem zamku. Telefon
  i serwer liczyłyby granicę doby z różnych zegarów, więc takie odmowy zdarzałyby się na granicy doby.
- Serwer już dziś zmienia zapasy w zapisie i odsyła zmianę w `castles.loot_applied`, a telefon ją dolicza (łup,
  poczta, sklep, Poborca).
- Po ADR 0045 doszły Wóz bojowy ([[ADR/0080-woz-bojowy|ADR 0080]]) i działa epoki IV
  ([[ADR/0078-dziala-epoki-iv|ADR 0078]]).

## Decyzja

- **Złoto odejmuje serwer.** Wyzwalacz zapisu zamku nalicza pełne doby od ostatniego naliczenia, odejmuje opłatę
  z zapasu złota w zapisie i zwraca ją jako ujemne złoto w `loot_applied`. Telefon dolicza zmianę i pokazuje komunikat
  „Utrzymanie machin: −X złota”. Telefon sam niczego nie odlicza, tylko pokazuje koszt na dobę.
- **Stawki:** małe 1 złota na dobę: Taran, Kot, Balista, Perriera, Wóz bojowy. Duże 3 złota na dobę: Mangonela,
  Trebusz, Wieża oblężnicza, Taraśnica, Kolubryna, Bombarda. Kopacz, Cieśla, Drabiniarz i Górnik nie płacą.
- **Kto płaci:** każda wyszkolona machina w oddziałach (także w garnizonie), według oddziałów z poprzedniego zapisu na
  serwerze. Zlecenia w kolejce szkolenia nie płacą.
- **Doby:** licznik startuje przy pierwszym zapisie po migracji, bez naliczeń wstecz. Doba to 24 h zegara serwera od
  poprzedniego naliczenia, nie północ. Gracz bez machin nic nie płaci, a licznik idzie dalej.
- **Limit:** jedno naliczenie obejmuje najwyżej 7 dób (TYMCZASOWE). Starsze doby przepadają bez opłaty.
- **Brak złota:** saldo nie schodzi poniżej 0. W każdej dobie opłaca się najpierw małe, potem duże, w obu grupach
  w kolejności numerów jednostek. Machiny nieopłacone w ostatniej naliczonej dobie stoją do opłacenia następnej.
- **„Stoi”** znaczy: nie idzie do ataku (na gracza i na zamek-bota), ale broni zamku i fal PvE. Serwer trzyma liczbę
  nieopłaconych machin każdego typu w kolumnie zamku i odsyła ją w odpowiedzi na zapis. `begin_attack` odrzuca plan
  z taką machiną błędem `army_siege_unpaid`. Wybór armii w telefonie blokuje te machiny, także w bitwie offline z botem.
- **Pokrycie złota:** suma opłat idzie do licznika `castles.siege_upkeep_paid` i pomniejsza `private.gold_budget`.
- Bez flagi z panelu admina.

## Rozważane opcje

- **Serwer odejmuje i odsyła w `loot_applied`** (wybrana): jeden zegar, gotowy wzorzec, bez odmów na granicy doby.
- **Klient i serwer liczą osobno** (ADR 0045): odrzucone, bo rozjazd zegarów daje `economy_too_fast` i cofnięcie zamku.
- **Bez limitu dób:** odrzucone. Powrót po miesiącu z Trebuszami zabrałby setki złota jednym zapisem.
- **Nieopłacona machina nie broni:** odrzucone. ADR 0045 blokuje tylko plan ataku, a obrona nie wymaga planu.

## Konsekwencje

- Kolumny zamku `siege_upkeep_at` (czas ostatniego naliczenia), `siege_upkeep_paid` (suma opłat) i
  `siege_unpaid` (nieopłacone sztuki według numeru jednostki) pisze tylko wyzwalacz. To dane zamku, nie osobowe,
  i kasują się razem z kontem.
- Starszy klient dostaje stratę przez `loot_applied` bez zmian w kodzie. Plan z nieopłaconą machiną dostanie od
  serwera odmowę z ogólnym komunikatem.
- Symulacja bitwy się nie zmienia, więc `sim_version` zostaje.

## Dotknięte notatki

- [[Ekonomia i złoto]]: wiersz „Utrzymanie machin”.
- [[Jednostki]]: zdanie o złocie za machiny.
- [[Otwarte pytania]]: ustalenie w sekcji „Ustalone”.
- [[ADR/0045-utrzymanie-machin-w-zlocie|ADR 0045]]: status.
- [[ADR/README|ADR]]: wiersz 0146.
