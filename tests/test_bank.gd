extends TestCase
## Bank (#1041, spec #1035, ADR 0148): Kantor od poziomu 13 (epoka V) z technologią G15 Bank i weksle (bez ★, wymaga G33
## i G13, dopłata 400 zł). Gotowy Bank daje +20% złota Poborcy i Kopalni złota (z podatkiem dodawanie: 100 + podatek + 20)
## i obcina łup złota z zamku do 90%. Złoto i łup liczy serwer (`*_bank.sql`: `private.bank_percent`,
## `castle_tax.bank_percent`, `castle_tax.mine_cents`, `public.end_attack`, `private.attack_loot`). Te same liczby pilnuje
## pgTAP `bank_test.sql`.

const K := BuildingTypes.Kind
const T0 := 1_700_000_000_000
const HOUR := 3600 * 1000
const DAY := 24 * HOUR
const MIGRATION := "res://supabase/migrations/20270201100000_bank.sql"
const PGTAP := "res://supabase/tests/database/bank_test.sql"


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
	e.capacities.assign([1000000, 1000000, 1000000, 0])
	e.amounts.assign([500000, 500000, 500000, 50000])
	return e


func _won(percent: int) -> BattleResult:
	var r := BattleResult.new()
	r.won = true
	r.percent = percent
	return r


# --- Technologia i budynek -----------------------------------------------------------------------

func test_tech_g15() -> bool:
	assert_eq(TechTree.age("G15"), 4, "epoka V")
	assert_eq(TechTree.branch("G15"), TechTree.Branch.ECONOMY, "Gospodarka")
	assert_true(not TechTree.is_key("G15"), "bez ★ (nie ma jeszcze przejścia V → VI)")
	assert_eq(TechTree.tech_name("G15"), "Bank i weksle", "nazwa")
	assert_eq(TechTree.requires("G15"), ["G33", "G13"] as Array[String], "wymaga G33 i G13")
	assert_eq(Ages.transition_techs(3), ["O14", "G33"] as Array[String], "przejście IV → V bez zmian")
	assert_true(ResearchConfig.GOLD_TECHS.has("G15"), "łańcuch złota")
	assert_eq(ResearchConfig.gold_surcharge("G15"), 400, "dopłata epoki V: 400 zł")
	assert_eq(ResearchConfig.tech_cost("G15"), [74880, 37440, 37440, 400] as Array[int], "koszt G15 z dopłatą")
	assert_eq(_research(["G33", "G13"]).check("G15", 4), Research.Result.OK, "do zbadania w epoce V")
	assert_eq(_research(["G33"]).check("G15", 4), Research.Result.MISSING_REQUIREMENTS, "bez G13 nie")
	assert_eq(_research(["G33", "G13"]).check("G15", 3), Research.Result.WRONG_AGE, "w epoce IV nie")
	# stałe tabele (efekt G15) nie formatują liczby: test łapie rozjazd ze stałymi
	assert_true(TechTree.effect("G15").contains("+%d%%" % TaxCollector.BANK_PERCENT), "efekt G15: premia złota")
	assert_true(TechTree.effect("G15").contains("−%d%%" % (100 - BattleResult.BANK_GOLD_LOOT_PERCENT)), "efekt G15: łup")
	return true


## Kantor od poziomu 13 to Bank: nazwa, technologia przebudowy i poziomy do 15.
func test_rename_and_levels() -> bool:
	assert_eq(BuildingTypes.BANK_LEVEL, 13, "pierwszy poziom epoki V budynku złota")
	assert_eq(BuildingTypes.name_of(K.EXCHANGE, null, 12), "Kantor", "poziom 12 to Kantor")
	assert_eq(BuildingTypes.name_of(K.EXCHANGE, null, 13), "Bank", "poziom 13 to Bank")
	assert_eq(BuildingTypes.short_name_of(K.EXCHANGE, 15), "Bank", "krótka nazwa")
	assert_eq(BuildConfig.short_level(K.EXCHANGE, 13), "V.1", "poziom 13 to V.1")
	assert_eq(BuildConfig.level_techs(K.EXCHANGE, 13), ["G15"] as Array[String], "przebudowa na Bank wymaga G15")
	assert_true(BuildConfig.level_techs(K.EXCHANGE, 12).is_empty() and BuildConfig.level_techs(K.EXCHANGE, 14).is_empty(),
			"inne poziomy bez technologii")
	assert_true(not BuildConfig.LAST_LEVEL.has(K.EXCHANGE), "bez granicy poziomu 12")
	assert_eq(BuildConfig.max_level(K.EXCHANGE, Ages.total_level(4, 1)), 15, "Dwór V: do 15")
	assert_true(BuildPanel.DESCRIPTIONS[K.EXCHANGE].contains("Bank (G15)"), "opis w panelu budowy")
	var grid := _grid(Ages.total_level(4, 1))
	var id := grid.place_kind(_free_cell(grid, K.EXCHANGE), K.EXCHANGE, 12)
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0, _research(["G33", "G13"])), BuildQueue.Result.NEEDS_TECH,
			"bez G15 nie")
	var r := _research(["G33", "G13", "G15"])
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0, r), BuildQueue.Result.OK, "z G15 przebudowa na Bank")
	q.update(T0 + 60 * DAY, grid, _rich_economy(), r)
	assert_eq(grid.levels[id], 13, "Bank gotowy")
	assert_eq(q.order_upgrade(grid, _rich_economy(), id, T0 + 60 * DAY, r), BuildQueue.Result.OK, "Bank rośnie do 14")
	return true


