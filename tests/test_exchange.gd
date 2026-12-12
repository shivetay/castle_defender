extends TestCase
## Kantor (#1040, spec #1035, ADR 0148): budynek złota 2×2 od epoki IV (poziom 10) z technologią G33 Bankowość (★ IV → V,
## wymaga G32 i G12, dopłata 200 zł), jeden na zamek, 3 poziomy na epokę Dworu (od poziomu 13 Bank z G15,
## #1041, test_bank). Gotowy powiększa wspólną skrzynię Poborcy i Kopalni złota z 7 do 10 dób, a liczy to serwer
## (`*_exchange.sql`: `private.chest_days`, `castle_tax.chest_days`). Te same liczby pilnuje pgTAP `exchange_test.sql`.

const K := BuildingTypes.Kind
const T0 := 1_700_000_000_000
const HOUR := 3600 * 1000
const DAY := 24 * HOUR
const MIGRATION := "res://supabase/migrations/20270131100000_exchange.sql"
const PGTAP := "res://supabase/tests/database/exchange_test.sql"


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


# --- Technologia i budynek -----------------------------------------------------------------------

func test_tech_g33() -> bool:
	assert_eq(TechTree.age("G33"), 3, "epoka IV")
	assert_eq(TechTree.branch("G33"), TechTree.Branch.ECONOMY, "Gospodarka")
	assert_true(TechTree.is_key("G33"), "★")
	assert_eq(TechTree.tech_name("G33"), "Bankowość", "nazwa")
	assert_eq(TechTree.requires("G33"), ["G32", "G12"] as Array[String], "wymaga G32 i G12")
	assert_eq(Ages.transition_techs(3), ["O14", "G33"] as Array[String], "warunek przejścia IV → V")
	assert_true(ResearchConfig.GOLD_TECHS.has("G33"), "łańcuch złota")
	assert_eq(ResearchConfig.gold_surcharge("G33"), 200, "dopłata epoki IV: 200 zł")
	assert_eq(ResearchConfig.tech_cost("G33"), [27000, 13500, 13500, 200] as Array[int], "koszt G33 z dopłatą")
	assert_eq(_research(["G32", "G12"]).check("G33", 3), Research.Result.OK, "do zbadania w epoce IV")
	assert_eq(_research(["G32"]).check("G33", 3), Research.Result.MISSING_REQUIREMENTS, "bez G12 nie")
	assert_eq(_research(["G32", "G12"]).check("G33", 2), Research.Result.WRONG_AGE, "w epoce III nie")
	return true


func test_building() -> bool:
	assert_eq(K.EXCHANGE, 55, "rodzaj 55 jak na serwerze")
	assert_eq(BuildingTypes.name_of(K.EXCHANGE), "Kantor", "nazwa")
	assert_eq(BuildingTypes.short_name_of(K.EXCHANGE), "Kantor", "krótka nazwa")
	assert_eq(BuildingTypes.size_of(K.EXCHANGE), Vector2i(2, 2), "2×2")
	assert_true(BuildingTypes.one_per_castle(K.EXCHANGE), "jeden na zamek")
	assert_true(BuildingTypes.CATEGORIES[BuildingTypes.Category.ECONOMY].has(K.EXCHANGE), "w Gospodarce")
	assert_true(BuildingTypes.BUILD_BAR.has(K.EXCHANGE), "na pasku budowy")
	assert_eq(BuildConfig.required_tech(K.EXCHANGE), "G33", "wymaga G33")
	assert_true(BuildConfig.is_gold_building(K.EXCHANGE), "budynek złota")
	assert_eq(BuildConfig.start_level(K.EXCHANGE), 10, "stoi od poziomu 10 (IV.1)")
	assert_eq(BuildConfig.build_ages(K.EXCHANGE, Ages.total_level(3, 1), _research(["G33"])), [3] as Array[int],
			"stawia się od epoki IV")
	assert_true(BuildConfig.build_ages(K.EXCHANGE, Ages.total_level(2, 5), _research(["G33"])).is_empty(),
			"w epoce III jeszcze nie")
	assert_true(BuildPanel.DESCRIPTIONS.has(K.EXCHANGE), "opis w panelu budowy")
	# stałe tabele (opis w panelu, efekt G33) nie formatują liczby: test łapie rozjazd z EXCHANGE_CAP_DAYS
	var days := "%d dób" % TaxCollector.EXCHANGE_CAP_DAYS
	assert_true((BuildPanel.DESCRIPTIONS[K.EXCHANGE] as String).contains(days), "opis w panelu: pojemność skrzyni")
	assert_true(TechTree.effect("G33").contains(days), "efekt G33: pojemność skrzyni")
	var grid := _grid(16)
	var q := BuildQueue.new()
	var cell := _free_cell(grid, K.EXCHANGE)
	assert_eq(q.order_build(grid, _rich_economy(), cell, K.EXCHANGE, T0, _research(["G32", "G12"])),
			BuildQueue.Result.NEEDS_TECH, "bez G33 nie")
	assert_eq(q.order_build(grid, _rich_economy(), cell, K.EXCHANGE, T0, _research(["G33"])), BuildQueue.Result.OK,
			"z G33 stawia się")
	return true


