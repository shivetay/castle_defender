extends TestCase
## Pustynia w zamku Saladyna i Al-Mansura (#1407, ADR 0250): deterministyczny obraz z palety pustyni, zielony teren innych
## bez zmian, zimą bez śniegu i lodu, a mapa i bitwa takie same jak na trawie.

const SEED := 42
## Suma kontrolna zielonego terenu z seeda SEED w epokach I i III, policzona przed dodaniem pustyni.
const GREEN_HASH: Dictionary[int, int] = {0: 3573339221, 2: 3935638454}


func _rgba(ramps: Array) -> Dictionary:
	var out := {}
	for ramp: Array in ramps:
		for col: Color in ramp:
			out[col.to_rgba32()] = true
	return out


func test_green_terrain_unchanged() -> bool:
	for age in GREEN_HASH:
		assert_eq(hash(TerrainRenderer.render(TerrainMap.generate(SEED), age).get_data()), GREEN_HASH[age], "epoka %d" % (age + 1))
	return true


func test_desert_is_deterministic_and_uses_palette() -> bool:
	var allowed := _rgba([Palette.DESERT, Palette.TIMBER, Palette.TERRAIN_GRAVEL, Palette.TERRAIN_COBBLE, Palette.TERRAIN_SLAB,
			[Palette.BUILDING_OUTLINE]])
	for age in Ages.COUNT:
		var img := TerrainRenderer.render(TerrainMap.generate(SEED), age, false, true)
		assert_eq(img.get_data(), TerrainRenderer.render(TerrainMap.generate(SEED), age, false, true).get_data(),
				"epoka %d: ten sam seed, te same piksele" % (age + 1))
		var outside := 0
		for y in img.get_height():
			for x in img.get_width():
				if not allowed.has(img.get_pixel(x, y).to_rgba32()):
					outside += 1
		assert_eq(outside, 0, "epoka %d: piksele spoza palety pustyni" % (age + 1))
	return true


func test_no_snow_or_ice_in_winter() -> bool:
	var map := TerrainMap.generate(SEED)
	assert_eq(TerrainRenderer.render(map, 0, true, true).get_data(), TerrainRenderer.render(map, 0, false, true).get_data(),
			"zimą ten sam piasek i woda")
	var plain := BuildingTextures.new()
	plain.winter = true
	plain.festive = true
	for id in Rulers.DESERT:
		var t := plain.styled(id)
		assert_true(t != plain and not t.winter and t.festive, "%s: bez śniegu, lampki zostają" % id)
	assert_true(plain.winter and plain.styled(Rulers.JARL).winter, "inne zamki pod śniegiem")
	return true


## Woda, drogi i mosty stoją tam, gdzie na zielonym terenie, a rośliny tylko na piasku i w obu odmianach.
func test_layout_and_plants() -> bool:
	var map := TerrainMap.generate(SEED)
	var img := TerrainRenderer.render(map, 0, false, true)
	var water := _rgba([Palette.DESERT_WATER])
	var count: Dictionary[int, int] = {}
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			var plant := DesertTerrain.plant_at(map, c)
			count[plant] = int(count.get(plant, 0)) + 1
			var wet := map.get_tile(c) == TerrainMap.Tile.WATER
			assert_eq(water.has(img.get_pixelv(c * TerrainMap.CELL + Vector2i(4, 4)).to_rgba32()), wet, "woda na %s" % c)
			if map.get_tile(c) != TerrainMap.Tile.GRASS:
				assert_eq(plant, DesertTerrain.Plant.NONE, "%s: roślina poza piaskiem" % c)
	assert_true(count[DesertTerrain.Plant.PALM] > 20 and count[DesertTerrain.Plant.SHRUB] > 20, "palmy i krzewy")
	return true


## Kopia zamku do bitwy: ten sam przebieg z władcą pustyni i bez niego (perki dojdą w #1408).
func test_battle_is_the_same() -> bool:
	var sums: Array = []
	for ruler: String in ["", Rulers.SALADYN, Rulers.MANSUR]:
		var bot := BotRoster.generate(0)
		bot.grid.ruler = ruler
		var b := BotBattle.create(bot, [[UnitTypes.Unit.AXE_WARRIOR, 12], [UnitTypes.Unit.ARCHER, 8]], 77, AttackPlan.new(),
				Research.new(), null, RulerPerks.Perk.NONE)
		b.run()
		sums.append([b.tick, b.checksum()])
	assert_eq(sums[1], sums[0], "Saladyn")
	assert_eq(sums[2], sums[0], "Al-Mansur")
	return true
