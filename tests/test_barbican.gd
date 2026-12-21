extends TestCase
## Barbakan (#615, O12, ADR 0199): budynek 3×2 epoki IV, jeden na zamek, dłuższym bokiem przy Bramie od zewnątrz.
## Póki stoi, jest przeszkodą z HP rodzaju 250%, a Taran rozbija go przed bramą. Po zburzeniu jego kratki to szyja:
## atakujący idzie po niej wolniej i co sekundę traci część wytrzymałości, póki stoi Brama, przed którą stał.
## Serwer zna te same liczby (migracja `*_barbican.sql`).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20270507100000_barbican.sql"


func _castle() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 16)
	grid.place(grid.keep_spot(64), K.KEEP, 16)
	return grid


func _manor_center(grid: BuildGrid) -> Vector2i:
	return grid.buildings[grid.manor_id()].get_center()


## Kratka bramy z wolnym polem 9×9 wokół, co najmniej 8 kratek na północ (`vertical`: na zachód) od Dworu, więc
## zewnętrzna strona bramy to północ (zachód).
func _spot(grid: BuildGrid, vertical: bool) -> Vector2i:
	var c := _manor_center(grid)
	for far in range(8, 24):
		for across in range(-12, 13):
			var p := c + (Vector2i(-far, across) if vertical else Vector2i(across, -far))
			if _free(grid, Rect2i(p - Vector2i(4, 4), Vector2i(9, 9))):
				return p
	return Vector2i(-1, -1)


func _free(grid: BuildGrid, area: Rect2i) -> bool:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if not grid.can_place(Rect2i(x, y, 1, 1), K.LUMBER_HUT):
				return false
	return true


## Zamek z poziomą Bramą i Barbakanem poziomu `level` przed nią (0: sama brama): [siatka, lewy róg bramy, id bramy,
## id Barbakanu].
func _with_barbican(level: int) -> Array:
	var grid := _castle()
	var p := _spot(grid, false)
	var gate := grid.place(Rect2i(p, Vector2i(3, 1)), K.GATE, 16)
	var id := grid.place(Rect2i(p - Vector2i(0, 2), Vector2i(3, 2)), K.BARBICAN, level) if level > 0 else 0
	return [grid, p, gate, id]


func _battle(grid: BuildGrid, attackers: Array, defenders: Array, seed_value: int = 615) -> Battle:
	return Battle.for_castle_squads(grid, attackers, defenders, BotCastle.edge_road(grid.terrain), seed_value)


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func test_building() -> bool:
	assert_eq(K.BARBICAN, 65, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.NAMES[K.BARBICAN], "Barbakan", "nazwa")
	assert_eq(BuildingTypes.size_of(K.BARBICAN), Vector2i(3, 2), "3×2")
	assert_eq(BuildingTypes.category(K.BARBICAN), BuildingTypes.Category.DEFENSE, "w Umocnieniach")
	assert_true(BuildingTypes.BUILD_BAR.has(K.BARBICAN), "na pasku budowy")
	assert_true(BuildingTypes.one_per_castle(K.BARBICAN), "jeden na zamek")
	assert_true(not BuildingTypes.is_passable(K.BARBICAN), "póki stoi, zasłania drogę")
	assert_true(not BuildingTypes.is_wooden_at(K.BARBICAN, 16), "z kamienia, nie płonie")
	assert_eq(BuildConfig.start_level(K.BARBICAN), 16, "od IV.1")
	assert_eq(BuildConfig.required_tech(K.BARBICAN), "O12", "po O12")
	assert_eq(BuildConfig.cost(K.BARBICAN, 16), [7440, 13950, 3720, 0] as Array[int], "koszt IV.1")
	assert_eq(BuildConfig.time_ms(K.BARBICAN, 16), 99000000, "czas IV.1")
	assert_eq(int(BattleConfig.KIND_HP_PERCENT[K.BARBICAN]), 250, "HP rodzaju 250% (Brama 200%)")
	return true


