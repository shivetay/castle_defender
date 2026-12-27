extends TestCase
## Generałowie epoki IV (#111, ADR 0201): zwykli Działomistrz (zasięg artylerii i dział w basztach) i Hetman taboru
## (strzelcy za Wozem wojennym), sklepowi Kondotier (szybkość ataku, piechota) i Starosta barbakanu (Barbakan i Brama).
## Dostępni dopiero od epoki IV, każda premia z generałem i bez, determinizm.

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
	return BuildGrid.new(TerrainMap.generate_core(1337))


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


## Zamek epoki IV z poziomą Bramą, Barbakanem przed nią, Basztą artyleryjską i palisadą: słownik id budynków.
func _castle() -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 16)
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 16)
	var c := grid.buildings[grid.manor_id()].get_center()
	var p := Vector2i(-1, -1)
	for far in range(8, 24):
		for across in range(-12, 13):
			var q := c + Vector2i(across, -far)
			if p.x < 0 and _free(grid, Rect2i(q - Vector2i(4, 4), Vector2i(9, 9))):
				p = q
	var gate := grid.place(Rect2i(p, Vector2i(3, 1)), K.GATE, 16)
	var barbican := grid.place(Rect2i(p - Vector2i(0, 2), Vector2i(3, 2)), K.BARBICAN, 16)
	var pal := grid.place(Rect2i(p + Vector2i(4, 0), Vector2i(1, 1)), K.PALISADE, 16)
	var tower := grid.place(Rect2i(p + Vector2i(-3, 0), Vector2i(2, 2)), K.ROUND_TOWER, 16)
	return {"grid": grid, "keep": keep, "gate": gate, "barbican": barbican, "pal": pal, "tower": tower}


func test_only_from_age_iv() -> bool:
	var gs := Generals.new()
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100000
	for k in [G.MASTER_GUNNER, G.WAGON_HETMAN, G.CONDOTTIERO, G.BARBICAN_WARDEN]:
		assert_eq(Generals.KIND_AGE[k], 3, "rodzaj %d z epoki IV" % k)
		assert_true(not gs.recruitable(2).has(k), "w epoce III nie do wzięcia: %d" % k)
		assert_eq(gs.recruit_problem(k, 2, e), Generals.Result.UNKNOWN, "w epoce III nie ma takiego generała: %d" % k)
		assert_true(not Generals.is_unique(k), "nie unikalny: %d" % k)
	assert_eq(gs.recruitable(3).slice(-2), [G.MASTER_GUNNER, G.WAGON_HETMAN] as Array[int], "w epoce IV dwóch zwykłych")
	assert_eq(Generals.kinds_in_age(3), [G.MASTER_GUNNER, G.WAGON_HETMAN, G.CONDOTTIERO, G.BARBICAN_WARDEN] as Array[int],
			"dwóch ze sklepu na końcu panelu")
	assert_eq(gs.recruit_problem(G.CONDOTTIERO, 3, e), Generals.Result.SHOP_ONLY, "Kondotier tylko z Targu")
	assert_eq(gs.recruit_problem(G.BARBICAN_WARDEN, 3, e), Generals.Result.SHOP_ONLY, "Starosta barbakanu tylko z Targu")
	assert_eq(gs.recruit(G.WAGON_HETMAN, 3, e), Generals.Result.OK, "Hetman taboru w epoce IV")
	assert_eq(Generals.GIVEN_NAMES.slice(16, 20), ["Radomir", "Zbyszko", "Odo", "Mirosz"] as Array[String], "imiona z planu")
	assert_eq(Generals.specs(G.MASTER_GUNNER), [Generals.Spec.ATTACK, Generals.Spec.DEFENSE] as Array[int],
			"Działomistrz od ataku i obrony")
	assert_eq(Generals.specs(G.BARBICAN_WARDEN), [Generals.Spec.DEFENSE] as Array[int], "Starosta od obrony")
	assert_eq(Generals.KIND_THEME.slice(16, 20), [Generals.PerkTheme.SIEGE, Generals.PerkTheme.RANGED,
			Generals.PerkTheme.RAID, Generals.PerkTheme.DEFENSE] as Array[int], "tematy perków (ADR 0201)")
	return true


