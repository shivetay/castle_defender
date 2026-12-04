class_name AdmobConfig
extends RefCounted
## Identyfikatory AdMob dla eksportu Androida (#33, ADR 0073). Czyta `config/admob.cfg` (w .gitignore,
## w CI ze zmiennych repozytorium ADMOB_APP_ID i ADMOB_REWARDED_UNIT) i zwraca wpisy `meta-data` do manifestu,
## z których startuje wtyczka DunholdAds. To identyfikatory, a nie sekrety, ale należą do konta właścicielki.
## Bez pliku albo przy złym formacie są testowe id Google: reklamy działają, lecz AdMob nie woła SSV na nasz
## serwer, więc gra nie dostaje nagród.
##
## Format pliku (jak ConfigFile):
## [admob]
## app_id="ca-app-pub-0000000000000000~0000000000"
## rewarded_unit="ca-app-pub-0000000000000000/0000000000"

const PATH := "res://config/admob.cfg"
const SECTION := "admob"
## Testowe id Google (dokumentacja AdMob): App ID i jednostka rewarded.
const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const TEST_REWARDED_UNIT := "ca-app-pub-3940256099942544/5224354917"
## Wpisy w manifeście (DunholdAds.META_APP i META_UNIT w Kotlinie).
const META_APP := "com.google.android.gms.ads.APPLICATION_ID"
const META_UNIT := "dunhold.ads.rewarded_unit"
const APP_ID_PATTERN := "^ca-app-pub-[0-9]{16}~[0-9]{10}$"
const UNIT_PATTERN := "^ca-app-pub-[0-9]{16}/[0-9]{10}$"


## {"app_id", "rewarded_unit", "test"} z treści pliku. Oba id muszą pasować do formatu i do jednego konta
## (ten sam numer wydawcy), inaczej oba są testowe.
static func parse(text: String) -> Dictionary:
	var test := {"app_id": TEST_APP_ID, "rewarded_unit": TEST_REWARDED_UNIT, "test": true}
	if text.strip_edges().is_empty():
		return test
	var values := _section_values(text)
	var app_id := str(values.get("app_id", "")).strip_edges()
	var unit := str(values.get("rewarded_unit", "")).strip_edges()
	if not _matches(APP_ID_PATTERN, app_id) or not _matches(UNIT_PATTERN, unit):
		return test
	if app_id.get_slice("~", 0) != unit.get_slice("/", 0):
		return test
	return {"app_id": app_id, "rewarded_unit": unit, "test": app_id == TEST_APP_ID}


## Wpisy `meta-data` do elementu `<application>` manifestu.
static func manifest_entries(config: Dictionary) -> String:
	return ("<meta-data android:name=\"%s\" android:value=\"%s\" />\n" % [META_APP, str(config["app_id"])]
		+ "<meta-data android:name=\"%s\" android:value=\"%s\" />\n" % [META_UNIT, str(config["rewarded_unit"])])


## Pary `klucz="wartość"` z sekcji SECTION. Własny prosty odczyt zamiast ConfigFile.parse, który przy złym pliku
## wypisuje ERROR do logu.
static func _section_values(text: String) -> Dictionary:
	var values := {}
	var in_section := false
	for raw: String in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with(";") or line.begins_with("#"):
			continue
		if line.begins_with("["):
			in_section = line == "[%s]" % SECTION
			continue
		var eq := line.find("=")
		if not in_section or eq <= 0:
			continue
		var value := line.substr(eq + 1).strip_edges()
		if value.length() >= 2 and value.begins_with("\"") and value.ends_with("\""):
			value = value.substr(1, value.length() - 2)
		values[line.substr(0, eq).strip_edges()] = value
	return values


static func _matches(pattern: String, value: String) -> bool:
	var re := RegEx.new()
	re.compile(pattern)
	return re.search(value) != null
