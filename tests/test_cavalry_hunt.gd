extends TestCase
## Na machiny (#692, ADR 0087): konnica po obu stronach poluje na machiny wroga (BattleConfig.HUNT_TARGETS: artyleria,
## Taran, Kot, Wóz bojowy, bez Wieży oblężniczej), a bez machin bije najbliższego wroga, do którego dojedzie. Bije
## tylko jednostki. Atakujący bez celu walczy jak Szturm frontalny, obrońca wraca na kratkę. Manewr z A64 Łowcy
## machin, zadanie z O30 Wycieczki na machiny, oba od epoki II i tylko dla konnicy. Serwer zna manewr, A64 i O30
## (migracja `*_cavalry_hunt.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const M := AttackPlan.Manoeuvre
const T := DefensePlan.Task
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261206120000_cavalry_hunt.sql"
const PGTAP := "res://supabase/tests/database/cavalry_hunt_test.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _battle(attackers: Array, defenders: Array, orders: Array[DefensePlan.Order] = [], seed_value: int = 692) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value, orders)


func _squad(b: Battle, side: int, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _put_squad(b: Battle, side: int, squad: int, c: Vector2i) -> void:
	var i := 0
	for f in _squad(b, side, squad):
		_put(f, c + Vector2i(i % 3, i / 3))
		i += 1


func _hunt_plan() -> AttackPlan:
	var plan := AttackPlan.new()
	plan.add(1, M.HUNT)
	return plan


func _hunt_order(post: Vector2i) -> DefensePlan.Order:
	var o := DefensePlan.Order.new()
	o.task = T.HUNT
	o.post = post
	return o


## Id wrogów, w których celuje oddział `squad` strony `side` po `ticks` krokach.
func _targets(b: Battle, side: int, squad: int) -> Array[int]:
	var out: Array[int] = []
	for f in _squad(b, side, squad):
		if f.alive() and not out.has(f.target):
			out.append(f.target)
	return out


func _ids(b: Battle, side: int, squad: int) -> Array[int]:
	var out: Array[int] = []
	for f in _squad(b, side, squad):
		out.append(f.id)
	return out


# --- Dane -----------------------------------------------------------------------------------------------

func test_attack_manoeuvre_data() -> bool:
	assert_eq(AttackPlan.MANOEUVRE_NAMES.size(), M.size(), "nazwa dla każdego manewru")
	assert_eq(M.HUNT, M.size() - 1, "Na machiny na końcu listy (zapis trzyma numer)")
	assert_eq(AttackPlan.MANOEUVRE_NAMES[M.HUNT], "Na machiny", "nazwa")
	assert_eq(AttackPlan.MANOEUVRE_AGE[M.HUNT], 1, "od epoki II")
	assert_eq(AttackPlan.MANOEUVRE_TECH[M.HUNT], "A64", "z A64")
	assert_eq(AttackPlan.MANOEUVRE_DESC.size(), M.size(), "opis")
	assert_eq(AttackPlan.UNIT_HINTS.size(), M.size(), "podpowiedź")
	assert_true(AttackPlan.unit_can(M.HUNT, U.RIDER), "Jeździec")
	assert_true(AttackPlan.unit_can(M.HUNT, U.LANCER), "Kopijnik")
	assert_true(not AttackPlan.unit_can(M.HUNT, U.AXE_WARRIOR), "piechota nie")
	assert_true(not AttackPlan.unit_can(M.HUNT, U.ARCHER), "strzelcy nie")
	assert_true(not AttackPlan.unit_can(M.HUNT, U.RAM), "machiny nie")
	assert_eq(AttackPlan.missing(M.HUNT, U.AXE_WARRIOR, 1), "tylko konnica", "powód dla piechoty")
	assert_eq(AttackPlan.missing(M.HUNT, U.RIDER, 0, Research.new()), "epoka II, A64 Łowcy machin", "epoka i badanie")
	assert_eq(AttackPlan.missing(M.HUNT, U.RIDER, 1, _research(["A64"])), "", "dostępny")
	return true


func test_attack_plan_problem() -> bool:
	var units: Array[int] = [U.RIDER]
	var plan := _hunt_plan()
	assert_true(not plan.problem(1, 0, _research(["A64"]), units).is_empty(), "epoka I: za wcześnie")
	assert_true(not plan.problem(1, 1, Research.new(), units).is_empty(), "bez A64")
	assert_eq(plan.problem(1, 1, _research(["A64"]), units), "", "epoka II z A64")
	var infantry: Array[int] = [U.AXE_WARRIOR]
	assert_true(not plan.problem(1, 1, _research(["A64"]), infantry).is_empty(), "piechota nie")
	return true


func test_defense_task_data() -> bool:
	assert_eq(DefensePlan.TASK_NAMES.size(), T.size(), "nazwa dla każdego zadania")
	assert_eq(T.HUNT, T.size() - 1, "Na machiny na końcu (zapis trzyma numer)")
	assert_eq(DefensePlan.TASK_NAMES[T.HUNT], "Na machiny", "nazwa")
	assert_eq(DefensePlan.TASK_AGE[T.HUNT], 1, "od epoki II")
	assert_eq(DefensePlan.TASK_TECH[T.HUNT], "O30", "z O30")
	assert_eq(DefensePlan.TASK_DESC.size(), T.size(), "opis")
	assert_true(DefensePlan.class_tasks(C.FAST).has(T.HUNT), "konnica")
	for cls in [C.LIGHT, C.HEAVY, C.RANGED, C.SPECIAL]:
		assert_true(not DefensePlan.class_tasks(cls).has(T.HUNT), "tylko konnica, nie klasa %d" % cls)
	assert_true(not DefensePlan.task_allowed(T.HUNT, C.FAST, 1, false, Research.new()), "bez O30")
	assert_true(not DefensePlan.task_allowed(T.HUNT, C.FAST, 0, false, _research(["O30"])), "epoka I")
	assert_true(DefensePlan.task_allowed(T.HUNT, C.FAST, 1, false, _research(["O30"])), "epoka II z O30")
	assert_eq(DefensePlan.task_missing(T.HUNT, 0, false, Research.new()), "epoka II, O30 Wycieczki na machiny",
			"czego brakuje")
	assert_eq(DefensePanel.place_hint(T.HUNT, C.FAST), "Na machiny: dotknij trawy", "co dotknąć")
	return true


func test_techs() -> bool:
	for code in ["A64", "O30"]:
		assert_true(TechTree.has(code), "%s w drzewku" % code)
		assert_eq(TechTree.age(code), 1, "%s w epoce II" % code)
	assert_eq(TechTree.tech_name("A64"), "Łowcy machin", "nazwa A64")
	assert_eq(TechTree.tech_name("O30"), "Wycieczki na machiny", "nazwa O30")
	assert_eq(TechTree.requires("A64"), ["A7"] as Array[String], "A64 wymaga A7")
	assert_eq(TechTree.requires("O30"), ["O1"] as Array[String], "O30 wymaga O1")
	return true


func test_targets_list() -> bool:
	assert_true(not BattleConfig.HUNT_TARGETS.has(U.SIEGE_TOWER), "Wieża oblężnicza nie jest celem")
	for unit in [U.BALLISTA, U.PERRIER, U.MANGONEL, U.TREBUCHET, U.FIELD_GUN, U.CULVERIN, U.BOMBARD, U.RAM, U.MANTLET,
			U.WAR_WAGON]:
		assert_true(BattleConfig.HUNT_TARGETS.has(unit), "machina %d" % unit)
	return true


# --- Bitwa: atak ----------------------------------------------------------------------------------------

func test_attacker_rides_past_infantry_to_machine() -> bool:
	var b := _battle([[U.RIDER, 3]], [[U.AXE_WARRIOR, 3], [U.BALLISTA, 1]])
	b.set_plan(_hunt_plan())
	# piechota obrońcy bliżej konnicy niż Balista
	_put_squad(b, SIDE.ATTACKER, 1, Vector2i(30, 50))
	_put_squad(b, SIDE.DEFENDER, 1, Vector2i(30, 46))
	_put_squad(b, SIDE.DEFENDER, 2, Vector2i(22, 40))
	b.step()
	assert_eq(_targets(b, SIDE.ATTACKER, 1), _ids(b, SIDE.DEFENDER, 2), "cel to Balista, nie bliższa piechota")
	return true


func test_attacker_without_machines_hits_nearest_defender() -> bool:
	var b := _battle([[U.RIDER, 3]], [[U.AXE_WARRIOR, 3], [U.ARCHER, 3]])
	b.set_plan(_hunt_plan())
	_put_squad(b, SIDE.ATTACKER, 1, Vector2i(30, 50))
	_put_squad(b, SIDE.DEFENDER, 1, Vector2i(22, 38))
	_put_squad(b, SIDE.DEFENDER, 2, Vector2i(30, 45))
	b.step()
	var targets := _targets(b, SIDE.ATTACKER, 1)
	assert_eq(targets.size(), 1, "jeden cel dla oddziału")
	assert_true(_ids(b, SIDE.DEFENDER, 2).has(targets[0]), "najbliższy obrońca (strzelcy)")
	return true


func test_siege_tower_is_not_prey() -> bool:
	var b := _battle([[U.SIEGE_TOWER, 1], [U.AXE_WARRIOR, 3]], [[U.RIDER, 3]],
			[_hunt_order(Vector2i(30, 44))] as Array[DefensePlan.Order])
	_put_squad(b, SIDE.DEFENDER, 1, Vector2i(30, 44))
	_put_squad(b, SIDE.ATTACKER, 1, Vector2i(30, 47))
	_put_squad(b, SIDE.ATTACKER, 2, Vector2i(20, 52))
	b.step()
	var targets := _targets(b, SIDE.DEFENDER, 1)
	assert_eq(targets.size(), 1, "jeden cel")
	assert_true(_ids(b, SIDE.ATTACKER, 2).has(targets[0]), "piechota, nie bliższa Wieża oblężnicza")
	return true


func test_attacker_never_strikes_buildings_while_hunting() -> bool:
	var b := _battle([[U.RIDER, 3]], [[U.AXE_WARRIOR, 3]])
	b.set_plan(_hunt_plan())
	var hp := {}
	for id: int in b.structures:
		hp[id] = b.structures[id].hp
	_put_squad(b, SIDE.DEFENDER, 1, Vector2i(10, 55))
	for i in 200:
		b.step()
	for id: int in b.structures:
		assert_eq(b.structures[id].hp, int(hp[id]), "budynek %d nietknięty w czasie polowania" % id)
	return true


func test_attacker_without_any_prey_assaults() -> bool:
	var b := _battle([[U.RIDER, 3]], [])
	b.set_plan(_hunt_plan())
	var keep := b.structures[b.objective]
	var before := _squad(b, SIDE.ATTACKER, 1)[0].cell().distance_squared_to(keep.rect.get_center())
	for i in 60:
		b.step()
	var after := _squad(b, SIDE.ATTACKER, 1)[0].cell().distance_squared_to(keep.rect.get_center())
	assert_true(after < before, "bez wrogów jedzie na donżon jak Szturm frontalny")
	return true


# --- Bitwa: obrona --------------------------------------------------------------------------------------

func test_defender_hunts_attacker_machine() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 3], [U.PERRIER, 1]], [[U.RIDER, 3]],
			[_hunt_order(Vector2i(30, 44))] as Array[DefensePlan.Order])
	_put_squad(b, SIDE.DEFENDER, 1, Vector2i(30, 44))
	_put_squad(b, SIDE.ATTACKER, 1, Vector2i(30, 47))
	_put_squad(b, SIDE.ATTACKER, 2, Vector2i(18, 54))
	b.step()
	assert_eq(_targets(b, SIDE.DEFENDER, 1), _ids(b, SIDE.ATTACKER, 2), "cel to Perriera")
	return true


