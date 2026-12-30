extends TestCase
## Władcy sezonowi w grze (#871, ADR 0096, 0112): dane i portrety, stan z Edge Function `rulers`, wybór na sezon
## (ekran „Nowy sezon” i zapas z panelu władcy), okno kolejności w drafcie, przycisk w poczcie i hasło w wiki.

const VIEW := Vector2(320, 180)
const SESSION_PATH := "user://test_rulers_session.json"
const SYNC_PATH := "user://test_rulers_sync.json"
const UID := "00000000-0000-0000-0000-00000000000a"
const NOW := 1_800_000_000
const MIGRATION := "res://supabase/migrations/20261219100000_season_rulers.sql"
const EDGE := "res://supabase/functions/rulers/index.ts"


## Odpowiedź `state`: Wódz z draftu sezonu 1 (do wyboru), Komes z sezonu 2 (jeszcze nie), draft sezonu 2.
func _response(chosen: Variant = null, resolved: bool = false, closes_at: int = NOW + 3600) -> Dictionary:
	return {
		"now": NOW,
		"unlocked": [
			{"ruler": "wodz", "season": 1, "usable": true},
			{"ruler": "komes", "season": 2, "usable": false},
		],
		"season": 3,
		"chosen": chosen,
		"draft": {"season": 2, "kind": "ruler", "place": 2, "closes_at": closes_at, "resolved": resolved,
			"prefs": ["starosta"], "variants": Rulers.SEASONAL},
	}


func _state(chosen: Variant = null, resolved: bool = false) -> RulerNet.State:
	return RulerNet.parse_state(_response(chosen, resolved))


## Czterej władcy sezonowi z nazwą i perkiem, identyfikatory jak na serwerze i w Edge Function.
func test_seasonal_rulers_match_server() -> bool:
	assert_eq(Rulers.SEASONAL, [Rulers.WOJEWODA, Rulers.STAROSTA, Rulers.KOMES, Rulers.WODZ] as Array[String],
			"stała kolejność draftu")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var edge := FileAccess.get_file_as_string(EDGE)
	assert_true(sql.contains("array['wojewoda', 'starosta', 'komes', 'wodz']"), "kolejność jak season_ruler_ids")
	assert_true(sql.contains("'%s'" % RulerNet.DRAFT_TITLE), "tytuł listu draftu")
	assert_true(edge.contains("\"wojewoda\", \"starosta\", \"komes\", \"wodz\""), "Edge Function zna tych samych")
	for id in Rulers.SEASONAL:
		assert_true(Rulers.is_known(id) and Rulers.is_seasonal(id), "%s znany" % id)
		assert_true(not Rulers.innate_perk(id).is_empty(), "%s ma perk" % id)
		assert_eq(Rulers.innate_perk(id).split(", ").size(), 2, "%s: plus i minus" % id)
		assert_true(PixelFont.text_width(Rulers.perk_text(id)) <= RulerPanel.TEXT_W, "%s: perk mieści się" % id)
	assert_true(not Rulers.is_seasonal(Rulers.DEFAULT), "Kasztelan nie jest sezonowy")
	assert_eq(Rulers.ruler_name(Rulers.WODZ), "Wódz", "polska nazwa")
	assert_eq(Rulers.ROSTER, [Rulers.DEFAULT] as Array[String], "onboarding bez zmian: tylko Kasztelan")
	return true


## Portret każdego władcy: 22×22, deterministyczny, inny niż pozostałe; nieznany dostaje Kasztelana. Krzyżowcy
## dostają portrety w #1428.
func test_portraits() -> bool:
	var seen: Array[PackedByteArray] = []
	for id: String in [Rulers.DEFAULT] + Rulers.SEASONAL + Rulers.CASTLE_RULERS:
		if Rulers.is_crusader(id):
			continue
		var rows: Array = PortraitArt.PATTERNS[id]
		assert_eq(rows.size(), PortraitArt.SIZE, "%s: wiersze" % id)
		for row: String in rows:
			assert_eq(row.length(), PortraitArt.SIZE, "%s: szerokość wiersza" % id)
			for ch in row:
				var legend := PortraitArt.ruler_legend(id)
				assert_true(ch == "." or legend.has(ch), "%s: znak %s w legendzie" % [id, ch])
		var img := PortraitArt.ruler_image(id)
		assert_eq(img.get_size(), Vector2i(PortraitArt.SIZE, PortraitArt.SIZE), "%s: rozmiar" % id)
		assert_eq(img.get_data(), PortraitArt.ruler_image(id).get_data(), "%s: deterministyczny" % id)
		assert_true(not seen.has(img.get_data()), "%s: inny niż pozostałe" % id)
		seen.append(img.get_data())
	assert_eq(PortraitArt.ruler_image("nieznany").get_data(), PortraitArt.ruler_image(Rulers.DEFAULT).get_data(),
			"nieznany: Kasztelan")
	return true