## 3 poziomy na epokę: w epoce IV 10–12, a poziom 13 (epoka V) to już Bank z G15 (#1041, test_bank).
func test_levels() -> bool:
	assert_eq(BuildConfig.max_level(K.EXCHANGE, Ages.total_level(3, 5)), 12, "Dwór IV: do 12")
	assert_eq(BuildConfig.max_level(K.EXCHANGE, Ages.MAX_TOTAL_LEVEL), 15, "Dwór V: do 15 (Bank, #1041)")
	assert_eq(BuildConfig.short_level(K.EXCHANGE, 10), "IV.1", "poziom 10 to IV.1")
	assert_eq(BuildConfig.level_status(K.EXCHANGE, 12), "poziom 3/3, epoka IV", "karta")
	var r := _research(["G33"])
	var grid := _grid(20)
	var id := grid.place_kind(_free_cell(grid, K.EXCHANGE), K.EXCHANGE, 11)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0, r), BuildQueue.Result.OK, "poziom 12")
	q.update(T0 + 30 * DAY, grid, _rich_economy(), r)
	assert_eq(grid.levels[id], 12, "poziom 12 gotowy")
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0 + 30 * DAY, r), BuildQueue.Result.NEEDS_MANOR,
			"Dwór IV: poziom 13 (Bank) dopiero w epoce V")
	return true


## Złoto za poziom jak każdego budynku złota: 30/60/90 w skali epoki I, ×2,5 na epokę.
func test_gold_per_level() -> bool:
	var gold: Array[int] = []
	for level in range(10, 13):
		gold.append(BuildConfig.gold_level_cost(K.EXCHANGE, level))
	assert_eq(gold, [467, 937, 1405] as Array[int], "epoka IV")
	assert_eq(BuildConfig.cost(K.EXCHANGE, 10), [2500, 2000, 1000, 467] as Array[int], "poziom 10 (IV.1)")
	assert_eq(BuildConfig.cost(K.EXCHANGE, 12), [4000, 3200, 1600, 1405] as Array[int], "poziom 12 (IV.3)")
	return true


## Przejście IV → V wymaga G33, ale zamek już w epoce V nic nie traci (klient sprawdza tylko przebudowę Dworu).
func test_transition_rule() -> bool:
	assert_eq(BuildConfig.level_techs(K.MANOR, Ages.total_level(4, 1)), ["O14", "G33"] as Array[String],
			"przebudowa Dworu na V wymaga O14 i G33")
	var no_g33 := _research(["O1", "G1", "A7", "G30", "G6", "G31", "A12", "G32", "O14"])
	var age_five := _grid(21)
	var tower := age_five.place_kind(_free_cell(age_five, K.TOWER), K.TOWER, 20)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(age_five, _rich_economy(), tower, T0, no_g33), BuildQueue.Result.OK,
			"epoka V bez G33: budynki rosną dalej")
	return true


# --- Skrzynia -----------------------------------------------------------------------------------

func test_cap_days() -> bool:
	assert_eq([TaxCollector.cap_days(false), TaxCollector.cap_days(true)], [7, 10], "7 dób, z Kantorem 10")
	assert_eq([GoldMine.cap_ms(false), GoldMine.cap_ms(true)], [7 * DAY, 10 * DAY], "ten sam czas dla Kopalni")
	var grid := _grid(16)
	assert_true(not GoldMine.has_exchange(grid), "bez Kantora")
	var id := grid.place_kind(_free_cell(grid, K.EXCHANGE), K.EXCHANGE, 0)
	assert_true(not GoldMine.has_exchange(grid), "plac budowy jeszcze nie")
	grid.levels[id] = 10
	assert_true(GoldMine.has_exchange(grid), "gotowy Kantor")
	return true


## Poborca: 12 dób bez odbioru to 7 dób bez Kantora i 10 z Kantorem; doby zamknięte ponad 7 po utracie Kantora zostają.
func test_tax_cap_with_exchange() -> bool:
	assert_eq(TaxCollector.pending(0, 0, T0, 3, T0 + 12 * DAY + HOUR), [28, 7, 0] as Array[int], "7 dób po 4 zł")
	assert_eq(TaxCollector.pending(0, 0, T0, 3, T0 + 12 * DAY + HOUR, 0, 0, true), [40, 10, 0] as Array[int],
			"z Kantorem 10 dób po 4 zł")
	assert_eq(TaxCollector.pending(36, 9, T0, 3, T0 + 5 * DAY, 0, 0, false), [36, 9, 0] as Array[int],
			"po utracie Kantora 9 dób zostaje, nic nie dochodzi")
	assert_eq(TaxCollector.pending(36, 9, T0, 3, T0 + 5 * DAY, 0, 0, true), [40, 10, 0] as Array[int],
			"z Kantorem dochodzi do 10")
	return true


