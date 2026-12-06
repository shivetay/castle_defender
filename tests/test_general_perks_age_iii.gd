extends TestCase
## Perki generałów epoki III (#790): Natchniony (+10 morale strony za zniszczony budynek w ataku albo zniszczoną machinę
## wroga w obronie) i Mistrz pułapek (pułapki obrońcy +30%, także płonięcie po smole; w ataku nie działa). Dostępne
## od epoki III, z generałem i bez, determinizm.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const G := Generals.Kind
const P := Generals.Perk
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)


func _general(kind: int, perk: int) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	g.level = Generals.PERK_LEVEL
	g.perk = perk
	return g


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


func _first(b: Battle, side: int, unit: int = -1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and (unit < 0 or f.unit == unit):
			return f
	return null


## Donżon z palisadą, bramą i basztą.
func _castle() -> Dictionary:
	var grid := _grid()
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	var gate := grid.place(Rect2i(ring.position.x + 4, ring.end.y - 1, 3, 1), K.GATE, 1)
	var pal := grid.place(Rect2i(ring.position.x, ring.position.y, 1, 1), K.PALISADE, 1)
	var tower := grid.place(Rect2i(ring.end.x + 2, ring.position.y, 1, 1), K.TOWER, 1)
	return {"grid": grid, "keep": keep, "gate": gate, "pal": pal, "tower": tower}


func _trap(kind: int, cell: Vector2i) -> Array[DefensePlan.Trap]:
	var t := DefensePlan.Trap.new()
	t.kind = kind
	t.cell = cell
	var list: Array[DefensePlan.Trap] = [t]
	return list


func test_perks_from_age_iii() -> bool:
	assert_eq(Generals.PERK_AGE[P.INSPIRED], 2, "Natchniony z epoki III")
	assert_eq(Generals.PERK_AGE[P.TRAP_MASTER], 2, "Mistrz pułapek z epoki III")
	assert_true(not Generals.perks_for(1).has(P.INSPIRED), "w epoce II go nie ma")
	assert_eq(Generals.perks_for(2), [P.FAST_MARCH, P.CAREFUL, P.INSPIRED, P.TRAP_MASTER] as Array[int], "w epoce III cztery")
	var gs := Generals.new()
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100000
	gs.recruit(G.CHIEF, 0, e)
	gs.get_general(G.CHIEF).level = Generals.PERK_LEVEL
	assert_eq(gs.choose_perk(G.CHIEF, P.TRAP_MASTER, 1), Generals.Result.PERK_LOCKED, "w epoce II zablokowany")
	assert_eq(gs.choose_perk(G.CHIEF, P.TRAP_MASTER, 2), Generals.Result.OK, "w epoce III do wyboru")
	var back := Generals.general_from(gs.get_general(G.CHIEF).to_dict())
	assert_eq(back.perk, P.TRAP_MASTER, "perk przeżywa zapis")
	return true


func test_inspired_attack_buildings() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var b := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 2]], [[U.ARCHER, 2]], SPAWN, 1)
	var plain := Battle.create_squads(grid, castle["keep"], [[U.AXE_WARRIOR, 2]], [[U.ARCHER, 2]], SPAWN, 1)
	b.set_general(SIDE.ATTACKER, _general(G.CHIEF, P.INSPIRED))
	plain.set_general(SIDE.ATTACKER, _general(G.CHIEF, P.FAST_MARCH))
	var axe := _first(b, SIDE.ATTACKER)
	var crew := _first(b, SIDE.DEFENDER)
	var start := b.squad_morale(SIDE.ATTACKER, axe.squad)
	b._destroy(b.structures[castle["pal"]])
	assert_eq(b.squad_morale(SIDE.ATTACKER, axe.squad), start, "odcinek palisady się nie liczy")
	b._destroy(b.structures[castle["tower"]])
	assert_eq(b.squad_morale(SIDE.ATTACKER, axe.squad), start + Generals.INSPIRED_MORALE, "baszta: +10 morale")
	b._destroy(b.structures[castle["gate"]])
	assert_eq(b.squad_morale(SIDE.ATTACKER, axe.squad), start + 2 * Generals.INSPIRED_MORALE, "brama: +10 morale")
	assert_eq(b.squad_morale(SIDE.DEFENDER, crew.squad), BattleConfig.MORALE_START, "obrońca bez premii")
	plain._destroy(plain.structures[castle["tower"]])
	assert_eq(plain.squad_morale(SIDE.ATTACKER, _first(plain, SIDE.ATTACKER).squad), start, "bez perka bez premii")
	return true


