extends TestCase
## Synchronizacja zamku i obrony z serwerem (#23, seed terenu z #166): treści żądań, decyzja po
## odczycie wiersza, stan rewizji i przebieg w kliencie (bez sieci, z `fake_transport`).

const SESSION_PATH := "user://test_castle_sync_session.json"
const SYNC_PATH := "user://test_castle_sync_state.json"
const UID := "00000000-0000-0000-0000-00000000000a"
const OTHER := "00000000-0000-0000-0000-00000000000b"
const SEED := 1337


func _identity() -> PlayerProfile.Identity:
	var id := PlayerProfile.Identity.new()
	id.player_name = "Mieszko"
	id.castle_name = "Gniezno"
	return id


## Wiersz zamku z serwera jak w odpowiedzi GET.
func _row(revision: int, save_version: int = SaveGame.FORMAT_VERSION, with_profile: bool = true) -> Dictionary:
	var save := SaveGame.to_dict(4242, BuildGrid.new(TerrainMap.generate(4242)), Economy.new(0), BuildQueue.new())
	var data := CastleSync.castle_data(save, _identity() if with_profile else null)
	return {"map_seed": 4242, "save_version": save_version, "revision": revision, "data": data}


## Klient w ONLINE z sesją konta UID, bez sieci; `revision` -1 = telefon jeszcze nie synchronizował.
func _client(revision: int = -1, fresh: bool = false) -> SupabaseClient:
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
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


## Odpowiedź serwera na ostatnie żądanie.
func _reply(c: SupabaseClient, code: int, body: Variant) -> void:
	var last: Dictionary = c.sent_requests[c.sent_requests.size() - 1]
	c.handle_castle_rest(int(last["call"]), HTTPRequest.RESULT_SUCCESS, code,
			JSON.stringify(body) if body != null else "")


func _last(c: SupabaseClient) -> Dictionary:
	return c.sent_requests[c.sent_requests.size() - 1] if not c.sent_requests.is_empty() else {}


## Serwer nie ma zamku (pusta odpowiedź GET), a sezon zamku z `players` nie jest zerowaniem przez sezon (#813).
func _reply_no_castle(c: SupabaseClient, season: Variant = null) -> void:
	_reply(c, 200, [])
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.SEASON, "najpierw sezon zamku")
	_reply(c, 200, [{"castle_season": season, "season_seed": null}])


func _sync(c: SupabaseClient, n: int = 1, can_push: bool = true) -> void:
	c.sync_castle(SEED, SaveGame.FORMAT_VERSION, {"n": n}, "Mieszko" if can_push else "",
			can_push)


func test_insert_includes_map_seed_update_does_not() -> bool:
	var data := {"grid": {"a": 1}}
	var insert := CastleSync.insert_body(UID, SEED, 9, data)
	assert_eq(insert["map_seed"], SEED, "INSERT niesie seed terenu")
	assert_eq(insert["player_id"], UID, "właściciel")
	assert_eq(insert["save_version"], 9, "wersja zapisu")
	assert_eq(insert["data"], data, "stan zamku")
	var update := CastleSync.update_body(9, data)
	assert_true(not update.has("map_seed"), "UPDATE nie zmienia seeda")
	assert_true(not update.has("player_id"), "UPDATE nie zmienia właściciela")
	assert_true(not update.has("revision"), "revision ustala serwer")
	assert_eq(update["data"], data, "dane w UPDATE")
	return true


func test_paths_and_parsing() -> bool:
	assert_true(CastleSync.is_valid_map_seed(1), "min")
	assert_true(CastleSync.is_valid_map_seed(WorldSeed.MAX_SEED), "max")
	assert_true(not CastleSync.is_valid_map_seed(0), "0 niedozwolone w castles")
	assert_true(not CastleSync.is_valid_map_seed(WorldSeed.MAX_SEED + 1), "powyżej 31 bitów")
	assert_eq(CastleSync.map_seed_from_rows([{"map_seed": 4242}]), 4242, "odczyt z GET")
	assert_eq(CastleSync.map_seed_from_rows([]), 0, "brak wiersza")
	assert_eq(CastleSync.own_path("abc"), "/rest/v1/castles?player_id=eq.abc", "filtr własnego")
	assert_eq(CastleSync.push_path("abc", 7),
			"/rest/v1/castles?player_id=eq.abc&revision=eq.7&select=revision,loot_applied,goods_applied,army_applied,doctrine_paid,doctrine_changed_at,siege_unpaid,siege_upkeep_charged,supply_applied,supply_left_ms",
			"zapis tylko od znanej rewizji, z łupem scalonym przez serwer (#274)")
	assert_eq(CastleSync.revision_from_rows([{"revision": 8}]), 8, "nowa rewizja")
	assert_eq(CastleSync.revision_from_rows([]), -1, "pusta odpowiedź = konflikt")
	assert_eq(CastleSync.revision_from_rows(null), -1, "zła odpowiedź")
	return true