func test_stands_only_before_a_gate() -> bool:
	var grid := _castle()
	var p := _spot(grid, false)
	var outer := Rect2i(p - Vector2i(0, 2), Vector2i(3, 2))
	assert_eq(grid.place(outer, K.BARBICAN, 16), 0, "bez bramy nie")
	var gate := grid.place(Rect2i(p, Vector2i(3, 1)), K.GATE, 16)
	assert_true(gate != 0, "brama stoi")
	assert_eq(grid.barbican_rect(gate), outer, "przedpole od strony dalszej od Dworu")
	assert_eq(grid.place(Rect2i(p + Vector2i(0, 1), Vector2i(3, 2)), K.BARBICAN, 16), 0, "od środka zamku nie")
	assert_eq(grid.place(Rect2i(outer.position + Vector2i(1, 0), outer.size), K.BARBICAN, 16), 0, "przesunięty o kratkę nie")
	assert_eq(grid.place(Rect2i(p - Vector2i(0, 3), Vector2i(3, 2)), K.BARBICAN, 16), 0, "z luką przed bramą nie")
	var id := grid.place(outer, K.BARBICAN, 16)
	assert_true(id != 0, "przed bramą od zewnątrz tak")
	assert_eq(grid.wall_mask(id), BuildingTypes.S, "rysunek zwraca się ku bramie")
	assert_eq(grid.barbican_gate(outer), gate, "wie, przed którą bramą stoi")
	var side := _castle()
	var q := _spot(side, true)
	var vgate := side.place(Rect2i(q, Vector2i(1, 3)), K.GATE, 16)
	assert_true(vgate != 0, "pionowa brama stoi")
	assert_eq(side.place(Rect2i(q - Vector2i(2, 0), Vector2i(3, 2)), K.BARBICAN, 16), 0, "krótszym bokiem nie")
	var vid := side.place(Rect2i(q - Vector2i(2, 0), Vector2i(2, 3)), K.BARBICAN, 16)
	assert_true(vid != 0, "przy pionowej bramie stoi obrócony 2×3")
	assert_eq(side.wall_mask(vid), BuildingTypes.E, "brama od wschodu")
	return true


## Na drodze do bramy też stoi, bo przedbramie zamyka właśnie drogę.
func test_stands_on_the_road() -> bool:
	var grid := _castle()
	var p := _spot(grid, false)
	var road := Rect2i(p - Vector2i(0, 2), Vector2i(3, 2))
	assert_true(grid.can_place(road, K.BARBICAN), "na trawie")
	var c := p - Vector2i(-1, 1)
	grid.terrain.tiles[c.y * grid.terrain.size + c.x] = TerrainMap.Tile.PATH
	assert_true(grid.can_place(road, K.BARBICAN), "na drodze tak")
	assert_true(not grid.can_place(Rect2i(c, Vector2i(2, 2)), K.LUMBER_HUT), "zwykły budynek na drodze nie")
	return true


## Dotknięcie przedpola bramy stawia Barbakan dokładnie przed nią, także obrócony.
func test_snaps_to_the_gate() -> bool:
	var setup := _with_barbican(0)
	var grid := setup[0] as BuildGrid
	var p := setup[1] as Vector2i
	var want := Rect2i(p - Vector2i(0, 2), Vector2i(3, 2))
	for c: Vector2i in [p - Vector2i(0, 1), p + Vector2i(2, -2)]:
		assert_eq(grid.placement_for(c, K.BARBICAN, true), want, "dotknięta kratka %s" % c)
		assert_eq(grid.placement_for(c, K.BARBICAN, true, true), want, "obrót nie psuje")
	return true


func test_order() -> bool:
	var setup := _with_barbican(0)
	var grid := setup[0] as BuildGrid
	var cell := (setup[1] as Vector2i) - Vector2i(0, 1)
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	var q := BuildQueue.new()
	assert_eq(q.order_build(grid, e, cell, K.BARBICAN, T0, _research([])), BuildQueue.Result.NEEDS_TECH, "bez O12 nie")
	assert_eq(q.order_build(grid, e, cell, K.BARBICAN, T0, _research(["O12"])), BuildQueue.Result.OK, "z O12 tak")
	assert_eq(q.orders[0].level, 16, "od razu na IV.1")
	assert_eq(q.order_build(grid, e, cell, K.BARBICAN, T0, _research(["O12"])), BuildQueue.Result.ONE_PER_CASTLE, "drugi nie")
	return true


