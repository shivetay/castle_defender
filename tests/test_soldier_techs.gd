extends TestCase
## A67 Ostrzenie broni i A68 Wzmocnione pancerze (ADR 0244): +2% obrażeń w jednostki i +2% HP żołnierzy na poziom, po obu
## stronach. Poziom atakującego przychodzi z serwera w `techs` („A67:3”), obrońcy z kopii zamku.

const MIGRATION := "res://supabase/migrations/20270630110000_soldier_techs.sql"
const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const SIDE := Battle.Side


func _research(levels: Dictionary) -> Research:
	var r := Research.new()
	for code: String in levels:
		r.done[code] = true
		if int(levels[code]) > 1:
			r.levels[code] = int(levels[code])
	return r


func _battle(attackers: Array, defenders: Array) -> Battle:
	var bot := BotCastle.generate(BotCastle.seed_for(1337, 0), 0)
	return Battle.create_squads(bot.grid, bot.objective, attackers, defenders, bot.spawn, 7)


func _first(b: Battle, side: int, unit: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.unit == unit:
			return f
	return null


func test_who_is_a_soldier() -> bool:
	for unit: int in [U.ARCHER, U.AXE_WARRIOR, U.RIDER, U.JAVELINEER]:
		assert_true(BattleConfig.is_soldier(unit), "żołnierz: %s" % UnitTypes.unit_name(unit))
	for unit: int in [U.RAM, U.MANTLET, U.BALLISTA, U.SIEGE_TOWER, U.WAGON, U.BARBER_SURGEON, U.DRUMMER, U.DIGGER, U.MEDIC_TENT]:
		assert_true(not BattleConfig.is_soldier(unit), "bez premii: %s" % UnitTypes.unit_name(unit))
	return true


## Premia nie ginie w zaokrągleniu: 100 trafień po 7 z +12% daje dokładnie 784, a nie 700.
func test_damage_carries_fractions() -> bool:
	for level: int in [0, 1, 6]:
		var b := _battle([[U.ARCHER, 1], [U.BALLISTA, 1]], [])
		if level > 0:
			b.apply_research(SIDE.ATTACKER, _research({"A67": level}))
		var sum := 0
		var machine := 0
		for i in 100:
			sum += b._sharpened(_first(b, SIDE.ATTACKER, U.ARCHER), 7)
			machine += b._sharpened(_first(b, SIDE.ATTACKER, U.BALLISTA), 7)
		assert_eq(sum, 700 + 14 * level, "łucznik, poziom %d" % level)
		assert_eq(machine, 700, "machina bez premii")
	return true


func test_only_units_are_hit_harder() -> bool:
	var units: Array[int] = []
	var buildings: Array[int] = []
	for level: int in [0, 6]:
		var b := _battle([[U.AXE_WARRIOR, 1]], [[U.SHIELDBEARER, 1]])
		if level > 0:
			b.apply_research(SIDE.ATTACKER, _research({"A67": level}))
		var axe := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
		var enemy := _first(b, SIDE.DEFENDER, U.SHIELDBEARER)
		var house: Battle.Structure = b.structures[b.objective]
		var on_unit := 0
		var on_house := 0
		for i in 100:
			enemy.hp = 1000
			axe.cooldown = 0
			b._strike_unit(axe, enemy)
			on_unit += 1000 - enemy.hp
			house.hp = house.max_hp
			axe.cooldown = 0
			b._strike_structure(axe, house)
			on_house += house.max_hp - house.hp
		units.append(on_unit)
		buildings.append(on_house)
	@warning_ignore("integer_division")
	assert_eq(units[1], units[0] * 112 / 100, "+12% w jednostki")
	assert_eq(buildings[1], buildings[0], "budynki bez zmian")
	return true


func test_armor_raises_hp() -> bool:
	var army := [[U.ARCHER, 1], [U.RIDER, 1], [U.RAM, 1]]
	var b := _battle(army, [[U.SHIELDBEARER, 1]])
	b.apply_research(SIDE.ATTACKER, _research({"A68": 6}))
	for unit: int in [U.ARCHER, U.RIDER]:
		var f := _first(b, SIDE.ATTACKER, unit)
		@warning_ignore("integer_division")
		assert_eq(f.hp, (UnitTypes.hp(unit) * 112 + 50) / 100, "+12%% HP: %s" % UnitTypes.unit_name(unit))
		assert_eq(b.max_hp_of(f), f.hp, "pełna wytrzymałość")
	assert_eq(_first(b, SIDE.ATTACKER, U.RAM).hp, UnitTypes.hp(U.RAM), "machina bez premii")
	assert_eq(_first(b, SIDE.DEFENDER, U.SHIELDBEARER).hp, UnitTypes.hp(U.SHIELDBEARER), "obrońca bez badania")
	b.apply_research(SIDE.DEFENDER, _research({"A68": 1}))
	@warning_ignore("integer_division")
	assert_eq(_first(b, SIDE.DEFENDER, U.SHIELDBEARER).hp, (UnitTypes.hp(U.SHIELDBEARER) * 102 + 50) / 100, "obrońca poziom 1")
	return true


## Poziom 1 to jedyny, jaki da się zbadać w epoce I, więc musi coś dać każdemu żołnierzowi, a następne poziomy nie mogą nic zabierać.
func test_every_armor_level_counts() -> bool:
	var levels: Array[Battle] = []
	for level in 7:
		var b := _battle([[U.ARCHER, 1]], [[U.ARCHER, 1]])
		if level > 0:
			b.apply_research(SIDE.ATTACKER, _research({"A68": level}))
		levels.append(b)
	for unit: int in U.values():
		if not BattleConfig.is_soldier(unit):
			continue
		var last := 0
		for level in 7:
			var f := _first(levels[level], SIDE.ATTACKER, U.ARCHER)
			f.unit = unit
			var hp := levels[level].max_hp_of(f)
			f.unit = U.ARCHER
			assert_true(hp > last if level < 2 else hp >= last, "%s, poziom %d: %d po %d" % [UnitTypes.unit_name(unit), level, hp, last])
			last = hp
	return true


## Reszta A67 zmienia następne trafienia, więc musi być w sumie kontrolnej; bez niej suma zostaje stara.
func test_fraction_in_checksum() -> bool:
	var b := _battle([[U.ARCHER, 1]], [[U.ARCHER, 1]])
	var before := b.checksum()
	b.fighters[0].edge = 14
	assert_true(b.checksum() != before, "reszta zmienia sumę")
	b.fighters[0].edge = 0
	assert_eq(b.checksum(), before, "bez reszty suma bez zmian")
	return true


func test_attacker_levels_from_server() -> bool:
	var techs := AttackLaunch.parse_techs(["A67", "A68", "A67:6", "A68:2", "A67:7", "A68:1", "O33", "G36:2"])
	assert_eq(techs, ["A67", "A68", "A67:6", "A68:2"] as Array[String], "tylko poprawne poziomy")
	var r := AttackLaunch.research_of(techs)
	assert_eq([r.level("A67"), r.level("A68")], [6, 2], "poziomy w bitwie")
	assert_eq(AttackLaunch.research_of(["A67:6"] as Array[String]).level("A67"), 0, "poziom bez zbadanej nic nie daje")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("unnest(array['%s'])" % "', '".join(AttackLaunch.TECHS)), "kody w launch_attack")
	assert_true(sql.contains("unnest(array['%s'])" % "', '".join(AttackLaunch.LEVELED_TECHS)), "poziomy w launch_attack")
	for code in AttackLaunch.LEVELED_TECHS:
		for level in range(2, TechTree.max_level_any(code) + 1):
			assert_true(sql.contains("'%s:%d'" % [code, level]), "kolumna przyjmuje %s:%d" % [code, level])
	return true


