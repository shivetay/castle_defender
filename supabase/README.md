# supabase/

Backend PvP: schemat Postgres, RLS, Edge Functions. Zmiany na projekcie w chmurze **tylko za zgodą**
właścicielki. Skill: `.claude/skills/supabase-security/`.

## Struktura

| Ścieżka | Rola |
|---|---|
| `config.toml` | Konfiguracja lokalnego stosu Supabase CLI |
| `migrations/` | Migracje SQL (schemat, RLS, granty) |
| `functions/` | Edge Functions (np. `start_attack/`) |
| `tests/database/` | Testy pgTAP: RLS (`rls_test.sql`), dobór, atak, ranking PvP (`ranking_test.sql`) i PvE (`pve_ranking_test.sql`), zwiad (`scouting_test.sql`), epoka z zamku (`castle_age_test.sql`), perk władcy (`ruler_perk_test.sql`), garnizon Dworu (`garrison_test.sql`), surowce i łup PvP na serwerze (`resource_sanity_test.sql`), zabudowa (`building_sanity_test.sql`), badania, wojsko i towary (`army_research_goods_sanity_test.sql`), bilans surowców (`economy_growth_test.sql`), fale PvE na serwerze (`pve_wave_test.sql`), weryfikacja ataków PvP przez worker (`attack_verification_test.sql`), kampania zamków-botów (`bot_campaign_test.sql`), weryfikacja ataków na zamki-boty (`bot_verification_test.sql`), porzucony atak rozstrzygany przez serwer (`abandoned_attack_test.sql`), straty armii na serwerze (`army_losses_test.sql`), układ obrony z zamku (`defense_sanity_test.sql`), sprawdzanie obrony przy starcie ataku jako `service_role` (`defense_service_role_test.sql`), status `failed` po nieudanej weryfikacji (`finish_failed_status_test.sql`), tokeny push i jeden push na atak (`push_tokens_test.sql`), flagi z panelu admina (`feature_flags_test.sql`), pomijanie niezmienionych części przy zapisie zamku (`castle_push_skip_test.sql`), raporty błędów z gry (`client_errors_test.sql`), zgłoszenia błędów od graczy (`bug_reports_test.sql`) |
| `seed.sql` | Dane startowe lokalne |

## Lokalnie

```bash
supabase start
supabase test db
```

Bez Dockera i bez CLI Supabase (to samo robi job „Testy bazy (pgTAP)” w CI):

```bash
sudo apt-get install postgresql-16 postgresql-16-pgtap postgresql-16-cron libtap-parser-sourcehandler-pgtap-perl
bash .github/scripts/run_pgtap.sh
```

Skrypt stawia świeży, tymczasowy klaster (tylko gniazdo Unix), wgrywa zaślepkę platformy
(`.github/scripts/pgtap_supabase_stub.sql`), potem po kolei migracje i uruchamia `pg_prove`.
Nowa zależność od platformy (rola, schemat, funkcja `auth.*`) trafia do zaślepki.

## Historia migracji na produkcji

Projekt w chmurze: `castle_defender` (`wabeqpqrllwolhsceycd`). Przed każdym `supabase db push`
przeczytaj tę sekcję i sprawdź `supabase migration list`. Migracje wgrane z Dashboardu albo przez MCP
dostają inny timestamp niż plik w repo, przez co historia się rozjeżdża, a `db push` się blokuje.

Stan na 2026-11-30: historia naprawiona (`supabase migration repair`, bez DDL, bez utraty danych).
Wszystkie 60 migracji z `main` (do `20261129151927_manoeuvres_age_three`) jest wgranych i ma w
`supabase_migrations.schema_migrations` ten sam numer co plik. Treść funkcji na produkcji porównana
z repo: zgodna (różnią się tylko komentarze, które Dashboard obcina).

