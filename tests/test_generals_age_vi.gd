extends TestCase
## Generałowie epoki VI (#117, ADR 0239): zwykli Marszałek (tempo i morale ataku) i Komendant twierdzy (ogień Bastionu, Kazamaty,
## Reduty i Fortu), sklepowi Generał artylerii (działa polowe i Haubica) i Pułkownik gwardii (Muszkieter, Fizylier, Grenadier),
## oraz perk Sztab. Dostępni od epoki VI, każda premia z generałem i bez, determinizm.

const P := Generals.Perk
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


func _keep(b: Battle) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == K.KEEP:
			return b.structures[id]
	return null


func test_only_from_age_vi() -> bool:
	var gs := Generals.new()
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100000
	var all: Array[int] = [G.MARSHAL, G.FORTRESS_COMMANDANT, G.ARTILLERY_GENERAL, G.GUARD_COLONEL]
	assert_eq(all, [24, 25, 26, 27] as Array[int], "rodzaje na końcu numeracji")
	for k in all:
		assert_true(not gs.recruitable(4).has(k), "w epoce V nie do wzięcia: %d" % k)
		assert_eq(gs.recruit_problem(k, 4, e), Generals.Result.UNKNOWN, "w epoce V nie ma takiego generała: %d" % k)
	assert_eq(gs.recruitable(5).slice(-2), [G.MARSHAL, G.FORTRESS_COMMANDANT] as Array[int], "w epoce VI dwóch zwykłych")
	assert_eq(Generals.kinds_in_age(5), all, "dwóch ze sklepu na końcu panelu")
	assert_eq(gs.recruit_problem(G.ARTILLERY_GENERAL, 5, e), Generals.Result.SHOP_ONLY, "Generał artylerii tylko z Targu")
	assert_eq(gs.recruit_problem(G.GUARD_COLONEL, 5, e), Generals.Result.SHOP_ONLY, "Pułkownik gwardii tylko z Targu")
	assert_eq(gs.recruit(G.MARSHAL, 5, e), Generals.Result.OK, "Marszałek w epoce VI")
	assert_eq(Generals.GIVEN_NAMES.slice(24, 28), ["Stanimir", "Bogusz", "Arnulf", "Gerard"] as Array[String], "imiona (ADR 0239)")
	assert_eq(Generals.KIND_THEME.slice(24, 28), [Generals.PerkTheme.INFANTRY, Generals.PerkTheme.DEFENSE,
			Generals.PerkTheme.SIEGE, Generals.PerkTheme.INFANTRY] as Array[int], "tematy perków (ADR 0239)")
	return true


func _path(b: Battle, f: Battle.Fighter) -> int:
	var sum := 0
	for i in 1000:
		b.tick = i
		sum += b._base_step(f)
	return sum


## Marszałek: marsz, Podkop, wspinaczka i wysiadanie +10%, z Musztrą się mnoży (126%), tylko w ataku; +10 morale.
func test_marshal_pace_and_morale() -> bool:
	var drill := Research.new()
	drill.done["U9"] = true
	for row: Array in [[false, 110], [true, 126]]:
		var base := _battle([[U.AXE_WARRIOR, 1], [U.MINER, 1]], [[U.AXE_WARRIOR, 1]])
		var b := _battle([[U.AXE_WARRIOR, 1], [U.MINER, 1]], [[U.AXE_WARRIOR, 1]])
		if row[0]:
			b.apply_research(SIDE.ATTACKER, drill)
		b.set_general(SIDE.ATTACKER, _general(G.MARSHAL))
		var percent := int(row[1])
		var axe := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
		assert_eq(_path(b, axe), _path(base, _first(base, SIDE.ATTACKER, U.AXE_WARRIOR)) * percent / 100, "marsz %d%%" % percent)
		assert_eq(b.climb_ticks(axe), base.climb_ticks(axe) * 100 / percent, "wspinaczka %d%%" % percent)
		assert_eq(b.unload_ticks(), base.unload_ticks() * 100 / percent, "wysiadanie %d%%" % percent)
		var dug := 0
		for i in 100:
			b.tick = i
			dug += b._mine_step(_first(b, SIDE.ATTACKER, U.MINER))
		assert_eq(dug, percent, "Podkop %d%%" % percent)
		assert_eq(b.squad_morale(SIDE.ATTACKER, 1), base.squad_morale(SIDE.ATTACKER, 1) + Generals.MARSHAL_MORALE, "+10 morale")
		assert_eq(b.squad_morale(SIDE.DEFENDER, 1), base.squad_morale(SIDE.DEFENDER, 1), "wróg bez morale")
	var d := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var enemy := _first(d, SIDE.DEFENDER)
	var before := [_path(d, enemy), d.squad_morale(SIDE.DEFENDER, 1)]
	d.set_general(SIDE.DEFENDER, _general(G.MARSHAL))
	assert_eq([_path(d, enemy), d.squad_morale(SIDE.DEFENDER, 1)], before, "w obronie nic")
	return true


