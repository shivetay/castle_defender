# Serwer

Praktyczny opis backendu Castle Defender / Dunhold: środowiska Supabase, migracje, Edge Functions,
worker weryfikacji na VPS i kolejność wdrożenia. Szczegóły checklisty po tagu: `docs/PO-WYDANIU.md`
w repo. Rozdział środowisk: [[ADR/0124-srodowisko-testowe-i-droga-wydania|ADR 0124]].

Stan na: 9.12.2026 (Europe/Warsaw).

Powiązane: [[Backend PvP]], [[Stack technologiczny]], [[Model wydania]], [[ADR/README|ADR]]
(szczególnie [[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|0006]],
[[ADR/0008-wersja-symulacji-ataku-z-klienta|0008]],
[[ADR/0009-model-balansu-epok-ciagla-krzywa|0009]])

---

## 1. Środowiska

Od 9.12.2026 ([[ADR/0124-srodowisko-testowe-i-droga-wydania|ADR 0124]]):

| Środowisko | Projekt Supabase | Kto łączy | Migracje |
| --- | --- | --- | --- |
| **local** | Docker (`supabase start`) | testy pgTAP, CI lokalne | zawsze |
| **test** | `zghohibhwpkqmfdiqizq`: schemat z migracji, konfiguracja skopiowana z prod (`tools/copy_test_config.py`), bez graczy | testowy APK, worker `verifier-test` na VPS | po merge'u do `main` |
| **prod** | `castle_defender`, ref `wabeqpqrllwolhsceycd` | AAB / Play, worker `verifier` na VPS | tylko przy wydaniu, po teście, za zgodą właścicielki |

Test nigdy nie zna haseł ani kluczy produkcji. Kopia konfiguracji to lista dozwolonych tabel (ustawienia,
wersje, flagi, boty, sezony, sklep, Dar władcy, wieści), `updated_by` jako NULL.

**Droga wydania:** serwer przed klientem, zmiany serwera zgodne wstecz. PR → merge (serwer na test) →
test (`test-env up`, nowy APK i poprzedni APK na serwerze testowym) → serwer na prod → Play test wewnętrzny
(ten sam AAB co na produkcję, wgrywa go job `play-internal` po zatwierdzeniu,
[[ADR/0138-automatyczne-wgrywanie-aab-na-test-wewnetrzny|ADR 0138]]) → produkcja w Play etapami 20% → 100% → `min_code` po 100%.

---

## 2. Klient i sekrety

- Klient Godot czyta `config/supabase.json` (`url` + `publishable_key`); plik poza gitem
  (`config/supabase.example.json` w repo).
