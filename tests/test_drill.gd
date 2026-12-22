extends TestCase
## U9 Musztra (#1252, ADR 0219, epoka V, wymaga U8): oddziały atakującego maszerują i pracują (Podkop, drabiny, wysiadanie
## z Wieży oblężniczej) ×1,15 przy każdym manewrze. Załoga i oddział w ucieczce nic nie zyskują. Serwer (`*_drill.sql`) zna
## drzewko i koszt, test pgTAP `drill_test.sql`; tabelę kosztów pilnuje tests/test_research_tree_cost.gd.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270528100000_drill.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Donżon z jednym odcinkiem palisady (zwracana kratka) z lewej strony.
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var wall := grid.buildings[keep].position + Vector2i(-3, 0)
	grid.place(Rect2i(wall, Vector2i.ONE), K.PALISADE, 1)
	return [grid, keep, wall]


## Bitwa z oddziałami `attackers`; oddział 1 ma manewr `manoeuvre` na odcinek palisady, `attack` to badania atakującego.
func _battle(attackers: Array, manoeuvre: int, attack: Array[String], defense: Array[String] = []) -> Battle:
	var c := _castle()
	var b := Battle.create_squads(c[0], c[1], attackers, [[U.AXE_WARRIOR, 3]], SPAWN, 3)
	var p := AttackPlan.new()
	p.add(1, manoeuvre, c[2])
	b.set_plan(p)
	b.apply_research(SIDE.ATTACKER, _research(attack))
	b.apply_research(SIDE.DEFENDER, _research(defense))
	return b


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


## Droga jednostki w 100 tickach, w podjednostkach (z U9 krok zmienia się o 1 między tickami).
func _path(b: Battle, side: int) -> int:
	var f := _first(b, side)
	var sum := 0
	for i in 100:
		b.tick = i
		sum += b.step_of(f)
	return sum


## Droga z U9 w procentach drogi bez U9.
func _percent(unit: int, manoeuvre: int) -> int:
	return _path(_battle([[unit, 3]], manoeuvre, ["U9"]), SIDE.ATTACKER) * 100 \
			/ _path(_battle([[unit, 3]], manoeuvre, []), SIDE.ATTACKER)


func test_tech() -> bool:
	assert_eq(TechTree.tech_name("U9"), "Musztra", "nazwa")
	assert_eq(TechTree.branch("U9"), TechTree.Branch.UTILITY, "gałąź Użyteczne")
	assert_eq(TechTree.requires("U9"), ["U8"] as Array[String], "wymaga U8")
	assert_eq(_research(["U8"]).check("U9", 4), Research.Result.OK, "do zbadania w epoce V")
	assert_eq(_research(["U8"]).check("U9", 3), Research.Result.WRONG_AGE, "nie w epoce IV")
	assert_eq(_research([]).check("U9", 4), Research.Result.MISSING_REQUIREMENTS, "bez U8 nie")
	assert_true(not TechTree.is_key("U9") and not TechTree.is_leveled("U9"), "bez ★ i bez poziomów")
	assert_eq(ResearchConfig.tech_cost("U9")[3], 0, "bez złota")
	assert_true(TechTree.effect("U9").contains("15%"), "liczba w opisie")
	assert_true(Battle.battle_tech_codes().has("U9"), "U9 zmienia bitwę")
	return true


func test_every_manoeuvre_marches_faster() -> bool:
	for m: int in M.values():
		assert_eq(_percent(U.AXE_WARRIOR, m), 115, "manewr %s" % AttackPlan.MANOEUVRE_NAMES[m])
	assert_eq(_percent(U.PAVISIER, M.FRONTAL), 115, "wolna piechota zyskuje pełne 15%")
	assert_eq(_percent(U.RIDER, M.FLANK), 115, "konnica")
	assert_eq(_percent(U.WAGON, M.CONVOY), 115, "Wóz")
	return true


