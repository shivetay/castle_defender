# tools/

Narzędzia CLI projektu (Python, Bash), używane lokalnie i w CI.

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `version.py` | Jedno źródło wersji; `check` / `bump` — trzyma zgodność `project.godot`, presetu, changelogu |
| `changelog.py` | Changelog ze scalonych PR-ów (`preview`, generowanie sekcji wydania) |
| `make_sfx.py` | Próbki dźwięku (#475, #476): klik, powiadomienie i pętla gwaru zamku syntezowane do `assets/sfx/*.wav` (CC0, deterministycznie); `--check` porównuje z repo |
| `deploy_functions.py` | Wdrożenie Edge Functions na Supabase przez Management API (workflow `deploy-supabase.yml`: test po merge'u na `main`, produkcja po zatwierdzeniu): zmienione funkcje (przy `_shared/` albo `config.toml` wszystkie), wcześniej blokada, gdy na projekcie brakuje migracji z repo; `--dry-run` pokazuje wybór bez sieci |
| `check_migration_order.py` | CI w PR-ze: nowe migracje mają numery wyższe niż wszystkie na aktualnym `main` (inaczej `supabase db push` ich nie wgra) |
| `copy_test_config.py` | Kopia konfiguracji z produkcji do bazy testowej bez danych graczy (ADR 0124): tabele z listy dozwolonych, `updated_by` jako NULL, adresy tylko z `PROD_DATABASE_URL` i `TEST_DATABASE_URL`, odmawia zapisu do produkcji; bez `psql` używa obrazu `postgres:17-alpine`; `--dry-run` sprawdza adresy |
| `discord_release.py` | Ogłoszenie wydania na #patch-notes serwera Discord (workflow `discord-release.yml`, ręcznie po publikacji w Google Play): tytuł i angielski opis z `docs/opisy-play/` bez adresów URL, linków i numerów PR-ów; webhook z sekretu `DISCORD_RELEASE_WEBHOOK`, bez niego tylko ostrzeżenie; `--dry-run` wypisuje treść |
| `play_upload.py` + `requirements-play.txt` | Wgranie AAB na test wewnętrzny w Google Play (job `play-internal` w `release.yml`, ADR 0138): edycja, pakiet, wydanie z opisem dla graczy z `docs/opisy-play/X.Y.Z.md` (pl-PL, en-US, en-GB, do 500 znaków; bez pliku changelog, tylko pl-PL), zatwierdzenie; przy błędzie edycja jest usuwana. Ścieżki `production` nie przyjmuje. Klucz konta usługi z sekretu `PLAY_SERVICE_ACCOUNT_JSON` albo `--key` (lokalnie `~/.secrets/`), bez niego tylko ostrzeżenie; `--dry-run` wypisuje wydanie bez sieci |
| `drive_upload.py` + `requirements-play.txt` | Wysłanie debug APK do folderu na Dysku Google (job `drive-debug-apk` w `release.yml`, po zatwierdzeniu, ADR 0170): zakres `drive.file`, plik o tej samej nazwie dostaje nową wersję. Dostęp z sekretu `DRIVE_OAUTH_JSON` albo `--key`; `--login` tworzy go raz w przeglądarce; `--dry-run` wypisuje nazwę bez sieci |
| `test_tools.py`, `test_deploy_functions.py`, `test_check_migration_order.py`, `test_copy_test_config.py`, `test_discord_release.py`, `test_play_upload.py`, `test_drive_upload.py` | Testy jednostkowe powyższych (bez sieci) |
| `test_server_spend.py` | Strażnik wydatków (`docs/LEKCJE.md`, L5): każdy `economy.spend` w `scripts/` musi mieć funkcję bilansu na serwerze i test pgTAP, inaczej CI pada |
| `test_pgtap_shards.py` | Podział testów pgTAP na części w CI (`run_pgtap.sh`, `PGTAP_SHARD`): każdy plik dokładnie raz |
| `ruler_balance.gd` | Symulacje balansu władców (#1213, ADR 0192): odsetek wygranych z każdym władcą w ataku i w obronie na tych samych armiach, zamkach i seedach, kombinacje z generałami, wał kontra ostrokół. `godot --headless --path . --script res://tools/ruler_balance.gd -- <epoka od 0> atak` albo `obrona`; ręcznie, poza CI, po zmianie liczb w `Rulers` (kilkadziesiąt minut na epokę) |
| `win_rate.gd` | Pomiar wygranych atakującego (#1364, #723, ADR 0240): zamki-boty małe i duże w sześciu epokach, piechota i artyleria, stałe seedy. `pomiar <epoka 1-6> <katalog>` zapisuje CSV, `raport` drukuje tabelę, a `porownaj <przed> <po>` liczy różnicę między dwiema wersjami gry i stosuje progi z ADR 0240. Ręcznie, poza CI, epoki w osobnych procesach; bitwa na dużym zamku liczy się od pół minuty do ponad dwóch minut |
| `make_goods_replay.gd` | Strażnik limitów towarów (`docs/LEKCJE.md`, L1): ciągi zapisów zamku z produkcji gry (`tests/goods_replay.gd`) jako test pgTAP `supabase/tests/database/goods_replay_test.sql`: `godot --headless --path . --script res://tools/make_goods_replay.gd` po zmianie produkcji towarów; `tests/test_goods_replay_fixture.gd` pilnuje, że plik jest aktualny |
| `bench_castle_push.sh` + `.sql` | Benchmark zapisu zamku (#483, ADR 0036): świeży klaster Postgres 16 z migracjami, zwykły zapis, budowa i wojsko na zamku ~4 KB; średni czas, kredyty i najdroższe funkcje. Ręcznie, poza CI; `BENCH_UNTIL=<znacznik>` porównuje ze starszą wersją migracji |
| `android/push_plugin/` | Wtyczka Android v2 DunholdPush (#30, Kotlin): Firebase z wpisów manifestu, zgoda `POST_NOTIFICATIONS`, token FCM, lokalne powiadomienia o końcu budowy (`BuildAlarmReceiver`). Budowa: `bash .github/scripts/build_push_plugin.sh` (`.gdignore`, Godot jej nie importuje) |
| `android/google_plugin/` | Wtyczka Android v2 DunholdGoogle (#292, ADR 0032, Kotlin): logowanie kontem Google przez Credential Manager, token ID do gry. Budowa: `bash .github/scripts/build_google_plugin.sh` (`.gdignore`, Godot jej nie importuje) |
| `android/icon_plugin/` | Wtyczka Android v2 DunholdIcon (ADR 0155, Kotlin): zimowa ikona gry jako alias aktywności (VectorDrawable, bez PNG) i przełączanie ikony przy wyjściu do tła. Alias na stałe, wydanie bez AAR to błąd (`.github/scripts/check_launcher_icons.sh`). Budowa: `bash .github/scripts/build_icon_plugin.sh` (`.gdignore`, Godot jej nie importuje) |
| `export_shop_icons.gd` + `shop_icons.json` | Eksport ikon sklepu (#673, ADR 0066) dla panelu admina: `godot --headless --path . --script res://tools/export_shop_icons.gd` po zmianie `PixelIcons.SHOP_ICONS`; panel kopiuje JSON, a `tests/test_shop_icons.gd` pilnuje, że jest aktualny |
| `export_cosmetics.gd` + `cosmetics.json` | Obrazki kosmetyki (zestawy portretu, ozdoby, portrety wikingów; #1068) dla panelu admina: `godot --headless --path . --script res://tools/export_cosmetics.gd` po zmianie `PortraitSets`, `PortraitOrnaments` albo portretów; panel kopiuje JSON, a `tests/test_cosmetics_export.gd` pilnuje, że jest aktualny |

Wersji i tagów `v*` nie podbijaj ręcznie bez prośby właściciela. Szczegóły: `README.md` (sekcja Wersje).
