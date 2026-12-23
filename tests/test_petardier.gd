extends TestCase
## Petardier (#1262, ADR 0217): inżynier epoki V z Kuźni po A32 Petarda (wymaga A16). Idzie do bramy jak Taran, najpierw
## bije Barbakan, raz zadaje PETARD_DAMAGE i ginie bez straty morale. Brony nie omija, z mokrym prochem czeka. Ten sam seed
## daje tę samą bitwę, a serwer zna te same tabele (migracja `*_petardier.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20270526100000_petardier.sql"
const PGTAP := "res://supabase/tests/database/petardier_test.sql"


func _research(codes: Array) -> Research:
	var r := Research.new()
	for code: String in codes:
		r.done[code] = true
	return r


func _free(grid: BuildGrid, area: Rect2i) -> bool:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if not grid.can_place(Rect2i(x, y, 1, 1), K.LUMBER_HUT):
				return false
	return true


## Zamek z poziomą Bramą poziomu 21 na północ od Dworu i wolnym polem 9×9 wokół niej: [siatka, lewy róg bramy, id bramy,
## id Barbakanu]. `barbican`: Barbakan przed bramą.
func _castle(barbican: bool = false) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 21)
	grid.place(grid.keep_spot(64), K.KEEP, 21)
	var c := grid.buildings[grid.manor_id()].get_center()
	for far in range(8, 24):
		for across in range(-12, 13):
			var p := c + Vector2i(across, -far)
			if _free(grid, Rect2i(p - Vector2i(4, 4), Vector2i(9, 9))):
				var gate := grid.place(Rect2i(p, Vector2i(3, 1)), K.GATE, 21)
				var id := grid.place(Rect2i(p - Vector2i(0, 2), Vector2i(3, 2)), K.BARBICAN, 21) if barbican else 0
				return [grid, p, gate, id]
	return []


func _battle(setup: Array, attackers: Array, defenders: Array = [], seed_value: int = 1262) -> Battle:
	var grid := setup[0] as BuildGrid
	return Battle.for_castle_squads(grid, attackers, defenders, BotCastle.edge_road(grid.terrain), seed_value)


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Bitwa z atakującymi stojącymi tuż przed bramą, od zewnątrz, gotowymi do ciosu.
func _at_gate(setup: Array, attackers: Array) -> Battle:
	var b := _battle(setup, attackers)
	for f in b.fighters:
		_put(f, setup[1] as Vector2i + Vector2i(1, -1))
		f.cooldown = 0
	return b


# --- Dane -----------------------------------------------------------------------------------------------

func test_stats_costs_and_tech() -> bool:
	var u := U.PETARDIER
	assert_eq(u, 59, "rodzaj 59, jak na serwerze")
	assert_eq(UnitTypes.unit_name(u), "Petardier", "nazwa")
	assert_eq([UnitTypes.unit_class(u), UnitTypes.age(u), UnitTypes.building(u), UnitTypes.required_tech(u)],
			[UnitTypes.ENGINEERING, 4, K.FORGE, "A32"], "inżynieria, epoka V, Kuźnia, A32")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack_range(u), UnitTypes.speed(u), BattleConfig.PETARD_DAMAGE], [55, 1, 3, 600], "statystyki")
	assert_eq(UnitTypes.resource_cost(u), {R.FOOD: 15}, "żywność")
	assert_eq(UnitTypes.goods_cost(u), {G.IRON: 5, G.POWDER: 4}, "żelazo i proch")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u], SiegeUpkeep.rate(u)], [2, 0, 60, 0],
			"utrzymanie, udźwig, szkolenie, bez złota")
	assert_true(not UnitTypes.in_defense(u) and UnitTypes.in_attack(u), "tylko atak")
	assert_eq([Strength.unit_power(u), Strength.defense_power(u)], [0, 0], "siła 0 jak jednostki bez walki")
	assert_true(BattleConfig.MANTLET_UNITS.has(u) and not BattleConfig.HUNT_TARGETS.has(u), "Kot osłania, nie machina")
	for other in UnitTypes.count():
		assert_true(other == u or PixelIcons.UNITS[u] != PixelIcons.UNITS[other], "własna ikona")
	assert_eq([TechTree.tech_name("A32"), TechTree.age("A32"), TechTree.branch("A32")], ["Petarda", 4, TechTree.Branch.ATTACK], "A32")
	assert_eq(TechTree.requires("A32"), ["A16"] as Array[String], "A32 wymaga A16")
	assert_eq(ResearchConfig.tech_cost("A32")[R.GOLD], 0, "bez złota (ADR 0175)")
	return true


