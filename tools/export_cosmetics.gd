extends SceneTree
## Zapisuje obrazki kosmetyki z rysunków gry (#1068, ADR 0158) do tools/cosmetics.json dla panelu admina.
## Uruchom po zmianie rysunków: godot --headless --path . --script res://tools/export_cosmetics.gd

const OUT := "res://tools/cosmetics.json"
## Znaki kolorów po kolei (bez kropki: to przezroczysty piksel); po ASCII litery łacińskie z akcentami (U+00C0–U+017F).
const CHARS := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!#$%&()*+,-/:;<=>?@[]^_{|}~" \
		+ "ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖ×ØÙÚÛÜÝÞßàáâãäåæçèéêëìíîïðñòóôõö÷øùúûüýþÿĀāĂăĄąĆćĈĉĊċČčĎďĐđĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĦħĨĩĪīĬĭĮįİıĲĳĴĵĶķĸĹĺĻļĽľĿŀŁłŃńŅņŇňŉŊŋŌōŎŏŐőŒœŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŦŧŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽžſ"
## Epoka listwy tarczy i płatów ozdób na obrazkach.
const AGE := 0


func _init() -> void:
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f == null:
		push_error("Nie można zapisać %s" % OUT)
		quit(1)
		return
	f.store_string(to_text())
	f.close()
	print("Zapisano %s" % OUT)
	quit()


static func to_text() -> String:
	return JSON.stringify(data(), "\t", false) + "\n"


## Kolory (znak → #rrggbb) i obrazki (`rodzaj:id` jak w `cosmetic_items` → wiersze znaków).
static func data() -> Dictionary:
	var chars: Dictionary[String, String] = {}
	var items := {}
	var images := pictures()
	for key: String in images:
		items[key] = _rows(images[key] as Image, chars)
	var colors := {}
	for hex in chars:
		colors[chars[hex]] = "#" + hex
	return {"colors": colors, "items": items}


## Obrazki po kluczu: zestaw jak na karcie celu (tarcza z portretem Kasztelana), a za pieniądze duża tarcza
## z godłem, bez portretu, który zasłania wzór, ozdoba w rozmiarze okienka władcy
## (jak w Targu), flaga zamku z masztem oraz władca zamku i jego portrety do przyznania (Mieszko I i Jan III mają po dwa).
static func pictures() -> Dictionary:
	var out := {}
	for id in PortraitSets.TOTAL:
		out["portrait_set:%d" % id] = _set_image(id)
	for id in PortraitOrnaments.COUNT:
		out["portrait_ornament:%d" % id] = PortraitOrnaments.image(id, PortraitOrnaments.LARGE, PortraitSets.NONE, AGE)
	for id in CastleFlags.TOTAL:
		out["castle_flag:%d" % id] = CastleFlags.image(id)
	for i in Rulers.CASTLE_RULERS.size():
		var id := Rulers.CASTLE_RULERS[i]
		out["ruler:%d" % i] = PortraitArt.ruler_image(id)
		if Rulers.portrait_item(id, 0) < 0 or Rulers.is_viking(id):
			continue
		for variant in PortraitArt.variants(id):
			out["ruler_portrait:%d" % Rulers.portrait_item(id, variant)] = PortraitArt.ruler_image(id, variant)
	return out


static func _set_image(id: int) -> Image:
	if PortraitSets.is_paid(id):
		return PortraitSets.shield_image(id, Vector2i(RulerPanel.CREST_SIZE), AGE)
	var size := Vector2i(TargetPicker.CREST_SIZE)
	var img := PortraitSets.shield_image(id, size, AGE)
	var portrait := PortraitSets.portrait_image(Rulers.DEFAULT, id)
	var at := Vector2i(TargetPicker.portrait_at(Rect2(Vector2.ZERO, TargetPicker.CREST_SIZE)))
	img.blend_rect(portrait, Rect2i(Vector2i.ZERO, portrait.get_size()), at)
	return img


static func _rows(img: Image, chars: Dictionary[String, String]) -> Array[String]:
	var rows: Array[String] = []
	for y in img.get_height():
		var row := ""
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a == 0.0:
				row += "."
				continue
			var hex := c.to_html(false)
			if not chars.has(hex):
				assert(chars.size() < CHARS.length(), "za mało znaków na kolory")
				chars[hex] = CHARS[chars.size()]
			row += chars[hex]
		rows.append(row)
	return rows
