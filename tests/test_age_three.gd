extends TestCase
## Szkielet epoki III (#104, ADR 0022): poziomy 11–15 narastająco (III.1–III.5), przejście II → III
## przy Dworze II.5 i technologii G6, krzywa kosztu i czasu do poziomu 15, premie 11–15, paleta AGE_III
## i Dwór z własnym rysunkiem na każdym poziomie epoki III. Liczby TYMCZASOWE (ADR 0022).

const HOUR := 3600 * 1000
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
## Technologie przejść I → II i II → III.
const ALL_KEYS: Array[String] = ["O1", "G1", "A7", "G6"]


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _rich_economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


func _manor_grid(level: int) -> BuildGrid:
	var grid := _grid()
	grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, level)
	return grid


func test_levels_11_to_15_are_age_three() -> bool:
	assert_true(Ages.COUNT >= 3, "epoka III jest w grze (IV od #607)")
	assert_eq(Ages.of_level(10), 1, "poziom 10: epoka II")
	assert_eq(Ages.of_level(11), 2, "poziom 11: epoka III")
	assert_eq(Ages.of_level(15), 2, "poziom 15: epoka III")
	assert_eq(Ages.of_level(16), 3, "poziom 16: już epoka IV (#607)")
	for local in range(1, Ages.LEVELS_PER_AGE + 1):
		var level := Ages.total_level(2, local)
		assert_eq(level, 10 + local, "III.%d = %d" % [local, 10 + local])
		assert_eq(Ages.local_level(level), local, "poziom %d w epoce III" % level)
	assert_true(Ages.is_age_step(11) and not Ages.is_age_step(10) and not Ages.is_age_step(12), "10 → 11 zmienia epokę")
	assert_eq(Ages.bonus_level(15), 15, "premie do poziomu 15")
	assert_eq(Ages.short_level(11), "III.1", "krótki poziom epoki III")
	assert_eq(Ages.level_status(11), "poziom 1/5, epoka III", "karta epoki III")
	assert_eq(Ages.level_status(15), "poziom 5/5, epoka III", "karta III.5")
	assert_eq(QueuePanel.level_text(11), "poz. II.5→III.1", "kolejka: wejście w epokę III")
	assert_eq(TechTree.age_label(2), "Epoka III", "napis epoki technologii")
	return true


func test_year_bar_for_age_three() -> bool:
	var years: Array[int] = [1230, 1270, 1310, 1350, 1400]
	for local in range(1, Ages.LEVELS_PER_AGE + 1):
		assert_eq(Ages.year(2, local), years[local - 1], "rok III.%d" % local)
	assert_eq(Ages.label_for_manor(11), "Epoka III · 1230 r.", "Dwór III.1 na pasku")
	assert_eq(Ages.label_for_manor(15), "Epoka III · 1400 r.", "Dwór III.5 na pasku")
	assert_true(PixelFont.text_width(Ages.label_for_manor(15)) <= PixelFont.text_width(Ages.label_for_manor(10)) + 6,
			"napis epoki III mieści się obok zegara jak epoki II")
	return true


## Napisy epoki III mieszczą się w 320 px (font 8 px) i w kolumnie poziomu kolejki.
func test_age_three_labels_fit_screen() -> bool:
	for level in range(11, 16):
		assert_true(PixelFont.text_width(Ages.level_status(level)) <= 160, "karta: %s" % Ages.level_status(level))
		assert_true(PixelFont.text_width(QueuePanel.level_text(level)) <= PixelFont.text_width("poz. II.5→II.5") + 8,
				"kolejka: %s" % QueuePanel.level_text(level))
	return true


func test_transition_needs_manor_10_and_g6() -> bool:
	assert_eq(Ages.transition_techs(1), ["G6"] as Array[String], "II → III wymaga tylko G6")
	assert_true(TechTree.is_key("G6") and TechTree.age("G6") == 1, "G6 to technologia kluczowa epoki II")
	assert_eq(BuildConfig.level_techs(K.MANOR, 11), ["G6"] as Array[String], "przebudowa Dworu na III.1 wymaga G6")
	assert_true(BuildConfig.level_techs(K.MANOR, 12).is_empty(), "dalsze poziomy już nie")
	assert_true(BuildConfig.level_techs(K.TOWER, 11).is_empty(), "inne budynki bez technologii przejścia")
	var no_g6 := _research(["O1", "G1", "A7"] as Array[String])
	assert_eq(Ages.transition_missing(10, no_g6), PackedStringArray(["G6 Zaprawa wapienna"]), "Dwór II.5 bez G6")
	assert_eq(Ages.transition_missing(9, _research(ALL_KEYS)), PackedStringArray(["Dwór poz. 5"]), "Dwór II.4 z G6")
	assert_true(Ages.can_advance(10, _research(ALL_KEYS)), "Dwór II.5 i G6: można przejść")
	assert_eq(Ages.transition_missing(15, _research(ALL_KEYS)), PackedStringArray(["A12 Proch strzelniczy"]),
			"z III dalej do IV przez A12 (#607)")
	var grid := _manor_grid(10)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, no_g6), BuildQueue.Result.NEEDS_TECH,
			"bez G6 przebudowa niedostępna")
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, _research(ALL_KEYS)), BuildQueue.Result.OK,
			"z G6 przebudowa na III.1")
	assert_eq(q.orders[0].level, 11, "zlecenie na poziom 11")
	q.update(T0 + 100 * HOUR, grid, _rich_economy(), _research(ALL_KEYS))
	assert_eq(grid.manor_level(), 11, "Dwór III.1")
	assert_eq(grid.age(), 2, "zamek w epoce III")
	var copy := _grid()
	copy.load_data(grid.save_data())
	assert_eq(copy.manor_level(), 11, "Dwór III.1 po odczycie")
	return true


