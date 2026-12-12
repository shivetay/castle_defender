extends TestCase
## Mennica (#1039, spec #1035, ADR 0148): Odlewnia złota od poziomu 7 (pierwszy poziom budynku złota w epoce III) to
## Mennica, a przebudowa na nią wymaga G32 Mennica (★ III → IV, wymaga G31 i G23, dopłata 100 zł), jak Kapliczka → Kaplica.
## Mennica rośnie dalej jak każdy budynek złota (3 poziomy na epokę Dworu) i daje Kopalni złota +2 zł na cykl zamiast +1
## Odlewni; liczy to serwer (`*_mint.sql`: `private.mine_bonus`, `castle_tax.mine_bonus` 0..2). G32 to drugi warunek
## przejścia III → IV tylko dla zamku, który go jeszcze nie zrobił. Te same liczby pilnuje pgTAP `mint_test.sql`.

const K := BuildingTypes.Kind
const T0 := 1_700_000_000_000
const HOUR := 3600 * 1000
const DAY := 24 * HOUR
const MIGRATION := "res://supabase/migrations/20270130100000_mint.sql"
const PGTAP := "res://supabase/tests/database/mint_test.sql"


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


func _grid(manor_level: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, manor_level)
	return grid


func _rich_economy() -> Economy:
	var e := Economy.new(T0)
	e.capacities.assign([100000, 100000, 100000, 0])
	e.amounts.assign([50000, 50000, 50000, 50000])
	return e


# --- Technologia i przebudowa -------------------------------------------------------------------

func test_tech_g32() -> bool:
	assert_eq(TechTree.age("G32"), 2, "epoka III")
	assert_eq(TechTree.branch("G32"), TechTree.Branch.ECONOMY, "Gospodarka")
	assert_true(TechTree.is_key("G32"), "★")
	assert_eq(TechTree.tech_name("G32"), "Mennica", "nazwa")
	assert_eq(TechTree.requires("G32"), ["G31", "G23"] as Array[String], "wymaga G31 i G23")
	assert_eq(Ages.transition_techs(2), ["A12", "G32"] as Array[String], "warunek przejścia III → IV")
	assert_true(ResearchConfig.GOLD_TECHS.has("G32"), "łańcuch złota")
	assert_eq(ResearchConfig.gold_surcharge("G32"), 100, "dopłata epoki III: 100 zł")
	assert_eq(ResearchConfig.tech_cost("G32"), [7020, 3510, 3510, 100] as Array[int], "koszt G32 z dopłatą")
	assert_eq(_research(["G31", "G23"]).check("G32", 2), Research.Result.OK, "do zbadania w epoce III")
	assert_eq(_research(["G31"]).check("G32", 2), Research.Result.MISSING_REQUIREMENTS, "bez G23 nie")
	assert_eq(_research(["G31", "G23"]).check("G32", 1), Research.Result.WRONG_AGE, "w epoce II nie")
	return true


## Poziom 7 to Mennica: nazwa, technologia poziomu, nazwa w kolejce.
func test_rename_at_level_seven() -> bool:
	assert_eq(BuildingTypes.MINT_LEVEL, BuildConfig.GOLD_LEVELS_PER_AGE * 2 + 1, "pierwszy poziom budynku złota epoki III")
	assert_eq(BuildingTypes.name_of(K.GOLD_FOUNDRY, null, 6), "Odlewnia złota", "poziom 6: Odlewnia")
	assert_eq(BuildingTypes.name_of(K.GOLD_FOUNDRY, null, 7), "Mennica", "poziom 7: Mennica")
	assert_eq(BuildingTypes.name_of(K.GOLD_FOUNDRY, null, 12), "Mennica", "dalej Mennica")
	assert_eq(BuildingTypes.short_name_of(K.GOLD_FOUNDRY, 6), "Sztaby", "krótka nazwa Odlewni")
	assert_eq(BuildingTypes.short_name_of(K.GOLD_FOUNDRY, 7), "Mennica", "krótka nazwa Mennicy")
	assert_true(PixelFont.text_width(BuildingTypes.MINT_NAME) <= 57, "krótka nazwa mieści się na kafelku")
	assert_eq(BuildingTypes.name_of(K.GOLD_MINE, null, 7), "Kopalnia złota", "inne budynki złota bez zmian")
	assert_eq(BuildConfig.level_techs(K.GOLD_FOUNDRY, 7), ["G32"] as Array[String], "przebudowa na Mennicę wymaga G32")
	assert_true(BuildConfig.level_techs(K.GOLD_FOUNDRY, 6).is_empty(), "poziom 6 bez technologii")
	assert_true(BuildConfig.level_techs(K.GOLD_FOUNDRY, 8).is_empty(), "poziom 8 już bez")
	assert_eq(BuildConfig.short_level(K.GOLD_FOUNDRY, 7), "III.1", "poziom 7 to III.1")
	assert_eq(BuildConfig.level_status(K.GOLD_FOUNDRY, 9), "poziom 3/3, epoka III", "karta")
	return true


