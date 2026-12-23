extends TestCase
## Jazda epoki VI (#1088, ADR 0229): Ułan i Kirasjer ze Stajni po A28 Kirys i lanca (wymaga A26). Kirasjer to następca
## Husarza: szarża ×2, której Pikinier nie łamie. Ułan to osobny kafelek: z wrogów w polu widzenia bierze najpierw
## strzelców (bez strzału w ruchu), a jego szarżę ×2 Pikinier łamie. Pułkownik jazdy wzmacnia obu, Rotmistrz najemny tylko
## Ułana. Serwer zna te same liczby, A28 i bramkę wersji symulacji (migracja `*_uhlan_cuirassier.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270609100000_uhlan_cuirassier.sql"
const PGTAP := "res://supabase/tests/database/uhlan_cuirassier_test.sql"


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


func _fighter(b: Battle, unit: int, side: int, cx: int, cy: int) -> Battle.Fighter:
	var f := Battle.Fighter.new()
	f.id = b.fighters.size() + 1
	f.unit = unit
	f.side = side
	f.hp = UnitTypes.hp(unit)
	f.x = cx * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = cy * BattleConfig.SUB + BattleConfig.SUB / 2
	b.fighters.append(f)
	return f


func _battle() -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create(grid, objective, {}, {}, SPAWN, 1)


func _general(kind: int) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	return g


func test_stats_costs_and_stable() -> bool:
	assert_eq([U.UHLAN, U.CUIRASSIER], [60, 61], "jednostki 60 i 61, na końcu listy (serwer liczy po numerach)")
	var rows := {
		U.UHLAN: ["Ułan", [140, 30, 2, 6], 22, {G.HORSE: 1, G.SADDLE: 1, G.LANCE: 1, G.SWORD: 1}, [4, 10, 100]],
		U.CUIRASSIER: ["Kirasjer", [220, 36, 1, 5], 25, {G.HORSE: 1, G.SADDLE: 1, G.CUIRASS: 1, G.SWORD: 1}, [6, 15, 100]],
	}
	for u: int in rows:
		var row: Array = rows[u]
		var name := UnitTypes.unit_name(u)
		assert_eq(name, row[0], "nazwa")
		assert_eq(UnitTypes.unit_class(u), C.FAST, "%s: klasa szybka" % name)
		assert_eq(UnitTypes.age(u), 5, "%s: epoka VI" % name)
		assert_eq(UnitTypes.required_tech(u), "A28", "%s: po A28" % name)
		assert_eq(UnitTypes.building(u), K.STABLE, "%s: szkoli Stajnia" % name)
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], row[1],
				"%s: liczby z notatki Jednostki" % name)
		assert_true(UnitTypes.attack_range(u) < BattleConfig.RANGED_MIN_RANGE, "%s walczy wręcz" % name)
		assert_eq(UnitTypes.resource_cost(u), {R.FOOD: row[2]}, "%s: żywność" % name)
		assert_eq(UnitTypes.goods_cost(u, 5), row[3], "%s: towary, bez nowych" % name)
		assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], row[4],
				"%s: utrzymanie, udźwig i szkolenie" % name)
		assert_true(UnitTypes.in_attack(u) and UnitTypes.in_defense(u), "%s atakuje i broni" % name)
	return true


func test_tech_a28() -> bool:
	assert_true(TechTree.has("A28"), "A28 w drzewku")
	assert_eq(TechTree.tech_name("A28"), "Kirys i lanca", "nazwa")
	assert_eq(TechTree.branch("A28"), TechTree.Branch.ATTACK, "gałąź Atak")
	assert_eq(TechTree.age("A28"), 5, "epoka VI")
	assert_eq(TechTree.requires("A28"), ["A26"] as Array[String], "wymaga A26 Kopia husarska")
	assert_true(not TechTree.is_key("A28") and not TechTree.is_doctrine("A28"), "zwykła technologia")
	for word: String in ["Kirasjer", "Ułan"]:
		assert_true(TechTree.effect("A28").contains(word), "A28 odblokowuje: %s" % word)
	assert_eq(ResearchConfig.tech_cost("A28")[R.GOLD], 0, "bez złota (ADR 0175)")
	return true


## Kopijnik → Rycerz → Husarz → Kirasjer; Ułan nie jest niczyim następcą.
func test_evolution_of_hussar() -> bool:
	assert_eq(UnitTypes.successor(U.HUSSAR), U.CUIRASSIER, "Husarz → Kirasjer")
	assert_eq(UnitTypes.predecessor(U.CUIRASSIER), U.HUSSAR, "Kirasjer po Husarzu")
	assert_eq([UnitTypes.successor(U.CUIRASSIER), UnitTypes.successor(U.UHLAN), UnitTypes.predecessor(U.UHLAN)], [-1, -1, -1],
			"Kirasjer kończy łańcuch, Ułan stoi osobno")
	var list := RecruitPanel.units_for(K.STABLE)
	assert_eq(list.find(U.CUIRASSIER), list.find(U.HUSSAR) + 1, "Kirasjer zaraz za Husarzem")
	assert_true(list.has(U.UHLAN), "Ułan ma swój kafelek w Stajni")
	return true


