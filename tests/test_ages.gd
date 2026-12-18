extends TestCase
## Epoka II i przejście I → II (#34): poziomy narastająco przez epoki, warunki przejścia
## (Dwór 5 i technologie kluczowe O1, G1, A7, od #1036 także G30), budynek z poziomu 5 wchodzi w epokę II od poziomu 1,
## premie z epoki I zostają, technologie epoki II czekają na epokę i wymagania, zapis i wygląd.

const HOUR := 3600 * 1000
const DAY := 24 * HOUR
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _rich_economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1000
	return e


## Zapas na przebudowę Dworu na epokę II (ADR 0123: suma dawnych poziomów 6–10) i 1000 złota, z miejscem w magazynie.
func _transition_economy() -> Economy:
	var e := Economy.new(T0)
	e.capacities.assign([100000, 100000, 100000, 0])
	e.amounts.assign(BuildConfig.cost(K.MANOR, 10))
	e.amounts[EconomyConfig.Res.GOLD] = 1000
	return e


## Zamek z Dworem na poziomie `manor` i Chatą drwala na poziomie `hut`. Zwraca [siatka, id chaty].
func _castle(manor: int, hut: int) -> Array:
	var grid := _grid()
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, manor)
	var hut_id := grid.place_kind(_free_cell(grid, K.LUMBER_HUT), K.LUMBER_HUT, hut)
	return [grid, hut_id]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func test_levels_count_through_ages() -> bool:
	assert_eq(Ages.COUNT, 6, "epoki I–VI (V i VI jako szkielet, #956, #1084)")
	assert_eq(Ages.MAX_TOTAL_LEVEL, 30, "5 poziomów na epokę")
	assert_eq(Ages.of_level(0), 0, "plac budowy w epoce I")
	assert_eq(Ages.of_level(5), 0, "poziom 5: epoka I")
	assert_eq(Ages.of_level(6), 1, "poziom 6: epoka II")
	assert_eq(Ages.local_level(6), 1, "poziom 6 to poziom 1 epoki II")
	assert_eq(Ages.local_level(10), 5, "poziom 10 to poziom 5 epoki II")
	assert_eq(Ages.total_level(1, 3), 8, "epoka II poziom 3 = 8")
	assert_true(Ages.is_age_step(6) and not Ages.is_age_step(5) and not Ages.is_age_step(7), "tylko 5 → 6 zmienia epokę")
	assert_eq(Ages.short_level(3), "3", "epoka I bez numeru epoki")
	assert_eq(Ages.short_level(7), "II.2", "epoka II z numerem")
	assert_eq(Ages.level_status(4), "poziom 4/5", "karta epoki I")
	assert_eq(Ages.level_status(6), "poziom 1/5, epoka II", "karta epoki II")
	assert_eq(Ages.label_for_manor(5), "Epoka I · 550 r.", "Dwór 5 na pasku")
	assert_eq(Ages.label_for_manor(10), "Epoka II · 1050 r.", "Dwór po przebudowie na pasku")
	assert_eq(Ages.age_end(1), 5, "koniec epoki I")
	assert_eq(Ages.age_end(7), 10, "koniec epoki II")
	assert_eq(Ages.age_end(0), 5, "plac budowy w epoce I")
	assert_true(PixelFont.text_width(Ages.label_for_manor(10)) <= PixelFont.text_width(Ages.label_for_manor(5)) + 12,
			"napis epoki II mieści się obok zegara")
	return true


