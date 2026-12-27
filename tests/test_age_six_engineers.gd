extends TestCase
## Inżynieria epoki VI (#1090, ADR 0235): Minier po A33 zakłada minę pod Kazamatą, Bastionem albo murem i ginie w wybuchu,
## a Pontonier po A34 to pomocnik, który stawia na Fosie zalewowej most, także dla machin. Ten sam seed daje tę samą
## bitwę, a serwer zna te same tabele (migracja `*_powder_miner_pontoneer.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
## Rząd fosy wodnej w poprzek mapy, między startem a Dworem.
const MOAT_ROW := 50
const MIGRATION := "res://supabase/migrations/20270615100000_powder_miner_pontoneer.sql"
const PGTAP := "res://supabase/tests/database/powder_miner_pontoneer_test.sql"


func _research(codes: Array) -> Research:
	var r := Research.new()
	for code: String in codes:
		r.done[code] = true
	return r


## Bitwa z armią przy SPAWN; `buildings` to [rodzaj, kratka] poziomu 26, na równym, suchym terenie.
func _battle(army: Array, buildings: Array = [], defenders: Array = [], seed_value: int = 1090) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 26)
	for row: Array in buildings:
		var id := grid.place(Rect2i(row[1] as Vector2i, BuildingTypes.size_of(int(row[0]))), int(row[0]), 26)
		assert_true(id > 0, "%s stoi w układzie testu" % BuildingTypes.NAMES[int(row[0])])
	return Battle.create_squads(grid, objective, army, defenders, SPAWN, seed_value)


## Zalewa cały rząd mapy, jak Fosa zalewowa: machiny nie mają objazdu.
func _flood(b: Battle, row: int = MOAT_ROW) -> void:
	for x in 64:
		var c := Vector2i(x, row)
		b.water_moat[c] = 11
		b._ram_astar.set_point_solid(c, true)


func _of(b: Battle, squad: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == SIDE.ATTACKER and f.squad == squad:
			return f
	return null


func _structure(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _run(b: Battle, seconds: int) -> void:
	for i in seconds * BattleConfig.TICK_HZ:
		b.step()


## Miniera stawia przy budynku `s` i liczy ticki do wybuchu (najwyżej `limit`).
func _ticks_to_blast(b: Battle, s: Battle.Structure, limit: int = 400) -> int:
	var f := _of(b, 1)
	_put(f, b._charge_spot(f, s))
	for i in limit:
		b._default_act(f)
		if not f.alive():
			return i + 1
	return -1


# --- Dane -----------------------------------------------------------------------------------------------

func test_stats_costs_and_tech() -> bool:
	assert_eq([U.POWDER_MINER, U.PONTONEER], [63, 64], "rodzaje jak na serwerze")
	for u: int in [U.POWDER_MINER, U.PONTONEER]:
		assert_eq([UnitTypes.unit_class(u), UnitTypes.age(u), UnitTypes.building(u)], [UnitTypes.ENGINEERING, 5, K.HEADQUARTERS], "Sztab, epoka VI")
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.speed(u), UnitTypes.upkeep(u), RecruitmentConfig.TRAIN_TIME_S[u],
				SiegeUpkeep.rate(u)], [70, 0, 2, 2, 100, 0], "statystyki, bez złota")
		assert_true(not UnitTypes.in_defense(u) and UnitTypes.in_attack(u), "tylko atak")
		assert_eq([Strength.unit_power(u), Strength.defense_power(u)], [0, 0], "siła 0")
		assert_true(BattleConfig.MANTLET_UNITS.has(u) and not BattleConfig.HUNT_TARGETS.has(u), "Kot osłania, nie machina")
		assert_eq(DefensePlan.class_tasks(UnitTypes.unit_class(u), u).has(DefensePlan.Task.COUNTERMINE), false, "bez Kontrmin")
		for other in UnitTypes.count():
			assert_true(other == u or PixelIcons.UNITS[u] != PixelIcons.UNITS[other], "własna ikona")
	assert_eq([UnitTypes.resource_cost(U.POWDER_MINER), UnitTypes.goods_cost(U.POWDER_MINER, 5), UnitTypes.carry(U.POWDER_MINER)],
			[{R.FOOD: 20}, {G.IRON: 5, G.POWDER: 10}, 0], "koszt Miniera")
	assert_eq([UnitTypes.resource_cost(U.PONTONEER), UnitTypes.goods_cost(U.PONTONEER, 5), UnitTypes.carry(U.PONTONEER)],
			[{R.FOOD: 20, R.WOOD: 40}, {G.ROPE: 2}, 5], "koszt Pontoniera")
	assert_eq([UnitTypes.required_tech(U.POWDER_MINER), UnitTypes.required_tech(U.PONTONEER)], ["A33", "A34"], "badania")
	assert_eq([TechTree.requires("A33"), TechTree.requires("A34")], [["A32"], ["A16"]], "wymagania")
	for code: String in ["A33", "A34"]:
		assert_eq([TechTree.age(code), TechTree.branch(code), ResearchConfig.tech_cost(code)[R.GOLD]], [5, TechTree.Branch.ATTACK, 0], code)
	return true


