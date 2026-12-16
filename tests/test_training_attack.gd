extends TestCase
## Jednostki w szkoleniu nie biorą udziału w ataku: start czeka na zapis zamku z armią ataku (CastleWait),
## a kto wyszkoli się po starcie bitwy, nie idzie do niej i nie liczy się do poległych.

const U := UnitTypes.Unit
const UID := "00000000-0000-0000-0000-0000000000c1"
const ATTACK := "00000000-0000-0000-0000-0000000000c2"
const SESSION_PATH := "user://test_training_attack_session.json"
const SYNC_PATH := "user://test_training_attack_sync.json"
const CALL := SupabaseClient.CastleCall


func _client() -> SupabaseClient:
	var c := SupabaseClient.new()
	c.session_path = SESSION_PATH
	c.sync_path = SYNC_PATH
	c.fake_transport = true
	c.config = SupabaseConfig.new()
	c.session = SupabaseSession.new()
	c.session.user_id = UID
	c.state = SupabaseClient.State.ONLINE
	c.sync_state = CastleSync.SyncState.new()
	c.sync_state.player_id = UID
	c.sync_state.revision = 5
	c.sync_state.nickname = "Mieszko"
	return c


func _sync(c: SupabaseClient, n: int) -> void:
	c.sync_castle(4242, SaveGame.FORMAT_VERSION, {"n": n}, "Mieszko", true)


func _reply(c: SupabaseClient, body: Variant) -> void:
	c.handle_castle_rest(int(c.sent_requests[-1]["call"]), HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify(body))


func _pushed(c: SupabaseClient) -> Dictionary:
	return (c.sent_requests[-1]["body"] as Dictionary)["data"] as Dictionary


func _done(c: SupabaseClient) -> void:
	c.free()
	SaveGame.delete(SYNC_PATH)
	SupabaseSession.clear(SESSION_PATH)


## Zapis starszego zamku jest w drodze, gdy kończy się szkolenie: start czeka na zapis z nową jednostką.
func test_start_waits_for_castle_with_trained_unit() -> bool:
	var c := _client()
	_sync(c, 1)
	_reply(c, [{"map_seed": 4242, "save_version": SaveGame.FORMAT_VERSION, "revision": 5, "data": {"n": 0}}])
	assert_eq(int(c.sent_requests[-1]["call"]), CALL.PUSH, "starszy zapis w drodze")
	_sync(c, 2)
	var started: Array[int] = []
	var w := CastleWait.new()
	w.start(c, 0, func() -> void: started.append(1))
	_reply(c, [{"revision": 6}])
	w.tick(c, 10)
	assert_true(started.is_empty(), "serwer ma dopiero starszy zamek")
	assert_eq(int(c.sent_requests[-1]["call"]), CALL.PUSH, "nowy zapis bez czekania na przerwę")
	assert_eq(int(_pushed(c)["n"]), 2, "zamek z nową jednostką")
	w.tick(c, 20)
	assert_true(started.is_empty(), "zapis jeszcze w drodze")
	_reply(c, [{"revision": 7}])
	_sync(c, 3)  # późniejszy zapis (np. rozliczenie strat) nie wstrzymuje startu
	w.tick(c, 30)
	w.tick(c, 40)
	assert_eq(started.size(), 1, "start raz, po zapisie")
	assert_true(not w.is_waiting(), "koniec czekania")
	_done(c)
	return true


func test_wait_ends_without_save() -> bool:
	var c := _client()
	var started: Array[int] = []
	var then := func() -> void: started.append(1)
	var w := CastleWait.new()
	w.start(c, 0, then)
	assert_eq(started.size(), 1, "nic do zapisania: start od razu")
	_sync(c, 1)
	w.start(c, 0, then)
	w.tick(c, CastleWait.TIMEOUT_MS - 1)
	assert_eq(started.size(), 1, "czeka")
	w.tick(c, CastleWait.TIMEOUT_MS)
	assert_eq(started.size(), 2, "po czasie start mimo to")
	w.start(c, 0, then)
	c.state = SupabaseClient.State.OFFLINE
	w.tick(c, 1)
	assert_eq(started.size(), 3, "bez sieci zapisu nie będzie")
	c.state = SupabaseClient.State.ONLINE
	w.start(c, 0, then)
	assert_true(w.is_waiting(), "znowu czeka")
	w.cancel()
	w.tick(c, CastleWait.TIMEOUT_MS)
	assert_eq(started.size(), 3, "porzucone żądanie nie idzie")
	_done(c)
	return true


## Oddział 8 topornikow szkoli dwóch kolejnych. Jeden kończy w trakcie bitwy, z której wraca 5.
func test_trained_during_battle_is_not_lost() -> bool:
	for server: bool in [false, true]:
		var r := Recruitment.new()
		var id := r.add_squad(U.AXE_WARRIOR, 8)
		var o := Recruitment.Order.new()
		o.unit = U.AXE_WARRIOR
		o.building_id = 1
		o.squad_id = id
		o.duration_ms = 1000
		o.start_ms = 0
		r.orders.append(o)
		var ids: Array[int] = [id]
		var army := r.attack_squads()
		assert_eq(army, [[U.AXE_WARRIOR, 8]], "do bitwy idą tylko wyszkoleni")
		assert_eq(r.update(1000).size(), 1, "szkolenie kończy się w trakcie bitwy")
		assert_true(r.still_has(ids, army), "armia ataku dalej w zamku")
		var alive := r.with_trained(ids, army, [5] as Array[int])
		assert_eq(alive, [6] as Array[int], "pięciu ocalałych i nowy")
		if server:
			r.apply_losses_held(ATTACK, ids, alive, 0)
			assert_eq(r.held_for(id), 3, "czeka trzech poległych, tylu policzy serwer")
			r.settle_losses([[ATTACK, id, 3]])
		else:
			assert_eq(r.apply_losses(ids, alive), 3, "polegli tylko z bitwy")
		assert_eq(r.squad(id).count, 6, "nowy zostaje w oddziale")
	return true


