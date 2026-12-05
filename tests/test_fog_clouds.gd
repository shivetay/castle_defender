extends TestCase
## Mgła wojny jako chmury (#828): kryje cały obszar mgły, nie zasłania odsłoniętego fragmentu, bierze kolory
## z palety i jest deterministyczna.


func test_clouds_cover_fog_and_leave_scouted_region_clear() -> bool:
	var bot := BotRoster.generate(3)
	var size := bot.grid.terrain.size
	var area := AttackPlanner.fog_area(bot.grid)
	var cut := Rect2i(area.position + Vector2i(2, 2), Vector2i(4, 3))
	var rects := AttackPlanner.fog_rects(area, cut)
	var box := FogClouds.bounds(rects, size)
	var img := FogClouds.render(rects, cut, size, bot.seed_value)
	assert_eq(img.get_size(), box.size, "obraz ma rozmiar bounds")
	assert_true(box.encloses(Rect2i(area.position * TerrainMap.CELL, area.size * TerrainMap.CELL)), "bounds obejmuje mgłę")
	var allowed := {}
	for c: Color in Palette.FOG_CLOUD:
		allowed[c.to_rgba32()] = true
	# cień po zapisie w RGBA8 (krycie zaokrąglone do 1/255)
	var drop := Color.from_rgba8(Palette.SHADOW.r8, Palette.SHADOW.g8, Palette.SHADOW.b8, roundi(FogClouds.DROP_ALPHA * 255))
	var cut_px := Rect2i(cut.position * TerrainMap.CELL, cut.size * TerrainMap.CELL)
	var bulge := 0
	for y in box.size.y:
		for x in box.size.x:
			var p := box.position + Vector2i(x, y)
			var col := img.get_pixel(x, y)
			if cut_px.has_point(p):
				assert_eq(col.a, 0.0, "odsłonięty piksel %s czysty" % p)
				continue
			var in_fog := false
			for r in rects:
				if r.has_point(p / TerrainMap.CELL):
					in_fog = true
			if in_fog:
				assert_true(allowed.has(col.to_rgba32()), "piksel mgły %s w kolorze chmury" % p)
			elif allowed.has(col.to_rgba32()):
				bulge += 1
			else:
				assert_true(col.a == 0.0 or col.to_rgba32() == drop.to_rgba32(), "poza chmurą: pusto albo cień %s" % p)
	assert_true(bulge > 0, "kłęby wychodzą za brzeg mgły")
	return true


func test_clouds_are_deterministic() -> bool:
	var bot := BotRoster.generate(5)
	var size := bot.grid.terrain.size
	var rects := AttackPlanner.fog_rects(AttackPlanner.fog_area(bot.grid), ScoutIntel.NONE)
	var a := FogClouds.render(rects, ScoutIntel.NONE, size, 7)
	var b := FogClouds.render(rects, ScoutIntel.NONE, size, 7)
	assert_eq(a.get_data(), b.get_data(), "ten sam seed: ten sam obraz")
	assert_true(a.get_data() != FogClouds.render(rects, ScoutIntel.NONE, size, 8).get_data(), "inny seed: inne kłęby")
	var none: Array[Rect2i] = []
	assert_eq(FogClouds.render(none, ScoutIntel.NONE, size, 7), null, "bez mgły: bez obrazu")
	return true
