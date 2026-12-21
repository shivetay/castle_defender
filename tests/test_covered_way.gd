extends TestCase
## Droga kryta (#1257, O16, ADR 0209): kratki 1×1 przy fosie, od zewnątrz. Dwaj strzelcy na kratce dostają mniej od strzał,
## nie schodzą do wroga, a z Odwrotem do donżonu wycofują się, zanim padną mury. Dane, limit w kratkach, stawianie,
## plan obrony, bitwa, rysunek i zgodność z migracją.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const C := RecruitmentConfig.UnitClass
const T := DefensePlan.Task
const SIDE := Battle.Side
const SPAWN := Vector2i(8, 32)
const V1 := 21
const MIGRATION := "res://supabase/migrations/20270519100000_covered_way.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100_000_000
		e.capacities[res] = 100_000_000
	return e


## Zamek z Dworem poziomu `manor` i pionową Fosą suchą z 6 kratek; zwraca siatkę i górną kratkę fosy.
func _grid(manor: int) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, manor)
	var m := grid.buildings[grid.manor_id()]
	for dx in range(6, 20):
		var top := m.position + Vector2i(-dx, -2)
		var free := true
		for y in 6:
			for x in range(-3, 2):
				free = free and grid.can_place(Rect2i(top + Vector2i(x, y), Vector2i.ONE), K.DRY_MOAT)
		if free:
			for y in 6:
				grid.place(Rect2i(top + Vector2i(0, y), Vector2i.ONE), K.DRY_MOAT, 5)
			return [grid, top]
	assert_true(false, "jest miejsce na fosę")
	return [grid, Vector2i.ZERO]


## Donżon w pierścieniu muru z bramą od zachodu (`gate`), przed nim pionowa fosa z 5 kratek, a przed fosą Droga kryta
## z `ways` kratek poziomu `level`. Oddział łuczników ma zadanie `task` na jej pierwszej kratce.
func _battle(attackers: Array, task: int = T.HOLD, ways: int = 5, archers: int = 6, gate: bool = true,
		level: int = V1, seed_value: int = 1257) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	var mid := ring.get_center().y as int
	if gate:
		assert_true(grid.place(Rect2i(ring.position.x, mid - 1, 1, 3), K.GATE, V1) != 0, "brama stoi")
	for x in range(ring.position.x, ring.end.x):
		for y in range(ring.position.y, ring.end.y):
			if x == ring.position.x or x == ring.end.x - 1 or y == ring.position.y or y == ring.end.y - 1:
				if grid.building_at(Vector2i(x, y)) == 0:
					assert_true(grid.place_on_any_ground(Rect2i(x, y, 1, 1), K.PALISADE, V1) != 0, "mur %d,%d stoi" % [x, y])
	var x0 := ring.position.x - 3
	for i in 5:
		assert_true(grid.place(Rect2i(x0, mid - 2 + i, 1, 1), K.DRY_MOAT, 5) != 0, "fosa %d stoi" % i)
	for i in ways:
		assert_true(grid.place(Rect2i(x0 - 1, mid - 2 + i, 1, 1), K.COVERED_WAY, level) != 0, "Droga kryta %d stoi" % i)
	var o := DefensePlan.Order.new()
	o.task = task as DefensePlan.Task
	o.post = Vector2i(x0 - 1, mid - 2)
	return Battle.create_squads(grid, keep, attackers, [[U.ARCHER, archers]], SPAWN, seed_value,
			[o] as Array[DefensePlan.Order])


