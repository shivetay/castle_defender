# tools/

Narzędzia CLI projektu (Python), używane lokalnie i w CI.

## Kluczowe pliki

| Plik | Rola |
|---|---|
| `version.py` | Jedno źródło wersji; `check` / `bump` — trzyma zgodność `project.godot`, presetu, changelogu |
| `changelog.py` | Changelog ze scalonych PR-ów (`preview`, generowanie sekcji wydania) |
| `make_sfx.py` | Próbki dźwięku (#475, #476): klik, powiadomienie i pętla gwaru zamku syntezowane do `assets/sfx/*.wav` (CC0, deterministycznie); `--check` porównuje z repo |
| `test_tools.py` | Testy jednostkowe powyższych |
| `android/push_plugin/` | Wtyczka Android v2 DunholdPush (#30, Kotlin): Firebase z wpisów manifestu, zgoda `POST_NOTIFICATIONS`, token FCM, lokalne powiadomienia o końcu budowy (`BuildAlarmReceiver`). Budowa: `bash .github/scripts/build_push_plugin.sh` (`.gdignore`, Godot jej nie importuje) |
| `android/google_plugin/` | Wtyczka Android v2 DunholdGoogle (#292, ADR 0032, Kotlin): logowanie kontem Google przez Credential Manager, token ID do gry. Budowa: `bash .github/scripts/build_google_plugin.sh` (`.gdignore`, Godot jej nie importuje) |

Wersji i tagów `v*` nie podbijaj ręcznie bez prośby właściciela. Szczegóły: `README.md` (sekcja Wersje).
