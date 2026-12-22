extends TestCase
## Saper (#1261, ADR 0214): inżynier epoki V z Kuźni po A16. Kopie Podkop 2× szybciej niż Górnik (praca obu się sumuje),
## jako jedyny podkopie Bastion i rozbraja pułapki do 2 kratek od siebie, zanim ktoś w nie wejdzie. Podkop dalej wymaga
## A30. Ten sam seed daje tę samą bitwę, a serwer zna te same tabele (migracja `*_sapper.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const M := AttackPlan.Manoeuvre
const TK := TrapConfig.Kind
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270523100000_sapper.sql"
const PGTAP := "res://supabase/tests/database/sapper_test.sql"


func _research(codes: Array) -> Research:
	var r := Research.new()
	for code: String in codes:
		r.done[code] = true
	return r


## Donżon w pierścieniu muru poziomu 21 z Bastionem przed murem od południa.
func _battle(attackers: Array, defenders: Array = [], seed_value: int = 1261) -> Battle:
	var terrain := TerrainMap.generate(1337)
	terrain.tiles.fill(TerrainMap.Tile.GRASS)  # bez wody i ścieżek
	var grid := BuildGrid.new(terrain)
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 21)
	var ring := grid.buildings[keep].grow(4)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	grid.place(Rect2i(Vector2i(ring.position.x, ring.end.y), BuildingTypes.size_of(K.BASTION)), K.BASTION, 21)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


func _building(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Bitwa, w której każdy oddział z `attackers` ma Podkop pod budynkiem `kind` i stoi już przy nim od zewnątrz.
func _mining(attackers: Array, kind: int) -> Battle:
	var b := _battle(attackers)
	var goal := _building(b, kind)
	var p := AttackPlan.new()
	for i in attackers.size():
		p.add(i + 1, M.MINE, goal.rect.position)
	b.set_plan(p)
	b._ensure_inside()
	var cells: Array[Vector2i] = []
	for c in b._ring(goal.rect):
		if b._free_ground(c) and b._inside[c.y * b._terrain.size + c.x] == 0:
			cells.append(c)
	assert_true(cells.size() >= b.fighters.size(), "miejsce przy celu")
	for i in b.fighters.size():
		_put(b.fighters[i], cells[i])
	return b


## Po ilu tickach pada budynek `s`, najwyżej `limit`.
func _fall_tick(b: Battle, s: Battle.Structure, limit: int) -> int:
	for i in limit:
		b.step()
		if s.hp <= 0:
			return i + 1
	return -1


func _trap(kind: int, cell: Vector2i) -> Array[DefensePlan.Trap]:
	var t := DefensePlan.Trap.new()
	t.kind = kind
	t.cell = cell
	return [t] as Array[DefensePlan.Trap]


# --- Dane -----------------------------------------------------------------------------------------------

func test_stats_and_costs() -> bool:
	var u := U.SAPPER
	assert_eq(u, 58, "rodzaj 58, jak na serwerze")
	assert_eq(UnitTypes.unit_name(u), "Saper", "nazwa")
	assert_eq([UnitTypes.unit_class(u), UnitTypes.age(u), UnitTypes.building(u), UnitTypes.required_tech(u)],
			[UnitTypes.ENGINEERING, 4, K.FORGE, "A16"], "inżynieria, epoka V, Kuźnia, A16")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [70, 10, 1, 2], "statystyki")
	assert_eq(UnitTypes.resource_cost(u), {R.FOOD: 20}, "żywność")
	assert_eq(UnitTypes.goods_cost(u), {G.IRON: 5}, "żelazo")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u], SiegeUpkeep.rate(u)], [2, 5, 45, 0],
			"utrzymanie, udźwig, szkolenie, bez złota")
	assert_eq(RecruitmentConfig.men_per_unit(u), 2, "ludzie jak Górnik")
	assert_true(UnitTypes.in_defense(u) and Strength.defense_power(u) > 0, "w obronie walczy")
	assert_true(BattleConfig.MANTLET_UNITS.has(u), "Kot go osłania")
	assert_true(not BattleConfig.HUNT_TARGETS.has(u) and not BattleConfig.SNIPER_PRIORITY_MACHINES.has(u), "człowiek, nie machina")
	assert_eq([UnitTypes.predecessor(u), UnitTypes.successor(u)], [-1, -1], "nie jest ewolucją Górnika")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[u]) <= 60, "krótka nazwa na kafelku")
	for other in UnitTypes.count():
		assert_true(other == u or PixelIcons.UNITS[u] != PixelIcons.UNITS[other], "własna ikona")
	assert_true(not TechTree.effect("A16").contains("wkrótce"), "A16 ma już efekt")
	return true


