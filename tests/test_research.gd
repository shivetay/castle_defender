extends TestCase
## Badania (#12): dane drzewka zgodne z notatką Drzewko technologiczne, zależności, blokada epoki,
## koszt i czas, premie do produkcji, zapis i ekran drzewka.

const T0 := 1_700_000_000_000
const VIEW := Vector2(320, 180)


func _rich_economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1_000_000
	return e


## Bada technologię od razu do końca w zamku epoki V; zapasy uzupełnia, bo koszt doktryn rośnie.
func _finish(r: Research, code: String, economy: Economy) -> bool:
	for res in EconomyConfig.count():
		economy.amounts[res] = 1 << 50
	if r.start(code, 5, economy, T0) != Research.Result.OK:
		return false
	return r.update(T0 + r.jobs[0].duration_ms) == code


## 34 technologie MVP, S3 Dom zwiadowców (Zwiadowca, #92), 8 technologii perków władcy (#308), O25, G5
## technologie Obrony O5–O10 (#442), technologie żelaza epoki III z U2 i U3 (#461), A11, O26 i O27 (#106), A23 (#466)
## A12 Proch strzelniczy (#607), technologie jednostek epoki IV A24, A52–A55 (#619) i Obrony epoki IV O11–O13 (#611), G10 Saletra (#616), A13–A14 (#626), A25 (#627), A64 i O30 (#692), G28 (#372), O4 (#390), G12 (#609)
## oraz O14 Szkoła włoska (#956), technologie epoki V O15, O17, G13, A56 i A57 (#957), A15 Muszkiet (#963), A58 Gwintówka (#964)
## i G30 Kopalnia złota (#1036), G31 Złotnictwo (#1038), G32 Mennica (#1039), G33 Bankowość (#1040) i G15 Bank i weksle (#1041)
## i G7 Prawo targowe (#449), S4 i S6 (#448), G8 Trójpolówka i U5 Kodeks rycerski (#606), U8 Chorągwie (#609), G9 Cechy (#1249) i G14 Manufaktury (#1251), U4 Rogi bojowe i U6 Drugi plac budowy (#1250), U10 Kwatermistrzostwo (#1253)
## i perki władcy epoki IV A65, O31, G34 i U17 (#644) oraz A26 Kopia husarska (#1254) i A27 Pistolet kołowy (#965), A32 Petarda (#1262), U9 Musztra (#1252), O18 Kontrminy (#1263)
## i perki władcy epoki V A66, O32, G35 i U18 (#47) oraz A28 Kirys i lanca (#1088) i A59 Bębny wojskowe (#1091), G11 Spichlerz chroniony (#609) i G16 Magazyny kazamatowe (#1086).
func test_tree_has_161_unique_technologies() -> bool:
	assert_eq(TechTree.count(), 161,
			"34 technologie MVP, S3, 8 perków władcy, O25, G5 (#388), O5–O10 (#442), 10 z #461, 3 z #106, A23 (#466), A35, A36, A9, A10 i A30 (#105), S5 (#107), 7 perków epoki III z S14 (#39), A12 (#607), A24, A52–A55 (#619) O11–O13 (#611), G10 (#616), A13 i A14 (#626), A25 (#627), A64 i O30 (#692), G28 (#372), O4 (#390), G12 (#609), G29 (#819), O14 (#956), O15, O17, G13, A56 i A57 (#957), A15 (#963), A58 (#964), G30 (#1036), G31 (#1038), G32 (#1039), G33 (#1040), G15 (#1041) O16 i O19 (#1084), A17, A19 i A29 (#1087) O20–O22 (#1085) A16, A18, A20 i A37 (#1089), G7 (#449), S4 i S6 (#448) G8 i U5 (#606), U7 (#642), U8 (#609), 4 perki epoki IV (#644), A26 (#1254), A27 (#965), G9 (#1249), G14 (#1251), U4 (#1250), U9 (#1252), O18 (#1263) 4 perki epoki V (#47), G11 (#609), G16 (#1086), A33 i A34 (#1090) U11, U12 i G17 (#794) A67, A68, O33 i G36 (ADR 0244), O34 (ADR 0246)")
	var seen := {}
	for code in TechTree.codes():
		assert_true(not seen.has(code), "kod %s jest unikalny" % code)
		seen[code] = true
		assert_true(not TechTree.tech_name(code).is_empty(), "%s ma nazwę" % code)
	var sizes: Array[int] = []
	for b in TechTree.BRANCH_NAMES.size():
		sizes.append(TechTree.in_branch(b).size())
	assert_eq(sizes, [67, 34, 35, 18, 7] as Array[int], "Atak 67, Obrona 34, Gospodarka 35, Użyteczne 18, Specjalne 7")
	var mvp: Array[String] = ["A1", "A2", "A3", "A4", "A5", "A6", "A7", "A21", "A22", "A38", "A39", "A40", "A41",
			"A42", "A43", "A44", "A45", "A46", "A47", "O1", "O2", "O3", "G1", "G2", "G4", "G6", "G18", "G19", "G20",
			"G21", "G24", "U1", "S1", "S2", "S3"]
	for code in mvp:
		assert_true(TechTree.has(code), "%s z listy MVP (Plan MVP)" % code)
		assert_true(not TechTree.effect(code).is_empty(), "%s ma efekt" % code)
	return true


