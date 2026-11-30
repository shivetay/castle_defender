# Środowiska: staging i produkcja

Jak rozdzielamy testy od graczy: dwa projekty Supabase, dwa rodzaje buildów, dwa workery weryfikacji
na VPS i mapa, gdzie leży każdy klucz. Decyzja: [ADR 0036](castle-defender-vault/ADR/0036-osobny-projekt-supabase-dla-stagingu.md),
ticket: #514. Dokument nie zawiera żadnych wartości kluczy ani haseł, tylko ich nazwy i miejsca.

Stan na 30.11.2026. Skrypty są w repo i są gotowe do uruchomienia. Workflowy i kod gry jeszcze ich nie
używają: § 10 mówi, co trzeba wpiąć i w jakiej kolejności.

---

## 1. Przegląd

| | **staging** | **production** |
| --- | --- | --- |
| Projekt Supabase | `rppidrelebcsswhkupml` (darmowy) | `castle_defender`, `wabeqpqrllwolhsceycd` |
| Dane | kopia 1:1 z prod (§ 4), potem dane testerów | prawdziwi gracze |
| Push i `pg_cron` | **wyłączone** (bez tokenów, bez zadań crona) | włączone (ADR 0029) |
| Kto łączy | edytor Godota lokalnie, debug APK (`com.shivetay.dunhold.debug`), AAB stagingu na ścieżce testów zamkniętych w Play | AAB produkcji w Play (`com.shivetay.dunhold`) |
| `versionCode` | `kod × 10 + 1` (nieparzysty) | `kod × 10 + 0` (parzysty) |
| Napis w grze | „TEST” przy numerze wersji | brak |
| Worker na VPS | `verifier-staging` (limit 1 CPU, 1 GB) | `verifier` (bez limitu) |
| GitHub Environment | `staging` | `production` |
| Panel admina | nie (flagi i sklep ustawiasz SQL-em) | tak (Vercel, jak dziś) |
| Migracje i EF | najpierw tutaj, po każdym merge'u | dopiero po testach na stagingu, przy wydaniu |

Zasada nadrzędna: **żaden element stagingu nie zna adresu ani hasła prod i odwrotnie.** Pilnują
tego trzy osłony w skryptach (§ 9).

---

## 2. Mapa kluczy i sekretów

„Kto” to osoba, która ustawia i rotuje. Wszystkie wartości wpisuje właścicielka; agent nie widzi
ich i nie wkleja do repo, PR-ów ani czatu.

### 2.1 Klient (trafiają do APK/AAB, są publiczne z założenia)

| Nazwa | staging | production | Gdzie leży | Kto |
| --- | --- | --- | --- | --- |
| `SUPABASE_URL` | `https://rppidrelebcsswhkupml.supabase.co` | `https://wabeqpqrllwolhsceycd.supabase.co` | GitHub → Settings → Environments → `staging` / `production` → Variables | właścicielka |
| `SUPABASE_PUBLISHABLE_KEY` | `sb_publishable_…` stagingu | `sb_publishable_…` prod | jw. (Variables, nie Secrets: klucz jest publiczny) | właścicielka |
| `GOOGLE_WEB_CLIENT_ID` | ten sam klient Web | ten sam klient Web | jw. w obu Environments | właścicielka |
| `SUPABASE_ENV` | `staging` | `production` | wpisane w job workflowu, nie w zmiennych | repo |
| `config/supabase.json` (lokalnie) | **staging** | nigdy | komputer właścicielki, `.gitignore` | właścicielka |

Po przeniesieniu zmiennych do Environments usuń stare repozytoryjne `vars.SUPABASE_URL`
i `vars.SUPABASE_PUBLISHABLE_KEY`. Inaczej job bez `environment:` po cichu dostanie stare wartości.

### 2.2 Sekrety CI (nigdy w kliencie)