## Złoto za poziom jak każdego budynku złota: Kantor 30/60/90 w skali epoki I, ×2,5 na epokę.
func test_gold_per_level() -> bool:
	var gold: Array[int] = []
	for level in range(13, 16):
		gold.append(BuildConfig.gold_level_cost(K.EXCHANGE, level))
	assert_eq(gold, [1167, 2342, 3512] as Array[int], "epoka V")
	assert_eq(BuildConfig.cost(K.EXCHANGE, 13), [5000, 4000, 2000, 1167] as Array[int], "poziom 13 (V.1)")
	assert_eq(BuildConfig.cost(K.EXCHANGE, 15), [7600, 6080, 3040, 3512] as Array[int], "poziom 15 (V.3)")
	return true


func test_has_bank() -> bool:
	var grid := _grid(Ages.total_level(4, 1))
	assert_true(not GoldMine.has_bank(grid), "bez Kantora")
	var id := grid.place_kind(_free_cell(grid, K.EXCHANGE), K.EXCHANGE, 12)
	assert_true(not GoldMine.has_bank(grid), "Kantor 12 to jeszcze nie Bank")
	assert_true(GoldMine.has_exchange(grid), "ale skrzynia na 10 dób")
	grid.levels[id] = 13
	assert_true(GoldMine.has_bank(grid), "Bank")
	assert_eq([TaxCollector.bank_percent(false), TaxCollector.bank_percent(true)], [0, 20], "premia 0 albo 20")
	return true


# --- Złoto -------------------------------------------------------------------------------------

## Poborca w epoce V (5 zł na dobę): Bank +20%, z podatkiem dodawanie (100 + podatek + 20), reszta setnych dalej.
func test_tax_with_bank() -> bool:
	var at := T0 + 3 * DAY + HOUR
	assert_eq(TaxCollector.pending(0, 0, T0, 4, at), [15, 3, 0] as Array[int], "bez Banku 3 doby po 5 zł")
	assert_eq(TaxCollector.pending(0, 0, T0, 4, at, 0, 0, false, true), [18, 3, 0] as Array[int], "z Bankiem +20%")
	assert_eq(TaxCollector.pending(0, 0, T0, 4, at, 5, 0, false, true), [18, 3, 75] as Array[int],
			"+5% podatku i Bank: 125%, reszta 75 setnych")
	assert_eq(TaxCollector.pending(0, 0, T0, 4, at, 10, 0, false, true), [19, 3, 50] as Array[int],
			"+10% podatku i Bank: 130%")
	assert_eq(TaxCollector.pending(0, 0, T0, 4, at, 5, 75, false, true), [19, 3, 50] as Array[int],
			"reszta setnych z poprzedniego rachunku")
	assert_eq(TaxCollector.gold_cents(1, 4, 10, true), 5 * 130, "setne za dobę")
	return true


