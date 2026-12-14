# addons/dunhold_icon/

Wtyczka edytora dla zimowej ikony gry na ekranie telefonu (ADR 0155). Jest włączona w `project.godot`
(`[editor_plugins]`) i działa tylko przy eksporcie Androida z Gradle.

| Plik | Rola |
|---|---|
| `plugin.gd` | Rejestruje eksport |
| `export_plugin.gd` | Dokłada AAR `bin/dunhold_icon.aar` (alias aktywności z zimową ikoną i kod przełączania) |
| `bin/` | AAR z `bash .github/scripts/build_icon_plugin.sh` (w `.gitignore`) |

**Każde APK i AAB musi mieć tę wtyczkę.** Telefon, który raz pokazał zimową ikonę, ma wyłączoną ikonę z szablonu
Godota; APK bez aliasu zimy zostawiłby go bez ikony gry. Brak AAR to błąd w logu eksportu, a w CI eksport
kończy się błędem `check_launcher_icons.sh`. Nazwy aliasu `com.shivetay.dunhold.icon.WinterLauncher` nie zmieniamy.

Źródło wtyczki Androida: `tools/android/icon_plugin/` (ikona jako VectorDrawable z XML, bez PNG). Strona gry:
`scripts/net/launcher_icon.gd`, wołana z `main.gd` przy wyjściu do tła.
