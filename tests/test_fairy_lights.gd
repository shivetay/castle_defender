extends TestCase
## Lampki świąteczne na budynkach (#729, ADR 0143): girlanda na górnej krawędzi murów, bramy i wież oraz pod okapem
## Dworu, tylko przy motywie z włączonymi „Budynki” i „Święta”. Miejsca wykrywa BuildingTextures raz na teksturę
## (przed śniegiem), mruga FairyLights po kolei kolorami Palette.FAIRY_LIGHTS.

const K := BuildingTypes.Kind
const INTACT := BuildingTypes.State.INTACT


func _festive() -> BuildingTextures:
	var t := BuildingTextures.new()
	t.winter = true
	t.festive = true
	return t


func test_lights_on_walls_gate_towers_and_manor() -> bool:
	var t := _festive()
	var ew := BuildingTypes.E | BuildingTypes.W
	for kind: int in [K.PALISADE, K.RAMPART]:
		assert_true(t.lights(kind, 3, INTACT, ew).size() >= 2, "mur %d: girlanda" % kind)
	var ns := BuildingTypes.N | BuildingTypes.S
	for level: int in [3, 11, 16, 21]:
		for kind: int in [K.PALISADE, K.RAMPART]:
			assert_true(t.lights(kind, level, INTACT, ew).size() >= 3, "mur %d/%d E-W: girlanda" % [kind, level])
			assert_true(t.lights(kind, level, INTACT, ns).size() >= 3, "mur %d/%d N-S: girlanda" % [kind, level])
		assert_true(t.lights(K.GATE, level, INTACT, 0, true).size() >= 3, "pionowa brama %d: girlanda" % level)
	# baszta stoi od epoki III, Bastion od epoki V
	var cases := {K.GATE: [3, 12, 16, 21], K.TOWER: [3, 12, 16, 21], K.WATCHTOWER: [3, 12, 16, 21],
			K.MANOR: [3, 12, 16, 21], K.ROUND_TOWER: [12, 16, 21], K.BASTION: [21]}
	for kind: int in cases:
		for level: int in cases[kind]:
			assert_true(t.lights(kind, level, INTACT).size() >= 3, "%d/%d: girlanda" % [kind, level])
	for kind: int in [K.LUMBER_HUT, K.KEEP, K.BARRACKS]:
		assert_true(t.lights(kind, 3, INTACT).is_empty(), "%d: bez lampek" % kind)
	assert_true(t.lights(K.TOWER, 3, BuildingTypes.State.CRACKED).is_empty(), "uszkodzona wieża bez lampek")
	return true


func test_no_lights_without_festive() -> bool:
	var t := BuildingTextures.new()
	t.winter = true
	assert_true(t.lights(K.TOWER, 3).is_empty(), "sama zima: bez lampek")
	t.festive = true
	assert_true(not t.lights(K.TOWER, 3).is_empty(), "święta: lampki")
	return true


## Lampka leży na pełnym pikselu budynku, w obrazie, nie na proporcu ani drzwiach, co drugą kolumnę.
func test_lights_sit_on_the_building() -> bool:
	var t := _festive()
	var plain := BuildingTextures.new()
	for kind: int in [K.PALISADE, K.GATE, K.TOWER, K.WATCHTOWER, K.MANOR]:
		for level: int in [1, 5, 11, 16, 21]:
			var img := plain.draw_building(kind, level).get_image()
			var spots := t.lights(kind, level)
			var cols := {}
			for s in spots:
				assert_true(Rect2i(Vector2i.ZERO, img.get_size()).has_point(Vector2i(s.x, s.y)), "w obrazie")
				var c := img.get_pixel(s.x, s.y)
				assert_eq(c.a, 1.0, "%d/%d: lampka na budynku (%d, %d)" % [kind, level, s.x, s.y])
				assert_true(not Palette.BUILDING_FLAGS.has(c), "nie na proporcu")
				var door := plain.door(kind, level)
				assert_true(door == BuildingTextures.NO_DOOR or not Rect2i(door, Vector2i(2, 2)).has_point(
						Vector2i(s.x, s.y)), "nie na drzwiach")
				if kind != K.MANOR:
					var top := 0
					while img.get_pixel(s.x, top).a < 1.0:
						top += 1
					assert_true(s.y <= top + 1, "%d/%d: na górnej krawędzi (%d, %d)" % [kind, level, s.x, s.y])
				assert_true(not cols.has(s.x), "jedna lampka w kolumnie")
				cols[s.x] = true
				assert_eq(s.x % 2, 0, "co druga kolumna")
				assert_eq(s.z, s.x / 2, "numer lampki z kolumny")
			assert_eq(spots, _festive().lights(kind, level), "%d/%d: deterministycznie" % [kind, level])
	return true


