extends TestCase
## Kopalnia złota (#1036, spec #1035, ADR 0148): budynek złota 2×2 od epoki I z technologią G30 (★, wymaga G4, warunek
## przejścia I → II), jeden na zamek, 3 poziomy na epokę Dworu, każdy poziom kosztuje też złoto. Złoto za pełne cykle
## (24 h / 16 h / 8 h, 2 zł, od poziomu 4 +1 zł na poziom) wpada do skrzyni wspólnej z Poborcą (najwyżej 7 dób), a liczy
## je i wypłaca serwer (`*_gold_mine.sql`, `tax_status`, `tax_claim`). Te same liczby pilnuje pgTAP `gold_mine_test.sql`.

const K := BuildingTypes.Kind
const T0 := 1_700_000_000_000
const HOUR := 3600 * 1000
const DAY := 24 * HOUR
const MIGRATION := "res://supabase/migrations/20270126100000_gold_mine.sql"
## Poziomy 16–18 epoki VI (#1084): koszt i granica `castle_tax.mine_level`.
const AGE_VI_MIGRATION := "res://supabase/migrations/20270501100000_age_six_balance.sql"
const PGTAP := "res://supabase/tests/database/gold_mine_test.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Wolna kratka, na której stanie budynek `kind` (szukana spiralnie od środka, stała dla seeda).
func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


# --- Budynek i technologia ---------------------------------------------------------------------

func test_building_table() -> bool:
	assert_eq(K.GOLD_MINE, 53, "rodzaj 53, za Bastionem (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.NAMES[K.GOLD_MINE], "Kopalnia złota", "nazwa")
	assert_eq(BuildingTypes.size_of(K.GOLD_MINE), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.GOLD_MINE), BuildingTypes.Category.ECONOMY, "zakładka Gospodarka")
	assert_true(BuildingTypes.BUILD_BAR.has(K.GOLD_MINE), "na pasku budowy")
	assert_true(BuildingTypes.has_levels(K.GOLD_MINE), "ma poziomy")
	assert_true(BuildingTypes.one_per_castle(K.GOLD_MINE), "jedna na zamek")
	assert_true(not BuildingTypes.is_unique(K.GOLD_MINE), "stawia ją gracz, można ją rozebrać")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.GOLD_MINE]) <= 57, "krótka nazwa mieści się na kafelku")
	assert_true(BuildPanel.DESCRIPTIONS.has(K.GOLD_MINE), "opis w panelu budowy")
	assert_eq(BuildConfig.required_tech(K.GOLD_MINE), "G30", "wymaga G30")
	assert_eq(BuildConfig.start_level(K.GOLD_MINE), 1, "od epoki I")
	assert_eq(BuildConfig.build_ages(K.GOLD_MINE, Ages.total_level(2, 5), _research(["G30"])), [0] as Array[int],
			"stawia się zawsze od poziomu 1")
	return true


func test_tech_g30() -> bool:
	assert_eq(TechTree.age("G30"), 0, "epoka I")
	assert_eq(TechTree.branch("G30"), TechTree.Branch.ECONOMY, "Gospodarka")
	assert_true(TechTree.is_key("G30"), "★")
	assert_eq(TechTree.requires("G30"), ["G4"] as Array[String], "wymaga G4")
	assert_true(Ages.transition_techs(0).has("G30"), "warunek przejścia I → II")
	assert_true(not BuildConfig.is_unlocked(K.GOLD_MINE, _research(["G4"])), "bez G30 zablokowana")
	assert_true(BuildConfig.is_unlocked(K.GOLD_MINE, _research(["G30"])), "z G30 odblokowana")
	return true


## G30 jest wymagana do przejścia I → II, ale w epoce I badania nie kosztują złota (ADR 0175).
func test_research_costs_no_gold() -> bool:
	assert_eq(ResearchConfig.tech_cost("G30"), [270, 135, 135, 0] as Array[int], "koszt G30")
	return true


