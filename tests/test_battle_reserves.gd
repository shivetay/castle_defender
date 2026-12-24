extends TestCase
## Fale ataku i rezerwy ponad limit epoki (#691, ADR 0070): kolejka rezerw w symulacji bitwy, wejście po
## zwolnieniu miejsca, dziedziczenie rozkazów, brak strat rezerw, które nie weszły, i determinizm.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const SPAWN := Vector2i(32, 60)
const ENTRY_TICKS := BattleConfig.RESERVE_ENTRY_S * BattleConfig.TICK_HZ


func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return [grid, objective]


func _battle(army: Array, seed_value: int = 7) -> Battle:
	var c := _castle()
	return Battle.create_squads(c[0], c[1], army, [[U.SHIELDBEARER, 4], [U.ARCHER, 3]], SPAWN, seed_value)


## Sześć oddziałów po 5 jednostek (dwie fale po 3 przy limicie 3).
func _six() -> Array:
	return [[U.AXE_WARRIOR, 5], [U.ARCHER, 5], [U.RIDER, 5], [U.ARCHER, 5], [U.JAVELINEER, 5], [U.TRACKER, 5]]


## Numery oddziałów atakującego na polu (w liście `fighters`).
func _on_field(b: Battle) -> Array[int]:
	var out: Array[int] = []
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and not out.has(f.squad):
			out.append(f.squad)
	out.sort()
	return out


## Ile oddziałów atakującego naprawdę zajmuje pole: żywe i niezłamane.
func _active(b: Battle) -> int:
	var seen: Dictionary[int, bool] = {}
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.alive() and not b.routed(f):
			seen[f.squad] = true
	return seen.size()


func _kill_squad(b: Battle, squad: int) -> void:
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.squad == squad:
			f.hp = 0


func test_without_reserve_battle_is_unchanged() -> bool:
	var army := [[U.AXE_WARRIOR, 6], [U.ARCHER, 4], [U.RIDER, 3]]
	var old := _battle(army)
	old.run()
	var waves := _battle(army)
	assert_true(waves.set_waves(3, 3), "pełna 1. fala bez rezerwy jest poprawna")
	waves.run()
	assert_eq(waves.checksum(), old.checksum(), "ta sama suma kontrolna co bez fal")
	assert_eq(waves.winner, old.winner, "ten sam zwycięzca")
	assert_eq(waves.tick, old.tick, "ten sam czas bitwy")
	assert_eq(waves.survivors(Battle.Side.ATTACKER), old.survivors(Battle.Side.ATTACKER), "ci sami ocaleli")
	var big := _battle(army)
	assert_true(big.set_waves(3, 5), "limit epoki wyższy niż armia")
	big.run()
	assert_eq(big.checksum(), old.checksum(), "limit ponad armię też bez zmian")
	return true


func test_only_front_limit_starts_on_field() -> bool:
	var b := _battle(_six())
	assert_true(b.set_waves(3, 3), "3 + 3 przy limicie 3")
	assert_eq(_on_field(b), [1, 2, 3] as Array[int], "na starcie tylko 1. fala")
	var short := _battle(_six().slice(0, 5))
	var p := AttackPlan.new()
	p.add(1, M.FRONTAL)
	p.add(2, M.RANGED, Vector2i(30, 25))
	short.set_plan(p)
	assert_true(short.set_waves(2, 3), "1. fala krótsza niż limit")
	assert_eq(_on_field(short), [1, 2, 3] as Array[int], "rezerwa od razu zajmuje wolne miejsce")
	short.step()
	assert_eq(short.order_of(3).manoeuvre, M.FRONTAL, "Jeździec bez oddziału swojej klasy: manewr domyślny")
	return true


func test_reserve_enters_three_seconds_after_squad_dies() -> bool:
	var b := _battle(_six())
	b.set_waves(3, 3)
	b.step()
	_kill_squad(b, 1)
	b.step()
	var freed := b.tick
	assert_eq(b.winner, Battle.Winner.NONE, "bitwa trwa")
	while b.tick < freed + ENTRY_TICKS - 1:
		b.step()
	assert_true(not _on_field(b).has(4), "przed upływem czasu wejścia rezerwy nie ma")
	b.step()
	assert_true(_on_field(b).has(4), "po czasie wejścia wchodzi oddział 4")
	assert_true(not _on_field(b).has(5), "jedno miejsce, jeden oddział")
	for f in b.fighters:
		if f.squad == 4 and f.side == Battle.Side.ATTACKER:
			assert_true(maxi(absi(f.cell().x - SPAWN.x), absi(f.cell().y - SPAWN.y)) <= 3, "wejście przy starcie")
	return true