## Stan z serwera: odblokowani, do wyboru, wybór i draft; nonsens odpada.
func test_parse_state() -> bool:
	var s := _state()
	assert_true(s != null, "stan")
	assert_eq(s.unlocked, {"wodz": 1, "komes": 2} as Dictionary[String, int], "odblokowani z sezonem draftu")
	assert_eq(s.usable, ["wodz"] as Array[String], "do wyboru tylko sprzed startu sezonu")
	assert_eq(s.season, 3, "sezon")
	assert_eq(s.chosen, "", "bez wyboru")
	assert_true(s.has_draft and s.draft_season == 2 and s.draft_place == 2, "draft")
	assert_eq(s.draft_prefs, ["starosta"] as Array[String], "kolejność")
	assert_eq(_state("wodz").chosen, "wodz", "wybór")
	assert_true(RulerNet.parse_state({"season": 3}) == null, "bez zegara serwera")
	assert_true(RulerNet.parse_state("x") == null, "nie słownik")
	var bad := RulerNet.parse_state({"now": NOW, "season": 3, "chosen": "cesarz",
		"unlocked": [{"ruler": "cesarz", "season": 1, "usable": true}, {"ruler": "wodz", "season": -1}, 7,
			{"ruler": "kasztelan", "season": 1, "usable": true}],
		"draft": {"season": 2, "kind": "skarb", "place": 1, "closes_at": NOW}})
	assert_true(bad.unlocked.is_empty() and bad.usable.is_empty(), "nieznani i Kasztelan odpadają")
	assert_eq(bad.chosen, "", "nieznany wybór odpada")
	assert_true(not bad.has_draft, "inny rodzaj draftu odpada")
	var no_season := RulerNet.parse_state({"now": NOW, "season": null, "chosen": "wodz"})
	assert_true(no_season.season == 0 and no_season.chosen.is_empty(), "bez sezonu bez wyboru")
	return true


## Kto wybiera i z kogo; czy draft trwa; kolejność w oknie bez posiadanych; linia draftu; naprawa `ruler_locked`.
func test_state_rules() -> bool:
	var s := _state()
	assert_true(s.can_choose(), "jest kogo wybrać, wyboru nie ma")
	assert_eq(s.choices(), [Rulers.DEFAULT, "wodz"] as Array[String], "Kasztelan i odblokowani przed startem")
	assert_true(not _state("wodz").can_choose(), "po wyborze nic")
	var none := RulerNet.parse_state({"now": NOW, "season": 3})
	assert_true(not none.can_choose(), "bez odblokowań bez wyboru")
	assert_true(s.draft_open(NOW), "draft trwa")
	assert_true(not s.draft_open(NOW + 3600), "po terminie zamknięty")
	assert_true(not _state(null, true).draft_open(NOW), "rozliczony zamknięty")
	assert_eq(s.draft_order(), ["starosta", "wojewoda"] as Array[String], "preferencje, reszta, bez posiadanych")
	assert_eq(s.draft_line(2), RulerNet.DRAFT_RUNNING, "draft trwa")
	assert_eq(s.draft_line(1), "", "inny sezon: bez linii")
	assert_eq(_state(null, true).draft_line(2), RulerNet.DRAFT_WON % "Komes", "wygrany z draftu sezonu 2")
	var empty := _response(null, true)
	(empty["unlocked"] as Array).remove_at(1)
	assert_eq(RulerNet.parse_state(empty).draft_line(2), RulerNet.DRAFT_NONE, "bez nowego władcy")
	assert_eq(_state("wodz").locked_fix(), "wodz", "naprawa: wybór z serwera")
	assert_eq(s.locked_fix(), Rulers.DEFAULT, "bez wyboru: Kasztelan")
	var order: Array[String] = ["a", "b", "c"]
	assert_eq(RulerNet.move_up(order, 2), ["a", "c", "b"] as Array[String], "w górę o jedno")
	assert_eq(RulerNet.move_up(order, 0), order, "pierwszy zostaje")
	assert_eq(order, ["a", "b", "c"] as Array[String], "bez zmiany wejścia")
	assert_eq(RulerNet.error_text("ruler_chosen"), RulerNet.ERRORS["ruler_chosen"], "tekst błędu")
	assert_eq(RulerNet.error_text("dziwny"), RulerNet.ERROR_OTHER, "nieznany błąd")
	return true


