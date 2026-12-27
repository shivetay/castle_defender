extends TestCase
## O9 Machikuły (#445, #103 PR 5 z 9, ADR 0187): co MACHICOLATION_EVERY_S sekund każdy atakujący, którego kratka styka
## się z Murem, basztą albo bramą obrońcy od poziomu 11, traci MACHICOLATION_DAMAGE HP, raz niezależnie od liczby
## umocnień obok. Omija jadących w Wieży oblężniczej i tych, którzy weszli na mur; Kot osłania jak przed smołą.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const HIT := BattleConfig.MACHICOLATION_DAMAGE


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


## Bitwa z umocnieniem `kind` na poziomie `level` 8 kratek pod Dworem.
func _battle(kind: int, level: int, o9: bool, attackers: Dictionary, seed_value: int = 5) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var spot := grid.spot_near(grid.buildings[objective].position + Vector2i(0, 8), kind, 12)
	assert_true(grid.place(spot, kind, level) != 0, "umocnienie stoi")
	var b := Battle.create(grid, objective, attackers, {}, SPAWN, seed_value)
	var codes: Array[String] = []
	if o9:
		codes.append("O9")
	b.apply_research(SIDE.DEFENDER, _research(codes))
	return b


func _fort(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Ile HP traci pierwszy atakujący na kratce `offset` od rogu umocnienia w jednym zrzucie kamieni.
func _loss(b: Battle, kind: int, offset: Vector2i = Vector2i(-1, 0)) -> int:
	var f := b.fighters[0]
	_put(f, _fort(b, kind).rect.position + offset)
	var before := f.hp
	b._machicolations()
	return before - f.hp


func test_tech_and_config() -> bool:
	assert_true(Battle.battle_tech_codes().has("O9"), "O9 działa w bitwie")
	assert_true(not TechTree.effect("O9").contains("efekt wkrótce"), "O9 ma już efekt")
	assert_eq(BattleConfig.MACHICOLATION_MIN_LEVEL, 11, "od poziomu 11")
	assert_eq(HIT, 12, "12 HP")
	assert_eq(BattleConfig.MACHICOLATION_EVERY_S, 2, "co 2 s")
	return true


func test_which_forts_drop_stones() -> bool:
	for kind: int in [K.PALISADE, K.GATE, K.TOWER, K.ROUND_TOWER]:
		assert_eq(_loss(_battle(kind, 11, true, {U.AXE_WARRIOR: 1}), kind), HIT, "%s od poziomu 11" % BuildingTypes.NAMES[kind])
	assert_eq(_loss(_battle(K.BASTION, 21, true, {U.AXE_WARRIOR: 1}), K.BASTION), HIT, "Bastion")
	assert_eq(_loss(_battle(K.PALISADE, 16, true, {U.AXE_WARRIOR: 1}), K.PALISADE), HIT, "Mur epoki IV")
	assert_eq(_loss(_battle(K.PALISADE, 10, true, {U.AXE_WARRIOR: 1}), K.PALISADE), 0, "Ostrokół poziomu 10 bez machikuł")
	assert_eq(_loss(_battle(K.RAMPART, 11, true, {U.AXE_WARRIOR: 1}), K.RAMPART), 0, "Wał bez machikuł")
	return true


func test_only_next_to_a_standing_fort() -> bool:
	var b := _battle(K.PALISADE, 11, true, {U.AXE_WARRIOR: 1})
	assert_eq(_loss(b, K.PALISADE, Vector2i(-1, -1)), HIT, "po skosie też pod murem")
	assert_eq(_loss(b, K.PALISADE, Vector2i(-2, 0)), 0, "dwie kratki dalej bezpiecznie")
	var s := _fort(b, K.PALISADE)
	s.hp = 0
	b._destroy(s)
	assert_eq(_loss(b, K.PALISADE), 0, "zburzony mur nic nie zrzuca")
	return true


## Baszta 2×2 i trzy kratki muru wokół atakującego dalej dają jedno trafienie.
func test_one_hit_next_to_many_walls() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var c := grid.spot_near(grid.buildings[objective].position + Vector2i(0, 8), K.TOWER, 12).position
	var placed := 0
	for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if grid.place(Rect2i(c + d, Vector2i.ONE), K.PALISADE, 11) != 0:
			placed += 1
	assert_eq(placed, 3, "trzy kratki muru")
	var b := Battle.create(grid, objective, {U.AXE_WARRIOR: 1}, {}, SPAWN, 5)
	b.apply_research(SIDE.DEFENDER, _research(["O9"] as Array[String]))
	var f := b.fighters[0]
	_put(f, c + Vector2i(1, 1))
	var before := f.hp
	b._machicolations()
	assert_eq(before - f.hp, HIT, "jedno trafienie w narożniku")
	return true


func test_who_is_safe() -> bool:
	var b := _battle(K.PALISADE, 11, true, {U.AXE_WARRIOR: 1})
	b.fighters[0].climbed = true
	assert_eq(_loss(b, K.PALISADE), 0, "kto wszedł na mur, jest bezpieczny")
	b.fighters[0].climbed = false
	b.fighters[0].aboard = 99
	assert_eq(_loss(b, K.PALISADE), 0, "jadący w Wieży oblężniczej jest bezpieczny")
	b = _battle(K.PALISADE, 11, true, {U.RAM: 1})
	assert_eq(_loss(b, K.PALISADE), HIT, "Taran dostaje normalnie")
	b = _battle(K.PALISADE, 11, true, {U.RAM: 1, U.MANTLET: 1})
	var cell := _fort(b, K.PALISADE).rect.position + Vector2i(-1, 0)
	var ram: Battle.Fighter = null
	for f in b.fighters:
		_put(f, cell)
		if f.unit == U.RAM:
			ram = f
	var before := ram.hp
	b._machicolations()
	assert_eq(before - ram.hp, HIT * BattleConfig.MANTLET_PERCENT / 100, "Kot osłania Taran")
	return true


func test_defender_is_not_hurt() -> bool:
	var b := _battle(K.PALISADE, 11, true, {U.AXE_WARRIOR: 1})
	b.fighters[0].side = SIDE.DEFENDER
	assert_eq(_loss(b, K.PALISADE), 0, "obrońcy nic się nie dzieje")
	return true


## Krok bitwy zrzuca kamienie co MACHICOLATION_EVERY_S i tylko z O9.
func test_step_rhythm() -> bool:
	for o9: bool in [true, false]:
		var b := _battle(K.PALISADE, 11, o9, {U.AXE_WARRIOR: 1})
		var f := b.fighters[0]
		f.stun = 100000
		_put(f, _fort(b, K.PALISADE).rect.position + Vector2i(-1, 0))
		f.hp = 100000
		for t in 3 * BattleConfig.MACHICOLATION_EVERY_S * BattleConfig.TICK_HZ:
			b.step()
		assert_eq(100000 - f.hp, 3 * HIT if o9 else 0, "trzy zrzuty w 6 s, O9 %s" % str(o9))
	return true


func test_stones_are_drawn() -> bool:
	var b := _battle(K.PALISADE, 11, true, {U.AXE_WARRIOR: 1})
	b.record_fx = true
	_loss(b, K.PALISADE)
	var events := b.take_fx()
	assert_eq(events.size(), 1, "jedno zdarzenie")
	assert_eq(events[0][1], Battle.Fx.SHOT, "kamień leci z muru")
	assert_eq(BattleEffects.missile_for(events[0][2]), BattleEffects.Missile.STONE, "rysuje się kamień")
	return true


func test_deterministic_battle() -> bool:
	var army := {U.AXE_WARRIOR: 12, U.RAM: 2}
	var sums: Array[int] = []
	for run in 2:
		var b := _battle(K.GATE, 11, true, army, 41)
		b.record_fx = run == 1
		b.run(BattleConfig.TICK_HZ * 300)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma, także z zapisem efektów")
	var plain := _battle(K.GATE, 11, false, army, 41)
	plain.run(BattleConfig.TICK_HZ * 300)
	assert_true(plain.checksum() != sums[0], "O9 zmienia przebieg bitwy")
	return true