## Każdy poziom kosztuje złoto: epoka I 10/20/30, każda kolejna ×2,5 w dół.
func test_gold_per_level() -> bool:
	var gold: Array[int] = []
	for level in range(1, 16):
		gold.append(BuildConfig.gold_level_cost(K.GOLD_MINE, level))
	assert_eq(gold, [10, 20, 30, 25, 50, 75, 62, 125, 187, 155, 312, 467, 387, 780, 1167] as Array[int], "złoto poziomów")
	assert_eq(BuildConfig.cost(K.GOLD_MINE, 1), [80, 60, 20, 10] as Array[int], "poziom 1")
	assert_eq(BuildConfig.cost(K.GOLD_MINE, 4), [320, 240, 80, 25] as Array[int], "poziom 4 (II.1)")
	assert_eq(BuildConfig.gold_level_cost(K.QUARRY, 3), 0, "zwykły budynek bez złota za poziom")
	assert_eq(BuildConfig.cost(K.QUARRY, 3)[EconomyConfig.Res.GOLD], 0, "koszt Kamieniołomu bez zmian")
	return true


## 3 poziomy na epokę Dworu: I do 3, II do 6 … V do 15; numeracja na kartach i w kolejce po 3.
func test_levels_per_age() -> bool:
	var tops: Array[int] = []
	for age in Ages.COUNT:
		tops.append(BuildConfig.max_level(K.GOLD_MINE, Ages.total_level(age, Ages.LEVELS_PER_AGE)))
	assert_eq(tops, [3, 6, 9, 12, 15, 18] as Array[int], "najwyższy poziom w epoce Dworu")
	assert_eq(BuildConfig.max_level(K.GOLD_MINE, 1), 3, "Dwór 1: też 3")
	assert_eq([BuildConfig.level_age(K.GOLD_MINE, 3), BuildConfig.level_age(K.GOLD_MINE, 4)], [0, 1], "epoka poziomu")
	assert_eq(BuildConfig.level_local(K.GOLD_MINE, 5), 2, "poziom 5 to II.2")
	assert_true(BuildConfig.is_age_step(K.GOLD_MINE, 4) and not BuildConfig.is_age_step(K.GOLD_MINE, 6), "wejście w II na 4")
	assert_eq(BuildConfig.short_level(K.GOLD_MINE, 3), "3", "epoka I bez cyfry rzymskiej")
	assert_eq(BuildConfig.short_level(K.GOLD_MINE, 7), "III.1", "poziom 7 to III.1")
	assert_eq(BuildConfig.short_level(K.QUARRY, 7), Ages.short_level(7), "zwykły budynek jak dotąd")
	assert_eq(BuildConfig.level_status(K.GOLD_MINE, 5), "poziom 2/3, epoka II", "karta")
	assert_eq(BuildConfig.level_status(K.QUARRY, 5), Ages.level_status(5), "zwykły budynek jak dotąd")
	return true


## W epoce I Kopalnia rośnie do 3 bez przebudowy Dworu, a poziom 4 czeka na Dwór epoki II.
func test_queue_respects_gold_levels() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, Ages.LEVELS_PER_AGE)
	var e := Economy.new(T0)
	e.capacities.assign([100000, 100000, 100000, 0])
	e.amounts.assign([50000, 50000, 50000, 5000])
	var r := _research(["G30"])
	var q := BuildQueue.new()
	var id := grid.place_kind(_free_cell(grid, K.GOLD_MINE), K.GOLD_MINE, 2)
	assert_eq(q.order_upgrade(grid, e, id, T0, r), BuildQueue.Result.OK, "poziom 3 w epoce I")
	q.update(T0 + 10 * DAY, grid, e, r)
	assert_eq(grid.levels[id], 3, "poziom 3 gotowy")
	assert_eq(q.order_upgrade(grid, e, id, T0 + 10 * DAY, r), BuildQueue.Result.NEEDS_MANOR, "poziom 4 wymaga Dworu II")
	return true