func test_defender_without_enemies_returns_to_post() -> bool:
	var post := Vector2i(30, 44)
	# piechota jedzie w Wieży oblężniczej: bitwa trwa, a celu do polowania nie ma (ani Wieża, ani jadący)
	var b := _battle([[U.SIEGE_TOWER, 1], [U.AXE_WARRIOR, 1]], [[U.RIDER, 3]],
			[_hunt_order(post)] as Array[DefensePlan.Order])
	_squad(b, SIDE.ATTACKER, 2)[0].aboard = _squad(b, SIDE.ATTACKER, 1)[0].id
	for f in _squad(b, SIDE.DEFENDER, 1):
		_put(f, post + Vector2i(6, 0))
	for i in 120:
		b.step()
	assert_eq(b.winner, Battle.Winner.NONE, "bitwa trwa")
	var f := _squad(b, SIDE.DEFENDER, 1)[0]
	assert_eq(f.target, 0, "bez celu")
	assert_true(f.cell().distance_squared_to(post) <= 4, "wrócił na kratkę")
	return true


func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	for run in 2:
		var b := _battle([[U.RIDER, 4], [U.PERRIER, 1], [U.AXE_WARRIOR, 5]], [[U.LANCER, 4], [U.BALLISTA, 1]],
				[_hunt_order(Vector2i(30, 44))] as Array[DefensePlan.Order], 4242)
		b.set_plan(_hunt_plan())
		b.run(600)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ten sam przebieg")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

