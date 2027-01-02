extends TestCase
## Priorytety celów atakującego (#756, ADR 0094): piechota i strzelcy burzą basztę, która ich ostrzeliwuje,
## zanim pójdą dalej na donżon. Kolejność: wróg w zasięgu ciosu → baszta, w której zasięgu stoją → wróg
## w polu widzenia → Gospodarka i Wytwórcy w polu widzenia, póki nie widać donżonu i nie minęło KEEP_FIRST_S
## (ADR 0185, ADR 0197) → marsz na donżon (umocnienie na ścieżce burzą jak dotąd).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const SPAWN := Vector2i(32, 60)


## Dwór (cel) i jedna wieża na prawo od niego: [siatka, id celu, id wieży].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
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


# --- Gospodarka i Wytwórcy w polu widzenia (#1195) ---------------------------------------------------------------

## Dwór (cel) i Chata rębacza na południe od niego, od strony wejścia: [siatka, id celu, id chaty]. `gap`: od ilu
## kratek pod Dworem szukać miejsca; domyślnie tak daleko, że spod chaty celu nie widać.
func _economy_castle(kind: int = K.LUMBER_HUT, gap: int = 12) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var r: Rect2i = grid.buildings[objective]
	var hut := 0
	for dy in range(gap, gap + 11):
		hut = grid.place_kind(Vector2i(r.position.x, r.end.y - 1 + dy), kind, 3)
		if hut != 0:
			break
	assert_true(hut != 0, "budynek %d stoi" % kind)
	return [grid, objective, hut]


## Kratka `cells` kratek pod dolną krawędzią budynku `id`.
func _under(b: Battle, id: int, cells: int) -> Vector2i:
	var r: Rect2i = b.structures[id].rect
	return Vector2i(r.position.x, r.end.y - 1 + cells)


func test_infantry_targets_economy_in_sight() -> bool:
	var c := _economy_castle()
	assert_true(c[2] != 0, "chata stoi")
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	var sight := maxi(1, b.range_of(f)) + BattleConfig.AGGRO_EXTRA
	_put(f, _under(b, c[2], sight))
	var t := b.economy_target(f)
	assert_true(t != null and t.id == c[2], "chata w polu widzenia jest celem")
	return true


func test_economy_out_of_sight_is_ignored() -> bool:
	var c := _economy_castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	var sight := maxi(1, b.range_of(f)) + BattleConfig.AGGRO_EXTRA
	_put(f, _under(b, c[2], sight + 2))
	assert_true(b.economy_target(f) == null, "chata poza polem widzenia nie jest celem")
	return true


func test_producer_is_economy_target() -> bool:
	var c := _economy_castle(K.TANNERY)
	assert_true(c[2] != 0, "garbarnia stoi")
	var b := Battle.create(c[0], c[1], {U.ARCHER: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	_put(f, _under(b, c[2], 2))
	var t := b.economy_target(f)
	assert_true(t != null and t.id == c[2], "wytwórca (Garbarnia) jest celem")
	return true


## Dwór, umocnienia i baszty nie są celem z tej zasady.
func test_manor_and_defenses_are_not_economy_targets() -> bool:
	var c := _castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	_put(f, _below(b, c[2], 1))
	assert_true(b.economy_target(f) == null, "Dwór i baszta nie są celem Gospodarki")
	return true


func test_rider_special_machine_and_defender_ignore_economy() -> bool:
	var c := _economy_castle()
	var b := Battle.create(c[0], c[1], {U.RIDER: 1, U.FIRE_RAISER: 1, U.DIGGER: 1, U.PERRIER: 1}, {U.ARCHER: 1},
			SPAWN, 1)
	for f in b.fighters:
		_put(f, _under(b, c[2], 1))
		assert_true(b.economy_target(f) == null, "bez celu Gospodarki: jednostka %d strony %d" % [f.unit, f.side])
	return true


func test_economy_target_sticks_until_destroyed() -> bool:
	var c := _economy_castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	_put(f, _under(b, c[2], 2))
	b.economy_target(f)
	_put(f, _under(b, c[2], 20))
	var held := b.economy_target(f)
	assert_true(held != null and held.id == c[2], "cel trzyma się także poza polem widzenia")
	b.structures[c[2]].hp = 0
	assert_true(b.economy_target(f) == null, "zburzona chata przestaje być celem")
	assert_eq(f.economy, 0, "cel wyczyszczony")
	return true


## Bez rozkazu: piechota, która mija chatę, najpierw ją burzy, a dopiero potem cel bitwy.
func test_infantry_destroys_economy_before_objective() -> bool:
	var c := _economy_castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 10}, {}, SPAWN, 3)
	var hut: Battle.Structure = b.structures[c[2]]
	var objective: Battle.Structure = b.structures[c[1]]
	var hut_fell := -1
	var objective_fell := -1
	while b.winner == Battle.Winner.NONE:
		b.step()
		if hut_fell < 0 and hut.hp <= 0:
			hut_fell = b.tick
		if objective_fell < 0 and objective.hp <= 0:
			objective_fell = b.tick
	assert_true(hut_fell > 0, "chata padła")
	assert_true(objective_fell < 0 or hut_fell < objective_fell,
			"chata padła przed celem (%d, %d)" % [hut_fell, objective_fell])
	return true


