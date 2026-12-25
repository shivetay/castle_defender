extends TestCase
## Wikingowie w grze (#1212, ADR 0192): portrety i dekoracje, stan z Edge Function `rulers`, wybór do nowego zamku po
## „Zacznij od nowa” (na starcie sezonu bez wikingów), wstrzymany zapis zamku do końca wyboru i hasło w Wiki tylko dla posiadacza.

const VIEW := Vector2(320, 180)
const SESSION_PATH := "user://test_vikings_session.json"
const SYNC_PATH := "user://test_vikings_sync.json"
const CONFIG := {"url": "https://example.supabase.co", "publishable_key": "sb_publishable_test"}
const UID := "00000000-0000-0000-0000-00000000000a"
const NOW := 1_800_000_000
const RULERS_SQL := "res://supabase/migrations/20270311100000_viking_rulers.sql"
const LOOKS_SQL := "res://supabase/migrations/20270502100000_viking_looks.sql"
const EDGE := "res://supabase/functions/rulers/index.ts"


func _state(extra: Dictionary = {}) -> RulerNet.State:
	var d := {"now": NOW, "unlocked": [], "season": null, "chosen": null, "draft": null,
			"vikings": ["jarl", "konung"], "castle": null, "new_castle": true}
	d.merge(extra, true)
	return RulerNet.parse_state(d)


## Klient z sesją konta UID w ONLINE, bez sieci. `keep_sync`: stan synchronizacji z pliku (następny start gry).
func _client(keep_sync: bool = false) -> SupabaseClient:
	SupabaseSession.clear(SESSION_PATH)
	if not keep_sync:
		SaveGame.delete(SYNC_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify(CONFIG)), SESSION_PATH, SYNC_PATH)
	c.sync_state = CastleSync.SyncState.load_from(SYNC_PATH)
	c.fake_transport = true
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	return c


func _free(c: SupabaseClient) -> void:
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	c.free()


## Identyfikatory, kolejność, id dekoracji i nazwy jak w migracjach i w Edge Function.
func test_ids_match_server() -> bool:
	assert_true(FileAccess.get_file_as_string(RULERS_SQL).contains("array['jarl', 'konung']"), "kolejność wikingów")
	assert_true(FileAccess.get_file_as_string(EDGE).contains("\"jarl\", \"konung\""), "Edge Function zna wikingów")
	var sql := FileAccess.get_file_as_string(LOOKS_SQL)
	for i in Rulers.VIKINGS.size():
		var id := Rulers.VIKINGS[i]
		assert_true(Rulers.is_known(id) and Rulers.is_viking(id) and not Rulers.is_seasonal(id), "%s znany" % id)
		assert_eq(Rulers.innate_id(id), id, "%s ma perk w bitwie" % id)
		assert_true(sql.contains("('portrait_set', %d, 'Zestawy portretu', 'Wikingowie', '%s'" % [
				PortraitSets.VIKING_FIRST + i, PortraitSets.VIKING_NAMES[i]]), "%s: zestaw jak w katalogu" % id)
		assert_true(sql.contains("('portrait_ornament', %d, 'Ozdoby pod portretem', 'Wikingowie', '%s'" % [
				PortraitOrnaments.Kind.AXES + i, PortraitOrnaments.NAMES[PortraitOrnaments.Kind.AXES + i]]),
				"%s: ozdoba jak w katalogu" % id)
	return true


## Okrągła tarcza: koło przy dolnym brzegu, umbo, obrys; ta sama w każdej epoce, powtarzalna, inna u każdego wikinga.
func test_round_shield() -> bool:
	for size: Vector2i in [Vector2i(RulerPanel.CREST_SIZE), Vector2i(TargetPicker.CREST_SIZE), Vector2i(RankingPanel.CREST_SIZE),
			Vector2i(RulerLook.SET_TILE) - Vector2i(6, 6)]:
		var seen := {}
		for set_id in range(PortraitSets.VIKING_FIRST, PortraitSets.MIESZKO_SET):
			var img := PortraitSets.shield_image(set_id, size, 0)
			assert_eq(img.get_data(), PortraitSets.shield_image(set_id, size, 3).get_data(), "ta sama w każdej epoce")
			seen[img.get_data()] = true
			for y in size.y:
				for x in size.x:
					assert_eq(img.get_pixel(x, y).a > 0.0, PortraitSets.inside(set_id, x, y, size.x, size.y),
							"%s zestaw %d: koło (%d, %d)" % [size, set_id, x, y])
			assert_eq(img.get_pixel(0, 0).a, 0.0, "narożnik pusty")
			assert_eq(img.get_pixel(size.x / 2, size.y - 1).to_rgba32(), Palette.SHADOW.to_rgba32(), "stoi na dolnym brzegu")
		assert_eq(seen.size(), 2, "%s: dwie różne tarcze" % size)
	return true


