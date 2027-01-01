extends TestCase
## Szkielet epoki IV (#607, ADR 0060): poziomy 16–20 narastająco (IV.1–IV.5), przejście III → IV
## przy Dworze III.5 i technologii A12 Proch strzelniczy, krzywa kosztu i czasu do poziomu 20, premie 16–20,
## paleta AGE_IV i Dwór z własnym rysunkiem na każdym poziomie epoki IV. Liczby TYMCZASOWE (ADR 0060).

const HOUR := 3600 * 1000
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
## Technologie przejść I → II, II → III i III → IV.
const ALL_KEYS: Array[String] = ["O1", "G1", "A7", "G6", "A12", "G32"]
const MIGRATION := "res://supabase/migrations/20261202190000_age_four_balance.sql"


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
		e.amounts[res] = 1000000
	return e


func _manor_grid(level: int) -> BuildGrid:
	var grid := _grid()
	grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, level)
	return grid


func test_levels_16_to_20_are_age_four() -> bool:
	assert_eq(Ages.of_level(15), 2, "poziom 15: epoka III")
	assert_eq(Ages.of_level(16), 3, "poziom 16: epoka IV")
	assert_eq(Ages.of_level(20), 3, "poziom 20: epoka IV")

	for local in range(1, Ages.LEVELS_PER_AGE + 1):
		var level := Ages.total_level(3, local)
		assert_eq(level, 15 + local, "IV.%d = %d" % [local, 15 + local])
		assert_eq(Ages.local_level(level), local, "poziom %d w epoce IV" % level)
	assert_true(Ages.is_age_step(16) and not Ages.is_age_step(15) and not Ages.is_age_step(17), "15 → 16 zmienia epokę")
	assert_eq(Ages.bonus_level(20), 20, "premie do poziomu 20")

	assert_eq(Ages.short_level(16), "IV.1", "krótki poziom epoki IV")
	assert_eq(Ages.level_status(16), "poziom 1/5, epoka IV", "karta epoki IV")
	assert_eq(Ages.age_name(3), "Epoka IV", "nazwa epoki")
	assert_eq(TechTree.AGE_NUMERALS[3], "IV", "numer epoki")
	return true


func test_year_bar_for_age_four() -> bool:
	assert_eq(Ages.year(3), 1430, "rok epoki IV")
	for age in range(1, Ages.COUNT):
		assert_true(Ages.year(age) > Ages.year(age - 1), "rok nie cofa się na przejściu epok")
	assert_eq(Ages.label_for_manor(20), "Epoka IV · 1430 r.", "Dwór epoki IV na pasku")
	assert_true(PixelFont.text_width(Ages.label_for_manor(20)) <= PixelFont.text_width(Ages.label_for_manor(15)) + 6,
			"napis epoki IV mieści się obok zegara jak epoki III")
	return true


## Napisy epoki IV mieszczą się w 320 px (font 8 px) i w kolumnie poziomu kolejki.
func test_age_four_labels_fit_screen() -> bool:
	for level in range(16, 21):
		assert_true(PixelFont.text_width(Ages.level_status(level)) <= 160, "karta: %s" % Ages.level_status(level))
		assert_true(PixelFont.text_width(QueuePanel.level_text(level)) <= PixelFont.text_width("poz. III.5→III.5") + 8,
				"kolejka: %s" % QueuePanel.level_text(level))
	return true


## A12 Proch strzelniczy: technologia kluczowa epoki III, wymaga A9, warunek przejścia III → IV.
func test_a12_is_transition_tech() -> bool:
	assert_true(TechTree.has("A12"), "A12 w drzewku")
	assert_eq(TechTree.age("A12"), 2, "A12 z epoki III")
	assert_true(TechTree.is_key("A12"), "A12 kluczowa (★)")
	assert_eq(TechTree.requires("A12"), ["A9"] as Array[String], "A12 wymaga A9")
	assert_eq(Ages.transition_techs(2), ["A12", "G32"] as Array[String], "III → IV: A12 i G32 (#1039)")
	assert_eq(Ages.transition_techs(3), ["O14", "G33"] as Array[String], "z IV dalej przez O14 (#956) i G33 (#1040)")
	var r := _research(["A1", "A6", "A9"] as Array[String])
	assert_eq(r.check("A12", 2), Research.Result.OK, "A12 do zbadania w epoce III")
	assert_eq(r.check("A12", 1), Research.Result.WRONG_AGE, "w epoce II zablokowana")
	return true


