extends TestCase
## Technologie Obrony epoki IV (#611): O11 Otwory strzelnicze, O12 Barbakan i O13 Mury obniżone i pogrubione.
## Są w drzewku z epoką IV i wymaganiami z notatki, O11 i O13 działają w bitwie (#629, #612),
## a O12 daje budynek Barbakan (#615, test_barbican), więc sama nie jest technologią bitwy. Blokuje je epoka zamku i nie są doktrynami. O14 Szkoła włoska (#956)
## sprawdza tests/test_age_five.gd.
## Drzewko serwera (`private.tech_tree`) pilnuje tests/test_army_research_goods_sanity.gd.

const VIEW := Vector2(320, 180)
## Kod → [epoka, wymagane].
const WANT := {
	"O11": [3, ["A12"]],
	"O12": [3, ["O7"]],
	"O13": [3, ["O11"]],
}
## Zamek z wymaganiami wszystkich nowych technologii (bez nich samych).
const BASE: Array[String] = ["O1", "G1", "G4", "G6", "O6", "O7", "A1", "A6", "A9", "A12"]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func test_tree_ages_and_requirements() -> bool:
	for code: String in WANT:
		var want: Array = WANT[code]
		assert_true(TechTree.has(code), "%s w drzewku" % code)
		assert_eq(TechTree.branch(code), TechTree.Branch.DEFENSE, "%s: gałąź Obrona" % code)
		assert_eq(TechTree.age(code), int(want[0]), "%s: epoka IV" % code)
		var req: Array[String] = []
		req.assign(want[1] as Array)
		assert_eq(TechTree.requires(code), req, "%s: wymagania" % code)
		assert_true(not TechTree.is_key(code), "%s nie jest kluczowa" % code)
		assert_true(not TechTree.is_doctrine(code) and not TechTree.is_leveled(code), "%s nie jest doktryną" % code)
		assert_eq(TechTree.max_level(code, 3), 1, "%s ma jeden poziom" % code)
		if code == "O11":
			assert_true(TechTree.effect(code).contains("Prochownia"), "O11: działo strzela przy Prochowni (#629)")
		elif code == "O12":
			assert_true(TechTree.effect(code).begins_with("budynek Barbakan"), "O12: budynek Barbakan (#615)")
		assert_true(not TechTree.effect(code).contains("wkrótce"), "%s ma już efekt (#612, #615)" % code)
		assert_true(not TechTree.COST_FACTOR.has(code), "%s ma zwykły koszt epoki" % code)
		assert_eq(Battle.battle_tech_codes().has(code), code != "O12", "%s w bitwie: O11 (działo, #614, #629) i O13 (tabela kul, #612); O12 działa przez budynek" % code)
		assert_true(not TechTree.PRODUCTION_BONUS.has(code), "%s nie zmienia produkcji" % code)
		assert_eq(ResearchConfig.research_building(code), BuildingTypes.Kind.MANOR, "%s bada Dwór" % code)

	return true


func test_age_gating() -> bool:
	var all := _research(BASE)
	assert_eq(all.check("O11", 2), Research.Result.WRONG_AGE, "O11 nie w epoce III")
	assert_eq(all.check("O12", 2), Research.Result.WRONG_AGE, "O12 nie w epoce III")
	assert_eq(all.check("O11", 3), Research.Result.OK, "O11 w epoce IV z A12")
	assert_eq(all.check("O12", 3), Research.Result.OK, "O12 w epoce IV z O7")
	assert_eq(all.check("O13", 3), Research.Result.MISSING_REQUIREMENTS, "O13 bez O11")
	all.done["O11"] = true
	assert_eq(all.check("O13", 3), Research.Result.OK, "O13 po O11")
	var no_powder := _research(["O1", "G1", "G4", "G6", "O6"] as Array[String])
	assert_eq(no_powder.check("O11", 3), Research.Result.MISSING_REQUIREMENTS, "O11 bez A12")
	assert_eq(no_powder.check("O12", 3), Research.Result.MISSING_REQUIREMENTS, "O12 bez O7")
	return true


## Koszt i czas z miejsca w drzewku (ADR 0125): bez mnożnika S14, nie krócej niż technologia bez wymagań epoki IV.
func test_cost_and_time() -> bool:
	var r := Research.new()
	for code: String in WANT:
		assert_eq(TechTree.cost_factor(code), 1, "%s bez mnożnika kosztu" % code)
		assert_true(r.time_of(code) >= 4 * 60 * 60 * 1000, "%s trwa co najmniej 4 h" % code)
		assert_eq(r.cost_of(code), ResearchConfig.tech_cost(code), "%s: koszt z drzewka" % code)
	return true


## Obrona płaci głównie kamieniem (BRANCH_SHARE, ADR 0125).
func test_stone_is_main_cost() -> bool:
	for code: String in WANT:
		var c := ResearchConfig.tech_cost(code)
		assert_eq(c.max(), c[EconomyConfig.Res.STONE], "%s: najwięcej kamienia" % code)
	return true


## Podzakładka IV gałęzi Obrona to O11–O14 (O14 Szkoła włoska, przejście IV → V, #956); opisy mieszczą się w dwóch
## liniach szczegółów.
func test_defense_age_four_tab() -> bool:
	assert_eq(ResearchPanel.codes_in(TechTree.Branch.DEFENSE, 3, 3), ["O31", "O11", "O12", "O13", "O14"] as Array[String],
			"Obrona w podzakładce IV")
	var b := Hud.content_bounds(VIEW, Rect2())
	for code: String in WANT:
		var lines := PixelFont.wrap(TechTree.effect(code), int(b.y - b.x))
		assert_true(lines.size() <= 2, "opis %s w dwóch liniach" % code)
	return true