## Zależności i epoki z notatki, z jej sekcją „Zmienione zależności”.
func test_dependencies_and_ages_from_note() -> bool:
	var expected := {
		"A3": ["G24"], "A4": ["A1"], "A5": ["A4"], "A6": ["A1"], "A7": ["A2", "A43"], "A21": ["A38"],
		"A22": ["A7"], "A38": ["G19"], "A40": ["G18"], "A41": ["A40"], "A42": ["G18"], "A43": ["G19"],
		"A44": ["A41"], "A45": ["A38"], "A46": ["A45"], "A47": ["A2"], "O3": ["O2"], "G4": ["G1"],
		"G5": ["G2"], "G6": ["G4"], "G19": ["G18"], "G20": ["G2"], "G24": ["G1"], "S3": ["S1"],
		# perki władcy (#308): poziom 2 wymaga poziomu 1 tej samej linii
		"A61": ["A60"], "O24": ["O23"], "G26": ["G25"], "U15": ["U14"],
		# technologie Obrony epoki II i III (#442)
		"O4": ["O3"], "O5": ["O1"], "O6": ["G6"], "O7": ["O6"], "O8": ["O6"], "O9": ["O5", "O6"], "O10": ["O3", "O6"],
		# technologie produkcji żelaza epoki III (#461), A8 wymaga też A48 (Zmienione zależności)
		"G22": ["G1"], "G23": ["G4", "G22"], "A48": ["G23"], "A49": ["A48"], "A50": ["A48"], "A51": ["A49", "A22"],
		"A8": ["A2", "A48"], "U13": ["U2", "U3"], "U7": ["U2", "U13"], "U3": ["U1"],
		# manewry i zadania obrony epoki III (#106, ADR 0030)
		"A11": ["A7"], "O26": ["O6"], "O27": ["O26"],
		# Halabarda (#466, ADR 0038)
		"A23": ["A8"],
		# Saletra (#616, ADR 0077): Prochownia
		"G10": ["A12"],
		# artyleria (#105, ADR 0046)
		"A35": ["A2"], "A36": ["A35"], "A9": ["A6"], "A10": ["A5"], "A30": ["A6"],
		# S5 Doktryna (#107, ADR 0047)
		"S5": ["S3"],
		# Fałszywe ślady i Fałszywe stanowiska (#448, ADR 0188)
		"S4": ["S2"], "S6": ["S4"],
		# perki władcy epoki III (#39, ADR 0054): poziom 3 wymaga poziomu 2, perki zamiany wymagają S14
		"A62": ["A61"], "O28": ["O24"], "G27": ["G26"], "U16": ["U15"], "S14": ["S5"], "A63": ["S14"], "O29": ["S14"],
		# perki władcy epoki IV (#644, ADR 0203): poziom 4 wymaga poziomu 3
		"A65": ["A62"], "O31": ["O28"], "G34": ["G27"], "U17": ["U16"],
		# perki władcy epoki V (#47, ADR 0224): poziom 5 wymaga poziomu 4
		"A66": ["A65"], "O32": ["O31"], "G35": ["G34"], "U18": ["U17"],
		# A12 Proch strzelniczy (#607, ADR 0060): przejście III → IV
		"A12": ["A9"],
		# technologie jednostek epoki IV (#619)
		"A24": ["A23"], "A52": ["A48"], "A53": ["A8", "A7"], "A54": ["A12", "A3"], "A55": ["A12", "A48"],
		# Artyleria epoki IV (#626, ADR 0078)
		"A13": ["A12"], "A14": ["A13"],
		# Wóz bojowy (#627, ADR 0080)
		"A25": ["A12"],
		# technologie Obrony epoki IV (#611)
		"O11": ["A12"], "O12": ["O7"], "O13": ["O11"],
		# konnica na machiny (#692, ADR 0087)
		"A64": ["A7"], "O30": ["O1"], "O34": ["A42"],
		# pozostałe technologie epoki IV (#609): Kopalnie
		"G12": ["G4"],
		# ochrona zapasów (#609, #1086, ADR 0233)
		"G11": ["G8"], "G16": ["G11"], "G17": ["G14"],
		# Kodeks rycerski i Trójpolówka (#606, ADR 0189)
		"U5": ["U3"], "G8": ["G5"],
		# U8 Chorągwie (#609): +10 morale oddziałów ataku
		"U8": ["U5"],
		# U9 Musztra (#1252): marsz i praca w ataku 15% szybciej
		"U9": ["U8"],
		# U11 i U12 (#794): 50% rannych wraca, +1 oddział w fali
		"U11": ["U7"], "U12": ["U9"],
		# U4 Rogi bojowe (#1250): zadania obrony 20% szybciej
		"U4": ["U1"],
		# U6 Drugi plac budowy (#1250): dwie budowy naraz
		"U6": ["U4"],
		# U10 Kwatermistrzostwo (#1253): dwa badania naraz
		"U10": ["U6"],
		# Powroźnictwo (#819, ADR 0101): Powroźnik
		"G29": ["G20"],
		# O14 Szkoła włoska (#956, ADR 0126): przejście IV → V
		"O14": ["O11", "O13"],
		# technologie epoki V (#957)
		"O15": ["O14"], "O17": ["O14"], "G13": ["G10", "G23"], "A56": ["A55"], "A57": ["A49", "A24"],
		"A15": ["A13"], "A58": ["A15"], "A17": ["A15"], "A19": ["A17"], "A29": ["A17"],
		# A26 Kopia husarska (#1254, ADR 0204): Husarz
		"A26": ["A22"],
		"A59": ["U8"],  # Bębny wojskowe (#1091, ADR 0230): Dobosz
		"A28": ["A26"],  # Kirys i lanca (#1088, ADR 0229): Ułan i Kirasjer
		"A33": ["A32"], "A34": ["A16"],  # inżynieria epoki VI (#1090, ADR 0235)
		"A32": ["A16"],  # Petarda (#1262, ADR 0217): Petardier
		# A27 Pistolet kołowy (#965, ADR 0205): Rajtar
		"A27": ["A15"],
		# artyleria epoki VI (#1089, ADR 0184)
		"A16": ["A14"], "A18": ["A16"], "A20": ["A18"], "A37": ["A18"],
		# G30 Kopalnia złota (#1036, ADR 0148): przejście I → II
		"G30": ["G4"],
		# G31 Złotnictwo (#1038, ADR 0148): przejście II → III, druga blokada G6
		"G31": ["G30", "G6"],
		# G32 Mennica (#1039, ADR 0148): przejście III → IV, druga blokada G23
		"G32": ["G31", "G23"],
		# G33 Bankowość (#1040, ADR 0148): przejście IV → V, druga blokada G12
		"G33": ["G32", "G12"],
		# G15 Bank i weksle (#1041, ADR 0148): Kantor na Bank, druga blokada G13, od #449 także G7, od #1084 ★ V → VI
		"G15": ["G33", "G13", "G7"],
		# G7 Prawo targowe (#449): +2% złota skrzyni
		"G7": ["G5"],
		# G9 Cechy rzemieślnicze (#1249) i G14 Manufaktury (#1251): krótsza budowa
		"G9": ["G7"], "G14": ["G9"],
		# O16 Rawelin i O19 System fortów zewnętrznych (#1084, ADR 0182): O19 to przejście V → VI
		"O16": ["O12", "O14"], "O18": ["O15"], "O19": ["O16", "O17"],
		# obrona epoki VI (#1085, ADR 0180)
		"O20": ["O19"], "O21": ["O17"], "O22": ["O19"],
	}
	for code in TechTree.codes():
		var want: Array[String] = []
		want.assign(expected.get(code, []) as Array)
		assert_eq(TechTree.requires(code), want, "%s wymaga" % code)
	# G4 Kamieniarstwo w epoce I (#315): kamień z własnej produkcji bez agresywnej gry.
	var age_two: Array[String] = ["A5", "A6", "A22", "A46", "A47", "G5", "G6", "S3", "A61", "O24", "G26", "U15", "O5", "U3", "A36", "A64", "O30", "O34", "O4", "G29", "S4", "U4",
			"G31"]
	var age_three: Array[String] = ["O6", "O7", "O8", "O9", "O10", "G22", "G23", "A48", "A49", "A50", "A51", "A8", "U13", "U7", "U6", "U10",
			"A11", "O26", "O27", "A23", "A9", "A10", "A30", "S5", "A62", "O28", "G27", "U16", "S14", "A63", "O29", "A12", "G32", "G7", "G9", "S6", "U5", "G8"]
	var age_four: Array[String] = ["A24", "A52", "A53", "A54", "A55", "A13", "A14", "A25", "O11", "O12", "O13", "G10", "G11", "G12", "U8",
			"O14", "G33", "A65", "O31", "G34", "U17"]
	var age_five: Array[String] = ["O15", "O17", "G13", "A56", "A57", "A15", "A58", "A17", "A16", "G14", "G15", "O16", "O18", "O19", "A26", "A27", "A32", "U9",
			"A66", "O32", "G35", "U18"]
	var age_six: Array[String] = ["A19", "A29", "A28", "A59", "A18", "A20", "A37", "O20", "O21", "O22", "G16", "A33", "A34", "U11", "U12", "G17"]
	for code in TechTree.codes():
		var want := 5 if age_six.has(code) else 4 if age_five.has(code) else 3 if age_four.has(code) else (2 if age_three.has(code) else (1 if age_two.has(code) else 0))
		assert_eq(TechTree.age(code), want, "%s: epoka" % code)
	assert_true(TechTree.is_key("O1") and TechTree.is_key("G6"), "O1 i G6 kluczowe (★)")
	assert_true(TechTree.is_key("G1") and TechTree.is_key("A7"), "G1 i A7 kluczowe (★, przejście I → II, #34)")
	var keys := 0
	for code in TechTree.codes():
		keys += int(TechTree.is_key(code))
	assert_true(TechTree.is_key("A12"), "A12 kluczowa (★, przejście III → IV, #607)")
	assert_true(TechTree.is_key("O14"), "O14 kluczowa (★, przejście IV → V, #956)")
	assert_true(TechTree.is_key("G30"), "G30 kluczowa (★, przejście I → II, #1036)")
	assert_true(TechTree.is_key("G31"), "G31 kluczowa (★, przejście II → III, #1038)")
	assert_true(TechTree.is_key("G32"), "G32 kluczowa (★, przejście III → IV, #1039)")
	assert_true(TechTree.is_key("G33"), "G33 kluczowa (★, przejście IV → V, #1040)")
	assert_eq(keys, 12, "kluczowe: O1, G1, A7, G30 (I → II), G6, G31 (II → III), A12, G32 (III → IV), O14 i G33 (IV → V), O19 i G15 (V → VI)")
	return true