func test_transition_needs_manor_15_and_a12() -> bool:
	var no_a12 := _research(["O1", "G1", "A7", "G6"] as Array[String])
	assert_eq(Ages.transition_missing(15, no_a12), PackedStringArray(["A12 Proch strzelniczy", "G32 Mennica"]),
			"Dwór III.5 bez A12 i G32")
	assert_true(Ages.can_advance(15, _research(ALL_KEYS)), "Dwór III.5, A12 i G32: można przejść")
	assert_eq(BuildConfig.level_techs(K.MANOR, 25), ["O14", "G33"] as Array[String], "IV → V wymaga O14 (#956) i G33 (#1040)")
	var grid := _manor_grid(15)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, no_a12), BuildQueue.Result.NEEDS_TECH,
			"bez A12 przebudowa niedostępna")
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, _research(ALL_KEYS)), BuildQueue.Result.OK,
			"z A12 przebudowa na epokę IV")
	assert_eq(q.orders[0].level, 20, "zlecenie od razu na koniec epoki IV (ADR 0123)")
	q.update(T0 + 100 * HOUR, grid, _rich_economy(), _research(ALL_KEYS))
	assert_eq(grid.manor_level(), 20, "Dwór epoki IV")
	assert_eq(grid.age(), 3, "zamek w epoce IV")
	var copy := _grid()
	copy.load_data(grid.save_data())
	assert_eq(copy.manor_level(), 20, "Dwór epoki IV po odczycie")
	assert_eq(copy.age(), 3, "epoka IV po odczycie")
	return true


## Budynek nie przerasta Dworu: do epoki IV wchodzi dopiero po przebudowie Dworu, a donżon skacze na 16.
func test_buildings_follow_manor_into_age_four() -> bool:
	assert_eq(BuildConfig.max_level(K.TOWER, 15), 15, "przy Dworze III.5 wieża najwyżej III.5")
	assert_eq(BuildConfig.max_level(K.TOWER, 16), 16, "przy Dworze IV.1 wieża do IV.1")

	assert_eq(BuildGrid.keep_level_for_age(3), 16, "donżon epoki IV na poziomie 16 (ADR 0027)")
	return true


## Krzywa 16–20 (ADR 0060), TYMCZASOWA.
func test_age_four_curve() -> bool:
	assert_eq(BuildConfig.COST_PERCENT.slice(15, 20), [9300, 11300, 13700, 16500, 19800], "koszt 16–20")
	assert_eq(BuildConfig.TIME_MULT.slice(15, 20), [1650, 2000, 2400, 2900, 3500], "czas 16–20")
	var forts: Array[int] = []
	for level in range(16, 21):
		forts.append(BuildConfig.time_mult(K.RAMPART, level))
	assert_eq(forts, [870, 1045, 1245, 1495, 1795], "umocnienia 16–20: 720 + połowa przyrostu")
	# Dwór (ADR 0123): przebudowa na epokę IV to suma dawnych poziomów 16–20, czas 50 h (#947, ADR 0145)
	assert_eq(BuildConfig.cost(K.MANOR, 20), [75500, 62200, 62200, 60] as Array[int], "przebudowa Dworu na IV")
	assert_eq(BuildConfig.time_ms(K.MANOR, 20), 50 * HOUR, "przebudowa Dworu na IV: 50 h")
	assert_eq(BuildConfig.time_ms(K.TOWER, 20), 3500 * 60 * 1000, "Wieża IV.5: 58 h")
	return true


## Przejście 15 → 16 nic nie skraca ani nie tanieje, dla każdego rodzaju i surowca.
func test_nothing_cheaper_or_shorter_on_15_to_16() -> bool:
	for kind in K.size():
		# Dwór ma jeden poziom na epokę (ADR 0123): jego przebudowy porównuje test_age_balance
		# budynek złota (#1036) kończy się na poziomie 15 (3 poziomy na epokę), więc poziomu 16 nie ma
		if kind == K.MANOR or BuildConfig.is_gold_building(kind):
			continue
		var a := BuildConfig.cost(kind, 15)
		var b := BuildConfig.cost(kind, 16)
		for res in a.size():
			assert_true(b[res] >= a[res], "rodzaj %d surowiec %d" % [kind, res])
		assert_true(BuildConfig.time_ms(kind, 16) >= BuildConfig.time_ms(kind, 15), "czas rodzaju %d" % kind)
	return true


