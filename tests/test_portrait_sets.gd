extends TestCase
## Zestawy portretu władcy (#60, ADR 0157): pole `portrait_set` w pokazie, kolekcja i wybory w stanie Skarbca,
## żądanie wyboru oraz rysunek tarczy i ramki (PortraitSets). Wybór zestawu: tests/test_ruler_look.gd.

@warning_ignore_start("integer_division")


static func _rgba(colors: Array) -> Array[int]:
	var out: Array[int] = []
	for col: Color in colors:
		out.append(col.to_rgba32())
	return out


## Stan Skarbca z zestawami Drewnianej, Żelaznej i przyszłym zestawem sklepu (id 7), bez wyboru.
func _response() -> Dictionary:
	return {
		"crests": [[1, 2]],
		"badges": [],
		"title": null,
		"legacy": [],
		"portrait_sets": [2, 0, 7],
		"picks": {"title_hidden": false, "portrait_hidden": false},
		"legacy_picks": {},
		"showcase": {"portrait_set": 2},
	}


func test_showcase_parse() -> bool:
	assert_eq(Showcase.parse({"portrait_set": 3}).portrait_set, 3, "zestaw z pokazu")
	assert_eq(Showcase.parse({"portrait_set": 200}).portrait_set, 200, "id sklepu w zakresie serwera")
	assert_eq(Showcase.parse({}).portrait_set, -1, "brak klucza: bez zestawu")
	for bad: Variant in [-1, 256, 1.5, "3", null, true]:
		assert_eq(Showcase.parse({"portrait_set": bad}).portrait_set, -1, "zła wartość %s: bez zestawu" % str(bad))
	return true


func test_state_parse_and_round_trip() -> bool:
	var s := TreasuryNet.parse_state(_response())
	assert_eq(s.portrait_sets, [0, 2, 7] as Array[int], "zestawy rosnąco")
	assert_eq([s.portrait_pick, s.portrait_hidden], [-1, false], "bez wyboru")
	var r := _response()
	r["portrait_sets"] = [1, 1, -1, 256, "x", 2.5, 3]
	r["picks"] = {"portrait_set": 3, "portrait_hidden": false}
	var p := TreasuryNet.parse_state(r)
	assert_eq(p.portrait_sets, [1, 3] as Array[int], "złe id i powtórki odpadają")
	assert_eq(p.portrait_pick, 3, "wybrany zestaw")
	var round := TreasuryNet.parse_state(TreasuryNet.to_data(p))
	assert_eq(TreasuryNet.to_data(round), TreasuryNet.to_data(p), "to_data i parse_state w obie strony")
	assert_eq([round.portrait_sets, round.portrait_pick], [p.portrait_sets, 3], "zestawy i wybór po pliku")
	r["picks"] = {"portrait_hidden": true}
	var hidden := TreasuryNet.parse_state(TreasuryNet.to_data(TreasuryNet.parse_state(r)))
	assert_true(hidden.portrait_hidden, "wygląd bez zestawu po pliku")
	r.erase("portrait_sets")
	r.erase("picks")
	var old := TreasuryNet.parse_state(r)
	assert_true(old.portrait_sets.is_empty() and old.portrait_pick == -1 and not old.portrait_hidden,
			"stara odpowiedź bez pól zestawu")
	return true


## Na pokazie jak w `private.player_showcase`: ukryty, wybrany posiadany, inaczej najwyższy ligowy.
func test_shown_portrait() -> bool:
	var s := TreasuryNet.parse_state(_response())
	assert_eq(s.shown_portrait(), 2, "domyślnie najwyższa liga, nie zestaw sklepu")
	s.portrait_pick = 0
	assert_eq(s.shown_portrait(), 0, "wybrany")
	s.portrait_pick = 4
	assert_eq(s.shown_portrait(), 2, "wybór spoza kolekcji: domyślny")
	s.portrait_hidden = true
	assert_eq(s.shown_portrait(), -1, "ukryty")
	assert_eq(TreasuryNet.State.new().shown_portrait(), -1, "bez zestawów")
	return true


## Treść żądań jak w Edge Function `showcase` (#1071).
func test_requests() -> bool:
	assert_eq(TreasuryNet.portrait_request(3), {"action": "pick", "slot": "portrait", "set": 3}, "zestaw")
	assert_eq(TreasuryNet.portrait_request(-1), {"action": "pick", "slot": "portrait", "hidden": true},
			"bez zestawu")
	return true


