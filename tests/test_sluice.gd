extends TestCase
## Śluza (#1273, ADR 0196): budynek 2×2 epoki IV po O10, jeden na zamek, bokiem przy Fosie zalewowej. Póki stoi, atakujący
## z bronią na proch nie strzela w wodzie i jeszcze 3,0–5,8 s po wyjściu (zależnie od poziomu), tylko bije wręcz. Kładka
## Cieśli chroni proch, a zburzona Śluza kończy efekt. Serwer zna te same liczby (migracja `*_sluice.sql`).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20270506100000_sluice.sql"


func _castle() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 16)
	grid.place(grid.keep_spot(64), K.KEEP, 16)
	return grid


## Lewy górny róg wolnego miejsca 2×2 z wolnym pasem 2 kratek dookoła.
func _spot(grid: BuildGrid) -> Vector2i:
	var c := DefensePlan.keep_center(grid)
	for ring in range(6, 24):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				var p := c + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == ring and _free(grid, Rect2i(p - Vector2i(2, 2), Vector2i(6, 6))):
					return p
	return Vector2i(-1, -1)


func _free(grid: BuildGrid, area: Rect2i) -> bool:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if not grid.can_place(Rect2i(x, y, 1, 1), K.WATER_MOAT):
				return false
	return true


## Zamek ze Śluzą poziomu `level` i dwiema kratkami fosy pod nią; `level` 0: sama fosa.
func _with_sluice(level: int) -> Array:
	var grid := _castle()
	var p := _spot(grid)
	for dx in 2:
		grid.place(Rect2i(p + Vector2i(dx, 2), Vector2i.ONE), K.WATER_MOAT, 16)
	var id := grid.place(Rect2i(p, Vector2i(2, 2)), K.SLUICE, level) if level > 0 else 0
	return [grid, p + Vector2i(0, 2), id]


func _battle(grid: BuildGrid, attackers: Array, defenders: Array, seed_value: int = 1273) -> Battle:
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
	assert_eq(K.SLUICE, 64, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.NAMES[K.SLUICE], "Śluza", "nazwa")
	assert_eq(BuildingTypes.size_of(K.SLUICE), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.SLUICE), BuildingTypes.Category.DEFENSE, "w Umocnieniach")
	assert_true(BuildingTypes.BUILD_BAR.has(K.SLUICE), "na pasku budowy")
	assert_true(BuildingTypes.one_per_castle(K.SLUICE), "jedna na zamek")
	assert_true(not BuildingTypes.is_passable(K.SLUICE), "zasłania drogę i da się ją zburzyć")
	assert_true(not BuildingTypes.is_wooden_at(K.SLUICE, 16), "nie płonie")
	assert_eq(BuildConfig.start_level(K.SLUICE), 16, "od IV.1")
	assert_eq(BuildConfig.required_tech(K.SLUICE), "O10", "po O10, jak Fosa zalewowa")
	assert_eq(BuildConfig.cost(K.SLUICE, 16), [9300, 11160, 3720, 0] as Array[int], "koszt IV.1")
	assert_eq(BuildConfig.time_ms(K.SLUICE, 16), 99000000, "czas IV.1")
	assert_true(BattleConfig.building_hp(K.SLUICE, 16) > 0, "ma wytrzymałość")
	return true


func test_stands_only_beside_flooded_moat() -> bool:
	var sides := {BuildingTypes.S: Vector2i(0, 2), BuildingTypes.E: Vector2i(2, 1),
			BuildingTypes.W: Vector2i(-1, 0), BuildingTypes.N: Vector2i(1, -1)}
	for side: int in sides:
		var grid := _castle()
		var p := _spot(grid)
		var rect := Rect2i(p, Vector2i(2, 2))
		assert_eq(grid.place(rect, K.SLUICE, 16), 0, "bez fosy nie")
		var cell := p + (sides[side] as Vector2i)
		grid.place(Rect2i(cell, Vector2i.ONE), K.DRY_MOAT, 16)
		assert_eq(grid.place(rect, K.SLUICE, 16), 0, "przy suchym rowie nie")
		grid.remove(grid.building_at(cell))
		grid.place(Rect2i(cell, Vector2i.ONE), K.WATER_MOAT, 16)
		var id := grid.place(rect, K.SLUICE, 16)
		assert_true(id != 0, "bokiem przy fosie tak: %d" % side)
		assert_eq(grid.wall_mask(id), side, "kanał biegnie do fosy")
	var corner := _castle()
	var q := _spot(corner)
	corner.place(Rect2i(q + Vector2i(2, 2), Vector2i.ONE), K.WATER_MOAT, 16)
	assert_eq(corner.place(Rect2i(q, Vector2i(2, 2)), K.SLUICE, 16), 0, "na ukos nie")
	return true


