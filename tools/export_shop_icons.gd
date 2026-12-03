extends SceneTree
## Zapisuje zestaw ikon sklepu (PixelIcons.shop_icons_export, #673) do tools/shop_icons.json dla panelu admina.
## Uruchom po zmianie ikon: godot --headless --path . --script res://tools/export_shop_icons.gd

const OUT := "res://tools/shop_icons.json"


func _init() -> void:
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f == null:
		push_error("Nie można zapisać %s" % OUT)
		quit(1)
		return
	f.store_string(JSON.stringify(PixelIcons.shop_icons_export(), "\t", false) + "\n")
	f.close()
	print("Zapisano %s" % OUT)
	quit()
