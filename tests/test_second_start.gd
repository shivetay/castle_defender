extends TestCase
## Drugi start ataku (#834, ADR 0110, ADR 0171): tylko na stronie odsłoniętej zwiadem i innej niż pierwsza; wchodzą
## z niego parzyste fale, a w starych atakach oddziały z rozkazem `second`. Plan (zapis, serwer, żądania), bitwa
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
	assert_true(not p.enters_second(2, 1) and not p.enters_second(3, 2), "bez drugiego startu wszyscy z pierwszego")
	p.side2 = S.EAST
	assert_eq((p.to_server()[1] as Dictionary).get("second"), true, "oddział ze startu 2")
	assert_true(not (p.to_server()[0] as Dictionary).has("second"), "oddział ze startu 1 bez klucza")
	assert_true(p.enters_second(2, 1) and not p.enters_second(1, 1) and not p.enters_second(3, 2), "stary atak: kto wchodzi z drugiego")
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
	assert_true(p.enters_second(2, 1) and not p.enters_second(1, 1), "oddział 2 ze startu 2")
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


## Fale (ADR 0171): 1 i 3 z pierwszego startu, 2 i 4 z drugiego, a bez drugiego startu wszystkie z pierwszego.
func test_waves_alternate_camps() -> bool:
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	var camps := func() -> Array: return [1, 2, 3, 4].map(func(w: int) -> bool: return p.enters_second(w, w))
	assert_eq(camps.call(), [false, false, false, false], "bez drugiego startu jeden obóz")
	p.side2 = S.EAST
	assert_eq(camps.call(), [false, true, false, true], "fale na przemian")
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


## Bitwa z falami: 1. fala `first`, 2. fala `later`, limit oddziałów `limit`. Plan ma rozkazy tylko 1. fali.
func _wave_battle(side2: int, first: Array, later: Array, limit: int, order: AttackPlan.Order = null) -> Battle:
	var bot := BotRoster.generate(0)
	var p := AttackPlan.new()
	for i in first.size():
		p.add(i + 1, AttackPlan.default_manoeuvre(int(first[i][0])))
	if order != null:
		p.orders[0] = order
	p.side2 = side2
	var b := Battle.create_squads(bot.grid, bot.objective, first + later, bot.defenders, bot.spawn, 77)
	b.set_plan(p)
	assert_true(b.set_waves(first.size(), limit), "poprawne fale")
	return b


func _near(b: Battle, squad: int, at: Vector2i) -> bool:
	var seen := false
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.squad == squad:
			seen = true
			if maxi(absi(f.rally.x - at.x), absi(f.rally.y - at.y)) > 4:
				return false
	return seen


## 4 fale (ADR 0172): 1 i 3 z obozu 1, 2 i 4 z obozu 2, także przy falach krótszych niż limit.
func test_four_waves_alternate_camps_in_battle() -> bool:
	var bot := BotRoster.generate(0)
	var side := _other_side()
	var cell := AttackSide.edge_cell(bot.grid.terrain, side)
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	p.side2 = side
	var army: Array = []
	for i in 5:
		army.append([UnitTypes.Unit.AXE_WARRIOR, 2])
	var b := Battle.create_squads(bot.grid, bot.objective, army, bot.defenders, bot.spawn, 77)
	b.set_plan(p)
	assert_true(b.set_waves(1, 5, [1, 2, 1, 1] as Array[int]), "poprawne fale")
	for sq in [1, 4]:
		assert_true(_near(b, sq, bot.spawn), "oddział %d w obozie 1" % sq)
	for sq in [2, 3, 5]:
		assert_true(_near(b, sq, cell), "oddział %d w obozie 2" % sq)
	return true


## Fala 2 wchodzi z obozu 2 (ADR 0171): od razu, gdy na polu jest wolne miejsce, i z kolejki po zwolnieniu miejsca.
func test_second_wave_enters_from_second_camp() -> bool:
	var side := _other_side()
	var spawn := BotRoster.generate(0).spawn
	var cell := AttackSide.edge_cell(BotRoster.generate(0).grid.terrain, side)
	var axe := [UnitTypes.Unit.AXE_WARRIOR, 4]
	var ballista := [UnitTypes.Unit.BALLISTA, 1]
	var b := _wave_battle(side, [axe], [ballista, axe], 2)
	assert_eq([b.wave_of(1), b.wave_of(2), b.wave_of(3)], [1, 2, 2], "numery fal")
	assert_true(_near(b, 1, spawn), "fala 1 w obozie 1")
	assert_true(_near(b, 2, cell), "machina fali 2 od razu w obozie 2")
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.squad == 1:
			f.hp = 0
	for i in (BattleConfig.RESERVE_ENTRY_S + 1) * BattleConfig.TICK_HZ:
		b.step()
	assert_true(_near(b, 3, cell), "oddział z kolejki wchodzi z obozu 2")
	var one := _wave_battle(-1, [axe], [ballista, axe], 2)
	assert_true(_near(one, 1, spawn) and _near(one, 2, spawn), "bez obozu 2 wszyscy z pierwszego")
	return true


