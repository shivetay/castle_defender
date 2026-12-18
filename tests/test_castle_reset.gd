extends TestCase
## „Zacznij od nowa” na koncie z zamkiem na serwerze (#560, ADR 0050): najpierw reset na serwerze (Edge Function
## `castle_reset`), a zapis znika dopiero po zgodzie. Po resecie świeży zamek idzie przez INSERT, bez `force_push`
## i bez przywracania starego zamku; odmowa zostawia synchronizację jak była. Okno potwierdzenia czeka na serwer.

const SESSION_PATH := "user://test_castle_reset_session.json"
const SYNC_PATH := "user://test_castle_reset_state.json"
const UID := "00000000-0000-0000-0000-00000000056a"
const SEED := 4242
const T := SettingsPanel.Target
const S := SettingsPanel.Screen
const CONFIG := {"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123"}


func _identity() -> PlayerProfile.Identity:
	var id := PlayerProfile.Identity.new()
	id.player_name = "Mieszko"
	id.castle_name = "Gniezno"
	return id


## Rozbudowany zamek na serwerze z rewizją `revision`, jak w odpowiedzi GET.
func _row(revision: int) -> Dictionary:
	var save := SaveGame.to_dict(SEED, BuildGrid.new(TerrainMap.generate(SEED)), Economy.new(0), BuildQueue.new())
	return {"map_seed": SEED, "save_version": SaveGame.FORMAT_VERSION, "revision": revision,
			"data": CastleSync.castle_data(save, _identity())}


## Klient z sesją konta UID w ONLINE, bez sieci. `keep_sync`: stan synchronizacji z pliku (następny start gry).
func _client(revision: int = -1, fresh: bool = false, keep_sync: bool = false) -> SupabaseClient:
	SupabaseSession.clear(SESSION_PATH)
	if not keep_sync:
		SaveGame.delete(SYNC_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify(CONFIG)), SESSION_PATH, SYNC_PATH)
	c.sync_state = CastleSync.SyncState.load_from(SYNC_PATH)
	c.fake_transport = true
	c.local_fresh = fresh
	if revision >= 0:
		c.sync_state.player_id = UID
		c.sync_state.revision = revision
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	return c


func _done(c: SupabaseClient) -> void:
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	c.free()


func _sync(c: SupabaseClient, n: int = 1) -> void:
	c.sync_castle(SEED, SaveGame.FORMAT_VERSION, {"n": n}, "Mieszko", true)


## Odpowiedź serwera na ostatnie żądanie zamku.
func _reply(c: SupabaseClient, code: int, body: Variant) -> void:
	var last: Dictionary = c.sent_requests[c.sent_requests.size() - 1]
	c.handle_castle_rest(int(last["call"]), HTTPRequest.RESULT_SUCCESS, code, JSON.stringify(body))


func _last_call(c: SupabaseClient) -> int:
	return int(c.sent_requests[c.sent_requests.size() - 1]["call"]) if not c.sent_requests.is_empty() else -1


## Reset idzie do `castle_reset` z pustą treścią, a do odpowiedzi zamek nie idzie na serwer.
func test_reset_holds_castle_sync_until_answer() -> bool:
	var c := _client(7)
	assert_true(c.needs_server_reset(), "konto z sesją: reset na serwerze")
	assert_true(c.reset_castle(), "reset wysłany")
	assert_eq(c.reset_requests.size(), 1, "jedno żądanie resetu")
	assert_eq(c.reset_requests[0]["path"], "/functions/v1/castle_reset", "Edge Function castle_reset")
	assert_eq(c.reset_requests[0]["body"], {}, "id gracza tylko z tokenu")
	assert_true(c.is_reset_pending(), "czeka na serwer")
	assert_true(not c.reset_castle(), "drugi reset w trakcie pierwszego nie idzie")
	_sync(c)
	assert_eq(c.sent_requests.size(), 0, "zapis zamku czeka na odpowiedź resetu")
	_done(c)
	return true


