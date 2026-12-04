extends TestCase
## Baszta okrągła (#444, O8): baszta 2×2 epoki III, stawiana od poziomu 11 po O8, w linii muru jak Baszta
## czworoboczna. Odporniejsza (wytrzymałość ×300%), a w swoim zasięgu najpierw bije wrogów pod murem
## (brak martwego pola): priorytet gracza (#20) → wróg pod murem → najbliższy. Rysunek: 5 poziomów i 4 stany
## z palet. Serwer zna te same liczby (migracja `*_round_tower.sql`).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := EconomyConfig.Res
const SIDE := Battle.Side
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261202130000_round_tower.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


func _castle() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 11)
	grid.place(grid.keep_spot(64), K.KEEP, 11)
	return grid


## Lewy górny róg pola 12×8 kratek, na którym każda kratka jest wolna (baszta, odcinek muru i miejsce
## dla atakujących wokół), najbliżej donżonu.
func _field(grid: BuildGrid) -> Vector2i:
	var c := DefensePlan.keep_center(grid)
	for ring in range(6, 28):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var p := c + Vector2i(dx, dy)
				var ok := true
				for y in range(-3, 5):
					for x in range(-3, 9):
						ok = ok and grid.can_place(Rect2i(p + Vector2i(x, y), Vector2i.ONE), K.RAMPART)
				if ok:
					return p
	return Vector2i(-1, -1)


## Baszta rodzaju `kind` w `p` (2×2) i Mur kurtynowy od jej prawego boku na 5 kratek w prawo.
func _tower_with_wall(kind: int) -> Array:
	var grid := _castle()
	var p := _field(grid)
	grid.place(Rect2i(p, Vector2i(2, 2)), kind, 11)
	for x in range(2, 7):
		grid.place(Rect2i(p + Vector2i(x, 0), Vector2i.ONE), K.PALISADE, 11)
	return [grid, p]


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _side(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _battle(grid: BuildGrid, attackers: Array, defenders: Array, seed_value: int = 5) -> Battle:
	return Battle.for_castle_squads(grid, attackers, defenders, BotCastle.edge_road(grid.terrain), seed_value)


func _tower_of(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


## Bitwa z basztą `kind` i dwoma atakującymi: pierwszy na otwartym polu bliżej baszty, drugi dalej, pod murem.
## Zwraca [bitwa, baszta, na polu, pod murem].
func _duel(kind: int, attackers: Array) -> Array:
	var setup := _tower_with_wall(kind)
	var grid: BuildGrid = setup[0]
	var p: Vector2i = setup[1]
	var b := _battle(grid, attackers, [[U.ARCHER, 1]])
	var atk := _side(b, SIDE.ATTACKER)
	var open := atk[0]
	var foot := atk[1]
	_put(open, p + Vector2i(-2, 3))  # 3,5 kratki od środka baszty, nie styka się z murem ani basztą
	_put(foot, p + Vector2i(6, -1))  # ok. 5,7 kratki od środka, przy ostatnim odcinku muru
	return [b, _tower_of(b, kind), open, foot]


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.ROUND_TOWER], "Baszta okrągła", "nazwa")
	assert_eq(K.ROUND_TOWER, K.PLATFORM + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.size_of(K.ROUND_TOWER), Vector2i(2, 2), "2×2 jak Baszta czworoboczna")
	assert_eq(BuildingTypes.category(K.ROUND_TOWER), BuildingTypes.Category.DEFENSE, "w Umocnieniach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.ROUND_TOWER), BuildingTypes.BUILD_BAR.find(K.TOWER) + 1,
			"na pasku budowy za Wieżą")
	assert_eq(BuildConfig.start_level(K.ROUND_TOWER), Ages.total_level(2, 1), "od poziomu 1 epoki III")
	assert_true(BuildingTypes.has_levels(K.ROUND_TOWER), "ulepsza się do III.5")
	assert_eq(BuildConfig.required_tech(K.ROUND_TOWER), "O8", "po O8")
	assert_eq(BuildConfig.cost(K.ROUND_TOWER, 11), [4160, 1920, 1280, 0] as Array[int], "koszt III.1")
	assert_eq(BuildConfig.time_ms(K.ROUND_TOWER, 11), 60 * 550 * 1000, "czas III.1: 9 h 10 min")
	assert_eq(BuildConfig.time_ms(K.ROUND_TOWER, 15), 60 * 1350 * 1000, "czas III.5: 22,5 h")
	assert_true(not BuildingTypes.is_wooden_at(K.ROUND_TOWER, 11), "z kamienia: bez premii topora i ognia")
	assert_true(BuildingTypes.is_tower(K.ROUND_TOWER) and BuildingTypes.is_tower(K.TOWER), "obie to baszty")
	assert_true(not BuildingTypes.is_tower(K.KEEP), "donżon nie jest basztą w linii muru")
	assert_true(BuildingTypes.connects(K.PALISADE, K.ROUND_TOWER), "mur łączy się z basztą okrągłą")
	assert_true(BuildGrid.replaces_walls(K.ROUND_TOWER) and BuildGrid.is_fort_anchor(K.ROUND_TOWER), "stoi w linii muru")
	assert_eq(BattleConfig.building_hp(K.ROUND_TOWER, 11) * 250, BattleConfig.building_hp(K.TOWER, 11) * 300,
			"wytrzymałość ×300% zamiast ×250%")
	assert_true(Strength.fort_power(K.ROUND_TOWER, 11) > Strength.fort_power(K.TOWER, 11), "silniejsza w Sile celu")
	assert_eq(Battle.station_range_bonus(K.ROUND_TOWER), BattleConfig.TOWER_STATION_RANGE_BONUS,
			"strzelcy na niej strzelają dalej jak z baszty")
	assert_true(CastleDoctrine.walls_bonus(K.ROUND_TOWER), "doktryna Murów obejmuje basztę okrągłą")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.ROUND_TOWER]) <= PixelFont.text_width("Wytwórca zbroi"),
			"napis na kafelku się mieści")
	assert_true(not TechTree.effect("O8").contains("efekt wkrótce"), "O8 ma już efekt")
	return true