## Klient: żądania z akcją, odpowiedzi do sygnałów i do `rulers`, naraz jedno żądanie.
func test_client_requests() -> bool:
	SupabaseSession.clear(SESSION_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	c.fake_transport = true
	assert_true(not c.load_rulers(), "bez sieci nic nie idzie")
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	var loaded: Array = []
	var chosen: Array = []
	var saved: Array = []
	c.rulers_loaded.connect(func(state: RulerNet.State, ok: bool) -> void: loaded.append([state != null, ok]))
	c.ruler_chosen.connect(func(ruler: String, error: String) -> void: chosen.append([ruler, error]))
	c.ruler_prefs_saved.connect(func(prefs: Array[String], error: String) -> void: saved.append([prefs, error]))
	assert_eq(RulerNet.PATH, "/functions/v1/rulers", "ścieżka Edge Function")
	assert_true(c.load_rulers(), "stan")
	assert_true(not c.load_rulers(), "naraz jedno pobranie stanu")
	assert_true(c.choose_ruler("wodz"), "wybór czeka na koniec pobierania stanu")
	assert_true(not c.save_ruler_prefs(["komes"] as Array[String]), "drugi zapis naraz nie idzie")
	assert_eq(c.ruler_requests.size(), 1, "na razie tylko stan")
	assert_eq(c.ruler_requests[0]["body"], {"action": "state"}, "treść stanu")
	c.handle_rulers(SupabaseClient.RulerCall.STATE, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify(_response()))
	assert_eq(loaded, [[true, true]], "stan przyszedł")
	assert_true(c.rulers != null and c.rulers.can_choose(), "stan zostaje w kliencie")
	assert_eq(c.ruler_requests.size(), 2, "wybór poszedł zaraz po stanie")
	assert_eq(c.ruler_requests[1]["body"], {"action": "choose", "ruler": "wodz"}, "treść wyboru")
	c.handle_rulers(SupabaseClient.RulerCall.CHOOSE, HTTPRequest.RESULT_SUCCESS, 200, "{\"ruler\": \"wodz\"}")
	assert_eq(chosen, [["wodz", ""]], "wybrany")
	assert_eq(c.rulers.chosen, "wodz", "wybór w stanie")
	assert_true(c.choose_ruler("komes"), "drugi wybór")
	c.handle_rulers(SupabaseClient.RulerCall.CHOOSE, HTTPRequest.RESULT_SUCCESS, 409, "{\"error\": \"ruler_chosen\"}")
	assert_eq(chosen[1], ["", "ruler_chosen"], "kod błędu z serwera")
	var order: Array[String] = ["komes", "wojewoda"]
	assert_true(c.save_ruler_prefs(order), "kolejność")
	assert_eq(c.ruler_requests[3]["body"], {"action": "prefs", "prefs": order}, "treść kolejności")
	c.handle_rulers(SupabaseClient.RulerCall.PREFS, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"prefs": order}))
	assert_eq(saved, [[order, ""]], "zapisana")
	assert_eq(c.rulers.draft_prefs, order, "kolejność w stanie")
	assert_true(c.load_rulers(), "jeszcze raz")
	c.handle_rulers(SupabaseClient.RulerCall.STATE, HTTPRequest.RESULT_SUCCESS, 500, "")
	assert_eq(loaded[1], [false, false], "błąd serwera")
	assert_true(c.rulers != null and c.rulers.chosen == "wodz", "błąd nie kasuje stanu")
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	c.free()
	return true