## Budynek nie przerasta Dworu: do epoki III wchodzi dopiero po przebudowie Dworu.
func test_buildings_follow_manor_into_age_three() -> bool:
	assert_eq(BuildConfig.max_level(K.TOWER, 10), 10, "przy Dworze II.5 wieża najwyżej II.5")
	assert_eq(BuildConfig.max_level(K.TOWER, 11), 11, "przy Dworze III.1 wieża do III.1")
	assert_eq(BuildConfig.max_level(K.MANOR, 1), Ages.MAX_TOTAL_LEVEL, "Dwór do ostatniego poziomu gry")
	return true


func test_age_three_curve() -> bool:
	assert_eq(BuildConfig.COST_PERCENT.slice(10, 15), [3200, 4000, 5000, 6200, 7600], "koszt 11–15")
	assert_eq(BuildConfig.TIME_MULT.slice(10, 15), [550, 700, 880, 1100, 1350], "czas 11–15")
	assert_eq(BuildConfig.cost(K.TOWER, 11), [3840, 1280, 1280, 0] as Array[int], "wieża III.1: ×32")
	assert_eq(BuildConfig.time_ms(K.TOWER, 15), 60 * 1350 * 1000, "wieża III.5: ×1350")
	# umocnienia: mnożnik poziomu 10 (255) plus połowa przyrostu krzywej ponad poziom 10 (420)
	var forts: Array[int] = [320, 395, 485, 595, 720]
	for kind: int in BuildConfig.FORT_KINDS:
		assert_eq(BuildConfig.time_mult(kind, 10), 255, "umocnienie %d II.5" % kind)
		for i in forts.size():
			assert_eq(BuildConfig.time_mult(kind, 11 + i), forts[i], "umocnienie %d poziom %d" % [kind, 11 + i])
	var manor_cost: Array = [[3500, 2900, 2900, 0], [4300, 3600, 3600, 0], [5300, 4400, 4400, 0],
			[6500, 5400, 5400, 0], [8000, 6600, 6600, 0]]
	var manor_h: Array[int] = [48, 56, 64, 72, 84]
	for i in 5:
		assert_eq(BuildConfig.cost(K.MANOR, 11 + i), manor_cost[i] as Array[int], "Dwór III.%d" % (i + 1))
		assert_eq(BuildConfig.time_ms(K.MANOR, 11 + i), manor_h[i] * HOUR, "Dwór III.%d: %d h" % [i + 1, manor_h[i]])
	return true


## Przejście 10 → 11 nic nie skraca ani nie tanieje, dla każdego rodzaju i surowca.
func test_nothing_cheaper_or_shorter_on_10_to_11() -> bool:
	for kind in K.size():
		var a := BuildConfig.cost(kind, 10)
		var b := BuildConfig.cost(kind, 11)
		for res in a.size():
			assert_true(b[res] >= a[res], "rodzaj %d surowiec %d" % [kind, res])
		assert_true(BuildConfig.time_ms(kind, 11) >= BuildConfig.time_ms(kind, 10), "czas rodzaju %d" % kind)
		if BuildingTypes.has_levels(kind) and kind != K.MARKET:
			assert_true(BuildConfig.time_ms(kind, 11) > BuildConfig.time_ms(kind, 10) or BuildConfig.time_ms(kind, 10) == 0,
					"czas rodzaju %d rośnie" % kind)
	return true


