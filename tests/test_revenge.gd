extends TestCase
## Odwet (#41, ADR 0105): pola Odwetu w historii obron, przycisk Odwetu w Historii obron, karta napastnika
## z `find_targets`, `revenge_of` w starcie ataku, komunikaty odmów i umowa z serwerem (limit 24 h).

const UID := "00000000-0000-0000-0000-0000000041cc"
const ATTACK := "00000000-0000-0000-0000-0000000041aa"
const ENEMY := "00000000-0000-0000-0000-0000000041bb"
const SESSION_PATH := "user://test_revenge_session.json"
const SYNC_PATH := "user://test_revenge_sync.json"
const MIGRATION := "res://supabase/migrations/20261213110000_revenge.sql"
const HISTORY_FUNCTION := "res://supabase/functions/defense_history/index.ts"
const TARGETS_FUNCTION := "res://supabase/functions/find_targets/index.ts"
const START_FUNCTION := "res://supabase/functions/start_attack/index.ts"


static func _wire(v: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(v))


static func _history_row(extra: Dictionary) -> Dictionary:
	var d := {"id": ATTACK, "finished_at": "2026-11-21T08:00:00Z", "has_replay": true, "nickname": "Mszczuj",
		"army": [], "defense": null, "result": {"won": true, "percent": 40, "stars": [true, false, false]}}
	d.merge(extra, true)
	return d


static func _report(revenge_s: int) -> DefenseLog.Report:
	var r := DefenseLog.Report.new()
	r.id = ATTACK
	r.has_replay = true
	r.revenge_s = revenge_s
	r.result = BattleResult.new()
	return r


static func _card() -> Dictionary:
	return {"player_id": ENEMY, "nickname": "Mszczuj", "castle_name": "Gród", "ruler": Rulers.DEFAULT, "age": 0,
		"rating": 1000, "map_seed": 777, "footprint": [], "loot": [50, 20, 10, 0], "strength": 250}


func _client() -> SupabaseClient:
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	c.fake_transport = true
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	return c


func _cleanup(c: SupabaseClient) -> void:
	c.free()
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)


func test_history_fields() -> bool:
	var rows := DefenseLog.parse_history(_wire({"rows": [
		_history_row({"revenge_s": 0}),
		_history_row({"revenge_s": 14400, "was_revenge": true}),
		_history_row({"revenge_s": null}),
		_history_row({"revenge_s": -5}),
		_history_row({"revenge_s": DefenseLog.REVENGE_MAX_S + 1}),
		_history_row({"revenge_s": "0", "was_revenge": "true"}),
	]}))
	assert_eq(rows.size(), 6, "wszystkie wiersze")
	assert_eq(rows[0].revenge_s, 0, "Odwet teraz")
	assert_eq(rows[1].revenge_s, 14400, "Odwet za 4 h")
	assert_true(rows[1].was_revenge, "atak był Odwetem")
	assert_true(not rows[0].was_revenge, "zwykły atak")
	assert_eq(rows[2].revenge_s, -1, "null: bez Odwetu")
	assert_eq(rows[3].revenge_s, -1, "ujemny czas odpada")
	assert_eq(rows[4].revenge_s, -1, "czas ponad 24 h odpada")
	assert_eq(rows[5].revenge_s, -1, "tekst zamiast liczby odpada")
	assert_true(not rows[5].was_revenge, "tylko prawdziwe true")
	return true