func test_transition_needs_manor_5_and_key_technology() -> bool:
	assert_eq(Ages.transition_techs(0), ["O1", "G1", "A7", "G30"] as Array[String],
			"I → II: Obrona, Gospodarka, Atak i Kopalnia złota (#1036)")
	var branches: Array[int] = []
	for code in Ages.transition_techs(0):
		assert_true(TechTree.is_key(code), "%s jest technologią kluczową" % code)
		assert_eq(TechTree.age(code), 0, "%s z epoki I" % code)
		branches.append(TechTree.branch(code))
	assert_eq(branches, [TechTree.Branch.DEFENSE, TechTree.Branch.ECONOMY, TechTree.Branch.ATTACK,
			TechTree.Branch.ECONOMY] as Array[int], "po jednej z Obrony, Gospodarki i Ataku, a G30 z Gospodarki")
	var none := Research.new()
	var o1 := _research(["O1", "G1", "A7", "G30"] as Array[String])
	assert_true(not Ages.can_advance(5, none), "bez technologii nie wolno")
	assert_true(not Ages.can_advance(5, _research(["O1", "G1"] as Array[String])), "bez A7 nie wolno")
	assert_true(not Ages.can_advance(5, _research(["O1", "A7"] as Array[String])), "bez G1 nie wolno")
	assert_true(not Ages.can_advance(5, _research(["G1", "A7"] as Array[String])), "bez O1 nie wolno")
	assert_true(not Ages.can_advance(5, _research(["O1", "G1", "A7"] as Array[String])), "bez G30 nie wolno (#1036)")
	assert_true(Ages.can_advance(5, o1), "Dwór 5 i cztery technologie: można przebudować")
	assert_eq(Ages.transition_missing(5, none).size(), 4, "brak czterech technologii")
	assert_true(not Ages.can_advance(6, o1), "epoka II to ostatnia epoka MVP")
	var c := _castle(5, 1)
	var grid: BuildGrid = c[0]
	var economy := _transition_economy()
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, economy, grid.manor_id(), T0), BuildQueue.Result.NEEDS_TECH, "bez badań")
	assert_eq(q.order_upgrade(grid, economy, grid.manor_id(), T0, none), BuildQueue.Result.NEEDS_TECH, "bez O1")
	assert_true(q.upgrade_hint(grid, grid.manor_id(), none).contains("O1, G1, A7"), "podpowiedź mówi o technologiach")
	assert_true(q.upgrade_hint(grid, grid.manor_id(), none).contains("G30"), "podpowiedź mówi o Kopalni złota")
	assert_true(PixelFont.text_width(q.upgrade_hint(grid, grid.manor_id(), none)) <= Hud.MESSAGE_MAX_WIDTH,
			"podpowiedź mieści się w komunikacie")
	assert_eq(q.order_upgrade(grid, economy, grid.manor_id(), T0, _research(["O1", "G1"] as Array[String])),
			BuildQueue.Result.NEEDS_TECH, "bez A7")
	assert_eq(economy.amounts, [9000, 7600, 7600, 1000] as Array[int], "odmowa nic nie kosztuje")
	assert_eq(q.order_upgrade(grid, economy, grid.manor_id(), T0, o1), BuildQueue.Result.OK, "z O1, G1, A7 i G30 przebudowa rusza")
	assert_eq(economy.amounts, [0, 0, 0, 1000] as Array[int], "przebudowa kosztuje sumę dawnych poziomów 6–10")
	q.update(T0 + 4 * DAY, grid, economy, o1)
	assert_eq(grid.manor_level(), 10, "Dwór od razu na ostatnim poziomie epoki II (ADR 0123)")
	assert_eq(grid.age(), 1, "zamek w epoce II")
	return true


func test_building_enters_new_age_from_max_level() -> bool:
	var c := _castle(5, 4)
	var grid: BuildGrid = c[0]
	var hut: int = c[1]
	var q := BuildQueue.new()
	var economy := _rich_economy()
	assert_eq(BuildConfig.max_level(K.LUMBER_HUT, 5), 5, "w epoce I najwyżej 5")
	assert_eq(BuildConfig.max_level(K.LUMBER_HUT, 6), 6, "po przebudowie Dworu: poziom 1 epoki II")
	assert_eq(q.order_upgrade(grid, economy, hut, T0), BuildQueue.Result.OK, "4 → 5")
	q.update(T0 + DAY, grid, economy)
	assert_eq(q.order_upgrade(grid, economy, hut, T0 + DAY), BuildQueue.Result.NEEDS_MANOR, "5 → II.1 dopiero w epoce II")
	assert_true(q.upgrade_hint(grid, hut).contains("Dwór"), "podpowiedź: przebuduj Dwór")
	grid.levels[grid.manor_id()] = 10
	assert_eq(q.order_upgrade(grid, economy, hut, T0 + DAY), BuildQueue.Result.OK, "w epoce II chata wchodzi w nową epokę")
	q.update(T0 + 2 * DAY, grid, economy)
	assert_eq(grid.levels[hut], 6, "chata na poziomie 6")
	assert_eq(Ages.of_level(grid.levels[hut]), 1, "chata w epoce II")
	assert_eq(Ages.local_level(grid.levels[hut]), 1, "od poziomu 1")
	# poziom budynku epoki I nie przeskakuje epoki: z 4 najpierw 5
	var low := _castle(6, 4)
	assert_eq(BuildQueue.new().order_upgrade(low[0] as BuildGrid, _rich_economy(), low[1] as int, T0),
			BuildQueue.Result.OK, "z 4 tylko na 5")
	return true


