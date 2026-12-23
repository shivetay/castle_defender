extends TestCase
## Kolejka badań z miejscami za złoto (#527, ADR 0102): 1 miejsce czekające za darmo, do 4 dokupionych po cenach
## miejsc budowy, koszt przy dodaniu, zwrot przy anulowaniu, start czekającego w chwili końca poprzedniego (także
## offline), tylko technologie z już zbadanymi wymaganiami i bez perków władcy, zapis i odczyt.
## Te same reguły sprawdza `supabase/tests/database/research_queue_test.sql`.

const T0 := 1_700_000_000_000
const R := EconomyConfig.Res


func _economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1 << 40
	return e


func test_codes_used_here() -> bool:
	assert_true(not (TechTree.is_doctrine("A39")), "A39 to zwykła technologia")
	assert_true(not (TechTree.is_doctrine("O1")), "O1 to zwykła technologia")
	assert_true(TechTree.is_doctrine("G1") and TechTree.is_doctrine("G2"), "G1 i G2 to doktryny")
	assert_true(RulerPerks.tech_codes().has("A60"), "A60 to perk władcy")
	return true


func test_slot_prices_like_build_queue() -> bool:
	var prices: Array[int] = []
	for owned in ResearchConfig.MAX_EXTRA_SLOTS:
		prices.append(ResearchConfig.slot_price(owned))
	assert_eq(prices, [100, 125, 156, 195] as Array[int], "ceny jak miejsca budowy")
	assert_eq(ResearchConfig.slot_price(ResearchConfig.MAX_EXTRA_SLOTS), -1, "po limicie nie ma ceny")
	assert_eq(Research.new().waiting_capacity(), 1, "bez zakupu czeka 1 badanie")
	return true


func test_queue_takes_cost_and_starts_after_active() -> bool:
	var r := Research.new()
	var e := _economy()
	assert_eq(r.start("A39", 0, e, T0), Research.Result.OK, "pierwsze badanie startuje")
	var before := e.amounts.duplicate()
	assert_eq(r.start("O1", 0, e, T0 + 5), Research.Result.OK, "drugie czeka w kolejce")
	assert_eq(r.jobs[0].code, "A39", "trwa pierwsze")
	assert_eq(r.queue, ["O1"] as Array[String], "drugie w kolejce")
	assert_eq(e.amounts[R.WOOD], before[R.WOOD] - ResearchConfig.tech_cost("O1")[R.WOOD], "koszt pobrany przy dodaniu")
	assert_eq(r.start("O2", 0, e, T0), Research.Result.BUSY, "kolejka pełna przy 1 miejscu")
	assert_eq(Research.MESSAGES[Research.Result.BUSY], "Kolejka badań pełna", "komunikat pełnej kolejki")
	var end := T0 + r.jobs[0].duration_ms
	assert_eq(r.update(end), "A39", "pierwsze kończy się")
	assert_eq(r.jobs[0].code, "O1", "czekające startuje")
	assert_eq(r.jobs[0].start_ms, end, "w chwili końca poprzedniego")
	assert_true(r.queue.is_empty(), "kolejka pusta")
	return true


func test_offline_chain_finishes_both() -> bool:
	var r := Research.new()
	var e := _economy()
	r.start("A39", 0, e, T0)
	r.start("O1", 0, e, T0)
	var q := BuildQueue.new()
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(grid.terrain.center(), BuildingTypes.Kind.MANOR)
	q.update(T0 + ResearchConfig.tech_time_ms("A39") + ResearchConfig.tech_time_ms("O1"), grid, e, r)
	assert_true(r.is_done("A39") and r.is_done("O1"), "oba zbadane po nieobecności")
	assert_true(not (r.is_busy()), "badacz wolny")
	return true


func test_only_researched_requirements() -> bool:
	var r := Research.new()
	var e := _economy()
	r.start("O2", 0, e, T0)
	assert_eq(r.check("O3", 0), Research.Result.MISSING_REQUIREMENTS, "O3 nie czeka za trwającym O2")
	assert_eq(r.check("O2", 0), Research.Result.QUEUED, "ten sam kod tylko raz")
	assert_eq(r.check("A60", 0), Research.Result.PERK_NOT_QUEUED, "perk władcy bez kolejki")
	assert_eq(r.check("A46", 0), Research.Result.WRONG_AGE, "nie z późniejszej epoki")
	return true


func test_doctrine_cost_counts_queue_and_refund_is_top_step() -> bool:
	var r := Research.new()
	var e := _economy()
	r.extra_slots = 1
	r.start("G1", 0, e, T0)
	assert_eq(r.cost_of("G2"), ResearchConfig.doctrine_cost(0, 1), "G2 za trwającą G1: krok 1")
	r.start("G2", 0, e, T0)
	assert_eq(r.cost_of("A39"), ResearchConfig.tech_cost("A39"), "zwykła technologia bez kroku")
	e.amounts[R.WOOD] = 0
	assert_eq(r.cancel("G2", e), Research.Result.OK, "czekające da się anulować")
	assert_eq(e.amounts[R.WOOD], ResearchConfig.doctrine_cost(0, 1)[R.WOOD], "zwrot najwyższego kroku")
	assert_eq(r.cancel("G1", e), Research.Result.NOT_QUEUED, "trwającego nie da się anulować")
	assert_eq(r.cost_of("G2"), ResearchConfig.doctrine_cost(0, 1), "po anulowaniu znów krok 1")
	return true


