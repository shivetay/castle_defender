extends TestCase
## Rozkazy każdej fali na ekranie planu (ADR 0176): zakładki fal, oddział rezerwy bez własnego rozkazu i edycja.


const AXE := UnitTypes.Unit.AXE_WARRIOR
const T := AttackPanel.Target


## Plan 2 + 2 + 1 toporników na bocie 0.
func _panel(plan: AttackPlan = AttackPlan.new()) -> AttackPanel:
	var planner := AttackPlanner.new()
	planner.textures = BuildingTextures.new()
	planner.open(BotRoster.generate(0), plan, [[AXE, 3], [AXE, 3], [AXE, 3], [AXE, 3], [AXE, 3]], [2, 2, 1] as Array[int], 0)
	var panel := AttackPanel.new()
	panel.planner = planner
	panel.changed.connect(func(_m: String) -> void: planner.settle())
	return panel


func _free(panel: AttackPanel) -> void:
	panel.planner.free()
	panel.free()


func test_open_gives_orders_to_first_wave_only() -> bool:
	var panel := _panel()
	var p := panel.planner
	assert_eq(p.plan.orders.size(), 2, "rozkazy tylko 1. fali")
	assert_true(not p.inherits(1) and p.inherits(3) and p.inherits(5), "rezerwy dziedziczą")
	assert_eq(p.inherited_text(3), "Jak oddział 1 z fali 1", "opis po kim")
	assert_eq(p.plan.problem(5, 0, p.research, AttackPlanner.unit_list(p.squads), p.waves), "", "plan można wysłać")
	_free(panel)
	return true


func test_tabs_select_wave_and_tiles_count_from_one() -> bool:
	var panel := _panel()
	var p := panel.planner
	panel.activate(T.WAVE + 1)
	assert_eq([p.wave(), p.selected], [2, 3], "zakładka wybiera 1. oddział fali")
	panel.activate(T.SQUAD + 1)
	assert_eq(p.selected, 4, "kafelek liczy się w fali")
	panel.activate(T.WAVE + 2)
	assert_eq([p.wave(), p.selected], [3, 5], "3. fala")
	assert_eq(p.plan.orders.size(), 2, "samo oglądanie nie tworzy rozkazów")
	_free(panel)
	return true


## Zmiana daje rezerwie własny rozkaz, start po oddziale zostaje w fali, a Wyczyść wraca do dziedziczenia.
func test_edit_and_clear_reserve_order() -> bool:
	var panel := _panel()
	var p := panel.planner
	panel.activate(T.SQUAD + 0)
	p.order().target = p.bot.grid.buildings[p.bot.objective].position
	panel.activate(T.WAVE + 1)
	assert_eq(p.order().target, p.plan.order_for(1).target, "odziedziczony cel widać")
	for i in 4:
		panel.activate(T.START)
	var own := p.plan.order_for(3)
	assert_true(own != null and not p.inherits(3), "własny rozkaz")
	assert_eq([own.start, own.start_value], [AttackPlan.Start.AFTER_SQUAD, 4], "czeka tylko na oddział swojej fali")
	assert_eq(AttackPlanner.start_text(own, 3), "po oddz. 2", "numer w fali")
	assert_eq(own.target, p.plan.order_for(1).target, "kopia celu")
	assert_eq(p.plan.problem(5, 0, p.research, AttackPlanner.unit_list(p.squads), p.waves), "", "plan można wysłać")
	panel.activate(T.START)
	assert_true(p.inherits(3), "powrót do tego samego co fala 1: znów dziedziczy")
	panel.activate(T.RETREAT)
	assert_true(not p.inherits(3), "własny odwrót")
	panel.activate(T.CLEAR)
	assert_true(p.inherits(3), "Wyczyść wraca do dziedziczenia")
	_free(panel)
	return true


## Rezerwa osłaniana przez oddział z innej fali: partner z fali 1 nie przechodzi do jej rozkazu.
func test_escort_stays_in_wave() -> bool:
	var panel := _panel()
	var p := panel.planner
	panel.activate(T.WAVE + 1)
	panel.choose(AttackPlan.Manoeuvre.COVER)
	if p.plan.order_for(3) != null:
		assert_eq(p.plan.order_for(3).escort, 4, "partner z 2. fali")
	panel.activate(T.WAVE + 2)
	panel.choose(AttackPlan.Manoeuvre.COVER)
	assert_true(p.plan.order_for(5) == null, "sam w fali: bez osłony i bez własnego rozkazu")
	_free(panel)
	return true