## Wróg w polu widzenia ma pierwszeństwo przed chatą.
func test_enemy_in_sight_before_economy() -> bool:
	var c := _economy_castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {U.SHIELDBEARER: 1}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	var d := _first(b, Battle.Side.DEFENDER)
	_put(f, _under(b, c[2], 2))
	_put(d, _under(b, c[2], 5))
	b.step()
	assert_eq(f.target, d.id, "atakujący goni wroga, a nie burzy chaty")
	return true


## Szturm frontalny bez wskazanego budynku bierze chatę; ze wskazanym budynkiem i w Ostrzale zostaje przy planie.
func test_orders_and_economy_target() -> bool:
	var c := _economy_castle()
	var grid: BuildGrid = c[0]
	for row: Array in [[M.FRONTAL, false, true], [M.FLANK, false, true], [M.FRONTAL, true, false], [M.RANGED, false, false]]:
		var p := AttackPlan.new()
		var explicit: bool = row[1]
		p.add(1, row[0] as int, grid.buildings[c[1]].position if explicit else AttackPlan.NO_TARGET)
		var b := Battle.create(grid, c[1], {U.ARCHER: 1}, {}, SPAWN, 1)
		b.set_plan(p)
		var f := _first(b, Battle.Side.ATTACKER)
		f.wp = 99  # po obejściu Oskrzydlenia
		_put(f, _under(b, c[2], 2))
		b.step()
		assert_eq(f.economy != 0, row[2] as bool, "manewr %d, wskazany cel: %s" % [row[0], explicit])
	return true


## Donżon w polu widzenia ma pierwszeństwo przed chatą (ADR 0197), także gdy jednostka już ją burzy.
func test_objective_in_sight_before_economy() -> bool:
	var c := _economy_castle(K.LUMBER_HUT, 1)
	for unit: int in [U.AXE_WARRIOR, U.ARCHER]:
		var b := Battle.create(c[0], c[1], {unit: 1}, {}, SPAWN, 1)
		var f := _first(b, Battle.Side.ATTACKER)
		_put(f, _under(b, c[1], 1))
		f.economy = c[2]
		assert_true(b.economy_target(f) == null, "jednostka %d przy donżonie nie bierze chaty" % unit)
		assert_eq(f.economy, 0, "wcześniejszy cel porzucony")
		# obejście muru może ją odsunąć od donżonu: nie wraca wtedy do chat
		_put(f, _under(b, c[1], 12))
		f.economy = c[2]
		assert_true(b.economy_target(f) == null, "kto raz zobaczył donżon, nie wraca do chat")
	return true


## Donżon zauważony w pościgu za wrogiem też się liczy (review #1278): po walce jednostka nie wraca do chat.
func test_objective_seen_while_chasing() -> bool:
	var c := _economy_castle(K.LUMBER_HUT, 1)
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {U.SHIELDBEARER: 1}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	var d := _first(b, Battle.Side.DEFENDER)
	_put(f, _under(b, c[1], 1))
	_put(d, _under(b, c[1], 5))
	b.step()
	assert_eq(f.target, d.id, "atakujący goni wroga")
	assert_true(f.saw_objective, "w pościgu zapamiętał donżon")
	return true


## Od KEEP_FIRST_S sekund bitwy nikt nie bierze Gospodarki, a trzymany cel przepada (ADR 0197).
func test_economy_ends_at_time_limit() -> bool:
	var c := _economy_castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	_put(f, _under(b, c[2], 1))
	b.tick = BattleConfig.KEEP_FIRST_S * BattleConfig.TICK_HZ - 1
	assert_true(b.economy_target(f) != null, "tuż przed limitem chata jest celem")
	b.tick += 1
	assert_true(b.economy_target(f) == null, "od limitu chata nie jest celem")
	assert_eq(f.economy, 0, "trzymany cel porzucony")
	return true


## Gęsta zabudowa przed donżonem nie wyczerpuje limitu czasu bitwy bez obrońców (ADR 0197).
func test_dense_economy_does_not_run_out_the_clock() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 10)
	var r: Rect2i = grid.buildings[objective]
	var huts := 0
	for dy in range(2, 26):
		for dx in range(-12, 13, 3):
			if huts < 30 and grid.place_kind(Vector2i(r.position.x + dx, r.end.y - 1 + dy), K.LUMBER_HUT, 10) != 0:
				huts += 1
	assert_eq(huts, 30, "30 chat stoi")
	var b := Battle.create(grid, objective, {U.AXE_WARRIOR: 10}, {}, SPAWN, 3)
	b.run()
	assert_eq(b.winner, Battle.Winner.ATTACKER, "atakujący zdążył na donżon (powód końca %d)" % b.end_reason)
	return true


