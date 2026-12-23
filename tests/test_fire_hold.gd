extends TestCase
## Ręczny postój Ostrzału z dystansu (#730, ADR 0073): pole `hold` rozkazu, zapis i serwer (migracja
## `*_fire_hold.sql`), bitwa (oddział idzie na wskazaną kratkę i strzela stamtąd) i plan na mapie.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261204160000_fire_hold.sql"


## Zamek: donżon w pierścieniu palisady. Zwraca [grid, keep, ring].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 1)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 1)
	return [grid, keep, ring]


func _battle(c: Array, attackers: Array, plan: AttackPlan, seed_value: int = 3) -> Battle:
	var b := Battle.create_squads(c[0], c[1], attackers, [], SPAWN, seed_value)
	if plan != null:
		b.set_plan(plan)
	return b


func _bot(c: Array) -> BotCastle:
	var b := BotCastle.new()
	b.grid = c[0]
	b.objective = c[1]
	b.spawn = SPAWN
	return b


## Pierwsza kratka lądu bez budynku od `from` w stronę `step`.
func _grass(grid: BuildGrid, from: Vector2i, step: Vector2i) -> Vector2i:
	var c := from
	for i in 40:
		if grid.terrain.is_walkable(c) and grid.building_at(c) == 0:
			return c
		c += step
	return Vector2i(-1, -1)


func _order(m: int, hold: Variant) -> Dictionary:
	var d := {"squad": 1, "manoeuvre": m, "target": [30, 30], "waypoints": [], "start": 0, "start_value": 0,
			"retreat": 0, "flank_left": true}
	if hold != null:
		d["hold"] = hold
	return d


# --- Plan i serwer ------------------------------------------------------------------------------

func test_hold_serialized_only_for_ranged() -> bool:
	var p := AttackPlan.new()
	var o := p.add(1, M.RANGED, Vector2i(30, 30))
	assert_true(not (p.to_server()[0] as Dictionary).has("hold"), "bez ręcznego postoju bez klucza")
	o.hold = Vector2i(12, 40)
	assert_eq((p.to_server()[0] as Dictionary).get("hold"), [12, 40], "hold do serwera")
	var back := AttackPlan.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())) as Dictionary)
	assert_eq(back.order_for(1).hold, Vector2i(12, 40), "hold z zapisu")
	p.add(1, M.FRONTAL, Vector2i(30, 30))
	assert_eq(o.hold, AttackPlan.NO_TARGET, "zmiana manewru zdejmuje ręczny postój")
	assert_true(not (p.to_server()[0] as Dictionary).has("hold"), "Szturm bez hold")
	return true


func test_from_server_checks_hold_like_server() -> bool:
	var ok := AttackPlan.from_server([_order(M.RANGED, [12, 40])], 1)
	assert_true(ok != null and ok.order_for(1).hold == Vector2i(12, 40), "Ostrzał z hold")
	assert_eq(AttackPlan.from_server([_order(M.RANGED, null)], 1).order_for(1).hold, AttackPlan.NO_TARGET,
			"bez hold: automat")
	assert_true(AttackPlan.from_server([_order(M.FRONTAL, [12, 40])], 1) == null, "hold przy Szturmie odrzucony")
	assert_true(AttackPlan.from_server([_order(M.RANGED, [-1, -1])], 1) == null, "hold (-1, -1) odrzucony")
	assert_true(AttackPlan.from_server([_order(M.RANGED, [12, 64])], 1) == null, "hold poza mapą odrzucony")
	assert_true(AttackPlan.from_server([_order(M.RANGED, [12.5, 4])], 1) == null, "hold z ułamkiem odrzucony")
	assert_true(AttackPlan.from_server([_order(M.RANGED, "12,40")], 1) == null, "hold nie jako tablica odrzucony")
	return true


func test_server_migration_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	for key in AttackPlan.ORDER_KEYS:
		assert_true(sql.contains("'%s'" % key), "klucz %s w check_plan" % key)
	assert_true(sql.contains("ORDER_KEYS = %s" % JSON.stringify(AttackPlan.ORDER_KEYS).replace(",", ", ")),
			"klucze w komentarzu")
	assert_true(sql.contains("HOLD_MANOEUVRE = %d" % M.RANGED), "manewr w komentarzu")
	assert_true(sql.contains("private.json_int(e -> 'manoeuvre', %d, %d) is not null" % [M.RANGED, M.RANGED]),
			"hold tylko przy Ostrzale")
	assert_true(sql.contains("private.plan_cell(e -> 'hold', 0)"), "hold to kratka na mapie")
	# manewry 0..11 jak w `*_mining.sql`; Na machiny (12, #692) dodaje `*_cavalry_hunt.sql` (test_cavalry_hunt)
	assert_true(sql.contains("private.json_int(e -> 'manoeuvre', 0, %d) is not null" % AttackPlan.Manoeuvre.MINE),
			"zakres manewrów bez zmian")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(sql.contains("revoke all on function private.check_plan(jsonb, integer) from public, anon, authenticated"),
			"revoke check_plan")
	return true