## Ekran „Nowy sezon”: linia draftu w wynikach; z odblokowanymi „Dalej”, wybór portretu, „Zaczynam” czeka na serwer.
func test_new_season_choice() -> bool:
	var lines := NewSeasonPanel.lines(null, 3, _state())
	var texts: Array = []
	for line: Array in lines:
		texts.append(line[0])
	assert_true(texts.has(RulerNet.DRAFT_RUNNING), "linia draftu poprzedniego sezonu")
	assert_true(not str(NewSeasonPanel.lines(null, 5, _state())).contains("Draft"), "draft innego sezonu: bez linii")
	var panel := NewSeasonPanel.new()
	var accepted := [0]
	var picked: Array = []
	panel.accepted.connect(func() -> void: accepted[0] += 1)
	panel.ruler_picked.connect(func(id: String) -> void: picked.append(id))
	panel.open(3, null)
	assert_eq(panel.start_label(), SeasonText.NEW_SEASON_START, "bez władców od razu Zaczynam")
	panel.set_rulers(_state())
	assert_eq(panel.start_label(), NewSeasonPanel.NEXT, "z władcami najpierw Dalej")
	panel._start()
	assert_eq(panel.page, NewSeasonPanel.Page.CHOOSE, "strona wyboru")
	assert_eq(panel.selected, Rulers.DEFAULT, "Kasztelan zaznaczony")
	var rects := NewSeasonPanel.pick_rects(VIEW, panel.choices().size())
	assert_eq(panel.pick_at(rects[1].get_center(), VIEW), 1, "dotyk w portret")
	for r in rects:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku")
		assert_true(NewSeasonPanel.box_rect(VIEW).encloses(r), "portret w panelu")
	assert_true(NewSeasonPanel.info_y(VIEW, rects.size()) + 3 * NewSeasonPanel.LINE_H <= NewSeasonPanel.box_rect(VIEW).end.y,
			"nazwa, perk i błąd w panelu")
	panel.selected = "wodz"
	panel._start()
	assert_eq(picked, ["wodz"], "wybór idzie do main")
	assert_true(panel.busy and panel.start_label() == NewSeasonPanel.BUSY, "czeka na serwer")
	panel.choose_done("no_season")
	assert_true(panel.visible and not panel.busy, "błąd zostaje na ekranie")
	assert_eq(panel.status, RulerNet.error_text("no_season"), "tekst błędu")
	panel._start()
	panel.choose_done("ruler_chosen")
	assert_eq(accepted[0], 1, "wybór już zapisany: sezon się zaczyna")
	assert_true(not panel.visible, "ekran znika")
	panel.free()
	return true


## Okno wyboru z panelu władcy: portrety, wybór idzie dalej, sukces zamyka okno.
func test_choose_panel() -> bool:
	var p := SeasonRulerPanel.new()
	var asked: Array = []
	var closed := [0]
	p.choose_requested.connect(func(id: String) -> void: asked.append(id))
	p.closed.connect(func() -> void: closed[0] += 1)
	p.open_choose(_state())
	var rects := SeasonRulerPanel.pick_rects(VIEW.x / 2.0, SeasonRulerPanel.choose_row_y(), p.choices.size())
	assert_eq(p.target_at(rects[1].get_center(), VIEW), SeasonRulerPanel.Target.PICK + 1, "portret Wodza")
	p.activate(SeasonRulerPanel.Target.PICK + 1)
	assert_eq(p.selected, "wodz", "zaznaczony")
	p.activate(SeasonRulerPanel.Target.OK)
	assert_eq(asked, ["wodz"], "wybór")
	assert_true(not p.ok_enabled(), "czeka na serwer")
	p.choose_done("ruler_locked")
	assert_eq(p.status, RulerNet.error_text("ruler_locked"), "błąd")
	p.activate(SeasonRulerPanel.Target.OK)
	p.choose_done("")
	assert_true(not p.visible and closed[0] == 1, "sukces zamyka")
	p.free()
	return true


## Okno draftu: kolejność bez posiadanych, ▲ przesuwa w górę, Zapisz wysyła; po terminie bez zmian.
func test_draft_panel() -> bool:
	var p := SeasonRulerPanel.new()
	var sent: Array = []
	p.prefs_requested.connect(func(order: Array[String]) -> void: sent.append(order))
	var s := _state()
	p.open_draft(s, s.received_ms)
	assert_eq(p.order, ["starosta", "wojewoda"] as Array[String], "bez posiadanych")
	assert_true(p.draft_is_open() and p.seconds_left == 3600, "czas do końca")
	assert_eq(p.target_at(SeasonRulerPanel.up_rect(VIEW, 0).get_center(), VIEW), SeasonRulerPanel.Target.NONE,
			"pierwszy bez ▲")
	assert_eq(p.target_at(SeasonRulerPanel.up_rect(VIEW, 1).get_center(), VIEW), SeasonRulerPanel.Target.UP + 1, "▲")
	p.activate(SeasonRulerPanel.Target.UP + 1)
	assert_eq(p.order, ["wojewoda", "starosta"] as Array[String], "przesunięty")
	p.activate(SeasonRulerPanel.Target.OK)
	assert_eq(sent, [["wojewoda", "starosta"]], "kolejność idzie")
	p.prefs_done("")
	assert_eq(p.status, SeasonRulerPanel.SAVED, "zapisana")
	var closed := _state(null, true)
	p.open_draft(closed, closed.received_ms)
	assert_true(not p.ok_enabled(), "rozliczony: bez zapisu")
	assert_eq(p.target_at(SeasonRulerPanel.up_rect(VIEW, 1).get_center(), VIEW), SeasonRulerPanel.Target.NONE,
			"rozliczony: bez ▲")
	p.free()
	return true