func test_recruit_needs_age_tech_and_iron() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(grid.keep_spot(64).position, K.MANOR, 16)
	var forge := grid.place(grid.spot_near(Vector2i(8, 8), K.FORGE, 40), K.FORGE, 16)
	var rec := Recruitment.new()
	var a16 := _research(["A16"])
	assert_eq(rec.availability(U.SAPPER, grid, a16, 3), Recruitment.Result.WRONG_AGE, "w epoce IV nie")
	assert_eq(rec.availability(U.SAPPER, grid, _research(["A30"]), 4), Recruitment.Result.NEEDS_TECH, "bez A16 nie")
	assert_eq(rec.availability(U.SAPPER, grid, a16, 4), Recruitment.Result.OK, "w epoce V po A16")
	assert_true(RecruitPanel.units_for(K.FORGE).has(U.SAPPER), "na liście Kuźni")
	var e := Economy.new(T0)
	e.amounts[R.FOOD] = 1000
	var goods := Goods.new(T0)
	goods.amounts[G.IRON] = 4
	assert_eq(rec.start(U.SAPPER, forge, Recruitment.NEW_SQUAD, grid, e, goods, a16, 4, T0), Recruitment.Result.NO_GOODS, "za mało żelaza")
	goods.amounts[G.IRON] = 5
	assert_eq(rec.start(U.SAPPER, forge, Recruitment.NEW_SQUAD, grid, e, goods, a16, 4, T0), Recruitment.Result.OK, "5 żelaza")
	return true


## Podkop dalej wymaga A30, także dla Sapera.
func test_mining_needs_a30() -> bool:
	assert_true(AttackPlan.unit_can(M.MINE, U.SAPPER) and AttackPanel.pick_list(U.SAPPER).has(M.MINE), "Saper umie Podkop")
	var p := AttackPlan.new()
	p.add(1, M.MINE, Vector2i(5, 5))
	var units: Array[int] = [U.SAPPER]
	assert_true(p.problem(1, 4, _research(["A16"]), units).contains("A30"), "samo A16 nie wystarcza")
	assert_eq(p.problem(1, 4, _research(["A16", "A30"]), units), "", "z A30 dobrze")
	return true


# --- Podkop ---------------------------------------------------------------------------------------------

func test_sapper_digs_twice_as_fast() -> bool:
	var hz := BattleConfig.TICK_HZ
	for row: Array in [[[[U.SAPPER, 1]], 30], [[[U.MINER, 1]], 60], [[[U.SAPPER, 1], [U.MINER, 1]], 20]]:
		var b := _mining(row[0] as Array, K.PALISADE)
		assert_eq(_fall_tick(b, _building(b, K.PALISADE), 61 * hz), int(row[1]) * hz, "%s: mur po %d s" % [row[0], row[1]])
	return true


func test_only_sapper_undermines_bastion() -> bool:
	var hz := BattleConfig.TICK_HZ
	var b := _mining([[U.SAPPER, 3]], K.BASTION)
	var bastion := _building(b, K.BASTION)
	# Bastion strzela do kopiących, więc liczymy kopanie bez strat
	for f in b.fighters:
		f.hp = 1_000_000
	assert_eq(_fall_tick(b, bastion, 21 * hz), 20 * hz, "3 Saperów: Bastion po 20 s, czyli 60 sapero-sekund")
	assert_true(b._sq_done.has(Battle._squad_key(SIDE.ATTACKER, 1)), "zadanie wykonane")
	var miners := _mining([[U.MINER, 3]], K.BASTION)
	for f in miners.fighters:
		f.hp = 1_000_000
	for i in hz:
		miners.step()
	assert_true(miners.mine_work.is_empty(), "Górnik pod Bastionem nie kopie")
	return true


## Donżon (tak samo brama i inne baszty) nie jest celem Podkopu.
func test_other_buildings_cannot_be_mined() -> bool:
	for kind: int in [K.GATE, K.TOWER, K.ROUND_TOWER, K.KEEP, K.RAVELIN]:
		assert_true(not Battle._minable(U.SAPPER, kind), "%s: nie" % BuildingTypes.NAMES[kind])
	assert_true(Battle._minable(U.SAPPER, K.PALISADE) and Battle._minable(U.SAPPER, K.BASTION), "mur i Bastion tak")
	assert_true(Battle._minable(U.MINER, K.PALISADE) and not Battle._minable(U.MINER, K.BASTION), "Górnik tylko mur")
	return true


# --- Pułapki --------------------------------------------------------------------------------------------