## Póki stoi: przeszkoda z HP, ale dla Tarana i konnicy obrońcy jak brama.
func test_standing_barbican_in_battle() -> bool:
	var setup := _with_barbican(16)
	var b := _battle(setup[0] as BuildGrid, [[U.RAM, 1]], [])
	var id := int(setup[3])
	assert_true(b.structures.has(id), "budynek bitwy")
	assert_eq(b.structures[id].max_hp, BattleConfig.building_hp(K.BARBICAN, 16), "pełne HP")
	var r := b.structures[id].rect
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			assert_true(not b._ram_astar.is_point_solid(Vector2i(x, y)), "Taran ma przez niego drogę")
			assert_true(not b._rider_astar.is_point_solid(Vector2i(x, y)), "konnica obrońcy też")
	assert_true(b.neck.is_empty(), "póki stoi, nie ma szyi")
	assert_eq(Battle.structure_damage(U.RAM, K.BARBICAN), UnitTypes.attack(U.RAM), "Taran bije go jak bramę")
	return true


## Taran najpierw rozbija Barbakan, a potem przez szyję idzie na bramę.
func test_ram_breaks_barbican_first() -> bool:
	var setup := _with_barbican(16)
	var p := setup[1] as Vector2i
	var b := _battle(setup[0] as BuildGrid, [[U.RAM, 1]], [])
	var ram := _first(b, SIDE.ATTACKER)
	var gate := b.structures[int(setup[2])]
	var barbican := b.structures[int(setup[3])]
	_put(ram, p + Vector2i(1, -5))
	for i in BattleConfig.TICK_HZ * 20:
		if ram.cooldown > 0:
			ram.cooldown -= 1
		b._ram_act(ram)
	assert_true(barbican.hp < barbican.max_hp, "bije Barbakan")
	assert_eq(gate.hp, gate.max_hp, "brama cała, póki Barbakan stoi")
	barbican.hp = 0
	b._destroy(barbican)
	for i in BattleConfig.TICK_HZ * 20:
		if ram.cooldown > 0:
			ram.cooldown -= 1
		b._ram_act(ram)
	assert_true(gate.hp < gate.max_hp, "po zburzeniu bije bramę")
	return true


