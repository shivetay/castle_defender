extends TestCase
## Szkielet epoki VI (#1084, ADR 0182): poziomy 26–30 narastająco (VI.1–VI.5), przejście V → VI przy Dworze V
## i technologiach O19 System fortów zewnętrznych i G15 Bank i weksle, krzywa kosztu i czasu do poziomu 30, premie
## 26–30, paleta AGE_VI i Cytadela (Dwór VI) z własnym rysunkiem na każdym poziomie. Liczby TYMCZASOWE (ADR 0182).

const HOUR := 3600 * 1000
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
## Technologie przejść I → II … V → VI.
const ALL_KEYS: Array[String] = ["O1", "G1", "A7", "G6", "A12", "O14", "G33", "O19", "G15"]
const MIGRATION := "res://supabase/migrations/20270501100000_age_six_balance.sql"
## Najnowsza `private.open_ages` (#1082: epoka V otwarta).
const OPEN_AGES_MIGRATION := "res://supabase/migrations/20270707100000_open_age_five.sql"
const RANKING_FUNCTION := "res://supabase/functions/ranking/index.ts"
const SHOWCASE_FUNCTIONS: Array[String] = ["res://supabase/functions/showcase/index.ts", "res://supabase/functions/_shared/showcase.ts"]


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


func test_levels_26_to_30_are_age_six() -> bool:
	assert_eq(Ages.COUNT, 6, "epoki I–VI")
	assert_eq(Ages.MAX_TOTAL_LEVEL, 30, "5 poziomów na epokę, 6 epok")
	assert_eq([Ages.of_level(25), Ages.of_level(26), Ages.of_level(30), Ages.of_level(99)], [4, 5, 5, 5], "epoka poziomu")
	for local in range(1, Ages.LEVELS_PER_AGE + 1):
		var level := Ages.total_level(5, local)
		assert_eq(level, 25 + local, "VI.%d = %d" % [local, 25 + local])
		assert_eq(Ages.local_level(level), local, "poziom %d w epoce VI" % level)
	assert_true(Ages.is_age_step(26) and not Ages.is_age_step(25) and not Ages.is_age_step(27), "25 → 26 zmienia epokę")
	assert_eq([Ages.bonus_level(30), Ages.bonus_level(99)], [30, 30], "premie do poziomu 30")
	assert_eq(Ages.age_end(26), 30, "Dwór epoki VI stoi na 30 (ADR 0123)")
	assert_eq(Ages.short_level(26), "VI.1", "krótki poziom epoki VI")
	assert_eq(Ages.level_status(26), "poziom 1/5, epoka VI", "karta epoki VI")
	assert_eq(Ages.age_name(5), "Epoka VI", "nazwa epoki")
	assert_eq(TechTree.age_label(5), "Epoka VI", "napis epoki technologii")
	assert_eq(WikiText.age_tag(5), "E. VI", "epoka w wiki")
	assert_eq(BuildingTypes.name_of(K.MANOR, null, 30), "Cytadela", "Dwór epoki VI to Cytadela")
	return true


## Rok na pasku (VI od 1730) i napisy epoki VI mieszczą się w 320 px i w kolumnie poziomu kolejki.
func test_labels_fit_screen() -> bool:
	assert_eq(Ages.label_for_manor(30), "Epoka VI · 1730 r.", "Dwór epoki VI na pasku")
	assert_true(PixelFont.text_width(Ages.label_for_manor(30)) <= PixelFont.text_width(Ages.label_for_manor(20)) + 6,
			"napis epoki VI mieści się obok zegara jak epoki IV")
	for level in range(26, 31):
		assert_true(PixelFont.text_width(Ages.level_status(level)) <= 160, "karta: %s" % Ages.level_status(level))
		assert_true(PixelFont.text_width(QueuePanel.level_text(level)) <= PixelFont.text_width("poz. III.5→III.5") + 8,
				"kolejka: %s" % QueuePanel.level_text(level))
	return true