func test_routed_squad_frees_its_slot_once() -> bool:
	var b := _battle(_six())
	b.set_waves(3, 3)
	b.step()
	b.add_squad_morale(Battle.Side.ATTACKER, 2, -100)
	b.step()
	for i in ENTRY_TICKS:
		b.step()
	assert_true(_on_field(b).has(4), "po złamaniu oddziału 2 wchodzi oddział 4")
	_kill_squad(b, 2)
	for i in ENTRY_TICKS + 5:
		b.step()
	assert_true(not _on_field(b).has(5), "śmierć wycofanego oddziału nie zwalnia drugiego miejsca")
	return true


func test_never_more_than_limit_fighting() -> bool:
	var b := _battle([[U.PEASANT, 3], [U.PEASANT, 3], [U.PEASANT, 3], [U.AXE_WARRIOR, 5], [U.ARCHER, 5],
			[U.RIDER, 5]])
	b.set_waves(3, 3)
	var most := 0
	var entered := 0
	while b.winner == Battle.Winner.NONE:
		b.step()
		most = maxi(most, _active(b))
		entered = maxi(entered, _on_field(b).size())
	assert_true(most <= 3, "najwyżej limit epoki walczy naraz")
	assert_true(entered > 3, "rezerwy weszły do bitwy")
	return true


func test_battle_waits_for_queued_reserves() -> bool:
	var b := _battle(_six())
	b.set_waves(3, 3)
	b.step()
	for sq in [1, 2, 3]:
		_kill_squad(b, sq)
	b.step()
	assert_eq(b.winner, Battle.Winner.NONE, "nie koniec, gdy rezerwy czekają")
	for i in ENTRY_TICKS:
		b.step()
	assert_eq(b.winner, Battle.Winner.NONE, "rezerwy weszły i walczą")
	assert_eq(_on_field(b), [1, 2, 3, 4, 5, 6] as Array[int], "cała 2. fala na polu")
	return true


func test_unentered_reserves_have_no_losses() -> bool:
	var b := _battle(_six())
	b.set_waves(3, 3)
	b.run(BattleConfig.TICK_HZ * 5)
	var alive := b.survivors(Battle.Side.ATTACKER)
	assert_eq(alive.size(), 6, "ocaleli dla każdego oddziału armii")
	assert_eq(alive.slice(3), [5, 5, 5], "rezerwy bez strat")
	var gone := _battle(_six())
	gone.set_waves(3, 3)
	gone.run()
	var left := gone.survivors(Battle.Side.ATTACKER)
	for sq in range(4, 7):
		if not _on_field(gone).has(sq):
			assert_eq(left[sq - 1], 5, "oddział %d nie wszedł, więc nie stracił nikogo" % sq)
	return true


func test_unentered_reserves_carry_no_loot() -> bool:
	var army := [[U.AXE_WARRIOR, 5], [U.ARCHER, 5], [U.RIDER, 5], [U.WAGON, 2], [U.WAGON, 2]]
	var b := _battle(army)
	b.set_waves(3, 3)
	b.run(BattleConfig.TICK_HZ * 2)
	var alive := b.survivors(Battle.Side.ATTACKER)
	var carry := b.carriers(Battle.Side.ATTACKER)
	assert_eq(alive.slice(3), [2, 2], "rezerwy liczą się do ocalałych bez strat")
	assert_eq(carry.slice(0, 3), alive.slice(0, 3), "1. fala unosi łup jak dotąd")
	assert_eq(carry.slice(3), [0, 0], "rezerwa, która nie weszła, nie unosi łupu")
	assert_eq(b.fielded(army.size()), 3, "na polu były 3 oddziały")
	assert_eq(BattleResult.carry_capacity(army, carry), BattleResult.carry_capacity(army.slice(0, 3), alive.slice(0, 3)),
			"capacity łupu jak bez rezerw, gdy rezerwy nie weszły")
	_kill_squad(b, 1)
	for i in ENTRY_TICKS + 2:
		b.step()
	assert_eq(b.fielded(army.size()), 4, "Wóz z rezerwy wszedł")
	assert_eq(b.carriers(Battle.Side.ATTACKER)[3], 2, "rezerwa na polu unosi łup")
	var plain := _battle(army.slice(0, 3))
	plain.run(BattleConfig.TICK_HZ)
	assert_eq(plain.carriers(Battle.Side.ATTACKER), plain.survivors(Battle.Side.ATTACKER), "bez fal bez zmian")
	assert_eq(plain.fielded(3), 3, "bez fal cała armia na polu")
	return true


