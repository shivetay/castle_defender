extends TestCase
## Ochrona nowego gracza (#1124, ADR 0166, ADR 0181): stan z serwera, rezygnacja przy wyłączeniu samouczka i jej ponowienie.

const C := SupabaseClient.NewcomerCall
const MAIN := preload("res://scripts/main.gd")
const USER := "00000000-0000-0000-0000-000000001124"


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
		"user": {"id": USER, "is_anonymous": true},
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


## Zgoda na utratę ochrony dotyczy tylko konta, które ją dało (zmiana konta Google na tym samym telefonie).
func test_given_up_belongs_to_account() -> bool:
	assert_true(NewcomerNet.is_given_up(NewcomerNet.given_up_by("a"), "a"), "to samo konto")
	assert_true(not NewcomerNet.is_given_up(NewcomerNet.given_up_by("a"), "b"), "inne konto zachowuje ochronę")
	assert_true(not NewcomerNet.is_given_up("", "a"), "bez zgody")
	assert_true(NewcomerNet.is_given_up(NewcomerNet.given_up_by(""), "a"), "zgoda sprzed założenia konta")
	assert_true(not NewcomerNet.is_given_up(NewcomerNet.given_up_by(""), ""), "bez konta nie ma czego kończyć")
	return true


## Gra (main.gd): zgoda czeka w profilu do potwierdzenia z serwera, a ponowne włączenie samouczka jej nie cofa.
func test_game_keeps_accepted_choice() -> bool:
	var before := PlayerProfile.read(PlayerProfile.PATH)
	var main := _main()
	PlayerProfile.write_tutorial(PlayerProfile.PATH, TutorialHints.State.OFF)
	PlayerProfile.write_protection_given_up(PlayerProfile.PATH, "inne-konto")
	main.tutorial_state = TutorialHints.State.OFF
	main._on_newcomer_loaded(7200)
	assert_true(main.net.newcomer_requests.is_empty(), "wyłączony samouczek i zgoda z innego konta nie kończą ochrony")
	PlayerProfile.write_protection_given_up(PlayerProfile.PATH, USER)
	main.tutorial_state = TutorialHints.State.ON
	main._on_newcomer_loaded(7200)
	assert_eq(main.net.newcomer_requests, [NewcomerNet.END_PATH] as Array[String], "zgoda idzie mimo włączonego samouczka")
	main.net.handle_newcomer(C.END, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	PlayerProfile.write_protection_given_up(PlayerProfile.PATH, "")
	main._give_up_protection()
	assert_eq(PlayerProfile.read_protection_given_up(PlayerProfile.PATH), USER, "rezygnacja czeka na serwer z id konta")
	assert_eq(main.net.newcomer_requests.size(), 2, "i idzie od razu")
	main._on_newcomer_loaded(0)
	assert_eq(PlayerProfile.read_protection_given_up(PlayerProfile.PATH), "", "po potwierdzeniu nic nie czeka")
	assert_eq(main.settings_panel.protection_left, 0, "Ustawienia bez ostrzeżenia")
	main._give_up_protection()
	assert_eq(PlayerProfile.read_protection_given_up(PlayerProfile.PATH), "", "bez ochrony nie ma czego kończyć")
	_free_main(main)
	_restore(before)
	return true


## Koniec ochrony (#1185): gra mówi o nim raz, także gdy ochrona skończyła się przy zamkniętej grze.
func test_end_notice() -> bool:
	var before := PlayerProfile.read(PlayerProfile.PATH)
	PlayerProfile.write_protection_given_up(PlayerProfile.PATH, "")
	PlayerProfile.write_protection_seen(PlayerProfile.PATH, "")
	var main := _main()
	main._on_newcomer_loaded(0)
	assert_true(not main._protection_notice_due, "stary gracz bez ochrony: cisza")
	main._on_newcomer_loaded(7200)
	assert_true(not main._protection_notice_due, "ochrona trwa: cisza")
	assert_eq(PlayerProfile.read_protection_seen(PlayerProfile.PATH), USER, "telefon pamięta ochronę konta")
	_free_main(main)
	main = _main()  # nowe uruchomienie gry, ochrona minęła w nocy
	main._on_newcomer_loaded(0)
	assert_true(main._protection_notice_due, "koniec przy zamkniętej grze też do powiedzenia")
	assert_eq(PlayerProfile.read_protection_seen(PlayerProfile.PATH), USER, "czeka, aż okienko się pokaże")
	main.hud = Hud.new()
	main.info_popup = InfoPopup.new()
	main.info_popup.visible = false
	main.hud.battle = true
	main._pump_protection_notice()
	assert_true(main._protection_notice_due and not main.info_popup.visible, "w bitwie czeka")
	main.hud.battle = false
	main._pump_protection_notice()
	assert_true(main.info_popup.visible and main.info_popup.title == NewcomerNet.ENDED_TITLE, "okienko na mapie")
	assert_eq(PlayerProfile.read_protection_seen(PlayerProfile.PATH), "", "tylko raz")
	main.info_popup.free()
	main.hud.free()
	PlayerProfile.write_protection_seen(PlayerProfile.PATH, "inne-konto")
	main._on_newcomer_loaded(0)
	assert_true(not main._protection_notice_due, "ochrona innego konta: cisza")
	main._on_newcomer_loaded(7200)
	PlayerProfile.write_protection_given_up(PlayerProfile.PATH, USER)
	main._on_newcomer_loaded(0)
	assert_true(not main._protection_notice_due, "własna rezygnacja: cisza")
	assert_eq(PlayerProfile.read_protection_seen(PlayerProfile.PATH), "", "i nic nie czeka")
	_free_main(main)
	_restore(before)
	return true


func test_end_notice_fits() -> bool:
	var lines := PackedStringArray(NewcomerNet.ENDED_LINES)
	assert_eq(InfoPopup.wrapped(lines).size(), lines.size(), "bez zawijania")
	return true


func _main() -> Node2D:
	var main: Node2D = MAIN.new()
	main.net = _client()
	main.settings_panel = SettingsPanel.new()
	return main


func _free_main(main: Node2D) -> void:
	main.settings_panel.free()
	main.net.free()
	main.free()


func _restore(before: Dictionary) -> void:
	if before.is_empty():
		PlayerProfile.delete(PlayerProfile.PATH)
	else:
		SaveGame.write(PlayerProfile.PATH, before)


func test_refresh_after_attack_and_account_change() -> bool:
	var net := _client()
	var got: Array[int] = []
	net.newcomer_loaded.connect(func(left: int) -> void: got.append(left))
	net._process(0.0)
	net.session.user_id = "00000000-0000-0000-0000-000000001125"
	net.handle_newcomer(C.LEFT, HTTPRequest.RESULT_SUCCESS, 200, "0")
	assert_true(got.is_empty(), "odpowiedź dla poprzedniego konta się nie liczy")
	net._process(0.0)
	assert_eq(net.newcomer_requests.size(), 2, "nowe konto pyta od razu")
	net.handle_newcomer(C.LEFT, HTTPRequest.RESULT_SUCCESS, 200, "7200")
	net._process(0.0)
	assert_eq(net.newcomer_requests.size(), 2, "świeży stan")
	net.handle_attack(SupabaseClient.AttackCall.START, HTTPRequest.RESULT_SUCCESS, 409, JSON.stringify({"error": "target_busy"}))
	net._process(0.0)
	assert_eq(net.newcomer_requests.size(), 2, "odrzucony atak nie zmienia ochrony")
	net.handle_attack(SupabaseClient.AttackCall.START, HTTPRequest.RESULT_SUCCESS, 200,
			JSON.stringify({"id": "a1", "map_seed": 1, "battle_seed": 1, "bot_idx": 0}))
	net._process(0.0)
	assert_eq(net.newcomer_requests.size(), 3, "po starcie ataku stan od razu")
	net.free()
	return true
