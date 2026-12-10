extends TestCase
## Kurtyna ziemna z okładziną (#958, ADR 0129): od poziomu 21 mur ma nazwę i rysunek epoki V (6 px, niższy i szerszy
## niż Mur obniżony, na każdym poziomie V.1–V.5 inny), a z O15 obrońcy kule zadają mu 45% obrażeń bez premii A14.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SPAWN := Vector2i(32, 60)
## Maska linii poziomej (wschód i zachód).
const EW := BuildingTypes.E | BuildingTypes.W
const STATES: Array[int] = [BuildingTypes.State.INTACT, BuildingTypes.State.CRACKED, BuildingTypes.State.BREACHED,
		BuildingTypes.State.RUBBLE]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


## Zamek: donżon w pierścieniu muru poziomu `level`, obrońca z `defender_techs`, atakujący z `attacker_techs`.
func _battle(level: int, defender_techs: Array[String], attacker_techs: Array[String] = []) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	var b := Battle.create_squads(grid, keep, [[U.BOMBARD, 2], [U.AXE_WARRIOR, 4]], [[U.ARCHER, 2]], SPAWN, 5)
	b.apply_research(Battle.Side.ATTACKER, _research(attacker_techs))
	b.apply_research(Battle.Side.DEFENDER, _research(defender_techs))
	return b


func _wall(b: Battle) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == K.PALISADE:
			return b.structures[id]
	return null


func _opaque_rows(img: Image, x: int) -> Array[int]:
	var out: Array[int] = []
	for y in img.get_height():
		if img.get_pixel(x, y).a == 1.0:
			out.append(y)
	return out


# --- Nazwy ----------------------------------------------------------------------------------------------

func test_names_from_level_21() -> bool:
	assert_eq(BuildingTypes.name_of(K.PALISADE, null, 20), "Mur obniżony i pogrubiony", "IV.5: Mur obniżony")
	for lv in range(21, 26):
		assert_eq(BuildingTypes.name_of(K.PALISADE, null, lv), "Kurtyna ziemna z okładziną", "poziom %d" % lv)
		assert_eq(BuildingTypes.short_name_of(K.PALISADE, lv), "Kurtyna", "krótka nazwa na poziomie %d" % lv)
	assert_eq(BuildingTypes.short_name_of(K.PALISADE, 20), "Mur", "IV.5: krótka nazwa Mur")
	assert_eq(BuildingTypes.name_of(K.ROUND_TOWER, null, 21), "Baszta artyleryjska", "baszta bez zmian")
	assert_true(TechTree.effect("O15").begins_with("Kurtyna ziemna z okładziną"), "O15 opisuje Kurtynę")
	assert_true(PixelFont.text_width(BuildingTypes.name_of(K.PALISADE, null, 21)) < 160, "nazwa mieści się w pół ekranu")
	return true


# --- Rysunek --------------------------------------------------------------------------------------------

func test_own_art_on_every_age_v_level() -> bool:
	var seen: Array[PackedByteArray] = []
	var lowered := BuildingArt.make_image(K.PALISADE, 20, BuildingTypes.State.INTACT, EW).get_data()
	for lv in range(21, 26):
		assert_eq(BuildingTextures.art_level(lv, K.PALISADE), lv, "poziom %d ma własny rysunek w cache" % lv)
		var data := BuildingArt.make_image(K.PALISADE, lv, BuildingTypes.State.INTACT, EW).get_data()
		assert_eq(BuildingArt.make_image(K.PALISADE, lv, BuildingTypes.State.INTACT, EW).get_data(), data,
				"poziom %d: ten sam rysunek za każdym razem" % lv)
		assert_true(data != lowered, "poziom %d inny niż mur obniżony" % lv)
		assert_true(not seen.has(data), "poziom %d inny niż niższe poziomy V" % lv)
		seen.append(data)
	assert_eq(BuildingTextures.art_level(23, K.TOWER), 16, "baszta V dalej rysunkiem epoki IV")
	return true


