extends TestCase
## Strzelec konny (#624, ADR 0198): szybka jednostka epoki IV po A53, szkolona w Stajni. Strzela z kuszy w ruchu (strzał
## nie zatrzymuje jazdy), z wrogów w polu widzenia wybiera najpierw strzelców, przeładowuje jak Kusznik i nie odskakuje.
## Serwer zna te same liczby i bramkę wersji symulacji (migracja `*_mounted_crossbowman.sql`). Ten sam seed daje tę samą
## bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270507100000_mounted_crossbowman.sql"
const PGTAP := "res://supabase/tests/database/mounted_crossbowman_test.sql"


func _battle(attackers: Array, defenders: Array, seed_value: int = 1) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _side(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Kratka c, od której `cells` kratek w prawo to wolny ląd (miejsce na jazdę i cele).
func _open_row(b: Battle, cells: int) -> Vector2i:
	for y in range(4, 60):
		for x in range(2, 62 - cells):
			var ok := true
			for dx in range(0, cells + 1):
				ok = ok and b._free_ground(Vector2i(x + dx, y))
			if ok:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func test_stats_costs_and_stable() -> bool:
	var m := U.MOUNTED_CROSSBOWMAN
	assert_eq(m, 52, "jednostka 52, na końcu listy (serwer liczy po numerach)")
	assert_eq(UnitTypes.unit_name(m), "Strzelec konny", "nazwa")
	assert_eq(UnitTypes.unit_class(m), C.FAST, "klasa szybka")
	assert_eq(UnitTypes.age(m), 3, "epoka IV")
	assert_eq(UnitTypes.required_tech(m), "A53", "po A53 Strzelcy konni")
	assert_eq(UnitTypes.building(m), K.STABLE, "szkoli go Stajnia")
	assert_eq([UnitTypes.hp(m), UnitTypes.attack(m), UnitTypes.attack_range(m), UnitTypes.speed(m)], [100, 15, 6, 5],
			"100 HP, atak 15, zasięg 6, szybkość 5 z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(m), {R.FOOD: 20}, "20 żywności")
	assert_eq(UnitTypes.goods_cost(m, 3), {G.HORSE: 1, G.SADDLE: 1, G.CROSSBOW: 1, G.BOLT: 10}, "koń, siodło, kusza, 10 bełtów")
	assert_eq([UnitTypes.upkeep(m), UnitTypes.carry(m), RecruitmentConfig.TRAIN_TIME_S[m]], [4, 10, 60],
			"utrzymanie 4/h i udźwig 10 jak konnica, szkolenie 60 s")
	assert_eq([Strength.unit_power(m), Strength.unit_power(m, BattleConfig.GARRISON_HP_PERCENT)], [17, 19],
			"siła 17, w garnizonie 19")
	assert_eq(UnitTypes.successor(m), U.REITER, "następca to Rajtar (#965, ADR 0205)")
	assert_eq(UnitTypes.predecessor(m), -1, "nie jest ewolucją")
	assert_true(UnitTypes.in_attack(m) and UnitTypes.in_defense(m), "atakuje i broni")
	assert_true(not UnitTypes.is_legacy(m), "zwykła jednostka, nie dziedzictwo")
	assert_eq(RecruitPanel.units_for(K.STABLE), [U.RIDER, U.LANCER, U.KNIGHT, U.HUSSAR, U.CUIRASSIER, U.WAGON, U.MOUNTED_CROSSBOWMAN, U.REITER, U.DRAGOON, U.UHLAN] as Array[int],
			"w Stajni, na końcu listy (nie jest ewolucją), za nim jego następca Rajtar")
	assert_eq(UnitTypes.advantage_percent(m, U.ARCHER), 150, "szybka bije strzelców ×1,5")
	assert_eq(UnitTypes.advantage_percent(m, U.PAVISIER), 75, "bez przebicia pancerza: ciężką bije słabo")
	assert_eq(UnitTypes.advantage_percent(U.PIKEMAN, m), UnitTypes.advantage_percent(U.PIKEMAN, U.RIDER), "drzewce biją go jak Jeźdźca")
	return true


func test_icon_and_texts() -> bool:
	var m := U.MOUNTED_CROSSBOWMAN
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	var pixels := 0
	for row: String in PixelIcons.UNITS[m]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
			pixels += 0 if ch == "." else 1
	assert_true(pixels >= 8, "ikona ma treść")
	for other: int in [U.RIDER, U.CROSSBOWMAN, U.KNIGHT, U.HARCOWNIK]:
		assert_true(PixelIcons.UNITS[m] != PixelIcons.UNITS[other], "inna niż %s" % UnitTypes.unit_name(other))
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[m]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_eq(BattleEffects.missile_for(m), BattleEffects.Missile.BOLT, "strzela bełtem")
	assert_true(not TechTree.effect("A53").contains("wkrótce"), "A53 ma już efekt")
	return true


## Przeładowanie jak Kusznik, bez bełtów w obronie wolniej, Mistrz kuszników go wzmacnia.
func test_reload_bolts_and_crossbow_master() -> bool:
	var b := _battle([[U.MOUNTED_CROSSBOWMAN, 1]], [[U.SPEARMAN, 1]])
	assert_eq(b.reload_ticks(U.MOUNTED_CROSSBOWMAN), b.reload_ticks(U.CROSSBOWMAN), "przeładowanie co 2 s jak Kusznik")
	assert_eq(b.reload_ticks(U.MOUNTED_CROSSBOWMAN), 2 * BattleConfig.TICK_HZ, "2 s")
	assert_true(BattleConfig.BOLT_UNITS.has(U.MOUNTED_CROSSBOWMAN), "w obronie strzela bełtami ze zbrojowni")
	assert_true(not UnitTypes.ARMOR_PIERCING.has(U.MOUNTED_CROSSBOWMAN), "bez przebicia pancerza")
	var m := _side(b, SIDE.ATTACKER)[0]
	var enemy := _side(b, SIDE.DEFENDER)[0]
	var plain := b.unit_damage(m, enemy)
	var g := Generals.General.new()
	g.kind = Generals.Kind.CROSSBOW_MASTER
	b.set_general(SIDE.ATTACKER, g)
	assert_eq(b.unit_damage(m, enemy), plain * Generals.CROSSBOW_MASTER_PERCENT / 100, "Mistrz kuszników +15%")
	return true


## Z wrogów w polu widzenia wybiera najpierw strzelca, choć bliżej stoi piechota.
func test_targets_shooters_first() -> bool:
	var b := _battle([[U.MOUNTED_CROSSBOWMAN, 1]], [[U.PAVISIER, 1], [U.ARCHER, 1]])
	var m := _side(b, SIDE.ATTACKER)[0]
	var foes := _side(b, SIDE.DEFENDER)
	var heavy := foes[0]
	var archer := foes[1]
	var c := _open_row(b, 9)
	assert_true(c.x >= 0, "jest wolny teren")
	_put(m, c)
	_put(heavy, c + Vector2i(3, 0))
	_put(archer, c + Vector2i(8, 0))
	b._near_stale = true
	assert_eq(b._enemy_for(m), archer, "strzelec w polu widzenia przed bliższą piechotą")
	assert_eq(b._enemy_for(m, false), heavy, "bez pierwszeństwa najbliższy")
	return true


## Strzał w ruchu: cel (strzelec) poza zasięgiem, piechota w zasięgu. W tym samym kroku jedzie do strzelca i strzela
## w piechotę; dopiero przy celu staje i bije jego.
func test_shoots_on_the_move() -> bool:
	var b := _battle([[U.MOUNTED_CROSSBOWMAN, 1]], [[U.PAVISIER, 1], [U.ARCHER, 1]])
	var m := _side(b, SIDE.ATTACKER)[0]
	var foes := _side(b, SIDE.DEFENDER)
	var heavy := foes[0]
	var archer := foes[1]
	for f: Battle.Fighter in [m, heavy, archer]:
		f.hp = 10000
	var c := _open_row(b, 9)
	_put(m, c)
	_put(heavy, c + Vector2i(3, 0))
	_put(archer, c + Vector2i(8, 0))
	heavy.stun = 1000  # stoją w miejscu
	archer.stun = 1000
	m.cooldown = 0  # kusza gotowa
	var x0 := m.x
	b.step()
	assert_true(m.x > x0, "jedzie w stronę strzelca")
	assert_true(heavy.hp < 10000, "i w tym samym kroku strzela w piechotę w zasięgu")
	assert_eq(m.cooldown, b.reload_ticks(m.unit), "kusza przeładowuje")
	for i in 6 * BattleConfig.TICK_HZ:
		b.step()
	assert_true(archer.hp < 10000, "dojechał na strzał do strzelca i go bije")
	assert_true(b._in_range(m, archer.x, archer.y, b.range_of(m)), "stoi w zasięgu strzelca")
	assert_true(not b._in_range(m, archer.x, archer.y, 1), "nie wchodzi w zwarcie")
	return true


## Zwykły Kusznik (bez strzału w ruchu) przy tym samym ustawieniu staje i bije najbliższego, nie jedzie dalej.
func test_crossbowman_stops_to_shoot() -> bool:
	var b := _battle([[U.CROSSBOWMAN, 1]], [[U.PAVISIER, 1], [U.ARCHER, 1]])
	var cb := _side(b, SIDE.ATTACKER)[0]
	var foes := _side(b, SIDE.DEFENDER)
	var c := _open_row(b, 9)
	_put(cb, c)
	_put(foes[0], c + Vector2i(3, 0))
	_put(foes[1], c + Vector2i(8, 0))
	foes[0].stun = 1000
	foes[1].stun = 1000
	var x0 := cb.x
	b.step()
	assert_eq(cb.x, x0, "Kusznik staje do strzału")
	return true


## Ta sama bitwa ze Strzelcami konnymi po obu stronach: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle([[U.MOUNTED_CROSSBOWMAN, 6], [U.MERCENARY, 4], [U.CROSSBOWMAN, 3]],
				[[U.PIKEMAN, 3], [U.ARCHER, 3], [U.MOUNTED_CROSSBOWMAN, 2]], 624)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


## Serwer: tabele jednostek z dopisaną jednostką 52 i bramka wersji symulacji; pgTAP sprawdza szkolenie i atak.
func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.MOUNTED_CROSSBOWMAN_SIM_VERSION, 2900, "wydanie 0.29.0")
	assert_true(BattleConfig.MOUNTED_CROSSBOWMAN_SIM_VERSION > BattleConfig.HARCOWNIK_SIM_VERSION, "nowsza niż Harcownik")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	# 53 rodzaje w tej migracji; od #1254 (Husarz) najnowsze tabele są w *_hussar.sql
	assert_true(sql.contains("UNIT_COUNT = 53"), "liczba jednostek")
	assert_true(sql.contains("MOUNTED_CROSSBOWMAN_SIM_VERSION = %d" % BattleConfig.MOUNTED_CROSSBOWMAN_SIM_VERSION)
			and sql.contains("sim_version < %d" % BattleConfig.MOUNTED_CROSSBOWMAN_SIM_VERSION), "bramka wersji symulacji")
	assert_true(sql.contains("[3, \"A53\", %d]" % K.STABLE), "reguła: epoka IV, A53, Stajnia")
	var test := FileAccess.get_file_as_string(PGTAP)
	assert_true(test.contains("unsupported_version") and test.contains("unit_locked"), "pgTAP: wersja i technologia")
	return true
