extends TestCase
## Rycerz konny epoki III (#469, ADR 0091): ciężka konnica ze Stajni po A51 Rycerstwo. Koń ze Stajni, siodło od Rymarza,
## zbroja płytowa od Płatnerza, kopia od Drzewcarza i miecz z Kuźni (4 żelaza pośrednio). Szarża ×2 w pierwszym
## uderzeniu jak u Kopijnika, łamana przez Pikiniera, z premią Mistrza konnicy. Następca Kopijnika, który zostaje
## do szkolenia (ADR 0062). Bez towarów nie ma rekrutacji. Ten sam seed daje tę samą bitwę.

## Utrzymanie sprzed skali armii (#862): ta migracja ma jeszcze starą tabelę.
const ArmyScale := preload("res://tests/test_army_scale.gd")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261208120000_knight.sql"
const PGTAP := "res://supabase/tests/database/knight_test.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Zamek z Dworem i Stajnią; zwraca [siatka, id Stajni].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var stable := grid.place_kind(_free_cell(grid, K.STABLE), K.STABLE, 1)
	return [grid, stable]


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


func test_stats_costs_and_tech_from_note() -> bool:
	var k := U.KNIGHT
	assert_eq(UnitTypes.unit_name(k), "Rycerz", "nazwa")
	assert_eq(UnitTypes.unit_class(k), C.FAST, "szybka")
	assert_eq(UnitTypes.age(k), 2, "epoka III")
	assert_eq(UnitTypes.building(k), K.STABLE, "Masztalnia")
	assert_eq(UnitTypes.required_tech(k), "A51", "A51 Rycerstwo")
	assert_eq([UnitTypes.hp(k), UnitTypes.attack(k), UnitTypes.attack_range(k), UnitTypes.speed(k)], [240, 30, 1, 5],
			"Rycerz z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(k), {R.FOOD: 25}, "25 żywności")
	assert_eq(UnitTypes.goods_cost(k), {G.HORSE: 1, G.SADDLE: 1, G.PLATE_ARMOR: 1, G.LANCE: 1, G.SWORD: 1},
			"koń, siodło, zbroja płytowa, kopia i miecz")
	assert_eq(UnitTypes.goods_cost(k, 3), UnitTypes.goods_cost(k), "w epoce IV ten sam koszt")
	assert_eq([UnitTypes.upkeep(k), UnitTypes.carry(k), RecruitmentConfig.TRAIN_TIME_S[k]], [4, 10, 75],
			"utrzymanie 4/h (ADR 0145), udźwig 10, 75 s")
	assert_true(TechTree.effect("A51").contains("Rycerz") and not TechTree.effect("A51").contains("wkrótce"),
			"A51 odblokowuje Rycerza")
	return true


## Żelazo pośrednio: zbroja płytowa 3 i miecz 1, czyli o jedno więcej niż Halabardnik (kolczuga 2 i halabarda 1).
func test_iron_through_goods() -> bool:
	var iron := 0
	for good: int in UnitTypes.goods_cost(U.KNIGHT):
		for recipe: Array in GoodsConfig.RECIPES:
			if (recipe[5] as Dictionary).has(good):
				iron += int((recipe[4] as Dictionary).get(G.IRON, 0))
				break
	assert_eq(iron, 4, "4 żelaza pośrednio")
	return true


## Bez towarów nie ma rekrutacji; epoka II i brak A51 blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_three_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var c := _castle()
		var grid: BuildGrid = c[0]
		var stable: int = c[1]
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["A51"])
		for g: int in [G.HORSE, G.SADDLE, G.PLATE_ARMOR, G.LANCE]:
			goods.amounts[g] = 2
		assert_eq(rec.start(U.KNIGHT, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
				Recruitment.Result.NO_GOODS, "bez miecza")
		goods.amounts[G.SWORD] = 2
		assert_eq(rec.availability(U.KNIGHT, grid, research, 1), Recruitment.Result.WRONG_AGE, "w epoce II jeszcze nie")
		assert_eq(rec.availability(U.KNIGHT, grid, _research([]), 2), Recruitment.Result.NEEDS_TECH, "bez A51 nie")
		assert_eq(rec.start(U.KNIGHT, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
				Recruitment.Result.OK, "z kompletem towarów")
		for g: int in [G.HORSE, G.SADDLE, G.PLATE_ARMOR, G.LANCE, G.SWORD]:
			assert_eq(goods.amounts[g], 1, "zszedł jeden towar %d" % g)
		assert_eq(e.amounts[R.FOOD], 975, "zeszło 25 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Ewolucja (ADR 0091, ADR 0062): Kopijnik → Rycerz konny; Kopijnik dalej do szkolenia, Rycerz zaraz za nim.
func test_evolution_keeps_lancer() -> bool:
	assert_eq(UnitTypes.successor(U.LANCER), U.KNIGHT, "Kopijnik → Rycerz")
	assert_eq(UnitTypes.predecessor(U.KNIGHT), U.LANCER, "Rycerz po Kopijniku")
	var c := _castle()
	var grid: BuildGrid = c[0]
	var rec := Recruitment.new()
	var r := _research(["A22", "A51"])
	assert_eq(rec.availability(U.LANCER, grid, r, 2), Recruitment.Result.OK, "Kopijnik dalej do szkolenia")
	var list := RecruitPanel.units_for(K.STABLE)
	assert_eq(list, [U.RIDER, U.LANCER, U.KNIGHT, U.HUSSAR, U.CUIRASSIER, U.WAGON, U.MOUNTED_CROSSBOWMAN, U.REITER, U.DRAGOON, U.UHLAN] as Array[int],
			"Rycerz zaraz za Kopijnikiem, Rajtar za Strzelcem konnym (#965)")
	assert_true(RecruitPanel.trainable_units(K.STABLE, rec, grid, r, 2).has(U.KNIGHT), "Rycerz w epoce III")
	assert_true(not RecruitPanel.trainable_units(K.STABLE, rec, grid, r, 1).has(U.KNIGHT), "Rycerz nie w epoce II")
	return true


## Szarża: pierwsze uderzenie ×2 jak u Kopijnika, na Pikinierze się łamie, po szarży zwykłe obrażenia.
func test_charge_like_lancer() -> bool:
	assert_true(BattleConfig.CHARGE_UNITS.has(U.KNIGHT) and BattleConfig.CHARGE_UNITS.has(U.LANCER), "jednostki z szarżą")
	var b := _battle()
	var knight := _fighter(U.KNIGHT, SIDE.ATTACKER, 10, 10)
	var pike := _fighter(U.PIKEMAN, SIDE.DEFENDER, 11, 10)
	var halberd := _fighter(U.HALBERDIER, SIDE.DEFENDER, 11, 11)
	b.fighters.append_array([knight, pike, halberd])
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(knight, halberd), UnitTypes.damage(U.KNIGHT, U.HALBERDIER) * BattleConfig.CHARGE_PERCENT / 100,
			"szarża na Halabardnika ×2")
	assert_eq(b.unit_damage(knight, pike), UnitTypes.damage(U.KNIGHT, U.PIKEMAN), "szarża na Pikiniera bez ×2")
	knight.charged = true
	assert_eq(b.unit_damage(knight, halberd), UnitTypes.damage(U.KNIGHT, U.HALBERDIER), "po szarży bez ×2")
	return true


## Mistrz konnicy (#600) podnosi szarżę Rycerza tak jak Kopijnika.
func test_cavalry_master_boosts_knight_charge() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var b := Battle.create_squads(grid, objective, [[U.KNIGHT, 1]], [[U.AXE_WARRIOR, 1]], SPAWN, 1)
	var knight: Battle.Fighter = null
	var axe: Battle.Fighter = null
	for f in b.fighters:
		if f.side == SIDE.ATTACKER:
			knight = f
		else:
			axe = f
	var charge := b.unit_damage(knight, axe)
	var g := Generals.General.new()
	g.kind = Generals.Kind.CAVALRY_MASTER
	b.set_general(SIDE.ATTACKER, g)
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(knight, axe), charge * Generals.CAVALRY_CHARGE_PERCENT / 100, "szarża +15%")
	return true


## Ta sama bitwa z Rycerzami, Kopijnikami i Pikinierami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
		var b := Battle.create_squads(grid, objective, [[U.KNIGHT, 4], [U.LANCER, 3], [U.CROSSBOWMAN, 3]],
				[[U.PIKEMAN, 3], [U.HALBERDIER, 3], [U.ARCHER, 3]], SPAWN, 469)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icon_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	var pixels := 0
	for row: String in PixelIcons.UNITS[U.KNIGHT]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
			pixels += 0 if ch == "." else 1
	assert_true(pixels >= 8, "ikona ma treść")
	for other: int in [U.RIDER, U.LANCER, U.SCOUT]:
		assert_true(PixelIcons.UNITS[U.KNIGHT] != PixelIcons.UNITS[other], "inna niż %s" % UnitTypes.unit_name(other))
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.KNIGHT]) <= 60, "krótka nazwa mieści się na kafelku")
	return true


## Serwer zna Rycerza (migracja *_knight.sql): liczba, reguły, koszty, siła obrony, bez uprawnień dla klienta.
func test_server_migration_knows_knight() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 38 rodzajów w tej migracji; od #817 (Harcownik) najnowsze tabele są w *_harcownik.sql
	assert_true(sql.contains("UNIT_COUNT = 38"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 38 $$"), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_862],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S]]:
		var first: Array = (pair[1] as Array).slice(0, 38)
		assert_true(sql.contains("%s = %s" % [pair[0], str(first)]) and sql.contains("array%s" % str(first)),
				pair[0] as String)
	assert_true(sql.contains("[2, \"A51\", %d]]" % K.STABLE), "reguła Rycerza")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 1, \"%d\": 1, \"%d\": 1, \"%d\": 1}]"
			% [G.LANCE, G.SADDLE, G.HORSE, G.SWORD, G.PLATE_ARMOR]), "towary Rycerza")
	assert_true(sql.contains("[0, 0, 25, 0]]"), "25 żywności")
	assert_true(sql.contains("between 0 and 37"), "siła obrony zna Rycerza")
	assert_true(sql.contains("%d]" % Strength.unit_power(U.KNIGHT)), "siła Rycerza w obronie")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
