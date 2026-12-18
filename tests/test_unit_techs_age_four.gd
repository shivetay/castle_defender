extends TestCase
## Technologie jednostek epoki IV (#619): A24 Pika, A52 Zaciąg drabów, A53 Strzelcy konni, A54 Ogniomistrzostwo
## i A55 Rusznikarstwo. Są w drzewku z epoką IV i wymaganiami z notatki (A12 Proch strzelniczy jest w nim od #607),
## bez efektów: jednostki wejdą w #622–#625 (A55 stawia już Rusznikarnię, #620). Blokuje je epoka zamku i nie są doktrynami.
## Drzewko serwera (`private.tech_tree`) pilnuje tests/test_army_research_goods_sanity.gd.

## Kod → [gałąź, epoka, wymagane].
const WANT := {
	"A24": [TechTree.Branch.ATTACK, 3, ["A23"]],
	"A52": [TechTree.Branch.ATTACK, 3, ["A48"]],
	"A53": [TechTree.Branch.ATTACK, 3, ["A8", "A7"]],
	"A54": [TechTree.Branch.ATTACK, 3, ["A12", "A3"]],
	"A55": [TechTree.Branch.ATTACK, 3, ["A12", "A48"]],
}
## Zamek z wymaganiami wszystkich nowych technologii (bez nich samych).
const BASE: Array[String] = ["O1", "G1", "A2", "A7", "G4", "G6", "G22", "G23", "A48", "A8", "A23",
		"A1", "A6", "A9", "A12", "G24", "A3"]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func test_tree_ages_and_requirements() -> bool:
	for code: String in WANT:
		var want: Array = WANT[code]
		assert_true(TechTree.has(code), "%s w drzewku" % code)
		assert_eq(TechTree.branch(code), int(want[0]), "%s: gałąź" % code)
		assert_eq(TechTree.age(code), int(want[1]), "%s: epoka IV" % code)
		var req: Array[String] = []
		req.assign(want[2] as Array)
		assert_eq(TechTree.requires(code), req, "%s: wymagania" % code)
		assert_true(not TechTree.is_key(code), "%s nie jest kluczowa" % code)
		assert_true(not TechTree.is_doctrine(code) and not TechTree.is_leveled(code), "%s nie jest doktryną" % code)
		assert_eq(TechTree.max_level(code, 3), 1, "%s ma jeden poziom" % code)
		if not code in ["A24", "A52", "A54", "A55"]:
			assert_true(TechTree.effect(code).ends_with("(efekt wkrótce)"), "%s: efekt wejdzie w swoim tickecie" % code)
		assert_true(not TechTree.COST_FACTOR.has(code), "%s ma zwykły koszt epoki" % code)
		assert_true(not Battle.battle_tech_codes().has(code), "%s nie działa jeszcze w bitwie" % code)
		assert_true(not TechTree.PRODUCTION_BONUS.has(code), "%s nie zmienia jeszcze produkcji" % code)
	assert_eq(TechTree.effect("A55"), "budynek Puszkarz, jednostka Hakownik (następca Kusznika)",
			"A55: Puszkarz (#620) i Hakownik (#622)")
	assert_eq(TechTree.effect("A24"), "jednostka Pikinier (następca Halabardnika)", "A24: Pikinier (#622)")
	assert_eq(TechTree.effect("A54"), "jednostka Ogniomistrz: garnki z prochem i smołą", "A54: Ogniomistrz (#625)")
	assert_eq(TechTree.effect("A52"), "jednostka Drab (następca Topornika)", "A52: Drab (#623)")
	assert_eq(TechTree.age("A12"), 2, "A12 Proch strzelniczy zostaje w epoce III (#607)")
	assert_true(TechTree.is_key("A12"), "A12 dalej kluczowa ★")
	return true


## Kafelki stoją w gałęzi Atak po technologiach epoki III, a przed perkami władcy, w kolejności A24, A52–A55.
func test_rows_order() -> bool:
	var codes := TechTree.in_branch(TechTree.Branch.ATTACK)
	var order: Array[String] = ["A24", "A52", "A53", "A54", "A55"]
	for i in range(1, order.size()):
		assert_true(codes.find(order[i - 1]) < codes.find(order[i]), "%s przed %s" % [order[i - 1], order[i]])
	var first := codes.find("A24")
	# za A55 stoją A13 i A14 (#626, ADR 0078), za nimi A25 (#627, ADR 0080), a dalej epoka V: A56, A57 (#957), A15 (#963) i A58 (#964);
	# za nimi epoka VI: A19 i A29 (#1087). Koniec epok V i VI liczymy z danych, żeby kolejna technologia na końcu gałęzi
	# nie psuła testu
	var last := -1
	var last_six := -1
	for i in codes.size():
		if TechTree.effect(codes[i]).begins_with("umiejętność władcy"):
			continue
		if TechTree.age(codes[i]) == 4:
			last = i
		elif TechTree.age(codes[i]) == 5:
			last_six = i
	assert_true(last_six > last, "technologie epoki VI stoją za epoką V")
	assert_true(last > codes.find("A25"), "technologie epoki V stoją za A25")
	for i in codes.size():
		if i < first:
			assert_true(TechTree.age(codes[i]) <= 3, "%s przed technologiami epoki IV" % codes[i])
		elif i > codes.find("A25") and i <= last:
			assert_eq(TechTree.age(codes[i]), 4, "po A25 technologie epoki V, a jest %s" % codes[i])
		elif i > last and i <= last_six:
			assert_eq(TechTree.age(codes[i]), 5, "po epoce V technologie epoki VI, a jest %s" % codes[i])
		elif i > last_six:
			assert_true(TechTree.effect(codes[i]).begins_with("umiejętność władcy"),
					"po ostatniej technologii epoki VI tylko perki władcy, a jest %s" % codes[i])
	return true


func test_age_gating() -> bool:
	var all := _research(BASE)
	for code: String in WANT:
		assert_eq(all.check(code, 2), Research.Result.WRONG_AGE, "%s nie w epoce III" % code)
		assert_eq(all.check(code, 3), Research.Result.OK, "%s w epoce IV z wymaganiami" % code)
	var no_powder := _research(["O1", "G1", "A2", "A7", "G4", "G6", "G22", "G23", "A48", "G24", "A3"] as Array[String])
	assert_eq(no_powder.check("A55", 3), Research.Result.MISSING_REQUIREMENTS, "A55 bez A12")
	assert_eq(no_powder.check("A54", 3), Research.Result.MISSING_REQUIREMENTS, "A54 bez A12")
	assert_eq(no_powder.check("A52", 3), Research.Result.OK, "A52 wymaga tylko A48")
	assert_eq(no_powder.check("A24", 3), Research.Result.MISSING_REQUIREMENTS, "A24 bez A23")
	assert_eq(no_powder.check("A53", 3), Research.Result.MISSING_REQUIREMENTS, "A53 bez A8")
	return true


## Koszt i czas z miejsca w drzewku (ADR 0125): bez mnożnika S14, nie krócej niż technologia bez wymagań epoki IV.
func test_cost_and_time() -> bool:
	var r := Research.new()
	for code: String in WANT:
		assert_eq(TechTree.cost_factor(code), 1, "%s bez mnożnika kosztu" % code)
		assert_true(r.time_of(code) >= 4 * 60 * 60 * 1000, "%s trwa co najmniej 4 h" % code)
		assert_eq(r.cost_of(code), ResearchConfig.tech_cost(code), "%s: koszt z drzewka" % code)
	return true