func test_castle_data_round_trip_with_profile() -> bool:
	var save := SaveGame.to_dict(SEED, BuildGrid.new(TerrainMap.generate(SEED)), Economy.new(0), BuildQueue.new(),
			null, null, null, 2)
	var remote := CastleSync.castle_data(save, _identity())
	assert_true(not remote.has("world_seed"), "seed stoi w kolumnie map_seed")
	assert_true(not remote.has("version"), "wersja stoi w kolumnie save_version")
	assert_true(not remote.has("seal"), "Sprawdź zostaje na telefonie")
	assert_true(remote.has("scout"), "zwiad (#28) idzie na serwer i wraca po reinstalacji")
	assert_eq((remote["profile"] as Dictionary)["castle_name"], "Gniezno", "tożsamość z onboardingu")
	assert_true(save.has("world_seed") and save.has("version"), "lokalny zapis bez zmian")
	var row := {"map_seed": SEED, "save_version": SaveGame.FORMAT_VERSION, "revision": 3, "data": remote}
	var back := CastleSync.save_from_row(row)
	assert_eq(int(back["world_seed"]), SEED, "seed wraca do zapisu")
	assert_eq(int(back["version"]), SaveGame.FORMAT_VERSION, "wersja wraca do zapisu")
	assert_true(not back.has("profile"), "tożsamość nie trafia do zapisu zamku")
	var state := SaveGame.from_dict(back, 0)
	assert_true(state != null, "zamek z serwera się wczytuje")
	assert_eq(state.pve_cleared, 2, "postęp wraca")
	assert_eq(CastleSync.identity_from_row(row).player_name, "Mieszko", "imię wraca")
	assert_true(CastleSync.identity_from_row({"data": {}}) == null, "bez tożsamości")
	assert_true(CastleSync.save_from_row({"map_seed": 0, "save_version": 9, "data": {}}).is_empty(), "zły seed")
	assert_true(CastleSync.save_from_row({"map_seed": 5, "save_version": 99, "data": {}}).is_empty(),
			"format z nowszej gry")
	assert_true(CastleSync.save_from_row({"map_seed": 5, "save_version": 9, "data": []}).is_empty(), "dane nie są obiektem")
	return true


func test_decide() -> bool:
	var A := CastleSync.Action
	var row := _row(5)
	assert_eq(CastleSync.decide(SEED, -1, false, false, true, {}), A.INSERT, "brak zamku: założenie")
	assert_eq(CastleSync.decide(SEED, -1, false, false, false, {}), A.NOP, "bez tożsamości nie zakładamy")
	assert_eq(CastleSync.decide(0, -1, false, false, true, {}), A.NOP, "bez seeda nic")
	assert_eq(CastleSync.decide(SEED, -1, true, false, false, row), A.PULL, "reinstalacja: zamek wraca")
	assert_eq(CastleSync.decide(SEED, 5, true, false, true, row), A.PULL, "utracony zapis: zamek wraca")
	assert_eq(CastleSync.decide(SEED, -1, false, false, true, row), A.PUSH, "gra sprzed #23 zostaje")
	assert_eq(CastleSync.decide(SEED, 5, false, false, true, row), A.PUSH, "zgodna rewizja: zapis")
	assert_eq(CastleSync.decide(SEED, 3, false, false, true, row), A.PULL, "serwer nowszy: wygrywa")
	assert_eq(CastleSync.decide(SEED, 3, true, true, true, row), A.PUSH, "Zacznij od nowa nadpisuje")
	assert_eq(CastleSync.decide(SEED, 3, true, true, false, row), A.NOP, "nowa gra bez tożsamości czeka")
	assert_eq(CastleSync.decide(SEED, 5, false, false, true, _row(5, SaveGame.FORMAT_VERSION + 1)), A.NOP,
			"zamek z nowszej gry nietknięty")
	assert_eq(CastleSync.decide(SEED, 3, false, false, true, {"map_seed": 4242, "save_version": 9, "revision": 5,
			"data": "zepsute"}), A.PUSH, "nieczytelny zamek na serwerze nadpisuje telefon")
	# ten sam wiersz i stan zawsze dają tę samą decyzję
	assert_eq(CastleSync.decide(SEED, 3, false, false, true, row), CastleSync.decide(SEED, 3, false, false, true, row),
			"deterministycznie")
	return true


func test_sync_state_round_trip() -> bool:
	SaveGame.delete(SYNC_PATH)
	var s := CastleSync.SyncState.load_from(SYNC_PATH)
	assert_eq(s.revision_for(UID), -1, "bez pliku: brak rewizji")
	s.player_id = UID
	s.revision = 12
	s.force_push = true
	s.nickname = "Mieszko"
	assert_eq(s.save(SYNC_PATH), OK, "zapis")
	var back := CastleSync.SyncState.load_from(SYNC_PATH)
	assert_eq(back.revision_for(UID), 12, "rewizja wraca")
	assert_eq(back.revision_for(OTHER), -1, "rewizja innego konta się nie liczy")
	assert_true(back.force_push, "nowa gra czeka na zapis")
	assert_eq(back.nickname, "Mieszko", "ostatni nick")
	SaveGame.delete(SYNC_PATH)
	return true


