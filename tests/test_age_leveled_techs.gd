extends TestCase
## Technologie z poziomem na epokę (TechTree.AGE_LEVELED, ADR 0244): O33 Sztuka pułapek i G36 Organizacja pracy,
## a wspólne reguły poziomów też dla A67 i A68 (`test_soldier_techs.gd`).
## Poziom N da się zbadać od epoki N, kosztuje i trwa tyle, co technologia bez wymagań tej epoki, i nie wchodzi do
## wspólnej puli doktryn. Serwer liczy to samo (`*_age_leveled_techs.sql`, pgTAP `age_leveled_techs_test.sql`).

const MIGRATION := "res://supabase/migrations/20270630100000_age_leveled_techs.sql"
## Najnowsze `research_age_leveled` i `research_step_cost`, z A67 i A68.
const CODES_MIGRATION := "res://supabase/migrations/20270630110000_soldier_techs.sql"
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
const P := RulerPerks.Perk


func _economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1 << 40
	return e


func _finish(r: Research, code: String, age: int) -> Research.Result:
	var result := r.start(code, age, _economy(), T0)
	if result == Research.Result.OK:
		r.update(r.jobs[0].finish_ms())
	return result


func _with_level(code: String, level: int) -> Research:
	var r := Research.new()
	if level > 0:
		r.done[code] = true
	if level > 1:
		r.levels[code] = level
	return r


func _grid() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(12345))
	grid.place(grid.manor_spot(64), K.MANOR, Ages.LEVELS_PER_AGE)
	return grid


func test_one_level_per_age() -> bool:
	for code in TechTree.AGE_LEVELED:
		assert_true(TechTree.is_leveled(code) and not TechTree.is_doctrine(code), "%s z poziomami, bez puli doktryn" % code)
		assert_eq(TechTree.age(code), 0, "%s od epoki I" % code)
		assert_eq(TechTree.max_level_any(code), Ages.COUNT, "%s: poziom na epokę" % code)
		var r := Research.new()
		for a in Ages.COUNT:
			assert_eq(_finish(r, code, a), Research.Result.OK, "%s poziom %d" % [code, a + 1])
			assert_eq(r.level(code), a + 1, "%s: poziom" % code)
			assert_eq(r.check(code, a), Research.Result.MAX_LEVEL, "%s: drugi poziom w epoce nie" % code)
	assert_eq(TechTree.max_level("G1", 0), 3, "doktryny bez zmian")
	return true


## Koszt i czas poziomu to suma i czas jego epoki w składzie gałęzi. Liczby wpisane ręcznie, jak w teście pgTAP.
func test_level_cost_and_time() -> bool:
	assert_eq(_with_level("O33", 0).cost_of("O33"), [60, 100, 40, 0] as Array[int], "O33 poziom 1")
	assert_eq(_with_level("O33", 1).cost_of("O33"), [270, 450, 180, 0] as Array[int], "O33 poziom 2")
	assert_eq(_with_level("G36", 2).cost_of("G36"), [1800, 900, 900, 0] as Array[int], "G36 poziom 3")
	assert_eq(_with_level("G36", 5).cost_of("G36"), [115200, 57600, 57600, 0] as Array[int], "G36 poziom 6")
	var hours: Array[int] = [60, 30 * 60, 2 * 3600, 4 * 3600, 5 * 3600, 6 * 3600]
	for i in hours.size():
		assert_eq(_with_level("O33", i).time_of("O33"), hours[i] * 1000, "O33 czas poziomu %d" % (i + 1))
	return true


func test_levels_do_not_raise_doctrine_cost() -> bool:
	var r := _with_level("O33", 1)
	r.done["G36"] = true
	assert_eq(r.cost_of("G1"), ResearchConfig.doctrine_cost(0, 0), "G1 po koszcie pierwszej doktryny")
	var o := _with_level("G1", 3)
	assert_eq(o.cost_of("O33"), [60, 100, 40, 0] as Array[int], "doktryny nie podnoszą kosztu O33")
	return true


## Czekający poziom oddaje przy anulowaniu tyle, ile kosztował.
func test_queued_level_refund() -> bool:
	var r := _with_level("O33", 1)
	var e := _economy()
	e.capacities.fill(1 << 50)
	assert_eq(r.start("A39", 1, e, T0), Research.Result.OK, "pierwsze trwa")
	var before := e.amounts.duplicate()
	assert_eq(r.start("O33", 1, e, T0), Research.Result.OK, "O33 czeka")
	assert_eq(before[0] - e.amounts[0], 270, "pobrano koszt poziomu 2")
	assert_eq(r.cancel("O33", e), Research.Result.OK, "anulowanie")
	assert_eq(e.amounts, before, "zwrot całego kosztu")
	return true


func test_trap_limit_grows_with_level() -> bool:
	# epoki I–VI z Warsztatem 5: 15…65 bez technologii, 19…89 z poziomem równym epoce
	for a in Ages.COUNT:
		assert_eq(TrapConfig.limit((a + 1) * 5, 5, a + 1), [19, 33, 47, 61, 75, 89][a], "epoka %d" % (a + 1))
	assert_eq(TrapConfig.tech_bonus(null), 0, "bez badań")
	assert_eq(TrapConfig.tech_bonus(_with_level("O33", 3)), 12, "poziom 3: +12")
	var grid := _grid()
	var base := TrapConfig.limit_for(grid)
	var q := BuildQueue.new()
	var r := Research.new()
	var e := _economy()
	r.start("O33", 0, e, T0)
	e.last_update_ms = T0
	q.update(r.finish_ms(), grid, e, r)
	assert_eq(TrapConfig.limit_for(grid), base + 4, "działa od ukończenia badania")
	var loaded := SaveGame.from_dict(SaveGame.to_dict(12345, grid, e, q, r), T0)
	assert_eq(TrapConfig.limit_for(loaded.grid), base + 4, "wraca po wczytaniu zapisu")
	return true


