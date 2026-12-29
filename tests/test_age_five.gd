extends TestCase
## Szkielet epoki V (#956, ADR 0126): poziomy 21–25 narastająco (V.1–V.5), przejście IV → V przy Dworze IV.5
## i technologii O14 Szkoła włoska, krzywa kosztu i czasu do poziomu 25, premie 21–25, paleta AGE_V i Dwór
## z własnym rysunkiem na każdym poziomie epoki V. Liczby TYMCZASOWE (ADR 0126).

const HOUR := 3600 * 1000
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
## Technologie przejść I → II, II → III, III → IV i IV → V.
const ALL_KEYS: Array[String] = ["O1", "G1", "A7", "G6", "A12", "O14", "G33"]
const MIGRATION := "res://supabase/migrations/20270107100000_age_five_balance.sql"
## Najnowsze czasy Dworu w `private.build_time_ms` (ADR 0145, #1025).
const MANOR_TIME_MIGRATION := "res://supabase/migrations/20270123100000_slower_ages_numbers.sql"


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
		e.amounts[res] = 10000000
	return e


func _manor_grid(level: int) -> BuildGrid:
	var grid := _grid()
	grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, level)
	return grid


func test_levels_21_to_25_are_age_five() -> bool:
	assert_eq(Ages.of_level(20), 3, "poziom 20: epoka IV")
	assert_eq(Ages.of_level(21), 4, "poziom 21: epoka V")
	assert_eq(Ages.of_level(25), 4, "poziom 25: epoka V")
	for local in range(1, Ages.LEVELS_PER_AGE + 1):
		var level := Ages.total_level(4, local)
		assert_eq(level, 20 + local, "V.%d = %d" % [local, 20 + local])
		assert_eq(Ages.local_level(level), local, "poziom %d w epoce V" % level)
	assert_true(Ages.is_age_step(21) and not Ages.is_age_step(20) and not Ages.is_age_step(22), "20 → 21 zmienia epokę")
	assert_eq(Ages.bonus_level(25), 25, "premie do poziomu 25")
	assert_eq(Ages.age_end(21), 25, "Dwór epoki V stoi na 25 (ADR 0123)")
	assert_eq(Ages.short_level(21), "V.1", "krótki poziom epoki V")
	assert_eq(Ages.level_status(21), "poziom 1/5, epoka V", "karta epoki V")
	assert_eq(Ages.age_name(4), "Epoka V", "nazwa epoki")
	assert_eq(TechTree.AGE_NUMERALS[4], "V", "numer epoki")
	assert_eq(TechTree.age_label(4), "Epoka V", "napis epoki technologii")
	assert_eq(WikiText.age_tag(4), "E. V", "epoka w wiki")
	return true


## Rok na pasku to pierwszy rok epoki (ADR 0123): V.1 = 1580 (lata V.2–V.5 w ADR 0126).
func test_year_bar_for_age_five() -> bool:
	assert_eq(Ages.year(4), 1580, "rok epoki V")
	for age in range(1, Ages.COUNT):
		assert_true(Ages.year(age) > Ages.year(age - 1), "rok nie cofa się na przejściu epok")
	assert_eq(Ages.label_for_manor(25), "Epoka V · 1580 r.", "Dwór epoki V na pasku")
	assert_true(PixelFont.text_width(Ages.label_for_manor(25)) <= PixelFont.text_width(Ages.label_for_manor(20)) + 6,
			"napis epoki V mieści się obok zegara jak epoki IV")
	return true


## Napisy epoki V mieszczą się w 320 px (font 8 px) i w kolumnie poziomu kolejki.
func test_age_five_labels_fit_screen() -> bool:
	for level in range(21, 26):
		assert_true(PixelFont.text_width(Ages.level_status(level)) <= 160, "karta: %s" % Ages.level_status(level))
		assert_true(PixelFont.text_width(QueuePanel.level_text(level)) <= PixelFont.text_width("poz. III.5→III.5") + 8,
				"kolejka: %s" % QueuePanel.level_text(level))
	return true