func test_same_seed_same_result_with_economy() -> bool:
	var c := _economy_castle()
	var a := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 6, U.ARCHER: 3}, {U.SHIELDBEARER: 2}, SPAWN, 7)
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 6, U.ARCHER: 3}, {U.SHIELDBEARER: 2}, SPAWN, 7)
	a.run()
	b.run()
	assert_eq(a.checksum(), b.checksum(), "ten sam seed, ten sam przebieg")
	assert_eq(a.tick, b.tick, "ta sama długość bitwy")
	return true


# --- Donżon pierwszy od KEEP_FIRST_S (ADR 0257) --------------------------------------------------------------------

## Od KEEP_FIRST_S nikt nie bierze baszty, a trzymana przepada, także u jednostki, która stoi w jej zasięgu.
func test_tower_ends_at_time_limit() -> bool:
	var c := _castle()
	var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 1}, {}, SPAWN, 1)
	var f := _first(b, Battle.Side.ATTACKER)
	_put(f, _below(b, c[2], 3))
	b.tick = BattleConfig.KEEP_FIRST_S * BattleConfig.TICK_HZ - 1
	assert_true(b.tower_target(f) != null, "tuż przed limitem baszta jest celem")
	b.tick += 1
	assert_true(b.tower_target(f) == null, "od limitu baszta nie jest celem")
	assert_eq(f.tower, 0, "trzymana baszta porzucona")
	return true


## Od KEEP_FIRST_S piechota i strzelcy nie gonią wroga, którego tylko widzą, bez rozkazu i w Szturmie na donżon.
## Oddział ze wskazanym budynkiem i Harcownik, który nie bije budynków, gonią dalej.
func test_chase_ends_at_time_limit() -> bool:
	var c := _economy_castle()
	var grid: BuildGrid = c[0]
	var hut_cell := grid.buildings[c[2]].position
	# [jednostka, ma rozkaz, cel rozkazu, czy po limicie dalej goni]
	for row: Array in [[U.AXE_WARRIOR, false, AttackPlan.NO_TARGET, false], [U.ARCHER, false, AttackPlan.NO_TARGET, false],
			[U.AXE_WARRIOR, true, AttackPlan.NO_TARGET, false], [U.AXE_WARRIOR, true, hut_cell, true],
			[U.HARCOWNIK, false, AttackPlan.NO_TARGET, true]]:
		for late: bool in [false, true]:
			var b := Battle.create(grid, c[1], {row[0]: 1}, {U.SHIELDBEARER: 1}, SPAWN, 1)
			if row[1]:
				var p := AttackPlan.new()
				p.add(1, M.FRONTAL, row[2] as Vector2i)
				b.set_plan(p)
			var f := _first(b, Battle.Side.ATTACKER)
			var d := _first(b, Battle.Side.DEFENDER)
			_put(f, _under(b, c[2], 2))
			_put(d, _under(b, c[2], 2 + maxi(1, b.range_of(f)) + 2))
			b.tick = BattleConfig.KEEP_FIRST_S * BattleConfig.TICK_HZ if late else 0
			b.step()
			assert_eq(f.target == d.id, not late or row[3] as bool, "pościg: %s, po limicie: %s" % [row, late])
	return true


## Konnica, jednostki specjalne i machiny po KEEP_FIRST_S zachowują się tak samo jak przed limitem.
func test_rider_special_and_machine_ignore_time_limit() -> bool:
	var c := _economy_castle()
	for unit: int in [U.RIDER, U.FIRE_RAISER, U.DIGGER, U.PERRIER]:
		var course: Array = []
		for start: int in [0, BattleConfig.KEEP_FIRST_S * BattleConfig.TICK_HZ]:
			var b := Battle.create(c[0], c[1], {unit: 1}, {U.SHIELDBEARER: 1}, SPAWN, 1)
			var f := _first(b, Battle.Side.ATTACKER)
			var d := _first(b, Battle.Side.DEFENDER)
			_put(f, _under(b, c[2], 2))
			_put(d, _under(b, c[2], 5))
			b.tick = start
			var steps: Array = []
			for i in BattleConfig.TICK_HZ:
				b.step()
				steps.append([f.target, f.x, f.y])
			course.append(steps)
		assert_eq(course[0], course[1], "jednostka %d: ten sam cel i ruch po limicie" % unit)
	return true


## Po limicie jednostka dalej bije wroga, którego ma w zasięgu: piechur ciosem, łucznik strzałem z miejsca.
func test_enemy_in_reach_is_struck_after_limit() -> bool:
	var c := _economy_castle()
	for unit: int in [U.AXE_WARRIOR, U.ARCHER]:
		var b := Battle.create(c[0], c[1], {unit: 1}, {U.SHIELDBEARER: 1}, SPAWN, 1)
		var f := _first(b, Battle.Side.ATTACKER)
		var d := _first(b, Battle.Side.DEFENDER)
		var at := _under(b, c[2], 2)
		_put(f, at)
		_put(d, at + Vector2i(0, maxi(1, b.range_of(f) - 1)))
		b.tick = BattleConfig.KEEP_FIRST_S * BattleConfig.TICK_HZ
		b.step()
		assert_eq(f.target, d.id, "jednostka %d bije wroga w zasięgu" % unit)
		assert_eq(f.cell(), at, "jednostka %d nie rusza z miejsca" % unit)
	return true