func test_fortress_commandant_fire() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var s := Battle.Structure.new()
	b.set_general(SIDE.ATTACKER, _general(G.FORTRESS_COMMANDANT))
	s.kind = K.BASTION
	assert_eq(b._tower_percent(s), 100, "w ataku nic")
	b.set_general(SIDE.DEFENDER, _general(G.FORTRESS_COMMANDANT))
	for kind: int in [K.BASTION, K.CASEMATE, K.REDOUBT, K.LUNETTE]:
		s.kind = kind
		assert_eq(b._tower_percent(s), Generals.COMMANDANT_PERCENT, "+15%% obrażeń: %d" % kind)
	for kind: int in [K.ROUND_TOWER, K.RAVELIN, K.TOWER, K.KEEP]:
		s.kind = kind
		assert_eq(b._tower_percent(s), 100, "bez premii: %d" % kind)
	var g := _general(G.FORTRESS_COMMANDANT)
	g.level = Generals.PERK_LEVEL
	g.perk = P.WATCHFUL_TOWERS
	var w := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	w.set_general(SIDE.DEFENDER, g)
	s.kind = K.BASTION
	assert_eq(w._tower_percent(s), 126, "z Czujnymi wieżami mnoży się")
	return true


## Premia obrażeń `general` dla `boosted`, a dla `other` nic; w obronie nic.
func _check_damage(general: int, percent: int, boosted: Array, other: Array) -> void:
	var army: Array = []
	for u: int in boosted + other:
		army.append([u, 1])
	var plain := _battle(army, [[boosted[0], 1]])
	var b := _battle(army, [[boosted[0], 1]])
	var own := _first(b, SIDE.DEFENDER)
	var target := _first(b, SIDE.ATTACKER)
	var defended := b.unit_damage(own, target)
	b.set_general(SIDE.DEFENDER, _general(general))
	assert_eq(b.unit_damage(own, target), defended, "w obronie nic")
	b.set_general(SIDE.ATTACKER, _general(general))
	for u: int in boosted + other:
		var p := percent if boosted.has(u) else 100
		var f := _first(b, SIDE.ATTACKER, u)
		var f0 := _first(plain, SIDE.ATTACKER, u)
		var enemy := _first(b, SIDE.DEFENDER)
		assert_eq(b.unit_damage(f, enemy), plain.unit_damage(f0, _first(plain, SIDE.DEFENDER)) * p / 100, "w jednostki: %d" % u)
		assert_eq(b.structure_hit(f, _keep(b)), plain.structure_hit(f0, _keep(plain)) * p / 100, "w budynki: %d" % u)


func test_artillery_general_damage() -> bool:
	_check_damage(G.ARTILLERY_GENERAL, Generals.ARTILLERY_GENERAL_PERCENT,
			[U.FIELD_GUN, U.TWELVE_POUNDER, U.HORSE_ARTILLERY, U.HOWITZER], [U.BOMBARD, U.MORTAR, U.ROCKETS, U.MUSKETEER])
	return true


