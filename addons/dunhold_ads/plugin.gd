@tool
extends EditorPlugin
## Wtyczka edytora DunholdAds (#33, ADR 0074): rejestruje eksport, który dokłada AAR wtyczki Androida,
## Google Mobile Ads, UMP i identyfikatory AdMob do eksportu na Androida.

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = preload("res://addons/dunhold_ads/export_plugin.gd").new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null
