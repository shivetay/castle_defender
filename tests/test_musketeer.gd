extends TestCase
## Muszkieter epoki V (#963, ADR 0135): piechota strzelecka z Placu łuczniczego (A15 Muszkiet) z muszkietem od Puszkarza,
## kulami i prochem. Przeładowuje wolno jak Hakownik, salwy jeszcze nie ma (#1001). Następca Hakownika, który zostaje
## do szkolenia (ADR 0062), więc Kusznik → Hakownik → Muszkieter. Bez towarów nie ma rekrutacji, epoka IV i brak A15
## blokują. Muszkiet powstaje od poziomu 21 z żelaza i drewna. Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const ArmyScale := preload("res://tests/test_army_scale.gd")
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const HOUR := 3_600_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270114100000_musketeer.sql"
const PGTAP := "res://supabase/tests/database/musketeer_test.sql"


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


## Otwarte pole z samym donżonem: bitwa jednostek bez murów.
func _battle(attackers: Array, defenders: Array, seed_value: int = 963) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


func _recipe(good: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		if (GoodsConfig.RECIPES[i][5] as Dictionary).has(good):
			return i
	return -1


func test_stats_costs_and_tech_from_note() -> bool:
	var u := U.MUSKETEER
	assert_eq(UnitTypes.unit_name(u), "Muszkieter", "nazwa")
	assert_eq(UnitTypes.unit_class(u), C.RANGED, "strzelecka")
	assert_eq(UnitTypes.age(u), 4, "epoka V")
	assert_eq(UnitTypes.building(u), K.ARCHERY_RANGE, "Plac łuczniczy")
	assert_eq(UnitTypes.required_tech(u), "A15", "A15 Muszkiet")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [55, 30, 6, 2],
			"Muszkieter z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(u), {R.FOOD: 24}, "24 żywności")
	assert_eq(UnitTypes.goods_cost(u, 4), {G.MUSKET: 1, G.BULLET: 15, G.POWDER: 3}, "muszkiet, 15 kul i 3 prochu")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [2, 5, 80],
			"utrzymanie 2/h (ADR 0145), udźwig 5 jak Hakownik, 80 s")
	assert_eq(RecruitmentConfig.men_per_unit(u), RecruitmentConfig.MEN_PER_CLASS[C.RANGED], "ludzie jak strzelcy")
	assert_true(UnitTypes.in_attack(u) and UnitTypes.in_defense(u), "atakuje i broni")
	return true


## A15 Muszkiet: epoka V, gałąź Atak, wymaga A13, nie jest kluczowa ani doktryną; w epoce IV i bez A13 zablokowana.
func test_tech_a15() -> bool:
	assert_true(TechTree.has("A15"), "A15 w drzewku")
	assert_eq(TechTree.tech_name("A15"), "Muszkiet", "nazwa")
	assert_eq(TechTree.branch("A15"), TechTree.Branch.ATTACK, "gałąź Atak")
	assert_eq(TechTree.age("A15"), 4, "epoka V")
	assert_eq(TechTree.requires("A15"), ["A13"] as Array[String], "wymaga A13")
	assert_true(not TechTree.is_key("A15") and not TechTree.is_doctrine("A15"), "zwykła technologia")
	assert_true(TechTree.effect("A15").contains("Muszkieter") and not TechTree.effect("A15").contains("wkrótce"),
			"A15 odblokowuje Muszkietera")
	assert_eq(ResearchConfig.tech_cost("A15"), [46655, 15550, 31100, 10365] as Array[int], "koszt z drzewka (d = 1, n = 5)")
	assert_eq(ResearchConfig.tech_time_ms("A15"), 38_700_000, "10 h 45 min")
	var r := _research(["A1", "A6", "A9", "A12", "A13"])
	assert_eq(r.check("A15", 3), Research.Result.WRONG_AGE, "nie w epoce IV")
	assert_eq(r.check("A15", 4), Research.Result.OK, "w epoce V z A13")
	assert_eq(_research(["A1", "A6", "A9", "A12"]).check("A15", 4), Research.Result.MISSING_REQUIREMENTS, "bez A13 nie")
	return true


