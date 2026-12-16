extends TestCase
## Drugi start ataku (#834, ADR 0110): pierwsza strona bez zwiadu, drugi start tylko na stronie odsłoniętej zwiadem
## i innej niż pierwsza, oddziały z rozkazem `second` wchodzą z niego. Plan (zapis, serwer, żądania), bitwa
## (determinizm, rozstawienie, stary przebieg bez drugiego startu), ekran planu i migracja serwera.

const S := AttackSide.Side
const MIGRATION := "res://supabase/migrations/20261218100000_second_attack_start.sql"


func _grass(n: int = 8) -> TerrainMap:
	var t := TerrainMap.new()
	t.size = n
	t.tiles.resize(n * n)
	t.heights.resize(n * n)
	return t


func _order(squad: int = 1) -> Dictionary:
	return {"squad": squad, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0,
			"retreat": 0, "flank_left": true}


# --- Strony -------------------------------------------------------------------------------------

func test_second_options() -> bool:
	var t := _grass()
	var all: Array[int] = [S.NORTH, S.EAST, S.SOUTH, S.WEST]
	assert_eq(AttackSide.second_options(t, [] as Array[int], S.SOUTH), [] as Array[int], "bez zwiadu brak")
	assert_eq(AttackSide.second_options(t, all, S.SOUTH), [S.NORTH, S.EAST, S.WEST] as Array[int],
			"odsłonięte bez pierwszego startu")
	assert_eq(AttackSide.second_options(t, [S.SOUTH] as Array[int], S.SOUTH), [] as Array[int],
			"tylko strona pierwszego startu: brak")
	for y in 8:
		t.tiles[y * 8 + 7] = TerrainMap.Tile.WATER
	assert_eq(AttackSide.second_options(t, all, S.SOUTH), [S.NORTH, S.WEST] as Array[int], "strona w wodzie odpada")
	return true


func test_next_second_cycles_through_none() -> bool:
	var options: Array[int] = [S.NORTH, S.WEST]
	assert_eq(AttackSide.next_second(options, -1), S.NORTH, "z braku pierwsza strona")
	assert_eq(AttackSide.next_second(options, S.NORTH), S.WEST, "następna")
	assert_eq(AttackSide.next_second(options, S.WEST), -1, "po ostatniej brak")
	assert_eq(AttackSide.next_second(options, S.EAST), S.NORTH, "strona spoza listy: pierwsza")
	assert_eq(AttackSide.next_second([] as Array[int], -1), -1, "bez stron zostaje brak")
	return true


func test_second_cell() -> bool:
	var t := _grass()
	var first := AttackSide.start_cell(t, S.SOUTH)
	assert_eq(AttackSide.second_cell(t, -1, first), AttackSide.NONE, "bez drugiego startu")
	assert_eq(AttackSide.second_cell(t, S.NORTH, first), AttackSide.edge_cell(t, S.NORTH), "kratka strony")
	assert_eq(AttackSide.second_cell(t, S.SOUTH, first), AttackSide.NONE, "ta sama kratka co pierwszy start")
	return true


# --- Plan ---------------------------------------------------------------------------------------

func test_plan_round_trip() -> bool:
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	var o := p.add(2, AttackPlan.Manoeuvre.FRONTAL)
	o.second = true
	assert_true(not (p.to_server()[1] as Dictionary).has("second"), "bez drugiego startu klucza nie ma")
	assert_true(not p.to_dict().has("side2"), "bez drugiego startu pola nie ma")
	assert_true(not p.enters_second(2), "bez drugiego startu wszyscy z pierwszego")
	p.side2 = S.EAST
	assert_eq((p.to_server()[1] as Dictionary).get("second"), true, "oddział ze startu 2")
	assert_true(not (p.to_server()[0] as Dictionary).has("second"), "oddział ze startu 1 bez klucza")
	assert_true(p.enters_second(2) and not p.enters_second(1) and not p.enters_second(3), "kto wchodzi z drugiego")
	var back := AttackPlan.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())) as Dictionary)
	assert_eq(back.side2, S.EAST, "drugi start w zapisie")
	assert_true(back.order_for(2).second and not back.order_for(1).second, "rozkaz w zapisie")
	assert_eq(AttackPlan.from_dict({"orders": []}).side2, -1, "stary zapis bez drugiego startu")
	return true


