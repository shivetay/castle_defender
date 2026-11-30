@tool
extends EditorPlugin
## Wtyczka edytora DunholdGoogle (#292, ADR 0032): rejestruje eksport, który dokłada AAR wtyczki Androida
## i biblioteki Credential Manager do eksportu na Androida.

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = preload("res://addons/dunhold_google/export_plugin.gd").new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null