## Przebudowa 6 → 7: bez G32 NEEDS_TECH z podpowiedzią, z G32 zlecenie, a potem budynek rośnie dalej z Dworem.
func test_upgrade_needs_g32_and_keeps_growing() -> bool:
	var no_g32 := _research(["G31", "G23"])
	var grid := _grid(15)
	var id := grid.place_kind(_free_cell(grid, K.GOLD_FOUNDRY), K.GOLD_FOUNDRY, 6)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0, no_g32), BuildQueue.Result.NEEDS_TECH, "bez G32 nie")
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.upgrade_needs(K.GOLD_FOUNDRY, 6, 15, false, no_g32), "Wymaga: G32 Mennica", "karta mówi o G32")
	var r := _research(["G31", "G23", "G32"])
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0, r), BuildQueue.Result.OK, "z G32 przebudowa")
	assert_eq(q.orders[0].level, 7, "zlecenie na poziom 7")
	q.update(T0 + 30 * DAY, grid, _rich_economy(), r)
	assert_eq(grid.levels[id], 7, "Mennica gotowa")
	assert_eq(BuildConfig.max_level(K.GOLD_FOUNDRY, Ages.total_level(2, 5)), 9, "Dwór III: do 9")
	assert_eq(BuildConfig.max_level(K.GOLD_FOUNDRY, Ages.total_level(3, 5)), 12, "Dwór IV: do 12")
	assert_eq(BuildConfig.max_level(K.GOLD_FOUNDRY, Ages.MAX_TOTAL_LEVEL), 15, "do końca epoki V jak każdy budynek złota")
	assert_true(not BuildConfig.LAST_LEVEL.has(K.GOLD_FOUNDRY), "bez granicy poziomu 6")
	assert_eq(BuildConfig.build_ages(K.GOLD_FOUNDRY, Ages.total_level(3, 5), r), [1] as Array[int],
			"nowa stawia się dalej od epoki II (od poziomu 4)")
	return true


## Złoto za poziomy Mennicy jak każdego budynku złota: złoto Odlewni ×2,5 na epokę.
func test_gold_per_level() -> bool:
	var gold: Array[int] = []
	for level in range(7, 13):
		gold.append(BuildConfig.gold_level_cost(K.GOLD_FOUNDRY, level))
	assert_eq(gold, [125, 250, 375, 312, 625, 937] as Array[int], "epoka III i IV")
	assert_eq(BuildConfig.cost(K.GOLD_FOUNDRY, 7), [1035, 690, 460, 125] as Array[int], "poziom 7 (III.1)")
	assert_eq(BuildConfig.cost(K.GOLD_FOUNDRY, 9), [1755, 1170, 780, 375] as Array[int], "poziom 9 (III.3)")
	return true


## Przejście III → IV wymaga G32, ale zamek już w epoce IV nic nie traci (klient sprawdza tylko przebudowę Dworu).
func test_transition_rule() -> bool:
	var no_g32 := _research(["O1", "G1", "A7", "G30", "G6", "G31", "A12"])
	assert_true(not Ages.can_advance(15, no_g32), "Dwór III.5 bez G32: nie wolno")
	assert_eq(Ages.transition_missing(15, no_g32), PackedStringArray(["G32 Mennica"]), "brakuje tylko G32")
	assert_eq(BuildConfig.level_techs(K.MANOR, 20), ["A12", "G32"] as Array[String], "przebudowa Dworu na IV")
	var all := _research(["O1", "G1", "A7", "G30", "G6", "G31", "A12", "G32"])
	assert_true(Ages.can_advance(15, all), "z G32 wolno")
	var grid := _grid(15)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, no_g32), BuildQueue.Result.NEEDS_TECH,
			"przebudowa na IV bez G32 niedostępna")
	assert_true(q.upgrade_hint(grid, grid.manor_id(), no_g32).contains("G32"), "podpowiedź mówi o Mennicy")
	# zamek, który już jest w epoce IV, rośnie dalej bez G32 (G32 sprawdza tylko nowe przejście III → IV)
	var age_four := _grid(20)
	var tower := age_four.place_kind(_free_cell(age_four, K.TOWER), K.TOWER, 15)
	assert_eq(q.order_upgrade(age_four, _rich_economy(), tower, T0, no_g32), BuildQueue.Result.OK,
			"epoka IV bez G32: budynki rosną dalej")
	return true