## Rezerwa z obozu 2 nie idzie trasą wyznaczoną z obozu 1 (ADR 0171), a Wóz zachowuje miejsce postoju.
func test_second_wave_drops_first_camp_route() -> bool:
	var points: Array[Vector2i] = [Vector2i(30, 50), Vector2i(31, 45)]
	for c: Array in [[UnitTypes.Unit.AXE_WARRIOR, 0], [UnitTypes.Unit.WAGON, 1]]:
		var unit := int(c[0])
		var o := AttackPlan.Order.new()
		o.manoeuvre = AttackPlan.default_manoeuvre(unit)
		o.waypoints = points
		var b := _wave_battle(_other_side(), [[unit, 2]], [[unit, 2]], 2, o)
		b.step()
		assert_eq(b.order_of(2).waypoints, points.slice(2 - int(c[1])), "trasa fali 2, jednostka %d" % unit)
		var one := _wave_battle(-1, [[unit, 2]], [[unit, 2]], 2, o)
		one.step()
		assert_eq(one.order_of(2).waypoints, points, "z obozu 1 cała trasa")
	return true


## Osłona z fali 1 (ADR 0171): rezerwa z obozu 2 idzie bez partnera, a w starym ataku (`second`) z nim, jak dawniej.
func test_second_wave_drops_first_camp_escort() -> bool:
	var axe := [UnitTypes.Unit.AXE_WARRIOR, 4]
	for old: bool in [false, true]:
		var o := AttackPlan.Order.new()
		o.manoeuvre = AttackPlan.Manoeuvre.COVER
		o.escort = 2
		o.second = old
		var b := _wave_battle(_other_side(), [axe, axe], [axe], 3, o)
		b.step()
		assert_eq(b.order_of(3).escort, 2 if old else 0, "partner rezerwy, stary atak: %s" % old)
		assert_eq(b.start_of(3) == BotRoster.generate(0).spawn, old, "obóz rezerwy, stary atak: %s" % old)
	return true


func test_second_wave_is_deterministic() -> bool:
	var axe := [UnitTypes.Unit.AXE_WARRIOR, 4]
	var sums: Array = []
	for side: int in [_other_side(), _other_side(), -1]:
		var b := _wave_battle(side, [axe], [axe, axe], 2)
		b.run(BattleConfig.time_limit_ticks())
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam przebieg")
	assert_true(sums[0] != sums[2], "obóz 2 zmienia przebieg")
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
	assert_true(pc.plan.enters_second(2, 1), "oddział 2 ze startu 2")
	launch.erase("side2")
	assert_true(not pc.apply_launch(launch), "`second` bez drugiego startu: zły plan")
	var d := {"id": "a", "map_seed": 1, "battle_seed": 1, "castle": {"grid": {}}, "army": [[0, 3]], "plan": [],
			"result": {"won": false, "percent": 0, "stars": [false, false, false]}, "finished_at": "2026-12-04T10:00:00Z",
			"side2": 1}
	assert_eq(AttackReplay.parse_response(d).get("side2"), 1, "powtórka niesie drugi start")
	return true


# --- Ekran planu --------------------------------------------------------------------------------

func _panel(scouted: Array[int], on_bot: bool = false, waves: int = 2) -> AttackPanel:
	var planner := AttackPlanner.new()
	planner.bot = BotRoster.generate(0)
	planner.plan = AttackPlan.new()
	for i in 3:
		planner.plan.add(i + 1, AttackPlan.Manoeuvre.FRONTAL)
		planner.squads.append([UnitTypes.Unit.AXE_WARRIOR, 3])
	planner.waves.assign([1, 2] if waves == 2 else [3])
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
	var r := AttackPanel.side_rect(left, AttackPanel.Target.SIDE2)
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_true(r.end.y < AttackPanel.panel_rect(view, left, right).position.y, "nad dolnym panelem")
	for i in AttackPanel.COLUMN.size():
		assert_true(not r.intersects(AttackPanel.column_button_rect(right, i)), "bez kolumny przycisków %d" % i)
	var w := r.size.x - 2 * AttackPanel.SIDE_PAD - AttackPanel.SIDE_ARROW_GAP - AttackPanel.SIDE_ARROW[0].length()
	for waves in range(1, BattleConfig.ATTACK_WAVES + 1):
		for side in range(-1, 4):
			var label := AttackPanel.side2_label(side, waves)
			assert_true(PixelFont.text_width(label) <= w, "„%s”" % label)
	assert_eq(AttackPanel.target_at(r.get_center(), view, left, right, 3), AttackPanel.Target.SIDE2,
			"dotknięcie drugiego startu")
	return true


