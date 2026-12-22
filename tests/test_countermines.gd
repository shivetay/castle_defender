extends TestCase
## Kontrminy (O18, #1263, ADR 0220): Górnik i Saper obrońcy słyszą podkop do 5 kratek od posterunku i niszczą go po
## 20 górniko-sekundach (Saper liczy się podwójnie). Kopiący dostają 40 obrażeń, a odcinka nie da się już podkopać.
## Serwer zna O18 i zadanie 11 (migracja `*_countermines.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const M := AttackPlan.Manoeuvre
const T := DefensePlan.Task
const E := UnitTypes.ENGINEERING
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270529100000_countermines.sql"
const PGTAP := "res://supabase/tests/database/countermines_test.sql"


func _research(codes: Array) -> Research:
	var r := Research.new()
	for code: String in codes:
		r.done[code] = true
	return r


func _order(task: int, post: Vector2i) -> DefensePlan.Order:
	var o := DefensePlan.Order.new()
	o.task = task
	o.post = post
	return o


## Donżon w pierścieniu muru poziomu 21. Oddziały z `diggers` kopią pod środkiem południowego muru i stoją już przy nim,
## załoga `crew` ma zadanie `task` na kratce `gap` kratek nad tym odcinkiem, od środka.
func _siege(diggers: Array, crew: Array, gap: int = 2, task: int = T.COUNTERMINE, seed_value: int = 1263) -> Battle:
	var terrain := TerrainMap.generate(1337)
	terrain.tiles.fill(TerrainMap.Tile.GRASS)  # bez wody i ścieżek
	var grid := BuildGrid.new(terrain)
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 21)
	var ring := grid.buildings[keep].grow(7)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 21)
	@warning_ignore("integer_division")
	var wall := Vector2i(ring.position.x + ring.size.x / 2, ring.end.y - 1)
	var orders: Array[DefensePlan.Order] = []
	for i in crew.size():
		orders.append(_order(task, wall - Vector2i(0, gap)))
	var b := Battle.create_squads(grid, keep, diggers, crew, SPAWN, seed_value, orders)
	var p := AttackPlan.new()
	for i in diggers.size():
		p.add(i + 1, M.MINE, wall)
	b.set_plan(p)
	var n := 0
	for f in b.fighters:
		if f.side == SIDE.ATTACKER:
			_put(f, wall + Vector2i(n % 3 - 1, 1))
			n += 1
		else:
			_put(f, f.post)
	return b


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _wall(b: Battle) -> Battle.Structure:
	return b._structure_at(b.plan.orders[0].target)


## Po ilu tickach podkop jest zniszczony; -1, gdy najpierw padł mur albo minął `limit`.
func _collapse_tick(b: Battle, limit: int) -> int:
	var wall := _wall(b)
	for i in limit:
		b.step()
		if b.countermined.has(wall.id):
			return i + 1
		if wall.hp <= 0:
			return -1
	return -1


# --- Bitwa ----------------------------------------------------------------------------------------------

## Praca załogi się sumuje, a Saper liczy się podwójnie. Atakujący kopie, zanim załoga zdąży go usłyszeć w tym samym ticku.
func test_crew_collapses_the_mine() -> bool:
	var hz := BattleConfig.TICK_HZ
	for row: Array in [[[[U.MINER, 1]], 20], [[[U.SAPPER, 1]], 10], [[[U.MINER, 2]], 10], [[[U.SAPPER, 1], [U.MINER, 2]], 5]]:
		var b := _siege([[U.MINER, 1]], row[0] as Array)
		assert_eq(_collapse_tick(b, 61 * hz), int(row[1]) * hz, "%s: podkop zniszczony po %d s" % [row[0], row[1]])
	return true