func test_inspired_defense_machines() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var b := Battle.create_squads(grid, castle["keep"], [[U.RAM, 1], [U.AXE_WARRIOR, 1], [U.MANGONEL, 1]],
			[[U.ARCHER, 2]], SPAWN, 1)
	b.set_general(SIDE.DEFENDER, _general(G.MOUND_BUILDER, P.INSPIRED))
	var crew := _first(b, SIDE.DEFENDER)
	var start := b.squad_morale(SIDE.DEFENDER, crew.squad)
	b._hurt(_first(b, SIDE.ATTACKER, U.AXE_WARRIOR), 100000)
	assert_eq(b.squad_morale(SIDE.DEFENDER, crew.squad), start, "piechota to nie machina")
	b._hurt(_first(b, SIDE.ATTACKER, U.RAM), 100000)
	assert_eq(b.squad_morale(SIDE.DEFENDER, crew.squad), start + Generals.INSPIRED_MORALE, "Taran: +10 morale")
	b._hurt(_first(b, SIDE.ATTACKER, U.MANGONEL), 100000)
	assert_eq(b.squad_morale(SIDE.DEFENDER, crew.squad), start + 2 * Generals.INSPIRED_MORALE, "Mangonela: +10 morale")
	b._hurt(_first(b, SIDE.ATTACKER, U.MANGONEL), 100000)
	assert_eq(b.squad_morale(SIDE.DEFENDER, crew.squad), start + 2 * Generals.INSPIRED_MORALE, "martwa machina drugi raz nie")
	var a := Battle.create_squads(grid, castle["keep"], [[U.RAM, 1]], [[U.ARCHER, 2]], SPAWN, 1)
	a.set_general(SIDE.ATTACKER, _general(G.CHIEF, P.INSPIRED))
	var ram := _first(a, SIDE.ATTACKER)
	a._hurt(ram, 100000)
	assert_eq(a.squad_morale(SIDE.ATTACKER, ram.squad),
			maxi(0, BattleConfig.MORALE_START - a.loss_morale(SIDE.ATTACKER, ram.squad)), "własna machina w ataku nie daje morale")
	return true


func test_trap_master_traps() -> bool:
	var grid := _grid()
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var hurt := {}
	for perk: int in [-1, P.TRAP_MASTER]:
		for side: int in [SIDE.DEFENDER, SIDE.ATTACKER]:
			var b := Battle.create_squads(grid, objective, [[U.SHIELDBEARER, 1], [U.RAM, 1]], [[U.ARCHER, 1]], SPAWN, 1)
			if perk >= 0:
				b.set_general(side, _general(G.CHIEF if side == SIDE.ATTACKER else G.MOUND_BUILDER, perk))
			var heavy := _first(b, SIDE.ATTACKER, U.SHIELDBEARER)
			var ram := _first(b, SIDE.ATTACKER, U.RAM)
			var before := heavy.hp
			b.arm_traps(_trap(TrapConfig.Kind.PIT, heavy.cell()))
			b._traps_act()
			var pit := before - heavy.hp
			ram.stun = 0
			var ram_before := ram.hp
			b.arm_traps(_trap(TrapConfig.Kind.PITCH, ram.cell()))
			b._traps_act()
			var pitch := ram_before - ram.hp
			var burn_start := ram.hp
			while ram.fire > 0:
				b._traps_act()
			hurt["%d/%d" % [perk, side]] = [pit, pitch, burn_start - ram.hp]
	var plain: Array = hurt["-1/%d" % SIDE.DEFENDER]
	assert_eq(int(plain[0]), TrapConfig.PIT_DAMAGE, "Wilczy dół bez perka")
	assert_true(int(plain[2]) > 0, "Taran płonie po smole")
	var boosted: Array = hurt["%d/%d" % [P.TRAP_MASTER, SIDE.DEFENDER]]
	for i in 2:
		assert_eq(int(boosted[i]), int(plain[i]) * Generals.TRAP_MASTER_PERCENT / 100,
				"komendant obrony z perkiem: +30%% (%d)" % i)
	# płonięcie co sekundę: każda sekunda osobno +30%
	var seconds := int(plain[2]) / TrapConfig.UNIT_FIRE_DAMAGE_PER_S
	assert_eq(int(boosted[2]), seconds * (TrapConfig.UNIT_FIRE_DAMAGE_PER_S * Generals.TRAP_MASTER_PERCENT / 100),
			"płonięcie po smole +30% co sekundę")
	assert_eq(hurt["%d/%d" % [P.TRAP_MASTER, SIDE.ATTACKER]], plain, "w ataku nie działa")
	return true


func test_perks_change_battle_deterministically() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle["grid"]
	var army := [[U.AXE_WARRIOR, 4], [U.TREBUCHET, 1], [U.RAM, 1]]
	var crew := [[U.ARCHER, 3], [U.AXE_WARRIOR, 2]]
	for c: Array in [[SIDE.ATTACKER, G.CHIEF, P.INSPIRED], [SIDE.DEFENDER, G.MOUND_BUILDER, P.INSPIRED]]:
		var led := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
		var again := Battle.create_squads(grid, castle["keep"], army, crew, SPAWN, 7)
		led.set_general(int(c[0]), _general(int(c[1]), int(c[2])))
		again.set_general(int(c[0]), _general(int(c[1]), int(c[2])))
		led.run()
		again.run()
		assert_eq(again.checksum(), led.checksum(), "ten sam seed i perk: ten sam przebieg %s" % str(c))
	return true