func test_recruit_needs_age_tech_and_goods() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	grid.place_kind(grid.keep_spot(64).position, K.MANOR, 26)
	var staff := grid.place(grid.spot_near(Vector2i(8, 8), K.HEADQUARTERS, 40), K.HEADQUARTERS, 26)
	var rec := Recruitment.new()
	var done := _research(["A33", "A34"])
	var e := Economy.new(T0)
	e.amounts[R.FOOD] = 1000
	e.amounts[R.WOOD] = 1000
	for row: Array in [[U.POWDER_MINER, G.POWDER, 10], [U.PONTONEER, G.ROPE, 2]]:
		var unit: int = row[0]
		var good: int = row[1]
		assert_eq(rec.availability(unit, grid, done, 4), Recruitment.Result.WRONG_AGE, "w epoce V nie")
		assert_eq(rec.availability(unit, grid, _research([]), 5), Recruitment.Result.NEEDS_TECH, "bez badania nie")
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 5
		goods.amounts[good] = int(row[2]) - 1
		assert_eq(rec.start(unit, staff, Recruitment.NEW_SQUAD, grid, e, goods, done, 5, T0), Recruitment.Result.NO_GOODS, "za mało towaru")
		goods.amounts[good] = int(row[2])
		assert_eq(rec.start(unit, staff, Recruitment.NEW_SQUAD, grid, e, goods, done, 5, T0), Recruitment.Result.OK, "z towarem tak")
	return true


func test_manoeuvres_and_hosts() -> bool:
	var can: Array[int] = []
	for m in AttackPlan.MANOEUVRE_NAMES.size():
		if AttackPlan.unit_can(m, U.POWDER_MINER):
			can.append(m)
	assert_eq(can, [M.FRONTAL, M.MINE] as Array[int], "Szturm frontalny i Podkop")
	assert_true(AttackPlan.is_helper(U.PONTONEER) and not AttackPlan.is_helper(U.POWDER_MINER), "Pontonier to pomocnik, Minier nie")
	for host: int in [U.HALBERDIER, U.MUSKETEER, U.RIDER, U.RAM, U.SIEGE_TOWER, U.TWELVE_POUNDER, U.POWDER_MINER]:
		assert_true(AttackPlan.helper_fits(U.PONTONEER, host), "przy: %s" % UnitTypes.unit_name(host))
	assert_true(not AttackPlan.helper_fits(U.PONTONEER, U.WAGON) and not AttackPlan.helper_fits(U.PONTONEER, U.CARPENTER), "Wóz i pomocnik nie")
	return true


# --- Mina ------------------------------------------------------------------------------------------------