## Premie poziomów 11–15 (ADR 0022): tabela z PR, każda ma 15 wartości i nic nie spada.
func test_age_three_bonus_tables() -> bool:
	var prod: Dictionary = EconomyConfig.BUILDING_PRODUCTION
	assert_eq((prod[K.LUMBER_HUT][1] as Array).slice(10, 15), [500, 570, 640, 720, 800], "Chata rębacza 11–15")
	assert_eq((prod[K.FARM][1] as Array).slice(10, 15), [500, 570, 640, 720, 800], "Pole 11–15")
	assert_eq((prod[K.FISHER][1] as Array).slice(10, 15), [350, 400, 450, 510, 570], "Rybak 11–15")
	assert_eq((prod[K.QUARRY][1] as Array).slice(10, 15), [350, 400, 450, 510, 570], "Kamieniołom 11–15")
	assert_eq(EconomyConfig.WAREHOUSE_CAPACITY.slice(10, 15), [7500, 9000, 11000, 13000, 15000], "Magazyn 11–15")
	assert_eq(GoodsConfig.LEVEL_PERCENT.slice(10, 15), [850, 950, 1050, 1150, 1250], "tempo wytwórców 11–15")
	assert_eq(BattleConfig.LEVEL_HP_PERCENT.slice(10, 15), [1260, 1430, 1610, 1800, 2000], "wytrzymałość 11–15")
	assert_eq(RecruitmentConfig.TRAINING_SLOTS.slice(10, 15), [12, 13, 14, 15, 16], "kolejka szkolenia 11–15")
	assert_eq(RecruitmentConfig.TRAINING_SPEED_PERCENT.slice(10, 15), [460, 520, 590, 660, 740], "tempo szkolenia 11–15")
	assert_eq(BattleConfig.MOAT_SPIKE_DAMAGE.slice(10, 15), [12, 13, 14, 15, 16], "kolce w fosie 11–15")
	assert_eq(BattleConfig.MOUND_RANGE_BONUS.slice(10, 15), [3, 3, 3, 4, 4], "zasięg z Kopca 11–15")
	assert_eq(EconomyConfig.MILL_FOOD_PERCENT.slice(5, 10), [24, 28, 32, 36, 40], "Młyn III.1–III.5")
	var tables: Array = [prod[K.LUMBER_HUT][1], prod[K.FARM][1], prod[K.FISHER][1], prod[K.QUARRY][1],
			EconomyConfig.WAREHOUSE_CAPACITY, GoodsConfig.LEVEL_PERCENT, BattleConfig.LEVEL_HP_PERCENT,
			RecruitmentConfig.TRAINING_SLOTS, RecruitmentConfig.TRAINING_SPEED_PERCENT,
			BattleConfig.MOAT_SPIKE_DAMAGE, BattleConfig.MOUND_RANGE_BONUS]
	for table: Array in tables:
		assert_eq(table.size(), Ages.MAX_TOTAL_LEVEL, "15 poziomów")
		for i in range(1, table.size()):
			assert_true(int(table[i]) >= int(table[i - 1]), "nic nie spada na poziomie %d" % (i + 1))
	for level in range(11, 16):
		assert_true(EconomyConfig.mill_food_percent(level) > EconomyConfig.mill_food_percent(level - 1),
				"Młyn rośnie na poziomie %d" % level)
	return true


## Limit armii: Dwór daje 10 za poziomy epoki I, 8 za epokę II i 6 za epokę III (najwyżej 120);
## garnizon i pułapki rosną dalej z poziomem Dworu (4 i 2 na poziom).
func test_age_three_army_garrison_and_traps() -> bool:
	assert_eq(RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE.slice(0, 3), [10, 8, 6] as Array[int], "miejsca za poziom w epokach I–III")
	assert_eq(RecruitmentConfig.manor_army(10), 90, "Dwór II.5: 90")
	assert_eq(RecruitmentConfig.manor_army(11), 96, "Dwór III.1: 90 + 6")
	assert_eq(RecruitmentConfig.manor_army(15), 120, "Dwór III.5: 120")
	assert_eq(RecruitmentConfig.manor_army(15), 120, "Dwór III.5: 120")
	assert_eq(Recruitment.army_limit(_manor_grid(15)), 120, "limit przy samym Dworze III.5")
	assert_eq(RecruitmentConfig.garrison_capacity(_manor_grid(15)), 60, "garnizon III.5")
	assert_eq(TrapConfig.limit(15), 30, "pułapki III.5")
	assert_eq(DefensePlan.radius_for(15, 0), DefensePlan.radius_for(5, 0), "strefa obrony jak przy Dworze 5 (ADR 0007)")
	return true


## Technologie epoki II zostają dostępne w epoce III; technologia z epoki wyższej niż zamek czeka.
func test_research_age_gating_generalizes() -> bool:
	var r := _research(["A1", "A4"] as Array[String])
	assert_eq(r.check("A5", 2), Research.Result.OK, "technologia epoki II w epoce III")
	assert_eq(r.check("A5", 0), Research.Result.WRONG_AGE, "w epoce I dalej zablokowana")
	assert_eq(TechTree.AGE_NUMERALS.size(), Ages.COUNT, "numer dla każdej epoki")
	for code in TechTree.codes():
		assert_true(TechTree.age(code) < Ages.COUNT, "%s w znanej epoce" % code)
	return true


