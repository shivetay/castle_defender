# ADR 0036: Osobny projekt Supabase dla stagingu, buildy i worker per środowisko

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #514

## Kontekst

Do tej pory był jeden projekt Supabase, `castle_defender` (`wabeqpqrllwolhsceycd`). Ma wszystkie
migracje z repo i prawdziwych graczy. Debug APK i AAB do Play brały te same zmienne repozytorium
`SUPABASE_URL` i `SUPABASE_PUBLISHABLE_KEY` (`.github/scripts/supabase_config.sh`), a na VPS działał
jeden worker weryfikacji. Testy migracji, Edge Functions i nowych buildów szły więc na produkcji.
[[Serwer]] § 1 zakładał odwrotny podział (obecna baza jako staging, nowy projekt prod). Właścicielka
zdecydowała inaczej: obecna baza zostaje produkcją, a staging to nowy, darmowy projekt.

## Decyzja

- **prod** = `castle_defender`, `wabeqpqrllwolhsceycd`, bez zmiany kluczy i danych.
  **staging** = `rppidrelebcsswhkupml` (darmowy projekt).
- Staging dostaje **kopię 1:1** prod. Schemat idzie z migracji repo (`supabase db push`, ta sama historia),
  dane z `public`, `private`, `auth.users` i `auth.identities`. Bez `public.push_tokens`,
  `private.push_token_calls`, sesji i tokenów odświeżania. E-maile są podmienione na
  `user-<id>@staging.invalid`, a z profilu Google znikają imię i zdjęcie. Na stagingu nie działają
  zadania `pg_cron` i nie ma sekretów pusha. Kopię robi `tools/staging/clone_prod_to_staging.sh`,
  który uruchamia właścicielka. Odświeżenie to pełne nadpisanie z prod.
- Migracje i Edge Functions idą **najpierw na staging**, a na prod dopiero po testach, z tagu `v*`
  (`tools/staging/deploy.sh`).
- Klucze klienta leżą w GitHub Environments `staging` i `production`. Debug APK i nowy job `aab-staging`
  biorą `staging`, a AAB do produkcji bierze `production`. `check_supabase_env.sh` zatrzymuje build
  z refem drugiego środowiska. `config/supabase.json` dostaje pole `env`, a build stagingu pokazuje
  napis „TEST” przy wersji. Lokalny `config/supabase.json` wskazuje staging.
- Wersja testowa w Play to **ta sama aplikacja** `com.shivetay.dunhold` na ścieżce testów zamkniętych.
  `versionCode = kod × 10 + kanał` (prod 0, staging 1), ustawiany na runnerze przez
  `set_version_code.sh`. Przy każdym tagu do Play idą oba AAB. Staging nigdy nie jest promowany
  do produkcji: nieparzysty kod, `STAGING` w nazwie wydania, napis „TEST”.
- Na VPS (2 rdzenie, 8 GB) działa drugi worker `verifier-staging` z osobnym `.env`, packami,
  `WORKER_ID=vps-staging-1`, osobnym hasłem roli `verifier`, limitem 1 CPU i 1 GB oraz autostartem
  z systemd. `check_env.sh` nie pozwala mu wystartować z adresem prod.
- Panel admina na razie tylko na prod. Bez automatycznych migracji i automatycznego uploadu do Play
  (osobne tickety).

## Rozważane opcje

- **Obecna baza = prod, nowy darmowy projekt = staging** (wybrana): gracze i klucze w wydanym AAB
  zostają bez zmian, a migracja kont nie jest potrzebna.
- **Obecna baza = staging, nowy projekt = prod** (dawna rekomendacja w [[Serwer]]): odrzucona, bo
  prawdziwi gracze już są na obecnej bazie i przeniesienie ich wymagałoby nowego AAB z nowym kluczem.
- **Staging tylko ze schematem, bez danych graczy**: odrzucona przez właścicielkę. Kopia 1:1 daje
  realistyczne testy, a podmiana e-maili, brak tokenów push i przenoszenie usunięć przy odświeżeniu
  ograniczają ryzyko RODO.
- **Osobna aplikacja w Play** (`com.shivetay.dunhold.staging`): odrzucona przez właścicielkę na rzecz
  ścieżki testów w tej samej aplikacji. Wymagałaby nowego presetu, aplikacji Firebase i klienta OAuth.
  Cena wybranej opcji to schemat `versionCode` ×10 i ręczna osłona przed promocją.
- **Kopiowanie sesji do stagingu**: odrzucone. Tokeny prod nie powinny działać na drugim projekcie,
  a powrót na prod i tak by nie zadziałał.

## Konsekwencje

- Testy przestają ruszać prod. Każda zmiana serwera ma dwa kroki (staging, potem prod) i dwa wiersze
  `sim_versions`, a VPS dwa katalogi packów.
- Po pierwszym AAB z `versionCode` ×10 każdy AAB musi przejść przez `set_version_code.sh`.
  `tools/version.py` i `export_presets.cfg` w repo zostają bez zmian.
- Dane graczy są w dwóch projektach. Prośba o usunięcie konta między odświeżeniami dotyczy obu.
- **Otwarte:** ta sama aplikacja dzieli `user://session.json` i zapis zamku. Po przejściu na staging
  (i z powrotem) klient według [[ADR/0034-usuniete-konto-od-zera|ADR 0034]] uzna konto za martwe
  i skasuje zamek na telefonie. Rekomendacja: build stagingu trzyma pliki w `user://staging/`
  (`docs/SRODOWISKA.md` § 11). Do decyzji przed pierwszym AAB stagingu.
- Dalej (#514): wpięcie skryptów w `release.yml`, napis „TEST” w grze, Environments w GitHubie,
  worker stagingu na VPS, ścieżka testów w Play, aktualizacja `docs/PO-WYDANIU.md`.

## Dotknięte notatki

- [[Serwer]]: § 1 (staging i prod z refami), § 2 (Environments), § 4 (dwa workery), § 7 (komendy).
- [[Otwarte pytania]]: ustalenie środowisk i otwarte pytanie o sesję przy zmianie ścieżki.
