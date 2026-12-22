extends TestCase
## Artyleria epoki VI (#1089, ADR 0184): Działo 12-funtowe (A14 w epoce VI), Haubica (A18), Artyleria konna (A20) i Rakiety
## (A37), wszystkie z Prochowni. Każde działo rozstawia się przed strzałem (z A20 dwa razy krócej), Działo 12-funtowe
## z bliska bije kartaczami, Haubica i Rakiety biją budynki za murami, ale nigdy donżonu, a rozrzut Rakiet idzie z seeda
## bitwy. Manewr Bombardowanie: Haubice biją wskazany budynek za murami, aż padnie. Serwer zna te same tabele.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270501140000_age_six_artillery.sql"
const PGTAP := "res://supabase/tests/database/age_six_artillery_test.sql"
const GUNS: Array[int] = [U.TWELVE_POUNDER, U.HOWITZER, U.HORSE_ARTILLERY, U.ROCKETS]


func _research(codes: Array) -> Research:
	var r := Research.new()
	for code: String in codes:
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


## Donżon w pierścieniu muru poziomu 21 i dwa drewniane chaty drwali w środku, w górnych rogach. Zwraca
## [grid, keep, pierwsza chata, druga chata].
func _castle() -> Array:
	var terrain := TerrainMap.generate(1337)
	terrain.tiles.fill(TerrainMap.Tile.GRASS)  # bez ścieżek, żeby pierścień był szczelny
	var grid := BuildGrid.new(terrain)
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	var left := grid.place(Rect2i(ring.position + Vector2i(1, 1), BuildingTypes.size_of(K.LUMBER_HUT)), K.LUMBER_HUT, 1)
	var right := grid.place(Rect2i(Vector2i(ring.end.x - 3, ring.position.y + 1), BuildingTypes.size_of(K.LUMBER_HUT)), K.LUMBER_HUT, 1)
	return [grid, keep, left, right]


func _battle(attackers: Array, defenders: Array = [], codes: Array = [], plan: AttackPlan = null, seed_value: int = 1089) -> Battle:
	var c := _castle()
	var b := Battle.create_squads(c[0], c[1], attackers, defenders, SPAWN, seed_value)
	b.apply_research(SIDE.ATTACKER, _research(codes))
	if plan != null:
		b.set_plan(plan)
	return b


