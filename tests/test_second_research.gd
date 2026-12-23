extends TestCase
## U10 Kwatermistrzostwo (#1253, ADR 0218, epoka III, wymaga U6): dwa badania naraz ze wspólną kolejką. Serwer
## (`*_quartermasters.sql`, pgTAP `quartermasters_test.sql`) przyjmuje drugie badanie tylko z U10.

const T0 := 1_700_000_000_000
const MIN := 60 * 1000
const MIGRATION := "res://supabase/migrations/20270527100000_quartermasters.sql"


func _economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1 << 40
	return e


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Badania z U10, 2 dokupionymi miejscami i zaplanowanymi `codes` o czasach `minutes` (trwające).
func _running(codes: Array[String], minutes: Array[int]) -> Research:
	var r := _research(["U10"])
	r.extra_slots = 2
	for code in codes:
		assert_eq(r.start(code, 0, _economy(), T0), Research.Result.OK, "start %s" % code)
	for i in minutes.size():
		r.jobs[i].duration_ms = minutes[i] * MIN
	return r


func _codes(r: Research) -> Array[String]:
	var out: Array[String] = []
	for job in r.jobs:
		out.append(job.code)
	return out


func test_tech() -> bool:
	assert_eq(TechTree.tech_name("U10"), "Kwatermistrzostwo", "nazwa")
	assert_eq(TechTree.requires("U10"), ["U6"] as Array[String], "wymaga U6")
	assert_eq(_research(["U6"]).check("U10", 2), Research.Result.OK, "do zbadania w epoce III")
	assert_eq(_research(["U6"]).check("U10", 1), Research.Result.WRONG_AGE, "nie w epoce II")
	assert_eq(_research([]).check("U10", 2), Research.Result.MISSING_REQUIREMENTS, "bez U6 nie")
	assert_eq(ResearchConfig.tech_cost("U10"), [4100, 3075, 13335, 0] as Array[int], "koszt ×3, bez złota")
	assert_eq(ResearchConfig.tech_time_ms("U10"), 48600 * 1000, "13,5 h")
	assert_eq(_research(["U6"]).researchers(), 1, "bez U10 jedno badanie")
	assert_eq(_research(["U10"]).researchers(), 2, "z U10 dwa")
	return true


func test_two_run_third_waits() -> bool:
	var r := _running(["A39", "G1", "G2"], [])
	assert_eq(_codes(r), ["A39", "G1"] as Array[String], "trwają dwa")
	assert_eq(r.queue, ["G2"] as Array[String], "trzecie czeka we wspólnej kolejce")
	assert_eq(r.planned_count(), 3, "razem 3")
	r = _research(["U10"])
	var e := _economy()
	r.start("G1", 0, e, T0)
	assert_eq(r.cost_of("G2"), ResearchConfig.doctrine_cost(0, 1), "druga doktryna naraz: krok 1")
	assert_eq(r.start("G2", 0, e, T0), Research.Result.OK, "dwie doktryny z jednej gałęzi")
	assert_eq(r.check("G1", 0), Research.Result.QUEUED, "ta sama technologia tylko raz")
	r.start("A39", 0, e, T0)
	assert_eq(r.check("O1", 0), Research.Result.BUSY, "jedno czekające bez zakupu")
	return true


## 10 i 25 minut, a w kolejce O1 i O2: O1 rusza po 10, O2 po końcu O1 albo po 25.
func test_finish_independently_offline() -> bool:
	var r := _running(["A39", "G1", "O1", "O2"], [10, 25])
	var one := ResearchConfig.tech_time_ms("O1")
	assert_eq(r.finish_ms(), T0 + 10 * MIN, "najbliższy koniec")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(grid.terrain.center(), BuildingTypes.Kind.MANOR)
	var q := BuildQueue.new()
	q.update(T0 + 10 * MIN, grid, _economy(), r)
	assert_eq(_codes(r), ["G1", "O1"] as Array[String], "O1 na zwolnionym miejscu")
	assert_eq(r.job_of("O1").start_ms, T0 + 10 * MIN, "od chwili zwolnienia")
	q.update(T0 + 10 * MIN + one, grid, _economy(), r)
	assert_eq(r.job_of("O2").start_ms, T0 + 10 * MIN + one, "O2 po O1, bo G1 dalej trwa")
	q.update(T0 + 60 * MIN, grid, _economy(), r)
	assert_true(r.is_done("A39") and r.is_done("G1") and r.is_done("O1") and r.is_done("O2"), "wszystkie po nieobecności")
	assert_true(not r.is_busy(), "miejsca wolne")
	return true


func test_same_end_finishes_both() -> bool:
	var r := _running(["A39", "G1"], [10, 10])
	assert_eq(r.update(T0 + 10 * MIN), "A39", "najpierw wcześniej rozpoczęte")
	assert_eq(r.update(T0 + 10 * MIN), "G1", "potem drugie")
	assert_eq(r.update(T0 + 10 * MIN), "", "nic więcej")
	return true


