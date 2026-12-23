extends TestCase
## Generałowie epoki V (#114, ADR 0221): zwykli Inżynier fortyfikacji (Podkop) i Pułkownik jazdy (Husarz, Rajtar, Dragon),
## sklepowi Rotmistrz najemny (lekka jazda) i Obrońca bastionu (Bastion i Rawelin). Dostępni dopiero od epoki V, każda premia
## z generałem i bez, determinizm.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const G := Generals.Kind
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const AT := Vector2i(20, 52)


func _general(kind: int) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	return g


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


func _battle(attackers: Array, defenders: Array = [], seed_value: int = 1) -> Battle:
	var grid := _grid()
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int, unit: int = -1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and (unit < 0 or f.unit == unit):
			return f
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _free(grid: BuildGrid, area: Rect2i) -> bool:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if not grid.can_place(Rect2i(x, y, 1, 1), K.LUMBER_HUT):
				return false
	return true


## Zamek epoki V z Bastionem, Rawelinem, palisadą i Basztą okrągłą: słownik id budynków.
func _castle() -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 21)
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 21)
	var c := grid.buildings[grid.manor_id()].get_center()
	var p := Vector2i(-1, -1)
	for far in range(8, 24):
		for across in range(-12, 13):
			var q := c + Vector2i(across, -far)
			if p.x < 0 and _free(grid, Rect2i(q - Vector2i(4, 4), Vector2i(9, 9))):
				p = q
	var bastion := grid.place(Rect2i(p, Vector2i(2, 2)), K.BASTION, 21)
	var ravelin := grid.place(Rect2i(p - Vector2i(0, 4), Vector2i(2, 2)), K.RAVELIN, 21)
	var pal := grid.place(Rect2i(p + Vector2i(4, 0), Vector2i(1, 1)), K.PALISADE, 21)
	var tower := grid.place(Rect2i(p + Vector2i(-3, 0), Vector2i(2, 2)), K.ROUND_TOWER, 21)
	return {"grid": grid, "keep": keep, "bastion": bastion, "ravelin": ravelin, "pal": pal, "tower": tower}


## Podkop pod palisadą: bitwa z `unit` stojącym przy odcinku i id tego odcinka.
func _mine(unit: int, attack: Array[String] = []) -> Array:
	var grid := _grid()
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var wall := grid.buildings[keep].position + Vector2i(-3, 0)
	var id := grid.place(Rect2i(wall, Vector2i.ONE), K.PALISADE, 1)
	var b := Battle.create_squads(grid, keep, [[unit, 1]], [[U.AXE_WARRIOR, 1]], SPAWN, 1)
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.MINE, wall)
	b.set_plan(plan)
	var r := Research.new()
	for code in attack:
		r.done[code] = true
	b.apply_research(SIDE.ATTACKER, r)
	_put(_first(b, SIDE.ATTACKER), wall + Vector2i(-1, 0))
	return [b, id]


## Praca Podkopu po 200 tickach.
func _dug(unit: int, general: int, side: int = SIDE.ATTACKER, attack: Array[String] = []) -> int:
	var m := _mine(unit, attack)
	var b: Battle = m[0]
	if general >= 0:
		b.set_general(side, _general(general))
	var f := _first(b, SIDE.ATTACKER)
	var sum := 0
	for i in 200:
		b.tick = i
		sum += b._mine_step(f)
	return sum


func test_only_from_age_v() -> bool:
	var gs := Generals.new()
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100000
	var all: Array[int] = [G.FORT_ENGINEER, G.CAVALRY_COLONEL, G.MERCENARY_CAPTAIN, G.BASTION_DEFENDER]
	assert_eq(all, [20, 21, 22, 23] as Array[int], "rodzaje na końcu numeracji")
	for k in all:
		assert_eq(Generals.KIND_AGE[k], 4, "rodzaj %d z epoki V" % k)
		assert_true(not gs.recruitable(3).has(k), "w epoce IV nie do wzięcia: %d" % k)
		assert_eq(gs.recruit_problem(k, 3, e), Generals.Result.UNKNOWN, "w epoce IV nie ma takiego generała: %d" % k)
		assert_true(not Generals.is_unique(k), "nie unikalny: %d" % k)
	assert_eq(gs.recruitable(4).slice(-2), [G.FORT_ENGINEER, G.CAVALRY_COLONEL] as Array[int], "w epoce V dwóch zwykłych")
	assert_eq(Generals.kinds_in_age(4), all, "dwóch ze sklepu na końcu panelu")
	assert_eq(gs.recruit_problem(G.MERCENARY_CAPTAIN, 4, e), Generals.Result.SHOP_ONLY, "Rotmistrz tylko z Targu")
	assert_eq(gs.recruit_problem(G.BASTION_DEFENDER, 4, e), Generals.Result.SHOP_ONLY, "Obrońca bastionu tylko z Targu")
	assert_eq(gs.recruit(G.CAVALRY_COLONEL, 4, e), Generals.Result.OK, "Pułkownik jazdy w epoce V")
	assert_eq(Generals.GIVEN_NAMES.slice(20, 24), ["Dobromir", "Jarosz", "Lotar", "Wacław"] as Array[String], "imiona (ADR 0221)")
	assert_eq(Generals.specs(G.FORT_ENGINEER), [Generals.Spec.ATTACK, Generals.Spec.DEFENSE] as Array[int],
			"Inżynier od ataku i obrony")
	assert_eq(Generals.specs(G.BASTION_DEFENDER), [Generals.Spec.DEFENSE] as Array[int], "Obrońca od obrony")
	assert_eq(Generals.KIND_THEME.slice(20, 24), [Generals.PerkTheme.SIEGE, Generals.PerkTheme.RAID,
			Generals.PerkTheme.RAID, Generals.PerkTheme.DEFENSE] as Array[int], "tematy perków (ADR 0221)")
	return true


