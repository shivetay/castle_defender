extends TestCase
## Generałowie epoki II (#600): Mistrz konnicy (szarża Kopijnika), Mistrz taranów (Taran w bramę, osłona Kota),
## Strażnik motte (baszta przy Kopcu i Kopiec, kolce fosy, strzelcy na baszcie i Kopcu) i sklepowy Rycerz najemny
## (ciężka piechota +10% życia). Dostępni dopiero od epoki II, każda premia z generałem i bez, determinizm.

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
	return BuildGrid.new(TerrainMap.generate(1337))


func _battle(attackers: Array, defenders: Array = [], seed_value: int = 1) -> Battle:
	var grid := _grid()
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int, unit: int = -1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and (unit < 0 or f.unit == unit):
			return f
	return null


## Donżon z palisadą, bramą, basztą przy Kopcu i samotną basztą.
func _castle() -> Dictionary:
	var grid := _grid()
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	var gx := ring.position.x + 4
	var gate := grid.place(Rect2i(gx, ring.end.y - 1, 3, 1), K.GATE, 1)
	var pal := grid.place(Rect2i(ring.position.x, ring.position.y, 1, 1), K.PALISADE, 1)
	var tower := grid.place(Rect2i(ring.end.x + 2, ring.position.y, 1, 1), K.TOWER, 1)
	var mound := grid.place(Rect2i(ring.end.x + 3, ring.position.y, 2, 2), K.MOUND, 1)
	var lone := grid.place(Rect2i(ring.end.x + 2, ring.end.y + 2, 1, 1), K.TOWER, 1)
	return {"grid": grid, "keep": keep, "gate": gate, "pal": pal, "tower": tower, "mound": mound, "lone": lone}


func test_only_from_age_ii() -> bool:
	var gs := Generals.new()
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100000
	for k in [G.CAVALRY_MASTER, G.RAM_MASTER, G.MOTTE_WARDEN, G.MERCENARY_KNIGHT]:
		assert_eq(Generals.KIND_AGE[k], 1, "rodzaj %d z epoki II" % k)
		assert_true(not gs.recruitable(0).has(k), "w epoce I nie do wzięcia: %d" % k)
		assert_eq(gs.recruit_problem(k, 0, e), Generals.Result.UNKNOWN, "w epoce I nie ma takiego generała: %d" % k)
	assert_eq(gs.recruitable(1).slice(-3), [G.CAVALRY_MASTER, G.RAM_MASTER, G.MOTTE_WARDEN] as Array[int],
			"w epoce II trzech zwykłych")
	assert_eq(gs.recruit_problem(G.MERCENARY_KNIGHT, 1, e), Generals.Result.SHOP_ONLY, "Rycerz tylko z Targu")
	assert_eq(gs.recruit(G.MOTTE_WARDEN, 1, e), Generals.Result.OK, "Strażnik motte w epoce II")
	assert_eq(Generals.GIVEN_NAMES.slice(4, 8), ["Evar", "Fenn", "Garr", "Hale"] as Array[String], "imiona z planu")
	return true


func test_cavalry_master_charge() -> bool:
	var b := _battle([[U.LANCER, 1], [U.RIDER, 1]], [[U.AXE_WARRIOR, 1]])
	var lancer := _first(b, SIDE.ATTACKER, U.LANCER)
	var rider := _first(b, SIDE.ATTACKER, U.RIDER)
	var axe := _first(b, SIDE.DEFENDER)
	var charge := b.unit_damage(lancer, axe)
	var plain_rider := b.unit_damage(rider, axe)
	b.set_general(SIDE.ATTACKER, _general(G.CAVALRY_MASTER))
	assert_eq(b.unit_damage(lancer, axe), charge * Generals.CAVALRY_CHARGE_PERCENT / 100, "szarża +15%")
	assert_eq(b.unit_damage(rider, axe), plain_rider, "Jeździec bez szarży bez premii")
	lancer.charged = true
	var after := b.unit_damage(lancer, axe)
	var c := _battle([[U.LANCER, 1]], [[U.AXE_WARRIOR, 1]])
	var l2 := _first(c, SIDE.ATTACKER)
	l2.charged = true
	assert_eq(after, c.unit_damage(l2, _first(c, SIDE.DEFENDER)), "po szarży bez premii")
	return true


func test_ram_master_gate_and_mantlet() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var b := Battle.create_squads(grid, castle["keep"], [[U.RAM, 1], [U.MANTLET, 1], [U.DIGGER, 1]], [], SPAWN, 1)
	var ram := _first(b, SIDE.ATTACKER, U.RAM)
	var gate: Battle.Structure = b.structures[castle["gate"]]
	var plain := b.structure_hit(ram, gate)
	var digger := _first(b, SIDE.ATTACKER, U.DIGGER)
	var mantlet := _first(b, SIDE.ATTACKER, U.MANTLET)
	digger.x = mantlet.x
	digger.y = mantlet.y
	var covered := b.mantlet_damage(digger, 100)
	assert_eq(covered, BattleConfig.MANTLET_PERCENT, "Kot bez generała")
	b.set_general(SIDE.ATTACKER, _general(G.RAM_MASTER))
	assert_true(plain > 0, "Taran bije bramę")
	assert_eq(b.structure_hit(ram, gate), plain * Generals.RAM_GATE_PERCENT / 100, "Taran +20% w bramę")
	assert_eq(b.structure_hit(ram, b.structures[castle["pal"]]), 0, "Taran dalej nie bije muru")
	assert_eq(b.mantlet_damage(digger, 100), BattleConfig.MANTLET_PERCENT * Generals.RAM_MANTLET_PERCENT / 100,
			"Kot osłania o 20% lepiej")
	return true