# --- Złoto Kopalni -----------------------------------------------------------------------------

func test_bonus_by_level() -> bool:
	assert_eq(GoldMine.MINT_GOLD, 2, "+2 zł na cykl")
	assert_eq([GoldMine.foundry_bonus(0), GoldMine.foundry_bonus(4), GoldMine.foundry_bonus(6)], [0, 1, 1], "Odlewnia")
	assert_eq([GoldMine.foundry_bonus(7), GoldMine.foundry_bonus(15)], [2, 2], "Mennica")
	var grid := _grid(15)
	var id := grid.place_kind(_free_cell(grid, K.GOLD_FOUNDRY), K.GOLD_FOUNDRY, 6)
	assert_eq(GoldMine.bonus_of(grid), GoldMine.FOUNDRY_GOLD, "Odlewnia 6: +1")
	grid.levels[id] = 7
	assert_eq(GoldMine.bonus_of(grid), GoldMine.MINT_GOLD, "Mennica: +2")
	assert_eq([GoldMine.gold_per_cycle(1), GoldMine.gold_per_cycle(1, 2)], [2, 4], "poziom 1: 4 zł zamiast 2")
	assert_eq(GoldMine.gold_per_cycle(9, 2), 10, "poziom 9: 8 zł wzoru i 2 zł Mennicy")
	assert_eq(GoldMine.gold_per_day(3, 2), 12, "na dobę: 3 cykle po 4 zł")
	assert_eq(GoldMine.gold_max(), 30 * 16 * 120 / 100, "pełna skrzynia z Kantorem (#1040): poziom 15 z Mennicą i Bankiem (#1041)")
	return true


## Ten sam rachunek co `public.tax_status` z premią Mennicy: pełne cykle po 4 zł, limit 7 dób, deterministyczny.
func test_pending_with_mint() -> bool:
	assert_eq(GoldMine.pending(6, 2 * DAY, T0, 1, T0 + DAY + HOUR, 2), [10, 3 * DAY] as Array[int],
			"6 zł zamknięte i cykl po 4 zł (jak pgTAP)")
	for level in range(1, GoldMine.MAX_LEVEL + 1):
		var a := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 3 * DAY + level * HOUR, GoldMine.MINT_GOLD)
		var b := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 3 * DAY + level * HOUR, GoldMine.MINT_GOLD)
		assert_eq(a, b, "poziom %d deterministyczny" % level)
		assert_true(a[0] <= 3 + GoldMine.gold_max(), "poziom %d w granicy złota" % level)
	return true


