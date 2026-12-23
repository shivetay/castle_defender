extends TestCase
## Husarz (#1254, ADR 0204): szybka jednostka epoki V ze Stajni po A26 Kopia husarska (wymaga A22). Kopia z 2 kratek to
## dalej walka wręcz. Szarża ×2 jak u Rycerza, ale Pikinier jej nie łamie; drzewce dalej biją go ×2, więc Gwardzista
## zostaje jego kontrą. Następca Rycerza konnego (Kopijnik → Rycerz → Husarz). Serwer zna te same liczby, A26 i bramkę
## wersji symulacji (migracja `*_hussar.sql`). Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270514100000_hussar.sql"
const PGTAP := "res://supabase/tests/database/hussar_test.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _fighter(unit: int, side: int, cx: int, cy: int) -> Battle.Fighter:
	var f := Battle.Fighter.new()
	f.unit = unit
	f.side = side
	f.hp = UnitTypes.hp(unit)
	f.x = cx * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = cy * BattleConfig.SUB + BattleConfig.SUB / 2
	return f


func _battle() -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create(grid, objective, {}, {}, SPAWN, 1)


func test_stats_costs_and_stable() -> bool:
	var h := U.HUSSAR
	assert_eq(h, 53, "jednostka 53, na końcu listy (serwer liczy po numerach)")
	assert_eq(UnitTypes.unit_name(h), "Husarz", "nazwa")
	assert_eq(UnitTypes.unit_class(h), C.FAST, "klasa szybka")
	assert_eq(UnitTypes.age(h), 4, "epoka V")
	assert_eq(UnitTypes.required_tech(h), "A26", "po A26 Kopia husarska")
	assert_eq(UnitTypes.building(h), K.STABLE, "szkoli go Stajnia")
	assert_eq([UnitTypes.hp(h), UnitTypes.attack(h), UnitTypes.attack_range(h), UnitTypes.speed(h)], [200, 34, 2, 5],
			"200 HP, atak 34, zasięg 2, szybkość 5 z notatki Jednostki")
	assert_true(UnitTypes.attack_range(h) < BattleConfig.RANGED_MIN_RANGE, "kopia z 2 kratek to walka wręcz")
	assert_eq(UnitTypes.resource_cost(h), {R.FOOD: 25}, "25 żywności")
	assert_eq(UnitTypes.goods_cost(h, 4), {G.HORSE: 1, G.SADDLE: 1, G.BREASTPLATE: 1, G.LANCE: 1, G.SWORD: 1},
			"koń, siodło, napierśnik, kopia i szabla")
	assert_eq([UnitTypes.upkeep(h), UnitTypes.carry(h), RecruitmentConfig.TRAIN_TIME_S[h]], [6, 15, 90],
			"utrzymanie 6/h i udźwig 15 (decyzja właścicielki), szkolenie 90 s")
	assert_eq([Strength.unit_power(h), Strength.unit_power(h, BattleConfig.GARRISON_HP_PERCENT)], [37, 41],
			"siła 37, w garnizonie 41")
	assert_true(UnitTypes.in_attack(h) and UnitTypes.in_defense(h), "atakuje i broni")
	assert_true(not UnitTypes.is_legacy(h), "zwykła jednostka, nie dziedzictwo")
	return true


func test_tech_a26() -> bool:
	assert_true(TechTree.has("A26"), "A26 w drzewku")
	assert_eq(TechTree.tech_name("A26"), "Kopia husarska", "nazwa")
	assert_eq(TechTree.branch("A26"), TechTree.Branch.ATTACK, "gałąź Atak")
	assert_eq(TechTree.age("A26"), 4, "epoka V")
	assert_eq(TechTree.requires("A26"), ["A22"] as Array[String], "wymaga A22 Kopia rycerska")
	assert_true(not TechTree.is_key("A26") and not TechTree.is_doctrine("A26"), "zwykła technologia")
	assert_true(TechTree.effect("A26").contains("Husarz") and not TechTree.effect("A26").contains("wkrótce"),
			"A26 odblokowuje Husarza")
	assert_eq(ResearchConfig.tech_cost("A26")[R.GOLD], 0, "bez złota (ADR 0175)")
	return true


