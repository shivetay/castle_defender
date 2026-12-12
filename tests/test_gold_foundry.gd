extends TestCase
## Odlewnia złota (#1038, spec #1035, ADR 0148): budynek złota 2×2 od epoki II (poziom 4) z technologią G31 Złotnictwo
## (★ II → III, wymaga G30 i G6, dopłata 50 zł), jedna na zamek, 3 poziomy na epokę Dworu, na razie do poziomu 6 (w epoce
## III stanie się Mennicą, #1039). Gotowa podnosi złoto Kopalni złota o 1 zł na cykl, a liczy to serwer
## (`*_gold_foundry.sql`: `private.mine_bonus`, `castle_tax.mine_bonus`). Te same liczby pilnuje pgTAP
## `gold_foundry_test.sql`.

const K := BuildingTypes.Kind
const T0 := 1_700_000_000_000
const HOUR := 3600 * 1000
const DAY := 24 * HOUR
const MIGRATION := "res://supabase/migrations/20270129100000_gold_foundry.sql"
const PGTAP := "res://supabase/tests/database/gold_foundry_test.sql"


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
	e.amounts.assign([50000, 50000, 50000, 5000])
	return e


# --- Budynek i technologia ---------------------------------------------------------------------

func test_building_table() -> bool:
	assert_eq(K.GOLD_FOUNDRY, 54, "rodzaj 54, za Kopalnią złota (stare zapisy bez zmian)")
	assert_true(K.GOLD_FOUNDRY != K.FOUNDRY, "to nie Odlewnia dział")
	assert_eq(BuildingTypes.NAMES[K.GOLD_FOUNDRY], "Odlewnia złota", "nazwa")
	assert_eq(BuildingTypes.size_of(K.GOLD_FOUNDRY), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.GOLD_FOUNDRY), BuildingTypes.Category.ECONOMY, "zakładka Gospodarka")
	assert_true(BuildingTypes.BUILD_BAR.has(K.GOLD_FOUNDRY), "na pasku budowy")
	assert_true(BuildingTypes.has_levels(K.GOLD_FOUNDRY), "ma poziomy")
	assert_true(BuildingTypes.one_per_castle(K.GOLD_FOUNDRY), "jedna na zamek")
	assert_true(BuildConfig.is_gold_building(K.GOLD_FOUNDRY), "budynek złota")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.GOLD_FOUNDRY]) <= 57, "krótka nazwa mieści się na kafelku")
	assert_true(BuildPanel.DESCRIPTIONS.has(K.GOLD_FOUNDRY), "opis w panelu budowy")
	assert_eq(BuildConfig.required_tech(K.GOLD_FOUNDRY), "G31", "wymaga G31")
	assert_eq(BuildPanel.age_of(K.GOLD_FOUNDRY), 1, "od epoki II")
	assert_eq(BuildConfig.start_level(K.GOLD_FOUNDRY), 4, "staje na poziomie 4 (II.1 budynku złota)")
	assert_eq(BuildQueue.new_level(K.GOLD_FOUNDRY, 2), 4, "od wyższej epoki też od poziomu 4")
	var r := _research(["G31"])
	assert_eq(BuildConfig.build_ages(K.GOLD_FOUNDRY, Ages.total_level(0, 5), r), [] as Array[int], "Dwór I: jeszcze nie")
	assert_eq(BuildConfig.build_ages(K.GOLD_FOUNDRY, Ages.total_level(1, 5), r), [1] as Array[int], "Dwór II: od II")
	assert_eq(BuildConfig.build_ages(K.GOLD_FOUNDRY, Ages.total_level(3, 5), r), [1] as Array[int], "Dwór IV: dalej od II")
	return true


func test_tech_g31() -> bool:
	assert_eq(TechTree.age("G31"), 1, "epoka II")
	assert_eq(TechTree.branch("G31"), TechTree.Branch.ECONOMY, "Gospodarka")
	assert_true(TechTree.is_key("G31"), "★")
	assert_eq(TechTree.requires("G31"), ["G30", "G6"] as Array[String], "wymaga G30 i G6")
	assert_eq(Ages.transition_techs(1), ["G6", "G31"] as Array[String], "warunek przejścia II → III")
	assert_true(not BuildConfig.is_unlocked(K.GOLD_FOUNDRY, _research(["G30", "G6"])), "bez G31 zablokowana")
	assert_true(BuildConfig.is_unlocked(K.GOLD_FOUNDRY, _research(["G31"])), "z G31 odblokowana")
	assert_true(ResearchConfig.GOLD_TECHS.has("G31"), "łańcuch złota")
	assert_eq(ResearchConfig.gold_surcharge("G31"), 50, "dopłata epoki II: 50 zł")
	assert_eq(ResearchConfig.tech_cost("G31"), [1350, 675, 675, 50] as Array[int], "koszt G31 z dopłatą")
	return true


