extends TestCase
## Kwatera weteranów w Donżonie (#817, ADR 0113): odblokowania jednostek dziedzictwa z serwera (`player_rewards`,
## rodzaj `legacy_unit`) trafiają do jednego LegacyUnits, karta Donżonu ma wtedy przycisk Kwatery weteranów,
## a Donżon proporzec w kolorze najlepszej ligi (raz narysowana tekstura na ligę).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const VIEW := Vector2(320, 180)
const Main := preload("res://scripts/main.gd")


func test_fill_keeps_best_league_and_skips_bad_rows() -> bool:
	var l := LegacyUnits.new()
	LegacyNet.fill(l, [
		{"unit": U.HARCOWNIK, "league": 3}, {"unit": U.HARCOWNIK, "league": 5}, {"unit": U.HARCOWNIK, "league": 4},
		{"unit": U.RIDER, "league": 5}, {"unit": U.HARCOWNIK, "league": 6}, {"unit": U.HARCOWNIK, "league": -1},
		{"unit": float(U.HARCOWNIK) + 0.5, "league": 5}, {"unit": U.HARCOWNIK, "league": 4.5},
		{"unit": "38", "league": 5}, {"league": 5}, "zły", null,
	])
	assert_eq(l.unlocked, {U.HARCOWNIK: 5} as Dictionary[int, int], "najlepsza liga, złe wiersze pominięte")
	assert_eq(l.best_league(), 5, "proporzec Cesarskiej")
	assert_eq(l.first_unit(), U.HARCOWNIK, "Kwatera zaznacza Harcownika")
	LegacyNet.fill(l, [{"unit": float(U.HARCOWNIK), "league": 3.0}])
	assert_eq(l.unlocked, {U.HARCOWNIK: 3} as Dictionary[int, int], "liczby z JSON-a (float), stare wpisy znikają")
	LegacyNet.fill(l, null)
	assert_true(l.unlocked.is_empty(), "nie tablica: bez odblokowań")
	assert_eq(l.best_league(), -1, "bez proporca")
	assert_eq(l.first_unit(), -1, "bez jednostki")
	assert_true(LegacyNet.LIST_PATH.contains("kind=eq.legacy_unit") and LegacyNet.LIST_PATH.contains("select=unit,league"),
			"tylko jednostki dziedzictwa, jednostka i liga")
	return true