func test_garrison_and_routed_keep_speed() -> bool:
	var plain := _battle([[U.AXE_WARRIOR, 3]], M.FRONTAL, [])
	assert_eq(_path(_battle([[U.AXE_WARRIOR, 3]], M.FRONTAL, ["U9"], ["U9"]), SIDE.DEFENDER), _path(plain, SIDE.DEFENDER),
			"załoga bez zmian")
	assert_eq(_path(_battle([[U.AXE_WARRIOR, 3]], M.FRONTAL, [], ["U9"]), SIDE.ATTACKER), _path(plain, SIDE.ATTACKER),
			"U9 obrońcy nie przyspiesza ataku")
	var routed := _battle([[U.AXE_WARRIOR, 3]], M.FRONTAL, ["U9"])
	routed.morale[Battle._squad_key(SIDE.ATTACKER, 1)] = 0
	assert_true(routed.routed(_first(routed, SIDE.ATTACKER)), "oddział ucieka")
	assert_eq(_path(routed, SIDE.ATTACKER), _path(plain, SIDE.ATTACKER), "ucieczka zwykłym krokiem")
	return true


## Ticki kopania jednego kopiącego `unit` przy odcinku palisady do wyłomu.
func _dig_ticks(unit: int, attack: Array[String]) -> int:
	var b := _battle([[unit, 1]], M.MINE, attack)
	var wall: Vector2i = _castle()[2]
	for g in b.fighters:
		if g.side == SIDE.DEFENDER:
			g.hp = 0
	var f := _first(b, SIDE.ATTACKER)
	f.x = (wall.x - 1) * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = wall.y * BattleConfig.SUB + BattleConfig.SUB / 2
	var seg := b._structure_at(wall)
	var key := Battle._squad_key(SIDE.ATTACKER, 1)
	for i in BattleConfig.TICK_HZ * 70:
		b._act_order(f, b.order_of(1))
		b.tick += 1
		if seg.hp <= 0:
			assert_true(b._sq_done.has(key), "wyłom to wykonane zadanie")
			return i + 1
	return -1


func test_mining_is_faster() -> bool:
	assert_eq(_dig_ticks(U.MINER, []), 1800, "bez U9 Górnik kopie 60 s")
	assert_eq(_dig_ticks(U.MINER, ["U9"]), 1566, "z U9 52,2 s")
	assert_eq(_dig_ticks(U.SAPPER, []), 900, "bez U9 Saper kopie 30 s")
	assert_eq(_dig_ticks(U.SAPPER, ["U9"]), 783, "z U9 26,1 s")
	return true


func test_ladders_and_siege_tower_are_faster() -> bool:
	var plain := _battle([[U.AXE_WARRIOR, 1]], M.LADDERS, [])
	var drill := _battle([[U.AXE_WARRIOR, 1]], M.LADDERS, ["U9"])
	assert_eq(plain.climb_ticks(_first(plain, SIDE.ATTACKER)), 90, "drabina 3 s")
	assert_eq(drill.climb_ticks(_first(drill, SIDE.ATTACKER)), 78, "z U9 2,6 s")
	assert_eq(plain.unload_ticks(), 30, "wysiadanie z Wieży 1 s")
	assert_eq(drill.unload_ticks(), 26, "z U9 0,87 s")
	return true


func test_timers_stay() -> bool:
	var plain := _battle([[U.HOWITZER, 1]], M.BOMBARDMENT, [])
	var drill := _battle([[U.HOWITZER, 1]], M.BOMBARDMENT, ["U9"])
	assert_eq(drill.deploy_ticks(SIDE.ATTACKER), plain.deploy_ticks(SIDE.ATTACKER), "rozstawianie dział daje A20")
	assert_eq(drill.reload_of(_first(drill, SIDE.ATTACKER)), plain.reload_of(_first(plain, SIDE.ATTACKER)), "przeładowanie")
	return true


func test_deterministic() -> bool:
	var sums: Array[int] = []
	for codes: Array[String] in [["U9"] as Array[String], ["U9"] as Array[String], [] as Array[String]]:
		var b := _battle([[U.AXE_WARRIOR, 5], [U.RIDER, 3]], M.LADDERS, codes)
		b.run()
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed i badania: ta sama bitwa")
	assert_true(sums[0] != sums[2], "U9 zmienia przebieg")
	return true


func test_server_knows_u9() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains('"U9": [4, ["U8"]]'), "drzewko serwera: U9 w epoce V po U8")
	var cost := ResearchConfig.tech_cost("U9")
	assert_true(sql.contains('"U9": [%d, %d, %d, 0, %d]' % [cost[0], cost[1], cost[2], ResearchConfig.tech_time_ms("U9")]),
			"koszt i czas U9 na serwerze")
	return true