func test_mine_blasts_once_and_kills_miner() -> bool:
	var b := _battle([[U.POWDER_MINER, 2]], [[K.CASEMATE, Vector2i(37, 45)]])
	var s := _structure(b, K.CASEMATE)
	s.hp = 5000
	s.max_hp = 5000
	var key := Battle._squad_key(SIDE.ATTACKER, 1)
	var morale := b.squad_morale(SIDE.ATTACKER, 1)
	assert_eq(_ticks_to_blast(b, s), BattleConfig.POWDER_MINE_S * BattleConfig.TICK_HZ, "5 s")
	var lost := s.max_hp - s.hp
	assert_true(lost >= 1800 and lost <= 2200, "2000 ±10%%: %d" % lost)
	assert_eq(int(b._sq_dead.get(key, 0)), 1, "liczy się jak strata")
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), morale, "morale bez zmian")
	assert_true(b.fighters[1].alive(), "drugi żyje")
	return true


func test_only_walls_bastion_and_casemate() -> bool:
	for kind in BuildingTypes.NAMES.size():
		var mined := kind == K.CASEMATE or kind == K.BASTION or BuildingTypes.is_wall_line(kind)
		assert_eq(Battle.structure_damage(U.POWDER_MINER, kind), 2000 if mined else 0, BuildingTypes.NAMES[kind])
	for kind: int in [K.GATE, K.REDOUBT, K.LUNETTE, K.RAVELIN, K.TOWER]:
		assert_eq(Battle.structure_damage(U.POWDER_MINER, kind), 0, "wyłączony: %s" % BuildingTypes.NAMES[kind])
	return true


## Bez rozkazu najbliższa Kazamata albo Bastion, choć mur stoi bliżej; bez nich mur; bez muru nic.
func test_picks_nearest_target() -> bool:
	var wall := [K.RAMPART, Vector2i(37, 54)]
	var b := _battle([[U.POWDER_MINER, 1]], [wall, [K.BASTION, Vector2i(24, 45)], [K.CASEMATE, Vector2i(37, 46)]])
	var f := _of(b, 1)
	assert_eq(b.structures[b._nearest_mine_target(f)].kind, K.CASEMATE, "bliższa Kazamata")
	_structure(b, K.CASEMATE).hp = 0
	assert_eq(b.structures[b._nearest_mine_target(f)].kind, K.BASTION, "potem Bastion")
	b.countermined[_structure(b, K.BASTION).id] = true
	assert_eq(b.structures[b._nearest_mine_target(f)].kind, K.RAMPART, "bez nich mur")
	_structure(b, K.RAMPART).hp = 0
	assert_eq(b._nearest_mine_target(f), -1, "bez celu")
	b._default_act(f)
	assert_true(f.alive() and f.charge == -1, "bez celu stoi")
	return true


## Kazamata w zamkniętym kręgu murów jest niedostępna: Minier wysadza mur, a przez wyłom idzie następny.
func test_closed_walls_first() -> bool:
	var rows: Array = [[K.CASEMATE, Vector2i(38, 45)]]
	for x in range(36, 42):
		for y in range(43, 49):
			if x == 36 or x == 41 or y == 43 or y == 48:
				rows.append([K.RAMPART, Vector2i(x, y)])
	var b := _battle([[U.POWDER_MINER, 1]], rows)
	var f := _of(b, 1)
	var id := b._nearest_mine_target(f)
	assert_true(BuildingTypes.is_wall_line(b.structures[id].kind), "najpierw mur")
	var s := b._structure_at(Vector2i(38, 48))  # nie róg: przez róg się nie wchodzi
	s.hp = 1
	f.cooldown = 0
	b._strike_structure(f, s)
	assert_true(s.hp <= 0, "wyłom")
	assert_eq(b.structures[b._nearest_mine_target(f)].kind, K.CASEMATE, "przez wyłom do Kazamaty")
	return true


## Podkop wskazuje konkretny budynek, a po jego upadku Minier działa jak bez rozkazu.
func test_order_points_at_building() -> bool:
	var b := _battle([[U.POWDER_MINER, 1]], [[K.CASEMATE, Vector2i(37, 46)], [K.BASTION, Vector2i(24, 45)]])
	var p := AttackPlan.new()
	p.add(1, M.MINE, Vector2i(24, 45))
	b.set_plan(p)
	b.step()
	var f := _of(b, 1)
	assert_eq(b.structures[f.charge].kind, K.BASTION, "wskazany Bastion")
	f.hp = 10000  # Bastion i Kazamata strzelają
	_run(b, 90)
	var bastion := _structure(b, K.BASTION)
	assert_true(not f.alive() and bastion.hp < bastion.max_hp, "wybuch pod Bastionem")
	assert_eq(_structure(b, K.CASEMATE).hp, _structure(b, K.CASEMATE).max_hp, "Kazamata cała")
	return true


