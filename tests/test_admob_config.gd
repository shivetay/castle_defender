extends TestCase
## Identyfikatory AdMob dla eksportu (#33, ADR 0073): poprawny `config/admob.cfg` daje id właścicielki,
## brak pliku, zły format albo id z dwóch kont dają testowe id Google; wpisy manifestu mają oba klucze
## i te same nazwy co wtyczka Kotlina.

const APP := "ca-app-pub-1234567890123456~1234567890"
const UNIT := "ca-app-pub-1234567890123456/0987654321"
const KOTLIN := "res://tools/android/ads_plugin/src/main/java/com/shivetay/dunhold/ads/DunholdAds.kt"
const EXPORT := "res://addons/dunhold_ads/export_plugin.gd"
const GRADLE := "res://tools/android/ads_plugin/build.gradle.kts"


func _cfg(app: String, unit: String) -> String:
	return "[admob]\napp_id=\"%s\"\nrewarded_unit=\"%s\"\n" % [app, unit]


func test_valid_config() -> bool:
	var c := AdmobConfig.parse(_cfg(APP, UNIT))
	assert_eq(str(c["app_id"]), APP, "App ID z pliku")
	assert_eq(str(c["rewarded_unit"]), UNIT, "jednostka z pliku")
	assert_true(not bool(c["test"]), "nie testowe")
	return true


func test_fallback_to_test_ids() -> bool:
	for text: String in ["", "[zły", _cfg("ca-app-pub-123~1", UNIT), _cfg(APP, "ca-app-pub-1234567890123456~0987654321"),
			_cfg(APP, "ca-app-pub-6543210987654321/0987654321"), "[inna]\napp_id=\"%s\"\n" % APP]:
		var c := AdmobConfig.parse(text)
		assert_eq(str(c["app_id"]), AdmobConfig.TEST_APP_ID, "testowy App ID: %s" % text)
		assert_eq(str(c["rewarded_unit"]), AdmobConfig.TEST_REWARDED_UNIT, "testowa jednostka: %s" % text)
		assert_true(bool(c["test"]), "oznaczone jako testowe")
	assert_true(bool(AdmobConfig.parse(_cfg(AdmobConfig.TEST_APP_ID, AdmobConfig.TEST_REWARDED_UNIT))["test"]),
		"testowe id z pliku też są testowe")
	return true


func test_manifest_entries() -> bool:
	var text := AdmobConfig.manifest_entries(AdmobConfig.parse(_cfg(APP, UNIT)))
	assert_true(text.contains("android:name=\"com.google.android.gms.ads.APPLICATION_ID\" android:value=\"%s\"" % APP),
		"App ID w manifeście")
	assert_true(text.contains("android:name=\"dunhold.ads.rewarded_unit\" android:value=\"%s\"" % UNIT),
		"jednostka w manifeście")
	return true


## Nazwy wpisów, testowa jednostka i wersje bibliotek zgodne z wtyczką Kotlina i Gradle.
func test_matches_android_plugin() -> bool:
	var kt := FileAccess.get_file_as_string(KOTLIN)
	assert_true(kt.contains("META_APP = \"%s\"" % AdmobConfig.META_APP), "META_APP jak w Kotlinie")
	assert_true(kt.contains("META_UNIT = \"%s\"" % AdmobConfig.META_UNIT), "META_UNIT jak w Kotlinie")
	assert_true(kt.contains("TEST_UNIT = \"%s\"" % AdmobConfig.TEST_REWARDED_UNIT), "testowa jednostka jak w Kotlinie")
	var gradle := FileAccess.get_file_as_string(GRADLE)
	var export := FileAccess.get_file_as_string(EXPORT)
	for dep: String in ["com.google.android.gms:play-services-ads:", "com.google.android.ump:user-messaging-platform:"]:
		var at := export.find(dep)
		assert_true(at >= 0, "eksport dokłada %s" % dep)
		var version := export.substr(at, export.find("\"", at) - at)
		assert_true(gradle.contains("compileOnly(\"%s\")" % version), "ta sama wersja w Gradle: %s" % version)
	return true
