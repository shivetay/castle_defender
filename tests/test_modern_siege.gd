extends TestCase
## Szturm epok V i VI (ADR 0248): jednostki od epoki V biją budynki od poziomu 21 mocniej (artyleria jeszcze mocniej),
## a działa w zamku z Dworem epoki V i VI biją słabiej. Zamki i jednostki epok I–IV zostają bez zmian. Petarda i mina mają
## własne, stałe obrażenia i premii nie dostają.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
## Poziomy na granicach epok: V zaczyna się od 21, VI od 26.
const OLD_LEVELS: Array[int] = [1, 5, 10, 15, 16, 20]
const NEW_LEVELS: Array[int] = [21, 25, 26, 30]


## Zamek z Dworem poziomu `manor` i Redutą (własny proch) poziomu `redoubt`, z O11 obrońcy.
func _battle(manor: int, redoubt: int, attackers: Array = [[U.AXE_WARRIOR, 6]], seed_value: int = 248) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	grid.place(grid.spot_around(grid.buildings[keep], K.MANOR, 20), K.MANOR, manor)
	grid.place(grid.spot_around(grid.buildings[keep], K.REDOUBT, 20), K.REDOUBT, redoubt)
	var b := Battle.create_squads(grid, keep, attackers, [[U.ARCHER, 3]], SPAWN, seed_value)
	var techs := Research.new()
	techs.done["O11"] = true
	b.apply_research(SIDE.DEFENDER, techs)
	return b


func test_numbers() -> bool:
	assert_eq([BattleConfig.MODERN_SIEGE_PERCENT, BattleConfig.MODERN_ARTILLERY_PERCENT], [300, 500], "×3, artyleria ×5")
	assert_eq(BattleConfig.TOWER_GUN_ATTACK, 40, "działa epok I–IV: 40")
	assert_eq(BattleConfig.TOWER_GUN_ATTACK_BY_AGE, {4: 30, 5: 15}, "epoka V: 30, epoka VI: 15")
	return true


func test_old_levels_unchanged_for_every_unit() -> bool:
	for unit in UnitTypes.UNITS.size():
		for level in OLD_LEVELS:
			assert_eq(BattleConfig.siege_percent(unit, level), 100, "%s w poziom %d" % [UnitTypes.unit_name(unit), level])
	return true


func test_old_units_unchanged_against_new_levels() -> bool:
	for unit in UnitTypes.UNITS.size():
		if UnitTypes.age(unit) >= 4:
			continue
		for level in NEW_LEVELS:
			assert_eq(BattleConfig.siege_percent(unit, level), 100, "%s w poziom %d" % [UnitTypes.unit_name(unit), level])
	return true


func test_new_units_hit_new_buildings_harder() -> bool:
	for level in NEW_LEVELS:
		for unit: int in [U.MUSKETEER, U.GUARDSMAN, U.FUSILIER, U.GRENADIER]:
			assert_eq(BattleConfig.siege_percent(unit, level), 300, "%s, poziom %d" % [UnitTypes.unit_name(unit), level])
		for unit: int in [U.MORTAR, U.CANNON_ROYAL, U.TWELVE_POUNDER, U.HOWITZER, U.HORSE_ARTILLERY, U.ROCKETS]:
			assert_eq(BattleConfig.siege_percent(unit, level), 500, "%s, poziom %d" % [UnitTypes.unit_name(unit), level])
	assert_eq(Battle.structure_damage(U.FUSILIER, K.MANOR, 20), UnitTypes.attack(U.FUSILIER), "zamek epoki IV jak dotąd")
	assert_eq(Battle.structure_damage(U.FUSILIER, K.MANOR, 21), UnitTypes.attack(U.FUSILIER) * 3, "zamek epoki V")
	assert_eq(Battle.structure_damage(U.TWELVE_POUNDER, K.MANOR, 26), UnitTypes.attack(U.TWELVE_POUNDER) * 5, "działo")
	return true


func test_petard_and_mine_keep_their_damage() -> bool:
	for level: int in [20, 21, 26]:
		assert_eq(Battle.structure_damage(U.PETARDIER, K.GATE, level), BattleConfig.PETARD_DAMAGE, "petarda, poziom %d" % level)
		assert_eq(Battle.structure_damage(U.POWDER_MINER, K.PALISADE, level), BattleConfig.POWDER_MINE_DAMAGE, "mina, poziom %d" % level)
	return true


## Liczy się epoka Dworu, a nie budynku: ulepszenie Reduty nie osłabia jej działa.
func test_gun_attack_follows_manor_age() -> bool:
	for manor: int in [1, 16, 20]:
		assert_eq(_battle(manor, 26).tower_gun_attack, 40, "Dwór %d" % manor)
	for manor: int in [21, 25]:
		assert_eq(_battle(manor, 16).tower_gun_attack, 30, "Dwór %d" % manor)
	for manor: int in [26, 30]:
		for redoubt: int in [16, 26]:
			assert_eq(_battle(manor, redoubt).tower_gun_attack, 15, "Dwór %d, Reduta %d" % [manor, redoubt])
	return true


func test_same_seed_same_battle() -> bool:
	var army := [[U.FUSILIER, 10], [U.TWELVE_POUNDER, 4], [U.GRENADIER, 10]]
	var a := _battle(26, 26, army)
	var b := _battle(26, 26, army)
	a.run(60 * BattleConfig.TICK_HZ)
	b.run(60 * BattleConfig.TICK_HZ)
	assert_eq(a.checksum(), b.checksum(), "ten sam seed, ten sam przebieg")
	return true


func test_wiki_lines() -> bool:
	var line := Lang.t(WikiText.MODERN_SIEGE_TEXT)
	var guns := Lang.t(WikiText.MODERN_ARTILLERY_TEXT)
	assert_true(WikiText.unit_body(U.FUSILIER).has(line), "Fizylier")
	assert_true(WikiText.unit_body(U.MORTAR).has(guns), "Moździerz")
	for unit: int in [U.CULVERIN, U.PETARDIER, U.POWDER_MINER, U.AXE_WARRIOR]:
		assert_true(not WikiText.unit_body(unit).has(line) and not WikiText.unit_body(unit).has(guns), UnitTypes.unit_name(unit))
	assert_true(WikiText.building_body(K.POWDER_HOUSE).has(Lang.t(WikiText.MODERN_GUNS_TEXT)), "Prochownia")
	return true