## Epoka V, brak A28 i brak towaru blokują szkolenie. Ten sam stan daje ten sam wynik.
func test_recruit_only_in_age_six_with_goods() -> bool:
	var last := {U.UHLAN: G.LANCE, U.CUIRASSIER: G.CUIRASS}
	for u: int in last:
		var name := UnitTypes.unit_name(u)
		var runs: Array = []
		for attempt in 2:
			var grid := BuildGrid.new(TerrainMap.generate(1337))
			grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
			var stable := grid.place_kind(_free_cell(grid, K.STABLE), K.STABLE, 1)
			var e := Economy.new(T0)
			e.amounts[R.FOOD] = 1000
			var goods := Goods.new(T0)
			var rec := Recruitment.new()
			var research := _research(["A22", "A26", "A28"])
			var cost := UnitTypes.goods_cost(u, 5)
			for g: int in cost:
				goods.amounts[g] = 2 if g != int(last[u]) else 0
			assert_eq(rec.start(u, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 5, T0), Recruitment.Result.NO_GOODS,
					"%s bez kompletu towarów" % name)
			goods.amounts[int(last[u])] = 2
			assert_eq(rec.availability(u, grid, research, 4), Recruitment.Result.WRONG_AGE, "%s: w epoce V jeszcze nie" % name)
			assert_eq(rec.availability(u, grid, _research(["A22", "A26"]), 5), Recruitment.Result.NEEDS_TECH, "%s: bez A28 nie" % name)
			assert_eq(rec.start(u, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 5, T0), Recruitment.Result.OK,
					"%s z kompletem towarów" % name)
			for g: int in cost:
				assert_eq(goods.amounts[g], 1, "%s: zszedł jeden towar %d" % [name, g])
			runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
		assert_eq(runs[0], runs[1], "%s: ten sam stan, ten sam wynik" % name)
	return true


## Oboje szarżują ×2 raz. Na Pikinierze łamie się tylko szarża Ułana.
func test_charge_and_pikemen() -> bool:
	var b := _battle()
	var uhlan := _fighter(b, U.UHLAN, SIDE.ATTACKER, 10, 10)
	var cuirassier := _fighter(b, U.CUIRASSIER, SIDE.ATTACKER, 10, 12)
	var pike := _fighter(b, U.PIKEMAN, SIDE.DEFENDER, 11, 10)
	var guard := _fighter(b, U.GUARDSMAN, SIDE.DEFENDER, 11, 11)
	for f: Battle.Fighter in [uhlan, cuirassier]:
		@warning_ignore("integer_division")
		assert_eq(b.unit_damage(f, guard), UnitTypes.damage(f.unit, U.GUARDSMAN) * BattleConfig.CHARGE_PERCENT / 100,
				"%s: szarża na Gwardzistę ×2" % UnitTypes.unit_name(f.unit))
	assert_eq(b.unit_damage(uhlan, pike), UnitTypes.damage(U.UHLAN, U.PIKEMAN), "Pikinier łamie szarżę Ułana")
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(cuirassier, pike), UnitTypes.damage(U.CUIRASSIER, U.PIKEMAN) * BattleConfig.CHARGE_PERCENT / 100,
			"szarży Kirasjera Pikinier nie łamie")
	cuirassier.charged = true
	assert_eq(b.unit_damage(cuirassier, pike), UnitTypes.damage(U.CUIRASSIER, U.PIKEMAN), "po szarży bez ×2")
	return true


## Gwardzista zostaje kontrą: zabija Kirasjera w 4 uderzeniach, a Kirasjer potrzebuje na niego 5.
func test_guardsman_counters_cuirassier() -> bool:
	assert_true(4 * UnitTypes.damage(U.GUARDSMAN, U.CUIRASSIER) >= UnitTypes.hp(U.CUIRASSIER), "Gwardzista: 4 uderzenia")
	var plain := UnitTypes.damage(U.CUIRASSIER, U.GUARDSMAN)
	@warning_ignore("integer_division")
	var four := plain * BattleConfig.CHARGE_PERCENT / 100 + 3 * plain
	assert_true(four < UnitTypes.hp(U.GUARDSMAN) and four + plain >= UnitTypes.hp(U.GUARDSMAN), "Kirasjer: 5 uderzeń")
	return true