func test_master_gunner_range() -> bool:
	assert_eq(Generals.gunner_range(4), 5, "z 4 kratek co najmniej +1")
	assert_eq(Generals.gunner_range(13), 14, "13 × 1,15 = 14")
	assert_eq(Generals.gunner_range(20), 23, "20 × 1,15 = 23")
	var b := _battle([[U.CULVERIN, 1], [U.BALLISTA, 1], [U.ARCHER, 1]], [[U.ARCHER, 1]])
	var culverin := _first(b, SIDE.ATTACKER, U.CULVERIN)
	var ballista := _first(b, SIDE.ATTACKER, U.BALLISTA)
	var archer := _first(b, SIDE.ATTACKER, U.ARCHER)
	var plain := [b.range_of(culverin), b.range_of(ballista), b.range_of(archer), b.min_range_of(culverin)]
	b.set_general(SIDE.DEFENDER, _general(G.MASTER_GUNNER))
	assert_eq(b.range_of(culverin), int(plain[0]), "Działomistrz obrońcy nie wydłuża armat atakującego")
	b.set_general(SIDE.ATTACKER, _general(G.MASTER_GUNNER))
	assert_eq(b.range_of(culverin), Generals.gunner_range(int(plain[0])), "Kolubryna +15%")
	assert_eq(b.range_of(ballista), Generals.gunner_range(int(plain[1])), "Balista też (cała artyleria)")
	assert_eq(b.range_of(archer), int(plain[2]), "Łucznik bez premii")
	assert_eq(b.min_range_of(culverin), int(plain[3]), "martwa strefa bez zmian")
	return true


func test_master_gunner_tower_guns() -> bool:
	var castle := _castle()
	var b := Battle.create_squads(castle["grid"], castle["keep"], [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]], SPAWN, 1)
	var tower: Battle.Structure = b.structures[castle["tower"]]
	var base := BattleConfig.tower_gun_range(tower.kind)
	assert_eq(b.gun_range(tower), base, "bez Działomistrza zasięg z BattleConfig")
	b.set_general(SIDE.ATTACKER, _general(G.MASTER_GUNNER))
	assert_eq(b.gun_range(tower), base, "Działomistrz atakującego nie wydłuża dział obrońcy")
	b.set_general(SIDE.DEFENDER, _general(G.MASTER_GUNNER))
	assert_eq(b.gun_range(tower), Generals.gunner_range(base), "komendant Działomistrz: działa w basztach +15%")
	return true


func test_wagon_hetman_covered_shooters() -> bool:
	var b := _battle([[U.WAR_WAGON, 1], [U.ARQUEBUSIER, 2]], [[U.AXE_WARRIOR, 1]])
	var wagon := _first(b, SIDE.ATTACKER, U.WAR_WAGON)
	var shooters: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == SIDE.ATTACKER and f.unit == U.ARQUEBUSIER:
			shooters.append(f)
	var enemy := _first(b, SIDE.DEFENDER)
	_put(wagon, AT)
	_put(shooters[0], AT + Vector2i(1, 0))
	_put(shooters[1], AT + Vector2i(BattleConfig.WAR_WAGON_RADIUS + 3, 0))
	assert_true(b.war_wagon_covers(shooters[0]), "pierwszy za wozem")
	assert_true(not b.war_wagon_covers(shooters[1]), "drugi daleko")
	var keep: Battle.Structure = null
	for id: int in b.structures:
		if b.structures[id].kind == K.KEEP:
			keep = b.structures[id]
	var covered := b.unit_damage(shooters[0], enemy)
	var open := b.unit_damage(shooters[1], enemy)
	var covered_hit := b.structure_hit(shooters[0], keep)
	var open_hit := b.structure_hit(shooters[1], keep)
	b.set_general(SIDE.DEFENDER, _general(G.WAGON_HETMAN))
	assert_eq(b.unit_damage(shooters[0], enemy), covered, "Hetman obrońcy nic nie daje atakującym")
	b.set_general(SIDE.ATTACKER, _general(G.WAGON_HETMAN))
	assert_eq(b.unit_damage(shooters[0], enemy), covered * Generals.WAGON_HETMAN_PERCENT / 100, "za wozem +20%")
	assert_eq(b.unit_damage(shooters[1], enemy), open, "bez osłony bez premii")
	assert_true(covered_hit > 0, "Hakownik bije donżon")
	assert_eq(b.structure_hit(shooters[0], keep), covered_hit * Generals.WAGON_HETMAN_PERCENT / 100, "w budynki też +20%")
	assert_eq(b.structure_hit(shooters[1], keep), open_hit, "w budynki bez osłony bez premii")
	wagon.hp = 0
	assert_eq(b.unit_damage(shooters[0], enemy), covered, "martwy wóz: bez premii")
	return true


