extends TestCase
## Trofeum sezonu (#822, ADR 0109): ozdoba 1×1 z sezonem i ligą w zapisie (zgodnie z `*_season_trophies.sql`),
## najwyżej jedno na sezon, bez poziomów, kosztu i paska budowy. W bitwie jest jak pusta kratka: nie jest celem,
## przechodzi się przez nie, a bitwa z trofeami przebiega dokładnie jak bez nich (weryfikator serwera tak samo).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261217100000_season_trophies.sql"
const Main := preload("res://scripts/main.gd")


## Zamek z Dworem na seedzie 1337 i wolne kratki obok Dworu (w stronę miejsca startu atakujących).
func _grid() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var manor := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return [grid, manor]


## Wolne kratki pod trofeum najbliżej Dworu, w stałej kolejności.
func _free_cells(grid: BuildGrid, manor: int, count: int) -> Array[Vector2i]:
	var r := grid.buildings[manor].grow(2)
	var out: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y)
			if out.size() < count and grid.can_place_trophy(c):
				out.append(c)
	return out


func test_trophy_kind_rules() -> bool:
	assert_eq(K.TROPHY, 50, "rodzaj 50 jak na serwerze")
	assert_eq(BuildingTypes.size_of(K.TROPHY), Vector2i.ONE, "1×1")
	assert_true(not BuildingTypes.has_levels(K.TROPHY), "bez poziomów")
	assert_true(not BuildingTypes.BUILD_BAR.has(K.TROPHY), "poza paskiem budowy")
	assert_eq(BuildingTypes.category(K.TROPHY), -1, "poza kategoriami budowy")
	assert_true(BuildingTypes.is_decoration(K.TROPHY), "ozdoba")
	assert_true(not BuildingTypes.is_unique(K.TROPHY), "da się rozebrać")
	assert_eq(BuildConfig.cost(K.TROPHY, 1), [0, 0, 0, 0], "bez kosztu")
	assert_eq(BuildConfig.time_ms(K.TROPHY, 1), 0, "bez czasu budowy")
	assert_true(BuildConfig.is_unlocked(K.TROPHY, Research.new()), "bez technologii")
	return true


func test_place_trophy_one_per_season() -> bool:
	var c := _grid()
	var grid: BuildGrid = c[0]
	var cells := _free_cells(grid, c[1], 3)
	var id := grid.place_trophy(cells[0], 1, 4)
	assert_true(id != 0, "trofeum Sezonu 1 staje")
	assert_eq(grid.levels[id], 1, "od razu na poziomie 1")
	assert_eq(grid.trophies[id], Vector2i(1, 4), "sezon i liga")
	assert_eq(grid.place_trophy(cells[1], 1, 4), 0, "drugie trofeum tego samego sezonu odrzucone")
	assert_true(grid.place_trophy(cells[1], 2, 0) != 0, "trofeum innego sezonu staje")
	assert_eq(grid.place_trophy(cells[2], 3, 6), 0, "zła liga odrzucona")
	assert_eq(grid.place_trophy(cells[0], 3, 1), 0, "zajęta kratka odrzucona")
	assert_true(grid.remove(id), "rozbiórka")
	assert_true(not grid.trophies.has(id), "rozbiórka zdejmuje sezon i ligę")
	assert_true(not grid.has_trophy(1), "trofeum Sezonu 1 można postawić znów")
	assert_true(grid.place_trophy(cells[2], 1, 4) != 0, "po rozbiórce trofeum wraca do kolekcji")
	return true


func test_trophy_not_in_fort_gap() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var a := grid.manor_spot(64).position + Vector2i(0, -6)
	assert_true(grid.place(Rect2i(a, Vector2i.ONE), K.RAMPART) != 0, "wał z lewej")
	assert_true(grid.place(Rect2i(a + Vector2i(2, 0), Vector2i.ONE), K.RAMPART) != 0, "wał z prawej")
	var gap := a + Vector2i(1, 0)
	assert_true(grid.is_fort_gap_any(gap), "między wałami jest luka")
	assert_true(not grid.can_place_trophy(gap), "trofeum nie zasłoni luki w umocnieniach")
	assert_eq(grid.place_trophy(gap, 1, 0), 0, "nie staje w luce")
	return true


