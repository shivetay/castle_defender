extends TestCase
## Pochodnie nocą (#850): siła światła według pory dnia, łuna w schodkach pikseli, drzwi wykrywane na teksturze
## i miejsca świateł liczone z siatki (ten sam zamek zawsze daje te same światła).

const K := BuildingTypes.Kind


func _bot() -> BotCastle:
	return BotCastle.generate(BotCastle.seed_for(12345, 3), 14)


func test_strength_follows_time_of_day() -> bool:
	assert_eq(TorchLights.strength_at(2 * 60), 1.0, "o 2:00 pełne światło")
	assert_eq(TorchLights.strength_at(23 * 60), 1.0, "o 23:00 pełne światło")
	assert_eq(TorchLights.strength_at(12 * 60), 0.0, "w południe pochodnie zgaszone")
	assert_eq(TorchLights.strength_at(390), 0.5, "o świcie połowa")
	assert_eq(TorchLights.strength_at(1200), 0.5, "o zmierzchu połowa")
	assert_eq(TorchLights.strength_at(1440 + 2 * 60), 1.0, "minuta poza dobą zawija się")
	for m in range(0, 1440, 15):
		var s := TorchLights.strength_at(m)
		assert_true(s >= 0.0 and s <= 1.0, "siła w zakresie 0–1 (%d)" % m)
	return true


func test_glow_is_stepped_and_fades_out() -> bool:
	var img := TorchLights.glow_image()
	var r := TorchLights.RADIUS
	assert_eq(img.get_size(), Vector2i.ONE * (2 * r + 1), "łuna mieści promień w obie strony")
	assert_eq(img.get_pixel(0, 0).a, 0.0, "róg poza kołem jest przezroczysty")
	var center := img.get_pixel(r, r)
	var edge := img.get_pixel(0, r)
	assert_true(center.a > edge.a and edge.a > 0.0, "środek mocniejszy niż brzeg")
	var alphas: Dictionary[float, bool] = {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				alphas[snappedf(c.a, 0.01)] = true
				assert_true(c.a < 0.5, "łuna jest słaba, nie zasłania budynków")
	assert_eq(alphas.size(), TorchLights.GLOW_RINGS.size(), "schodki, nie gradient")
	return true


func test_find_door_picks_lowest_door_nearest_centre() -> bool:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	assert_eq(BuildingTextures.find_door(img), BuildingTextures.NO_DOOR, "pusty obraz nie ma drzwi")
	PixelCanvas.rect(img, Rect2i(1, 4, 2, 2), Palette.TIMBER[0])
	PixelCanvas.rect(img, Rect2i(2, 10, 2, 2), Palette.TIMBER[0])
	PixelCanvas.rect(img, Rect2i(7, 10, 2, 2), Palette.TIMBER[0])
	PixelCanvas.rect(img, Rect2i(0, 13, 16, 1), Palette.TIMBER[0])  # pas deski 1 px to nie drzwi
	assert_eq(BuildingTextures.find_door(img), Vector2i(7, 10), "najniższe drzwi, z nich najbliższe środka")
	return true


func test_spots_are_deterministic_and_skip_unlit() -> bool:
	var bot := _bot()
	var tex := BuildingTextures.new()
	var spots := TorchLights.spots_of(bot.grid, tex)
	assert_true(not spots.is_empty(), "zamek nocą ma światła")
	assert_eq(TorchLights.spots_of(bot.grid, BuildingTextures.new()), spots, "ten sam zamek, te same światła")
	var world := Rect2i(Vector2i.ZERO, Vector2i.ONE * bot.grid.terrain.size * TerrainMap.CELL)
	for s in spots:
		assert_true(world.has_point(Vector2i(s.x, s.y)), "światło %s na mapie" % s)
	var states := {}
	for id in bot.grid.buildings:
		states[id] = BuildingTypes.State.RUBBLE
	assert_true(TorchLights.spots_of(bot.grid, tex, states).is_empty(), "gruzy nie świecą")
	return true


func test_wall_lights_every_fourth_cell_toward_manor() -> bool:
	var bot := _bot()
	var g := bot.grid
	var tex := BuildingTextures.new()
	var inside := g.buildings[g.manor_id()].get_center() * TerrainMap.CELL
	var spots := TorchLights.spots_of(g, tex)
	var walls := 0
	for id in g.draw_order():
		if not BuildingTypes.is_wall_line(g.kinds[id]):
			continue
		var cell := g.buildings[id].position
		var c := cell * TerrainMap.CELL + Vector2i.ONE * (TerrainMap.CELL / 2)
		var lit := spots.filter(func(s: Vector3i) -> bool: return Rect2i(cell * TerrainMap.CELL - Vector2i.ONE,
				Vector2i.ONE * (TerrainMap.CELL + 2)).has_point(Vector2i(s.x, s.y)))
		if posmod(cell.x + cell.y, TorchLights.WALL_EVERY) != 0:
			continue
		walls += 1
		assert_true(not lit.is_empty(), "odcinek %s świeci" % cell)
		var s: Vector3i = lit[0]
		assert_true(Vector2(inside - Vector2i(s.x, s.y)).length() <= Vector2(inside - c).length(),
				"światło %s od strony Dworu" % cell)
	assert_true(walls > 0, "zamek ma oświetlone mury")
	return true


func test_one_light_per_tower_and_none_on_moat_or_site() -> bool:
	var bot := _bot()
	var g := bot.grid
	var tex := BuildingTextures.new()
	var spots := TorchLights.spots_of(g, tex)
	for id in g.draw_order():
		if not BuildingTypes.is_tower(g.kinds[id]):
			continue
		var px := Rect2i(g.buildings[id].position * TerrainMap.CELL, g.buildings[id].size * TerrainMap.CELL)
		var n := spots.filter(func(s: Vector3i) -> bool: return px.has_point(Vector2i(s.x, s.y))).size()
		assert_true(n >= 1, "baszta %d ma światło" % id)
	assert_true(not TorchLights.lit(K.DRY_MOAT) and not TorchLights.lit(K.WATER_MOAT), "fosy nie świecą")
	assert_true(not TorchLights.lit(K.STAKES), "częstokół nie świeci")
	assert_true(TorchLights.lit(K.LUMBER_HUT) and TorchLights.lit(K.TOWER), "chata i baszta świecą")
	var fresh := BuildGrid.new(g.terrain)
	var manor := fresh.place(fresh.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, 0)
	assert_true(manor != 0, "plac budowy Dworu stoi")
	assert_true(TorchLights.spots_of(fresh, tex).is_empty(), "plac budowy nie świeci")
	return true
