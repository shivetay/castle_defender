extends TestCase
## Ochrona nowego gracza (#1124, ADR 0166): stan z serwera, rezygnacja przy wyłączeniu samouczka i jej ponowienie.

const C := SupabaseClient.NewcomerCall


func _client() -> SupabaseClient:
	var net := SupabaseClient.new()
	SupabaseSession.clear("user://test_newcomer_session.json")
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), "user://test_newcomer_session.json", "user://test_newcomer_sync.json")
	net.flags_path = "user://test_newcomer_flags.json"
	net.fake_transport = true
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000001124", "is_anonymous": true},
	}))
	net.newcomer_requests.clear()
	return net


func test_parse_and_warning() -> bool:
	assert_eq(NewcomerNet.parse_left(JSON.parse_string("3600")), 3600, "sekundy")
	assert_eq(NewcomerNet.parse_left(JSON.parse_string("999999")), NewcomerNet.FULL_S, "najwyżej 24 h")
	assert_eq(NewcomerNet.parse_left(JSON.parse_string("-5")), 0, "ujemne to koniec")
	assert_eq(NewcomerNet.parse_left(JSON.parse_string("{}")), NewcomerNet.UNKNOWN, "zły kształt")
	assert_true(NewcomerNet.warns(1) and NewcomerNet.warns(NewcomerNet.UNKNOWN), "ostrzega także przy nieznanym stanie")
	assert_true(not NewcomerNet.warns(0), "bez ochrony nie ma czego stracić")
	return true


func test_state_and_end() -> bool:
	var net := _client()
	var got: Array[int] = []
	net.newcomer_loaded.connect(func(left: int) -> void: got.append(left))
	net._process(0.0)
	assert_eq(net.newcomer_requests, [NewcomerNet.LEFT_PATH] as Array[String], "po połączeniu stan")
	assert_true(not net.end_newcomer_protection(), "naraz jedno żądanie")
	net.handle_newcomer(C.LEFT, HTTPRequest.RESULT_SUCCESS, 200, "7200")
	assert_eq(got, [7200] as Array[int], "stan dotarł")
	assert_true(net.end_newcomer_protection(), "rezygnacja wysłana")
	assert_eq(net.newcomer_requests[-1], NewcomerNet.END_PATH, "rezygnacja przez RPC")
	net.handle_newcomer(C.END, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_eq(got.size(), 1, "błąd sieci nie udaje końca ochrony")
	assert_true(net._newcomer_next_ticks > 0, "po błędzie stan pobierze się znowu, a gra ponowi rezygnację")
	assert_true(net.end_newcomer_protection(), "ponowienie")
	net.handle_newcomer(C.END, HTTPRequest.RESULT_SUCCESS, 204, "")
	assert_eq(got, [7200, 0] as Array[int], "po rezygnacji 0")
	var n := net.newcomer_requests.size()
	net._newcomer_next_ticks = 0
	net._process(0.0)
	assert_eq(net.newcomer_requests.size(), n, "skończona ochrona: bez dalszych pobrań")
	net.free()
	return true