func test_client_loads_legacy() -> bool:
	var session_path := "user://test_legacy_session.json"
	SupabaseSession.clear(session_path)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), session_path, "user://test_legacy_sync.json")
	net.fake_transport = true
	var got: Array[bool] = []
	net.legacy_loaded.connect(func(ok: bool) -> void: got.append(ok))
	var shared := net.legacy
	net._process(0.0)
	assert_eq(net.legacy_requests, 0, "bez połączenia nic")
	assert_true(net.legacy.unlocked.is_empty(), "offline bez odblokowań")
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000000817", "is_anonymous": true},
	}))
	net._process(0.0)
	net._process(0.0)
	assert_eq(net.legacy_requests, 1, "po połączeniu jedno pobranie")
	net.handle_legacy(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify([{"unit": U.HARCOWNIK, "league": 3}]))
	assert_eq(got, [true] as Array[bool], "legacy_loaded(true)")
	assert_eq(net.legacy.league(U.HARCOWNIK), 3, "Stalowy Harcownik z serwera")
	assert_true(net.legacy == shared, "ta sama instancja dla rekrutacji i karty")
	net._process(0.0)
	assert_eq(net.legacy_requests, 1, "świeże odblokowania: bez ponownego pobrania")
	net.load_legacy()
	net.handle_legacy(HTTPRequest.RESULT_SUCCESS, 500, "zły")
	assert_eq(got, [true, false] as Array[bool], "legacy_loaded(false)")
	assert_eq(net.legacy.league(U.HARCOWNIK), 3, "błąd zostawia odblokowania")
	net.load_legacy()
	net.handle_legacy(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_eq(got, [true, false, false] as Array[bool], "brak sieci bez wyjątku")
	net.free()
	SupabaseSession.clear(session_path)
	return true


## Proporzec z makiety: maszt, płachta i cień tylko z palety, w prawym górnym rogu; liga spoza 0..5 nic nie rysuje.
func test_banner_pixels_from_palette() -> bool:
	for league in Palette.LEAGUES.size():
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		BuildingArt.draw_veteran_banner(img, league)
		var allowed: Array[Color] = [Palette.WOOD[0], Palette.LEAGUES[league], Palette.LEAGUE_SHADES[league]]
		var count := 0
		for y in 16:
			for x in 16:
				var c := img.get_pixel(x, y)
				if c.a == 0.0:
					continue
				count += 1
				assert_true(allowed.has(c), "liga %d: piksel (%d, %d) z palety" % [league, x, y])
				assert_true(x >= 9 and x <= 13 and y >= 1 and y <= 5, "liga %d: w prawym górnym rogu" % league)
		assert_eq(count, 16, "maszt 5, płachta 8 (jeden piksel cienia na niej), cień 3")
		assert_eq(img.get_pixel(13, 1), Palette.WOOD[0], "maszt")
		assert_eq(img.get_pixel(9, 1), Palette.LEAGUES[league], "płachta")
		assert_eq(img.get_pixel(9, 2), Palette.LEAGUE_SHADES[league], "cień na płachcie")
		assert_eq(img.get_pixel(11, 3), Palette.LEAGUE_SHADES[league], "cień pod płachtą")
	for league: int in [-1, Palette.LEAGUES.size()]:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		BuildingArt.draw_veteran_banner(img, league)
		assert_true(img.get_used_rect().size == Vector2i.ZERO, "liga %d: bez proporca" % league)
	return true


## Proporzec tylko na całym Donżonie, w każdej epoce; osobny wpis w cache na ligę, rysowany raz.
func test_banner_texture_cache() -> bool:
	var tex := BuildingTextures.new()
	var intact := BuildingTypes.State.INTACT
	for level: int in [1, Ages.total_level(1, 1), Ages.total_level(2, 1), Ages.total_level(3, 1)]:
		var plain := tex.draw_building(K.KEEP, level).get_image()
		var flagged := tex.draw_building(K.KEEP, level, intact, 0, false, 0, Vector2i.ZERO, 3).get_image()
		assert_true(plain.get_data() != flagged.get_data(), "poziom %d: proporzec widać" % level)
		assert_eq(flagged.get_pixel(13, 1), Palette.WOOD[0], "poziom %d: maszt" % level)
		assert_eq(flagged.get_pixel(9, 1), Palette.LEAGUES[3], "poziom %d: płachta Stalowej" % level)
	var before := tex.cached_count()
	tex.draw_building(K.KEEP, 1, intact, 0, false, 0, Vector2i.ZERO, 3)
	assert_eq(tex.cached_count(), before, "druga klatka z cache")
	tex.draw_building(K.KEEP, 1, intact, 0, false, 0, Vector2i.ZERO, 4)
	assert_eq(tex.cached_count(), before + 1, "inna liga, nowa tekstura")
	assert_true(BuildingTextures.key(K.KEEP, 1, intact, 0, false, 0, Vector2i.ZERO, 3)
			!= BuildingTextures.key(K.KEEP, 1, intact, 0, false, 0, Vector2i.ZERO, -1), "klucz z ligą proporca")
	assert_true(BuildingTextures.key(K.KEEP, 1, intact, 0, false, 0, Vector2i.ZERO, 3)
			!= BuildingTextures.key(K.KEEP, 1, intact, 0, false, 0, Vector2i.ZERO, 4), "każda liga osobno")
	assert_eq(BuildingTextures.banner_of(K.KEEP, 1, BuildingTypes.State.CRACKED, 3), -1, "uszkodzony bez proporca")
	assert_eq(BuildingTextures.banner_of(K.KEEP, 0, intact, 3), -1, "plac budowy bez proporca")
	assert_eq(BuildingTextures.banner_of(K.TOWER, 1, intact, 3), -1, "tylko Donżon")
	assert_eq(BuildingTextures.banner_of(K.KEEP, 1, intact, 9), -1, "liga spoza palety")
	var tower := tex.draw_building(K.TOWER, 1).get_image()
	assert_eq(tex.draw_building(K.TOWER, 1, intact, 0, false, 0, Vector2i.ZERO, 3).get_image().get_data(),
			tower.get_data(), "inny budynek ignoruje proporzec")
	return true


## Przycisk Kwatery weteranów: tylko na karcie Donżonu z odblokowaniem; w rzędzie przycisków zaraz przed X.
func test_card_button() -> bool:
	var l := LegacyUnits.new()
	assert_true(not Main.veteran_quarters_visible(K.KEEP, false, l), "bez odblokowania karta bez zmian")
	assert_true(not Main.veteran_quarters_visible(K.KEEP, false, null), "bez klienta sieci bez przycisku")
	l.unlock(U.HARCOWNIK, 3)
	assert_true(Main.veteran_quarters_visible(K.KEEP, false, l), "z odblokowaniem przycisk")
	assert_true(not Main.veteran_quarters_visible(K.KEEP, true, l), "Donżon ze starym zleceniem: zwykła karta")
	assert_true(not Main.veteran_quarters_visible(K.STABLE, false, l), "tylko Donżon")
	var buttons := Hud.card_buttons(false, false, true, false, false, true)
	assert_eq(buttons, [Hud.CardButton.VETERANS, Hud.CardButton.CLOSE] as Array[int], "Kwatera zaraz przed X")
	var rows := Hud.card_rects(VIEW, false, false, true, false, false, true)
	var r := rows[0]
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku ≥ 12×12")
	assert_eq(r.size, Hud.CARD_BUTTON_SIZE, "ikona hełmu w węższym przycisku (#758)")
	assert_true(r.position.x - PixelFont.text_width(Hud.VETERANS_LABEL) - 8 - PixelUi.TIP_GAP >= 0, "dymek na ekranie")
	assert_eq(r.end.x + Hud.BUTTON_GAP, rows[1].position.x, "obok X")
	assert_true(absf((r.position.x + rows[1].end.x) / 2.0 - VIEW.x / 2.0) <= 0.5, "para wyśrodkowana")
	var lines := Hud.card_lines(Main.KEEP_INFO, "", Hud.card_text_width(rows)).size()
	var panel := Hud.card_panel(VIEW, lines, false, false, true, false, false, true)
	assert_true(panel.encloses(r) and panel.encloses(rows[1]), "w karcie")
	assert_eq(Hud.target_at(r.get_center(), VIEW, 0.0, VIEW.x, false, true, false, false, false, true, false, false,
			false, false, false, false, true), Hud.Target.CARD + Hud.CardButton.VETERANS, "dotyk trafia w Kwaterę")
	assert_true(r.position.x >= Hud.CORNER_INSET and rows[1].end.x <= VIEW.x - Hud.CORNER_INSET, "z dala od krawędzi")
	assert_eq(Hud.card_label(Hud.CardButton.VETERANS), Hud.VETERANS_LABEL, "napis przycisku")
	return true


## Kwatera otwiera Wojsko na zakładce epoki Harcownika z nim zaznaczonym.
func test_quarters_open_on_unit() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.keep_spot(64), K.KEEP, Ages.total_level(1, 1))
	var rec := Recruitment.new()
	rec.legacy.unlock(U.HARCOWNIK, 4)
	var panel := RecruitPanel.new()
	panel.recruitment = rec
	panel.grid = grid
	panel.age = 1
	panel.open_unit(rec.legacy.first_unit())
	assert_eq(panel.era_tab, UnitTypes.age(U.HARCOWNIK), "zakładka epoki I")
	assert_eq(panel.selected, U.HARCOWNIK, "Harcownik zaznaczony")
	assert_true(panel.visible, "ekran otwarty")
	panel.open_unit(-1)
	assert_eq(panel.era_tab, 1, "bez jednostki: zakładka bieżącej epoki")
	panel.free()
	return true
