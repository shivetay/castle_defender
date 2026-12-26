extends TestCase
## O34 Strzały zapalające (ADR 0246): łucznicy obrońcy na stanowisku biją jednostki o 15% mocniej i podpalają drewniane
## machiny i Żagwiarza. Z koszem Płonących strzał się nie sumuje.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const SIDE := Battle.Side


func _battle(attacker: int, defender: int, tech: bool = true) -> Battle:
	var bot := BotCastle.generate(BotCastle.seed_for(1337, 0), 0)
	var b := Battle.create_squads(bot.grid, bot.objective, [[attacker, 1]], [[defender, 1]], bot.spawn, 7)
	if tech:
		var r := Research.new()
		r.done["O34"] = true
		b.apply_research(SIDE.ATTACKER, r)
		b.apply_research(SIDE.DEFENDER, r)
	_unit(b, SIDE.DEFENDER).wall = b.objective
	return b


func _unit(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


## Suma obrażeń stu strzałów obrońcy w atakującego.
func _hundred_shots(b: Battle) -> int:
	var f := _unit(b, SIDE.DEFENDER)
	var enemy := _unit(b, SIDE.ATTACKER)
	var sum := 0
	for i in 100:
		enemy.hp = 1000
		f.cooldown = 0
		b._strike_unit(f, enemy)
		sum += 1000 - enemy.hp
	return sum


func test_only_bow_archers_on_stations() -> bool:
	for unit: int in [U.ARCHER, U.REFLEX_ARCHER]:
		var bow := _battle(U.RAM, unit)
		assert_true(bow.shoots_fire_arrows(_unit(bow, SIDE.DEFENDER)), UnitTypes.unit_name(unit))
	for unit: int in [U.CROSSBOWMAN, U.ARQUEBUSIER, U.JAVELINEER, U.AXE_WARRIOR]:
		var other := _battle(U.RAM, unit)
		assert_true(not other.shoots_fire_arrows(_unit(other, SIDE.DEFENDER)), "nie: %s" % UnitTypes.unit_name(unit))
	var b := _battle(U.ARCHER, U.ARCHER)
	assert_true(b.shoots_fire_arrows(_unit(b, SIDE.DEFENDER)), "na stanowisku")
	var keep := b.structures[b.objective]
	var kind := keep.kind
	for station: int in [K.RAMPART, K.PALISADE, K.PLATFORM, K.TOWER, K.ROUND_TOWER, K.KEEP]:
		keep.kind = station
		assert_true(b.shoots_fire_arrows(_unit(b, SIDE.DEFENDER)), "na: %s" % BuildingTypes.NAMES[station])
	keep.kind = K.MOUND
	assert_true(not b.shoots_fire_arrows(_unit(b, SIDE.DEFENDER)), "na Kopcu nie")
	keep.kind = kind
	_unit(b, SIDE.DEFENDER).wall = 0
	assert_true(not b.shoots_fire_arrows(_unit(b, SIDE.DEFENDER)), "na ziemi nie")
	_unit(b, SIDE.ATTACKER).wall = b.objective
	assert_true(not b.shoots_fire_arrows(_unit(b, SIDE.ATTACKER)), "atakujący nie")
	var plain := _battle(U.RAM, U.ARCHER, false)
	assert_true(not plain.shoots_fire_arrows(_unit(plain, SIDE.DEFENDER)), "bez badania nie")
	return true


func test_damage_and_no_stacking_with_basket() -> bool:
	var plain := _hundred_shots(_battle(U.AXE_WARRIOR, U.ARCHER, false))
	var lit := _hundred_shots(_battle(U.AXE_WARRIOR, U.ARCHER))
	assert_true(lit * 100 >= plain * 108 and lit * 100 <= plain * 122, "około +15%%: %d i %d" % [plain, lit])
	var sums: Array[int] = []
	for tech: bool in [false, true]:
		var b := _battle(U.AXE_WARRIOR, U.ARCHER, tech)
		var t := Battle.TrapState.new()
		t.kind = TrapConfig.Kind.FIRE_ARROWS
		t.cell = _unit(b, SIDE.DEFENDER).cell()
		t.fired = true
		t.until = 1000
		b.traps.append(t)
		sums.append(_hundred_shots(b))
	assert_eq(sums[1], sums[0], "przy koszu liczy się tylko kosz")
	assert_true(sums[0] > lit, "kosz mocniejszy od badania")
	return true


func test_burns_machines_not_soldiers() -> bool:
	for unit: int in BattleConfig.FIRE_ARROW_BURNS + ([U.AXE_WARRIOR, U.RIDER] as Array[int]):
		var b := _battle(unit, U.ARCHER)
		var enemy := _unit(b, SIDE.ATTACKER)
		_unit(b, SIDE.DEFENDER).cooldown = 0
		b._strike_unit(_unit(b, SIDE.DEFENDER), enemy)
		assert_eq(enemy.fire > 0, BattleConfig.FIRE_ARROW_BURNS.has(unit), "płonie: %s" % UnitTypes.unit_name(unit))
	return true


## Trafienia częstsze niż co sekundę (kilku łuczników) nie mogą odsuwać obrażeń: ogień zabiera tyle samo co sekundę przy
## każdym odstępie strzałów (LEKCJE, L33).
func test_many_archers_do_not_stop_the_fire() -> bool:
	for gap: int in [1, 7, 10, 15, 29, 30, 45]:
		var b := _battle(U.RAM, U.ARCHER)
		var ram := _unit(b, SIDE.ATTACKER)
		ram.hp = 1000
		for i in 10 * BattleConfig.TICK_HZ:
			if i % gap == 0:
				b._ignite(ram)
			b._burn_units()
		assert_eq(1000 - ram.hp, 10 * TrapConfig.UNIT_FIRE_DAMAGE_PER_S, "trafienie co %d kroków" % gap)
	return true


## To samo w strzałach: dwóch łuczników na zmianę co pół sekundy podpala Taran tak samo jak jeden.
func test_two_archers_alternating() -> bool:
	var bot := BotCastle.generate(BotCastle.seed_for(1337, 0), 0)
	var b := Battle.create_squads(bot.grid, bot.objective, [[U.RAM, 1]], [[U.ARCHER, 2]], bot.spawn, 7)
	var r := Research.new()
	r.done["O34"] = true
	b.apply_research(SIDE.DEFENDER, r)
	var ram := _unit(b, SIDE.ATTACKER)
	var archers: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == SIDE.DEFENDER:
			f.wall = b.objective
			archers.append(f)
	var burned := 0
	for i in 10 * BattleConfig.TICK_HZ:
		if i % 15 == 0:
			var f := archers[(i / 15) % 2]
			f.cooldown = 0
			b._strike_unit(f, ram)
		ram.hp = 1000
		b._burn_units()
		burned += 1000 - ram.hp
	assert_eq(burned, 10 * TrapConfig.UNIT_FIRE_DAMAGE_PER_S, "ogień 4 HP na sekundę")
	return true


## Zamek bez pułapek: machina i tak traci HP od ognia, przez TrapConfig.UNIT_FIRE_S sekund.
func test_fire_works_without_traps() -> bool:
	var b := _battle(U.RAM, U.ARCHER)
	assert_true(b.traps.is_empty(), "bez pułapek")
	var ram := _unit(b, SIDE.ATTACKER)
	_unit(b, SIDE.DEFENDER).cooldown = 0
	b._strike_unit(_unit(b, SIDE.DEFENDER), ram)
	_unit(b, SIDE.DEFENDER).hp = 0
	var hp := ram.hp
	for i in 10 * BattleConfig.TICK_HZ:
		b.tick += 1
		b._burn_units()
	assert_eq(hp - ram.hp, TrapConfig.UNIT_FIRE_S * TrapConfig.UNIT_FIRE_DAMAGE_PER_S, "ogień zabiera HP")
	assert_eq(ram.fire, 0, "i gaśnie")
	var stepped := _battle(U.RAM, U.ARCHER)
	var target := _unit(stepped, SIDE.ATTACKER)
	target.fire = 2 * BattleConfig.TICK_HZ
	for i in BattleConfig.TICK_HZ:
		stepped.step()
	assert_eq(target.fire, BattleConfig.TICK_HZ, "krok bitwy gasi ogień także bez pułapek")
	return true


func test_flaming_arrow_is_drawn() -> bool:
	var b := _battle(U.RAM, U.ARCHER)
	b.record_fx = true
	_unit(b, SIDE.DEFENDER).cooldown = 0
	b._strike_unit(_unit(b, SIDE.DEFENDER), _unit(b, SIDE.ATTACKER))
	var fx := b.take_fx()
	assert_eq(fx[0][2], Battle.FX_FIRE_ARROW, "zdarzenie strzały zapalającej")
	assert_eq(BattleEffects.missile_for(fx[0][2]), BattleEffects.Missile.FIRE_ARROW, "strzała z płomykiem")
	return true


func test_wiki_and_tech() -> bool:
	assert_true(WikiText.building_body(K.FLETCHER).has(Lang.t(WikiText.FIRE_ARROWS_TEXT)), "wiki: Grotnik")
	assert_eq(TechTree.requires("O34"), ["A42"] as Array[String], "wymaga A42")
	assert_eq(TechTree.age("O34"), 1, "epoka II")
	assert_true(not TechTree.is_leveled("O34"), "jeden poziom")
	return true


func test_deterministic() -> bool:
	var runs: Array = []
	for i in 2:
		var b := _battle(U.RAM, U.ARCHER)
		b.run(900)
		var state: Array = [b.tick, b.winner]
		for f in b.fighters:
			state.append([f.x, f.y, f.hp, f.fire])
		runs.append(state)
	assert_eq(runs[0], runs[1], "ten sam seed: ten sam przebieg")
	return true
