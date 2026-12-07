extends TestCase
## Unikalni generałowie Sezonu 2 (#826, ADR 0115): nagroda draftu top 4, bez werbunku w Dworze, w rezerwie po
## odprawie jak generał ze sklepu. Perki w symulacji (Mistrz łuku, Mistrz ognia, Strażnik bramy, Mistrz tarcz), każdy
## z generałem i bez, determinizm i zgodność z serwerem (katalog, Edge Function, bramka wersji symulacji).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const G := Generals.Kind
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const UNIQUE: Array[int] = [Generals.Kind.BOW_MASTER, Generals.Kind.FIRE_LORD, Generals.Kind.GATE_WARDEN,
	Generals.Kind.SHIELD_MASTER]
const MIGRATION := "res://supabase/migrations/20261224100000_unique_generals.sql"
const CATALOG := "res://supabase/migrations/20261224110000_unique_generals_catalog.sql"
const RULERS_EDGE := "res://supabase/functions/rulers/index.ts"


func _general(kind: int) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	return g


func _rich() -> Economy:
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100000
	return e


func _first(b: Battle, side: int, unit: int = -1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and (unit < 0 or f.unit == unit):
			return f
	return null


## Donżon z palisadą i bramą.
func _castle() -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	var gate := grid.place(Rect2i(ring.position.x + 4, ring.end.y - 1, 3, 1), K.GATE, 1)
	var pal := grid.place(Rect2i(ring.position.x, ring.position.y, 1, 1), K.PALISADE, 1)
	var tower := grid.place(Rect2i(ring.end.x + 2, ring.position.y, 1, 1), K.TOWER, 1)
	return {"grid": grid, "keep": keep, "gate": gate, "pal": pal, "tower": tower}


func test_unique_kinds_and_rules() -> bool:
	var found: Array[int] = []
	for k in Generals.count():
		if Generals.is_unique(k):
			found.append(k)
	assert_eq(found, UNIQUE, "unikalni to rodzaje 12–15")
	var gs := Generals.new()
	var e := _rich()
	for k in UNIQUE:
		assert_eq(Generals.KIND_AGE[k], 0, "rodzaj %d z epoki I" % k)
		assert_true(not Generals.is_shop(k) and Generals.is_kept(k), "rodzaj %d nie ze sklepu, ale zostaje" % k)
		for age in 6:
			assert_true(not Generals.kinds_in_age(age).has(k), "rodzaj %d poza zakładkami epok" % k)
			assert_true(not gs.recruitable(age).has(k), "rodzaj %d bez werbunku" % k)
		assert_eq(gs.recruit_problem(k, 0, e), Generals.Result.REWARD_ONLY, "rodzaj %d tylko z draftu" % k)
		assert_eq(gs.recruit(k, 0, e), Generals.Result.REWARD_ONLY, "werbunek odmówiony: %d" % k)
	assert_eq(Generals.MESSAGES[Generals.Result.REWARD_ONLY], "Tego generała zdobywa się w drafcie", "komunikat")
	assert_eq(Generals.full_name(G.BOW_MASTER), "Maren, Mistrz łuku", "imię i tytuł")
	return true


## Generał z draftu dochodzi bez opłaty na wolne miejsce albo do rezerwy; po odprawie wraca do rezerwy.
func test_add_unique_roster_and_reserve() -> bool:
	var gs := Generals.new()
	var e := _rich()
	var gold := e.amounts[EconomyConfig.Res.GOLD]
	assert_eq(gs.add_unique(G.CHIEF), Generals.Result.UNKNOWN, "zwykły generał nie z draftu")
	assert_eq(gs.add_unique(G.BOW_MASTER), Generals.Result.OK, "pierwszy unikalny")
	assert_eq(gs.add_unique(G.BOW_MASTER), Generals.Result.TAKEN, "drugi raz nie")
	assert_true(gs.has_general(G.BOW_MASTER), "na miejscu")
	assert_eq(gs.get_general(G.BOW_MASTER).level, 1, "od poziomu 1")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], gold, "bez opłaty")
	gs.recruit(G.CHIEF, 0, e)
	gs.recruit(G.HUNTSMAN, 0, e)
	assert_eq(gs.add_unique(G.GATE_WARDEN), Generals.Result.OK, "pełny skład")
	assert_true(not gs.has_general(G.GATE_WARDEN) and gs.reserved(G.GATE_WARDEN) != null, "do rezerwy")
	assert_eq(gs.unique_owned(), [G.BOW_MASTER, G.GATE_WARDEN] as Array[int], "posiadani unikalni")
	assert_eq(gs.dismiss(G.BOW_MASTER), Generals.Result.OK, "odprawa")
	assert_true(gs.reserved(G.BOW_MASTER) != null, "odprawiony czeka w rezerwie")
	var back := Generals.new()
	assert_eq(back.load_data(JSON.parse_string(JSON.stringify(gs.save_data())) as Dictionary), 0, "zapis bez strat")
	assert_eq(back.unique_owned(), gs.unique_owned(), "unikalni po wczytaniu")
	return true


