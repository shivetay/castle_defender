extends TestCase
## Priorytety celów atakującego (#756, ADR 0094): piechota i strzelcy burzą basztę, która ich ostrzeliwuje,
## zanim pójdą dalej na donżon. Kolejność: wróg w zasięgu ciosu → baszta, w której zasięgu stoją → wróg
## w polu widzenia → marsz na donżon (umocnienie na ścieżce burzą jak dotąd).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const SPAWN := Vector2i(32, 60)


## Dwór (cel) i jedna wieża na prawo od niego: [siatka, id celu, id wieży].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var c := grid.buildings[objective].position
	var tower := 0
	for dx in range(3, 12):
		tower = grid.place_kind(c + Vector2i(dx, 0), K.TOWER, 3)
		if tower == 0:
			tower = grid.place_kind(c + Vector2i(dx, 2), K.TOWER, 3)
		if tower != 0:
			break
	return [grid, objective, tower]


## Stawia jednostkę na środku kratki `c`.
func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


## Kratka `cells` kratek pod środkiem wieży (w jej zasięgu, gdy cells ≤ TOWER_RANGE).
func _below(b: Battle, tower: int, cells: int) -> Vector2i:
	var r: Rect2i = b.structures[tower].rect
	return Vector2i(r.position.x, r.end.y - 1 + cells)


func test_infantry_in_tower_range_targets_tower() -> bool:
	var c := _castle()
	assert_true(c[2] != 0, "wieża stoi")
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	_put(f, _below(b, c[2], 3))
	var t := b.tower_target(f)
	assert_true(t != null and t.id == c[2], "piechur w zasięgu wieży bierze ją na cel")
	return true


func test_out_of_range_rider_and_defender_ignore_tower() -> bool:
	var c := _castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1, U.RIDER: 1}, {U.ARCHER: 1}, SPAWN, 1)
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.unit == U.AXE_WARRIOR:
			_put(f, _below(b, c[2], BattleConfig.TOWER_RANGE + 3))
			assert_true(b.tower_target(f) == null, "poza zasięgiem wieży: bez celu")
		else:
			_put(f, _below(b, c[2], 2))
			assert_true(b.tower_target(f) == null, "konnica i obrońca nie biorą wieży na cel (%d)" % f.unit)
	return true


func test_tower_target_sticks_until_destroyed() -> bool:
	var c := _castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	_put(f, _below(b, c[2], 3))
	b.tower_target(f)
	_put(f, _below(b, c[2], BattleConfig.TOWER_RANGE + 5))
	var held := b.tower_target(f)
	assert_true(held != null and held.id == c[2], "cel trzyma się także po wyjściu z zasięgu")
	b.structures[c[2]].hp = 0
	assert_true(b.tower_target(f) == null, "zburzona wieża przestaje być celem")
	assert_eq(f.tower, 0, "cel wyczyszczony")
	return true


func test_archer_shoots_tower_from_range() -> bool:
	var c := _castle()
	var b := Battle.create(c[0], c[1], {U.ARCHER: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	var at := _below(b, c[2], 4)
	_put(f, at)
	var tower: Battle.Structure = b.structures[c[2]]
	for i in BattleConfig.TICK_HZ * 3:
		b.step()
	assert_true(tower.hp < tower.max_hp, "łucznik ostrzeliwuje wieżę")
	assert_eq(f.cell(), at, "strzela z miejsca, bez podchodzenia")
	return true


## Bez rozkazu: piechota pod ostrzałem najpierw burzy wieżę, a dopiero potem cel bitwy.
func test_infantry_destroys_tower_before_objective() -> bool:
	var c := _castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 10}, {}, SPAWN, 3)
	var tower: Battle.Structure = b.structures[c[2]]
	var objective: Battle.Structure = b.structures[c[1]]
	var tower_fell := -1
	var objective_fell := -1
	while b.winner == Battle.Winner.NONE:
		b.step()
		if tower_fell < 0 and tower.hp <= 0:
			tower_fell = b.tick
		if objective_fell < 0 and objective.hp <= 0:
			objective_fell = b.tick
	assert_true(tower_fell > 0, "wieża padła")
	assert_true(objective_fell < 0 or tower_fell < objective_fell,
			"wieża padła przed celem (%d, %d)" % [tower_fell, objective_fell])
	return true


## Szturm frontalny bez wskazanego budynku idzie na wieżę; ze wskazanym budynkiem zostaje przy planie.
func test_frontal_with_explicit_target_keeps_plan() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	for explicit: bool in [false, true]:
		var p := AttackPlan.new()
		p.add(1, M.FRONTAL, grid.buildings[c[1]].position if explicit else AttackPlan.NO_TARGET)
		var b := Battle.create(grid, c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
		b.set_plan(p)
		var f := _first(b, Battle.Side.ATTACKER)
		_put(f, _below(b, c[2], 3))
		b.step()
		assert_eq(f.tower != 0, not explicit, "wskazany cel: %s" % explicit)
	return true


## Ostrzał (i inne manewry z własnym celem) nie zmienia celu na wieżę.
func test_ranged_order_ignores_tower() -> bool:
	var c := _castle()
	var p := AttackPlan.new()
	p.add(1, M.RANGED)
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	b.set_plan(p)
	var f := _first(b, Battle.Side.ATTACKER)
	_put(f, _below(b, c[2], 3))
	b.step()
	assert_eq(f.tower, 0, "Ostrzał nie bierze wieży na cel")
	return true


func test_same_seed_same_result_with_tower() -> bool:
	var c := _castle()
	var a := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 6, U.ARCHER: 3}, {U.SHIELDBEARER: 2}, SPAWN, 7)
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 6, U.ARCHER: 3}, {U.SHIELDBEARER: 2}, SPAWN, 7)
	a.run()
	b.run()
	assert_eq(a.checksum(), b.checksum(), "ten sam seed, ten sam przebieg")
	assert_eq(a.tick, b.tick, "ta sama długość bitwy")
	return true
