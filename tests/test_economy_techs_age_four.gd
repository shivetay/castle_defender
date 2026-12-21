extends TestCase
## Pozostałe technologie epoki IV (#609): G12 Kopalnie (+25% kamienia, wymaga G4) i S8 Sieć szpiegów (wymaga S5,
## efekt z sabotażem w #44). Obie są zwykłymi technologiami epoki IV: jeden poziom, stały koszt, blokuje je epoka
## zamku. Premię G12 serwer dolicza do limitu produkcji (`private.production_max`), test zgodności jest
## w tests/test_economy_growth.gd, a drzewko serwera pilnuje tests/test_army_research_goods_sanity.gd.
## U8 Chorągwie ma własny test (tests/test_banners.gd), G11 dojdzie osobną zmianą.

## Kod → [gałąź, epoka, wymagane].
const WANT := {
	"G12": [TechTree.Branch.ECONOMY, 3, ["G4"]],
	"S8": [TechTree.Branch.SPECIAL, 3, ["S5"]],
}
const R := EconomyConfig.Res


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
		assert_eq(TechTree.cost_factor(code), 1, "%s ma zwykły koszt epoki" % code)
		assert_true(not Battle.battle_tech_codes().has(code), "%s nie działa w bitwie" % code)
	assert_eq(TechTree.tech_name("G12"), "Kopalnie", "nazwa G12")
	assert_eq(TechTree.tech_name("S8"), "Sieć szpiegów", "nazwa S8")
	assert_true(TechTree.effect("S8").ends_with("(efekt wkrótce)"), "S8: efekt wejdzie z sabotażem (#44)")
	assert_true(not TechTree.PRODUCTION_BONUS.has("S8"), "S8 nie zmienia produkcji")
	return true


func test_age_gating() -> bool:
	var all := _research(["G1", "G4", "S1", "S3", "S5"] as Array[String])
	for code: String in WANT:
		assert_eq(all.check(code, 2), Research.Result.WRONG_AGE, "%s nie w epoce III" % code)
		assert_eq(all.check(code, 3), Research.Result.OK, "%s w epoce IV z wymaganiami" % code)
	var bare := _research(["G1", "S1", "S3"] as Array[String])
	assert_eq(bare.check("G12", 3), Research.Result.MISSING_REQUIREMENTS, "G12 bez G4")
	assert_eq(bare.check("S8", 3), Research.Result.MISSING_REQUIREMENTS, "S8 bez S5")
	return true


## Koszt i czas z miejsca w drzewku (ADR 0125), nie krócej niż technologia bez wymagań epoki IV.
func test_cost_and_time() -> bool:
	var r := _research(["G1", "G4", "S1", "S3", "S5"] as Array[String])
	for code: String in WANT:
		assert_true(r.time_of(code) >= 4 * 60 * 60 * 1000, "%s trwa co najmniej 4 h" % code)
		assert_eq(r.cost_of(code), ResearchConfig.tech_cost(code), "%s: koszt z drzewka" % code)
	var before := r.cost_of("G12")
	r.done["G2"] = true
	assert_eq(r.cost_of("G12"), before, "G12 nie drożeje jak doktryna")
	return true


## G12 Kopalnie: +25% kamienia, tylko kamienia, bez poziomów.
func test_g12_stone_bonus() -> bool:
	assert_eq(TechTree.PRODUCTION_BONUS.get("G12", []), [R.STONE, 25], "G12: kamień +25%")
	var without := _research(["G1", "G4"] as Array[String])
	var with_mines := _research(["G1", "G4", "G12"] as Array[String])
	assert_eq(without.production_percent(R.STONE), 100, "bez G12 kamień 100%")
	assert_eq(with_mines.production_percent(R.STONE), 125, "z G12 kamień 125%")
	assert_eq(with_mines.production_percent(R.WOOD), 120, "drewno tylko z G1")
	assert_eq(with_mines.production_percent(R.FOOD), 100, "żywność bez zmian")
	assert_eq(with_mines.production_percent(R.GOLD), 100, "złoto bez zmian")
	return true


## Produkcja Kamieniołomu z G12 rośnie o 25% (Economy.rates), a ten sam zamek daje ten sam wynik.
func test_g12_quarry_rates() -> bool:
	var g := BuildGrid.new(TerrainMap.generate(1337))
	g.buildings[1] = Rect2i()
	g.kinds[1] = BuildingTypes.Kind.QUARRY
	g.levels[1] = 16
	var plain := Economy.rates(g, _research(["G1", "G4"] as Array[String]))
	var mines := Economy.rates(g, _research(["G1", "G4", "G12"] as Array[String]))
	@warning_ignore("integer_division")
	assert_eq(mines[R.STONE], plain[R.STONE] * 125 / 100, "kamień ×1,25")
	assert_eq(mines[R.WOOD], plain[R.WOOD], "drewno bez zmian")
	assert_eq(Economy.rates(g, _research(["G1", "G4", "G12"] as Array[String])), mines, "deterministycznie")
	return true