func test_plan_from_server_second() -> bool:
	var second := _order(2)
	second["second"] = true
	var raw := [_order(1), second]
	var p := AttackPlan.from_server(raw, 2, S.SOUTH, S.NORTH)
	assert_true(p != null, "plan z drugim startem")
	assert_eq(p.side2, S.NORTH, "drugi start z serwera")
	assert_true(p.enters_second(2) and not p.enters_second(1), "oddział 2 ze startu 2")
	assert_eq(AttackPlan.from_server([_order(1)], 1, null, 3.0).side2, S.WEST, "liczba z JSON")
	assert_eq(AttackPlan.from_server(raw, 2, S.SOUTH), null, "`second` bez drugiego startu")
	assert_eq(AttackPlan.from_server([_order(1)], 1, S.NORTH, S.NORTH), null, "drugi start na pierwszym")
	for bad: Variant in [4, -1, "1", true]:
		assert_eq(AttackPlan.from_server([_order(1)], 1, null, bad), null, "zły drugi start %s" % str(bad))
	var wrong := _order(1)
	wrong["second"] = 1
	assert_eq(AttackPlan.from_server([wrong], 1, null, S.NORTH), null, "`second` tylko jako true")
	return true


func test_requests_carry_side2() -> bool:
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	assert_true(not AttackLaunch.request("a", p).has("side2"), "launch bez drugiego startu")
	p.side2 = S.WEST
	assert_eq(AttackLaunch.request("a", p).get("side2"), S.WEST, "launch z drugim startem")
	assert_true(not AttackStart.request_bot(0, [[0, 3]], p).has("side2"), "na bota drugi start nie idzie")
	return true


# --- Bitwa --------------------------------------------------------------------------------------

## Bitwa na zamku-bocie 0 z dwoma oddziałami; `side2` i `second` (czy oddział 2 wchodzi z drugiego startu).
func _battle(side2: int, second: bool) -> Battle:
	var bot := BotRoster.generate(0)
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	p.add(2, AttackPlan.Manoeuvre.FRONTAL).second = second
	p.side2 = side2
	var b := Battle.create_squads(bot.grid, bot.objective, [[UnitTypes.Unit.AXE_WARRIOR, 4],
			[UnitTypes.Unit.AXE_WARRIOR, 4]], bot.defenders, bot.spawn, 77)
	b.set_plan(p)
	return b


## Strona inna niż domyślna z lądem na mapie bota 0.
func _other_side() -> int:
	var t := BotRoster.generate(0).grid.terrain
	var def := AttackSide.default_side(t)
	for d in [2, 1, 3]:
		var side := (def + int(d)) % 4
		if AttackSide.edge_cell(t, side) != AttackSide.NONE:
			return side
	return -1


func test_battle_places_second_start() -> bool:
	var side := _other_side()
	assert_true(side >= 0, "mapa ma drugą stronę z lądem")
	var t := BotRoster.generate(0).grid.terrain
	var cell := AttackSide.edge_cell(t, side)
	var b := _battle(side, true)
	assert_eq(b.start_of(2), cell, "oddział 2 ze startu 2")
	assert_eq(b.start_of(1), BotRoster.generate(0).spawn, "oddział 1 z pierwszego")
	assert_eq(b.start_of(3), BotRoster.generate(0).spawn, "rezerwa z pierwszego")
	for f in b.fighters:
		if f.side != Battle.Side.ATTACKER:
			continue
		var at := cell if f.squad == 2 else BotRoster.generate(0).spawn
		var c := f.cell()
		assert_true(maxi(absi(c.x - at.x), absi(c.y - at.y)) <= 3, "oddział %d przy swoim starcie" % f.squad)
		assert_eq(f.rally, c, "kratka wycofania na miejscu startu")
	return true


