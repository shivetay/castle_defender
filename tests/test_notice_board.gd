extends TestCase
## Tablica (#707, ADR 0085): stoi od startu przy Dworze (nowa gra i stary zapis, to samo miejsce), jedna, bez
## poziomów, bez rozbiórki i bez paska budowy; bez miejsca czeka na zwolnienie 2×2. W bitwie jest przeszkodą jak
## Targ: nikt nie wchodzi na jej kratki, nie jest budynkiem bitwy, a bitwa z Tablicą jest deterministyczna.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SPAWN := Vector2i(32, 60)


## Zamek nowej gry jak w main.gd: Dwór, donżon, Strażnica i Targ, bez Tablicy.
func _start_grid(seed_value: int = 1337) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(seed_value))
	grid.place(grid.manor_spot(64), K.MANOR)
	grid.place(grid.keep_spot(64), K.KEEP)
	grid.place(grid.watchtower_spot(64), K.WATCHTOWER)
	grid.place_market()
	return grid


func test_notice_board_kind_rules() -> bool:
	assert_eq(K.NOTICE_BOARD, 45, "Tablica za Prochownią (numery starych zapisów bez zmian)")
	assert_eq(BuildingTypes.count(), 71, "71 rodzajów (od #525 z Karczmą, za Tablicą Warsztat machin, #662, Poborca podatkowy, #372, Zasieki, #390, Powroźnik, #819, Trofeum sezonu, #822, Odlewnia dział, #960, Bastion, #959, Kopalnia złota, #1036, Odlewnia złota, #1038, Kantor, #1040, Fałszywe stanowisko, #448, Zielarnia, #470, obrona epoki VI, #1085, Saletrzarnia, #643, Szpital, #642, Śluza, #1273, Barbakan, #615, Rawelin, #1256, Droga kryta, #1257, Sztab i Magazyn kazamatowy, #1086)")
	assert_eq(BuildingTypes.NAMES[K.NOTICE_BOARD], "Tablica", "nazwa")
	assert_eq(BuildingTypes.SHORT_NAMES[K.NOTICE_BOARD], "Tablica", "krótka nazwa")
	assert_eq(BuildingTypes.name_of(K.NOTICE_BOARD, null, 16), "Tablica", "ta sama nazwa w epoce IV")
	assert_eq(BuildingTypes.size_of(K.NOTICE_BOARD), Vector2i(2, 2), "2×2")
	assert_true(BuildingTypes.is_unique(K.NOTICE_BOARD), "jedna na zamek, bez rozbiórki")
	assert_true(not BuildingTypes.has_levels(K.NOTICE_BOARD), "bez poziomów")
	assert_true(BuildingTypes.is_obstacle(K.NOTICE_BOARD), "w bitwie przeszkoda")
	assert_true(not BuildingTypes.BUILD_BAR.has(K.NOTICE_BOARD), "nie ma jej na pasku budowy")
	assert_eq(BuildingTypes.category(K.NOTICE_BOARD), -1, "nie ma jej w panelu budowy")
	assert_eq(BuildConfig.time_ms(K.NOTICE_BOARD, 1), 0, "bez czasu budowy (serwer: 0)")
	assert_eq(BuildConfig.max_level(K.NOTICE_BOARD, 20), 1, "zawsze poziom 1")
	assert_true(BuildingArt.has_own_art(K.NOTICE_BOARD), "własny rysunek, nie warsztat")
	return true


## Nowa gra: Tablica staje przy Dworze, zawsze w tym samym miejscu dla seeda, jedna.
func test_new_world_places_notice_board_deterministically() -> bool:
	var a := _start_grid()
	var b := _start_grid()
	assert_true(a.place_notice_board(), "Tablica stoi")
	assert_true(b.place_notice_board(), "Tablica stoi drugi raz")
	var ra := a.buildings[a.notice_board_id()]
	assert_eq(ra, b.buildings[b.notice_board_id()], "ten sam seed, to samo miejsce")
	assert_eq(ra.size, Vector2i(2, 2), "2×2")
	assert_eq(a.levels[a.notice_board_id()], 1, "poziom 1, od razu gotowa")
	assert_true(a.buildings[a.manor_id()].grow(8).intersects(ra), "przy Dworze")
	assert_true(a.place_notice_board(), "drugie wywołanie nic nie zmienia")
	var count := 0
	for id: int in a.kinds:
		if a.kinds[id] == K.NOTICE_BOARD:
			count += 1
	assert_eq(count, 1, "jedna Tablica")
	return true