func test_walks_and_blasts_alone() -> bool:
	var b := _battle([[U.POWDER_MINER, 1]], [[K.CASEMATE, Vector2i(37, 45)]])
	_of(b, 1).hp = 10000  # Kazamata strzela
	_run(b, 60)
	var s := _structure(b, K.CASEMATE)
	assert_true(not _of(b, 1).alive() and s.hp < s.max_hp, "sam doszedł i wysadził")
	return true


func test_killed_earlier_blasts_nothing() -> bool:
	var b := _battle([[U.POWDER_MINER, 1]], [[K.CASEMATE, Vector2i(37, 45)]])
	var s := _structure(b, K.CASEMATE)
	var f := _of(b, 1)
	_put(f, b._charge_spot(f, s))
	for i in 60:
		b._default_act(f)
	assert_eq(f.fuse, 60, "zakłada")
	f.hp = 0
	_run(b, 6)
	assert_eq(s.hp, s.max_hp, "bez wybuchu")
	return true


func test_wet_powder_waits() -> bool:
	var b := _battle([[U.POWDER_MINER, 1]], [[K.CASEMATE, Vector2i(37, 45)]])
	var s := _structure(b, K.CASEMATE)
	var f := _of(b, 1)
	_put(f, b._charge_spot(f, s))
	f.wet = 30
	for i in BattleConfig.TICK_HZ * 10:
		b._default_act(f)
	assert_true(f.alive() and f.fuse == 0, "mokry proch: czeka")
	b.water_moat[f.cell()] = 11
	assert_true(not b._in_water(b._charge_spot(f, s)), "woli suchą kratkę")
	for i in BattleConfig.TICK_HZ * 10:
		b._default_act(f)
	assert_true(not b._in_water(f.cell()), "wyszedł z wody")
	f.wet = 0
	for i in BattleConfig.TICK_HZ * 6:
		b._default_act(f)
	assert_true(not f.alive() and s.hp < s.max_hp, "suchy proch: wybuch")
	return true


## Kontrminy (#1263) słyszą zakładaną minę: zniszczona rani Miniera, a budynku nie da się już zaminować.
func test_countermines_destroy_the_mine() -> bool:
	var b := _battle([[U.POWDER_MINER, 1]], [[K.CASEMATE, Vector2i(37, 45)]])
	var s := _structure(b, K.CASEMATE)
	var f := _of(b, 1)
	assert_true(not b._mines().has(s.id), "jeszcze cicho")
	_put(f, b._charge_spot(f, s))
	b._default_act(f)
	assert_true(b._mines().has(s.id), "słychać zakładanie")
	b._collapse_mine(s)
	assert_eq([UnitTypes.hp(U.POWDER_MINER) - f.hp, f.fuse, f.charge], [BattleConfig.COUNTERMINE_DAMAGE, 0, 0], "ranny, mina przepada")
	assert_true(b.countermined.has(s.id) and not b._mines().has(s.id), "miejsce zamknięte")
	b._default_act(f)
	assert_eq(f.charge, -1, "tego budynku już nie zaminuje")
	return true


## Cztery Górniki albo dwóch Saperów przy kopaniu zdąży przed miną (5 s), trzech Górników nie.
func test_countermine_race() -> bool:
	var need := BattleConfig.COUNTERMINE_S * BattleConfig.TICK_HZ
	var fuse := BattleConfig.POWDER_MINE_S * BattleConfig.TICK_HZ
	assert_true(4 * fuse >= need and 2 * BattleConfig.SAPPER_MINE_RATE * fuse >= need, "4 Górników albo 2 Saperów")
	assert_true(3 * fuse < need, "3 Górników za wolno")
	return true


# --- Most ------------------------------------------------------------------------------------------------

