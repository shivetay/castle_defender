extends TestCase
## Działa epoki IV (#626, ADR 0078): Taraśnica i Bombarda po A13, Kolubryna po A14, wszystkie z Prochowni. Kule biją
## budynki według tabeli materiałów (ADR 0076). Taraśnica strzela jak zwykły strzelec (jednostki i budynki), Kolubryna
## bije najbliższy budynek, a bez niego wroga, Bombarda tylko mury, palisady i bramy. Wybicie wyłomu przyjmuje Kolubrynę
## i Bombardę. W obronie działa nie walczą. Bombarda zadaje murowi obniżonemu (O13) mniej niż kurtynowemu (z #613).

## Utrzymanie sprzed skali armii (#862): ta migracja ma jeszcze starą tabelę.
const ArmyScale := preload("res://tests/test_army_scale.gd")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261204220000_artillery_age_four.sql"
const PGTAP := "res://supabase/tests/database/artillery_age_four_test.sql"
const GUNS: Array[int] = [U.FIELD_GUN, U.CULVERIN, U.BOMBARD]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Donżon w pierścieniu muru poziomu `level`. Zwraca [grid, keep].
func _castle(level: int) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	return [grid, keep]


func _battle(level: int, attackers: Array, defender_techs: Array[String], seed_value: int = 626) -> Battle:
	var c := _castle(level)
	var b := Battle.create_squads(c[0], c[1], attackers, [[U.ARCHER, 3]], SPAWN, seed_value)
	b.apply_research(SIDE.DEFENDER, _research(defender_techs))
	return b


func _first_of(b: Battle, side: int, unit: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.unit == unit:
			return f
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Ile HP straciły wszystkie odcinki muru.
func _wall_loss(b: Battle) -> int:
	var lost := 0
	for id: int in b.structures:
		var s := b.structures[id]
		if s.kind == K.PALISADE:
			lost += s.max_hp - maxi(s.hp, 0)
	return lost


# --- Dane -----------------------------------------------------------------------------------------------

func test_stats_costs_and_tech() -> bool:
	assert_eq(GUNS, [33, 34, 35] as Array[int], "rodzaje 33–35, jak na serwerze")
	# utrzymanie (przedostatnia liczba) ×2 od ADR 0145 (#1025)
	var expected := {
		U.FIELD_GUN: ["Taraśnica", [90, 30, 9, 2], "A13", {R.WOOD: 60}, {G.IRON: 15, G.POWDER: 2}, 8, 3],
		U.CULVERIN: ["Kolubryna", [120, 45, 13, 2], "A14", {R.WOOD: 80}, {G.IRON: 25, G.POWDER: 3}, 12, 5],
		U.BOMBARD: ["Bombarda", [200, 120, 10, 1], "A13", {R.WOOD: 150}, {G.IRON: 40, G.POWDER: 5}, 16, 7],
	}
	for u: int in expected:
		var e: Array = expected[u]
		assert_eq(UnitTypes.unit_name(u), e[0], "nazwa")
		assert_eq(UnitTypes.unit_class(u), UnitTypes.ENGINEERING, "%s: inżynieria" % e[0])
		assert_eq(UnitTypes.age(u), 3, "%s: epoka IV" % e[0])
		assert_eq(UnitTypes.building(u), K.POWDER_HOUSE, "%s: z Prochowni" % e[0])
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], e[1],
				"%s: statystyki z notatki" % e[0])
		assert_eq(UnitTypes.required_tech(u), e[2], "%s: technologia" % e[0])
		assert_eq(UnitTypes.resource_cost(u), e[3], "%s: drewno" % e[0])
		assert_eq(UnitTypes.goods_cost(u), e[4], "%s: żelazo i proch" % e[0])
		assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [e[5], 0, 120],
				"%s: utrzymanie, udźwig 0, szkolenie jak Trebusz" % e[0])
		assert_eq(int(BattleConfig.RELOAD_S[u]), e[6], "%s: przeładowanie" % e[0])
		assert_true(BattleConfig.ARTILLERY.has(u) and BattleConfig.BALL_UNITS.has(u), "%s: artyleria z kulami" % e[0])
		assert_true(not UnitTypes.in_defense(u), "%s: w obronie nie walczy" % e[0])
		assert_eq(Strength.defense_power(u), 0, "%s: siła obrony 0" % e[0])
		assert_eq(BattleEffects.missile_for(u), BattleEffects.Missile.BALL, "%s: leci kula" % e[0])
	return true


