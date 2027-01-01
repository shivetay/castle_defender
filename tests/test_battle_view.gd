extends TestCase
## Widok bitwy po teście na telefonie: jednostki „przechodziły przez cały mur” i „przeskakiwały nad
## sobą”. Symulacja była poprawna, a mylił widok: zburzone odcinki rysowały się jako całe, odznaka
## oddziału stała w średniej pozycji (na murze, gdy oddział był po obu stronach), a nachodzące
## odznaki skakały co klatkę.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit


func _bot_battle(army: Array) -> Battle:
	var bot := BotRoster.generate(0)
	return Battle.create_squads(bot.grid, bot.objective, army, bot.defenders, bot.spawn, 7)


## Stan zniszczeń: tylko uszkodzone budynki, z progów BuildingTypes.state_for_hp; zburzony to gruz.
func test_states_follow_structure_hp() -> bool:
	var b := _bot_battle([[U.PEASANT, 3]])
	assert_eq(BattleView.states_of(b), {}, "na starcie wszystko całe")
	var wall: Battle.Structure = null
	var hut: Battle.Structure = null
	for id: int in b.structures:
		var s: Battle.Structure = b.structures[id]
		if wall == null and BuildingTypes.is_wall(s.kind):
			wall = s
		elif hut == null and s.kind == K.LUMBER_HUT:
			hut = s
	wall.hp = 0
	hut.hp = hut.max_hp / 2
	var states := BattleView.states_of(b)
	assert_eq(int(states.get(wall.id, -1)), BuildingTypes.State.RUBBLE, "zburzony odcinek to gruz")
	assert_eq(int(states.get(hut.id, -1)), BuildingTypes.state_for_hp(hut.hp, hut.max_hp), "uszkodzona chata")
	assert_eq(states.size(), 2, "całych budynków nie ma w słowniku")
	return true


## Odznaka stoi na żywej jednostce oddziału, nawet gdy oddział jest rozdzielony (średnia wypada obok).
func test_badge_sits_on_a_member() -> bool:
	var b := _bot_battle([[U.PEASANT, 3]])
	var members: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER:
			members.append(f)
	# dwóch po jednej stronie, jeden daleko po drugiej: średnia leży między nimi, gdzie nikogo nie ma
	members[0].x = 10 * BattleConfig.SUB
	members[0].y = 10 * BattleConfig.SUB
	members[1].x = 10 * BattleConfig.SUB
	members[1].y = 11 * BattleConfig.SUB
	members[2].x = 20 * BattleConfig.SUB
	members[2].y = 10 * BattleConfig.SUB
	var sq: Dictionary = b.squads_view(Battle.Side.ATTACKER)[0]
	var on_member := false
	for f in members:
		on_member = on_member or (f.x == int(sq["x"]) and f.y == int(sq["y"]))
	assert_true(on_member, "odznaka na jednej z jednostek")
	assert_true(sq.has("key"), "oddział ma klucz dla układu odznak")
	return true


## Odznaki nie skaczą: zepchnięta niżej trzyma wiersz, póki wyżej nie będzie wolno przez
## SETTLE_FRAMES klatek z rzędu; bez pamięci układ jest jak dawniej.
func test_badge_rows_are_stable() -> bool:
	var a := {"key": 1, "unit": U.AXE_WARRIOR, "alive": 5, "hp": 300, "max_hp": 300, "x": 2000, "y": 2000}
	var c := {"key": 2, "unit": U.ARCHER, "alive": 5, "hp": 175, "max_hp": 175, "x": 2000, "y": 2000}
	var rows := {}
	var free := {}
	var origins := BattleView.layout([a, c] as Array[Dictionary], rows, free)
	assert_eq(int(rows[2]), 1, "nachodząca odznaka schodzi wiersz niżej")
	c["x"] = 2000 + BattleConfig.SUB * 4  # odznaki już się nie stykają
	for i in BattleView.SETTLE_FRAMES - 1:
		origins = BattleView.layout([a, c] as Array[Dictionary], rows, free)
		assert_eq(int(rows[2]), 1, "klatka %d: trzyma wiersz" % i)
	origins = BattleView.layout([a, c] as Array[Dictionary], rows, free)
	assert_eq(int(rows[2]), 0, "po SETTLE_FRAMES wraca na miejsce przy jednostce")
	assert_eq(origins[1], BattleView.badge_origin(c), "odznaka znów nad jednostką")
	# mijanie: odznaki co klatkę na zmianę stykają się i nie, a wiersz zmienia się najwyżej raz
	var changes := 0
	var last := int(rows[2])
	for i in 40:
		c["x"] = 2000 + (BattleConfig.SUB * 4 if i % 2 == 0 else 0)
		BattleView.layout([a, c] as Array[Dictionary], rows, free)
		if int(rows[2]) != last:
			changes += 1
			last = int(rows[2])
	assert_true(changes <= 1, "przy mijaniu odznaka nie skacze co klatkę (zmian: %d)" % changes)
	return true