func test_sapper_disarms_every_trap_nearby() -> bool:
	var at := Vector2i(10, 50)
	for kind in TrapConfig.count():
		var b := _battle([[U.SAPPER, 1], [U.AXE_WARRIOR, 1]])
		b.arm_traps(_trap(kind, at))
		_put(b.fighters[0], at + Vector2i(2, 0))
		_put(b.fighters[1], at)
		var hp := b.fighters[1].hp
		b._traps_act()
		assert_true(b.traps[0].fired, "%s: rozbrojona" % TrapConfig.NAMES[kind])
		assert_eq([b.fighters[1].hp, b.fighters[1].stun, b.fighters[1].fire], [hp, 0, 0], "%s: nikogo nie rani" % TrapConfig.NAMES[kind])
		assert_true(not b._in_caltrops(at) and not b._fire_arrows_near(at), "%s: nie działa" % TrapConfig.NAMES[kind])
	return true


func test_trap_works_beyond_reach_and_without_living_sapper() -> bool:
	var at := Vector2i(10, 50)
	for dead: bool in [false, true]:
		var b := _battle([[U.SAPPER, 1], [U.AXE_WARRIOR, 1]])
		b.arm_traps(_trap(TK.PIT, at))
		_put(b.fighters[0], at + Vector2i(1 if dead else 3, 0))
		_put(b.fighters[1], at)
		if dead:
			b.fighters[0].hp = 0
		var hp := b.fighters[1].hp
		b._traps_act()
		assert_true(b.fighters[1].hp < hp, "Wilczy dół działa (martwy Saper: %s)" % dead)
	# Górnik i Saper obrońcy pułapek nie rozbrajają
	var other := _battle([[U.MINER, 1], [U.AXE_WARRIOR, 1]], [[U.SAPPER, 1]])
	other.arm_traps(_trap(TK.PIT, at))
	for f in other.fighters:
		_put(f, at + Vector2i(1, 0))
	other._disarm_traps()
	assert_true(not other.traps[0].fired, "tylko Saper atakującego")
	return true


## Działająca Kolczatka i rozpalony kosz przestają działać, gdy podejdzie Saper.
func test_sapper_ends_active_trap() -> bool:
	var at := Vector2i(10, 50)
	for kind: int in [TK.CALTROPS, TK.FIRE_ARROWS]:
		var b := _battle([[U.SAPPER, 1], [U.AXE_WARRIOR, 1]])
		b.arm_traps(_trap(kind, at))
		_put(b.fighters[0], at + Vector2i(4, 0))
		_put(b.fighters[1], at)
		b._traps_act()
		assert_true(b._in_caltrops(at) or b._fire_arrows_near(at), "%s działa" % TrapConfig.NAMES[kind])
		_put(b.fighters[0], at + Vector2i(2, 0))
		b._traps_act()
		assert_true(not b._in_caltrops(at) and not b._fire_arrows_near(at), "%s: koniec" % TrapConfig.NAMES[kind])
	return true


# --- Determinizm ----------------------------------------------------------------------------------------

func test_same_seed_same_battle() -> bool:
	var sums: Array = []
	for seed_value: int in [5, 5, 6]:
		var b := _battle([[U.SAPPER, 4], [U.MUSKETEER, 5]], [[U.ARCHER, 4], [U.SAPPER, 2]], seed_value)
		var goal := _building(b, K.BASTION).rect.position
		var p := AttackPlan.new()
		p.add(1, M.MINE, goal)
		b.set_plan(p)
		b.arm_traps(_trap(TK.CALTROPS, goal + Vector2i(1, 3)))
		var winner := b.run(BattleConfig.TICK_HZ * 120)
		sums.append([winner, b.tick, b.checksum(), str(b.mine_work)])
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama bitwa")
	assert_true(sums[0] != sums[2], "inny seed, inna bitwa")
	assert_true(str(sums[0][3]) != "{}", "Saperzy sami dochodzą pod Bastion i kopią")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.SAPPER_SIM_VERSION, 2900, "wydanie 0.29.0")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("UNIT_COUNT = %d" % UnitTypes.count()) and sql.contains("as $$ select 59 $$"), "59 rodzajów")
	assert_true(sql.contains("[4, \"A16\", %d]]" % K.FORGE), "reguła: epoka V, A16, Kuźnia")
	assert_true(sql.contains("between 0 and %d" % U.SAPPER), "siła obrony zna Sapera")
	assert_true(sql.contains("= %d) then" % U.SAPPER) and sql.contains("sim_version < %d" % BattleConfig.SAPPER_SIM_VERSION),
			"bramka wersji symulacji")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	for code: String in ["unsupported_version", "unit_locked", "unit_age", "unit_no_goods"]:
		assert_true(test.contains(code), "pgTAP: %s" % code)
	return true