func test_techs_a13_and_a14() -> bool:
	assert_eq(TechTree.age("A13"), 3, "A13 w epoce IV")
	assert_eq(TechTree.requires("A13"), ["A12"] as Array[String], "A13 po A12")
	assert_eq(TechTree.age("A14"), 3, "A14 w epoce IV")
	assert_eq(TechTree.requires("A14"), ["A13"] as Array[String], "A14 po A13")
	assert_eq(TechTree.branch("A13"), TechTree.Branch.ATTACK, "gałąź ataku")
	assert_true(TechTree.effect("A13").contains("Taraśnica") and TechTree.effect("A13").contains("Bombarda"), "A13 opis")
	assert_true(TechTree.effect("A14").contains("Kolubryna"), "A14 opis")
	assert_true(Battle.battle_tech_codes().has("A14"), "A14 działa w bitwie")
	return true


## Bez Prochowni, w epoce III, bez technologii albo bez prochu nie ma rekrutacji. Ten sam stan, ten sam wynik.
func test_recruit_needs_tech_building_and_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 16)
		var rec := Recruitment.new()
		var a13 := _research(["A13"])
		assert_eq(rec.availability(U.BOMBARD, grid, a13, 3), Recruitment.Result.NO_BUILDING, "bez Prochowni")
		var house := grid.place_kind(_free_cell(grid, K.POWDER_HOUSE), K.POWDER_HOUSE, 16)
		assert_true(house != 0, "Prochownia stoi")
		assert_eq(rec.availability(U.BOMBARD, grid, a13, 2), Recruitment.Result.WRONG_AGE, "w epoce III nie")
		assert_eq(rec.availability(U.BOMBARD, grid, _research([]), 3), Recruitment.Result.NEEDS_TECH, "bez A13 nie")
		assert_eq(rec.availability(U.FIELD_GUN, grid, a13, 3), Recruitment.Result.OK, "Taraśnica po A13")
		assert_eq(rec.availability(U.CULVERIN, grid, a13, 3), Recruitment.Result.NEEDS_TECH, "Kolubryna nie po samym A13")
		assert_eq(rec.availability(U.CULVERIN, grid, _research(["A13", "A14"]), 3), Recruitment.Result.OK,
				"Kolubryna po A14")
		var e := Economy.new(T0)
		e.amounts[R.WOOD] = 1000
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 40
		goods.amounts[G.POWDER] = 4
		assert_eq(rec.start(U.BOMBARD, house, Recruitment.NEW_SQUAD, grid, e, goods, a13, 3, T0),
				Recruitment.Result.NO_GOODS, "za mało prochu")
		goods.amounts[G.POWDER] = 6
		assert_eq(rec.start(U.BOMBARD, house, Recruitment.NEW_SQUAD, grid, e, goods, a13, 3, T0),
				Recruitment.Result.OK, "z żelazem i prochem")
		assert_eq([goods.amounts[G.IRON], goods.amounts[G.POWDER], e.amounts[R.WOOD]], [0, 1, 850],
				"zeszło 40 żelaza, 5 prochu i 150 drewna")
		var units := RecruitPanel.units_for(K.POWDER_HOUSE)
		for u in GUNS:
			assert_true(units.has(u), "Prochownia szkoli %s" % UnitTypes.unit_name(u))
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

