extends TestCase
## Manewry i zadania obrony epok II–III (#106, ADR 0030): Osłona, Fałszywy atak, Rezerwa i Odwrót do donżonu.
## Reguły planu (epoka, technologia, jednostka, parametr `escort`), zachowanie w symulacji, determinizm
## i zgodność zakresów z migracją serwera.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const ST := AttackPlan.Start
const T := DefensePlan.Task
const C := RecruitmentConfig.UnitClass
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261129151927_manoeuvres_age_three.sql"
## Najnowsze `private.check_plan` i `private.plan_techs_problem` (#1089: manewry 0..13).
const PLAN_MIGRATION := "res://supabase/migrations/20270501140000_age_six_artillery.sql"


## Zamek jak w test_attack_plan: donżon w pierścieniu palisady z bramą w dolnym boku.
## Zwraca [grid, keep, gate, ring].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	@warning_ignore("integer_division")
	var gx := ring.position.x + ring.size.x / 2 - 1
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			if y == ring.end.y - 1 and x >= gx and x < gx + 3:
				continue
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 1)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 1)
	var gate := grid.place(Rect2i(gx, ring.end.y - 1, 3, 1), K.GATE, 1)
	return [grid, keep, gate, ring]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _order(task: int, post: Vector2i) -> DefensePlan.Order:
	var o := DefensePlan.Order.new()
	o.task = task
	o.post = post
	return o


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _squad(b: Battle, side: int, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			out.append(f)
	return out


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


# --- Plan ataku ----------------------------------------------------------------------------------------

func test_new_manoeuvres_rules() -> bool:
	assert_eq(AttackPlan.MANOEUVRE_NAMES.size(), M.size(), "nazwa dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_AGE.size(), M.size(), "epoka dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_TECH.size(), M.size(), "technologia dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_DESC.size(), M.size(), "opis dla każdego manewru")
	assert_eq(AttackPlan.UNIT_HINTS.size(), M.size(), "podpowiedź dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_NAMES[M.COVER], "Osłona", "Osłona")
	assert_eq(AttackPlan.MANOEUVRE_NAMES[M.FEINT], "Fałszywy atak", "Fałszywy atak")
	assert_eq(AttackPlan.MANOEUVRE_AGE[M.COVER], 1, "Osłona od epoki II")
	assert_eq(AttackPlan.MANOEUVRE_AGE[M.FEINT], 2, "Fałszywy atak od epoki III")
	assert_eq(AttackPlan.MANOEUVRE_TECH[M.COVER], "A21", "Osłona z A21 Ściana tarcz")
	assert_eq(AttackPlan.MANOEUVRE_TECH[M.FEINT], "A11", "Fałszywy atak z A11")
	# jednostki
	assert_true(AttackPlan.unit_can(M.COVER, U.SHIELDBEARER), "ciężka piechota osłania")
	assert_true(AttackPlan.unit_can(M.COVER, U.AXE_WARRIOR), "lekka piechota osłania")
	assert_true(not AttackPlan.unit_can(M.COVER, U.ARCHER), "strzelcy nie osłaniają")
	assert_true(not AttackPlan.unit_can(M.COVER, U.RIDER), "konnica nie osłania")
	assert_true(AttackPlan.unit_can(M.FEINT, U.RIDER), "konnica pozoruje atak")
	assert_true(AttackPlan.unit_can(M.FEINT, U.ARCHER), "strzelcy pozorują atak")
	assert_true(not AttackPlan.unit_can(M.FEINT, U.RAM), "Taran nie pozoruje")
	assert_true(not AttackPlan.unit_can(M.FEINT, U.WAGON), "Wóz nie pozoruje")
	# epoka i technologia
	var p := AttackPlan.new()
	var o := p.add(2, M.COVER)
	o.escort = 1
	var units: Array[int] = [U.AXE_WARRIOR, U.SHIELDBEARER]
	assert_true(not p.problem(2, 0, null, units).is_empty(), "Osłona nie w epoce I")
	assert_eq(p.problem(2, 1, _research(["A21"]), units), "", "Osłona w epoce II z A21")
	assert_true(p.problem(2, 1, _research([]), units).contains("A21"), "bez A21 komunikat technologii")
	o.escort = 0
	assert_true(not p.problem(2, 1, null, units).is_empty(), "Osłona bez wskazanego oddziału")
	o.escort = 2
	assert_true(not p.problem(2, 1, null, units).is_empty(), "Osłona samej siebie")
	o.escort = 3
	assert_true(not p.problem(2, 1, null, units).is_empty(), "Osłona nieistniejącego oddziału")
	var f := AttackPlan.new()
	f.add(1, M.FEINT)
	assert_true(not f.problem(1, 1, null, [U.AXE_WARRIOR] as Array[int]).is_empty(), "Fałszywy atak nie w epoce II")
	assert_eq(f.problem(1, 2, _research(["A11"]), [U.AXE_WARRIOR] as Array[int]), "", "Fałszywy atak w epoce III z A11")
	return true


func test_escort_is_saved_and_checked_from_server() -> bool:
	var p := AttackPlan.new()
	p.add(1, M.FRONTAL)
	var o := p.add(2, M.COVER)
	o.escort = 1
	var back := AttackPlan.from_dict(p.to_dict())
	assert_eq(back.order_for(2).escort, 1, "escort w zapisie")
	assert_eq(back.order_for(1).escort, 0, "bez osłony 0")
	var wire: Array = p.to_server()
	assert_true(not (wire[0] as Dictionary).has("escort"), "rozkaz bez osłony nie wysyła escort (starszy serwer)")
	assert_eq(int((wire[1] as Dictionary)["escort"]), 1, "Osłona wysyła escort")
	var srv := AttackPlan.from_server(JSON.parse_string(JSON.stringify(wire)), 2)
	assert_true(srv != null and srv.order_for(2).escort == 1, "plan z serwera z escort")
	var bad: Array = JSON.parse_string(JSON.stringify(wire))
	(bad[1] as Dictionary)["escort"] = 3
	assert_true(AttackPlan.from_server(bad, 2) == null, "escort poza armią")
	(bad[1] as Dictionary)["escort"] = 1.5
	assert_true(AttackPlan.from_server(bad, 2) == null, "escort nie całkowity")
	(bad[1] as Dictionary)["escort"] = "1"
	assert_true(AttackPlan.from_server(bad, 2) == null, "escort nie liczba")
	assert_true(AttackPlan.ORDER_KEYS.has("escort"), "klucz escort na liście")
	return true


func test_picker_lists_doable_manoeuvres_in_pages() -> bool:
	var jav := AttackPanel.pick_list(U.JAVELINEER)
	assert_true(jav.has(M.COVER) and jav.has(M.FEINT) and jav.has(M.RANGED), "Oszczepnik: Osłona, pozór i Ostrzał")
	assert_true(not jav.has(M.FIRE), "bez manewrów, których jednostka nie umie")
	assert_true(not AttackPanel.pick_list(U.ARCHER).has(M.COVER), "strzelcy bez Osłony")
	assert_eq(AttackPanel.page_count(jav.size()), 2, "7 manewrów: dwie strony")
	var first := AttackPanel.page_rows(jav, 0)
	assert_eq(first.size(), AttackPanel.PICK_ROWS, "pełna pierwsza strona")
	assert_eq(first[-1], AttackPanel.MORE, "ostatni wiersz: Więcej")
	# Topornik od #458 (Wieża oblężnicza) ma 7 manewrów, więc jedną stronę sprawdza Jeździec
	var rider := AttackPanel.pick_list(U.RIDER)
	assert_true(rider.size() <= AttackPanel.PICK_ROWS, "Jeździec mieści się na jednej stronie")
	assert_eq(AttackPanel.page_rows(rider, 0), rider, "jedna strona bez Więcej")
	assert_eq(AttackPanel.page_count(AttackPanel.pick_list(U.AXE_WARRIOR).size()), 2, "Topornik: dwie strony")
	# wybór Osłony: osłaniany oddział i przełączanie ponownym wyborem
	var planner := AttackPlanner.new()
	planner.plan = AttackPlan.new()
	planner.squads = [[U.AXE_WARRIOR, 3], [U.SHIELDBEARER, 3], [U.PEASANT, 3]]
	planner.age = 1
	planner.research = _research(["A21"])
	AttackPlanner.fit_plan(planner.plan, 3)
	planner.selected = 2
	var panel := AttackPanel.new()
	panel.planner = planner
	panel.choose(M.COVER)
	var o := planner.plan.order_for(2)
	assert_eq(o.manoeuvre, M.COVER, "Osłona wybrana")
	assert_eq(o.escort, 1, "osłania pierwszy inny oddział")
	panel.choose(M.COVER)
	assert_eq(o.escort, 3, "ponowny wybór: kolejny oddział, bez siebie")
	assert_eq(AttackPlanner.describe(o)[0], "Osłona oddziału 3", "opis rozkazu")
	assert_eq(planner.plan.problem(3, 1, planner.research), "", "plan poprawny")
	AttackPlanner.fit_plan(planner.plan, 2)
	assert_eq(o.escort, 1, "oddział 3 zniknął: osłona przechodzi na inny")
	panel.choose(M.FRONTAL)
	assert_eq(o.escort, 0, "inny manewr czyści osłonę")
	panel.free()
	planner.free()
	return true


# --- Drzewko technologii -------------------------------------------------------------------------------

func test_techs_for_new_tasks() -> bool:
	assert_true(TechTree.has("A11"), "A11 w drzewku")
	assert_eq(TechTree.tech_name("A11"), "Pozorowany odwrót", "nazwa A11")
	assert_eq(TechTree.age("A11"), 2, "A11 w epoce III")
	assert_eq(TechTree.branch("A11"), TechTree.Branch.ATTACK, "A11 w gałęzi Atak")
	assert_eq(TechTree.requires("A11"), ["A7"] as Array[String], "A11 wymaga A7")
	assert_eq(TechTree.tech_name("O26"), "Odwody", "nazwa O26")
	assert_eq(TechTree.age("O26"), 2, "O26 w epoce III")
	assert_eq(TechTree.branch("O26"), TechTree.Branch.DEFENSE, "O26 w gałęzi Obrona")
	assert_eq(TechTree.requires("O26"), ["O6"] as Array[String], "O26 wymaga O6")
	assert_eq(TechTree.tech_name("O27"), "Ostatnia linia", "nazwa O27")
	assert_eq(TechTree.age("O27"), 2, "O27 w epoce III")
	assert_eq(TechTree.requires("O27"), ["O26"] as Array[String], "O27 wymaga O26")
	return true


# --- Zadania obrony: dostępność ------------------------------------------------------------------------

func test_new_tasks_need_age_and_tech() -> bool:
	assert_eq(DefensePlan.TASK_NAMES.size(), T.size(), "nazwa dla każdego zadania")
	assert_eq(DefensePlan.TASK_AGE.size(), T.size(), "epoka dla każdego zadania")
	assert_eq(DefensePlan.TASK_TECH.size(), T.size(), "technologia dla każdego zadania")
	assert_eq(DefensePlan.TASK_NAMES[T.RESERVE], "Rezerwa", "Rezerwa")
	assert_eq(DefensePlan.TASK_NAMES[T.RETREAT], "Odwrót do donżonu", "Odwrót")
	var both := _research(["O26", "O27"])
	for cls: int in [C.LIGHT, C.HEAVY, C.RANGED, C.FAST]:
		var opts := DefensePlan.task_options(cls, 2, false, both)
		assert_true(opts.has(T.RESERVE) and opts.has(T.RETREAT), "klasa %d ma oba zadania" % cls)
		assert_true(not DefensePlan.task_options(cls, 1, false, both).has(T.RESERVE), "nie w epoce II")
		assert_true(not DefensePlan.task_options(cls, 2, false, null).has(T.RESERVE), "bez badań nie ma")
		assert_true(not DefensePlan.task_options(cls, 2, false, _research(["O26"])).has(T.RETREAT), "Odwrót z O27")
		assert_true(DefensePlan.task_options(cls, 2, false, _research(["O26"])).has(T.RESERVE), "Rezerwa z O26")
	assert_true(not DefensePlan.task_options(C.SPECIAL, 2, false, both).has(T.RESERVE), "specjalni bez Rezerwy")
	# bitwa bierze tylko dozwolone: bez badań obrońcy Rezerwa przepada (zapis spoza gry)
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 1)
	grid.place(grid.keep_spot(64), K.KEEP, 1)
	var d := DefensePlan.new()
	d.set_task(1, T.RESERVE)
	var ids: Array[int] = [1]
	var squads := [[U.AXE_WARRIOR, 3]]
	var with_tech := d.battle_orders(ids, squads, grid, 2, both)
	assert_true(with_tech[0] != null and with_tech[0].task == T.RESERVE, "Rezerwa idzie do bitwy z O26")
	var no_tech := d.battle_orders(ids, squads, grid, 2, null)
	assert_true(no_tech[0] == null or no_tech[0].task != T.RESERVE, "bez O26 zadanie domyślne")
	assert_eq(d.order_for(1).post, DefensePlan.NO_POST, "Rezerwa nie ma własnej kratki")
	return true


# --- Osłona -------------------------------------------------------------------------------------------

func test_cover_walks_with_escorted_at_slower_pace() -> bool:
	var c := _castle()
	var p := AttackPlan.new()
	p.add(1, M.FRONTAL)
	var o := p.add(2, M.COVER)
	o.escort = 1
	var b := Battle.create_squads(c[0], c[1], [[U.JAVELINEER, 3], [U.SHIELDBEARER, 3]], [], SPAWN, 3)
	b.set_plan(p)
	b.step()
	var jav := _squad(b, Battle.Side.ATTACKER, 1)[0]
	var shield := _squad(b, Battle.Side.ATTACKER, 2)[0]
	assert_true(UnitTypes.speed(U.JAVELINEER) > UnitTypes.speed(U.SHIELDBEARER), "oszczepnik szybszy od tarczownika")
	assert_eq(b.step_of(jav), b.step_of(shield), "osłaniany idzie tempem osłony")
	var max_gap := 0
	for i in 600:
		b.step()
		for g in _squad(b, Battle.Side.ATTACKER, 2):
			var best := 99
			for e in _squad(b, Battle.Side.ATTACKER, 1):
				best = mini(best, _cheb(g.cell(), e.cell()))
			max_gap = maxi(max_gap, best)
	assert_true(max_gap <= BattleConfig.COVER_FOLLOW + 2, "osłona idzie przy osłanianym (najdalej %d kratek)" % max_gap)
	# osłaniany padł: osłona szturmuje jak frontalnie, a osłaniany nie czeka na nikogo
	for e in _squad(b, Battle.Side.ATTACKER, 1):
		e.hp = 0
	b.step()
	assert_eq(b.step_of(shield), b._base_step(shield), "bez osłanianego zwykłe tempo")
	return true


func test_cover_takes_tower_fire() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var ring: Rect2i = c[3]
	var tower := grid.place(Rect2i(ring.end.x + 2, ring.end.y - 2, 1, 1), K.TOWER, 1)
	assert_true(tower != 0, "wieża stoi")
	var p := AttackPlan.new()
	p.add(1, M.FRONTAL)
	var o := p.add(2, M.COVER)
	o.escort = 1
	var b := Battle.create_squads(grid, c[1], [[U.PEASANT, 1], [U.SHIELDBEARER, 1]], [], SPAWN, 3)
	b.set_plan(p)
	b.step()
	var peasant := _squad(b, Battle.Side.ATTACKER, 1)[0]
	var shield := _squad(b, Battle.Side.ATTACKER, 2)[0]
	var tc := grid.buildings[tower].position
	_put(peasant, tc + Vector2i(2, 2))
	_put(shield, tc + Vector2i(3, 3))  # osłona dalej od wieży, ale 1 kratkę od osłanianego
	var s: Battle.Structure = b.structures[tower]
	s.cooldown = 0
	var p_hp := peasant.hp
	var s_hp := shield.hp
	b._tower_act(s)
	assert_eq(peasant.hp, p_hp, "osłaniany nie dostaje strzału")
	assert_true(shield.hp < s_hp, "strzał wieży bierze osłona")
	# osłona za daleko (ponad COVER_RADIUS): wieża bije najbliższego
	_put(shield, tc + Vector2i(2 + BattleConfig.COVER_RADIUS + 2, 2))
	s.cooldown = 0
	b._tower_act(s)
	assert_true(peasant.hp < p_hp, "bez osłony obok strzał w najbliższego")
	return true


# --- Fałszywy atak ------------------------------------------------------------------------------------

func test_feint_fights_then_returns_and_signals() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var wall_cell := Vector2i(ring.position.x + 1, ring.end.y - 1)
	var p := AttackPlan.new()
	p.add(1, M.FEINT, wall_cell)
	var o2 := p.add(2, M.FRONTAL)
	o2.start = ST.AFTER_SQUAD
	o2.start_value = 1
	# oddział 2 to Tropiciel: bez ataku nie zburzy muru ani nie zdobędzie donżonu, więc bitwa trwa
	var b := Battle.create_squads(c[0], c[1], [[U.AXE_WARRIOR, 3], [U.TRACKER, 1]], [], SPAWN, 3)
	b.set_plan(p)
	var key1 := Battle._squad_key(Battle.Side.ATTACKER, 1)
	var key2 := Battle._squad_key(Battle.Side.ATTACKER, 2)
	var arrived := -1
	while b.winner == Battle.Winner.NONE and not b._sq_done.has(key1) and b.tick < 3600:
		b.step()
		if arrived < 0 and b._sq_feint.has(key1):
			arrived = b.tick
		assert_true(not b._sq_started.has(key2) or arrived >= 0, "oddział 2 czeka na pozorny atak")
	assert_true(arrived >= 0, "oddział doszedł pod mur")
	assert_true(b._sq_done.has(key1), "pozorny atak wykonany")
	assert_true(b.tick - arrived >= BattleConfig.FEINT_S * BattleConfig.TICK_HZ - 1, "walczy przy murze %d s" % BattleConfig.FEINT_S)
	b.step()
	b.step()
	assert_true(b._sq_started.has(key2), "start po oddziale po pozornym ataku")
	for i in 1200:
		b.step()
	for f in _squad(b, Battle.Side.ATTACKER, 1):
		assert_true(not b.routed(f), "powrót nie jest ucieczką")
		assert_true(_cheb(f.cell(), f.rally) <= 2, "wrócił na start")
	return true


# --- Rezerwa ------------------------------------------------------------------------------------------

func test_reserve_goes_to_threat_and_back() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var b := Battle.create_squads(c[0], c[1], [[U.TRACKER, 1]], [[U.AXE_WARRIOR, 2]], SPAWN, 3,
			[_order(T.RESERVE, DefensePlan.NO_POST)] as Array[DefensePlan.Order])
	var res := _squad(b, Battle.Side.DEFENDER, 1)
	var home := res[0].post
	var foe := _squad(b, Battle.Side.ATTACKER, 1)[0]
	# wróg pod murem, od zewnątrz (po lewej stronie pierścienia)
	@warning_ignore("integer_division")
	var mid := ring.position.y + ring.size.y / 2
	var outside := Vector2i(ring.position.x - 1, mid)
	_put(foe, outside)
	for i in 400:
		for f in res:
			b._act(f)
		b._refresh_threat(true)
	for f in res:
		assert_true(absi(f.cell().x - ring.position.x) <= BattleConfig.HOLD_RADIUS and f.cell().x < home.x,
				"Rezerwa idzie pod zagrożony odcinek")
	foe.hp = 0
	b._refresh_threat(true)
	for i in 600:
		for f in res:
			b._act(f)
	for f in res:
		assert_true(_cheb(f.cell(), home) <= 2, "bez zagrożenia wraca do donżonu")
	# wyłom ma pierwszeństwo: zawalony odcinek po prawej, mimo wroga pod lewym murem
	foe.hp = 1
	var right := b._structure_at(Vector2i(ring.end.x - 1, mid))
	b._destroy(right)
	b._refresh_threat(true)
	assert_eq(b._threat, right.rect.position, "zagrożenie to wyłom")
	for i in 600:
		for f in res:
			b._act(f)
	for f in res:
		assert_true(_cheb(f.cell(), right.rect.position) <= BattleConfig.HOLD_RADIUS, "Rezerwa w wyłomie")
	return true


# --- Odwrót do donżonu ---------------------------------------------------------------------------------

func test_retreat_to_keep_after_breach() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var ring: Rect2i = c[3]
	var keep_rect: Rect2i = grid.buildings[c[1]]
	var wall_post := Vector2i(ring.position.x, ring.position.y + 2)
	var ground := Vector2i(ring.position.x + 1, ring.position.y + 1)
	var b := Battle.create_squads(grid, c[1], [[U.TRACKER, 1]], [[U.ARCHER, 2], [U.AXE_WARRIOR, 2]], SPAWN, 3,
			[_order(T.RETREAT, wall_post), _order(T.RETREAT, ground)] as Array[DefensePlan.Order])
	var archers := _squad(b, Battle.Side.DEFENDER, 1)
	var axes := _squad(b, Battle.Side.DEFENDER, 2)
	for f in archers:
		assert_true(f.wall != 0 and f.wall != c[1], "strzelcy zaczynają na murze")
	for i in 60:
		b.step()
	assert_true(not b._walls_fallen, "bez wyłomu i wroga w środku mury stoją")
	for f in archers:
		assert_true(f.wall != c[1], "przed upadkiem murów zostają na posterunku")
	for f in _squad(b, Battle.Side.ATTACKER, 1):
		f.hp = 1000000  # Tropiciel nie ginie od strzał: bitwa trwa
	b._destroy(b.structures[c[2]])  # brama pada
	for i in 900:
		b.step()
		if b.winner != Battle.Winner.NONE:
			break
	assert_true(b._walls_fallen, "wyłom: mury upadły")
	for f in archers:
		assert_eq(f.wall, c[1], "strzelcy na donżonie")
	var zone := keep_rect.grow(BattleConfig.CAPTURE_RANGE)
	for f in axes:
		assert_true(zone.has_point(f.cell()), "piechota przy donżonie blokuje zdobycie")
	# drugi wyzwalacz: wróg wewnątrz murów (bez wyłomu)
	var b2 := Battle.create_squads(grid, c[1], [[U.TRACKER, 1]], [[U.AXE_WARRIOR, 1]], SPAWN, 3,
			[_order(T.RETREAT, ground)] as Array[DefensePlan.Order])
	_put(_squad(b2, Battle.Side.ATTACKER, 1)[0], Vector2i(ring.end.x - 2, ring.position.y + 1))
	b2.step()
	assert_true(b2._walls_fallen, "wróg w środku: odwrót")
	return true


# --- Determinizm i serwer -----------------------------------------------------------------------------

func _full_battle(seed_value: int) -> Battle:
	var c := _castle()
	var ring: Rect2i = c[3]
	var p := AttackPlan.new()
	p.add(1, M.FEINT, Vector2i(ring.position.x + 1, ring.end.y - 1))
	var o := p.add(2, M.COVER)
	o.escort = 3
	var o3 := p.add(3, M.FRONTAL)
	o3.start = ST.AFTER_SQUAD
	o3.start_value = 1
	var b := Battle.create_squads(c[0], c[1], [[U.AXE_WARRIOR, 3], [U.SHIELDBEARER, 3], [U.PEASANT, 6]],
			[[U.SPEARMAN, 3], [U.ARCHER, 2]], SPAWN, seed_value,
			[_order(T.RESERVE, DefensePlan.NO_POST), _order(T.RETREAT, Vector2i(ring.position.x, ring.position.y + 2))]
			as Array[DefensePlan.Order])
	b.set_plan(p)
	return b


func test_new_tasks_are_deterministic() -> bool:
	var a := _full_battle(11)
	var b := _full_battle(11)
	a.run()
	b.run()
	assert_eq(a.checksum(), b.checksum(), "ten sam seed, ten sam przebieg")
	assert_eq(a.winner, b.winner, "ten sam wynik")
	assert_true(a.winner != Battle.Winner.NONE, "bitwa się kończy")
	return true


func test_server_ranges_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var plan_sql := FileAccess.get_file_as_string(PLAN_MIGRATION)
	assert_true(not sql.is_empty() and not plan_sql.is_empty(), "migracje są")
	assert_true(plan_sql.contains("'manoeuvre', 0, %d" % (AttackPlan.MANOEUVRE_NAMES.size() - 1)), "manewry w check_plan")
	assert_true(plan_sql.contains("'escort'"), "klucz escort")
	assert_true(plan_sql.contains("private.json_int(e -> 'escort', 1, p_squads)"), "escort w zakresie armii")
	for key in AttackPlan.ORDER_KEYS:
		if key == "hold":
			continue  # ręczny postój Ostrzału jest w `*_fire_hold.sql` (#730, test_fire_hold)
		assert_true(plan_sql.contains("'%s'" % key), "klucz %s" % key)
	var tasks := DefensePlan.TASK_NAMES.size()
	# najnowsza wersja `private.defense_order_ok` (#692: Na machiny = 10)
	var tasks_sql := FileAccess.get_file_as_string("res://supabase/migrations/20261206120000_cavalry_hunt.sql")
	assert_true(tasks_sql.contains("TASKS = %d" % tasks), "liczba zadań w komentarzu")
	assert_true(tasks_sql.contains("private.json_int(e -> 1, 0, %d)" % (tasks - 1)), "zadania w funkcji")
	assert_true(sql.contains("\"A11\": [2, [\"A7\"]]"), "A11 w drzewku serwera")
	# manewr tylko z epoką i technologią z zamku atakującego (review bezpieczeństwa #106)
	assert_true(plan_sql.contains("MANOEUVRE_AGE = %s" % str(AttackPlan.MANOEUVRE_AGE)), "epoki manewrów w komentarzu")
	assert_true(plan_sql.contains("(array%s)[m + 1] > coalesce(p_age, 0)" % str(AttackPlan.MANOEUVRE_AGE)), "epoki w funkcji")
	assert_true(plan_sql.contains("MANOEUVRE_TECH = %s" % str(AttackPlan.MANOEUVRE_TECH)), "technologie w komentarzu")
	var techs := str(AttackPlan.MANOEUVRE_TECH).replace("\"", "'")
	assert_true(plan_sql.contains("v_tech := (array%s)[m + 1]" % techs), "technologie w funkcji")
	assert_true(plan_sql.contains("private.json_int(e -> 'manoeuvre', 0, %d)" % (AttackPlan.MANOEUVRE_NAMES.size() - 1)),
			"zakres manewrów w sprawdzeniu technologii")
	assert_true(sql.contains("\"O26\": [2, [\"O6\"]]") and sql.contains("\"O27\": [2, [\"O26\"]]"), "O26 i O27 w drzewku serwera")
	return true
