# addons/dunhold_ads/

Wtyczka edytora dla reklam z nagrodą AdMob na Androidzie (#33, ADR 0073). Włączona w `project.godot`
(`[editor_plugins]`), działa tylko przy eksporcie Androida z Gradle.

| Plik | Rola |
|---|---|
| `plugin.gd` | Rejestruje eksport |
| `export_plugin.gd` | Dokłada AAR `bin/dunhold_ads.aar`, Google Mobile Ads, UMP i wpisy `meta-data` z identyfikatorami AdMob |
| `admob_config.gd` | `AdmobConfig`: czyta `config/admob.cfg` (App ID i jednostka rewarded), bez niego testowe id Google |
| `bin/` | AAR z `bash .github/scripts/build_ads_plugin.sh` (w `.gitignore`) |

Bez AAR eksport idzie dalej, a gra działa bez reklam. Z AAR, ale bez `config/admob.cfg`, gra pokazuje
testowe reklamy Google, za które serwer nie daje nagród (AdMob nie woła SSV dla testowej jednostki).
Uprawnienia `INTERNET` i `com.google.android.gms.permission.AD_ID` dokłada biblioteka Mobile Ads
przy scalaniu manifestu.
Źródło wtyczki Androida: `tools/android/ads_plugin/`.