## Tablica nie przylega do budynków startu: między nią a Dworem, donżonem, Strażnicą i Targiem jest kratka
## wolnego pola, na kilku seedach.
func test_notice_board_keeps_gap_from_buildings() -> bool:
	for s: int in [1337, 42, 7, 2024]:
		var grid := _start_grid(s)
		assert_true(grid.place_notice_board(), "Tablica stoi (seed %d)" % s)
		var id := grid.notice_board_id()
		var ring := grid.buildings[id].grow(1)
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				var other := grid.building_at(Vector2i(x, y))
				assert_true(other == 0 or other == id, "odstęp od budynku (seed %d, kratka %d,%d)" % [s, x, y])
		assert_true(grid.buildings[grid.manor_id()].grow(8).intersects(grid.buildings[id]), "wciąż przy Dworze")
	return true


## Stary zapis bez Tablicy: po wczytaniu staje tam, gdzie stanęłaby w tym samym zamku od razu.
func test_old_save_gets_notice_board_on_load() -> bool:
	var old := _start_grid()
	var loaded := BuildGrid.new(TerrainMap.generate(1337))
	assert_eq(loaded.load_data(old.save_data()), 0, "stary zapis wczytany w całości")
	assert_eq(loaded.notice_board_id(), 0, "bez Tablicy w starym zapisie")
	assert_true(loaded.place_notice_board(), "Tablica dostawiona przy wczytaniu")
	assert_true(old.place_notice_board(), "ten sam zamek bez zapisu")
	assert_eq(loaded.buildings[loaded.notice_board_id()], old.buildings[old.notice_board_id()],
			"to samo miejsce (deterministycznie)")
	var again := BuildGrid.new(TerrainMap.generate(1337))
	assert_eq(again.load_data(loaded.save_data()), 0, "zapis z Tablicą wczytany w całości")
	assert_eq(again.buildings[again.notice_board_id()], loaded.buildings[loaded.notice_board_id()], "Tablica w zapisie")
	assert_eq(again.levels[again.notice_board_id()], 1, "poziom 1 po wczytaniu")
	return true


## Brak wolnego 2×2: Tablica nie staje, a po zwolnieniu miejsca staje sama.
func test_no_room_then_room_frees() -> bool:
	var grid := _start_grid()
	var t := grid.terrain
	for y in t.size:
		for x in t.size:
			grid.place(Rect2i(x, y, 1, 1), K.RAMPART)
	assert_true(not grid.place_notice_board(), "bez miejsca Tablicy nie ma")
	assert_eq(grid.notice_board_id(), 0, "Tablica nie stoi")
	# rozbierz pierwszy blok wałów 2×2 przy Dworze
	var free := Rect2i()
	var around := grid.buildings[grid.manor_id()].grow(6)
	for y in range(around.position.y, around.end.y - 1):
		for x in range(around.position.x, around.end.x - 1):
			var r := Rect2i(x, y, 2, 2)
			var walls := true
			for cy in range(r.position.y, r.end.y):
				for cx in range(r.position.x, r.end.x):
					walls = walls and grid.kinds.get(grid.building_at(Vector2i(cx, cy)), -1) == K.RAMPART
			if walls:
				free = r
				break
		if free.has_area():
			break
	assert_true(free.has_area(), "jest blok wałów 2×2 przy Dworze")
	for cy in range(free.position.y, free.end.y):
		for cx in range(free.position.x, free.end.x):
			grid.remove(grid.building_at(Vector2i(cx, cy)))
	assert_true(grid.place_notice_board(), "po zwolnieniu miejsca Tablica stoi")
	assert_eq(grid.buildings[grid.notice_board_id()], free, "na zwolnionym miejscu")
	return true