## Ramka z plecionki: trzy tony na pierścieniu, twarz bez zmian.
func test_braid_frame() -> bool:
	var c := (PortraitArt.SIZE - 1) / 2.0
	for i in Rulers.VIKINGS.size():
		var plain := PortraitArt.ruler_image(Rulers.VIKINGS[i])
		var img := PortraitSets.portrait_image(Rulers.VIKINGS[i], PortraitSets.VIKING_FIRST + i)
		var ring := {}
		for y in PortraitArt.SIZE:
			for x in PortraitArt.SIZE:
				var d := Vector2(x - c, y - c).length()
				if d > c - 1.5 and d <= c - 0.5:
					ring[img.get_pixel(x, y).to_rgba32()] = true
				elif d < 8.0:
					assert_eq(img.get_pixel(x, y), plain.get_pixel(x, y), "twarz bez zmian")
		assert_eq(ring.size(), 3, "%s: trzy tony plecionki" % Rulers.VIKINGS[i])
	return true


## Stan: znani wikingowie w stałej kolejności, zamek i nowy zamek; śmieci odpadają, stary serwer to brak wikingów.
func test_parse_state() -> bool:
	var s := _state({"vikings": ["konung", "x", 3, "jarl", "wodz"], "castle": "jarl"})
	assert_eq(s.vikings, Rulers.VIKINGS, "znani, w stałej kolejności")
	assert_eq([s.castle, s.new_castle, s.locked_fix()], ["jarl", true, "jarl"], "władca zamku")
	s = _state({"vikings": "jarl", "castle": "x", "new_castle": 1})
	assert_eq([s.vikings, s.castle, s.new_castle], [[] as Array[String], "", false], "śmieci odpadają")
	s = RulerNet.parse_state({"now": NOW})
	assert_true(s.vikings.is_empty() and s.castle.is_empty() and not s.new_castle, "stary serwer")
	return true


## Kogo da się wybrać: wikingowie tylko bez zamku, w trakcie zamku wikinga nie ma wyboru na sezon.
func test_choices() -> bool:
	var unlocked := [{"ruler": "wodz", "season": 1, "usable": true}]
	var s := _state({"season": 3, "unlocked": unlocked})
	assert_eq(s.choices(), ["kasztelan", "wodz"] as Array[String], "start sezonu: bez wikingów")
	assert_eq(s.new_castle_choices(), ["kasztelan", "jarl", "konung"] as Array[String], "nowy zamek: bez draftu")
	s = _state({"season": 3, "unlocked": unlocked, "chosen": "wodz"})
	assert_eq(s.new_castle_choices(), ["wodz", "jarl", "konung"] as Array[String], "po wyborze na sezon")
	assert_true(not s.can_choose(), "wybór na sezon zużyty")
	s = _state({"season": 3, "unlocked": unlocked, "new_castle": false})
	assert_true(s.can_choose() and s.viking_choices().is_empty(), "w trakcie zwykłego zamku tylko wybór na sezon")
	s = _state({"season": 3, "unlocked": unlocked, "new_castle": false, "castle": "jarl"})
	assert_true(not s.can_choose(), "w trakcie zamku wikinga bez wyboru")
	s.castle_gone()
	assert_true(s.new_castle and s.castle.is_empty() and s.can_choose(), "zamek zniknął, a z nim jego władca")
	return true


## Które wybory idą na serwer: zostanie przy swoim władcy po „Zacznij od nowa” nie zużywa wyboru na sezon.
func test_needs_choice() -> bool:
	var s := _state({"season": 3, "unlocked": [{"ruler": "wodz", "season": 1, "usable": true}]})
	assert_true(not s.needs_choice("kasztelan"), "Kasztelan bez żądania")
	assert_true(s.needs_choice("jarl"), "wiking to wybór")
	s = _state({"castle": "jarl"})
	assert_true(not s.needs_choice("jarl"), "już wybrany")
	assert_true(s.needs_choice("kasztelan") and s.needs_choice("konung"), "zmiana zdania idzie na serwer")
	return true