## Reinstalacja na tym samym koncie: telefon bez zapisu dostaje zamek z serwera i nic nie wysyła.
func test_fresh_install_restores_castle() -> bool:
	var c := _client(-1, true)
	var got: Array = []
	c.castle_restored.connect(func(save: Dictionary, profile: Dictionary) -> void: got.append([save, profile]))
	_sync(c, 1, false)
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.GET, "najpierw odczyt zamku, także bez tożsamości")
	_reply(c, 200, [_row(5)])
	assert_eq(got.size(), 1, "zamek wraca")
	assert_eq(int((got[0][0] as Dictionary)["world_seed"]), 4242, "z seedem terenu z serwera")
	assert_eq((got[0][1] as Dictionary)["player_name"], "Mieszko", "z tożsamością")
	var pending := CastleSync.SyncState.load_from(SYNC_PATH)
	assert_eq(pending.revision_for(UID), -1, "rewizja dopiero po zapisie zamku na telefonie")
	assert_true(pending.restore_pending_for(UID), "przywracanie w toku")
	c.confirm_restore()
	var done := CastleSync.SyncState.load_from(SYNC_PATH)
	assert_eq(done.revision_for(UID), 5, "telefon zna rewizję")
	assert_true(not done.restore_pending_for(UID), "przywracanie skończone")
	var sent := c.sent_requests.size()
	_sync(c, 2)
	c.flush()
	assert_eq(c.sent_requests.size(), sent, "do przeładowania sceny nic nie idzie na serwer")
	_done(c)
	return true


## Nieudany zapis zamku z serwera na telefonie: przy następnym starcie (już z zapisem lokalnym i starą
## rewizją) zamek znowu wraca, a stary zamek z telefonu nie nadpisuje serwera.
func test_failed_restore_does_not_push_over_server() -> bool:
	var c := _client(3, true)
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	c.restore_failed()
	var sent := c.sent_requests.size()
	_sync(c, 2)
	c.flush()
	assert_eq(c.sent_requests.size(), sent, "do końca sesji nic nie idzie")
	assert_eq(CastleSync.SyncState.load_from(SYNC_PATH).revision_for(UID), 3, "rewizja serwera nieutrwalona")
	SupabaseSession.clear(SESSION_PATH)
	c.free()
	# następny start: zapis lokalny jest (local_fresh false), sync.json zostaje
	var next := SupabaseClient.new()
	next.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	next.sync_state = CastleSync.SyncState.load_from(SYNC_PATH)
	next.fake_transport = true
	next.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	var got: Array = []
	next.castle_restored.connect(func(save: Dictionary, _p: Dictionary) -> void: got.append(save))
	_sync(next, 3)
	_reply(next, 200, [_row(3)])
	assert_eq(got.size(), 1, "zamek znowu wraca, mimo zgodnej rewizji")
	assert_eq(int(_last(next)["call"]), SupabaseClient.CastleCall.GET, "bez zapisu na serwer")
	_done(next)
	return true


## Błąd nicku po udanym zapisie zamku: po przerwie idzie sam nick (bez nowej rewizji zamku).
func test_nickname_failure_retries_nickname() -> bool:
	var c := _client(5)
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	_reply(c, 200, [{"revision": 6}])
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.NICKNAME, "nick po zamku")
	c.handle_castle_rest(SupabaseClient.CastleCall.NICKNAME, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_true(c._nickname_dirty, "nick czeka na ponowienie")
	assert_true(not c._castle_dirty, "zamek już na serwerze")
	var sent := c.sent_requests.size()
	c._process(float(SupabaseClient.retry_delay(1)) + 0.1)
	assert_eq(c.sent_requests.size(), sent, "błąd nicku nie skraca przerwy między zapisami zamku")
	c._process(SupabaseClient.PUSH_INTERVAL_S)
	assert_eq(c.sent_requests.size(), sent + 1, "jedno żądanie")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.NICKNAME, "ponowiony sam nick")
	_reply(c, 204, null)
	assert_true(not c._nickname_dirty, "nick doszedł")
	assert_eq(c.sync_state.nickname, "Mieszko", "nick zapamiętany")
	assert_eq(c._castle_call, SupabaseClient.CastleCall.NONE, "koniec")
	_done(c)
	return true


## Zwykły zapis: PATCH od znanej rewizji, potem nick. Układ obrony zapisuje serwer razem z zamkiem (ADR 0051).
func test_push_chain_with_revision() -> bool:
	var c := _client(5)
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	var push := _last(c)
	assert_eq(int(push["call"]), SupabaseClient.CastleCall.PUSH, "zgodna rewizja: zapis")
	assert_true((push["path"] as String).contains("revision=eq.5"), "z kontrolą rewizji")
	assert_eq(int(push["method"]), HTTPClient.METHOD_PATCH, "PATCH")
	assert_true(not (push["body"] as Dictionary).has("map_seed"), "seed się nie zmienia")
	_reply(c, 200, [{"revision": 6}])
	assert_eq(c.sync_state.revision, 6, "nowa rewizja")
	assert_eq(CastleSync.SyncState.load_from(SYNC_PATH).revision_for(UID), 6, "rewizja na telefonie")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.NICKNAME, "nick do players")
	assert_eq((_last(c)["body"] as Dictionary), {"nickname": "Mieszko"}, "tylko nick")
	_reply(c, 204, null)
	assert_eq(c.sync_state.nickname, "Mieszko", "nick zapamiętany")
	assert_eq(c._castle_call, SupabaseClient.CastleCall.NONE, "koniec")
	_done(c)
	return true


