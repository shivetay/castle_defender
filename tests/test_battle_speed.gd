extends TestCase
## Skróty, które przyspieszają symulację (L37, L38), dają dokładnie to, co pełne przeszukanie: inaczej telefon i serwer
## policzyłyby inną bitwę niż starsza wersja gry z tym samym `sim_version`.

const WinRate := preload("res://tools/win_rate.gd")
const SIDE := Battle.Side
const SIZE := 24


func test_areas_match_paths() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, SIZE, SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y in SIZE:
		for x in SIZE:
			grid.set_point_solid(Vector2i(x, y), rng.randi_range(0, 99) < 45)
	var areas := PathAreas.new(grid, SIZE)
	var wrong := 0
	var joined := 0
	for i in 40:
		for k in 60:
			var from := Vector2i(rng.randi_range(0, SIZE - 1), rng.randi_range(0, SIZE - 1))
			var to := Vector2i(rng.randi_range(0, SIZE - 1), rng.randi_range(0, SIZE - 1))
			if from == to:
				continue
			var path := not grid.get_id_path(from, to).is_empty()
			joined += 1 if path else 0
			wrong += 1 if path != areas.connected(from, to) else 0
		var hole := Rect2i(rng.randi_range(0, SIZE - 2), rng.randi_range(0, SIZE - 2), 2, 1)
		for x in range(hole.position.x, hole.end.x):
			grid.set_point_solid(Vector2i(x, hole.position.y), false)
		areas.open(hole)
	assert_eq(wrong, 0, "obszary mówią to samo co szukanie drogi")
	assert_true(joined > 100 and joined < 2300, "są pary z drogą i bez drogi: %d" % joined)
	assert_eq(areas.area(Vector2i(-1, 0)), 0, "poza mapą")
	return true


## Co 20 kroków bitwy z działami, basztami i konnicą porównuje skróty z przejrzeniem wszystkich jednostek i budynków.
func test_shortcuts_match_full_search() -> bool:
	var engaged := 0
	var aimed := 0
	for age: int in [2, 4]:
		var b := WinRate.battle_of(age, "duzy", "artyleria", 120, 0)
		while b.winner == Battle.Winner.NONE and b.tick < 2400:
			b.step()
			if b.tick % 20 != 0:
				continue
			for f in b.fighters:
				if not f.alive():
					continue
				if b._engaged(f):
					engaged += 1
					var near := b._enemy_for(f)
					assert_true(near != null and b._in_range(f, near.x, near.y, b.range_of(f)), "ma kogo bić w zasięgu")
				if f.side == SIDE.ATTACKER and Battle._aims(f.unit):
					aimed += 1
					assert_eq(b.artillery_target(f), _nearest_target(b, f), "cel działa")
				if f.side == SIDE.DEFENDER:
					assert_eq(b._field_enemy(f), _nearest_in_field(b, f), "wróg przy posterunku")
	assert_true(engaged > 50 and aimed > 50, "skróty były w użyciu: %d, %d" % [engaged, aimed])
	return true


## Najbliższy mur, brama i drewno z list celów (L38) to te same budynki co z przejrzenia całego zamku.
func test_building_lists_match_full_search() -> bool:
	var found := 0
	for age: int in [1, 3]:
		var b := WinRate.battle_of(age, "duzy", "piechota", 120, 0)
		while b.winner == Battle.Winner.NONE and b.tick < 1200:
			b.step()
			if b.tick % 100 != 0:
				continue
			for f in b.fighters:
				var wall := _nearest_building(b, f, func(s: Battle.Structure) -> bool: return BuildingTypes.is_wall_line(s.kind), true)
				var gate := _nearest_building(b, f, func(s: Battle.Structure) -> bool: return s.kind == BuildingTypes.Kind.GATE, false)
				var wood := _nearest_building(b, f, func(s: Battle.Structure) -> bool:
					return s.burning == 0 and BuildingTypes.is_wooden_at(s.kind, s.level), true)
				assert_true(b._nearest_wall(f) == wall, "mur, krok %d" % b.tick)
				assert_true(b._nearest_gate(f) == gate, "brama, krok %d" % b.tick)
				assert_true(b._nearest_wood(f) == wood, "drewno, krok %d" % b.tick)
				found += 1 if wall != null and gate != null and wood != null else 0
	assert_true(found > 50, "było czego szukać: %d" % found)
	return true


## Załoga, która nie ma nic do roboty, pomija swoją logikę (`_resting`, L38). Bitwa, w której nikt jej nie pomija, idzie
## krok w krok tak samo.
func test_resting_guards_change_nothing() -> bool:
	var rested := 0
	for age: int in [2, 4, 5]:
		var fast := WinRate.battle_of(age, "duzy", "piechota", 120, 0)
		var full := WinRate.battle_of(age, "duzy", "piechota", 120, 0)
		while fast.winner == Battle.Winner.NONE and fast.tick < 1500:
			for f in full.fighters:
				f.rest_ring = 0
			fast.step()
			full.step()
			for f in fast.fighters:
				rested += 1 if f.rest_ring > 0 else 0
			if fast.tick % 50 == 0:
				assert_eq(fast.checksum(), full.checksum(), "epoka %d, krok %d" % [age, fast.tick])
		assert_eq(fast.checksum(), full.checksum(), "epoka %d, koniec" % age)
	assert_true(rested > 1000, "załoga odpoczywała: %d" % rested)
	return true


## Zasięg liczony raz na rodzaj zmienia się z badaniami.
func test_range_follows_research() -> bool:
	var b := WinRate.battle_of(2, "maly", "piechota", 60, 0)
	var f := b.fighters[0]
	f.unit = UnitTypes.Unit.ARCHER
	var plain := b.range_of(f)
	var research := Research.new()
	research.done["A2"] = true
	b.apply_research(f.side, research)
	assert_true(b.range_of(f) > plain, "A2 wydłuża zasięg także po pierwszym pytaniu")
	return true


func _nearest_target(b: Battle, f: Battle.Fighter) -> Battle.Structure:
	var best: Battle.Structure = null
	for id: int in b.structures:
		var s := b.structures[id]
		if s.hp > 0 and b._artillery_wants(f.unit, s) and b._rect_in_range(f, s.rect, b.range_of(f)) \
				and (best == null or b._rect_dist2(f, s.rect) < b._rect_dist2(f, best.rect)):
			best = s
	return best


func _nearest_in_field(b: Battle, f: Battle.Fighter) -> Battle.Fighter:
	var area := Rect2i(f.post, Vector2i.ONE).grow(BattleConfig.FIELD_RADIUS)
	var best: Battle.Fighter = null
	for o in b.fighters:
		if o.side != f.side and o.alive() and o.aboard == 0 and area.has_point(o.cell()) \
				and (best == null or Battle._dist2(f.x, f.y, o.x, o.y) < Battle._dist2(f.x, f.y, best.x, best.y)):
			best = o
	return best


func _nearest_building(b: Battle, f: Battle.Fighter, wanted: Callable, center: bool) -> Battle.Structure:
	var best: Battle.Structure = null
	var best_d := 0
	for id: int in b.structures:
		var s := b.structures[id]
		if s.hp <= 0 or not wanted.call(s):
			continue
		var at := Battle._rect_center_sub(s.rect) if center else s.rect.position * BattleConfig.SUB
		var d := Battle._dist2(f.x, f.y, at.x, at.y)
		if best == null or d < best_d:
			best = s
			best_d = d
	return best