## Regresja #560: po resecie nowy zamek zakłada się przez INSERT, a nie nadpisuje (PUSH) ani nie przywraca (PULL).
func test_reset_ok_next_start_inserts_fresh_castle() -> bool:
	var c := _client(7)
	var errors: Array[String] = []
	c.castle_reset_done.connect(func(e: String) -> void: errors.append(e))
	c.reset_castle()
	c.handle_reset(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"reset_at": "2026-12-01T16:00:00Z"}))
	assert_eq(errors, ["" as String] as Array[String], "sukces bez kodu błędu")
	var state := CastleSync.SyncState.load_from(SYNC_PATH)
	assert_eq(state.revision_for(UID), -1, "rewizja starego zamku zapomniana")
	assert_true(not state.force_push, "bez nadpisywania zamku na serwerze")
	assert_true(not state.restore_pending, "bez przywracania")
	_sync(c)
	assert_eq(c.sent_requests.size(), 0, "do przeładowania sceny stary zamek nie idzie na serwer")
	SupabaseSession.clear(SESSION_PATH)
	c.restart_done()  # gra usunęła zapis (#1212)
	c.free()
	# po przeładowaniu sceny: zapisu nie ma, serwer nie ma zamku
	var next := _client(-1, true, true)
	var restored: Array = []
	next.castle_restored.connect(func(save: Dictionary, _p: Dictionary) -> void: restored.append(save))
	_sync(next)
	assert_eq(_last_call(next), SupabaseClient.CastleCall.GET, "najpierw odczyt zamku")
	_reply(next, 200, [])
	assert_eq(_last_call(next), SupabaseClient.CastleCall.SEASON, "potem sezon zamku (#813)")
	_reply(next, 200, [{"castle_season": null, "season_seed": null}])
	assert_eq(_last_call(next), SupabaseClient.CastleCall.INSERT, "świeży zamek przez INSERT")
	var body: Dictionary = next.sent_requests[next.sent_requests.size() - 1]["body"]
	assert_eq(int(body["map_seed"]), SEED, "ten sam seed terenu")
	assert_eq(restored.size(), 0, "stary zamek nie wraca")
	_done(next)
	return true


## Odmowa serwera: kod błędu dla okna, a synchronizacja wraca do stanu sprzed resetu.
func test_reset_refused_keeps_sync() -> bool:
	var c := _client(7)
	var errors: Array[String] = []
	c.castle_reset_done.connect(func(e: String) -> void: errors.append(e))
	c.reset_castle()
	c.handle_reset(HTTPRequest.RESULT_SUCCESS, 409, JSON.stringify({"error": "attack_in_progress"}))
	assert_eq(errors, ["attack_in_progress"] as Array[String], "kod odmowy z serwera")
	assert_eq(c.sync_state.revision_for(UID), 7, "rewizja zostaje")
	assert_true(not c.is_reset_pending(), "reset skończony")
	_sync(c)
	assert_eq(_last_call(c), SupabaseClient.CastleCall.GET, "zapis zamku znowu działa")
	c.reset_castle()
	c.handle_reset(HTTPRequest.RESULT_SUCCESS, 429, JSON.stringify({"error": "reset_rate_limited"}))
	assert_eq(errors[1], "reset_rate_limited", "limit 10 minut")
	_done(c)
	return true