func _first_of(b: Battle, side: int, unit: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.unit == unit:
			return f
	return null


func _keep(b: Battle) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == K.KEEP:
			return b.structures[id]
	return null


func _huts(b: Battle) -> Array[Battle.Structure]:
	var out: Array[Battle.Structure] = []
	for id: int in b.structures:
		if b.structures[id].kind == K.LUMBER_HUT:
			out.append(b.structures[id])
	return out


func _wall(b: Battle) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == K.PALISADE:
			return b.structures[id]
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _bombard_plan(target: Vector2i) -> AttackPlan:
	var p := AttackPlan.new()
	var o := AttackPlan.Order.new()
	o.squad = 1
	o.manoeuvre = M.BOMBARDMENT
	o.target = target
	p.orders = [o] as Array[AttackPlan.Order]
	return p


# --- Dane -----------------------------------------------------------------------------------------------

func test_stats_costs_and_tech() -> bool:
	assert_eq(GUNS, [47, 48, 49, 50] as Array[int], "rodzaje 47–50, jak na serwerze")
	# [nazwa, [HP, atak, zasięg, szybkość], technologia, drewno, towary, utrzymanie, przeładowanie, martwa strefa]
	var expected := {
		U.TWELVE_POUNDER: ["Działo 12-funtowe", [180, 80, 14, 1], "A14", 120, {G.IRON: 40, G.POWDER: 5}, 8, 6, 2],
		U.HOWITZER: ["Haubica", [160, 70, 13, 1], "A18", 120, {G.IRON: 35, G.POWDER: 6}, 8, 6, 4],
		U.HORSE_ARTILLERY: ["Artyleria konna", [120, 50, 12, 4], "A20", 100,
				{G.IRON: 25, G.POWDER: 4, G.HORSE: 1, G.HARNESS: 1}, 6, 4, 3],
		U.ROCKETS: ["Rakiety", [60, 50, 15, 3], "A37", 60, {G.IRON: 10, G.POWDER: 8}, 4, 6, 5],
	}
	for u: int in expected:
		var e: Array = expected[u]
		assert_eq(UnitTypes.unit_name(u), e[0], "nazwa")
		assert_eq([UnitTypes.unit_class(u), UnitTypes.age(u), UnitTypes.building(u)], [UnitTypes.ENGINEERING, 5, K.POWDER_HOUSE],
				"%s: inżynieria, epoka VI, Prochownia" % e[0])
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], e[1], "%s: statystyki" % e[0])
		assert_eq(UnitTypes.required_tech(u), e[2], "%s: technologia" % e[0])
		assert_eq(UnitTypes.resource_cost(u), {R.WOOD: int(e[3])}, "%s: drewno" % e[0])
		assert_eq(UnitTypes.goods_cost(u), e[4], "%s: towary" % e[0])
		assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [e[5], 0, 120],
				"%s: utrzymanie, udźwig, szkolenie" % e[0])
		assert_eq([int(BattleConfig.RELOAD_S[u]), int(UnitTypes.MIN_RANGE[u])], [e[6], e[7]], "%s: przeładowanie i martwa strefa" % e[0])
		assert_true(BattleConfig.ARTILLERY.has(u) and BattleConfig.HUNT_TARGETS.has(u) and RecruitmentConfig.PIECE_UNITS.has(u),
				"%s: artyleria, cel konnicy, sztuki" % e[0])
		assert_true(not UnitTypes.in_defense(u) and Strength.defense_power(u) == 0, "%s: w obronie nie walczy" % e[0])
		assert_eq([UnitTypes.predecessor(u), UnitTypes.successor(u)], [-1, -1], "%s: bez następców" % e[0])
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[u]) <= 60, "%s: krótka nazwa na kafelku" % e[0])
		for other in UnitTypes.count():
			assert_true(other == u or PixelIcons.UNITS[u] != PixelIcons.UNITS[other], "%s: własna ikona" % e[0])
	assert_eq([SiegeUpkeep.rate(U.TWELVE_POUNDER), SiegeUpkeep.rate(U.HOWITZER), SiegeUpkeep.rate(U.HORSE_ARTILLERY),
			SiegeUpkeep.rate(U.ROCKETS)], [3, 3, 3, 1], "złoto na dzień")
	return true


func test_techs() -> bool:
	for row: Array in [["A16", 4, "A14", "Saper"], ["A18", 5, "A16", "Haubica"], ["A20", 5, "A18", "Artyleria konna"],
			["A37", 5, "A18", "Rakiety"]]:
		var code: String = row[0]
		assert_eq([TechTree.branch(code), TechTree.age(code)], [TechTree.Branch.ATTACK, row[1]], "%s: gałąź i epoka" % code)
		assert_eq(TechTree.requires(code), [row[2]] as Array[String], "%s: wymaganie" % code)
		assert_true(TechTree.effect(code).contains(row[3] as String), "%s: opis" % code)
		assert_eq(ResearchConfig.tech_cost(code)[R.GOLD], 0, "%s bez złota (ADR 0175)" % code)
	assert_true(TechTree.effect("A16").contains("jednostka Saper") and not TechTree.effect("A16").contains("wkrótce"), "Saper od #1261")
	assert_true(Battle.battle_tech_codes().has("A20"), "A20 działa w bitwie")
	return true