## Zapis najwyżej co PUSH_INTERVAL_S; flush (wyjście z gry) wysyła od razu i bez ponownego odczytu.
func test_push_is_throttled() -> bool:
	var c := _client(5)
	c.sync_state.nickname = "Mieszko"
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	_reply(c, 200, [{"revision": 6}])
	var sent := c.sent_requests.size()
	_sync(c, 2)
	_sync(c, 3)
	assert_eq(c.sent_requests.size(), sent, "w przerwie nic nie idzie")
	c._process(SupabaseClient.PUSH_INTERVAL_S + 0.1)
	assert_eq(c.sent_requests.size(), sent + 1, "po przerwie jeden zapis")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "bez ponownego odczytu")
	assert_true((_last(c)["path"] as String).contains("revision=eq.6"), "od nowej rewizji")
	assert_eq(((_last(c)["body"] as Dictionary)["data"] as Dictionary)["n"], 3, "najnowszy stan")
	_reply(c, 200, [{"revision": 7}])
	_sync(c, 4)
	c.flush()
	assert_eq(((_last(c)["body"] as Dictionary)["data"] as Dictionary)["n"], 4, "flush wysyła od razu")
	_done(c)
	return true


## Konflikt: ktoś zapisał zamek w międzyczasie, więc klient czyta go od nowa, a nowszy serwer wygrywa.
func test_conflict_rereads_and_server_wins() -> bool:
	var c := _client(5)
	var got: Array = []
	c.castle_restored.connect(func(save: Dictionary, _p: Dictionary) -> void: got.append(save))
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	_reply(c, 200, [])
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.GET, "konflikt: ponowny odczyt")
	_reply(c, 200, [_row(8)])
	assert_eq(got.size(), 1, "nowszy zamek z serwera wraca na telefon")
	assert_eq(c.sync_state.revision, 5, "rewizja czeka na zapis zamku na telefonie")
	c.confirm_restore()
	assert_eq(c.sync_state.revision, 8, "od jego rewizji")
	_done(c)
	return true


## Łup PvP scalony przez serwer przy zapisie (#274) idzie do gry sygnałem; same zera nie.
func test_push_reports_loot_applied() -> bool:
	var c := _client(5)
	c.sync_state.nickname = "Mieszko"
	var got: Array = []
	c.loot_applied.connect(func(delta: Array[int]) -> void: got.append(delta))
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	_reply(c, 200, [{"revision": 6, "loot_applied": [0, 0, 0, 0]}])
	assert_eq(got.size(), 0, "bez łupu bez sygnału")
	_sync(c, 2)
	c.flush()
	_reply(c, 200, [{"revision": 7, "loot_applied": [-50, 0, -10, -5]}])
	assert_eq(got.size(), 1, "strata po najeździe")
	assert_eq(got[0], [-50, 0, -10, -5] as Array[int], "zmiana z serwera")
	assert_eq(c.sync_state.revision, 7, "rewizja zapisana")
	_done(c)
	return true


## Opłata machin (#1327): prośba idzie z jednym zapisem zamku, wynik przychodzi przed końcem prośby, a zwykły zapis
## jej nie niesie.
func test_siege_pay_goes_with_one_push() -> bool:
	var c := _client(5)
	c.sync_state.nickname = "Mieszko"
	var log: Array = []
	c.siege_synced.connect(func(unpaid: Dictionary, charged: int) -> void: log.append([unpaid, charged]))
	c.siege_pay_done.connect(func(sent: bool) -> void: log.append(sent))
	assert_true(not c.pay_siege(), "bez zamku na serwerze nie ma prośby")
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	assert_true(not (_last(c)["body"] as Dictionary).has("siege_pay"), "zwykły zapis bez prośby")
	assert_true(c.pay_siege(), "prośba przyjęta")
	assert_true(not c.pay_siege(), "druga w trakcie nie")
	_sync(c, 2)
	c.flush()
	_reply(c, 200, [{"revision": 6, "siege_unpaid": {"26": 1}, "siege_upkeep_charged": 0}])
	assert_eq(log, [[{26: 1}, 0]], "zapis sprzed prośby jej nie kończy")
	assert_eq((_last(c)["body"] as Dictionary).get("siege_pay"), true, "prośba w następnym zapisie")
	_reply(c, 200, [{"revision": 7, "siege_unpaid": {}, "siege_upkeep_charged": 3, "loot_applied": [0, 0, 0, -3]}])
	assert_eq(log.slice(1), [[{}, 3], true], "opłata, potem koniec prośby")
	_sync(c, 3)
	c.flush()
	assert_true(not (_last(c)["body"] as Dictionary).has("siege_pay"), "następny zapis już bez prośby")
	_done(c)
	return true


## Nieudany zapis i konflikt kończą prośbę: ponowiony zapis nie zabiera złota bez wiedzy gracza.
func test_failed_siege_pay_is_dropped() -> bool:
	for conflict: bool in [false, true]:
		var c := _client(5)
		c.sync_state.nickname = "Mieszko"
		var done: Array = []
		c.siege_pay_done.connect(func(sent: bool) -> void: done.append(sent))
		_sync(c, 1)
		_reply(c, 200, [_row(5)])
		_reply(c, 200, [{"revision": 6}])
		assert_true(c.pay_siege(), "prośba przyjęta")
		c.flush()
		if conflict:
			_reply(c, 200, [])
			_reply(c, 200, [_row(6)])
		else:
			_reply(c, 500, null)
			c.flush()
		assert_eq(done, [false], "koniec bez opłaty")
		assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "zapis ponowiony")
		assert_true(not (_last(c)["body"] as Dictionary).has("siege_pay"), "bez prośby")
		_done(c)
	return true


