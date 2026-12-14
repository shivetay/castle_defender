@tool
extends EditorExportPlugin
## Eksport wtyczki DunholdIcon (ADR 0155). Działa tylko przy budowie Gradle (preset debug i AAB).
## AAR buduje `bash .github/scripts/build_icon_plugin.sh`. Inaczej niż przy innych wtyczkach brak AAR to błąd:
## telefon, który przełączył się na zimową ikonę, po aktualizacji do APK bez niej zostałby bez ikony gry.
## Godot nie pozwala tu przerwać eksportu, więc CI sprawdza scalony manifest (check_launcher_icons.sh).

const AAR := "dunhold_icon/bin/dunhold_icon.aar"


func _get_name() -> String:
	return "DunholdIcon"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	if not FileAccess.file_exists("res://addons/" + AAR):
		push_error("DunholdIcon: brak %s. Nie wydawaj tego APK: telefony z zimową ikoną zostaną bez ikony gry" % AAR)
		return PackedStringArray()
	return PackedStringArray([AAR])