## Numery przycisków panelu nie nachodzą na siebie: Werbuj Dobromira (rodzaj 20) to nie Zwolnij Wodza (rodzaj 0).
func test_panel_targets_do_not_collide() -> bool:
	const T := GeneralsPanel.Target
	assert_true(T.ROW + Generals.count() <= T.DISMISS, "wiersze przed Zwolnij")
	assert_true(T.DISMISS + Generals.count() <= T.PERK, "Zwolnij przed perkami")
	assert_true(T.PERK + Generals.PERK_NAMES.size() <= T.CLOSE, "perki przed Zamknij")
	var panel := GeneralsPanel.new()
	panel.open(Generals.new(), 4)
	var asked: Array[int] = []
	panel.recruit_requested.connect(func(kind: int) -> void: asked.append(kind))
	panel.activate(T.ROW + G.FORT_ENGINEER)
	assert_eq(asked, [G.FORT_ENGINEER] as Array[int], "Werbuj w wierszu Inżyniera")
	assert_eq(panel.screen, GeneralsPanel.Screen.LIST, "bez ekranu zwolnienia")
	panel.free()
	return true


func test_fort_engineer_digs_faster() -> bool:
	assert_eq(_dug(U.MINER, -1), 200, "Górnik bez generała: tick na tick")
	assert_eq(_dug(U.MINER, G.FORT_ENGINEER), 260, "Górnik +30%")
	assert_eq(_dug(U.SAPPER, G.FORT_ENGINEER), 520, "Saper +30%, dalej 2× szybciej od Górnika")
	assert_eq(_dug(U.MINER, G.FORT_ENGINEER, SIDE.DEFENDER), 200, "Inżynier obrońcy nie pomaga atakującym")
	assert_eq(_dug(U.MINER, -1, SIDE.ATTACKER, ["U9"]), 230, "sama Musztra +15%")
	assert_eq(_dug(U.MINER, G.FORT_ENGINEER, SIDE.ATTACKER, ["U9"]), 200 * 149 / 100, "z Musztrą mnożą się")
	return true


func test_cavalry_colonel_damage() -> bool:
	var b := _battle([[U.HUSSAR, 1], [U.REITER, 1], [U.DRAGOON, 1], [U.UHLAN, 1], [U.CUIRASSIER, 1], [U.KNIGHT, 1]], [[U.HUSSAR, 1]])
	var enemy := _first(b, SIDE.DEFENDER)
	var keep: Battle.Structure = null
	for id: int in b.structures:
		if b.structures[id].kind == K.KEEP:
			keep = b.structures[id]
	var units := [U.HUSSAR, U.REITER, U.DRAGOON, U.UHLAN, U.CUIRASSIER, U.KNIGHT]
	var plain := {}
	for u: int in units:
		var f := _first(b, SIDE.ATTACKER, u)
		plain[u] = [b.unit_damage(f, enemy), b.structure_hit(f, keep)]
	var defended := b.unit_damage(enemy, _first(b, SIDE.ATTACKER, U.KNIGHT))
	b.set_general(SIDE.DEFENDER, _general(G.CAVALRY_COLONEL))
	assert_eq(b.unit_damage(enemy, _first(b, SIDE.ATTACKER, U.KNIGHT)), defended, "w obronie nic")
	b.set_general(SIDE.ATTACKER, _general(G.CAVALRY_COLONEL))
	for u: int in units:
		var f := _first(b, SIDE.ATTACKER, u)
		var percent := Generals.CAVALRY_COLONEL_PERCENT if u != U.KNIGHT else 100
		assert_eq(b.unit_damage(f, enemy), int(plain[u][0]) * percent / 100, "w jednostki: %d" % u)
		assert_eq(b.structure_hit(f, keep), int(plain[u][1]) * percent / 100, "w budynki: %d" % u)
	var dragoon := _first(b, SIDE.ATTACKER, U.DRAGOON)
	dragoon.dismounted = true
	assert_eq(b.unit_damage(dragoon, enemy), int(plain[U.DRAGOON][0]) * Generals.CAVALRY_COLONEL_PERCENT / 100, "pieszy Dragon też")
	return true