func test_people_do_not_wait() -> bool:
	var b := _battle([[U.HALBERDIER, 3], [U.PONTONEER, 1]])
	_flood(b)
	_run(b, 60)
	assert_eq(b.pontoons.size(), 1, "jedna kratka mostu")
	assert_true(b.bridges.is_empty() and b.pontoon_progress().is_empty(), "to nie kładka, budowa skończona")
	assert_true(_of(b, 1).cell().y < MOAT_ROW, "oddział poszedł dalej")
	return true


func test_build_time() -> bool:
	var b := _battle([[U.HALBERDIER, 1], [U.PONTONEER, 1]])
	_flood(b)
	var c := Vector2i(32, MOAT_ROW)
	for i in BattleConfig.PONTOON_BUILD_S * BattleConfig.TICK_HZ - 1:
		b.tick += 1
		b._build_pontoon(c)
		b._build_pontoon(c)
	assert_true(b.pontoons.is_empty() and b.pontoon_progress()[c] == 99, "przed 20 s mostu nie ma, drugi nie przyspiesza")
	b.tick += 1
	b._build_pontoon(c)
	assert_true(b.pontoons.has(c) and not b._ram_astar.is_point_solid(c), "po 20 s stoi, droga Tarana otwarta")
	return true


## Taran, Wieża i działo z Pontonierem czekają na brzegu i przejeżdżają po moście; Taran bez niego stoi za fosą.
func test_machines_cross_the_bridge() -> bool:
	for unit: int in [U.RAM, U.SIEGE_TOWER, U.TWELVE_POUNDER]:
		# piechota w drugim oddziale: sama Wieża oblężnicza bitwy nie prowadzi
		var b := _battle([[unit, 1], [U.PONTONEER, 1], [U.HALBERDIER, 1]], [[K.GATE, Vector2i(37, 45)]])
		_flood(b)
		var machine := _of(b, 1)
		var swam := false
		var bridge_at := -1
		for i in 120 * BattleConfig.TICK_HZ:
			b.step()
			_put(_of(b, 3), SPAWN)  # czeka z tyłu, żeby nie zajęła Dworu przed końcem budowy
			if bridge_at < 0 and not b.pontoons.is_empty():
				bridge_at = i
			swam = swam or b._in_water(machine.cell())
			if machine.cell().y < MOAT_ROW:
				break
		var label := UnitTypes.unit_name(unit)
		assert_true(not swam, "%s nie wjeżdża do wody" % label)
		if unit != U.TWELVE_POUNDER:  # działo ma zasięg i może strzelać zza fosy
			assert_true(bridge_at >= 0 and machine.cell().y < MOAT_ROW, "%s przejechał po moście" % label)
	var alone := _battle([[U.RAM, 1]], [[K.GATE, Vector2i(37, 45)]])
	_flood(alone)
	_run(alone, 60)
	assert_true(_of(alone, 1).cell().y > MOAT_ROW, "bez Pontoniera stoi za fosą")
	return true


## Gdy Pontonier padnie w trakcie budowy, Taran nie wjeżdża do wody.
func test_ram_stays_when_pontoneer_dies() -> bool:
	var b := _battle([[U.RAM, 1], [U.PONTONEER, 1]], [[K.GATE, Vector2i(37, 45)]])
	_flood(b)
	for i in 90 * BattleConfig.TICK_HZ:
		b.step()
		if not b._pontoon_work.is_empty():
			break
	assert_true(not b._pontoon_work.is_empty(), "zaczął budowę")
	_of(b, 2).hp = 0
	_run(b, 60)
	assert_true(b.pontoons.is_empty() and _of(b, 1).cell().y > MOAT_ROW, "Taran zostaje na brzegu")
	return true


