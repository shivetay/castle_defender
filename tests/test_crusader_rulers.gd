extends TestCase
## Krzyżowcy de Molay i von Jungingen (#1427, ADR 0252): identyfikatory jak na serwerze, wybór do nowego zamku jak
## u wikingów, ostrokół dozwolony. Portrety i dekoracje (#1428) oraz układ wyboru, gdy gracz ma wszystkich władców.

const MIGRATION := "res://supabase/migrations/20270710100000_crusader_rulers.sql"
const EDGE := "res://supabase/functions/rulers/index.ts"
const VIEW := Vector2(320, 180)


func _state(extra: Dictionary = {}) -> RulerNet.State:
	var d := {"now": 1_800_000_000, "vikings": ["jungingen", "molay"], "castle": null, "new_castle": true}
	d.merge(extra, true)
	return RulerNet.parse_state(d)


func test_ids_match_server() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var edge := FileAccess.get_file_as_string(EDGE)
	assert_eq(Rulers.CASTLE_RULERS.slice(9, 11), Rulers.CRUSADERS, "po władcach pustyni")
	assert_true(sql.contains("array['%s']" % "', '".join(Rulers.CASTLE_RULERS.slice(0, 11))), "kolejność w migracji")
	for id in Rulers.CRUSADERS:
		var at := Rulers.CASTLE_RULERS.find(id)
		assert_true(sql.contains("('ruler', %d, 'Władcy', 'Krzyżowcy', '%s'" % [at, Rulers.NAMES[id]]), "%s: katalog" % id)
		assert_true(edge.contains("\"%s\"" % id), "%s: Edge Function" % id)
		assert_true(Rulers.is_known(id) and Rulers.is_castle_ruler(id), "%s znany" % id)
		assert_true(not Rulers.is_viking(id) and not Rulers.is_seasonal(id) and not Rulers.is_tester(id), "%s osobno" % id)
		assert_eq(Rulers.portrait_item(id, 0), -1, "%s: jeden portret, bez numeru" % id)
	return true


func test_palisade_allowed() -> bool:
	for id in Rulers.CRUSADERS:
		for level: int in [1, 10, 11]:
			assert_true(not Rulers.forbids(id, BuildingTypes.Kind.PALISADE, level), "%s stawia ostrokół %d" % [id, level])
	return true


func test_state_and_choices() -> bool:
	var s := _state()
	assert_eq(s.new_castle_choices(), [Rulers.DEFAULT] + Rulers.CRUSADERS, "wybór do nowego zamku w stałej kolejności")
	assert_eq(s.choices(), [Rulers.DEFAULT] as Array[String], "na starcie sezonu ich nie ma")
	s = _state({"castle": "molay", "new_castle": false})
	assert_eq(s.castle, Rulers.MOLAY, "władca zamku")
	assert_true(s.viking_choices().is_empty(), "w trakcie zamku bez wyboru")
	return true


## Ekran nowego zamku: wybór wymaga serwera, a nazwy mieszczą się w obu językach.
func test_new_castle_screen() -> bool:
	var p := NewSeasonPanel.new()
	p.open_new_castle(_state())
	for id in Rulers.CRUSADERS:
		p.selected = id
		assert_true(p.needs_server(), "%s tylko z serwerem" % id)
	p.free()
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id in Rulers.CRUSADERS:
			assert_true(PixelFont.text_width(Rulers.ruler_name(id)) <= NewSeasonPanel.text_width(), "%s: nazwa %s" % [locale, id])
	Lang.locale = was
	return true


## Każda liczba władców: portrety w panelu, osobno i do dotknięcia, a nazwa, perk i błąd pod nimi.
func test_all_rulers_fit() -> bool:
	var box := NewSeasonPanel.box_rect(VIEW).grow(-PixelUi.PANEL_BORDER)
	for count in range(1, Rulers.CASTLE_RULERS.size() + 2):
		var rects := NewSeasonPanel.pick_rects(VIEW, count)
		assert_eq(rects.size(), count, "%d portretów" % count)
		assert_eq(rects[-1].position.y > rects[0].position.y, count > SeasonRulerPanel.PICK_ROW, "%d portretów: rzędy" % count)
		for i in count:
			assert_true(box.encloses(rects[i]), "%d portretów: %d w panelu" % [count, i])
			assert_eq(SeasonRulerPanel.pick_index(rects, rects[i].get_center()), i, "%d portretów: dotyk %d" % [count, i])
			for j in i:
				assert_true(not rects[i].intersects(rects[j]), "%d portretów: %d i %d osobno" % [count, j, i])
		assert_true(NewSeasonPanel.info_y(VIEW, count) + 3 * NewSeasonPanel.LINE_H <= box.end.y, "%d portretów: opis w panelu" % count)
	assert_eq(SeasonRulerPanel.pick_index(NewSeasonPanel.pick_rects(VIEW, 3), Vector2.ZERO), -1, "poza rzędem")
	return true


## Wszystkie kolory z Palette: stałe-kolory i tablice kolorów.
func _palette() -> Dictionary:
	var out := {}
	for v: Variant in (Palette as Script).get_script_constant_map().values():
		for c: Variant in (v as Array if v is Array else [v]):
			if c is Color:
				out[(c as Color).to_rgba32()] = true
	return out