## Dwór: lampki pod okapem, czyli tuż pod pikselem dachu.
func test_manor_lights_hang_under_the_eave() -> bool:
	var img := BuildingTextures.new().draw_building(K.MANOR, 3).get_image()
	var roofs := {}
	for c in FairyLights.roof_colors():
		roofs[c.to_rgba32()] = true
	var spots := _festive().lights(K.MANOR, 3)
	assert_true(not spots.is_empty(), "Dwór ma lampki")
	for s in spots:
		assert_true(roofs.has(img.get_pixel(s.x, s.y - 1).to_rgba32()), "nad lampką dach (%d, %d)" % [s.x, s.y])
		assert_true(not roofs.has(img.get_pixel(s.x, s.y).to_rgba32()), "lampka pod dachem (%d, %d)" % [s.x, s.y])
	return true


## Mruganie: kolory biegną po girlandzie co BLINK_TICKS tyknięć, sąsiednie lampki mają różne kolory.
func test_lights_chase_through_palette() -> bool:
	var n := Palette.FAIRY_LIGHTS.size()
	for k in 8:
		assert_true(Palette.FAIRY_LIGHTS.has(FairyLights.color_at(k, 0)), "kolor z palety")
		assert_true(FairyLights.color_at(k, 0) != FairyLights.color_at(k + 1, 0), "sąsiednie różne")
		assert_eq(FairyLights.color_at(k, 0), FairyLights.color_at(k, n * FairyLights.BLINK_TICKS), "cykl")
		assert_true(FairyLights.color_at(k, 0) != FairyLights.color_at(k, FairyLights.BLINK_TICKS), "mruga")
	return true


## Lampki zamku w pikselach mapy: przesunięte o róg rysunku budynku, bez budynków ukrytych (mgła planu ataku).
func test_spots_of_castle() -> bool:
	var g := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	var t := _festive()
	var manor := 0
	var tower := 0
	for y in range(4, g.terrain.size - 8):
		for x in range(4, g.terrain.size - 8):
			if manor == 0:
				manor = g.place(Rect2i(Vector2i(x, y), BuildingTypes.size_of(K.MANOR)), K.MANOR, 3)
			elif tower == 0:
				tower = g.place(Rect2i(Vector2i(x, y), BuildingTypes.size_of(K.TOWER)), K.TOWER, 3)
	assert_true(manor > 0 and tower > 0, "Dwór i wieża stoją")
	var spots := FairyLights.spots_of(g, t)
	var origin := CastleView.draw_origin(g, manor)
	var own := t.lights(K.MANOR, g.levels[manor], INTACT, g.wall_mask(manor), g.is_vertical(manor),
			CastleView.lean_of(g, manor), g.cells_of(manor))
	for s in own:
		assert_true(spots.has(Vector3i(origin.x + s.x, origin.y + s.y, s.z)), "lampka Dworu na mapie")
	assert_true(FairyLights.spots_of(g, t, {}, {manor: true}).size() == spots.size() - own.size(), "ukryty bez lampek")
	var cracked := FairyLights.spots_of(g, t, {tower: BuildingTypes.State.CRACKED})
	var tower_own := t.lights(K.TOWER, g.levels[tower], INTACT, g.wall_mask(tower), g.is_vertical(tower),
			CastleView.lean_of(g, tower), g.cells_of(tower))
	assert_true(not tower_own.is_empty(), "wieża ma lampki")
	assert_eq(cracked.size(), spots.size() - tower_own.size(), "uszkodzona wieża bez lampek")
	return true