## Komendant obrony Inżynier fortyfikacji (#114): Kontrminy 2× szybciej; w ataku załodze nie pomaga.
func test_fort_engineer_commander_is_twice_as_fast() -> bool:
	var hz := BattleConfig.TICK_HZ
	for row: Array in [[SIDE.DEFENDER, 10], [SIDE.ATTACKER, 20]]:
		var b := _siege([[U.MINER, 1]], [[U.MINER, 1]])
		var g := Generals.General.new()
		g.kind = Generals.Kind.FORT_ENGINEER
		b.set_general(int(row[0]), g)
		assert_eq(_collapse_tick(b, 61 * hz), int(row[1]) * hz, "strona %d: %d s" % [row[0], row[1]])
	return true


func test_without_crew_the_wall_falls() -> bool:
	var hz := BattleConfig.TICK_HZ
	for task: int in [T.HOLD, T.COUNTERMINE]:
		var b := _siege([[U.MINER, 3]], [] if task == T.COUNTERMINE else [[U.MINER, 3]], 4, task)
		assert_eq(_collapse_tick(b, 25 * hz), -1, "bez Kontrmin nikt nie niszczy podkopu")
		assert_true(_wall(b) == null or _wall(b).hp <= 0, "mur zawalony")
		assert_true(b.countermine_work.is_empty(), "bez pracy załogi")
	return true


func test_diggers_are_hurt_and_never_dig_there_again() -> bool:
	var b := _siege([[U.MINER, 2], [U.SAPPER, 1]], [[U.SAPPER, 4]])
	for f in b.fighters:
		f.hp = 1000
	var wall := _wall(b)
	assert_true(_collapse_tick(b, 30 * BattleConfig.TICK_HZ) > 0, "podkop zniszczony")
	for f in b.fighters:
		var want := 1000 - (BattleConfig.COUNTERMINE_DAMAGE if f.side == SIDE.ATTACKER else 0)
		assert_eq(f.hp, want, "obrażenia tylko kopiących, oddział %d" % f.squad)
	assert_true(not b.mine_work.has(wall.id) and not b.countermine_work.has(wall.id), "postęp przepada")
	for i in BattleConfig.TICK_HZ * 3:
		b.step()
	assert_true(b.mine_work.is_empty(), "nikt już tam nie kopie")
	for squad in [1, 2]:
		assert_true(b._sq_done.has(Battle._squad_key(SIDE.ATTACKER, squad)), "oddział %d walczy jak bez rozkazu" % squad)
	return true


## Obrażenia dostaje tylko ten, kto kopie pod tym odcinkiem: inny oddział obok nie.
func test_bystanders_are_not_hurt() -> bool:
	var b := _siege([[U.MINER, 1], [U.AXE_WARRIOR, 1]], [[U.SAPPER, 4]])
	b.plan.orders.remove_at(1)
	b.set_plan(b.plan)
	for f in b.fighters:
		f.hp = 1000
	b.mine_work[_wall(b).id] = 1
	b._collapse_mine(_wall(b))
	assert_eq([b.fighters[0].hp, b.fighters[1].hp], [1000 - BattleConfig.COUNTERMINE_DAMAGE, 1000], "Topornik bez szkody")
	return true


func test_hearing_radius() -> bool:
	for gap: int in [5, 6]:
		var b := _siege([[U.MINER, 1]], [[U.SAPPER, 1]], gap)
		b.step()
		b.step()
		assert_eq(b.countermine_work.is_empty(), gap > BattleConfig.COUNTERMINE_RADIUS, "podkop %d kratek od posterunku" % gap)
	return true