## Bez towarów nie ma rekrutacji; epoka IV i brak A15 blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_five_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
		var range_id := grid.place_kind(_free_cell(grid, K.ARCHERY_RANGE), K.ARCHERY_RANGE, 1)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["A15"])
		goods.amounts[G.BULLET] = 30
		goods.amounts[G.POWDER] = 6
		assert_eq(rec.start(U.MUSKETEER, range_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "bez muszkietu")
		goods.amounts[G.MUSKET] = 2
		goods.amounts[G.POWDER] = 0
		assert_eq(rec.start(U.MUSKETEER, range_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "brak prochu blokuje rekrutację")
		goods.amounts[G.POWDER] = 6
		assert_eq(rec.availability(U.MUSKETEER, grid, research, 3), Recruitment.Result.WRONG_AGE, "w epoce IV jeszcze nie")
		assert_eq(rec.availability(U.MUSKETEER, grid, _research([]), 4), Recruitment.Result.NEEDS_TECH, "bez A15 nie")
		assert_eq(rec.start(U.MUSKETEER, range_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.OK, "z towarami")
		assert_eq([goods.amounts[G.MUSKET], goods.amounts[G.BULLET], goods.amounts[G.POWDER]], [1, 15, 3],
				"zeszły muszkiet, 15 kul i 3 prochu")
		assert_eq(e.amounts[R.FOOD], 976, "zeszło 24 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Ewolucja (ADR 0135, ADR 0062): Kusznik → Hakownik → Muszkieter; Hakownik dalej do szkolenia, Muszkieter zaraz za nim.
func test_evolution_keeps_arquebusier() -> bool:
	assert_eq(UnitTypes.successor(U.ARQUEBUSIER), U.MUSKETEER, "Hakownik → Muszkieter")
	assert_eq(UnitTypes.predecessor(U.MUSKETEER), U.ARQUEBUSIER, "Muszkieter po Hakowniku")
	assert_eq(UnitTypes.successor(U.MUSKETEER), -1, "Muszkieter bez następcy")
	assert_eq(UnitTypes.successor(U.CROSSBOWMAN), U.ARQUEBUSIER, "Kusznik → Hakownik bez zmian")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	grid.place_kind(_free_cell(grid, K.ARCHERY_RANGE), K.ARCHERY_RANGE, 1)
	var rec := Recruitment.new()
	var r := _research(["A8", "A55", "A15"])
	assert_eq(rec.availability(U.ARQUEBUSIER, grid, r, 4), Recruitment.Result.OK, "Hakownik dalej do szkolenia")
	assert_eq(rec.availability(U.CROSSBOWMAN, grid, r, 4), Recruitment.Result.OK, "Kusznik dalej do szkolenia")
	var list := RecruitPanel.units_for(K.ARCHERY_RANGE)
	assert_eq(list.find(U.MUSKETEER), list.find(U.ARQUEBUSIER) + 1, "Muszkieter zaraz za Hakownikiem")
	assert_eq(RecruitPanel.units_for(-1).size(), UnitTypes.count(), "lista globalna ma każdą jednostkę raz")
	assert_true(RecruitPanel.trainable_units(K.ARCHERY_RANGE, rec, grid, r, 4).has(U.MUSKETEER), "Muszkieter w epoce V")
	assert_true(not RecruitPanel.trainable_units(K.ARCHERY_RANGE, rec, grid, r, 3).has(U.MUSKETEER),
			"Muszkieter nie w epoce IV")
	return true


## Przeładowanie jak Hakownik, pocisk prosty jak bełt; salwy nie ma (#1001), w obronie nie zużywa strzał ani bełtów.
func test_reload_like_arquebusier_without_volley() -> bool:
	assert_true(BattleConfig.SLOW_RELOAD_UNITS.has(U.MUSKETEER), "wolne przeładowanie")
	assert_true(not BattleConfig.VOLLEY_UNITS.has(U.MUSKETEER), "bez salwy (#1001)")
	var b := _battle([[U.MUSKETEER, 1]], [[U.HAJDUK, 1]])
	assert_eq(b.reload_ticks(U.MUSKETEER), b.reload_ticks(U.ARQUEBUSIER), "przeładowanie jak Hakownik")
	assert_eq(BattleEffects.missile_for(U.MUSKETEER), BattleEffects.Missile.BOLT, "pocisk prosty jak bełt")
	assert_true(not BattleConfig.BOLT_UNITS.has(U.MUSKETEER) and not BattleConfig.ARROW_UNITS.has(U.MUSKETEER),
			"w obronie nie zużywa strzał ani bełtów")
	assert_true(UnitTypes.attack_range(U.MUSKETEER) >= BattleConfig.RANGED_MIN_RANGE, "strzela z dystansu")
	return true


## Ta sama bitwa z Muszkieterami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle([[U.MUSKETEER, 5], [U.GUARDSMAN, 3]], [[U.KNIGHT, 3], [U.ARQUEBUSIER, 3]])
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


## Muszkiet (Puszkarz): nowy towar na końcu, przepis na końcu, od poziomu 21, bez złota.
func test_good_and_recipe() -> bool:
	assert_eq(G.MUSKET, 40, "nowy towar na końcu")
	assert_true(GoodsConfig.count() >= 41, "co najmniej 41 towarów")
	assert_eq(GoodsConfig.NAMES[G.MUSKET], "Muszkiet", "nazwa muszkietu")
	assert_eq(GoodsConfig.producer_name(G.MUSKET), "Puszkarz", "muszkiet od Puszkarza")
	assert_eq(GoodsConfig.capacity(G.MUSKET), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_true(RecruitPanel.stock_goods().has(G.MUSKET), "w zapasie zbrojowni")
	assert_true(RecruitPanel.unit_goods().has(G.MUSKET), "towar jednostkowy")
	var i := _recipe(G.MUSKET)
	assert_eq(i, 39, "przepis za partyzaną (ułamki cykli w zapisie są indeksowane pozycją)")
	assert_eq(GoodsConfig.RECIPES[i], ["gunsmith", 21, 1, {R.WOOD: 1}, {G.IRON: 3}, {G.MUSKET: 1}, {}],
			"Puszkarz od 21: 3 żelaza i drewno")
	assert_eq(GoodsConfig.cycles_per_hour(i, 20), 0, "IV.5: jeszcze nie")
	var rates: Array[int] = []
	for level in range(21, 26):
		rates.append(GoodsConfig.cycles_per_hour(i, level))
	assert_eq(rates, [18, 19, 20, 21, 22] as Array[int], "18–22 na godzinę na V.1–V.5")
	return true


## Puszkarz V.1 w godzinę robi 18 hakownic i 18 muszkietów z żelaza (od #964 też 18 gwintówek); bez żelaza nic.
## Ten sam stan, ten sam wynik.
func test_gunsmith_makes_muskets() -> bool:
	var runs: Array = []
	for attempt in 2:
		var e := Economy.new(T0)
		e.amounts[R.WOOD] = 10000
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 10000
		goods.update(T0 + HOUR, {"gunsmith": [21] as Array[int]}, e)
		assert_eq([goods.amounts[G.ARQUEBUS], goods.amounts[G.MUSKET]], [18, 18], "18 hakownic i 18 muszkietów w godzinę")
		assert_eq(goods.amounts[G.IRON], 10000 - 18 * 2 - 18 * 3 - 18 * 4, "2 żelaza na hakownicę, 3 na muszkiet, 4 na gwintówkę")
		runs.append(goods.amounts.duplicate())
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	var empty := Goods.new(T0)
	var e2 := Economy.new(T0)
	e2.amounts[R.WOOD] = 10000
	empty.update(T0 + HOUR, {"gunsmith": [21] as Array[int]}, e2)
	assert_eq(empty.amounts[G.MUSKET], 0, "bez żelaza bez muszkietów")
	return true


## Zapis sprzed #963 (40 towarów) wczytuje się bez muszkietów.
func test_old_save_without_musket() -> bool:
	var old := Goods.new()
	var amounts: Array = []
	for i in 40:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.PARTISAN], 5, "zapis sprzed #963: towary bez zmian")
	assert_eq(old.amounts[G.MUSKET], 0, "zapis sprzed #963: bez muszkietów")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona dla każdego towaru")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	for icon: Array in [PixelIcons.UNITS[U.MUSKETEER], PixelIcons.GOODS[G.MUSKET]]:
		var pixels := 0
		var purple := false
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
				pixels += 0 if ch == "." else 1
				purple = purple or (ch != "." and PixelIcons.LEGEND[ch] == Palette.AGE_V_ACCENT)
		assert_true(pixels >= 8, "ikona ma treść")
		assert_true(purple, "fiolet epoki V")
	for other in UnitTypes.count():
		if other != U.MUSKETEER:
			assert_true(PixelIcons.UNITS[U.MUSKETEER] != PixelIcons.UNITS[other], "własna ikona jednostki")
	for other in GoodsConfig.count():
		if other != G.MUSKET:
			assert_true(PixelIcons.GOODS[G.MUSKET] != PixelIcons.GOODS[other], "własna ikona muszkietu")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.MUSKETEER]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(UnitTypes.ROLES[U.MUSKETEER].contains("Hakownika"), "opis mówi o ewolucji")
	return true


## Serwer zna Muszkietera, muszkiet i A15 (migracja *_musketeer.sql): tabele, Plac łuczniczy, epoka V z A15, siła,
## przepis, liczba towarów i drzewko, bez uprawnień klienta.
func test_server_migration_knows_musketeer() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 42 rodzaje i 41 towarów w tej migracji; od #964 (Strzelec wyborowy, gwintówka) najnowsze tabele są w *_sharpshooter.sql
	const N := 42
	const GOODS_N := 41
	assert_true(sql.contains("UNIT_COUNT = %d" % N), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select %d $$" % N), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_1025],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S]]:
		var first: Array = (pair[1] as Array).slice(0, N)
		assert_true(sql.contains("%s = %s" % [pair[0], str(first)]) and sql.contains("array%s" % str(first)),
				pair[0] as String)
	var classes: Array[int] = []
	for unit in N:
		classes.append(UnitTypes.unit_class(unit))
	assert_true(sql.contains("UNIT_CLASS = %s" % str(classes)) and sql.contains("array%s" % str(classes)), "klasy")
	assert_true(sql.contains("[4, \"A15\", %d]]" % K.ARCHERY_RANGE), "reguła Muszkietera: epoka V, A15, Plac łuczniczy")
	assert_true(sql.contains("{\"%d\": 15, \"%d\": 3, \"%d\": 1}]" % [G.BULLET, G.POWDER, G.MUSKET]), "towary Muszkietera")
	assert_true(sql.contains("[0, 0, 24, 0]]"), "24 żywności")
	assert_true(sql.contains("between 0 and %d" % (N - 1)), "siła obrony zna Muszkietera")
	var power := str(Strength.unit_powers().slice(0, N))
	var garrison := str(Strength.unit_powers(BattleConfig.GARRISON_HP_PERCENT).slice(0, N))
	assert_true(sql.contains("UNIT_POWER = " + power) and sql.contains("array" + power), "siła jednostek")
	assert_true(sql.contains("GARRISON_UNIT_POWER = " + garrison) and sql.contains("array" + garrison), "siła w garnizonie")
	assert_eq(Strength.unit_powers()[U.MUSKETEER], 20, "siła 20")
	assert_eq(Strength.unit_powers(BattleConfig.GARRISON_HP_PERCENT)[U.MUSKETEER], 21, "siła w garnizonie 21")
	assert_true(sql.contains("[%d, 21, 1, {\"%d\": 1}]]" % [K.GUNSMITH, G.MUSKET]), "przepis muszkietu na końcu")
	assert_true(sql.contains("{\"%d\": 2}, {\"%d\": 3}]" % [G.IRON, G.IRON]), "wejście muszkietu: 3 żelaza")
	assert_true(sql.contains("[%d, 21, 1, {\"%d\": 1}]]" % [K.GUNSMITH, R.WOOD]), "drewno muszkietu w zużyciu surowców")
	assert_true(sql.contains("GOODS_COUNT = %d" % GOODS_N), "liczba towarów")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40"), "starsze klienty z 22–40 towarami")
	assert_true(sql.contains("v_n constant integer := %d;" % GOODS_N), "bilans liczy wszystkie towary")
	assert_true(sql.contains("generate_series(0, %d)" % (GOODS_N - 1)), "zapas i plan wszystkich towarów")
	assert_true(sql.contains("\"A15\": [4, [\"A13\"]]"), "A15 w private.tech_tree")
	var cost := ResearchConfig.tech_cost("A15")
	assert_true(sql.contains("\"A15\": [%d, %d, %d, %d, %d]" % [cost[0], cost[1], cost[2], cost[3],
			ResearchConfig.tech_time_ms("A15")]), "A15 w private.research_tech")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