## Premie poziomów 16–20 rosną w tempie 11–15 (ADR 0060): każda tabela ma 20 wartości i nic nie spada.
func test_age_four_bonus_tables() -> bool:
	var prod: Dictionary = EconomyConfig.BUILDING_PRODUCTION
	assert_eq((prod[K.LUMBER_HUT][1] as Array).slice(15, 20), [801, 882, 972, 1062, 1161], "Chata rębacza 16–20 (−10%, ADR 0145)")
	assert_eq((prod[K.FISHER][1] as Array).slice(15, 20), [567, 630, 693, 765, 837], "Rybak 16–20 (−10%, ADR 0145)")
	assert_eq(EconomyConfig.WAREHOUSE_CAPACITY.slice(15, 20), [17500, 20000, 23000, 26000, 29500], "Magazyn 16–20")
	assert_eq(GoodsConfig.LEVEL_PERCENT.slice(15, 20), [1350, 1450, 1550, 1650, 1750], "tempo wytwórców 16–20")
	assert_eq(BattleConfig.LEVEL_HP_PERCENT.slice(15, 20), [2210, 2430, 2660, 2900, 3150], "wytrzymałość 16–20")
	assert_eq(RecruitmentConfig.TRAINING_SLOTS.slice(15, 20), [17, 18, 19, 20, 21], "kolejka szkolenia 16–20")
	assert_eq(RecruitmentConfig.TRAINING_SPEED_PERCENT.slice(15, 20), [820, 910, 1000, 1100, 1200], "tempo szkolenia 16–20")
	assert_eq(BattleConfig.MOAT_SPIKE_DAMAGE.slice(15, 20), [17, 18, 19, 20, 21], "kolce w fosie 16–20")
	assert_eq(BattleConfig.MOUND_RANGE_BONUS.slice(15, 20), [4, 4, 4, 5, 5], "zasięg z Kopca 16–20")
	assert_eq(EconomyConfig.MILL_FOOD_PERCENT.slice(10, 15), [44, 48, 52, 56, 60], "Młyn IV.1–IV.5")
	var tables: Array = [prod[K.LUMBER_HUT][1], prod[K.FARM][1], prod[K.FISHER][1], prod[K.QUARRY][1],
			EconomyConfig.WAREHOUSE_CAPACITY, GoodsConfig.LEVEL_PERCENT, BattleConfig.LEVEL_HP_PERCENT,
			RecruitmentConfig.TRAINING_SLOTS, RecruitmentConfig.TRAINING_SPEED_PERCENT, BattleConfig.MOAT_SPIKE_DAMAGE,
			BattleConfig.MOUND_RANGE_BONUS]
	for t: Array in tables:
		assert_eq(t.size(), Ages.MAX_TOTAL_LEVEL, "tabela na każdy poziom")
		for i in range(15, t.size()):
			assert_true(int(t[i]) >= int(t[i - 1]), "nic nie spada na poziomie %d" % (i + 1))
	return true


func test_age_four_army_research_and_doctrines() -> bool:
	assert_eq(RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE.slice(0, 4), [10, 8, 6, 5], "miejsca za poziom w epokach I–IV")
	assert_eq(RecruitmentConfig.manor_army(16), 125, "Dwór IV.1: 120 + 5")
	assert_eq(RecruitmentConfig.manor_army(20), 145, "Dwór IV.5: 120 + 25")

	assert_eq(ResearchConfig.BASE_COST[3], [6400, 4800, 3200, 0], "badania epoki IV: 6400/4800/3200")
	assert_eq(ResearchConfig.BASE_TIME_S[3], 4 * 3600, "badania epoki IV: 4 h")
	assert_eq(TechTree.DOCTRINE_MAX_LEVEL.slice(0, 4), [3, 5, 5, 5], "doktryny epok I–IV")
	assert_eq(TechTree.max_level("A1", 3), 5, "doktryny w epoce IV do poziomu 5")
	return true