## Układ okna: 4 wiersze draftu nad linią stanu, ▲ cel dotyku, przyciski na dole, napisy się mieszczą.
func test_panel_layout() -> bool:
	var last := SeasonRulerPanel.row_rect(VIEW, Rulers.SEASONAL.size() - 1)
	assert_true(last.end.y <= SeasonRulerPanel.status_y(VIEW), "4 wiersze nad linią stanu")
	assert_true(SeasonRulerPanel.status_y(VIEW) + PixelFont.LINE <= SeasonRulerPanel.buttons_y(VIEW), "stan nad przyciskami")
	assert_true(SeasonRulerPanel.UP_SIZE.x >= 12 and SeasonRulerPanel.UP_SIZE.y >= 12, "▲ cel dotyku")
	for id in Rulers.SEASONAL:
		assert_true(PixelFont.text_width(Rulers.perk_text(id)) <= SeasonRulerPanel.row_text_width(),
				"%s: perk w wierszu bez ucinania" % id)
	for kind in Generals.count():
		if Generals.is_unique(kind):
			assert_true(PixelFont.text_width(Generals.MAIN_PERKS[kind]) <= SeasonRulerPanel.row_text_width(),
					"%s: perk w wierszu bez ucinania" % Generals.NAMES[kind])
			assert_true(PixelFont.text_width("4. " + Generals.full_name(kind)) <= SeasonRulerPanel.row_text_width(),
					"%s: imię w wierszu" % Generals.NAMES[kind])
			var won := RulerNet.DRAFT_WON % Generals.full_name(kind)
			assert_true(PixelFont.text_width(won) <= NewSeasonPanel.text_width(), "„%s” mieści się" % won)
	for text: String in [RulerNet.DRAFT_RUNNING, RulerNet.DRAFT_NONE, RulerNet.DRAFT_NONE_GENERAL,
			RulerNet.DRAFT_WON % "Wojewoda", SeasonRulerPanel.CHOOSE_HINT]:
		assert_true(PixelFont.text_width(text) <= NewSeasonPanel.text_width(), "„%s” mieści się" % text)
	for label: String in [SeasonRulerPanel.CHOOSE_LABEL, SeasonRulerPanel.SAVE_LABEL, MailPanel.DRAFT_LABEL,
			RulerPanel.CHOOSE_ACTION, RulerNet.DRAFT_TITLE, RulerNet.DRAFT_GENERALS_TITLE]:
		assert_true(PixelFont.text_width(label) + 4 <= SeasonRulerPanel.BUTTON_SIZE.x, "„%s” na przycisku" % label)
	assert_true(PixelFont.text_width(SeasonRulerPanel.DRAFT_INFO % [4, "1 d 23 h"]) <= VIEW.x - 16, "informacja o drafcie")
	return true


