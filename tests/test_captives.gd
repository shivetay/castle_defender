extends TestCase
## Jeńcy (#1424, ADR 0256): liczby zgodne z serwerem, kontrakt `captives`, klucz żądania po utracie sieci, pas w Kolejce,
## jeńcy w oknie wyniku i zapowiedź na Wyprawie.

const MIGRATION := "res://supabase/migrations/20270715100000_captives.sql"
const PGTAP := "res://supabase/tests/database/captives_test.sql"
const EDGE := "res://supabase/functions/captives/index.ts"
const VIEW := Vector2(320, 180)
const T0 := 1_700_000_000_000
const ATTACK := "00000000-0000-4000-8000-000000001424"
const OK := HTTPRequest.RESULT_SUCCESS
const K := BuildingTypes.Kind
const A := CaptivesNet.Action


func _status(held: int, day_left: int = 24, gain: int = 0) -> CaptivesNet.Status:
	return CaptivesNet.parse_status({"held": held, "day_left": day_left, "last_attack": ATTACK, "last_gain": gain})


func _queue_panel(held: int, orders: int = 1) -> QueuePanel:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 3)
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1_000_000
	var p := QueuePanel.new()
	p.queue = BuildQueue.new()
	for i in orders:
		var spot := grid.spot_near(grid.buildings[grid.manor_id()].position, K.TOWER, 30)
		p.queue.order_build(grid, e, spot.position, K.TOWER, T0)
	p.recruitment = Recruitment.new()
	p.research = Research.new()
	p.grid = grid
	p.now_ms = T0
	p.captives = _status(held) if held >= 0 else null
	return p


func test_work_and_limits() -> bool:
	assert_eq(CaptivesNet.minutes(1, 0), 5, "epoka I: 5 minut")
	assert_eq(CaptivesNet.minutes(6, 2), 90, "epoka III: 6 jeńców po 15 minut")
	assert_eq(CaptivesNet.useful(10, 12 * 60000, 0), 3, "12 minut to trzech jeńców po 5")
	assert_eq(CaptivesNet.useful(10, 10 * 60000, 0), 2, "10 minut to dokładnie dwóch")
	assert_eq(CaptivesNet.useful(2, 3600000, 0), 2, "nie więcej, niż jest")
	assert_eq(CaptivesNet.useful(10, 0, 0), 0, "nic się nie buduje")
	assert_eq(_status(0).next_max(), 6, "pełna doba: do 6")
	assert_eq(_status(0, 2).next_max(), 2, "reszta doby")
	assert_eq(_status(29).next_max(), 1, "miejsce w zamku")
	assert_eq(_status(30).next_max(), 0, "pełny zamek")
	return true


func test_parse_rejects_bad_answers() -> bool:
	var good := {"held": 4.0, "day_left": 20.0, "last_attack": null, "last_gain": 0.0}
	var s := CaptivesNet.parse_status(good)
	assert_true(s != null and s.held == 4 and s.day_left == 20 and s.last_attack.is_empty(), "liczby z JSON-a")
	for bad: Dictionary in [{"held": 31}, {"held": -1}, {"held": 1.5}, {"held": "4"}, {"day_left": 25}, {"last_gain": 7}]:
		assert_true(CaptivesNet.parse_status(good.merged(bad, true)) == null, "odrzucone: %s" % bad)
	assert_true(CaptivesNet.parse_status([]) == null, "nie słownik")
	assert_eq(CaptivesNet.parse_send({"held": 2.0, "build_minutes": 30.0}), Vector2i(2, 30), "wysłanie")
	for bad: Dictionary in [{}, {"held": 2}, {"held": 2, "build_minutes": 0}, {"held": 2, "build_minutes": 100000}]:
		assert_eq(CaptivesNet.parse_send(bad).x, -1, "odrzucone: %s" % bad)
	var key := CaptivesNet.new_key()
	assert_true(AdNet.is_uuid(key) and key != CaptivesNet.new_key(), "klucz to nowy UUID")
	return true


