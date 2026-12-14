extends SceneTree
## Zapisuje test pgTAP z ciągami zapisów zamku (tests/goods_replay.gd). Uruchom po każdej zmianie produkcji towarów:
##   godot --headless --path . --script res://tools/make_goods_replay.gd


func _initialize() -> void:
	var replay: GDScript = load("res://tests/goods_replay.gd")
	var path: String = replay.PATH
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Nie można zapisać %s" % path)
		quit(1)
		return
	file.store_string(replay.sql())
	file.close()
	print("Zapisano %s" % path)
	quit(0)
