extends TestCase
## Gwardzista z partyzaną epoki V (#962, ADR 0134): ciężka piechota z Dworu drużyny (A57 Gwardia) w kirysie
## (od Płatnerza) z partyzaną (od Kuźni). Partyzana to drzewce: ×2 przeciw konnicy, ale szarży nie łamie jak Pikinier.
## Następca Pikiniera, który zostaje do szkolenia (ADR 0062). Bez towarów nie ma rekrutacji, epoka IV i brak A57
## blokują. Kirys i partyzana powstają od poziomu 21 z żelaza. Ten sam seed daje tę samą bitwę.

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
const MIGRATION := "res://supabase/migrations/20270113100000_guardsman.sql"
const PGTAP := "res://supabase/tests/database/guardsman_test.sql"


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
func _battle(attackers: Array, defenders: Array, seed_value: int = 962) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


func _recipe(good: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		if (GoodsConfig.RECIPES[i][5] as Dictionary).has(good):
			return i
	return -1


func test_stats_costs_and_tech_from_note() -> bool:
	var u := U.GUARDSMAN
	assert_eq(UnitTypes.unit_name(u), "Gwardzista z partyzaną", "nazwa")
	assert_eq(UnitTypes.unit_class(u), C.HEAVY, "ciężka")
	assert_eq(UnitTypes.age(u), 4, "epoka V")
	assert_eq(UnitTypes.building(u), K.WARBAND_HOUSE, "Dwór drużyny")
	assert_eq(UnitTypes.required_tech(u), "A57", "A57 Gwardia")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [150, 24, 2, 2],
			"Gwardzista z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(u), {R.FOOD: 20}, "20 żywności")
	assert_eq(UnitTypes.goods_cost(u, 4), {G.CUIRASS: 1, G.PARTISAN: 1}, "kirys i partyzana")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [2, 5, 80],
			"utrzymanie 2/h (ADR 0145), udźwig 5, 80 s")
	assert_eq(RecruitmentConfig.men_per_unit(u), RecruitmentConfig.MEN_PER_CLASS[C.HEAVY], "ludzie jak ciężka")
	assert_true(TechTree.effect("A57").contains("Gwardzista") and not TechTree.effect("A57").contains("wkrótce"),
			"A57 odblokowuje Gwardzistę")
	assert_true(UnitTypes.in_attack(u) and UnitTypes.in_defense(u), "atakuje i broni")
	return true


