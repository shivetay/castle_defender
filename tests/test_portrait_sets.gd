extends TestCase
## Zestawy portretu władcy (#60, ADR 0157): pole `portrait_set` w pokazie, kolekcja i wybory w stanie Skarbca,
## żądanie wyboru oraz rysunek tarczy i ramki (PortraitSets), także zestawów ze sklepu (#1069, ADR 0159). Wybór
## zestawu: tests/test_ruler_look.gd.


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
	for set_id in [-1, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT, 200]:
		assert_true(PortraitSets.portrait_texture(Rulers.DEFAULT, set_id) == PortraitArt.ruler_texture(Rulers.DEFAULT),
				"zestaw %d: zwykły portret" % set_id)
	assert_true(PortraitSets.portrait_texture(Rulers.DEFAULT, 4) == PortraitSets.portrait_texture(Rulers.DEFAULT, 4),
			"tekstura z cache")
	return true


## Zestawy ze sklepu (#1069): id 6..15 rysuje klient, dalsze nie; kształt i wariant z id.
func test_shop_ids() -> bool:
	for set_id in range(PortraitSets.SHOP_FIRST, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT):
		assert_true(PortraitSets.valid(set_id) and PortraitSets.is_shop(set_id), "zestaw %d ze sklepu" % set_id)
	for set_id in [-1, 0, PortraitSets.COUNT - 1, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT]:
		assert_true(not PortraitSets.is_shop(set_id), "zestaw %d nie ze sklepu" % set_id)
	assert_eq(PortraitSets.SHOP_FIRST, 6, "sklep od id 6 (0..5 ligowe)")
	assert_eq(PortraitSets.SHOP_NAMES.size(), PortraitSets.SHOP_COUNT, "nazwa na zestaw")
	assert_eq([PortraitSets.shop_shape(6), PortraitSets.shop_shape(10), PortraitSets.shop_shape(11),
			PortraitSets.shop_shape(15)], [0, 4, 0, 4], "kształt z id")
	assert_eq([PortraitSets.split_field(10), PortraitSets.split_field(11), PortraitSets.split_field(5)],
			[false, true, false], "wariant B od id 11")
	return true


## Kształty sklepu: dół postrzępiony (góra pełna), 5 różnych obrysów, A i B tego samego kształtu ten sam obrys,
## symetria poza Rozdartą płachtą, głębokość wycięcia jak w ADR 0159.
func test_shop_shapes() -> bool:
	var size := Vector2i(52, 64)
	var masks: Array[PackedByteArray] = []
	for set_id in range(PortraitSets.SHOP_FIRST, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT):
		var mask := PackedByteArray()
		var shape := PortraitSets.shop_shape(set_id)
		for y in size.y:
			for x in size.x:
				var a := PortraitSets.inside(set_id, x, y, size.x, size.y)
				mask.append(1 if a else 0)
				if y < size.y * 0.7:
					assert_true(a, "zestaw %d: góra pełna (%d, %d)" % [set_id, x, y])
				if shape != 3:
					assert_eq(a, PortraitSets.inside(set_id, size.x - 1 - x, y, size.x, size.y),
							"zestaw %d symetryczny (%d, %d)" % [set_id, x, y])
		masks.append(mask)
	for a in PortraitSets.SHOP_SHAPES:
		assert_eq(masks[a], masks[a + PortraitSets.SHOP_SHAPES], "kształt %d: A i B ten sam obrys" % a)
		for b in range(a + 1, PortraitSets.SHOP_SHAPES):
			assert_true(masks[a] != masks[b], "kształty %d i %d różne" % [a, b])
	var deepest: Array[float] = [0.24, 0.20, 0.09, 0.26, 0.28]
	for shape in PortraitSets.SHOP_SHAPES:
		var most := 0.0
		for i in 1000:
			most = maxf(most, PortraitSets.shop_cut(shape, (i + 0.5) / 1000.0))
		assert_true(absf(most - deepest[shape]) < 0.01, "kształt %d: wycięcie %.2f" % [shape, most])
	return true