func test_age_three_palette() -> bool:
	assert_eq(Palette.AGE_III.size(), 16, "16 kolorów epoki III")
	var unique := {}
	for col: Color in Palette.AGE_III:
		unique[col.to_rgba32()] = true
	assert_eq(unique.size(), 16, "kolory epoki III się nie powtarzają")
	for i in 4:
		assert_eq(Palette.AGE_III[i], Palette.GRASS[i], "trawa jak w I–II")
	assert_true(Palette.AGE_III.has(Palette.SHADOW), "cień jak w I–II")
	assert_eq(Palette.LIMESTONE.size(), 4, "wapień: 4 odcienie")
	assert_eq(Palette.ROOF_TILE_RED.size(), 3, "dachówka: 3 odcienie")
	for col: Color in Palette.LIMESTONE + Palette.ROOF_TILE_RED + [Palette.AGE_III_ACCENT]:
		assert_true(Palette.AGE_III.has(col), "rampa w palecie epoki III")
	assert_true(Palette.AGE_III_ACCENT != Palette.ACCENT and Palette.AGE_III_ACCENT != Palette.AGE_II_ACCENT,
			"własny akcent epoki III")
	return true


func _allowed_colors() -> Dictionary:
	var allowed := {}
	# Trofeum sezonu (#822) ma znak i cokół w kolorach lig
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN \
			+ Palette.LEAGUES + Palette.LEAGUE_SHADES:
		allowed[col.to_rgba32()] = true
	return allowed


## Dwór ma własny rysunek na każdym poziomie epoki III, z palet i powtarzalny.
func test_manor_age_three_art() -> bool:
	var allowed := _allowed_colors()
	var seen := {}
	for level in range(10, 16):
		var a := BuildingArt.make_image(K.MANOR, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.MANOR, level, BuildingTypes.State.INTACT)
		assert_eq(a.get_data(), b.get_data(), "Dwór poziom %d powtarzalny" % level)
		seen[a.get_data()] = true
		var has_tile := false
		var has_lime := false
		for y in a.get_height():
			for x in a.get_width():
				var c := a.get_pixel(x, y)
				if c.a == 0.0:
					continue
				assert_true(allowed.has(Color(c, 1.0).to_rgba32()), "Dwór %d: kolor z palet w (%d, %d)" % [level, x, y])
				has_tile = has_tile or Palette.ROOF_TILE_DARK.has(c)
				has_lime = has_lime or Palette.LIMESTONE_DARK.has(c)
		if level >= 11:
			assert_true(has_tile and has_lime, "Dwór %d z wapienia pod dachówką" % level)
	assert_eq(seen.size(), 6, "każdy poziom III ma inny rysunek niż poprzedni i niż II.5")
	assert_true(BuildingTextures.art_level(15, K.MANOR) == 15, "Dwór III.5 z własną teksturą w cache")
	var textures := BuildingTextures.new()
	var t1 := textures.draw_building(K.MANOR, 13)
	assert_true(textures.draw_building(K.MANOR, 13) == t1, "tekstura z cache, rysowana raz")
	assert_true(textures.flags(K.MANOR, 11).size() >= 1, "proporzec epoki III łopocze")
	return true


## Inne budynki na poziomach 11–15: rysunek epoki II z akcentem epoki III, z palet i powtarzalny. Kamienne
## budowle (mury, brama, baszta, donżon, wał, fosa) mają własny rysunek na każdym poziomie (#103,
## test_age_three_stone).
func test_other_buildings_age_three_art() -> bool:
	var allowed := _allowed_colors()
	for kind in BuildingTypes.count():
		# budynek epoki IV (Rusznikarnia, #620) nie stoi na poziomie 12
		if BuildConfig.start_level(kind) > 12:
			continue
		var a := BuildingArt.make_image(kind, 12, BuildingTypes.State.INTACT, 0b1010)
		var b := BuildingArt.make_image(kind, 12, BuildingTypes.State.INTACT, 0b1010)
		assert_eq(a.get_data(), b.get_data(), "rodzaj %d epoki III powtarzalny" % kind)
		var bad := 0
		for y in a.get_height():
			for x in a.get_width():
				var c := a.get_pixel(x, y)
				if c.a > 0.0 and not allowed.has(Color(c, 1.0).to_rgba32()):
					bad += 1
		assert_eq(bad, 0, "rodzaj %d epoki III z palet" % kind)
	assert_eq(BuildingTextures.art_level(12, K.BARRACKS), BuildingTextures.art_level(15, K.BARRACKS), "jeden rysunek epoki III")
	assert_true(BuildingTextures.art_level(12, K.BARRACKS) != BuildingTextures.art_level(8, K.BARRACKS), "inny niż epoki II")
	return true