# --- Bitwa --------------------------------------------------------------------------------------

func test_battle_uses_manual_hold() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var ring: Rect2i = c[2]
	var wall_cell := Vector2i(ring.position.x, ring.end.y - 1)
	var key := Battle._squad_key(Battle.Side.ATTACKER, 1)
	var probe := _battle(c, [[U.ARCHER, 4]], null)
	var auto := Battle.fire_hold_cell(SPAWN, probe._structure_at(wall_cell).rect, probe.range_of(probe.fighters[0]),
			grid.terrain.size, probe._free_ground)
	# ręczny postój z boku, 3 kratki od automatu, w zasięgu muru
	var manual := _grass(grid, auto + Vector2i(-3, 0), Vector2i(-1, 0))
	assert_true(manual.x >= 0 and manual != auto, "kratka na postój ręczny")
	var p := AttackPlan.new()
	p.add(1, M.RANGED, wall_cell).hold = manual
	var b := _battle(c, [[U.ARCHER, 4]], p)
	var arrived := false
	for i in 900:
		b.step()
		if b._sq_fire.has(key):
			assert_eq(b._sq_fire[key], manual, "postój z planu, nie automat")
		for f in b.fighters:
			if f.alive() and f.cell() == manual:
				arrived = true
		if arrived:
			break
	assert_true(arrived, "oddział doszedł na ręczny postój")
	assert_eq(AttackPlanner.fire_hold(p.order_for(1), _bot(c), U.ARCHER), manual, "plan pokazuje ten sam postój")
	return true


func test_manual_hold_on_building_moves_to_free_cell() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var ring: Rect2i = c[2]
	var wall_cell := Vector2i(ring.position.x, ring.end.y - 1)
	var key := Battle._squad_key(Battle.Side.ATTACKER, 1)
	var p := AttackPlan.new()
	p.add(1, M.RANGED, wall_cell).hold = wall_cell
	var b := _battle(c, [[U.ARCHER, 2]], p)
	for i in 60:
		b.step()
	assert_true(b._sq_fire.has(key), "postój ustalony")
	var at: Vector2i = b._sq_fire[key]
	assert_true(at != wall_cell and grid.building_at(at) == 0 and grid.terrain.is_walkable(at), "wolna kratka obok")
	assert_eq(AttackPlanner.fire_hold(p.order_for(1), _bot(c), U.ARCHER), at, "plan pokazuje tę samą kratkę")
	return true


func test_manual_hold_deterministic() -> bool:
	var c := _castle()
	var ring: Rect2i = c[2]
	var wall_cell := Vector2i(ring.position.x, ring.end.y - 1)
	var runs: Array[int] = []
	for k in 2:
		var p := AttackPlan.new()
		p.add(1, M.RANGED, wall_cell).hold = Vector2i(20, 50)
		var b := _battle(c, [[U.ARCHER, 4], [U.SPEARMAN, 4]], p, 9)
		b.run(1500)
		runs.append(b.checksum())
	assert_eq(runs[0], runs[1], "ten sam seed i plan z hold: ten sam przebieg")
	# plan bez hold daje ten sam przebieg co plan sprzed #730 (bez pola), bo pole ma wartość domyślną
	var a := AttackPlan.new()
	a.add(1, M.RANGED, wall_cell)
	var raw := AttackPlan.from_server(a.to_server(), 1)
	var b1 := _battle(c, [[U.ARCHER, 4]], a, 9)
	var b2 := _battle(c, [[U.ARCHER, 4]], raw, 9)
	b1.run(1500)
	b2.run(1500)
	assert_eq(b1.checksum(), b2.checksum(), "plan bez hold z serwera jak lokalny")
	return true


# --- Plan na mapie ------------------------------------------------------------------------------

func test_planner_set_hold_and_clear() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var ring: Rect2i = c[2]
	var bot := _bot(c)
	var wall_cell := Vector2i(ring.position.x, ring.end.y - 1)
	var p := AttackPlan.new()
	var o := p.add(1, M.RANGED, wall_cell)
	assert_eq(AttackPlanner.set_hold(o, bot, wall_cell, U.ARCHER), AttackPlanner.HOLD_BAD, "na budynku nie")
	assert_eq(o.hold, AttackPlan.NO_TARGET, "postój bez zmian")
	assert_eq(AttackPlanner.set_hold(o, bot, Vector2i(-1, 5), U.ARCHER), AttackPlanner.HOLD_BAD, "poza mapą nie")
	var near := _grass(grid, wall_cell + Vector2i(0, 3), Vector2i(0, 1))
	assert_eq(AttackPlanner.set_hold(o, bot, near, U.ARCHER), AttackPlanner.HOLD_SET, "w zasięgu celu")
	assert_eq(o.hold, near, "ręczny postój ustawiony")
	assert_eq(AttackPlanner.describe(o)[0], AttackPlanner.MANUAL_HOLD_NAME, "pasek: postój ręczny")
	var far := _grass(grid, Vector2i(wall_cell.x, 63), Vector2i(0, -1))
	assert_eq(AttackPlanner.set_hold(o, bot, far, U.ARCHER), AttackPlanner.HOLD_OUT_OF_RANGE,
			"cel poza zasięgiem: ostrzeżenie, ale postój ustawiony")
	assert_eq(o.hold, far, "postój ustawiony mimo ostrzeżenia")
	assert_true(AttackPlanner.hit_hold(AttackPlanner.fire_hold(o, bot, U.ARCHER), grid.terrain.size,
			Vector2(far * TerrainMap.CELL) + Vector2(4, 4)), "obszar postoju łapie palec")
	AttackPlanner.clear(o)
	assert_eq(o.hold, AttackPlan.NO_TARGET, "Wyczyść: postój znów automatyczny")
	var f := p.add(2, M.FRONTAL, wall_cell)
	assert_eq(AttackPlanner.set_hold(f, bot, near, U.SPEARMAN), AttackPlanner.HINT, "Szturm nie ma postoju")
	assert_eq(f.hold, AttackPlan.NO_TARGET, "Szturm bez hold")
	return true


