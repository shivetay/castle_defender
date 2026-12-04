@tool
extends EditorExportPlugin
## Eksport wtyczki DunholdAds na Androida (#33, ADR 0074). Działa tylko przy budowie Gradle (preset debug
## i AAB). AAR buduje `bash .github/scripts/build_ads_plugin.sh`; bez niego eksport idzie bez reklam,
## z ostrzeżeniem w logu. Identyfikatory AdMob bierze z AdmobConfig.PATH, a bez pliku testowe id Google.
## Z AAR manifest zawsze dostaje App ID: Mobile Ads bez niego zamyka aplikację przy starcie.

const AAR := "dunhold_ads/bin/dunhold_ads.aar"
## Te same wersje co `compileOnly` w tools/android/ads_plugin/build.gradle.kts.
const MOBILE_ADS := "com.google.android.gms:play-services-ads:24.4.0"
const UMP := "com.google.android.ump:user-messaging-platform:3.2.0"


func _get_name() -> String:
	return "DunholdAds"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _has_aar() -> bool:
	return FileAccess.file_exists("res://addons/" + AAR)


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	if not _has_aar():
		push_warning("DunholdAds: brak %s, eksport bez reklam" % AAR)
		return PackedStringArray()
	return PackedStringArray([AAR])


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([MOBILE_ADS, UMP]) if _has_aar() else PackedStringArray()


func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
	if not _has_aar():
		return ""
	var text := ""
	if FileAccess.file_exists(AdmobConfig.PATH):
		text = FileAccess.get_file_as_string(AdmobConfig.PATH)
	var config := AdmobConfig.parse(text)
	if bool(config["test"]):
		push_warning("DunholdAds: brak poprawnego %s, testowe id AdMob (reklamy bez nagród z serwera)" % AdmobConfig.PATH)
	return AdmobConfig.manifest_entries(config)
