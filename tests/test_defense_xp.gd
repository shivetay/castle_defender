extends TestCase
## PD komendanta za obronę przed graczem (ADR 0163): odpowiedź serwera, dopisanie każdej obrony raz (numer wiersza
## w zapisie zamku), żądanie klienta, tekst okienka i zgodność liczb z migracją.

const G := Generals.Kind
const UID := "00000000-0000-0000-0000-0000000163cc"
const SESSION_PATH := "user://test_defense_xp_session.json"
const SYNC_PATH := "user://test_defense_xp_sync.json"
const MIGRATION := "res://supabase/migrations/20270216100000_defense_xp.sql"


static func _rows(raw: Array) -> Array[Generals.DefenseXp]:
	return DefenseLog.parse_xp(JSON.parse_string(JSON.stringify(raw)))


static func _with_chief() -> Generals:
	var gs := Generals.new()
	gs.load_data({"roster": [{"kind": G.CHIEF, "level": 2, "xp": 10}]})
	return gs


func test_parse_skips_bad_rows() -> bool:
	var rows := _rows([{"id": 5, "general": 0, "xp": 40}, {"id": 0, "general": 0, "xp": 40}, {"id": 6, "general": -1, "xp": 40},
			{"id": 7, "general": 0, "xp": 41}, {"id": 8, "general": 0, "xp": 0}, "x", {"id": 9, "general": 1, "xp": 20}])
	assert_eq(rows.size(), 2, "tylko poprawne wiersze")
	assert_eq([rows[0].id, rows[0].general, rows[0].xp], [5, 0, 40], "pierwszy")
	assert_eq(rows[1].id, 9, "drugi")
	assert_true(DefenseLog.parse_xp(null).is_empty() and DefenseLog.parse_xp({}).is_empty(), "zła odpowiedź")
	assert_eq(DefenseLog.xp_path("x", 0), "", "bez UUID nic nie idzie")
	return true


## Poziom 2 też dostaje PD (obrona przed graczem to PvP), a ta sama odpowiedź drugi raz nic nie daje.
func test_each_defense_counts_once() -> bool:
	var gs := _with_chief()
	var rows := _rows([{"id": 3, "general": G.CHIEF, "xp": 40}, {"id": 4, "general": G.HUNTSMAN, "xp": 40},
			{"id": 5, "general": G.CHIEF, "xp": 20}])
	assert_eq(gs.add_defense_xp(rows), 60, "40 + 20 dla komendanta, nieobecny generał nic")
	assert_eq(gs.get_general(G.CHIEF).xp, 70, "PD dopisane")
	assert_eq(gs.defense_xp_id, 5, "numer ostatniej obrony")
	assert_eq(gs.add_defense_xp(rows), 0, "drugi raz nic")
	gs.get_general(G.CHIEF).xp = Generals.XP_MAX - 5
	assert_eq(gs.add_defense_xp(_rows([{"id": 6, "general": G.CHIEF, "xp": 40}])), 5, "górna granica PD")
	return true


## Numer wraca z zapisu zamku (także z serwera, bo leży poza `generals`), a stary zapis zaczyna od zera.
func test_marker_survives_save() -> bool:
	var gs := _with_chief()
	gs.defense_xp_id = 12
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var d := SaveGame.to_dict(1337, grid, Economy.new(0), BuildQueue.new(), null, null, null, 0, null, 0, null, 0, null,
			null, gs)
	assert_eq(SaveGame.from_dict(d, 0).generals.defense_xp_id, 12, "numer w zapisie")
	assert_eq(int(CastleSync.castle_data(d)["defense_xp"]), 12, "numer idzie na serwer")
	d.erase("defense_xp")
	assert_eq(SaveGame.from_dict(d, 0).generals.defense_xp_id, 0, "stary zapis")
	return true


func test_client_loads_defense_xp() -> bool:
	SupabaseSession.clear(SESSION_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	c.fake_transport = true
	assert_true(not c.load_defense_xp(0), "bez sieci nic nie idzie")
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	var got: Array = []
	c.defense_xp_loaded.connect(func(rows: Array[Generals.DefenseXp], ok: bool) -> void: got.append([rows.size(), ok]))
	assert_true(c.load_defense_xp(7), "żądanie idzie")
	assert_true(not c.load_defense_xp(7), "drugie czeka na odpowiedź")
	var path := str(c.sent_requests[-1]["path"])
	assert_true(path.contains("player_id=eq." + UID) and path.contains("id=gt.7"), "własne obrony po numerze")
	c.handle_defense_xp(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify([{"id": 8, "general": 0, "xp": 40}]))
	c.handle_defense_xp(HTTPRequest.RESULT_SUCCESS, 404, "{}")
	assert_eq(got, [[1, true], [0, false]], "odpowiedź i serwer bez tabeli")
	c.free()
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	return true


## Najdłuższy tekst okienka z dopiskiem mieści się w jego liniach, po polsku i w pasku komunikatu.
func test_texts_fit() -> bool:
	var fresh: Array[DefenseLog.Report] = []
	for i in DefenseLog.REPORTS_LIMIT:
		var r := DefenseLog.Report.new()
		r.result = BattleResult.new()
		r.result.won = i % 2 == 0
		fresh.append(r)
	var note: String = load("res://scripts/main.gd").xp_note(Generals.XP_MAX)
	var lines := PixelFont.wrap(DefenseNotice.text(fresh) + note, int(DefenseNotice.SIZE.x) - 2 * PixelUi.PANEL_PAD)
	assert_true(lines.size() <= DefenseNotice.MAX_LINES, "okienko: %d linii" % lines.size())
	assert_true(PixelFont.text_width(DefenseNotice.XP_MESSAGE + note) <= Hud.MESSAGE_MAX_WIDTH, "pasek komunikatu")
	return true


func test_migration_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("XP_BATTLE = %d, XP_WIN = %d" % [Generals.XP_BATTLE, Generals.XP_WIN])
			and sql.contains("then %d else %d + %d end" % [Generals.XP_BATTLE, Generals.XP_BATTLE, Generals.XP_WIN]),
			"PD jak za każdą bitwę")
	assert_true(sql.contains("between 1 and %d" % (Generals.XP_BATTLE + Generals.XP_WIN)), "granica PD za obronę")
	assert_true(sql.contains("enable row level security") and sql.contains("(select auth.uid()) = player_id"),
			"gracz czyta tylko swoje")
	return true
