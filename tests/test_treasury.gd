extends TestCase
## Skarbiec (#832, ADR 0108): stan z Edge Function `showcase`, żądania wyboru, plik offline, klient, panel
## z zakładkami i przycisk obok Poczty w okienku władcy.

const VIEW := Vector2(320, 180)
const SESSION_PATH := "user://test_treasury_session.json"
const SYNC_PATH := "user://test_treasury_sync.json"
const CACHE_PATH := "user://test_treasury_cache.json"
const UID := "00000000-0000-0000-0000-0000000008a2"
const EDGE := "res://supabase/functions/showcase/index.ts"


## Odpowiedź `state`: herby z sezonów 1–2, odznaki ligi i Pionier, Złoty tytuł z sezonu 2, Harcownik z dwóch lig.
func _response() -> Dictionary:
	var h := UnitTypes.Unit.HARCOWNIK
	return {
		"crests": [[2, 4], [1, 2]],
		"badges": [
			{"kind": "league_badge", "season": 2, "league": 4},
			{"kind": "pioneer", "season": 1},
			{"kind": "pve_top10", "season": 1, "age": 2},
		],
		"title": {"season": 2, "league": 4},
		"legacy": [{"season": 2, "unit": h, "league": 4}, {"season": 1, "unit": h, "league": 3}],
		"picks": {"title_hidden": false},
		"legacy_picks": {},
		"showcase": {"crest_season": 2, "crest_league": 4, "badge_league": 4},
	}


func _state() -> TreasuryNet.State:
	return TreasuryNet.parse_state(_response())


func test_parse_state() -> bool:
	var s := _state()
	assert_true(s != null, "stan")
	assert_eq(s.crests, [Vector2i(2, 4), Vector2i(1, 2)] as Array[Vector2i], "herby")
	assert_eq(s.badges.size(), 3, "odznaki")
	assert_eq(s.badges[1].kind, TreasuryNet.BadgeKind.PIONEER, "Pionier")
	assert_eq(s.badges[2].age, 2, "epoka top 10 PvE")
	assert_eq(s.title, Vector2i(2, 4), "tytuł")
	assert_eq(s.legacy.size(), 2, "jednostki")
	assert_eq(s.showcase["crest_league"], 4, "pokaz")
	assert_eq(s.newest_season(), 2, "najnowszy sezon")
	assert_true(TreasuryNet.parse_state("x") == null and TreasuryNet.parse_state(null) == null, "nie słownik")
	var bad := _response()
	bad["crests"] = [[0, 1], [3, 9], ["a", 1], [4, 1.5], [5, 1]]
	bad["badges"] = [{"kind": "zloto", "season": 1}, {"kind": "league_badge", "season": 1}, "x"]
	bad["legacy"] = [{"season": 1, "unit": 999, "league": 1}]
	bad["title"] = {"season": -1, "league": 2}
	bad["legacy_picks"] = {"abc": 1, str(UnitTypes.Unit.HARCOWNIK): 0}
	var b := TreasuryNet.parse_state(bad)
	assert_eq(b.crests, [Vector2i(5, 1)] as Array[Vector2i], "złe herby odpadają")
	assert_eq(b.badges.size(), 0, "złe odznaki odpadają")
	assert_eq(b.legacy.size(), 0, "jednostka spoza dziedzictwa odpada")
	assert_eq(b.title, Vector2i.ZERO, "zły tytuł")
	assert_true(b.legacy_picks.is_empty(), "złe wybory proporca")
	var round := TreasuryNet.parse_state(TreasuryNet.to_data(s))
	assert_eq(TreasuryNet.to_data(round), TreasuryNet.to_data(s), "to_data i parse_state w obie strony")
	return true


## Domyślny pokaz: najnowszy herb, najnowsza odznaka ligi (nie Pionier), proporzec najwyższej ligi.
func test_shown_defaults_and_picks() -> bool:
	var s := _state()
	var h := UnitTypes.Unit.HARCOWNIK
	assert_eq(s.shown_crest(), 0, "domyślnie najnowszy herb")
	assert_eq(s.shown_badge(), 0, "domyślnie odznaka ligi")
	assert_eq(s.shown_legacy(h), 0, "domyślnie najwyższa liga")
	var r := _response()
	r["picks"] = {"crest_season": 1, "badge_kind": "pioneer", "badge_season": 1, "title_hidden": true}
	r["legacy_picks"] = {str(h): 1}
	var p := TreasuryNet.parse_state(r)
	assert_eq(p.shown_crest(), 1, "wybrany herb")
	assert_eq(p.shown_badge(), 1, "wybrany Pionier")
	assert_eq(p.shown_legacy(h), 1, "wybrany wariant proporca")
	assert_true(p.title_hidden, "tytuł ukryty")
	r["badges"] = [{"kind": "pioneer", "season": 1}]
	r["picks"] = {}
	assert_eq(TreasuryNet.parse_state(r).shown_badge(), -1, "Pionier nie jest domyślny")
	assert_eq(TreasuryNet.State.new().shown_crest(), -1, "bez herbów")
	return true