func test_reserve_inherits_order_by_unit_type() -> bool:
	var b := _battle(_six())
	var p := AttackPlan.new()
	p.add(1, M.FLANK, Vector2i(20, 20))
	var ranged := p.add(2, M.RANGED, Vector2i(30, 25))
	ranged.start = AttackPlan.Start.AFTER_SECONDS
	ranged.start_value = 20
	ranged.retreat_percent = 40
	p.add(3, M.FRONTAL)
	b.set_plan(p)
	b.set_waves(3, 3)
	b.step()
	_kill_squad(b, 1)
	for i in ENTRY_TICKS + 1:
		b.step()
	var o := b.order_of(4)
	assert_true(o != null, "rezerwa ma rozkaz")
	assert_eq(o.manoeuvre, M.RANGED, "łucznicy biorą rozkaz łuczników z 1. fali")
	assert_eq(o.target, Vector2i(30, 25), "z kratką celu")
	assert_eq(o.retreat_percent, 40, "z progiem odwrotu")
	assert_eq(o.start, AttackPlan.Start.NOW, "start od razu, bez opóźnienia z 1. fali")
	assert_eq(p.order_for(4), null, "plan zostaje bez rozkazów rezerw")
	return true


func test_reserve_inherits_by_class_or_default() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 5], [U.FIRE_RAISER, 5], [U.ARCHER, 5], [U.JAVELINEER, 5],
			[U.TRACKER, 5], [U.SHIELDBEARER, 5]])
	var p := AttackPlan.new()
	p.add(1, M.FLANK, Vector2i(20, 20))
	p.add(2, M.FIRE)
	p.add(3, M.RANGED)
	b.set_plan(p)
	b.set_waves(3, 3)
	b.step()
	for sq in [1, 2, 3]:
		_kill_squad(b, sq)
	for i in ENTRY_TICKS + 1:
		b.step()
	assert_eq(b.order_of(4).manoeuvre, M.FLANK, "Oszczepnik bierze rozkaz piechoty lekkiej")
	assert_eq(b.order_of(4).target, Vector2i(20, 20), "z kratką celu")
	assert_eq(b.order_of(5).manoeuvre, M.FRONTAL, "Tropiciel nie umie Podpalenia: manewr domyślny")
	assert_eq(b.order_of(6).manoeuvre, M.FRONTAL, "bez oddziału klasy ciężkiej: manewr domyślny")
	return true


func test_reserve_cover_needs_alive_escort() -> bool:
	var army := [[U.ARCHER, 5], [U.AXE_WARRIOR, 5], [U.RIDER, 5], [U.AXE_WARRIOR, 5], [U.AXE_WARRIOR, 5]]
	var p := AttackPlan.new()
	p.add(1, M.RANGED)
	p.add(2, M.COVER).escort = 1
	var b := _battle(army)
	b.set_plan(p)
	b.set_waves(3, 3)
	b.step()
	_kill_squad(b, 3)
	for i in ENTRY_TICKS + 1:
		b.step()
	assert_eq(b.order_of(4).manoeuvre, M.COVER, "Osłona po oddziale tego samego rodzaju")
	assert_eq(b.order_of(4).escort, 1, "osłania żywych łuczników")
	_kill_squad(b, 1)
	for i in ENTRY_TICKS + 1:
		b.step()
	assert_eq(b.order_of(5).escort, 0, "osłaniany padł: rezerwa idzie bez osłony")
	return true


func test_waves_cap_is_enforced() -> bool:
	var army := _six()
	army.append([U.PEASANT, 5])
	var b := _battle(army)
	assert_true(not b.set_waves(3, 3), "7 oddziałów przy limicie 3 to za dużo")
	b.step()
	for sq in [1, 2, 3]:
		_kill_squad(b, sq)
	for i in ENTRY_TICKS * 2:
		b.step()
	assert_true(not _on_field(b).has(7), "oddział ponad pułap nie wchodzi")
	assert_eq(b.survivors(Battle.Side.ATTACKER)[6], 5, "i nie ma strat")
	assert_true(not _battle(_six()).set_waves(4, 3), "1. fala ponad limit")
	assert_true(not _battle(_six()).set_waves(1, 3), "2. fala ponad limit")
	return true


