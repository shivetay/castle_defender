@tool
extends EditorPlugin
## Wtyczka edytora DunholdIcon (ADR 0155): rejestruje eksport, który dokłada AAR z zimową ikoną gry
## do eksportu na Androida.

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = preload("res://addons/dunhold_icon/export_plugin.gd").new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null
