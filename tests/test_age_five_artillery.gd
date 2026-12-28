extends TestCase
## Artyleria epoki V (#1260, ADR 0212): Moździerz i Kartauna z Prochowni po A14. Moździerz bije budynki za murami w obszar
## 3×3 i nigdy nie celuje w donżon. Kartauna kruszy mury, bramy, baszty, Bastion i dzieła zewnętrzne, a jednostek ani innych
## budynków nie bije. Oba strzelają od razu, bez rozstawiania. Serwer zna te same tabele.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270522100000_age_five_artillery.sql"
const PGTAP := "res://supabase/tests/database/age_five_artillery_test.sql"
const GUNS: Array[int] = [U.MORTAR, U.CANNON_ROYAL]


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


## Donżon w pierścieniu muru poziomu 21, w środku od południa chata drwala o kratkę od muru, a przed murem od południa Bastion.
func _battle(attackers: Array, defenders: Array = [], codes: Array = [], defender_codes: Array = [], seed_value: int = 1260) -> Battle:
	var terrain := TerrainMap.generate(1337)
	terrain.tiles.fill(TerrainMap.Tile.GRASS)  # bez ścieżek, żeby pierścień był szczelny
	var grid := BuildGrid.new(terrain)
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 21)
	var ring := grid.buildings[keep].grow(4)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	grid.place(Rect2i(Vector2i(ring.position.x + 4, ring.end.y - 4), BuildingTypes.size_of(K.LUMBER_HUT)), K.LUMBER_HUT, 1)
	grid.place(Rect2i(Vector2i(ring.position.x, ring.end.y), BuildingTypes.size_of(K.BASTION)), K.BASTION, 21)
	var b := Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)
	b.apply_research(SIDE.ATTACKER, _research(codes))
	b.apply_research(SIDE.DEFENDER, _research(defender_codes))
	return b


func _first_of(b: Battle, side: int, unit: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.unit == unit:
			return f
	return null


func _building(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


# --- Dane -----------------------------------------------------------------------------------------------

func test_stats_and_costs() -> bool:
	assert_eq(GUNS, [56, 57] as Array[int], "rodzaje 56 i 57, jak na serwerze")
	# [nazwa, [HP, atak, zasięg, szybkość], drewno, towary, utrzymanie, przeładowanie]
	var expected := {
		U.MORTAR: ["Moździerz", [140, 60, 11, 1], 100, {G.IRON: 30, G.POWDER: 5}, 12, 6],
		U.CANNON_ROYAL: ["Kartauna", [220, 140, 11, 1], 180, {G.IRON: 50, G.POWDER: 7}, 20, 8],
	}
	for u: int in expected:
		var e: Array = expected[u]
		assert_eq(UnitTypes.unit_name(u), e[0], "nazwa")
		assert_eq([UnitTypes.unit_class(u), UnitTypes.age(u), UnitTypes.building(u), UnitTypes.required_tech(u)],
				[UnitTypes.ENGINEERING, 4, K.POWDER_HOUSE, "A14"], "%s: inżynieria, epoka V, Prochownia, A14" % e[0])
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], e[1], "%s: statystyki" % e[0])
		assert_eq(UnitTypes.resource_cost(u), {R.WOOD: int(e[2])}, "%s: drewno" % e[0])
		assert_eq(UnitTypes.goods_cost(u), e[3], "%s: towary" % e[0])
		assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u], SiegeUpkeep.rate(u)],
				[e[4], 0, 120, 3], "%s: utrzymanie, udźwig, szkolenie, złoto na dobę" % e[0])
		assert_eq([int(BattleConfig.RELOAD_S[u]), int(UnitTypes.MIN_RANGE[u])], [e[5], 4], "%s: przeładowanie i martwa strefa" % e[0])
		assert_true(BattleConfig.ARTILLERY.has(u) and BattleConfig.HUNT_TARGETS.has(u) and BattleConfig.TOWER_GUN_PRIORITY.has(u)
				and BattleConfig.SNIPER_PRIORITY_MACHINES.has(u) and RecruitmentConfig.PIECE_UNITS.has(u),
				"%s: artyleria, cel konnicy, baszt i Strzelca wyborowego, sztuki" % e[0])
		assert_true(not BattleConfig.DEPLOY_UNITS.has(u) and not BattleConfig.CANISTER_UNITS.has(u), "%s: bez rozstawiania i kartaczy" % e[0])
		assert_true(not UnitTypes.in_defense(u) and Strength.defense_power(u) == 0, "%s: w obronie nie walczy" % e[0])
		assert_eq([UnitTypes.predecessor(u), UnitTypes.successor(u)], [-1, -1], "%s: bez następców" % e[0])
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[u]) <= 60, "%s: krótka nazwa na kafelku" % e[0])
		for other in UnitTypes.count():
			assert_true(other == u or PixelIcons.UNITS[u] != PixelIcons.UNITS[other], "%s: własna ikona" % e[0])
	assert_true(TechTree.effect("A14").contains("Moździerz i Kartauna"), "A14 mówi o nowych działach")
	assert_eq([UnitTypes.SHORT_NAMES.size(), UnitTypes.ROLES.size(), PixelIcons.UNITS.size()], [65, 65, 65], "tabele znają nowe działa (od #1261 też Sapera, od #1262 Petardiera, od #1088 Ułana i Kirasjera, od #1091 Dobosza, od #1090 Miniera i Pontoniera)")
	return true