func _of(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _put(b: Battle, f: Battle.Fighter, c: Vector2i) -> void:
	b._put(f, c)
	f.path.clear()


# --- Dane ----------------------------------------------------------------------------------------------

func test_building() -> bool:
	assert_eq(K.COVERED_WAY, 67, "rodzaj 67, jak na serwerze")
	assert_eq(BuildingTypes.NAMES[K.COVERED_WAY], "Droga kryta", "nazwa")
	assert_eq(BuildingTypes.size_of(K.COVERED_WAY), Vector2i.ONE, "1×1")
	assert_eq(BuildingTypes.category(K.COVERED_WAY), BuildingTypes.Category.DEFENSE, "w Umocnieniach")
	assert_true(BuildingTypes.is_passable(K.COVERED_WAY) and BuildingTypes.has_segments(K.COVERED_WAY), "przejście, odcinkami")
	assert_true(not BuildingTypes.is_moat(K.COVERED_WAY) and not BuildingTypes.is_wooden(K.COVERED_WAY), "nie fosa i nie drewno")
	assert_eq(BuildConfig.start_level(K.COVERED_WAY), V1, "od V.1")
	assert_eq(BuildConfig.required_tech(K.COVERED_WAY), "O16", "wymaga O16")
	assert_true(TechTree.effect("O16").contains("Droga kryta"), "O16 mówi o Drodze krytej")
	assert_true(BuildPanel.DESCRIPTIONS.has(K.COVERED_WAY), "opis w panelu")
	assert_true(not Strength.FORTS.has(K.COVERED_WAY), "jak fosy poza siłą obrony")
	assert_eq(BuildConfig.cost(K.COVERED_WAY, V1), [3570, 4760, 2380, 0] as Array[int], "koszt V.1 (covered_way_test.sql)")
	assert_eq(BuildConfig.new_cost(K.COVERED_WAY, V1, 3), [10710, 14280, 7140, 3] as Array[int], "odcinek 3 kratek")
	assert_eq(BuildConfig.time_ms(K.COVERED_WAY, V1), 21_450_000, "czas V.1 (covered_way_test.sql)")
	return true


func test_arrow_percent() -> bool:
	var got: Array[int] = []
	for lv in range(V1, V1 + 7):
		got.append(BattleConfig.covered_way_arrow_percent(lv))
	assert_eq(got, [60, 56, 52, 48, 44, 44, 44] as Array[int], "60% na V.1, 44% od V.5")
	return true


# --- Stawianie -----------------------------------------------------------------------------------------

func test_needs_moat() -> bool:
	var made := _grid(V1)
	var grid: BuildGrid = made[0]
	var top: Vector2i = made[1]
	var way := K.COVERED_WAY
	assert_eq(grid.placement_for(top + Vector2i(-1, 0), way), Rect2i(top + Vector2i(-1, 0), Vector2i.ONE), "bokiem przy fosie")
	assert_true(not grid.placement_for(top + Vector2i(-2, 0), way).has_area(), "kratkę dalej nie")
	assert_true(not grid.placement_for(top + Vector2i(-1, 6), way).has_area(), "po skosie nie")
	assert_eq(grid.segment_cells(top + Vector2i(-1, 0), way, 3, true).size(), 3, "odcinek wzdłuż fosy")
	assert_eq(grid.segment_cells(top + Vector2i(-3, 1), way, 3, false).size(), 3, "wystarczy jedna kratka odcinka przy fosie")
	assert_eq(grid.segment_cells(top + Vector2i(-2, 0), way, 3, true).size(), 0, "odcinek o kratkę dalej nie")
	return true


func test_limit_in_cells() -> bool:
	assert_eq(BuildConfig.count_limit(K.COVERED_WAY, 20), 0, "w epoce IV żadnej")
	var want: Array[int] = [6, 8, 10, 12, 14, 14]
	for i in want.size():
		assert_eq(BuildConfig.count_limit(K.COVERED_WAY, V1 + i), want[i], "Dwór %d" % (V1 + i))
	var made := _grid(V1)
	var grid: BuildGrid = made[0]
	var top: Vector2i = made[1]
	var e := _rich()
	var queue := BuildQueue.new()
	queue.extra_slots = BuildConfig.MAX_EXTRA_SLOTS
	var o16 := _research(["O16"])
	assert_eq(queue.check_build(grid, e, top + Vector2i(-1, 0), K.COVERED_WAY, _research([])), BuildQueue.Result.NEEDS_TECH, "bez O16 nie")
	assert_eq(queue.order_build(grid, e, top + Vector2i(-1, 0), K.COVERED_WAY, 0, o16, 3, true), BuildQueue.Result.OK, "3 kratki")
	assert_eq(queue.order_build(grid, e, top + Vector2i(-1, 3), K.COVERED_WAY, 0, o16, 2, true), BuildQueue.Result.OK, "razem 5")
	assert_eq(queue.check_build(grid, e, top + Vector2i(1, 0), K.COVERED_WAY, o16, 2, true), BuildQueue.Result.LIMIT,
			"2 kratki przy 5 z 6 to za dużo")
	assert_eq(queue.check_build(grid, e, top + Vector2i(1, 0), K.COVERED_WAY, o16), BuildQueue.Result.OK, "szósta wchodzi")
	return true


func test_save_and_mask() -> bool:
	var made := _grid(V1 + 4)
	var grid: BuildGrid = made[0]
	var top: Vector2i = made[1]
	var west := grid.place(Rect2i(top + Vector2i(-1, 0), Vector2i.ONE), K.COVERED_WAY, V1)
	var east := grid.place(Rect2i(top + Vector2i(1, 0), Vector2i.ONE), K.COVERED_WAY, V1)
	assert_eq(grid.wall_mask(west), BuildingTypes.E, "fosa na wschodzie")
	assert_eq(grid.wall_mask(east), BuildingTypes.W, "fosa na zachodzie")
	assert_eq(grid.wall_mask(west, {grid.building_at(top): true}), 0, "fosy pod mgłą maska nie zdradza")
	grid.remove(grid.building_at(top))
	var data := grid.save_data()
	var copy := BuildGrid.new(grid.terrain)
	copy.load_data(JSON.parse_string(JSON.stringify(data)) as Dictionary)
	assert_eq(copy.save_data(), data, "zostaje w zapisie także po rozbiórce fosy")
	return true


# --- Plan obrony ---------------------------------------------------------------------------------------

func test_defense_plan() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var at := grid.buildings[keep].position - Vector2i(4, 0)
	assert_true(grid.place(Rect2i(at, Vector2i.ONE), K.COVERED_WAY, V1) != 0, "stoi")
	var o27 := _research(["O27"])
	for task: int in [T.HOLD, T.WALL, T.RETREAT, T.PATROL]:
		var o := DefensePlan.Order.new()
		o.task = task as DefensePlan.Task
		o.post = at
		assert_eq(DefensePlan.order_allowed(grid, o, C.RANGED, 4, o27), task != T.PATROL, "strzelcy, zadanie %d" % task)
		assert_true(not DefensePlan.order_allowed(grid, o, C.LIGHT, 4, o27), "piechota nie, zadanie %d" % task)
	var hold := DefensePlan.Order.new()
	hold.post = at
	assert_eq(DefensePanel.task_text(hold, grid), "Przed fosą", "opis na pasku")
	assert_eq(DefensePanel.station_where(grid, at), "przed fosą", "komunikat")
	grid.levels[grid.building_at(at)] = 0
	assert_true(not DefensePlan.station_post(grid, at), "plac budowy to nie stanowisko")
	return true


# --- Bitwa ---------------------------------------------------------------------------------------------

func test_two_shooters_per_cell() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1]], T.HOLD, 2, 6)
	assert_eq(b.covered_way.size(), 2, "dwie kratki w bitwie")
	assert_true(b.moat.size() == 5, "fosa osobno")
	var per: Dictionary[Vector2i, int] = {}
	var outside := 0
	for f in _of(b, SIDE.DEFENDER):
		assert_eq(f.wall, 0, "stoi na ziemi, nie na murze")
		if b.covered_way.has(f.cell()):
			per[f.cell()] = int(per.get(f.cell(), 0)) + 1
		else:
			outside += 1
	assert_eq(per.values(), [2, 2], "po dwóch na kratce")
	assert_eq(outside, 2, "reszta obok")
	var seen: Dictionary[int, int] = {}
	var d := _of(b, SIDE.DEFENDER)
	assert_true(BattleView.platform_offset(b, d[0], seen) != BattleView.platform_offset(b, d[1], seen), "dwie kropki obok siebie")
	return true


