# ADR 0111: Liga i sezon w grze: stan sezonu z serwera, liga w rankingu, zakładka „Sezon” i ekran „Nowy sezon”

- **Status:** przyjęty
- **Data:** 2026-12-07
- **Issue:** #640 (epik #45, plan #835)

## Kontekst

Serwer sezonów ([[ADR/0106-sezony-na-serwerze|ADR 0106]]), nagrody w trakcie i za ligę
([[ADR/0099-progi-sezonu|ADR 0099]], [[ADR/0108-nagrody-lig-na-serwerze-i-przy-nicku|ADR 0108]]) i skrzynia na nowy
sezon (#815) są na `main`, ale gracz nie widzi w grze ani ligi, ani czasu do końca sezonu. Fakty z kodu:

- `public.seasons` czyta każdy zalogowany, ale ligę po regułach sezonu, zaliczone ataki i wygrane tygodnia liczą
  funkcje w `private` (`season_standing_rows`, `season_week_crate`), które potrzebują wierszy `attacks`. Gracz ich
  nie czyta (grant tylko na kolumnę `destroyed`).
- Zasady bezpieczeństwa: RPC wołane przez klienta są `security invoker`, a dane spoza RLS gracza idą przez Edge
  Function z id z tokenu (jak `ranking`, `defense_history`).
- `pvp_ranking` zwraca punkty jednej roli (atak albo obrona), a liga liczy się z `max(atak, obrona)`.
- Okienko „Sezon N” po zerowaniu zamku (#813) czekało na ekran z #640.

## Decyzja

**Dane**
- `public.season_me(gracz)` (invoker, tylko `service_role`) i Edge Function `season` (id z tokenu, treść `{}`) zwracają:
  zegar serwera, otwarty sezon (trwający albo zaplanowany) z progami lig i ustawieniami do pokazania, własne Elo,
  ligę bez spadku za aktywność, zaliczone ataki, ataki z ostatnich `activity_days` dni i wygrane w tygodniu sezonu,
  własny wynik z ostatniego rozliczonego sezonu i własne uprawnienia z `season_perks`. Czasy są w sekundach Unix.
- Liczniki to te same reguły co tabela sezonu i skrzynka tygodnia, liczone dla jednego gracza
  (`private.season_player_attacks`, `private.season_player_week`). Test pgTAP porównuje je z tabelą sezonu.
- `pvp_ranking` i `ranking` dostają kolumnę `league`: liga bieżąca z `max(atak, obrona)` i progów trwającego sezonu,
  bez spadku. Poza trwającym sezonem i w PvE ma wartość null.
- Klient liczy odliczanie od zegara serwera z odpowiedzi plus czas, który minął na telefonie. Stan pobiera po
  zalogowaniu, przy otwarciu zakładki i co 10 minut. Nie dochodzi nowe pole w zapisie gry.

**Ekrany** (makiety przed kodem)
- Tablica: Wieści zostają bez zmian, a obok dochodzi zakładka „Sezon”. Pokazuje numer sezonu, odliczanie albo
  przerwę, ligę, Elo i próg do następnej ligi, postępy (minimum x/10, aktywność x/3, wygrane tygodnia x/5)
  i drabinkę nagród lig ([[ADR/0098-drabinka-nagrod-lig|ADR 0098]]).
- Odliczanie: „Koniec za 12 d 4 h”, poniżej doby „3 h 20 min”. W ostatniej godzinie „Sezon się zamyka”. W przerwie
  „Przerwa. Sezon N za …” albo „Przerwa między sezonami”, a przed pierwszym sezonem „Sezony jeszcze się nie
  zaczęły”.
- Panel władcy (po dotknięciu portretu): odznaka bieżącej ligi pod zwojem poczty i linia z ligą i Elo w trwającym
  sezonie (bez bitwy: Kamienna). W przerwie ich nie ma. Dotknięcie odznaki otwiera Tablicę na zakładce „Sezon”.
  Na samym portrecie w HUD odznaki nie ma (decyzja właścicielki po makietach).
- Ranking w Strażnicy: mała odznaka ligi w wierszu.
- Ekran „Nowy sezon” zastępuje okienko „Sezon N”, a zamek kasuje się po „Zaczynam”. Pokazuje wynik poprzedniego
  sezonu i nagrody z drabinki. Bez minimum udziału: „Bez nagród ligi, za mało ataków”. Pierwszy sezon albo brak
  bitwy: „Witaj w Sezonie N”. Drabinka w kliencie służy tylko do pokazania, nagrody wydaje serwer. Wybór władcy
  dojdzie z #816, a „O co gramy” i Sala chwały z #825.

## Rozważane opcje

- **Edge Function `season` z RPC tylko dla `service_role`** (wybrane): liczniki potrzebują cudzych wierszy
  `attacks` (cele gracza), a klient ich nie czyta.
  **RPC wołane wprost przez PostgREST jako SECURITY DEFINER**: odrzucone, bo łamie zasadę invoker dla RPC klienta
  (doradca Supabase zgłasza takie funkcje).
- **Liczniki dla jednego gracza w osobnych funkcjach i test zgodności** (wybrane).
  **Filtr na `season_standing_rows`**: odrzucone, bo liczy wszystkich graczy przy każdym odświeżeniu, a zmiana
  sygnatury dotyka rozliczenia.
- **Liga bez spadku w rankingu i panelu władcy** (wybrane): spadek za aktywność liczy dopiero rozliczenie, a zakładka „Sezon”
  pokazuje licznik aktywności jako ostrzeżenie.
- **Dwa PR-y w stosie** (wybrane): serwer i warstwa sieci, potem ekrany.

## Konsekwencje

- Numer sezonu, który widzi gracz, pomija anulowane sezony (decyzja właścicielki, 28.12.2026, LEKCJE L35): pierwszy
  prawdziwy sezon to „Sezon 1”. `season_me` podaje `cancelled`, a klient liczy numer w `SeasonNumbers.shown`. Numer
  z tabeli `seasons` zostaje kluczem w bazie, żądaniach i zapisie zamku; panel admina pokazuje numer z tabeli.
- Bez nowych danych gracza; funkcje niczego nie zapisują.
- Migrację wgrywa się przed wydaniem klienta z zakładką „Sezon”. Bez niej `season` odpowiada błędem, a ranking nie
  ma ligi (klient pokazuje wtedy wiersz bez odznaki).
- Nowa funkcja Edge `season` wdraża się przez workflow „Wdrożenie funkcji Edge” razem z `ranking`.

## Dotknięte notatki

- [[Backend PvP]]: stan sezonu gracza i liga w rankingu.
- [[Roadmapa do 1.0]]: liga i sezon w grze.
- [[Otwarte pytania]]: gdzie gracz widzi ligę i sezon.
