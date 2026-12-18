extends TestCase
## Pikinier i Hakownik epoki IV (#622, ADR 0072). Pikinier (A24, Dom drużyny) to pika z Kuźni i napierśnik
## od Płatnerza, ×2 przeciw konnicy, a szarża Kopijnika się na nim łamie. Hakownik (A55, Strzelnica) to hakownica
## z Rusznikarni i 15 kul od Strzałmistrza, z wolnym przeładowaniem. Następcy Halabardnika i Kusznika, którzy zostają
## do szkolenia (ADR 0062). Bez towaru nie ma rekrutacji. Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261204150000_pikeman_arquebusier.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek z Dworem, Domem drużyny i Strzelnicą; zwraca [siatka, id Domu drużyny, id Strzelnicy].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var house_id := grid.place_kind(_free_cell(grid, K.WARBAND_HOUSE), K.WARBAND_HOUSE, 1)
	var range_id := grid.place_kind(_free_cell(grid, K.ARCHERY_RANGE), K.ARCHERY_RANGE, 1)
	return [grid, house_id, range_id]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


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


func test_stats_costs_and_techs_from_note() -> bool:
	var p := U.PIKEMAN
	assert_eq(UnitTypes.unit_name(p), "Pikinier", "nazwa")
	assert_eq(UnitTypes.unit_class(p), C.HEAVY, "ciężka")
	assert_eq(UnitTypes.age(p), 3, "epoka IV")
	assert_eq(UnitTypes.building(p), K.WARBAND_HOUSE, "Dwór drużyny")
	assert_eq(UnitTypes.required_tech(p), "A24", "A24 Pika")
	assert_eq([UnitTypes.hp(p), UnitTypes.attack(p), UnitTypes.attack_range(p), UnitTypes.speed(p)], [90, 12, 2, 2],
			"Pikinier z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(p), {R.FOOD: 20}, "20 żywności")
	assert_eq(UnitTypes.goods_cost(p), {G.PIKE: 1, G.BREASTPLATE: 1}, "pika i napierśnik")
	assert_eq([UnitTypes.upkeep(p), UnitTypes.carry(p), RecruitmentConfig.TRAIN_TIME_S[p]], [2, 5, 70],
			"utrzymanie 2/h (ADR 0145), udźwig 5, 70 s")
	var a := U.ARQUEBUSIER
	assert_eq(UnitTypes.unit_name(a), "Hakownik", "nazwa")
	assert_eq(UnitTypes.unit_class(a), C.RANGED, "strzelecka")
	assert_eq(UnitTypes.age(a), 3, "epoka IV")
	assert_eq(UnitTypes.building(a), K.ARCHERY_RANGE, "Strzelnica")
	assert_eq(UnitTypes.required_tech(a), "A55", "A55 Puszkarstwo")
	assert_eq([UnitTypes.hp(a), UnitTypes.attack(a), UnitTypes.attack_range(a), UnitTypes.speed(a)], [45, 24, 5, 2],
			"Hakownik z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(a), {R.FOOD: 23}, "23 żywności (strzelecka ×1,5, #862)")
	assert_eq(UnitTypes.goods_cost(a), {G.ARQUEBUS: 1, G.BULLET: 15, G.POWDER: 3}, "hakownica, 15 kul i 3 prochu (#862)")
	assert_eq([UnitTypes.upkeep(a), UnitTypes.carry(a), RecruitmentConfig.TRAIN_TIME_S[a]], [6, 5, 75],
			"utrzymanie 6/h (#862, ADR 0145), udźwig 5, 75 s")
	for code in ["A24", "A55"]:
		assert_true(not TechTree.effect(code).contains("wkrótce"), "%s ma już efekt" % code)
	assert_true(TechTree.effect("A24").contains("Pikinier"), "A24 odblokowuje Pikiniera")
	assert_true(TechTree.effect("A55").contains("Hakownik"), "A55 odblokowuje Hakownika")
	return true


## Pika (1 żelazo) i napierśnik (2 żelaza): 3 żelaza na Pikiniera; hakownica (2) i 15 kul (1, partia w dół): 3 na Hakownika.
func test_iron_per_unit() -> bool:
	var iron := {}
	var made := {}
	for row: Array in GoodsConfig.RECIPES:
		var outs := row[5] as Dictionary
		var ins := row[4] as Dictionary
		for good: int in outs:
			iron[good] = int(ins.get(G.IRON, 0))
			made[good] = int(outs[good])
	for pair: Array in [[U.PIKEMAN, 3], [U.ARQUEBUSIER, 3]]:
		var cost := UnitTypes.goods_cost(int(pair[0]))
		var total := 0
		for good: int in cost:
			@warning_ignore("integer_division")
			total += int(iron.get(good, 0)) * int(cost[good]) / maxi(1, int(made.get(good, 1)))
		assert_eq(total, int(pair[1]), "%s: żelazo" % UnitTypes.unit_name(int(pair[0])))
	return true


## Bez któregoś towaru nie ma rekrutacji; epoka III i brak technologii blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_four_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var c := _castle()
		var grid: BuildGrid = c[0]
		var research := _research(["A24", "A55"])
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		for pair: Array in [[U.PIKEMAN, int(c[1]), "A55"], [U.ARQUEBUSIER, int(c[2]), "A24"]]:
			var unit: int = pair[0]
			var building_id: int = pair[1]
			var cost := UnitTypes.goods_cost(unit)
			for missing: int in cost:
				for good: int in cost:
					goods.amounts[good] = int(cost[good]) - 1 if good == missing else int(cost[good])
				assert_eq(rec.start(unit, building_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 3, T0),
						Recruitment.Result.NO_GOODS, "%s bez %s" % [UnitTypes.unit_name(unit), GoodsConfig.NAMES[missing]])
			for good: int in cost:
				goods.amounts[good] = int(cost[good]) + 1
			assert_eq(rec.availability(unit, grid, research, 2), Recruitment.Result.WRONG_AGE, "w epoce III jeszcze nie")
			assert_eq(rec.availability(unit, grid, _research([pair[2] as String]), 3), Recruitment.Result.NEEDS_TECH,
					"%s bez swojej technologii nie" % UnitTypes.unit_name(unit))
			assert_eq(rec.start(unit, building_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 3, T0),
					Recruitment.Result.OK, "%s z towarami" % UnitTypes.unit_name(unit))
			for good: int in cost:
				assert_eq(goods.amounts[good], 1, "%s: zeszło" % GoodsConfig.NAMES[good])
		assert_eq(e.amounts[R.FOOD], 1000 - 20 - 23, "zeszło 20 + 23 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Ewolucje (ADR 0072, ADR 0062): Halabardnik → Pikinier, Kusznik → Hakownik; starsi dalej do szkolenia.
func test_evolutions_keep_older_units() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var rec := Recruitment.new()
	assert_eq(UnitTypes.successor(U.HALBERDIER), U.PIKEMAN, "Halabardnik → Pikinier")
	assert_eq(UnitTypes.predecessor(U.PIKEMAN), U.HALBERDIER, "Pikinier po Halabardniku")
	assert_eq(UnitTypes.successor(U.CROSSBOWMAN), U.ARQUEBUSIER, "Kusznik → Hakownik")
	assert_eq(UnitTypes.predecessor(U.ARQUEBUSIER), U.CROSSBOWMAN, "Hakownik po Kuszniku")
	assert_eq(UnitTypes.successor(U.GAMBESON_WARRIOR), U.HALBERDIER, "Drużynnik → Halabardnik bez zmian")
	var r := _research(["A8", "A23", "A24", "A55", "A21", "A46", "A47"])
	assert_eq(rec.availability(U.HALBERDIER, grid, r, 3), Recruitment.Result.OK, "Halabardnik dalej do szkolenia")
	assert_eq(rec.availability(U.CROSSBOWMAN, grid, r, 3), Recruitment.Result.OK, "Kusznik dalej do szkolenia")
	var house := RecruitPanel.units_for(K.WARBAND_HOUSE)
	assert_eq(house.find(U.PIKEMAN), house.find(U.HALBERDIER) + 1, "Pikinier zaraz za Halabardnikiem")
	var archery := RecruitPanel.units_for(K.ARCHERY_RANGE)
	assert_eq(archery, [U.ARCHER, U.REFLEX_ARCHER, U.CROSSBOWMAN, U.ARQUEBUSIER, U.MUSKETEER, U.FUSILIER] as Array[int],
			"kolejność w Strzelnicy (od #963 z Muszkieterem, od #1087 z Fizylierem)")
	assert_eq(house.size(), 7, "Dwór drużyny ma 7 kafelków (od #962 z Gwardzistą, od #1087 z Grenadierem)")
	assert_true(RecruitPanel.trainable_units(K.ARCHERY_RANGE, rec, grid, r, 3).has(U.ARQUEBUSIER), "Hakownik w epoce IV")
	assert_true(not RecruitPanel.trainable_units(K.ARCHERY_RANGE, rec, grid, r, 2).has(U.ARQUEBUSIER),
			"Hakownik nie w epoce III")
	return true


## Pikinier: ×2 przeciw konnicy jak drzewce, a szarża Kopijnika na nim nie daje ×2. Na innych szarża działa.
func test_pike_stops_charge() -> bool:
	assert_true(UnitTypes.ANTI_CAVALRY.has(U.PIKEMAN), "drzewce")
	assert_true(BattleConfig.CHARGE_STOPPERS.has(U.PIKEMAN), "łamie szarżę")
	assert_eq(UnitTypes.advantage_percent(U.PIKEMAN, U.LANCER), 300, "ciężka ×1,5 i drzewce ×2 przeciw konnicy")
	assert_true(UnitTypes.strong_against(U.PIKEMAN).has(C.FAST), "silny przeciw konnicy")
	var b := _battle()
	var lancer := _fighter(U.LANCER, Battle.Side.ATTACKER, 10, 10)
	var pike := _fighter(U.PIKEMAN, Battle.Side.DEFENDER, 11, 10)
	var halberd := _fighter(U.HALBERDIER, Battle.Side.DEFENDER, 11, 11)
	b.fighters.append_array([lancer, pike, halberd])
	assert_eq(b.unit_damage(lancer, pike), UnitTypes.damage(U.LANCER, U.PIKEMAN), "szarża na Pikiniera bez ×2")
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(lancer, halberd), UnitTypes.damage(U.LANCER, U.HALBERDIER) * BattleConfig.CHARGE_PERCENT / 100,
			"szarża na Halabardnika dalej ×2")
	return true


## Hakownik: wolne przeładowanie jak Kusznik, pocisk jak bełt (szybki, prosty).
func test_arquebusier_slow_reload_and_missile() -> bool:
	assert_true(BattleConfig.SLOW_RELOAD_UNITS.has(U.ARQUEBUSIER), "wolne przeładowanie")
	var b := _battle()
	assert_eq(b.reload_ticks(U.ARQUEBUSIER), b.reload_ticks(U.CROSSBOWMAN), "co 2 s jak Kusznik")
	assert_eq(BattleEffects.missile_for(U.ARQUEBUSIER), BattleEffects.Missile.BOLT, "pocisk prosty jak bełt")
	assert_true(not BattleConfig.BOLT_UNITS.has(U.ARQUEBUSIER) and not BattleConfig.ARROW_UNITS.has(U.ARQUEBUSIER),
			"w obronie nie zużywa strzał ani bełtów")
	return true


## Ta sama bitwa z Pikinierami, Hakownikami i Kopijnikami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
		var b := Battle.create_squads(grid, objective, [[U.LANCER, 5], [U.ARQUEBUSIER, 5], [U.PIKEMAN, 4]],
				[[U.PIKEMAN, 5], [U.ARQUEBUSIER, 4], [U.CROSSBOWMAN, 3]], SPAWN, 622)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	assert_eq(UnitTypes.CARRY.size(), UnitTypes.count(), "udźwig dla każdej jednostki")
	assert_eq(UnitTypes.UPKEEP.size(), UnitTypes.count(), "utrzymanie dla każdej jednostki")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S.size(), UnitTypes.count(), "czas szkolenia dla każdej jednostki")
	for unit in [U.PIKEMAN, U.ARQUEBUSIER]:
		var pixels := 0
		for row: String in PixelIcons.UNITS[unit]:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
				pixels += 0 if ch == "." else 1
		assert_true(pixels >= 8, "%s: ikona ma treść" % UnitTypes.unit_name(unit))
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[unit]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(PixelIcons.UNITS[U.PIKEMAN] != PixelIcons.UNITS[U.ARQUEBUSIER], "ikony się różnią")
	return true


## Serwer zna obie jednostki (migracja *_pikeman_arquebusier.sql): liczba, reguły, koszty, bez uprawnień dla klienta.
func test_server_migration_knows_units() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 31 rodzajów w tej migracji; od #623 (Drab) najnowsze tabele są w *_mercenary.sql
	assert_true(sql.contains("UNIT_COUNT = 31"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 31 $$"), "liczba w private.unit_count")
	assert_true(sql.contains("[3, \"A24\", %d], [3, \"A55\", %d]]" % [K.WARBAND_HOUSE, K.ARCHERY_RANGE]), "reguły obu jednostek")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 1}, {\"%d\": 1, \"%d\": 10}]" % [G.PIKE, G.BREASTPLATE, G.ARQUEBUS, G.BULLET]),
			"pika i napierśnik, hakownica i kule w koszcie")
	assert_true(sql.contains("between 0 and 30"), "siła obrony zna obie jednostki")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;"), "bez uprawnień dla klienta")
	return true