func test_arrow_cover() -> bool:
	for lv: int in [V1, V1 + 4]:
		var b := _battle([[U.ARCHER, 1], [U.AXE_WARRIOR, 1]], T.HOLD, 5, 6, true, lv)
		var foes := _of(b, SIDE.ATTACKER)
		var d := _of(b, SIDE.DEFENDER)[0]
		var post := d.cell()
		var arrow := b.unit_damage(foes[0], d)
		var axe := b.unit_damage(foes[1], d)
		b.apply_research(SIDE.DEFENDER, _research(["O5", "O6"]))
		assert_eq(b.unit_damage(foes[0], d), arrow, "O5 i O6 nie wzmacniają")
		_put(b, d, post - Vector2i(3, 0))
		var bare := b.unit_damage(foes[0], d)
		assert_eq(b.covered_way_damage(d, 1000), 1000, "poza Drogą krytą pełna strzała")
		assert_true(arrow < bare, "na poziomie %d strzała słabsza: %d z %d" % [lv, arrow, bare])
		assert_eq(b.unit_damage(foes[1], d), axe, "wręcz bez zmian")
		_put(b, d, post)
		@warning_ignore("integer_division")
		assert_eq(b.covered_way_damage(d, 1000), 1000 * BattleConfig.covered_way_arrow_percent(lv) / 100, "procent poziomu %d" % lv)
		_put(b, foes[0], post)
		assert_eq(b.covered_way_damage(foes[0], 1000), 1000, "atakujący bez osłony")
	return true


## Strzelcy nie wychodzą z Drogi krytej do wroga w polu widzenia i walczą do końca przy Obronie odcinka i Obronie murów.
func test_hold_stays() -> bool:
	for task: int in [T.HOLD, T.WALL]:
		var b := _battle([[U.AXE_WARRIOR, 8]], task, 5, 10)
		for i in BattleConfig.TICK_HZ * 40:
			b.step()
			for f in _of(b, SIDE.DEFENDER):
				if f.alive() and not b.routed(f):
					assert_eq(f.cell(), f.post, "zadanie %d, tick %d: na swojej kratce" % [task, b.tick])
		assert_true(b._withdrawn.is_empty(), "bez odwrotu")
	return true