func test_targets() -> bool:
	assert_true(not Battle._aims(U.FIELD_GUN), "Taraśnica strzela jak zwykły strzelec")
	assert_true(Battle._aims(U.CULVERIN) and Battle._aims(U.BOMBARD), "Kolubryna i Bombarda same wybierają cele")
	assert_true(BattleConfig.WALL_ONLY.has(U.BOMBARD), "Bombarda tylko w mury")
	assert_eq(Battle.structure_damage(U.BOMBARD, K.KEEP, 16), 0, "Bombarda nie bije donżonu")
	assert_eq(Battle.structure_damage(U.BOMBARD, K.PALISADE, 16), 120, "Bombarda bije mur")
	assert_eq(Battle.structure_damage(U.CULVERIN, K.KEEP, 16), 45, "Kolubryna bije każdy budynek")
	assert_eq(Battle.structure_damage(U.FIELD_GUN, K.KEEP, 16), 30, "Taraśnica też")
	var b := _battle(16, [[U.CULVERIN, 1], [U.BOMBARD, 1], [U.FIELD_GUN, 1]], [])
	var keep: Battle.Structure = null
	for id: int in b.structures:
		if b.structures[id].kind == K.KEEP:
			keep = b.structures[id]
	assert_true(b._artillery_wants(U.CULVERIN, keep), "Kolubryna celuje w donżon")
	assert_true(not b._artillery_wants(U.BOMBARD, keep), "Bombarda nie celuje w donżon")
	var bombard := _first_of(b, SIDE.ATTACKER, U.BOMBARD)
	assert_true(b._enemy_for(bombard) == null, "Bombarda nie bije jednostek")
	return true


## Kolubryna bez budynku w zasięgu bije wroga w zasięgu, a Bombarda w tej samej sytuacji nie strzela.
func test_culverin_hits_units_without_building_in_range() -> bool:
	var b := _battle(16, [[U.CULVERIN, 1], [U.BOMBARD, 1]], [])
	var culverin := _first_of(b, SIDE.ATTACKER, U.CULVERIN)
	var bombard := _first_of(b, SIDE.ATTACKER, U.BOMBARD)
	var enemy := _first_of(b, SIDE.DEFENDER, U.ARCHER)
	enemy.wall = 0
	_put(culverin, SPAWN)
	_put(bombard, SPAWN + Vector2i(1, 0))
	_put(enemy, SPAWN + Vector2i(0, -5))  # w pierścieniu 4–13 Kolubryny (#751)
	assert_true(b.artillery_target(culverin) == null, "żadnego budynku w zasięgu")
	culverin.cooldown = 0
	bombard.cooldown = 0
	var hp := enemy.hp
	b._artillery_act(bombard, null)
	assert_eq(enemy.hp, hp, "Bombarda nie strzela w łucznika")
	b._artillery_act(culverin, null)
	assert_true(enemy.hp < hp, "Kolubryna trafia łucznika")
	assert_eq(culverin.target, enemy.id, "cel to łucznik")
	return true


func test_breach_takes_culverin_and_bombard() -> bool:
	var m := AttackPlan.Manoeuvre.BREACH
	assert_true(AttackPlan.unit_can(m, U.CULVERIN), "Kolubryna wybija wyłom")
	assert_true(AttackPlan.unit_can(m, U.BOMBARD), "Bombarda wybija wyłom")
	assert_true(not AttackPlan.unit_can(m, U.FIELD_GUN), "Taraśnica nie")
	assert_true(not AttackPlan.unit_can(AttackPlan.Manoeuvre.FEINT, U.BOMBARD), "działo nie robi fałszywego ataku")
	return true