func test_recruit_needs_age_tech_and_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 16)
		var house := grid.place_kind(_free_cell(grid, K.POWDER_HOUSE), K.POWDER_HOUSE, 16)
		var rec := Recruitment.new()
		var a14 := _research(["A14"])
		assert_eq(rec.availability(U.TWELVE_POUNDER, grid, a14, 4), Recruitment.Result.WRONG_AGE, "w epoce V nie")
		assert_eq(rec.availability(U.TWELVE_POUNDER, grid, a14, 5), Recruitment.Result.OK, "Działo 12-funtowe po A14")
		assert_eq(rec.availability(U.HOWITZER, grid, a14, 5), Recruitment.Result.NEEDS_TECH, "Haubica po A18")
		var e := Economy.new(T0)
		e.amounts[R.WOOD] = 1000
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 25
		goods.amounts[G.POWDER] = 4
		goods.amounts[G.HORSE] = 1
		var a20 := _research(["A20"])
		assert_eq(rec.start(U.HORSE_ARTILLERY, house, Recruitment.NEW_SQUAD, grid, e, goods, a20, 5, T0),
				Recruitment.Result.NO_GOODS, "bez uprzęży nie")
		goods.amounts[G.HARNESS] = 1
		assert_eq(rec.start(U.HORSE_ARTILLERY, house, Recruitment.NEW_SQUAD, grid, e, goods, a20, 5, T0),
				Recruitment.Result.OK, "z koniem i uprzężą")
		assert_eq([goods.amounts[G.IRON], goods.amounts[G.POWDER], goods.amounts[G.HORSE], goods.amounts[G.HARNESS], e.amounts[R.WOOD]],
				[0, 0, 0, 0, 900], "zeszły towary i 100 drewna")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


# --- Rozstawianie ---------------------------------------------------------------------------------------

## Tick pierwszego strzału działa `unit` w wroga `distance` kratek dalej, licząc od początku bitwy.
func _first_shot(unit: int, distance: int, codes: Array) -> int:
	var b := _battle([[unit, 1]], [[U.ARCHER, 1]], codes)
	var f := _first_of(b, SIDE.ATTACKER, unit)
	var enemy := _first_of(b, SIDE.DEFENDER, U.ARCHER)
	for g in b.fighters:
		_put(g, Vector2i(1, 1) if g.side == SIDE.DEFENDER else Vector2i(1, 62))
	_put(f, SPAWN)
	_put(enemy, SPAWN + Vector2i(0, -distance))
	f.cooldown = 0
	for i in 20 * BattleConfig.TICK_HZ:
		enemy.stun = 10  # stoi i nie strzela
		b.step()
		if f.cooldown > 0:
			return i
	return -1


func test_deploy_before_first_shot() -> bool:
	var full := BattleConfig.DEPLOY_S * BattleConfig.TICK_HZ
	assert_eq(_first_shot(U.HORSE_ARTILLERY, 6, []), full, "Artyleria konna strzela po 4 s postoju")
	@warning_ignore("integer_division")
	assert_eq(_first_shot(U.HORSE_ARTILLERY, 6, ["A20"]), full / 2, "z A20 po 2 s")
	assert_eq(_first_shot(U.FIELD_GUN, 6, []), 0, "Taraśnica strzela od razu")
	return true


func test_every_move_restarts_deploying() -> bool:
	var b := _battle([[U.HOWITZER, 1]])
	var f := _first_of(b, SIDE.ATTACKER, U.HOWITZER)
	_put(f, SPAWN)
	b._deploy(f)
	var full := b.deploy_ticks(SIDE.ATTACKER)
	assert_eq(f.deploy, full, "start: pełne rozstawianie")
	for i in full:
		b._deploy(f)
	assert_eq(f.deploy, 0, "rozstawione po %d tickach" % full)
	_put(f, SPAWN + Vector2i(1, 0))
	b._deploy(f)
	assert_eq(f.deploy, full, "ruch liczy od nowa")
	f.cooldown = 0
	var hut := _huts(b)[0]
	b._strike_structure(f, hut)
	assert_eq([hut.hp, f.cooldown], [hut.max_hp, 0], "w trakcie rozstawiania nie strzela")
	return true


# --- Cele -----------------------------------------------------------------------------------------------

