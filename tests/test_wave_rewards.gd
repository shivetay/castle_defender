extends TestCase
## Licznik nagród za fale Oblężenia po samouczku (#1156, ADR 0104): odpowiedź serwera, okno Oblężenia, wynik fali
## po wyczerpaniu limitu i pobieranie licznika.

const MAIN := preload("res://scripts/main.gd")
const MIGRATION := "res://supabase/migrations/20270225110000_wave_rewards_status.sql"
const USER := "00000000-0000-0000-0000-000000001156"
const SESSION := "user://test_wave_rewards_session.json"


func _status(used: int, limit: Variant, next_in_s: Variant, ticks: int = 0) -> WaveRewards:
	return WaveRewards.parse(JSON.parse_string(_body(used, limit, next_in_s)), ticks)


func _body(used: int, limit: Variant, next_in_s: Variant) -> String:
	return JSON.stringify([{"used": used, "daily_limit": limit, "next_in_s": next_in_s}])


func _client() -> SupabaseClient:
	var net := SupabaseClient.new()
	SupabaseSession.clear(SESSION)
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION, "user://test_wave_rewards_sync.json")
	net.flags_path = "user://test_wave_rewards_flags.json"
	net.fake_transport = true
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": USER, "is_anonymous": true},
	}))
	return net


func test_parse() -> bool:
	var s := _status(3, 5, null)
	assert_eq([s.used, s.limit, s.next_in_s], [3, 5, 0], "3/5")
	assert_eq(_status(9, null, null).limit, 0, "null: bez limitu")
	assert_eq(_status(5, 5, 999999).next_in_s, WaveRewards.MAX_WAIT_S, "najwyżej doba")
	for bad: String in ["[]", "{}", "null", "[1]", "[{\"used\": 1}]", "[{\"used\": \"x\", \"daily_limit\": 5}]"]:
		assert_true(WaveRewards.parse(JSON.parse_string(bad), 0) == null, "zły kształt: %s" % bad)
	return true


## Czas liczy się od odpowiedzi; gdy minie, jedna nagroda wraca bez pytania serwera.
func test_countdown() -> bool:
	var s := _status(5, 5, 12000, 1000)
	assert_true(s.is_exhausted(1000), "5/5")
	assert_eq(s.limited_text(1000), "Fala bez nagrody, następna za 3 h 20 min", "czas pozostały")
	assert_eq(s.limited_text(1000 + 11990 * 1000), "Fala bez nagrody, następna za 1 min", "co najmniej minuta")
	assert_eq(s.count_text(1000), "Nagrody fal: 5/5", "licznik przy limicie")
	assert_true(not s.is_exhausted(1000 + 12000 * 1000), "czas minął")
	assert_eq(s.count_text(1000 + 12000 * 1000), "Nagrody fal: 4/5", "jedna nagroda wróciła")
	assert_true(not _status(50, null, null).is_exhausted(0), "bez limitu nigdy")
	assert_eq(_status(50, null, null).count_text(0), "", "bez limitu nie ma licznika")
	return true


func test_window_lines() -> bool:
	var six := PveWaves.COUNT
	var reward := PveWaves.reward(six)
	var goods := PveWaves.goods_reward(six)
	var plain := SiegePrompt.content_lines(six, reward, goods)
	var some := SiegePrompt.content_lines(six, reward, goods, _status(3, 5, null))
	assert_eq(some[-1], "Nagrody fal: 3/5", "licznik na końcu")
	assert_eq(some.slice(0, -1), plain, "reszta jak bez licznika")
	var none := SiegePrompt.content_lines(six, reward, goods, _status(5, 5, 12000))
	assert_eq(none.slice(-2), PackedStringArray(["Fala bez nagrody, następna za 3 h 20 min", "Nagrody fal: 5/5"]), "po limicie")
	assert_true(not " ".join(none).contains("Nagroda:") and not " ".join(none).contains("Towary"), "bez obietnicy nagrody")
	assert_eq(SiegePrompt.content_lines(six, reward, goods, _status(50, null, null)), plain, "bez limitu bez licznika")
	assert_eq(SiegePrompt.content_lines(0, PveWaves.reward(0), {}, _status(5, 5, 60)), SiegePrompt.content_lines(0, PveWaves.reward(0)),
			"samouczek poza limitem")
	assert_eq(SiegePrompt.content_lines(six, [] as Array[int], {}, _status(5, 5, 60))[-1], SiegePrompt.OFFLINE_REWARD, "bez sieci")
	return true


## Otwarte okno odlicza samo: po minięciu czasu znów pokazuje nagrodę.
func test_open_window_counts_down() -> bool:
	var p := SiegePrompt.new()
	var now := Time.get_ticks_msec()
	p.open(9, PveWaves.reward(9), PveWaves.goods_reward(9), _status(5, 5, 60, now))
	assert_true(p.lines.has("Fala bez nagrody, następna za 1 min"), "limit")
	p.tick(now + 60000)
	assert_true(p.lines.has(SiegePrompt.reward_text(PveWaves.reward(9))), "nagroda wróciła")
	assert_eq(p.lines[-1], "Nagrody fal: 4/5", "licznik")
	p.free()
	return true