## 3 i 4 fale (ADR 0172): wielkości fal mówią, do której fali należy oddział, a limit pola się nie zmienia.
func test_four_waves_with_sizes() -> bool:
	var army: Array = []
	for i in 7:
		army.append([U.PEASANT, 2])
	var b := _battle(army)
	var sizes: Array[int] = [2, 1, 3, 1]
	assert_true(b.set_waves(2, 3, sizes), "2 + 1 + 3 + 1 przy limicie 3")
	assert_eq(_on_field(b), [1, 2, 3] as Array[int], "naraz walczy limit epoki")
	assert_eq(range(1, 8).map(func(sq: int) -> int: return b.wave_of(sq)), [1, 1, 2, 3, 3, 3, 4], "fala każdego oddziału")
	b.step()
	for sq in [1, 2, 3]:
		_kill_squad(b, sq)
	for i in ENTRY_TICKS + 1:
		b.step()
	assert_eq(_on_field(b).filter(func(sq: int) -> bool: return sq > 3), [4, 5, 6], "wchodzi 3. fala")
	for sq in [4, 5, 6]:
		_kill_squad(b, sq)
	for i in ENTRY_TICKS + 1:
		b.step()
	assert_true(_on_field(b).has(7), "na końcu 4. fala")
	assert_true(not _battle(army).set_waves(2, 3), "bez wielkości najwyżej dwie fale")
	return true


func test_wave_sizes_are_checked() -> bool:
	assert_eq(AttackPlan.waves_from(2, 3, 7, [2.0, 1.0, 3.0, 1.0]), Vector2i(2, 3), "4 fale z JSON")
	assert_eq(AttackPlan.sizes_from([2.0, 1.0, 3.0]), [2, 1, 3] as Array[int], "wielkości z JSON")
	for bad: Variant in [[2, 3, 3], [2, 1, 3], [3, 1, 2, 1], [2, 4, 1], [2, 0, 3, 2], [2, 2, 1, 1, 1], [2, 5], [], "zły", [2, "1", 4]]:
		assert_eq(AttackPlan.waves_from(2, 3, 7, bad), Vector2i(-1, -1), "złe fale: %s" % [bad])
	assert_eq(AttackPlan.waves_from(null, null, 7, [2, 1, 3, 1]), Vector2i(-1, -1), "wielkości bez frontu")
	return true


func test_reserves_are_deterministic() -> bool:
	var a := _battle([[U.PEASANT, 3], [U.PEASANT, 3], [U.PEASANT, 3], [U.AXE_WARRIOR, 5], [U.ARCHER, 5],
			[U.RIDER, 5]], 99)
	a.set_waves(3, 3)
	a.run()
	var b := _battle([[U.PEASANT, 3], [U.PEASANT, 3], [U.PEASANT, 3], [U.AXE_WARRIOR, 5], [U.ARCHER, 5],
			[U.RIDER, 5]], 99)
	b.set_waves(3, 3)
	b.run()
	assert_eq(a.checksum(), b.checksum(), "ten sam seed, ta sama suma")
	assert_eq(a.survivors(Battle.Side.ATTACKER), b.survivors(Battle.Side.ATTACKER), "ci sami ocaleli")
	return true


func _wire(p: AttackPlan) -> Variant:
	return JSON.parse_string(JSON.stringify(p.to_server()))


func test_waves_from_server_fields() -> bool:
	assert_eq(AttackPlan.waves_from(null, null, 3), Vector2i.ZERO, "bez pól: atak bez fal (stary serwer)")
	assert_eq(AttackPlan.waves_from(3, 3, 6), Vector2i(3, 3), "3 + 3 przy limicie 3")
	assert_eq(AttackPlan.waves_from(2.0, 3.0, 5), Vector2i(2, 3), "liczby z JSON")
	assert_eq(AttackPlan.waves_from(3, 3, 3), Vector2i(3, 3), "bez rezerw też poprawne")
	assert_eq(AttackPlan.waves_from(4, 3, 6), Vector2i(-1, -1), "1. fala ponad limit")
	assert_eq(AttackPlan.waves_from(2, 3, 6), Vector2i(-1, -1), "2. fala ponad limit")
	assert_eq(AttackPlan.waves_from(3, 3, 7), Vector2i(-1, -1), "armia ponad pułap fal")
	assert_eq(AttackPlan.waves_from(4, 4, 3), Vector2i(-1, -1), "1. fala większa niż armia")
	assert_eq(AttackPlan.waves_from(3, null, 3), Vector2i(-1, -1), "brak limitu przy fali")
	assert_eq(AttackPlan.waves_from(0, 3, 3), Vector2i(-1, -1), "pusta 1. fala")
	assert_eq(AttackPlan.waves_from(3, 10, 3), Vector2i(-1, -1), "limit ponad epokę VI")
	assert_eq(AttackPlan.waves_from("3", 3, 3), Vector2i(-1, -1), "napis zamiast liczby")
	return true


