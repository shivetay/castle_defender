extends TestCase
## Logowanie kontem Google (#292, ADR 0032) bez sieci i bez telefonu: nonce, treści żądań do Auth,
## rozpoznanie „konto Google ma już inny zamek”, błędy z wtyczki Androida i komunikaty dla gracza.

const C := preload("res://scripts/net/supabase_client.gd")
const PATH := "user://test_google_session.json"
const SYNC := "user://test_google_sync.json"
const URL := "https://abc.supabase.co"
const KEY := "sb_publishable_test123"
const GUEST := "00000000-0000-0000-0000-00000000000a"
const OTHER := "00000000-0000-0000-0000-00000000000b"
const R := GoogleAuth.Result


static func _auth_body(token: String, uid: String, anonymous: bool) -> String:
	return JSON.stringify({
		"access_token": token, "refresh_token": "r-" + token, "expires_in": 3600,
		"user": {"id": uid, "is_anonymous": anonymous},
	})


static func _taken() -> String:
	return JSON.stringify({"code": 422, "error_code": "identity_already_exists",
			"msg": "Identity is already linked to another user"})


## Klient gościa online, z żądaniami Google w `sent_requests` zamiast w sieci.
func _guest() -> SupabaseClient:
	SupabaseSession.clear(PATH)
	if FileAccess.file_exists(SYNC):
		DirAccess.remove_absolute(SYNC)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({"url": URL, "publishable_key": KEY,
			"google_web_client_id": "123-abc.apps.googleusercontent.com"})), PATH, SYNC)
	c.fake_transport = true
	c.handle_auth(C.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, _auth_body("guest", GUEST, true))
	return c


func _cleanup(c: SupabaseClient) -> void:
	SupabaseSession.clear(PATH)
	if FileAccess.file_exists(SYNC):
		DirAccess.remove_absolute(SYNC)
	c.free()