| Nazwa | Gdzie | Uwagi |
| --- | --- | --- |
| `GOOGLE_SERVICES_JSON` | Secrets repozytorium | jeden plik Firebase dla `com.shivetay.dunhold` i `.debug`; ten sam dla obu środowisk |
| `ANDROID_UPLOAD_KEYSTORE_BASE64`, `ANDROID_UPLOAD_KEY_ALIAS`, `ANDROID_UPLOAD_KEY_PASSWORD` | Secrets repozytorium | ten sam klucz wysyłania dla AAB prod i AAB stagingu (ta sama aplikacja w Play) |
| `SUPABASE_ACCESS_TOKEN` | — | **nie ustawiamy** w tej zmianie (bez automatycznych migracji, ticket na później) |

### 2.3 Supabase (po stronie serwera, osobno w każdym projekcie)

| Nazwa | staging | production | Gdzie |
| --- | --- | --- | --- |
| Hasło `postgres` | własne | własne | Dashboard → Settings → Database. Tylko do `clone_prod_to_staging.sh` i CLI, w zmiennej środowiska na czas jednej komendy |
| Klucz `sb_secret_…` / `service_role` | własny | własny | Dashboard → API Keys. Nie trafia do repo, CI ani VPS |
| Hasło roli `verifier` | **inne niż na prod** | własne | `alter role verifier login password '…'` w SQL Editorze danego projektu i w `.env` workera tego środowiska |
| `PUSH_CRON_SECRET` (secret EF) | **brak** | ustawiony | `supabase secrets set` |
| Vault `push_cron_secret`, `project_url` | **brak** | ustawione | `vault.create_secret` |
| `FCM_SERVICE_ACCOUNT` (secret EF pusha) | **brak** | ustawiony | `supabase secrets set` |
| Dostawca Google (Auth → Providers) | włączony, ten sam klient Web na liście | włączony | Dashboard → Authentication |
| Konta anonimowe | włączone | włączone | Dashboard → Authentication → Sign In / Providers |
| Klucze JWT | własne (nowy projekt) | własne | zarządza Supabase |

