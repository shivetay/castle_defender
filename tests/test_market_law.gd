extends TestCase
## Prawo targowe (G7, #449, ADR 0148): technologia epoki III (wymaga G5, bez ★), +2% złota Poborcy podatkowego i Kopalni
## złota, dodawane do podatku i Banku, i trzecie wymaganie G15. Złoto liczy serwer (`*_market_law.sql`:
## `private.market_percent`, `castle_tax.bank_percent`). Te same liczby pilnuje pgTAP `market_law_test.sql`.

const T0 := 1_700_000_000_000
const HOUR := 3600 * 1000
const DAY := 24 * HOUR
const MIGRATION := "res://supabase/migrations/20270307100000_market_law.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func test_tech_g7() -> bool:
	assert_eq(TechTree.age("G7"), 2, "epoka III")
	assert_eq(TechTree.branch("G7"), TechTree.Branch.ECONOMY, "Gospodarka")
	assert_eq(TechTree.tech_name("G7"), "Prawo targowe", "nazwa")
	assert_eq(TechTree.requires("G7"), ["G5"] as Array[String], "wymaga G5")
	assert_true(not TechTree.is_key("G7") and not TechTree.is_leveled("G7") and not TechTree.is_doctrine("G7"),
			"bez ★ i bez poziomów")
	assert_eq(ResearchConfig.tech_cost("G7")[EconomyConfig.Res.GOLD], 0, "bez złota (ADR 0175)")
	assert_eq(_research(["G5"]).check("G7", 2), Research.Result.OK, "do zbadania w epoce III")
	assert_eq(_research([]).check("G7", 2), Research.Result.MISSING_REQUIREMENTS, "bez G5 nie")
	assert_eq(_research(["G5"]).check("G7", 1), Research.Result.WRONG_AGE, "w epoce II nie")
	# stała tabela efektów nie formatuje liczby: test łapie rozjazd ze stałą
	assert_true(TechTree.effect("G7").contains("+%d%%" % TaxCollector.MARKET_PERCENT), "efekt G7")
	return true


func test_bank_needs_g7() -> bool:
	assert_eq(_research(["G33", "G13"]).check("G15", 4), Research.Result.MISSING_REQUIREMENTS, "G15 bez G7 nie")
	assert_eq(_research(["G33", "G13", "G7"]).check("G15", 4), Research.Result.OK, "G15 z G7")
	return true


## Premie dodają się: podatek 10, Bank 20 i G7 2 to 132%.
func test_tax_gold() -> bool:
	assert_eq(TaxCollector.gold_cents(1, 2, 0, false, true), 306, "epoka III: 3,06 zł na dobę")
	assert_eq(TaxCollector.gold_cents(1, 4, 10, true, true), 5 * 132, "podatek, Bank i G7")
	assert_eq(TaxCollector.pending(0, 0, T0, 2, T0 + 7 * DAY, 0, 60, false, false, true), [22, 7, 2] as Array[int],
			"21,42 zł i 60 setnych z poprzedniego rachunku")
	assert_eq(TaxCollector.pending(0, 0, T0, 2, T0 + 7 * DAY), [21, 7, 0] as Array[int], "bez G7 jak dotąd")
	return true


func test_mine_gold() -> bool:
	assert_eq(GoldMine.gold_cents(1, 9, GoldMine.MINT_GOLD, false, true), 1020, "10,20 zł na cykl")
	assert_eq(GoldMine.gold_cents(1, 13, GoldMine.MINT_GOLD, true, true), 14 * 122, "Bank i G7")
	assert_eq(GoldMine.pending(0, 0, T0, 9, T0 + 5 * 8 * HOUR, GoldMine.MINT_GOLD, false, false, 0, true),
			[51, 40 * HOUR] as Array[int], "5 cykli: 50 zł × 102%")
	return true


## Pełna skrzynia ze wszystkimi premiami mieści się w granicy, którą przyjmuje telefon.
func test_limits() -> bool:
	var mine := GoldMine.pending(0, 0, T0, GoldMine.MAX_LEVEL, T0 + 20 * DAY, GoldMine.MINT_GOLD, true, true, 99, true)
	var tax := TaxCollector.pending(0, 0, T0, 5, T0 + 20 * DAY, TaxCollector.MAX_PERCENT, 99, true, true, true)
	assert_eq(mine[0], GoldMine.gold_max(), "Kopalnia: najwięcej złota to granica")
	assert_eq(tax[0], TaxNet.GOLD_MAX, "Poborca: najwięcej złota to granica")
	assert_true(TaxNet.parse_status([{"gold": tax[0], "days": 10, "cap_days": 10, "rate": 6, "mine_gold": mine[0]}], 0) != null,
			"pełna skrzynia przyjęta")
	return true


func test_server_knows_market_law() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("p_castle -> 'research' -> 'done' @> '[\"G7\"]'::jsonb then %d else 0 end" % TaxCollector.MARKET_PERCENT),
			"`private.market_percent`")
	assert_true(sql.contains("check (bank_percent in (0, %d, %d, %d))" % [TaxCollector.MARKET_PERCENT,
			TaxCollector.BANK_PERCENT, TaxCollector.BANK_PERCENT + TaxCollector.MARKET_PERCENT]), "ograniczenie kolumny")
	for code: String in ["G7", "G15"]:
		assert_true(sql.contains("\"%s\": [%d, %s]" % [code, TechTree.age(code),
				JSON.stringify(TechTree.requires(code)).replace(",", ", ")]), "`private.tech_tree`: %s" % code)
	return true