func test_requirements_exist_are_not_later_and_have_no_cycles() -> bool:
	for code in TechTree.codes():
		for req in TechTree.requires(code):
			assert_true(TechTree.has(req), "%s: wymagana %s istnieje" % [code, req])
			assert_true(TechTree.age(req) <= TechTree.age(code), "%s: wymagana %s nie jest z późniejszej epoki" % [code, req])
	# każdą technologię da się zbadać, idąc po kolei przez drzewko (brak cykli)
	var r := Research.new()
	var e := _rich_economy()
	var progress := true
	while progress:
		progress = false
		for code in TechTree.codes():
			if r.check(code, 5) == Research.Result.OK and _finish(r, code, e):
				progress = true
	# pierwsza linia perków władcy (#308) blokuje pozostałe 3 linie po 5 technologii (#47), a pierwszy perk zamiany
	# (#39) drugi perk zamiany
	assert_eq(r.done.size(), TechTree.count() - 16, "wszystkie technologie osiągalne poza innymi perkami")
	assert_eq(RulerPerks.chosen_line(r.done), 0, "jedna linia perków")
	assert_eq(RulerPerks.chosen_swap(r.done), 0, "jeden perk zamiany")
	return true


func test_requirements_and_age_block_research() -> bool:
	var r := Research.new()
	var e := _rich_economy()
	assert_eq(r.start("A7", 0, e, T0), Research.Result.MISSING_REQUIREMENTS, "A7 bez A2 i A43")
	assert_eq(r.missing("A7"), ["A2", "A43"] as Array[String], "brakuje obu")
	assert_eq(r.start("A46", 0, e, T0), Research.Result.WRONG_AGE, "technologia epoki II w epoce I")
	assert_eq(r.start("G6", 0, e, T0), Research.Result.WRONG_AGE, "G6 w epoce I")
	assert_eq(r.start("XX", 0, e, T0), Research.Result.UNKNOWN, "nieznany kod")
	assert_eq(r.start("A2", 0, e, T0), Research.Result.OK, "A2 bez wymagań")
	assert_eq(r.check("A2", 0), Research.Result.QUEUED, "A2 już trwa")
	r.update(T0 + r.jobs[0].duration_ms)
	assert_eq(r.check("A2", 0), Research.Result.OK, "A2 to doktryna: można badać kolejny poziom")
	assert_eq(r.check("A43", 0), Research.Result.MISSING_REQUIREMENTS, "Rymarstwo wymaga Garbarstwa")
	for code: String in ["G18", "G19", "A43"]:
		_finish(r, code, e)
	assert_eq(r.check("G18", 0), Research.Result.ALREADY_DONE, "zwykła technologia drugi raz nie")
	assert_eq(r.check("A7", 0), Research.Result.OK, "po A2 i A43 Strzemię dostępne")
	assert_eq(r.check("A47", 1), Research.Result.OK, "w epoce II A47 (po A2) dostępne")
	assert_eq(r.check("A47", 0), Research.Result.WRONG_AGE, "ale nie w epoce I")
	return true