## Jeden podkop naraz: najbliższy posterunku, przy tej samej odległości o niższym id.
func test_nearest_mine_first() -> bool:
	var b := _siege([[U.MINER, 1]], [[U.MINER, 1]])
	var at := b.plan.orders[0].target
	var far := b._structure_at(at + Vector2i(3, 0))
	var near := b._structure_at(at)
	b.mine_work[far.id] = 5
	assert_eq(b._heard_mine(at - Vector2i(0, 2)), far, "jedyny słyszany")
	b.mine_work[near.id] = 5
	assert_eq(b._heard_mine(at - Vector2i(0, 2)), near, "bliższy ma pierwszeństwo")
	var left := b._structure_at(at + Vector2i(-3, 0))
	b.mine_work.erase(near.id)
	b.mine_work[left.id] = 5
	var low := left if left.id < far.id else far
	assert_eq(b._heard_mine(at - Vector2i(0, 2)), low, "remis: niższe id")
	low.hp = 0
	assert_true(b._heard_mine(at - Vector2i(0, 2)) != low, "zawalony odcinek już nie")
	return true


func test_enemy_in_reach_comes_first() -> bool:
	var b := _siege([[U.MINER, 1], [U.AXE_WARRIOR, 1]], [[U.MINER, 1]])
	var crew := b.fighters[2]
	b.fighters[1].hp = 100_000
	crew.hp = 100_000
	_put(b.fighters[1], crew.post + Vector2i(1, 0))
	for i in BattleConfig.TICK_HZ:
		b.step()
	assert_true(b.countermine_work.is_empty(), "z wrogiem obok nie kopie")
	assert_eq(crew.target, b.fighters[1].id, "bije wroga")
	assert_eq(crew.cell(), crew.post, "nie schodzi z posterunku")
	return true


func test_same_seed_same_battle() -> bool:
	var sums: Array = []
	for seed_value: int in [5, 5, 6]:
		var b := _siege([[U.MINER, 4], [U.AXE_WARRIOR, 5]], [[U.SAPPER, 2], [U.MINER, 3]], 3, T.COUNTERMINE, seed_value)
		var winner := b.run(BattleConfig.TICK_HZ * 90)
		sums.append([winner, b.tick, b.checksum(), str(b.countermined)])
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama bitwa")
	assert_true(sums[0] != sums[2], "inny seed, inna bitwa")
	assert_true(str(sums[0][3]) != "{}", "podkop zniszczony w pełnej bitwie")
	return true


## Suma kontrolna widzi pracę załogi i zniszczony podkop, a bez Kontrmin zostaje stara.
func test_checksum_sees_countermines() -> bool:
	var b := _siege([[U.MINER, 1]], [])
	var before := b.checksum()
	b.countermine_work[7] = 1
	var work := b.checksum()
	assert_true(work != before, "praca załogi")
	b.countermine_work.clear()
	assert_eq(b.checksum(), before, "bez Kontrmin bez zmian")
	b.countermined[7] = true
	assert_true(b.checksum() != before and b.checksum() != work, "zniszczony podkop")
	return true


# --- Plan obrony ----------------------------------------------------------------------------------------

func test_only_miner_and_sapper_with_o18() -> bool:
	assert_eq([DefensePlan.TASK_NAMES[T.COUNTERMINE], DefensePlan.TASK_AGE[T.COUNTERMINE], DefensePlan.TASK_TECH[T.COUNTERMINE]],
			["Kontrminy", 4, "O18"], "nazwa, epoka V, O18")
	assert_eq(T.COUNTERMINE, T.size() - 1, "na końcu (zapis trzyma numer)")
	assert_true(DefensePlan.TASK_DESC[T.COUNTERMINE].contains("do %d kratek" % BattleConfig.COUNTERMINE_RADIUS), "zasięg w opisie")
	for unit in UnitTypes.count():
		var has := DefensePlan.class_tasks(UnitTypes.unit_class(unit), unit).has(T.COUNTERMINE)
		assert_eq(has, unit in [U.MINER, U.SAPPER], "Kontrminy: %s" % UnitTypes.unit_name(unit))
	assert_true(not DefensePlan.class_tasks(E).has(T.COUNTERMINE), "sama klasa nie wystarcza")
	var o18 := _research(["O18"])
	assert_true(DefensePlan.task_allowed(T.COUNTERMINE, E, 4, false, o18, U.MINER), "epoka V z O18")
	assert_true(not DefensePlan.task_allowed(T.COUNTERMINE, E, 3, false, o18, U.MINER), "epoka IV")
	assert_true(not DefensePlan.task_allowed(T.COUNTERMINE, E, 4, false, Research.new(), U.MINER), "bez O18")
	assert_eq(DefensePlan.task_missing(T.COUNTERMINE, 3, false, Research.new()), "epoka V, O18 Kontrminy", "czego brakuje")
	return true


