extends TestCase
## O7 Brona i most zwodzony (#443, #103 PR 3 z 9, ADR 0057): gdy Brama z broną (Brama od poziomu 11) obrońcy z O7
## pierwszy raz w bitwie spada do 0 HP, nie pada, tylko opada brona: brama wraca z O7_PORTCULLIS_HP_PERCENT% max HP,
## ogień na niej gaśnie, a ona dalej zamyka przejazd. Raz na bitwę; bez O7 i poniżej poziomu 11 brama pada od razu.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


## Dwór i brama na poziomie `level` 6 kratek pod nim: [siatka, id Dworu, id bramy].
func _castle(level: int) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var spot := grid.spot_near(grid.buildings[objective].position + Vector2i(0, 6), K.GATE, 12)
	var gate := grid.place(spot, K.GATE, level)
	return [grid, objective, gate]


func _battle(level: int, o7: bool, rams: int = 0, seed_value: int = 5) -> Battle:
	var c := _castle(level)
	var attackers := {U.RAM: rams} if rams > 0 else {}
	var b := Battle.create(c[0] as BuildGrid, int(c[1]), attackers, {}, SPAWN, seed_value)
	var codes: Array[String] = []
	if o7:
		codes.append("O7")
	b.apply_research(SIDE.DEFENDER, _research(codes))
	return b


func _gate(b: Battle) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == K.GATE:
			return b.structures[id]
	return null


func test_tech_and_config() -> bool:
	assert_true(Battle.battle_tech_codes().has("O7"), "O7 działa w bitwie")
	assert_true(not TechTree.effect("O7").contains("efekt wkrótce"), "O7 ma już efekt")
	assert_eq(BattleConfig.O7_PORTCULLIS_HP_PERCENT, 50, "brona: 50% max HP bramy")
	assert_eq(BattleConfig.O7_MIN_GATE_LEVEL, 11, "brona od Bramy z broną (poziom 11)")
	return true


func test_portcullis_drops_once() -> bool:
	var b := _battle(11, true)
	var g := _gate(b)
	assert_true(not g.portcullis, "brona na starcie podniesiona")
	g.hp = 0
	b._destroy(g)
	assert_true(g.portcullis, "brona opadła")
	assert_eq(g.hp, g.max_hp * BattleConfig.O7_PORTCULLIS_HP_PERCENT / 100, "brama wraca z 50% HP")
	assert_true(b._structure_at(g.rect.position) == g, "brama dalej zamyka przejazd")
	g.hp = 0
	b._destroy(g)
	assert_eq(g.hp, 0, "drugi raz brama pada")
	assert_true(b._structure_at(g.rect.position) == null, "przejazd otwarty")
	return true


func test_no_effect_without_o7_or_below_level_11() -> bool:
	for entry: Array in [[10, true], [11, false]]:
		var b := _battle(int(entry[0]), bool(entry[1]))
		var g := _gate(b)
		g.hp = 0
		b._destroy(g)
		assert_eq(g.hp, 0, "poziom %d, O7 %s: brama pada od razu" % [entry[0], str(entry[1])])
		assert_true(not g.portcullis, "bez brony")
	return true


func test_fire_drops_portcullis_and_goes_out() -> bool:
	var b := _battle(12, true)
	var g := _gate(b)
	g.hp = 1
	g.burning = BattleConfig.TICK_HZ + 1  # następny tick zabiera FIRE_DAMAGE_PER_S
	b._burn(g)
	assert_true(g.portcullis, "brona opada także od ognia")
	assert_eq(g.burning, 0, "ogień na bramie gaśnie")
	assert_true(g.hp > 0, "brama stoi")
	return true


## Tarany pod bramą poziomu 11: z O7 brama wytrzymuje dłużej, a ten sam seed daje ten sam przebieg.
func test_deterministic_battle() -> bool:
	var sums: Array[int] = []
	for run in 2:
		var b := _battle(11, true, 4, 41)
		b.run(BattleConfig.TICK_HZ * 300)
		sums.append(b.checksum())
		assert_true(_gate(b).portcullis, "tarany wyłamały bramę i opadła brona")
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	var plain := _battle(11, false, 4, 41)
	var with_o7 := _battle(11, true, 4, 41)
	var fell_plain := -1
	var fell_o7 := -1
	for t in BattleConfig.TICK_HZ * 300:
		if plain.winner == Battle.Winner.NONE:
			plain.step()
		if with_o7.winner == Battle.Winner.NONE:
			with_o7.step()
		if fell_plain < 0 and _gate(plain).hp <= 0:
			fell_plain = t
		if fell_o7 < 0 and _gate(with_o7).hp <= 0:
			fell_o7 = t
	assert_true(fell_plain >= 0, "bez O7 tarany wyłamują bramę")
	assert_true(fell_o7 < 0 or fell_o7 > fell_plain, "z O7 brama pada później")
	return true