func test_battle_without_second_is_unchanged() -> bool:
	var side := _other_side()
	var a := _battle(-1, false)
	var b := _battle(-1, true)
	var c := _battle(side, false)
	for x in [a, b, c]:
		(x as Battle).run(BattleConfig.time_limit_ticks())
	assert_eq(b.checksum(), a.checksum(), "`second` bez drugiego startu nic nie zmienia")
	assert_eq(c.checksum(), a.checksum(), "drugi start bez oddziałów nic nie zmienia")
	return true


func test_battle_second_start_is_deterministic() -> bool:
	var side := _other_side()
	var a := _battle(side, true)
	var b := _battle(side, true)
	var plain := _battle(-1, false)
	for x in [a, b, plain]:
		(x as Battle).run(BattleConfig.time_limit_ticks())
	assert_eq(a.checksum(), b.checksum(), "ten sam plan i seed: ten sam przebieg")
	assert_true(a.checksum() != plain.checksum(), "drugi start zmienia przebieg")
	return true


func test_bot_battle_ignores_second_start() -> bool:
	var bot := BotRoster.generate(0)
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL).second = true
	p.side2 = _other_side()
	var b := BotBattle.create(bot, [[UnitTypes.Unit.AXE_WARRIOR, 4]], 77, p, Research.new(), null,
			RulerPerks.Perk.NONE)
	assert_eq(b.start_of(1), bot.spawn, "na bocie jeden start")
	assert_eq(p.side2, _other_side(), "plan gracza bez zmian")
	return true


# --- Zamek gracza i odpowiedzi serwera ------------------------------------------------------------

func _castle(map_seed: int) -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(map_seed))
	grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), BuildingTypes.Kind.MANOR, 1)
	grid.place(grid.keep_spot(WorldSeed.KEEP_MAX_RING), BuildingTypes.Kind.KEEP, 1)
	var save := SaveGame.to_dict(map_seed, grid, Economy.new(0), BuildQueue.new(), null, null, Recruitment.new())
	return CastleSync.castle_data(save)


func _start(map_seed: int) -> Dictionary:
	var footprint: Array = []
	var keep: Array = []
	for e: Variant in ((_castle(map_seed)["grid"] as Dictionary)["buildings"] as Array):
		var a := e as Array
		footprint.append([a[3], a[4], a[5], a[6]])
		if int(a[1]) == BuildingTypes.Kind.KEEP:
			keep = [a[3], a[4], a[5], a[6]]
	return AttackStart.parse_response({"id": "a", "map_seed": map_seed, "battle_seed": 5, "defender_id": "d",
			"footprint": footprint, "keep": keep, "intel": {}})


func test_launch_and_replay_carry_side2() -> bool:
	var map_seed := WorldSeed.first_playable(4242)
	var pc := PlayerCastle.from_start(_start(map_seed), [[0, 3], [0, 3]], 0)
	var t := pc.target.grid.terrain
	var side2 := (AttackSide.default_side(t) + 2) % 4
	var second := _order(2)
	second["second"] = true
	var launch := AttackLaunch.parse_response({"id": "a", "castle": _castle(map_seed), "plan": [_order(1), second],
			"side2": side2})
	assert_eq(launch.get("side2"), side2, "parser niesie drugi start")
	assert_true(pc.apply_launch(launch), "kopia z drugim startem")
	assert_eq(pc.plan.side2, side2, "drugi start z serwera")
	assert_true(pc.plan.enters_second(2), "oddział 2 ze startu 2")
	launch.erase("side2")
	assert_true(not pc.apply_launch(launch), "`second` bez drugiego startu: zły plan")
	var d := {"id": "a", "map_seed": 1, "battle_seed": 1, "castle": {"grid": {}}, "army": [[0, 3]], "plan": [],
			"result": {"won": false, "percent": 0, "stars": [false, false, false]}, "finished_at": "2026-12-04T10:00:00Z",
			"side2": 1}
	assert_eq(AttackReplay.parse_response(d).get("side2"), 1, "powtórka niesie drugi start")
	return true