## O14 Szkoła włoska: technologia kluczowa epoki IV, wymaga O11 i O13, warunek przejścia IV → V.
func test_o14_is_transition_tech() -> bool:
	assert_true(TechTree.has("O14"), "O14 w drzewku")
	assert_eq(TechTree.age("O14"), 3, "O14 z epoki IV")
	assert_true(TechTree.is_key("O14"), "O14 kluczowa (★)")
	assert_eq(TechTree.branch("O14"), TechTree.Branch.DEFENSE, "gałąź Obrona")
	assert_eq(TechTree.requires("O14"), ["O11", "O13"] as Array[String], "O14 wymaga O11 i O13")
	assert_eq(Ages.transition_techs(3), ["O14", "G33"] as Array[String], "IV → V: O14 i G33 (#1040)")
	assert_eq(TechTree.cost_factor("O14"), 1, "koszt i czas zwykłej technologii IV")
	# koszt i czas z miejsca w drzewku (ADR 0125): ★ z d = 3 w gałęzi Obrona
	assert_eq(ResearchConfig.tech_cost("O14"), [16200, 27000, 10800, 15] as Array[int], "koszt z drzewka, głównie kamień")
	assert_eq(ResearchConfig.tech_time_ms("O14"), 66960 * 1000, "czas z drzewka: 18,6 h")
	var r := _research(["A12", "O11", "O13"] as Array[String])
	assert_eq(r.check("O14", 3), Research.Result.OK, "O14 do zbadania w epoce IV")
	assert_eq(r.check("O14", 2), Research.Result.WRONG_AGE, "w epoce III zablokowana")
	assert_eq(_research(["A12", "O11"] as Array[String]).check("O14", 3), Research.Result.MISSING_REQUIREMENTS,
			"bez O13 zablokowana")
	return true


func test_transition_needs_manor_20_and_o14() -> bool:
	assert_eq(BuildConfig.level_techs(K.MANOR, 25), ["O14", "G33"] as Array[String], "przebudowa Dworu na V wymaga O14 i G33")
	var grid := _manor_grid(25)
	var copy := _grid()
	copy.load_data(grid.save_data())
	assert_eq(copy.manor_level(), 25, "Dwór epoki V po odczycie")
	assert_eq(copy.age(), 4, "epoka V po odczycie")
	return true


## Epoka V otwarta (#1082): Dwór IV.5 z O14 i G33 przebudowuje się na V, a bez G33 nie.
func test_age_five_open_for_manor() -> bool:
	assert_eq(Ages.OPEN_COUNT, 5, "otwarte epoki I–V")
	assert_true(Ages.can_advance(20, _research(ALL_KEYS)), "przejście IV → V")
	var no_g33: Array[String] = ["O1", "G1", "A7", "G6", "A12", "O14"]
	assert_true(not Ages.can_advance(20, _research(no_g33)), "bez G33 przejścia nie ma")
	var grid := _manor_grid(20)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, _research(no_g33)), BuildQueue.Result.NEEDS_TECH,
			"bez G33 zlecenie odrzucone")
	assert_true(q.upgrade_hint(grid, grid.manor_id(), _research(ALL_KEYS)).begins_with("Epoka V: "), "podpowiedź Dworu z kosztem")
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, _research(ALL_KEYS)), BuildQueue.Result.OK,
			"z O14 i G33 przebudowa na epokę V")
	assert_eq(q.order_for(grid.manor_id()).level, 25, "zlecenie na poziom 25")
	var main: GDScript = load("res://scripts/main.gd")
	assert_true(str(main.upgrade_info(K.MANOR, 20, 20, false)).begins_with("Przebuduj: "), "karta Dworu IV.5 z kosztem")
	assert_true(main.upgrade_needs_ok(K.MANOR, 20, 20, false, _research(ALL_KEYS)), "przycisk Przebuduj włączony")
	return true