## Ewolucja: Rycerz → Husarz; Rycerz dalej do szkolenia, Husarz zaraz za nim w Stajni.
func test_evolution_of_knight() -> bool:
	assert_eq(UnitTypes.successor(U.KNIGHT), U.HUSSAR, "Rycerz → Husarz")
	assert_eq(UnitTypes.predecessor(U.HUSSAR), U.KNIGHT, "Husarz po Rycerzu")
	assert_eq(UnitTypes.successor(U.HUSSAR), U.CUIRASSIER, "Husarz → Kirasjer (#1088)")
	var list := RecruitPanel.units_for(K.STABLE)
	assert_eq(list.find(U.HUSSAR), list.find(U.KNIGHT) + 1, "Husarz zaraz za Rycerzem")
	return true


## Bez towarów nie ma rekrutacji; epoka IV i brak A26 blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_five_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
		var stable := grid.place_kind(_free_cell(grid, K.STABLE), K.STABLE, 1)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["A22", "A26"])
		for g: int in [G.HORSE, G.SADDLE, G.LANCE, G.SWORD]:
			goods.amounts[g] = 2
		assert_eq(rec.start(U.HUSSAR, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "bez napierśnika")
		goods.amounts[G.BREASTPLATE] = 2
		assert_eq(rec.availability(U.HUSSAR, grid, research, 3), Recruitment.Result.WRONG_AGE, "w epoce IV jeszcze nie")
		assert_eq(rec.availability(U.HUSSAR, grid, _research(["A22"]), 4), Recruitment.Result.NEEDS_TECH, "bez A26 nie")
		assert_eq(rec.start(U.HUSSAR, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.OK, "z kompletem towarów")
		for g: int in [G.HORSE, G.SADDLE, G.BREASTPLATE, G.LANCE, G.SWORD]:
			assert_eq(goods.amounts[g], 1, "zszedł jeden towar %d" % g)
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Szarża ×2 także na Pikiniera (łamie szyk pik), a Rycerza na Pikinierze dalej się łamie. Po szarży zwykłe obrażenia.
func test_charge_breaks_pikemen() -> bool:
	assert_true(BattleConfig.CHARGE_UNITS.has(U.HUSSAR), "Husarz szarżuje")
	assert_true(BattleConfig.CHARGE_UNBREAKABLE.has(U.HUSSAR), "szarży Husarza nic nie łamie")
	assert_true(not BattleConfig.CHARGE_UNBREAKABLE.has(U.KNIGHT) and not BattleConfig.CHARGE_UNBREAKABLE.has(U.LANCER),
			"Rycerz i Kopijnik bez zmian")
	var b := _battle()
	var hussar := _fighter(U.HUSSAR, SIDE.ATTACKER, 10, 10)
	var knight := _fighter(U.KNIGHT, SIDE.ATTACKER, 10, 12)
	var pike := _fighter(U.PIKEMAN, SIDE.DEFENDER, 11, 10)
	var guard := _fighter(U.GUARDSMAN, SIDE.DEFENDER, 11, 11)
	b.fighters.append_array([hussar, knight, pike, guard])
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(hussar, pike), UnitTypes.damage(U.HUSSAR, U.PIKEMAN) * BattleConfig.CHARGE_PERCENT / 100,
			"szarża na Pikiniera ×2")
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(hussar, guard), UnitTypes.damage(U.HUSSAR, U.GUARDSMAN) * BattleConfig.CHARGE_PERCENT / 100,
			"szarża na Gwardzistę ×2")
	assert_eq(b.unit_damage(knight, pike), UnitTypes.damage(U.KNIGHT, U.PIKEMAN), "Rycerz na Pikinierze bez ×2")
	hussar.charged = true
	assert_eq(b.unit_damage(hussar, pike), UnitTypes.damage(U.HUSSAR, U.PIKEMAN), "po szarży bez ×2")
	return true