## Rozbiórka Tablicy nie przechodzi przez siatkę tak jak Targu (is_unique w BuildGrid).
func test_notice_board_is_not_demolishable_like_market() -> bool:
	var grid := _start_grid()
	grid.place_notice_board()
	var id := grid.notice_board_id()
	assert_true(BuildingTypes.is_unique(grid.kinds[id]), "Tablica jak Dwór i Targ")
	return true


## Zamek z Dworem, Targiem i Tablicą obok.
func _battle_grid() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	grid.place_market()
	grid.place_notice_board()
	return [grid, objective, grid.notice_board_id()]


func test_battle_notice_board_is_obstacle_not_target() -> bool:
	var c := _battle_grid()
	var grid: BuildGrid = c[0]
	assert_true(int(c[2]) != 0, "Tablica stoi przy Dworze")
	var cells := grid.buildings[int(c[2])]
	var b := Battle.create(grid, c[1], {U.AXE_WARRIOR: 8, U.RIDER: 3}, {U.SHIELDBEARER: 2}, SPAWN, 42)
	assert_true(not b.structures.has(int(c[2])), "Tablica nie jest budynkiem bitwy (bez wytrzymałości, nie cel)")
	assert_eq(b.obstacles.size(), 16 + 4, "16 kratek Targu i 4 Tablicy")
	var stepped := false
	while b.winner == Battle.Winner.NONE and b.tick < BattleConfig.TICK_HZ * BattleConfig.TIME_LIMIT_S:
		b.step()
		for f in b.fighters:
			if f.alive() and cells.has_point(f.cell()):
				stepped = true
	assert_true(not stepped, "nikt nie stanął na Tablicy")
	assert_true(b.winner != Battle.Winner.NONE, "bitwa się rozstrzyga")
	return true


func test_battle_with_notice_board_is_deterministic() -> bool:
	var c := _battle_grid()
	var first := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 8, U.ARCHER: 4}, {U.ARCHER: 2}, SPAWN, 7)
	first.run()
	for i in 3:
		var b := Battle.create(c[0], c[1], {U.AXE_WARRIOR: 8, U.ARCHER: 4}, {U.ARCHER: 2}, SPAWN, 7)
		b.run()
		assert_eq(b.checksum(), first.checksum(), "przebieg %d jak pierwszy" % (i + 2))
		assert_eq(b.tick, first.tick, "ten sam koniec")
	return true


## Tekstura Tablicy w każdej epoce: ma piksele, jest taka sama przy drugim wywołaniu i różni się między epokami.
func test_notice_board_art_per_age() -> bool:
	var images: Array[PackedByteArray] = []
	for age in Ages.COUNT:
		var level := Ages.total_level(age, 1)
		var a := BuildingArt.make_image(K.NOTICE_BOARD, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.NOTICE_BOARD, level, BuildingTypes.State.INTACT)
		assert_true(not a.is_invisible(), "Tablica epoki %d ma piksele" % (age + 1))
		assert_eq(a.get_data(), b.get_data(), "ten sam rysunek epoki %d" % (age + 1))
		# epoka V (#956, ADR 0126): budynki poza Dworem wyglądają jak na IV.5
		if age >= 4:
			assert_eq(a.get_data(), BuildingArt.make_image(K.NOTICE_BOARD, 20, BuildingTypes.State.INTACT).get_data(),
					"epoka %d jak IV.5" % (age + 1))
			continue
		for other in images:
			assert_true(other != a.get_data(), "epoka %d wygląda inaczej niż wcześniejsze" % (age + 1))
		images.append(a.get_data())
	return true


## Na mapie Tablica ma wygląd epoki zamku (Dworu), choć w siatce i na serwerze stoi na poziomie 1.
func test_notice_board_drawn_in_castle_age() -> bool:
	var grid := _start_grid()
	grid.place_notice_board()
	var id := grid.notice_board_id()
	assert_eq(CastleView.display_level(grid, id), 1, "epoka I: poziom 1")
	grid.levels[grid.manor_id()] = Ages.total_level(2, 3)
	assert_eq(CastleView.display_level(grid, id), Ages.total_level(2, 1), "epoka III: rysunek III.1")
	assert_eq(grid.levels[id], 1, "w siatce dalej poziom 1")
	var market := grid.market_id()
	assert_eq(CastleView.display_level(grid, market), 1, "Targ bez zmian")
	return true