func test_cost_is_spent_and_research_ends_on_time() -> bool:
	var r := Research.new()
	var e := Economy.new(T0)
	var before: Array[int] = []
	before.assign(e.amounts)
	var price := r.cost_of("A1")
	assert_eq(r.start("A1", 0, e, T0), Research.Result.OK, "start")
	for res in price.size():
		assert_eq(e.amounts[res], before[res] - price[res], "pobrano koszt (%s)" % EconomyConfig.NAMES[res])
	assert_eq(r.update(T0 + r.jobs[0].duration_ms - 1), "", "milisekundę przed końcem jeszcze trwa")
	assert_eq(r.jobs[0].remaining_ms(T0 + r.jobs[0].duration_ms - 1), 1, "zostaje 1 ms")
	assert_eq(r.update(T0 + r.jobs[0].duration_ms + 10 * 3600 * 1000), "A1", "kończy się także po długiej nieobecności")
	assert_true(r.is_done("A1") and not r.is_busy(), "zbadane i wolne")
	var poor := Economy.new(T0)
	poor.amounts = [0, 0, 0, 0] as Array[int]
	assert_eq(Research.new().start("A1", 0, poor, T0), Research.Result.NO_RESOURCES, "bez surowców nie rusza")
	return true


func test_regular_technology_has_fixed_age_cost() -> bool:
	var r := Research.new()
	var e := _rich_economy()
	var c0 := r.cost_of("G19")
	var t0 := r.time_of("G19")
	assert_eq(c0, ResearchConfig.tech_cost("G19"), "zwykła technologia po koszcie z drzewka")
	_finish(r, "A39", e)
	_finish(r, "G18", e)
	_finish(r, "A1", e)
	assert_eq(r.cost_of("G19"), c0, "zwykła technologia nie drożeje po innych technologiach")
	assert_eq(r.time_of("G19"), t0, "czas też nie rośnie")
	return true