func test_status_and_card() -> bool:
	var top := GoldMine.gold_per_cycle(GoldMine.MAX_LEVEL, GoldMine.MINT_GOLD)
	assert_true(TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_rate": top}], 0) != null,
			"stawka najwyższego poziomu z Mennicą przyjęta")
	assert_true(TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_rate": top + 1}], 0) == null,
			"ponad nią odrzucona")
	assert_true(TaxNet.mine_card_info(null, 1, 0, true, 2).begins_with("Skrzynia: +4 zł co"), "karta przed zegarem")
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.card_output(K.GOLD_FOUNDRY, 7, null, 2, 2, 1),
			[[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+2/cykl kopalni"]], "karta Mennicy: +2")
	assert_eq(main.card_output(K.GOLD_FOUNDRY, 6, null, 2, 1, 1),
			[[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+1/cykl kopalni"]], "karta Odlewni: +1")
	assert_eq(main.card_output(K.GOLD_MINE, 3, null, 2, 2), [[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+12/24 h"]],
			"karta Kopalni z Mennicą")
	return true


## Rysunek w kodzie: każdy poziom Mennicy narysowany, deterministyczny, inny niż Odlewnia i niż niższe poziomy.
func test_art_is_drawn_and_deterministic() -> bool:
	var seen := {}
	for level in [6, 7, 8, 9, 10]:
		var a := BuildingArt.make_image(K.GOLD_FOUNDRY, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.GOLD_FOUNDRY, level, BuildingTypes.State.INTACT)
		assert_true(not a.is_invisible(), "poziom %d narysowany" % level)
		assert_eq(a.get_data(), b.get_data(), "poziom %d deterministyczny" % level)
		assert_true(not seen.has(a.get_data()), "poziom %d różni się od niższych" % level)
		seen[a.get_data()] = true
	# prasa menniczna zamiast pieca: piksel tygla Odlewni (żar) na Mennicy jest stemplem z drewna
	var foundry := BuildingArt.make_image(K.GOLD_FOUNDRY, 6, BuildingTypes.State.INTACT)
	var mint := BuildingArt.make_image(K.GOLD_FOUNDRY, 7, BuildingTypes.State.INTACT)
	assert_true(foundry.get_pixel(13, 4) != mint.get_pixel(13, 4), "inny rekwizyt niż Odlewnia")
	return true


# --- Serwer --------------------------------------------------------------------------------------

func test_server_knows_mint() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var k := K.GOLD_FOUNDRY
	# przebudowa na Mennicę i granica poziomów
	assert_true(sql.contains("where n.kind = %d and n.level >= %d" % [k, BuildingTypes.MINT_LEVEL])
			and sql.contains("@> '[\"%s\"]'::jsonb" % BuildConfig.MINT_LEVEL_TECHS[0]), "poziom 7 wymaga G32")
	assert_true(sql.contains("b.kind = %d and b.level between 1 and %d) then" % [k, BuildConfig.start_level(k) - 1])
			and not sql.contains("b.level > 6"), "bez granicy poziomu 6")
	assert_true(sql.contains("when b.kind in (%d, %d) then %d * ((v_manor - 1) / %d + 1)" % [K.GOLD_MINE, k,
			BuildConfig.GOLD_LEVELS_PER_AGE, Ages.LEVELS_PER_AGE]), "3 poziomy na epokę Dworu")
	# premia
	assert_true(sql.contains("max(case when b.level >= %d then %d when b.level >= 1 then %d else 0 end)" % [
			BuildingTypes.MINT_LEVEL, GoldMine.MINT_GOLD, GoldMine.FOUNDRY_GOLD]), "`private.mine_bonus`: Mennica i Odlewnia")
	assert_true(sql.contains("check (mine_bonus between 0 and %d)" % GoldMine.MINT_GOLD), "granica premii w tabeli")
	assert_true(sql.contains("MINT_GOLD = %d zł na cykl" % GoldMine.MINT_GOLD), "premia w komentarzu")
	# przejście III → IV tylko dla zamku, który go jeszcze nie zrobił
	assert_true(sql.contains("TRANSITION_TECHS III → IV = %s" % JSON.stringify(Ages.transition_techs(2)).replace(",", ", ")),
			"przejście w komentarzu")
	assert_true(sql.contains("n.kind = %d and n.level >= %d" % [K.MANOR, Ages.total_level(3, 1)])
			and sql.contains("@> '[\"G32\"]'::jsonb"), "nowy Dwór epoki IV wymaga G32")
	assert_true(sql.contains("@> '[\"A12\"]'::jsonb) then\n    return 'age_locked'"), "`age_locked` dalej z samą A12")
	# drzewko i koszt
	var cost := ResearchConfig.tech_cost("G32")
	assert_true(sql.contains("\"G32\": [%d, %d, %d, %d, %d]" % [cost[0], cost[1], cost[2], cost[3],
			ResearchConfig.tech_time_ms("G32")]), "`private.research_tech`: G32 z dopłatą")
	assert_true(sql.contains("\"G32\": [%d, %s]" % [TechTree.age("G32"), JSON.stringify(TechTree.requires("G32")).replace(",", ", ")]),
			"`private.tech_tree`: G32")
	var pgtap := FileAccess.get_file_as_string(PGTAP)
	assert_true(pgtap.contains("'obcy gracz nie widzi cudzej Mennicy'") and pgtap.contains("'gracz nie ustawia premii'"),
			"pgTAP: właściciel tak, obcy nie")
	assert_true(pgtap.contains("'przebudowa na Mennicę w kolejce bez G32 odrzucona'")
			and pgtap.contains("'pierwszy zapis zamku (INSERT) w epoce IV bez G32 odrzucony'"), "pgTAP: kolejka i INSERT")
	return true
