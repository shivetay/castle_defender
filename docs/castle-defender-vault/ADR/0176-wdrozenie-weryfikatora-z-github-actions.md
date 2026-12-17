# ADR 0176: Wdrożenie workera weryfikacji z GitHub Actions

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** brak

## Kontekst

Pack `verify_<sim_version>.pck` buduje i sprawdza workflow „Wydanie”, ale na VPS trafiał ręcznie: SSH, pobranie,
`SIM_VERSION` w `.env`, `verify-pack`, restart, a na końcu wpis w `private.sim_versions` w SQL Editorze
(`docs/PO-WYDANIU.md`, krok 3). Przy 0.20.0 wpis powstał dopiero po publikacji w Play i do 07:09 gracze z nową
wersją nie mogli atakować innych graczy (`docs/wdrozenia/0.20.0.md`).

[[ADR/0124-srodowisko-testowe-i-droga-wydania|ADR 0124]] odrzucił przycisk w GitHub Actions do włączania testu,
bo wymagał klucza SSH roota w sekretach GitHuba. Repo jest publiczne.

## Decyzja

1. **Workflow „Wdrożenie weryfikatora”** (`deploy-verifier.yml`), tylko ręcznie i tylko z `main`: cel `test` albo
   `production` i wersja gry. Produkcja czeka na zatwierdzenie właścicielki w środowisku GitHub `production`.
2. **Klucz SSH bez powłoki.** Każde środowisko ma własny klucz. W `authorized_keys` ma on `restrict` i
   `command="…/deploy.sh <cel>"`, więc uruchamia tylko `server/verifier/deploy.sh` ze stałym celem. Skrypt
   przyjmuje wersję `X.Y.Z` (dla testu także sumę SHA-256 packa) i odrzuca każde inne żądanie.
3. **Skąd pack.** Produkcja: VPS sam pobiera pack z GitHub Release `vX.Y.Z`, więc klucz produkcji nie pozwala
   wgrać własnego pliku. Test: pack z artefaktu ostatniego przebiegu „Wydanie” w tym repo idzie przez SSH, bo przed
   tagiem nie ma Release.
4. **Kolejność na VPS:** suma SHA-256, kod z `main` (tylko fast-forward), obraz, `verify-pack` w osobnym kontenerze
   bez adresu bazy, podmiana packa i `SIM_VERSION`, restart, sprawdzenie, że worker połączył się z bazą i działa.
   Błąd przed restartem zostawia działającego workera. Stare packi zostają.
5. **Wpis w `private.sim_versions`** robi workflow na końcu, hasłem `SUPABASE_DB_PASSWORD`, które środowisko już ma.
   Wersji wyłączonej ręcznie (`supported = false`) nie włącza z powrotem.
6. **Logi Actions są publiczne**, więc skrypt nie wypisuje logów workera, `.env` ani adresu bazy.

Zmienia to odrzuconą opcję „Przycisk w GitHub Actions” z ADR 0124; reszta ADR 0124 obowiązuje.

## Rozważane opcje

- **SSH z kluczem ograniczonym do jednego skryptu** (wybrana): przebieg i błąd widać w Actions, a wyciek klucza
  pozwala najwyżej wdrożyć wersję, która już jest w Release.
- **Zwykły klucz roota w sekretach**: wyciek daje cały VPS; odrzucony jak w ADR 0124.
- **Runner GitHuba na VPS**: w publicznym repo kod z cudzego PR-a mógłby trafić na serwer; odrzucony.
- **Timer na VPS, który sam pobiera nowe Release**: bez klucza, ale bez zatwierdzenia i bez wyniku w Actions;
  odrzucony.
- **Obraz w GHCR (PR #840)**: nie rozwiązuje packa, restartu ani wpisu w bazie, a obraz zmienia się rzadko; odrzucony.

## Konsekwencje

- Właścicielka raz zakłada dwa klucze i sekrety `VPS_HOST`, `VPS_HOST_KEY`, `VPS_DEPLOY_KEY` w środowiskach `test`
  i `production` (`server/verifier/README.md`). Do tego czasu workflow kończy się błędem „Brak sekretu”.
- Klucz testu pozwala uruchomić dowolny pack w kontenerze testowym (bez roota, z bazą testową). Środowisko `test`
  nie ma zatwierdzania, więc użyje go każdy z prawem zapisu do repo.
- `deploy.sh` działa jako root z checkoutu produkcji na `main`, więc merge do `main` zmienia to, co uruchomi następne
  wdrożenie. Merge robi tylko właścicielka.
- Packów nie ma już w obrazie (`.dockerignore`); compose i tak montuje katalog `packs/`.
- Ręczna droga z `docs/PO-WYDANIU.md` zostaje na awarię CI.

## Dotknięte notatki

- [[Serwer]]: wdrożenie packa na VPS, kolejność wydania.