func test_history_row_and_button() -> bool:
	var view := Vector2(320, 180)
	var list: Array[DefenseLog.Report] = [_report(0), _report(-1), _report(7200)]
	var row0 := ReplayPanel.row_rect(view, 0)
	var button := ReplayPanel.revenge_rect(row0)
	assert_true(button.size.x >= 12 and button.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_true(row0.encloses(button), "przycisk w wierszu")
	assert_eq(ReplayPanel.target_at(button.get_center(), view, list, 0), ReplayPanel.REVENGE, "przycisk Odwetu")
	assert_eq(ReplayPanel.target_at(row0.position + Vector2(4, 4), view, list, 0), 0, "reszta wiersza: powtórka")
	var row1 := ReplayPanel.row_rect(view, 1)
	assert_eq(ReplayPanel.target_at(ReplayPanel.revenge_rect(row1).get_center(), view, list, 0), 1,
			"bez Odwetu cały wiersz to powtórka")
	assert_eq(ReplayPanel.target_at(ReplayPanel.revenge_rect(ReplayPanel.row_rect(view, 2)).get_center(), view, list, 0),
			ReplayPanel.REVENGE + 2, "wyszarzony przycisk też łapie dotyk")
	assert_eq(ReplayPanel.revenge_wait_text(0), "", "dostępny")
	assert_eq(ReplayPanel.revenge_wait_text(7200), "za 2h", "pełne godziny")
	assert_eq(ReplayPanel.revenge_wait_text(3601), "za 2h", "w górę")
	assert_eq(ReplayPanel.revenge_wait_text(60), "za 1h", "mniej niż godzina")
	assert_true(PixelFont.text_width(ReplayPanel.REVENGE_LABEL) <= ReplayPanel.REVENGE_W - 4, "napis mieści się")
	assert_true(PixelFont.text_width(ReplayPanel.revenge_wait_text(DefenseLog.REVENGE_MAX_S)) <= ReplayPanel.REVENGE_W - 4,
			"czas mieści się")
	# pierwsza linia z dopiskiem Odwetu, tarczami i przyciskiem mieści się w wierszu
	var r := _report(0)
	r.was_revenge = true
	r.at_s = Time.get_unix_time_from_datetime_string("2026-12-30T23:59:00")
	r.result.won = true
	r.result.percent = 100
	assert_eq(ReplayPanel.row_text(r, 0), "30.12 23:59 Zdobyty 100% Odwet", "dopisek Odwetu")
	assert_true(PixelFont.text_width(ReplayPanel.row_text(r, 0)) + ReplayPanel.shields_width() + 6
			<= int(row0.size.x) - ReplayPanel.REVENGE_W, "pierwsza linia mieści się obok przycisku")
	return true


func test_history_choose() -> bool:
	var panel := ReplayPanel.new()
	var got: Array = []
	panel.revenge_requested.connect(func(id: String) -> void: got.append(["odwet", id]))
	panel.replay_requested.connect(func(id: String) -> void: got.append(["powtórka", id]))
	panel.show_reports([_report(0), _report(7200)] as Array[DefenseLog.Report], true)
	panel.choose(ReplayPanel.REVENGE)
	panel.choose(ReplayPanel.REVENGE + 1)
	panel.choose(1)
	assert_eq(got, [["odwet", ATTACK], ["powtórka", ATTACK]], "Odwet tylko dostępny, wiersz dalej daje powtórkę")
	panel.free()
	return true


func test_revenge_card() -> bool:
	assert_eq(TargetSearch.revenge_request(ATTACK), {"revenge_of": ATTACK}, "treść find_targets")
	var t := TargetSearch.parse_revenge(_wire({"targets": [_card()]}), ATTACK)
	assert_true(t != null, "karta")
	assert_eq(t.player_id, ENEMY, "napastnik")
	assert_eq(t.revenge_of, ATTACK, "cel pamięta atak")
	assert_eq(TargetPicker.castle_text(t), "Odwet: Gród", "karta z przedrostkiem")
	t.revenge_of = ""
	assert_eq(TargetPicker.castle_text(t), "Gród", "zwykła karta bez przedrostka")
	assert_true(TargetSearch.parse_revenge(_wire({"targets": []}), ATTACK) == null, "bez karty")
	assert_true(TargetSearch.parse_revenge(_wire({"targets": [_card()]}), "zły") == null, "zły id ataku")
	assert_true(TargetSearch.parse_response(_wire({"targets": [_card()]}))[0].revenge_of.is_empty(),
			"zwykły cel bez Odwetu")
	return true


func test_start_request_and_errors() -> bool:
	var d := AttackStart.request_player(ENEMY, [[0, 10]], 0, ATTACK)
	assert_eq(d.get("revenge_of"), ATTACK, "Odwet w starcie ataku")
	assert_eq(d.get("defender_id"), ENEMY, "z id napastnika")
	assert_true(not AttackStart.request_player(ENEMY, [[0, 10]]).has("revenge_of"), "zwykły start bez pola")
	for code: String in [AttackStart.REVENGE_NOT_FOUND, AttackStart.REVENGE_TAKEN, AttackStart.REVENGE_COOLDOWN]:
		var msg := AttackStart.error_message(code)
		assert_true(msg != AttackStart.error_message("nieznany"), "własny komunikat: %s" % code)
		assert_true(PixelFont.text_width(msg) <= 320 - 8, "komunikat mieści się: %s" % code)
	return true


func test_client_revenge() -> bool:
	var c := _client()
	var got: Array = []
	var found: Array = []
	c.revenge_found.connect(func(t: TargetSearch.Target, error: String) -> void: got.append([t, error]))
	c.targets_found.connect(func(list: Array[TargetSearch.Target], _ok: bool, _l: bool) -> void: found.append(list))
	assert_true(c.find_revenge(ATTACK), "prośba idzie")
	assert_eq(c.sent_requests[-1]["path"], TargetSearch.PATH, "Edge Function find_targets")
	assert_eq(c.sent_requests[-1]["body"], {"revenge_of": ATTACK}, "id ataku, nie id gracza")
	assert_true(not c.find_targets(), "trwa: zwykłe szukanie czeka")
	c.handle_targets(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"targets": [_card()]}))
	assert_eq(got.size(), 1, "karta Odwetu")
	assert_true(found.is_empty(), "nie idzie do zwykłego szukania")
	assert_eq((got[0][0] as TargetSearch.Target).revenge_of, ATTACK, "cel z id ataku")
	assert_eq(got[0][1], "", "bez błędu")
	assert_true(c.find_revenge(ATTACK), "druga prośba")
	c.handle_targets(HTTPRequest.RESULT_SUCCESS, 409, JSON.stringify({"error": AttackStart.REVENGE_COOLDOWN}))
	assert_true(got[1][0] == null and got[1][1] == AttackStart.REVENGE_COOLDOWN, "odmowa z kodem")
	assert_true(c.find_revenge(ATTACK), "trzecia prośba")
	c.handle_targets(HTTPRequest.RESULT_SUCCESS, 200, "{}")
	assert_eq(got[2][1], SupabaseClient.REJECTED_ERROR, "pusta odpowiedź: odrzucona")
	assert_true(c.find_targets(), "zwykłe szukanie po Odwecie")
	c.handle_targets(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"targets": [_card()]}))
	assert_eq(found.size(), 1, "zwykłe szukanie idzie do targets_found")
	assert_eq(got.size(), 3, "bez karty Odwetu")
	assert_true(c.start_attack(ENEMY, [[0, 10]], 0, ATTACK), "start Odwetu")
	assert_eq((c.sent_requests[-1]["body"] as Dictionary).get("revenge_of"), ATTACK, "start z id ataku")
	_cleanup(c)
	return true