func test_save_round_trip_keeps_season_and_league() -> bool:
	var c := _grid()
	var grid: BuildGrid = c[0]
	var cells := _free_cells(grid, c[1], 2)
	var t1 := grid.place_trophy(cells[0], 1, 5)
	var t2 := grid.place_trophy(cells[1], 2, 2)
	var data := grid.save_data()
	var entries: Array = data["buildings"]
	for e: Array in entries:
		if int(e[1]) == K.TROPHY:
			assert_eq(e.size(), 9, "wpis trofeum ma sezon i ligę")
			assert_eq(int(e[2]), 1, "poziom 1 jak na serwerze")
		else:
			assert_eq(e.size(), 7, "zwykły budynek bez zmian")
	var copy := BuildGrid.new(TerrainMap.generate(1337))
	assert_eq(copy.load_data(JSON.parse_string(JSON.stringify(data)) as Dictionary), 0, "nic nie pominięte")
	assert_eq(copy.trophies[t1], Vector2i(1, 5), "Sezon 1, Cesarska")
	assert_eq(copy.trophies[t2], Vector2i(2, 2), "Sezon 2, Żelazna")
	assert_eq(copy.save_data(), grid.save_data(), "zapis po wczytaniu taki sam")
	return true


func test_load_skips_bad_trophies() -> bool:
	var c := _grid()
	var grid: BuildGrid = c[0]
	var cells := _free_cells(grid, c[1], 4)
	var data := grid.save_data()
	var list: Array = data["buildings"]
	list.append([90, K.TROPHY, 1, cells[0].x, cells[0].y, 1, 1])
	list.append([91, K.TROPHY, 1, cells[1].x, cells[1].y, 1, 1, 1, 9])
	list.append([92, K.TROPHY, 1, cells[2].x, cells[2].y, 1, 1, 1, 3])
	list.append([93, K.TROPHY, 1, cells[3].x, cells[3].y, 1, 1, 1, 0])
	var copy := BuildGrid.new(TerrainMap.generate(1337))
	assert_eq(copy.load_data(data), 3, "bez sezonu, zła liga i drugie trofeum Sezonu 1 pominięte")
	assert_eq(copy.trophies.size(), 1, "zostaje jedno trofeum")
	assert_eq(copy.trophies[92], Vector2i(1, 3), "pierwsze poprawne")
	return true


func test_battle_trophy_is_empty_cell() -> bool:
	var c := _grid()
	var grid: BuildGrid = c[0]
	var plain := BuildGrid.new(TerrainMap.generate(1337))
	plain.load_data(grid.save_data())
	var cells := _free_cells(grid, c[1], 6)
	var ids: Array[int] = []
	for i in cells.size():
		ids.append(grid.place_trophy(cells[i], i + 1, i))
	var army := {U.AXE_WARRIOR: 8, U.RIDER: 3, U.ARCHER: 4}
	var b := Battle.create(grid, c[1], army, {U.SHIELDBEARER: 2}, SPAWN, 42)
	for id in ids:
		assert_true(not b.structures.has(id), "trofeum nie jest budynkiem bitwy (bez wytrzymałości, nie cel)")
	assert_true(b.obstacles.is_empty(), "trofeum nie jest przeszkodą")
	var bare := Battle.create(plain, c[1], army, {U.SHIELDBEARER: 2}, SPAWN, 42)
	b.run()
	bare.run()
	assert_eq(b.checksum(), bare.checksum(), "bitwa z trofeami przebiega jak bez nich")
	assert_eq(b.tick, bare.tick, "ten sam koniec")
	assert_eq(b.winner, bare.winner, "ten sam zwycięzca")
	return true


func test_trophy_art_per_league() -> bool:
	var seen := {}
	for league in Palette.LEAGUES.size():
		var img := BuildingArt.make_image(K.TROPHY, league + 1, BuildingTypes.State.INTACT)
		assert_eq(img.get_size(), Vector2i(8, 8), "8×8")
		assert_eq(img.get_pixel(3, 3), Palette.LEAGUES[league], "cyfra w kolorze ligi %d" % league)
		assert_eq(img.get_pixel(3, 6), Palette.LEAGUE_SHADES[league], "cokół w ciemnym kolorze ligi %d" % league)
		seen[img.get_data()] = true
	assert_eq(seen.size(), Palette.LEAGUES.size(), "każda liga wygląda inaczej")
	var grid := _grid()[0] as BuildGrid
	var id := grid.place_trophy(_free_cells(grid, _grid()[1], 1)[0], 1, 4)
	assert_eq(CastleView.display_level(grid, id), 5, "Złota rysuje się na poziomie 5 (liga + 1)")
	return true


