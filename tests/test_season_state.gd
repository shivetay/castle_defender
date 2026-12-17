extends TestCase
## Liga i sezon w grze (#640): odpowiedź `season` (dane niezaufane), fazy sezonu i odliczanie od zegara serwera,
## liga w wierszu rankingu, żądania klienta i zgodność liczb gry z migracją serwera.

const MIGRATION := "res://supabase/migrations/20261218110000_season_me.sql"
const SEASONS_MIGRATION := "res://supabase/migrations/20261214100000_seasons.sql"
const UID := "00000000-0000-0000-0000-0000000006a1"
const SESSION_PATH := "user://test_season_session.json"
const SYNC_PATH := "user://test_season_sync.json"
const NOW := 1_900_000_000
const DAY := 86400


func _season(running: bool = true, starts: int = NOW - 10 * DAY, ends: int = NOW + 18 * DAY) -> Dictionary:
	return {"number": 2, "starts_at": starts, "ends_at": ends, "running": running,
		"league_min": [900, 1050, 1150, 1250, 1400], "min_attacks": 10, "activity_attacks": 3,
		"activity_days": 7, "week_wins": 5, "chest_mult": [100, 120, 140, 160, 180, 200],
		"general_league": 2, "slot_league": 3, "slot_days": 14}


func _me(rating: int = 1180, league: int = 3) -> Dictionary:
	return {"rating": rating, "league": league, "attacks": 4, "late_attacks": 3, "week": 2, "week_wins": 1}


func _parse(d: Dictionary) -> SeasonState:
	# jak po JSON: liczby przychodzą jako float
	return SeasonState.parse_response(JSON.parse_string(JSON.stringify(d)), 5000)


## Pełna odpowiedź w trwającym sezonie.
func test_parse_running() -> bool:
	var s := _parse({"now": NOW, "last_settled": 1, "season": _season(), "me": _me(),
		"prev": {"season": 1, "league": 2, "eligible": true, "attacks": 12, "demoted": true, "top_place": null},
		"perks": {"welcome": false, "league": 2, "chest_mult": 140, "free_general": true, "extra_slot_until": null}})
	assert_true(s != null, "odpowiedź przyjęta")
	assert_eq(s.now_s, NOW, "zegar serwera")
	assert_eq(s.last_settled, 1, "ostatni rozliczony")
	assert_true(s.has_season and s.running, "sezon trwa")
	assert_eq(s.number, 2, "numer")
	assert_eq(s.league_min, PackedInt32Array([900, 1050, 1150, 1250, 1400]), "progi")
	assert_eq([s.min_attacks, s.activity_attacks, s.activity_days, s.week_wins_need], [10, 3, 7, 5], "liczby sezonu")
	assert_eq(s.chest_mult, PackedInt32Array([100, 120, 140, 160, 180, 200]), "mnożniki skrzyni")
	assert_eq([s.general_league, s.slot_league, s.slot_days], [2, 3, 14], "generał i miejsce w kolejce")
	assert_true(s.has_me, "stan gracza")
	assert_eq([s.rating, s.league, s.attacks, s.late_attacks, s.week, s.week_wins], [1180, 3, 4, 3, 2, 1], "liczniki")
	assert_true(s.has_prev, "wynik poprzedniego")
	assert_eq([s.prev_season, s.prev_league, s.prev_attacks, s.prev_top_place], [1, 2, 12, 0], "poprzedni sezon")
	assert_true(s.prev_eligible and s.prev_demoted, "minimum i spadek")
	assert_true(s.has_perks and not s.welcome and s.free_general, "uprawnienia")
	assert_eq([s.perk_league, s.perk_chest_mult, s.extra_slot_until], [2, 140, 0], "liga, mnożnik, bez miejsca")
	return true