## #801: gra zapisuje zamek już w obsłudze `loot_applied` (zakup generała po `flush`). Ten zapis nie może
## pójść w trakcie odpowiedzi, tylko po jej obsłudze, raz i od nowej rewizji.
func test_save_from_loot_applied_waits_for_reply_end() -> bool:
	var c := _client(5)
	c.sync_state.nickname = "Mieszko"
	var during: Array[int] = []
	c.loot_applied.connect(func(_delta: Array[int]) -> void:
		_sync(c, 4)
		c.flush()
		during.append(c.sent_requests.size()))
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	_reply(c, 200, [{"revision": 6}])
	_sync(c, 2)
	c.flush()  # przed odbiorem w sklepie
	_sync(c, 3)
	c.flush()  # po odbiorze, gdy zapis jest jeszcze w drodze: przerwa między zapisami wynosi 0
	var sent := c.sent_requests.size()
	_reply(c, 200, [{"revision": 7, "loot_applied": [0, 0, 0, -150]}])
	assert_eq(during, [sent] as Array[int], "w trakcie odpowiedzi nic nie idzie")
	assert_eq(c.sent_requests.size(), sent + 1, "jedno żądanie naraz")
	assert_eq(c.sync_state.revision, 7, "rewizja z zapisu")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "zamek z obsługi łupu")
	assert_true((_last(c)["path"] as String).contains("revision=eq.7"), "od nowej rewizji")
	assert_eq(((_last(c)["body"] as Dictionary)["data"] as Dictionary)["n"], 4, "stan po łupie")
	_done(c)
	return true


## Serwer odrzucił zapis zamku spoza limitów (#274, HTTP 422): ten sam zapis nie wraca, tylko zamek
## z serwera wraca na telefon, choć ma tę samą rewizję.
func test_rejected_push_restores_from_server() -> bool:
	var c := _client(5)
	var restored: Array = []
	var rejected: Array = []
	c.castle_restored.connect(func(save: Dictionary, _p: Dictionary) -> void: restored.append(save))
	c.castle_rejected.connect(func(wall: bool) -> void: rejected.append(wall))
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "zapis")
	_reply(c, 422, {"code": "PT422", "message": "gold_unbacked"})
	assert_eq(rejected, [false], "gra dostaje sygnał")
	assert_true(not c.is_castle_refused(), "zamek na serwerze jest, więc wróci na telefon")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.GET, "ponowny odczyt zamku")
	_reply(c, 200, [_row(5)])
	assert_eq(restored.size(), 1, "zamek z serwera wraca mimo tej samej rewizji")
	var sent := c.sent_requests.size()
	_sync(c, 2)
	c.flush()
	assert_eq(c.sent_requests.size(), sent, "do przywrócenia nic nie idzie na serwer")
	_done(c)
	return true


## Ostrokół u wikinga (#1213, `viking_palisade`): zamek wraca z serwera, a gra zna powód.
func test_viking_palisade_rejected_with_reason() -> bool:
	var c := _client(5)
	var rejected: Array = []
	c.castle_rejected.connect(func(wall: bool) -> void: rejected.append(wall))
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	_reply(c, 422, {"code": "PT422", "message": CastleSync.VIKING_PALISADE})
	assert_eq(rejected, [true], "sygnał z powodem")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.GET, "ponowny odczyt zamku")
	_done(c)
	return true


## Władca spoza wyboru na sezon (#871, `ruler_locked`, też HTTP 422): zamek nie wraca z serwera, a ten sam zapis
## nie idzie ponownie; następny zapis gry (z poprawionym władcą) idzie od tej samej rewizji.
func test_ruler_locked_push_waits_for_fix() -> bool:
	var c := _client(5)
	var locked: Array = []
	var rejected: Array = []
	c.ruler_locked.connect(func() -> void: locked.append(true))
	c.castle_rejected.connect(func(wall: bool) -> void: rejected.append(wall))
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "zapis")
	_reply(c, 422, {"code": "PT422", "message": CastleSync.RULER_LOCKED})
	assert_eq(locked.size(), 1, "gra dostaje sygnał o władcy")
	assert_eq(rejected.size(), 0, "bez przywracania zamku z serwera")
	var sent := c.sent_requests.size()
	c._process(SupabaseClient.PUSH_INTERVAL_S + 0.1)
	assert_eq(c.sent_requests.size(), sent, "ten sam zapis nie wraca")
	_sync(c, 2)
	c._process(SupabaseClient.PUSH_INTERVAL_S + 0.1)
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "poprawiony zamek idzie")
	assert_true((_last(c)["path"] as String).contains("revision=eq.5"), "od tej samej rewizji")
	_done(c)
	return true


## `ruler_locked` przy założeniu zamku (wyzwalacz działa też na INSERT): gra poprawia władcę i zakłada zamek znowu,
## zamiast kazać graczowi zaczynać od nowa z tym samym władcą.
func test_ruler_locked_insert_waits_for_fix() -> bool:
	var c := _client()
	var locked: Array = []
	var rejected: Array = []
	c.ruler_locked.connect(func() -> void: locked.append(true))
	c.castle_rejected.connect(func(wall: bool) -> void: rejected.append(wall))
	_sync(c, 1)
	_reply_no_castle(c)
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.INSERT, "założenie")
	_reply(c, 422, {"code": "PT422", "message": CastleSync.RULER_LOCKED})
	assert_eq([locked.size(), rejected.size()], [1, 0], "władca do poprawy, zamek nie odrzucony")
	assert_true(not c.is_castle_refused(), "bez okienka o odrzuconym zamku")
	_sync(c, 2)
	c._process(SupabaseClient.PUSH_INTERVAL_S + 0.1)
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.GET, "odczyt po poprawce")
	_reply(c, 200, [])
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.INSERT, "poprawiony zamek zakłada się znowu")
	_done(c)
	return true