# --- Ekran planu --------------------------------------------------------------------------------

func _panel(scouted: Array[int], on_bot: bool = false, count: int = 3) -> AttackPanel:
	var planner := AttackPlanner.new()
	planner.bot = BotRoster.generate(0)
	planner.plan = AttackPlan.new()
	for i in count:
		planner.plan.add(i + 1, AttackPlan.Manoeuvre.FRONTAL)
		planner.squads.append([UnitTypes.Unit.AXE_WARRIOR, 3])
	planner.selected = 1
	var panel := AttackPanel.new()
	panel.planner = planner
	panel.scouted = scouted
	panel.on_bot = on_bot
	return panel


func _free(panel: AttackPanel) -> void:
	panel.planner.free()
	panel.free()


func test_second_button_layout() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := view.x - Hud.CORNER_INSET
	var rects: Array[Rect2] = [AttackPanel.side2_rect(left), AttackPanel.entry_rect(left)]
	for r in rects:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku co najmniej 12×12")
		assert_true(r.end.y < AttackPanel.panel_rect(view, left, right).position.y, "nad dolnym panelem")
		for i in AttackPanel.COLUMN.size():
			assert_true(not r.intersects(AttackPanel.column_button_rect(right, i)), "bez kolumny przycisków %d" % i)
	assert_true(not rects[0].intersects(rects[1]), "przyciski się nie nakładają")
	var w := rects[0].size.x - 2 * AttackPanel.SIDE_PAD - AttackPanel.SIDE_ARROW_GAP - AttackPanel.SIDE_ARROW[0].length()
	for side in range(-1, 4):
		assert_true(PixelFont.text_width(AttackPanel.side2_label(side)) <= w, "„%s”" % AttackPanel.side2_label(side))
	assert_true(PixelFont.text_width(AttackPanel.entry_label(true)) <= w, "napis startu oddziału")
	assert_eq(AttackPanel.target_at(rects[0].get_center(), view, left, right, 3), AttackPanel.Target.SIDE2,
			"dotknięcie drugiego startu")
	assert_eq(AttackPanel.target_at(rects[1].get_center(), view, left, right, 3), AttackPanel.Target.NONE,
			"bez drugiego startu przycisku oddziału nie ma")
	assert_eq(AttackPanel.target_at(rects[1].get_center(), view, left, right, 3, true), AttackPanel.Target.ENTRY,
			"dotknięcie startu oddziału")
	return true


func test_second_button_cycles_and_entry_toggles() -> bool:
	var panel := _panel([0, 1, 2, 3] as Array[int])
	var options := panel.second_options()
	assert_true(not options.is_empty() and not options.has(panel.current_side()), "drugi start bez pierwszego")
	assert_true(not panel.entry_shown(), "bez drugiego startu przycisku oddziału nie ma")
	var messages: Array[String] = []
	panel.changed.connect(func(m: String) -> void: messages.append(m))
	panel.activate(AttackPanel.Target.SIDE2)
	assert_eq(panel.planner.plan.side2, options[0], "pierwsza odsłonięta strona")
	assert_eq(panel.planner.bot.spawn2, AttackSide.edge_cell(panel.planner.bot.grid.terrain, options[0]),
			"znacznik drugiego startu na mapie")
	assert_eq(messages[-1], AttackPanel.SIDE2_SPLIT, "pasek mówi o podziale")
	assert_true(panel.entry_shown(), "przy drugim starcie przycisk oddziału")
	panel.activate(AttackPanel.Target.ENTRY)
	assert_true(panel.planner.order().second, "oddział wchodzi ze startu 2")
	assert_eq(messages[-1], "Oddział 1: %s" % AttackPanel.entry_label(true), "pasek mówi o oddziale")
	var o := panel.planner.order()
	assert_eq(AttackPlanner.entry_of(o, panel.planner.bot), panel.planner.bot.spawn2, "strzałka od drugiego startu")
	for i in options.size():
		panel.activate(AttackPanel.Target.SIDE2)
	assert_eq(panel.planner.plan.side2, -1, "po pełnym kole brak drugiego startu")
	assert_eq(panel.planner.bot.spawn2, AttackSide.NONE, "i bez znacznika")
	assert_eq(AttackPlanner.entry_of(o, panel.planner.bot), panel.planner.bot.spawn, "strzałka od pierwszego")
	_free(panel)
	return true


