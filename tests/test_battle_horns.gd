extends TestCase
## U4 Rogi bojowe (#1250, ADR 0215, epoka II, wymaga U1): załoga rusza się 20% szybciej, gdy wykonuje Rezerwę, Wypad
## konnicy, Na machiny, Odwrót do donżonu i Gaszenie pożarów. Serwer (`*_battle_horns.sql`) zna drzewko i koszt, test
## pgTAP `battle_horns_test.sql`; tabelę kosztów pilnuje tests/test_research_tree_cost.gd.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const T := DefensePlan.Task
const SIDE := Battle.Side
const MIGRATION := "res://supabase/migrations/20270526110000_battle_horns.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Bitwa: jeden oddział załogi `unit` z zadaniem `task` przy donżonie na toporników; `defense` i `attack` to badania stron.
func _battle(task: int, unit: int, defense: Array[String], attack: Array[String] = []) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 11)
	grid.place(grid.keep_spot(64), K.KEEP, 11)
	var o := DefensePlan.Order.new()
	o.task = task
	o.post = DefensePlan.keep_center(grid) + Vector2i(5, 0)
	var b := Battle.for_castle_squads(grid, [[U.AXE_WARRIOR, 10]], [[unit, 10]], BotCastle.edge_road(grid.terrain), 4, null,
			[o] as Array[DefensePlan.Order])
	# zadanie wprost: plan obrony zamienia zadania bez bramy albo Studni na Obronę odcinka
	for squad: int in b.defence:
		b.defence[squad].task = task
	b.apply_research(SIDE.DEFENDER, _research(defense))
	b.apply_research(SIDE.ATTACKER, _research(attack))
	return b


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


## Droga jednostki w 10 tickach, w podjednostkach (z U4 krok zmienia się o 1 między tickami).
func _ten_steps(b: Battle, f: Battle.Fighter) -> int:
	var sum := 0
	for i in 10:
		b.tick = i
		sum += b.step_of(f)
	return sum


## Droga załogi z U4 w procentach drogi bez U4.
func _percent(task: int, unit: int, walls_fallen: bool = false) -> int:
	var plain := _battle(task, unit, ["U1"])
	var horns := _battle(task, unit, ["U1", "U4"])
	plain._walls_fallen = walls_fallen
	horns._walls_fallen = walls_fallen
	return _ten_steps(horns, _first(horns, SIDE.DEFENDER)) * 100 / _ten_steps(plain, _first(plain, SIDE.DEFENDER))


func test_tech() -> bool:
	assert_eq(TechTree.tech_name("U4"), "Rogi bojowe", "nazwa")
	assert_eq(TechTree.branch("U4"), TechTree.Branch.UTILITY, "gałąź Użyteczne")
	assert_eq(TechTree.requires("U4"), ["U1"] as Array[String], "wymaga U1")
	assert_eq(_research(["U1"]).check("U4", 1), Research.Result.OK, "do zbadania w epoce II")
	assert_eq(_research(["U1"]).check("U4", 0), Research.Result.WRONG_AGE, "nie w epoce I")
	assert_eq(_research([]).check("U4", 1), Research.Result.MISSING_REQUIREMENTS, "bez U1 nie")
	assert_eq(ResearchConfig.tech_cost("U4"), [250, 185, 815, 0] as Array[int], "koszt jak U3, bez złota")
	assert_eq(ResearchConfig.tech_time_ms("U4"), 2790 * 1000, "46,5 minuty")
	assert_true(TechTree.effect("U4").contains("20%"), "liczba w opisie")
	assert_true(Battle.battle_tech_codes().has("U4"), "U4 zmienia bitwę")
	return true


func test_tasks_run_faster() -> bool:
	assert_eq(_percent(T.RESERVE, U.AXE_WARRIOR), 120, "Rezerwa")
	assert_eq(_percent(T.RESERVE, U.PAVISIER), 120, "wolna piechota też zyskuje pełne 20%")
	assert_eq(_percent(T.SORTIE, U.RIDER), 120, "Wypad konnicy")
	assert_eq(_percent(T.HUNT, U.RIDER), 120, "Na machiny")
	assert_eq(_percent(T.RETREAT, U.AXE_WARRIOR, true), 120, "Odwrót po upadku murów")
	return true


func test_other_tasks_keep_speed() -> bool:
	for task: int in [T.HOLD, T.PATROL, T.KEEP, T.WALL]:
		assert_eq(_percent(task, U.AXE_WARRIOR), 100, "zadanie %d bez zmian" % task)
	assert_eq(_percent(T.FIELD, U.RIDER), 100, "Przed murami bez zmian")
	assert_eq(_percent(T.RETREAT, U.AXE_WARRIOR), 100, "Odwrót przed upadkiem murów: oddział jeszcze trzyma posterunek")
	return true


## Gaszenie: szybciej dopiero wtedy, gdy przy Studni coś się pali.
func test_firefight_only_with_fire() -> bool:
	assert_eq(_percent(T.FIREFIGHT, U.AXE_WARRIOR), 100, "bez pożaru zwykły krok")
	var b := _battle(T.FIREFIGHT, U.AXE_WARRIOR, ["U1", "U4"])
	var f := _first(b, SIDE.DEFENDER)
	var before := _ten_steps(b, f)
	var hut: Battle.Structure = null
	for id: int in b.structures:
		if b.structures[id].kind == K.MANOR:
			hut = b.structures[id]
	hut.burning = 100
	b._fire_well[f.squad] = hut.id
	assert_eq(_ten_steps(b, f) * 100 / before, 120, "przy pożarze szybciej")
	return true


func test_attacker_gets_nothing() -> bool:
	var plain := _battle(T.RESERVE, U.AXE_WARRIOR, [])
	var horns := _battle(T.RESERVE, U.AXE_WARRIOR, [], ["U1", "U4"])
	assert_eq(horns.step_of(_first(horns, SIDE.ATTACKER)), plain.step_of(_first(plain, SIDE.ATTACKER)), "atak bez zmian")
	assert_eq(horns.step_of(_first(horns, SIDE.DEFENDER)), plain.step_of(_first(plain, SIDE.DEFENDER)),
			"U4 atakującego nie przyspiesza załogi")
	return true


func test_deterministic() -> bool:
	var a := _battle(T.RESERVE, U.AXE_WARRIOR, ["U1", "U4"])
	var b := _battle(T.RESERVE, U.AXE_WARRIOR, ["U1", "U4"])
	a.run()
	b.run()
	assert_eq(a.checksum(), b.checksum(), "ten sam seed i badania: ta sama bitwa")
	return true


func test_server_knows_u4() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains('"U4": [1, ["U1"]]'), "drzewko serwera: U4 w epoce II po U1")
	assert_true(sql.contains('"U4": [250, 185, 815, 0, 2790000]'), "koszt i czas U4 na serwerze")
	return true