`20261201150000_attack_retention` (#484, PR #524) wgrana przez MCP 2026-11-30, jeszcze przed merge'em,
za zgodą właścicielki. MCP nadał jej numer `20261130222444`, który poprawiono w historii na numer pliku,
więc `db push` po merge'u uzna ją za wgraną. Test retencji (29/29) i RLS przeszły na projekcie
w transakcji, która się cofnęła.

`20261202120000_castle_reset` (#560, PR #566) wgrana przez MCP 2026-12-01, przed merge'em, za zgodą
właścicielki, razem z Edge Function `castle_reset` (`verify_jwt = true`). Numer w historii poprawiono na numer
pliku. Test resetu (28/28) przeszedł na projekcie w transakcji, która się cofnęła; doradcy bez nowych uwag.

### Do wykonania (schemat jest, brak wpisu w historii)

| Migracja | Gałąź | Kiedy | Polecenie |
|---|---|---|---|
| `20261129160000_iron_producers` | `feat/weglarz-i-kopalnia-rudy` (niescalona) | zaraz po merge'u do `main` | patrz niżej |

```bash
supabase migration repair --status applied --remote=wabeqpqrllwolhsceycd --yes 20261129160000
```

Schemat tej migracji jest już na produkcji (wgrany z Dashboardu jako `20261130060912`, ten wpis
usunięto z historii). Nie wgrywaj jej przez `db push`: to by zadziałało (`create or replace`),
ale tylko oznaczenie jako `applied` zgadza historię bez ponownego DDL. Po wykonaniu usuń wiersz
z tabeli.

Do tego czasu **nie nadpisuj na produkcji wersją z `main`** tych funkcji z `private`: `build_cost`,
`build_need_ms`, `build_paid`, `build_time_ms`, `castle_buildings_problem`, `castle_goods_problem`,
`consumption_max`, `goods_amounts`, `goods_plan`, `goods_recipes`, `locked_new_building`. Na
produkcji mają już Węglarza i Kopalnię rudy (rodzaje 34/35, 24 towary). Wersja z `main` by je
wyłączyła i zapisy zamków z nowym klientem dostałyby `bad_building` / `bad_goods`. Nowa migracja,
która je zmienia, musi wyjść od wersji z gałęzi.

### Wgrane z gałęzi przed merge'em

| Migracja | PR | Uwagi |
|---|---|---|
| `20261201120000_castle_push_speed` | #520 (#483) | wgrana 30.11.2026 przez MCP, numer w historii poprawiony na numer pliku. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201140000_halberdier_pavisier` | #522 (#466) | wgrana 30.11.2026 przez MCP za zgodą właścicielki, numer w historii poprawiony na numer pliku. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201170000_queue_slots` | #530 (#447) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, numer w historii poprawiony na numer pliku (MCP nadał `20261201073621`). Treść 5 funkcji zgodna z plikiem (md5), pgTAP 22/22 na projekcie w transakcji, która się cofnęła. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201160000_crossbowman` | #529 (#467) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, numer w historii poprawiony na numer pliku. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201180000_archer_platform` | #531 (#389) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, numer w historii poprawiony na numer pliku. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201190000_buckler_swordsman` | #536 (#468) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, numer w historii poprawiony na numer pliku. pgTAP na projekcie w transakcji, która się cofnęła: 21/21 (tabele, reguły armii, bilans towarów, brak uprawnień gracza); zapisu zamku przez gracza nie da się tam uruchomić (rola MCP nie ustawi `session_replication_role`), sprawdza go lokalny pgTAP. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201230000_siege_tower_miner` | #542 (#105 c) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, po `artillery`, numer w historii poprawiony na numer pliku (MCP nadał `20261201110627`). Ciała funkcji jak w pliku (w nagłówku bez linii znaczników). Odczyt na projekcie w transakcji, która się cofnęła: 29 jednostek, utrzymanie Wieży 10 i Górnika 1, reguły 27–28, A10 i A30 w drzewku, siła obrony Wieży 0, Górnika 9 na jednostkę, brak uprawnień gracza. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201235000_castle_doctrine` | #543 (#107) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, po `siege_tower_miner`, numer w historii poprawiony na numer pliku (MCP nadał `20261201112545`). Treść 13 funkcji zgodna z plikiem (md5 `prosrc`). Odczyt na projekcie w transakcji, która się cofnęła: wyzwalacz `castles_check_doctrine` przed `castles_resources`, kolumny `castles.doctrine_changed_at` / `doctrine_paid` i `attacks.attacker_doctrine`, S5 i A10 w drzewku, `castle_doctrine` 2 przy S5, -1 bez S5 i spoza 0..2; brak uprawnień gracza: 0/4 kolumn zamku do zapisu, 0/26 wywołań nowych i zmienionych funkcji (anon, authenticated), asercje bez danych z `castle_doctrine_test.sql` 10/10. Scenariuszy z zapisem zamku nie uruchomiono (na projekcie nie ma pgTAP), sprawdza je lokalny pgTAP. Doradcy bez nowych uwag. Edge Functions launch_attack, start_attack i attack_replay wdrożone 1.12.2026 przez MCP za zgodą właścicielki (wersje 10, 14 i 7; verify_jwt bez zmian, kod zgodny z plikami). Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202100000_bot_castles_age_three` | #546 (#433) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, po `client_errors`, numer w historii poprawiony na numer pliku (MCP nadał `20261201124948`). Odczyt na projekcie: 60 wierszy `bot_castles` (20 w epoce III, seedy 40 i 59 zgodne z plikiem), checki `idx` 0–59 i `bots_beaten` 0–60, `advance_bots_beaten` z granicą 60 (invoker, bez uprawnień dla anon i authenticated), RLS bez zmian (anon czyta 60 wierszy, gracz nie zmienia listy ani `bots_beaten`). Doradcy bez nowych uwag. Edge Function `start_attack` wdrożona tego samego dnia (wersja 15, `verify_jwt` bez zmian, kod zgodny z plikiem, `bot_idx` 0–59). Pack weryfikacji z botami epoki III wgrywa właścicielka przed APK. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202090000_client_errors` | #548 (#500) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, po `castle_doctrine`, numer w historii poprawiony na numer pliku (MCP nadał `20261201123824`). Edge Function `client_errors` wdrożona tego samego dnia (wersja 1, `verify_jwt` włączone, kod zgodny z plikiem). Doradcy: przy nowej tabeli tylko ostrzeżenie o kontach anonimowych (jak przy każdej tabeli; polityka wymaga admina) i nieużyte indeksy pustej tabeli. Sprawdzenia na projekcie w transakcji, która się cofnęła: zapis z serwera i wycięcie JWT/e-maila, limit 100 na godzinę, epoka z `players`, gracz i anon bez dostępu (`42501` na tabeli, zapisie, grupach i czyszczeniu), admin czyta wiersze i grupy, kaskada po usunięciu konta, zadanie pg_cron o :17. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202160000_bug_reports` | #605 (#452) | wgrana 2.12.2026 przez MCP za zgodą właścicielki, po `ruler_perks_age_three`, numer w historii poprawiony na numer pliku (MCP nadał `20261202094624`). Na projekcie w transakcji, która się cofnęła: 32 sprawdzenia pgTAP, 0 nieudanych (zapis jako gracz z tokenu, nick i epoka z serwera, wycięcie JWT i e-maila, złe pola, minimum 10 znaków także przy zapisie do tabeli, limit 3 na godzinę, gracz, fałszywy admin i anon bez odczytu i zmian, admin czyta, filtruje i zmienia status z „kto i kiedy”, retencja 90 dni, kaskada); po teście 0 zgłoszeń i 0 kont testowych, zadanie pg_cron o 04:29. Doradcy: przy nowej tabeli tylko ostrzeżenie o kontach anonimowych (polityki wymagają admina, INSERT własnego `player_id`) i nieużyty indeks pustej tabeli. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202190000_age_four_balance` | #649 (#607) | wgrana 2.12.2026 przez MCP za zgodą właścicielki, po `chapel`, numer w historii poprawiony na numer pliku (MCP nadał `20261202113436`). Treść 25 funkcji zgodna z plikiem (md5 `prosrc`, także `build_cost` i `build_time_ms` z Kaplicą, rodzaj 42). Odczyt na projekcie: koszt i czas poziomów 16–20, Dwór IV.5, epoka 3 przy Dworze 16 i A12, `age_locked` bez A12, donżon 16, limit armii 145, badania IV, doktryny do 5, A12 w drzewku; anon i authenticated bez EXECUTE (0/8). Doradcy bez nowych uwag. `min_code` podnosi właścicielka razem z wydaniem klienta z #607 (ADR 0060). Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202110000_breach` | #545 (#459, #106) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, po `bot_castles_age_three`, numer w historii poprawiony na numer pliku (MCP nadał `20261201130150`). Na projekcie w transakcji, która się cofnęła: manewr 9 przechodzi, 10 → `bad_plan`, epoka III i A9 wymagane, Osłona Kota i Tarana z A6 zostaje, anon i authenticated bez wykonania. Doradcy bez nowych uwag. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202111000_siege_tower_manoeuvre` | #549 (#458, #106) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, po `breach`, numer w historii poprawiony na numer pliku. Sprawdzona razem z `mining` (transakcja z rollbackiem, doradcy bez nowych uwag). Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202112000_mining` | #550 (#460, #106) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, po `siege_tower_manoeuvre`, numer w historii poprawiony na numer pliku. Na projekcie w transakcji, która się cofnęła: manewry 0..11 i `escort` przechodzą, 12 → `bad_plan`, A10 i A30 wymagane, epoka III, Osłona z A6 zostaje, gracze bez wykonania, wyzwalacz `attacks_check_plan_techs` jest. Doradcy bez nowych uwag. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202130000_round_tower` | #579 (#444) | wgrana 2.12.2026 przez MCP za zgodą właścicielki, po `castle_reset`, numer w historii poprawiony na numer pliku (MCP nadał `20261202055909`). Przed wgraniem ciała 7 funkcji na projekcie były wersjami, od których wychodzi plik. Na projekcie (same odczyty): koszt i czas III.1/III.5, bilans i czas od 11, O8 wymagane, poziom 5 → `bad_building`, Dwór II.5 → `building_over_manor`, siła umocnień 93 (Baszta czworoboczna 81 bez zmian), reguły kolejki z `queue_slots` zostają, anon i authenticated bez wykonania, service_role z wykonaniem: 21/21. Doradcy bez nowych uwag. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261202180000_chapel` | #647 (#391) | wgrana 2.12.2026 przez MCP za zgodą właścicielki, po `wounded_return`, numer w historii poprawiony na numer pliku (MCP nadał `20261202110537`). Przed wgraniem na projekcie była `round_tower`, od której wychodzą 3 funkcje pliku. Na projekcie w transakcji, która się cofnęła: koszt i czas I.1/II.1, bilans od 1, U1 dla nowej Kapliczki, U3 dla poziomu 6+ (także w kolejce), zapis zamku z Kaplicą bez U3 → `building_locked`, po U3 przechodzi, cudzy zamek 0 wierszy, gracz bez wykonania. Zapis z nowym badaniem bez przesunięcia czasu odrzuca na chmurze bilans surowców (`economy_too_fast`; wyzwalacz testu, który go omija, wymaga `session_replication_role`, niedostępnej przez MCP), więc ten jeden przypadek sprawdza tylko CI. Doradcy bez nowych uwag. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261203190000_gunsmith` | #713 (#620) | wgrana 3.12.2026 przez MCP za zgodą właścicielki, po `build_from_age_level`, numer w historii poprawiony na numer pliku (MCP nadał `20261203214749`). Przed wgraniem 14 funkcji na projekcie było wersjami, od których wychodzi plik; po wgraniu treść zgodna z plikiem (md5 `prosrc`), anon i authenticated bez EXECUTE (0/28), service_role wykonuje `castle_buildings_problem` i `castle_goods_problem`. pgTAP na projekcie w transakcji, która się cofnęła: 31/31 (koszt i czas od 16, A55, poziomy 1–15 → `bad_building`, Dwór III.5 → `building_over_manor`, przepis i 2 żelaza na hakownicę, 31 i 30 towarów, tempo 13–17/h, bilans żelaza, uprawnienia). Zapisu zamku przez gracza nie da się tam uruchomić (rola MCP nie ustawi `session_replication_role`), sprawdza go lokalny pgTAP. Doradcy bez nowych uwag. Starszy klient (30 towarów) działa dalej. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261204120000_forge_age_four` | #724 (#621) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `gunsmith`, numer w historii poprawiony na numer pliku (MCP nadał `20261204065612`). Przed wgraniem 7 funkcji towarów na projekcie było wersjami z `gunsmith`, od których wychodzi plik; po wgraniu treść zgodna z plikiem (md5 `prosrc`), anon i authenticated bez EXECUTE (0/14), service_role wykonuje `castle_goods_problem`. Asercje z `forge_age_four_test.sql` na funkcjach w transakcji tylko do odczytu, która się cofnęła: 19/19 (przepisy i wejścia 30–33, III.5 bez nowych towarów, tempo IV.1, drewno Kuźni, 35 i 31 towarów, 34 → `bad_goods`, pojemność, bilans napierśników). Zapisu zamku przez gracza nie da się tam uruchomić (rola MCP nie ustawi `session_replication_role`), sprawdza go lokalny pgTAP. Doradcy bez nowych uwag. Starszy klient (31 towarów) działa dalej. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261204130000_defense_techs_age_four` | #727 (#611) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `forge_age_four`, numer w historii poprawiony na numer pliku (MCP nadał `20261204073402`). Przed wgraniem `private.tech_tree` na projekcie była wersją z `age_four_unit_techs` (md5 `prosrc` `538d107b…`), od której wychodzi plik; po wgraniu treść zgodna z plikiem (md5 `86e8d07b…`), 87 technologii, `search_path=''`, anon i authenticated bez EXECUTE, service_role wykonuje. Asercje z `defense_techs_age_four_test.sql` na funkcjach w transakcji tylko do odczytu, która się cofnęła: 17/17 (O11–O13 z epoką IV i wymaganiami, A55 bez zmian, brak O14, nie doktryny, 4 h, O11 w epoce III → `research_age`, O11–O13 w epoce IV przechodzą, O12 bez O7 i O13 bez O11 → `research_locked`, uprawnienia). Zapisu zamku przez gracza nie da się tam uruchomić (rola MCP nie ustawi `session_replication_role`), sprawdza go lokalny pgTAP. Doradcy bez nowych uwag. Starszy klient bez O11–O13 działa dalej. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261204150000_pikeman_arquebusier` | #728 (#622) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `forge_age_four` (i `defense_techs_age_four`, który zmienia tylko `tech_tree`), numer w historii poprawiony na numer pliku (MCP nadał `20261204073735`). Przed wgraniem 9 funkcji jednostek na projekcie było wersjami, od których wychodzi plik (md5 `prosrc`); po wgraniu treść zgodna z plikiem, anon i authenticated bez EXECUTE (0/18), service_role wykonuje te same funkcje co wcześniej (6/9). Asercje z `pikeman_arquebusier_test.sql` na funkcjach w transakcji tylko do odczytu, która się cofnęła: 26/26 (31 rodzajów, tabele 29–30, koszty, reguły, czas, siła obrony, `unit_locked` bez A24/A55, `unit_age` w epoce III, bilans towarów). Zapisu zamku przez gracza nie da się tam uruchomić (rola MCP nie ustawi `session_replication_role`), sprawdza go lokalny pgTAP. Doradcy bez nowych uwag. Starszy klient działa dalej. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261204180000_mercenary` | #740 (#623) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `pikeman_arquebusier`, numer w historii poprawiony na numer pliku (MCP nadał `20261204102546`). Przed wgraniem 9 funkcji jednostek na projekcie było wersjami z `pikeman_arquebusier` (md5 `prosrc`); po wgraniu treść zgodna z plikiem, anon i authenticated bez EXECUTE (0/18), service_role wykonuje te same funkcje co wcześniej (6/9). Asercje z `mercenary_test.sql` na funkcjach w transakcji tylko do odczytu, która się cofnęła: 16/16 (32 rodzaje, tabele jednostki 31, koszt z toporem, reguły, czas, siła obrony, `unit_locked` bez A52, `unit_age` w epoce III, bilans towarów). Zapis zamku przez gracza sprawdza lokalny pgTAP. Doradcy bez nowych uwag. |
| `20261204230000_iron_buckler` | #749 (#534) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `artillery_age_four`, numer w historii poprawiony na numer pliku (MCP nadał `20261204132457`). Przed wgraniem funkcje zbrojowni na projekcie były wersjami z `powder_house` (35 przepisów, bilans 36 towarów); po wgraniu treść zgodna z plikiem (md5 `prosrc`). Asercje z `iron_buckler_test.sql` na funkcjach w transakcji, która się cofnęła: 39/39 (przepis, tempo, drewno, żelazo, 37 towarów i starszy klient z 36, koszt Puklerznika w epoce III i IV, bilans przy przejściu III → IV, anon i authenticated bez EXECUTE na 8 funkcjach, service_role na `castle_goods_problem`). Zapis zamku przez gracza sprawdza lokalny pgTAP. Doradcy bez nowych uwag. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261205100000_war_wagon` | #750 (#627) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `artillery_age_four` i `iron_buckler`, numer w historii poprawiony na numer pliku (MCP nadał `20261204134723`). Przed wgraniem 11 funkcji na projekcie było wersjami, od których wychodzi plik (md5 `prosrc`), a `plan_techs_problem` z armią różnił się od `mining` tylko usuniętym komentarzem. Asercje z `war_wagon_test.sql` na funkcjach i uprawnieniach w transakcji, która się cofnęła: 57/57 (37 rodzajów, tabele jednostki 36, koszt w epoce IV przez `unit_goods_cost_at`, A25 w drzewku, siła obrony 0, Osłona wozem po A25, `unit_locked` bez A25, `unit_age` w epoce III, anon i authenticated bez EXECUTE, service_role tam, gdzie wcześniej). Zapis zamku przez gracza sprawdza lokalny pgTAP. Doradcy bez nowych uwag. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261205120000_bot_castles_age_four` | #608 | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `quick_battle`, razem z nową wersją `start_attack` (v20); komentarze w bazie nadal mówią „ADR 0082” (to ADR 0083): 20 zamków-botów epoki IV (`idx` 60–79), checki `idx` 0–79 i `bots_beaten` 0–80, `advance_bots_beaten` z granicą 80 oraz `begin_attack` z odmową bota z epoki wyższej niż gracza (`bot_locked`, ADR 0083). Razem z nią Edge Function `start_attack` (`bot_idx` 0–79). Po wgraniu doradcy bez nowych uwag; na projekcie nie ma pgTAP, więc `bot_campaign_test.sql` sprawdza CI, a na projekcie sprawdzono uprawnienia (`bot_castles` tylko odczyt, `begin_attack` tylko `service_role`) |
| `20261207140000_tax_collector` | #796 (#372) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `shop_general_gold` (#791, nie zmienia tych samych funkcji), numer w historii poprawiony na numer pliku (MCP nadał `20261204230710`). Przed wgraniem 6 zmienianych funkcji na projekcie miało treść identyczną z `main` (md5 `prosrc`), po wgraniu 11 funkcji zgodnych z plikiem (md5). Odczyt na projekcie: RLS na `castle_tax`, gracz tylko `SELECT` (bez `INSERT`/`UPDATE`), anon bez dostępu, `claim_tax` tylko `service_role`, `tax_status` dla `authenticated`, wyzwalacz `castles_tax` włączony, tabela pusta. W transakcji, która się cofnęła: stawka i doby (2 doby 5 h → 2, limit 7 razem z zamkniętymi), drugi Poborca i poziom 2 odrzucone, bez G28 zablokowany, `claim_tax` dla nieznanego gracza `player_not_found`. Doradcy: przy nowej tabeli tylko ostrzeżenie o kontach anonimowych (polityka wymaga właściciela). Edge Function `tax_claim` wdrożona tego samego dnia (wersja 1, `verify_jwt` włączone, kod zgodny z plikiem). Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |

| `20261207130000_shop_general_gold` | #791 (#599) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `generals_age_ii`, numer w historii poprawiony na numer pliku (MCP nadał `20261204223605`; tego samego dnia poprawione też numery `generals_catalog`, `shop_general` i `generals_age_ii` na numery plików). Przed wgraniem `claim_offer` i `generals_gold` na projekcie były wersjami, od których wychodzi plik; po wgraniu treść zgodna z plikiem (md5 `prosrc`), `claim_offer` tylko dla service_role, `generals_gold` bez EXECUTE dla anon i authenticated. pgTAP `shop_general_test.sql` (bez `delete` ofert) na projekcie w transakcji, która się cofnęła: 20/20, w tym cena -150 w łupie czekającym; po teście 0 kont testowych. `shop_general_gold_test.sql` wymaga `session_replication_role` (niedostępnej przez MCP), sprawdza go lokalny pgTAP. Doradcy bez nowych uwag. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261207150000_generals_reserve` | #791 (#788, #797) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `tax_collector` (#372, `20261207140000` na `main`, stąd numer pliku 150000), numer w historii poprawiony na numer pliku. `ruler_gold_left` zawiera linię podatku z `tax_collector`; przed wgraniem `other_spend`, `checked_generals`, `check_castle_generals` i `ruler_gold_left` na projekcie były wersjami, od których wychodzi plik; po wgraniu treść 8 funkcji zgodna z plikiem (md5 `prosrc`), `generals_gold` usunięta. Na projekcie w transakcji, która się cofnęła: 12/12 (różnica generałów, `generals_kept`, liczniki istniejących zamków zerowe, 42501 na obu licznikach) i `shop_general_test.sql` 20/20. Reszta `generals_reserve_test.sql` wymaga `session_replication_role`, sprawdza ją lokalny pgTAP. Doradcy bez nowych uwag. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261208120000_knight` | #799 (#469) | wgrana 4.12.2026 przez MCP za zgodą właścicielki, po `generals_reserve` (i `stakes`, które nie zmienia funkcji jednostek), numer w historii poprawiony na numer pliku (MCP nadał `20261204232834`). Przed wgraniem 9 funkcji jednostek na projekcie było wersjami z `war_wagon` i `siege_workshop` (md5 `prosrc` `defense_strength` `3973a1ca…`); po wgraniu treść zgodna z plikiem (`7736b9c8…`), anon i authenticated bez EXECUTE (0/9), service_role wykonuje 6 funkcji jak wcześniej. Doradcy bez nowych uwag. |
### Migracje w repo niewgrane na produkcję

| Migracja | PR | Uwagi |
|---|---|---|

Stan na 2026-12-01, po wgraniu `20261202112000_mining`. Gdy plik migracji trafi na `main`, a nie zostanie od razu wgrany, dopisz go tutaj (wersja, nazwa, PR), a po wgraniu usuń.

### Pliki spoza tego repo

Repo panelu admina (`castle_defender_admin`) ma `20261123090000_feature_flags.sql`
i `20261123090100_feature_flags_search_path.sql`. Na produkcji ich wersji nie ma w historii;
tabelę `feature_flags` prowadzi tu `20261128170000_feature_flags`. Nie uruchamiaj
`supabase db push` z repo admina na tym projekcie.

### Jak naprawiać rozjazd

Gdy `supabase migration list` pokazuje wersję tylko zdalną i tylko lokalną dla tej samej nazwy:
najpierw porównaj schemat (funkcje, tabele, polityki) z plikiem, potem
`migration repair --status reverted <zdalna>` i `--status applied <lokalna>`. Tylko historia,
bez DDL i za zgodą właścicielki. Na koniec `supabase db push --dry-run` ma pokazać pustą listę.

Klient gry: `scripts/net/`. W kliencie tylko klucz publishable.