## Szyja: wolniej i rany co sekundę, tylko atakujący, tylko póki stoi brama.
func test_neck_slows_and_wounds() -> bool:
	var setup := _with_barbican(16)
	var p := setup[1] as Vector2i
	var b := _battle(setup[0] as BuildGrid, [[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var f := _first(b, SIDE.ATTACKER)
	var own := _first(b, SIDE.DEFENDER)
	var barbican := b.structures[int(setup[3])]
	var neck := p - Vector2i(-1, 1)
	_put(f, neck)
	var full := b.step_of(f)
	var x0 := f.x
	b._move_toward(f, f.x + BattleConfig.SUB * 4, f.y)
	assert_eq(f.x - x0, full, "póki Barbakan stoi, kratka obok to zwykła ziemia dla ruchu")
	barbican.hp = 0
	b._destroy(barbican)
	assert_eq(b.neck.size(), 6, "6 kratek szyi")
	_put(f, neck)
	x0 = f.x
	b._move_toward(f, f.x + BattleConfig.SUB * 4, f.y)
	assert_eq(f.x - x0, maxi(1, full * BattleConfig.NECK_SPEED_PERCENT / 100), "w szyi wolniej")
	_put(f, neck)
	_put(own, neck + Vector2i(1, 0))
	var hp := f.hp
	var own_hp := own.hp
	b._neck_wound()
	assert_eq(hp - f.hp, maxi(1, b.max_hp_of(f) * BattleConfig.NECK_HP_PERCENT / 100), "rana co sekundę")
	assert_eq(own.hp, own_hp, "obrońcy nie rani")
	var gate := b.structures[int(setup[2])]
	gate.hp = 0
	b._destroy(gate)
	hp = f.hp
	b._neck_wound()
	assert_eq(f.hp, hp, "bez bramy szyja nie rani")
	x0 = f.x
	b._move_toward(f, f.x + BattleConfig.SUB * 4, f.y)
	assert_eq(f.x - x0, full, "bez bramy nie spowalnia")
	return true


## Szyja rani co sekundę także w zwykłym kroku bitwy.
func test_neck_wounds_in_step() -> bool:
	var setup := _with_barbican(16)
	var p := setup[1] as Vector2i
	var b := _battle(setup[0] as BuildGrid, [[U.AXE_WARRIOR, 1]], [])
	var f := _first(b, SIDE.ATTACKER)
	var barbican := b.structures[int(setup[3])]
	barbican.hp = 0
	b._destroy(barbican)
	var hp := f.hp
	for i in BattleConfig.TICK_HZ:
		_put(f, p - Vector2i(-1, 1))
		f.cooldown = 1
		b.step()
	assert_true(f.hp < hp, "po sekundzie w szyi rana")
	return true


## Konnica obrońcy wyjeżdża przez własną bramę i Barbakan (wypad, #20).
func test_own_rider_passes() -> bool:
	var setup := _with_barbican(16)
	var p := setup[1] as Vector2i
	var b := _battle(setup[0] as BuildGrid, [[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var f := _first(b, SIDE.DEFENDER)
	_put(f, p + Vector2i(1, 1))
	var goal := p + Vector2i(1, -4)
	for i in BattleConfig.TICK_HZ * 20:
		b._walk(f, goal, goal.x * BattleConfig.SUB + BattleConfig.SUB / 2, goal.y * BattleConfig.SUB + BattleConfig.SUB / 2,
				false, b._rider_astar)
	assert_true(f.cell().y < p.y - 2, "przejechał przez bramę i Barbakan: %s" % f.cell())
	return true


func test_deterministic() -> bool:
	var sums: Array[int] = []
	for level: int in [18, 18, 0]:
		var setup := _with_barbican(level)
		var p := setup[1] as Vector2i
		var b := _battle(setup[0] as BuildGrid, [[U.RAM, 1], [U.AXE_WARRIOR, 6]], [[U.ARCHER, 3]], 77)
		for f in b.fighters:
			if f.side == SIDE.ATTACKER:
				_put(f, p + Vector2i(1, -4))
		b.run(BattleConfig.TICK_HZ * 40)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	assert_true(sums[0] != sums[2], "Barbakan zmienia bitwę")
	return true


func test_art_each_level_side_and_state() -> bool:
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.AGE_IV + Palette.AGE_V + Palette.AGE_VI \
			+ Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN:
		allowed[col.to_rgba32()] = true
	var seen := {}
	var cells := {BuildingTypes.N: Vector2i(3, 2), BuildingTypes.S: Vector2i(3, 2), BuildingTypes.E: Vector2i(2, 3),
			BuildingTypes.W: Vector2i(2, 3)}
	for level in range(16, 31):
		for side: int in cells:
			var size := cells[side] as Vector2i
			var img := BuildingArt.make_image(K.BARBICAN, level, BuildingTypes.State.INTACT, side, false,
					BuildingArt.Lean.NONE, size)
			assert_eq(img.get_size(), size * BuildingArt.CELL, "obrys %s" % size)
			seen[img.get_data()] = true
			for y in img.get_height():
				for x in img.get_width():
					var px := img.get_pixel(x, y)
					if px.a > 0.0 and not allowed.has(px.to_rgba32()):
						assert_true(false, "kolor spoza palety: poziom %d (%d, %d) %s" % [level, x, y, px])
						return true
	assert_eq(seen.size(), 60, "15 poziomów × 4 boki: każdy rysunek inny")
	var states := {}
	for state in BuildingTypes.State.size():
		states[BuildingArt.make_image(K.BARBICAN, 18, state, BuildingTypes.S).get_data()] = true
	assert_eq(states.size(), BuildingTypes.State.size(), "stany zniszczeń różne")
	return true


func test_server_knows_the_barbican() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("\"65\": [80, 150, 40, 0]"), "koszt")
	assert_true(sql.contains("\"65\": \"O12\""), "technologia")
	assert_true(sql.contains("b.kind in (43, 44, 62, 64, 65) and b.level between 1 and 15"), "od poziomu 16")
	assert_true(sql.contains("where b.kind = 65) > 1"), "jeden na zamek")
	return true
