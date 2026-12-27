extends TestCase
## Karczma (#525, ADR 0242): załoga, której morale spadnie poniżej progu, walczy jeszcze 5 s + 1 s za poziom (najwyżej
## 15 s), raz na oddział w bitwie, a potem ucieka. Budynek epoki I bez technologii, jeden na zamek. Serwer zna ten sam
## koszt, czas i limit (migracja `*_tavern.sql`).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := EconomyConfig.Res
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const T0 := 1_000_000
const HZ := BattleConfig.TICK_HZ
const MIGRATION := "res://supabase/migrations/20270629100000_tavern.sql"


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


func _castle(manor_level: int = 5) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, manor_level)
	grid.place(grid.keep_spot(64), K.KEEP, 1)
	return grid


func _cell(grid: BuildGrid) -> Vector2i:
	return grid.spot_near(DefensePlan.keep_center(grid), K.TAVERN, 20).position


## Bitwa o zamek z Karczmą na poziomie `level` (0: plac budowy, -1: bez Karczmy).
func _battle(level: int, codes: Array[String] = [], attackers: int = 2) -> Battle:
	var grid := _castle()
	if level >= 0:
		grid.place(Rect2i(_cell(grid), BuildingTypes.size_of(K.TAVERN)), K.TAVERN, level)
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	var b := Battle.for_castle_squads(grid, [[U.AXE_WARRIOR, attackers]], [[U.SHIELDBEARER, 4]], SPAWN, 7, r)
	b.apply_research(SIDE.DEFENDER, r)
	return b


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


func _break(b: Battle, side: int) -> void:
	b.add_squad_morale(side, 1, -BattleConfig.MORALE_MAX)


func test_courage_seconds() -> bool:
	var want := {-1: 0, 0: 0, 1: 6, 5: 10, 10: 15, 11: 15, 30: 15}
	for level: int in want:
		assert_eq(_battle(level).courage_ticks, int(want[level]) * HZ, "poziom %d: %d s" % [level, want[level]])
	return true


## Oddział z morale poniżej progu walczy 6 s (Karczma I.1), a potem od razu ucieka.
func test_courage_delays_the_rout() -> bool:
	var b := _battle(1)
	var f := _first(b, SIDE.DEFENDER)
	b.tick = 100
	_break(b, SIDE.DEFENDER)
	assert_eq(b.squad_morale(SIDE.DEFENDER, 1), 0, "morale bez zmian")
	assert_true(not b.routed(f), "jeszcze walczy")
	assert_true(bool(b.squads_view(SIDE.DEFENDER)[0]["courage"]), "widok zna odwagę")
	b.tick = 100 + 6 * HZ - 1
	assert_true(not b.routed(f), "do końca 6. sekundy")
	b.tick = 100 + 6 * HZ
	assert_true(b.routed(f), "po 6 s ucieka")
	assert_true(not bool(b.squads_view(SIDE.DEFENDER)[0]["courage"]), "odwaga minęła")
	var plain := _battle(-1)
	_break(plain, SIDE.DEFENDER)
	assert_true(plain.routed(_first(plain, SIDE.DEFENDER)), "bez Karczmy ucieka od razu")
	return true


## Odwaga działa raz: po powrocie morale drugie załamanie to już ucieczka.
func test_courage_once_per_squad() -> bool:
	var b := _battle(10)
	var f := _first(b, SIDE.DEFENDER)
	_break(b, SIDE.DEFENDER)
	b.tick = 15 * HZ
	assert_true(b.routed(f), "pierwsza odwaga minęła")
	b.add_squad_morale(SIDE.DEFENDER, 1, 50)
	assert_true(not b.routed(f), "morale wróciło")
	_break(b, SIDE.DEFENDER)
	assert_true(b.routed(f), "drugi raz bez odwagi")
	return true