## Limit 24 h i pola historii takie same w bazie, Edge Functions i kliencie.
func test_server_contract() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("REVENGE_COOLDOWN = 24 h") and sql.contains("interval '24 hours'"), "limit raz na 24 h")
	assert_eq(DefenseLog.REVENGE_MAX_S, 24 * 3600, "klient zna ten sam limit")
	for code: String in [AttackStart.REVENGE_NOT_FOUND, AttackStart.REVENGE_TAKEN, AttackStart.REVENGE_COOLDOWN]:
		assert_true(sql.contains("'%s'" % code), "baza rzuca %s" % code)
		assert_true(FileAccess.get_file_as_string(START_FUNCTION).contains(code), "start_attack zna %s" % code)
		assert_true(FileAccess.get_file_as_string(TARGETS_FUNCTION).contains(code), "find_targets zna %s" % code)
	assert_true(FileAccess.get_file_as_string(START_FUNCTION).contains("p_revenge: revengeOf"), "start przekazuje Odwet")
	var history := FileAccess.get_file_as_string(HISTORY_FUNCTION)
	assert_true(history.contains("revenge_s:") and history.contains("was_revenge:"), "historia oddaje pola Odwetu")
	assert_true(not history.contains("attacker_id"), "historia dalej bez id napastnika")
	assert_true(sql.contains("grant execute on function public.revenge_card(uuid, uuid) to service_role"),
			"karta Odwetu tylko dla service_role")
	return true