## O16 Rawelin i ★ O19 System fortów zewnętrznych w Obronie epoki V; O19 i ★ G15 to przejście V → VI.
func test_transition_techs() -> bool:
	assert_eq([TechTree.age("O16"), TechTree.age("O19")], [4, 4], "O16 i O19 z epoki V")
	assert_eq([TechTree.branch("O16"), TechTree.branch("O19")], [TechTree.Branch.DEFENSE, TechTree.Branch.DEFENSE], "Obrona")
	assert_eq(TechTree.requires("O16"), ["O12", "O14"] as Array[String], "O16 wymaga O12 i O14")
	assert_eq(TechTree.requires("O19"), ["O16", "O17"] as Array[String], "O19 wymaga O16 i O17")
	assert_eq([TechTree.is_key("O16"), TechTree.is_key("O19"), TechTree.is_key("G15")], [false, true, true], "★ O19 i G15")
	assert_eq(Ages.transition_techs(4), ["O19", "G15"] as Array[String], "V → VI: O19 i G15")
	assert_true(Ages.transition_techs(5).is_empty(), "z VI dalej nie ma przejścia")
	assert_eq([ResearchConfig.gate_gold("O19"), ResearchConfig.gate_gold("G15")], [40, 40], "po 40 zł (ADR 0255)")
	assert_eq(_research(["O12", "O14"]).check("O16", 4), Research.Result.OK, "O16 do zbadania w epoce V")
	assert_eq(_research(["O16"]).check("O19", 4), Research.Result.MISSING_REQUIREMENTS, "bez O17 nie")
	assert_eq(_research(["O16", "O17"]).check("O19", 3), Research.Result.WRONG_AGE, "w epoce IV nie")
	assert_eq(BuildConfig.level_techs(K.MANOR, 30), ["O19", "G15"] as Array[String], "przebudowa Dworu na VI")
	assert_eq(Ages.transition_missing(30, _research(ALL_KEYS)), PackedStringArray(["Ostatnia epoka"]), "VI to ostatnia epoka")
	return true


## Epoka VI zamknięta (Ages.OPEN_COUNT): Dwór V nie przebudowuje się na VI, a napis mówi o epoce VI.
func test_age_six_locked() -> bool:
	assert_eq(Ages.OPEN_COUNT, 5, "otwarte epoki I–V")
	assert_eq(Ages.transition_missing(25, _research(ALL_KEYS)), PackedStringArray(["Epoka VI wkrótce"]), "Dwór V: epoka VI wkrótce")
	assert_true(not Ages.can_advance(25, _research(ALL_KEYS)), "przejścia V → VI nie ma")
	var grid := _manor_grid(25)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, _research(ALL_KEYS)), BuildQueue.Result.MAX_LEVEL,
			"przebudowa na epokę VI zablokowana")
	assert_true(q.orders.is_empty(), "bez zlecenia")
	assert_eq(q.upgrade_hint(grid, grid.manor_id(), _research(ALL_KEYS)), "Epoka VI wkrótce", "podpowiedź Dworu")
	assert_eq(load("res://scripts/main.gd").upgrade_info(K.MANOR, 25, 25, false), "Epoka VI wkrótce", "karta Dworu V")
	return true


func test_buildings_follow_manor_into_age_six() -> bool:
	assert_eq([BuildConfig.max_level(K.TOWER, 25), BuildConfig.max_level(K.TOWER, 30)], [25, 30], "wieża rośnie z Dworem")
	assert_eq([BuildConfig.next_level(K.MANOR, 25), BuildConfig.next_level(K.MANOR, 30)], [30, 30], "Dwór V → VI i koniec")
	assert_eq(BuildConfig.age_start_level(K.TOWER, 5), 26, "nowy budynek od epoki VI na poziomie 26")
	var grid := _manor_grid(30)
	grid.place(grid.spot_near(grid.terrain.center(), K.KEEP, 30), K.KEEP, 1)
	grid.sync_keep_level()
	assert_eq(int(grid.levels[grid.keep_id()]), 26, "donżon zamku w epoce VI na 26")
	var copy := _grid()
	copy.load_data(grid.save_data())
	assert_eq([copy.manor_level(), copy.age()], [30, 5], "Dwór i epoka VI po odczycie")
	assert_eq(_manor_grid(30).save_data(), _manor_grid(30).save_data(), "ten sam seed, ten sam zapis")
	return true


