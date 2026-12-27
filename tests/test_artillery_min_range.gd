extends TestCase
## Minimalny zasięg artylerii (#751, ADR 0088): każda machina i działo w baszcie mają pierścień min–max. Cel bliżej niż
## minimum jest w martwej strefie: machina wybiera inny w pierścieniu, a budynek na drodze ostrzeliwuje z pierścienia
## (za blisko cofa się o krok). Postój Ostrzału z automatu nie schodzi poniżej minimum, a plan rysuje pierścień.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const EXPECTED := {
	U.BALLISTA: [2, 8], U.PERRIER: [3, 8], U.MANGONEL: [3, 9], U.TREBUCHET: [4, 12],
	U.FIELD_GUN: [2, 9], U.CULVERIN: [4, 13], U.BOMBARD: [3, 10],
}


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Donżon w pierścieniu muru poziomu `level` (odstęp `gap` kratek), w rogu Baszta okrągła, z `powder` Prochownia.
func _battle(attackers: Array, defenders: Array = [[U.ARCHER, 3]], level: int = 16, gap: int = 4,
		powder: bool = false, techs: Array[String] = [], seed_value: int = 751) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(gap)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, level)
	grid.place(Rect2i(ring.position + Vector2i(1, 1), Vector2i(2, 2)), K.ROUND_TOWER, level)
	if powder:
		assert_true(grid.place_kind(_free_cell(grid, K.POWDER_HOUSE), K.POWDER_HOUSE, 16) != 0, "Prochownia stoi")
	var b := Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)
	b.apply_research(SIDE.DEFENDER, _research(techs))
	return b


func _first(b: Battle, side: int, unit: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.unit == unit:
			return f
	return null


func _structure(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Pole poza grą: daleko od wszystkich, żeby nie przeszkadzało.
func _park(b: Battle, keep_out: Battle.Fighter) -> void:
	for f in b.fighters:
		if f != keep_out:
			_put(f, Vector2i(1, 1))


## Kratka wolna (ląd, bez budynku) najbliższa `c` w bitwie `b`.
func _free(b: Battle, c: Vector2i) -> Vector2i:
	return Battle.walkable_near(c, b._terrain.size, b._free_ground)


# --- Dane -----------------------------------------------------------------------------------------------

func test_every_artillery_has_ring() -> bool:
	for u: int in BattleConfig.ARTILLERY:
		var lo := UnitTypes.min_range(u)
		assert_true(lo > 0 and lo < UnitTypes.attack_range(u),
				"%s: 0 < min < max (także każda przyszła artyleria)" % UnitTypes.unit_name(u))
	for u: int in EXPECTED:
		var e: Array = EXPECTED[u]
		assert_eq([UnitTypes.min_range(u), UnitTypes.attack_range(u)], e, "%s: min–max" % UnitTypes.unit_name(u))
	assert_eq(BattleConfig.TOWER_GUN_MIN_RANGE, 2, "działo w baszcie od 2")
	assert_eq(BattleConfig.TOWER_GUN_RANGE, 10, "do 10")
	for u: int in [U.ARCHER, U.SPEARMAN, U.CROSSBOWMAN, U.RAM]:
		assert_eq(UnitTypes.min_range(u), 0, "%s: bez martwej strefy" % UnitTypes.unit_name(u))
	return true


# --- Strzał w jednostkę ---------------------------------------------------------------------------------

func test_unit_inside_dead_zone_is_out_of_range() -> bool:
	for u: int in [U.BALLISTA, U.FIELD_GUN, U.CULVERIN]:
		var b := _battle([[u, 1]])
		var gun := _first(b, SIDE.ATTACKER, u)
		var lo := UnitTypes.min_range(u)
		_put(gun, Vector2i(32, 50))
		var o := Battle.cell_origin(Vector2i(32, 50 - (lo - 1)))
		assert_true(not b._in_range(gun, o.x, o.y, b.range_of(gun)), "%s: bliżej niż min nie strzela" % UnitTypes.unit_name(u))
		o = Battle.cell_origin(Vector2i(32, 50 - lo))
		assert_true(b._in_range(gun, o.x, o.y, b.range_of(gun)), "%s: na minimum strzela" % UnitTypes.unit_name(u))
		o = Battle.cell_origin(Vector2i(32, 50 - UnitTypes.attack_range(u) - 1))
		assert_true(not b._in_range(gun, o.x, o.y, b.range_of(gun)), "%s: za max nie" % UnitTypes.unit_name(u))
	var archer := _battle([[U.ARCHER, 1]])
	var a := _first(archer, SIDE.ATTACKER, U.ARCHER)
	_put(a, Vector2i(32, 50))
	var near := Battle.cell_origin(Vector2i(32, 49))
	assert_true(archer._in_range(a, near.x, near.y, archer.range_of(a)), "łucznik bez martwej strefy")
	return true


func test_picks_enemy_in_ring_over_closer_one() -> bool:
	var b := _battle([[U.FIELD_GUN, 1]], [[U.SPEARMAN, 2]])
	var gun := _first(b, SIDE.ATTACKER, U.FIELD_GUN)
	_park(b, gun)
	var close: Battle.Fighter = null
	var far: Battle.Fighter = null
	for f in b.fighters:
		if f.side == SIDE.DEFENDER and f.unit == U.SPEARMAN:
			if close == null:
				close = f
			elif far == null:
				far = f
	_put(gun, Vector2i(32, 50))
	_put(close, Vector2i(33, 50))
	_put(far, Vector2i(32, 45))
	assert_eq(b._enemy_for(gun), far, "wróg w martwej strefie pominięty, bierze tego w pierścieniu")
	_put(far, Vector2i(32, 30))
	var picked := b._enemy_for(gun)
	assert_true(picked != close, "sam wróg za blisko: brak celu w zasięgu")
	return true


# --- Strzał w budynek -----------------------------------------------------------------------------------

func test_artillery_target_skips_building_too_close() -> bool:
	var b := _battle([[U.CULVERIN, 1]])
	var gun := _first(b, SIDE.ATTACKER, U.CULVERIN)
	var wall: Battle.Structure = null
	for id: int in b.structures:
		var s := b.structures[id]
		if s.kind == K.PALISADE and s.rect.position.y == b.structures[b.objective].rect.end.y + 3:
			wall = s
			break
	assert_true(wall != null, "odcinek dolnego muru")
	_put(gun, _free(b, wall.rect.position + Vector2i(0, 1)))
	var t := b.artillery_target(gun)
	assert_true(t != null and t != wall, "przyklejona do muru bije budynek w pierścieniu, nie odcinek pod sobą")
	assert_true(not b._rect_in_range(gun, wall.rect, b.range_of(gun)), "odcinek pod sobą poza zasięgiem")
	assert_true(b._rect_in_range(gun, t.rect, b.range_of(gun)), "wybrany cel w pierścieniu")
	return true


func test_gun_in_tower_skips_attacker_under_tower() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 2]], [[U.ARCHER, 3]], 16, 4, true, ["O11"])
	var tower := _structure(b, K.ROUND_TOWER)
	var origin := Battle.structure_origin(tower.rect)
	@warning_ignore("integer_division")
	var o := origin / BattleConfig.SUB
	var axes: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == SIDE.ATTACKER:
			axes.append(f)
	_put(axes[0], o + Vector2i(0, 1))
	_put(axes[1], o + Vector2i(0, 6))
	assert_eq(b.gun_target(tower), axes[1], "pod basztą martwa strefa, kula w dalszego")
	_put(axes[1], o + Vector2i(0, 15))
	assert_eq(b.gun_target(tower), null, "sam atakujący pod basztą: działo milczy")
	return true