func test_recruit_needs_age_tech_and_goods() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 16)
	var house := grid.place_kind(_free_cell(grid, K.POWDER_HOUSE), K.POWDER_HOUSE, 16)
	var rec := Recruitment.new()
	var a14 := _research(["A14"])
	for u in GUNS:
		assert_eq(rec.availability(u, grid, a14, 3), Recruitment.Result.WRONG_AGE, "w epoce IV nie")
		assert_eq(rec.availability(u, grid, _research(["A13"]), 4), Recruitment.Result.NEEDS_TECH, "bez A14 nie")
		assert_eq(rec.availability(u, grid, a14, 4), Recruitment.Result.OK, "w epoce V po A14")
		assert_true(RecruitPanel.units_for(K.POWDER_HOUSE).has(u), "Prochownia szkoli %s" % UnitTypes.unit_name(u))
	var e := Economy.new(T0)
	e.amounts[R.WOOD] = 1000
	var goods := Goods.new(T0)
	goods.amounts[G.IRON] = 49
	goods.amounts[G.POWDER] = 7
	assert_eq(rec.start(U.CANNON_ROYAL, house, Recruitment.NEW_SQUAD, grid, e, goods, a14, 4, T0), Recruitment.Result.NO_GOODS, "za mało żelaza")
	goods.amounts[G.IRON] = 50
	assert_eq(rec.start(U.CANNON_ROYAL, house, Recruitment.NEW_SQUAD, grid, e, goods, a14, 4, T0), Recruitment.Result.OK, "z żelazem i prochem")
	assert_eq([goods.amounts[G.IRON], goods.amounts[G.POWDER], e.amounts[R.WOOD]], [0, 0, 820], "zeszło 50 żelaza, 7 prochu i 180 drewna")
	return true


# --- Moździerz ------------------------------------------------------------------------------------------