func test_doctrine_cost_grows_with_each_doctrine() -> bool:
	var r := Research.new()
	var e := _rich_economy()
	assert_true(TechTree.is_doctrine("A1") and TechTree.is_doctrine("G2"), "A1 i G2 to doktryny")
	assert_true(not TechTree.is_doctrine("A39"), "A39 nie jest doktryną")
	for code in TechTree.DOCTRINES:
		assert_true(TechTree.has(code), "doktryna %s jest w drzewku" % code)
	var c0 := r.cost_of("A1")
	assert_eq(c0, ResearchConfig.doctrine_cost(0, 0), "pierwsza doktryna po koszcie bazowym")
	_finish(r, "A39", e)
	assert_eq(r.cost_of("A1"), c0, "zwykła technologia nie podnosi kosztu doktryny")
	_finish(r, "A1", e)
	var c1 := r.cost_of("A2")
	assert_eq(c1[0], c0[0] * ResearchConfig.COST_STEP_PERCENT / 100, "druga doktryna ×1,6")
	assert_eq(c1, ResearchConfig.doctrine_cost(0, 1), "druga doktryna to krok 1")
	r.start("A2", 1, e, T0)
	assert_eq(r.cost_of("G2"), ResearchConfig.doctrine_cost(0, 2), "doktryna w toku też podnosi koszt")
	assert_eq(r.cost_of("G18"), ResearchConfig.tech_cost("G18"), "zwykła technologia dalej bez kroku doktryn")
	assert_eq(ResearchConfig.doctrine_cost(0, 5), ResearchConfig.doctrine_cost(0, 5), "deterministycznie")
	return true


func test_save_round_trip_and_v1_migration() -> bool:
	var r := Research.new()
	var e := _rich_economy()
	_finish(r, "A2", e)
	_finish(r, "G1", e)
	_finish(r, "G24", e)
	r.start("A3", 0, e, T0 + 5000)
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var d := SaveGame.to_dict(1337, grid, e, BuildQueue.new(), r)
	var s := SaveGame.from_dict(JSON.parse_string(JSON.stringify(d)) as Dictionary, T0)
	assert_true(s != null, "zapis czytelny")
	if s != null:
		assert_eq(s.research.done.keys(), ["A2", "G1", "G24"], "zbadane po odczycie")
		assert_eq(s.research.jobs[0].code, "A3", "trwające badanie")
		assert_eq(s.research.jobs[0].start_ms, r.jobs[0].start_ms, "początek badania")
		assert_eq(s.research.jobs[0].duration_ms, r.jobs[0].duration_ms, "czas badania")
		assert_eq(s.research.jobs[0].cost, r.jobs[0].cost, "zapłacony koszt")
	# zapis sprzed badań (wersja 1)
	var v1 := d.duplicate(true)
	v1["version"] = 1
	v1.erase("research")
	var old := SaveGame.from_dict(v1, T0)
	assert_true(old != null and old.research.done.is_empty() and not old.research.is_busy(), "wersja 1 → puste badania")
	# nieznane kody są pomijane
	var bad := Research.new()
	var skipped := bad.load_data({"done": ["A1", "Z9"], "active": {"code": "Q1"}}, T0)
	assert_eq(skipped, 2, "pominięto nieznane wpisy")
	assert_true(bad.is_done("A1") and not bad.is_busy(), "dobre wpisy zostały")
	return true