## Obszar Haubicy liczy obrażenia jednostek poza unit_damage, a premia też tam działa.
func test_artillery_general_area() -> bool:
	var lost: Array[int] = []
	for kind: int in [-1, G.ARTILLERY_GENERAL]:
		var sum := 0
		for seed_value in 40:
			var b := _battle([[U.HOWITZER, 1]], [[U.CUIRASSIER, 1]], seed_value + 1)
			if kind >= 0:
				b.set_general(SIDE.ATTACKER, _general(kind))
			var enemy := _first(b, SIDE.DEFENDER)
			var hp := enemy.hp
			b._area_hit(_first(b, SIDE.ATTACKER), enemy.cell())
			sum += hp - enemy.hp
		lost.append(sum)
	assert_true(lost[0] > 0 and lost[1] > lost[0], "obszar mocniejszy: %s" % [lost])
	return true


func test_guard_colonel_damage_and_morale() -> bool:
	_check_damage(G.GUARD_COLONEL, Generals.GUARD_COLONEL_PERCENT, [U.MUSKETEER, U.FUSILIER, U.GRENADIER],
			[U.VOLTIGEUR, U.GUARDSMAN, U.ARQUEBUSIER])
	var b := _battle([[U.FUSILIER, 2], [U.AXE_WARRIOR, 2]], [[U.FUSILIER, 2]])
	b.set_general(SIDE.ATTACKER, _general(G.GUARD_COLONEL))
	b.set_general(SIDE.DEFENDER, _general(G.GUARD_COLONEL))
	b.add_squad_morale(SIDE.ATTACKER, 1, -100)
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), Generals.GUARD_MORALE_MIN, "gwardia nie spada poniżej 40")
	assert_true(not b.routed(_first(b, SIDE.ATTACKER, U.FUSILIER)), "i nie ucieka")
	b.add_side_morale(SIDE.ATTACKER, -100)
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), Generals.GUARD_MORALE_MIN, "także przy zmianie całej strony")
	assert_eq(b.squad_morale(SIDE.ATTACKER, 2), 0, "inne oddziały spadają do 0")
	b.add_squad_morale(SIDE.DEFENDER, 1, -100)
	assert_eq(b.squad_morale(SIDE.DEFENDER, 1), 0, "w obronie nic")
	return true


## Sztab: +5% obrażeń jednostek obu stron, od epoki VI w każdym temacie.
func test_headquarters_perk() -> bool:
	for k in Generals.count():
		assert_true(not Generals.perks_for(k, 4).has(P.HEADQUARTERS), "rodzaj %d: w epoce V jeszcze nie" % k)
		assert_true(Generals.perks_for(k, 5).has(P.HEADQUARTERS), "rodzaj %d: od epoki VI" % k)
	for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		var plain := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
		var b := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
		var g := _general(G.MASTER_GUNNER)
		g.level = Generals.PERK_LEVEL
		g.perk = P.HEADQUARTERS
		b.set_general(side, g)
		assert_eq(b._strike(_first(b, side), 10000, 100) * 100, plain._strike(_first(plain, side), 10000, 100) * 105,
				"+5%% z tego samego rzutu, strona %d" % side)
		var other := SIDE.DEFENDER if side == SIDE.ATTACKER else SIDE.ATTACKER
		assert_eq(b._strike(_first(b, other), 10000, 100), plain._strike(_first(plain, other), 10000, 100), "druga strona bez premii")
	return true


func test_generals_change_battle_deterministically() -> bool:
	for c: Array in [[G.MARSHAL, U.AXE_WARRIOR], [G.ARTILLERY_GENERAL, U.FIELD_GUN], [G.GUARD_COLONEL, U.FUSILIER]]:
		var runs: Array[int] = []
		for i in 3:
			var b := _battle([[int(c[1]), 4]], [[U.AXE_WARRIOR, 3]], 7)
			if i > 0:
				b.set_general(SIDE.ATTACKER, _general(int(c[0])))
			b.run()
			runs.append(b.checksum())
		assert_true(runs[1] != runs[0], "inny przebieg z generałem %d" % int(c[0]))
		assert_eq(runs[2], runs[1], "ten sam seed i generał %d: ten sam przebieg" % int(c[0]))
	return true