func _path(b: Battle, f: Battle.Fighter) -> int:
	var sum := 0
	for i in 100:
		b.tick = i
		sum += b._base_step(f)
	return sum


func test_mercenary_captain_speed() -> bool:
	var light := [U.RIDER, U.HARCOWNIK, U.MOUNTED_CROSSBOWMAN, U.REITER, U.DRAGOON, U.UHLAN]
	var heavy := [U.LANCER, U.KNIGHT, U.HUSSAR, U.CUIRASSIER, U.AXE_WARRIOR]
	var army: Array = []
	for u: int in light + heavy:
		army.append([u, 1])
	var b := _battle(army, [[U.RIDER, 1]])
	var plain := {}
	for u: int in light + heavy:
		plain[u] = _path(b, _first(b, SIDE.ATTACKER, u))
	var enemy := _first(b, SIDE.DEFENDER)
	var enemy_path := _path(b, enemy)
	b.set_general(SIDE.DEFENDER, _general(G.MERCENARY_CAPTAIN))
	assert_eq(_path(b, enemy), enemy_path, "w obronie nic")
	b.set_general(SIDE.ATTACKER, _general(G.MERCENARY_CAPTAIN))
	for u: int in light:
		assert_eq(_path(b, _first(b, SIDE.ATTACKER, u)), int(plain[u]) * 120 / 100, "lekka jazda +20%%: %d" % u)
	for u: int in heavy:
		assert_eq(_path(b, _first(b, SIDE.ATTACKER, u)), int(plain[u]), "bez premii: %d" % u)
	var dragoon := _first(b, SIDE.ATTACKER, U.DRAGOON)
	dragoon.dismounted = true
	var foot := _path(b, dragoon)
	b.set_general(SIDE.ATTACKER, _general(G.CAVALRY_COLONEL))
	assert_eq(_path(b, dragoon), foot, "pieszy Dragon bez premii")
	return true


func test_bastion_defender_fortifies() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var hp := {}
	var plain := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]], SPAWN, 1)
	for key in ["bastion", "ravelin", "pal", "tower", "keep"]:
		hp[key] = plain.structures[castle[key]].max_hp
	var a := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]], SPAWN, 1)
	a.set_general(SIDE.ATTACKER, _general(G.BASTION_DEFENDER))
	assert_eq(a.structures[castle["bastion"]].max_hp, hp["bastion"], "w ataku nie wzmacnia cudzego Bastionu")
	var b := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]], SPAWN, 1)
	for i in 2:  # drugie wywołanie nie mnoży premii
		b.set_general(SIDE.DEFENDER, _general(G.BASTION_DEFENDER))
		for key in ["bastion", "ravelin"]:
			var s: Battle.Structure = b.structures[castle[key]]
			assert_eq(s.max_hp, int(hp[key]) * Generals.BASTION_DEFENDER_HP_PERCENT / 100, "+15%% wytrzymałości: %s" % key)
			assert_eq(s.hp, s.max_hp, "pełna wytrzymałość: %s" % key)
		for key in ["pal", "tower", "keep"]:
			assert_eq(b.structures[castle[key]].max_hp, hp[key], "bez premii: %s" % key)
	return true


func test_generals_change_battle_deterministically() -> bool:
	var castle := _castle()
	var riders := [[U.REITER, 3], [U.HUSSAR, 2]]
	for c: Array in [[SIDE.ATTACKER, G.FORT_ENGINEER, []], [SIDE.ATTACKER, G.CAVALRY_COLONEL, riders],
			[SIDE.ATTACKER, G.MERCENARY_CAPTAIN, riders]]:
		var runs: Array[int] = []
		for i in 3:
			var b: Battle
			if int(c[1]) == G.FORT_ENGINEER:
				b = _mine(U.MINER)[0]  # Górnik od razu przy palisadzie, jeden obrońca
			else:
				b = Battle.create_squads(castle["grid"], castle["keep"], c[2], [[U.AXE_WARRIOR, 3]], SPAWN, 7)
			if i > 0:
				b.set_general(int(c[0]), _general(int(c[1])))
			b.run()
			runs.append(b.checksum())
		assert_true(runs[1] != runs[0], "inny przebieg z generałem %d" % int(c[1]))
		assert_eq(runs[2], runs[1], "ten sam seed i generał %d: ten sam przebieg" % int(c[1]))
	return true
