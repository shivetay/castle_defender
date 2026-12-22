extends TestCase
## Perki epoki V (#1265, ADR 0223): Saper przyspiesza Podkop i Kontrminy, Taktyk wzmacnia oddziały ruszające po warunku.
## Katalog serwera pilnuje test_generals.gd (test_generals_catalog_matches_server).

const G := Generals.Kind
const P := Generals.Perk
const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const START := AttackPlan.Start
const HZ := BattleConfig.TICK_HZ
const SPAWN := Vector2i(32, 60)


func _general(kind: int, perk: int, perk2: int = P.NONE) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	g.level = Generals.MAX_LEVEL
	g.perk = perk
	g.perk2 = perk2
	return g


## Donżon i dwa oddziały ataku: 1. rusza od razu, 2. z warunkiem `start` i `value`.
func _battle(start: int, value: int, general: Generals.General = null, side: int = SIDE.ATTACKER) -> Battle:
	var terrain := TerrainMap.generate(1337)
	terrain.tiles.fill(TerrainMap.Tile.GRASS)
	var grid := BuildGrid.new(terrain)
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var b := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 3], [U.ARCHER, 3]], [[U.AXE_WARRIOR, 2]], SPAWN, 1265)
	if general != null:
		b.set_general(side, general)
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	p.add(2, AttackPlan.Manoeuvre.FRONTAL)
	p.orders[1].start = start
	p.orders[1].start_value = value
	b.set_plan(p)
	return b


func _of(b: Battle, squad: int, side: int = SIDE.ATTACKER) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			return f
	return null


func test_perks_open_in_age_v() -> bool:
	for k in Generals.count():
		var siege: bool = Generals.KIND_THEME[k] in [Generals.PerkTheme.SIEGE, Generals.PerkTheme.DEFENSE]
		var perk := P.SAPPER if siege else P.TACTICIAN
		assert_true(not Generals.perks_for(k, 3).has(perk), "rodzaj %d: w epoce IV jeszcze nie" % k)
		assert_true(Generals.perks_for(k, 4).has(perk), "rodzaj %d: od epoki V" % k)
		assert_true(not Generals.fits(k, P.TACTICIAN if siege else P.SAPPER), "rodzaj %d: tylko jeden z nich" % k)
	return true


func test_sapper_speeds_up_both_sides() -> bool:
	for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		for row: Array in [[G.RAM_MASTER, P.STURDY_ENGINES, P.NONE, 200], [G.RAM_MASTER, P.SAPPER, P.NONE, 250],
				[G.RAM_MASTER, P.STURDY_ENGINES, P.SAPPER, 250],
				[G.FORT_ENGINEER, P.SAPPER, P.NONE, 324 if side == SIDE.ATTACKER else 500]]:
			var b := _battle(START.NOW, 0, _general(int(row[0]), int(row[1]), int(row[2])), side)
			var f := _of(b, 1, side)
			f.unit = U.MINER
			var sum := 0
			for i in 200:
				b.tick = i
				sum += b._mine_step(f)
			assert_eq(sum, int(row[3]), "strona %d, %s" % [side, row])
	return true


func test_tactician_window() -> bool:
	var b := _battle(START.AFTER_SECONDS, 10, _general(G.CHIEF, P.TACTICIAN))
	var waiting := _of(b, 2)
	assert_eq(b._tactician_percent(waiting), 100, "przed ruszeniem bez premii")
	assert_eq(b._tactician_percent(_of(b, 1)), 100, "oddział bez warunku nigdy")
	assert_eq(b._tactician_percent(_of(b, 1, SIDE.DEFENDER)), 100, "obrońca nigdy")
	assert_true(b._sq_first_hit.is_empty(), "nic nie zaczyna odliczania")
	b._sq_started[Battle._squad_key(SIDE.ATTACKER, 2)] = true
	b.tick = 40 * HZ
	assert_eq(b._tactician_percent(waiting), Generals.TACTICIAN_PERCENT, "długi marsz nie zjada premii")
	b.tick = (40 + Generals.TACTICIAN_S) * HZ - 1
	assert_eq(b._tactician_percent(waiting), Generals.TACTICIAN_PERCENT, "do końca 15 s")
	b.tick += 1
	assert_eq(b._tactician_percent(waiting), 100, "potem nie")
	return true


func test_tactician_needs_a_real_condition() -> bool:
	for row: Array in [[START.AFTER_SQUAD, 1, 110], [START.AFTER_SECONDS, 5, 110], [START.AFTER_SECONDS, 0, 100], [START.NOW, 0, 100]]:
		var b := _battle(int(row[0]), int(row[1]), _general(G.CHIEF, P.HARDENED, P.TACTICIAN))
		b._sq_started[Battle._squad_key(SIDE.ATTACKER, 2)] = true
		assert_eq(b._tactician_percent(_of(b, 2)), int(row[2]), "start %s" % [row])
	var plain := _battle(START.AFTER_SECONDS, 5, _general(G.CHIEF, P.HARDENED))
	plain._sq_started[Battle._squad_key(SIDE.ATTACKER, 2)] = true
	assert_eq(plain._tactician_percent(_of(plain, 2)), 100, "bez perka nic")
	return true


## Premia trafia do obrażeń, a ten sam seed daje ten sam przebieg.
func test_tactician_changes_the_battle_deterministically() -> bool:
	var sums: Array[int] = []
	for perk: int in [P.TACTICIAN, P.TACTICIAN, P.INSPIRED]:
		var b := _battle(START.AFTER_SECONDS, 5, _general(G.HUNTSMAN, P.FAST_MARCH, perk))
		b.run()
		sums.append(b.checksum())
		assert_eq(b._sq_first_hit.size(), 1 if perk == P.TACTICIAN else 0, "odliczanie tylko oddziału z warunkiem")
	assert_eq(sums[0], sums[1], "ten sam przebieg")
	assert_true(sums[0] != sums[2], "premia zmienia bitwę")
	var x := _battle(START.AFTER_SECONDS, 5, _general(G.CHIEF, P.TACTICIAN))
	var y := _battle(START.AFTER_SECONDS, 5, _general(G.CHIEF, P.HARDENED))
	for b: Battle in [x, y]:
		b._sq_started[Battle._squad_key(SIDE.ATTACKER, 2)] = true
	assert_eq(x._strike(_of(x, 2), 1000, 100) * 100, y._strike(_of(y, 2), 1000, 100) * Generals.TACTICIAN_PERCENT, "+10% z tego samego rzutu")
	return true
