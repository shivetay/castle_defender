# Po każdym wydaniu: serwer i Google Play

Lista kroków dla właścicielki po każdym wydaniu `vX.Y.Z`. Kolejność ma znaczenie:
**najpierw test, potem serwer produkcji (Supabase i VPS), dopiero potem telefony (Google Play)**.
Nowy klient nie może trafić do graczy, zanim serwer go obsłuży, a zmiany serwera muszą działać także
z poprzednią wersją gry ze sklepu ([ADR 0124](castle-defender-vault/ADR/0124-srodowisko-testowe-i-droga-wydania.md)).

Środowiska: **test** = projekt Supabase `dunholm_dev` (`zghohibhwpkqmfdiqizq`), debug APK
(`com.shivetay.dunhold.debug`) i worker `verifier-test` na VPS. **prod** = `castle_defender`
(`wabeqpqrllwolhsceycd`), AAB w Google Play i worker `verifier`.

Gdzie co robisz:

| Krok | Gdzie |
|---|---|
| 0. Test przed wydaniem | telefon z debug APK, VPS (`test-env`), przeglądarka |
| 1. Wydanie w GitHubie | komputer z repo (albo VPS) i przeglądarka |
| 2. Supabase | komputer z Supabase CLI i Dashboard |
| 3. Worker | **VPS** (SSH) |
| 3.3 i 5 (SQL) | Supabase → SQL Editor, liczby wpisujesz ręcznie |
| 4. Google Play | przeglądarka |
| 6. Progi wersji (SQL) | Supabase → SQL Editor, po publikacji w Play |

W każdym terminalu, w którym wykonujesz polecenia (komputer, VPS), najpierw ustaw zmienne. `export` działa
tylko w bieżącym oknie, więc po każdym nowym logowaniu przez SSH ustawiasz je od nowa. W katalogu repo,
po `git pull` na `main`:

```bash
export V=$(python3 tools/version.py current)                       # np. 0.6.0
export SIM=$(echo "$V" | awk -F. '{print $1*10000 + $2*100 + $3}')  # np. 600
export PREV=$(git tag --list 'v*' --sort=-v:refname | grep -vx "v$V" | head -1)  # poprzedni tag
echo "V=$V SIM=$SIM PREV=${PREV:-brak}"
```

`PREV=brak` oznacza pierwszy tag. Wtedy pomiń polecenia z `$PREV`: migracje i Edge Functions sprawdzasz
w Dashboardzie (Database → Migrations, Edge Functions).

Po wdrożeniu zapisz przebieg w `docs/wdrozenia/<wersja>.md` (godziny, wyniki, co zostało, uwagi), wzór: `docs/wdrozenia/0.12.0.md`.

Sekretów (hasło roli `verifier`, klucz wysyłania Androida, `service_role`) nie wklejasz do issue,
PR, czatu ani logów.

---

## 0. Test przed wydaniem

**Gdzie:** VPS (SSH), telefon, przeglądarka. Przed tagiem, na `main` z tym, co ma wejść do wydania.

Migracje i Edge Functions trafiają na test same po każdym merge'u na `main`, który rusza `supabase/`
(workflow „Wdrożenie Supabase”, cel `test`). Sprawdź, że ostatni przebieg jest zielony.

1. **Konfiguracja jak na prod** (raz na cykl wydania, kasuje też dane testowych graczy zależne od tych tabel):

   ```bash
   PROD_DATABASE_URL=... TEST_DATABASE_URL=... python3 tools/copy_test_config.py
   ```

2. **Build testowy:** Actions → **Wydanie** → Run workflow na `main`. Debug APK z tego przebiegu wskazuje bazę
   testową i ma testowe reklamy Google; pack `verify_$SIM.pck` też jest w artefaktach.
3. **Worker testowy** na VPS: skopiuj pack do `/root/castle_defender_test/server/verifier/packs/`, ustaw
   `SIM_VERSION` w tamtym `.env` i dodaj wersję na teście
   (`insert into private.sim_versions (version, supported) values ($SIM, true);` w SQL Editorze `dunholm_dev`), potem:

   ```bash
   test-env up 2h
   ```