## Reguły serwera (`*_season_trophies.sql`) to reguły gry: rodzaj, kształt wpisu i jedno trofeum na sezon.
func test_server_trophy_rules_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("private.json_int(x.e -> 1, 0, 2147483647) = %d" % K.TROPHY), "serwer zna rodzaj trofeum")
	assert_true(sql.contains("private.json_int(x.e -> 8, 0, %d)" % (Palette.LEAGUES.size() - 1)), "liga 0..5")
	assert_true(sql.contains("jsonb_array_length(x.e) = 9"), "wpis z sezonem i ligą")
	assert_true(sql.contains("having count(*) > 1"), "jedno trofeum na sezon")
	return true


func test_collection_parse() -> bool:
	var got := TrophyNet.parse([
		{"season": 1, "league": 4}, {"season": 3, "league": 0}, {"season": 2, "league": 5},
		{"season": 3, "league": 2}, {"season": 0, "league": 1}, {"season": 4, "league": 6},
		{"season": 5.5, "league": 1}, {"season": "6", "league": 1}, "zły", {"season": 7},
	])
	assert_eq(got, [Vector2i(3, 0), Vector2i(2, 5), Vector2i(1, 4)] as Array[Vector2i],
			"najnowszy sezon pierwszy, złe i powtórzone wiersze pominięte")
	assert_eq(TrophyNet.parse(null), [] as Array[Vector2i], "nie tablica: pusto")
	assert_eq(TrophyNet.LEAGUE_NAMES.size(), Palette.LEAGUES.size(), "nazwa na każdą ligę")
	assert_eq(TrophyNet.league_name(4), "Złota", "liga 4")
	assert_eq(TrophyNet.league_name(9), "", "spoza lig pusto")
	return true


func test_client_loads_collection() -> bool:
	var session_path := "user://test_trophy_session.json"
	SupabaseSession.clear(session_path)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), session_path, "user://test_trophy_sync.json")
	net.fake_transport = true
	var got: Array[bool] = []
	net.trophies_loaded.connect(func(ok: bool) -> void: got.append(ok))
	net._process(0.0)
	assert_eq(net.trophy_requests, 0, "bez połączenia nic")
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000000822", "is_anonymous": true},
	}))
	net._process(0.0)
	net._process(0.0)
	assert_eq(net.trophy_requests, 1, "po połączeniu jedno pobranie")
	net.handle_trophies(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify([{"season": 1, "league": 4}]))
	assert_eq(got, [true] as Array[bool], "trophies_loaded(true)")
	assert_eq(net.trophies, [Vector2i(1, 4)] as Array[Vector2i], "kolekcja z serwera")
	net._process(0.0)
	assert_eq(net.trophy_requests, 1, "świeża kolekcja: bez ponownego pobrania")
	net.load_trophies()
	net.handle_trophies(HTTPRequest.RESULT_SUCCESS, 500, "zły")
	assert_eq(got, [true, false] as Array[bool], "trophies_loaded(false)")
	assert_eq(net.trophies, [Vector2i(1, 4)] as Array[Vector2i], "błąd zostawia listę")
	assert_true(TrophyNet.LIST_PATH.contains("kind=eq.trophy"), "tylko trofea")
	net.free()
	SupabaseSession.clear(session_path)
	return true


func test_panel_trophy_tab_layout_and_texts() -> bool:
	var view := Vector2(320, 180)
	var b := Hud.content_bounds(view, Rect2())
	var tabs := BuildPanel.tab_rects(b.x, b.y)
	assert_eq(tabs.size(), BuildingTypes.CATEGORY_NAMES.size() + 1, "zakładka Trofea za kategoriami")
	var tab := tabs[BuildPanel.TROPHY_TAB]
	assert_true(tab.size.x >= 12 and tab.size.y >= 12, "cel dotyku ≥ 12×12")
	assert_eq(tab.end.x, b.y, "przy prawej krawędzi treści")
	assert_true(tabs[BuildPanel.TROPHY_TAB - 1].end.x < tab.position.x, "nie nachodzi na Wojsko")
	assert_eq(BuildPanel.target_at(tab.get_center(), view, b.x, b.y, 0), BuildPanel.Target.TAB + BuildPanel.TROPHY_TAB,
			"dotyk zakładki")
	var width := int(b.y - b.x) - 2 * BuildPanel.TEXT_IN
	var cases: Array = [[Vector2i.ZERO, false]]
	for l in Palette.LEAGUES.size():
		cases.append([Vector2i(12, l), l % 2 == 0])
	for c: Array in cases:
		var lines := BuildPanel.trophy_lines(c[0] as Vector2i, c[1] as bool, width)
		assert_true(lines.size() <= BuildPanel.DETAIL_LINES, "najwyżej DETAIL_LINES linii")
		for l: Array in lines:
			var w := PixelFont.text_width(l[0] as String)
			if not (l[2] as String).is_empty():
				w += 6 + PixelFont.text_width(l[2] as String)
			assert_true(w <= width, "„%s” mieści się" % l[0])
	assert_eq(BuildPanel.trophy_lines(Vector2i(1, 4), true, width)[0][2], BuildPanel.TROPHY_PLACED, "stoi: Na zamku")
	var tiles := BuildPanel.tile_rects(b.x, b.y, 8)
	assert_true(PixelFont.text_width(BuildPanel.trophy_label(99)) <= tiles[0].size.x - BuildPanel.TROPHY_W - 1,
			"„Sezon 99” obok rysunku")
	assert_true(tiles.back().end.y <= BuildPanel.DETAIL_Y, "osiem trofeów nad szczegółami")
	return true