## Budynek nie przerasta Dworu: do epoki V wchodzi dopiero po przebudowie Dworu, a donżon skacze na 21.
func test_buildings_follow_manor_into_age_five() -> bool:
	assert_eq(BuildConfig.max_level(K.TOWER, 20), 20, "przy Dworze IV.5 wieża najwyżej IV.5")
	assert_eq(BuildConfig.max_level(K.TOWER, 25), 25, "przy Dworze V wieża do V.5")
	assert_eq(BuildConfig.max_level(K.MANOR, 1), 25, "Dwór do V, epoka VI zamknięta")
	assert_eq(BuildConfig.next_level(K.MANOR, 20), 25, "Dwór IV.5 → V (ADR 0123)")
	assert_eq(BuildConfig.age_start_level(K.TOWER, 4), 21, "nowy budynek od epoki V na poziomie 21")
	assert_eq(BuildGrid.keep_level_for_age(4), 21, "donżon epoki V na poziomie 21 (ADR 0027)")
	var grid := _manor_grid(25)
	grid.place(grid.spot_near(grid.terrain.center(), K.KEEP, 30), K.KEEP, 1)
	grid.sync_keep_level()
	assert_eq(int(grid.levels[grid.keep_id()]), 21, "donżon zamku w epoce V na 21")
	return true


## Krzywa 21–25 (ADR 0126), TYMCZASOWA: koszt ok. +20% na poziom, czas w tym samym tempie co 16–20.
func test_age_five_curve() -> bool:
	assert_eq(BuildConfig.COST_PERCENT.slice(20, 25), [23800, 28600, 34300, 41200, 49400], "koszt 21–25")
	assert_eq(BuildConfig.TIME_MULT.slice(20, 25), [4200, 5050, 6050, 7250, 8700], "czas 21–25")
	var forts: Array[int] = []
	for level in range(21, 26):
		forts.append(BuildConfig.time_mult(K.RAMPART, level))
	assert_eq(forts, [2145, 2570, 3070, 3670, 4395], "umocnienia 21–25: 1795 + połowa przyrostu")
	# Dwór (ADR 0123): przebudowa na epokę V mieści się w grodzie z 5 Magazynami IV.5, czas 86 h (84 h + 2 h z ADR 0145)
	assert_eq(BuildConfig.cost(K.MANOR, 25), [148000, 122000, 122000, 0] as Array[int], "przebudowa Dworu na V")
	assert_eq(BuildConfig.time_ms(K.MANOR, 25), 86 * HOUR, "przebudowa Dworu na V: 86 h")
	for level in range(21, 25):
		assert_eq(BuildConfig.cost(K.MANOR, level), [0, 0, 0, 0] as Array[int], "Dwór %d w środku epoki za darmo" % level)
		assert_eq(BuildConfig.time_ms(K.MANOR, level), 0, "Dwór %d bez czasu" % level)
	assert_eq(BuildConfig.time_ms(K.TOWER, 25), 8700 * 60 * 1000, "Wieża V.5: 145 h")
	return true


## Przejście 20 → 21 nic nie skraca ani nie tanieje, dla każdego rodzaju i surowca; krzywych do końca pilnuje test_age_six.
func test_nothing_cheaper_or_shorter_on_20_to_21() -> bool:
	for kind in K.size():
		# Dwór ma jeden poziom na epokę (ADR 0123): jego przebudowy porównuje test_age_balance
		if kind == K.MANOR:
			continue
		var a := BuildConfig.cost(kind, 20)
		var b := BuildConfig.cost(kind, 21)
		for res in a.size():
			assert_true(b[res] >= a[res], "rodzaj %d surowiec %d" % [kind, res])
		assert_true(BuildConfig.time_ms(kind, 21) >= BuildConfig.time_ms(kind, 20), "czas rodzaju %d" % kind)
	var manor_iv := BuildConfig.cost(K.MANOR, 20)
	var manor_v := BuildConfig.cost(K.MANOR, 25)
	for res in manor_iv.size():
		assert_true(manor_v[res] >= manor_iv[res], "przebudowa na V nie tańsza niż na IV, surowiec %d" % res)
	assert_true(BuildConfig.time_ms(K.MANOR, 25) > BuildConfig.time_ms(K.MANOR, 20), "przebudowa na V dłuższa niż na IV")
	return true