- W kliencie **tylko** klucz publishable (`sb_publishable_…`). Nigdy `service_role` / `sb_secret_…`.
- CI (debug APK / AAB) zapisuje ten plik ze zmiennych: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`.
- Debug APK (`com.shivetay.dunhold.debug`) → test (zmienne środowiska GitHub `test`, testowe reklamy Google);
  AAB → prod (zmienne repozytorium). Job kończy się błędem, gdy adres wskazuje zły projekt
  ([[ADR/0124-srodowisko-testowe-i-droga-wydania|ADR 0124]]).
- Auth: anonimowe na start; konto Google przez token ID z Credential Manager, powiązane z kontem gościa (`link_identity`), a na nowym telefonie logowanie tym kontem przywraca zamek ([[ADR/0032-logowanie-google-przez-credential-manager|ADR 0032]]). Dostawca Google **per projekt** Supabase. Gdy konto zniknie z serwera (409 `23503` przy zakładaniu zamku albo martwy token odświeżania), telefon kasuje zamek i profil i zaczyna od zera na nowym koncie gościa ([[ADR/0034-usuniete-konto-od-zera|ADR 0034]]).
- Płatności Google Play: sekrety funkcji `GOOGLE_PLAY_SA` (konto serwisowe z dostępem do zamówień), `RTDN_AUDIENCE`
  i `RTDN_SERVICE_ACCOUNT` (Pub/Sub push do `play_rtdn`), tylko na prod, bo debug APK nie kupuje
  ([[ADR/0167-platnosci-serwer-zgoda-limity-retencja|ADR 0167]]).
- Flagi z panelu admina (`public.feature_flags`): klient tylko czyta, okno czasu na czasie serwera, bez wiersza
  `feature.*` włączone, reszta wyłączona; flaga nie przyznaje nagród ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]).
- Wieści na Tablicy (`public.news`): pisze je admin w panelu tokenem admina pod RLS, gracz czyta tylko opublikowane
  i niezarchiwizowane, bez usuwania; gra pobiera je co 15 minut i trzyma kopię na telefonie
  ([[ADR/0086-wiesci-z-panelu-admina|ADR 0086]]).
- Raporty błędów z gry (`public.client_errors`): logger Godota, domyślnie włączone z przełącznikiem w Ustawieniach,
  zapis przez Edge Function `client_errors` (100 wierszy na gracza na godzinę), odczyt tylko admin, 30 dni
  ([[ADR/0048-raporty-bledow-z-gry|ADR 0048]]). Są tam też numery błędów zgód Google i AdMob
  ([[ADR/0164-kody-bledow-reklam-w-raportach|ADR 0164]]).
- Zgłoszenia błędów od graczy (`public.bug_reports`): formularz „Zgłoś błąd” w Ustawieniach (ekran Konto), RPC
  `submit_bug_report` z graczem z tokenu, 3 na godzinę i 10 na dobę, odczyt i status tylko admin, zamknięte znikają
  po 90 dniach ([[ADR/0056-zgloszenia-bledow-od-graczy|ADR 0056]]).

---

## 3. Migracje i Edge Functions

| Ścieżka w repo | Rola |
| --- | --- |
| `supabase/migrations/` | SQL: schemat, RLS, granty, RPC `private.*` |
| `supabase/functions/` | Edge Functions (`launch_attack`, `finish_attack`, `defense_history`, `mail_claim` z [[ADR/0025-poczta-wladcy|ADR 0025]], `login_reward` z [[ADR/0119-dar-wladcy-nagroda-za-logowanie|ADR 0119]], `captives` z [[ADR/0256-jency-z-atakow-na-graczy|ADR 0256]], …) |
| `supabase/tests/database/` | pgTAP (RLS i sanity); CI job „Testy bazy” |

Zapis zamku (`UPDATE castles`) pomija przy zapisie gracza sprawdzenia części `data`, które się nie zmieniły
(zwykły zapis, najwyżej co 45 s według [[ADR/0173-zapis-zamku-co-45-s-bez-osobnej-obrony|ADR 0173]], zmienia tylko `economy` i `goods`), a bilans surowców, towary, rate limit i łup liczą się
zawsze ([[ADR/0036-zapis-zamku-pomija-niezmienione-czesci|ADR 0036]]). Koszt zapisu mierzy `tools/bench_castle_push.sh`
(lokalny klaster, porównanie wersji przez `BENCH_UNTIL`).

„Zacznij od nowa” na koncie z sesją idzie przez Edge Function `castle_reset` i `public.reset_castle`: serwer usuwa
zamek, obronę, łup czekający i zwiad gracza, a gra zakłada nowy zamek przez INSERT z tym samym seedem. Reset działa
raz na 10 minut i nie w trakcie ataku ([[ADR/0050-reset-zamku-na-serwerze|ADR 0050]]). Fale Oblężenia zaczynają się
po resecie od pierwszej, a fala w toku przepada ([[ADR/0152-reset-zamku-zeruje-fale|ADR 0152]]).
Start sezonu zeruje zamki tą samą funkcją w `season_tick`, a nowy zamek dostaje seed z łańcucha od `base`
z numeru sezonu i id gracza ([[ADR/0107-zerowanie-zamkow-na-start-sezonu|ADR 0107]]).

Sala chwały (`hall_of_fame`) i trofeum zwycięzcy (`player_rewards.top_trophy`) zapisuje `season_draft_tick` po 48 h od zamknięcia sezonu, razem z draftem. Do tego czasu admin może wykluczyć gracza z top 4 (`admin_season_top4_exclude`, wpis w `season_audit`), a serwer przelicza `top_place` ([[ADR/0114-sala-chwaly-wykluczenie-trofeum-zwyciezcy|ADR 0114]]).

Rutyna po merge feature’a, który rusza backend (ręcznie; zwykle robi to CI, patrz niżej):

1. Kod w repo — nie edytuj migracji już wgranej.
2. Opcjonalnie lokalnie: `supabase start` → `supabase test db`.
3. `supabase link --project-ref wabeqpqrllwolhsceycd`
4. Za zgodą właścicielki, z nazwą projektu: `supabase db push`. Najpierw sekcja „Historia migracji
   na produkcji” w `supabase/README.md` (zaległe `migration repair` i migracje niewgrane).
5. Potem EF: `supabase functions deploy … --project-ref …` (najpierw SQL, potem EF — EF może wołać nowe RPC).
   Przy zmianie `_shared` wgraj wszystkie funkcje.
6. Po wgraniu: Advisors (Security / Performance). RLS testuj w CI / lokalnie, nie „na żywo” na prod.

Od [[ADR/0124-srodowisko-testowe-i-droga-wydania|ADR 0124]] kroki 3–5 robi workflow `deploy-supabase.yml`:
sam na **test** po merge'u, który rusza `supabase/`, a na **prod** tylko ręcznie (`target: production`) po
zatwierdzeniu właścicielki. Ręczna droga wyżej zostaje na awarię CI. Migracje idą przez session pooler (IPv4,
`aws-1` dla testu, `aws-0` dla prod), bo runner GitHuba nie ma IPv6; hasło bazy jest w sekrecie
`SUPABASE_DB_PASSWORD` środowiska `test` i `production`.

Push po wyniku workera ([[ADR/0029-push-po-wyniku-workera|ADR 0029]]): `attack_push` wgrywa się z `--no-verify-jwt`
(woła ją tylko `pg_cron`). Sekret (co najmniej 32 znaki) ustawia właścicielka w dwóch miejscach: `supabase secrets set PUSH_CRON_SECRET=…`
i w Vault `select vault.create_secret('<ten sam>', 'push_cron_secret')`, a obok `select vault.create_secret('https://<ref>.supabase.co', 'project_url')`.
Bez tych wpisów zadanie `attack_push` w cronie nic nie wysyła.

Zmiany na projekcie w chmurze **tylko za zgodą właścicielki**, za każdym razem, z nazwą / refem.

---

## 4. Verifier (VPS)

Worker Godot headless + Python (`server/verifier/`): odtwarza bitwę i woła
`private.claim_verification` / `private.submit_verification`.

| Element | Uwaga |
| --- | --- |
| `VERIFIER_DATABASE_URL` | pooler, user `verifier.<project-ref>` — osobny `.env` / compose dla test i prod |
| Worker testowy | `/root/castle_defender_test`, compose `verifier-test`, `test-env up [czas] [--branch B]`, sam gaśnie po 2 h (max 8 h), limit 1 vCPU i 1,5 GB, odmawia startu z adresem prod ([[ADR/0124-srodowisko-testowe-i-droga-wydania\|ADR 0124]]) |
| Pack | `verify_$SIM.pck` z GitHub Release na dysku hosta |
| `private.sim_versions` | wiersz z `supported = true` **na tym samym** projekcie co worker |
| Tryb | `shadow` (porównanie) albo `enforce` (łup/ranking z wyniku workera) |
| `bot_verification_mode` | osobny klucz dla ataków na boty: `off` / `shadow` / `enforce`, domyślnie `shadow`; w `enforce` łup, PvE i `bots_beaten` idą z `verified_result` ([[ADR/0016-weryfikacja-atakow-na-zamki-boty\|ADR 0016]]) |
| Kolejka | najpierw ataki PvP, potem boty, FIFO w grupie; przed włączeniem `enforce` dla botów właścicielka podnosi `min_code` |
| Porzucone ataki | atak z zatwierdzonym planem porzucony w `shadow` / `enforce` idzie do kolejki, a wynik workera zamyka go jako `finished`; `claim_verification` sam porzuca ataki starsze niż 10 min ([[ADR/0018-porzucony-atak-rozstrzyga-serwer\|ADR 0018]]) |
| Pominięte ataki | Pomiń w `enforce`: `finish_attack` z `{"attack_id", "quick": true}` → `skip_attack` → kolejka od razu; po 3 nieudanych próbach armia wraca, a ranking się nie zmienia ([[ADR/0251-pomin-z-wynikiem-z-serwera\|ADR 0251]]) |
| Rozwiązane oddziały | `recruitment.disbanded` w zapisie zamku dolicza się do armii w obu zapisach (`army_with_disbanded`), więc szkolenie w miejsce rozwiązanych liczy się jak nowe; licznik nie maleje (`castles_a_disbanded`) ([[ADR/0253-rozwiazywanie-oddzialow\|ADR 0253]]) |
| Klient w `enforce` | telefon czeka na `finish_attack` ze statusem `verifying` / `failed` i odpytuje ponownie; bot odblokowuje się po potwierdzeniu serwera. Przed włączeniem `enforce` potrzebne są EF z #417 i wyższy `min_code` ([[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]]). Raport porzuconego ataku (#431): `finish_attack` w trybie „tylko stan” (`{"attack_id"}`), wdrożenie po stronie serwera przed klientem; migracja z filtrem `defense_history` i testami pgTAP ([[ADR/0028-raport-ataku-rozstrzygnietego-przez-serwer\|ADR 0028]]) |
| Podejrzane konta | `private.suspicious_players` (SQL Editor, 7 dni) i zakładka „Podejrzane konta” w panelu admina (7 albo 30 dni): atakujący z co najmniej 3 `mismatch` albo 20 % `mismatch` przy co najmniej 5 zweryfikowanych atakach, z wynikami według `sim_version` nad listą; bez kar, decyzja ręczna ([[ADR/0122-lista-podejrzanych-kont-z-niezgodnosci-weryfikacji\|ADR 0122]]) |
| `army_losses_min_sim` | próg wersji, od której straty armii odejmuje serwer (`0` = wyłączone, domyślnie); włączyć po wdrożeniu migracji i Edge Functions ([[ADR/0019-straty-armii-liczy-serwer\|ADR 0019]]) |
| Fale PvE | nie idą do workera: wynik `won` z telefonu, nagroda raz na falę i konto (`end_wave`, #288). Ryzyko przyjęte na MVP; wariant twardy, gdy fale staną się powtarzalne, nagroda przestanie być jednorazowa albo suma nagród przekroczy 2× obecną ([[ADR/0024-fale-pve-limit-ekonomiczny\|ADR 0024]]). Fale po samouczku: zasoby i towary z licznika serwera, najwyżej 5 nagród na dobę, wygrana po 30 s ([[ADR/0104-nagrody-fal-po-samouczku\|ADR 0104]]). Stan limitu i czas do następnej nagrody gra czyta z `wave_rewards_status` (tylko własny, #1156) |

Ryzyka: testowy worker piszący do prod (blokuje to `test-env`); pack bez wiersza `sim_versions` → `unsupported_version`
/ ataki `failed`; wspólne hasło między projektami.

---

## 5. `sim_version` i progi klienta

- Atak PvP liczy się packiem wersji, którą klient podał przy zatwierdzeniu
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Bez packa / bez wiersza w
  `sim_versions` — atak zablokowany.
- `public.client_versions`: `min_code` (blokada) i `recommended_code` (komunikat)
  ([[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]]).
- Zwykle: najpierw `recommended_code`, potem `min_code` po ~48 h. **Wyjątek** przy łamiącym
  bilansie (np. #384 / [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]): `min_code`
  od razu z wydaniem klienta — stary klient inaczej płaci za epokę II i dostaje
  `economy_too_fast` / `build_too_fast`.

---

## 6. Kolejność wdrożenia (skrót)

**Najpierw serwer, potem telefony.** Pełna lista: `docs/PO-WYDANIU.md`.

1. Tag / Release w GitHubie (CI zielone, pack `verify_$SIM.pck` w Release).
2. Staging: migracje + EF + smoke na debug APK (GitHub Release albo, po zatwierdzeniu joba `drive-debug-apk`, Dysk Google:
   [[ADR/0170-debug-apk-na-dysku-google|ADR 0170]]).
3. Prod (gdy istnieje): te same migracje → EF → VPS pack + `sim_versions` + restart workera.
4. Dopiero potem AAB / Play z kluczem **prod**: zatwierdzasz job `play-internal` w przebiegu `Wydanie`,
   który wgrywa AAB na test wewnętrzny ([[ADR/0138-automatyczne-wgrywanie-aab-na-test-wewnetrzny|ADR 0138]]).
5. Progi `recommended_code` / `min_code` (z wyjątkiem z §5).
6. Dopiero po wydaniu z #417 i podniesieniu `min_code` włącz `enforce`, osobno dla PvP i botów ([[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]]).

Pułapki z ostatnich PR-ów:

| Objaw | Przyczyna | Kolejność |
| --- | --- | --- |
| `unknown_field` z EF | nowy klient, stara allowlista EF | najpierw `functions deploy`, potem APK (#382) |
| `economy_too_fast` / `build_too_fast` | nowy bilans na serwerze, stary klient | migracja + klient razem; potem `min_code` (#384) |
| `first_save_trimmed` w logu bazy | zamek nowego konta miał nadmiar surowców, serwer go obciął ([[ADR/0228-pierwszy-zapis-obcina-nadmiar\|ADR 0228]]) | nic; seria takich wpisów to sygnał, że limit pierwszego zapisu jest za mały |
| `unsupported_version` | brak `sim_versions` albo packa | insert + pack **przed** APK |
| Merge ≠ fix na serwerze | PR scalony, migracja/EF nie wgrane | osobny krok ops na właściwy project-ref |

---

## 7. Szybkie komendy

```bash
# Test (najpierw tu)
export TEST_REF=zghohibhwpkqmfdiqizq
supabase link --project-ref "$TEST_REF"
supabase db push
supabase functions deploy --project-ref "$TEST_REF"

# Prod (przy wydaniu, za zgodą właścicielki)
export PROD_REF=wabeqpqrllwolhsceycd
supabase link --project-ref "$PROD_REF"
supabase db push
supabase functions deploy --project-ref "$PROD_REF"

# Kopia konfiguracji prod → test (bez graczy)
PROD_DATABASE_URL=... TEST_DATABASE_URL=... python3 tools/copy_test_config.py
```

Lokalny klient: `config/supabase.json` → URL i publishable key z projektu testowego (do testów) albo prod.

Repo: `supabase/README.md`, `server/verifier/README.md`, `.github/scripts/supabase_config.sh`.