## Bez sieci, w trakcie zapisu zamku albo bez konta reset nie rusza; bez konta „od nowa” jest lokalne.
func test_reset_needs_network_and_idle_sync() -> bool:
	var c := _client(7)
	_sync(c)
	assert_eq(_last_call(c), SupabaseClient.CastleCall.GET, "zapis zamku w drodze")
	assert_true(not c.reset_castle(), "nie w trakcie zapisu: stary zamek mógłby wrócić po resecie")
	c.handle_reset(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	_done(c)
	var offline := _client(7)
	offline.state = SupabaseClient.State.OFFLINE
	assert_true(offline.needs_server_reset(), "konto jest, więc reset tylko z siecią")
	assert_true(not offline.reset_castle(), "bez sieci nie rusza")
	_done(offline)
	var none := SupabaseClient.new()
	assert_true(not none.needs_server_reset(), "serwer wyłączony: reset lokalny")
	none.free()
	return true


## Brak sieci w trakcie resetu to `network`; okno mówi wtedy o sieci.
func test_reset_network_error() -> bool:
	var c := _client(7)
	var errors: Array[String] = []
	c.castle_reset_done.connect(func(e: String) -> void: errors.append(e))
	c.reset_castle()
	c.handle_reset(HTTPRequest.RESULT_TIMEOUT, 0, "")
	assert_eq(errors, [SupabaseClient.NETWORK_ERROR] as Array[String], "błąd sieci")
	assert_eq(SettingsPanel.reset_message(errors[0]), SettingsPanel.RESET_OFFLINE, "komunikat o sieci")
	_done(c)
	return true


## Regresja #987: reset przeszedł na serwerze, ale odpowiedź nie doszła. Telefon zostaje ze starym zapisem; gdy
## serwer nie ma już zamku, a `players.castle_reset_at` jest ustawione, gra kończy reset zamiast zakładać stary zamek.
func test_lost_reset_answer_starts_over() -> bool:
	var c := _client(7)
	var errors: Array[String] = []
	c.castle_reset_done.connect(func(e: String) -> void: errors.append(e))
	c.reset_castle()
	c.handle_reset(HTTPRequest.RESULT_TIMEOUT, 0, "")
	assert_eq(errors, [SupabaseClient.NETWORK_ERROR] as Array[String], "telefon nie wie o resecie")
	_sync(c)
	assert_eq(_last_call(c), SupabaseClient.CastleCall.GET, "odczyt zamku")
	_reply(c, 200, [])
	assert_eq(_last_call(c), SupabaseClient.CastleCall.SEASON, "serwer bez zamku: wiersz gracza")
	_reply(c, 200, [{"castle_season": null, "season_seed": null, "castle_reset_at": "2026-12-10T14:01:11Z"}])
	assert_eq(errors, [SupabaseClient.NETWORK_ERROR, ""] as Array[String], "reset zgłoszony jako udany")
	assert_eq(_last_call(c), SupabaseClient.CastleCall.SEASON, "stary zamek nie idzie przez INSERT")
	assert_eq(CastleSync.SyncState.load_from(SYNC_PATH).revision_for(UID), -1, "rewizja starego zamku zapomniana")
	_sync(c, 2)
	assert_eq(_last_call(c), SupabaseClient.CastleCall.SEASON, "do przeładowania sceny nic nie idzie")
	_done(c)
	return true


## Zamek zniknął z serwera bez resetu (`castle_reset_at` puste): zostaje dotychczasowy INSERT.
func test_missing_castle_without_reset_inserts() -> bool:
	var c := _client(7)
	var errors: Array[String] = []
	c.castle_reset_done.connect(func(e: String) -> void: errors.append(e))
	_sync(c)
	_reply(c, 200, [])
	assert_eq(_last_call(c), SupabaseClient.CastleCall.SEASON, "wiersz gracza")
	_reply(c, 200, [{"castle_season": null, "season_seed": null, "castle_reset_at": null}])
	assert_eq(_last_call(c), SupabaseClient.CastleCall.INSERT, "zamek z telefonu przez INSERT")
	assert_eq(errors.size(), 0, "bez zgłoszenia resetu")
	_done(c)
	return true


## Okno potwierdzenia: ostrzeżenie o stracie, czekanie na serwer bez drugiego wysłania i bez zamykania,
## komunikat po odmowie.
func test_confirm_waits_for_server() -> bool:
	var m := SettingsPanel.new()
	var asked: Array[int] = [0]
	m.new_game_requested.connect(func() -> void: asked[0] += 1)
	m.open()
	m.activate(T.NEW_GAME)
	assert_eq(m.hint, SettingsPanel.RESET_WARNING, "ostrzeżenie, że złoto przepada")
	m.activate(T.CONFIRM_YES)
	assert_eq(asked[0], 1, "Tak wysyła reset")
	m.show_reset_wait()
	m.activate(T.CONFIRM_YES)
	assert_eq(asked[0], 1, "drugie Tak w trakcie nic nie wysyła")
	m.activate(T.CONFIRM_NO)
	assert_eq(m.screen, S.CONFIRM, "okno czeka na odpowiedź serwera")
	m.close()
	assert_true(m.visible, "nie zamyka się w trakcie resetu")
	m.show_reset_error(SettingsPanel.reset_message("attack_in_progress"))
	assert_eq(m.hint, SettingsPanel.RESET_ATTACK, "komunikat o ataku")
	assert_true(not m.reset_busy, "po odmowie można spróbować znowu")
	m.activate(T.CONFIRM_NO)
	assert_eq(m.screen, S.SETTINGS, "Nie wraca do ustawień")
	m.free()
	return true


func test_reset_messages_fit() -> bool:
	assert_eq(SettingsPanel.reset_message("reset_rate_limited"), SettingsPanel.RESET_LIMIT, "limit")
	assert_eq(SettingsPanel.reset_message("update_required"), SettingsPanel.RESET_UPDATE, "stara wersja")
	assert_eq(SettingsPanel.reset_message("rejected"), SettingsPanel.RESET_FAILED, "inna odmowa")
	for t: String in [SettingsPanel.RESET_WARNING, SettingsPanel.RESET_WAIT, SettingsPanel.RESET_OFFLINE,
			SettingsPanel.RESET_BUSY, SettingsPanel.RESET_ATTACK, SettingsPanel.RESET_LIMIT, SettingsPanel.RESET_UPDATE,
			SettingsPanel.RESET_FAILED]:
		assert_true(PixelFont.text_width(t) <= 320 - 2 * Hud.CORNER_INSET, "„%s” mieści się na 320 px" % t)
	return true
