extends TestCase
## Zasięg na planie ataku i obrony (#730): kratki w zasięgu liczy ten sam model co bitwa
## (Battle._in_range dla jednostek, Battle._tower_act i tower_range dla wież).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const T := DefensePlan.Task
const SIDE := Battle.Side


func _castle() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 1)
	grid.place(grid.keep_spot(64), K.KEEP, 1)
	return grid


func _spot(grid: BuildGrid, kind: int, from: Vector2i = Vector2i(-1, -1)) -> Rect2i:
	var c := DefensePlan.keep_center(grid) if from.x < 0 else from
	for ring in range(3, 12):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var r := Rect2i(c + Vector2i(dx, dy), BuildingTypes.size_of(kind))
				if grid.can_place(r, kind) and DefensePlan.zone(grid).encloses(r):
					return r
	return Rect2i()


func _battle(grid: BuildGrid, attackers: Array, defenders: Array, orders: Array[DefensePlan.Order] = []) -> Battle:
	return Battle.for_castle_squads(grid, attackers, defenders, BotCastle.edge_road(grid.terrain), 5, null, orders)


## Kratki, których środek `f` sięga według bitwy (Battle._in_range).
func _battle_cells(b: Battle, f: Battle.Fighter, cells: int, size: int) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for y in size:
		for x in size:
			var o := Battle.cell_origin(Vector2i(x, y))
			if b._in_range(f, o.x, o.y, cells):
				out[Vector2i(x, y)] = true
	return out


func _as_set(cells: Array[Vector2i]) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for c in cells:
		out[c] = true
	return out


func test_reach_cells_match_battle_range() -> bool:
	var grid := _castle()
	var b := _battle(grid, [[U.ARCHER, 1]], [])
	var f := b.fighters[0]
	for at: Vector2i in [Vector2i(10, 12), Vector2i(0, 0), Vector2i(63, 40)]:
		var o := Battle.cell_origin(at)
		f.x = o.x
		f.y = o.y
		for cells: int in [1, 3, 6, 8]:
			var got := _as_set(Battle.reach_cells(o, cells, grid.terrain.size))
			assert_eq(got, _battle_cells(b, f, cells, grid.terrain.size), "kratki w zasięgu %d z %s" % [cells, at])
	return true


func test_reach_cells_deterministic_and_clipped() -> bool:
	var a := Battle.reach_cells(Battle.cell_origin(Vector2i(1, 1)), 6, 64)
	var b := Battle.reach_cells(Battle.cell_origin(Vector2i(1, 1)), 6, 64)
	assert_eq(a, b, "ten sam punkt i zasięg dają te same kratki")
	for c in a:
		assert_true(c.x >= 0 and c.y >= 0 and c.x < 64 and c.y < 64, "kratka %s na mapie" % c)
	assert_true(a.has(Vector2i(1, 1)), "własna kratka w zasięgu")
	assert_true(a.has(Vector2i(7, 1)), "6 kratek w bok")
	assert_true(not a.has(Vector2i(8, 1)), "7 kratek w bok poza zasięgiem")
	assert_true(not a.has(Vector2i(6, 6)), "po skosie euklidesowo, nie w kwadracie")
	return true


func test_tower_reach_matches_battle() -> bool:
	var grid := _castle()
	var tr := _spot(grid, K.TOWER)
	var tower := grid.place(tr, K.TOWER, 1)
	assert_eq(Battle.planned_tower_range(grid, tower), BattleConfig.TOWER_RANGE, "wieża bez Kopca")
	var side := Rect2i(tr.position + Vector2i(2, 0), Vector2i(2, 2))
	if not grid.can_place(side, K.MOUND):
		side = Rect2i(tr.position - Vector2i(2, 0), Vector2i(2, 2))
	var mound := grid.place(side, K.MOUND, 1)
	grid.upgrade(mound)
	grid.upgrade(mound)
	var b := _battle(grid, [[U.TRACKER, 1]], [])
	var s: Battle.Structure = b.structures[tower]
	assert_eq(Battle.planned_tower_range(grid, tower), b.tower_range(s), "zasięg wieży z Kopcem jak w bitwie")
	assert_eq(Battle.structure_origin(tr), Vector2i((tr.position.x * 2 + tr.size.x) * BattleConfig.SUB / 2,
			(tr.position.y * 2 + tr.size.y) * BattleConfig.SUB / 2), "środek wieży jak w _tower_act")
	var reach := DefensePanel.tower_reach(grid)
	assert_true(reach.has(tr.get_center()), "kratka wieży w zasięgu wież")
	var far := tr.position + Vector2i(BattleConfig.TOWER_RANGE + 6, 0)
	assert_true(not reach.has(far), "kratka daleko od wieży poza zasięgiem")
	return true