## Wróg do 5 kratek: kartacze w obszar 3×3, dalej kula w jednego, a budynek w zasięgu idzie przed dalekim wrogiem.
func test_canister() -> bool:
	var b := _battle([[U.TWELVE_POUNDER, 1]], [[U.ARCHER, 3]])
	var f := _first_of(b, SIDE.ATTACKER, U.TWELVE_POUNDER)
	var foes: Array[Battle.Fighter] = []
	for g in b.fighters:
		if g.side == SIDE.DEFENDER:
			foes.append(g)
			g.wall = 0
			g.hp = 10000
			_put(g, Vector2i(1, 1))
	_put(f, SPAWN)
	_put(foes[0], SPAWN + Vector2i(0, -4))
	_put(foes[1], SPAWN + Vector2i(1, -4))
	f.cooldown = 0
	b._artillery_act(f, null)
	assert_eq(f.target, foes[0].id, "najpierw wróg tuż obok")
	var direct := 10000 - foes[0].hp
	assert_true(direct > 0, "cel dostaje kartacze")
	@warning_ignore("integer_division")
	assert_eq(10000 - foes[1].hp, direct * BattleConfig.AREA_UNIT_PERCENT / 100, "sąsiad połowę")
	assert_true(not b._with_canister(f, foes[2]), "dalej bez kartaczy")
	_put(foes[0], SPAWN + Vector2i(0, -8))
	_put(foes[1], SPAWN + Vector2i(1, -8))
	var hp := foes[1].hp
	f.cooldown = 0
	b._strike_unit(f, foes[0])
	assert_true(foes[0].hp < 10000 - direct and foes[1].hp == hp, "kula z dystansu bije jednego")
	return true


func test_canister_spares_buildings() -> bool:
	var b := _battle([[U.TWELVE_POUNDER, 1]], [[U.ARCHER, 1]])
	var f := _first_of(b, SIDE.ATTACKER, U.TWELVE_POUNDER)
	var wall := _wall(b)
	b._area_hit(f, wall.rect.position, _first_of(b, SIDE.DEFENDER, U.ARCHER))
	assert_eq(wall.hp, wall.max_hp, "kartacze nie ruszają muru")
	return true


func test_targets() -> bool:
	var b := _battle([[U.HOWITZER, 1], [U.ROCKETS, 1], [U.TWELVE_POUNDER, 1]])
	b._ensure_inside()
	var keep := _keep(b)
	var hut := _huts(b)[0]
	var wall := _wall(b)
	for unit: int in [U.HOWITZER, U.ROCKETS]:
		assert_eq([b._artillery_wants(unit, hut), b._artillery_wants(unit, keep), b._artillery_wants(unit, wall)],
				[true, false, false], "%s: za murami, ale nie donżon ani mur" % UnitTypes.unit_name(unit))
		var f := _first_of(b, SIDE.ATTACKER, unit)
		f.cooldown = 0
		b._strike_structure(f, keep)
		assert_eq([keep.hp, f.cooldown], [keep.max_hp, 0], "%s nigdy nie strzela w donżon" % UnitTypes.unit_name(unit))
	assert_true(b._artillery_wants(U.TWELVE_POUNDER, keep) and b._artillery_wants(U.TWELVE_POUNDER, wall), "Działo: każdy budynek")
	assert_true(not Battle._aims(U.HORSE_ARTILLERY), "Artyleria konna strzela jak zwykły strzelec")
	assert_eq([BattleConfig.BALL_UNITS.has(U.TWELVE_POUNDER), BattleConfig.BALL_UNITS.has(U.HORSE_ARTILLERY),
			BattleConfig.BALL_UNITS.has(U.HOWITZER), BattleConfig.BALL_UNITS.has(U.ROCKETS)], [true, true, false, false], "kule")
	assert_eq([BattleConfig.STEEP_FIRE_UNITS.has(U.HOWITZER), BattleConfig.STEEP_FIRE_UNITS.has(U.ROCKETS)], [true, false],
			"stromo strzela tylko Haubica")
	return true


## Wnętrze murów liczy się na starcie, więc Haubica z rezerwy zna budynki za murami także po wyłomie.
func test_reserve_knows_inside_after_breach() -> bool:
	var c := _castle()
	var b := Battle.create_squads(c[0], c[1], [[U.AXE_WARRIOR, 1], [U.HOWITZER, 1]], [], SPAWN, 1)
	b.set_waves(1, 1)
	b.step()
	for id: int in b.structures:
		if b.structures[id].kind == K.PALISADE:
			b.structures[id].hp = 0
	assert_true(b._artillery_wants(U.HOWITZER, _huts(b)[0]), "chata dalej jest celem")
	return true