func test_blocker_on_path_hit_from_ring_not_from_next_cell() -> bool:
	for u: int in [U.BALLISTA, U.MANGONEL]:
		var b := _battle([[u, 1]], [[U.ARCHER, 1]])
		b.record_fx = true
		var gun := _first(b, SIDE.ATTACKER, u)
		var lo := UnitTypes.min_range(u) * BattleConfig.SUB
		var hits := 0
		for i in 2400:
			b.step()
			for e in b.take_fx():
				if e[1] != Battle.Fx.SHOT or e[2] != u:
					continue
				hits += 1
				var tx: int = e[5]
				var ty: int = e[6]
				var hx: int = e[3]
				var hy: int = e[4]
				var d2 := (hx - tx) * (hx - tx) + (hy - ty) * (hy - ty)
				assert_true(d2 >= lo * lo - BattleConfig.SUB * BattleConfig.SUB,
						"%s: strzał nie z martwej strefy" % UnitTypes.unit_name(u))
			if not gun.alive() or b.winner != Battle.Winner.NONE:
				break
		assert_true(hits > 0, "%s: machina nie utyka pod murem, strzela" % UnitTypes.unit_name(u))
	return true


func test_too_close_blocker_backs_off_and_fires() -> bool:
	var b := _battle([[U.BALLISTA, 1]], [[U.ARCHER, 1]])
	var gun := _first(b, SIDE.ATTACKER, U.BALLISTA)
	_park(b, gun)
	var wall := b._structure_at(Vector2i(33, 37))
	assert_true(wall != null and wall.kind == K.PALISADE, "odcinek muru pod donżonem")
	var hp := wall.hp
	# mur na następnej kratce ścieżki: bliżej niż minimum, więc krok wstecz zamiast strzału
	_put(gun, Vector2i(33, 38))
	gun.path = [Vector2i(33, 38), Vector2i(33, 37), Vector2i(33, 36)] as Array[Vector2i]
	gun.path_index = 1
	gun.cooldown = 0
	assert_true(b._artillery_blocker(gun), "machina zajęta przeszkodą")
	assert_eq(wall.hp, hp, "z martwej strefy nie strzela")
	assert_true(gun.y > Battle.cell_origin(Vector2i(33, 38)).y, "cofa się od muru")
	# z pierścienia bije przeszkodę z miejsca
	_put(gun, Vector2i(33, 40))
	gun.path = [Vector2i(33, 40), Vector2i(33, 39), Vector2i(33, 38), Vector2i(33, 37)] as Array[Vector2i]
	gun.path_index = 1
	assert_true(b._artillery_blocker(gun), "przeszkoda w pierścieniu")
	assert_true(wall.hp < hp, "strzał w mur z 3 kratek")
	assert_eq(gun.cell(), Vector2i(33, 40), "strzela z miejsca")
	# przeszkoda dalej niż zasięg: marsz
	_put(gun, Vector2i(33, 50))
	var far: Array[Vector2i] = []
	for y in range(50, 36, -1):
		far.append(Vector2i(33, y))
	gun.path = far
	gun.path_index = 1
	assert_true(not b._artillery_blocker(gun), "przeszkoda za zasięgiem: idzie dalej")
	return true


