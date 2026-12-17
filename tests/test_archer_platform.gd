extends TestCase
## Pomost strzelecki (#389, ADR 0043): kratka 1×1 epoki I stawiana tylko na gotowym odcinku Wału ziemnego,
## który zastępuje (koszt wału nie wraca). Jest odcinkiem linii muru (blokuje drogę, łączy się z wałem,
## palisadą, bramą i wieżą), sam nie strzela, a na jego kratce staje 2 strzelców (na wale 1) z premią
## zasięgu wału. Piechota z Obroną murów na nim nie staje. Poziom daje tylko wytrzymałość (jak wał).
## Serwer zna te same liczby (migracja `*_archer_platform.sql`).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const T := DefensePlan.Task
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261201180000_archer_platform.sql"


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


## Zamek z poziomą linią 5 kratek Wału ziemnego w strefie obrony, 4–9 kratek od donżonu.
func _ramparts(kind: int = K.RAMPART) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 1)
	grid.place(grid.keep_spot(64), K.KEEP, 1)
	var c := DefensePlan.keep_center(grid)
	var cells: Array[Vector2i] = []
	for dy: int in [4, 5, 6, 7, 8, 9, -4, -5, -6, -7, -8, -9]:
		for ox in range(-6, 3):
			cells.clear()
			for dx in range(ox, ox + 5):
				var p := c + Vector2i(dx, dy)
				if grid.can_place(Rect2i(p, Vector2i.ONE)) and grid.terrain.get_tile(p) == TerrainMap.Tile.GRASS:
					cells.append(p)
			if cells.size() == 5:
				break
		if cells.size() == 5:
			break
	for p in cells:
		grid.place(Rect2i(p, Vector2i.ONE), kind, 1)
	return [grid, cells]


func _wall(post: Vector2i) -> DefensePlan.Order:
	var o := DefensePlan.Order.new()
	o.task = T.WALL
	o.post = post
	return o


func _side(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.PLATFORM], "Hurdycja", "nazwa")
	assert_eq(K.PLATFORM, K.WATER_MOAT + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(K.PLATFORM, 40, "numer rodzaju jak w migracji")
	assert_eq(BuildingTypes.size_of(K.PLATFORM), Vector2i(1, 1), "kratka 1×1")
	assert_eq(BuildingTypes.category(K.PLATFORM), BuildingTypes.Category.DEFENSE, "w Umocnieniach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.PLATFORM), BuildingTypes.BUILD_BAR.find(K.LUNETTE) + 1,
			"na pasku budowy za basztami i dziełami epoki VI (Wieża, Basteja #444, Bastion #959, #1085)")
	assert_eq(BuildConfig.start_level(K.PLATFORM), 1, "od epoki I")
	assert_eq(BuildConfig.required_tech(K.PLATFORM), "", "bez technologii")
	assert_true(BuildingTypes.has_levels(K.PLATFORM), "ulepsza się")
	assert_eq(BuildConfig.BASE_COST[K.PLATFORM], [30, 0, 10, 0], "koszt (tymczasowy)")
	assert_eq(BuildConfig.BASE_TIME_S[K.PLATFORM], 20, "czas (tymczasowy)")
	assert_true(BuildConfig.FORT_KINDS.has(K.PLATFORM), "czas jak umocnienia")
	assert_eq(BuildConfig.time_ms(K.PLATFORM, 6), BuildConfig.time_ms(K.RAMPART, 6) * 4, "II.1 jak wał, ×4 czasu")
	assert_true(not BuildingTypes.is_wooden_at(K.PLATFORM, 1), "nie płonie i topór bez premii (jak wał)")
	assert_true(not BuildingTypes.is_wall(K.PLATFORM), "nie jest odcinkiem do budowy linią")
	assert_true(BuildingTypes.is_wall_line(K.PLATFORM) and BuildingTypes.is_wall_line(K.RAMPART)
			and not BuildingTypes.is_wall_line(K.TOWER), "odcinek linii muru")
	assert_true(BuildingTypes.connects(K.RAMPART, K.PLATFORM), "wał łączy się z Pomostem")
	assert_eq(BattleConfig.building_hp(K.PLATFORM, 3), BattleConfig.building_hp(K.RAMPART, 3), "wytrzymałość jak wał")
	assert_eq(Strength.fort_power(K.PLATFORM, 4), Strength.fort_power(K.RAMPART, 4), "siła jak wał")
	assert_eq(BattleConfig.PLATFORM_SLOTS, 2, "2 stanowiska")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.PLATFORM]) <= PixelFont.text_width("Wytwórca zbroi"),
			"napis na kafelku się mieści")
	return true