func test_recruit_needs_age_tech_and_powder() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(grid.keep_spot(64).position, K.MANOR, 16)
	var forge := grid.place(grid.spot_near(Vector2i(8, 8), K.FORGE, 40), K.FORGE, 16)
	var rec := Recruitment.new()
	var done := _research(["A16", "A32"])
	assert_eq(rec.availability(U.PETARDIER, grid, done, 3), Recruitment.Result.WRONG_AGE, "w epoce IV nie")
	assert_eq(rec.availability(U.PETARDIER, grid, _research(["A16"]), 4), Recruitment.Result.NEEDS_TECH, "bez A32 nie")
	var e := Economy.new(T0)
	e.amounts[R.FOOD] = 1000
	var goods := Goods.new(T0)
	goods.amounts[G.IRON] = 5
	goods.amounts[G.POWDER] = 3
	assert_eq(rec.start(U.PETARDIER, forge, Recruitment.NEW_SQUAD, grid, e, goods, done, 4, T0), Recruitment.Result.NO_GOODS, "za mało prochu")
	goods.amounts[G.POWDER] = 4
	assert_eq(rec.start(U.PETARDIER, forge, Recruitment.NEW_SQUAD, grid, e, goods, done, 4, T0), Recruitment.Result.OK, "4 prochu")
	return true


func test_manoeuvres() -> bool:
	var can: Array[int] = []
	for m in AttackPlan.MANOEUVRE_NAMES.size():
		if AttackPlan.unit_can(m, U.PETARDIER):
			can.append(m)
	assert_eq(can, [M.FRONTAL, M.RAM_GATE] as Array[int], "Szturm frontalny i Taranowanie bramy")
	return true


# --- Petarda --------------------------------------------------------------------------------------------

func test_blast_hits_gate_once_and_kills_petardier() -> bool:
	var setup := _castle()
	var b := _at_gate(setup, [[U.PETARDIER, 2]])
	var gate := b.structures[setup[2] as int]
	var key := Battle._squad_key(SIDE.ATTACKER, 1)
	var morale := b.squad_morale(SIDE.ATTACKER, 1)
	var f := b.fighters[0]
	b._default_act(f)
	var lost := gate.max_hp - gate.hp
	assert_true(lost >= 540 and lost <= 660, "600 ±10%%: %d" % lost)
	assert_true(not f.alive(), "ginie w wybuchu")
	assert_eq(int(b._sq_dead.get(key, 0)), 1, "liczy się jak strata")
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), morale, "morale bez zmian")
	assert_true(b.fighters[1].alive(), "drugi stoi obok i żyje")
	return true


## Gdy brama padnie, następny jej nie wysadza: bez żywej bramy stoi i czeka.
func test_stands_without_gate() -> bool:
	var setup := _castle()
	var b := _at_gate(setup, [[U.PETARDIER, 2]])
	b.structures[setup[2] as int].hp = 100
	b._default_act(b.fighters[0])
	assert_true(b.structures[setup[2] as int].hp <= 0, "brama padła")
	b._default_act(b.fighters[1])
	assert_true(b.fighters[1].alive(), "bez bramy nie wybucha")
	return true


func test_only_gates_and_barbican() -> bool:
	for kind in BuildingTypes.NAMES.size():
		assert_eq(Battle.structure_damage(U.PETARDIER, kind), 600 if kind == K.GATE or kind == K.BARBICAN else 0,
				BuildingTypes.NAMES[kind])
	return true


func test_barbican_first() -> bool:
	var setup := _castle(true)
	var b := _battle(setup, [[U.PETARDIER, 1]])
	_put(b.fighters[0], setup[1] as Vector2i + Vector2i(1, -4))
	for i in BattleConfig.TICK_HZ * 20:
		b.step()
	assert_true(not b.fighters[0].alive(), "wybuchł")
	var barbican := b.structures[setup[3] as int]
	assert_true(barbican.hp < barbican.max_hp, "Barbakan oberwał")
	assert_eq(b.structures[setup[2] as int].hp, b.structures[setup[2] as int].max_hp, "brama cała")
	return true