## Kropka jednostki w całych pikselach, wyśrodkowana na jej pozycji.
func test_unit_dot_is_pixel_aligned() -> bool:
	var at := BattleView.dot_origin(5 * BattleConfig.SUB + BattleConfig.SUB / 2, 3 * BattleConfig.SUB + BattleConfig.SUB / 2)
	assert_eq(at, Vector2i(5 * TerrainMap.CELL + TerrainMap.CELL / 2 - 1, 3 * TerrainMap.CELL + TerrainMap.CELL / 2 - 1), "środek kratki")
	return true


## #1157, L38: kroki liczy wątek w tle, a gdy nie ma na nie czasu, reszta przepada (bitwa zwalnia). Kolejna paczka czeka
## na następną klatkę obrazu. Wynik bitwy jest ten sam co bez widoku.
func test_step_budget_slows_battle_without_changing_it() -> bool:
	var army := [[U.AXE_WARRIOR, 5], [U.ARCHER, 3]]
	var plain := _bot_battle(army)
	plain.run()
	var view := BattleView.new()
	view.battle = _bot_battle(army)
	view.speed = 4
	view.step_budget_us = 0
	for i in 8:
		view._physics_process(1.0 / 60.0)
		view.settle()
	assert_eq(view.battle.tick, 1, "bez budżetu jeden krok na klatkę obrazu")
	view.step_budget_us = 1 << 40
	_next_batch(view, 0.0)
	assert_eq(view.battle.tick, 15, "zaległość z 7 wywołań to 14 kroków")
	_next_batch(view, 1.0 / 60.0)
	assert_eq(view.battle.tick, 17, "x4 to 2 kroki na 1/60 s")
	while view.battle.winner == Battle.Winner.NONE:
		view.step_budget_us = view.battle.tick % 3
		_next_batch(view, 0.1)
		assert_eq(view.shown.tick, view.battle.tick, "widok pokazuje ostatni krok")
	assert_eq(view.battle.checksum(), plain.checksum(), "ten sam przebieg")
	assert_eq(view.shown.winner, plain.winner, "ten sam wynik")
	view.free()
	return true


## L38: krok dużej bitwy nie zatrzymuje ekranu. _physics_process tylko zleca paczkę i nie czeka na nią, a zwolnienie
## widoku w trakcie paczki czeka na jej koniec.
func test_steps_do_not_block_the_frame() -> bool:
	var view := BattleView.new()
	view.battle = _bot_battle([[U.AXE_WARRIOR, 5]])
	view.step_budget_us = 1 << 40
	view._physics_process(1.0)
	assert_true(view._task >= 0, "kroki idą w tle")
	assert_eq(view.shown.tick, 0, "do końca paczki widać poprzedni stan")
	view.pause()
	assert_eq(view._task, -1, "pauza kończy paczkę")
	assert_eq(view.shown.tick, BattleConfig.TICK_HZ, "i pokazuje jej wynik")
	assert_eq(view.shown.tallies[Battle.Side.ATTACKER], view.battle.squad_tally(Battle.Side.ATTACKER), "oddziały do HUD")
	for side: int in [Battle.Side.DEFENDER, Battle.Side.ATTACKER]:
		assert_eq(view.shown.rulers[side], view.battle.ruler_of(side), "władca do HUD")
	view.running = true
	view._shown_frame = -1
	view._physics_process(1.0)
	var b := view.battle
	view.free()
	assert_eq(b.tick, 2 * BattleConfig.TICK_HZ, "zwolniony widok doczekał paczki")
	return true


## L38: pasek bitwy w main odświeża się co klatkę, także gdy wątek liczy krok, więc przed końcem bitwy bierze dane tylko
## z `shown`.
func test_hud_does_not_read_running_battle() -> bool:
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var body := src.get_slice("func _update_battle() -> void:", 1).get_slice("if shown.winner == Battle.Winner.NONE:", 0)
	assert_true(body.contains("shown.rulers["), "pasek bierze władcę z shown")
	assert_true(not body.contains("battle_view.battle"), "trwającej bitwy nie czyta")
	return true


## Paczka kroków w nowej klatce obrazu, od zlecenia do pokazania.
func _next_batch(view: BattleView, delta: float) -> void:
	view._shown_frame = -1
	view._physics_process(delta)
	view.settle()