func test_age_ii_costs_and_times() -> bool:
	# ciągła krzywa (#262): II.1 drożej i dłużej niż poziom 5, a nie jak poziom 1
	assert_eq(BuildConfig.cost(K.TOWER, 5), [720, 240, 240, 0] as Array[int], "wieża 5: 600 procent")
	assert_eq(BuildConfig.cost(K.TOWER, 6), [1020, 340, 340, 0] as Array[int], "wieża II.1: 850 procent")
	assert_eq(BuildConfig.cost(K.TOWER, 10), [3000, 1000, 1000, 0] as Array[int], "wieża II.5: 2500 procent")
	assert_eq(BuildConfig.time_ms(K.TOWER, 6), BuildConfig.time_ms(K.TOWER, 1) * 130, "wieża II.1: czas ×130")
	assert_eq(BuildConfig.time_ms(K.TOWER, 10), 7 * 3600 * 1000, "wieża II.5: 7 h")
	assert_eq(BuildConfig.time_ms(K.PALISADE, 5), BuildConfig.time_ms(K.PALISADE, 1) * 90, "palisada 5: pełna krzywa")
	assert_eq(BuildConfig.time_ms(K.PALISADE, 6), BuildConfig.time_ms(K.PALISADE, 1) * 110,
			"palisada II.1: ×110, dłużej niż palisada 5")
	assert_eq(BuildConfig.time_ms(K.PALISADE, 10), BuildConfig.time_ms(K.PALISADE, 1) * 255, "palisada II.5: ×255")
	# Dwór (ADR 0123): jeden poziom na epokę, przebudowa to suma dawnych poziomów 6–10, czas 10 h (#947, ADR 0145)
	assert_eq(BuildConfig.next_level(K.MANOR, 5), 10, "przebudowa Dworu prowadzi od razu na koniec epoki II")
	assert_eq(BuildConfig.next_level(K.MANOR, 20), 25, "po epoce IV przebudowa na V (#956)")
	assert_eq(BuildConfig.next_level(K.MANOR, 25), 30, "po epoce V przebudowa na VI (#1084)")
	assert_eq(BuildConfig.cost(K.MANOR, 6), [0, 0, 0, 0] as Array[int], "środek epoki za darmo")
	assert_eq(BuildConfig.time_ms(K.MANOR, 6), 0, "środek epoki bez czasu")
	assert_eq(BuildConfig.cost(K.MANOR, 10), [9000, 7600, 7600, 0] as Array[int], "przebudowa Dworu na epokę II")
	assert_eq(BuildConfig.time_ms(K.MANOR, 10), 10 * 3600 * 1000, "przebudowa Dworu na epokę II: 10 h")
	assert_eq(BuildConfig.level_techs(K.MANOR, 10), ["O1", "G1", "A7", "G30"] as Array[String],
			"przebudowa wymaga czterech technologii")
	assert_eq(BuildConfig.level_techs(K.MANOR, 15), ["G6", "G31"] as Array[String], "przebudowa na III wymaga G6 i G31 (#1038)")
	assert_true(BuildConfig.level_techs(K.TOWER, 6).is_empty(), "inne budynki bez technologii przejścia")
	for kind in BuildingTypes.count():
		if not BuildingTypes.has_levels(kind) or kind == K.MANOR:
			continue
		# w epoce II czas rośnie dalej z każdym poziomem i jest dłuższy niż ten sam poziom epoki I
		for local in range(2, Ages.LEVELS_PER_AGE + 1):
			var level := Ages.total_level(1, local)
			assert_true(BuildConfig.time_ms(kind, level) > BuildConfig.time_ms(kind, level - 1),
					"%s II.%d: czas rośnie" % [BuildingTypes.NAMES[kind], local])
		for local in range(1, Ages.LEVELS_PER_AGE + 1):
			assert_true(BuildConfig.time_ms(kind, Ages.total_level(1, local)) > BuildConfig.time_ms(kind, local),
						"%s II.%d dłużej niż %d" % [BuildingTypes.NAMES[kind], local, local])
	return true