func test_condottiero_speed_and_infantry() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1], [U.ARCHER, 1]], [[U.AXE_WARRIOR, 1]])
	var axe := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
	var archer := _first(b, SIDE.ATTACKER, U.ARCHER)
	var enemy := _first(b, SIDE.DEFENDER)
	var step := [b._base_step(axe), b._base_step(archer), b._base_step(enemy)]
	var hit := [b.unit_damage(axe, enemy), b.unit_damage(archer, enemy), b.unit_damage(enemy, axe)]
	b.set_general(SIDE.DEFENDER, _general(G.CONDOTTIERO))
	assert_eq(b._base_step(enemy), int(step[2]), "w obronie nic")
	assert_eq(b.unit_damage(enemy, axe), int(hit[2]), "w obronie piechota bez premii")
	b.set_general(SIDE.ATTACKER, _general(G.CONDOTTIERO))
	assert_eq(b._base_step(axe), int(step[0]) + Generals.CONDOTTIERO_SPEED * BattleConfig.SPEED_SUB_PER_TICK, "piechota +1")
	assert_eq(b._base_step(archer), int(step[1]) + Generals.CONDOTTIERO_SPEED * BattleConfig.SPEED_SUB_PER_TICK,
			"strzelcy +1")
	assert_eq(b.unit_damage(axe, enemy), int(hit[0]) * Generals.CONDOTTIERO_INFANTRY_PERCENT / 100, "piechota +5%")
	assert_eq(b.unit_damage(archer, enemy), int(hit[1]), "strzelcy bez premii obrażeń")
	return true


func test_barbican_warden_fortifies() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var hp := {}
	var plain := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]], SPAWN, 1)
	for key in ["gate", "barbican", "pal", "tower", "keep"]:
		hp[key] = plain.structures[castle[key]].max_hp
	var a := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]], SPAWN, 1)
	a.set_general(SIDE.ATTACKER, _general(G.BARBICAN_WARDEN))
	assert_eq(a.structures[castle["barbican"]].max_hp, hp["barbican"], "w ataku nie wzmacnia cudzego Barbakanu")
	var b := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]], SPAWN, 1)
	b.set_general(SIDE.DEFENDER, _general(G.BARBICAN_WARDEN))
	for key in ["gate", "barbican"]:
		var s: Battle.Structure = b.structures[castle[key]]
		assert_eq(s.max_hp, int(hp[key]) * Generals.BARBICAN_WARDEN_HP_PERCENT / 100, "+20%% wytrzymałości: %s" % key)
		assert_eq(s.hp, s.max_hp, "pełna wytrzymałość: %s" % key)
	for key in ["pal", "tower", "keep"]:
		assert_eq(b.structures[castle[key]].max_hp, hp[key], "bez premii: %s" % key)
	b.set_general(SIDE.DEFENDER, _general(G.BARBICAN_WARDEN))
	assert_eq(b.structures[castle["gate"]].max_hp, int(hp["gate"]) * Generals.BARBICAN_WARDEN_HP_PERCENT / 100,
			"drugi raz premia się nie mnoży")
	return true


## Hetman taboru i Kondotier z wozem w Osłonie Kuszników (#627) na otwartym polu: bez Osłony wóz nie idzie przy
## strzelcach. Działomistrz i Starosta barbakanu pod zamkiem z Barbakanem.
func test_generals_change_battle_deterministically() -> bool:
	var castle := _castle()
	var guns := [[U.CULVERIN, 2], [U.AXE_WARRIOR, 4]]
	var wagon := [[U.CROSSBOWMAN, 4], [U.WAR_WAGON, 1], [U.AXE_WARRIOR, 3]]
	for c: Array in [[guns, SIDE.ATTACKER, G.MASTER_GUNNER, true], [wagon, SIDE.ATTACKER, G.WAGON_HETMAN, false],
			[wagon, SIDE.ATTACKER, G.CONDOTTIERO, false], [guns, SIDE.DEFENDER, G.BARBICAN_WARDEN, true]]:
		var army: Array = c[0]
		var runs: Array[Battle] = []
		for i in 3:
			var b: Battle
			if bool(c[3]):
				b = Battle.create_squads(castle["grid"], castle["keep"], army, [[U.ARQUEBUSIER, 3], [U.AXE_WARRIOR, 3]],
						SPAWN, 7)
			else:
				b = _battle(army, [[U.AXE_WARRIOR, 6]], 7)
				var plan := AttackPlan.new()
				plan.add(2, AttackPlan.Manoeuvre.COVER).escort = 1
				b.set_plan(plan)
			if i > 0:
				b.set_general(int(c[1]), _general(int(c[2])))
			b.run()
			runs.append(b)
		assert_true(runs[1].checksum() != runs[0].checksum(), "inny przebieg z generałem %d" % int(c[2]))
		assert_eq(runs[2].checksum(), runs[1].checksum(), "ten sam seed i generał %d: ten sam przebieg" % int(c[2]))
	return true
