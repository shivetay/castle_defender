extends TestCase
## Tarcza przy portrecie władcy (#1234): stan obu ochron przed atakiem, pobieranie tarczy po obronie, dotyk i dymek.

const S := HTTPRequest.RESULT_SUCCESS
const USER := "00000000-0000-0000-0000-000000001234"


func test_state_and_text() -> bool:
	var s := AttackShield.new()
	assert_true(not s.is_active(0), "bez odpowiedzi serwera nie ma tarczy")
	s.set_newcomer("a", NewcomerNet.FULL_S, 1000)
	assert_true(s.is_active(1000), "nowy gracz")
	assert_eq(s.text(1000), AttackShield.READY_TEXT, "bez stałego końca nie ma licznika")
	assert_true(s.is_active(1000 + 2 * NewcomerNet.FULL_S * 1000), "i czas jej nie kończy")
	s.set_newcomer("a", 3600, 1000)
	assert_eq(s.text(1000), "Jeszcze 1 h 0 min", "znany koniec")
	s.set_shield("a", 5 * 3600 + 12 * 60, 1000)
	assert_eq(s.text(1000), "Jeszcze 5 h 12 min", "przy obu ta, która skończy się później")
	assert_eq(s.text(1000 + 12 * 60000), "Jeszcze 5 h 0 min", "odlicza")
	assert_eq(s.left_ms(1000 + 6 * 3600000), 0, "nigdy poniżej zera")
	assert_true(not s.is_active(1000 + 6 * 3600000), "po czasie znika")
	s.set_newcomer("a", 0, 1000)
	assert_true(s.is_active(1000), "koniec ochrony nowego gracza zostawia tarczę po obronie")
	s.set_shield("a", 0, 1000)
	assert_true(not s.is_active(1000), "koniec obu")
	return true


func test_other_account_starts_empty() -> bool:
	var s := AttackShield.new()
	s.set_newcomer("a", NewcomerNet.FULL_S, 0)
	s.set_shield("b", 0, 0)
	assert_true(not s.is_active(0), "ochrona poprzedniego konta nie przechodzi")
	return true


func test_parse() -> bool:
	assert_eq(AttackShield.parse_left(JSON.parse_string("3600")), 3600, "sekundy")
	assert_eq(AttackShield.parse_left(JSON.parse_string("999999")), AttackShield.MAX_S, "najwyżej 12 h (Niezłomny, #644)")
	assert_eq(AttackShield.MAX_S, 12 * 3600, "tarcza Niezłomnego się mieści")
	assert_eq(AttackShield.parse_left(JSON.parse_string("43200")), 43200, "12 h bez ucinania")
	assert_eq(AttackShield.parse_left(JSON.parse_string("-5")), 0, "nigdy poniżej zera")
	for bad: Variant in [null, "3600", {"left": 5}]:
		assert_eq(AttackShield.parse_left(bad), NewcomerNet.UNKNOWN, "zła odpowiedź")
	return true


func test_client_asks_server() -> bool:
	SupabaseSession.clear("user://test_shield_session.json")
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), "user://test_shield_session.json", "user://test_shield_sync.json")
	net.flags_path = "user://test_shield_flags.json"
	net.fake_transport = true
	var got: Array[int] = []
	net.shield_loaded.connect(func(left: int) -> void: got.append(left))
	net.handle_auth(SupabaseClient.Call.SIGNUP, S, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": USER, "is_anonymous": true},
	}))
	net.shield_requests = 0
	net._shield_busy = false
	net.refresh_protection()
	net._process(0.0)
	assert_eq(net.shield_requests, 1, "po połączeniu stan")
	net._process(0.0)
	assert_eq(net.shield_requests, 1, "naraz jedno żądanie")
	net.handle_shield(S, 200, "7200")
	assert_eq(got, [7200] as Array[int], "stan do gry")
	net._process(0.0)
	assert_eq(net.shield_requests, 1, "świeży stan")
	net.refresh_protection()
	net._process(0.0)
	assert_eq(net.shield_requests, 2, "po powrocie do gry od razu")
	net.handle_shield(S, 404, "{}")
	net._process(0.0)
	assert_eq(got.size(), 1, "serwer bez funkcji: nic się nie zmienia")
	assert_eq(net.shield_requests, 2, "i gra nie pyta co klatkę")
	net._shield_user = "inne-konto"
	net.handle_shield(S, 200, "7200")
	assert_eq(got.size(), 1, "odpowiedź dla innego konta się nie liczy")
	net._process(0.0)
	assert_eq(net.shield_requests, 3, "nowe konto pyta od razu")
	net.free()
	return true