## Przejście II → III wymaga G31, ale zamek już w epoce III nic nie traci (klient sprawdza tylko przebudowę Dworu).
func test_transition_rule() -> bool:
	var no_g31 := _research(["O1", "G1", "A7", "G30", "G6"])
	assert_true(not Ages.can_advance(10, no_g31), "Dwór II.5 bez G31: nie wolno")
	assert_eq(Ages.transition_missing(10, no_g31), PackedStringArray(["G31 Złotnictwo"]), "brakuje tylko G31")
	var all := _research(["O1", "G1", "A7", "G30", "G6", "G31"])
	assert_true(Ages.can_advance(10, all), "z G31 wolno")
	var grid := _grid(10)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), grid.manor_id(), T0, no_g31), BuildQueue.Result.NEEDS_TECH,
			"przebudowa na III bez G31 niedostępna")
	assert_true(q.upgrade_hint(grid, grid.manor_id(), no_g31).contains("G31"), "podpowiedź mówi o Złotnictwie")
	# zamek, który już jest w epoce III, rośnie dalej bez G31 (G31 sprawdza tylko nowe przejście II → III)
	var age_three := _grid(15)
	var tower := age_three.place_kind(_free_cell(age_three, K.TOWER), K.TOWER, 10)
	assert_eq(q.order_upgrade(age_three, _rich_economy(), tower, T0, no_g31), BuildQueue.Result.OK,
			"epoka III bez G31: budynki rosną dalej")
	return true


## Każdy poziom kosztuje złoto: 20/40/60 w skali epoki I, w epoce II ×2,5 (50/100/150).
func test_gold_per_level() -> bool:
	var gold: Array[int] = []
	for level in range(4, 7):
		gold.append(BuildConfig.gold_level_cost(K.GOLD_FOUNDRY, level))
	assert_eq(gold, [50, 100, 150] as Array[int], "złoto poziomów epoki II")
	assert_eq(BuildConfig.cost(K.GOLD_FOUNDRY, 4), [360, 240, 160, 50] as Array[int], "poziom 4 (II.1)")
	assert_eq(BuildConfig.new_cost(K.GOLD_FOUNDRY, 4), BuildConfig.cost(K.GOLD_FOUNDRY, 4), "postawienie: tylko poziom 4")
	assert_eq(BuildConfig.new_time_ms(K.GOLD_FOUNDRY, 4), BuildConfig.time_ms(K.GOLD_FOUNDRY, 4), "czas postawienia")
	return true


## 3 poziomy na epokę, na razie tylko epoka II (4–6); poziom 7 to już Mennica (#1039).
func test_levels() -> bool:
	assert_eq(BuildConfig.max_level(K.GOLD_FOUNDRY, Ages.total_level(1, 5)), 6, "Dwór II: do 6")
	assert_eq(BuildConfig.max_level(K.GOLD_FOUNDRY, Ages.total_level(2, 5)), 6, "Dwór III: dalej do 6")
	assert_eq(BuildConfig.max_level(K.GOLD_FOUNDRY, Ages.MAX_TOTAL_LEVEL), 6, "najwyżej 6")
	assert_eq(BuildConfig.short_level(K.GOLD_FOUNDRY, 4), "II.1", "poziom 4 to II.1")
	assert_eq(BuildConfig.level_status(K.GOLD_FOUNDRY, 6), "poziom 3/3, epoka II", "karta")
	var grid := _grid(15)
	var r := _research(["G31"])
	var q := BuildQueue.new()
	var id := grid.place_kind(_free_cell(grid, K.GOLD_FOUNDRY), K.GOLD_FOUNDRY, 5)
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0, r), BuildQueue.Result.OK, "poziom 6")
	q.update(T0 + 10 * DAY, grid, _rich_economy(), r)
	assert_eq(grid.levels[id], 6, "poziom 6 gotowy")
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0 + 10 * DAY, r), BuildQueue.Result.MAX_LEVEL,
			"poziom 7 jeszcze nie (Mennica, #1039)")
	return true