## Ekran po „Zacznij od nowa”: od razu wybór, podpowiedź według władcy, wybór wikinga czeka na serwer i prowadzi do
## wyglądu, gdy gracz ma dekoracje.
func test_new_castle_screen() -> bool:
	var p := NewSeasonPanel.new()
	var accepted := [0]
	var picked: Array = []
	p.accepted.connect(func() -> void: accepted[0] += 1)
	p.ruler_picked.connect(func(id: String) -> void: picked.append(id))
	p.open_new_castle(_state())
	assert_true(p.visible and p.page == NewSeasonPanel.Page.CHOOSE, "od razu wybór")
	assert_eq(p.selected, Rulers.DEFAULT, "zaznaczony obecny władca")
	assert_true(not p.needs_server(), "Kasztelan także bez sieci")
	p.selected = "jarl"
	assert_true(p.needs_server(), "wiking tylko z serwerem")
	p._start()
	assert_eq(picked, ["jarl"], "wybór idzie do main")
	p.choose_done(SupabaseClient.NETWORK_ERROR)
	assert_true(p.visible and not p.busy and accepted[0] == 0, "bez sieci ekran zostaje")
	assert_eq(p.status, RulerNet.error_text(SupabaseClient.NETWORK_ERROR), "z komunikatem")
	var look := TreasuryNet.State.new()
	look.portrait_sets.append(PortraitSets.VIKING_FIRST)
	p.look.open(look, true)
	p._start()
	p.choose_done("")
	assert_true(p.page == NewSeasonPanel.Page.LOOK and p.look.ruler == "jarl", "potem wygląd")
	p._start()
	assert_true(accepted[0] == 1 and not p.visible, "Zaczynam zaczyna nowy zamek")
	p.look = RulerLook.new()
	p.open_new_castle(_state())
	p._start()
	assert_eq([picked.size(), accepted[0]], [2, 2], "Kasztelan bez żądania zaczyna od razu")
	p.open(3, null)
	assert_true(not p.castle_only and p.page == NewSeasonPanel.Page.RESULTS, "start sezonu zaczyna od wyników")
	p.set_rulers(_state({"season": 3}))
	assert_true(not p.wants_choice(), "a sami wikingowie nie dają tam wyboru")
	p.free()
	return true


## Rząd po „Zacznij od nowa” (władca gracza i wikingowie) mieści się w panelu, podpowiedzi też.
func test_row_fits() -> bool:
	var n := 1 + Rulers.VIKINGS.size()
	var box := NewSeasonPanel.box_rect(VIEW).grow(-PixelUi.PANEL_BORDER)
	for r in NewSeasonPanel.pick_rects(VIEW, n):
		assert_true(box.encloses(r), "portret w panelu")
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id: String in ["kasztelan", "jarl"]:
			assert_true(PixelFont.text_width(SeasonRulerPanel.choose_hint(id)) <= NewSeasonPanel.text_width(), "podpowiedź %s" % id)
		for code: String in RulerNet.ERRORS:
			assert_true(PixelFont.text_width(RulerNet.error_text(code)) <= NewSeasonPanel.text_width(), "błąd %s" % code)
	Lang.locale = was
	assert_true(SeasonRulerPanel.choose_hint("jarl") != SeasonRulerPanel.choose_hint("wodz"), "wiking do końca zamku")
	return true


## Udany wybór wikinga trafia do władcy zamku, a nie do wyboru na sezon; powrót do Kasztelana go kasuje.
func test_choose_response() -> bool:
	var c := _client()
	c.rulers = _state({"season": 3, "chosen": "wodz"})
	assert_true(c.choose_ruler("jarl"), "żądanie idzie")
	c.handle_rulers(SupabaseClient.RulerCall.CHOOSE, HTTPRequest.RESULT_SUCCESS, 200, "{\"season\": 3, \"ruler\": \"jarl\"}")
	assert_eq([c.rulers.castle, c.rulers.chosen, c.rulers.locked_fix()], ["jarl", "wodz", "jarl"], "wiking do zamku")
	c.choose_ruler("wodz")
	c.handle_rulers(SupabaseClient.RulerCall.CHOOSE, HTTPRequest.RESULT_SUCCESS, 200, "{\"season\": 3, \"ruler\": \"wodz\"}")
	assert_eq([c.rulers.castle, c.rulers.locked_fix()], ["", "wodz"], "powrót do wyboru na sezon")
	_free(c)
	return true


## Gra zamknięta na wyborze władcy: po włączeniu stary zamek nie idzie na serwer, a „Zacznij od nowa” się kończy.
func test_restart_survives_app_close() -> bool:
	var c := _client()
	c.sync_state.player_id = UID
	c.sync_state.revision = 5
	assert_true(c.reset_castle(), "reset wysłany")
	c.handle_reset(HTTPRequest.RESULT_SUCCESS, 200, "{\"reset_at\": \"2026-12-18T12:00:00Z\"}")
	var saved := CastleSync.SyncState.load_from(SYNC_PATH)
	assert_true(saved.restart_pending_for(UID) and not saved.restart_pending_for("inny"), "znacznik dla tego konta na dysku")
	c.free()
	c = _client(true)
	var done: Array = []
	c.castle_reset_done.connect(func(e: String) -> void: done.append(e))
	c.sync_castle(7, SaveGame.FORMAT_VERSION, {}, "Gracz", true)
	c.sync_castle(7, SaveGame.FORMAT_VERSION, {}, "Gracz", true)
	assert_eq(done, [""], "gra kończy reset, raz")
	assert_true(not c.is_castle_unsent(), "stary zamek nie idzie na serwer")
	c.restart_done()
	assert_true(not CastleSync.SyncState.load_from(SYNC_PATH).restart_pending, "po starcie od nowa znacznik znika")
	_free(c)
	return true


