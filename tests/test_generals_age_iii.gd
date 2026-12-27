extends TestCase
## Generałowie epoki III (#789): Mistrz oblężniczy (artyleria w umocnienia), Kasztelan (umocnienia i morale obrońcy
## nie niżej niż 50), Mistrz kuszników (Kusznik) i sklepowy Komtur (ciężka piechota: życie i morale). Dostępni dopiero
## od epoki III, każda premia z generałem i bez, determinizm.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const G := Generals.Kind
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)


func _general(kind: int) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	return g


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate_core(1337))


func _battle(attackers: Array, defenders: Array = [], seed_value: int = 1) -> Battle:
	var grid := _grid()
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int, unit: int = -1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and (unit < 0 or f.unit == unit):
			return f
	return null


## Donżon z palisadą, wałem, bramą, basztą i Kopcem.
func _castle() -> Dictionary:
	var grid := _grid()
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	var gx := ring.position.x + 4
	var gate := grid.place(Rect2i(gx, ring.end.y - 1, 3, 1), K.GATE, 1)
	var pal := grid.place(Rect2i(ring.position.x, ring.position.y, 1, 1), K.PALISADE, 1)
	var rampart := grid.place(Rect2i(ring.position.x + 1, ring.position.y, 1, 1), K.RAMPART, 1)
	var tower := grid.place(Rect2i(ring.end.x + 2, ring.position.y, 1, 1), K.TOWER, 1)
	var mound := grid.place(Rect2i(ring.end.x + 2, ring.end.y + 2, 2, 2), K.MOUND, 1)
	return {"grid": grid, "keep": keep, "gate": gate, "pal": pal, "rampart": rampart, "tower": tower, "mound": mound}


func test_only_from_age_iii() -> bool:
	var gs := Generals.new()
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100000
	for k in [G.SIEGE_MASTER, G.CASTELLAN, G.CROSSBOW_MASTER, G.COMMANDER]:
		assert_eq(Generals.KIND_AGE[k], 2, "rodzaj %d z epoki III" % k)
		assert_true(not gs.recruitable(1).has(k), "w epoce II nie do wzięcia: %d" % k)
		assert_eq(gs.recruit_problem(k, 1, e), Generals.Result.UNKNOWN, "w epoce II nie ma takiego generała: %d" % k)
	assert_eq(gs.recruitable(2).slice(-3), [G.SIEGE_MASTER, G.CASTELLAN, G.CROSSBOW_MASTER] as Array[int],
			"w epoce III trzech zwykłych")
	assert_eq(Generals.kinds_in_age(2), [G.SIEGE_MASTER, G.CASTELLAN, G.CROSSBOW_MASTER, G.COMMANDER] as Array[int],
			"Komtur na końcu panelu")
	assert_eq(gs.recruit_problem(G.COMMANDER, 2, e), Generals.Result.SHOP_ONLY, "Komtur tylko z Targu")
	assert_eq(gs.recruit(G.CASTELLAN, 2, e), Generals.Result.OK, "Kasztelan w epoce III")
	assert_eq(Generals.GIVEN_NAMES.slice(8, 12), ["Iven", "Joren", "Kael", "Lorn"] as Array[String], "imiona z planu")
	assert_eq(Generals.specs(G.CROSSBOW_MASTER), [Generals.Spec.ATTACK, Generals.Spec.DEFENSE] as Array[int],
			"Mistrz kuszników od ataku i obrony")
	assert_eq(Generals.specs(G.CASTELLAN), [Generals.Spec.DEFENSE] as Array[int], "Kasztelan od obrony")
	return true