## Kopalnia: poziom 3 (cykl 8 h, 2 zł) przez 12 dób to 21 cykli bez Kantora i 30 z Kantorem.
func test_mine_cap_with_exchange() -> bool:
	assert_eq(GoldMine.pending(0, 0, T0, 3, T0 + 12 * DAY), [42, 7 * DAY] as Array[int], "21 cykli po 2 zł")
	assert_eq(GoldMine.pending(0, 0, T0, 3, T0 + 12 * DAY, 0, true), [60, 10 * DAY] as Array[int], "30 cykli z Kantorem")
	assert_eq(GoldMine.pending(54, 9 * DAY, T0, 3, T0 + 5 * DAY, 0, false), [54, 9 * DAY] as Array[int],
			"po utracie Kantora czas ponad 7 dób zostaje")
	return true


func test_pending_is_deterministic() -> bool:
	for level in range(1, GoldMine.MAX_LEVEL + 1):
		var a := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 11 * DAY + level * HOUR, GoldMine.MINT_GOLD, true)
		var b := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 11 * DAY + level * HOUR, GoldMine.MINT_GOLD, true)
		assert_eq(a, b, "poziom %d deterministyczny" % level)
		assert_true(a[0] <= 3 + GoldMine.gold_max() and a[1] <= GoldMine.cap_ms(true), "poziom %d w granicy" % level)
	var t1 := TaxCollector.pending(5, 2, T0, 4, T0 + 20 * DAY, 10, 50, true)
	var t2 := TaxCollector.pending(5, 2, T0, 4, T0 + 20 * DAY, 10, 50, true)
	assert_eq(t1, t2, "Poborca deterministyczny")
	assert_true(t1[0] <= TaxNet.GOLD_MAX, "w granicy złota Poborcy")
	return true


func test_status_and_card() -> bool:
	var s := TaxNet.parse_status([{"gold": 50, "days": 10, "cap_days": 10, "rate": 5}], 0)
	assert_true(s != null and s.cap_days == 10 and s.is_full(), "skrzynia z Kantorem: 10 dób, pełna")
	var part := TaxNet.parse_status([{"gold": 40, "days": 8, "cap_days": 10, "rate": 5}], 0)
	assert_true(part != null and not part.is_full(), "8 dób z Kantorem: jeszcze nie pełna")
	var old := TaxNet.parse_status([{"gold": 4, "days": 7, "rate": 1}], 0)
	assert_true(old != null and old.cap_days == 7 and old.is_full(), "starszy serwer: 7 dób")
	assert_true(TaxNet.parse_status([{"gold": 4, "days": 2, "cap_days": 8, "rate": 1}], 0) == null,
			"nieznana pojemność odrzucona")
	assert_true(TaxNet.parse_status([{"gold": 0, "days": 0, "rate": 1, "mine_gold": GoldMine.gold_max()}], 0) != null,
			"pełna skrzynia Kopalni z Kantorem przyjęta")
	assert_eq(TaxNet.parse_claim({"gold": 40, "days": 10}), {"gold": 40, "days": 10}, "odbiór 10 dób")
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.card_output(K.EXCHANGE, 10), [[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "skrzynia 10 dób"]],
			"karta Kantora")
	assert_true(main.card_output(K.EXCHANGE, 0).is_empty(), "plac budowy nic")
	return true


## Rysunek w kodzie: każdy poziom Kantora narysowany, deterministyczny i inny niż Odlewnia złota.
func test_art_is_drawn_and_deterministic() -> bool:
	var seen := {}
	for level in [10, 11, 12]:
		var a := BuildingArt.make_image(K.EXCHANGE, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.EXCHANGE, level, BuildingTypes.State.INTACT)
		assert_true(not a.is_invisible(), "poziom %d narysowany" % level)
		assert_eq(a.get_data(), b.get_data(), "poziom %d deterministyczny" % level)
		assert_true(not seen.has(a.get_data()), "poziom %d różni się od niższych" % level)
		seen[a.get_data()] = true
	var foundry := BuildingArt.make_image(K.GOLD_FOUNDRY, 10, BuildingTypes.State.INTACT)
	assert_true(foundry.get_data() != BuildingArt.make_image(K.EXCHANGE, 10, BuildingTypes.State.INTACT).get_data(),
			"inny rysunek niż Mennica")
	return true