## Odrzucone założenie zamku (na serwerze nic nie ma): synchronizacja stoi, bez pętli zapisów.
func test_rejected_insert_stops_sync() -> bool:
	var c := _client()
	_sync(c, 1)
	_reply_no_castle(c)
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.INSERT, "założenie")
	assert_true((_last(c)["path"] as String).ends_with("select=revision,loot_applied,goods_applied,army_applied,doctrine_paid,doctrine_changed_at,siege_unpaid,siege_upkeep_charged,supply_applied,supply_left_ms"), "z łupem w odpowiedzi")
	_reply(c, 422, {"code": "PT422", "message": "over_capacity"})
	var sent := c.sent_requests.size()
	_sync(c, 2)
	c.flush()
	c._process(SupabaseClient.PUSH_INTERVAL_S + 0.1)
	assert_eq(c.sent_requests.size(), sent, "bez ponawiania odrzuconego zamku")
	assert_true(c.is_castle_refused(), "gra wie, że serwer nie ma zamku")
	assert_true(c.reset_castle(), "Zacznij od nowa działa mimo odrzuconego zamku")
	_done(c)
	return true


## Serwer obciął nadmiar przy założeniu zamku (#1336): gra dostaje stratę z powodem, a synchronizacja idzie dalej.
func test_first_save_trimmed() -> bool:
	var c := _client()
	c.sync_state.nickname = "Mieszko"
	var got: Array = []
	c.first_save_trimmed.connect(func() -> void: got.append("trim"))
	c.loot_applied.connect(func(delta: Array[int]) -> void: got.append(delta))
	_sync(c, 1)
	_reply_no_castle(c)
	_reply(c, 201, [{"revision": 1, "loot_applied": [-380, 0, 0, 0]}])
	assert_eq(got, ["trim", [-380, 0, 0, 0] as Array[int]], "powód przed stratą")
	assert_true(not c.is_castle_refused(), "zamek jest na serwerze")
	_sync(c, 2)
	c.flush()
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "następny zapis idzie")
	_reply(c, 200, [{"revision": 2, "loot_applied": [-50, 0, 0, 0]}])
	assert_eq(got.count("trim"), 1, "strata z kolejnego zapisu to nie obcięcie")
	_done(c)
	return true


## Limit zapisów na serwerze (#274, HTTP 429): zapis wraca po przerwie, jak przy błędzie sieci.
func test_rate_limited_push_retries_later() -> bool:
	var c := _client(5)
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	_reply(c, 429, {"code": "PT429", "message": "castle_rate_limited"})
	var sent := c.sent_requests.size()
	c._process(1.0)
	assert_eq(c.sent_requests.size(), sent, "nie od razu")
	c._process(float(SupabaseClient.retry_delay(1)) + 0.1)
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "po przerwie ten sam zapis")
	_done(c)
	return true


## Zacznij od nowa: pusty start nie przywraca starego zamku, tylko go nadpisuje.
func test_new_game_overwrites_server() -> bool:
	var c := _client(3, true)
	c.mark_new_game()
	assert_true(CastleSync.SyncState.load_from(SYNC_PATH).force_push, "znacznik nowej gry na telefonie")
	var got: Array = []
	c.castle_restored.connect(func(save: Dictionary, _p: Dictionary) -> void: got.append(save))
	_sync(c, 1)
	_reply(c, 200, [_row(9)])
	assert_eq(got.size(), 0, "bez przywracania")
	assert_true((_last(c)["path"] as String).contains("revision=eq.9"), "zapis od rewizji serwera")
	_reply(c, 200, [{"revision": 10}])
	assert_true(not CastleSync.SyncState.load_from(SYNC_PATH).force_push, "po zapisie znacznik znika")
	_done(c)
	return true


## Pierwszy zamek na koncie: INSERT z seedem; bez tożsamości nic nie idzie na serwer.
func test_insert_only_with_identity() -> bool:
	var c := _client()
	_sync(c, 1, false)
	_reply(c, 200, [])
	var sent := c.sent_requests.size()
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.GET, "bez tożsamości tylko odczyt")
	_sync(c, 2, true)
	assert_eq(c.sent_requests.size(), sent + 1, "po onboardingu odczyt od nowa")
	_reply_no_castle(c)
	var insert := _last(c)
	assert_eq(int(insert["call"]), SupabaseClient.CastleCall.INSERT, "założenie zamku")
	assert_eq((insert["body"] as Dictionary)["map_seed"], SEED, "z seedem terenu")
	_reply(c, 201, [{"revision": 0}])
	assert_eq(c.sync_state.revision_for(UID), 0, "rewizja startowa")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.NICKNAME, "potem nick, bez osobnej obrony")
	_done(c)
	return true