## Niezaufane dane: zła część odpowiedzi znika, liczby są przycinane, bez zegara serwera nic.
func test_parse_rejects_bad_data() -> bool:
	assert_true(SeasonState.parse_response("zły") == null, "nie słownik")
	assert_true(SeasonState.parse_response({"season": _season()}) == null, "bez zegara serwera")
	var bad := _season()
	bad["league_min"] = [900, 900, 1150, 1250, 1400]
	var s := _parse({"now": NOW, "season": bad, "me": _me()})
	assert_true(not s.has_season and not s.has_me, "progi nie rosną: brak sezonu i stanu gracza")
	bad = _season()
	bad["league_min"] = [900, 1050]
	assert_true(not _parse({"now": NOW, "season": bad}).has_season, "za mało progów")
	bad = _season()
	bad["ends_at"] = bad["starts_at"]
	assert_true(not _parse({"now": NOW, "season": bad}).has_season, "koniec nie po starcie")
	s = _parse({"now": NOW, "season": _season(false), "me": _me()})
	assert_true(not s.has_me, "stan gracza tylko w trwającym sezonie")
	s = _parse({"now": NOW, "season": _season(), "me": {"rating": 1300, "league": 9, "attacks": -5}})
	assert_eq(s.league, 4, "liga spoza zakresu: z progów")
	assert_eq(s.attacks, 0, "ujemne ataki: 0")
	s = _parse({"now": NOW, "season": _season(), "me": {"rating": "x"}})
	assert_true(not s.has_me, "Elo tekstem: brak stanu gracza")
	s = _parse({"now": NOW, "prev": {"season": 1, "league": 7}, "perks": {"league": 1}})
	assert_true(not s.has_prev, "liga poprzedniego spoza zakresu")
	assert_true(not s.has_perks, "uprawnienia bez sezonu odpadają")
	s = _parse({"now": NOW, "season": _season(), "perks": {"welcome": true, "league": 3, "free_general": true,
		"extra_slot_until": NOW}})
	assert_true(s.welcome and s.perk_league == 0 and not s.free_general and s.extra_slot_until == 0,
		"skrzynia powitalna bez nagród ligi")
	return true


## Fazy sezonu i odliczanie od zegara serwera.
func test_phases_and_countdown() -> bool:
	var s := _parse({"now": NOW, "last_settled": 0})
	assert_eq(s.phase(NOW), SeasonState.Phase.NONE, "żadnego sezonu")
	s = _parse({"now": NOW, "last_settled": 1})
	assert_eq(s.phase(NOW), SeasonState.Phase.BREAK, "przerwa bez planu")
	assert_eq(s.seconds_left(NOW), 0, "w przerwie bez odliczania")
	s = _parse({"now": NOW, "last_settled": 1, "season": _season(false, NOW + 2 * DAY, NOW + 30 * DAY)})
	assert_eq(s.phase(NOW), SeasonState.Phase.PLANNED, "zaplanowany")
	assert_eq(s.seconds_left(NOW), 2 * DAY, "do startu")
	assert_eq(s.phase(NOW + 2 * DAY + 30), SeasonState.Phase.PLANNED, "start czeka na serwer")
	s = _parse({"now": NOW, "season": _season(), "me": _me()})
	assert_eq(s.phase(NOW), SeasonState.Phase.RUNNING, "trwa")
	assert_eq(s.seconds_left(NOW), 18 * DAY, "do końca")
	var closing := s.ends_at - SeasonState.CLOSING_S
	assert_eq(s.phase(closing - 1), SeasonState.Phase.RUNNING, "sekunda przed zamykaniem")
	assert_eq(s.phase(closing), SeasonState.Phase.CLOSING, "godzina przed końcem")
	assert_eq(s.phase(s.ends_at + 60), SeasonState.Phase.CLOSING, "po końcu czeka na rozliczenie")
	assert_eq(s.seconds_left(s.ends_at + 60), 0, "odliczanie nie schodzi poniżej zera")
	# zegar: odpowiedź przyszła przy 5 s od startu telefonu
	assert_eq(s.server_now(5000), NOW, "w chwili odpowiedzi")
	assert_eq(s.server_now(65_500), NOW + 60, "po minucie na telefonie")
	assert_eq(s.server_now(1000), NOW, "zegar telefonu się nie cofa")
	return true


## Odznaka w panelu władcy i próg następnej ligi.
func test_badge_and_next_threshold() -> bool:
	var s := _parse({"now": NOW, "season": _season(), "me": _me(1180, 3)})
	assert_eq(s.badge_league(NOW), 3, "odznaka w trwającym sezonie")
	assert_eq(s.next_threshold(), 1250, "do Złotej")
	assert_eq(s.badge_league(s.ends_at - 10), 3, "odznaka też w zamykaniu")
	s = _parse({"now": NOW, "season": _season(), "me": _me(1500, 5)})
	assert_eq(s.next_threshold(), -1, "Cesarska: bez progu")
	s = _parse({"now": NOW, "season": _season(), "me": _me(850, 0)})
	assert_eq(s.next_threshold(), 900, "z Drewnianej do Kamiennej")
	s = _parse({"now": NOW, "last_settled": 1})
	assert_eq(s.badge_league(NOW), -1, "w przerwie bez odznaki")
	assert_eq(s.next_threshold(), -1, "bez stanu gracza bez progu")
	var mins := PackedInt32Array([900, 1050, 1150, 1250, 1400])
	assert_eq([SeasonState.league_for(mins, 899), SeasonState.league_for(mins, 900),
		SeasonState.league_for(mins, 1399), SeasonState.league_for(mins, 1400)], [0, 1, 4, 5], "liga z progów")
	return true