# --- Złoto -------------------------------------------------------------------------------------

func test_cycle_and_gold() -> bool:
	assert_eq([GoldMine.cycle_ms(1), GoldMine.cycle_ms(2), GoldMine.cycle_ms(3), GoldMine.cycle_ms(9)],
			[24 * HOUR, 16 * HOUR, 8 * HOUR, 8 * HOUR], "cykl 24 h, 16 h, od 3 co 8 h")
	assert_eq([GoldMine.gold_per_cycle(1), GoldMine.gold_per_cycle(3), GoldMine.gold_per_cycle(4),
			GoldMine.gold_per_cycle(15)], [2, 2, 3, 14], "2 zł, od poziomu 4 +1 zł na poziom")
	assert_eq([GoldMine.gold_per_day(1), GoldMine.gold_per_day(2), GoldMine.gold_per_day(3)], [2, 3, 6], "na dobę")
	assert_eq([GoldMine.cycle_ms(0), GoldMine.gold_per_cycle(0)], [0, 0], "plac budowy nic")
	assert_eq(GoldMine.MAX_LEVEL, 18, "najwyższy poziom")
	assert_eq(GoldMine.gold_max(), (30 * 19 * 122 + 99) / 100,
			"pełna skrzynia z Kantorem (#1040) na poziomie 18 z Mennicą (#1039): 30 cykli po 19 zł, z Bankiem (#1041) +20% i Prawem targowym (#449) +2%")
	return true


## Ten sam rachunek co `public.tax_status` w pgTAP: pełne cykle, limit 7 dób razem z okresami zamkniętymi.
func test_pending_matches_server() -> bool:
	assert_eq(GoldMine.pending(0, 0, T0, 1, T0 + 2 * DAY + 5 * HOUR), [4, 2 * DAY] as Array[int], "2 cykle po 24 h: 4 zł")
	assert_eq(GoldMine.next_cycle_ms(T0, 1, T0 + 2 * DAY + 5 * HOUR), 19 * HOUR, "następny cykl za 19 h")
	assert_eq(GoldMine.pending(4, 2 * DAY, T0, 3, T0 + 10 * DAY + HOUR), [34, 7 * DAY] as Array[int],
			"2 doby zamknięte i 15 cykli po 8 h do limitu: 34 zł")
	assert_eq(GoldMine.pending(0, 0, T0, 4, T0 + 16 * HOUR + 30 * 60 * 1000)[0], 6, "poziom 4: 2 cykle po 3 zł")
	assert_eq(GoldMine.pending(6, 16 * HOUR, -1, 0, T0 + 100 * DAY), [6, 16 * HOUR] as Array[int], "zegar stoi")
	assert_eq(GoldMine.pending(0, 0, T0, 2, T0 - DAY), [0, 0] as Array[int], "cofnięty zegar nic")
	assert_eq(GoldMine.next_cycle_ms(-1, 2, T0), 0, "zegar stoi: bez odliczania")
	return true


## Ten sam stan daje zawsze to samo złoto (serwer i telefon liczą bez losowości).
func test_pending_is_deterministic() -> bool:
	for level in range(1, GoldMine.MAX_LEVEL + 1):
		var a := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 3 * DAY + level * HOUR)
		var b := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 3 * DAY + level * HOUR)
		assert_eq(a, b, "poziom %d" % level)
		assert_true(a[1] <= GoldMine.cap_ms(false), "poziom %d w limicie skrzyni" % level)
	return true


func test_level_of_grid() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 1)
	assert_eq(GoldMine.level_of(grid), 0, "bez Kopalni")
	var id := grid.place_kind(_free_cell(grid, K.GOLD_MINE), K.GOLD_MINE, 0)
	assert_eq(GoldMine.level_of(grid), 0, "plac budowy nie")
	grid.levels[id] = 2
	assert_eq(GoldMine.level_of(grid), 2, "gotowa Kopalnia")
	return true


# --- Skrzynia i karta ----------------------------------------------------------------------------