## Treść żądań jak w Edge Function `showcase`.
func test_requests() -> bool:
	assert_eq(TreasuryNet.state_request(), {"action": "state"}, "stan")
	assert_eq(TreasuryNet.crest_request(3), {"action": "pick", "slot": "crest", "season": 3}, "herb")
	assert_eq(TreasuryNet.crest_request(0), {"action": "pick", "slot": "crest"}, "herb domyślny")
	assert_eq(TreasuryNet.badge_request(TreasuryNet.BadgeKind.PVE_TOP10, 2),
			{"action": "pick", "slot": "badge", "kind": "pve_top10", "season": 2}, "odznaka")
	assert_eq(TreasuryNet.badge_request(-1, 0), {"action": "pick", "slot": "badge"}, "odznaka domyślna")
	assert_eq(TreasuryNet.title_request(true), {"action": "pick", "slot": "title", "hidden": true}, "tytuł")
	assert_eq(TreasuryNet.pennant_request(1), {"action": "pick", "slot": "pennant", "season": 1}, "proporzec")
	var edge := FileAccess.get_file_as_string(EDGE)
	assert_true(edge.contains("showcase"), "Edge Function istnieje")
	for word: String in TreasuryNet.BADGE_KINDS + [TreasuryNet.SLOT_CREST, TreasuryNet.SLOT_BADGE,
			TreasuryNet.SLOT_TITLE, TreasuryNet.SLOT_PENNANT]:
		assert_true(edge.contains("\"%s\"" % word) or edge.contains("'%s'" % word), "%s w funkcji" % word)
	return true


## Plik offline: stan i obejrzany sezon tylko dla tego samego konta.
func test_cache() -> bool:
	SaveGame.delete(CACHE_PATH)
	assert_true(TreasuryNet.cached_state(CACHE_PATH, UID) == null, "bez pliku")
	assert_eq(TreasuryNet.write_cache(CACHE_PATH, "", _state(), 1), ERR_UNAUTHORIZED, "bez konta nie zapisuje")
	assert_eq(TreasuryNet.write_cache(CACHE_PATH, UID, _state(), 0), OK, "zapis")
	var cached := TreasuryNet.cached_state(CACHE_PATH, UID)
	assert_true(cached != null and cached.crests.size() == 2, "stan z pliku")
	assert_eq(TreasuryNet.seen_season(CACHE_PATH, UID), 0, "nic nie obejrzane")
	assert_eq(TreasuryNet.write_cache(CACHE_PATH, UID, null, 2), OK, "sam obejrzany sezon")
	assert_eq(TreasuryNet.seen_season(CACHE_PATH, UID), 2, "obejrzany sezon")
	assert_true(TreasuryNet.cached_state(CACHE_PATH, UID) != null, "stan zostaje")
	assert_true(TreasuryNet.cached_state(CACHE_PATH, "inny") == null, "inne konto nie widzi pliku")
	assert_eq(TreasuryNet.seen_season(CACHE_PATH, "inny"), 0, "inne konto bez obejrzanego sezonu")
	SaveGame.delete(CACHE_PATH)
	return true


