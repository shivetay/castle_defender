# ADR 0050: „Zacznij od nowa” resetuje zamek na serwerze

- **Status:** przyjęty
- **Data:** 2026-12-01
- **Issue:** #560

## Kontekst

„Zacznij od nowa” (#23) kasowało zapis na telefonie i ustawiało `force_push`, żeby świeży zamek
nadpisał zamek na serwerze zwykłym `UPDATE castles`. Strażnik bilansu surowców (#282,
`private.check_castle_resources`) traktuje spadek zapasów bez wydatków jako chowanie surowców przed
łupem (`economy_hidden`). Na rozbudowanym zamku każde „od nowa” dostawało więc 422, a telefon
przywracał stary zamek (logi z 1.12.2026, wersja 0.8.0).

Zwykłe usunięcie wiersza zamku otwiera dwie luki:

- `private.ruler_gold_left` liczy złoto zdobyte w całej historii konta (łup, sklep, poczta, Kupiecka),
  a wydatki bierze z zamku (generałowie, `ruler_perk_paid`, `doctrine_paid`). Po usunięciu zamku
  wydatki spadają do 0, a zarobki zostają, więc reset dawałby darmowych generałów.
- Pierwszy zapis zamku (INSERT) liczy czas produkcji od `players.created_at` (+6 h), czyli od założenia
  konta, a nie od nowego startu.

## Decyzja

- Gracz resetuje zamek przez Edge Function `castle_reset` (id gracza tylko z tokenu), która woła
  `public.reset_castle(p_player)` (`security invoker`, tylko `service_role`) z ciałem
  `private.reset_castle_rows` (`security definer`). Funkcja usuwa wiersze gracza z `castles`,
  `defense_layouts`, `castle_loot_pending`, `castle_army_pending` i jego misje zwiadu. Potem klient
  zakłada zamek od nowa przez INSERT, jak przy pierwszym uruchomieniu. Tak samo działają już odbiory
  ze sklepu i poczty.
- Historia ataków, tarcza, ranking PvE i poczta zostają. Elo (`attack_rating`, `defense_rating`
  z liczbą gier), a z nim liga sezonu, zostaje, a `players.age` i postęp kampanii botów
  `players.bots_beaten` (ADR 0015) wracają do 0. Ranking PvE (`pve_points`, `pve_wins`) zostaje razem
  z limitem 24 h na punkty za bota (`private.pve_awards`), więc reset nie nabija punktów PvE (#999).
- Nowa kolumna `players.castle_reset_at` (pisze ją tylko serwer). `ruler_gold_left` liczy zarobki
  złota od tej chwili, a bilans pierwszego zapisu liczy czas produkcji od
  `coalesce(castle_reset_at, created_at)` (+6 h, jak dotąd). Budżet generałów (złoto i PD z bitew) też
  liczy się od resetu. Złoto zdobyte przed resetem przepada.
  Nagrody za fale PvE są nadal raz na konto, więc po resecie fale już wygrane nie dają nagrody.
- Reset zapamiętuje `map_seed` w `players.reset_map_seed`. INSERT zamku po resecie musi mieć ten sam
  seed (`map_seed_changed`), więc teren się nie zmienia (#166).
- Reset jest zablokowany (`attack_in_progress`), gdy trwa atak z udziałem gracza (atakującego albo
  obrońcy): `started` albo w weryfikacji, zanim wejdą jego skutki (ten sam warunek co `target_busy`).
  Reset działa najwyżej raz na 10 minut (`reset_rate_limited`).
- Klient na koncie z zamkiem na serwerze najpierw woła reset. Lokalny zapis kasuje i przeładowuje
  scenę dopiero po OK. Bez sieci albo po odmowie nic nie znika, a gracz widzi komunikat. Bez konta
  albo bez zamku na serwerze reset jest lokalny, jak dotąd. Okno potwierdzenia mówi, że złoto przepada.

## Rozważane opcje

- **RPC usuwa zamek, klient robi INSERT** (wybrana): jedna ścieżka zakładania zamku, gracz traci
  wszystko, więc nie ma w tym oszustwa, a liczniki budżetu da się przesunąć znacznikiem czasu.
- **Nowe konto gościa przy każdym „od nowa”**: odrzucone, bo gubi logowanie Google i zostawia
  osierocone konta.
- **Zwolnienie ze strażnika, „gdy zamek wygląda na startowy”**: odrzucone, bo to luka na chowanie
  surowców przed łupem.
- **Nowy seed terenu po resecie**: odrzucone, bo reset stałby się losowaniem terenu.

## Konsekwencje

- Gracz z rozbudowanym zamkiem może zacząć od nowa. Traci złoto, wojsko, obronę i nagrody fal PvE.
- `players` ma dwie nowe kolumny serwerowe (czas resetu, seed), które kasują się z kontem.
- „Od nowa” na koncie z zamkiem na serwerze wymaga sieci.
- Zniknięcie konta gościa z tego samego zgłoszenia idzie do osobnego issue.

## Dotknięte notatki

- [[Ekonomia i złoto]]: pokrycie złota liczy się od resetu zamku.
- [[Serwer]]: reset zamku przez `public.reset_castle()`.