func test_order_needs_o8_and_age_three() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := _castle()
	var manor_id := 0
	for id: int in grid.kinds:
		if grid.kinds[id] == K.MANOR:
			manor_id = id
	grid.levels[manor_id] = 10
	var cell := _field(grid)
	assert_true(cell.x >= 0, "jest miejsce na basztę")
	assert_eq(q.order_build(grid, e, cell, K.ROUND_TOWER, T0, _research(["G6", "O6"])),
			BuildQueue.Result.NEEDS_TECH, "bez O8 nie")
	assert_eq(q.order_build(grid, e, cell, K.ROUND_TOWER, T0, _research(["O8"])), BuildQueue.Result.NEEDS_MANOR,
			"Dwór w epoce II: nie")
	grid.levels[manor_id] = 11
	var before := e.amounts[R.STONE]
	assert_eq(q.order_build(grid, e, cell, K.ROUND_TOWER, T0, _research(["O8"])), BuildQueue.Result.OK,
			"Dwór w epoce III i O8: tak")
	assert_eq(q.orders[0].level, 11, "zlecenie od razu na III.1")
	assert_eq(before - e.amounts[R.STONE], 1920, "koszt III.1")
	return true


## Wróg pod murem: kratka styka się bokiem albo po skosie z żywym murem, bramą albo basztą.
func test_under_wall() -> bool:
	var d := _duel(K.ROUND_TOWER, [[U.AXE_WARRIOR, 2]])
	var b: Battle = d[0]
	assert_true(not b.under_wall(d[2]), "na otwartym polu nie")
	assert_true(b.under_wall(d[3]), "przy murze tak")
	return true


## Baszta okrągła bije najpierw wroga pod murem, choć inny stoi bliżej. Czworoboczna bije najbliższego.
func test_round_tower_hits_wall_foot_first() -> bool:
	var d := _duel(K.ROUND_TOWER, [[U.AXE_WARRIOR, 2]])
	var b: Battle = d[0]
	var s: Battle.Structure = d[1]
	var open: Battle.Fighter = d[2]
	var foot: Battle.Fighter = d[3]
	assert_true(s != null, "baszta okrągła w bitwie")
	assert_eq(s.max_hp, BattleConfig.building_hp(K.ROUND_TOWER, 11), "wytrzymałość z BattleConfig")
	assert_true(open != foot, "dwóch różnych atakujących")
	var open_hp := open.hp
	var foot_hp := foot.hp
	s.cooldown = 0
	b._tower_act(s)
	assert_eq(open.hp, open_hp, "bliższy na polu nietknięty")
	assert_true(foot.hp < foot_hp, "wróg pod murem trafiony")
	var sq := _duel(K.TOWER, [[U.AXE_WARRIOR, 2]])
	var sb: Battle = sq[0]
	var ss: Battle.Structure = sq[1]
	var s_open: Battle.Fighter = sq[2]
	var s_foot: Battle.Fighter = sq[3]
	var s_open_hp := s_open.hp
	var s_foot_hp := s_foot.hp
	ss.cooldown = 0
	sb._tower_act(ss)
	assert_true(s_open.hp < s_open_hp, "Baszta czworoboczna bije najbliższego")
	assert_eq(s_foot.hp, s_foot_hp, "czworoboczna nie wybiera wroga pod murem")
	return true