# --- Rakiety --------------------------------------------------------------------------------------------

func test_rocket_scatter_comes_from_the_seed() -> bool:
	var runs: Array = []
	for seed_value: int in [7, 7, 8]:
		var b := _battle([[U.ROCKETS, 1]], [], [], null, seed_value)
		var cells: Array[Vector2i] = []
		for i in 40:
			cells.append(b._scattered(Vector2i(30, 30)))
		runs.append(cells)
	assert_eq(runs[0], runs[1], "ten sam seed: te same kratki")
	assert_true(runs[0] != runs[2], "inny seed: inne kratki")
	var seen := {}
	for c: Vector2i in runs[0]:
		var d := (c - Vector2i(30, 30)).abs()
		assert_true(maxi(d.x, d.y) <= BattleConfig.SCATTER_CELLS, "najwyżej 2 kratki od celu")
		seen[c] = true
	assert_true(seen.size() > 5, "rozrzut naprawdę rozrzuca")
	var edge := _battle([[U.ROCKETS, 1]])
	for i in 40:
		var c := edge._scattered(Vector2i.ZERO)
		assert_true(c.x >= 0 and c.y >= 0, "na mapie")
	return true


func test_rockets_ignite_wood_without_extra_damage() -> bool:
	var b := _battle([[U.ROCKETS, 1], [U.HOWITZER, 1]])
	var f := _first_of(b, SIDE.ATTACKER, U.ROCKETS)
	var hut := _huts(b)[0]
	assert_true(BuildingTypes.is_wooden_at(hut.kind, hut.level), "chata jest z drewna")
	assert_eq(b.area_structure_hit(f, hut), Battle.structure_damage(U.ROCKETS, hut.kind, hut.level), "bez premii na drewno")
	for i in 60:
		f.cooldown = 0
		b._strike_structure(f, hut)
		if hut.burning > 0 or hut.hp <= 0:
			break
	assert_true(hut.burning > 0, "drewno się pali")
	return true


# --- Bombardowanie -------------------------------------------------------------------------------------

func test_bombardment_rules() -> bool:
	assert_eq(M.BOMBARDMENT, 13, "numer manewru w zapisie i na serwerze")
	assert_eq([AttackPlan.MANOEUVRE_NAMES[M.BOMBARDMENT], AttackPlan.MANOEUVRE_AGE[M.BOMBARDMENT], AttackPlan.MANOEUVRE_TECH[M.BOMBARDMENT]],
			["Bombardowanie", 5, "A18"], "nazwa, epoka VI, A18")
	for u in UnitTypes.count():
		assert_eq(AttackPlan.unit_can(M.BOMBARDMENT, u), u == U.HOWITZER, "%s: Bombardowanie" % UnitTypes.unit_name(u))
	assert_true(AttackPlan.unit_can(M.BREACH, U.TWELVE_POUNDER) and not AttackPlan.unit_can(M.BREACH, U.HOWITZER), "Wybicie wyłomu")
	var units: Array[int] = [U.HOWITZER]
	var a18 := _research(["A18"])
	assert_true(_bombard_plan(AttackPlan.NO_TARGET).problem(1, 5, a18, units).contains("za murami"), "cel obowiązkowy")
	assert_eq(_bombard_plan(Vector2i(30, 30)).problem(1, 5, a18, units), "", "z celem plan jest dobry")
	return true


## Donżonu nie da się wskazać na mapie celu, a inny budynek tak.
func test_planner_refuses_the_keep() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var o := AttackPlan.Order.new()
	o.manoeuvre = M.BOMBARDMENT
	var hut := grid.buildings[c[2]].position
	AttackPlanner.tap(o, grid, hut)
	assert_eq(o.target, hut, "chata jest celem")
	var keep := grid.buildings[c[1]].position
	assert_eq(AttackPlanner.tap(o, grid, keep), AttackPlanner.BOMBARDMENT_HINT, "donżon: odmowa")
	assert_eq(AttackPlanner.set_end(o, grid, keep), AttackPlanner.BOMBARDMENT_HINT, "przeciągnięcie też")
	assert_eq(o.target, hut, "cel zostaje")
	o.manoeuvre = M.FRONTAL
	AttackPlanner.tap(o, grid, keep)
	assert_eq(o.target, keep, "Szturm dalej bierze donżon")
	return true