func test_server_migration_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var last := AttackPlan.MANOEUVRE_NAMES.size() - 1
	assert_eq(last, M.HUNT, "Na machiny to ostatni manewr")
	assert_true(sql.contains("private.json_int(e -> 'manoeuvre', 0, %d) is not null" % last), "zakres w check_plan")
	assert_true(sql.contains("m := private.json_int(e -> 'manoeuvre', 0, %d);" % last), "zakres w plan_techs_problem")
	assert_true(sql.contains("MANOEUVRE_AGE = %s" % str(AttackPlan.MANOEUVRE_AGE)), "epoki w komentarzu")
	assert_true(sql.contains("(array%s)[m + 1] > coalesce(p_age, 0)" % str(AttackPlan.MANOEUVRE_AGE)), "epoki w funkcji")
	assert_true(sql.contains("MANOEUVRE_TECH = %s" % JSON.stringify(AttackPlan.MANOEUVRE_TECH).replace(",", ", ")),
			"technologie w komentarzu")
	assert_true(sql.contains("v_tech := (array%s)[m + 1]" % str(AttackPlan.MANOEUVRE_TECH).replace("\"", "'")),
			"technologie w funkcji")
	assert_true(sql.contains("HUNT_MANOEUVRE = %d" % M.HUNT) and sql.contains("m = %d and" % M.HUNT),
			"tylko konnica w plan_techs_problem")
	assert_true(sql.contains("private.unit_class(v_unit::integer) <> %d" % C.FAST), "klasa konnicy")
	for key in AttackPlan.ORDER_KEYS:
		assert_true(sql.contains("'%s'" % key), "klucz %s" % key)
	assert_true(FileAccess.file_exists(PGTAP), "test pgTAP")
	return true