4. **Na telefonie z debug APK:** logowanie, budowa, atak na bota, atak PvP między dwoma kontami testowymi,
   poczta, sklep.
5. **Zgodność wstecz:** poprzedni debug APK (z poprzedniego wydania) na tym samym serwerze testowym dalej
   działa. To test „nie zepsujemy graczom ze starą wersją”.
6. **Weryfikacja** w SQL Editorze `dunholm_dev`: `select * from private.verification_health;` bez
   `mismatch_24h` i `failed_24h`.
7. `test-env down` (albo wyłączy się sam).

Płatności, logowanie Google i prawdziwe reklamy sprawdzasz dopiero w kroku 4 (test wewnętrzny Play), bo
działają tylko w pakiecie ze sklepu.

---

## 1. Wydanie w GitHubie

**Gdzie:** przeglądarka (GitHub → Actions) i terminal na komputerze z repo albo na VPS (tag i `git diff`).

1. **Actions → Przygotuj wydanie → Run workflow** (`patch`, `minor`, `major` albo `X.Y.Z`).
   Workflow otworzy PR „Wydanie X.Y.Z”.
2. Przejrzyj changelog w tym PR, dodaj `docs/opisy-play/X.Y.Z.md` (opis dla graczy po polsku i angielsku,
   zasady w [README](opisy-play/README.md)) i zmerguj go.
3. Tag robi się sam: po merge'u workflow **Tag wydania** tworzy `v$V` na commicie z merge'a i uruchamia
   **Wydanie** na tym tagu (od razu tworzy GitHub Release). Sprawdź, że Tag wydania jest zielony. Gdy padnie
   (np. tag już istnieje albo gałąź PR nie pasuje do wersji), utwórz tag ręcznie:

   ```bash
   git fetch origin && git tag -a "v$V" -m "Wydanie $V" origin/main && git push origin "v$V"
   ```

4. **Actions → Wydanie** (przebieg z tagu) musi być zielony w całości:
   - **Testy**: CI;
   - **Debug APK**: APK w GitHub Release (wskazuje bazę **testową**, nie dla graczy);
   - **Pack weryfikacji (Verifier)**: `verify_$SIM.pck` i `.sha256` w GitHub Release;
   - **AAB do Google Play**: artefakt `dunhold-$V-google-play-aab`. Ostrzeżenie „Brak sekretów”
     oznacza, że w repo brakuje sekretów klucza wysyłania i AAB nie powstał.
   - **Debug APK na Dysk Google**: czeka na Twoje zatwierdzenie (Review deployments → `google-drive`); odrzucenie
     albo brak decyzji nie psuje wydania, APK i tak jest w GitHub Release.

Co się zmieniło po stronie serwera od poprzedniego wydania:

```bash
git diff --stat "$PREV" "v$V" -- supabase/ server/verifier/
```

Puste wyjście: kroki 2 i część kroku 3 (build obrazu) możesz pominąć.

### Debug APK na Dysku Google (konfiguracja, raz)

1. **Google Cloud** (projekt `dunhold-game`): włącz **Google Drive API** i **Google Picker API**. W **Google Auth
   platform** ustaw status **In production** (w „Testing” dostęp wygasa po 7 dniach) i utwórz klienta OAuth typu
   **Desktop app**; pobierz jego JSON poza repo.
2. Na komputerze, w katalogu repo: zaloguj się i wybierz folder na APK. Skrypt sprawdzi próbny zapis.

   ```bash
   python3 -m pip install -r tools/requirements-play.txt
   python3 tools/drive_upload.py --login ~/.secrets/client_secret.json
   ```

3. **GitHub → Settings → Environments → `google-drive`**: Required reviewers: Ty; Deployment branches and tags:
   `main` i tagi `v*`; sekret `DRIVE_OAUTH_JSON` z zawartością `~/.secrets/drive-debug-apk.json`.
   Środowisko utwórz **przed** pierwszym przebiegiem: inaczej GitHub założy je sam, bez zatwierdzania.