## Rodzaje 12–15 jak w katalogu na serwerze, w Edge Function `rulers` i w bramce wersji symulacji.
func test_matches_server() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var catalog := FileAccess.get_file_as_string(CATALOG)
	var edge := FileAccess.get_file_as_string(RULERS_EDGE)
	assert_true(sql.contains("select array[12, 13, 14, 15]"), "private.unique_general_kinds")
	assert_true(edge.contains("new Set([12, 13, 14, 15])"), "Edge Function rulers")
	for k in UNIQUE:
		assert_true(catalog.contains("(%d, %d, false)" % [k, Generals.KIND_AGE[k]]), "katalog: rodzaj %d" % k)
	assert_eq(BattleConfig.UNIQUE_GENERALS_SIM_VERSION, 1200, "wydanie 0.12.0")
	assert_true(BattleConfig.UNIQUE_GENERALS_SIM_VERSION > AttackSide.SECOND_SIM_VERSION, "nowsza niż drugi start")
	assert_true(sql.contains("UNIQUE_GENERALS_SIM_VERSION")
			and sql.contains("sim_version < %d" % BattleConfig.UNIQUE_GENERALS_SIM_VERSION), "bramka wersji symulacji")
	assert_true(sql.contains("'general_not_owned'"), "atak z niezdobytym: general_not_owned")
	return true


func test_bow_master_archers_and_javelins() -> bool:
	var castle := _castle()
	var b := Battle.create_squads(castle["grid"], castle["keep"],
			[[U.ARCHER, 1], [U.REFLEX_ARCHER, 1], [U.JAVELINEER, 1], [U.CROSSBOWMAN, 1]], [[U.AXE_WARRIOR, 1]], SPAWN, 1)
	var enemy := _first(b, SIDE.DEFENDER)
	var pal: Battle.Structure = b.structures[castle["pal"]]
	var plain := {}
	for u: int in [U.ARCHER, U.REFLEX_ARCHER, U.JAVELINEER, U.CROSSBOWMAN]:
		var f := _first(b, SIDE.ATTACKER, u)
		plain[u] = [b.unit_damage(f, enemy), b.structure_hit(f, pal)]
	b.set_general(SIDE.ATTACKER, _general(G.BOW_MASTER))
	for u: int in BattleConfig.BOW_MASTER_UNITS:
		var f := _first(b, SIDE.ATTACKER, u)
		var p: Array = plain[u]
		assert_true(int(p[0]) > 0, "jednostka %d bije" % u)
		assert_eq(b.unit_damage(f, enemy), int(p[0]) * Generals.BOW_MASTER_PERCENT / 100, "+15%% w jednostki: %d" % u)
		assert_eq(b.structure_hit(f, pal), int(p[1]) * Generals.BOW_MASTER_PERCENT / 100, "+15%% w budynki: %d" % u)
	var cb := _first(b, SIDE.ATTACKER, U.CROSSBOWMAN)
	assert_eq(b.unit_damage(cb, enemy), int(plain[U.CROSSBOWMAN][0]), "Kusznik bez premii")
	return true


func test_fire_lord_fire_raiser_vs_buildings() -> bool:
	var castle := _castle()
	var b := Battle.create_squads(castle["grid"], castle["keep"], [[U.FIRE_RAISER, 1], [U.AXE_WARRIOR, 1]],
			[[U.AXE_WARRIOR, 1]], SPAWN, 1)
	var fire := _first(b, SIDE.ATTACKER, U.FIRE_RAISER)
	var axe := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
	var enemy := _first(b, SIDE.DEFENDER)
	var pal: Battle.Structure = b.structures[castle["pal"]]
	var building := b.structure_hit(fire, pal)
	var unit := b.unit_damage(fire, enemy)
	var axe_hit := b.structure_hit(axe, pal)
	b.set_general(SIDE.ATTACKER, _general(G.FIRE_LORD))
	assert_true(building > 0, "Podpalacz bije palisadę")
	assert_eq(b.structure_hit(fire, pal), building * Generals.FIRE_LORD_PERCENT / 100, "+25% w budynki")
	assert_eq(b.unit_damage(fire, enemy), unit, "w jednostki bez premii")
	assert_eq(b.structure_hit(axe, pal), axe_hit, "inni bez premii")
	return true