## Premie poziomów epoki II (#262) rosną dalej z poziomem: nic nie spada na przejściu I.5 → II.1.
func test_bonuses_grow_in_age_ii() -> bool:
	var five := _castle(5, 5)
	var six := _castle(6, 6)
	var g5: BuildGrid = five[0]
	var g6: BuildGrid = six[0]
	assert_eq(Economy.rates(g6), [236, 20, 20, 0] as Array[int], "chata II.1: 216 + gród 20 (ADR 0145)")
	assert_true(Economy.rates(g6)[0] > Economy.rates(g5)[0], "chata II.1 produkuje więcej niż poziom 5")
	assert_eq(Recruitment.army_limit(g5), 50, "Dwór 5: 50 miejsc")
	assert_eq(Recruitment.army_limit(g6), 58, "Dwór II.1: 50 + 8")
	assert_eq(RecruitmentConfig.manor_army(10), 90, "Dwór II.5: 90 miejsc")
	assert_eq(TrapConfig.limit(6), 12, "pułapki II.1: 2 na poziom")
	assert_eq(TrapConfig.limit(10), 20, "pułapki II.5: 20")
	for kind in [K.PALISADE, K.TOWER, K.GATE, K.MANOR]:
		assert_true(BattleConfig.building_hp(kind, 6) > BattleConfig.building_hp(kind, 5), "wytrzymałość %d rośnie" % kind)
		assert_true(BattleConfig.building_hp(kind, 10) > BattleConfig.building_hp(kind, 9), "wytrzymałość %d II.5" % kind)
	assert_eq(Ages.bonus_level(10), 10, "premie z poziomu narastająco")
	assert_eq(Ages.bonus_level(99), Ages.MAX_TOTAL_LEVEL, "najwyżej poziom 10")
	assert_eq(BuildQueue.capacity_gain_text(K.WAREHOUSE, 6), ", +500 miejsca", "Magazyn II.1: 2000 → 2500")
	assert_true(BuildQueue.capacity_gain_text(K.WAREHOUSE, 2).begins_with(", +"), "epoka I z dopiskiem")
	return true


func test_age_ii_technologies_wait_for_age_and_requirements() -> bool:
	var r := _research(["O1"] as Array[String])
	assert_eq(r.check("A4", 1), Research.Result.MISSING_REQUIREMENTS, "A4 wymaga A1")
	assert_eq(r.check("A5", 0), Research.Result.WRONG_AGE, "epoka II niedostępna w epoce I")
	assert_eq(r.check("A5", 1), Research.Result.MISSING_REQUIREMENTS, "A5 w epoce II wymaga A4")
	r.done["A1"] = true
	r.done["A4"] = true
	assert_eq(r.check("A5", 0), Research.Result.WRONG_AGE, "nawet z A4 epoka I blokuje")
	assert_eq(r.check("A5", 1), Research.Result.OK, "epoka II i A4: można badać")
	var c := _castle(6, 1)
	assert_eq((c[0] as BuildGrid).age(), 1, "epoka zamku z Dworu")
	return true


func test_transition_keeps_castle_and_survives_save() -> bool:
	var c := _castle(5, 5)
	var grid: BuildGrid = c[0]
	var hut: int = c[1]
	var o1 := _research(["O1", "G1", "A7", "G30"] as Array[String])
	var before := grid.buildings.duplicate()
	var economy := _transition_economy()
	var q := BuildQueue.new()
	assert_eq(q.order_upgrade(grid, economy, grid.manor_id(), T0, o1), BuildQueue.Result.OK, "przebudowa")
	var saved_queue := q.save_data()
	var q2 := BuildQueue.new()
	q2.load_data(saved_queue, grid, T0)
	assert_eq(q2.orders[0].level, 10, "zlecenie przebudowy przetrwa zapis")
	q.update(T0 + 4 * DAY, grid, economy, o1)
	assert_eq(grid.buildings, before, "żaden budynek nie zniknął ani się nie przesunął")
	assert_eq(grid.levels[hut], 5, "chata zostaje na poziomie 5")
	var copy := _grid()
	copy.load_data(grid.save_data())
	assert_eq(copy.manor_level(), 10, "Dwór epoki II po odczycie")
	assert_eq(copy.age(), 1, "epoka po odczycie")
	assert_eq(copy.levels[hut], 5, "chata po odczycie")
	var bad := grid.save_data()
	((bad["buildings"] as Array)[0] as Array)[2] = 99
	var broken := _grid()
	broken.load_data(bad)
	assert_true(broken.levels.values().max() <= Ages.MAX_TOTAL_LEVEL, "poziom z zapisu najwyżej 10")
	return true