## Bitwa pomija zadanie bez O18 i zadanie Cieśli (spreparowany zapis).
func test_battle_ignores_forbidden_task() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 21)
	grid.place(grid.spot_near(Vector2i(8, 8), K.MANOR, 40), K.MANOR, 21)
	var post := DefensePlan.NO_POST
	for c in grid.buildings[keep].grow(3).size.x:
		var at := grid.buildings[keep].grow(3).position + Vector2i(c, 0)
		if DefensePlan.post_problem(grid, at).is_empty():
			post = at
			break
	assert_true(post != DefensePlan.NO_POST, "wolna kratka strefy")
	for row: Array in [[U.SAPPER, ["O18"], true], [U.SAPPER, [], false], [U.CARPENTER, ["O18"], false]]:
		var o := _order(T.COUNTERMINE, post)
		var cls := UnitTypes.unit_class(int(row[0]))
		assert_eq(DefensePlan.order_allowed(grid, o, cls, 4, _research(row[1] as Array), int(row[0])), row[2],
				"%s, badania %s" % [UnitTypes.unit_name(int(row[0])), row[1]])
		assert_true(not DefensePlan.order_allowed(grid, o, cls, 3, _research(["O18"]), int(row[0])), "epoka IV: nie")
	assert_true(not DefensePlan.order_allowed(grid, _order(T.COUNTERMINE, post), -1, 4, _research(["O18"])), "nieznany oddział: nie")
	return true


func test_panel_and_save() -> bool:
	assert_true(DefensePanel.pick_list(E, U.SAPPER).has(T.COUNTERMINE), "na liście Sapera")
	assert_true(PixelFont.text_width(DefensePanel.place_hint(T.COUNTERMINE, E)) <= 200, "podpowiedź mieści się w pasku")
	var p := DefensePlan.new()
	p.set_task(3, T.COUNTERMINE).post = Vector2i(30, 31)
	var back := DefensePlan.from_dict(p.to_dict())
	assert_eq([back.order_for(3).task, back.order_for(3).post], [T.COUNTERMINE, Vector2i(30, 31)], "zapis i odczyt")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var side := 2 * BattleConfig.COUNTERMINE_RADIUS + 1
	assert_eq(DefensePanel.squad_reach(grid, p, U.MINER, 3, null).size(), side * side, "mapa pokazuje zasięg słuchu")
	return true


# --- Technologia i serwer -------------------------------------------------------------------------------

func test_technology_and_server() -> bool:
	assert_eq([TechTree.age("O18"), TechTree.requires("O18"), TechTree.is_key("O18")], [4, ["O15"] as Array[String], false],
			"epoka V, po O15, nie ★")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("\"O18\": [4, [\"O15\"]]"), "O18 w drzewku serwera")
	assert_true(sql.contains("TASKS = %d" % T.size()) and sql.contains("private.json_int(e -> 1, 0, %d)" % T.COUNTERMINE), "zadania")
	assert_true(sql.contains("private.json_int(e -> 1, %d, %d)" % [T.COUNTERMINE, T.COUNTERMINE])
			and sql.contains("private.tech_done(p_castle, '%s')" % DefensePlan.TASK_TECH[T.COUNTERMINE]), "zadanie tylko z O18")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	for code: String in ["research_age", "research_locked", "bad_defense"]:
		assert_true(test.contains(code), "pgTAP: %s" % code)
	return true
