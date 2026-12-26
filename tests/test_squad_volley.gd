extends TestCase
## Salwa oddziału (#1001, ADR 0225): Muszkieterzy i Fizylierzy jednego oddziału strzelają do jednostek w tym samym kroku.
## Nabity strzelec czeka na resztę najwyżej 1 s i tylko wtedy, gdy ktoś zdąży dołączyć. Od 4 luf naraz strzał bije o 15%
## mocniej. Mniejsza grupa, budynki, bagnet i kolba działają jak bez salwy. Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const TOUGH := 1_000_000


## Otwarte pole z samym donżonem: bitwa jednostek bez murów.
func _battle(attackers: Array, defenders: Array, seed_value: int = 1001) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var b := Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)
	b.record_fx = true
	return b


func _all(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.wall = 0
	f.path.clear()


## Napastnicy `squads` z gotowością `cooldowns` o `distance` kratek od nieruchomego celu, który nie ginie.
func _range(squads: Array, cooldowns: Array, distance: int = 4, codes: Array[String] = []) -> Battle:
	var b := _battle(squads, [[U.AXE_WARRIOR, 1]])
	var research := Research.new()
	for code in codes:
		research.done[code] = true
	b.apply_research(SIDE.ATTACKER, research)
	var shooters := _all(b, SIDE.ATTACKER)
	for i in shooters.size():
		_put(shooters[i], Vector2i(32, 50))
		shooters[i].cooldown = int(cooldowns[i % cooldowns.size()])
	var enemy := _all(b, SIDE.DEFENDER)[0]
	_put(enemy, Vector2i(32 + distance, 50))
	enemy.hp = TOUGH
	enemy.stun = TOUGH
	return b


## Ile strzałów jednostek padło w kolejnych krokach: {krok: liczba}.
func _shots(b: Battle, ticks: int) -> Dictionary:
	var out := {}
	b.take_fx()
	for i in ticks:
		b.step()
	for e in b.take_fx():
		if e[1] == Battle.Fx.SHOT and e[2] >= 0:
			out[e[0]] = int(out.get(e[0], 0)) + 1
	return out


## Pięciu z rozrzuconą gotowością (do 24 kroków) strzela razem, gdy ostatni nabije, i dalej co pełne przeładowanie (2 s).
func test_squad_fires_together() -> bool:
	for unit: int in [U.MUSKETEER, U.FUSILIER]:
		var b := _range([[unit, 5]], [1, 7, 13, 19, 25])
		assert_eq(_shots(b, 90), {25: 5, 85: 5}, "%s: dwie salwy po 5" % UnitTypes.unit_name(unit))
	var gun := _range([[U.ARQUEBUSIER, 5]], [1, 7, 13, 19, 25])
	assert_eq(_shots(gun, 30), {1: 1, 7: 1, 13: 1, 19: 1, 25: 1}, "Hakownik strzela, gdy nabije")
	return true


## Trzech to za mało na salwę: strzelają od razu. Dwa oddziały po trzech nie łączą się w jedną.
func test_small_squad_does_not_wait() -> bool:
	assert_eq(_shots(_range([[U.MUSKETEER, 3]], [1, 7, 13]), 30), {1: 1, 7: 1, 13: 1}, "trzech bez czekania")
	assert_eq(_shots(_range([[U.MUSKETEER, 3], [U.MUSKETEER, 3]], [1, 7, 13]), 30), {1: 2, 7: 2, 13: 2}, "oddziały osobno")
	return true


## Kto nabije później niż za 1 s, nie wstrzymuje reszty, a w następnej salwie jest już z nimi.
func test_straggler_joins_next_volley() -> bool:
	var b := _range([[U.MUSKETEER, 5]], [1, 1, 1, 1, 45])
	assert_eq(_shots(b, 110), {1: 4, 61: 5}, "czterech od razu, piąty czeka na ich następną salwę")
	return true


## Średni strzał w salwie jest o 15% mocniejszy niż ten sam strzał bez niej (oddziały po jednym), przy rozrzucie obrażeń.
func test_volley_bonus() -> bool:
	var means: Array[float] = []
	for squads: Array in [[[U.MUSKETEER, 10]], [[U.MUSKETEER, 1], [U.MUSKETEER, 1], [U.MUSKETEER, 1], [U.MUSKETEER, 1], [U.MUSKETEER, 1]]]:
		var b := _range(squads, [1])
		var count := 0
		for n: int in _shots(b, 1800).values():
			count += n
		assert_true(count >= 100, "dość strzałów do średniej: %d" % count)
		means.append(float(TOUGH - _all(b, SIDE.DEFENDER)[0].hp) / count)
	var ratio := means[0] / means[1]
	assert_true(ratio > 1.11 and ratio < 1.19, "premia ok. 15%%, jest %.3f" % ratio)
	return true


## Gdy cel padnie od pierwszych kul salwy, reszta bije następnego wroga w zasięgu zamiast trupa.
func test_rest_of_volley_takes_next_target() -> bool:
	var b := _battle([[U.MUSKETEER, 5]], [[U.AXE_WARRIOR, 2]])
	for f in _all(b, SIDE.ATTACKER):
		_put(f, Vector2i(32, 50))
		f.cooldown = 1
	var enemies := _all(b, SIDE.DEFENDER)
	_put(enemies[0], Vector2i(35, 50))
	_put(enemies[1], Vector2i(36, 50))
	enemies[0].hp = 1
	enemies[1].hp = TOUGH
	for e in enemies:
		e.stun = TOUGH
	assert_eq(_shots(b, 1), {1: 5}, "salwa pięciu")
	assert_true(not enemies[0].alive(), "pierwszy cel padł")
	assert_true(enemies[1].hp < TOUGH - 3 * 20, "reszta trafia drugiego")
	return true


## Bagnet (A17) z 1 kratki nie czeka na oddział i nie ma premii salwy.
func test_bayonet_does_not_wait() -> bool:
	var b := _range([[U.FUSILIER, 5]], [1, 7, 13, 19, 25], 1, ["A17"])
	var enemy := _all(b, SIDE.DEFENDER)[0]
	b.step()
	assert_true(enemy.hp < TOUGH, "pierwszy kłuje od razu")
	assert_eq(_melee_damage(U.FUSILIER, true, ["A17"]), _melee_damage(U.FUSILIER, false, ["A17"]), "pięć kłuć naraz bez premii")
	return true


## Obrażenia pięciu strzelców `unit` o 1 kratkę od celu przez 5 s: w jednym oddziale (`together`) albo w pięciu po jednym.
## Kolejność i seed są te same, więc bez premii salwy wynik jest równy co do punktu.
func _melee_damage(unit: int, together: bool, codes: Array[String] = [], wet: int = 0) -> int:
	var squads: Array = [[unit, 5]] if together else [[unit, 1], [unit, 1], [unit, 1], [unit, 1], [unit, 1]]
	var b := _range(squads, [1], 1, codes)
	for f in _all(b, SIDE.ATTACKER):
		f.wet = wet
	for i in 150:
		b.step()
	var dealt := TOUGH - _all(b, SIDE.DEFENDER)[0].hp
	assert_true(dealt > 0, "cel dostaje obrażenia")
	return dealt


## Z mokrym prochem (#1273) strzelec bije kolbą od razu, bez czekania na oddział i bez premii salwy.
func test_wet_powder_does_not_wait() -> bool:
	for unit: int in [U.MUSKETEER, U.FUSILIER]:
		var b := _range([[unit, 5]], [1, 7, 13, 19, 25], 1)
		for f in _all(b, SIDE.ATTACKER):
			f.wet = TOUGH
		b.step()
		assert_true(_all(b, SIDE.DEFENDER)[0].hp < TOUGH, "%s: pierwszy bije od razu" % UnitTypes.unit_name(unit))
		assert_eq(_melee_damage(unit, true, [], TOUGH), _melee_damage(unit, false, [], TOUGH), "kolba bez premii")
	return true


## Załoga na stanowiskach donżonu (mieści czterech) i na Drodze krytej strzela salwą tak samo jak w polu.
func test_stations_fire_volleys() -> bool:
	for trench: bool in [false, true]:
		var b := _battle([[U.AXE_WARRIOR, 1]], [[U.MUSKETEER, BattleConfig.SQUAD_VOLLEY_MIN]])
		var shooters := _all(b, SIDE.DEFENDER)
		var post := shooters[0].cell()
		if trench:
			post = Vector2i(32, 50)
			b.covered_way[post] = 21
		for i in shooters.size():
			if trench:
				_put(shooters[i], post)
			else:
				assert_true(shooters[i].wall != 0, "strzelec %d stoi na donżonie" % i)
			shooters[i].cooldown = 1 + 6 * i
		var enemy := _all(b, SIDE.ATTACKER)[0]
		_put(enemy, post + Vector2i(0, 4))
		enemy.hp = TOUGH
		enemy.stun = TOUGH
		assert_eq(_shots(b, 90), {19: 4, 79: 4}, "Droga kryta: salwy po 4" if trench else "donżon: salwy po 4")
	return true


## W budynek strzelec bije od razu, bez czekania na oddział i bez premii.
func test_buildings_without_volley() -> bool:
	var b := _range([[U.MUSKETEER, 5]], [0])
	var keep: Battle.Structure = b.structures.values()[0]
	var f := _all(b, SIDE.ATTACKER)[0]
	b.take_fx()
	b._stepping = true
	b._strike_structure(f, keep)
	b._stepping = false
	assert_eq(b.take_fx().size(), 1, "strzał w budynek pada od razu")
	assert_eq(b.structure_hit(f, keep), UnitTypes.attack(U.MUSKETEER), "bez premii salwy")
	return true


## Obrońcy też strzelają salwą, a cała bitwa jest powtarzalna; inny seed daje inną.
func test_defenders_and_determinism() -> bool:
	var sums: Array[int] = []
	var salvos: Array[int] = []
	for seed_value: int in [5, 5, 6]:
		var b := _battle([[U.AXE_WARRIOR, 10], [U.MUSKETEER, 8]], [[U.FUSILIER, 8], [U.MUSKETEER, 8]], seed_value)
		var best := 0
		for n: int in _shots(b, 1500).values():
			best = maxi(best, n)
		salvos.append(best)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama bitwa")
	assert_true(sums[0] != sums[2], "inny seed, inna bitwa")
	assert_true(salvos[0] >= 4, "w bitwie padła salwa: %d" % salvos[0])
	return true