## Dezercja w trakcie bitwy zmniejsza oddział: ocalałych nie przybywa.
func test_smaller_squad_gets_no_trained() -> bool:
	var r := Recruitment.new()
	var ids: Array[int] = [r.add_squad(U.AXE_WARRIOR, 7)]
	assert_eq(r.with_trained(ids, [[U.AXE_WARRIOR, 8]], [5] as Array[int]), [5] as Array[int], "bez zmian")
	assert_true(not r.still_has(ids, [[U.AXE_WARRIOR, 8]]), "oddział mniejszy niż w ataku")
	return true


## Plan ataku na zamek-bota: szkolenie skończone podczas planowania nie blokuje ataku, mniejszy oddział tak.
func test_bot_plan_keeps_army() -> bool:
	var main := load("res://scripts/main.gd") as GDScript
	var r := Recruitment.new()
	var ids: Array[int] = [r.add_squad(U.AXE_WARRIOR, 8)]
	var army := r.attack_squads()
	r.squad(ids[0]).count = 9
	r.add_squad(U.AXE_WARRIOR, 3)
	assert_eq(main.army_problem(r, ids, army), "", "wyszkoleni podczas planowania nie przeszkadzają")
	r.squad(ids[0]).count = 7
	assert_true(not str(main.army_problem(r, ids, army)).is_empty(), "oddział mniejszy niż w planie")
	return true


## Przegląd main.gd: „Atakuj” nie czyta bieżącej armii zamku, tylko tę z otwarcia planu.
func test_launch_uses_planned_army() -> bool:
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var launch := src.split("func _on_attack_launched(")[1].split("\nfunc ")[0]
	for call: String in ["_attack_army()", "_attack_ids()", "_attack_front()"]:
		assert_true(not launch.contains(call), "%s dopiero po planie" % call)
	var open := src.split("func _open_target(")[1].split("\nfunc ")[0]
	for field: String in ["_bot_army = ", "_bot_ids = ", "_bot_front = "]:
		assert_true(open.contains(field), "%s przy otwarciu planu" % field)
	return true


## Przegląd main.gd: wyjście z planu porzuca wyprawę, która czeka na zapis zamku, a start w drodze wstrzymuje nowy plan.
func test_leaving_plan_drops_waiting_bot_start() -> bool:
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var close := src.split("func _close_attack(")[1].split("\nfunc ")[0]
	assert_true(close.contains("_castle_wait.cancel()") and close.contains("_bot_waiting = false"), "porzucona wyprawa")
	var pick := src.split("func _pick_army(")[1].split("\nfunc ")[0]
	assert_true(pick.contains("if _bot_waiting:"), "nowy plan dopiero po odpowiedzi")
	return true


## Przegląd main.gd: żądanie sprawdzane w zapisie zamku nie idzie zaraz po flush(), tylko z funkcji, którą woła
## CastleWait.
func test_castle_requests_go_through_wait() -> bool:
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	for entry: Array in [["net.start_attack(", "_send_player_start"], ["_pve_begin(", "_send_bot_start"],
			["net.send_scout(", "_request_player_scout"], ["net.claim_offer(", "_request_shop_claim"],
			["net.claim_mail(", "_request_mail_claim"], ["net.claim_login_reward(", "_request_gift_claim"]]:
		var parts := src.split("func %s(" % entry[1])
		assert_eq(parts.size(), 2, "jedna funkcja %s" % entry[1])
		assert_true(parts[1].split("\nfunc ")[0].contains(str(entry[0])), "%s w %s" % entry)
		assert_eq(src.replace("func " + str(entry[0]), "").count(str(entry[0])), 1, "%s tylko tam" % entry[0])
		assert_true(src.contains("Time.get_ticks_msec(), %s" % entry[1]), "%s po zapisie zamku" % entry[1])
	return true


## Przyspieszenie z Daru władcy idzie dopiero, gdy zamek ze zleceniem jest na serwerze (wcześniej po stałych 20 s,
## krótszych niż przerwa między zapisami, ADR 0173; serwer odpowiadał `no_build`).
func test_gift_build_waits_for_castle() -> bool:
	var c := _client()
	_sync(c, 1)
	_reply(c, [{"map_seed": 4242, "save_version": SaveGame.FORMAT_VERSION, "revision": 5, "data": {"n": 0}}])
	_reply(c, [{"revision": 6}])
	var main := (load("res://scripts/main.gd") as GDScript).new() as Node
	main.set("net", c)
	var gift := LoginRewardNet.Status.new()
	gift.build_pending = 10
	main.set("_gift", gift)
	_sync(c, 2)
	main.call("_schedule_gift_build")
	assert_eq(int(c.sent_requests[-1]["call"]), CALL.PUSH, "zamek ze zleceniem idzie od razu")
	assert_eq(int(_pushed(c)["n"]), 2, "stan ze zleceniem")
	var wait := main.get("_gift_build_save") as CastleWait
	wait.tick(c, Time.get_ticks_msec())
	assert_eq(int(main.get("_gift_build_at")), -1, "zapis w drodze: bez próby")
	_reply(c, [{"revision": 7}])
	wait.tick(c, Time.get_ticks_msec())
	assert_true(int(main.get("_gift_build_at")) >= 0, "po zapisie próba przyspieszenia")
	main.set("net", null)
	main.free()
	_done(c)
	return true