## Kształty: każdy zestaw ma własny obrys, tarcza jest symetryczna, a rysunek powtarzalny.
func test_shapes() -> bool:
	var size := Vector2i(52, 64)
	var masks: Array[PackedByteArray] = []
	for set_id in PortraitSets.COUNT:
		var mask := PackedByteArray()
		for y in size.y:
			for x in size.x:
				var a := PortraitSets.inside(set_id, x, y, size.x, size.y)
				mask.append(1 if a else 0)
				assert_eq(a, PortraitSets.inside(set_id, size.x - 1 - x, y, size.x, size.y),
						"zestaw %d symetryczny (%d, %d)" % [set_id, x, y])
		masks.append(mask)
		assert_true(not PortraitSets.inside(set_id, -1, 0, size.x, size.y)
				and not PortraitSets.inside(set_id, size.x, 0, size.x, size.y), "zestaw %d poza prostokątem pusto" % set_id)
		assert_true(PortraitSets.inside(set_id, size.x / 2, size.y / 2, size.x, size.y), "zestaw %d ma środek" % set_id)
	for a in masks.size():
		for b in range(a + 1, masks.size()):
			assert_true(masks[a] != masks[b], "kształty %d i %d różne" % [a, b])
	var one := PortraitSets.shield_image(5, size, 1)
	var two := PortraitSets.shield_image(5, size, 1)
	assert_eq(one.get_data(), two.get_data(), "ten sam zestaw daje ten sam obraz")
	return true


## Warstwy tarczy: obrys SHADOW, listwa epoki, pole w kolorach ligi; poza kształtem przezroczysto.
func test_shield_layers() -> bool:
	var size := Vector2i(28, 32)
	for set_id in PortraitSets.COUNT:
		var img := PortraitSets.shield_image(set_id, size, 1)
		var ramp := PixelUi.frame_ramp(1)
		var allowed := _rgba([Palette.SHADOW, ramp[2], ramp[0], Palette.LEAGUES[set_id], Palette.LEAGUE_SHADES[set_id]])
		var has_field := false
		for y in size.y:
			for x in size.x:
				var col := img.get_pixel(x, y)
				if not PortraitSets.inside(set_id, x, y, size.x, size.y):
					assert_eq(col.a, 0.0, "zestaw %d: poza tarczą przezroczysto" % set_id)
					continue
				assert_true(allowed.has(col.to_rgba32()), "zestaw %d: kolor z palety (%d, %d)" % [set_id, x, y])
				has_field = has_field or col.to_rgba32() == Palette.LEAGUE_SHADES[set_id].to_rgba32()
		if PortraitSets.inside(set_id, size.x / 2, 0, size.x, size.y):
			assert_eq(img.get_pixel(size.x / 2, 0).to_rgba32(), Palette.SHADOW.to_rgba32(), "zestaw %d: obrys" % set_id)
		assert_true(has_field, "zestaw %d: pole w kolorze ligi" % set_id)
	return true


## Ramka: obrys SHADOW i pierścień w tonach ligi; środek portretu bez zmian; zły zestaw: zwykły portret z cache.
func test_portrait_frame() -> bool:
	var plain := PortraitArt.ruler_image(Rulers.DEFAULT)
	var c := (PortraitArt.SIZE - 1) / 2.0
	for set_id in PortraitSets.COUNT:
		var img := PortraitSets.portrait_image(Rulers.DEFAULT, set_id)
		assert_eq(img.get_size(), Vector2i(PortraitArt.SIZE, PortraitArt.SIZE), "zestaw %d: rozmiar portretu" % set_id)
		var tones := _rgba([Palette.LEAGUES[set_id], Palette.LEAGUE_SHADES[set_id], Palette.INK, Palette.THATCH[2]])
		for y in PortraitArt.SIZE:
			for x in PortraitArt.SIZE:
				var d := Vector2(x - c, y - c).length()
				var col := img.get_pixel(x, y).to_rgba32()
				if d <= c - 1.5 and col != plain.get_pixel(x, y).to_rgba32():
					assert_true(tones.has(col), "zestaw %d: w środku tylko ozdoby" % set_id)
				elif d > c - 1.5 and d <= c - 0.5:
					assert_true(tones.has(col), "zestaw %d: pierścień w tonach ligi" % set_id)
				elif d > c - 0.5 and d <= c + 0.5:
					assert_true(col == Palette.SHADOW.to_rgba32() or tones.has(col), "zestaw %d: obrys" % set_id)
		assert_eq(img.get_pixel(PortraitArt.SIZE / 2, PortraitArt.SIZE / 2), plain.get_pixel(PortraitArt.SIZE / 2,
				PortraitArt.SIZE / 2), "zestaw %d: twarz bez zmian" % set_id)
	for set_id in [-1, 6, 200]:
		assert_true(PortraitSets.portrait_texture(Rulers.DEFAULT, set_id) == PortraitArt.ruler_texture(Rulers.DEFAULT),
				"zestaw %d: zwykły portret" % set_id)
	assert_true(PortraitSets.portrait_texture(Rulers.DEFAULT, 4) == PortraitSets.portrait_texture(Rulers.DEFAULT, 4),
			"tekstura z cache")
	return true