func test_window_fits() -> bool:
	var view := Vector2(320, 180)
	var w := int(SiegePrompt.SIZE.x) - 2 * PixelUi.PANEL_PAD
	var button_top := SiegePrompt.start_rect(view).position.y - SiegePrompt.panel_rect(view).position.y
	Lang.load_translations()
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for wave: int in [PveWaves.COUNT, 26, 60, PveWaves.MAX_WAVE]:
			for s: WaveRewards in [_status(3, 5, null), _status(5, 5, 86399)]:
				var lines := SiegePrompt.content_lines(wave, PveWaves.reward(wave), PveWaves.goods_reward(wave), s)
				assert_true(SiegePrompt.TEXT_TOP + lines.size() * PixelFont.LINE <= button_top, "%s: tekst nad przyciskami" % locale)
				for line in lines:
					assert_true(PixelFont.text_width(line) <= w, "„%s” mieści się" % line)
		for won: bool in [true, false]:
			var t: String = MAIN.wave_limited_message(PveWaves.MAX_WAVE, won, 5, 80, 12)
			for text: String in [t, MAIN.with_xp_if_fits(t, 20)]:
				assert_true(PixelFont.text_width(text) <= Hud.MESSAGE_MAX_WIDTH, "„%s” mieści się w pasku" % text)
	Lang.locale = "pl"
	return true


func test_result_message() -> bool:
	assert_eq(MAIN.wave_limited_message(9, true, 5, 30, 3), "Fala 10 obroniona, polegli: 30 (+3). Limit nagród: 5/24 h", "wygrana")
	assert_eq(MAIN.wave_limited_message(9, false, 5, 30), "Fala 10 przegrana, polegli: 30. Limit nagród: 5/24 h", "przegrana")
	assert_eq(MAIN.wave_limited_message(9, true, 5, 0), "Fala 10 obroniona. Limit nagród: 5/24 h", "bez strat")
	assert_eq(MAIN.with_xp_if_fits("Krótko", 20), "Krótko" + MAIN.xp_note(20), "PD, gdy się mieszczą")
	return true


func test_client() -> bool:
	var net := _client()
	var got: Array[int] = []
	net.wave_rewards_loaded.connect(func() -> void: got.append(net.wave_rewards().used))
	assert_true(net.wave_rewards() == null, "na początku nieznany")
	net._process(0.0)
	net._process(0.0)
	assert_eq(net.wave_rewards_requests, 1, "po połączeniu, naraz jedno żądanie")
	net.refresh_wave_rewards()
	net.handle_wave_rewards(HTTPRequest.RESULT_SUCCESS, 200, _body(2, 5, null))
	assert_true(got.is_empty(), "odpowiedź sprzed końca fali się nie liczy")
	net._process(0.0)
	assert_eq(net.wave_rewards_requests, 2, "idzie następne pytanie")
	net.handle_wave_rewards(HTTPRequest.RESULT_SUCCESS, 200, _body(3, 5, null))
	assert_eq(got, [3] as Array[int], "świeży licznik")
	net._process(0.0)
	assert_eq(net.wave_rewards_requests, 2, "potem dopiero co REFRESH_S")
	net.refresh_wave_rewards()
	net._process(0.0)
	net.handle_wave_rewards(HTTPRequest.RESULT_SUCCESS, 404, "{}")
	assert_eq(net.wave_rewards().used, 3, "błąd (serwer bez migracji) zostawia poprzedni")
	net.session.user_id = "00000000-0000-0000-0000-000000001157"
	assert_true(net.wave_rewards() == null, "licznik innego konta się nie liczy")
	net.free()
	SupabaseSession.clear(SESSION)
	return true


## Odmowa startu z powodu limitu pokazuje wynik z dopiskiem, także gdy przyszła po bitwie.
func test_game_shows_limit_after_battle() -> bool:
	var main: Node2D = MAIN.new()
	main.hud = Hud.new()
	main.net = _client()
	main._wave.begin(9)
	main._battle_wave = -1
	main._wave_limited_message = MAIN.wave_limited_message(9, false, 5, 30)
	main._on_wave_started({}, MAIN.WAVE_DAILY_LIMIT_ERROR)
	assert_eq(main.hud.message, "Fala 10 przegrana, polegli: 30. Limit nagród: 5/24 h", "przegrana też mówi o limicie")
	main.hud.free()
	main.net.free()
	main.free()
	SupabaseSession.clear(SESSION)
	return true


## Limit w funkcji licznika ten sam co w grze i w begin_wave (tests/test_pve_endless_rewards.gd).
func test_matches_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var n := PveWaves.ENDLESS_DAILY_REWARDS
	assert_true(sql.contains("ENDLESS_DAILY_REWARDS = %d" % n), "znacznik")
	assert_true(sql.contains("select count(*)::integer, %d," % n) and sql.contains("r.n = %d)" % n), "limit w funkcji")
	assert_true(sql.contains("security invoker") and sql.contains("using (player_id = (select auth.uid()))"), "tylko własne fale")
	return true