# --- Serwer --------------------------------------------------------------------------------------

func test_server_knows_exchange() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var k := K.EXCHANGE
	# budynek
	assert_true(sql.contains("\"%d\": %s}" % [k, str(BuildConfig.BASE_COST[k])]), "koszt w `private.build_cost`")
	assert_true(sql.contains("\"%d\": \"G33\"}" % k), "G33 w `private.locked_new_building`")
	assert_true(sql.contains("where b.kind = %d) > 1 then" % k), "drugi Kantor to `bad_building`")
	# granicę poziomu 12 zdjął Bank (#1041) w `*_bank.sql` (test_bank)
	assert_true(sql.contains("b.kind = %d and (b.level between 1 and %d or b.level > 12)" % [k,
			BuildConfig.start_level(k) - 1]), "poziomy 10–12 na serwerze")
	assert_true(sql.contains("when private.gold_building(b.kind) then %d * ((v_manor - 1) / %d + 1)" % [
			BuildConfig.GOLD_LEVELS_PER_AGE, Ages.LEVELS_PER_AGE]), "3 poziomy na epokę Dworu")
	var kinds: Array = BuildConfig.GOLD_LEVEL_GOLD.keys()
	kinds.sort()
	assert_true(sql.contains("p_kind in (%s)" % ", ".join(kinds.map(func(x: int) -> String: return str(x)))),
			"`private.gold_building` zna wszystkie budynki złota")
	assert_true(sql.contains("when p_kind = %d then %d else 1 end" % [k, BuildConfig.start_level(k)])
			and sql.contains("when b.kind = %d then %d else 1 end" % [k, BuildConfig.start_level(k)]), "start od 10")
	# skrzynia
	assert_true(sql.contains("TAX_CAP_DAYS = %d do EXCHANGE_CAP_DAYS = %d dób" % [TaxCollector.CAP_DAYS,
			TaxCollector.EXCHANGE_CAP_DAYS]), "pojemność w komentarzu")
	@warning_ignore("integer_division")
	assert_true(sql.contains("MINE_CAP_S = %d → %d" % [GoldMine.cap_ms(false) / 1000, GoldMine.cap_ms(true) / 1000]),
			"czas Kopalni w komentarzu")
	assert_true(sql.contains("b.kind = %d and b.level >= 1)\n    then %d else %d end" % [k, TaxCollector.EXCHANGE_CAP_DAYS,
			TaxCollector.CAP_DAYS]), "`private.chest_days`")
	assert_true(sql.contains("check (chest_days in (%d, %d))" % [TaxCollector.CAP_DAYS, TaxCollector.EXCHANGE_CAP_DAYS])
			and sql.contains("check (banked_days between 0 and %d)" % TaxCollector.EXCHANGE_CAP_DAYS)
			and sql.contains("check (mine_banked_s between 0 and %d)" % (GoldMine.cap_ms(true) / 1000)), "granice kolumn")
	# przejście IV → V tylko dla zamku, który go jeszcze nie zrobił
	assert_true(sql.contains("TRANSITION_TECHS IV → V = %s" % JSON.stringify(Ages.transition_techs(3)).replace(",", ", ")),
			"przejście w komentarzu")
	assert_true(sql.contains("n.kind = %d and n.level >= %d" % [K.MANOR, Ages.total_level(4, 1)])
			and sql.contains("@> '[\"G33\"]'::jsonb"), "nowy Dwór epoki V wymaga G33")
	assert_true(sql.contains("@> '[\"O14\"]'::jsonb) then\n    return 'age_locked'"), "`age_locked` dalej z samą O14")
	# drzewko, koszt i złoto za poziom
	var cost := ResearchConfig.tech_cost("G33")
	assert_true(sql.contains("\"G33\": [%d, %d, %d, %d, %d]" % [cost[0], cost[1], cost[2], cost[3],
			ResearchConfig.tech_time_ms("G33")]), "`private.research_tech`: G33 z dopłatą")
	assert_true(sql.contains("\"G33\": [%d, %s]" % [TechTree.age("G33"), JSON.stringify(TechTree.requires("G33")).replace(",", ", ")]),
			"`private.tech_tree`: G33")
	var pgtap := FileAccess.get_file_as_string(PGTAP)
	assert_true(pgtap.contains("'obcy gracz nie widzi cudzej skrzyni z Kantorem'") and pgtap.contains("'gracz nie ustawia pojemności'"),
			"pgTAP: właściciel tak, obcy nie")
	assert_true(pgtap.contains("'Dwór 20 z przebudową na V w kolejce bez G33 odrzucony'")
			and pgtap.contains("'pierwszy zapis zamku (INSERT) w epoce V bez G33 odrzucony'"), "pgTAP: kolejka i INSERT")
	return true
