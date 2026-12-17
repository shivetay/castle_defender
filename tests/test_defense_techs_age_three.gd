extends TestCase
## Technologie Obrony epoki II i III (#442, #103 PR 2 z 9, ADR 0026): O5 Hurdycje (II), O6 Blanki i krenelaż
## i O7–O10 (III) w drzewku, efekt O5 i O6 w bitwie (obrońca na stanowisku dostaje mniej obrażeń od strzał,
## po kolei po WALL_ARROW_PERCENT: 60%, 54%, 45%, 40%), determinizm i koszt oraz czas badań epoki III.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const T := DefensePlan.Task
const SIDE := Battle.Side
const WALLS := preload("res://tests/test_defense_walls.gd")
const VIEW := Vector2(320, 180)
const T0 := 1_700_000_000_000
const AGE_THREE: Array[String] = ["O6", "O7", "O8", "O9", "O10"]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _wall(post: Vector2i) -> DefensePlan.Order:
	var o := DefensePlan.Order.new()
	o.task = T.WALL
	o.post = post
	return o


func _side(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


## Bitwa przy murze z test_defense_walls: obrońcy z zadaniem Obrona murów na środkowym odcinku.
func _wall_battle(attackers: Array, defenders: Array, seed_value: int = 3) -> Battle:
	var w: Array = WALLS.new()._walled()
	var grid: BuildGrid = w[0]
	var cells: Array[Vector2i] = w[1]
	return Battle.for_castle_squads(grid, attackers, defenders, BotCastle.edge_road(grid.terrain), seed_value, null,
			[_wall(cells[2])] as Array[DefensePlan.Order])


func test_tree_ages_and_requirements() -> bool:
	var want := {
		"O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]],
		"O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]],
	}
	for code: String in want:
		assert_true(TechTree.has(code), "%s w drzewku" % code)
		assert_eq(TechTree.branch(code), TechTree.Branch.DEFENSE, "%s w gałęzi Obrona" % code)
		assert_eq(TechTree.age(code), int((want[code] as Array)[0]), "%s: epoka" % code)
		var req: Array[String] = []
		req.assign((want[code] as Array)[1] as Array)
		assert_eq(TechTree.requires(code), req, "%s: wymagania" % code)
		assert_true(not TechTree.is_key(code), "%s nie jest kluczowa" % code)
		assert_true(not TechTree.is_doctrine(code) and not TechTree.is_leveled(code), "%s nie jest doktryną" % code)
		assert_eq(TechTree.max_level(code, 2), 1, "%s ma jeden poziom" % code)
		assert_eq(ResearchConfig.research_building(code), K.MANOR, "%s bada Dwór" % code)
		assert_true(not TechTree.effect(code).is_empty(), "%s ma opis" % code)
	for code in AGE_THREE:
		if code != "O6" and code != "O7" and code != "O8" and code != "O10":
			assert_true(TechTree.effect(code).contains("efekt wkrótce"), "%s: efekt wejdzie w swoim tickecie" % code)
	assert_true(not TechTree.effect("O10").contains("efekt wkrótce"), "O10 ma już efekt (Fosa zalewowa, #446)")
	assert_true(not TechTree.effect("O8").contains("efekt wkrótce"), "O8 ma już efekt (Basteja, #444)")
	return true


func test_age_gating() -> bool:
	var r := _research(["O1", "O2", "O3", "G1", "G4", "G6"] as Array[String])
	assert_eq(r.check("O5", 0), Research.Result.WRONG_AGE, "O5 nie w epoce I")
	assert_eq(r.check("O5", 1), Research.Result.OK, "O5 w epoce II po O1")
	assert_eq(_research([] as Array[String]).check("O5", 1), Research.Result.MISSING_REQUIREMENTS, "O5 bez O1")
	assert_eq(r.check("O6", 1), Research.Result.WRONG_AGE, "O6 nie w epoce II, mimo G6")
	assert_eq(r.check("O6", 2), Research.Result.OK, "O6 w epoce III po G6")
	var all := _research(["O1", "O2", "O3", "G1", "G4", "G6", "O5", "O6"] as Array[String])
	for code in AGE_THREE:
		if code != "O6":
			assert_eq(all.check(code, 1), Research.Result.WRONG_AGE, "%s nie w epoce II" % code)
			assert_eq(all.check(code, 2), Research.Result.OK, "%s w epoce III z wymaganiami" % code)
	var no_o5 := _research(["O1", "O2", "O3", "G1", "G4", "G6", "O6"] as Array[String])
	assert_eq(no_o5.check("O9", 2), Research.Result.MISSING_REQUIREMENTS, "O9 wymaga też O5")
	return true


func test_station_arrow_damage_order() -> bool:
	assert_eq(Battle.station_arrow_damage(100, false, false), 60, "bez technologii 60%")
	assert_eq(Battle.station_arrow_damage(100, true, false), 54, "O5: 60% × 90%")
	assert_eq(Battle.station_arrow_damage(100, false, true), 45, "O6: 60% × 75%")
	assert_eq(Battle.station_arrow_damage(100, true, true), 40, "O5 i O6: 60% × 90% × 75% w liczbach całkowitych")
	assert_eq(BattleConfig.O5_WALL_ARROW_PERCENT, 90, "O5 −10%")
	assert_eq(BattleConfig.O6_WALL_ARROW_PERCENT, 75, "O6 −25%")
	assert_true(Battle.battle_tech_codes().has("O5") and Battle.battle_tech_codes().has("O6"), "O5 i O6 działają w bitwie")
	return true


## O5 i O6 obrońcy działają na jego obrońców na stanowisku; na ziemi i dla technologii atakującego bez zmian.
func test_defender_on_wall_takes_less_arrows() -> bool:
	var b := _wall_battle([[U.ARCHER, 1]], [[U.AXE_WARRIOR, 1]])
	var def := _side(b, SIDE.DEFENDER)[0]
	var bow := _side(b, SIDE.ATTACKER)[0]
	assert_true(def.wall != 0, "obrońca na murze")
	var wall_id := def.wall
	def.wall = 0
	var on_ground := b.unit_damage(bow, def)
	def.wall = wall_id
	assert_eq(b.unit_damage(bow, def), Battle.station_arrow_damage(on_ground, false, false), "bez technologii 60%")
	b.apply_research(SIDE.ATTACKER, _research(["O5", "O6"] as Array[String]))
	assert_eq(b.unit_damage(bow, def), Battle.station_arrow_damage(on_ground, false, false),
			"O5 i O6 atakującego nie chronią obrońcy")
	for entry: Array in [[["O5"], true, false], [["O6"], false, true], [["O5", "O6"], true, true]]:
		var codes: Array[String] = []
		codes.assign(entry[0] as Array)
		b.apply_research(SIDE.DEFENDER, _research(codes))
		assert_eq(b.unit_damage(bow, def), Battle.station_arrow_damage(on_ground, bool(entry[1]), bool(entry[2])),
				"obrońca na murze z %s" % str(codes))
		def.wall = 0
		assert_eq(b.unit_damage(bow, def), on_ground, "na ziemi %s bez zmian" % str(codes))
		def.wall = wall_id
	return true


## Strona obrońcy: atakujący na murze (po drabinie) nie korzysta z O5 i O6 obrońcy.
func test_attacker_on_wall_without_defender_techs() -> bool:
	var b := _wall_battle([[U.ARCHER, 1]], [[U.ARCHER, 1]])
	var def := _side(b, SIDE.DEFENDER)[0]
	var att := _side(b, SIDE.ATTACKER)[0]
	assert_true(def.wall != 0, "łucznik obrońcy na murze")
	var on_ground := b.unit_damage(def, att)
	att.wall = def.wall
	b.apply_research(SIDE.DEFENDER, _research(["O5", "O6"] as Array[String]))
	assert_eq(b.unit_damage(def, att), Battle.station_arrow_damage(on_ground, false, false),
			"atakujący na murze: tylko 60%, bez O5 i O6 obrońcy")
	return true


## Ten sam seed i te same technologie (O6, także z O5) dają identyczny przebieg bitwy.
func test_o6_battle_is_deterministic() -> bool:
	for list: Array in [["O6"], ["O5", "O6"]]:
		var codes: Array[String] = []
		codes.assign(list)
		var sums: Array[int] = []
		var ticks: Array[int] = []
		for i in 2:
			var b := _wall_battle([[U.ARCHER, 4], [U.AXE_WARRIOR, 4]], [[U.ARCHER, 3]], 11)
			b.apply_research(SIDE.DEFENDER, _research(codes))
			b.run()
			sums.append(b.checksum())
			ticks.append(b.tick)
		assert_eq(sums[0], sums[1], "%s: ta sama suma kontrolna" % str(codes))
		assert_eq(ticks[0], ticks[1], "%s: ten sam czas" % str(codes))
	return true


func test_age_three_research_cost_and_time() -> bool:
	# liczby z tabeli w #954 (ADR 0125): Obrona płaci głównie kamieniem
	var r := Research.new()
	assert_eq(r.cost_of("O6"), [1725, 2880, 1150, 0] as Array[int], "O6: d = 1, n = 3")
	assert_eq(r.cost_of("O10"), [2375, 3960, 1580, 0] as Array[int], "O10: d = 2, n = 6")
	assert_eq(r.time_of("O6"), 13320 * 1000, "O6 trwa 3,7 h")
	assert_eq(r.cost_of("O5"), [375, 630, 250, 0] as Array[int], "O5 epoki II")
	assert_eq(r.time_of("O5"), 2790 * 1000, "O5 trwa 46,5 min")
	# koszt każdej technologii Obrony epoki III mieści się w grodzie z jednym Magazynem na poziomie 11 (III.1)
	for code in TechTree.in_branch(TechTree.Branch.DEFENSE):
		if TechTree.age(code) != 2:
			continue
		var cost := ResearchConfig.tech_cost(code)
		for res in EconomyConfig.count():
			if EconomyConfig.is_capped(res):
				assert_true(cost[res] <= EconomyConfig.CAPACITY[res] + EconomyConfig.WAREHOUSE_CAPACITY[10],
						"%s: surowiec %d mieści się w Magazynie III.1" % [code, res])
	# badanie O6 w epoce III zabiera koszt i kończy się po 2 h
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 5000
	var done := _research(["O1", "G1", "G4", "G6"] as Array[String])
	assert_eq(done.start("O6", 2, e, T0), Research.Result.OK, "start O6")
	assert_eq(e.amounts[0], 5000 - 1725, "drewno pobrane")
	assert_eq(done.update(T0 + 13320 * 1000 - 1), "", "przed 3,7 h w toku")
	assert_eq(done.update(T0 + 13320 * 1000), "O6", "po 3,7 h zbadane")
	return true


## Gałąź Obrona ze wszystkimi kafelkami mieści się w siatce ekranu drzewka (3 rzędy po ResearchPanel.TILE_COLS),
## a opisy nowych technologii w dwóch liniach szczegółów.
func test_defense_branch_fits_panel() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var codes := TechTree.in_branch(TechTree.Branch.DEFENSE)
	assert_eq(codes.size(), 29, "29 technologii Obrony (z O26 i O27, #106, O28 i O29, #39, O11–O13, #611, O30, #692, O4, #390, O14, #956, O15 i O17, #957, O16 i O19, #1084, oraz O20–O22, #1085)")
	assert_true(codes.size() <= 3 * ResearchPanel.TILE_COLS, "mieści się w 3 rzędach")
	var tiles := ResearchPanel.tile_rects(b.x, b.y, codes.size())
	for i in tiles.size():
		assert_true(tiles[i].end.x <= b.y and tiles[i].end.y <= ResearchPanel.DETAIL_Y, "kafelek %s na ekranie" % codes[i])
		assert_true(PixelFont.text_width(codes[i]) <= tiles[i].size.x - 2, "kod %s mieści się" % codes[i])
	for code: String in ["O5", "O6", "O7", "O8", "O9", "O10"]:
		var lines := PixelFont.wrap(TechTree.effect(code), int(b.y - b.x))
		assert_true(lines.size() <= 2, "opis %s w dwóch liniach" % code)
	return true