func test_panel_layout_fits_screen() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var tabs := ResearchPanel.tab_rects(b.x, b.y)
	assert_eq(tabs.size(), 5, "5 zakładek")
	for i in tabs.size():
		assert_true(tabs[i].size.y >= 12 and tabs[i].size.x >= 12, "zakładka ≥ 12×12")
		assert_true(PixelFont.text_width(TechTree.BRANCH_NAMES[i]) <= tabs[i].size.x - 2, "nazwa gałęzi mieści się")
	assert_true(tabs[-1].end.x <= b.y, "zakładki w granicach treści")
	var row := Hud.row_y(VIEW)
	# kafelki gałęzi w podzakładce epoki (#619), za kolumną epok; w epoce I bez niej
	for player_age: int in [0, Ages.COUNT - 1]:
		for branch in TechTree.BRANCH_NAMES.size():
			for tab in player_age + 1:
				var codes := ResearchPanel.codes_in(branch, tab, player_age)
				var tiles := ResearchPanel.tile_rects(ResearchPanel.grid_left(b.x, player_age), b.y, codes.size())
				for i in tiles.size():
					assert_true(tiles[i].size.y >= 12 and tiles[i].size.x >= 12, "kafelek ≥ 12×12")
					assert_true(tiles[i].end.x <= b.y, "kafelek w granicach treści")
					assert_true(tiles[i].end.y <= ResearchPanel.DETAIL_Y, "kafelki nad szczegółami")
					assert_true(PixelFont.text_width(codes[i]) <= tiles[i].size.x - 2, "kod %s mieści się" % codes[i])
	assert_true(ResearchPanel.DETAIL_Y + ResearchPanel.DETAIL_LINES * (PixelFont.LINE + 2) <= row,
			"linie szczegółów nad przyciskami")
	assert_true(not ResearchPanel.start_rect(VIEW, b.y).intersects(ResearchPanel.close_rect(VIEW, b.y)), "Badaj i Zamknij osobno")
	return true


func test_panel_targets() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var T := ResearchPanel.Target
	assert_eq(ResearchPanel.target_at(ResearchPanel.close_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y, 19), T.CLOSE, "Zamknij")
	assert_eq(ResearchPanel.target_at(ResearchPanel.start_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y, 19), T.START, "Badaj")
	var tabs := ResearchPanel.tab_rects(b.x, b.y)
	assert_eq(ResearchPanel.target_at(tabs[2].get_center(), VIEW, b.x, b.y, 19), T.TAB + 2, "zakładka Gospodarka")
	var tiles := ResearchPanel.tile_rects(b.x, b.y, 19)
	assert_eq(ResearchPanel.target_at(tiles[18].get_center(), VIEW, b.x, b.y, 19), T.TILE + 18, "ostatni kafelek Ataku")
	assert_eq(ResearchPanel.target_at(tiles[18].get_center(), VIEW, b.x, b.y, 3), T.NONE, "w Obronie tam pusto")
	return true


func test_panel_texts() -> bool:
	var r := Research.new()
	assert_eq(ResearchPanel.state_text(r, "A1", 0, T0), "dostępna", "dostępna")
	assert_eq(ResearchPanel.state_text(r, "A7", 0, T0), "zablokowana", "brak wymagań")
	assert_eq(ResearchPanel.state_text(r, "A46", 0, T0), "Epoka II", "późniejsza epoka")
	r.start("A1", 0, _rich_economy(), T0)
	assert_eq(ResearchPanel.state_text(r, "A1", 0, T0 + r.jobs[0].duration_ms - 1000), "w toku 0:01", "w toku")
	assert_eq(ResearchPanel.requires_text("G1", 300), "Bez wymagań", "bez wymagań (Gospodarka bada Dwór)")
	assert_eq(ResearchPanel.requires_text("A1", 300), "Wymaga: Kwatery żołdaków", "Atak: budynek badań (#165)")
	assert_eq(ResearchPanel.requires_text("A7", 300), "Wymaga: Kwatery żołdaków, A2 Łuk kompozytowy, A43 Rymarstwo", "z nazwami")
	assert_eq(ResearchPanel.requires_text("A7", 130), "Wymaga: Kwatery, A2, A43", "za wąsko: same kody")
	assert_true(PixelFont.text_width(ResearchPanel.requires_text("A7", 60)) <= 60, "jeszcze węziej: przycięte (review #157)")
	var long := ResearchPanel.fit_text(TechTree.effect("A42"), 100)
	assert_true(PixelFont.text_width(long) <= 100 and long.ends_with("..."), "długi efekt przycięty")
	assert_eq(ResearchPanel.fit_text("+20% drewna", 300), "+20% drewna", "krótki bez zmian")
	return true


func test_hud_research_button() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var research := Hud.column_rect(b.y, Hud.column_targets(false).find(Hud.Target.RESEARCH), true)
	assert_eq(Hud.target_at(research.get_center(), VIEW, b.x, b.y, false, false), Hud.Target.RESEARCH, "oglądanie: Badania w kolumnie")
	assert_true(Hud.target_at(research.get_center(), VIEW, b.x, b.y, true, false) != Hud.Target.RESEARCH, "w trybie budowy nie")
	assert_true(not Hud.research_rect(VIEW, b.y).intersects(Hud.right_corner_rect(VIEW, b.y)), "Badaj obok Zamknij")
	return true