func test_only_on_ready_rampart() -> bool:
	var w := _ramparts()
	var grid: BuildGrid = w[0]
	var cells: Array[Vector2i] = w[1]
	assert_eq(cells.size(), 5, "jest linia wału")
	var q := BuildQueue.new()
	var e := _rich()
	var grass := cells[0] + Vector2i(0, 2)
	assert_eq(grid.building_at(grass), 0, "obok jest trawa")
	assert_eq(q.order_build(grid, e, grass, K.PLATFORM, T0), BuildQueue.Result.NO_PLACE, "na trawie nie")
	var p := _ramparts(K.PALISADE)
	var pq := BuildQueue.new()
	assert_eq(pq.order_build(p[0], e, (p[1] as Array[Vector2i])[2], K.PLATFORM, T0), BuildQueue.Result.NO_PLACE,
			"na palisadzie nie")
	var old := grid.building_at(cells[2])
	var wood := e.amounts[EconomyConfig.Res.WOOD]
	assert_eq(q.order_build(grid, e, cells[2], K.PLATFORM, T0), BuildQueue.Result.OK, "na wale tak")
	assert_eq(wood - e.amounts[EconomyConfig.Res.WOOD], 30, "płaci się koszt Pomostu")
	var id := grid.building_at(cells[2])
	assert_true(id != 0 and id != old and grid.kinds[id] == K.PLATFORM, "kratka wału staje się Pomostem")
	assert_true(not grid.buildings.has(old), "wał znika")
	assert_eq(grid.buildings[id], Rect2i(cells[2], Vector2i.ONE), "na tej samej kratce")
	# wał w budowie (plac, poziom 0) to jeszcze nie wał
	grid.remove(grid.building_at(cells[4]))
	var site := grid.place(Rect2i(cells[4], Vector2i.ONE), K.RAMPART, 0)
	assert_true(site != 0, "plac budowy wału")
	assert_eq(q.order_build(grid, e, cells[4], K.PLATFORM, T0), BuildQueue.Result.NO_PLACE, "na placu wału nie")
	return true


func test_save_load_and_ring() -> bool:
	var w := _ramparts()
	var grid: BuildGrid = w[0]
	var cells: Array[Vector2i] = w[1]
	grid.remove(grid.building_at(cells[2]))
	assert_eq(grid.place(Rect2i(cells[2], Vector2i.ONE), K.PLATFORM, 2), 0, "bez wału pod spodem nie stanie")
	grid.place(Rect2i(cells[2], Vector2i.ONE), K.RAMPART, 1)
	var id := grid.place(Rect2i(cells[2], Vector2i.ONE), K.PLATFORM, 2)
	assert_true(id != 0, "na wale stanie")
	assert_true(BuildGrid.is_fort_anchor(K.PLATFORM), "kotwica linii umocnień")
	var left := grid.building_at(cells[1])
	assert_true(grid.wall_mask(left) & BuildingTypes.E != 0, "wał z lewej łączy się z Pomostem")
	assert_true(not grid.fort_gaps().has(cells[2]), "w linii nie ma luki")
	var copy := BuildGrid.new(grid.terrain)
	assert_eq(copy.load_data(grid.save_data()), 0, "zapis wczytuje się bez strat")
	assert_eq(copy.kinds[id], K.PLATFORM, "Pomost z zapisu")
	assert_eq(copy.levels[id], 2, "z poziomem")
	return true


