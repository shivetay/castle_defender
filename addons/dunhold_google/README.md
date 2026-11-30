# addons/dunhold_google/

Wtyczka edytora dla logowania kontem Google na Androidzie (#292, ADR 0032). Jest włączona w `project.godot`
(`[editor_plugins]`) i działa tylko przy eksporcie Androida z Gradle.

| Plik | Rola |
|---|---|
| `plugin.gd` | Rejestruje eksport |
| `export_plugin.gd` | Dokłada AAR `bin/dunhold_google.aar` i biblioteki Credential Manager / Google ID |
| `bin/` | AAR z `bash .github/scripts/build_google_plugin.sh` (w `.gitignore`) |

Bez AAR eksport idzie dalej, a gra działa bez logowania Google. Bez `google_web_client_id`
w `config/supabase.json` wtyczka jest w APK, ale gra o token nie prosi.
Źródło wtyczki Androida: `tools/android/google_plugin/`. Strona gry: `scripts/net/google_sign_in.gd`.