## Serwer (migracja *_age_four_balance.sql) liczy epokę IV i przejście tymi samymi liczbami co gra.
func test_server_transition_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# w tej migracji przejście III → IV to sama A12; G32 Mennica (#1039) doszła w `*_mint.sql` (test_mint)
	assert_true(sql.contains("TRANSITION_TECHS III → IV = [\"%s\"]" % Ages.transition_techs(2)[0]),
			"przejście w komentarzu")
	assert_true(sql.contains("when m.level >= 16 and m.has_done and (p_castle -> 'research' -> 'done') @> '[\"O1\", \"G1\", \"A7\", \"G6\", \"A12\"]'::jsonb\n      then 3::smallint"),
			"epoka IV w castle_age")
	assert_true(sql.contains("if v_manor >= %d and not" % Ages.total_level(3, 1)), "przejście w castle_buildings_problem")
	assert_true(sql.contains("v_keep bigint := (array[1, 6, 11, 16])"), "donżon do 16")
	assert_true(sql.contains("ARMY_PER_MANOR_LEVEL_BY_AGE = %s" % str(RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE.slice(0, 4))),
			"limit armii w komentarzu")
	assert_true(sql.contains("+ %d * least(greatest(b.level - 15, 0), 5)" % RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE[3]),
			"limit armii epoki IV w funkcji")
	assert_true(sql.contains("BASE_TIME_S = %s" % str(ResearchConfig.BASE_TIME_S.slice(0, 4))), "czasy badań w komentarzu")
	return true


func test_age_four_palette() -> bool:
	assert_eq(Palette.AGE_IV.size(), 16, "16 kolorów epoki IV")
	var unique := {}
	for col: Color in Palette.AGE_IV:
		unique[col.to_rgba32()] = true
	assert_eq(unique.size(), 16, "kolory epoki IV się nie powtarzają")
	for i in 4:
		assert_eq(Palette.AGE_IV[i], Palette.GRASS[i], "trawa jak w I–III")
	assert_true(Palette.AGE_IV.has(Palette.SHADOW), "cień jak w I–III")
	assert_eq(Palette.GREY_STONE.size(), 4, "szary kamień: 4 odcienie")
	assert_eq(Palette.SLATE.size(), 3, "łupek: 3 odcienie")
	for col: Color in Palette.GREY_STONE + Palette.SLATE + [Palette.AGE_IV_ACCENT]:
		assert_true(Palette.AGE_IV.has(col), "rampa w palecie epoki IV")
	for i in 3:
		assert_true(Palette.AGE_IV_ACCENT != Palette.FLAG_ACCENTS[i], "własny akcent epoki IV, inny niż epoki %d" % (i + 1))
	assert_eq(Palette.FLAG_ACCENTS.size(), Ages.COUNT, "kolor proporca dla każdej epoki")
	return true


func _allowed_colors() -> Dictionary:
	var allowed := {}
	# Trofeum sezonu (#822) ma znak i cokół w kolorach lig
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.AGE_IV + Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN \
			+ Palette.LEAGUES + Palette.LEAGUE_SHADES:
		allowed[col.to_rgba32()] = true
	return allowed


## Dwór ma własny rysunek na każdym poziomie epoki IV, z palet i powtarzalny.
func test_manor_age_four_art() -> bool:
	var allowed := _allowed_colors()
	var seen := {}
	for level in range(15, 21):
		var a := BuildingArt.make_image(K.MANOR, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.MANOR, level, BuildingTypes.State.INTACT)
		assert_eq(a.get_data(), b.get_data(), "Dwór poziom %d powtarzalny" % level)
		seen[a.get_data()] = true
		var has_slate := false
		var has_stone := false
		for y in a.get_height():
			for x in a.get_width():
				var c := a.get_pixel(x, y)
				if c.a == 0.0:
					continue
				assert_true(allowed.has(Color(c, 1.0).to_rgba32()), "Dwór %d: kolor z palet w (%d, %d)" % [level, x, y])
				has_slate = has_slate or Palette.ROOF_SLATE.has(c)
				has_stone = has_stone or Palette.STONE_COLD.has(c)
		if level >= 16:
			assert_true(has_slate and has_stone, "Dwór %d z szarego kamienia pod łupkiem" % level)
	assert_eq(seen.size(), 6, "każdy poziom IV ma inny rysunek niż poprzedni i niż III.5")
	assert_eq(BuildingTextures.art_level(20, K.MANOR), 20, "Dwór IV.5 z własną teksturą w cache")
	var textures := BuildingTextures.new()
	var t1 := textures.draw_building(K.MANOR, 18)
	assert_true(textures.draw_building(K.MANOR, 18) == t1, "tekstura z cache, rysowana raz")
	assert_true(textures.flags(K.MANOR, 16).size() >= 1, "proporzec epoki IV łopocze")
	return true