## Bez towarów nie ma rekrutacji; epoka IV i brak A57 blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_five_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
		var house := grid.place_kind(_free_cell(grid, K.WARBAND_HOUSE), K.WARBAND_HOUSE, 1)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["A57"])
		assert_eq(rec.start(U.GUARDSMAN, house, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "bez kirysu i partyzany")
		goods.amounts[G.CUIRASS] = 2
		goods.amounts[G.PARTISAN] = 2
		assert_eq(rec.availability(U.GUARDSMAN, grid, research, 3), Recruitment.Result.WRONG_AGE, "w epoce IV jeszcze nie")
		assert_eq(rec.availability(U.GUARDSMAN, grid, _research([]), 4), Recruitment.Result.NEEDS_TECH, "bez A57 nie")
		assert_eq(rec.start(U.GUARDSMAN, house, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.OK, "z towarami")
		assert_eq([goods.amounts[G.CUIRASS], goods.amounts[G.PARTISAN]], [1, 1], "zeszły kirys i partyzana")
		assert_eq(e.amounts[R.FOOD], 980, "zeszło 20 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Ewolucja (ADR 0134, ADR 0062): Pikinier → Gwardzista; Pikinier dalej do szkolenia, Gwardzista zaraz za nim.
func test_evolution_keeps_pikeman() -> bool:
	assert_eq(UnitTypes.successor(U.PIKEMAN), U.GUARDSMAN, "Pikinier → Gwardzista")
	assert_eq(UnitTypes.predecessor(U.GUARDSMAN), U.PIKEMAN, "Gwardzista po Pikinierze")
	assert_eq(UnitTypes.successor(U.GUARDSMAN), U.GRENADIER, "Gwardzista → Grenadier (od #1087)")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	grid.place_kind(_free_cell(grid, K.WARBAND_HOUSE), K.WARBAND_HOUSE, 1)
	var rec := Recruitment.new()
	var r := _research(["A8", "A23", "A24", "A55", "A57"])
	assert_eq(rec.availability(U.PIKEMAN, grid, r, 4), Recruitment.Result.OK, "Pikinier dalej do szkolenia")
	var list := RecruitPanel.units_for(K.WARBAND_HOUSE)
	assert_eq(list.find(U.GUARDSMAN), list.find(U.PIKEMAN) + 1, "Gwardzista zaraz za Pikinierem")
	assert_true(RecruitPanel.trainable_units(K.WARBAND_HOUSE, rec, grid, r, 4).has(U.GUARDSMAN), "Gwardzista w epoce V")
	assert_true(not RecruitPanel.trainable_units(K.WARBAND_HOUSE, rec, grid, r, 3).has(U.GUARDSMAN),
			"Gwardzista nie w epoce IV")
	return true


## Partyzana to drzewce: ×2 przeciw konnicy (z przewagą ciężkiej), ale szarży nie łamie (to zostaje Pikinierowi).
func test_partisan_is_a_polearm() -> bool:
	assert_true(UnitTypes.ANTI_CAVALRY.has(U.GUARDSMAN), "drzewce")
	assert_eq(UnitTypes.advantage_percent(U.GUARDSMAN, U.LANCER), UnitTypes.advantage_percent(U.PIKEMAN, U.LANCER),
			"przeciw konnicy jak Pikinier")
	assert_true(UnitTypes.strong_against(U.GUARDSMAN).has(C.FAST), "silny przeciw konnicy")
	assert_true(not BattleConfig.CHARGE_STOPPERS.has(U.GUARDSMAN), "szarży nie łamie")
	var b := _battle([[U.GUARDSMAN, 1]], [[U.LANCER, 1]])
	var guard := _first(b, SIDE.ATTACKER)
	var lancer := _first(b, SIDE.DEFENDER)
	assert_eq(b.unit_damage(guard, lancer), UnitTypes.damage(U.GUARDSMAN, U.LANCER), "cios z przewagą drzewca")
	assert_eq(UnitTypes.attack_range(U.GUARDSMAN), 2, "partyzana z 2 kratek")
	return true


## Ta sama bitwa z Gwardzistami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle([[U.GUARDSMAN, 5], [U.HAJDUK, 3]], [[U.KNIGHT, 3], [U.PIKEMAN, 3]])
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


## Kirys (Płatnerz) i partyzana (Kuźnia): nowe towary na końcu, przepisy na końcu, od poziomu 21, bez złota.
func test_goods_and_recipes() -> bool:
	assert_eq([G.CUIRASS, G.PARTISAN], [38, 39], "nowe towary na końcu")
	assert_true(GoodsConfig.count() >= 40, "co najmniej 40 towarów")
	assert_eq(GoodsConfig.NAMES[G.CUIRASS], "Kirys", "nazwa kirysu")
	assert_eq(GoodsConfig.NAMES[G.PARTISAN], "Partyzana", "nazwa partyzany")
	assert_eq(GoodsConfig.producer_name(G.CUIRASS), "Płatnerz", "kirys od Płatnerza")
	assert_eq(GoodsConfig.producer_name(G.PARTISAN), "Kuźnia", "partyzana z Kuźni")
	for good: int in [G.CUIRASS, G.PARTISAN]:
		assert_eq(GoodsConfig.capacity(good), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
		assert_true(RecruitPanel.stock_goods().has(good), "w zapasie zbrojowni")
		assert_true(RecruitPanel.unit_goods().has(good), "towar jednostkowy")
	var cuirass := _recipe(G.CUIRASS)
	var partisan := _recipe(G.PARTISAN)
	assert_eq([cuirass, partisan], [37, 38], "przepisy za liną (ułamki cykli w zapisie są indeksowane pozycją)")
	assert_eq(GoodsConfig.RECIPES[cuirass], ["armorer", 21, 1, {}, {G.IRON: 3, G.LEATHER: 1}, {G.CUIRASS: 1}, {}],
			"Płatnerz od 21: 3 żelaza i skóra")
	assert_eq(GoodsConfig.RECIPES[partisan], ["forge", 21, 1, {R.WOOD: 4}, {G.IRON: 2}, {G.PARTISAN: 1}, {}],
			"Kuźnia od 21: 2 żelaza i 4 drewna")
	for i: int in [cuirass, partisan]:
		assert_eq(GoodsConfig.cycles_per_hour(i, 20), 0, "IV.5: jeszcze nie")
		var rates: Array[int] = []
		for level in range(21, 26):
			rates.append(GoodsConfig.cycles_per_hour(i, level))
		assert_eq(rates, [18, 19, 20, 21, 22] as Array[int], "18–22 na godzinę na V.1–V.5")
	return true


## Płatnerz i Kuźnia V.1 w godzinę robią po 18 kirysów i partyzan z żelaza; bez żelaza nic. Ten sam stan, ten sam wynik.
func test_producers_make_cuirasses_and_partisans() -> bool:
	var runs: Array = []
	for attempt in 2:
		var e := Economy.new(T0)
		e.amounts[R.WOOD] = 10000
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 10000
		goods.amounts[G.LEATHER] = 1000
		goods.update(T0 + HOUR, {"armorer": [21] as Array[int], "forge": [21] as Array[int]}, e)
		assert_eq([goods.amounts[G.CUIRASS], goods.amounts[G.PARTISAN]], [18, 18], "18 kirysów i 18 partyzan w godzinę")
		runs.append(goods.amounts.duplicate())
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	var empty := Goods.new(T0)
	var e2 := Economy.new(T0)
	e2.amounts[R.WOOD] = 10000
	empty.update(T0 + HOUR, {"armorer": [21] as Array[int], "forge": [21] as Array[int]}, e2)
	assert_eq([empty.amounts[G.CUIRASS], empty.amounts[G.PARTISAN]], [0, 0], "bez żelaza bez kirysów i partyzan")
	return true


## Zapis sprzed #962 (38 towarów) wczytuje się bez kirysów i partyzan.
func test_old_save_without_new_goods() -> bool:
	var old := Goods.new()
	var amounts: Array = []
	for i in 38:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.ROPE], 5, "zapis sprzed #962: towary bez zmian")
	assert_eq([old.amounts[G.CUIRASS], old.amounts[G.PARTISAN]], [0, 0], "zapis sprzed #962: bez nowych towarów")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona dla każdego towaru")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	for icon: Array in [PixelIcons.UNITS[U.GUARDSMAN], PixelIcons.GOODS[G.CUIRASS], PixelIcons.GOODS[G.PARTISAN]]:
		var pixels := 0
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
				pixels += 0 if ch == "." else 1
		assert_true(pixels >= 8, "ikona ma treść")
	var purple := false
	for row: String in PixelIcons.UNITS[U.GUARDSMAN]:
		for ch in row:
			purple = purple or (ch != "." and PixelIcons.LEGEND[ch] == Palette.AGE_V_ACCENT)
	assert_true(purple, "fiolet epoki V")
	for other in UnitTypes.count():
		if other != U.GUARDSMAN:
			assert_true(PixelIcons.UNITS[U.GUARDSMAN] != PixelIcons.UNITS[other], "własna ikona jednostki")
	for other in GoodsConfig.count():
		if other != G.CUIRASS:
			assert_true(PixelIcons.GOODS[G.CUIRASS] != PixelIcons.GOODS[other], "własna ikona kirysu")
		if other != G.PARTISAN:
			assert_true(PixelIcons.GOODS[G.PARTISAN] != PixelIcons.GOODS[other], "własna ikona partyzany")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.GUARDSMAN]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(UnitTypes.ROLES[U.GUARDSMAN].contains("Pikiniera"), "opis mówi o ewolucji")
	return true


## Serwer zna Gwardzistę, kirys i partyzanę (migracja *_guardsman.sql): tabele, Dwór drużyny, epoka V z A57, siła,
## przepisy i liczba towarów, bez uprawnień klienta.
func test_server_migration_knows_guardsman() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 41 rodzajów i 40 towarów w tej migracji; od #963 (Muszkieter, muszkiet) najnowsze tabele są w *_musketeer.sql
	const N := 41
	const GOODS_N := 40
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
	assert_true(sql.contains("[4, \"A57\", %d]]" % K.WARBAND_HOUSE), "reguła Gwardzisty: epoka V, A57, Dwór drużyny")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 1}]" % [G.CUIRASS, G.PARTISAN]), "towary Gwardzisty")
	assert_true(sql.contains("[0, 0, 20, 0]]"), "20 żywności")
	assert_true(sql.contains("between 0 and %d" % (N - 1)), "siła obrony zna Gwardzistę")
	var power := str(Strength.unit_powers().slice(0, N))
	var garrison := str(Strength.unit_powers(BattleConfig.GARRISON_HP_PERCENT).slice(0, N))
	assert_true(sql.contains("UNIT_POWER = " + power) and sql.contains("array" + power), "siła jednostek")
	assert_true(sql.contains("GARRISON_UNIT_POWER = " + garrison) and sql.contains("array" + garrison), "siła w garnizonie")
	assert_eq(Strength.unit_powers()[U.GUARDSMAN], 27, "siła 27")
	assert_eq(Strength.unit_powers(BattleConfig.GARRISON_HP_PERCENT)[U.GUARDSMAN], 30, "siła w garnizonie 30")
	var speed := str(RecruitmentConfig.TRAINING_SPEED_PERCENT.slice(0, 25))
	assert_true(sql.contains("(array%s)[least(greatest(p_level, 1), %d)]" % [speed, 25]),
			"tempo szkolenia do poziomu 25")
	assert_true(sql.contains("[%d, 21, 1, {\"%d\": 1}], [%d, 21, 1, {\"%d\": 1}]]" % [K.ARMORER, G.CUIRASS, K.FORGE, G.PARTISAN]),
			"przepisy kirysu i partyzany na końcu")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 3}, {\"%d\": 2}]" % [G.LEATHER, G.IRON, G.IRON]), "wejścia kirysu i partyzany")
	assert_true(sql.contains("[%d, 21, 1, {\"%d\": 4}]]" % [K.FORGE, R.WOOD]), "drewno partyzany w zużyciu surowców")
	assert_true(sql.contains("GOODS_COUNT = %d" % GOODS_N), "liczba towarów")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38"), "starsze klienty z 22–38 towarami")
	assert_true(sql.contains("v_n constant integer := %d;" % GOODS_N), "bilans liczy wszystkie towary")
	assert_true(sql.contains("generate_series(0, %d)" % (GOODS_N - 1)), "zapas i plan wszystkich towarów")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