func test_panel_and_wiki() -> bool:
	assert_eq(ResearchPanel.level_text(_research({"A67": 2}), "A67", 5), "Obrażenia żołnierzy +4%, następny poziom +6%", "A67")
	assert_eq(ResearchPanel.level_text(_research({"A68": 6}), "A68", 5), "HP żołnierzy +12%", "A68 na końcu")
	assert_true(WikiText.building_body(K.BARRACKS).has(Lang.t(WikiText.SOLDIER_TECHS_TEXT)), "wiki: Kwatery")
	return true


func test_deterministic() -> bool:
	var runs: Array = []
	for i in 2:
		var b := _battle([[U.AXE_WARRIOR, 6], [U.ARCHER, 4]], [[U.ARCHER, 4], [U.SHIELDBEARER, 4]])
		b.apply_research(SIDE.ATTACKER, _research({"A67": 6, "A68": 3}))
		b.apply_research(SIDE.DEFENDER, _research({"A67": 2, "A68": 6}))
		b.run(1200)
		var state: Array = [b.tick, b.winner]
		for f in b.fighters:
			state.append([f.x, f.y, f.hp, f.edge])
		runs.append(state)
	assert_eq(runs[0], runs[1], "ten sam seed i poziomy: ten sam przebieg")
	return true
