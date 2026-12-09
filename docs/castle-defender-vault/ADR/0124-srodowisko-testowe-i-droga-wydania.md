# ADR 0124: Środowisko testowe i droga wydania do produkcji

- **Status:** przyjęty
- **Data:** 2026-12-09
- **Issue:** brak

## Kontekst

Do 9.12.2026 gra miała jeden projekt Supabase, `castle_defender` (`wabeqpqrllwolhsceycd`), i jednego
workera weryfikacji na VPS (`/root/castle_defender`, kontener `verifier-verifier-1`). [[Serwer]] nazywał
ten projekt stagingiem, choć grają na nim prawdziwi gracze. Zmian serwera (migracje, Edge Functions,
nowy pack) nie dało się sprawdzić nigdzie poza produkcją. Worker sam pobiera zadania z kolejki w bazie
(`private.claim_verification`), więc drugi worker podłączony do tej samej bazy zabierałby prawdziwe ataki,
a w trybie `enforce` sam by je rozstrzygał.

VPS (2 vCPU, 7,7 GB RAM) ma dużo zapasu: produkcyjny worker zajmuje ok. 0,6 GB.

## Decyzja

1. **Dwa środowiska.** `castle_defender` (`wabeqpqrllwolhsceycd`) to **produkcja**. Test to osobny projekt
   Supabase `zghohibhwpkqmfdiqizq`. Test nigdy nie zna haseł ani kluczy produkcji.
2. **Baza testowa = kopia produkcji bez graczy.** Schemat pochodzi z migracji w repo. Dane to tylko tabele
   konfiguracyjne z listy dozwolonych w `tools/copy_test_config.py`: `private.settings`,
   `private.sim_versions`, `public.client_versions`, `feature_flags`, `bot_castles`, `seasons`,
   `shop_groups`, `shop_offers`, `login_reward_settings`, `news`. Kolumny `updated_by` (konto admina) idą
   jako NULL. Kopię odświeża właścicielka przed cyklem wydania. Gracze testowi to konta na telefonach
   właścicielki.
3. **Testowy worker na VPS.** Osobny checkout `/root/castle_defender_test` z wybieraną gałęzią, własnym
   `.env` i packami, compose `verifier-test` z obrazem `castle-defender-verifier-test:4.7.2` i
   `WORKER_ID=vps-test`. Limity: `cpus: 1`, `cpu_shares: 256`, `mem_limit: 1536m`, `pids_limit: 256`.
   Bez restartu i bez jednostki systemd: po awarii lub restarcie VPS test zostaje wyłączony.
4. **Na żądanie.** `test-env up [czas] [--branch B]` włącza test i ustawia timer systemd, który go wyłącza:
   domyślnie po 2 h, najwyżej po 8 h. `test-env` odmawia startu, gdy `.env` wskazuje projekt produkcyjny.
5. **Droga wydania.** Serwer zawsze przed klientem, a zmiany serwera zgodne wstecz (migracje tylko dodają,
   usuwanie po odcięciu starych klientów przez `min_code`):
   1. PR: CI.
   2. Merge do `main`: migracje i Edge Functions na **test** automatycznie.
   3. Test: `test-env up`, testowy APK z nową wersją i poprzedni APK ze sklepu na tym samym serwerze
      testowym (zgodność wstecz), `verification_health` bez `mismatch` i `failed`.
   4. Prod, za zgodą właścicielki: migracje, Edge Functions (workflow z zatwierdzeniem), pack, `sim_versions`.
   5. Play, test wewnętrzny: ten sam AAB, który pójdzie na produkcję (baza prod): płatności, logowanie Google,
      reklamy, pełny atak.
   6. Opcjonalnie test zamknięty przy większych wydaniach.
   7. Produkcja w Play etapami: 20%, po 24 h obserwacji 100%.
   8. `min_code` po 100%, z wyjątkiem wydań łamiących bilans lub symulację.
6. **Build testowy** to debug APK z istniejącym osobnym pakietem `com.shivetay.dunhold.debug`: instaluje się
   obok wersji ze sklepu, wskazuje bazę testową (zmienne środowiska GitHub `test`) i ma testowe reklamy Google.
   Płatności i logowanie Google sprawdza się w kroku 5 (test wewnętrzny Play). AAB bierze zmienne repozytorium
   (produkcja). Każdy z dwóch jobów kończy się błędem, gdy jego adres Supabase wskazuje inny projekt.
7. **Wdrożenie Supabase w CI** (`deploy-supabase.yml`): po merge'u na `main`, który rusza `supabase/`,
   migracje (`supabase db push`) i Edge Functions idą same na test. Na produkcję tylko ręcznie
   (`target: production`), w środowisku GitHub `production` z zatwierdzeniem właścicielki i tylko z `main`.
   Supabase CLI instaluje skrypt z przypiętą wersją i sumą SHA-256, bez akcji z Marketplace.
   Runner GitHuba nie ma IPv6, a bezpośredni adres bazy działa tylko po IPv6, więc `db push` łączy się przez
   session pooler (IPv4) z hasłem bazy z sekretu `SUPABASE_DB_PASSWORD`, osobnym w środowisku `test`
   i `production`. Host poolera dla każdego projektu jest wpisany w workflow.

## Rozważane opcje

- **Osobny projekt Supabase na test** (wybrana): pełna izolacja kolejki weryfikacji i haseł.
- **Ta sama baza, worker testowy tylko w `smoke`/`verify-pack`**: nie sprawdza kolejki ani nowych migracji.
- **Lokalny Supabase w Dockerze na VPS**: więcej utrzymania i inna konfiguracja niż w chmurze.
- **Przycisk w GitHub Actions do włączania testu**: wymaga klucza SSH roota w sekretach GitHuba; odrzucony.
- **Ten sam pakiet dla buildu testowego (Internal App Sharing)**: zastępuje wersję ze sklepu; odrzucony
  na co dzień.
- **Nowy pakiet `com.shivetay.dunhold.test`**: odrzucony, bo debug APK ma już osobny pakiet `.debug`.
- **Dwa środowiska GitHub ze wszystkimi zmiennymi**: środowisko nie może usunąć zmiennej, a AAB w `production`
  czekałby na zatwierdzenie przy każdym buildzie; zmienne repozytorium zostają produkcją, `test` je nadpisuje.

## Konsekwencje

- VPS: drugi checkout i drugi obraz (ok. 1 GB dysku); test nie zabiera produkcji więcej niż 1 vCPU i 1,5 GB.
- Odświeżenie kopii czyści też dane testowych graczy zależne od tabel z listy (ataki na boty, odbiory sklepu,
  wyniki sezonów).
- Nowa tabela konfiguracyjna nie trafi na test sama: trzeba ją dopisać do listy w `copy_test_config.py`.
- Projekt testowy potrzebuje własnych sekretów: hasło roli `verifier`, `PUSH_CRON_SECRET`, Vault
  `project_url`, dostawca Google, klucze płatności.
- Debug APK (także ten w GitHub Release) nie łączy się już z produkcją; do gry na prod służy wersja z Play.
- Migracje na produkcję nie idą już ręcznie z komputera, tylko przez zatwierdzony workflow (ręczna droga
  zostaje na awarię CI). Kolejność kroków wydania: `docs/PO-WYDANIU.md` (krok 0 „Test przed wydaniem”).

## Dotknięte notatki

- [[Serwer]]: tabela środowisk (prod i test), worker testowy na VPS, droga wydania.
