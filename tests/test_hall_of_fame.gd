extends TestCase
## Sala chwały (#877, ADR 0100, 0114): odpowiedź `ranking` z `{"kind": "hall"}` (dane niezaufane), lista sezonów
## z pustymi miejscami i „Gracz usunięty”, żądanie klienta, zakładka Chwała w panelu rankingu i zgodność
## z Edge Function.

const VIEW := Vector2(320, 180)
const UID := "00000000-0000-0000-0000-0000000000a2"
const SESSION_PATH := "user://test_hall_session.json"
const SYNC_PATH := "user://test_hall_sync.json"
const FUNCTION := "res://supabase/functions/ranking/index.ts"


func _row(season: Variant, place: Variant, name: Variant = "Ala", league: Variant = 4, deleted: bool = false,
		me: bool = false) -> Dictionary:
	return {"season": season, "place": place, "nickname": name, "league": league, "deleted": deleted, "is_me": me}


func _board(rows: Array, reward: Variant = "ruler") -> HallOfFame.Board:
	return HallOfFame.parse_response({"kind": "hall", "top_reward": reward, "rows": rows})


## Lista: sezony od najnowszego, nagłówek, miejsca 1–4 z pustymi, usunięte konto bez nicku i ligi.
func test_parse_builds_seasons() -> bool:
	var b := _board([
		_row(1, 1, "Ala", 5), _row(1, 3, "Ola", 4, false, true), _row(2, 2, null, null, true),
		_row(2, 1, "Ewa<b>", 4),
	])
	assert_eq(b.top_reward_text, HallOfFame.TOP_REWARD_TEXTS["ruler"], "nagroda główna: władca z draftu")
	var got: Array = []
	for l in b.lines:
		got.append([l.season, l.place, l.player_name, l.league, l.empty, l.deleted, l.is_me])
	assert_eq(got, [
		[2, 0, "", -1, false, false, false],
		[2, 1, "Gracz", 4, false, false, false],
		[2, 2, HallOfFame.DELETED_NAME, -1, false, true, false],
		[2, 3, HallOfFame.EMPTY_NAME, -1, true, false, false],
		[2, 4, HallOfFame.EMPTY_NAME, -1, true, false, false],
		[1, 0, "", -1, false, false, false],
		[1, 1, "Ala", 5, false, false, false],
		[1, 2, HallOfFame.EMPTY_NAME, -1, true, false, false],
		[1, 3, "Ola", 4, false, false, true],
		[1, 4, HallOfFame.EMPTY_NAME, -1, true, false, false],
	], "Sezon 2 nad Sezonem 1, puste miejsca, usunięte konto, nick spoza reguł jako Gracz")
	assert_eq(HallOfFame.summary(b), "Twoje wpisy w Sali chwały: 1", "własny wpis")
	return true


## Złe wiersze odpadają, granice jak w Edge Function, usunięte konto nie jest „to Ty”.
func test_parse_rejects_bad_rows() -> bool:
	var b := _board([
		_row(0, 1), _row(1, 0), _row(1, HallOfFame.MAX_PLACE + 1), _row(1.5, 1), _row("1", 1), "zły",
		_row(1, 1, "Ala", 9), _row(1, 1, "Druga"), _row(1, 2, "", 4), _row(1, 3, "X", 4, true, true),
	], "skórka")
	assert_eq(b.top_reward_text, "", "nieznana nagroda: bez skrzyni")
	assert_eq(b.lines.size(), 1 + HallOfFame.PLACES, "jeden sezon z czterema miejscami")
	assert_eq(b.lines[1].player_name, "Ala", "pierwszy wiersz miejsca 1, drugi odpada")
	assert_eq(b.lines[1].league, -1, "zła liga: bez odznaki")
	assert_eq(b.lines[2].player_name, "Gracz", "pusty nick: Gracz")
	assert_true(b.lines[3].deleted and not b.lines[3].is_me, "usunięte konto nie jest własnym wpisem")
	assert_eq(HallOfFame.summary(b), "Top 4 od Złotej trafia tu 48 h po końcu sezonu", "bez własnego wpisu")
	var wide := _board([_row(1, 6)], null)
	assert_eq(wide.lines.size(), 7, "miejsce 6: nagłówek i miejsca 1–6")
	assert_eq(wide.top_reward_text, "", "poza sezonem bez skrzyni")
	assert_eq(HallOfFame.parse_response({"kind": "attack", "age": 0, "rows": [_row(1, 1)]}).lines.size(), 0, "inny rodzaj: pusto")
	assert_eq(HallOfFame.parse_response(null).lines.size(), 0, "nie słownik: pusto")
	var many: Array = []
	for s in HallOfFame.MAX_SEASONS + 5:
		many.append(_row(s + 1, 1))
	assert_eq(_board(many).lines.size(), HallOfFame.MAX_SEASONS * (1 + HallOfFame.PLACES), "najwyżej MAX_SEASONS sezonów")
	return true