## #1323: pod mgłą postój staje na każdej kratce lądu, także na ukrytym budynku, i plan pokazuje go dokładnie tam;
## po zwiadzie budynek znów go odrzuca.
func test_fog_hold_ignores_hidden_buildings() -> bool:
	var c := _castle()
	var ring: Rect2i = c[2]
	var bot := _bot(c)
	var wall_cell := Vector2i(ring.position.x, ring.end.y - 1)
	var fog := ScoutIntel.new()
	var none := AttackPlan.NO_TARGET
	var o := AttackPlan.new().add(1, M.RANGED)
	assert_true(AttackPlanner.set_hold(o, bot, wall_cell, U.ARCHER, null, fog) != AttackPlanner.HOLD_BAD, "pod mgłą bez odmowy")
	assert_eq(o.hold, wall_cell, "postój na ukrytym budynku")
	assert_eq(AttackPlanner.fire_hold(o, bot, U.ARCHER, null, none, none, none, fog), wall_cell, "podgląd go nie omija")
	var seen := ScoutIntel.new()
	seen.region = Rect2i(wall_cell, Vector2i.ONE)
	o.hold = none
	assert_eq(AttackPlanner.set_hold(o, bot, wall_cell, U.ARCHER, null, seen), AttackPlanner.HOLD_BAD, "po zwiadzie: odmowa")
	assert_eq(o.hold, none, "po zwiadzie bez zmian")
	return true


## #1323: automatyczny postój i strzałka dla celu pod mgłą zależą tylko od wskazanej kratki: ten sam cel na zamku
## z budynkami i na samym obszarze mgły bez nich daje to samo.
func test_fog_hold_preview_depends_only_on_cell() -> bool:
	var c := _castle()
	var ring: Rect2i = c[2]
	var bot := _bot(c)
	var fog := ScoutIntel.new()
	var none := AttackPlan.NO_TARGET
	var grid: BuildGrid = c[0]
	var target := Vector2i(ring.position.x, ring.end.y - 1)
	var o := AttackPlan.new().add(1, M.RANGED, target)
	var hold := AttackPlanner.fire_hold(o, bot, U.ARCHER, null, none, none, none, fog)
	var ground := func(cell: Vector2i) -> bool: return grid.terrain.is_walkable(cell)
	assert_eq(hold, Battle.fire_hold_cell(bot.spawn, Rect2i(target, Vector2i.ONE), AttackPlanner.unit_range(U.ARCHER),
			grid.terrain.size, ground), "postój od kratki celu, bez budynków")
	assert_eq(AttackPlanner.arrow_cells(o, bot, none, hold, AttackPlanner.unit_range(U.ARCHER), 0, none, fog),
			[hold] as Array[Vector2i], "cel w zasięgu: sam postój")
	o.target = none
	assert_true(AttackPlanner.fire_hold(o, bot, U.ARCHER, null, none, none, none, fog) != none, "bez celu: postój na Donżon")
	return true


func test_reserve_copies_manual_hold() -> bool:
	var c := _castle()
	var ring: Rect2i = c[2]
	var wall_cell := Vector2i(ring.position.x, ring.end.y - 1)
	var p := AttackPlan.new()
	p.add(1, M.RANGED, wall_cell).hold = Vector2i(20, 50)
	var b := Battle.create_squads(c[0], c[1], [[U.ARCHER, 2], [U.ARCHER, 2]], [], SPAWN, 3)
	assert_true(b.set_waves(1, 1), "1. fala: oddział 1, rezerwa: oddział 2")
	b.set_plan(p)
	b.step()
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.squad == 1:
			f.hp = 0
	for i in BattleConfig.TICK_HZ * 10:
		b.step()
		if b._reserve_orders.has(2):
			break
	assert_true(b._reserve_orders.has(2), "rezerwa weszła z rozkazem")
	assert_eq((b._reserve_orders[2] as AttackPlan.Order).hold, Vector2i(20, 50), "rezerwa bierze ręczny postój")
	return true