## Ułan bierze strzelca w polu widzenia, choć piechur stoi bliżej; Kirasjer bierze najbliższego. Bez strzelców obaj tak samo.
func test_uhlan_hunts_shooters() -> bool:
	for u: int in [U.UHLAN, U.CUIRASSIER]:
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			var b := _battle()
			var f := _fighter(b, u, side, 10, 10)
			var near := _fighter(b, U.AXE_WARRIOR, 1 - side, 11, 10)
			var shooter := _fighter(b, U.ARCHER, 1 - side, 12, 11)
			var hunts := u == U.UHLAN
			assert_eq(b._enemy_for(f), shooter if hunts else near, "%s, strona %d: cel" % [UnitTypes.unit_name(u), side])
			shooter.hp = 0
			assert_eq(b._enemy_for(f), near, "%s: bez strzelców najbliższy" % UnitTypes.unit_name(u))
	var far := _battle()
	var uhlan := _fighter(far, U.UHLAN, SIDE.ATTACKER, 10, 10)
	var close := _fighter(far, U.AXE_WARRIOR, SIDE.DEFENDER, 11, 10)
	var sight := UnitTypes.attack_range(U.UHLAN) + BattleConfig.AGGRO_EXTRA
	_fighter(far, U.ARCHER, SIDE.DEFENDER, 10 + sight + 1, 10)
	assert_eq(far._enemy_for(uhlan), close, "strzelca poza polem widzenia Ułan nie ściga")
	assert_true(not BattleConfig.MOUNTED_SHOOTERS.has(U.UHLAN), "Ułan nie strzela w ruchu")
	for u: int in BattleConfig.MOUNTED_SHOOTERS:
		assert_true(BattleConfig.SHOOTER_HUNTERS.has(u), "strzelcy konni dalej szukają strzelców")
	return true


## Pułkownik jazdy: +15% obu. Rotmistrz najemny: Ułan to lekka jazda, Kirasjer nie.
func test_generals() -> bool:
	for u: int in [U.UHLAN, U.CUIRASSIER]:
		var b := _battle()
		var f := _fighter(b, u, SIDE.ATTACKER, 10, 10)
		var enemy := _fighter(b, U.AXE_WARRIOR, SIDE.DEFENDER, 11, 10)
		f.charged = true
		var plain := b.unit_damage(f, enemy)
		b.set_general(SIDE.ATTACKER, _general(Generals.Kind.CAVALRY_COLONEL))
		@warning_ignore("integer_division")
		assert_eq(b.unit_damage(f, enemy), plain * Generals.CAVALRY_COLONEL_PERCENT / 100, "%s: Pułkownik +15%%" % UnitTypes.unit_name(u))
	assert_eq([Generals.LIGHT_CAVALRY.has(U.UHLAN), Generals.LIGHT_CAVALRY.has(U.CUIRASSIER)], [true, false], "lekka jazda: tylko Ułan")
	return true


## Ten sam seed daje ten sam przebieg bitwy z jazdą epoki VI po obu stronach.
func test_battle_is_deterministic() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
		var b := Battle.create_squads(grid, objective, [[U.CUIRASSIER, 5], [U.UHLAN, 5], [U.FUSILIER, 3]],
				[[U.PIKEMAN, 3], [U.MUSKETEER, 3], [U.UHLAN, 2], [U.CUIRASSIER, 2]], SPAWN, 1088)
		runs.append([b.run(), b.checksum()])
	assert_eq(runs[0], runs[1], "ten sam zwycięzca i suma kontrolna")
	return true


func test_icons_and_texts() -> bool:
	assert_eq([PixelIcons.UNITS.size(), UnitTypes.SHORT_NAMES.size(), UnitTypes.ROLES.size()],
			[UnitTypes.count(), UnitTypes.count(), UnitTypes.count()], "ikona, krótka nazwa i opis dla każdej jednostki")
	for u: int in [U.UHLAN, U.CUIRASSIER]:
		var pixels := 0
		for row: String in PixelIcons.UNITS[u]:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
				pixels += 0 if ch == "." else 1
		assert_true(pixels >= 8, "ikona ma treść")
		for other in UnitTypes.count():
			assert_true(other == u or PixelIcons.UNITS[u] != PixelIcons.UNITS[other], "ikona inna niż %s" % UnitTypes.unit_name(other))
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[u]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(UnitTypes.ROLES[U.CUIRASSIER].contains("Pikinier nie łamie"), "opis Kirasjera mówi o szarży")
	assert_true(UnitTypes.ROLES[U.UHLAN].contains("strzelców"), "opis Ułana mówi o pościgu")
	return true


## Serwer: tabele z jednostkami 60 i 61, A28 w drzewku i bramka wersji symulacji; pgTAP sprawdza resztę.
func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.AGE_SIX_CAVALRY_SIM_VERSION, 3000, "wydanie 0.30.0")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("UNIT_COUNT = 62") and sql.contains("as $$ select 62 $$"), "liczba jednostek")
	assert_true(sql.contains("sim_version < %d" % BattleConfig.AGE_SIX_CAVALRY_SIM_VERSION), "bramka wersji symulacji")
	assert_true(sql.contains("in (%d, %d)" % [U.UHLAN, U.CUIRASSIER]), "bramka zna obie jednostki")
	assert_true(sql.contains("[5, \"A28\", %d], [5, \"A28\", %d]]" % [K.STABLE, K.STABLE]), "reguły: epoka VI, A28, Stajnia")
	assert_true(sql.contains("\"A28\": [5, [\"A26\"]]"), "A28 w drzewku serwera")
	assert_true(sql.contains("between 0 and %d" % U.CUIRASSIER), "siła obrony zna obie jednostki")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	assert_true(test.contains("unsupported_version") and test.contains("unit_locked") and test.contains("research_age"),
			"pgTAP: wersja, technologia i epoka")
	return true