## Krzywa 26–30 (ADR 0182), TYMCZASOWA: koszt ok. +20% na poziom, najdłuższa budowa 250 h, Dwór 140 h.
func test_age_six_curve() -> bool:
	assert_eq(BuildConfig.COST_PERCENT.slice(25), [59300, 71200, 85400, 102500, 123000], "koszt 26–30")
	assert_eq(BuildConfig.TIME_MULT.slice(25), [9000, 10300, 11700, 13300, 15000], "czas 26–30")
	var forts: Array[int] = []
	for level in range(26, 31):
		forts.append(BuildConfig.time_mult(K.RAMPART, level))
	assert_eq(forts, [4545, 5195, 5895, 6695, 7545], "umocnienia 26–30: 4395 + połowa przyrostu")
	assert_eq(BuildConfig.cost(K.MANOR, 30), [368000, 303000, 303000, 100] as Array[int], "przebudowa Dworu na VI")
	assert_eq(BuildConfig.time_ms(K.MANOR, 30), 140 * HOUR, "przebudowa Dworu na VI: 140 h")
	assert_eq(BuildConfig.time_ms(K.TOWER, 30), 250 * HOUR, "Wieża VI.5: 250 h")
	for level in range(26, 30):
		assert_eq(BuildConfig.cost(K.MANOR, level), [0, 0, 0, 0] as Array[int], "Dwór %d w środku epoki za darmo" % level)
	for t: Array in [BuildConfig.COST_PERCENT, BuildConfig.TIME_MULT]:
		assert_eq(t.size(), Ages.MAX_TOTAL_LEVEL, "krzywa na każdy poziom")
		for i in range(1, t.size()):
			assert_true(int(t[i]) > int(t[i - 1]), "krzywa rośnie na poziomie %d" % (i + 1))
	for kind in K.size():
		if kind == K.MANOR:
			continue
		var a := BuildConfig.cost(kind, 25)
		var b := BuildConfig.cost(kind, 26)
		for res in a.size():
			assert_true(b[res] >= a[res], "25 → 26 nie tanieje: rodzaj %d surowiec %d" % [kind, res])
		assert_true(BuildConfig.time_ms(kind, 26) >= BuildConfig.time_ms(kind, 25), "25 → 26 nie krócej: rodzaj %d" % kind)
	return true