## Warstwy tarczy sklepu: obrys, listwa epoki, pole A w barwie (jasna lewa i ciemna prawa połowa), B biel i barwa;
## żaden kolor ligi. W każdym rozmiarze z gry (okienko władcy, karta celu, Ranking, kafelek, Targ) i powtarzalnie.
func test_shop_shield_layers() -> bool:
	var leagues := _rgba(Palette.LEAGUES + Palette.LEAGUE_SHADES)
	var sizes: Array[Vector2i] = [Vector2i(RulerPanel.CREST_SIZE), Vector2i(TargetPicker.CREST_SIZE),
			Vector2i(RankingPanel.CREST_SIZE), Vector2i(RulerLook.SET_TILE) - Vector2i(6, 6), Vector2i(ShopPanel.CREST)]
	var ramp := PixelUi.frame_ramp(1)
	for size in sizes:
		for set_id in range(PortraitSets.SHOP_FIRST, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT):
			var t := PortraitSets.colors(set_id)
			var img := PortraitSets.shield_image(set_id, size, 1)
			assert_eq(img.get_data(), PortraitSets.shield_image(set_id, size, 1).get_data(), "zestaw %d powtarzalny" % set_id)
			var field := _rgba([t[0], Palette.INK, Palette.STONE[2]] if PortraitSets.split_field(set_id) else t)
			var allowed := _rgba([Palette.SHADOW, ramp[2], ramp[0]])
			allowed.append_array(field)
			var seen := {}
			for y in size.y:
				for x in size.x:
					var col := img.get_pixel(x, y)
					if not PortraitSets.inside(set_id, x, y, size.x, size.y):
						assert_eq(col.a, 0.0, "zestaw %d: poza tarczą przezroczysto" % set_id)
						continue
					assert_true(allowed.has(col.to_rgba32()), "zestaw %d %s: kolor z palety (%d, %d)" % [set_id, size, x, y])

					seen[col.to_rgba32()] = true
			if size.x >= 20:
				for col in field:
					assert_true(seen.has(col), "zestaw %d %s: całe pole widoczne" % [set_id, size])
	for set_id in range(PortraitSets.SHOP_FIRST, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT):
		for col in PortraitSets.colors(set_id):
			assert_true(not leagues.has(col.to_rgba32()), "zestaw %d: barwa nie ligowa" % set_id)
	return true


## Ramka sklepu: A w barwie (jasna w lewej górze, ciemna w prawej dole), B na zmianę biel i barwa w 8 odcinkach;
## bez korony i nitów, twarz bez zmian.
func test_shop_portrait_frame() -> bool:
	var plain := PortraitArt.ruler_image(Rulers.DEFAULT)
	var c := (PortraitArt.SIZE - 1) / 2.0
	for set_id in range(PortraitSets.SHOP_FIRST, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT):
		var t := PortraitSets.colors(set_id)
		var img := PortraitSets.portrait_image(Rulers.DEFAULT, set_id)
		var ring := _rgba([t[0], Palette.INK] if PortraitSets.split_field(set_id) else t)
		var seen := {}
		for y in PortraitArt.SIZE:
			for x in PortraitArt.SIZE:
				var d := Vector2(x - c, y - c).length()
				var col := img.get_pixel(x, y).to_rgba32()
				if d <= c - 1.5:
					assert_eq(col, plain.get_pixel(x, y).to_rgba32(), "zestaw %d: środek bez ozdób" % set_id)
				elif d <= c - 0.5:
					assert_true(ring.has(col), "zestaw %d: pierścień w barwie" % set_id)
					seen[col] = true
		assert_eq(seen.size(), 2, "zestaw %d: dwa tony pierścienia" % set_id)
		assert_true(PortraitSets.portrait_texture(Rulers.DEFAULT, set_id) == PortraitSets.portrait_texture(Rulers.DEFAULT,
				set_id), "zestaw %d: tekstura z cache" % set_id)
	return true