Gdy job pokaże `RefreshError`, powtórz krok 2 i podmień sekret.

---

## 2. Supabase (projekt `castle_defender`)

**Zwykła droga:** Actions → **Wdrożenie Supabase** → Run workflow na `main`, `target: production`,
„wszystkie” zaznaczone. Job czeka na Twoje zatwierdzenie (środowisko GitHub `production`), potem robi
`supabase db push` i wgrywa wszystkie Edge Functions. Na produkcję nic nie idzie samo po merge'u.
Po zielonym przebiegu: Advisors (niżej). Ręczne kroki 2.1 i 2.2 zostają na wypadek awarii CI.

### 2.1 Migracje

**Gdzie:** komputer z repo i Supabase CLI (polecenia) oraz przeglądarka (Supabase Dashboard). Nie VPS.

Nowe pliki w `supabase/migrations/` od poprzedniego tagu:

```bash
git diff --name-only --diff-filter=A "$PREV" "v$V" -- supabase/migrations/
```

Dla każdej sprawdź, czy jest już na projekcie: Dashboard → **Database → Migrations**.
Brakujące wgrywasz w kolejności nazw (timestamp), np. Supabase CLI. Wcześniej sprawdź sekcję
„Historia migracji na produkcji” w `supabase/README.md`: migracja, której schemat już jest na
produkcji, idzie przez `supabase migration repair --status applied`, nie przez `db push`.

```bash
supabase link --project-ref wabeqpqrllwolhsceycd
supabase db push
```

Potem:

- **Advisors** (Dashboard → Advisors → Security i Performance): bez nowych ostrzeżeń „RLS disabled”
  i „Function search_path mutable”.
- Testy RLS przechodzą w CI (job pgTAP). Na projekcie w chmurze nie uruchamiasz testów, które coś zapisują.

### 2.2 Edge Functions

**Gdzie:** komputer z repo i Supabase CLI. Nie VPS.

Zwykle robi to workflow „Wdrożenie Supabase” (`.github/workflows/deploy-supabase.yml`, sekrety
`SUPABASE_ACCESS_TOKEN` i `SUPABASE_DB_PASSWORD` w środowisku `test` i `production`) razem z migracjami:
na test sam po merge'u, na produkcję po zatwierdzeniu.
Funkcje wgrywa tylko wtedy, gdy wszystkie migracje z repo są już na projekcie. Ręczne kroki niżej zostają
na wypadek awarii CI.

Zmienione funkcje od poprzedniego tagu:

```bash
git diff --name-only "$PREV" "v$V" -- supabase/functions/ | cut -d/ -f3 | sort -u
```

Wgraj każdą z listy (np. `launch_attack`):

```bash
supabase functions deploy launch_attack --project-ref wabeqpqrllwolhsceycd
```

Najpierw migracje, potem funkcje, bo funkcja może wołać nową wersję funkcji SQL.