func test_cancel_empties_queue() -> bool:
	var r := Research.new()
	var e := _economy()
	r.start("A39", 0, e, T0)
	r.start("O1", 0, e, T0)
	var gold := e.amounts[R.GOLD]
	r.cancel("O1", e)
	assert_eq(e.amounts[R.GOLD], gold, "badanie epoki I nie kosztuje złota")
	assert_true(r.queue.is_empty(), "kolejka pusta po anulowaniu")
	return true


func test_buy_slot() -> bool:
	var r := Research.new()
	var e := Economy.new(T0)
	e.amounts[R.GOLD] = 99
	assert_eq(r.buy_slot(e), Research.Result.NO_GOLD_SLOT, "za mało złota")
	assert_eq(r.extra_slots, 0, "bez miejsca")
	e.amounts[R.GOLD] = 1000
	for i in ResearchConfig.MAX_EXTRA_SLOTS:
		assert_eq(r.buy_slot(e), Research.Result.OK, "zakup miejsca %d" % (i + 1))
	assert_eq(e.amounts[R.GOLD], 1000 - 576, "cała ścieżka 576 zł")
	assert_eq(r.waiting_capacity(), 5, "1 + 4 miejsca")
	assert_eq(r.buy_slot(e), Research.Result.SLOTS_MAX, "po limicie")
	return true


func test_save_and_load_queue() -> bool:
	var r := Research.new()
	var e := _economy()
	r.extra_slots = 2
	r.start("A39", 0, e, T0)
	r.start("O1", 0, e, T0)
	r.start("G1", 0, e, T0)
	var d := r.save_data()
	assert_eq(d["queue"], ["O1", "G1"] as Array[String], "kolejka w zapisie")
	assert_eq(d["extra_slots"], 2, "miejsca w zapisie")
	var back := Research.new()
	assert_eq(back.load_data(JSON.parse_string(JSON.stringify(d)) as Dictionary, T0), 0, "nic nie pominięto")
	assert_eq(back.queue, ["O1", "G1"] as Array[String], "kolejka po odczycie")
	assert_eq(back.extra_slots, 2, "miejsca po odczycie")
	assert_true(not (Research.new().save_data().has("queue")), "pusta kolejka bez pola")
	var bad := {"done": [], "active": {"code": "A39", "start_ms": T0, "duration_ms": 1}, "queue": ["O3", "A60", "A39", "O1", "O2"]}
	var b := Research.new()
	assert_eq(b.load_data(bad, T0), 4, "pominięte: brak wymagań, perk, duplikat, ponad limit")
	assert_eq(b.queue, ["O1"] as Array[String], "zostaje to, co się mieści")
	return true


func test_panel_labels() -> bool:
	var r := Research.new()
	var e := _economy()
	assert_eq(ResearchPanel.start_label(r, "A39"), ResearchPanel.START_LABEL, "wolny badacz: Badaj")
	r.start("A39", 0, e, T0)
	assert_eq(ResearchPanel.start_label(r, "O1"), ResearchPanel.QUEUE_LABEL, "trwa badanie: Do kolejki")
	r.start("O1", 0, e, T0)
	assert_eq(ResearchPanel.start_label(r, "O1"), ResearchPanel.CANCEL_LABEL, "czekające: Anuluj")
	assert_eq(ResearchPanel.buy_label(r), "+100 Zł", "cena pierwszego miejsca")
	assert_eq(ResearchPanel.state_text(r, "O1", 0, T0), "w kolejce 1", "stan czekającego")
	var line := ResearchPanel.queue_text(r, T0)
	assert_true(line.contains("kolejka 1/1: O1"), "linia kolejki: %s" % line)
	var view := Vector2(320, 180)
	var right := 320.0 - Hud.CORNER_INSET
	assert_true(not (ResearchPanel.buy_rect(view, right).intersects(ResearchPanel.start_rect(view, right))), "zakup obok Badaj")
	assert_eq(ResearchPanel.target_at(ResearchPanel.buy_rect(view, right).get_center(), view, Hud.CORNER_INSET, right,
			0, false, 0, true), ResearchPanel.Target.BUY, "dotknięcie kupuje miejsce")
	for res: Research.Result in Research.Result.values():
		assert_true(PixelFont.text_width(Research.MESSAGES[res]) <= 320 - 16, "komunikat mieści się")
	return true


func test_server_constants_match_game() -> bool:
	var sql := FileAccess.get_file_as_string("res://supabase/migrations/20261211120000_research_queue.sql")
	assert_true(sql.contains("FREE_WAITING = %d" % ResearchConfig.FREE_WAITING), "znacznik FREE_WAITING")
	assert_true(sql.contains("> %d + private.research_extra_slots(p_castle)" % ResearchConfig.FREE_WAITING), "limit kolejki")
	assert_true(sql.contains("MAX_EXTRA_SLOTS = %d" % ResearchConfig.MAX_EXTRA_SLOTS), "znacznik MAX_EXTRA_SLOTS")
	assert_true(sql.contains("private.json_int(p_castle -> 'research' -> 'extra_slots', 0, %d)" % ResearchConfig.MAX_EXTRA_SLOTS),
			"zakres miejsc")
	var perks := PackedStringArray()
	for code in RulerPerks.tech_codes():
		perks.append("'%s'" % code)
	# lista perków rośnie z perkami epoki V (#47): najnowsza wersja `castle_research_problem`
	var perks_sql := FileAccess.get_file_as_string("res://supabase/migrations/20270606100000_research_active_in_tree.sql")
	assert_true(perks_sql.contains("array[%s]" % ", ".join(perks)), "perki władcy jak RulerPerks.tech_codes")
	for owned in ResearchConfig.MAX_EXTRA_SLOTS:
		assert_eq(ResearchConfig.slot_price(owned), BuildConfig.slot_price(owned), "ceny jak private.queue_slots_gold")
	return true