## Efekty G1 i G2 (+20% drewna, +15% żywności) zmieniają produkcję od chwili zbadania.
func test_production_bonus_from_research() -> bool:
	var r := Research.new()
	var e := _rich_economy()
	var base := Economy.rates(null)
	assert_eq(Economy.rates(null, r), base, "bez badań bez premii")
	_finish(r, "G1", e)
	_finish(r, "G2", e)
	var bonus := Economy.rates(null, r)
	assert_eq(bonus[EconomyConfig.Res.WOOD], base[EconomyConfig.Res.WOOD] * 120 / 100, "+20% drewna")
	assert_eq(bonus[EconomyConfig.Res.FOOD], base[EconomyConfig.Res.FOOD] * 115 / 100, "+15% żywności")
	assert_eq(bonus[EconomyConfig.Res.STONE], base[EconomyConfig.Res.STONE], "kamień bez zmian")
	return true


## Badanie kończy się w kolejce w porządku czasu: premia liczy się od chwili zbadania także
## wtedy, gdy gra nadrabia nieobecność jednym skokiem.
func test_bonus_starts_when_research_ends_during_absence() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var hour := 3600 * 1000
	var jump := _economy_at(T0)
	var r := Research.new()
	r.start("G1", 0, jump, T0)
	var finish := r.finish_ms()
	BuildQueue.new().update(finish + 10 * hour, grid, jump, r)
	assert_true(r.is_done("G1"), "zbadane po powrocie")
	# ten sam przebieg ręcznie: do końca badania bez premii, potem z premią
	var ref := _economy_at(T0)
	var spent := ResearchConfig.doctrine_cost(0, 0)
	ref.spend(spent)
	ref.update(finish, Economy.rates(grid))
	var done := Research.new()
	done.done["G1"] = true
	ref.update(finish + 10 * hour, Economy.rates(grid, done))
	assert_eq(jump.amounts, ref.amounts, "jeden skok = odcinek bez premii + odcinek z premią")
	return true


func _economy_at(t: int) -> Economy:
	var e := Economy.new(t)
	e.amounts = [500, 300, 300, 50] as Array[int]
	return e


## Review #139: odliczanie badania na górnym pasku mieści się obok surowców w najgorszym przypadku.
func test_research_countdown_fits_top_bar() -> bool:
	assert_eq(Hud.top_right_text("", "Epoka I · 550 r.", "Bad. 0:42"), "Bad. 0:42  Epoka I · 550 r.", "badanie i epoka")
	assert_eq(Hud.top_right_text("0:05", "Epoka I · 550 r.", "Bad. 0:42"), "0:05  Bad. 0:42  Epoka I · 550 r.", "budowa, badanie, epoka")
	var worst := Hud.top_right_text("12:00:00 +3", "Epoka I · 750 r.", "Bad. 12:00:00")
	var amounts: Array[int] = [1000, 1000, 1000, 9999]
	var xs := Hud.resource_layout(amounts, Hud.CORNER_INSET)
	var right := 320 - Hud.CORNER_INSET
	assert_true(xs[-1] + 4 <= right - PixelFont.text_width(worst), "„%s” nie wchodzi na surowce" % worst)
	return true


## Review #139: wczytane trwające badanie musi spełniać wymagania, jak przy check().
func test_loaded_active_research_needs_requirements() -> bool:
	var r := Research.new()
	var skipped := r.load_data({"done": [], "active": {"code": "A7", "start_ms": T0, "duration_ms": 1000}}, T0)
	assert_eq(skipped, 1, "A7 bez A2 i A43 pominięte")
	assert_true(not r.is_busy(), "nic się nie bada")
	skipped = r.load_data({"done": ["A2", "G18", "G19", "A43"], "active": {"code": "A7", "duration_ms": 1000}}, T0)
	assert_eq(skipped, 0, "z wymaganiami wraca")
	assert_eq(r.jobs[0].code, "A7", "A7 w toku")
	return true