## Koszt każdego poziomu 21–25 mieści się w grodzie z jednym Magazynem tego poziomu, a przebudowa Dworu na V
## w grodzie z 5 Magazynami IV.5 (ADR 0060, ADR 0123).
func test_age_five_costs_fit_storage() -> bool:
	for kind in K.size():
		if kind == K.MANOR:
			continue
		for level in range(21, 26):
			var room: int = EconomyConfig.CAPACITY[EconomyConfig.Res.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
			var c := BuildConfig.cost(kind, level)
			for res in c.size():
				if EconomyConfig.is_capped(res):
					assert_true(c[res] <= room, "rodzaj %d poziom %d surowiec %d: %d > %d" % [kind, level, res, c[res], room])
	var manor_room: int = EconomyConfig.CAPACITY[EconomyConfig.Res.WOOD] + 5 * EconomyConfig.WAREHOUSE_CAPACITY[19]
	for amount: int in BuildConfig.cost(K.MANOR, 25):
		assert_true(amount <= manor_room, "przebudowa Dworu na V: %d <= %d" % [amount, manor_room])
	return true


## Premie poziomów 21–25 rosną w tempie 16–20 (ADR 0126): rozmiaru tabel i braku spadków pilnuje test_age_six.
func test_age_five_bonus_tables() -> bool:
	var prod: Dictionary = EconomyConfig.BUILDING_PRODUCTION
	assert_eq((prod[K.LUMBER_HUT][1] as Array).slice(20, 25), [1260, 1368, 1476, 1593, 1710], "Chata rębacza 21–25 (−10%, ADR 0145)")
	assert_eq((prod[K.FISHER][1] as Array).slice(20, 25), [909, 990, 1071, 1161, 1251], "Rybak 21–25 (−10%, ADR 0145)")
	assert_eq(EconomyConfig.WAREHOUSE_CAPACITY.slice(20, 25), [35000, 42500, 51000, 61500, 74000], "Magazyn 21–25")
	assert_eq(GoodsConfig.LEVEL_PERCENT.slice(20, 25), [1850, 1950, 2050, 2150, 2250], "tempo wytwórców 21–25")
	assert_eq(BattleConfig.LEVEL_HP_PERCENT.slice(20, 25), [3410, 3680, 3960, 4250, 4550], "wytrzymałość 21–25")
	assert_eq(RecruitmentConfig.TRAINING_SLOTS.slice(20, 25), [22, 23, 24, 25, 26], "kolejka szkolenia 21–25")
	assert_eq(RecruitmentConfig.TRAINING_SPEED_PERCENT.slice(20, 25), [1310, 1420, 1540, 1660, 1790], "tempo szkolenia 21–25")
	assert_eq(BattleConfig.MOAT_SPIKE_DAMAGE.slice(20, 25), [22, 23, 24, 25, 26], "kolce w fosie 21–25")
	assert_eq(BattleConfig.MOUND_RANGE_BONUS.slice(20, 25), [5, 5, 5, 6, 6], "zasięg z Kopca 21–25")
	assert_eq(EconomyConfig.MILL_FOOD_PERCENT.slice(15, 20), [64, 68, 72, 76, 80], "Młyn V.1–V.5")
	return true


func test_age_five_army_research_and_doctrines() -> bool:
	assert_eq(RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE.slice(0, 5), [10, 8, 6, 5, 4] as Array[int], "miejsca za poziom w epoce")
	assert_eq(RecruitmentConfig.manor_army(20), 145, "Dwór IV.5: 145")
	assert_eq(RecruitmentConfig.manor_army(25), 165, "Dwór V: 145 + 4 × 5")
	assert_eq(ResearchConfig.BASE_COST[4], [25600, 19200, 12800, 0], "badania epoki V: 25600/19200/12800 (×4)")
	assert_eq(ResearchConfig.BASE_TIME_S[4], 5 * 3600, "badania epoki V: 5 h")
	assert_eq(TechTree.DOCTRINE_MAX_LEVEL.slice(0, 5), [3, 5, 5, 5, 5] as Array[int], "doktryny w epokach I–V")
	assert_eq(TechTree.max_level("A1", 4), 5, "doktryny w epoce V do poziomu 5")
	return true


## Serwer (migracja *_age_five_balance.sql) liczy epokę V i przejście tymi samymi liczbami co gra.
func test_server_transition_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# w tej migracji przejście IV → V to sama O14; G33 Bankowość (#1040) doszła w `*_exchange.sql` (test_exchange)
	assert_true(sql.contains("TRANSITION_TECHS IV → V = [\"%s\"]" % Ages.transition_techs(3)[0]), "przejście w komentarzu")
	assert_true(sql.contains("when m.level >= 21 and m.has_done and (p_castle -> 'research' -> 'done') @> '[\"O1\", \"G1\", \"A7\", \"G6\", \"A12\", \"O14\"]'::jsonb\n      then 4::smallint"),
			"epoka V w castle_age")
	assert_true(sql.contains("if v_manor >= %d and not" % Ages.total_level(4, 1)), "przejście w castle_buildings_problem")
	assert_true(sql.contains("@> '[\"O14\"]'::jsonb"), "O14 w castle_buildings_problem")
	assert_true(sql.contains("v_keep bigint := (array[1, 6, 11, 16, 21])"), "donżon do 21")
	assert_true(sql.contains("b.kind = 21 and b.level not in (1, 6, 11, 16, 21)"), "donżon na pierwszym poziomie epoki")
	assert_true(sql.contains("b.level < 0 or b.level > %d" % Ages.total_level(4, 5)), "najwyższy poziom budynku")
	assert_true(sql.contains("ARMY_PER_MANOR_LEVEL_BY_AGE = %s" % str(RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE.slice(0, 5))),
			"limit armii w komentarzu")
	assert_true(sql.contains("+ %d * least(greatest(b.level - 20, 0), 5)" % RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE[4]),
			"limit armii epoki V w funkcji")
	assert_true(sql.contains("BASE_TIME_S = %s" % str(ResearchConfig.BASE_TIME_S.slice(0, 5))), "czasy badań w komentarzu")
	assert_true(sql.contains("create or replace function private.research_tech()") and sql.contains("\"O14\": ["),
			"O14 w tabeli kosztu i czasu badań (ADR 0125)")
	assert_true(sql.contains("when p_age >= 4 then array%s" % str(ResearchConfig.BASE_COST[4])), "koszt badań epoki V")
	assert_true(sql.contains("DOCTRINE_MAX_LEVEL = %s" % str(TechTree.DOCTRINE_MAX_LEVEL.slice(0, 5)))
			and sql.contains("(array%s)[least(greatest(coalesce(p_age, 0), 0), 4) + 1]" % str(TechTree.DOCTRINE_MAX_LEVEL.slice(0, 5))),
			"doktryny w epoce V")
	assert_true(sql.contains("\"O14\": [3, [\"O11\", \"O13\"]]"), "O14 w drzewku serwera")
	return true


## Ta migracja zna poziomy do 25: 25 pierwszych wartości każdej tablicy gry (całe tablice do 30 pilnuje test_age_six).
func test_server_tables_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("COST_PERCENT = %s" % str(BuildConfig.COST_PERCENT.slice(0, 25)))
			and sql.contains("(array%s)[v_lv]" % str(BuildConfig.COST_PERCENT.slice(0, 25))), "koszt")
	assert_true(sql.contains("TIME_MULT = %s" % str(BuildConfig.TIME_MULT.slice(0, 25))), "czas")
	assert_true(sql.contains("then 1795 + ((array%s)[p_level] - 3500) * 50 / 100" % str(BuildConfig.TIME_MULT.slice(0, 25))),
			"umocnienia epoki V")
	var manor_ms: Array[int] = []
	for level in range(1, 26):
		@warning_ignore("integer_division")
		manor_ms.append(BuildConfig.time_ms(K.MANOR, level) / 1000)
	assert_true(FileAccess.get_file_as_string(MANOR_TIME_MIGRATION).contains(
			"when p_kind = 5 then (array%s)[p_level]" % str(manor_ms)), "czas Dworu")
	assert_true(sql.contains("MANOR_COST = %s" % str(BuildConfig.MANOR_COST.slice(0, 25))), "koszt Dworu w komentarzu")
	assert_true(sql.contains("(array%s)[b.level]" % str(EconomyConfig.WAREHOUSE_CAPACITY.slice(0, 25))), "Magazyn")
	assert_true(sql.contains("(array%s)[least(m.level - 5, 20)]" % str(EconomyConfig.MILL_FOOD_PERCENT.slice(0, 20))), "Młyn")
	assert_true(sql.contains("(array%s)[least(greatest(p_level, 1), 25)]" % str(RecruitmentConfig.TRAINING_SPEED_PERCENT.slice(0, 25))),
			"tempo szkolenia")
	assert_true(sql.contains("(array%s)[least(b.lvl, 25)]" % str(GoodsConfig.LEVEL_PERCENT.slice(0, 25))), "tempo wytwórców")
	return true