func test_client() -> bool:
	SupabaseSession.clear(SESSION_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	c.fake_transport = true
	assert_true(not c.load_treasury(), "bez sieci nic nie idzie")
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	var loaded: Array = []
	c.treasury_loaded.connect(func(s: TreasuryNet.State, error: String) -> void: loaded.append([s != null, error]))
	assert_eq(TreasuryNet.PATH, "/functions/v1/showcase", "ścieżka Edge Function")
	assert_true(c.load_treasury(), "stan")
	assert_true(c.is_treasury_busy(), "w drodze")
	assert_true(not c.pick_showcase(TreasuryNet.crest_request(1)), "naraz jedno żądanie")
	assert_eq(c.treasury_requests, [{"action": "state"}], "treść stanu")
	c.handle_treasury(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify(_response()))
	assert_eq(loaded, [[true, ""]], "stan przyszedł")
	assert_true(c.treasury != null and c.treasury.crests.size() == 2, "stan zostaje w kliencie")
	assert_true(c.pick_showcase(TreasuryNet.crest_request(1)), "wybór")
	assert_eq(c.treasury_requests[1], TreasuryNet.crest_request(1), "treść wyboru")
	c.handle_treasury(HTTPRequest.RESULT_SUCCESS, 403, "{\"error\": \"reward_not_owned\"}")
	assert_eq(loaded[1], [false, "reward_not_owned"], "kod błędu z serwera")
	assert_true(c.treasury != null, "błąd nie kasuje stanu")
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	c.free()
	return true


## Panel: kafelki, znak pokazu, przyciski i żądania; offline bez zmian.
func test_panel_actions() -> bool:
	var p := TreasuryPanel.new()
	var picks: Array = []
	var placed: Array = []
	p.pick_requested.connect(func(body: Dictionary) -> void: picks.append(body))
	p.trophy_requested.connect(func(s: int, l: int, pl: int) -> void: placed.append(Vector3i(s, l, pl)))
	p.trophies = [Vector3i(1, 4, 0)] as Array[Vector3i]
	p.open(_state(), true)
	assert_eq(p.item_count(TreasuryPanel.Tab.CRESTS), 2, "herby")
	assert_eq(p.item_count(TreasuryPanel.Tab.BADGES), 4, "odznaki z tytułem")
	assert_true(p.is_title(3), "tytuł na końcu")
	assert_true(p.is_shown(TreasuryPanel.Tab.CRESTS, 0) and not p.is_shown(TreasuryPanel.Tab.CRESTS, 1), "znak pokazu")
	assert_eq(p.action(TreasuryPanel.Tab.CRESTS, 0), [TreasuryPanel.PICKED_LABEL, false], "wybrany")
	assert_eq(p.action(TreasuryPanel.Tab.CRESTS, 1), [TreasuryPanel.PICK_LABEL, true], "do wyboru")
	assert_eq(p.action(TreasuryPanel.Tab.BADGES, 3), [TreasuryPanel.HIDE_LABEL, true], "tytuł do ukrycia")
	assert_eq(p.request(TreasuryPanel.Tab.BADGES, 3), TreasuryNet.title_request(true), "ukrycie tytułu")
	assert_eq(p.request(TreasuryPanel.Tab.BADGES, 1), TreasuryNet.badge_request(TreasuryNet.BadgeKind.PIONEER, 1),
			"Pionier")
	assert_eq(p.request(TreasuryPanel.Tab.UNITS, 1), TreasuryNet.pennant_request(1), "proporzec")
	p.activate(TreasuryPanel.Target.TILE + 1)
	p.activate(TreasuryPanel.Target.ACTION)
	assert_eq(picks, [TreasuryNet.crest_request(1)], "wybór herbu")
	assert_true(p.busy, "czeka na serwer")
	assert_eq(p.action(TreasuryPanel.Tab.CRESTS, 1)[1], false, "w trakcie bez drugiego wyboru")
	p.set_state(null, "reward_not_owned")
	assert_true(not p.busy and not p.status_line().is_empty(), "błąd w linii stanu")
	p.set_state(null, SupabaseClient.NETWORK_ERROR)
	assert_true(not p.online, "błąd sieci: offline")
	assert_eq(p.action(TreasuryPanel.Tab.CRESTS, 1)[1], false, "offline bez zmian")
	p.notice = ""
	assert_eq(p.status_line(), TreasuryPanel.OFFLINE_TEXT, "offline widać kolekcję z informacją")
	p.activate(TreasuryPanel.Target.TAB + TreasuryPanel.Tab.TROPHIES)
	assert_eq(p.action(TreasuryPanel.Tab.TROPHIES, 0), [TreasuryPanel.PLACE_LABEL, true], "trofeum offline też")
	p.activate(TreasuryPanel.Target.ACTION)
	assert_eq(placed, [Vector3i(1, 4, 0)], "Postaw idzie do trybu budowy")
	assert_true(not p.visible, "panel chowa się na czas stawiania")
	p.placed_seasons = [1] as Array[int]
	assert_eq(p.action(TreasuryPanel.Tab.TROPHIES, 0), [TreasuryPanel.PLACED_LABEL, false], "już na zamku")
	assert_eq(p.item_count(TreasuryPanel.Tab.RULERS), 1, "Kasztelan zawsze")
	assert_eq(p.action(TreasuryPanel.Tab.RULERS, 0)[0], "", "władcy bez przycisku")
	p.free()
	return true


## Układ: panel, zakładki, kafelki i przyciski na ekranie, cele dotyku ≥ 12×12, teksty się mieszczą.
func test_panel_layout() -> bool:
	var left := float(Hud.CORNER_INSET)
	var right := VIEW.x - Hud.CORNER_INSET
	var screen := Rect2(Vector2.ZERO, VIEW)
	var panel := TreasuryPanel.panel_rect(VIEW, left, right)
	assert_true(screen.encloses(panel), "panel na ekranie")
	var ribbon := PixelUi.ribbon_rect(panel, TreasuryPanel.TITLE)
	for k in TreasuryPanel.TAB_LABELS.size():
		var t := TreasuryPanel.tab_rect(k, right)
		assert_true(screen.encloses(t) and t.size.y >= 12, "zakładka %d na ekranie" % k)
		assert_true(not t.intersects(ribbon), "zakładka %d obok wstęgi" % k)
		if k > 0:
			assert_true(TreasuryPanel.tab_rect(k - 1, right).end.x <= t.position.x, "zakładki %d bez nakładania" % k)
	var many := 20
	var n := TreasuryPanel.per_page(left, right, many)
	assert_true(TreasuryPanel.has_arrows(left, right, many), "strzałki przy wielu kafelkach")
	var inner := TreasuryPanel.inner_rect(VIEW, left, right)
	assert_true(inner.encloses(TreasuryPanel.prev_rect(VIEW, left, right)), "lewa strzałka w panelu")
	assert_true(inner.encloses(TreasuryPanel.next_rect(VIEW, left, right, many)), "prawa strzałka w panelu")
	assert_true(TreasuryPanel.ARROW_W >= 12 and TreasuryPanel.TILE.y >= 12, "strzałki cel dotyku")
	for slot in n:
		assert_true(inner.encloses(TreasuryPanel.tile_rect(VIEW, left, right, many, slot)), "kafelek %d w panelu" % slot)
	assert_true(TreasuryPanel.rule_y() < TreasuryPanel.preview_rect(VIEW, left, right).position.y, "podgląd pod opisem")
	assert_true(not TreasuryPanel.action_rect(VIEW, right).intersects(TreasuryPanel.close_rect(VIEW, right)),
			"Wybierz i Wróć osobno")
	for label: String in [TreasuryPanel.PICK_LABEL, TreasuryPanel.PICKED_LABEL, TreasuryPanel.HIDE_LABEL,
			TreasuryPanel.SHOW_LABEL, TreasuryPanel.PLACE_LABEL, TreasuryPanel.PLACED_LABEL]:
		assert_true(PixelFont.text_width(label) + 4 <= TreasuryPanel.action_rect(VIEW, right).size.x,
				"„%s” na przycisku" % label)
	for text: String in [TreasuryPanel.OFFLINE_TEXT, TreasuryPanel.LOADING_TEXT, TreasuryPanel.NO_DATA_TEXT,
			TreasuryPanel.RULER_NOTE, TreasuryPanel.GENERAL_NOTE, TreasuryPanel.ERROR_TEXT]:
		assert_true(PixelFont.text_width(text) <= inner.size.x, "„%s” mieści się" % text)
	var p := TreasuryPanel.new()
	p.open(_state(), true)
	for t in [TreasuryPanel.Tab.CRESTS, TreasuryPanel.Tab.BADGES, TreasuryPanel.Tab.UNITS]:
		for i in p.item_count(t):
			for line: String in p.detail(t, i):
				assert_true(PixelFont.text_width(line) <= inner.size.x, "opis „%s” mieści się" % line)
	p.free()
	return true


## Okienko władcy: przycisk Skarbca na prawo od Poczty, w okienku, cel dotyku.
func test_ruler_panel_button() -> bool:
	var p := RulerPanel.new()
	p.research = Research.new()
	p.open(Rulers.DEFAULT, "Gracz: Bolko · Zamek: Gród", Research.new(), 0)
	var box := p.box_for(VIEW)
	var mail := RulerPanel.mail_rect(box)
	var r := RulerPanel.treasury_rect(box)
	assert_true(box.encloses(r), "w okienku")
	assert_true(r.position.x >= mail.end.x and is_equal_approx(r.position.y, mail.position.y), "na prawo od Poczty")
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku")
	assert_eq(p.target_at(r.get_center(), VIEW), RulerPanel.Target.TREASURY, "dotyk")
	var pressed := [0]
	p.treasury_pressed.connect(func() -> void: pressed[0] += 1)
	p.activate(RulerPanel.Target.TREASURY)
	assert_eq(pressed[0], 1, "otwiera Skarbiec")
	p.free()
	return true
