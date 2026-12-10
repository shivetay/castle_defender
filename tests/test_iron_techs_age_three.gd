extends TestCase
## Technologie produkcji żelaza epoki III (#461): G22 Węglarstwo, G23 Górnictwo rudy, A48 Kowalstwo, A49 Płatnerstwo,
## A50 Szermierka z puklerzem, A51 Rycerstwo, A8 Kusza z korbą i U13 Zielarnia, a do U13 także U2 Zielarstwo (I)
## i U3 Wiara (II). Są w drzewku z epoką i wymaganiami z notatki, bez efektów (te wejdą w swoich ticketach),
## blokuje je epoka zamku i nie są doktrynami. Drzewko serwera (`private.tech_tree`) pilnuje
## tests/test_army_research_goods_sanity.gd.

const K := BuildingTypes.Kind
const VIEW := Vector2(320, 180)
## Kod → [gałąź, epoka, wymagane].
const WANT := {
	"G22": [TechTree.Branch.ECONOMY, 2, ["G1"]],
	"G23": [TechTree.Branch.ECONOMY, 2, ["G4", "G22"]],
	"A48": [TechTree.Branch.ATTACK, 2, ["G23"]],
	"A49": [TechTree.Branch.ATTACK, 2, ["A48"]],
	"A50": [TechTree.Branch.ATTACK, 2, ["A48"]],
	"A51": [TechTree.Branch.ATTACK, 2, ["A49", "A22"]],
	"A8": [TechTree.Branch.ATTACK, 2, ["A2", "A48"]],
	"U13": [TechTree.Branch.UTILITY, 2, ["U2", "U3"]],
	"U2": [TechTree.Branch.UTILITY, 0, []],
	"U3": [TechTree.Branch.UTILITY, 1, ["U1"]],
}
## Zamek epoki III z wymaganiami wszystkich nowych technologii (bez nich samych).
const BASE: Array[String] = ["O1", "G1", "A2", "A7", "A22", "G4", "G6", "U1"]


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
		assert_eq(TechTree.age(code), int(want[1]), "%s: epoka" % code)
		var req: Array[String] = []
		req.assign(want[2] as Array)
		assert_eq(TechTree.requires(code), req, "%s: wymagania" % code)
		assert_true(not TechTree.is_key(code), "%s nie jest kluczowa" % code)
		assert_true(not TechTree.is_doctrine(code) and not TechTree.is_leveled(code), "%s nie jest doktryną" % code)
		assert_eq(TechTree.max_level(code, 2), 1, "%s ma jeden poziom" % code)
		# G22 i G23 mają już budynki (#462), A48 Kuźnię (#463), A49 Płatnerza (#464), A8 Kusznika (#467), A50 Puklerznika (#468),
		# U2 rannych po bitwie (#108), U3 morale i Kaplicę (#391), A51 Rycerza konnego (#469)
		if not code in ["G22", "G23", "A48", "A49", "A8", "A50", "A51", "U2", "U3"]:
			assert_true(TechTree.effect(code).ends_with("(efekt wkrótce)"), "%s: efekt wejdzie w swoim tickecie" % code)
		assert_true(not Battle.battle_tech_codes().has(code), "%s nie działa jeszcze w bitwie" % code)
		assert_true(not TechTree.PRODUCTION_BONUS.has(code), "%s nie zmienia jeszcze produkcji" % code)
	assert_true(TechTree.requires("A8").has("A48"), "A8 Kusza z korbą wymaga A48 (Zmienione zależności)")
	return true


## Kafelki stoją w swojej gałęzi po technologiach tej samej epoki, a nie przed nimi.
func test_rows_after_same_age() -> bool:
	for code: String in WANT:
		var codes := TechTree.in_branch(TechTree.branch(code))
		var at := codes.find(code)
		for i in range(at + 1, codes.size()):
			assert_true(TechTree.age(codes[i]) >= TechTree.age(code) or TechTree.effect(codes[i]).begins_with("umiejętność władcy"),
					"%s przed %s z wcześniejszej epoki" % [code, codes[i]])
	return true