## #165: technologię bada budynek jej gałęzi (notatka Drzewko technologiczne). Atak w Koszarach,
## reszta w Dworze, który stoi zawsze; S3 bada Chata tropicieli (od S1), która po nim staje się Domem zwiadowców.
func test_research_needs_branch_building() -> bool:
	const K := BuildingTypes.Kind
	assert_eq(ResearchConfig.research_building("A1"), K.BARRACKS, "Atak: Kwatery")
	assert_eq(ResearchConfig.research_building("A22"), K.BARRACKS, "Atak epoki II: Kwatery")
	assert_eq(ResearchConfig.research_building("O1"), K.MANOR, "Obrona: Dwór")
	assert_eq(ResearchConfig.research_building("G4"), K.MANOR, "Gospodarka: Dwór")
	assert_eq(ResearchConfig.research_building("U1"), K.MANOR, "Użyteczne: Dwór")
	assert_eq(ResearchConfig.research_building("S1"), K.SIGNAL_TOWER, "Specjalne epoki I: Wieża ogniowa (#35)")
	assert_eq(ResearchConfig.research_building("S2"), K.MANOR, "S2 nie wymaga Wieży ogniowej, którą odblokowuje")
	assert_eq(ResearchConfig.research_building("S3"), K.SCOUT_HOUSE, "S3 bada Stanica zwiadu, którą odblokowuje S1 (#28)")
	for code in TechTree.codes():
		var kind := ResearchConfig.research_building(code)
		assert_true(BuildConfig.required_tech(kind) != code, "%s: budynek badań nie zależy od samej technologii" % code)
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 1)
	var r := Research.new()
	var e := _rich_economy()
	assert_eq(r.check("A1", 0, grid), Research.Result.NO_BUILDING, "bez Kwater Atak zablokowany")
	assert_eq(r.start("A1", 0, e, T0, grid), Research.Result.NO_BUILDING, "i nie startuje")
	assert_true(not r.is_busy(), "nic się nie bada")
	assert_eq(Research.building_hint("A1"), "Najpierw postaw: Kwatery żołdaków", "komunikat")
	assert_eq(ResearchPanel.state_text(r, "A1", 0, T0, grid), "brak budynku", "stan na ekranie")
	assert_eq(r.check("G1", 0, grid), Research.Result.OK, "Gospodarka bez Kwater działa")
	var spot := grid.spot_near(grid.buildings[grid.manor_id()].position, K.BARRACKS, 20)
	var barracks := grid.place(spot, K.BARRACKS, 0)
	assert_eq(r.check("A1", 0, grid), Research.Result.NO_BUILDING, "plac budowy Kwater jeszcze nie wystarcza")
	grid.upgrade(barracks)
	assert_eq(r.check("A1", 0, grid), Research.Result.OK, "gotowe Kwatery odblokowują Atak")
	assert_eq(r.start("A1", 0, e, T0, grid), Research.Result.OK, "badanie startuje")
	var lines := ResearchPanel.detail_lines(Research.new(), "A1", 0, T0, 296, [], BuildGrid.new(grid.terrain))
	var found := false
	for l: Array in lines:
		if (l[0] as String).begins_with("Wymaga: Kwatery") and l.size() > 3 and (l[3] as PackedStringArray).has("Kwatery żołdaków"):
			found = true
	assert_true(found, "szczegóły: brakujące Kwatery żołdaków na czerwono")
	return true


## Technologie z późniejszej epoki są ukryte do przejścia, także po zbadaniu wymagań (#562, ADR 0052);
## z bieżącej i wcześniejszych epok widać wszystkie.
func test_later_age_hidden_until_requirements_done() -> bool:
	var r := Research.new()
	assert_true(r.is_visible("A1", 0), "epoka I zawsze widoczna")
	assert_true(r.is_visible("A4", 0), "epoka I widoczna, choć brak A1")
	assert_true(not r.is_visible("A6", 0), "A6 (epoka II, wymaga A1) ukryta")
	assert_true(not r.is_visible("A22", 0), "A22 ukryta bez A7")
	var attack := TechTree.in_branch(TechTree.Branch.ATTACK)
	assert_true(r.visible_of(attack, 0).size() < attack.size(), "w Ataku część kafelków ukryta")
	r.done["A1"] = true
	assert_true(not r.is_visible("A6", 0), "A6 nadal ukryta w epoce I po zbadaniu A1 (#562)")
	assert_true(r.is_visible("A5", 1), "w epoce II widać całe drzewko epoki II")
	assert_true(r.is_visible("G6", 1) and not Research.new().is_visible("G6", 0), "G6 ukryte w epoce I")
	for b in TechTree.BRANCH_NAMES.size():
		assert_true(Research.new().visible_of(TechTree.in_branch(b), 0).size() > 0, "każda gałąź ma kafelek na starcie")
	return true


## #562: Młyn wodny (G5, epoka II) nie wyskakuje w epoce I po zbadaniu G2; epoka I widzi I, II widzi
## I–II, III widzi I–III, a zbadana technologia zostaje widoczna.
func test_visibility_follows_player_age() -> bool:
	var r := Research.new()
	r.done["G2"] = true
	assert_true(not r.is_visible("G5", 0), "G5 ukryty w epoce I mimo G2")
	assert_true(r.is_visible("G5", 1), "G5 widoczny w epoce II")
	for age in Ages.COUNT:
		for b in TechTree.BRANCH_NAMES.size():
			for code in TechTree.in_branch(b):
				assert_eq(Research.new().is_visible(code, age), TechTree.age(code) <= age,
						"%s w epoce %d" % [code, age])
	var done := Research.new()
	done.done["G5"] = true
	assert_true(done.is_visible("G5", 0), "zbadana zostaje widoczna")
	assert_eq(r.visible_of(TechLinks.unlocks("G2"), 0).has("G5"), false, "„Odblokowuje” bez G5 w epoce I")
	return true


## Ukryte technologie nie zdradzają się w „Odblokowuje” ani „Powiązane”.
func test_hidden_techs_not_in_details() -> bool:
	var lines := ResearchPanel.detail_lines(Research.new(), "A7", 0, 0, 296)
	for l: Array in lines:
		assert_true(not (l[0] as String).contains("A22"), "A22 ukryte w szczegółach A7")
	return true