## Draft unikalnych generałów (#826, ADR 0115): posiadani z serwera, kolejność bez nich, linia wyniku, list i okno.
func test_general_draft() -> bool:
	var r := _response(null, false)
	r["generals"] = [{"kind": 12, "season": 2}, {"kind": 3, "season": 1}, {"kind": 99, "season": 1}, {"kind": 13},
		"x", {"kind": 12, "season": 1}]
	r["draft"] = {"season": 2, "kind": "general", "place": 1, "closes_at": NOW + 60, "resolved": false,
		"prefs": ["14", "wodz", 15, "12"], "variants": ["12", "13", "14", "15"]}
	var s := RulerNet.parse_state(r)
	assert_eq(s.generals, {12: 2} as Dictionary[int, int], "tylko unikalni z sezonem, bez powtórek")
	assert_eq(s.draft_kind, RulerNet.KIND_GENERAL, "rodzaj draftu")
	assert_eq(s.draft_prefs, ["14", "12"] as Array[String], "kolejność tylko z generałów, tekstem")
	assert_eq(s.draft_order(), ["14", "13", "15"] as Array[String], "preferencje, reszta, bez posiadanych")
	assert_eq(s.draft_line(2), RulerNet.DRAFT_RUNNING, "draft trwa")
	r["draft"]["resolved"] = true
	assert_eq(RulerNet.parse_state(r).draft_line(2), RulerNet.DRAFT_WON % Generals.full_name(12), "wygrany generał")
	r["generals"] = []
	assert_eq(RulerNet.parse_state(r).draft_line(2), RulerNet.DRAFT_NONE_GENERAL, "bez nowego generała")
	assert_eq(RulerNet.parse_prefs({"prefs": ["13", "wodz"]}, RulerNet.KIND_GENERAL), ["13"] as Array[String],
			"odpowiedź prefs generałów")
	assert_eq(RulerNet.parse_prefs({"prefs": ["13", "wodz"]}, RulerNet.KIND_RULER), ["wodz"] as Array[String],
			"odpowiedź prefs władców")
	assert_eq(RulerNet.draft_title(RulerNet.KIND_GENERAL), RulerNet.DRAFT_GENERALS_TITLE, "tytuł")
	assert_true(RulerNet.is_draft_letter(MailNet.message_from({"id": 1, "title": RulerNet.DRAFT_GENERALS_TITLE,
		"body": "Jesteś w top 4."})), "list draftu generałów")
	var sql := FileAccess.get_file_as_string("res://supabase/migrations/20261224100000_unique_generals.sql")
	assert_true(sql.contains("'%s'" % RulerNet.DRAFT_GENERALS_TITLE), "tytuł listu jak na serwerze")
	var p := SeasonRulerPanel.new()
	p.open_draft(s, s.received_ms)
	assert_eq(p.order, ["14", "13", "15"] as Array[String], "okno: generałowie bez posiadanych")
	assert_eq(p.draft_kind(), RulerNet.KIND_GENERAL, "okno zna rodzaj")
	p.free()
	return true


## Poczta: list „Draft władców” ma Kolejność, dopóki draft trwa; inne listy nie.
func test_mail_draft_button() -> bool:
	var mail := MailPanel.new()
	var asked := [0]
	mail.draft_requested.connect(func() -> void: asked[0] += 1)
	var draft := MailNet.message_from({"id": 1, "title": RulerNet.DRAFT_TITLE, "body": "Jesteś w top 4."})
	var other := MailNet.message_from({"id": 2, "title": "Wieść", "body": "Treść."})
	mail.messages = [draft, other] as Array[MailNet.Message]
	mail.open_id = 1
	var at := MailPanel.claim_rect(VIEW).get_center()
	assert_eq(mail.target_at(at, VIEW), MailPanel.Target.NONE, "draft zamknięty: bez przycisku")
	mail.draft_open = true
	assert_eq(mail.target_at(at, VIEW), MailPanel.Target.DRAFT, "draft trwa: Kolejność")
	mail.activate(MailPanel.Target.DRAFT)
	assert_eq(asked[0], 1, "otwiera okno kolejności")
	mail.open_id = 2
	assert_eq(mail.target_at(at, VIEW), MailPanel.Target.NONE, "inny list bez przycisku")
	mail.free()
	return true


## Panel władcy: przycisk władców sezonowych w okienku, pod treścią, tylko z napisem.
func test_ruler_panel_action() -> bool:
	var p := RulerPanel.new()
	p.research = Research.new()
	p.open(Rulers.WODZ, "Gracz: Bolko · Zamek: Gród", Research.new(), 0)
	assert_eq(p.innate_text, Rulers.innate_perk(Rulers.WODZ), "perk Wodza")
	var plain := p.box_for(VIEW)
	p.action_label = RulerPanel.CHOOSE_ACTION
	var box := p.box_for(VIEW)
	assert_true(box.size.y > plain.size.y, "okienko rośnie o przycisk")
	var r := RulerPanel.action_rect(box)
	assert_true(box.encloses(r), "przycisk w okienku")
	var head := RulerPanel.head_lines(p.player_line, p.innate_text, p.league_line).size()
	assert_true(r.position.y >= RulerPanel.text_top(box) + head * RulerPanel.LINE_H, "pod treścią")
	assert_true(box.position.y >= 0, "okienko na ekranie")
	assert_eq(p.target_at(r.get_center(), VIEW), RulerPanel.Target.ACTION, "dotyk")
	p.action_label = ""
	assert_eq(p.target_at(r.get_center(), VIEW), RulerPanel.Target.NONE, "bez napisu bez przycisku")
	p.free()
	return true