## Wielkości i numery fal (ADR 0176): jedna, dwie i cztery fale.
func test_wave_list_numbers() -> bool:
	assert_eq(AttackPlan.wave_list(3, 0), [3] as Array[int], "bez fal jedna")
	assert_eq(AttackPlan.wave_list(3, 3), [3] as Array[int], "bez rezerw jedna")
	assert_eq(AttackPlan.wave_list(5, 2), [2, 3] as Array[int], "1. fala i reszta")
	var four := AttackPlan.wave_list(7, 2, [2, 1, 3, 1] as Array[int])
	assert_eq(range(0, 9).map(func(sq: int) -> int: return AttackPlan.wave_at(four, sq)), [0, 1, 1, 2, 3, 3, 3, 4, 0], "fale")
	assert_eq(AttackPlan.wave_span(four, 3), Vector2i(4, 6), "oddziały 3. fali")
	assert_eq(AttackPlan.local_number(four, 5), 2, "numer w fali")
	return true


## Osłona i start po oddziale tylko w tej samej fali, rozkaz dla każdej (ADR 0176, P5).
func test_plan_from_server_keeps_partners_in_wave() -> bool:
	var waves: Array[int] = [2, 2]
	var read := func(p: AttackPlan) -> AttackPlan: return AttackPlan.from_server(_wire(p), 4, null, null, waves)
	var p := AttackPlan.new()
	p.add(1, M.FRONTAL)
	p.add(3, M.FLANK, Vector2i(9, 9))
	assert_eq((read.call(p) as AttackPlan).to_dict(), p.to_dict(), "rozkaz 2. fali przechodzi")
	assert_true(AttackPlan.from_server(_wire(p), 2) == null, "rozkaz spoza armii")
	for c: Array in [[1, 2, true], [1, 3, false], [3, 4, true], [3, 1, false], [3, 5, false], [3, 0, false]]:
		var wait := AttackPlan.new()
		var o := wait.add(int(c[0]), M.FRONTAL)
		o.start = AttackPlan.Start.AFTER_SQUAD
		o.start_value = int(c[1])
		assert_eq(read.call(wait) != null, c[2], "oddział %d czeka na %d" % [c[0], c[1]])
		if int(c[1]) > 0:
			var cover := AttackPlan.new()
			cover.add(int(c[0]), M.COVER).escort = int(c[1])
			assert_eq(read.call(cover) != null, c[2], "oddział %d osłania %d" % [c[0], c[1]])
	return true


func test_plan_problem_by_wave() -> bool:
	var units: Array[int] = [U.AXE_WARRIOR, U.ARCHER, U.WAGON, U.AXE_WARRIOR]
	var waves: Array[int] = [2, 2]
	var p := AttackPlan.new()
	p.add(1, M.FRONTAL)
	assert_eq(p.problem(4, 0, null, units, waves), "", "rezerwa bez rozkazu jest poprawna, także Wóz")
	assert_true(not p.problem(4, 0, null, units).is_empty(), "Wóz w 1. fali potrzebuje trasy")
	p.add(3, M.CONVOY)
	assert_eq(p.problem(4, 0, null, units, waves), "Fala 2: Oddział 1: wyznacz trasę Wozu", "numer w fali")
	p.order_for(3).waypoints.append(Vector2i(5, 5))
	var o := p.add(4, M.FRONTAL)
	o.start = AttackPlan.Start.AFTER_SQUAD
	o.start_value = 3
	assert_eq(p.problem(4, 0, null, units, waves), "", "start po oddziale tej samej fali")
	o.start_value = 1
	assert_eq(p.problem(4, 0, null, units, waves), "Fala 2: Start: wskaż inny oddział", "start po 1. fali")
	assert_true(not p.problem(7, 0, null, [] as Array[int], [1, 6] as Array[int]).is_empty(), "fala ponad limit epoki")
	return true


