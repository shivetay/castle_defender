extends TestCase
## Mur obniżony i pogrubiony (#613): od poziomu 16 Mur kurtynowy ma nazwę i rysunek epoki IV (niższe lico, skarpa,
## na każdym poziomie IV.1–IV.5 inny), a z O13 obrońcy kule zadają mu 60% obrażeń (tabela kul, #612, ADR 0076).
## Test z Bombardą przechodzi do #626.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SPAWN := Vector2i(32, 60)
## Maska linii poziomej (wschód i zachód).
const EW := BuildingTypes.E | BuildingTypes.W


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


## Zamek: donżon w pierścieniu muru poziomu `level`, obrońca z technologiami `defender_techs`.
func _battle(level: int, defender_techs: Array[String]) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	var b := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 4]], [[U.ARCHER, 2]], SPAWN, 5)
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
		if img.get_pixel(x, y).a > 0.0:
			out.append(y)
	return out


# --- Nazwy ----------------------------------------------------------------------------------------------

func test_names_from_level_16() -> bool:
	assert_eq(BuildingTypes.name_of(K.PALISADE, null, 15), "Mur kurtynowy", "III.5: Mur kurtynowy")
	for lv in range(16, 21):
		assert_eq(BuildingTypes.name_of(K.PALISADE, null, lv), "Mur obniżony i pogrubiony", "poziom %d" % lv)
		assert_eq(BuildingTypes.short_name_of(K.PALISADE, lv), "Mur", "krótka nazwa na poziomie %d" % lv)
	assert_eq(BuildingTypes.name_of(K.TOWER, null, 16), "Baszta czworoboczna", "baszta bez zmian")
	assert_true(TechTree.effect("O13").begins_with("Mur obniżony"), "O13 opisuje Mur obniżony")
	assert_true(PixelFont.text_width(BuildingTypes.name_of(K.PALISADE, null, 16)) < 160, "nazwa mieści się w pół ekranu")
	return true


# --- Rysunek --------------------------------------------------------------------------------------------

func test_own_art_on_every_age_iv_level() -> bool:
	var seen: Array[PackedByteArray] = []
	var curtain := BuildingArt.make_image(K.PALISADE, 15, BuildingTypes.State.INTACT, EW).get_data()
	for lv in range(16, 21):
		assert_eq(BuildingTextures.art_level(lv, K.PALISADE), lv, "poziom %d ma własny rysunek w cache" % lv)
		var data := BuildingArt.make_image(K.PALISADE, lv, BuildingTypes.State.INTACT, EW).get_data()
		assert_eq(BuildingArt.make_image(K.PALISADE, lv, BuildingTypes.State.INTACT, EW).get_data(), data,
				"poziom %d: ten sam rysunek za każdym razem" % lv)
		assert_true(data != curtain, "poziom %d inny niż mur kurtynowy" % lv)
		assert_true(not seen.has(data), "poziom %d inny niż niższe poziomy IV" % lv)
		seen.append(data)
	assert_eq(BuildingTextures.art_level(18, K.TOWER), 16, "baszta IV dalej jednym rysunkiem")
	return true


func test_same_thickness_and_lower_face() -> bool:
	var curtain := BuildingArt.make_image(K.PALISADE, 15, BuildingTypes.State.INTACT, EW)
	var lowered := BuildingArt.make_image(K.PALISADE, 16, BuildingTypes.State.INTACT, EW)
	assert_eq(BuildingArt.wall_thickness(K.PALISADE, 16), BuildingArt.wall_thickness(K.PALISADE, 15),
			"ta sama grubość na ziemi: łączy się z murem 15")
	# kolumna w środku odcinka: korona jest w tych samych wierszach, lico muru obniżonego niższe o 1 px
	@warning_ignore("integer_division")
	var lo := (BuildingArt.CELL - AgeIvBuildingArt.WALL_T) / 2
	for y in range(lo, lo + AgeIvBuildingArt.WALL_T):
		assert_true(lowered.get_pixel(4, y).a > 0.0, "korona w wierszu %d" % y)
	var face_y := lo + AgeIvBuildingArt.WALL_T
	var stone := BuildingArt.age_stone(3)
	assert_true(stone.has(lowered.get_pixel(4, face_y)), "jeden rząd lica z kamienia epoki IV")
	assert_true(curtain.get_pixel(4, face_y + 1) != lowered.get_pixel(4, face_y + 1), "drugi rząd: skarpa, nie lico")
	assert_true(_opaque_rows(lowered, 4).size() >= _opaque_rows(curtain, 4).size(), "skarpa poszerza odcinek")
	return true


func test_breach_shows_holes() -> bool:
	var intact := BuildingArt.make_image(K.PALISADE, 18, BuildingTypes.State.INTACT, EW)
	var breached := BuildingArt.make_image(K.PALISADE, 18, BuildingTypes.State.BREACHED, EW)
	var holes := 0
	for y in intact.get_height():
		for x in intact.get_width():
			if intact.get_pixel(x, y).a > 0.0 and breached.get_pixel(x, y).a == 0.0:
				holes += 1
	assert_true(holes > 0, "wyrwa w murze obniżonym")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

func test_balls_hit_lowered_wall_less() -> bool:
	var lowered := _battle(16, ["O13"])
	var curtain := _battle(15, ["O13"])
	var plain := _battle(16, [])
	var hurt_lowered := lowered.ball_percent(Battle.Side.ATTACKER, _wall(lowered))
	var hurt_curtain := curtain.ball_percent(Battle.Side.ATTACKER, _wall(curtain))
	assert_eq(hurt_lowered, 60, "mur obniżony z O13: 60% od kuli")
	assert_eq(hurt_curtain, 100, "mur kurtynowy: 100% od kuli")
	assert_true(hurt_lowered < hurt_curtain, "kula zadaje murowi obniżonemu mniej niż kurtynowemu")
	assert_eq(plain.ball_percent(Battle.Side.ATTACKER, _wall(plain)), 100, "bez O13 mur epoki IV jak kamień")
	assert_eq(_wall(lowered).max_hp, _wall(plain).max_hp, "O13 nie zmienia wytrzymałości (siła w doborze bez zmian)")
	return true