# --- Postój i plan --------------------------------------------------------------------------------------

func test_auto_hold_stays_outside_dead_zone() -> bool:
	var rect := Rect2i(30, 20, 2, 2)
	var free := func(_c: Vector2i) -> bool: return true
	for u: int in EXPECTED:
		var lo := UnitTypes.min_range(u)
		var hi := UnitTypes.attack_range(u)
		var hold := Battle.fire_hold_cell(SPAWN, rect, hi, 64, free, lo)
		assert_true(Battle.cell_rect_in_range(hold, rect, hi, lo), "%s: postój w pierścieniu" % UnitTypes.unit_name(u))
		assert_true(not Battle.cell_rect_in_range(hold, rect, lo - 1), "%s: nie w martwej strefie" % UnitTypes.unit_name(u))
	# blokada wszystkiego dalej niż minimum: postój i tak nie schodzi do martwej strefy, gdy jest wolne miejsce w pierścieniu
	var hold_any := Battle.fire_hold_cell(SPAWN, rect, 12, 64, free, 4)
	assert_true(Battle.cell_rect_in_range(hold_any, rect, 12, 4), "Trebusz: postój w pierścieniu 4–12")
	return true


func test_plan_reach_is_ring() -> bool:
	var hold := Vector2i(32, 40)
	var ring := AttackPlanner.hold_reach(hold, U.TREBUCHET, null, 64)
	assert_true(not ring.has(hold), "środek postoju w martwej strefie")
	assert_true(not ring.has(hold + Vector2i(0, -3)), "3 kratki: martwa strefa")
	assert_true(ring.has(hold + Vector2i(0, -4)), "4 kratki: w zasięgu")
	assert_true(ring.has(hold + Vector2i(0, -12)), "12 kratek: w zasięgu")
	assert_true(not ring.has(hold + Vector2i(0, -13)), "13 kratek: poza")
	assert_eq(ring, Battle.reach_cells(Battle.cell_origin(hold), 12, 64, 4), "ten sam pierścień co w bitwie")
	var archer := AttackPlanner.hold_reach(hold, U.ARCHER, null, 64)
	assert_true(archer.has(hold), "łucznik: pełne koło")
	return true


func test_manual_hold_in_dead_zone_warns() -> bool:
	var bot := BotCastle.generate(42, 0)
	var keep := bot.grid.buildings[bot.objective]
	var o := AttackPlan.Order.new()
	o.squad = 1
	o.manoeuvre = AttackPlan.Manoeuvre.RANGED
	o.target = keep.position
	var close := Vector2i(keep.position.x + keep.size.x / 2, keep.end.y + 1)
	var free := func(c: Vector2i) -> bool: return bot.grid.terrain.is_walkable(c) and bot.grid.building_at(c) == 0
	close = Battle.walkable_near(close, bot.grid.terrain.size, free)
	if not Battle.cell_rect_in_range(close, keep, 3):
		return true  # mapa bez wolnej kratki pod donżonem: nic do sprawdzenia
	assert_eq(AttackPlanner.set_hold(o, bot, close, U.TREBUCHET), AttackPlanner.HOLD_OUT_OF_RANGE,
			"postój w martwej strefie: cel poza zasięgiem")
	assert_eq(o.hold, close, "ale postój ustawiony")
	return true


# --- Determinizm ----------------------------------------------------------------------------------------

func test_same_seed_same_battle() -> bool:
	var army := [[U.BALLISTA, 2], [U.CULVERIN, 1], [U.BOMBARD, 1], [U.SPEARMAN, 4]]
	var a := _battle(army, [[U.ARCHER, 3], [U.SPEARMAN, 3]], 16, 4, true, ["O11"], 9)
	var b := _battle(army, [[U.ARCHER, 3], [U.SPEARMAN, 3]], 16, 4, true, ["O11"], 9)
	a.run(3000)
	b.run(3000)
	assert_eq(a.winner, b.winner, "ten sam zwycięzca")
	assert_eq(a.tick, b.tick, "ten sam czas")
	for i in a.fighters.size():
		assert_eq([a.fighters[i].hp, a.fighters[i].x, a.fighters[i].y], [b.fighters[i].hp, b.fighters[i].x, b.fighters[i].y],
				"wojownik %d tak samo" % i)
	return true