## Inne budynki na poziomach 16–20 mają jeden rysunek epoki IV (#667: zimny kamień i łupek), dopóki #610 nie da
## im własnych poziomów; tekstura w cache jest jedna na całą epokę i inna niż III.5, gdy rysunek się różni.
func test_other_buildings_share_one_age_four_art() -> bool:
	for kind in BuildingTypes.count():
		# Dwór, budowle epoki IV (Rusznikarnia, #620, AgeIvBuildingArt) i Mur obniżony (#613) mają własny rysunek
		# na każdym poziomie (test_lowered_wall); trofeum (#822, #877) ma poziomy rysunku z ligi i miejsca, bez epok;
		# Odlewnia dział (#960) stoi dopiero od 21 i ma rysunek epoki V (test_foundry), a obrona epoki VI od 26 (#1085); budynek złota (#1036) kończy się
		# na 15 (test_gold_mine), a Śluza (#1273) i Barbakan (#615) mają rysunek na każdym poziomie (test_sluice, test_barbican)
		if kind == K.MANOR or kind == K.SLUICE or kind == K.BARBICAN or kind == K.TROPHY or BuildConfig.is_gold_building(kind) or AgeIvBuildingArt.draws(kind, 16) \
				or AgeIvBuildingArt.draws_wall(kind, 16) or AgeVBuildingArt.draws(kind, 21) or AgeViBuildingArt.KINDS.has(kind):
			continue
		var iii := BuildingArt.make_image(kind, 15, BuildingTypes.State.INTACT, 0b1010)
		var first := BuildingArt.make_image(kind, 16, BuildingTypes.State.INTACT, 0b1010)
		for level in range(17, 21):
			var iv := BuildingArt.make_image(kind, level, BuildingTypes.State.INTACT, 0b1010)
			assert_eq(iv.get_data(), first.get_data(), "rodzaj %d poziom %d jak IV.1" % [kind, level])
			assert_eq(BuildingTextures.art_level(level, kind), BuildingTextures.art_level(16, kind), "rodzaj %d: jedna tekstura epoki IV" % kind)
		if first.get_data() != iii.get_data():
			assert_true(BuildingTextures.art_level(16, kind) != BuildingTextures.art_level(15, kind),
					"rodzaj %d: inny rysunek IV, więc inna tekstura niż III.5" % kind)
	return true


## Klucz tekstury nie myli poziomów 16–20 (i poziomów rysunku trofeum do 30, #877) z kolejnym rodzajem budynku.
func test_texture_keys_are_unique_up_to_level_20() -> bool:
	var keys := {}
	for kind in BuildingTypes.count():
		var top := BuildingArt.TROPHY_MAX_LEVEL if kind == K.TROPHY else Ages.MAX_TOTAL_LEVEL
		for level in range(0, top + 1):
			var key := BuildingTextures.key(kind, level, BuildingTypes.State.INTACT, 0)
			assert_true(not keys.has(key), "klucz rodzaju %d poziomu %d jest jedyny" % [kind, level])
			keys[key] = true
	return true


## Ten sam seed i ta sama zabudowa dają ten sam zamek w epoce IV (asynchroniczne PvP).
func test_age_four_castle_is_deterministic() -> bool:
	var a := _manor_grid(20)
	var b := _manor_grid(20)
	assert_eq(a.save_data(), b.save_data(), "ten sam zapis")
	assert_eq(a.age(), 3, "Dwór IV.5: epoka IV")
	return true