func test_siege_master_artillery_vs_fortifications() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var b := Battle.create_squads(grid, castle["keep"], [[U.BALLISTA, 1], [U.MANGONEL, 1], [U.AXE_WARRIOR, 1]], [],
			SPAWN, 1)
	var ballista := _first(b, SIDE.ATTACKER, U.BALLISTA)
	var mangonel := _first(b, SIDE.ATTACKER, U.MANGONEL)
	var axe := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
	var plain := {}
	for key in ["gate", "pal", "rampart", "tower", "keep", "mound"]:
		var s: Battle.Structure = b.structures[castle[key]]
		plain[key] = [b.structure_hit(ballista, s), b.area_structure_hit(mangonel, s), b.structure_hit(axe, s)]
	b.set_general(SIDE.ATTACKER, _general(G.SIEGE_MASTER))
	for key in ["gate", "pal", "rampart", "tower"]:
		var s: Battle.Structure = b.structures[castle[key]]
		var p: Array = plain[key]
		assert_true(int(p[0]) > 0, "Balista bije %s" % key)
		assert_eq(b.structure_hit(ballista, s), int(p[0]) * Generals.SIEGE_MASTER_PERCENT / 100, "Balista +20%%: %s" % key)
		assert_eq(b.area_structure_hit(mangonel, s), int(p[1]) * Generals.SIEGE_MASTER_PERCENT / 100,
				"obszar Mangoneli +20%%: %s" % key)
		assert_eq(b.structure_hit(axe, s), int(p[2]), "piechota bez premii: %s" % key)
	for key in ["keep", "mound"]:
		var s: Battle.Structure = b.structures[castle[key]]
		var p: Array = plain[key]
		assert_eq(b.structure_hit(ballista, s), int(p[0]), "bez premii poza umocnieniami: %s" % key)
		assert_eq(b.area_structure_hit(mangonel, s), int(p[1]), "obszar bez premii: %s" % key)
	return true


func test_castellan_fortifies_and_holds_morale() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var b := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 2]], [[U.ARCHER, 2]], SPAWN, 1)
	var hp := {}
	for key in ["gate", "pal", "rampart", "tower", "keep", "mound"]:
		hp[key] = b.structures[castle[key]].max_hp
	var a := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 2]], [[U.ARCHER, 2]], SPAWN, 1)
	a.set_general(SIDE.ATTACKER, _general(G.CASTELLAN))
	assert_eq(a.structures[castle["gate"]].max_hp, hp["gate"], "w ataku nie wzmacnia cudzej bramy")
	a.add_side_morale(SIDE.DEFENDER, -100)
	assert_eq(a.squad_morale(SIDE.DEFENDER, _first(a, SIDE.DEFENDER).squad), 0, "w ataku nie trzyma morale obrońcy")
	b.set_general(SIDE.DEFENDER, _general(G.CASTELLAN))
	for key in ["gate", "pal", "rampart", "tower"]:
		var s: Battle.Structure = b.structures[castle[key]]
		assert_eq(s.max_hp, int(hp[key]) * Generals.CASTELLAN_HP_PERCENT / 100, "+10%% wytrzymałości: %s" % key)
		assert_eq(s.hp, s.max_hp, "pełna wytrzymałość: %s" % key)
	assert_eq(b.structures[castle["keep"]].max_hp, hp["keep"], "donżon bez premii")
	assert_eq(b.structures[castle["mound"]].max_hp, hp["mound"], "Kopiec bez premii")
	var crew := _first(b, SIDE.DEFENDER)
	b.add_side_morale(SIDE.DEFENDER, -100)
	assert_eq(b.squad_morale(SIDE.DEFENDER, crew.squad), Generals.CASTELLAN_MORALE_MIN, "morale obrońcy nie spada poniżej 50")
	b.add_squad_morale(SIDE.DEFENDER, crew.squad, -30)
	assert_eq(b.squad_morale(SIDE.DEFENDER, crew.squad), Generals.CASTELLAN_MORALE_MIN, "także jednego oddziału")
	assert_true(not b.routed(crew), "załoga nie ucieka")
	b.add_side_morale(SIDE.ATTACKER, -100)
	assert_eq(b.squad_morale(SIDE.ATTACKER, _first(b, SIDE.ATTACKER).squad), 0, "atakujący bez progu")
	return true