func test_parse_status_with_mine() -> bool:
	var s := TaxNet.parse_status([{"gold": 3, "days": 3, "cap_days": 7, "rate": 1, "next_in_s": 600,
			"mine_gold": 34, "mine_rate": 2, "mine_next_in_s": 3600}], 1000)
	assert_true(s != null, "poprawny wiersz")
	assert_eq([s.gold, s.mine_gold, s.mine_rate, s.total()], [3, 34, 2, 37], "złoto Poborcy i Kopalni")
	assert_eq(s.mine_next_ms(1000 + 600_000), 3_000_000, "odliczanie cyklu od chwili odpowiedzi")
	var old := TaxNet.parse_status([{"gold": 2, "days": 2, "rate": 1, "next_in_s": 60}], 0)
	assert_true(old != null and old.mine_gold == 0 and old.total() == 2, "starszy serwer: bez Kopalni")
	assert_true(TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_gold": 9999}], 0) == null,
			"złoto Kopalni ponad limit odrzucone")
	assert_true(TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_rate": 99}], 0) == null,
			"stawka ponad najwyższy poziom odrzucona")
	assert_eq(TaxNet.parse_claim({"gold": 37, "days": 3}), {"gold": 37, "days": 3}, "jeden odbiór: suma")
	assert_eq(TaxNet.parse_claim({"gold": TaxNet.GOLD_MAX + GoldMine.gold_max() + 1, "days": 7}), {}, "ponad limit")
	return true


func test_card_texts_fit() -> bool:
	var s := TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_gold": 4, "mine_rate": 2,
			"mine_next_in_s": 3600}], 0)
	var full := TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_gold": 294, "mine_rate": 14,
			"mine_next_in_s": null}], 0)
	var texts: Array[String] = [TaxNet.mine_card_info(s, 1, 0, true), TaxNet.mine_card_info(full, 15, 0, true),
			TaxNet.mine_card_info(null, 3, 0, true), TaxNet.mine_card_info(null, 3, 0, false)]
	assert_true(texts[0].begins_with("Z kopalni 4 Zł") and texts[0].contains("+2 Zł za"), "stan i odliczanie")
	for t in texts:
		assert_true(PixelFont.text_width(t) <= 300, "„%s” mieści się w 320 px" % t)
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.card_output(K.GOLD_MINE, 3, null, 0), [[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+6/24 h"]],
			"karta: złoto na dobę poziomu 3")
	assert_eq(main.card_output(K.GOLD_MINE, 0, null, 0), [], "plac budowy nic")
	return true


## Skrzynia jest wspólna: karta Poborcy podaje całe złoto do odebrania, także gdy leży w niej tylko złoto z Kopalni (L23).
func test_collector_card_counts_mine_gold() -> bool:
	var s := TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "next_in_s": 3600, "mine_gold": 4, "mine_rate": 2,
			"mine_next_in_s": 3600}], 0)
	var full := TaxNet.parse_status([{"gold": 7, "days": 7, "rate": 1, "next_in_s": null, "mine_gold": 14, "mine_rate": 2,
			"mine_next_in_s": null}], 0)
	assert_true(TaxNet.card_info(s, 1, 0, true).begins_with("W skrzyni 4 Zł"), "samo złoto z Kopalni")
	assert_true(TaxNet.card_info(full, 1, 0, true).begins_with("Skrzynia pełna: 21 Zł"), "pełna skrzynia: suma")
	var mine_runs := TaxNet.parse_status([{"gold": 7, "days": 7, "rate": 1, "next_in_s": null, "mine_gold": 14,
			"mine_rate": 2, "mine_next_in_s": 3600}], 0)
	var text := TaxNet.card_info(mine_runs, 1, 0, true)
	assert_eq(text, "W skrzyni 21 Zł, Poborca ma komplet: odbierz", "Kopalnia jeszcze dokłada: skrzynia nie jest pełna")
	assert_true(PixelFont.text_width(text) <= 300, "mieści się w 320 px")
	return true