## Podział na obozy (#1140): włączenie obozu 2 dzieli oddziały na przemian, zmiana strony zachowuje wybór gracza,
## wyłączenie przenosi wszystkich do obozu 1.
func test_second_camp_splits_squads() -> bool:
	var panel := _panel([0, 1, 2, 3] as Array[int])
	var plan := panel.planner.plan
	var options := panel.second_options()
	assert_true(options.size() >= 2, "co najmniej dwie strony do zmiany")
	var messages: Array[String] = []
	panel.changed.connect(func(m: String) -> void: messages.append(m))
	panel.activate(AttackPanel.Target.SIDE2)
	assert_eq([plan.enters_second(1), plan.enters_second(2), plan.enters_second(3)], [false, true, false], "na przemian")
	panel.activate(AttackPanel.Target.ENTRY)
	panel.activate(AttackPanel.Target.SIDE2)
	assert_eq(plan.side2, options[1], "następna strona")
	assert_eq(messages[-1], AttackPanel.side2_label(options[1]), "pasek mówi, która strona")
	assert_eq([plan.enters_second(1), plan.enters_second(2), plan.enters_second(3)], [true, true, false],
			"zmiana strony zachowuje wybór gracza")
	for i in options.size() - 1:
		panel.activate(AttackPanel.Target.SIDE2)
	assert_eq(plan.side2, -1, "obóz 2 wyłączony")
	for o in plan.orders:
		assert_true(not o.second, "oddział %d w obozie 1" % o.squad)
	_free(panel)
	return true


## Machiny dzielą się osobno (#1140): balisty trafiają do obu obozów, a każdy obóz ma oddział.
func test_split_spreads_siege_engines() -> bool:
	var axe := UnitTypes.Unit.AXE_WARRIOR
	var ballista := UnitTypes.Unit.BALLISTA
	for c: Array in [
		[[axe, ballista, axe, ballista], [false, false, true, true]],
		[[axe, axe, axe, ballista, ballista], [false, true, false, true, false]],
		[[axe, ballista], [false, true]],
		[[axe, UnitTypes.Unit.WAGON, axe], [false, false, true]],
		[[ballista, ballista], [false, true]],
	]:
		var units: Array[int] = []
		units.assign(c[0] as Array)
		var p := AttackPlan.new()
		for i in units.size():
			p.add(i + 1, AttackPlan.default_manoeuvre(units[i]))
		p.split_camps(units)
		assert_eq(p.orders.map(func(o: AttackPlan.Order) -> bool: return o.second), c[1], "podział %s" % [c[0]])
	return true


## Oddział z Osłoną albo Wieżą oblężniczą zostaje w obozie partnera (#1140), chyba że drugi obóz byłby wtedy pusty.
func test_split_keeps_escort_pairs() -> bool:
	var axe := UnitTypes.Unit.AXE_WARRIOR
	var tower := UnitTypes.Unit.SIEGE_TOWER
	for c: Array in [
		[[axe, axe, axe, tower], AttackPlan.Manoeuvre.SIEGE, 1, 4],
		[[axe, axe, UnitTypes.Unit.RAM], AttackPlan.Manoeuvre.COVER, 2, 3],
	]:
		var units: Array[int] = []
		units.assign(c[0] as Array)
		var p := AttackPlan.new()
		for i in units.size():
			p.add(i + 1, AttackPlan.default_manoeuvre(units[i]))
		var o := p.order_for(int(c[2]))
		o.manoeuvre = int(c[1])
		o.escort = int(c[3])
		p.split_camps(units)
		assert_eq(o.second, p.order_for(o.escort).second, "para w jednym obozie %s" % [c[0]])
		var seconds := p.orders.filter(func(x: AttackPlan.Order) -> bool: return x.second).size()
		assert_true(seconds > 0 and seconds < units.size(), "oba obozy z oddziałem")
	var pair := AttackPlan.new()
	pair.add(1, AttackPlan.Manoeuvre.SIEGE).escort = 2
	pair.add(2, AttackPlan.Manoeuvre.FRONTAL)
	pair.split_camps([axe, tower] as Array[int])
	assert_true(pair.order_for(1).second != pair.order_for(2).second, "sama para: oba obozy zajęte")
	return true