func test_post_range_bonus_like_wall_station() -> bool:
	var grid := _castle()
	var tr := _spot(grid, K.TOWER)
	grid.place(tr, K.TOWER, 1)
	var on_tower := Battle.post_range_bonus(grid, tr.position, U.ARCHER, T.HOLD)
	assert_eq(on_tower, Battle.station_range_bonus(K.TOWER), "łucznik na wieży z premią wieży")
	assert_eq(Battle.post_range_bonus(grid, tr.position, U.ARCHER, T.PATROL), 0, "patrol nie stoi na wieży")
	assert_eq(Battle.post_range_bonus(grid, tr.position, U.SPEARMAN, T.HOLD), 0, "piechota bez premii")
	var grass := DefensePlan.keep_center(grid) + Vector2i(0, -6)
	while grid.building_at(grass) != 0:
		grass.y -= 1
	assert_eq(Battle.post_range_bonus(grid, grass, U.ARCHER, T.HOLD), 0, "na trawie bez premii")
	# donżon (review #733): strzelec na nim ma premię donżonu jak w _wall_station / _wall_act
	var keep_cell := grid.buildings[grid.keep_id()].position
	assert_eq(Battle.post_range_bonus(grid, keep_cell, U.ARCHER, T.KEEP), Battle.station_range_bonus(K.KEEP),
			"łucznik na donżonie z premią donżonu")
	assert_eq(Battle.post_range_bonus(grid, keep_cell, U.SPEARMAN, T.KEEP), 0, "piechota na donżonie bez premii")
	var ok := DefensePlan.Order.new()
	ok.task = T.HOLD
	ok.post = keep_cell
	var bk := _battle(grid, [[U.TRACKER, 1]], [[U.ARCHER, 1]], [ok] as Array[DefensePlan.Order])
	for g in bk.fighters:
		if g.side == SIDE.DEFENDER:
			assert_true(g.wall == grid.keep_id(), "łucznik z posterunkiem na donżonie stoi na nim w bitwie")
	# Łucznik z Obroną odcinka na wieży: w bitwie stoi na niej i sięga range_of + premia
	var o := DefensePlan.Order.new()
	o.task = T.HOLD
	o.post = tr.position
	var b := _battle(grid, [[U.TRACKER, 1]], [[U.ARCHER, 1]], [o] as Array[DefensePlan.Order])
	var f: Battle.Fighter = null
	for g in b.fighters:
		if g.side == SIDE.DEFENDER:
			f = g
	assert_true(f != null and f.wall != 0, "łucznik na stanowisku")
	assert_eq(b.range_of(f) + on_tower, DefensePanel.unit_reach(U.ARCHER, null) + on_tower, "zasięg jak w bitwie")
	return true


func test_squad_reach_on_defence() -> bool:
	var grid := _castle()
	var plan := DefensePlan.new()
	var post := DefensePlan.keep_center(grid) + Vector2i(0, -6)
	while grid.building_at(post) != 0:
		post.y -= 1
	assert_true(DefensePanel.squad_reach(grid, plan, U.ARCHER, 7, null).is_empty(), "bez posterunku bez zasięgu")
	plan.set_post(7, post)
	var got := DefensePanel.squad_reach(grid, plan, U.ARCHER, 7, null)
	assert_eq(got, Battle.reach_cells(Battle.cell_origin(post), UnitTypes.attack_range(U.ARCHER), grid.terrain.size),
			"zasięg łucznika z posterunku")
	plan.set_post(8, post)
	assert_true(DefensePanel.squad_reach(grid, plan, U.SPEARMAN, 8, null).is_empty(), "piechota bez zasięgu strzału")
	var a2 := Research.new()
	a2.done["A2"] = true
	assert_true(DefensePanel.squad_reach(grid, plan, U.ARCHER, 7, a2).size() > got.size(), "A2: łucznik dalej")
	return true


func test_attack_hold_reach() -> bool:
	var a2 := Research.new()
	a2.done["A2"] = true
	var hold := Vector2i(20, 20)
	var base := AttackPlanner.hold_reach(hold, U.ARCHER, null, 64)
	assert_eq(base, Battle.reach_cells(Battle.cell_origin(hold), UnitTypes.attack_range(U.ARCHER), 64), "zasięg z postoju")
	assert_true(AttackPlanner.hold_reach(hold, U.ARCHER, a2, 64).size() > base.size(), "A2 atakującego")
	assert_true(AttackPlanner.hold_reach(AttackPlan.NO_TARGET, U.ARCHER, null, 64).is_empty(), "bez postoju nic")
	assert_true(AttackPlanner.hold_reach(hold, U.SPEARMAN, null, 64).is_empty(), "piechota nic")
	return true


func test_defence_range_toggle() -> bool:
	var p := DefensePanel.new()
	assert_true(not p.show_tower_reach, "domyślnie bez zasięgu wież")
	var view := Vector2(320, 180)
	var r := DefensePanel.reach_rect(Hud.CORNER_INSET)
	assert_eq(DefensePanel.target_at(r.get_center(), view, Hud.CORNER_INSET, 320 - Hud.CORNER_INSET, 3, 0),
			DefensePanel.Target.REACH, "przycisk Zasięg")
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_true(r.end.y < DefensePanel.panel_rect(view, Hud.CORNER_INSET, 320 - Hud.CORNER_INSET).position.y,
			"nad dolnym panelem")
	p.free()
	return true