## Brony (O7) petarda nie omija: brama wraca z połową HP, a nadwyżka obrażeń przepada.
func test_portcullis_stops_petard() -> bool:
	var setup := _castle()
	var b := _at_gate(setup, [[U.PETARDIER, 1]])
	b.apply_research(SIDE.DEFENDER, _research(["O7"]))
	var gate := b.structures[setup[2] as int]
	gate.hp = 1
	b._default_act(b.fighters[0])
	assert_true(gate.portcullis, "opadła brona")
	assert_eq(gate.hp, gate.max_hp * BattleConfig.O7_PORTCULLIS_HP_PERCENT / 100, "pełna brona")
	return true


## Taranowanie na wskazany mur: petarda go nie ruszy, więc Petardier idzie do bramy i tam wybucha.
func test_plan_with_wrong_target_goes_to_gate() -> bool:
	var setup := _castle()
	var b := _battle(setup, [[U.PETARDIER, 1]])
	var p := AttackPlan.new()
	p.add(1, M.RAM_GATE, (setup[0] as BuildGrid).buildings[(setup[0] as BuildGrid).manor_id()].position)
	b.set_plan(p)
	_put(b.fighters[0], setup[1] as Vector2i + Vector2i(1, -4))
	for i in BattleConfig.TICK_HZ * 20:
		b.step()
	var gate := b.structures[setup[2] as int]
	assert_true(not b.fighters[0].alive() and gate.hp < gate.max_hp, "wybuch pod bramą")
	return true


## Mokry proch (#1273): Petardier czeka przy bramie, aż wyschnie, a z fosy wychodzi na suchą kratkę.
func test_wet_powder_waits() -> bool:
	var setup := _castle()
	var b := _at_gate(setup, [[U.PETARDIER, 1]])
	var f := b.fighters[0]
	var gate := b.structures[setup[2] as int]
	f.wet = 30
	b._default_act(f)
	assert_true(f.alive() and gate.hp == gate.max_hp, "z mokrym prochem nie wybucha")
	b.water_moat[f.cell()] = 1
	assert_true(b._dry_spot(f, gate) != Vector2i(-1, -1), "jest sucha kratka przy bramie")
	for i in BattleConfig.TICK_HZ * 10:
		b._default_act(f)
	assert_true(f.alive() and not b._in_water(f.cell()), "wyszedł z wody")
	f.wet = 0
	b._default_act(f)
	assert_true(not f.alive() and gate.hp < gate.max_hp, "suchy proch: wybuch")
	assert_true(BattleConfig.WET_POWDER_UNITS.has(U.PETARDIER), "proch moknie")
	return true


# --- Determinizm i serwer -------------------------------------------------------------------------------

func test_same_seed_same_battle() -> bool:
	var sums: Array = []
	for seed_value: int in [5, 5, 6]:
		var setup := _castle(true)
		var b := _battle(setup, [[U.PETARDIER, 6], [U.MUSKETEER, 5]], [[U.ARCHER, 4]], seed_value)
		var winner := b.run(BattleConfig.TICK_HZ * 120)
		sums.append([winner, b.tick, b.checksum(), b.structures[setup[3] as int].hp])
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama bitwa")
	assert_true(sums[0] != sums[2], "inny seed, inna bitwa")
	return true


func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.PETARDIER_SIM_VERSION, 2900, "wydanie 0.29.0")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("UNIT_COUNT = %d" % (U.PETARDIER + 1)) and sql.contains("as $$ select 60 $$"), "60 rodzajów")
	assert_true(sql.contains("\"A32\": [4, [\"A16\"]]"), "A32 w drzewku serwera")
	assert_true(sql.contains("[4, \"A32\", %d]]" % K.FORGE), "reguła: epoka V, A32, Kuźnia")
	assert_true(sql.contains("between 0 and %d" % U.PETARDIER), "siła obrony zna Petardiera")
	assert_true(sql.contains("= %d) then" % U.PETARDIER) and sql.contains("sim_version < %d" % BattleConfig.PETARDIER_SIM_VERSION),
			"bramka wersji symulacji")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	for code: String in ["unsupported_version", "unit_locked", "unit_age", "unit_no_goods", "research_locked", "research_age"]:
		assert_true(test.contains(code), "pgTAP: %s" % code)
	return true