func test_age_five_palette() -> bool:
	assert_eq(Palette.AGE_V.size(), 16, "16 kolorów epoki V")
	var unique := {}
	for col: Color in Palette.AGE_V:
		unique[col.to_rgba32()] = true
	assert_eq(unique.size(), 16, "kolory epoki V się nie powtarzają")
	for i in 4:
		assert_eq(Palette.AGE_V[i], Palette.GRASS[i], "trawa jak w I–IV")
	for i in 3:
		assert_eq(Palette.AGE_V[4 + i], Palette.WOOD[i], "ciemne brązy jak w I–IV")
	assert_true(Palette.AGE_V.has(Palette.SHADOW), "cień jak w I–IV")
	assert_eq(Palette.TURF.size(), 2, "darń: 2 odcienie")
	assert_eq(Palette.BRICK_RED.size(), 3, "cegła kurtyn: 3 odcienie")
	assert_eq(Palette.SANDSTONE.size(), 2, "piaskowiec: 2 odcienie")
	for col: Color in Palette.TURF + Palette.BRICK_RED + Palette.SANDSTONE + [Palette.AGE_V_ACCENT]:
		assert_true(Palette.AGE_V.has(col), "rampa w palecie epoki V")
	for i in 4:
		assert_true(Palette.AGE_V_ACCENT != Palette.FLAG_ACCENTS[i], "własny akcent epoki V, inny niż epoki %d" % (i + 1))
	assert_eq(BuildingArt.age_stone(4), Palette.SANDSTONE_DARK, "kamień budowli epoki V: piaskowiec")
	assert_eq(BuildingArt.age_flag(4), Palette.AGE_V_ACCENT, "proporzec budowli epoki V")
	assert_eq(PixelUi.frame_ramp(4)[0], Palette.BRICK_RED[0], "ramki UI epoki V z cegły")
	for ramp: Array in [Palette.SANDSTONE_DARK, Palette.BRICK_CURTAIN, Palette.TURF_DARK]:
		for col: Color in ramp:
			assert_true(Palette.BUILDING_AGES.has(col), "rampa budowli epoki V w BUILDING_AGES")
	return true