## Zapisany plan przy innych falach: rozkaz zostaje przy swojej fali i numerze w niej, a partner i start idą z nim.
func test_orders_follow_their_wave() -> bool:
	var plan := AttackPlan.new()
	plan.waves = [3, 2] as Array[int]
	plan.add(4, AttackPlan.Manoeuvre.FRONTAL).retreat_percent = 30
	plan.order_for(4).start = AttackPlan.Start.AFTER_SQUAD
	plan.order_for(4).start_value = 5
	plan.add(3, AttackPlan.Manoeuvre.FLANK)
	plan = AttackPlan.from_dict(JSON.parse_string(JSON.stringify(plan.to_dict())) as Dictionary)
	var panel := _panel(plan)  # teraz 2 + 2 + 1
	assert_eq([plan.order_for(3).retreat_percent, plan.order_for(3).start_value], [30, 4], "1. oddział 2. fali dalej czeka na drugi")
	assert_eq(plan.waves, [2, 2, 1] as Array[int], "plan zna nowe fale")
	assert_true(panel.planner.inherits(4) and panel.planner.inherits(5), "rozkaz 3. oddziału 1. fali nie przeszedł na rezerwę")
	assert_true(not plan.orders.any(func(o: AttackPlan.Order) -> bool: return o.manoeuvre == AttackPlan.Manoeuvre.FLANK), "i wypadł")
	_free(panel)
	var old := AttackPlan.new()  # stary zapis: plan samej 1. fali, bez wielkości fal
	for i in 5:
		old.add(i + 1, AttackPlan.Manoeuvre.FLANK)
	panel = _panel(old)
	assert_eq(old.orders.size(), 2, "stary plan zostaje przy 1. fali")
	_free(panel)
	return true


## Szturm wybrany wprost dla rezerwy zostaje po ponownym otwarciu planu, choć wygląda jak rozkaz domyślny.
func test_chosen_default_survives_reopening() -> bool:
	var panel := _panel()
	var p := panel.planner
	p.plan.order_for(1).manoeuvre = AttackPlan.Manoeuvre.FLANK
	panel.activate(T.WAVE + 1)
	panel.choose(AttackPlan.Manoeuvre.FRONTAL)
	assert_true(not p.inherits(3), "własny szturm zamiast oskrzydlenia")
	p.open(p.bot, p.plan, p.squads, p.waves, 0)
	assert_true(not p.inherits(3), "po ponownym otwarciu też")
	_free(panel)
	return true


## Nieudane dotknięcie mapy nie zmienia oddziału, który dziedziczy Osłonę z partnerem z 1. fali.
func test_failed_tap_keeps_inheriting() -> bool:
	var panel := _panel()
	var p := panel.planner
	p.plan.order_for(1).manoeuvre = AttackPlan.Manoeuvre.COVER
	p.plan.order_for(1).escort = 2
	panel.activate(T.WAVE + 1)
	assert_true(p.edit() != null, "dotknięcie, które niczego nie ustawia")
	p.settle()
	assert_true(p.inherits(3), "dalej dziedziczy")
	_free(panel)
	return true


func test_route_starts_at_wave_camp() -> bool:
	var panel := _panel()
	var p := panel.planner
	var t := p.bot.grid.terrain
	p.plan.side2 = AttackSide.second_options(t, [0, 1, 2, 3] as Array[int], AttackSide.default_side(t))[0]
	p.bot.spawn2 = AttackSide.second_cell(t, p.plan.side2, p.bot.spawn)
	assert_eq([p.camp_of(1), p.camp_of(3), p.camp_of(5)], [p.bot.spawn, p.bot.spawn2, p.bot.spawn], "fale 1 i 3 z obozu 1, 2 z obozu 2")
	assert_eq(AttackPlanner.arrow_cells(p.order_of(3), p.bot, AttackPlan.NO_TARGET, AttackPlan.NO_TARGET, 0, 0, p.camp_of(3))[0], p.bot.spawn2, "strzałka od obozu 2")
	_free(panel)
	return true