func test_age_gating() -> bool:
	var all := _research(BASE + (["G22", "G23", "A48", "A49", "U2", "U3"] as Array[String]))
	for code: String in ["A50", "A51", "A8", "U13"]:
		assert_eq(all.check(code, 1), Research.Result.WRONG_AGE, "%s nie w epoce II" % code)
		assert_eq(all.check(code, 2), Research.Result.OK, "%s w epoce III z wymaganiami" % code)
	var base := _research(BASE)
	assert_eq(base.check("G22", 1), Research.Result.WRONG_AGE, "G22 nie w epoce II")
	assert_eq(base.check("G22", 2), Research.Result.OK, "G22 w epoce III po G1")
	assert_eq(base.check("G23", 2), Research.Result.MISSING_REQUIREMENTS, "G23 bez G22")
	assert_eq(base.check("A8", 2), Research.Result.MISSING_REQUIREMENTS, "A8 z A2, ale bez A48")
	assert_eq(base.check("U13", 2), Research.Result.MISSING_REQUIREMENTS, "U13 bez U2 i U3")
	var fresh := Research.new()
	assert_eq(fresh.check("U2", 0), Research.Result.OK, "U2 w epoce I bez wymagań")
	assert_eq(fresh.check("U3", 1), Research.Result.MISSING_REQUIREMENTS, "U3 bez U1")
	assert_eq(_research(["U1"] as Array[String]).check("U3", 0), Research.Result.WRONG_AGE, "U3 nie w epoce I")
	assert_eq(_research(["U1"] as Array[String]).check("U3", 1), Research.Result.OK, "U3 w epoce II po U1")
	return true


## Koszt z drzewka (nie doktryny, ADR 0125) i budynek badań gałęzi.
func test_cost_and_research_building() -> bool:
	var r := Research.new()
	for code: String in WANT:
		var tech_age := int((WANT[code] as Array)[1])
		assert_eq(r.cost_of(code), ResearchConfig.tech_cost(code), "%s po koszcie z drzewka" % code)
		assert_true(r.time_of(code) >= ResearchConfig.BASE_TIME_S[tech_age] * 1000, "%s nie krócej niż epoka" % code)
		var building := K.BARRACKS if TechTree.branch(code) == TechTree.Branch.ATTACK else K.MANOR
		assert_eq(ResearchConfig.research_building(code), building, "%s: budynek badań gałęzi" % code)
	return true


## Gałęzie z nowymi kafelkami mieszczą się w siatce ekranu drzewka (3 rzędy po ResearchPanel.TILE_COLS
## w podzakładce epoki III, #619), a opisy nowych technologii w dwóch liniach szczegółów.
func test_branches_fit_panel() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	for branch in TechTree.BRANCH_NAMES.size():
		var codes := ResearchPanel.codes_in(branch, 2, 2)
		assert_true(codes.size() <= 3 * ResearchPanel.TILE_COLS, "%s mieści się w 3 rzędach" % TechTree.BRANCH_NAMES[branch])
		var tiles := ResearchPanel.tile_rects(ResearchPanel.grid_left(b.x, 2), b.y, codes.size())
		for i in tiles.size():
			assert_true(tiles[i].size.x >= 12 and tiles[i].size.y >= 12, "kafelek %s ≥ 12×12" % codes[i])
			assert_true(tiles[i].end.x <= b.y and tiles[i].end.y <= ResearchPanel.DETAIL_Y, "kafelek %s na ekranie" % codes[i])
			assert_true(PixelFont.text_width(codes[i]) <= tiles[i].size.x - 2, "kod %s mieści się" % codes[i])
	for code: String in WANT:
		var lines := PixelFont.wrap(TechTree.effect(code), int(b.y - b.x))
		assert_true(lines.size() <= 2, "opis %s w dwóch liniach" % code)
	return true