## Własny rozkaz rezerwy (ADR 0176) wygrywa z dziedziczeniem, a sekundy startu liczą się od wejścia na pole.
func test_reserve_uses_own_order_and_clock() -> bool:
	var b := _battle(_six())
	var p := AttackPlan.new()
	p.add(2, M.RANGED, Vector2i(30, 25))
	var own := p.add(4, M.FRONTAL, Vector2i(20, 20))
	own.start = AttackPlan.Start.AFTER_SECONDS
	own.start_value = 10
	b.set_plan(p)
	b.set_waves(3, 3)
	for i in 12 * BattleConfig.TICK_HZ:
		b.step()
	_kill_squad(b, 1)
	while not _on_field(b).has(4):
		b.step()
	assert_eq(b.order_of(4), own, "własny rozkaz zamiast rozkazu łuczników")
	var key := b._squad_key(Battle.Side.ATTACKER, 4)
	for i in 10 * BattleConfig.TICK_HZ - 2:
		b.step()
	assert_true(not b._sq_started.has(key), "czeka 10 s od wejścia")
	for i in 3:
		b.step()
	assert_true(b._sq_started.has(key), "i rusza")
	return true


## Oskrzydlenie z własnego rozkazu 2. fali liczy obejście od obozu 2, a nie od pierwszego.
func test_reserve_route_starts_from_its_camp() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	for side in [2, 1, 3, 0]:
		var camp := AttackSide.second_cell(grid.terrain, side, SPAWN)
		if camp == AttackSide.NONE:
			continue
		var p := AttackPlan.new()
		p.side2 = side
		p.add(1, M.FRONTAL)
		var o := p.add(2, M.FLANK, (grid.buildings[c[1]] as Rect2i).get_center())
		var b := _battle([[U.AXE_WARRIOR, 2], [U.AXE_WARRIOR, 2]])
		b.set_plan(p)
		b.set_waves(1, 2)
		b.step()
		assert_eq(b.start_of(2), camp, "oddział 2 z obozu 2")
		assert_eq(b._sq_route[b._squad_key(Battle.Side.ATTACKER, 2)], b._route_of(o), "trasa od jego obozu")
		return true
	assert_true(false, "mapa bez drugiej strony z lądem")
	return true


## Osłona w 2. fali działa z jej partnerem, a plan z rozkazami rezerw jest deterministyczny.
func test_own_reserve_orders_are_deterministic() -> bool:
	var sums: Array = []
	for with_orders: bool in [true, true, false]:
		var p := AttackPlan.new()
		p.add(1, M.FRONTAL)
		if with_orders:
			p.add(3, M.COVER).escort = 4
			p.add(4, M.RANGED)
		var b := _battle([[U.PEASANT, 3], [U.PEASANT, 3], [U.SHIELDBEARER, 5], [U.ARCHER, 5]], 99)
		b.set_plan(p)
		b.set_waves(2, 4)
		for i in 5:
			b.step()
		assert_eq(b._covering(3), with_orders, "Osłona w 2. fali")
		b.run()
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam plan i seed: ten sam przebieg")
	assert_true(sums[0] != sums[2], "rozkazy 2. fali zmieniają przebieg")
	return true


## Licznik oddziałów obok generała (Battle.squad_tally): kolejność armii, rodzaj, żywi i stan; rezerwa, która nie
## weszła, liczy cały oddział, a oddział bez żywych jest rozbity.
func test_squad_tally_field_reserve_broken() -> bool:
	var b := _battle(_six())
	assert_true(b.set_waves(3, 3), "3 + 3 przy limicie 3")
	var tally := b.squad_tally(Battle.Side.ATTACKER)
	assert_eq(tally.size(), 6, "sześć oddziałów")
	assert_eq(tally[0], Vector3i(U.AXE_WARRIOR, 5, Battle.SquadState.FIELD), "1. oddział na polu")
	assert_eq(tally[3], Vector3i(U.ARCHER, 5, Battle.SquadState.RESERVE), "4. oddział w rezerwie")
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.squad == 2:
			f.hp = 0
	assert_eq(b.squad_tally(Battle.Side.ATTACKER)[1], Vector3i(U.ARCHER, 0, Battle.SquadState.BROKEN), "2. oddział rozbity")
	var defenders := b.squad_tally(Battle.Side.DEFENDER)
	assert_eq(defenders, [Vector3i(U.SHIELDBEARER, 4, Battle.SquadState.FIELD),
			Vector3i(U.ARCHER, 3, Battle.SquadState.FIELD)] as Array[Vector3i], "obrońcy bez rezerw")
	return true