func test_panel_places_trophy_once() -> bool:
	var panel := BuildPanel.new()
	panel.research = Research.new()
	panel.trophies = [Vector2i(2, 5), Vector2i(1, 4)] as Array[Vector2i]
	panel.placed_seasons = [1] as Array[int]
	var asked: Array[Vector2i] = []
	panel.trophy_requested.connect(func(s: int, l: int) -> void: asked.append(Vector2i(s, l)))
	panel.select(K.TROPHY)
	assert_true(panel.in_trophies(), "trofeum otwiera zakładkę Trofea")
	panel._activate(BuildPanel.Target.TAB)
	assert_true(not panel.in_trophies(), "zakładka kategorii budynków")
	panel._activate(BuildPanel.Target.TAB + BuildPanel.TROPHY_TAB)
	assert_eq(panel.picked_trophy(), Vector2i(2, 5), "najnowsze trofeum zaznaczone")
	panel._activate(BuildPanel.Target.TILE + 1)
	assert_true(not panel.can_place_trophy(), "Sezon 1 już stoi")
	panel._activate(BuildPanel.Target.PLACE)
	assert_true(asked.is_empty(), "Postaw wyłączone")
	panel._activate(BuildPanel.Target.TILE)
	panel._activate(BuildPanel.Target.PLACE)
	assert_eq(asked, [Vector2i(2, 5)] as Array[Vector2i], "Postaw: Sezon 2, Cesarska")
	panel.trophies.clear()
	assert_true(not panel.can_place_trophy(), "pusta kolekcja: nic do postawienia")
	panel.free()
	return true


func test_main_trophy_rules_and_messages() -> bool:
	var c := _grid()
	var grid: BuildGrid = c[0]
	var cells := _free_cells(grid, c[1], 2)
	assert_true(Main.trophy_fits(grid, cells[0], Vector2i(1, 4)), "wolna kratka")
	assert_true(not Main.trophy_fits(grid, cells[0], Vector2i.ZERO), "bez wybranego trofeum nic")
	grid.place_trophy(cells[0], 1, 4)
	assert_true(not Main.trophy_fits(grid, cells[1], Vector2i(1, 4)), "Sezon 1 już stoi")
	assert_true(not Main.trophy_fits(grid, cells[0], Vector2i(2, 4)), "zajęta kratka")
	assert_eq(Main.placed_seasons(grid), [1] as Array[int], "sezony na zamku")
	for l in Palette.LEAGUES.size():
		assert_true(PixelFont.text_width(Main.trophy_card_info(Vector2i(1, l))) <= Hud.CARD_MIN_W - 8, "linia karty mieści się")
	assert_true(PixelFont.text_width(Main.trophy_title(99)) <= Hud.CARD_MIN_W - 8, "tytuł karty mieści się")
	for text: String in [Hud.demolish_confirm_text(K.TROPHY, 1, 1), Main.TROPHY_BUILD_MESSAGE % 99, Main.TROPHY_NO_PLACE,
			Main.TROPHY_PLACED_MESSAGE % 99, Main.TROPHY_REMOVED_MESSAGE, Main.TROPHY_NOT_OWNED, Main.build_message(K.TROPHY)]:
		assert_true(PixelFont.text_width(text) <= Hud.MESSAGE_MAX_WIDTH, "„%s” mieści się na pasku" % text)
	return true