## Kopalnia poziomu 13 z Mennicą (14 zł co 8 h): Bank +20% w setnych, reszta do następnego rachunku.
func test_mine_with_bank() -> bool:
	var bonus := GoldMine.MINT_GOLD
	assert_eq(GoldMine.gold_per_cycle(13, bonus), 14, "14 zł na cykl")
	assert_eq(GoldMine.pending(0, 0, T0, 13, T0 + 8 * HOUR, bonus), [14, 8 * HOUR] as Array[int], "bez Banku")
	assert_eq(GoldMine.pending(0, 0, T0, 13, T0 + 8 * HOUR, bonus, false, true), [16, 8 * HOUR] as Array[int],
			"z Bankiem 16,80 zł: 16 w dół")
	assert_eq(GoldMine.gold_cents(1, 13, bonus, true) % 100, 80, "reszta 80 setnych")
	assert_eq(GoldMine.pending(0, 0, T0, 13, T0 + 8 * HOUR, bonus, false, true, 80), [17, 8 * HOUR] as Array[int],
			"z resztą poprzedniego rachunku 17")
	assert_eq(GoldMine.pending(0, 0, T0, 13, T0 + 5 * 8 * HOUR, bonus, false, true), [84, 40 * HOUR] as Array[int],
			"5 cykli: 70 zł × 120% = 84")
	assert_eq(GoldMine.pending(10, 0, T0, 13, T0 + 8 * HOUR, bonus, false, false, 0), [24, 8 * HOUR] as Array[int],
			"bez Banku rachunek jak dotąd")
	return true


func test_bank_is_deterministic() -> bool:
	for level in range(1, GoldMine.MAX_LEVEL + 1):
		var a := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 11 * DAY + level * HOUR, GoldMine.MINT_GOLD, true, true, 99)
		var b := GoldMine.pending(3, 5 * HOUR, T0, level, T0 + 11 * DAY + level * HOUR, GoldMine.MINT_GOLD, true, true, 99)
		assert_eq(a, b, "poziom %d deterministyczny" % level)
		assert_true(a[0] <= 3 + GoldMine.gold_max(), "poziom %d w granicy" % level)
	var t1 := TaxCollector.pending(0, 0, T0, 5, T0 + 20 * DAY, 10, 99, true, true)
	assert_eq(t1, TaxCollector.pending(0, 0, T0, 5, T0 + 20 * DAY, 10, 99, true, true), "Poborca deterministyczny")
	assert_true(t1[0] <= TaxNet.GOLD_MAX, "najwięcej złota Poborcy (epoka VI) w granicy z Bankiem")
	assert_true(TaxNet.parse_status([{"gold": TaxNet.GOLD_MAX, "days": 10, "cap_days": 10, "rate": 6,
			"mine_gold": GoldMine.gold_max()}], 0) != null, "pełna skrzynia z Bankiem przyjęta")
	assert_true(TaxNet.parse_status([{"gold": TaxNet.GOLD_MAX + 1, "days": 10, "cap_days": 10, "rate": 6}], 0) == null,
			"ponad granicę odrzucona")
	return true