## Zamek z nowszej wersji gry na serwerze: ta wersja go nie wczytuje i nie nadpisuje.
func test_newer_format_on_server_is_left_alone() -> bool:
	var c := _client(5)
	var got: Array = []
	c.castle_restored.connect(func(save: Dictionary, _p: Dictionary) -> void: got.append(save))
	_sync(c, 1)
	_reply(c, 200, [_row(9, SaveGame.FORMAT_VERSION + 1)])
	var sent := c.sent_requests.size()
	_sync(c, 2)
	c.flush()
	assert_eq(c.sent_requests.size(), sent, "bez zapisu")
	assert_eq(got.size(), 0, "bez przywracania")
	_done(c)
	return true


## Błąd sieci: stan zostaje do wysłania i idzie po przerwie (jak próby połączenia), od odczytu.
func test_network_error_retries_later() -> bool:
	var c := _client(5)
	_sync(c, 1)
	_reply(c, 200, [_row(5)])
	var push := _last(c)
	c.handle_castle_rest(int(push["call"]), HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_true(c._castle_dirty, "stan czeka na wysłanie")
	var sent := c.sent_requests.size()
	c._process(1.0)
	assert_eq(c.sent_requests.size(), sent, "jeszcze nie")
	c._process(float(SupabaseClient.retry_delay(1)))
	assert_eq(c.sent_requests.size(), sent + 1, "ponowienie po przerwie")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.PUSH, "zapis od znanej rewizji")
	_done(c)
	return true


## Inne konto (np. nowe konto anonimowe po utracie tokenu): rewizja starego konta się nie liczy.
func test_other_account_does_not_reuse_revision() -> bool:
	var c := _client()
	c.sync_state.player_id = OTHER
	c.sync_state.revision = 40
	_sync(c, 1)
	_reply(c, 200, [_row(2)])
	assert_true((_last(c)["path"] as String).contains("revision=eq.2"), "zapis od rewizji nowego konta")
	_done(c)
	return true


## Konta nie ma na serwerze (#501): 409 z `23503` przy zakładaniu zamku nie zapętla się, tylko kasuje
## sesję i stan synchronizacji i daje sygnał `account_lost`; dalsze zapisy z gry nic nie wysyłają.
func test_missing_player_on_insert_drops_account() -> bool:
	var c := _client(3)
	var lost: Array[int] = [0]
	c.account_lost.connect(func() -> void: lost[0] += 1)
	_sync(c, 1)
	_reply_no_castle(c)
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.INSERT, "założenie zamku")
	var sent := c.sent_requests.size()
	_reply(c, 409, {"code": "23503", "details": "Key is not present in table \"players\".",
			"hint": null, "message": "insert or update on table \"castles\" violates foreign key constraint"})
	assert_eq(lost[0], 1, "sygnał utraty konta")
	assert_eq(c.sent_requests.size(), sent, "bez ponownego odczytu i założenia")
	assert_true(c.session == null and SupabaseSession.load_from(SESSION_PATH) == null, "sesja skasowana")
	assert_true(not FileAccess.file_exists(SYNC_PATH), "stan synchronizacji skasowany")
	assert_eq(c.sync_state.revision, -1, "rewizja w pamięci też od zera")
	assert_eq(c.state, SupabaseClient.State.OFFLINE, "offline do nowego konta")
	_sync(c, 2)
	c.flush()
	assert_eq(c.sent_requests.size(), sent, "stary zamek nie idzie już na serwer")
	_done(c)
	return true


## Duplikat (`23505`): zamek założył inny telefon, więc zostaje ścieżka konfliktu (odczyt od nowa).
func test_duplicate_on_insert_still_rereads() -> bool:
	var c := _client()
	var lost: Array[int] = [0]
	c.account_lost.connect(func() -> void: lost[0] += 1)
	_sync(c, 1)
	_reply_no_castle(c)
	_reply(c, 409, {"code": "23505", "message": "duplicate key value violates unique constraint"})
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.GET, "konflikt: ponowny odczyt")
	assert_eq(lost[0], 0, "konto zostaje")
	assert_true(c.session != null, "sesja zostaje")
	_done(c)
	return true


func test_player_missing_reads_postgres_code() -> bool:
	assert_true(SupabaseClient.player_missing(409, JSON.stringify({"code": "23503"})), "klucz obcy")
	assert_true(not SupabaseClient.player_missing(409, JSON.stringify({"code": "23505"})), "duplikat")
	assert_true(not SupabaseClient.player_missing(400, JSON.stringify({"code": "23503"})), "tylko 409")
	assert_true(not SupabaseClient.player_missing(409, "<html>"), "bez JSON")
	assert_true(not SupabaseClient.player_missing(409, JSON.stringify({"code": 23503})), "kod jako tekst")
	return true


func test_season_reset_from_players_row() -> bool:
	assert_eq(CastleSync.season_reset({"castle_season": 2, "season_seed": 4242}, 1), PackedInt64Array([2, 4242]),
			"zamek z poprzedniego sezonu: zerowanie")
	assert_eq(CastleSync.season_reset({"castle_season": 2, "season_seed": 4242}, -1), PackedInt64Array([2, 4242]),
			"zamek sprzed sezonów: zerowanie")
	assert_eq(CastleSync.season_reset({"castle_season": 2, "season_seed": 4242}, 2), PackedInt64Array(),
			"zamek już z tego sezonu")
	assert_eq(CastleSync.season_reset({"castle_season": 2, "season_seed": null}, -1), PackedInt64Array(),
			"nowe konto w sezonie: bez seeda sezonu")
	assert_eq(CastleSync.season_reset({"castle_season": null, "season_seed": null}, -1), PackedInt64Array(),
			"przed sezonami")
	assert_eq(CastleSync.season_reset({}, -1), PackedInt64Array(), "brak wiersza")
	assert_true(CastleSync.season_path(UID).contains("id=eq." + UID), "własny wiersz players")
	assert_true(CastleSync.season_path(UID).ends_with("select=castle_season,season_seed,castle_reset_at"),
			"tylko kolumny sezonu i resetu")
	return true


