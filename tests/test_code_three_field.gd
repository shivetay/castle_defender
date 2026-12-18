extends TestCase
## Technologie epoki III z #606 (ADR 0189): U5 Kodeks rycerski (próg morale załogi 40, aż oddział straci 75% ludzi)
## i G8 Trójpolówka (+25% żywności). Serwer (`*_code_three_field.sql`) ma własny test pgTAP `code_three_field_test.sql`.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := EconomyConfig.Res
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const CREW := 20


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Bitwa z załogą `size` łuczników i badaniami obrońcy `codes` (premie morale jak w for_castle_squads).
func _battle(codes: Array[String], size: int = CREW) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var b := Battle.create_squads(grid, objective, [[U.AXE_WARRIOR, size]], [[U.ARCHER, size]], SPAWN, 1)
	var research := _research(codes)
	b.add_side_morale(SIDE.DEFENDER, BattleConfig.defender_morale_bonus(research, grid))
	b.apply_research(SIDE.DEFENDER, research)
	return b


func _squad(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


## Ilu ludzi oddziału musi zginąć, żeby reszta się wycofała; -1, gdy oddział ginie do ostatniego.
func _deaths_to_rout(b: Battle, side: int) -> int:
	var men := _squad(b, side)
	for i in men.size() - 1:
		b._hurt(men[i], 100000)
		if b.routed(men[i + 1]):
			return i + 1
	return -1


func test_techs() -> bool:
	var want := {"U5": [TechTree.Branch.UTILITY, ["U3"], "Kodeks rycerski"], "G8": [TechTree.Branch.ECONOMY, ["G5"], "Trójpolówka"]}
	for code: String in want:
		var row: Array = want[code]
		assert_eq(TechTree.age(code), 2, "%s: epoka III" % code)
		assert_eq(TechTree.branch(code), int(row[0]), "%s: gałąź" % code)
		assert_eq(TechTree.tech_name(code), row[2] as String, "%s: nazwa" % code)
		var req: Array[String] = []
		req.assign(row[1] as Array)
		assert_eq(TechTree.requires(code), req, "%s: wymagania" % code)
		assert_true(not TechTree.is_key(code) and not TechTree.is_doctrine(code) and not TechTree.is_leveled(code),
				"%s bez ★ i bez poziomów" % code)
		assert_eq(_research(req).check(code, 2), Research.Result.OK, "%s do zbadania w epoce III" % code)
		assert_eq(_research(req).check(code, 1), Research.Result.WRONG_AGE, "%s nie w epoce II" % code)
		assert_eq(_research([]).check(code, 2), Research.Result.MISSING_REQUIREMENTS, "%s bez wymagań nie" % code)
	assert_eq(ResearchConfig.tech_cost("U5"), [1080, 810, 3510, 0] as Array[int], "koszt U5")
	assert_eq(ResearchConfig.tech_cost("G8"), [2700, 1350, 1350, 0] as Array[int], "koszt G8")
	assert_eq(ResearchConfig.tech_time_ms("U5"), 12240 * 1000, "U5 3,4 h")
	# opis nie formatuje liczb: test łapie rozjazd ze stałymi
	assert_true(TechTree.effect("U5").contains(str(BattleConfig.MORALE_U5_MIN))
			and TechTree.effect("U5").contains("%d%%" % BattleConfig.MORALE_U5_LOSS_PERCENT), "liczby w opisie U5")
	var b := Hud.content_bounds(Vector2(320, 180), Rect2())
	assert_true(PixelFont.wrap(TechTree.effect("U5"), int(b.y - b.x)).size() <= 2, "opis U5 w dwóch liniach szczegółów")
	return true


func test_code_holds_morale() -> bool:
	var b := _battle(["U1", "U3", "U5"])
	b.add_side_morale(SIDE.DEFENDER, -100)
	var crew := _squad(b, SIDE.DEFENDER)[0]
	assert_eq(b.squad_morale(SIDE.DEFENDER, crew.squad), BattleConfig.MORALE_U5_MIN, "nie spada poniżej 40")
	assert_true(not b.routed(crew), "załoga walczy")
	var plain := _battle(["U1", "U3"])
	plain.add_side_morale(SIDE.DEFENDER, -100)
	assert_eq(plain.squad_morale(SIDE.DEFENDER, crew.squad), 0, "bez U5 spada do zera")
	b.apply_research(SIDE.ATTACKER, _research(["U5"]))
	b.add_side_morale(SIDE.ATTACKER, -100)
	assert_eq(b.squad_morale(SIDE.ATTACKER, _squad(b, SIDE.ATTACKER)[0].squad), 0, "w ataku U5 nie działa")
	return true


## Decyzja z #606: załoga trzyma się dłużej, ale ma moment odwrotu i nie ginie do ostatniego.
func test_remnant_still_retreats() -> bool:
	var plain := _deaths_to_rout(_battle(["U1", "U3"]), SIDE.DEFENDER)
	var code := _deaths_to_rout(_battle(["U1", "U3", "U5"]), SIDE.DEFENDER)
	assert_eq(plain, 14, "bez U5: odwrót po 14 z 20")
	assert_eq(code, 15, "z U5: odwrót po 15 z 20 (75%)")
	# kary na start (podatek, Starosta) łamią załogę wcześniej; U5 to wyrównuje
	var weak := _battle(["U1", "U3"])
	weak.add_side_morale(SIDE.DEFENDER, -20)
	var weak_code := _battle(["U1", "U3", "U5"])
	weak_code.add_side_morale(SIDE.DEFENDER, -20)
	assert_eq(_deaths_to_rout(weak, SIDE.DEFENDER), 9, "kara −20 bez U5: po 9 z 20")
	assert_eq(_deaths_to_rout(weak_code, SIDE.DEFENDER), 15, "kara −20 z U5: po 15 z 20")
	return true


## U5 nigdy nie skraca oporu: oddział z wysokim morale wycofuje się nie wcześniej niż bez niej.
func test_code_never_shortens_resistance() -> bool:
	for bonus in [-30, -10, 0, 10, 15]:
		var plain := _battle(["U1", "U3"])
		var code := _battle(["U1", "U3", "U5"])
		plain.add_side_morale(SIDE.DEFENDER, bonus)
		code.add_side_morale(SIDE.DEFENDER, bonus)
		var a := _deaths_to_rout(plain, SIDE.DEFENDER)
		var b := _deaths_to_rout(code, SIDE.DEFENDER)
		assert_true(a > 0 and b >= a, "premia %d: %d bez U5, %d z U5" % [bonus, a, b])
	return true


func test_castellan_has_higher_floor() -> bool:
	var b := _battle(["U1", "U3", "U5"])
	var g := Generals.General.new()
	g.kind = Generals.Kind.CASTELLAN
	b.set_general(SIDE.DEFENDER, g)
	b.add_side_morale(SIDE.DEFENDER, -100)
	assert_eq(b.squad_morale(SIDE.DEFENDER, _squad(b, SIDE.DEFENDER)[0].squad), Generals.CASTELLAN_MORALE_MIN,
			"Kasztelan trzyma 50, bez sumowania")
	return true


func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	for i in 2:
		var b := _battle(["U1", "U3", "U5"])
		b.add_side_morale(SIDE.DEFENDER, -20)
		b.run()
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ta sama bitwa, ta sama suma")
	return true


func test_three_field_food() -> bool:
	assert_eq(_research(["G2", "G5", "G8"]).production_percent(R.FOOD), 140, "Żarna 15 i Trójpolówka 25")
	assert_eq(_research(["G8"]).production_percent(R.WOOD), 100, "tylko żywność")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.buildings[1] = Rect2i()
	grid.kinds[1] = K.FARM
	grid.levels[1] = 15
	assert_eq(Economy.rates(grid, _research(["G8"]))[R.FOOD], 925, "Pole 15: (20 + 720) × 125%")
	return true