func test_nonce_is_random_and_hashed_for_google() -> bool:
	var a := GoogleAuth.new_nonce()
	var b := GoogleAuth.new_nonce()
	assert_eq(a.length(), 64, "32 bajty jako hex")
	assert_true(a != b, "każde logowanie ma inny nonce")
	assert_eq(GoogleAuth.hashed_nonce("abc"),
			"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "Google dostaje SHA-256 hex")
	return true


func test_request_bodies() -> bool:
	var link := GoogleAuth.link_body("tok", "n1")
	assert_eq(link, {"provider": "google", "id_token": "tok", "nonce": "n1", "link_identity": true}, "powiązanie")
	var sign := GoogleAuth.sign_in_body("tok", "n1")
	assert_eq(sign, {"provider": "google", "id_token": "tok", "nonce": "n1"}, "logowanie bez powiązania")
	return true


func test_identity_taken_only_for_known_code() -> bool:
	assert_true(GoogleAuth.identity_taken(422, _taken()), "konto Google przy innym graczu")
	assert_true(not GoogleAuth.identity_taken(422, "{}"), "inna odmowa to nie konflikt")
	assert_true(not GoogleAuth.identity_taken(200, _taken()), "sukces to nie konflikt")
	assert_true(not GoogleAuth.identity_taken(422, "nie json"), "zła odpowiedź to nie konflikt")
	return true


func test_plugin_errors_and_messages() -> bool:
	assert_eq(GoogleAuth.result_from_plugin("canceled"), R.CANCELED, "anulowanie")
	assert_eq(GoogleAuth.result_from_plugin("no_credential"), R.NO_ACCOUNT, "brak konta Google")
	assert_eq(GoogleAuth.result_from_plugin("network"), R.NETWORK, "brak sieci")
	assert_eq(GoogleAuth.result_from_plugin("cokolwiek"), R.FAILED, "nieznany błąd")
	for r: int in R.values():
		var text := GoogleAuth.message(r)
		assert_true(not text.is_empty(), "komunikat dla %d" % r)
		assert_true(PixelFont.text_width(text) <= 320 - 2 * Hud.CORNER_INSET, "„%s” mieści się na 320 px" % text)
	return true


## Wtyczka wysyła `kod|szczegół`: wynik z kodu, szczegół oczyszczony, krótki kod w komunikacie (#292).
func test_plugin_error_detail() -> bool:
	assert_eq(GoogleAuth.result_from_plugin("canceled|TYPE_USER_CANCELED 16"), R.CANCELED, "kod przed |")
	assert_eq(GoogleAuth.detail_from_plugin("canceled|TYPE_USER_CANCELED 16"), "TYPE_USER_CANCELED 16", "szczegół")
	assert_eq(GoogleAuth.detail_from_plugin("canceled"), "", "stara wtyczka bez szczegółu")
	assert_eq(GoogleAuth.detail_from_plugin("error|a@b.pl <x>"), "abpl x", "tylko litery, cyfry, _ i spacje")
	assert_eq(GoogleAuth.detail_from_plugin("error|" + "A".repeat(100)).length(), GoogleAuth.DETAIL_MAX, "limit")
	assert_eq(GoogleAuth.short_detail("TYPE_USER_CANCELED 16"), "16", "numer statusu Usług Google Play")
	assert_eq(GoogleAuth.short_detail("TYPE_USER_CANCELED"), "USER_CANCELE", "typ bez TYPE_, przycięty")
	assert_eq(GoogleAuth.short_detail(""), "", "bez szczegółu")
	assert_eq(GoogleAuth.message_with_detail(R.CANCELED, "TYPE_USER_CANCELED 28444"),
			"Logowanie anulowane (28444)", "komunikat z kodem")
	assert_eq(GoogleAuth.message_with_detail(R.CANCELED, ""), "Logowanie anulowane", "bez kodu jak dotąd")
	var worst := "W".repeat(GoogleAuth.SHORT_MAX)
	for r: int in R.values():
		var text := GoogleAuth.message_with_detail(r, worst)
		assert_true(PixelFont.text_width(text) <= 320 - 2 * Hud.CORNER_INSET, "„%s” mieści się na 320 px" % text)
	return true


func test_web_client_id_from_config() -> bool:
	var c := SupabaseConfig.parse(JSON.stringify({"url": URL, "publishable_key": KEY,
			"google_web_client_id": " 123-abc.apps.googleusercontent.com "}))
	assert_eq(c.google_web_client_id, "123-abc.apps.googleusercontent.com", "identyfikator klienta Web")
	var bad := SupabaseConfig.parse(JSON.stringify({"url": URL, "publishable_key": KEY,
			"google_web_client_id": "GOCSPX-sekret"}))
	assert_eq(bad.google_web_client_id, "", "sekret klienta OAuth nie przechodzi")
	return true


## Gość wiąże Google: to samo konto (ten sam zamek), nowa sesja już nie anonimowa.
func test_link_keeps_the_same_account() -> bool:
	var c := _guest()
	var done: Array[int] = []
	c.google_done.connect(func(r: int) -> void: done.append(r))
	assert_true(c.link_google("tok", "n1"), "żądanie poszło")
	assert_eq(c.sent_requests[-1]["path"], GoogleAuth.TOKEN_PATH, "grant id_token")
	assert_eq(c.sent_requests[-1]["body"]["link_identity"], true, "z powiązaniem")
	assert_eq(c.sent_requests[-1]["token"], "guest", "w imieniu gościa")
	assert_true(not c.link_google("tok", "n1"), "drugie naraz nie idzie")
	c.handle_google(C.GoogleCall.LINK, HTTPRequest.RESULT_SUCCESS, 200, _auth_body("linked", GUEST, false))
	assert_eq(done, [R.LINKED] as Array[int], "połączono")
	assert_eq(c.user_id(), GUEST, "to samo konto")
	assert_true(c.is_google_linked(), "konto z Google")
	assert_true(not SupabaseSession.load_from(PATH).is_anonymous, "zapisane na telefonie")
	_cleanup(c)
	return true


## Błędy Google nie ruszają połączenia z serwerem ani sesji gościa.
func test_link_errors_keep_the_guest_session() -> bool:
	var c := _guest()
	var done: Array[int] = []
	c.google_done.connect(func(r: int) -> void: done.append(r))
	c.link_google("tok", "n1")
	c.handle_google(C.GoogleCall.LINK, HTTPRequest.RESULT_TIMEOUT, 0, "")
	c.link_google("tok", "n1")
	c.handle_google(C.GoogleCall.LINK, HTTPRequest.RESULT_SUCCESS, 400, "{\"error_code\":\"bad_oauth_callback\"}")
	assert_eq(done, [R.NETWORK, R.FAILED] as Array[int], "brak sieci, potem odmowa")
	assert_true(c.is_online() and c.user_id() == GUEST and not c.is_google_linked(), "gość zostaje online")
	_cleanup(c)
	return true


func test_link_needs_connection() -> bool:
	var c := _guest()
	c.handle_auth(C.Call.REFRESH, HTTPRequest.RESULT_TIMEOUT, 0, "")
	assert_true(not c.link_google("tok", "n1"), "offline nie wysyła")
	_cleanup(c)
	return true


## Konto Google ma już inny zamek: klient loguje się nim, ale sesji nie przyjmuje bez zgody gracza.
func test_other_account_waits_for_the_player() -> bool:
	var c := _guest()
	var conflicts: Array[int] = [0]
	c.google_conflict.connect(func() -> void: conflicts[0] += 1)
	c.link_google("tok", "n1")
	c.handle_google(C.GoogleCall.LINK, HTTPRequest.RESULT_SUCCESS, 422, _taken())
	assert_eq(c.sent_requests[-1]["path"], GoogleAuth.TOKEN_PATH, "logowanie tym kontem")
	assert_true(not c.sent_requests[-1]["body"].has("link_identity"), "bez powiązania")
	c.handle_google(C.GoogleCall.SIGN_IN, HTTPRequest.RESULT_SUCCESS, 200, _auth_body("other", OTHER, false))
	assert_eq(conflicts[0], 1, "pytanie do gracza")
	assert_eq(c.user_id(), GUEST, "do decyzji zostaje gość")
	assert_eq(SupabaseSession.load_from(PATH).user_id, GUEST, "na telefonie też")
	# Nie: sesja Google odchodzi (wylogowanie jej tokenem), gość zostaje
	c.reject_google_account()
	assert_eq(c.sent_requests[-1]["path"], GoogleAuth.LOGOUT_PATH, "wylogowanie odrzuconej sesji")
	assert_eq(c.sent_requests[-1]["token"], "other", "jej tokenem")
	c.handle_google(C.GoogleCall.LOGOUT, HTTPRequest.RESULT_SUCCESS, 204, "")
	assert_eq(c.user_id(), GUEST, "gość zostaje")
	_cleanup(c)
	return true


## Tak: sesja konta Google zostaje na telefonie, a zamek wróci z serwera jak po reinstalacji.
func test_accepting_other_account_restores_its_castle() -> bool:
	var c := _guest()
	var switched: Array[int] = [0]
	c.google_switched.connect(func() -> void: switched[0] += 1)
	c.link_google("tok", "n1")
	c.handle_google(C.GoogleCall.LINK, HTTPRequest.RESULT_SUCCESS, 422, _taken())
	c.handle_google(C.GoogleCall.SIGN_IN, HTTPRequest.RESULT_SUCCESS, 200, _auth_body("other", OTHER, false))
	assert_true(c.accept_google_account(), "przyjęte")
	assert_eq(switched[0], 1, "sygnał do przeładowania gry")
	assert_eq(c.user_id(), OTHER, "konto Google")
	assert_eq(SupabaseSession.load_from(PATH).user_id, OTHER, "zapisane na telefonie")
	var st := CastleSync.SyncState.load_from(SYNC)
	assert_true(st.restore_pending_for(OTHER), "zamek konta Google wróci z serwera")
	assert_eq(st.revision_for(OTHER), -1, "bez rewizji z konta gościa")
	assert_true(not c.accept_google_account(), "drugi raz nie ma czego przyjąć")
	_cleanup(c)
	return true


## To samo konto Google drugi raz (np. po zmianie telefonu z tym samym kontem): bez pytania.
func test_same_account_needs_no_question() -> bool:
	var c := _guest()
	var done: Array[int] = []
	var conflicts: Array[int] = [0]
	c.google_done.connect(func(r: int) -> void: done.append(r))
	c.google_conflict.connect(func() -> void: conflicts[0] += 1)
	c.link_google("tok", "n1")
	c.handle_google(C.GoogleCall.LINK, HTTPRequest.RESULT_SUCCESS, 422, _taken())
	c.handle_google(C.GoogleCall.SIGN_IN, HTTPRequest.RESULT_SUCCESS, 200, _auth_body("again", GUEST, false))
	assert_eq(done, [R.LINKED] as Array[int], "połączono")
	assert_eq(conflicts[0], 0, "bez pytania")
	assert_true(c.is_google_linked(), "konto z Google")
	_cleanup(c)
	return true