func test_order() -> bool:
	var setup := _with_sluice(0)
	var grid := setup[0] as BuildGrid
	var cell := (setup[1] as Vector2i) - Vector2i(0, 2)
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	var q := BuildQueue.new()
	assert_eq(q.order_build(grid, e, cell, K.SLUICE, T0, _research([])), BuildQueue.Result.NEEDS_TECH, "bez O10 nie")
	assert_eq(q.order_build(grid, e, cell, K.SLUICE, T0, _research(["O10"])), BuildQueue.Result.OK, "z O10 tak")
	assert_eq(q.orders[0].level, 16, "od razu na IV.1")
	assert_eq(q.order_build(grid, e, cell, K.SLUICE, T0, _research(["O10"])), BuildQueue.Result.ONE_PER_CASTLE, "druga nie")
	return true


func test_wet_time_grows_with_level() -> bool:
	assert_eq(BattleConfig.wet_powder_ticks(16), BattleConfig.TICK_HZ * 3, "IV.1: 3,0 s")
	for level in range(17, 31):
		assert_eq(BattleConfig.wet_powder_ticks(level) - BattleConfig.wet_powder_ticks(level - 1), BattleConfig.TICK_HZ / 5,
				"poziom %d: o 0,2 s dłużej" % level)
	assert_eq(BattleConfig.wet_powder_ticks(30), BattleConfig.TICK_HZ * 58 / 10, "VI.5: 5,8 s")
	return true


## Każdy strzelec z prochem moczy go w wodzie, a po wyjściu schnie on dokładnie tyle, ile mówi poziom.
func test_soaks_and_dries() -> bool:
	for unit in BattleConfig.WET_POWDER_UNITS:
		var setup := _with_sluice(20)
		var c := setup[1] as Vector2i
		var b := _battle(setup[0] as BuildGrid, [[unit, 1]], [])
		var f := _first(b, SIDE.ATTACKER)
		var reach := b.range_of(f)
		_put(f, c)
		b._soak(f)
		var ticks := BattleConfig.wet_powder_ticks(20)
		assert_eq(f.wet, ticks, "w wodzie mokry")
		assert_eq(b.range_of(f), 1, "tylko wręcz")
		_put(f, c + Vector2i(0, 1))
		for i in ticks - 1:
			b._soak(f)
		assert_eq(f.wet, 1, "tick przed końcem jeszcze mokry")
		b._soak(f)
		assert_eq(b.range_of(f), reach, "po czasie strzela jak przedtem")
	return true


func test_who_stays_dry() -> bool:
	var setup := _with_sluice(16)
	var grid := setup[0] as BuildGrid
	var c := setup[1] as Vector2i
	for unit: int in [U.ARCHER, U.CROSSBOWMAN, U.AXE_WARRIOR]:
		var b := _battle(grid, [[unit, 1]], [])
		var f := _first(b, SIDE.ATTACKER)
		_put(f, c)
		b._soak(f)
		assert_eq(f.wet, 0, "bez prochu: bez zmian")
	for unit in BattleConfig.ARTILLERY:
		assert_true(not BattleConfig.WET_POWDER_UNITS.has(unit), "działa strzelają dalej")
	var d := _battle(grid, [[U.MUSKETEER, 1]], [[U.MUSKETEER, 1]])
	var own := _first(d, SIDE.DEFENDER)
	_put(own, c)
	d._soak(own)
	assert_eq(own.wet, 0, "obrońca ma suchy proch")
	var foe := _first(d, SIDE.ATTACKER)
	_put(foe, c)
	d.bridges[c] = true
	d._soak(foe)
	assert_eq(foe.wet, 0, "kładka Cieśli chroni proch")
	var plain := _with_sluice(0)
	var bare := _battle(plain[0] as BuildGrid, [[U.MUSKETEER, 1]], [])
	assert_eq(bare.sluice, 0, "bez Śluzy fosa nie moczy prochu")
	return true


func test_destroyed_sluice_stops_soaking() -> bool:
	var setup := _with_sluice(16)
	var b := _battle(setup[0] as BuildGrid, [[U.MUSKETEER, 1]], [])
	var f := _first(b, SIDE.ATTACKER)
	_put(f, setup[1] as Vector2i)
	b._soak(f)
	assert_true(f.wet > 0, "Śluza stoi: mokry")
	var s := b.structures[int(setup[2])]
	s.hp = 0
	b._destroy(s)
	b._soak(f)
	assert_eq(f.wet, 0, "po zburzeniu strzela od razu")
	for i in BattleConfig.TICK_HZ:
		b.step()
	return true