func test_wider_and_lower_than_lowered_wall() -> bool:
	assert_eq(BuildingArt.wall_thickness(K.PALISADE, 21), 6, "6 px na ziemi")
	assert_true(BuildingArt.wall_thickness(K.PALISADE, 21) > BuildingArt.wall_thickness(K.PALISADE, 20), "szersza niż mur IV")
	var lowered := BuildingArt.make_image(K.PALISADE, 20, BuildingTypes.State.INTACT, EW)
	var curtain := BuildingArt.make_image(K.PALISADE, 21, BuildingTypes.State.INTACT, EW)
	# bez lica i skarpy: kolumna kurtyny to sama korona (6 px), a muru obniżonego korona, lico i skarpa
	assert_eq(_opaque_rows(curtain, 4).size(), AgeVBuildingArt.WALL_T, "sama korona, bez lica")
	@warning_ignore("integer_division")
	var lo := (BuildingArt.CELL - AgeVBuildingArt.WALL_T) / 2
	var below := curtain.get_pixel(4, lo + AgeVBuildingArt.WALL_T)
	assert_true(below.a > 0.0 and below.a < 1.0, "pod koroną tylko cień, nie lico: wał jest niski")
	assert_true(lowered.get_pixel(4, 6).a > 0.0, "mur obniżony ma lico pod koroną")
	return true


func test_palette_age_v() -> bool:
	var allowed: Array[Color] = []
	for list: Array[Color] in [Palette.TURF, Palette.BRICK_RED, Palette.SANDSTONE, Palette.EARTH, Palette.WOOD]:
		allowed.append_array(list)
	allowed.append(Palette.BUILDING_OUTLINE)
	for lv in range(21, 26):
		var img := BuildingArt.make_image(K.PALISADE, lv, BuildingTypes.State.INTACT, EW)
		var brick := 0
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a < 1.0:
					continue  # cień wału (Palette.SHADOW z kryciem)
				assert_true(allowed.has(c), "poziom %d: kolor %s z palety" % [lv, c.to_html()])
				if Palette.BRICK_RED.has(c):
					brick += 1
		assert_true(brick > 0, "poziom %d: ceglana okładzina" % lv)
	return true


func test_states_and_autotiling() -> bool:
	for mask in 16:
		for state: int in STATES:
			var img := BuildingArt.make_image(K.PALISADE, 23, state, mask)
			assert_eq(img.get_size(), Vector2i(BuildingArt.CELL, BuildingArt.CELL), "maska %d, stan %d: kratka" % [mask, state])
	var intact := BuildingArt.make_image(K.PALISADE, 23, BuildingTypes.State.INTACT, EW)
	var breached := BuildingArt.make_image(K.PALISADE, 23, BuildingTypes.State.BREACHED, EW)
	var holes := 0
	for y in intact.get_height():
		for x in intact.get_width():
			if intact.get_pixel(x, y).a > 0.0 and breached.get_pixel(x, y).a == 0.0:
				holes += 1
	assert_true(holes > 0, "wyrwa w kurtynie")
	var rubble := BuildingArt.make_image(K.PALISADE, 23, BuildingTypes.State.RUBBLE, EW)
	assert_true(rubble.get_data() != intact.get_data(), "gruz inny niż cała kurtyna")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

func test_balls_hit_curtain_least() -> bool:
	var curtain := _battle(21, ["O13", "O15"])
	var iron := _battle(21, ["O13", "O15"], ["A14"])
	var lowered := _battle(21, ["O13"])
	var plain := _battle(21, [])
	var early := _battle(20, ["O13", "O15"])
	assert_eq(curtain.ball_percent(Battle.Side.ATTACKER, _wall(curtain)), 45, "kurtyna z O15: 45% od kuli")
	assert_eq(iron.ball_percent(Battle.Side.ATTACKER, _wall(iron)), 45, "A14 nie kruszy kurtyny")
	assert_eq(lowered.ball_percent(Battle.Side.ATTACKER, _wall(lowered)), 60, "bez O15, z O13: mur obniżony")
	assert_eq(plain.ball_percent(Battle.Side.ATTACKER, _wall(plain)), 100, "bez O13 i O15: kamień")
	assert_eq(early.ball_percent(Battle.Side.ATTACKER, _wall(early)), 60, "O15 przed epoką V nie działa")
	assert_eq(_wall(curtain).max_hp, _wall(plain).max_hp, "O15 nie zmienia wytrzymałości")
	return true


func test_same_seed_same_battle() -> bool:
	var a := _battle(22, ["O13", "O15"])
	a.run()
	var again := _battle(22, ["O13", "O15"])
	again.run()
	assert_eq(again.checksum(), a.checksum(), "ten sam zamek i seed: ta sama bitwa")
	var lowered := _battle(22, ["O13"])
	lowered.run()
	assert_true(lowered.checksum() != a.checksum(), "O15 zmienia bitwę z Bombardami")
	return true