func _allowed_colors() -> Dictionary:
	var allowed := {}
	# Trofeum sezonu (#822) ma znak i cokół w kolorach lig
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.AGE_IV + Palette.AGE_V + Palette.BUILDING \
			+ Palette.BUILDING_AGES + Palette.TERRAIN + Palette.LEAGUES + Palette.LEAGUE_SHADES:
		allowed[col.to_rgba32()] = true
	return allowed


## Dwór ma własny rysunek na każdym poziomie epoki V, z palet i powtarzalny.
func test_manor_age_five_art() -> bool:
	var allowed := _allowed_colors()
	var seen := {}
	for level in range(20, 26):
		var a := BuildingArt.make_image(K.MANOR, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.MANOR, level, BuildingTypes.State.INTACT)
		assert_eq(a.get_data(), b.get_data(), "Dwór poziom %d powtarzalny" % level)
		seen[a.get_data()] = true
		var has_brick := false
		var has_sand := false
		for y in a.get_height():
			for x in a.get_width():
				var c := a.get_pixel(x, y)
				if c.a == 0.0:
					continue
				assert_true(allowed.has(Color(c, 1.0).to_rgba32()), "Dwór %d: kolor z palet w (%d, %d)" % [level, x, y])
				has_brick = has_brick or Palette.BRICK_CURTAIN.has(c)
				has_sand = has_sand or Palette.SANDSTONE_DARK.has(c)
		if level >= 21:
			assert_true(has_brick and has_sand, "Dwór %d z ceglaną kurtyną i piaskowcowymi narożnikami" % level)
	assert_eq(seen.size(), 6, "każdy poziom V ma inny rysunek niż poprzedni i niż IV.5")
	assert_eq(BuildingTextures.art_level(25, K.MANOR), 25, "Dwór V z własną teksturą w cache")
	var textures := BuildingTextures.new()
	var t1 := textures.draw_building(K.MANOR, 25)
	assert_true(textures.draw_building(K.MANOR, 25) == t1, "tekstura z cache, rysowana raz")
	assert_eq([textures.flags(K.MANOR, 23).size(), textures.flags(K.MANOR, 24).size(), textures.flags(K.MANOR, 25).size()],
			[1, 2, 2], "od V.4 łopoczą dwa proporce epoki V")
	return true