## Start od nowa w trakcie pobierania stanu władców czeka na tę odpowiedź, zamiast zgubić wybór.
func test_rulers_loading() -> bool:
	var c := _client()
	assert_true(not c.is_rulers_loading(), "nic się nie pobiera")
	c.load_rulers()
	assert_true(c.is_rulers_loading() and not c.load_rulers(), "pobieranie trwa, drugie nie rusza")
	c.handle_rulers(SupabaseClient.RulerCall.STATE, HTTPRequest.RESULT_SUCCESS, 200, "{\"now\": 1}")
	assert_true(not c.is_rulers_loading(), "stan jest")
	c.choose_ruler("jarl")
	assert_true(not c.is_rulers_loading(), "wybór to nie pobieranie")
	_free(c)
	return true


## Dekoracje wikingów nie są towarem w sklepie.
func test_looks_not_for_sale() -> bool:
	for i in Rulers.VIKINGS.size():
		for pair: Array in [[ShopNet.COSMETIC_SET, PortraitSets.VIKING_FIRST + i],
				[ShopNet.COSMETIC_ORNAMENT, PortraitOrnaments.RULER[i]]]:
			assert_true(not ShopNet.cosmetic_into(ShopNet.Offer.new(), {"cosmetic_kind": pair[0], "cosmetic_item": pair[1]}),
					"%s %d odpada" % pair)
	return true


## Rząd ozdób: wszystkie ozdoby i „bez” mają strony ze strzałką, jak rząd zestawów.
func test_ornament_pages() -> bool:
	var s := TreasuryNet.State.new()
	for id in PortraitOrnaments.COUNT:
		s.portrait_ornaments.append(id)
	var look := RulerLook.new()
	look.open(s, true)
	var area := Rect2(Vector2(10, 20), RulerLook.AREA)
	assert_eq(look.ornament_pages(), ceili((PortraitOrnaments.COUNT + 1) / float(RulerLook.ORNAMENT_ROW - 1)), "strony na wszystkie ozdoby")
	var seen: Array[int] = []
	for p in look.ornament_pages():
		var page := look.page_ornaments()
		assert_true(page.size() <= RulerLook.ORNAMENT_ROW - 1, "miejsce na strzałkę")
		for i in page.size():
			assert_eq(look.target_at(RulerLook.ornament_tile_rect(area, i).get_center(), area), RulerLook.Target.ORNAMENT + i, "kafelek")
		seen.append_array(page)
		assert_eq(look.target_at(RulerLook.ornament_tile_rect(area, RulerLook.ORNAMENT_ROW - 1).get_center(), area),
				RulerLook.Target.MORE_ORNAMENTS, "strzałka")
		assert_eq(look.tap(RulerLook.Target.MORE_ORNAMENTS), {}, "strzałka bez żądania")
	assert_eq(seen, look.ornament_items(), "każda ozdoba na jednej stronie")
	assert_eq(look.ornament_page, 0, "po ostatniej pierwsza")
	look.tap(RulerLook.Target.MORE_ORNAMENTS)
	assert_eq(look.tap(RulerLook.Target.ORNAMENT), TreasuryNet.ornament_request(look.page_ornaments()[0]), "wybór z drugiej strony")
	return true


## Wiki: hasło o wikingach widzi tylko ich posiadacz i tylko z tymi, których ma.
func test_wiki_only_for_owner() -> bool:
	var section: int = WikiText.Section.CLASSES
	var base := WikiText.entries(section).size()
	var entries := WikiText.entries(section, ["jarl"] as Array[String])
	assert_eq(entries.size(), base + 1, "posiadacz ma jedno hasło więcej")
	var text := "\n".join(entries[base].body)
	assert_eq(entries[base].title, "Wikingowie", "hasło")
	assert_true(text.contains("Jarl: ") and not text.contains("Konung: "), "tylko posiadani")
	for e in WikiText.entries(section):
		assert_true(not (e.title + "\n".join(e.body)).contains("Jarl"), "%s: bez wzmianki dla innych" % e.title)
	return true
