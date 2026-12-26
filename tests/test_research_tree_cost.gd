extends TestCase
## Koszt i czas technologii z miejsca w drzewku (#954, ADR 0125). Liczby oczekiwane pochodzą z tabeli
## w #954 (wyliczonej skryptem poza grą), a nie z ResearchConfig.

const MIGRATION := "res://supabase/migrations/20270106100000_research_tree_cost.sql"
## Najnowsza tabela `private.research_tech` (ADR 0175: badania bez złota poza technologiami przejścia; #1085: O20–O22; #1089: A16, A18, A20, A37; #609: U8; #1254: A26; #965: A27; #1249, #1251: G9, G14; #1262: A32; #1250: U4, U6; #1253: U10; #1252: U9; #1263: O18; #1090: A33, A34; ADR 0244: A67, A68, O33, G36; ADR 0246: O34).
const TABLE_MIGRATION := "res://supabase/migrations/20270630120000_fire_arrow_tech.sql"


func test_root_tech_costs_like_before() -> bool:
	# A39 Drzewcarstwo: Atak, bez wymagań; suma epoki I 200 w składzie Ataku
	assert_eq(ResearchConfig.tech_cost("A39"), [90, 30, 80, 0] as Array[int], "A39 korzeń Ataku")
	assert_eq(ResearchConfig.tech_time_ms("A39"), 60 * 1000, "A39 trwa minutę")
	assert_eq(ResearchConfig.tech_cost("G18"), [100, 50, 50, 0] as Array[int], "G18 korzeń Gospodarki")
	assert_eq(ResearchConfig.tech_cost("U1"), [40, 30, 130, 0] as Array[int], "U1 korzeń Użytecznych")
	return true


func test_deeper_tech_costs_more() -> bool:
	# A7 Strzemię ★: d = 3, n = 4
	assert_eq(ResearchConfig.tech_cost("A7"), [310, 100, 275, 0] as Array[int], "A7 ★")
	assert_eq(ResearchConfig.tech_time_ms("A7"), 252 * 1000, "A7 ★ 4,2 min")
	# A51 Rycerstwo: epoka III, d = 3, n = 10
	assert_eq(ResearchConfig.tech_cost("A51"), [4695, 1565, 4175, 0] as Array[int], "A51")
	assert_eq(ResearchConfig.tech_time_ms("A51"), 26640 * 1000, "A51 7,4 h")
	# O1 ★ korzeń Obrony, G6 ★ epoki II
	assert_eq(ResearchConfig.tech_cost("O1"), [90, 150, 60, 0] as Array[int], "O1 ★")
	assert_eq(ResearchConfig.tech_cost("G6"), [1010, 505, 505, 5] as Array[int], "G6 ★")
	return true


## Złoto kosztują tylko technologie wymagane do przejścia do następnej epoki: 5 zł w epoce II i +5 za każdą kolejną
## (ADR 0175). Reszta, także łańcuch złota G15, kosztuje 0.
func test_gold_only_for_transition_techs() -> bool:
	var want := {"G6": 5, "G31": 5, "A12": 10, "G32": 10, "O14": 15, "G33": 15, "O19": 20, "G15": 20}
	for code in TechTree.codes():
		assert_eq(ResearchConfig.tech_cost(code)[EconomyConfig.Res.GOLD], int(want.get(code, 0)), "%s: złoto" % code)
	return true


func test_chancellery_triple() -> bool:
	assert_eq(ResearchConfig.tech_cost("S14"), [5130, 3075, 12310, 0] as Array[int], "S14 ×3")
	assert_eq(ResearchConfig.tech_time_ms("S14"), 48600 * 1000, "S14 13,5 h")
	return true