## Priorytet gracza (#20) wygrywa z ogniem flankującym.
func test_player_priority_first() -> bool:
	var d := _duel(K.ROUND_TOWER, [[U.ARCHER, 1], [U.AXE_WARRIOR, 1]])
	var b: Battle = d[0]
	var s: Battle.Structure = d[1]
	var open: Battle.Fighter = d[2]
	var foot: Battle.Fighter = d[3]
	assert_eq(UnitTypes.unit_class(open.unit), RecruitmentConfig.UnitClass.RANGED, "na polu stoi łucznik")
	b.tower_priority = DefensePlan.TowerPriority.RANGED
	var open_hp := open.hp
	var foot_hp := foot.hp
	s.cooldown = 0
	b._tower_act(s)
	assert_true(open.hp < open_hp, "łucznik z priorytetu trafiony")
	assert_eq(foot.hp, foot_hp, "wróg pod murem czeka")
	return true


## Ten sam zamek z basztą okrągłą, ta sama armia i seed: ten sam przebieg. Inny niż z basztą czworoboczną.
func test_deterministic() -> bool:
	var army := [[U.AXE_WARRIOR, 6], [U.ARCHER, 3]]
	var sums: Array[int] = []
	for run in 2:
		var b := _battle(_tower_with_wall(K.ROUND_TOWER)[0], army, [[U.ARCHER, 3]], 91)
		b.run(BattleConfig.TICK_HZ * 60)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	var sq := _battle(_tower_with_wall(K.TOWER)[0], army, [[U.ARCHER, 3]], 91)
	sq.run(BattleConfig.TICK_HZ * 60)
	assert_true(sq.checksum() != sums[0], "baszta okrągła i czworoboczna dają inny przebieg")
	return true


func test_art_each_level_and_state() -> bool:
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN:
		allowed[col.to_rgba32()] = true
	var seen := {}
	for level in range(11, 16):
		var img := BuildingArt.make_image(K.ROUND_TOWER, level, BuildingTypes.State.INTACT)
		assert_eq(img.get_size(), BuildingArt.make_image(K.TOWER, level, BuildingTypes.State.INTACT).get_size(),
				"poziom %d: rozmiar jak Baszta czworoboczna" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.ROUND_TOWER, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		for y in img.get_height():
			for x in img.get_width():
				var px := img.get_pixel(x, y)
				assert_true(px.a < 1.0 or allowed.has(px.to_rgba32()), "kolor z palety")
		assert_true(img.get_pixel(0, 0).a == 0.0, "poziom %d: okrągła, róg pusty" % level)
		assert_true(img.get_data() != BuildingArt.make_image(K.TOWER, level, BuildingTypes.State.INTACT).get_data(),
				"poziom %d: nie wygląda jak czworoboczna" % level)
	assert_eq(seen.size(), 5, "każdy poziom inny")
	assert_eq(BuildingArt.shadow_offset(K.ROUND_TOWER), Vector2i(3, 3), "długi cień jak wieże")
	assert_true(not BuildingArt.has_outline(K.ROUND_TOWER), "bez obrysu (łączy się z murem)")
	assert_true(not BuildingArt.can_lean(K.ROUND_TOWER), "nie jest przybudówką")
	assert_true(BuildingTextures.new().draw_building(K.ROUND_TOWER, 11) != null, "tekstura z cache")
	return true


func test_server_knows_round_tower() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("ROUND_TOWER = %d" % K.ROUND_TOWER), "rodzaj")
	var kinds := [K.CHARCOAL_BURNER, K.ORE_MINE, K.FORGE, K.ARMORER, K.CROSSBOW_WORKSHOP, K.WATER_MOAT, K.ROUND_TOWER]
	assert_true(sql.contains("b.kind in (%d, %d, %d, %d, %d, %d, %d) and b.level between 1 and 10" % kinds),
			"bez poziomów 1–10")
	assert_true(sql.contains("when b.kind in (%d, %d, %d, %d, %d, %d, %d) then 11" % kinds), "bilans kosztu od 11")
	assert_true(sql.contains("when n.kind in (%d, %d, %d, %d, %d, %d, %d) then 11" % kinds), "czas budowy od 11")
	assert_true(sql.contains("\"%d\": \"O8\"" % K.ROUND_TOWER), "baszta wymaga O8 na serwerze")
	assert_true(sql.contains("\"%d\": %s" % [K.ROUND_TOWER, str(BuildConfig.BASE_COST[K.ROUND_TOWER])]), "koszt bazowy")
	assert_true(sql.contains("when b.kind = %d then %d" % [K.ROUND_TOWER, Strength.FORTS.find(K.ROUND_TOWER)]),
			"miejsce w tablicy siły umocnień")
	assert_true(not BuildConfig.FORT_KINDS.has(K.ROUND_TOWER), "czas jak Baszta, nie jak umocnienia")
	return true