Jeśli lista zawiera `_shared` (wspólny kod funkcji, np. sprawdzanie wersji klienta z #336), to nie jest
osobna funkcja: wgraj wtedy wszystkie funkcje, bo każda ma ten kod w swojej paczce
(`supabase functions deploy --project-ref wabeqpqrllwolhsceycd` bez nazwy wgrywa wszystkie).

---

## 3. Worker weryfikacji na VPS

Wszystko w katalogu `~/castle_defender/server/verifier` (podmień na swoją ścieżkę).

### 3.1 Kod i obraz

**Gdzie:** VPS (SSH), katalog `~/castle_defender`.

```bash
cd ~/castle_defender && git fetch origin && git checkout main && git pull origin main
cd server/verifier
```

Jeśli w kroku 1 diff pokazał zmiany w `server/verifier/` (Dockerfile, `worker.py`, `requirements.txt`):

```bash
docker compose build
```

### 3.2 Nowy pack

**Gdzie:** VPS (SSH), katalog `~/castle_defender/server/verifier`. `scp` wpisujesz na komputerze, na który pobrałaś pliki.

Z GitHub Release (wymaga `gh auth login` na VPS):

```bash
cd packs
gh release download "v$V" --repo shivetay/castle_defender --pattern "verify_$SIM.pck*" --clobber
sha256sum -c "verify_$SIM.pck.sha256"
cd ..
```

Bez `gh`: pobierz oba pliki z GitHub Release w przeglądarce i skopiuj je na VPS:

```bash
scp "verify_$SIM.pck" "verify_$SIM.pck.sha256" root@VPS:~/castle_defender/server/verifier/packs/
```

**Starych packów nie kasuj.** Ataki z poprzednich wersji gry nadal liczą się starym packiem
(`verify_<stara>.pck`).

Sprawdzenie packa (ma wypisać `sim_version=$SIM` i skończyć się kodem 0):

```bash
sed -i "s/^SIM_VERSION=.*/SIM_VERSION=$SIM/" .env
docker compose run --rm verifier verify-pack; echo "exit=$?"
```

### 3.3 Nowa wersja symulacji w bazie

**Gdzie:** przeglądarka, Supabase → SQL Editor (projekt `castle_defender`). Liczbę wpisujesz ręcznie, zmienne z terminala tu nie działają.

Dopiero gdy `verify-pack` przeszedł. Supabase → **SQL Editor** (jako `postgres`):

```sql
insert into private.sim_versions (version) values (600) on conflict (version) do nothing;  -- = $SIM
select version, supported from private.sim_versions order by version;
```

Wpis decyduje, które wersje gry mogą atakować (#354, ADR 0008). Klient podaje swoją wersję przy
zatwierdzeniu ataku, a worker liczy atak packiem tej wersji. Bez wpisu nowe APK nie zaatakuje
gracza: dostanie komunikat „Ta wersja nie może atakować. Zaktualizuj grę”. Dlatego wpis (i pack)
musi być gotowy **przed** publikacją APK. Wpis bez packa na VPS kończy się `FileNotFoundError`
w workerze i atakami ze statusem `failed`.

Starsza wersja gry atakuje dalej swoim packiem, dopóki ma `supported = true`. Żeby odciąć ją od
ataków (np. gdy jej symulacja ma błąd), wyłącz ją:

```sql
update private.sim_versions set supported = false where version = 501;  -- stara wersja
```

Całą grę na starej wersji blokuje dopiero `min_code` (krok 6).

**Straty armii na serwerze (#427, ADR 0019), raz, w pierwszym wydaniu z tą zmianą.** Gdy na projekcie są
już migracja `army_losses` i nowe Edge Functions `start_attack` i `launch_attack`, a `$SIM` to wersja
pierwszego APK, który zna `server_losses`, włącz próg:

```sql
update private.settings set value = '600' where key = 'army_losses_min_sim';  -- tu $SIM tego wydania
```

Przed włączeniem progu (domyślnie `0` = wyłączone) straty odejmuje jak dotąd telefon. Ataki starszych
wersji dalej odejmują straty same, dopóki `min_code` (krok 6) ich nie odetnie. Kolejność jest ważna:
próg włączony przed wdrożeniem Edge Functions sprawi, że telefon odejmie straty, a serwer odejmie je drugi
raz. Wyłączenie: `update private.settings set value = '0' where key = 'army_losses_min_sim';`.

### 3.4 Restart workera

**Gdzie:** VPS (SSH), katalog `~/castle_defender/server/verifier`.

```bash
docker compose up -d --force-recreate
docker compose logs --since 5m verifier
```

W logach: `worker start id=vps-1 packs=/app/packs`, potem tylko `ok attack_id=…` albo nic (pusta
kolejka). Nie może być adresu bazy z hasłem ani JSON-a z danymi ataku.

```bash
docker compose ps                                  # kontener Up, kolumna PORTS pusta
systemctl is-enabled castle-defender-verifier      # enabled: worker wstanie po reboocie
```

---

## 4. Google Play

**Gdzie:** przeglądarka (GitHub → Actions po plik `.aab`, potem Play Console).

1. Z przebiegu **Actions → Wydanie** (tag `v$V`) pobierz artefakt `dunhold-$V-google-play-aab`
   i rozpakuj z niego plik `.aab`.
2. [Play Console](https://play.google.com/console) → **Dunholm: Castle Siege Builder** → **Testowanie → Test wewnętrzny**
   (albo **Test zamknięty**) → **Utwórz nową wersję** → wgraj `.aab`.
3. **Informacje o wersji**: tekst z `docs/opisy-play/$V.md` w `pl-PL`, `en-US` i `en-GB`. Job `play-internal`
   wpisuje go sam; przed promocją sprawdź, że są wszystkie trzy języki.
4. Play Console sam sprawdza kod wersji: musi być wyższy niż w poprzednim AAB (`$SIM` rośnie
   z każdą wersją, więc błąd oznacza wgranie starego pliku).
5. Jeśli wydanie dodaje nowe dane o graczu, nową usługę zewnętrzną albo uprawnienie Androida
   (opisane w PR jako „Bezpieczeństwo”), najpierw zaktualizuj **Zasady → Bezpieczeństwo danych**
   i politykę prywatności. Bez tego Google może odrzucić wersję.
6. **Sprawdź i wdróż**, poczekaj na status „Dostępna dla testerów”.
7. **Na teście wewnętrznym** (ten sam AAB, który pójdzie na produkcję, więc baza prod): płatności
   (konta testowe licencji), logowanie Google, reklama z nagrodą i jeden pełny atak. Potem krok 5 tej listy.
8. Przy większym wydaniu opcjonalnie 1–2 dni **testu zamkniętego** dla zaufanej grupy.
9. **Produkcja etapami:** Promuj wersję → Produkcja → *Wdrażanie etapowe* **20%**. Po 24 h bez problemów
   (krok 5: `verification_health`, `client_errors`, oceny) zwiększ do **100%**. Przy problemie
   **Zatrzymaj wdrażanie**: gracze, którzy jeszcze nie zaktualizowali, zostają na poprzedniej wersji.
10. **Ogłoszenie na Discordzie**, gdy wersja jest na produkcji w Play: Actions → **Ogłoszenie na Discordzie** →
    Run workflow na `main`, `wersja` = `$V`. Wysyła na #patch-notes angielski opis z `docs/opisy-play/$V.md`.
    Z tagu wydania nic nie idzie na Discord samo, żeby gracze nie czytali o wersji, której jeszcze nie pobiorą.

---

## 5. Sprawdzenie po wydaniu

**Gdzie:** telefon z wersją ze sklepu, potem przeglądarka (Supabase → SQL Editor).

Na telefonie z wersją ze sklepu (`Ustawienia` w grze pokazują wersję):

- start gry i połączenie z serwerem (bez komunikatu offline);
- jeden atak na gracza do końca: wynik i łup przychodzą z serwera;
- obrona: raport ataku i ewentualne ruiny.

Na serwerze, w SQL Editorze, po kilku atakach:

```sql
select * from private.verification_health;
select sim_version, verification, count(*) from public.attacks
where created_at > now() - interval '1 day' and defender_id is not null
group by 1, 2 order by 1, 2;
```

- `queue_length` rośnie i nie spada → worker nie działa (krok 3.4, logi).
- `failed_24h` > 0 → brak packa dla jakiejś wersji (`FileNotFoundError` w logach).
- `mismatch_24h` > 0 → telefon i serwer liczą bitwę inaczej. W trybie `shadow` gracze nic nie tracą,
  ale to sygnał do zgłoszenia issue (z `attack_id`, bez danych graczy).

Podejrzane konta (#432, ADR 0122): w panelu admina zakładka „Podejrzane konta” (okno 7 albo 30 dni), a w SQL Editorze:

```sql
select * from private.suspicious_players order by mismatch_pvp + mismatch_bot desc;  -- 7 dni
select * from private.suspicious_players_in(30);                                      -- 30 dni
select * from private.verification_by_version_in(7) order by sim_version desc;
```

- Na liście jest atakujący z co najmniej 3 `mismatch` albo 20 % `mismatch` przy co najmniej 5 zweryfikowanych
  atakach. Obrońca i porzucony atak rozstrzygnięty przez serwer się nie liczą.
- Najpierw spójrz na wyniki według `sim_version`. Gdy `mismatch` jednej wersji ma wielu graczy, to błąd wydania
  (issue z `attack_id`), a nie oszuści.
- Lista nie karze automatycznie. Atak z `recent_mismatch_ids` porównasz przez `claimed_result` i `verified_result`
  w `public.attacks`. Decyzja o koncie jest ręczna.

Dashboard → **Logs → Postgres**, filtr `severity` ERROR: seria `goods_too_fast`, `focus_too_fast` albo podobnych
kodów u jednego zamku to zwykle błąd limitu, nie oszust. Opisz go według [LEKCJE](LEKCJE.md).

Na koniec zamknij issues, które to wydanie domknęło.

---

## 6. Progi wersji klienta

**Gdzie:** Supabase → SQL Editor. Dopiero gdy nowa wersja jest w Play (krok 4).

Gra porównuje swój kod wersji (`$SIM`, np. 600 dla 0.6.0) z dwoma progami w `public.client_versions`
(#336, ADR 0006):

- `recommended_code`: starsza wersja dostaje okienko „Dostępna nowa wersja” z linkiem do sklepu
  (najwyżej raz na 24 h), ale gra dalej;
- `min_code`: starsza wersja ma ekran blokady i nie zagra ani online, ani offline. Serwer odrzuca jej
  zapisy zamku i Edge Functions kodem `update_required`, także w wersjach sprzed #336.

Zaraz po statusie „Dostępna dla testerów” (albo po publikacji w produkcji) podnieś rekomendację:

```sql
update public.client_versions set recommended_code = 600, updated_at = now();  -- tu $SIM
```

Gdy wdrażanie etapowe doszło do **100%** (krok 4.9) i wersja jest dostępna dla wszystkich, podnieś minimum.
Wartość nie może być wyższa niż wersja w sklepie, bo zablokujesz wszystkich. Wyjątek: wydanie, które łamie
bilans albo symulację (np. #384), dostaje `min_code` od razu po publikacji w Play:

```sql
update public.client_versions set min_code = 600, updated_at = now();  -- tu $SIM
select public.client_version_policy();
```

Badania bez złota (ADR 0175): migracja `research_without_gold` musi być na produkcji przed wydaniem gry z tą zmianą.
Dopóki `min_code` jest najwyżej 2400, i 2 dni po jego podniesieniu, serwer przyjmuje też stare ceny badań. Podnieś go,
gdy wersja dojdzie do 100%.

Proch z saletry (ADR 0183): migracja `powder_from_saltpetre` musi być na produkcji przed wydaniem gry z tą zmianą. Dopóki
`min_code` jest niższe niż 2700, i 2 dni po jego podniesieniu, serwer przyjmuje też dawny przepis prochu. Gdyby zmiana wyszła
dopiero po wersji 0.27.0, najpierw podnieś próg 2700 nową migracją.

Mapa 72×72 (ADR 0240): `min_code` = 3100 od razu po publikacji 0.31.0 w Play, bez czekania na 100%. Starsza gra ma mapę
bez pasa i źle odtwarza obrony przed atakami z nowej. PR z mapą scal dopiero po wydaniu 0.30.0 i od razu potem puść
„Przygotuj wydanie” (`minor`): do podbicia wersji ataki w buildach z `main` nie działają na pasie. Niższej wersji z mapą
nie przepuści `tools/version.py`.

Wozy w wyprawie (ADR 0245): migracja `expedition_wagons` i funkcja `start_attack` muszą być na produkcji przed wydaniem 0.31.0.
Dopóki `min_code` jest niższe niż 3100, zmieniony klient może podać starszą wersję i wysłać wozy jako oddział, z pominięciem
limitu i straty wszystkich wozów. Zamyka to `min_code` = 3100 z mapy 72×72 (wyżej).

Gra pyta o progi przy starcie i po powrocie z tła (najwyżej co godzinę), a Edge Functions trzymają
minimum w pamięci do minuty.

---

## 7. Włączenie `enforce` (#417, ADR 0023)

**Gdzie:** Supabase → SQL Editor, po wydaniu z #417 na Play i po kroku 6. Osobno dla PvP i botów.

Kolejność: migracja i Edge Function `finish_attack` → wydanie klienta z #417 → `min_code` do tej wersji (po 48 h) → dopiero `enforce`.
Bez tego stary klient utknie na `verifying`.

```sql
update public.client_versions set min_code = 600, updated_at = now();  -- tu $SIM z #417
update private.settings set value = 'enforce' where key = 'verification_mode';       -- PvP
update private.settings set value = 'enforce' where key = 'bot_verification_mode';   -- boty
```

Zanim włączysz `enforce` dla botów, sprawdź `private.verification_health` (krok 5).

---

## 8. Wydanie z epoką III (#435, #439, #441)

**Decyzja właścicielki (29.11.2026):** `min_code` rośnie razem z wydaniem epoki III, bo starszy klient nie zna
poziomów 11–15, kamiennych murów (ADR 0026) ani donżonu rosnącego z epoką (ADR 0027).

Stan serwera: migracje `age_three_balance` (#435) i `keep_by_age` (#441) są już na projekcie `castle_defender`.
#439 nie ma migracji. Zostaje kolejność z kroków 3 i 6:

1. Wydanie przez „Przygotuj wydanie” daje nowy `$SIM` (kod wersji).
2. Przed APK: pack weryfikacji i wpis w `private.sim_versions` (krok 3), bo kamienne mury i donżon zmieniają bitwę.
3. Po publikacji na Play: `recommended_code` = `$SIM` (krok 6).
4. Po 48 h, gdy wersja jest dostępna dla wszystkich: `min_code` = `$SIM`. Nigdy wcześniej niż wersja w sklepie.

```sql
update public.client_versions set min_code = 600, updated_at = now();  -- tu $SIM wydania z epoką III
select public.client_version_policy();
```

---

## 9. Wydanie ze skróceniami budowy w wozie kupca

Gdy nowa wersja jest już w Google Play: panel admina → Wóz → zamiast obecnych ofert trzy skrócenia budowy
za reklamę, w tej kolejności: 120, 60 i 30 min (pierwsza ma cały rząd). Starsza gra pokaże je w jednym rzędzie.

---

## Rollback

**Gdzie:** podane w każdym wierszu: Play Console (przeglądarka), VPS (SSH) albo SQL Editor (przeglądarka).

| Problem | Co zrobić |
|---|---|
| Nowy klient psuje grę | **Play Console:** **Zatrzymaj wdrażanie** wersji; testerzy zostają na poprzedniej. Jeśli `min_code` już wskazuje tę wersję, obniż go (wiersz niżej) |
| Zbyt wysokie `min_code` (gracze bez dostępnej aktualizacji są zablokowani) | **SQL Editor:** `update public.client_versions set min_code = <poprzedni $SIM>, updated_at = now();` Gra zdejmie blokadę po „Sprawdź ponownie” |
| Worker sypie błędami | **VPS:** `systemctl stop castle-defender-verifier` (albo `docker compose stop verifier`), `VERIFIER_COMMAND=smoke` w `.env`. Kolejka czeka, joby wracają po 5 min od restartu |
| Zły pack | **SQL Editor:** wyłącz wersję: `update private.sim_versions set supported = false where version = 600;` a na **VPS** wgraj poprawny pack. Ataki ze statusem `failed` wrócą do kolejki przez `select private.requeue_verification('<attack_id>');` |
| Odciąć worker od bazy | **SQL Editor:** `alter role verifier nologin;` |
| Zła migracja | **Repo (PR):** nowa migracja naprawcza przez PR. Nie cofasz migracji ręcznie na produkcji |

Tryb weryfikacji (`shadow` / `enforce`) zmieniasz osobno (§7 #284), nie przy każdym wydaniu.