## Rozbiórka Warsztatu zabiera tylko pułapki ponad limit Dworu z technologią.
func test_workshop_demolition_keeps_tech_traps() -> bool:
	var grid := _grid()
	grid.trap_bonus = 4
	var plan := DefensePlan.new()
	for i in 16:
		plan.add_trap(TrapConfig.Kind.CALTROPS, Vector2i(i, 0))
	assert_eq(plan.traps_lost_with(grid, K.SIEGE_WORKSHOP), 2, "limit 10 + 4")
	assert_eq(plan.trim_traps(grid), 2, "tyle samo znika")
	return true


func test_shorter_build_and_research() -> bool:
	assert_eq(BuildConfig.time_cut(_with_level("G36", 1)), 1, "poziom 1: 1%")
	var all := _with_level("G36", 6)
	all.done["G9"] = true
	all.done["G14"] = true
	assert_eq(BuildConfig.time_cut(all), 19, "z Cechami i Manufakturami 19%")
	assert_eq(BuildQueue.time_ms(1000000, K.TOWER, P.NONE, "", 19), 810000, "budowa -19%")
	assert_eq(_with_level("G36", 1).time_of("A39"), 59400, "badanie 60 s -1%")
	assert_eq(_with_level("G36", 6).time_of("A39"), 56400, "badanie 60 s -6%")
	assert_eq(Research.new().time_of("A39"), 60000, "bez technologii bez zmian")
	var r := _with_level("G36", 2)
	for code: String in ["G25", "G26", "G27", "G34"]:
		r.done[code] = true
	assert_eq(r.time_of("A39"), 49980, "Uczony 51 s, potem -2%")
	return true


func test_save_round_trip() -> bool:
	var r := _with_level("O33", 6)
	r.done["G36"] = true
	r.start("G36", 1, _economy(), T0)
	var d := r.save_data()
	var back := Research.new()
	assert_eq(back.load_data(d, T0), 0, "nic nie pominięto")
	assert_eq(back.level("O33"), 6, "poziom 6 wraca")
	assert_eq(back.save_data(), d, "ten sam zapis")
	assert_eq(Research.new().load_data({"done": ["O33"], "levels": {"O33": 7}}, T0), 1, "poziom 7 odrzucony")
	return true


func test_panel_texts_fit() -> bool:
	assert_eq(ResearchPanel.level_text(_with_level("O33", 1), "O33", 1), "Limit pułapek +4, następny poziom +8", "O33")
	assert_eq(ResearchPanel.level_text(_with_level("O33", 2), "O33", 1), "Limit pułapek +8", "najwyższy w epoce")
	assert_eq(ResearchPanel.level_text(_with_level("G36", 1), "G36", 1), "Budowa i badania -1% czasu, następny poziom -2%", "G36")
	assert_eq(ResearchPanel.level_text(Research.new(), "G36", 1), "", "przed badaniem")
	for code in TechTree.AGE_LEVELED:
		for level in Ages.COUNT + 1:
			for line: Array in ResearchPanel.detail_lines(_with_level(code, level), code, 5, T0, 296):
				assert_true(PixelFont.text_width(line[0] as String) <= 296, "mieści się: %s" % line[0])
	return true


func test_server_counts_the_same() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	var codes: Array[String] = []
	for code in TechTree.AGE_LEVELED:
		codes.append("'%s'" % code)
	var codes_sql := FileAccess.get_file_as_string(CODES_MIGRATION)
	assert_true(codes_sql.contains("select array[%s]::text[]" % ", ".join(codes)), "AGE_LEVELED w funkcji")
	assert_true(sql.contains("+ %d * private.tech_level(p_castle, '%s')" % [TrapConfig.TRAPS_PER_TECH_LEVEL, TrapConfig.LIMIT_TECH]),
			"premia limitu pułapek")
	assert_true(sql.contains("select %d * private.tech_level(p_castle, '%s')" % [ResearchConfig.WORK_CUT_PER_LEVEL,
			ResearchConfig.WORK_TECH]), "skrócenie czasu")
	# koszt i czas poziomu: suma epoki, udziały gałęzi i czas epoki
	var sums: Array[int] = []
	for row: Array in ResearchConfig.BASE_COST:
		sums.append(int(row[0]) + int(row[1]) + int(row[2]) + int(row[3]))
	assert_true(codes_sql.contains("array%s" % str(sums)), "sumy epok")
	assert_true(sql.contains("array%s" % str(ResearchConfig.BASE_TIME_S)), "czasy epok")
	for code in TechTree.AGE_LEVELED:
		assert_true(codes_sql.contains("when '%s' then array%s" % [code, str(ResearchConfig.BRANCH_SHARE[TechTree.branch(code)])]),
				"%s: skład gałęzi" % code)
	return true


func test_deterministic() -> bool:
	var a := Research.new()
	var b := Research.new()
	for i in 4:
		for code in TechTree.AGE_LEVELED:
			_finish(a, code, i)
			_finish(b, code, i)
	assert_eq(a.save_data(), b.save_data(), "ten sam przebieg, ten sam stan")
	return true