## Liga w wierszu rankingu: tylko 0..5, inaczej brak.
func test_ranking_row_league() -> bool:
	var rows := RankingBoard.parse_response({"kind": "attack", "age": 0, "rows": [
		{"place": 1, "nickname": "Ala", "castle_name": "Gród", "points": 1300, "league": 4},
		{"place": 2, "nickname": "Ola", "castle_name": "Gród", "points": 1200, "league": null},
		{"place": 3, "nickname": "Ewa", "castle_name": "Gród", "points": 1100, "league": 6},
		{"place": 4, "nickname": "Iza", "castle_name": "Gród", "points": 1000},
	]}, RankingBoard.Kind.ATTACK, 0)
	assert_eq([rows[0].league, rows[1].league, rows[2].league, rows[3].league], [4, -1, -1, -1], "ligi wierszy")
	return true


## Klient: stan idzie sam po zalogowaniu i co SeasonState.REFRESH_S, naraz jedno żądanie, bez treści; odpowiedź do
## sygnału i do `season`, błąd serwera nie kasuje ostatniego stanu.
func test_client_requests() -> bool:
	SupabaseSession.clear(SESSION_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	c.fake_transport = true
	assert_true(not c.load_season(), "bez sieci nic nie idzie")
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	var got: Array = []
	c.season_loaded.connect(func(state: SeasonState, ok: bool) -> void:
		got.append([state != null and state.has_season, ok]))
	assert_eq(SeasonState.PATH, "/functions/v1/season", "ścieżka Edge Function")
	assert_eq(SeasonState.request(), {}, "pusta treść")
	c._process(0.0)
	assert_eq(c.season_requests, 1, "po zalogowaniu stan idzie sam")
	assert_true(c.load_season(), "drugie w trakcie")
	c._process(0.0)
	assert_eq(c.season_requests, 1, "naraz jedno żądanie")
	c.handle_season(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"now": NOW, "season": _season()}))
	assert_eq(got, [[true, true]], "stan sezonu")
	assert_true(c.season != null and c.season.number == 2, "stan zostaje w kliencie")
	c._process(0.0)
	assert_eq(c.season_requests, 1, "następne pobranie dopiero za SeasonState.REFRESH_S")
	c.handle_season(HTTPRequest.RESULT_SUCCESS, 200, "{}")
	assert_eq(got.size(), 1, "odpowiedź bez żądania pominięta")
	assert_true(c.load_season(), "kolejne żądanie")
	c.handle_season(HTTPRequest.RESULT_SUCCESS, 500, "")
	assert_eq(got[1], [false, false], "błąd serwera")
	assert_true(c.load_season(), "jeszcze jedno")
	c.handle_season(HTTPRequest.RESULT_SUCCESS, 200, "{\"season\": null}")
	assert_eq(got[2], [false, false], "odpowiedź bez zegara serwera")
	assert_true(c.season != null and c.season.number == 2, "błąd nie kasuje ostatniego stanu")
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	c.free()
	return true


## Liczby gry zgodne z serwerem: godzina zamykania, 6 lig i ustawienia, które zwraca `season_me`.
func test_matches_migration() -> bool:
	var seasons := FileAccess.get_file_as_string(SEASONS_MIGRATION)
	assert_true(seasons.contains("now() >= s.ends_at - interval '1 hour'"), "zamykanie godzinę przed końcem")
	assert_eq(SeasonState.CLOSING_S, 3600, "CLOSING_S to godzina")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	for key: String in ["'league_min'", "'min_attacks'", "'activity_attacks'", "'activity_days'", "'week_wins'",
			"'chest_mult'", "'general_league'", "'slot_league'", "'slot_days'", "'late_attacks'", "'week_wins'",
			"'extra_slot_until'", "'top_place'", "'last_settled'"]:
		assert_true(sql.contains(key), "season_me zwraca %s" % key)
	assert_eq(SeasonState.LEAGUE_COUNT, TrophyNet.LEAGUE_NAMES.size(), "6 lig jak w trofeach")
	return true
