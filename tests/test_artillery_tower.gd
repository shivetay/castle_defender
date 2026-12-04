extends TestCase
## Baszta artyleryjska (#614, rondel): od poziomu 16 Baszta okrągła ma nazwę i rysunek epoki IV (na każdym poziomie
## IV.1–IV.5 inny), a z O11 Otwory strzelnicze obrońcy ma w bitwie miejsce na działo (Battle.gun_slots). Działo
## strzela tylko przy żywej Prochowni (#629, test_tower_guns.gd), a tu zamek jej nie ma.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SPAWN := Vector2i(32, 60)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


## Zamek: donżon w pierścieniu muru poziomu `level`, w rogu pierścienia Baszta okrągła i Baszta czworoboczna
## tego samego poziomu; obrońca z technologiami `defender_techs`.
func _battle(level: int, defender_techs: Array[String]) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	grid.place(Rect2i(ring.position + Vector2i(1, 1), Vector2i(2, 2)), K.ROUND_TOWER, level)
	grid.place(Rect2i(ring.end - Vector2i(3, 3), Vector2i(2, 2)), K.TOWER, level)
	var b := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 6]], [[U.ARCHER, 3]], SPAWN, 9)
	b.apply_research(Battle.Side.DEFENDER, _research(defender_techs))
	return b


func _first(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


# --- Nazwy ----------------------------------------------------------------------------------------------

func test_names_from_level_16() -> bool:
	assert_eq(BuildingTypes.name_of(K.ROUND_TOWER, null, 15), "Baszta okrągła", "III.5: Baszta okrągła")
	assert_eq(BuildingTypes.short_name_of(K.ROUND_TOWER, 15), "Okrągła", "III.5: krótka nazwa")
	for lv in range(16, 21):
		assert_eq(BuildingTypes.name_of(K.ROUND_TOWER, null, lv), "Baszta artyleryjska", "poziom %d" % lv)
		assert_eq(BuildingTypes.short_name_of(K.ROUND_TOWER, lv), "Rondel", "krótka nazwa na poziomie %d" % lv)
	assert_eq(BuildingTypes.name_of(K.ROUND_TOWER, _research(["O11"]), 15), "Baszta okrągła",
			"O11 nie zmienia nazwy przed epoką IV")
	assert_eq(BuildingTypes.name_of(K.TOWER, null, 16), "Baszta czworoboczna", "Baszta czworoboczna bez zmian")
	assert_true(TechTree.effect("O11").contains("Baszta artyleryjska"), "O11 opisuje Basztę artyleryjską")
	assert_true(PixelFont.text_width(BuildingTypes.name_of(K.ROUND_TOWER, null, 16)) < 160, "nazwa mieści się w pół ekranu")
	return true


# --- Rysunek --------------------------------------------------------------------------------------------

func test_own_art_on_every_age_iv_level() -> bool:
	var seen: Array[PackedByteArray] = []
	var round := BuildingArt.make_image(K.ROUND_TOWER, 15, BuildingTypes.State.INTACT).get_data()
	for lv in range(16, 21):
		assert_eq(BuildingTextures.art_level(lv, K.ROUND_TOWER), lv, "poziom %d ma własny rysunek w cache" % lv)
		var data := BuildingArt.make_image(K.ROUND_TOWER, lv, BuildingTypes.State.INTACT).get_data()
		assert_eq(BuildingArt.make_image(K.ROUND_TOWER, lv, BuildingTypes.State.INTACT).get_data(), data,
				"poziom %d: ten sam rysunek za każdym razem" % lv)
		assert_true(data != round, "poziom %d inny niż Baszta okrągła III.5" % lv)
		assert_true(not seen.has(data), "poziom %d inny niż niższe poziomy IV" % lv)
		seen.append(data)
	assert_eq(BuildingTextures.art_level(14, K.ROUND_TOWER), 14, "Baszta okrągła III bez zmian")
	assert_eq(BuildingTextures.art_level(18, K.TOWER), 16, "Baszta czworoboczna IV dalej jednym rysunkiem")
	return true


func test_damage_states_differ() -> bool:
	var intact := BuildingArt.make_image(K.ROUND_TOWER, 18, BuildingTypes.State.INTACT).get_data()
	var cracked := BuildingArt.make_image(K.ROUND_TOWER, 18, BuildingTypes.State.CRACKED).get_data()
	assert_true(intact != cracked, "pęknięcia widać na Baszcie artyleryjskiej")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

func test_gun_slot_needs_level_16_and_o11() -> bool:
	assert_true(Battle.battle_tech_codes().has("O11"), "O11 w bitwie")
	var armed := _battle(16, ["O11"])
	assert_eq(armed.gun_slots(_first(armed, K.ROUND_TOWER)), 1, "Baszta artyleryjska z O11: jedno miejsce na działo")
	assert_eq(armed.gun_slots(_first(armed, K.TOWER)), 0, "Baszta czworoboczna bez miejsca (#110)")
	assert_eq(armed.gun_slots(_first(armed, K.PALISADE)), 0, "mur bez miejsca")
	var plain := _battle(16, [])
	assert_eq(plain.gun_slots(_first(plain, K.ROUND_TOWER)), 0, "bez O11 bez miejsca")
	var old := _battle(15, ["O11"])
	assert_eq(old.gun_slots(_first(old, K.ROUND_TOWER)), 0, "Baszta okrągła III.5 bez miejsca")
	return true


func test_tower_keeps_round_tower_rules() -> bool:
	var armed := _battle(16, ["O11"])
	var plain := _battle(16, [])
	var tower := _first(armed, K.ROUND_TOWER)
	assert_eq(tower.max_hp, _first(plain, K.ROUND_TOWER).max_hp, "O11 nie zmienia wytrzymałości")
	assert_true(tower.max_hp > _first(armed, K.TOWER).max_hp, "dalej odporniejsza od czworobocznej")
	assert_true(BuildingTypes.is_tower(K.ROUND_TOWER), "dalej baszta w linii muru")
	return true


func test_same_seed_same_battle_and_o11_without_powder_house() -> bool:
	var a := _battle(16, ["O11"])
	a.run()
	var again := _battle(16, ["O11"])
	again.run()
	assert_eq(again.checksum(), a.checksum(), "ten sam seed: ta sama bitwa")
	var none := _battle(16, [])
	none.run()
	assert_eq(none.checksum(), a.checksum(), "bez Prochowni (#629) działo milczy, więc O11 nie zmienia bitwy")
	return true