## Koszt każdego poziomu 26–30 mieści się w grodzie z jednym Magazynem tego poziomu, a przebudowa Dworu na VI w grodzie
## z 5 Magazynami V.5 (ADR 0060, ADR 0123).
func test_costs_fit_storage() -> bool:
	for kind in K.size():
		if kind == K.MANOR:
			continue
		for level in range(26, 31):
			var room: int = EconomyConfig.CAPACITY[EconomyConfig.Res.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
			var c := BuildConfig.cost(kind, level)
			for res in c.size():
				if EconomyConfig.is_capped(res):
					assert_true(c[res] <= room, "rodzaj %d poziom %d surowiec %d: %d > %d" % [kind, level, res, c[res], room])
	var manor_room: int = EconomyConfig.CAPACITY[EconomyConfig.Res.WOOD] + 5 * EconomyConfig.WAREHOUSE_CAPACITY[24]
	for amount: int in BuildConfig.cost(K.MANOR, 30):
		assert_true(amount <= manor_room, "przebudowa Dworu na VI: %d <= %d" % [amount, manor_room])
	return true


## Każda tabela premii ma 30 wartości i nic w niej nie spada.
func test_bonus_tables() -> bool:
	var prod: Dictionary = EconomyConfig.BUILDING_PRODUCTION
	assert_eq((prod[K.LUMBER_HUT][1] as Array).slice(25), [1836, 1962, 2097, 2232, 2376], "Chata rębacza 26–30")
	assert_eq((prod[K.FISHER][1] as Array).slice(25), [1350, 1449, 1557, 1665, 1782], "Rybak 26–30")
	assert_eq(EconomyConfig.WAREHOUSE_CAPACITY.slice(25), [88500, 106500, 127500, 153500, 184500], "Magazyn 26–30")
	assert_eq(GoodsConfig.LEVEL_PERCENT.slice(25), [2350, 2450, 2550, 2650, 2750], "tempo wytwórców 26–30")
	assert_eq(BattleConfig.LEVEL_HP_PERCENT.slice(25), [4860, 5180, 5510, 5850, 6200], "wytrzymałość 26–30")
	assert_eq(RecruitmentConfig.TRAINING_SLOTS.slice(25), [27, 28, 29, 30, 31], "kolejka szkolenia 26–30")
	assert_eq(RecruitmentConfig.TRAINING_SPEED_PERCENT.slice(25), [1920, 2060, 2200, 2350, 2500], "tempo szkolenia 26–30")
	assert_eq(BattleConfig.MOAT_SPIKE_DAMAGE.slice(25), [27, 28, 29, 30, 31], "kolce w fosie 26–30")
	assert_eq(BattleConfig.MOUND_RANGE_BONUS.slice(25), [6, 6, 6, 7, 7], "zasięg z Kopca 26–30")
	assert_eq(EconomyConfig.MILL_FOOD_PERCENT.slice(20), [84, 88, 92, 96, 100], "Młyn VI.1–VI.5")
	assert_eq(EconomyConfig.MILL_FOOD_PERCENT.size(), Ages.MAX_TOTAL_LEVEL - Ages.LEVELS_PER_AGE, "Młyn od poziomu 6")
	var tables: Array = [prod[K.LUMBER_HUT][1], prod[K.FARM][1], prod[K.FISHER][1], prod[K.QUARRY][1],
			EconomyConfig.WAREHOUSE_CAPACITY, GoodsConfig.LEVEL_PERCENT, BattleConfig.LEVEL_HP_PERCENT, RecruitmentConfig.TRAINING_SLOTS,
			RecruitmentConfig.TRAINING_SPEED_PERCENT, BattleConfig.MOAT_SPIKE_DAMAGE, BattleConfig.MOUND_RANGE_BONUS]
	for t: Array in tables:
		assert_eq(t.size(), Ages.MAX_TOTAL_LEVEL, "tabela na każdy poziom")
		for i in range(1, t.size()):
			assert_true(int(t[i]) >= int(t[i - 1]), "nic nie spada na poziomie %d" % (i + 1))
	return true


func test_army_research_and_doctrines() -> bool:
	assert_eq(RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE, [10, 8, 6, 5, 4, 3] as Array[int], "miejsca za poziom w epoce")
	assert_eq([RecruitmentConfig.manor_army(25), RecruitmentConfig.manor_army(30), RecruitmentConfig.manor_army(99)],
			[165, 180, 180], "Dwór VI: 165 + 3 × 5")
	assert_eq(ResearchConfig.BASE_COST[5], [102400, 76800, 51200, 0], "badania epoki VI (×4)")
	assert_eq(ResearchConfig.BASE_TIME_S[5], 6 * 3600, "badania epoki VI: 6 h")
	assert_eq(TechTree.DOCTRINE_MAX_LEVEL, [3, 5, 5, 5, 5, 5] as Array[int], "doktryny: wpis na każdą epokę")
	return true


## Serwer zna epokę VI, przejście V → VI i te same epoki otwarte co gra.
func test_server_transition_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var open_sql := FileAccess.get_file_as_string(OPEN_AGES_MIGRATION)
	assert_true(open_sql.contains("function private.open_ages()") and open_sql.contains("as $$\n  select %d\n$$;" % Ages.OPEN_COUNT),
			"private.open_ages = Ages.OPEN_COUNT")
	assert_true(sql.contains("TRANSITION_TECHS V → VI = [\"O19\", \"G15\"]"), "przejście w komentarzu")
	assert_true(sql.contains("then 5::smallint"), "epoka VI w castle_age")
	assert_true(sql.contains("if v_manor >= %d and not" % Ages.total_level(5, 1)), "przejście w castle_buildings_problem")
	assert_true(sql.contains("\"O16\": [4, [\"O12\", \"O14\"]]") and sql.contains("\"O19\": [4, [\"O16\", \"O17\"]]"), "drzewko")
	assert_true(sql.contains("v_keep bigint := (array[1, 6, 11, 16, 21, 26])"), "donżon do 26")
	assert_true(sql.contains("b.level < 0 or b.level > %d" % Ages.MAX_TOTAL_LEVEL), "najwyższy poziom budynku")
	assert_true(sql.contains("+ %d * least(greatest(b.level - 25, 0), 5)" % RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE[5]),
			"limit armii epoki VI")
	assert_true(sql.contains("value between 2 and %d" % Ages.MAX_TOTAL_LEVEL), "znacznik progresji Dworu")
	assert_true(FileAccess.get_file_as_string(RANKING_FUNCTION).contains("const MAX_AGE = %d;" % (Ages.COUNT - 1)),
			"ranking zna ostatnią epokę")
	for path: String in SHOWCASE_FUNCTIONS:
		assert_true(FileAccess.get_file_as_string(path).contains("const AGE_MAX = %d;" % (Ages.COUNT - 1)),
				"odznaka top 10 PvE ostatniej epoki: %s" % path)
	assert_eq(Showcase.parse({"badge_kind": "pve_top10", "badge_age": 5}).badge_age, 5, "odznaka epoki VI w grze")
	assert_eq(TreasuryNet.AGE_MAX, Ages.COUNT - 1, "Skarbiec zna ostatnią epokę")
	return true


## Każda tablica „po poziomie” w funkcjach serwera ma 30 wartości jak w grze.
func test_server_tables_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var tables := {
		"koszt": BuildConfig.COST_PERCENT, "czas": BuildConfig.TIME_MULT, "czas Dworu": BuildConfig.MANOR_TIME_S,
		"Magazyn": EconomyConfig.WAREHOUSE_CAPACITY, "Młyn": EconomyConfig.MILL_FOOD_PERCENT,
		"Rybak": EconomyConfig.BUILDING_PRODUCTION[K.FISHER][1], "Pole": EconomyConfig.BUILDING_PRODUCTION[K.FARM][1],
		"tempo szkolenia": RecruitmentConfig.TRAINING_SPEED_PERCENT, "tempo wytwórców": GoodsConfig.LEVEL_PERCENT,
	}
	for label: String in tables:
		assert_true(sql.contains("(array%s)[" % str(tables[label])), "%s w funkcji" % label)
	var gold_sql := FileAccess.get_file_as_string("res://supabase/migrations/20270714100000_small_gold_costs.sql")
	assert_true(gold_sql.contains("MANOR_COST = %s" % str(BuildConfig.MANOR_COST)), "koszt Dworu w komentarzu (ADR 0255)")
	return true


func test_age_six_palette() -> bool:
	assert_eq(Palette.AGE_VI.size(), 16, "16 kolorów epoki VI")
	var unique := {}
	for col: Color in Palette.AGE_VI:
		unique[col.to_rgba32()] = true
	assert_eq(unique.size(), 16, "kolory epoki VI się nie powtarzają")
	for i in 4:
		assert_eq(Palette.AGE_VI[i], Palette.GRASS[i], "trawa jak w I–V")
	assert_eq(Palette.FLAG_ACCENTS.size(), Ages.COUNT, "kolor proporca dla każdej epoki")
	assert_eq(Palette.BUILDING_FLAGS.size(), Ages.COUNT, "proporzec na budynkach dla każdej epoki")
	for i in 5:
		assert_true(Palette.AGE_VI_ACCENT != Palette.FLAG_ACCENTS[i], "własny akcent, inny niż epoki %d" % (i + 1))
		assert_true(PixelUi.frame_ramp(5) != PixelUi.frame_ramp(i) and PixelUi.frame_ramp(5)[1] != PixelUi.frame_ramp(i)[1],
				"ramka UI epoki VI inna niż epoki %d" % (i + 1))
	assert_eq(BuildingArt.age_stone(5), Palette.WARM_LIMESTONE_DARK, "kamień budowli epoki VI: ciepły wapień")
	for col: Color in Palette.WARM_LIMESTONE_DARK + Palette.TURF_FRESH + [BuildingArt.age_flag(5)]:
		assert_true(Palette.BUILDING_AGES.has(col), "kolor budowli epoki VI w BUILDING_AGES")
	return true


## Cytadela ma własny rysunek na każdym poziomie epoki VI, z palet i powtarzalny.
func test_citadel_art() -> bool:
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.AGE_IV + Palette.AGE_V + Palette.AGE_VI \
			+ Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN:
		allowed[col.to_rgba32()] = true
	var seen := {}
	for level in range(25, 31):
		var a := BuildingArt.make_image(K.MANOR, level, BuildingTypes.State.INTACT)
		assert_eq(a.get_data(), BuildingArt.make_image(K.MANOR, level, BuildingTypes.State.INTACT).get_data(),
				"Dwór poziom %d powtarzalny" % level)
		seen[a.get_data()] = true
		for y in a.get_height():
			for x in a.get_width():
				var c := a.get_pixel(x, y)
				assert_true(c.a == 0.0 or allowed.has(Color(c, 1.0).to_rgba32()), "Dwór %d: kolor z palet w (%d, %d)" % [level, x, y])
	assert_eq(seen.size(), 6, "każdy poziom VI ma inny rysunek niż poprzedni i niż V.5")
	assert_eq(BuildingTextures.art_level(30, K.MANOR), 30, "Cytadela z własną teksturą w cache")
	assert_true(BuildingTextures.new().flags(K.MANOR, 30).size() >= 1, "proporzec epoki VI łopocze")
	return true


## Inne budynki (poza nową obroną epoki VI, #1085, Śluzą, #1273, i Barbakanem, #615) na poziomach 26–30 wyglądają jak na V.5 i mają w cache tę samą teksturę.
func test_other_buildings_look_like_v_5() -> bool:
	for kind in BuildingTypes.count():
		if kind == K.MANOR or kind == K.SLUICE or kind == K.BARBICAN or kind == K.TROPHY or BuildConfig.is_gold_building(kind) or AgeViBuildingArt.KINDS.has(kind):
			continue
		var v := BuildingArt.make_image(kind, 25, BuildingTypes.State.INTACT, 0b1010)
		for level in range(26, 31):
			assert_eq(BuildingArt.make_image(kind, level, BuildingTypes.State.INTACT, 0b1010).get_data(), v.get_data(),
					"rodzaj %d poziom %d jak V.5" % [kind, level])
			assert_eq(BuildingTextures.art_level(level, kind), BuildingTextures.art_level(25, kind),
					"rodzaj %d poziom %d: tekstura V.5" % [kind, level])
	return true


## Budynek złota ma inny rysunek na każdym z 18 poziomów, a pod ostatni nie wchodzi się wyżej.
func test_gold_buildings_have_18_levels() -> bool:
	assert_eq(BuildConfig.max_level(K.GOLD_MINE, 30), 18, "Kopalnia złota do 18")
	var seen := {}
	for level in range(1, 19):
		seen[BuildingArt.make_image(K.GOLD_MINE, level, BuildingTypes.State.INTACT).get_data()] = true
	assert_eq(seen.size(), 18, "każdy poziom Kopalni złota wygląda inaczej")
	return true


## Klucz tekstury nie myli poziomów do 30 z kolejnym rodzajem budynku.
func test_texture_keys_are_unique_up_to_last_level() -> bool:
	var keys := {}
	for kind in BuildingTypes.count():
		var top := BuildingArt.TROPHY_MAX_LEVEL if kind == K.TROPHY else Ages.MAX_TOTAL_LEVEL
		for level in range(0, top + 1):
			var key := BuildingTextures.key(kind, level, BuildingTypes.State.INTACT, 0)
			assert_true(not keys.has(key), "klucz rodzaju %d poziomu %d jest jedyny" % [kind, level])
			keys[key] = true
	return true


## Fale mają wiersz na każdą epokę, ale zamknięte epoki nie wchodzą; gracz VI widzi całą kampanię botów.
func test_bots_and_waves() -> bool:
	assert_eq(PveWaves.AGE_BASES.size(), Ages.COUNT, "skład fal na każdą epokę")
	assert_eq(PveWaves.ENDLESS_GOODS.size(), Ages.COUNT, "towary fal na każdą epokę")
	assert_eq(PveWaves.enemy_age(PveWaves.MAX_WAVE), Ages.OPEN_COUNT - 1, "pułap fal w ostatniej otwartej epoce")
	assert_eq(BotRoster.AGES, Ages.COUNT, "boty na każdą epokę")
	assert_eq(BotRoster.last_visible(BotRoster.COUNT, 5), BotRoster.COUNT - 1, "gracz VI widzi wszystkie boty")
	return true