func test_second_place_opens_with_u10() -> bool:
	var r := _research(["U6"])
	var e := _economy()
	r.extra_slots = 2
	for code: String in ["U10", "A39", "G1", "G2"]:
		assert_eq(r.start(code, 2, e, T0), Research.Result.OK, code)
	var end := r.finish_ms()
	r.update(end)
	assert_eq(_codes(r), ["A39", "G1"] as Array[String], "po U10 ruszają dwa czekające")
	assert_eq(r.job_of("G1").start_ms, end, "oba od końca U10")
	assert_eq(r.queue, ["G2"] as Array[String], "reszta czeka")
	return true


func test_ruler_perks_one_at_a_time() -> bool:
	var r := _research(["U10"])
	var e := _economy()
	assert_eq(r.start("A60", 0, e, T0), Research.Result.OK, "perk na wolnym miejscu")
	assert_eq(r.check("O23", 0), Research.Result.RULER_PERK_LOCKED, "inna linia zablokowana w trakcie badania")
	r = _research(["U10"])
	r.start("A39", 0, e, T0)
	assert_eq(r.check("A60", 0), Research.Result.OK, "perk obok zwykłego badania")
	r.start("G1", 0, e, T0)
	assert_eq(r.check("A60", 0), Research.Result.PERK_NOT_QUEUED, "bez wolnego miejsca perk nie czeka")
	return true


func test_save_round_trip() -> bool:
	var r := _running(["A39", "G1", "O1"], [10, 25])
	var d := r.save_data()
	assert_eq((d["active2"] as Dictionary)["code"], "G1", "drugie badanie w polu active2")
	var back := Research.new()
	assert_eq(back.load_data(JSON.parse_string(JSON.stringify(d)) as Dictionary, T0), 0, "nic nie pominięto")
	assert_eq(JSON.stringify(back.save_data()), JSON.stringify(d), "ten sam zapis")
	(d["done"] as Array).clear()
	back = Research.new()
	assert_eq(back.load_data(d, T0), 1, "bez U10 drugie badanie odpada")
	assert_eq(_codes(back), ["A39"] as Array[String], "zostaje pierwsze")
	return true


func test_queue_panel_and_research_panel_rows() -> bool:
	var r := _running(["A39", "G1", "O1"], [10, 25])
	var now := T0 + 5 * MIN
	var rows := QueuePanel.research_rows(r, now)
	assert_eq([rows[0].waiting, rows[1].waiting, rows[2].waiting], [false, false, true], "dwa trwające wiersze")
	assert_eq([rows[0].progress, rows[1].progress, rows[2].progress], [500, 200, -1], "paski obu")
	assert_eq(rows[2].time, Hud.format_time(5 * MIN + r.time_of("O1")), "czekające rusza po krótszym")
	var lines := ResearchPanel.detail_lines(r, "O2", 0, now, 300)
	assert_true(lines.size() <= ResearchPanel.DETAIL_LINES, "mieści się w panelu")
	assert_true((lines[-2][0] as String).contains("A39") and (lines[-1][0] as String).contains("G1"), "wiersze obu badań na dole")
	assert_true((lines[-1][0] as String).contains("kolejka 1/3"), "stan kolejki w ostatnim")
	assert_eq([lines[-2][5], lines[-1][5]], [500, 200], "paski na ekranie badań")
	assert_eq(ResearchPanel.running_lines(r, "A39", now, 300).size(), 1, "zaznaczone trwające ma czas przy tytule")
	assert_eq(ResearchPanel.start_label(_research(["U10"]), "A39"), Lang.t(ResearchPanel.START_LABEL), "Badaj przy wolnym miejscu")
	r = Research.new()
	r.start("A39", 0, _economy(), T0)
	assert_true(ResearchPanel.running_lines(r, "O2", now, 300).is_empty(), "bez U10 ekran jak dotąd")
	return true


func test_locked_tech_keeps_requirements() -> bool:
	var r := _running(["A39", "G1"], [10, 25])
	var lines := ResearchPanel.detail_lines(r, "O3", 0, T0, 300)
	assert_true(lines.any(func(l: Array) -> bool: return (l[0] as String).begins_with(Lang.t("Wymaga"))), "wymagania widoczne")
	return true


func test_server_rules_match() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains('"U10": [2, ["U6"]]'), "drzewko serwera")
	assert_true(sql.contains('"U10": [4100, 3075, 13335, 0, 48600000]'), "koszt i czas")
	assert_true(sql.contains("private.tech_done(p_castle, '%s') then %d else %d end" % [ResearchConfig.SECOND_RESEARCH_TECH,
			ResearchConfig.MAX_RESEARCHERS, ResearchConfig.RESEARCHERS]), "liczba badań jak Research.researchers")
	for key in Research.ACTIVE_KEYS:
		assert_true(sql.contains("private.research_job_ms(p_castle, '%s')" % key), "pole zapisu %s" % key)
	# lista perków rośnie z perkami epoki V (#47): najnowsza wersja `castle_research_problem`
	var perks_sql := FileAccess.get_file_as_string("res://supabase/migrations/20270606100000_research_active_in_tree.sql")
	assert_eq(perks_sql.count("array['%s']" % "', '".join(PackedStringArray(RulerPerks.tech_codes()))), 3,
			"perki władcy jak w grze: dwa badania naraz i kolejka")
	return true
