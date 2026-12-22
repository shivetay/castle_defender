extends TestCase
## Technologie epoki V (#957): O15 Okładziny ziemne, O17 Krzyżowy ogień, G13 Wielki piec, A56 Hajducy i A57 Gwardia.
## Są w drzewku z epoką V i wymaganiami z notatki Drzewko technologiczne, z efektami „wkrótce”, dopóki ich budynków,
## bastionów i jednostek nie podepną zadania z #46 (O15 działa od #958: Kurtyna ziemna, G13 od #960: Odlewnia dział,
## A56 od #961: Hajduk, A57 od #962: Gwardzista z partyzaną).
## Blokuje je epoka zamku i nie są doktrynami.
## Drzewko serwera (`private.tech_tree`) pilnuje tests/test_army_research_goods_sanity.gd, a tabelę kosztów
## tests/test_research_tree_cost.gd.

const VIEW := Vector2(320, 180)
const MIGRATION := "res://supabase/migrations/20270108100000_age_five_techs.sql"
## Kod → [gałąź, wymagane].
const WANT := {
	"O15": [TechTree.Branch.DEFENSE, ["O14"]],
	"O17": [TechTree.Branch.DEFENSE, ["O14"]],
	"G13": [TechTree.Branch.ECONOMY, ["G10", "G23"]],
	"A56": [TechTree.Branch.ATTACK, ["A55"]],
	"A57": [TechTree.Branch.ATTACK, ["A49", "A24"]],
}
## Zamek z wymaganiami wszystkich nowych technologii (bez nich samych).
const BASE: Array[String] = ["O14", "G10", "G23", "A55", "A49", "A24"]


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
		assert_eq(TechTree.age(code), 4, "%s: epoka V" % code)
		var req: Array[String] = []
		req.assign(want[1] as Array)
		assert_eq(TechTree.requires(code), req, "%s: wymagania" % code)
		assert_true(not TechTree.is_key(code), "%s nie jest kluczowa" % code)
		assert_true(not TechTree.is_doctrine(code) and not TechTree.is_leveled(code), "%s nie jest doktryną" % code)
		assert_eq(TechTree.max_level(code, 4), 1, "%s ma jeden poziom" % code)
		assert_eq(TechTree.effect(code).ends_with("wkrótce)"), not code in ["O15", "O17", "G13", "A56", "A57"], "%s: efekt wejdzie w swoim tickecie" % code)
		assert_true(not TechTree.COST_FACTOR.has(code), "%s bez mnożnika kosztu" % code)
		assert_eq(Battle.battle_tech_codes().has(code), code in ["O15", "O17"], "%s w bitwie tylko O15 (tabela kul, #958) i O17 (Bastion, #959)" % code)
		assert_true(not TechTree.PRODUCTION_BONUS.has(code), "%s nie zmienia produkcji" % code)
		var lab := BuildingTypes.Kind.BARRACKS if int(want[0]) == TechTree.Branch.ATTACK else BuildingTypes.Kind.MANOR
		assert_eq(ResearchConfig.research_building(code), lab, "%s: badanie w budynku gałęzi" % code)
	assert_true(TechTree.effect("O15").contains("Kurtyna ziemna z okładziną"), "O15: Kurtyna ziemna")
	assert_true(TechTree.effect("O17").contains("+25%"), "O17: bastiony +25% obrażeń")
	assert_true(TechTree.effect("G13").contains("Odlewnia dział") and TechTree.effect("G13").contains("żelaza"),
			"G13: Odlewnia dział i żelazo, jak w notatce")
	assert_true(TechTree.effect("A56").contains("Hajduk"), "A56: Hajduk")
	assert_true(TechTree.effect("A57").contains("Gwardzista z partyzaną"), "A57: Gwardzista")
	return true


func test_age_gating() -> bool:
	var all := _research(BASE)
	for code: String in WANT:
		assert_eq(all.check(code, 3), Research.Result.WRONG_AGE, "%s nie w epoce IV" % code)
		assert_eq(all.check(code, 4), Research.Result.OK, "%s w epoce V z wymaganiami" % code)
	var none := _research([] as Array[String])
	for code: String in WANT:
		assert_eq(none.check(code, 4), Research.Result.MISSING_REQUIREMENTS, "%s bez wymagań" % code)
	var half := _research(["G10", "A49"] as Array[String])
	assert_eq(half.check("G13", 4), Research.Result.MISSING_REQUIREMENTS, "G13 bez G23")
	assert_eq(half.check("A57", 4), Research.Result.MISSING_REQUIREMENTS, "A57 bez A24")
	return true


## Koszt i czas z miejsca w drzewku (ADR 0125); deterministyczne, nie krócej niż technologia bez wymagań epoki V.
func test_cost_and_time() -> bool:
	var r := Research.new()
	for code: String in WANT:
		assert_true(r.time_of(code) >= ResearchConfig.BASE_TIME_S[4] * 1000, "%s trwa co najmniej 5 h" % code)
		assert_eq(r.cost_of(code), ResearchConfig.tech_cost(code), "%s: koszt z drzewka" % code)
		assert_eq(ResearchConfig.tech_cost(code), ResearchConfig.tech_cost(code), "%s: ten sam koszt za każdym razem" % code)
	return true


## Podzakładka V pokazuje nowe technologie w każdej gałęzi; opisy mieszczą się w dwóch liniach szczegółów.
func test_age_five_tabs() -> bool:
	assert_eq(ResearchPanel.codes_in(TechTree.Branch.DEFENSE, 4, 4), ["O32", "O15", "O16", "O17", "O18", "O19"] as Array[String], "Obrona V (od #1084 z O16 i O19, od #1263 z O18)")
	assert_eq(ResearchPanel.codes_in(TechTree.Branch.ECONOMY, 4, 4), ["G13", "G14", "G15", "G35"] as Array[String],
			"Gospodarka V (od #1041 z G15 Bank i weksle, od #1251 z G14 Manufaktury)")
	assert_eq(ResearchPanel.codes_in(TechTree.Branch.ATTACK, 4, 4), ["A56", "A57", "A26", "A15", "A58", "A27", "A17", "A16", "A32", "A66"] as Array[String],
			"Atak V (od #963 z A15 Muszkiet, od #964 z A58 Gwintówka, od #1087 z A17 Bagnet, od #1089 z A16 Szkoła saperów, od #1254 z A26 Kopia husarska, od #965 z A27 Pistolet kołowy, od #1262 z A32 Petarda)")
	assert_eq(ResearchPanel.last_tab_age(), 5, "ostatnia podzakładka to epoka VI (od #1087)")
	var b := Hud.content_bounds(VIEW, Rect2())
	for code: String in WANT:
		var lines := PixelFont.wrap(TechTree.effect(code), int(b.y - b.x))
		assert_true(lines.size() <= 2, "opis %s w dwóch liniach" % code)
	for code: String in ["G15", "O16", "O19"]:
		assert_true(PixelFont.wrap(TechTree.effect(code), int(b.y - b.x)).size() <= 2, "opis %s w dwóch liniach (#1041, #1084)" % code)
	return true


## Serwer zna nowe technologie z tą samą epoką i wymaganiami (pełne drzewko porównuje test sanity).
func test_server_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	for code: String in WANT:
		var req: Array[String] = []
		for r: String in WANT[code][1]:
			req.append("\"%s\"" % r)
		assert_true(sql.contains("\"%s\": [4, [%s]]" % [code, ", ".join(req)]), "%s w private.tech_tree" % code)
	return true
