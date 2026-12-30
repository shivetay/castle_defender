extends TestCase
## Pustynia w zamku władców pustyni (#1407, ADR 0250) i krzyżowców (#1429, ADR 0252): deterministyczny obraz
## z palety pustyni, zielony teren innych bez zmian, zimą bez śniegu i lodu, a mapa taka sama jak na trawie.

const SEED := 42
## Suma kontrolna zielonego terenu z seeda SEED w epokach I i III, policzona przed dodaniem pustyni.
const GREEN_HASH: Dictionary[int, int] = {0: 3573339221, 2: 3935638454}
## To samo dla pustyni Saladyna, policzone przed dodaniem krzyżowców.
const DESERT_HASH: Dictionary[int, int] = {0: 1259862693, 2: 3626655322}


func _rgba(ramps: Array) -> Dictionary:
	var out := {}
	for ramp: Array in ramps:
		for col: Color in ramp:
			out[col.to_rgba32()] = true
	return out


func test_terrain_unchanged() -> bool:
	for age in GREEN_HASH:
		assert_eq(hash(TerrainRenderer.render(TerrainMap.generate(SEED), age).get_data()), GREEN_HASH[age], "epoka %d" % (age + 1))
		assert_eq(hash(TerrainRenderer.render(TerrainMap.generate(SEED), age, false, true).get_data()), DESERT_HASH[age],
				"pustynia, epoka %d" % (age + 1))
	return true


## Pustynię mają władcy pustyni i krzyżowcy, a boty i reszta trawę. Arabski styl budynków zostaje przy władcach pustyni.
func test_who_has_desert() -> bool:
	assert_true(not Rulers.has_desert(""), "bot i zamek bez władcy")
	for id in Rulers.CASTLE_RULERS:
		assert_eq(Rulers.has_desert(id), Rulers.DESERT.has(id) or Rulers.CRUSADERS.has(id), id)
	for id in Rulers.CRUSADERS:
		assert_true(not DesertBuildingArt.is_desert(VikingBuildingArt.style_of(id)), "%s: bez Kasby i płaskich dachów" % id)
		for kind: int in BuildingLook.DESERT_NAMES:
			assert_true(BuildingLook.names_of(id).get(kind) != BuildingLook.DESERT_NAMES[kind], "%s: bez nazwy pustynnej" % id)
	return true


## Zimą krzyżowcy mają budynki takie same jak zwykłe latem, z lampkami.
func test_crusader_buildings_without_snow() -> bool:
	var summer := BuildingTextures.new()
	var plain := BuildingTextures.new()
	assert_eq(plain.styled(Rulers.MOLAY), plain, "latem zwykły cache")
	plain.winter = true
	plain.festive = true
	var dry := plain.styled(Rulers.MOLAY)
	assert_true(dry != plain and dry == plain.styled(Rulers.JUNGINGEN) and dry == dry.styled(Rulers.MOLAY), "jeden cache bez śniegu")
	assert_true(not dry.winter and dry.festive and plain.winter, "bez śniegu, lampki zostają")
	assert_eq(plain.styled(""), plain, "zwykły zamek pod śniegiem")
	var kind := BuildingTypes.Kind.MANOR
	assert_eq(dry.draw_building(kind, 1).get_image().get_data(), summer.draw_building(kind, 1).get_image().get_data(), "Dwór jak latem")
	assert_true(plain.draw_building(kind, 1).get_image().get_data() != summer.draw_building(kind, 1).get_image().get_data(), "obok śnieg")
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


## Woda stoi tam, gdzie na zielonym terenie, a rośliny tylko na piasku i w obu odmianach.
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


## Rysowanie pustyni tylko czyta mapę, więc bitwa i budowa mają te same kratki.
func test_map_is_untouched() -> bool:
	var map := TerrainMap.generate(SEED)
	var tiles := func() -> Array:
		var out: Array = []
		for y in map.size:
			for x in map.size:
				out.append([map.get_tile(Vector2i(x, y)), map.get_height(Vector2i(x, y))])
		return out
	var before: Array = tiles.call()
	TerrainRenderer.render(map, 0, false, true)
	assert_eq(tiles.call(), before, "kratki i wysokości bez zmian")
	return true


## Bitwa pod zamkiem krzyżowca: ta sama suma kontrolna, gdy zamek narysowano na pustyni i gdy nie.
func test_battle_ignores_drawing() -> bool:
	for id in Rulers.CRUSADERS:
		var sums: Array[int] = []
		for drawn: bool in [false, true]:
			var bot := BotRoster.generate(0)
			bot.grid.ruler = id
			if drawn:
				TerrainRenderer.render(bot.grid.terrain, 0, false, Rulers.has_desert(id))
			var b := Battle.create_squads(bot.grid, bot.objective, [[UnitTypes.Unit.AXE_WARRIOR, 8]], bot.defenders, bot.spawn, SEED)
			b.run(BattleConfig.TICK_HZ * 60)
			sums.append(b.checksum())
		assert_eq(sums[0], sums[1], id)
	return true


## Plan ataku: pustynia tylko u władcy pustyni i krzyżowca, a gdy władcę podaje dopiero start bitwy, teren rysuje się od nowa.
func test_attack_planner_terrain() -> bool:
	var planner := AttackPlanner.new()
	var army: Array = [[UnitTypes.Unit.AXE_WARRIOR, 5]]
	var seen := BotRoster.generate(0)
	planner.open(seen, AttackPlan.new(), army, [1] as Array[int], 0)
	assert_true(not planner._terrain_desert, "zwykły władca na trawie")
	var grass := planner._terrain_tex
	planner.reveal(BotRoster.generate(0))
	assert_true(planner._terrain_tex == grass, "bez zmiany władcy ten sam obraz")
	var real := BotRoster.generate(0)
	real.grid.ruler = Rulers.SALADYN
	planner.reveal(real)
	assert_true(planner._terrain_desert and planner._terrain_tex != grass, "bitwa na pustyni")
	planner.open(real, AttackPlan.new(), army, [1] as Array[int], 0)
	assert_true(planner._terrain_desert, "plan na pustyni")
	for id in Rulers.CRUSADERS:
		var castle := BotRoster.generate(0)
		castle.grid.ruler = id
		planner.open(castle, AttackPlan.new(), army, [1] as Array[int], 0)
		assert_true(planner._terrain_desert, "%s: rywal widzi pustynię" % id)
	planner.free()
	return true
