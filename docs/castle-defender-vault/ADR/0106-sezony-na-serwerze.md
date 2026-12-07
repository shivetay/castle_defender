# ADR 0106: Sezony na serwerze

- **Status:** przyjęty
- **Data:** 2026-12-07
- **Issue:** #639 (epik #45)

## Kontekst

[[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]], [[ADR/0098-drabinka-nagrod-lig|ADR 0098]]
i [[ADR/0099-progi-sezonu|ADR 0099]] ustaliły cykl sezonu, ligi, progi i limit Elo dla pary kont. Nie ustaliły,
jak to działa w bazie: co dzieje się z Elo przed pierwszym sezonem i w przerwie, który atak się liczy, jak
rozstrzygać top 4, gdzie trzymać ustawienia i log oraz jakie reguły mają akcje admina.

Fakty z kodu:

- Elo zmienia wyzwalacz `private.apply_pvp_rating` po zakończeniu albo porzuceniu ataku na gracza. Porzucenie
  to przegrana atakującego, więc obrońca zyskuje (`20261120072817_pvp_ranking.sql`).
- Dobór idzie już po prawdziwym Elo (#811, `20261212100000_elo_matching.sql`).
- Admin to JWT z `app_metadata.role = 'admin'` (`public.is_admin()`). Panel pisze przez RLS i granty na kolumnach.
  Admin nie widzi cudzych wierszy `players` ani `attacks`.
- Retencja kasuje wiersze ataków po 365 dniach, więc przy zamknięciu sezonu cała historia jest w `attacks`.

## Decyzja

**Zakres #639:** tylko serwer (`supabase/`). Nagrody wysyłają #814, #815, #641 i #816 na podstawie
`season_results`, panel to #440, a ekran klienta to #640. Bez flagi funkcji: sezon istnieje dopiero wtedy,
gdy admin go utworzy.

**Dane**

- `public.seasons`: numer (nadaje serwer), `starts_at`, `ends_at`, status `open` / `settled` / `cancelled`,
  `settings` (progi z ADR 0099), `begun_at` (start przetworzony przez serwer), `settled_at`. Naraz najwyżej jeden
  sezon `open`. Każdy zalogowany go czyta.
- Ustawienia nowego sezonu to kopia z poprzedniego, a dla pierwszego wartości domyślne z ADR 0099. Admin zmienia
  je do `ends_at − 1 h`.
- `public.season_results`: wynik gracza po zamknięciu, czyli Elo, liga po spadku, spadek, zaliczone ataki,
  minimum udziału i miejsce w top 4. Wiersz dostaje gracz, który miał w sezonie bitwę PvP. Swój wynik czyta
  właściciel, wszystkie czyta admin.
- `public.season_pairs`: para kont {A, B} w sezonie, czyli zmiany Elo i wygrane każdej strony. Czyta tylko admin.
- `public.season_audit`: każda zmiana sezonu, czyli kto, co, stan przed i po. Czyta tylko admin.

**Elo**

- Dopóki nie zaczął się żaden sezon (anulowany się nie liczy), Elo działa jak dotąd.
- Od startu pierwszego sezonu Elo zmienia się tylko w trwającym sezonie (`begun_at` do `ends_at`). W przerwie
  ataki PvP są dozwolone, ale Elo i liczniki bitew stoją.
- Start pierwszego sezonu ustawia wszystkim 1000 w ataku i obronie oraz zeruje liczniki bitew. Kolejne sezony
  zaczynają od wartości po miękkim resecie.
- Para kont {A, B} bez kierunku zmienia Elo najwyżej `elo_pair_cap` = 3 razy w sezonie. Porzucony atak też się
  liczy. Po limicie atak przebiega normalnie (łup, tarcza), ale Elo i liczniki się nie zmieniają.
- Para, w której jedno konto wygrało z drugim co najmniej `flag_wins` = 5 razy w sezonie, trafia do listy
  admina (`admin_season_flags`). Kary nie ma.

**Który atak się liczy**

Do minimum udziału liczy się atak na gracza zakończony (`finished`), nieporzucony, bez weryfikacji `mismatch`
i `failed`. Atak czekający na weryfikację się liczy. Najwyżej 3 ataki na ten sam cel. Aktywność liczy te same
ataki zaczęte w ostatnich 7 dniach sezonu, z tym samym limitem na cel.

**Top 4**

Ranking globalny według `max(atak, obrona)` z chwili zamknięcia. Przy remisie wygrywa wcześniejsza ostatnia
zmiana Elo w sezonie, potem id. Do top 4 wchodzi tylko ktoś z minimum udziału i ligą co najmniej Złotą już po spadku.

**Akcje admina** (każda z wpisem w `season_audit`)

- **Utwórz:** start najwcześniej teraz i co najmniej 7 dni po końcu poprzedniego nieanulowanego sezonu,
  sezon trwa co najmniej dobę, naraz jeden otwarty.
- **Przesuń koniec:** tylko do 24 h przed obecnym końcem, a nowy koniec wypada co najmniej 25 h od teraz.
- **Zakończ teraz:** koniec = teraz + 1 h, więc od razu zaczyna się zamykanie. Tylko w trwającym sezonie
  przed zamykaniem.
- **Anuluj:** przed rozliczeniem. Bez wyników i bez miękkiego resetu.

**Zamykanie i rozliczenie**

- Od `ends_at − 1 h` do rozliczenia serwer odrzuca start ataku na gracza, także Odwetu (`season_closing`).
  Boty, fale PvE i zwiad działają dalej.
- pg_cron co minutę (`private.season_tick`) przetwarza start sezonu i rozlicza sezon po `ends_at`. W jednej
  transakcji zapisuje wyniki, robi miękki reset `round(1000 + 0,3 × (r − 1000))` dla ataku i obrony, zeruje
  liczniki bitew i ustawia status `settled`. Gdy transakcja się wywali, nic się nie zmienia i próba wraca
  za minutę.

## Rozważane opcje

- **Elo stoi w przerwie** (wybrane): ranking z zamknięcia zostaje do nowego sezonu.
  **Elo działa w przerwie**: odrzucone, bo przerwa nie należy do żadnego sezonu.
- **Para bez kierunku** (wybrane): dwa konta pompujące się nawzajem dostają razem 3 zmiany.
  **Para z kierunkiem**: odrzucone, bo daje 6.
- **Akcje admina przez RPC z regułami w wyzwalaczu** (wybrane): te same reguły działają też przy zapisie
  bezpośrednio przez REST. **Reguły tylko w RPC**: odrzucone, bo zapis przez REST by je omijał.
- **Log w `public` z RLS tylko dla admina** (wybrane): panel czyta go jak inne tabele.
  **Log w `private` z RPC**: odrzucone, bo funkcja wywoływana przez admina nie ma dostępu do `private`.
- **Oznaczone pary z id bez nicków**: admin nie widzi cudzych wierszy `players`, a id wystarczy do sprawdzenia.

## Konsekwencje

- Nowe tabele z RLS i testami pgTAP (`seasons_test.sql`). Nowe dane gracza to wyniki sezonu i pary kont,
  kasowane z kontem (`on delete cascade`).
- `private.apply_pvp_rating` sprawdza sezon i limit pary. Działa jako `security definer`, bo pisze do tabel
  sezonu niezależnie od roli, która kończy atak.
- `start_attack` mapuje `season_closing` na 409, a klient pokazuje komunikat.
- Wyniki z `season_results` są wejściem dla #814, #815, #641, #816 i zerowania zamków (#813).

## Dotknięte notatki

- [[Backend PvP]]: Elo poza sezonem, limit pary, rozliczenie i akcje admina.