func test_motte_warden_fortifies_motte() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var b := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 2]], SPAWN, 1)
	var hp := {}
	for key in ["tower", "mound", "lone", "pal"]:
		hp[key] = b.structures[castle[key]].max_hp
	assert_true(b.is_motte(b.structures[castle["tower"]]), "baszta przy Kopcu to motte")
	assert_true(not b.is_motte(b.structures[castle["lone"]]), "samotna baszta nie")
	var a := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 1]], [], SPAWN, 1)
	a.set_general(SIDE.ATTACKER, _general(G.MOTTE_WARDEN))
	assert_eq(a.structures[castle["tower"]].max_hp, hp["tower"], "w ataku nie wzmacnia cudzej baszty")
	var spikes := b.spike_damage(3)
	b.set_general(SIDE.DEFENDER, _general(G.MOTTE_WARDEN))
	assert_eq(b.structures[castle["tower"]].max_hp, hp["tower"] * Generals.MOTTE_HP_PERCENT / 100, "baszta przy Kopcu +15%")
	assert_eq(b.structures[castle["mound"]].max_hp, hp["mound"] * Generals.MOTTE_HP_PERCENT / 100, "Kopiec +15%")
	assert_eq(b.structures[castle["tower"]].hp, b.structures[castle["tower"]].max_hp, "pełna wytrzymałość")
	assert_eq(b.structures[castle["lone"]].max_hp, hp["lone"], "samotna baszta bez premii")
	assert_eq(b.structures[castle["pal"]].max_hp, hp["pal"], "palisada bez premii")
	assert_eq(b.spike_damage(3), spikes * Generals.MOTTE_SPIKE_PERCENT / 100, "kolce fosy +15%")
	# strzelec obrońcy na baszcie przy Kopcu, drugi na palisadzie
	var axe := _first(b, SIDE.ATTACKER)
	var on_tower: Battle.Fighter = null
	var on_wall: Battle.Fighter = null
	for f in b.fighters:
		if f.side == SIDE.DEFENDER:
			if on_tower == null:
				on_tower = f
			else:
				on_wall = f
	on_tower.wall = 0
	var ground := b.unit_damage(on_tower, axe)
	on_tower.wall = castle["tower"]
	on_wall.wall = castle["pal"]
	assert_eq(b.unit_damage(on_tower, axe), ground * Generals.MOTTE_ARCHER_PERCENT / 100, "strzelec na baszcie +10%")
	assert_eq(b.unit_damage(on_wall, axe), ground, "strzelec na palisadzie bez premii")
	on_tower.wall = castle["mound"]
	assert_eq(b.unit_damage(on_tower, axe), ground * Generals.MOTTE_ARCHER_PERCENT / 100, "strzelec na Kopcu +10%")
	return true


func test_mercenary_knight_heavy_hp() -> bool:
	var b := _battle([[U.SHIELDBEARER, 1], [U.AXE_WARRIOR, 1]], [[U.SHIELDBEARER, 1]])
	var heavy := _first(b, SIDE.ATTACKER, U.SHIELDBEARER)
	var light := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
	var enemy := _first(b, SIDE.DEFENDER)
	var base := heavy.hp
	b.set_general(SIDE.ATTACKER, _general(G.MERCENARY_KNIGHT))
	assert_eq(heavy.hp, base * Generals.KNIGHT_HP_PERCENT / 100, "ciężka piechota +10% życia")
	assert_eq(b.max_hp_of(heavy), heavy.hp, "pełne życie")
	assert_eq(light.hp, UnitTypes.hp(U.AXE_WARRIOR), "lekka piechota bez premii")
	assert_eq(enemy.hp, base, "wróg bez premii")
	var d := _battle([[U.AXE_WARRIOR, 1]], [[U.SHIELDBEARER, 1]])
	d.set_general(SIDE.DEFENDER, _general(G.MERCENARY_KNIGHT))
	assert_eq(_first(d, SIDE.DEFENDER).hp, base * Generals.KNIGHT_HP_PERCENT / 100, "także w obronie")
	return true


func test_generals_change_battle_deterministically() -> bool:
	var army := [[U.LANCER, 3], [U.SHIELDBEARER, 4], [U.RAM, 1], [U.MANTLET, 1]]
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var crew := [[U.ARCHER, 4], [U.AXE_WARRIOR, 3]]
	var plain := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
	plain.run()
	for k in [G.CAVALRY_MASTER, G.RAM_MASTER, G.MERCENARY_KNIGHT]:
		var led := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
		var again := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
		led.set_general(SIDE.ATTACKER, _general(k))
		again.set_general(SIDE.ATTACKER, _general(k))
		led.run()
		again.run()
		if k != G.RAM_MASTER:  # Taran nie zawsze dochodzi do bramy; premię sprawdza test_ram_master_gate_and_mantlet
			assert_true(led.checksum() != plain.checksum(), "inny przebieg z generałem %d" % k)
		assert_eq(again.checksum(), led.checksum(), "ten sam seed i generał %d: ten sam przebieg" % k)
	var warded := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
	var warded2 := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
	warded.set_general(SIDE.DEFENDER, _general(G.MOTTE_WARDEN))
	warded2.set_general(SIDE.DEFENDER, _general(G.MOTTE_WARDEN))
	warded.run()
	warded2.run()
	assert_true(warded.checksum() != plain.checksum(), "inny przebieg ze Strażnikiem motte")
	assert_eq(warded2.checksum(), warded.checksum(), "Strażnik motte: ten sam przebieg")
	return true