func _hud(left_s: int) -> Hud:
	var hud := Hud.new()
	hud.ruler_id = Rulers.DEFAULT
	hud.attack_shield.set_shield("a", left_s, Time.get_ticks_msec())
	return hud


func test_visibility_and_taps() -> bool:
	var hud := _hud(3600)
	assert_true(hud.shows_shield(), "pod ochroną tarcza stoi")
	var at := Hud.shield_rect(hud.portrait_now()).get_center()
	assert_eq(hud._target_at(at), Hud.Target.SHIELD, "dotyk tarczy to nie portret")
	assert_eq(hud._target_at(hud.portrait_now().get_center()), Hud.Target.PORTRAIT, "portret działa jak dotąd")
	hud._activate(Hud.Target.SHIELD)
	assert_true(hud.shield_open, "dotknięcie otwiera dymek")
	assert_eq(hud._target_at(hud.shield_tip_now().get_center()), Hud.Target.SHIELD, "dymek zasłania mapę")
	hud._activate(Hud.Target.SHIELD)
	assert_true(not hud.shield_open, "drugie zamyka")
	hud.tax_gold = 5
	assert_eq(hud._target_at(Hud.tax_rect(hud.row_now()).get_center()), Hud.Target.TAX, "skrzynia za tarczą")
	hud.battle = true
	assert_true(not hud.shows_shield(), "nie w bitwie")
	hud.battle = false
	hud.overlay = true
	assert_true(not hud.shows_shield(), "nie pod ekranami")
	hud.free()
	var bare := _hud(0)
	assert_true(not bare.shows_shield(), "bez ochrony nie ma tarczy")
	assert_eq(bare.row_now(), bare.portrait_now(), "a rząd stoi na starym miejscu")
	bare.free()
	return true


func test_layout() -> bool:
	for goal: bool in [false, true]:
		var portrait := Hud.portrait_rect(12.0, goal)
		var shield := Hud.shield_rect(portrait)
		var row := Hud.with_shield(portrait)
		assert_eq(shield.position, shield.position.floor(), "całe piksele")
		assert_true(shield.size.x >= 12 and shield.size.y >= 12, "cel dotyku 12×12")
		var rects: Array[Rect2] = [portrait, shield, Hud.tax_rect(row), Hud.gift_rect(row, true),
				Hud.scout_news_rect(row, true, true), Hud.ad_rect(portrait)]
		for i in rects.size():
			for j in i:
				assert_true(not rects[i].intersects(rects[j]), "elementy %d i %d nie zachodzą na siebie" % [i, j])
		for lang in ["pl", "en"] as Array[String]:
			TranslationServer.set_locale(lang)
			for line: String in [Lang.t(AttackShield.READY_TEXT), Lang.t(AttackShield.LEFT_TEXT) % SeasonText.duration(86399)]:
				var tip := Hud.shield_tip_rect(portrait, [Lang.t(AttackShield.TITLE), line])
				assert_true(tip.end.x < Hud.column_rect(308.0, 0, true).position.x, "dymek przed kolumną: " + line)
				for r in rects:
					assert_true(not tip.intersects(r), "dymek niczego nie zasłania")
		TranslationServer.set_locale("pl")
	return true