func _client() -> SupabaseClient:
	var path := "user://test_captives_session.json"
	SupabaseSession.clear(path)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), path, "user://test_captives_sync.json")
	net.flags_path = "user://test_captives_flags.json"
	net.fake_transport = true
	net.handle_auth(SupabaseClient.Call.SIGNUP, OK, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000001424", "is_anonymous": true},
	}))
	return net


func test_client_flow() -> bool:
	var net := _client()
	var loaded: Array[CaptivesNet.Status] = []
	net.captives_loaded.connect(func(s: CaptivesNet.Status) -> void: loaded.append(s))
	var sent: Array = []
	net.captives_sent.connect(func(m: int, e: String) -> void: sent.append([m, e]))
	assert_true(not net.send_captives(1), "przed stanem konta nic nie idzie")
	net._process(0.0)
	assert_eq(net.captives_requests.size(), 1, "po połączeniu jedno pobranie")
	assert_eq(net.captives_requests[0]["body"], "{\"action\":\"status\"}", "akcja status")
	assert_true(loaded.size() == 1 and loaded[0] == null, "nowe konto: stary stan znika")
	var answer := JSON.stringify({"held": 6, "day_left": 18, "last_attack": ATTACK, "last_gain": 6})
	net.handle_captives(A.STATUS, OK, 200, answer)
	assert_eq(loaded.back().held, 6, "stan dotarł")
	net._process(0.0)
	assert_eq(net.captives_requests.size(), 1, "świeży stan: bez ponownego pobrania")
	net.refresh_captives()
	net._process(0.0)
	net.refresh_captives()
	net.handle_captives(A.STATUS, OK, 200, answer)
	net._process(0.0)
	assert_eq(net.captives_requests.size(), 3, "prośba w trakcie pobierania daje następne")
	net.handle_captives(A.STATUS, OK, 404, "{}")
	assert_eq(loaded.size(), 3, "serwer bez funkcji: bez sygnału")

	assert_true(net.send_captives(4), "wysłanie")
	var first := net.captives_requests.back()["body"] as String
	var body := JSON.parse_string(first) as Dictionary
	assert_eq(int(body["count"]), 4, "liczba jeńców")
	assert_true(not net.send_captives(1), "drugie czeka na pierwsze")
	net.handle_captives(A.SEND, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_eq(sent[0], [0, SupabaseClient.NETWORK_ERROR], "bez sieci")
	assert_true(net.has_captives_retry(), "wysłanie czeka na powtórkę")
	assert_true(net.send_captives(2), "ponowienie")
	assert_eq(net.captives_requests.back()["body"], first, "ta sama treść i klucz")
	net.handle_captives(A.SEND, OK, 200, JSON.stringify({"held": 2, "build_minutes": 20}))
	assert_eq(sent[1], [20, ""], "minuty z serwera")
	assert_true(not net.has_captives_retry(), "po odpowiedzi nic nie czeka")
	assert_true(net.send_captives(2), "następne wysłanie")
	assert_true(net.captives_requests.back()["body"] != first, "nowy klucz po odpowiedzi")
	net.handle_captives(A.SEND, OK, 409, JSON.stringify({"error": "no_build"}))
	assert_eq(sent[2], [0, "no_build"], "odmowa z kodem")
	assert_true(net.send_captives(3), "wysłanie, które straci sieć")
	var lost := net.captives_requests.back()["body"] as String
	net.handle_captives(A.SEND, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	net.refresh_captives()
	net._process(0.0)
	assert_eq(net.captives_requests.back()["body"], lost, "gra sama powtarza to samo wysłanie")
	net.handle_captives(A.SEND, OK, 200, "{}")
	assert_eq(sent[4], [0, SupabaseClient.REJECTED_ERROR], "zła odpowiedź")
	net.handle_reset(OK, 200, "{}")
	assert_true(loaded.back() == null, "reset zamku: jeńcy znikają")
	net.free()
	return true


func test_server_contract() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty() and FileAccess.file_exists(PGTAP), "migracja i testy pgTAP")
	assert_true(sql.contains("PER_STAR = %d; DAY_MAX = %d; HELD_MAX = %d; MINUTES_PER_AGE = %d; SEND_GOLD = %d\n" % [CaptivesNet.PER_STAR,
			CaptivesNet.DAY_MAX, CaptivesNet.HELD_MAX, CaptivesNet.MINUTES_PER_AGE,
			CaptivesNet.SEND_GOLD]), "liczby w opisie")
	assert_true(sql.contains("select %d * count(*) into v_won" % CaptivesNet.PER_STAR), "jeńcy za gwiazdkę")
	assert_true(sql.contains("least(v_won, %d, %d - v_gained, %d - v_held)" % [CaptivesNet.PER_ATTACK_MAX,
			CaptivesNet.DAY_MAX, CaptivesNet.HELD_MAX]), "limity")
	assert_true(sql.contains("p_count * %d * (private.castle_age(v_castle) + 1)" % CaptivesNet.MINUTES_PER_AGE), "praca")
	for part: String in ["10000000), 0) < %d then", "array[0, 0, 0, -%d]::bigint[]", "gold_paid = k.gold_paid + %d,"]:
		assert_true(sql.contains(part % CaptivesNet.SEND_GOLD), "opłata: %s" % part)
	assert_true(sql.contains("alter table private.castle_captives enable row level security;"), "RLS")
	for fn: String in ["captives_status(uuid)", "captives_send(uuid, integer, uuid)"]:
		assert_true(sql.contains("revoke all on function public.%s from public, anon, authenticated;" % fn), "%s zamknięte" % fn)
		assert_true(sql.contains("grant execute on function public.%s to service_role;" % fn), "%s dla serwera" % fn)
	var edge := FileAccess.get_file_as_string(EDGE)
	assert_true(edge.contains("p_player: playerId") and edge.contains("const playerId = userData.user.id;"), "gracz z tokenu")
	assert_true(edge.contains("const SEND_MAX = %d;" % CaptivesNet.HELD_MAX), "limit wysłania")
	return true


func test_queue_strip() -> bool:
	var p := _queue_panel(6)
	var left := p.queue.longest_left_ms(T0)
	assert_eq(p.captives_count(), CaptivesNet.useful(6, left, 0), "tylu, ilu się przyda")
	assert_true(p.captives_count() > 0, "pas widać")
	var got: Array[int] = []
	p.captives_requested.connect(func(n: int) -> void: got.append(n))
	var count := p.captives_count()
	p.activate(QueuePanel.Target.CAPTIVES)
	p.activate(QueuePanel.Target.CAPTIVES)
	assert_eq(got, [count] as Array[int], "jedno wysłanie, drugie czeka na odpowiedź")
	p.tab = QueuePanel.Tab.UNITS
	assert_eq(p.captives_count(), 0, "tylko na Budynkach")
	p.free()
	for none: QueuePanel in [_queue_panel(0), _queue_panel(-1), _queue_panel(6, 0)]:
		assert_eq(none.captives_count(), 0, "bez jeńców, stanu albo budowy nie ma pasa")
		none.free()
	return true


func test_queue_strip_layout() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var r := QueuePanel.captives_rect(VIEW, b.x, b.y)
	assert_true(r.size.y >= 12 and r.end.y <= Hud.row_y(VIEW), "cel dotyku nad przyciskami")
	var fit := QueuePanel.rows_fit(VIEW, true)
	assert_eq(fit, QueuePanel.rows_fit(VIEW) - 1, "pas zabiera jeden wiersz")
	assert_true(QueuePanel.row_rect(b.x, b.y, fit - 1).end.y < r.position.y, "wiersze nad pasem")
	assert_true(not r.intersects(QueuePanel.down_rect(VIEW, b.y, true)), "strzałka nad pasem")
	assert_eq(QueuePanel.target_at(r.get_center(), VIEW, b.x, b.y, 0, 9, 0, false, false, false, true),
			QueuePanel.Target.CAPTIVES, "dotyk pasa")
	assert_true(QueuePanel.target_at(r.get_center(), VIEW, b.x, b.y, 0, 9, 0) != QueuePanel.Target.CAPTIVES, "bez pasa nie")
	assert_eq(QueuePanel.target_at(r.get_center(), VIEW, b.x, b.y, 0, 9, 0, false, true, false, true),
			QueuePanel.Target.NO, "przy okienku anulowania pas nie działa")
	return true


func test_result_line() -> bool:
	var r := BattleResult.new()
	r.won = true
	var got: Array[int] = [9999, 9999, 9999, 0]
	var full := ResultPanel.lines(r, got, 99, "Notka", false, "Atak ze zwiadem (100%)", 99, 999, 999, true, 9, 6)
	assert_eq(full.size(), ResultPanel.MAX_LINES, "jeńcy nie dokładają wiersza")
	assert_eq(ResultPanel.line_text(ResultPanel.lines(r, got, 0, "", false, "", 0, 0, 0, false, 0, 6)[1]), "Jeńcy: +6", "zysk")
	assert_eq(ResultPanel.line_text(ResultPanel.lines(r, got, 0, "", false, "", 0, 0, 0, false, 0, 0)[1]), "Jeńcy: limit",
			"limit ucina do zera")
	var p := ResultPanel.new()
	p.show_result(r, got, 0, "")
	assert_true(not p.show_captives(ATTACK, 4), "okno bez ataku na gracza (bot)")
	p.attack_id = ATTACK
	assert_true(not p.show_captives("", 4) and p.show_captives(ATTACK, 4) and p.captives == 4, "ten atak")
	p.show_result(r, got, 0, "")
	assert_true(p.captives == -1 and p.attack_id.is_empty(), "następny wynik zaczyna od zera")
	p.free()
	return true


func test_target_note() -> bool:
	var t := TargetSearch.Target.new()
	t.is_bot = false
	assert_eq(CaptivesNet.target_text(_status(0), t), "Za wygraną do 6 jeńców", "gracz")
	assert_eq(CaptivesNet.target_text(_status(30), t), "Limit jeńców", "pełny zamek")
	assert_eq(CaptivesNet.target_text(null, t), "", "stan nieznany")
	t.revenge_of = ATTACK
	assert_eq(CaptivesNet.target_text(_status(0), t), "", "Odwet")
	t.revenge_of = ""
	t.is_bot = true
	assert_eq(CaptivesNet.target_text(_status(0), t), "", "zamek-bot")
	return true


## Teksty w obu językach mieszczą się na swoich miejscach.
func test_texts_fit() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var r := BattleResult.new()
	r.won = true
	Lang.load_translations()
	var old_locale := TranslationServer.get_locale()
	for lang: String in ["pl", "en"]:
		Lang.locale = lang
		TranslationServer.set_locale(lang)
		for age in Ages.COUNT:
			assert_true(PixelFont.text_width(QueuePanel.captives_text(CaptivesNet.HELD_MAX, age))
					<= QueuePanel.captives_rect(VIEW, b.x, b.y).size.x - 8, "%s: pas w epoce %d" % [lang, age])
		for gain: int in [0, 6]:
			var line := ResultPanel.lines(r, [0, 0, 0, 0] as Array[int], 99, "", false, "", 99, 0, 0, false, 0, gain)[1] as Array
			assert_true(ResultPanel.line_width(line) <= ResultPanel.TEXT_W, "%s: „%s” w oknie wyniku" % [lang,
					ResultPanel.line_text(line)])
		var room := b.y - TargetPicker.scout_ad_rect(VIEW, b.x).end.x
		for text: String in [Lang.t(CaptivesNet.TARGET_TEXT) % 6, Lang.t(CaptivesNet.TARGET_NONE_TEXT)]:
			assert_true(PixelFont.text_width(text) <= room - 4, "%s: „%s” obok pieczęci" % [lang, text])
	Lang.locale = "pl"
	TranslationServer.set_locale(old_locale)
	return true