func test_build_needs_age_two() -> bool:
	var r := _research(["G31"])
	var young := _grid(5)
	var q := BuildQueue.new()
	assert_eq(q.check_build(young, _rich_economy(), _free_cell(young, K.GOLD_FOUNDRY), K.GOLD_FOUNDRY, r),
			BuildQueue.Result.NEEDS_MANOR, "Dwór epoki I: jeszcze nie")
	var grid := _grid(10)
	assert_eq(q.order_build(grid, _rich_economy(), _free_cell(grid, K.GOLD_FOUNDRY), K.GOLD_FOUNDRY, T0, r),
			BuildQueue.Result.OK, "Dwór epoki II: stawia się")
	assert_eq(q.orders[0].level, 4, "od poziomu 4")
	assert_eq(q.check_build(grid, _rich_economy(), _free_cell(grid, K.GOLD_FOUNDRY), K.GOLD_FOUNDRY, r),
			BuildQueue.Result.ONE_PER_CASTLE, "druga nie")
	return true


# --- Złoto Kopalni -----------------------------------------------------------------------------

func test_mine_rate_with_and_without_foundry() -> bool:
	var grid := _grid(10)
	assert_eq(GoldMine.bonus_of(grid), 0, "bez Odlewni")
	var id := grid.place_kind(_free_cell(grid, K.GOLD_FOUNDRY), K.GOLD_FOUNDRY, 0)
	assert_eq(GoldMine.bonus_of(grid), 0, "plac budowy nie")
	grid.levels[id] = 4
	assert_eq(GoldMine.bonus_of(grid), GoldMine.FOUNDRY_GOLD, "gotowa Odlewnia")
	assert_eq(GoldMine.FOUNDRY_GOLD, 1, "+1 zł na cykl")
	assert_eq([GoldMine.gold_per_cycle(1), GoldMine.gold_per_cycle(1, 1)], [2, 3], "poziom 1: 3 zł zamiast 2")
	assert_eq([GoldMine.gold_per_cycle(5), GoldMine.gold_per_cycle(5, 1)], [4, 5], "poziom 5: +1 zł do wzoru poziomu")
	assert_eq(GoldMine.gold_per_cycle(0, 1), 0, "bez Kopalni premia nic nie daje")
	assert_eq([GoldMine.gold_per_day(3), GoldMine.gold_per_day(3, 1)], [6, 9], "na dobę: 3 cykle po 3 zł")
	return true


## Ten sam rachunek co `public.tax_status` z premią: pełne cykle po stawce z premią, limit 7 dób.
func test_pending_with_bonus() -> bool:
	assert_eq(GoldMine.pending(0, 0, T0, 1, T0 + 2 * DAY + 5 * HOUR, 1), [6, 2 * DAY] as Array[int],
			"2 cykle po 24 h po 3 zł")
	assert_eq(GoldMine.pending(4, 2 * DAY, T0, 3, T0 + 10 * DAY + HOUR, 1), [49, 7 * DAY] as Array[int],
			"2 doby zamknięte (4 zł) i 15 cykli po 3 zł do limitu")
	for level in range(1, GoldMine.MAX_LEVEL + 1):
		var a := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 3 * DAY + level * HOUR, 1)
		var b := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 3 * DAY + level * HOUR, 1)
		assert_eq(a, b, "poziom %d deterministyczny" % level)
		assert_true(a[0] <= 3 + GoldMine.gold_max(), "poziom %d w granicy złota" % level)
	return true