## Na kratce Pomostu stoi 2 strzelców z premią zasięgu wału, a trzeci idzie na sąsiedni wał.
func test_two_archers_with_wall_range() -> bool:
	var w := _ramparts()
	var grid: BuildGrid = w[0]
	var cells: Array[Vector2i] = w[1]
	var pid := grid.place(Rect2i(cells[2], Vector2i.ONE), K.PLATFORM, 1)
	assert_true(pid != 0, "Pomost na wale")
	assert_true(DefensePlan.station_post(grid, cells[2]), "stanowisko strzelców")
	assert_true(DefensePlan.wall_task_post(grid, cells[2], C.RANGED), "Obrona murów: strzelcy tak")
	assert_true(not DefensePlan.wall_task_post(grid, cells[2], C.LIGHT), "Obrona murów: piechota nie")
	assert_true(DefensePlan.is_section(K.PLATFORM), "odcinek obrony")
	var b := Battle.for_castle_squads(grid, [[U.ARCHER, 1]], [[U.ARCHER, 3]],
			BotCastle.edge_road(grid.terrain), 3, null, [_wall(cells[2])] as Array[DefensePlan.Order])
	var on_platform: Array[Battle.Fighter] = []
	var on_rampart := 0
	for f in _side(b, SIDE.DEFENDER):
		if f.wall == 0:
			continue
		if f.cell() == cells[2]:
			on_platform.append(f)
		elif cells.has(f.cell()):
			on_rampart += 1
	assert_eq(on_platform.size(), 2, "2 strzelców na Pomoście")
	assert_eq(on_rampart, 1, "trzeci na wale obok")
	var seen: Dictionary[int, int] = {}
	assert_true(BattleView.platform_offset(b, on_platform[0], seen) != BattleView.platform_offset(b, on_platform[1], seen),
			"na ekranie stoją obok siebie, nie jeden na drugim")
	var s: Battle.Structure = b.structures[on_platform[0].wall]
	assert_eq(s.kind, K.PLATFORM, "stanowisko to Pomost")
	assert_eq(Battle.station_range_bonus(K.PLATFORM), BattleConfig.WALL_RANGE_BONUS, "premia zasięgu wału")
	assert_true(Battle._breach_kind(K.PLATFORM), "zawalony Pomost to wyłom")
	var def := on_platform[1]
	var bow := _side(b, SIDE.ATTACKER)[0]
	_put(bow, cells[2] + Vector2i.DOWN * (UnitTypes.attack_range(U.ARCHER) + 1))
	def.cooldown = 0
	var hp := bow.hp
	b._act(def)
	assert_true(bow.hp < hp, "strzelec z Pomostu sięga o kratkę dalej")
	var ground := def.wall
	var on_wall := b.unit_damage(bow, def)
	def.wall = 0
	var below := b.unit_damage(bow, def)
	def.wall = ground
	assert_eq(on_wall, below * BattleConfig.WALL_ARROW_PERCENT / 100, "strzały: 60% obrażeń")
	return true


## Pomost sam nie strzela: bez załogi nie zadaje obrażeń.
func test_platform_does_not_shoot() -> bool:
	var w := _ramparts()
	var grid: BuildGrid = w[0]
	var cells: Array[Vector2i] = w[1]
	grid.place(Rect2i(cells[2], Vector2i.ONE), K.PLATFORM, 5)
	var b := Battle.for_castle_squads(grid, [[U.AXE_WARRIOR, 1]], [], BotCastle.edge_road(grid.terrain), 3)
	var axe := _side(b, SIDE.ATTACKER)[0]
	_put(axe, cells[2] + Vector2i.DOWN * 2)
	var hp := axe.hp
	for i in BattleConfig.TICK_HZ * 3:
		b.step()
		_put(axe, cells[2] + Vector2i.DOWN * 2)
	assert_eq(axe.hp, hp, "bez strzelców Pomost nie rani")
	return true


