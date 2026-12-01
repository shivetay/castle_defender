# supabase/

Backend PvP: schemat Postgres, RLS, Edge Functions. Zmiany na projekcie w chmurze **tylko za zgodą**
właścicielki. Skill: `.claude/skills/supabase-security/`.

## Struktura

| Ścieżka | Rola |
|---|---|
| `config.toml` | Konfiguracja lokalnego stosu Supabase CLI |
| `migrations/` | Migracje SQL (schemat, RLS, granty) |
| `functions/` | Edge Functions (np. `start_attack/`) |
| `tests/database/` | Testy pgTAP: RLS (`rls_test.sql`), dobór, atak, ranking PvP (`ranking_test.sql`) i PvE (`pve_ranking_test.sql`), zwiad (`scouting_test.sql`), epoka z zamku (`castle_age_test.sql`), perk władcy (`ruler_perk_test.sql`), garnizon Dworu (`garrison_test.sql`), surowce i łup PvP na serwerze (`resource_sanity_test.sql`), zabudowa (`building_sanity_test.sql`), badania, wojsko i towary (`army_research_goods_sanity_test.sql`), bilans surowców (`economy_growth_test.sql`), fale PvE na serwerze (`pve_wave_test.sql`), weryfikacja ataków PvP przez worker (`attack_verification_test.sql`), kampania zamków-botów (`bot_campaign_test.sql`), weryfikacja ataków na zamki-boty (`bot_verification_test.sql`), porzucony atak rozstrzygany przez serwer (`abandoned_attack_test.sql`), straty armii na serwerze (`army_losses_test.sql`), układ obrony z zamku (`defense_sanity_test.sql`), status `failed` po nieudanej weryfikacji (`finish_failed_status_test.sql`), tokeny push i jeden push na atak (`push_tokens_test.sql`), flagi z panelu admina (`feature_flags_test.sql`), pomijanie niezmienionych części przy zapisie zamku (`castle_push_skip_test.sql`) |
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
| `20261201200000_siege_engineering` | #537 (#105 a) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, numer w historii poprawiony na numer pliku (MCP nadał `20261201092026`). Treść funkcji jak w pliku, w kilku ciałach funkcji bez komentarzy `--`. `defense_strength` nadpisała potem `artillery` (#539). Odczyt na projekcie w transakcji, która się cofnęła: 23 jednostki, Taran 5 Ży/h, reguły 20–22, brak uprawnień gracza. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201210000_cover_engines` | #537 (#105 a) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, zaraz po `siege_engineering`, numer w historii poprawiony na numer pliku (MCP nadał `20261201092357`). Logika jak w pliku, w `plan_techs_problem` bez komentarza w pętli. Odczyt na projekcie: Osłona Kota z A6 przechodzi, piechota bez A21 dostaje `bad_plan`, gracz nie wywoła funkcji. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |
| `20261201220000_artillery` | #539 (#105 b) | wgrana 1.12.2026 przez MCP za zgodą właścicielki, po `cover_engines`, numer w historii poprawiony na numer pliku (MCP nadał `20261201095405`). Logika jak w pliku. Odczyt na projekcie w transakcji, która się cofnęła: 27 jednostek, utrzymanie, reguły i towary artylerii, A35/A36/A9 w drzewku, siła obrony artylerii 0, brak uprawnień gracza. Pliku nie zmieniaj przed merge'em (poprawki nową migracją); po merge'u usuń wiersz |

### Migracje w repo niewgrane na produkcję

| Migracja | PR | Uwagi |
|---|---|---|
| `20261201230000_siege_tower_miner` | #105 PR (c) | Wieża oblężnicza i Górnik (jednostki 27–28), A10 i A30. Wgrać przed wydaniem klienta, za zgodą właścicielki; potem usunąć wiersz |

Stan na 2026-12-01, po wgraniu `20261201220000_artillery`. Gdy plik migracji trafi na `main`, a nie zostanie od razu wgrany, dopisz go tutaj (wersja, nazwa, PR), a po wgraniu usuń.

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