func test_status_and_card() -> bool:
	var top := GoldMine.gold_per_cycle(GoldMine.MAX_LEVEL, GoldMine.FOUNDRY_GOLD)
	assert_true(TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_rate": top}], 0) != null,
			"stawka najwyższego poziomu z premią przyjęta")
	assert_true(TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_rate": top + 1}], 0) == null,
			"ponad nią odrzucona")
	assert_true(TaxNet.mine_card_info(null, 1, 0, true, 1).begins_with("Skrzynia: +3 zł co"), "karta przed zegarem z premią")
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.card_output(K.GOLD_MINE, 3, null, 1, 1), [[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+9/24 h"]],
			"karta Kopalni z Odlewnią")
	assert_eq(main.card_output(K.GOLD_FOUNDRY, 4, null, 1, 1, 2),
			[[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+1/cykl kopalni"]], "karta Odlewni z gotową Kopalnią: premia")
	assert_eq(main.card_output(K.GOLD_FOUNDRY, 4, null, 1, 1, 0),
			[[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "bez Kopalni złota"]], "karta Odlewni bez Kopalni: podpowiedź")
	assert_eq(main.card_output(K.GOLD_FOUNDRY, 0), [], "plac budowy nic")
	return true


## Rysunek w kodzie: plac budowy i każdy poziom, ten sam obraz dla tych samych danych, każdy poziom inny.
func test_art_is_drawn_and_deterministic() -> bool:
	var seen := {}
	for level in [0, 4, 5, 6]:
		var a := BuildingArt.make_image(K.GOLD_FOUNDRY, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.GOLD_FOUNDRY, level, BuildingTypes.State.INTACT)
		assert_true(not a.is_invisible(), "poziom %d narysowany" % level)
		assert_eq(a.get_data(), b.get_data(), "poziom %d deterministyczny" % level)
		assert_true(not seen.has(a.get_data()), "poziom %d różni się od niższych" % level)
		seen[a.get_data()] = true
	var mine := BuildingArt.make_image(K.GOLD_MINE, 4, BuildingTypes.State.INTACT)
	assert_true(mine.get_data() != BuildingArt.make_image(K.GOLD_FOUNDRY, 4, BuildingTypes.State.INTACT).get_data(),
			"inna niż Kopalnia złota")
	return true


# --- Serwer --------------------------------------------------------------------------------------

func test_server_knows_gold_foundry() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var k := K.GOLD_FOUNDRY
	assert_true(sql.contains("\"%d\": %s}" % [k, str(BuildConfig.BASE_COST[k])]), "koszt w `private.build_cost`")
	assert_true(sql.contains("\"%d\": \"G31\"}" % k), "G31 w `private.locked_new_building`")
	assert_true(sql.contains("where b.kind = %d) > 1 then" % k), "druga Odlewnia to `bad_building`")
	var last := int(BuildConfig.LAST_LEVEL[k])
	assert_true(sql.contains("b.kind = %d and (b.level between 1 and %d or b.level > %d)" % [k,
			BuildConfig.start_level(k) - 1, last]), "poziomy %d–%d na serwerze" % [BuildConfig.start_level(k), last])
	assert_true(sql.contains("when b.kind in (%d, %d) then %d * ((v_manor - 1) / %d + 1)" % [K.GOLD_MINE, k,
			BuildConfig.GOLD_LEVELS_PER_AGE, Ages.LEVELS_PER_AGE]), "3 poziomy na epokę jak Kopalnia")
	assert_true(sql.contains("when b.kind = %d then %d else 1 end" % [k, BuildConfig.start_level(k)])
			and sql.contains("when p_kind = %d then %d else 1 end as start" % [k, BuildConfig.start_level(k)]),
			"start od poziomu 4 w czasie i bilansie budowy")
	assert_true(sql.contains("p_kind not in (%d, %d)" % [K.GOLD_MINE, k]), "budynki złota bez ulgowego wejścia")
	# premia do Kopalni
	assert_true(sql.contains("b.kind = %d and b.level >= 1)\n    then %d else 0 end" % [k, GoldMine.FOUNDRY_GOLD]),
			"`private.mine_bonus`: gotowa Odlewnia")
	assert_true(sql.contains("check (mine_bonus between 0 and %d)" % GoldMine.FOUNDRY_GOLD), "granica premii w tabeli")
	assert_true(sql.contains("FOUNDRY_GOLD = %d zł na cykl" % GoldMine.FOUNDRY_GOLD), "premia w komentarzu")
	assert_true(sql.contains("else %d + greatest(t.mine_level - %d, 0) + t.mine_bonus end as gold" % [GoldMine.BASE_GOLD,
			GoldMine.BASE_LEVELS]), "`tax_status` z premią")
	assert_true(sql.contains("* (private.mine_gold(t.mine_level) + t.mine_bonus)"), "`claim_tax` z premią")
	assert_true(sql.contains("v_bonus <> t.mine_bonus"), "zmiana premii zamyka okres")
	# przejście II → III tylko dla zamku, który go jeszcze nie zrobił
	assert_true(sql.contains("TRANSITION_TECHS II → III = %s" % JSON.stringify(Ages.transition_techs(1)).replace(",", ", ")),
			"przejście w komentarzu")
	assert_true(sql.contains("n.kind = %d and n.level >= %d" % [K.MANOR, Ages.total_level(2, 1)])
			and sql.contains("@> '[\"G31\"]'::jsonb"), "nowy Dwór epoki III wymaga G31")
	var pgtap := FileAccess.get_file_as_string(PGTAP)
	assert_true(pgtap.contains("'obcy gracz nie widzi cudzej premii'") and pgtap.contains("'anon nie czyta skrzyni'"),
			"pgTAP: właściciel tak, obcy i anon nie")
	return true