## Wybór obozu 2 (ADR 0171): strony po kolei, pasek mówi, skąd wejdzie fala 2, a po pełnym kole wszyscy z obozu 1.
func test_second_button_cycles() -> bool:
	var panel := _panel([0, 1, 2, 3] as Array[int])
	var plan := panel.planner.plan
	plan.order_for(1).second = true  # stary zapis z przydziałem oddziału
	var options := panel.second_options()
	assert_true(not options.is_empty() and not options.has(panel.current_side()), "drugi start bez pierwszego")
	var messages: Array[String] = []
	panel.changed.connect(func(m: String) -> void: messages.append(m))
	for side in options:
		panel.activate(AttackPanel.Target.SIDE2)
		assert_eq(plan.side2, side, "kolejna odsłonięta strona")
		assert_eq(panel.planner.bot.spawn2, AttackSide.edge_cell(panel.planner.bot.grid.terrain, side), "znacznik")
		assert_eq(messages[-1], AttackPanel.second_message(side), "pasek mówi, skąd fala 2")
	assert_true(not plan.enters_second(1, 1) and plan.enters_second(4, 2), "decyduje fala, nie stary przydział")
	panel.activate(AttackPanel.Target.SIDE2)
	assert_eq(plan.side2, -1, "po pełnym kole brak drugiego startu")
	assert_eq(panel.planner.bot.spawn2, AttackSide.NONE, "i bez znacznika")
	assert_eq(messages[-1], AttackPanel.SIDE2_OFF, "wszystkie fale z obozu 1")
	_free(panel)
	return true


## Bez zwiadu, na bocie i bez fali 2 obozu 2 nie ma, a notka mówi dlaczego.
func test_second_button_locked_explains() -> bool:
	var all: Array[int] = [0, 1, 2, 3]
	for c: Array in [[[] as Array[int], false, 2, AttackPanel.SIDE_NOTE_SCOUT], [all, true, 2, AttackPanel.SIDE_NOTE_BOT],
			[all, false, 1, AttackPanel.SIDE2_NOTE_WAVE]]:
		var panel := _panel(c[0], c[1], c[2])
		var hints: Array[String] = []
		panel.hint.connect(func(m: String) -> void: hints.append(m))
		panel.activate(AttackPanel.Target.SIDE2)
		assert_eq(panel.planner.plan.side2, -1, "bez zmiany")
		assert_eq(hints, [c[3]] as Array[String], "notka zamiast zmiany")
		_free(panel)
	return true


# --- Bitwa z obu wybranych stron ------------------------------------------------------------------

## ADR 0232: fale 1 i 3 z wybranej strony, 2 i 4 z drugiej, a ten sam plan daje ten sam przebieg.
func test_both_sides_chosen_in_player_battle() -> bool:
	var map_seed := WorldSeed.first_playable(4242)
	var t := AttackStart.terrain_map(map_seed)
	var sides := AttackSide.second_options(t, [0, 1, 2, 3] as Array[int], AttackSide.default_side(t))
	assert_true(sides.size() >= 2, "mapa ma dwie strony poza domyślną")
	var pc := PlayerCastle.from_start(_start(map_seed), [[0, 3], [0, 3]], 0)
	assert_true(pc.apply_launch(AttackLaunch.parse_response({"id": "a", "castle": _castle(map_seed), "plan": [_order(1)],
			"side": sides[0], "side2": sides[1]})), "kopia z obiema stronami")
	assert_eq(pc.target.spawn, AttackSide.edge_cell(t, sides[0]), "fala 1 z wybranej strony")
	var sums: Array[int] = []
	for i in 2:
		var b := Battle.create_squads(pc.target.grid, pc.target.objective, [[0, 3], [0, 3]], [], pc.target.spawn, 5)
		b.set_plan(pc.plan)
		assert_true(b.set_waves(1, 5), "dwie fale")
		assert_eq([b.start_of(1), b.start_of(2)], [AttackSide.edge_cell(t, sides[0]), AttackSide.edge_cell(t, sides[1])], "obozy fal")
		b.run(BattleConfig.time_limit_ticks())
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam przebieg")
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