## Drzewce dalej biją go ×2: Pikinier przegrywa z szarżującym Husarzem, Gwardzista go pokonuje.
func test_polearms_still_counter() -> bool:
	assert_eq(UnitTypes.advantage_percent(U.PIKEMAN, U.HUSSAR), UnitTypes.advantage_percent(U.PIKEMAN, U.KNIGHT),
			"Pikinier bije Husarza jak Rycerza")
	assert_eq(UnitTypes.advantage_percent(U.GUARDSMAN, U.HUSSAR), 300, "partyzana: ciężka ×1,5 i drzewce ×2")
	@warning_ignore("integer_division")
	var charge := UnitTypes.damage(U.HUSSAR, U.PIKEMAN) * BattleConfig.CHARGE_PERCENT / 100
	var plain := UnitTypes.damage(U.HUSSAR, U.PIKEMAN)
	assert_true(charge + 2 * plain >= UnitTypes.hp(U.PIKEMAN), "Pikinier pada po 3 uderzeniach")
	assert_true(3 * UnitTypes.damage(U.PIKEMAN, U.HUSSAR) < UnitTypes.hp(U.HUSSAR), "Husarz przeżywa 3 pchnięcia piki")
	assert_true(3 * UnitTypes.damage(U.GUARDSMAN, U.HUSSAR) >= UnitTypes.hp(U.HUSSAR), "Gwardzista zabija go w 3 uderzeniach")
	@warning_ignore("integer_division")
	var to_guard := UnitTypes.damage(U.HUSSAR, U.GUARDSMAN) * BattleConfig.CHARGE_PERCENT / 100 \
			+ 2 * UnitTypes.damage(U.HUSSAR, U.GUARDSMAN)
	assert_true(to_guard < UnitTypes.hp(U.GUARDSMAN), "a sam w 3 uderzeniach Gwardzisty nie zabija")
	return true


## Mistrz konnicy (#600) podnosi szarżę Husarza jak Rycerza.
func test_cavalry_master_boosts_charge() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var b := Battle.create_squads(grid, objective, [[U.HUSSAR, 1]], [[U.PIKEMAN, 1]], SPAWN, 1)
	var hussar: Battle.Fighter = null
	var pike: Battle.Fighter = null
	for f in b.fighters:
		if f.side == SIDE.ATTACKER:
			hussar = f
		else:
			pike = f
	var charge := b.unit_damage(hussar, pike)
	var g := Generals.General.new()
	g.kind = Generals.Kind.CAVALRY_MASTER
	b.set_general(SIDE.ATTACKER, g)
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(hussar, pike), charge * Generals.CAVALRY_CHARGE_PERCENT / 100, "szarża +15%")
	return true


## Ta sama bitwa z Husarzami po obu stronach, Pikinierami i Gwardzistami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
		var b := Battle.create_squads(grid, objective, [[U.HUSSAR, 6], [U.HAJDUK, 4], [U.MUSKETEER, 3]],
				[[U.PIKEMAN, 3], [U.GUARDSMAN, 2], [U.HUSSAR, 2]], SPAWN, 1254)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icon_and_texts() -> bool:
	var h := U.HUSSAR
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	var pixels := 0
	for row: String in PixelIcons.UNITS[h]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
			pixels += 0 if ch == "." else 1
	assert_true(pixels >= 8, "ikona ma treść")
	for other: int in [U.RIDER, U.LANCER, U.KNIGHT, U.MOUNTED_CROSSBOWMAN, U.HARCOWNIK]:
		assert_true(PixelIcons.UNITS[h] != PixelIcons.UNITS[other], "inna niż %s" % UnitTypes.unit_name(other))
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[h]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(UnitTypes.ROLES[h].contains("Pikinier nie łamie"), "opis mówi o szarży")
	return true


## Serwer: tabele jednostek z dopisaną jednostką 53, A26 w drzewku i bramka wersji symulacji; pgTAP sprawdza resztę.
func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.HUSSAR_SIM_VERSION, 2900, "wydanie 0.29.0")
	assert_true(BattleConfig.HUSSAR_SIM_VERSION >= BattleConfig.MOUNTED_CROSSBOWMAN_SIM_VERSION, "nie starsza niż Strzelec konny")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	# 54 rodzaje w tej migracji; od #965 (Rajtar) najnowsze tabele są w *_reiter.sql
	assert_true(sql.contains("UNIT_COUNT = 54"), "liczba jednostek")
	assert_true(sql.contains("HUSSAR_SIM_VERSION = %d" % BattleConfig.HUSSAR_SIM_VERSION)
			and sql.contains("sim_version < %d" % BattleConfig.HUSSAR_SIM_VERSION), "bramka wersji symulacji")
	assert_true(sql.contains("[4, \"A26\", %d]" % K.STABLE), "reguła: epoka V, A26, Stajnia")
	assert_true(sql.contains("\"A26\": [4, [\"A22\"]]"), "A26 w drzewku serwera")
	assert_true(sql.contains("between 0 and %d" % U.HUSSAR), "siła obrony zna Husarza")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	assert_true(test.contains("unsupported_version") and test.contains("unit_locked") and test.contains("research_age"),
			"pgTAP: wersja, technologia i epoka")
	return true