func test_card() -> bool:
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.card_output(K.EXCHANGE, 12), [[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "skrzynia 10 dób"]],
			"karta Kantora bez premii")
	assert_eq(main.card_output(K.EXCHANGE, 13), [[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "skrzynia 10 dób"],
			[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+20% złota"]], "karta Banku")
	return true


# --- Łup -----------------------------------------------------------------------------------------

## Z zamku z Bankiem atakujący bierze 90% złota (przed perkami i doktryną), reszta surowców bez zmian.
func test_loot_with_bank() -> bool:
	var plain := _won(60)
	plain.compute_player_loot([1000, 1000, 1000, 1000])
	assert_eq(plain.loot, [60, 60, 60, 60] as Array[int], "bez Banku")
	var bank := _won(60)
	bank.compute_player_loot([1000, 1000, 1000, 1000], RulerPerks.Perk.NONE, CastleDoctrine.Doctrine.NONE, "", true)
	assert_eq(bank.loot, [60, 60, 60, 54] as Array[int], "z Bankiem złoto 90%")
	var looter := _won(60)
	looter.compute_player_loot([1000, 1000, 1000, 1000], RulerPerks.Perk.LOOTER, CastleDoctrine.Doctrine.NONE, "", true)
	assert_eq(looter.loot, [69, 69, 69, 62] as Array[int], "Łupieżca po Banku: 54 × 115% w dół")
	var lost := _won(0)
	lost.won = false
	lost.compute_player_loot([1000, 1000, 1000, 1000], RulerPerks.Perk.NONE, CastleDoctrine.Doctrine.NONE, "", true)
	assert_eq(lost.loot, [0, 0, 0, 0] as Array[int], "przegrana nic")
	var again := _won(60)
	again.compute_player_loot([1000, 1000, 1000, 1000], RulerPerks.Perk.NONE, CastleDoctrine.Doctrine.NONE, "", true)
	assert_eq(again.loot, bank.loot, "deterministycznie")
	return true


## Rysunek w kodzie: każdy poziom Banku narysowany, deterministyczny i inny niż Kantor.
func test_art_is_drawn_and_deterministic() -> bool:
	var exchange := BuildingArt.make_image(K.EXCHANGE, 12, BuildingTypes.State.INTACT)
	var seen := {exchange.get_data(): true}
	for level in [13, 14, 15]:
		var a := BuildingArt.make_image(K.EXCHANGE, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.EXCHANGE, level, BuildingTypes.State.INTACT)
		assert_true(not a.is_invisible(), "poziom %d narysowany" % level)
		assert_eq(a.get_data(), b.get_data(), "poziom %d deterministyczny" % level)
		assert_true(not seen.has(a.get_data()), "poziom %d różni się od Kantora i niższych" % level)
		seen[a.get_data()] = true
	return true


# --- Serwer --------------------------------------------------------------------------------------

func test_server_knows_bank() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var k := K.EXCHANGE
	# budynek: Bank z G15, bez granicy 12
	assert_true(sql.contains("where n.kind = %d and n.level >= %d" % [k, BuildingTypes.BANK_LEVEL])
			and sql.contains("@> '[\"%s\"]'::jsonb" % BuildConfig.BANK_LEVEL_TECHS[0]), "Bank wymaga G15 (także w kolejce)")
	assert_true(sql.contains("b.kind = %d and b.level between 1 and %d) then" % [k, BuildConfig.start_level(k) - 1])
			and not sql.contains("b.level > 12"), "bez granicy poziomu 12")
	# premia złota
	assert_true(sql.contains("b.kind = %d and b.level >= %d)\n    then %d else 0 end" % [k, BuildingTypes.BANK_LEVEL,
			TaxCollector.BANK_PERCENT]), "`private.bank_percent`")
	assert_true(sql.contains("check (bank_percent in (0, %d))" % TaxCollector.BANK_PERCENT)
			and sql.contains("check (mine_cents between 0 and 99)"), "kolumny `castle_tax`")
	assert_true(sql.contains("(100 + t.tax_percent + t.bank_percent)")
			and sql.contains("private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent)"), "Poborca: dodawanie")
	assert_true(sql.contains("(t.mine_cents + m.open * m.gold * (100 + t.bank_percent)) / 100"), "Kopalnia w `tax_status`")
	assert_true(sql.contains("v_chest <> t.chest_days or v_bank <> t.bank_percent"), "zmiana premii zamyka okresy")
	# łup
	assert_true(sql.contains("BANK_GOLD_LOOT_PERCENT = %d" % BattleResult.BANK_GOLD_LOOT_PERCENT)
			and sql.contains("if v_pass = 2 and i = 3 and v_bank then\n        v_cap := v_cap * %d / 100;"
				% BattleResult.BANK_GOLD_LOOT_PERCENT)
			and sql.contains("if i = 3 and v_bank then\n      v_loot[i + 1] := v_loot[i + 1] * %d / 100;"
				% BattleResult.BANK_GOLD_LOOT_PERCENT), "łup w `end_attack` i `private.attack_loot`")
	# drzewko i koszt
	var cost := ResearchConfig.tech_cost("G15")
	assert_true(sql.contains("\"G15\": [%d, %d, %d, %d, %d]" % [cost[0], cost[1], cost[2], cost[3],
			ResearchConfig.tech_time_ms("G15")]), "`private.research_tech`: G15 z dopłatą")
	assert_true(sql.contains("\"G15\": [%d, %s]" % [TechTree.age("G15"), JSON.stringify(TechTree.requires("G15")).replace(",", ", ")]),
			"`private.tech_tree`: G15")
	var pgtap := FileAccess.get_file_as_string(PGTAP)
	assert_true(pgtap.contains("'obcy gracz nie widzi cudzej skrzyni z Bankiem'") and pgtap.contains("'gracz nie ustawia premii Banku'"),
			"pgTAP: właściciel tak, obcy nie")
	assert_true(pgtap.contains("'Kantor 12 z przebudową na Bank w kolejce bez G15 odrzucony'")
			and pgtap.contains("'pierwszy zapis zamku (INSERT) z Bankiem bez G15 odrzucony'"), "pgTAP: kolejka i INSERT")
	return true