## Balista z obozu 2 stoi w bitwie przy drugim starcie (#1140).
func test_ballista_enters_from_second_camp() -> bool:
	var bot := BotRoster.generate(0)
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	p.add(2, AttackPlan.default_manoeuvre(UnitTypes.Unit.BALLISTA))
	p.side2 = _other_side()
	p.split_camps([UnitTypes.Unit.AXE_WARRIOR, UnitTypes.Unit.BALLISTA] as Array[int])
	var b := Battle.create_squads(bot.grid, bot.objective, [[UnitTypes.Unit.AXE_WARRIOR, 4],
			[UnitTypes.Unit.BALLISTA, 1]], bot.defenders, bot.spawn, 77)
	b.set_plan(p)
	var cell := AttackSide.edge_cell(bot.grid.terrain, p.side2)
	var seen := 0
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.unit == UnitTypes.Unit.BALLISTA:
			seen += 1
			var d := f.cell() - cell
			assert_true(maxi(absi(d.x), absi(d.y)) <= 3, "balista przy obozie 2")
	assert_eq(seen, 1, "jedna balista")
	return true


## Jeden oddział 1. fali (#1140): drugiego obozu nie ma, a notka mówi dlaczego. Dwa wystarczą.
func test_second_camp_needs_two_squads() -> bool:
	var panel := _panel([0, 1, 2, 3] as Array[int], false, 1)
	var hints: Array[String] = []
	panel.hint.connect(func(m: String) -> void: hints.append(m))
	panel.activate(AttackPanel.Target.SIDE2)
	assert_eq(panel.planner.plan.side2, -1, "bez zmiany")
	assert_eq(hints, [AttackPanel.SIDE2_NOTE_SQUADS] as Array[String], "notka o oddziałach")
	_free(panel)
	var two := _panel([0, 1, 2, 3] as Array[int], false, 2)
	assert_true(not two.second_options().is_empty(), "dwa oddziały wystarczą")
	_free(two)
	return true


func test_second_button_locked_explains() -> bool:
	for on_bot: bool in [false, true]:
		var scouted: Array[int] = []
		if on_bot:
			scouted.assign([0, 1, 2, 3])
		var panel := _panel(scouted, on_bot)
		var hints: Array[String] = []
		panel.hint.connect(func(m: String) -> void: hints.append(m))
		panel.activate(AttackPanel.Target.SIDE2)
		assert_eq(panel.planner.plan.side2, -1, "bez zmiany")
		var want := AttackPanel.SIDE2_NOTE_BOT if on_bot else AttackPanel.SIDE2_NOTE_SCOUT
		assert_eq(hints, [want] as Array[String], "notka zamiast zmiany")
		_free(panel)
	return true


# --- Serwer -------------------------------------------------------------------------------------

func test_migration_markers() -> bool:
	assert_true(not AttackPlan.ORDER_KEYS.has(AttackPlan.SECOND_KEY), "check_plan bez klucza drugiego startu")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("e ? '%s'" % AttackPlan.SECOND_KEY), "check_second_plan zna klucz")
	assert_true(sql.contains("SECOND_SIM_VERSION = %d" % AttackSide.SECOND_SIM_VERSION), "wersja symulacji")
	assert_true(sql.contains("< %d" % AttackSide.SECOND_SIM_VERSION), "sprawdzenie wersji w launch_attack")
	assert_true(sql.contains("NORTH = 0, EAST = 1, SOUTH = 2, WEST = 3"), "numery stron")
	assert_true(sql.contains("'side2', a.attack_side2"), "job workera niesie drugi start")
	return true