func test_gate_warden_gate_hp() -> bool:
	var castle := _castle()
	var plain := Battle.create_squads(castle["grid"], castle["keep"], [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	var gate_hp := plain.structures[castle["gate"]].max_hp
	var pal_hp := plain.structures[castle["pal"]].max_hp
	var led := Battle.create_squads(castle["grid"], castle["keep"], [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	led.set_general(SIDE.DEFENDER, _general(G.GATE_WARDEN))
	var gate: Battle.Structure = led.structures[castle["gate"]]
	assert_eq(gate.max_hp, gate_hp * Generals.GATE_WARDEN_HP_PERCENT / 100, "brama +25%")
	assert_eq(gate.hp, gate.max_hp, "pełna wytrzymałość")
	assert_eq(led.structures[castle["pal"]].max_hp, pal_hp, "palisada bez premii")
	var attacker := Battle.create_squads(castle["grid"], castle["keep"], [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	attacker.set_general(SIDE.ATTACKER, _general(G.GATE_WARDEN))
	assert_eq(attacker.structures[castle["gate"]].max_hp, gate_hp, "w ataku nie wzmacnia cudzej bramy")
	return true


func test_shield_master_vs_arrows() -> bool:
	var castle := _castle()
	var b := Battle.create_squads(castle["grid"], castle["keep"], [[U.SHIELDBEARER, 1], [U.AXE_WARRIOR, 1]],
			[[U.ARCHER, 1], [U.AXE_WARRIOR, 1]], SPAWN, 1)
	var shield := _first(b, SIDE.ATTACKER, U.SHIELDBEARER)
	var axe := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
	var archer := _first(b, SIDE.DEFENDER, U.ARCHER)
	var melee := _first(b, SIDE.DEFENDER, U.AXE_WARRIOR)
	var arrow := b.unit_damage(archer, shield)
	var cut := b.unit_damage(melee, shield)
	var arrow_axe := b.unit_damage(archer, axe)
	b.set_general(SIDE.ATTACKER, _general(G.SHIELD_MASTER))
	assert_true(arrow > 0, "strzała rani Tarczownika")
	assert_eq(b.unit_damage(archer, shield), arrow * Generals.SHIELD_MASTER_ARROW_PERCENT / 100, "−20% od strzał")
	assert_eq(b.unit_damage(melee, shield), cut, "wręcz bez zmian")
	assert_eq(b.unit_damage(archer, axe), arrow_axe, "inni bez osłony")
	var other := Battle.create_squads(castle["grid"], castle["keep"], [[U.SHIELDBEARER, 1]], [[U.ARCHER, 1]], SPAWN, 1)
	other.set_general(SIDE.DEFENDER, _general(G.SHIELD_MASTER))
	assert_eq(other.unit_damage(_first(other, SIDE.DEFENDER), _first(other, SIDE.ATTACKER)), arrow,
			"osłania tylko swoich")
	return true


func test_unique_generals_change_battle_deterministically() -> bool:
	var castle := _castle()
	var army := [[U.ARCHER, 3], [U.SHIELDBEARER, 3], [U.AXE_WARRIOR, 3]]
	var crew := [[U.ARCHER, 3], [U.AXE_WARRIOR, 2]]
	# z samymi Podpalaczami i małą załogą ogień dosięga budynków (w mieszanej armii bitwę kończą inni)
	var fire := [[U.FIRE_RAISER, 6]]
	var fire_crew := [[U.AXE_WARRIOR, 1]]
	for c: Array in [[army, crew, SIDE.ATTACKER, G.BOW_MASTER], [fire, fire_crew, SIDE.ATTACKER, G.FIRE_LORD],
			[army, crew, SIDE.DEFENDER, G.GATE_WARDEN], [army, crew, SIDE.ATTACKER, G.SHIELD_MASTER]]:
		var plain := Battle.create_squads(castle["grid"], castle["keep"], c[0] as Array, c[1] as Array, SPAWN, 7)
		var led := Battle.create_squads(castle["grid"], castle["keep"], c[0] as Array, c[1] as Array, SPAWN, 7)
		var again := Battle.create_squads(castle["grid"], castle["keep"], c[0] as Array, c[1] as Array, SPAWN, 7)
		led.set_general(int(c[2]), _general(int(c[3])))
		again.set_general(int(c[2]), _general(int(c[3])))
		plain.run()
		led.run()
		again.run()
		assert_true(led.checksum() != plain.checksum(), "inny przebieg z generałem %d" % int(c[3]))
		assert_eq(again.checksum(), led.checksum(), "ten sam seed i generał %d: ten sam przebieg" % int(c[3]))
	return true