## Klient prosi o Salę tą samą kolejką co ranking i oddaje ją w `hall_loaded`.
func test_client_requests_hall() -> bool:
	SupabaseSession.clear(SESSION_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	c.fake_transport = true
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	var got: Array = []
	var ranking: Array[int] = []
	c.hall_loaded.connect(func(b: HallOfFame.Board, ok: bool) -> void: got.append([b.lines.size(), ok]))
	c.ranking_loaded.connect(func(k: int, _age: int, _rows: Array[RankingBoard.Row], _ok: bool) -> void: ranking.append(k))
	c.sent_requests.clear()
	assert_true(c.load_ranking(RankingBoard.Kind.HALL, 0), "żądanie idzie")
	assert_eq(c.sent_requests[0]["path"], RankingBoard.PATH, "ta sama Edge Function")
	assert_eq(c.sent_requests[0]["body"], {"kind": "hall"}, "treść")
	c.handle_ranking(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"kind": "hall", "top_reward": "ruler",
		"rows": [_row(1, 1)]}))
	assert_eq(got, [[1 + HallOfFame.PLACES, true]], "Sala w hall_loaded")
	assert_true(ranking.is_empty(), "nie w ranking_loaded")
	c.load_ranking(RankingBoard.Kind.HALL, 0)
	c.handle_ranking(HTTPRequest.RESULT_SUCCESS, 500, "")
	assert_eq(got[1], [0, false], "błąd serwera")
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	c.free()
	return true


## Zakładka Chwała: wczytanie, pamięć z tego otwarcia, komunikat i krótsze wiersze bez wyjścia poza panel.
func test_panel_hall_tab() -> bool:
	var p := RankingPanel.new()
	var asked: Array[int] = []
	p.table_changed.connect(func(k: int, _age: int) -> void: asked.append(k))
	p.open(0, true)
	p._activate(RankingPanel.Target.HALL)
	assert_eq(p.kind, RankingBoard.Kind.HALL, "widok Sali")
	assert_eq(asked, [RankingBoard.Kind.ATTACK, RankingBoard.Kind.HALL] as Array[int], "prośba o Salę")
	assert_eq(RankingPanel.title_text(2, RankingBoard.Kind.HALL), "Sala chwały", "tytuł bez epoki")
	p.set_rows(RankingBoard.Kind.ATTACK, 0, [] as Array[RankingBoard.Row], true)
	assert_eq(p.load, RankingPanel.Load.LOADING, "tabela ataku nie kończy wczytywania Sali")
	var many: Array = []
	for s in 6:
		many.append(_row(s + 1, 1, "Ala", 4, false, s == 2))
	p.set_hall(_board(many), true)
	assert_eq(p.load, RankingPanel.Load.DONE, "Sala wczytana")
	assert_eq(p.message(), "Twoje wpisy w Sali chwały: 1", "komunikat")
	var shown := RankingPanel.hall_visible_rows(VIEW, true)
	assert_true(p.has_chest(), "trwa sezon: skrzynia")
	p._activate(RankingPanel.Target.CHEST)
	assert_true(p.podium_open, "skrzynia otwiera podium")
	p._activate(RankingPanel.Target.ATTACK)
	assert_true(not p.podium_open, "zmiana widoku zamyka podium")
	p._activate(RankingPanel.Target.HALL)
	p._activate(RankingPanel.Target.DOWN)
	assert_eq(p.scroll, 1, "przewijanie o wiersz Sali")
	p._activate(RankingPanel.Target.ATTACK)
	p._activate(RankingPanel.Target.HALL)
	assert_eq(asked.size(), 2, "Sala z pamięci, bez drugiego żądania")
	assert_eq(p.hall.lines.size(), 30, "sześć sezonów")
	assert_eq(RankingPanel.drag_scroll(0, 0.0, -RankingPanel.HALL_ROW_H * 3.0, 30, shown, RankingPanel.HALL_ROW_H),
			[3, 0.0], "przeciąganie o wiersze Sali")
	p.open(0, true)
	p._activate(RankingPanel.Target.HALL)
	p._activate(RankingPanel.Target.CHEST)
	assert_true(not p.podium_open, "przed wczytaniem bez podium")
	p.set_hall(HallOfFame.Board.new(), false)
	assert_eq(p.load, RankingPanel.Load.FAILED, "błąd")
	assert_eq(p.message(), RankingPanel.FAILED_MESSAGE, "komunikat błędu")
	p.free()
	return true