func test_mortar_hits_inside_but_never_the_keep() -> bool:
	var b := _battle([[U.MORTAR, 1]])
	b._ensure_inside()
	var keep := _building(b, K.KEEP)
	assert_eq([b._artillery_wants(U.MORTAR, _building(b, K.LUMBER_HUT)), b._artillery_wants(U.MORTAR, keep),
			b._artillery_wants(U.MORTAR, _building(b, K.PALISADE)), b._artillery_wants(U.MORTAR, _building(b, K.BASTION))],
			[true, false, false, false], "za murami, ale nie donżon, mur ani Bastion")
	var f := _first_of(b, SIDE.ATTACKER, U.MORTAR)
	f.cooldown = 0
	b._strike_structure(f, keep)
	assert_eq([keep.hp, f.cooldown], [keep.max_hp, 0], "nigdy nie strzela w donżon")
	assert_true(BattleConfig.AREA_UNITS.has(U.MORTAR) and BattleConfig.STEEP_FIRE_UNITS.has(U.MORTAR)
			and BattleConfig.INSIDE_ARTILLERY.has(U.MORTAR), "obszar 3×3, ogień stromy, cele wewnątrz")
	assert_true(not BattleConfig.BALL_UNITS.has(U.MORTAR), "granat to nie kula: bez tabeli materiałów i A14")
	assert_true(not AttackPlan.unit_can(M.BREACH, U.MORTAR) and not AttackPlan.unit_can(M.BOMBARDMENT, U.MORTAR),
			"bez Wybicia wyłomu i Bombardowania")
	assert_eq(BattleEffects.missile_for(U.MORTAR), BattleEffects.Missile.POT, "granat leci łukiem")
	return true


## Z budynkiem w zasięgu bije nad murem: chata pada, a mur przed nią zostaje cały.
func test_mortar_destroys_a_building_over_the_wall() -> bool:
	var b := _battle([[U.MORTAR, 3]])
	var hut := _building(b, K.LUMBER_HUT)
	for f in b.fighters:
		_put(f, Vector2i(hut.rect.position.x, hut.rect.end.y + 7))
	for i in 240 * BattleConfig.TICK_HZ:
		b.step()
		if hut.hp <= 0 or b.winner != Battle.Winner.NONE:
			break
	assert_true(hut.hp <= 0, "chata za murem padła")
	for id: int in b.structures:
		if b.structures[id].kind == K.PALISADE:
			assert_eq(b.structures[id].hp, b.structures[id].max_hp, "mur cały")
	return true


# --- Kartauna -------------------------------------------------------------------------------------------

func test_cannon_royal_hits_only_fortifications() -> bool:
	for kind: int in [K.PALISADE, K.GATE, K.TOWER, K.ROUND_TOWER, K.BASTION, K.CASEMATE, K.REDOUBT, K.LUNETTE, K.RAVELIN]:
		assert_eq(Battle.structure_damage(U.CANNON_ROYAL, kind, 20), 140, "%s: pełny strzał" % BuildingTypes.name_of(kind))
		assert_eq(Battle.structure_damage(U.CANNON_ROYAL, kind, 21), 700, "%s: w zamku epoki V ×5 (ADR 0248)" % BuildingTypes.name_of(kind))
	for kind: int in [K.KEEP, K.MANOR, K.LUMBER_HUT, K.POWDER_HOUSE]:
		assert_eq(Battle.structure_damage(U.CANNON_ROYAL, kind, 21), 0, "%s: nie bije" % BuildingTypes.name_of(kind))
	assert_eq(Battle.structure_damage(U.CANNON_ROYAL, K.COVERED_WAY, 21), 0, "Droga kryta (#1257) nie jest dziełem do zburzenia")
	for kind: int in [K.TOWER, K.BASTION, K.RAVELIN]:
		assert_eq([Battle.structure_damage(U.BOMBARD, kind, 21), Battle.structure_damage(U.TREBUCHET, kind, 21)], [0, 0],
				"Bombarda i Trebusz dalej tylko mur i bramy")
	var b := _battle([[U.CANNON_ROYAL, 1]], [[U.ARCHER, 1]])
	assert_eq([b._artillery_wants(U.CANNON_ROYAL, _building(b, K.PALISADE)), b._artillery_wants(U.CANNON_ROYAL, _building(b, K.BASTION)),
			b._artillery_wants(U.CANNON_ROYAL, _building(b, K.KEEP)), b._artillery_wants(U.CANNON_ROYAL, _building(b, K.LUMBER_HUT))],
			[true, true, false, false], "mur i Bastion tak, donżon i chata nie")
	assert_true(AttackPlan.unit_can(M.BREACH, U.CANNON_ROYAL) and not AttackPlan.unit_can(M.BOMBARDMENT, U.CANNON_ROYAL), "Wybicie wyłomu")
	return true


