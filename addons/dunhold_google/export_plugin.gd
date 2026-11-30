@tool
extends EditorExportPlugin
## Eksport wtyczki DunholdGoogle (#292, ADR 0032). Działa tylko przy budowie Gradle (preset debug i AAB).
## AAR buduje `bash .github/scripts/build_google_plugin.sh`; bez niego eksport idzie bez wtyczki (gra
## bez logowania Google), z ostrzeżeniem w logu.

const AAR := "dunhold_google/bin/dunhold_google.aar"
## Te same wersje co `compileOnly` w tools/android/google_plugin/build.gradle.kts.
const DEPENDENCIES: Array[String] = [
	"androidx.credentials:credentials:1.3.0",
	"androidx.credentials:credentials-play-services-auth:1.3.0",
	"com.google.android.libraries.identity.googleid:googleid:1.1.1",
]


func _get_name() -> String:
	return "DunholdGoogle"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _has_aar() -> bool:
	return FileAccess.file_exists("res://addons/" + AAR)


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	if not _has_aar():
		push_warning("DunholdGoogle: brak %s, eksport bez logowania Google" % AAR)
		return PackedStringArray()
	return PackedStringArray([AAR])


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray(DEPENDENCIES) if _has_aar() else PackedStringArray()