## Rysunek w kodzie: plac budowy i każdy poziom, ten sam obraz dla tych samych danych.
func test_art_is_drawn_and_deterministic() -> bool:
	for level in [0, 1, 3, 4, 9, 15]:
		var a := BuildingArt.make_image(K.GOLD_MINE, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.GOLD_MINE, level, BuildingTypes.State.INTACT)
		assert_true(not a.is_invisible(), "poziom %d narysowany" % level)
		assert_eq(a.get_data(), b.get_data(), "poziom %d deterministyczny" % level)
	# poziomy epoki II różnią się sztabami złota, więc każdy poziom ma własny klucz tekstury
	var seen := {}
	for level in range(1, GoldMine.MAX_LEVEL + 1):
		var data := BuildingArt.make_image(K.GOLD_MINE, level, BuildingTypes.State.INTACT).get_data()
		assert_true(not seen.has(data), "poziom %d różni się od niższych" % level)
		seen[data] = true
		assert_eq(BuildingTextures.art_level(level, K.GOLD_MINE), level, "poziom %d: własna tekstura" % level)
	return true


# --- Serwer --------------------------------------------------------------------------------------

func test_server_knows_gold_mine() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("\"%d\": %s}" % [K.GOLD_MINE, str(BuildConfig.BASE_COST[K.GOLD_MINE])]),
			"koszt w `private.build_cost`")
	var gold: Array[int] = []
	for level in range(1, GoldMine.MAX_LEVEL + 1):
		gold.append(BuildConfig.gold_level_cost(K.GOLD_MINE, level))
	var latest := FileAccess.get_file_as_string(AGE_VI_MIGRATION)
	assert_true(latest.contains("when p_kind = %d then coalesce((array%s)[v_lv], 0)" % [K.GOLD_MINE, str(gold)]),
			"złoto za poziom w `private.build_cost`")
	assert_true(sql.contains("\"%d\": \"G30\"}" % K.GOLD_MINE), "G30 w `private.locked_new_building`")
	assert_true(sql.contains("where b.kind = %d) > 1 then" % K.GOLD_MINE), "druga Kopalnia to `bad_building`")
	assert_true(sql.contains("when b.kind = %d then %d * ((v_manor - 1) / %d + 1)" % [K.GOLD_MINE,
			BuildConfig.GOLD_LEVELS_PER_AGE, Ages.LEVELS_PER_AGE]), "3 poziomy na epokę na serwerze")
	assert_true(sql.contains("b.kind = %d and b.level >= 1" % K.GOLD_MINE), "zegar od gotowej Kopalni")
	@warning_ignore("integer_division")
	assert_true(sql.contains("MINE_CYCLE_S = [%d, %d, %d]" % [GoldMine.CYCLE_MS[0] / 1000, GoldMine.CYCLE_MS[1] / 1000,
			GoldMine.CYCLE_MS[2] / 1000]), "cykle w komentarzu")
	@warning_ignore("integer_division")
	assert_true(sql.contains("MINE_CAP_S = %d" % (GoldMine.cap_ms(false) / 1000)), "limit skrzyni w komentarzu")
	assert_true(sql.contains("MINE_GOLD = %d zł" % GoldMine.BASE_GOLD), "złoto za cykl w komentarzu")
	assert_true(sql.contains("else %d + greatest(p_level - %d, 0) end" % [GoldMine.BASE_GOLD, GoldMine.BASE_LEVELS]),
			"złoto za cykl w funkcji")
	assert_true(latest.contains("check (mine_level between 0 and %d)" % GoldMine.MAX_LEVEL),
			"granica poziomu w tabeli")
	var pgtap := FileAccess.get_file_as_string(PGTAP)
	assert_true(pgtap.contains("'obcy gracz nie widzi cudzej skrzyni'") and pgtap.contains("'anon nie czyta skrzyni'"),
			"pgTAP: właściciel tak, obcy i anon nie")
	return true