func test_attackers_get_no_courage() -> bool:
	var b := _battle(10)
	_break(b, SIDE.ATTACKER)
	assert_true(b.routed(_first(b, SIDE.ATTACKER)), "atakujący ucieka od razu")
	return true


## Kodeks rycerski (U5) trzyma pierwszy; odwaga zaczyna się dopiero, gdy puści (3 z 4 poległych).
func test_courage_after_the_code() -> bool:
	var b := _battle(1, ["U5"])
	var men: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == SIDE.DEFENDER:
			men.append(f)
	_break(b, SIDE.DEFENDER)
	b.tick = 60 * HZ
	b._hurt(men[0], 100000)
	b._hurt(men[1], 100000)
	assert_true(not b.routed(men[3]), "Kodeks trzyma")
	b._hurt(men[2], 100000)
	assert_true(not b.routed(men[3]), "Kodeks puścił, odwaga dopiero się zaczyna")
	b.tick = 66 * HZ
	assert_true(b.routed(men[3]), "6 s po Kodeksie ucieka")
	return true


func test_deterministic() -> bool:
	var sums: Array[int] = []
	for level: int in [5, 5, -1]:
		var b := _battle(level, [], 12)
		b.add_side_morale(SIDE.DEFENDER, -35)
		b.run(HZ * 60)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ten sam przebieg")
	assert_true(sums[0] != sums[2], "Karczma zmienia przebieg")
	return true


func test_building() -> bool:
	var k := K.TAVERN
	assert_eq(k, 70, "rodzaj 70, na końcu (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.name_of(k), "Karczma", "nazwa")
	assert_eq(BuildingTypes.size_of(k), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(k), BuildingTypes.Category.MILITARY, "zakładka Wojsko")
	assert_true(BuildingTypes.BUILD_BAR.has(k), "na pasku budowy")
	assert_true(BuildingTypes.has_levels(k) and BuildingTypes.is_wooden(k), "ma poziomy, z drewna")
	assert_eq(BuildConfig.start_level(k), 1, "od poziomu 1")
	assert_true(BuildConfig.is_unlocked(k, Research.new()), "bez technologii")
	assert_eq(BuildConfig.cost(k, 1), [80, 20, 40, 0] as Array[int], "koszt poziomu 1")
	assert_eq(BuildConfig.cost(k, 6), [680, 170, 340, 0] as Array[int], "koszt II.1: ×8,5")
	assert_eq(BuildConfig.time_ms(k, 1), 45_000, "45 s")
	return true


func test_one_per_castle() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := _castle(1)
	assert_eq(q.order_build(grid, e, _cell(grid), K.TAVERN, T0, Research.new()), BuildQueue.Result.OK, "pierwsza")
	assert_eq(q.order_build(grid, e, _cell(grid), K.TAVERN, T0, Research.new()), BuildQueue.Result.ONE_PER_CASTLE, "druga nie")
	return true


func test_art_levels_and_ages() -> bool:
	var seen := {}
	for level in range(1, 6):
		var data := BuildingArt.make_image(K.TAVERN, level, BuildingTypes.State.INTACT).get_data()
		assert_eq(data, BuildingArt.make_image(K.TAVERN, level, BuildingTypes.State.INTACT).get_data(), "deterministyczny")
		seen[data] = true
	assert_eq(seen.size(), 5, "każdy poziom inny")
	for age in range(1, 6):
		var img := BuildingArt.make_image(K.TAVERN, Ages.total_level(age, 5), BuildingTypes.State.INTACT)
		assert_eq(img.get_size(), Vector2i(16, 16), "epoka %d: 16×16" % (age + 1))
	return true


func test_server_knows_tavern() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("\"%d\": %s}" % [K.TAVERN, str(BuildConfig.BASE_COST[K.TAVERN])]), "koszt")
	assert_true(sql.contains("where b.kind = %d) > 1 then" % K.TAVERN), "druga Karczma to `bad_building`")
	return true