## Reset, o którym telefon nie wie (#987): tylko przy zamku z telefonu na serwerze, bez „od nowa” offline
## i z ustawionym `castle_reset_at`.
func test_reset_unseen() -> bool:
	var reset_row := {"castle_season": null, "season_seed": null, "castle_reset_at": "2026-12-10T14:01:11Z"}
	assert_true(CastleSync.reset_unseen(reset_row, 7, false), "zamek był na serwerze, reset jest")
	assert_true(CastleSync.reset_unseen(reset_row, 0, false), "rewizja 0 to też zamek na serwerze")
	assert_true(not CastleSync.reset_unseen(reset_row, -1, false), "telefon nie miał zamku na serwerze")
	assert_true(not CastleSync.reset_unseen(reset_row, 7, true), "„od nowa” offline nadpisuje serwer")
	assert_true(not CastleSync.reset_unseen({"castle_reset_at": null}, 7, false), "reset nigdy nie był")
	assert_true(not CastleSync.reset_unseen({}, 7, false), "brak wiersza gracza")
	return true


func test_sync_state_keeps_season() -> bool:
	SaveGame.delete(SYNC_PATH)
	var s := CastleSync.SyncState.load_from(SYNC_PATH)
	assert_eq(s.season_for(UID), -1, "bez pliku: sezon nieznany")
	s.player_id = UID
	s.season = 3
	s.save(SYNC_PATH)
	var back := CastleSync.SyncState.load_from(SYNC_PATH)
	assert_eq(back.season_for(UID), 3, "sezon wraca")
	assert_eq(back.season_for(OTHER), -1, "sezon innego konta się nie liczy")
	SaveGame.delete(SYNC_PATH)
	return true


## Start sezonu wyzerował zamek (#813): telefon nie zakłada starego zamku, tylko zgłasza nowy sezon i czeka.
## Po przyjęciu sezonu i przeładowaniu sceny świeży zamek idzie przez INSERT.
func test_season_reset_holds_sync_until_accepted() -> bool:
	var c := _client(5)
	var got: Array = []
	c.season_reset.connect(func(season: int, first: int) -> void: got.append([season, first]))
	_sync(c, 1)
	_reply(c, 200, [])
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.SEASON, "serwer bez zamku: sezon zamku")
	assert_eq(int(_last(c)["method"]), HTTPClient.METHOD_GET, "odczyt")
	_reply(c, 200, [{"castle_season": 2, "season_seed": 4242}])
	assert_eq(got, [[2, 4242]], "nowy sezon z początkiem łańcucha seedów")
	var sent := c.sent_requests.size()
	_sync(c, 2)
	c.flush()
	assert_eq(c.sent_requests.size(), sent, "stary zamek nie idzie na serwer")
	c.accept_season(2)
	assert_eq(CastleSync.SyncState.load_from(SYNC_PATH).season_for(UID), 2, "sezon przyjęty na telefonie")
	SupabaseSession.clear(SESSION_PATH)
	c.free()
	# po przeładowaniu sceny: zapisu nie ma, sync.json zostaje
	var next := SupabaseClient.new()
	next.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	next.sync_state = CastleSync.SyncState.load_from(SYNC_PATH)
	next.fake_transport = true
	next.local_fresh = true
	next.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	var again: Array = []
	next.season_reset.connect(func(season: int, _f: int) -> void: again.append(season))
	_sync(next, 1)
	_reply(next, 200, [])
	_reply(next, 200, [{"castle_season": 2, "season_seed": 4242}])
	assert_eq(again.size(), 0, "sezon już przyjęty")
	assert_eq(int(_last(next)["call"]), SupabaseClient.CastleCall.INSERT, "świeży zamek przez INSERT")
	_done(next)
	return true


## Brak zamku poza zerowaniem (nowe konto w sezonie): telefon zapamiętuje sezon i zakłada zamek.
func test_new_account_in_season_inserts() -> bool:
	var c := _client()
	var got: Array = []
	c.season_reset.connect(func(season: int, _f: int) -> void: got.append(season))
	_sync(c, 1)
	_reply_no_castle(c, 2)
	assert_eq(got.size(), 0, "bez zgłoszenia sezonu")
	assert_eq(int(_last(c)["call"]), SupabaseClient.CastleCall.INSERT, "założenie zamku")
	assert_eq(c.sync_state.season_for(UID), 2, "sezon zamku zapamiętany")
	_done(c)
	return true


## Błąd odczytu sezonu: zamek nie powstaje w ciemno, a po przerwie odczyt zaczyna się od nowa.
func test_season_read_failure_retries_from_get() -> bool:
	var c := _client()
	_sync(c, 1)
	_reply(c, 200, [])
	c.handle_castle_rest(SupabaseClient.CastleCall.SEASON, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_true(c._castle_dirty, "zapis czeka")
	assert_eq(c._checked_user, "", "zamek do odczytu od nowa")
	_done(c)
	return true