## Portrety, tarcze i ozdoby: kolory z palety, różne, a tarcze symetryczne i bez epoki. Wzory portretów sprawdza `test_rulers.gd`.
func test_looks() -> bool:
	var colors := _palette()
	var seen := {}
	assert_eq(CrusaderLooks.COUNT, Rulers.CRUSADERS.size(), "wygląd każdego")
	for i in CrusaderLooks.COUNT:
		var id := Rulers.CRUSADERS[i]
		var set_id := PortraitSets.CRUSADER_FIRST + i
		var images: Array[Image] = [PortraitArt.ruler_image(id), PortraitSets.portrait_image(id, set_id)]
		for size: Vector2i in [Vector2i(RulerPanel.CREST_SIZE), Vector2i(TargetPicker.CREST_SIZE),
				Vector2i(RankingPanel.CREST_SIZE), Vector2i(RulerLook.SET_TILE) - Vector2i(6, 6)]:
			var img := PortraitSets.shield_image(set_id, size, 0)
			assert_eq(img.get_data(), PortraitSets.shield_image(set_id, size, 5).get_data(), "ta sama w każdej epoce")
			for y in size.y:
				for x in size.x:
					var there := PortraitSets.inside(set_id, x, y, size.x, size.y)
					assert_eq(img.get_pixel(x, y).a > 0.0, there, "tarcza %d %s: kształt (%d, %d)" % [i, size, x, y])
					assert_eq(there, PortraitSets.inside(set_id, size.x - 1 - x, y, size.x, size.y), "symetria")
			images.append(img)
		for size: Vector2i in [PortraitOrnaments.LARGE, PortraitOrnaments.TILE, PortraitOrnaments.CARD]:
			images.append(PortraitOrnaments.image(PortraitOrnaments.CRUSADER_FIRST + i, size, PortraitSets.NONE, 0))
		for img in images:
			assert_true(not img.is_invisible(), "%s: niepusty" % id)
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					assert_true(c.a == 0.0 or colors.has(c.to_rgba32()), "%s: kolor z palety (%d, %d)" % [id, x, y])
			var hex := img.get_data().hex_encode()
			assert_true(not seen.has(hex), "%s: różne" % id)
			seen[hex] = true
	return true


## ADR 0252: ramię krzyża wyraźnie się rozszerza na każdej wielkości tarczy, nigdy nie jest proste. Liczy piksele
## narysowanej tarczy: dolne ramię blisko środka i na końcu.
func test_cross_is_flared() -> bool:
	for i in CrusaderLooks.COUNT:
		for size: Vector2i in [Vector2i(RulerPanel.CREST_SIZE), Vector2i(TargetPicker.CREST_SIZE),
				Vector2i(RankingPanel.CREST_SIZE), Vector2i(RulerLook.SET_TILE) - Vector2i(6, 6)]:
			var r := size.x * CrusaderLooks.CROSS_R[i]
			var img := CrusaderLooks.shield(i, size)
			var cross: Array[Color] = [CrusaderLooks.CROSSES[i], Palette.THATCH[2]]
			var widths: Array[int] = []
			for along: float in [r * 0.35, r * 0.95]:
				var y := floori(size.y * CrusaderLooks.CROSS_Y[i] + along)
				var left := floori((size.x - 1) / 2.0)
				var right := left
				while left >= 0 and cross.has(img.get_pixel(left, y)):
					left -= 1
				while right < size.x and cross.has(img.get_pixel(right, y)):
					right += 1
				widths.append(maxi(0, right - left - 1))
			assert_true(widths[0] > 0, "tarcza %d %s: ramię przy środku" % [i, size])
			assert_true(widths[1] >= widths[0] + 2, "tarcza %d %s: ramię %s" % [i, size, widths])
	return true


## Dekoracje mają numery i nazwy z migracji, przychodzą z władcą i nie są towarem.
func test_decorations() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	Lang.load_translations()
	var was := Lang.locale
	for i in CrusaderLooks.COUNT:
		var at := Rulers.CASTLE_RULERS.find(Rulers.CRUSADERS[i])
		var set_id := PortraitSets.CRUSADER_FIRST + i
		var ornament := PortraitOrnaments.CRUSADER_FIRST + i
		assert_eq([PortraitSets.RULER[at], PortraitOrnaments.RULER[at]], [set_id, ornament], "kolejność władców")
		assert_true(sql.contains("(%d, 'portrait_set', %d), (%d, 'portrait_ornament', %d)" % [at, set_id, at, ornament]),
				"dekoracje przychodzą z władcą")
		for pair: Array in [[ShopNet.COSMETIC_SET, set_id], [ShopNet.COSMETIC_ORNAMENT, ornament]]:
			assert_true(not ShopNet.cosmetic_into(ShopNet.Offer.new(), {"cosmetic_kind": pair[0], "cosmetic_item": pair[1]}),
					"%s %d nie jest towarem" % pair)
		Lang.locale = "en"
		var set_en := RulerLook.set_title(set_id).replace("'", "''")
		var ornament_en := RulerLook.ornament_title(ornament).replace("'", "''")
		assert_true(sql.contains("('portrait_set', %d, 'Zestawy portretu', 'Krzyżowcy', '%s', '%s', '{ruler}')" % [set_id,
				CrusaderLooks.SET_NAMES[i], set_en]), "zestaw %d jak w katalogu" % set_id)
		assert_true(sql.contains("('portrait_ornament', %d, 'Ozdoby pod portretem', 'Krzyżowcy', '%s', '%s', '{ruler}')" % [ornament,
				CrusaderLooks.ORNAMENT_NAMES[i], ornament_en]), "ozdoba %d jak w katalogu" % ornament)
	Lang.locale = was
	return true