func test_age_ii_art_uses_palettes_and_is_deterministic() -> bool:
	var allowed := {}
	# Trofeum sezonu (#822) ma znak i cokół w kolorach lig
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN \
			+ Palette.LEAGUES + Palette.LEAGUE_SHADES:
		allowed[col.to_rgba32()] = true
	assert_eq(Palette.AGE_II.size(), 16, "16 kolorów epoki II")
	var unique := {}
	for col: Color in Palette.AGE_II:
		unique[col.to_rgba32()] = true
	assert_eq(unique.size(), 16, "kolory epoki II się nie powtarzają")
	for kind in BuildingTypes.count():
		# budynki epoki III (Węglarz, Kopalnia rudy, #462) nie mają poziomu 6, a ich paletę sprawdza test_buildings
		if BuildConfig.start_level(kind) > 6:
			continue
		var a := BuildingArt.make_image(kind, 6, BuildingTypes.State.INTACT, 0b1010)
		var b := BuildingArt.make_image(kind, 6, BuildingTypes.State.INTACT, 0b1010)
		assert_eq(a.get_data(), b.get_data(), "rodzaj %d epoki II powtarzalny" % kind)
		assert_eq(a.get_size(), BuildingArt.image_size(kind), "rozmiar rodzaju %d" % kind)
		for y in a.get_height():
			for x in a.get_width():
				var p := a.get_pixel(x, y)
				if p.a > 0.0:
					assert_true(allowed.has(Color(p, 1.0).to_rgba32()), "rodzaj %d: kolor z palety" % kind)
	var manor_i := BuildingArt.make_image(K.MANOR, 5, BuildingTypes.State.INTACT)
	var manor_ii := BuildingArt.make_image(K.MANOR, 6, BuildingTypes.State.INTACT)
	assert_true(manor_i.get_data() != manor_ii.get_data(), "Dwór po przebudowie wygląda inaczej")
	var textures := BuildingTextures.new()
	assert_true(textures.draw_building(K.MANOR, 9) != textures.draw_building(K.MANOR, 6), "Dwór epoki II: rysunek na poziom (#81)")
	assert_true(textures.draw_building(K.MANOR, 6) != textures.draw_building(K.MANOR, 5), "inny niż poziom 5")
	return true


## Stary zapis (ADR 0123): Dwór w środku epoki staje na jej ostatnim poziomie, a zlecenie Dworu, które nie prowadzi
## na następną epokę, przepada.
func test_old_save_manor_rises_to_age_end() -> bool:
	for pair: Array in [[3, 5], [5, 5], [7, 10], [11, 15], [20, 20]]:
		var c := _castle(5, 1)
		var grid: BuildGrid = c[0]
		var saved := grid.save_data()
		for entry: Array in saved["buildings"] as Array:
			if int(entry[1]) == K.MANOR:
				entry[2] = int(pair[0])
		var copy := _grid()
		copy.load_data(saved)
		assert_eq(copy.manor_level(), int(pair[1]), "Dwór %d po odczycie" % int(pair[0]))
	var old := _castle(5, 1)
	var g: BuildGrid = old[0]
	var orders := {"orders": [{"building_id": g.manor_id(), "level": 6, "cost": [1000, 1000, 1000, 0],
			"duration_ms": 1000, "start_ms": T0}, {"building_id": old[1] as int, "level": 2, "cost": [0, 0, 0, 0],
			"duration_ms": 1000}]}
	var q := BuildQueue.new()
	q.load_data(orders, g, T0)
	assert_eq(q.orders.size(), 1, "stare zlecenie przebudowy na 6 przepada")
	assert_eq(q.orders[0].building_id, old[1] as int, "zlecenie chaty zostaje")
	assert_eq(q.orders[0].start_ms, T0, "chata buduje się od razu")
	return true