## Kula w Kurtynę ziemną: 45% bez premii A14, a w kamienny Bastion 130% z A14.
func test_cannon_royal_ball_table() -> bool:
	var b := _battle([[U.CANNON_ROYAL, 1]], [], ["A14"], ["O13", "O15"])
	var f := _first_of(b, SIDE.ATTACKER, U.CANNON_ROYAL)
	assert_eq(b.ball_damage(f, _building(b, K.PALISADE), 140), 63, "Kurtyna ziemna: 63")
	assert_eq(b.ball_damage(f, _building(b, K.BASTION), 140), 182, "Bastion: 182")
	var plain := _battle([[U.CANNON_ROYAL, 1]])
	assert_eq(plain.ball_damage(_first_of(plain, SIDE.ATTACKER, U.CANNON_ROYAL), _building(plain, K.BASTION), 140), 140, "bez A14: 140")
	return true


func test_cannon_royal_ignores_units_and_fires_at_once() -> bool:
	var b := _battle([[U.CANNON_ROYAL, 1]], [[U.ARCHER, 1]])
	var f := _first_of(b, SIDE.ATTACKER, U.CANNON_ROYAL)
	var enemy := _first_of(b, SIDE.DEFENDER, U.ARCHER)
	_put(f, SPAWN)
	_put(enemy, SPAWN + Vector2i(0, -5))
	assert_true(b._enemy_for(f) == null, "wróg w zasięgu nie jest celem")
	var bastion := _building(b, K.BASTION)
	f.cooldown = 0
	b._strike_structure(f, bastion)
	assert_true(bastion.hp < bastion.max_hp, "strzela bez rozstawiania")
	assert_eq(f.cooldown, 8 * BattleConfig.TICK_HZ, "przeładowanie 8 s")
	return true


# --- Determinizm ---------------------------------------------------------------------------------------

func test_same_seed_same_battle() -> bool:
	var sums: Array = []
	for seed_value: int in [5, 5, 6]:
		var b := _battle([[U.MORTAR, 2], [U.CANNON_ROYAL, 2], [U.MUSKETEER, 5]], [[U.ARCHER, 4], [U.MERCENARY, 3]], ["A14"], ["O13", "O15"],
				seed_value)
		var winner := b.run()
		sums.append([winner, b.tick, b.checksum()])
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama bitwa")
	assert_true(sums[0] != sums[2], "inny seed, inna bitwa")
	return true


# --- Serwer --------------------------------------------------------------------------------------------

func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.AGE_FIVE_ARTILLERY_SIM_VERSION, 2900, "wydanie 0.29.0")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("UNIT_COUNT = %d" % (U.CANNON_ROYAL + 1)) and sql.contains("as $$ select 58 $$"), "58 rodzajów")
	assert_true(sql.contains("[4, \"A14\", %d], [4, \"A14\", %d]]" % [K.POWDER_HOUSE, K.POWDER_HOUSE]), "reguły: epoka V, A14, Prochownia")
	assert_true(sql.contains("between 0 and %d" % U.CANNON_ROYAL), "siła obrony zna nowe działa")
	assert_true(sql.contains("in (%s) then 3" % ", ".join(SiegeUpkeep.BIG)), "złoto za machiny")
	assert_true(sql.contains("in (56, 57)) then") and sql.contains("sim_version < %d" % BattleConfig.AGE_FIVE_ARTILLERY_SIM_VERSION),
			"bramka wersji symulacji")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	assert_true(test.contains("unsupported_version") and test.contains("unit_locked") and test.contains("unit_age")
			and test.contains("unit_no_goods"), "pgTAP: wersja, technologia, epoka i towary")
	return true