## Haubica bije wskazaną chatę, choć druga jest równie blisko, i przechodzi dalej dopiero po jej upadku.
func test_bombardment_hits_the_chosen_building() -> bool:
	for index: int in [2, 3]:
		var grid: BuildGrid = _castle()[0]
		var b := _battle([[U.HOWITZER, 2]], [], [], _bombard_plan(grid.buildings[_castle()[index]].position))
		var huts := _huts(b)
		var goal := huts[index - 2]
		var other := huts[3 - index]
		for i in 240 * BattleConfig.TICK_HZ:
			b.step()
			if goal.hp <= 0 or b.winner != Battle.Winner.NONE:
				break
		assert_true(goal.hp <= 0, "wskazana chata padła")
		assert_eq(other.hp, other.max_hp, "druga czeka na swoją kolej")
		for i in 60 * BattleConfig.TICK_HZ:
			b.step()
			if other.hp < other.max_hp or b.winner != Battle.Winner.NONE:
				break
		assert_true(other.hp < other.max_hp, "potem najbliższy następny")
	return true


## Zmieniony klient: donżon, mur albo pusta kratka jako cel i inna jednostka walczą jak w Szturmie, donżon cały od pocisków w cel.
func test_bombardment_bad_goal_is_assault() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	for cell: Vector2i in [grid.buildings[c[1]].position, Vector2i(2, 2), AttackPlan.NO_TARGET]:
		var b := _battle([[U.HOWITZER, 1]], [], [], _bombard_plan(cell))
		var order: AttackPlan.Order = b.plan.orders[0]
		assert_true(b.bombard_target(order, Battle._squad_key(SIDE.ATTACKER, 1)) == null, "zły cel: %s" % cell)
		for i in 10 * BattleConfig.TICK_HZ:
			b.step()
	return true


# --- Determinizm ---------------------------------------------------------------------------------------

func test_same_seed_same_battle() -> bool:
	var sums: Array = []
	var grid: BuildGrid = _castle()[0]
	for seed_value: int in [5, 5, 6]:
		var b := _battle([[U.HOWITZER, 2], [U.ROCKETS, 3], [U.TWELVE_POUNDER, 2], [U.HORSE_ARTILLERY, 2], [U.FUSILIER, 4]],
				[[U.ARCHER, 4], [U.MERCENARY, 3]], ["A14", "A20"], _bombard_plan(grid.buildings[_castle()[2]].position), seed_value)
		var winner := b.run()
		sums.append([winner, b.tick, b.checksum()])
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama bitwa")
	assert_true(sums[0] != sums[2], "inny seed, inna bitwa")
	return true


# --- Serwer --------------------------------------------------------------------------------------------

func test_server_migration_knows_artillery() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("UNIT_COUNT = 51") and sql.contains("as $$ select 51 $$"), "51 rodzajów")
	var h := K.POWDER_HOUSE
	assert_true(sql.contains("[5, \"A14\", %d], [5, \"A18\", %d], [5, \"A20\", %d], [5, \"A37\", %d]]" % [h, h, h, h]), "reguły")
	assert_true(sql.contains("between 0 and 50"), "siła obrony zna artylerię epoki VI")
	assert_true(sql.contains("\"A16\": [4, [\"A14\"]]") and sql.contains("\"A18\": [5, [\"A16\"]]") and sql.contains("\"A20\": [5, [\"A18\"]]")
			and sql.contains("\"A37\": [5, [\"A18\"]]"), "drzewko")
	assert_true(sql.contains("in (11, 22, 23, 24, 36, 50) then 1") and sql.contains("in (25, 26, 27, 33, 34, 35, 47, 48, 49) then 3"),
			"złoto za machiny")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