## Kryterium z #613: Bombarda zadaje murowi obniżonemu (O13, od poziomu 16) mniej obrażeń niż kurtynowemu.
func test_bombard_hurts_lowered_wall_less() -> bool:
	var b := _battle(16, [[U.BOMBARD, 1]], [])
	var f := _first_of(b, SIDE.ATTACKER, U.BOMBARD)
	var wall: Battle.Structure = null
	for id: int in b.structures:
		if b.structures[id].kind == K.PALISADE:
			wall = b.structures[id]
			break
	assert_eq(b.ball_damage(f, wall, Battle.structure_damage(U.BOMBARD, wall.kind, wall.level)), 120, "mur kurtynowy: 120")
	var lowered := _battle(16, [[U.BOMBARD, 1]], ["O13"])
	var lf := _first_of(lowered, SIDE.ATTACKER, U.BOMBARD)
	var lwall: Battle.Structure = lowered.structures[wall.id]
	assert_eq(lowered.ball_damage(lf, lwall, Battle.structure_damage(U.BOMBARD, lwall.kind, lwall.level)), 72,
			"mur obniżony: 60%")
	# w symulacji: ten sam seed i te same ticki, mur obniżony traci mniej
	var plain := _battle(16, [[U.BOMBARD, 4]], [])
	var low := _battle(16, [[U.BOMBARD, 4]], ["O13"])
	for i in 60 * BattleConfig.TICK_HZ:
		plain.step()
		low.step()
	assert_true(_wall_loss(plain) > 0, "Bombardy biją mur (%d)" % _wall_loss(plain))
	assert_true(_wall_loss(low) < _wall_loss(plain),
			"mur obniżony traci mniej (%d < %d)" % [_wall_loss(low), _wall_loss(plain)])
	return true


func test_guns_stand_still_in_defense() -> bool:
	var c := _castle(16)
	var b := Battle.create_squads(c[0], c[1], [[U.AXE_WARRIOR, 2]], [[U.CULVERIN, 1], [U.FIELD_GUN, 1]], SPAWN, 626)
	for i in 20 * BattleConfig.TICK_HZ:
		b.step()
	for f in b.fighters:
		if f.side == SIDE.DEFENDER:
			assert_eq(f.target, 0, "%s w obronie nie walczy" % UnitTypes.unit_name(f.unit))
	return true


## Ta sama bitwa z działami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle(16, [[U.FIELD_GUN, 2], [U.CULVERIN, 2], [U.BOMBARD, 2], [U.MERCENARY, 6]], ["O13"])
		b.apply_research(SIDE.ATTACKER, _research(["A14"]))
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


# --- Widok ----------------------------------------------------------------------------------------------

func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	for u in GUNS:
		for other in UnitTypes.count():
			if other != u:
				assert_true(PixelIcons.UNITS[u] != PixelIcons.UNITS[other], "%s: własna ikona" % UnitTypes.unit_name(u))
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[u]) <= 60, "krótka nazwa mieści się na kafelku")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

## Serwer zna działa (migracja *_artillery_age_four.sql): liczba, reguły, koszty, drzewko, bez uprawnień dla klienta.
func test_server_migration_knows_guns() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 36 rodzajów w tej migracji; od #627 (Wóz bojowy) najnowsze tabele są w *_war_wagon.sql
	assert_true(sql.contains("UNIT_COUNT = 36"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 36 $$"), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_862],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S]]:
		var first: Array = (pair[1] as Array).slice(0, 36)
		assert_true(sql.contains("%s = %s" % [pair[0], str(first)]) and sql.contains("array%s" % str(first)),
				pair[0] as String)
	assert_true(sql.contains("[3, \"A13\", %d], [3, \"A14\", %d], [3, \"A13\", %d]]" % [K.POWDER_HOUSE, K.POWDER_HOUSE,
			K.POWDER_HOUSE]), "reguły dział")
	assert_true(sql.contains("{\"%d\": 40, \"%d\": 5}]" % [G.IRON, G.POWDER]), "żelazo i proch Bombardy")
	assert_true(sql.contains("[150, 0, 0, 0]]"), "150 drewna Bombardy")
	assert_true(sql.contains("between 0 and 35"), "siła obrony zna działa")
	assert_true(sql.contains("\"A13\": [3, [\"A12\"]], \"A14\": [3, [\"A13\"]]"), "A13 i A14 w drzewku")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