## Układ na 320×180: cztery zakładki obok wstęgi, wiersze Sali w panelu, teksty się mieszczą.
func test_hall_layout_fits() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var hall_tab := RankingPanel.tab_rect(RankingBoard.Kind.HALL, b.y)
	assert_true(hall_tab.size.x >= 12 and hall_tab.size.y >= 12, "cel dotyku 12×12")
	assert_eq(RankingPanel.target_at(hall_tab.get_center(), VIEW, b.x, b.y), RankingPanel.Target.HALL, "Chwała")
	for k in RankingPanel.TAB_LABELS.size():
		for age in 4:
			for kind in RankingPanel.TITLES.size():
				var title_r := RankingPanel.ribbon_rect(VIEW, b.x, b.y, RankingPanel.title_text(age, kind))
				assert_true(not RankingPanel.tab_rect(k, b.y).intersects(title_r), "zakładka %d obok wstęgi" % k)
	for has_reward: bool in [false, true]:
		var shown := RankingPanel.hall_visible_rows(VIEW, has_reward)
		assert_true(shown >= 1 + HallOfFame.PLACES, "cały sezon na ekranie")
		var last := RankingPanel.hall_row_rect(shown - 1, b.x, b.y, has_reward)
		assert_true(last.end.y <= RankingPanel.list_bottom(VIEW), "w ramce panelu")
		assert_true(not last.intersects(RankingPanel.up_rect(b.y)) and not last.intersects(RankingPanel.down_rect(VIEW, b.y)),
				"obok strzałek")
	var w := int(RankingPanel.hall_row_rect(0, b.x, b.y, true).size.x)
	var chest := RankingPanel.chest_rect(b.x)
	assert_true(chest.size.x >= 12 and chest.size.y >= 12, "skrzynia: cel dotyku 12×12")
	assert_true(chest.end.y <= RankingPanel.hall_top(true), "skrzynia nad pierwszym wierszem")
	assert_true(chest.end.x <= RankingPanel.up_rect(b.y).position.x, "skrzynia z dala od strzałek")
	assert_eq(RankingPanel.target_at(chest.get_center(), VIEW, b.x, b.y), RankingPanel.Target.NONE,
			"skrzynia nie nachodzi na inne cele")
	var box := RankingPanel.podium_rect(VIEW, b.x, b.y)
	var steps := RankingPanel.podium_steps(box)
	assert_eq(steps.size(), 4, "cztery stopnie")
	assert_true(steps[0].size.y > steps[1].size.y and steps[1].size.y > steps[2].size.y
			and steps[2].size.y > steps[3].size.y, "1. najwyżej, 4. najniżej")
	assert_true(steps[1].end.x < steps[0].position.x and steps[0].end.x < steps[2].position.x
			and steps[2].end.x < steps[3].position.x, "kolejność 2–1–3–4 od lewej")
	var words := PixelFont.wrap(HallOfFame.TOP_REWARD_TEXTS["ruler"], int(steps[0].size.x), 2)
	for wd: String in words:
		assert_true(PixelFont.text_width(wd) <= steps[0].size.x, "„%s” mieści się nad stopniem" % wd)
	var top := steps[0].position.y - 10 - 2 - words.size() * PixelFont.LINE
	assert_true(top >= box.position.y + 3 + PixelFont.LINE, "nagroda pod tytułem podium")
	assert_true(PixelFont.text_width(RankingPanel.PODIUM_TITLE) <= box.size.x - 8, "tytuł podium mieści się")
	var foot := RankingPanel.podium_foot(box)
	assert_eq(" ".join(foot), RankingPanel.PODIUM_FOOT, "stopka cała, bez ucięcia")
	for line: String in foot:
		assert_true(PixelFont.text_width(line) <= box.size.x - 8, "„%s” mieści się" % line)
	for s: Rect2 in steps:
		assert_true(box.encloses(s), "stopień w oknie")
	for text: String in [RankingPanel.EMPTY_TEXTS[RankingBoard.Kind.HALL], RankingPanel.HALL_EMPTY_HINT,
			HallOfFame.summary(_board([])), "Twoje wpisy w Sali chwały: 50"]:
		assert_true(PixelFont.text_width(text) <= int(b.y - b.x), "„%s” mieści się" % text)
	var l := HallOfFame.entry_from(_row(1, HallOfFame.MAX_PLACE, "W".repeat(PlayerProfile.NAME_MAX)))
	for line: Array in RankingPanel.hall_lines(l, w):
		var at := line[0] as Vector2
		assert_true(at.x >= 0 and at.x + PixelFont.text_width(line[1] as String) <= w, "„%s” w wierszu" % line[1])
	var place_line: Array = RankingPanel.hall_lines(l, w)[0]
	assert_true((place_line[0] as Vector2).x + PixelFont.text_width(place_line[1] as String) <= RankingPanel.PLACE_W,
			"miejsce przed odznaką")
	return true


## Edge Function zna rodzaj `hall` i te same granice.
func test_matches_function() -> bool:
	var fn := FileAccess.get_file_as_string(FUNCTION)
	assert_true(fn.contains('"%s"' % HallOfFame.KIND_KEY), "rodzaj hall")
	assert_true(fn.contains("int(row.place, 1, %d)" % HallOfFame.MAX_PLACE), "miejsce 1..100")
	for key: String in HallOfFame.TOP_REWARD_TEXTS:
		assert_true(fn.contains('TOP_REWARDS = new Set(["%s"' % key), "nagroda „%s” na serwerze" % key)
	assert_eq(RankingBoard.KIND_KEYS[RankingBoard.Kind.HALL], HallOfFame.KIND_KEY, "Kind.HALL to hall")
	return true