func test_doctrines_keep_age_cost() -> bool:
	assert_eq(ResearchConfig.doctrine_cost(0, 0), [100, 50, 50, 0] as Array[int], "pierwsza doktryna epoki I")
	assert_eq(ResearchConfig.doctrine_cost(0, 1), [160, 80, 80, 0] as Array[int], "druga ×1,6")
	assert_eq(ResearchConfig.doctrine_cost(1, 0), [400, 300, 200, 0] as Array[int], "epoka II")
	var r := Research.new()
	assert_eq(r.cost_of("A1"), [100, 50, 50, 0] as Array[int], "A1 po koszcie doktryny")
	assert_eq(r.cost_of("O25"), [100, 50, 50, 0] as Array[int], "O25 po koszcie doktryny")
	# G1 to doktryna i ★: koszt doktryny, czas ×1,5
	assert_eq(r.time_of("G1"), 90 * 1000, "G1 ★ 1,5 min")
	assert_eq(r.time_of("A1"), 60 * 1000, "A1 minuta")
	return true


func test_research_uses_tree_cost() -> bool:
	var r := Research.new()
	assert_eq(r.cost_of("A51"), ResearchConfig.tech_cost("A51"), "Research.cost_of")
	assert_eq(r.time_of("A51"), ResearchConfig.tech_time_ms("A51"), "Research.time_of")
	return true


## Technologia nigdy nie kosztuje mniej ani nie trwa krócej niż jej wymaganie z tej samej epoki. Wyjątek to
## wymaganie z TechTree.COST_FACTOR (S14 ×3, ADR 0054): jest celowo droższe od tego, co odblokowuje.
func test_never_cheaper_than_requirement() -> bool:
	for code in TechTree.codes():
		if TechTree.is_doctrine(code):
			continue
		for req in TechTree.requires(code):
			if TechTree.age(req) != TechTree.age(code) or TechTree.is_doctrine(req) or TechTree.cost_factor(req) > 1:
				continue
			assert_true(_sum(ResearchConfig.tech_cost(code)) >= _sum(ResearchConfig.tech_cost(req)),
					"%s nie tańsza od %s" % [code, req])
			assert_true(ResearchConfig.tech_time_ms(code) >= ResearchConfig.tech_time_ms(req),
					"%s nie krótsza od %s" % [code, req])
	return true


func test_deterministic() -> bool:
	for code in TechTree.codes():
		assert_eq(ResearchConfig.tech_cost(code), ResearchConfig.tech_cost(code), "%s koszt" % code)
		assert_eq(ResearchConfig.tech_time_ms(code), ResearchConfig.tech_time_ms(code), "%s czas" % code)
	return true


static func _sum(c: Array[int]) -> int:
	var s := 0
	for x in c:
		s += x
	return s



## Tabela serwera (`private.research_tech`) to dokładnie koszt i czas z ResearchConfig dla każdej technologii.
func test_server_table_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(TABLE_MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	var start := sql.find("select '{", sql.find("function private.research_tech()")) + "select '".length()
	var json: Variant = JSON.parse_string(sql.substr(start, sql.find("}'::jsonb", start) + 1 - start))
	assert_true(json is Dictionary, "tabela to obiekt JSON")
	var table := json as Dictionary
	assert_eq(table.size(), TechTree.count(), "wiersz dla każdej technologii")
	for code in TechTree.codes():
		var row: Array = table.get(code, [])
		var want: Array = ResearchConfig.tech_cost(code)
		want.append(ResearchConfig.tech_time_ms(code))
		var got: Array = []
		for x: Variant in row:
			got.append(int(x))
		assert_eq(got, want, "%s w tabeli serwera" % code)
	# czas przejścia: dotychczasowe stałe czasy epok I–IV (technologie epoki V przyszły po zmianie)
	var legacy: Array[String] = []
	for s in ResearchConfig.BASE_TIME_S.slice(0, 4):
		legacy.append(str(s * 1000))
	assert_true(FileAccess.get_file_as_string(MIGRATION).contains("array[%s]" % ", ".join(legacy)),
			"stare czasy epok w private.research_legacy_ms")
	return true