## Inne budynki na poziomach 21–25 wyglądają jak na IV.5 i mają w cache tę samą teksturę (ADR 0126).
func test_other_buildings_look_like_iv_5() -> bool:
	for kind in BuildingTypes.count():
		# Dwór V, Kurtyna ziemna (mur od poziomu 21, #958, test_earth_curtain) i Odlewnia dział (#960, test_foundry)
		# mają własny rysunek epoki V, a Śluza (#1273) i Barbakan (#615) na każdym poziomie (test_sluice, test_barbican)
		if kind == K.MANOR or kind == K.SLUICE or kind == K.BARBICAN or kind == K.TROPHY or AgeVBuildingArt.draws_wall(kind, 21) or AgeVBuildingArt.draws(kind, 21) or AgeViBuildingArt.KINDS.has(kind):
			continue
		var iv := BuildingArt.make_image(kind, 20, BuildingTypes.State.INTACT, 0b1010)
		for level in range(21, 26):
			var v := BuildingArt.make_image(kind, level, BuildingTypes.State.INTACT, 0b1010)
			assert_eq(v.get_data(), iv.get_data(), "rodzaj %d poziom %d jak IV.5" % [kind, level])
			assert_eq(BuildingTextures.art_level(level, kind), BuildingTextures.art_level(20, kind),
					"rodzaj %d poziom %d: tekstura IV.5" % [kind, level])
	return true


## Gracz w epoce V ma boty swojej epoki (#966) i fale epoki V; gracz epoki IV nie widzi botów epoki V (ADR 0052).
func test_bots_and_waves_for_age_five_player() -> bool:
	assert_true(BotRoster.AGES >= 5, "boty także na epokę V")
	assert_eq(BotRoster.last_visible(BotRoster.COUNT, 4), BotRoster.first_of_age(5) - 1, "gracz V widzi boty do epoki V")
	assert_eq(BotRoster.age_of(BotRoster.last_visible(BotRoster.COUNT, 4)), 4, "ostatni bot z epoki V")
	assert_eq(BotRoster.age_of(BotRoster.last_visible(BotRoster.COUNT, 3)), 3, "gracz IV: ostatni bot z epoki IV")
	assert_true(BotRoster.waits_for_age(BotRoster.first_of_age(4), 3), "gracz IV czeka na epokę V")
	assert_true(BotRoster.waits_for_age(BotRoster.first_of_age(5), 4), "gracz V czeka na epokę VI")
	assert_true(not BotRoster.waits_for_age(BotRoster.COUNT, 5), "kampania nie czeka na epokę")
	assert_eq(PveWaves.enemy_age(PveWaves.MAX_WAVE), Ages.OPEN_COUNT - 1, "pułap fal w ostatniej otwartej epoce")
	return true


## Ten sam seed i ta sama zabudowa dają ten sam zamek w epoce V (asynchroniczne PvP).
func test_age_five_castle_is_deterministic() -> bool:
	var a := _manor_grid(25)
	var b := _manor_grid(25)
	assert_eq(a.save_data(), b.save_data(), "ten sam zapis")
	assert_eq(a.age(), 4, "Dwór V: epoka V")
	var tex_a := BuildingArt.make_image(K.MANOR, 25, BuildingTypes.State.INTACT)
	var tex_b := BuildingArt.make_image(K.MANOR, 25, BuildingTypes.State.INTACT)
	assert_eq(tex_a.get_data(), tex_b.get_data(), "ten sam rysunek Dworu V")
	return true