## Kolba zadaje połowę obrażeń strzału, a Hajduk bije szablą jak zawsze i zachowuje salwę.
func test_wet_fights_hand_to_hand() -> bool:
	var setup := _with_sluice(16)
	var b := _battle(setup[0] as BuildGrid, [[U.MUSKETEER, 1]], [[U.AXE_WARRIOR, 1]])
	var f := _first(b, SIDE.ATTACKER)
	var enemy := _first(b, SIDE.DEFENDER)
	var dry := b.unit_damage(f, enemy)
	f.wet = 10
	assert_true(b.unit_damage(f, enemy) < dry, "kolba słabsza od strzału")
	assert_eq(Battle.wet_melee(U.MUSKETEER, 40), 20, "50%")
	assert_eq(Battle.wet_melee(U.HAJDUK, 40), 40, "szabla bez zmian")
	var h := _battle(setup[0] as BuildGrid, [[U.HAJDUK, 1]], [[U.AXE_WARRIOR, 1]])
	var hajduk := _first(h, SIDE.ATTACKER)
	var target := _first(h, SIDE.DEFENDER)
	var reach := h.range_of(hajduk)
	_put(hajduk, setup[1] as Vector2i)
	_put(target, (setup[1] as Vector2i) + Vector2i(0, 1))
	hajduk.wet = 10
	hajduk.cooldown = 0
	var hp := target.hp
	h._strike_unit(hajduk, target)
	assert_true(target.hp < hp, "cios wręcz z wody trafia")
	assert_true(not hajduk.charged, "salwa zostaje")
	hajduk.wet = 0
	assert_eq(h.range_of(hajduk), reach, "po wyschnięciu ma salwę")
	return true


## Fosa pod samym murem: oddział z mokrym prochem nie stoi bezczynnie, tylko bije to, co ma obok.
func test_no_deadlock_in_the_moat() -> bool:
	var setup := _with_sluice(16)
	var b := _battle(setup[0] as BuildGrid, [[U.MUSKETEER, 1]], [])
	var f := _first(b, SIDE.ATTACKER)
	var s := b.structures[int(setup[2])]
	var hp := s.hp
	for i in BattleConfig.TICK_HZ * 10:
		_put(f, setup[1] as Vector2i)
		b._soak(f)
		if f.cooldown > 0:
			f.cooldown -= 1
		b._strike_structure(f, s)
	assert_true(f.wet > 0 and s.hp < hp, "bije Śluzę kolbą, stojąc w wodzie")
	return true


func test_deterministic() -> bool:
	var sums: Array[int] = []
	for level: int in [18, 18, 0]:
		var setup := _with_sluice(level)
		var b := _battle(setup[0] as BuildGrid, [[U.MUSKETEER, 4], [U.HAJDUK, 4]], [[U.ARCHER, 3]], 77)
		for f in b.fighters:
			if f.side == SIDE.ATTACKER:
				_put(f, setup[1] as Vector2i)
		b.run(BattleConfig.TICK_HZ * 40)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	assert_true(sums[0] != sums[2], "Śluza zmienia bitwę")
	return true


func test_art_each_level_side_and_state() -> bool:
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.AGE_IV + Palette.AGE_V + Palette.AGE_VI \
			+ Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN:
		allowed[col.to_rgba32()] = true
	var seen := {}
	for level in range(16, 31):
		for side: int in [BuildingTypes.N, BuildingTypes.E, BuildingTypes.S, BuildingTypes.W]:
			var img := BuildingArt.make_image(K.SLUICE, level, BuildingTypes.State.INTACT, side)
			assert_eq(img.get_size(), Vector2i(16, 16), "2×2 kratki")
			seen[img.get_data()] = true
			for y in 16:
				for x in 16:
					var px := img.get_pixel(x, y)
					if px.a > 0.0 and not allowed.has(px.to_rgba32()):
						assert_true(false, "kolor spoza palety: poziom %d (%d, %d) %s" % [level, x, y, px])
						return true
	assert_eq(seen.size(), 60, "15 poziomów × 4 boki: każdy rysunek inny")
	var states := {}
	for state in BuildingTypes.State.size():
		states[BuildingArt.make_image(K.SLUICE, 20, state, BuildingTypes.S).get_data()] = true
	assert_eq(states.size(), BuildingTypes.State.size(), "stany zniszczeń różne")
	return true


func test_server_knows_the_sluice() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("\"64\": [100, 120, 40, 0]"), "koszt")
	assert_true(sql.contains("\"64\": \"O10\""), "technologia")
	assert_true(sql.contains("b.kind in (43, 44, 62, 64) and b.level between 1 and 15"), "od poziomu 16")
	assert_true(sql.contains("where b.kind = 64) > 1"), "jedna na zamek")
	return true