func test_crossbow_master_crossbowmen() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var b := Battle.create_squads(grid, castle["keep"], [[U.CROSSBOWMAN, 1], [U.ARCHER, 1]],
			[[U.CROSSBOWMAN, 1], [U.AXE_WARRIOR, 1]], SPAWN, 1)
	var cb := _first(b, SIDE.ATTACKER, U.CROSSBOWMAN)
	var archer := _first(b, SIDE.ATTACKER, U.ARCHER)
	var enemy := _first(b, SIDE.DEFENDER, U.AXE_WARRIOR)
	var wall_cb := _first(b, SIDE.DEFENDER, U.CROSSBOWMAN)
	wall_cb.wall = castle["tower"]
	var pal: Battle.Structure = b.structures[castle["pal"]]
	var unit := b.unit_damage(cb, enemy)
	var building := b.structure_hit(cb, pal)
	var arrow := b.unit_damage(archer, enemy)
	var from_tower := b.unit_damage(wall_cb, cb)
	b.set_general(SIDE.ATTACKER, _general(G.CROSSBOW_MASTER))
	assert_eq(b.unit_damage(cb, enemy), unit * Generals.CROSSBOW_MASTER_PERCENT / 100, "Kusznik +15% w jednostki")
	assert_eq(b.structure_hit(cb, pal), building * Generals.CROSSBOW_MASTER_PERCENT / 100, "Kusznik +15% w budynki")
	assert_eq(b.unit_damage(archer, enemy), arrow, "Łucznik bez premii")
	assert_eq(b.unit_damage(wall_cb, cb), from_tower, "Kusznik obrońcy bez premii")
	b.set_general(SIDE.DEFENDER, _general(G.CROSSBOW_MASTER))
	assert_eq(b.unit_damage(wall_cb, cb), from_tower * Generals.CROSSBOW_MASTER_PERCENT / 100,
			"Kusznik obrońcy w baszcie +15%")
	return true


func test_commander_heavy_hp_and_morale() -> bool:
	var b := _battle([[U.SHIELDBEARER, 1], [U.AXE_WARRIOR, 1]], [[U.SHIELDBEARER, 1]])
	var heavy := _first(b, SIDE.ATTACKER, U.SHIELDBEARER)
	var light := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
	var enemy := _first(b, SIDE.DEFENDER)
	var base := heavy.hp
	b.set_general(SIDE.ATTACKER, _general(G.COMMANDER))
	assert_eq(heavy.hp, base * Generals.COMMANDER_HP_PERCENT / 100, "ciężka piechota +10% życia")
	assert_eq(b.max_hp_of(heavy), heavy.hp, "pełne życie")
	assert_eq(light.hp, UnitTypes.hp(U.AXE_WARRIOR), "lekka piechota bez premii")
	assert_eq(enemy.hp, base, "wróg bez premii")
	assert_eq(b.squad_morale(SIDE.ATTACKER, heavy.squad), BattleConfig.MORALE_START + Generals.COMMANDER_MORALE,
			"ciężki oddział +10 morale")
	assert_eq(b.squad_morale(SIDE.ATTACKER, light.squad), BattleConfig.MORALE_START, "lekki oddział bez morale")
	assert_eq(b.squad_morale(SIDE.DEFENDER, enemy.squad), BattleConfig.MORALE_START, "wróg bez morale")
	var d := _battle([[U.AXE_WARRIOR, 1]], [[U.SHIELDBEARER, 1]])
	d.set_general(SIDE.DEFENDER, _general(G.COMMANDER))
	assert_eq(_first(d, SIDE.DEFENDER).hp, base * Generals.COMMANDER_HP_PERCENT / 100, "także w obronie")
	return true


func test_generals_change_battle_deterministically() -> bool:
	var mixed := [[U.CROSSBOWMAN, 3], [U.SHIELDBEARER, 4], [U.TREBUCHET, 1], [U.AXE_WARRIOR, 3]]
	# z samym Trebuszem i piechotą brama pada wcześniej i bitwa kończy się inaczej (w mieszanej armii pada i tak)
	var siege := [[U.TREBUCHET, 1], [U.AXE_WARRIOR, 3]]
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var crew := [[U.CROSSBOWMAN, 4], [U.AXE_WARRIOR, 3]]
	for c: Array in [[siege, SIDE.ATTACKER, G.SIEGE_MASTER], [mixed, SIDE.ATTACKER, G.CROSSBOW_MASTER],
			[mixed, SIDE.ATTACKER, G.COMMANDER], [mixed, SIDE.DEFENDER, G.CASTELLAN],
			[mixed, SIDE.DEFENDER, G.CROSSBOW_MASTER]]:
		var army: Array = c[0]
		var plain := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
		var led := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
		var again := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
		led.set_general(int(c[1]), _general(int(c[2])))
		again.set_general(int(c[1]), _general(int(c[2])))
		plain.run()
		led.run()
		again.run()
		assert_true(led.checksum() != plain.checksum(), "inny przebieg z generałem %d" % int(c[2]))
		assert_eq(again.checksum(), led.checksum(), "ten sam seed i generał %d: ten sam przebieg" % int(c[2]))
	return true