Brak sekretów pusha na stagingu jest celowy (decyzja #514). Jeśli kiedyś push na stagingu będzie
potrzebny, to osobna konfiguracja i osobny ticket.

### 2.4 VPS

| Plik | staging | production |
| --- | --- | --- |
| `.env` | `server/verifier/staging/.env` | `server/verifier/.env` |
| `VERIFIER_DATABASE_URL` | session pooler, użytkownik `verifier.rppidrelebcsswhkupml` | `verifier.wabeqpqrllwolhsceycd` |
| `WORKER_ID` | `vps-staging-1` (wymuszony prefiks `vps-staging-`) | `vps-1` |
| Packi | `server/verifier/staging/packs/` | `server/verifier/packs/` |
| Jednostka systemd | `castle-defender-verifier-staging` | `castle-defender-verifier` |

Oba `.env` mają `chmod 600` i są w `.gitignore` (`.env*`).

### 2.5 Rotacja

| Co | Jak | Co trzeba zaktualizować |
| --- | --- | --- |
| Klucz publishable | Dashboard → API Keys → nowy, stary wyłącz po wydaniu | Variable w Environment, nowy build; stare buildy przestaną się łączyć |
| Hasło `verifier` | `alter role verifier login password '<nowe>'` w danym projekcie | `.env` tego workera, `systemctl restart castle-defender-verifier[-staging]` |
| Hasło `postgres` | Dashboard → Settings → Database → Reset | nic w repo |
| Klucz `sb_secret_…` | Dashboard → API Keys | Edge Functions mają go z Supabase, nic w repo |

Wyciek klucza ze stagingu nie dotyka prod, bo projekty nie dzielą żadnego sekretu.

---

## 3. Przepływ zmiany (od teraz)

1. Merge PR-a z migracją lub Edge Function na `main`.
2. **Staging:** `bash tools/staging/deploy.sh staging` (migracje z podglądem, potem wszystkie EF).
   Po wgraniu: Advisors w dashboardzie stagingu i `verify_staging.sql` (crony nadal wyłączone).
3. Testy: debug APK albo AAB stagingu z Play na telefonie testera; worker stagingu weryfikuje ataki.
4. **Tag i wydanie** (`docs/PO-WYDANIU.md` § 1). Workflow buduje AAB prod i AAB stagingu.
5. **Prod:** `git checkout v<wersja>`, potem `bash tools/staging/deploy.sh prod`. Skrypt wymaga
   czystego drzewa, tagu `v*` i wpisania refu prod.
6. VPS prod: pack i `sim_versions` (`PO-WYDANIU.md` § 3), potem AAB prod do Play.

Nowy `sim_version` dostaje wiersz w `private.sim_versions` **na obu projektach**, a pack na
VPS leży w obu katalogach `packs/`. Staging dostaje je przed prod.

---

## 4. Kopia prod → staging

### 4.1 Co przenosi `tools/staging/clone_prod_to_staging.sh`

| Element | Czy przechodzi | Dlaczego |
| --- | --- | --- |
| Schemat (tabele, RLS, funkcje, granty) | tak, z migracji repo (`supabase db push`) | ta sama historia migracji co na prod, więc `deploy.sh` działa tak samo na obu |
| `public.*`, `private.*` | tak, 1:1 | zamki, ataki, ranking, ustawienia, `sim_versions`, flagi, sklep, poczta |
| `public.push_tokens`, `private.push_token_calls` | **nie** | staging nie wysyła pushy na telefony graczy |
| `auth.users`, `auth.identities` | tak, z podmianą danych osobowych | e-mail → `user-<id>@staging.invalid`, telefon → pusty, z profilu znikają imię, nazwisko, zdjęcie i e-mail |
| `sub` w tożsamości Google | tak | bez niego konto Google nie zaloguje się na stagingu; sam `sub` to pseudonim, nie e-mail |
| `auth.sessions`, `auth.refresh_tokens` | **nie** | tokeny prod nie mogą działać na drugim projekcie; telefon loguje się od nowa (§ 6.3) |
| Zadania `pg_cron` | **wyłączone** po kopii | migracje je zakładają, skrypt usuwa wszystkie (`attack_push`, `purge_inactive_guests`) |
| Vault, secrets EF, Storage | **nie** | sekrety są per projekt (§ 2.3) |

Dane z migracji (boty, ustawienia, flagi startowe) skrypt czyści przed wczytaniem kopii. Dzięki
temu staging ma dokładnie wiersze z prod, a nie sumę obu. Dane wczytują się w jednej transakcji
z `session_replication_role = replica`, więc wyzwalacze gry (sanity, rewizje, łup) nie przeliczają
kopiowanych wierszy. Tę samą metodę podaje przewodnik migracji projektów Supabase.

### 4.2 Przed pierwszym uruchomieniem

1. Komputer z repo na aktualnym `main` (migracje zgodne z prod, sprawdź
   „Historia migracji na produkcji” w `supabase/README.md`).
2. `psql` i `pg_dump` **w wersji 17** (serwer to Postgres 17), np. `brew install postgresql@17`
   albo `apt install postgresql-client-17`.
3. Supabase CLI (`supabase --version`) i `supabase login`.
4. Hasło `postgres` obu projektów (Dashboard → Settings → Database).
5. Adres połączenia obu projektów: Dashboard → **Connect** → *Session pooler* (port 5432).
   Nie *Transaction pooler* (6543), bo `pg_dump` go nie obsługuje.

### 4.3 Uruchomienie

```bash
cd ~/castle_defender
```

```bash
read -rs -p "Hasło postgres PROD: " P1; echo; read -rs -p "Hasło postgres STAGING: " P2; echo
```

```bash
export PROD_DB_URL="postgresql://postgres.wabeqpqrllwolhsceycd:$P1@<host-poolera-prod>:5432/postgres"
export STAGING_DB_URL="postgresql://postgres.rppidrelebcsswhkupml:$P2@<host-poolera-staging>:5432/postgres"
```

```bash
bash tools/staging/clone_prod_to_staging.sh
```

```bash
unset P1 P2 PROD_DB_URL STAGING_DB_URL
```

`read -rs` nie zapisuje haseł w historii powłoki. Skrypt:

- odmawia, gdy adresy są takie same, gdy `STAGING_DB_URL` zawiera ref prod albo gdy ref nie pasuje;
- pyta o potwierdzenie (wpisujesz `rppidrelebcsswhkupml`);
- trzyma zrzut w katalogu tymczasowym z prawami 700 i kasuje go zawsze, także po błędzie;
- **prod tylko czyta** (`pg_dump` i `count(*)`);
- na końcu wypisuje tabelę liczby wierszy prod i staging.

Prawidłowy wynik: liczby są równe w każdej tabeli poza `push_tokens` i `push_token_calls` (na stagingu 0),
a „Zadania crona na stagingu: 0”.

### 4.4 Po kopii (lista kontrolna)

1. `psql "$STAGING_DB_URL" --no-psqlrc -f tools/staging/verify_staging.sql`: każdy wiersz `ok = t`.
2. Dashboard stagingu → **Advisors** (Security i Performance): te same ostrzeżenia co na prod, bez nowych.
3. Authentication → Providers: konta anonimowe włączone, Google włączony z klientem Web.
4. Edge Functions: `bash tools/staging/deploy.sh staging` (migracje „up to date”, funkcje się wgrają).
5. Rola `verifier` na stagingu: `alter role verifier login password '<nowe, inne niż prod>'`.
6. Klucz publishable stagingu → Environment `staging` (§ 2.1) i lokalny `config/supabase.json`.
7. Smoke: debug APK ze stagingiem, nowe konto gościa, zapis zamku, atak na bota, wynik z workera stagingu.

### 4.5 Odświeżenie stagingu

To samo polecenie co w § 4.3. Nadpisuje cały staging stanem prod, więc dane testerów ze stagingu
**giną**, a konta usunięte na prod znikają też ze stagingu (RODO: usunięcie konta działa w obu
projektach). Prośba gracza o usunięcie konta między odświeżeniami: usuń je ręcznie także na
stagingu (Authentication → Users), tak samo jak na prod.

---

## 5. Buildy

### 5.1 Jak build wybiera klucze

Kod gry się nie zmienia: czyta `res://config/supabase.json`. Plik zapisuje
`.github/scripts/supabase_config.sh` ze zmiennych **GitHub Environment** danego joba:

| Job w `release.yml` | `environment:` | `SUPABASE_ENV` | Preset | Paczka | Cel |
| --- | --- | --- | --- | --- | --- |
| `apk` (Debug APK) | `staging` | `staging` | „Android (debug APK)” | `com.shivetay.dunhold.debug` | GitHub Release, instalacja ręczna |
| `aab` (AAB do Google Play) | `production` | `production` | „Android (Google Play AAB)” | `com.shivetay.dunhold` | Play → produkcja |
| `aab-staging` (nowy) | `staging` | `staging` | „Android (Google Play AAB)” | `com.shivetay.dunhold` | Play → test zamknięty |

Przed zapisem pliku `check_supabase_env.sh` sprawdza, że URL to dokładnie
`https://<ref właściwego środowiska>.supabase.co`. Pomyłka w zmiennych zatrzymuje build, zanim
cokolwiek się wyeksportuje. AAB produkcji bez adresu też jest błędem (gra offline w Play to pomyłka).

Pole `"env"` w `config/supabase.json` (dopisuje je `supabase_config.sh` z `SUPABASE_ENV`) to
podstawa napisu „TEST” w grze. Dzisiejszy klient je ignoruje, więc pole nic nie psuje przed § 10 krok 4.

### 5.2 `versionCode`

`.github/scripts/set_version_code.sh <production|staging>` ustawia na runnerze, przed eksportem:

```
versionCode = (MAJOR×10000 + MINOR×100 + PATCH) × 10 + kanał      kanał: production 0, staging 1
```

| Wersja | production | staging |
| --- | --- | --- |
| 0.7.0 | 7000 | 7001 |
| 0.7.1 | 7010 | 7011 |
| 0.8.0 | 8000 | 8001 |

- Repo zostaje przy kodzie z `tools/version.py` (700): skrypt zmienia `export_presets.cfg` tylko
  w kopii na runnerze. `python3 tools/version.py check` działa jak dziś.
- Play wymaga rosnącego kodu w całej aplikacji. Skok z 700 na 7000 jest dozwolony, ale jednorazowy:
  po pierwszym AAB z ×10 **każdy** kolejny AAB (także prod) musi iść przez `set_version_code.sh`.
- Staging z tego samego tagu ma zawsze kod o 1 wyższy, więc tester na ścieżce testów zamkniętych dostaje staging.
- **Nieparzysty `versionCode` = staging.** Takiego wydania nigdy nie promujesz do produkcji (§ 6.2).
- Debug APK nie idzie do Play, więc może dostać `set_version_code.sh staging` dla porządku, ale nie musi.

### 5.3 Lokalnie

`config/supabase.json` na komputerze wskazuje **staging** (wzór w `config/supabase.example.json`;
pole `env` ustaw na `"staging"`). Przycisk „Uruchom” w edytorze i eksport z edytora łączą się wtedy ze stagingiem.
AAB do Play buduj wyłącznie w CI, nie z edytora.

---

## 6. Google Play

### 6.1 Ścieżki

Jedna aplikacja **Dunhold** (`com.shivetay.dunhold`), dwie ścieżki:

| Ścieżka | Build | Kto |
| --- | --- | --- |
| Produkcja | AAB `dunhold-<V>-google-play-aab` (parzysty kod) | wszyscy gracze |
| Test zamknięty (np. „Staging”) | AAB `dunhold-<V>-staging-aab` (nieparzysty kod) | lista testerów |

Przy każdym tagu wgrywasz **oba** AAB: najpierw staging na test zamknięty, po testach prod
na produkcję. Nazwa wydania na ścieżce testów zawiera `STAGING`, np. `0.7.0 STAGING (7001)`.

### 6.2 Osłony przed promocją stagingu

Konsola Play pozwala jednym kliknięciem „Promuj wersję” z testu do produkcji, a CI tego nie zablokuje.
Wypromowany staging dostaliby wszyscy gracze, połączony z bazą testową. Dlatego:

1. **Nigdy nie używasz „Promuj wersję”** z testu zamkniętego. Produkcja dostaje zawsze własny AAB.
2. Nieparzysty `versionCode` = staging. Przed „Wdróż” na produkcji sprawdź, że kod jest parzysty.
3. `STAGING` w nazwie wydania w Play.
4. Napis „TEST” w grze: jeśli zobaczysz go w wersji z produkcji, natychmiast wstrzymaj wdrożenie
   (Play Console → Produkcja → Zatrzymaj wdrażanie) i wgraj AAB prod z wyższym kodem.

### 6.3 Testerzy: co muszą wiedzieć (do opisu ścieżki testów)

- Na ścieżce testów gra łączy się z serwerem testowym. Zamek z prawdziwej gry jest tam w stanie
  z dnia kopii, a postępy z testów nie przechodzą do prawdziwej gry.
- Konto gościa: sesja z prawdziwej gry nie działa na serwerze testowym (§ 4.1). **Patrz § 11, pytanie 1**:
  bez zmiany w kliencie przejście na ścieżkę testów może wyczyścić zamek na telefonie (ADR 0034).
- Konto Google: po przejściu zaloguj się Google ponownie, wróci zamek z dnia kopii.
- Wyjście ze ścieżki testów: Play zainstaluje wersję produkcyjną dopiero, gdy będzie miała wyższy kod
  niż zainstalowany staging (najbliższe wydanie) albo po odinstalowaniu.

---

## 7. VPS: dwa workery

VPS ma 2 rdzenie i 8 GB RAM. Worker prod działa bez zmian. Worker stagingu to osobny projekt
Compose z tego samego obrazu (`castle-defender-verifier:4.7.2`) i tego samego checkoutu repo.

| | prod | staging |
| --- | --- | --- |
| Katalog | `server/verifier/` | `server/verifier/staging/` |
| Projekt Compose | `verifier` | `verifier-staging` (`name:` w `staging/docker-compose.yml`) |
| Kontener | `verifier-verifier-1` | `verifier-staging-verifier-1` |
| Limity | brak | `cpus: 1.0`, `mem_limit: 1g`, `pids_limit: 256` |
| Osłona | — | `check_env.sh`: odmowa startu z adresem prod, `WORKER_ID` z prefiksem `vps-staging-`, `.env` z `chmod 600`, w trybie `worker` użytkownik `verifier.rppidrelebcsswhkupml` |

Plik `staging/docker-compose.yml` dziedziczy usługę z `../docker-compose.yml` (`extends`), więc
zmiana obrazu, tmpfs czy `read_only` w głównym pliku działa w obu. Wymaga Docker Compose ≥ 2.24
(`!override` dla wolumenów): `docker compose version`.

### 7.1 Uruchomienie (raz)

**Gdzie:** VPS (SSH). Ścieżka repo jak w `PO-WYDANIU.md` (podmień na swoją).

```bash
cd /opt/castle_defender && git pull origin main && cd server/verifier/staging
```

```bash
cp env.example .env && chmod 600 .env
```

W SQL Editorze **projektu staging** (`rppidrelebcsswhkupml`), jako `postgres`, z hasłem z `openssl rand -base64 32`:

```sql
alter role verifier login password '<nowe hasło, inne niż na prod>';
```

W `.env` ustaw `VERIFIER_DATABASE_URL` (Dashboard stagingu → Connect → Session pooler, użytkownik
`verifier.rppidrelebcsswhkupml`). Pack: `verify_<n>.pck` i `.sha256` z GitHub Release do `staging/packs/`:

```bash
cd packs && sha256sum -c verify_<n>.pck.sha256 && cd ..
```

```bash
bash check_env.sh && docker compose run --rm verifier smoke
```

```bash
docker compose run --rm verifier worker --once
```

Exit 1 i log „idle” przy pustej kolejce jest poprawny. Potem `VERIFIER_COMMAND=worker` w `.env` i autostart:

```bash
sudo cp castle-defender-verifier-staging.service /etc/systemd/system/
```

```bash
sudo systemctl daemon-reload && sudo systemctl enable --now castle-defender-verifier-staging
```

Popraw `WorkingDirectory` w jednostce, jeśli repo nie leży w `/opt/castle_defender`. Kontrola:

```bash
docker stats --no-stream verifier-staging-verifier-1 verifier-verifier-1
```

### 7.2 Na co dzień

- Nowy pack dla stagingu: do `staging/packs/` i `systemctl restart castle-defender-verifier-staging`.
- Wiersz `private.sim_versions` dodajesz w projekcie stagingu (przed prod).
- Zatrzymanie samego stagingu: `sudo systemctl stop castle-defender-verifier-staging`. Prod działa dalej.
- Logi: `docker compose -f /opt/castle_defender/server/verifier/staging/docker-compose.yml logs -f verifier`.

---

## 8. Panel admina

Na razie łączy się tylko z prod (decyzja #514). Flagi i sklep na stagingu ustawiasz SQL-em
w dashboardzie stagingu (`public.feature_flags`, `public.shop_groups`, `public.shop_offers`).
Gdy panel ma obsługiwać staging: Vercel Production → prod, Preview → staging, osobny PR
w `castle_defender_admin`.

---

## 9. Osłony (podsumowanie)

| Ryzyko | Osłona | Gdzie |
| --- | --- | --- |
| Kopia nadpisuje prod | odmowa, gdy `STAGING_DB_URL` zawiera ref prod; potwierdzenie refem stagingu; prod tylko czytany | `tools/staging/clone_prod_to_staging.sh` |
| Migracja wgrana na prod przed testami | prod tylko z czystego drzewa, z tagu `v*` i po wpisaniu refu | `tools/staging/deploy.sh` |
| Build prod z kluczem stagingu (i odwrotnie) | dokładne porównanie URL z refem środowiska | `.github/scripts/check_supabase_env.sh` |
| Worker stagingu pisze do prod | odmowa startu z adresem prod, użytkownik `verifier.<ref stagingu>`, prefiks `WORKER_ID` | `server/verifier/staging/check_env.sh` (też `ExecStartPre`) |
| Staging wypromowany w Play | nieparzysty kod, `STAGING` w nazwie, napis „TEST”, zakaz promocji | § 6.2 |
| Push z kopii trafia do graczy | bez tokenów, bez cronów, bez sekretów pusha | § 4.1, `verify_staging.sql` |
| Dane osobowe w drugim projekcie | podmiana e-maili i profilu Google; odświeżenie przenosi usunięcia | § 4.1, § 4.5 |
| To samo hasło na dwóch projektach | osobne hasło `verifier` i `postgres` | § 2.3 |

---

## 10. Wdrożenie: kolejność

| Krok | Kto | Co | Stan |
| --- | --- | --- | --- |
| 1 | właścicielka | kopia prod → staging (§ 4.3) i lista po kopii (§ 4.4) | skrypt gotowy |
| 2 | właścicielka | GitHub → Settings → Environments: `staging` i `production` z Variables z § 2.1; usuń repozytoryjne `vars.SUPABASE_*` | do zrobienia |
| 3 | agent (PR) | `release.yml`: `environment:` i `SUPABASE_ENV` w jobach, krok `check_supabase_env.sh` przed `supabase_config.sh`, `set_version_code.sh` przed eksportem, nowy job `aab-staging` (§ 5.1) | skrypty gotowe, workflow do wpięcia |
| 4 | agent (PR) | gra: napis „TEST” przy wersji, gdy `env == "staging"` (`SupabaseConfig`) i rozwiązanie § 11 pytanie 1 | do zrobienia |
| 5 | właścicielka | VPS: worker stagingu (§ 7.1) | pliki gotowe |
| 6 | właścicielka | Play: ścieżka testów zamkniętych, lista testerów, opis z § 6.3 | do zrobienia |
| 7 | agent (PR) | `PO-WYDANIU.md`: staging przed prod w każdym kroku, oba AAB | po kroku 3 |

Kroki 3 i 4 trzeba wydać razem: pierwszy AAB z `versionCode` ×10 musi już mieć napis „TEST” w buildzie stagingu.

### 10.1 Szkic joba `aab-staging` (do kroku 3)

Kopia joba `aab` z tymi różnicami:

```yaml
  aab-staging:
    name: AAB stagingu (test zamknięty)
    environment: staging
    # … te same kroki co w `aab` (Java, Godot, klucz wysyłania, wtyczki) …
      - name: Środowisko
        env:
          SUPABASE_ENV: staging
          SUPABASE_URL: ${{ vars.SUPABASE_URL }}
        run: bash .github/scripts/check_supabase_env.sh
      - name: Konfiguracja Supabase
        env:
          SUPABASE_ENV: staging
          SUPABASE_URL: ${{ vars.SUPABASE_URL }}
          SUPABASE_PUBLISHABLE_KEY: ${{ vars.SUPABASE_PUBLISHABLE_KEY }}
          GOOGLE_WEB_CLIENT_ID: ${{ vars.GOOGLE_WEB_CLIENT_ID }}
        run: bash .github/scripts/supabase_config.sh
      - name: versionCode stagingu
        run: bash .github/scripts/set_version_code.sh staging
    # … eksport „Android (Google Play AAB)”, artefakt dunhold-${VERSION}-staging-aab …
```

Job `aab` dostaje `environment: production`, `SUPABASE_ENV: production` w obu krokach
i `set_version_code.sh production`. Job `apk`: `environment: staging`.

---

## 11. Otwarte pytania (do decyzji właścicielki)

1. **Sesja telefonu przy przejściu na ścieżkę testów.** Staging i prod to ta sama aplikacja, więc mają ten sam
   `user://session.json` i ten sam zapis zamku. Po instalacji stagingu sesja z prod nie odświeży się
   na stagingu (`refresh_token_not_found`), a według ADR 0034 klient uzna konto za martwe i **skasuje zamek
   na telefonie**. To samo spotka testera, który wróci z testów na prod (sesja stagingu na prod).
   Gość traci wtedy zamek z prod na zawsze. Opcje:
   - (a, rekomendowana) build stagingu trzyma swoje pliki osobno (`user://staging/…`: sesja, zapis, `sync.json`).
     Przejście w obie strony niczego nie kasuje, a zamek z prod czeka na powrót. Zmiana w kliencie, krok 4 w § 10;
   - (b) kopiować do stagingu `auth.sessions` i `auth.refresh_tokens`. Przejście na staging działa, ale powrót
     na prod nadal kasuje zamek, a tokeny prod trafiają do drugiego projektu;
   - (c) zostawić, jak jest, i uprzedzić testerów (gość traci zamek z prod).
2. **Kopia z danymi graczy**: zostaje 1:1 z podmianą e-maili (decyzja #514). Jeśli liczba graczy urośnie,
   warto wrócić do pytania, czy staging nie powinien mieć tylko kont testerów.