## Piechota z Obroną murów na wale omija kratkę Pomostu.
func test_infantry_skips_platform() -> bool:
	var w := _ramparts()
	var grid: BuildGrid = w[0]
	var cells: Array[Vector2i] = w[1]
	grid.place(Rect2i(cells[1], Vector2i.ONE), K.PLATFORM, 1)
	var b := Battle.for_castle_squads(grid, [[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 5]],
			BotCastle.edge_road(grid.terrain), 3, null, [_wall(cells[2])] as Array[DefensePlan.Order])
	var up := 0
	for f in _side(b, SIDE.DEFENDER):
		assert_true(f.cell() != cells[1], "nikt z piechoty na Pomoście")
		if f.wall != 0:
			up += 1
	assert_eq(up, 4, "4 toporników na 4 kratkach wału")
	return true


func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	for i in 2:
		var w := _ramparts()
		var grid: BuildGrid = w[0]
		var cells: Array[Vector2i] = w[1]
		grid.place(Rect2i(cells[2], Vector2i.ONE), K.PLATFORM, 3)
		var b := Battle.for_castle_squads(grid, [[U.ARCHER, 4], [U.AXE_WARRIOR, 6]], [[U.ARCHER, 4]],
				BotCastle.edge_road(grid.terrain), 21, null, [_wall(cells[2])] as Array[DefensePlan.Order])
		b.run()
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed i zamek z Pomostem: ten sam przebieg")
	return true


func test_textures() -> bool:
	var tex := BuildingTextures.new()
	var seen: Dictionary[int, bool] = {}
	for level in range(1, 6):
		var img := tex.draw_building(K.PLATFORM, level).get_image()
		var sig := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					sig = (sig * 31 + x * 7 + y * 13 + img.get_pixel(x, y).to_rgba32()) % 1000000007
		assert_true(sig != 0, "poziom %d coś rysuje" % level)
		seen[sig] = true
		for state in BuildingTypes.State.size():
			assert_true(tex.draw_building(K.PLATFORM, level, state) != null, "poziom %d, stan %d" % [level, state])
	assert_eq(seen.size(), 5, "każdy z 5 poziomów wygląda inaczej")
	return true


func test_server_migration_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest w projekcie")
	assert_true(sql.contains("\"%d\": %s" % [K.PLATFORM, str(BuildConfig.BASE_COST[K.PLATFORM])]), "koszt Pomostu")
	# tabele z tej migracji: bez rodzajów dopisanych później (Baszta okrągła #444 ma własną migrację)
	var times: Array[int] = []
	for kind in K.PLATFORM + 1:
		times.append(int(BuildConfig.BASE_TIME_S.get(kind, 0)))
	assert_true(sql.contains("BASE_TIME_S = " + str(times)), "czasy w komentarzu")
	assert_true(sql.contains("array" + str(times)), "czasy w funkcji")
	# lista umocnień z tej migracji: bez rodzajów dopisanych później (Częstokół #390 ma własną migrację)
	var forts := str(BuildConfig.FORT_KINDS.filter(func(k: int) -> bool: return k <= K.PLATFORM))
	assert_true(sql.contains("FORT_KINDS = " + forts), "umocnienia w komentarzu")
	assert_true(sql.contains("p_kind in (%s)" % forts.substr(1, forts.length() - 2)), "umocnienia w funkcji")
	# migracja z epoki III: 15 poziomów na rodzaj (poziomy 16–20 doszły w *_age_four_balance.sql, #607)
	var all := Strength.fort_powers()
	var old: Array[int] = []
	for i in Strength.FORTS.find(K.PLATFORM) + 1:
		old.append_array(all.slice(i * Ages.MAX_TOTAL_LEVEL, i * Ages.MAX_TOTAL_LEVEL + 15))
	var powers := str(old)
	assert_true(sql.contains("FORT_POWER = " + powers) and sql.contains("array" + powers), "siła umocnień")
	assert_true(sql.contains("b.kind = %d then %d" % [K.PLATFORM, Strength.FORTS.find(K.PLATFORM)]),
			"Pomost w tablicy siły za wieżą")
	assert_true(sql.contains("to service_role") and sql.contains("from public, anon, authenticated"),
			"tylko service_role")
	return true