func test_retreat_before_walls_fall() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1]], T.RETREAT, 5, 6)
	b.step()
	assert_true(b._withdrawn.is_empty(), "wróg daleko: stoją")
	var foe := _of(b, SIDE.ATTACKER)[0]
	foe.hp = 100000
	var post := _of(b, SIDE.DEFENDER)[0].post
	_put(b, foe, post - Vector2i(3, 0))
	b._near_stale = true
	b._check_covered_way()
	assert_true(b._withdrawn.is_empty(), "3 kratki: jeszcze stoją")
	_put(b, foe, post - Vector2i(2, 0))
	b._near_stale = true
	b._check_covered_way()
	assert_eq(b._withdrawn, {1: true} as Dictionary[int, bool], "2 kratki: odwrót całego oddziału")
	_put(b, foe, SPAWN)
	foe.stun = 1000000
	var keep := b.structures[b.objective]
	for i in BattleConfig.TICK_HZ * 40:
		b.step()
	assert_true(not b._walls_fallen, "mury stoją")
	for f in _of(b, SIDE.DEFENDER):
		assert_true(f.wall == keep.id or b._touches(f.cell(), keep.rect), "strzelec %d przy donżonie albo na nim" % f.id)
	return true


func test_no_gate_no_retreat() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1]], T.RETREAT, 5, 6, false)
	b.step()
	var foe := _of(b, SIDE.ATTACKER)[0]
	_put(b, foe, _of(b, SIDE.DEFENDER)[0].post - Vector2i(2, 0))
	b._near_stale = true
	b._check_covered_way()
	assert_eq(b._withdrawn, {1: false} as Dictionary[int, bool], "bez bramy nie ma którędy: walczą")
	return true


func test_attacker_not_slowed() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1]])
	var f := _of(b, SIDE.ATTACKER)[0]
	var moved: Array[int] = []
	for c: Vector2i in [_of(b, SIDE.DEFENDER)[0].post, SPAWN]:
		_put(b, f, c)
		var x := f.x
		b._move_toward(f, f.x - 10 * BattleConfig.SUB, f.y)
		moved.append(x - f.x)
	assert_eq(moved[0], moved[1], "ten sam krok co na trawie")
	return true


func test_same_seed_same_battle() -> bool:
	var sums: Array[int] = []
	for ways: int in [5, 5, 3]:
		var b := _battle([[U.ARCHER, 6], [U.AXE_WARRIOR, 8]], T.RETREAT, ways, 10)
		b.run(BattleConfig.TICK_HZ * 90)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam zamek i seed: ta sama bitwa")
	assert_true(sums[0] != sums[2], "Droga kryta zmienia bitwę")
	return true


# --- Rysunek -------------------------------------------------------------------------------------------

func test_art() -> bool:
	var allowed: Array[Color] = []
	for list: Array[Color] in [Palette.TURF, Palette.BRICK_RED, Palette.SANDSTONE, Palette.EARTH, Palette.TIMBER]:
		allowed.append_array(list)
	var seen: Dictionary[PackedByteArray, bool] = {}
	for mask in 16:
		for lv in range(V1, V1 + 5):
			var img := BuildingArt.make_image(K.COVERED_WAY, lv, BuildingTypes.State.INTACT, mask)
			assert_eq(img.get_size(), Vector2i(8, 8), "8×8")
			for y in 8:
				for x in 8:
					assert_true(allowed.has(img.get_pixel(x, y)), "maska %d, poziom %d: kolor z palety" % [mask, lv])
			if mask == BuildingTypes.E:
				seen[img.get_data()] = true
	assert_eq(seen.size(), 5, "każdy poziom wygląda inaczej")
	assert_eq(BuildingArt.make_image(K.COVERED_WAY, 30, 0, 2).get_data(), BuildingArt.make_image(K.COVERED_WAY, 25, 0, 2).get_data(),
			"w epoce VI rysunek V.5")
	return true


# --- Serwer --------------------------------------------------------------------------------------------

func test_server_knows_the_covered_way() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("\"67\": [15, 20, 10, 0]"), "koszt")
	assert_true(sql.contains("\"67\": \"O16\""), "technologia")
	assert_true(sql.contains("when p_kind in (51, 52, 66, 67) then 21"), "od poziomu 21")
	assert_true(sql.contains("b.kind in (51, 52, 66, 67) and b.level between 1 and 20"), "niższe poziomy odrzucone")
	assert_true(sql.contains("when b.kind = 67 then (case when v_manor >= 21 then 6 + 2 * (least(v_manor, 25) - 21) else 0 end)"),
			"limit kratek z Dworu")
	return true