func test_bridge_effects() -> bool:
	var c := Vector2i(32, MOAT_ROW)
	for unit: int in [U.MUSKETEER, U.RAM]:
		var moved: Array[int] = []
		for built: bool in [false, true]:
			var b := _battle([[unit, 1]])
			_flood(b)
			if built:
				b.pontoons[c] = true
			var f := _of(b, 1)
			_put(f, c)
			assert_eq(b._in_water(c), not built, "w wodzie tylko bez mostu")
			var y := f.y
			b._move_toward(f, f.x, f.y - 40 * BattleConfig.SUB)
			moved.append(y - f.y)
			assert_true((b.exposed_damage(f, 100) == 100) == built, "premia w wodzie znika na moście")
		assert_true(moved[1] > moved[0], "%s: most bez spowolnienia" % UnitTypes.unit_name(unit))
	return true


## Cieśla nie stawia kładki na moście, a Pontonier nie rusza suchej fosy.
func test_work_only_where_needed() -> bool:
	var b := _battle([[U.HALBERDIER, 1], [U.PONTONEER, 1]])
	var dry := Vector2i(30, 52)
	var wet := Vector2i(32, MOAT_ROW)
	b.moat[dry] = 1
	b.water_moat[wet] = 11
	assert_true(b._moat_open(U.PONTONEER, wet) and not b._moat_open(U.PONTONEER, dry), "tylko fosa wodna")
	b.pontoons[wet] = true
	for unit: int in [U.PONTONEER, U.CARPENTER, U.DIGGER]:
		assert_true(not b._moat_open(unit, wet), "na moście nie ma pracy")
	return true


# --- Determinizm i serwer -------------------------------------------------------------------------------

func test_same_seed_same_battle() -> bool:
	var sums: Array = []
	for seed_value: int in [5, 5, 6]:
		var b := _battle([[U.POWDER_MINER, 4], [U.RAM, 1], [U.PONTONEER, 1], [U.MUSKETEER, 6]],
				[[K.CASEMATE, Vector2i(37, 45)], [K.GATE, Vector2i(26, 45)]], [[U.MUSKETEER, 4]], seed_value)
		_flood(b)
		var winner := b.run(BattleConfig.TICK_HZ * 120)
		sums.append([winner, b.tick, b.checksum(), b.pontoons.size(), _structure(b, K.CASEMATE).hp])
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama bitwa")
	assert_true(sums[0] != sums[2], "inny seed, inna bitwa")
	assert_true(int(sums[0][3]) > 0, "most stanął")
	return true


func test_checksum_sees_charge_and_bridge() -> bool:
	var b := _battle([[U.POWDER_MINER, 1]], [[K.CASEMATE, Vector2i(37, 45)]])
	var sums: Array[int] = [b.checksum()]
	_of(b, 1).charge = 3
	sums.append(b.checksum())
	_of(b, 1).fuse = 1
	sums.append(b.checksum())
	b._pontoon_work[Vector2i(1, 1)] = 1
	sums.append(b.checksum())
	b._pontoon_work.clear()
	b.pontoons[Vector2i(1, 1)] = true
	sums.append(b.checksum())
	for i in sums.size():
		assert_eq(sums.count(sums[i]), 1, "stan %d zmienia sumę" % i)
	return true


func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.AGE_SIX_ENGINEERS_SIM_VERSION, 3000, "wydanie 0.30.0")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("UNIT_COUNT = %d" % (U.PONTONEER + 1)) and sql.contains("as $$ select 65 $$"), "65 rodzajów")
	assert_true(sql.contains("\"A33\": [5, [\"A32\"]], \"A34\": [5, [\"A16\"]]"), "badania w drzewku serwera")
	assert_true(sql.contains("[5, \"A33\", %d], [5, \"A34\", %d]]" % [K.HEADQUARTERS, K.HEADQUARTERS]), "reguły: epoka VI, Sztab")
	assert_true(sql.contains("between 0 and %d" % U.PONTONEER), "siła obrony zna obu")
	assert_true(sql.contains("in (%d, %d)) then" % [U.POWDER_MINER, U.PONTONEER])
			and sql.contains("sim_version < %d" % BattleConfig.AGE_SIX_ENGINEERS_SIM_VERSION), "bramka wersji symulacji")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	for code: String in ["unsupported_version", "unit_locked", "unit_age", "unit_no_goods", "research_locked", "research_age"]:
		assert_true(test.contains(code), "pgTAP: %s" % code)
	return true
