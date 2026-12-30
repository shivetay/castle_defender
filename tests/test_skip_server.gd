extends TestCase
## Pomiń z wynikiem z serwera (ADR 0251): żądanie bez wyniku, odpowiedzi, gęstsze próby i blokada nowego ataku
## (VerifyWait), polegli z samego składu ataku, limit zasłony i przebieg w grze (main.gd bez drzewa sceny).

const ID := "0b6f6c1e-2b7a-4d8e-9c3f-5a1d2e3f4a5b"
const NOW := 1_800_000_000
const MAIN := "res://scripts/main.gd"
const U := UnitTypes.Unit


func _skipped(w: VerifyWait, bot: bool = false) -> VerifyWait.Entry:
	w.add_interrupted(ID, bot, 2, NOW - 90)
	return w.skip(ID, Generals.Kind.HUNTSMAN, [1, 2] as Array[int], [[U.ARCHER, 5], [U.AXE_WARRIOR, 8]], NOW)


func test_request_and_answers() -> bool:
	assert_eq(AttackFinish.skip_request(ID), {"attack_id": ID, "quick": true}, "samo id i flaga")
	var c := SupabaseClient.new()
	c.fake_transport = true
	var got: Array = []
	c.attack_finished.connect(func(finish: Dictionary, error: String) -> void: got.append([finish, error]))
	var ok := HTTPRequest.RESULT_SUCCESS
	c.handle_attack(SupabaseClient.AttackCall.FINISH, ok, 200, '{"status":"verifying","result":null,"loot":null}')
	assert_eq(got[0][1], "", "serwer liczy bitwę")
	c.handle_attack(SupabaseClient.AttackCall.FINISH, ok, 200, '{"status":"local"}')
	assert_eq(got[1][1], AttackFinish.LOCAL, "serwer nie policzy: liczy telefon")
	c.handle_attack(SupabaseClient.AttackCall.FINISH, ok, 400, '{"error":"unknown_field"}')
	assert_true(got[2][1] != "", "starsza Edge Function: liczy telefon")
	c.free()
	return true


func test_parse_survivors() -> bool:
	var raw := '{"status":"finished","result":{"won":true,"percent":80,"stars":[true,true,true]%s},"loot":[1,2,3,4]}'
	var with := AttackFinish.parse_response(JSON.parse_string(raw % ',"survivors":[3,0]'))
	assert_eq(with["survivors"], [3, 0] as Array[int], "ocaleli z serwera")
	var without := AttackFinish.parse_response(JSON.parse_string(raw % ""))
	assert_eq(without["survivors"], [] as Array[int], "bez pola: pusta lista")
	return true


## Pierwsze próby co 2 s, potem dawny harmonogram. Bitwa trwała 90 s, a czas liczy się od Pomiń.
func test_skip_polls_fast() -> bool:
	var w := VerifyWait.new()
	assert_true(w.skip(ID, -1, [] as Array[int], [], NOW) == null, "bez wpisu nic")
	var e := _skipped(w)
	assert_true(w.due(NOW + 1) == null and w.due(NOW + 2) == e, "pierwsza próba po 2 s")
	var t := NOW + 2
	for i in VerifyWait.SKIP_TRIES - 1:
		w.retry_later(e, t)
		assert_eq(e.next_unix, t + VerifyWait.SKIP_DELAY_S, "próba %d co 2 s" % i)
		t = e.next_unix
	w.retry_later(e, t)
	assert_eq(e.next_unix, t + VerifyWait.DELAYS[0], "potem jak zwykle")
	return true


func test_blocks_new_attack_for_a_while() -> bool:
	var w := VerifyWait.new()
	w.add_interrupted(ID, false, -1, NOW)
	assert_true(not w.blocks_attack(NOW), "zwykła bitwa nie blokuje")
	_skipped(w)
	assert_true(w.blocks_attack(NOW + VerifyWait.SKIP_BLOCK_S - 1), "pominięta blokuje")
	assert_true(not w.blocks_attack(NOW + VerifyWait.SKIP_BLOCK_S), "najwyżej 2 minuty")
	w.remove(ID)
	assert_true(not w.blocks_attack(NOW), "po wyniku wolne")
	return true


func test_file_round_trip() -> bool:
	var w := VerifyWait.new()
	_skipped(w, true)
	var e := VerifyWait.from_dict(JSON.parse_string(JSON.stringify(w.to_dict()))).find(ID)
	assert_eq([e.skipped_unix, e.general, e.bot_idx], [NOW, Generals.Kind.HUNTSMAN, 2], "pominięcie, generał i zamek")
	assert_true(e.army.is_empty(), "skład ataku tylko w pamięci")
	# telefon policzył bitwę sam, a serwer też: flaga musi przetrwać, bo po niej serwer poznaje pominięty atak
	var r := BattleResult.new()
	var q := VerifyWait.new()
	q.add(AttackFinish.request(ID, r, 1, [1] as Array[int], true), false, -1, 0, NOW)
	q.add(AttackFinish.request("x", r, 1, [1] as Array[int]), false, -1, 0, NOW)
	var back := VerifyWait.from_dict(JSON.parse_string(JSON.stringify(q.to_dict())))
	assert_eq(back.find(ID).body.get("quick"), true, "szybka bitwa z flagą")
	assert_true(not back.find("x").body.has("quick"), "zwykła bez flagi")
	return true


## Polegli ze składu ataku: wpisy jednego oddziału sumują się, ranni w dół w każdym oddziale, brak ocalałych to 0.
func test_losses_of() -> bool:
	var ids: Array[int] = [1, 2, 1]
	var army := [[U.ARCHER, 4], [U.AXE_WARRIOR, 8], [U.ARCHER, 3]]
	var one := RecruitmentConfig.men(U.ARCHER, 1)
	var two := RecruitmentConfig.men(U.AXE_WARRIOR, 1)
	# łucznicy: padło 2 + 3 = 5, wraca 1; topornicy: padło 7, wraca 1 (20%, w dół)
	assert_eq(Recruitment.losses_of(ids, army, [2, 1, 0] as Array[int], 20), Vector2i(4 * one + 6 * two, one + two), "straty")
	assert_eq(Recruitment.losses_of(ids, army, [4, 8, 3] as Array[int], 20), Vector2i.ZERO, "bez strat")
	assert_eq(Recruitment.losses_of(ids, army, [] as Array[int], 0), Vector2i(7 * one + 8 * two, 0), "nikt nie wrócił")
	return true


func test_curtain_limit_counts_from_skip() -> bool:
	var s := SyncCurtain.new()
	s.start_battle()
	s.advance(4.0)
	s.await_server()
	assert_true(not s.advance(SyncCurtain.REPLY_MAX_S - 4.5), "przed 10 s stoi")
	assert_true(s.advance(0.6), "po 10 s od Pomiń widać zamek")
	return true


func test_messages_fit() -> bool:
	for text: String in [VerifyWait.SKIP_PENDING_MESSAGE, VerifyWait.SKIP_BLOCK_MESSAGE, VerifyWait.SKIP_LOST_MESSAGE]:
		assert_true(PixelFont.text_width(text) <= Hud.MESSAGE_MAX_WIDTH, "„%s” mieści się w pasku" % text)
	return true


## Gra bez sceny: zapisy i widok zamku są puste, a odpowiedź na Pomiń idzie prawdziwym kodem.
class Game:
	extends "res://scripts/main.gd"
	func _save() -> void:
		pass
	func _keep_verify() -> void:
		pass
	func _close_attack() -> void:
		pass
	func _on_battle_states(_states: Dictionary) -> void:
		pass
	func _fit_attack_target() -> void:
		pass


## Wyprawa na zamek-bota 0 w toku: 5 łuczników i 8 toporników, Pomiń wysłane na serwer.
func _game() -> Game:
	var game := Game.new()
	game.hud = Hud.new()
	game.result_panel = ResultPanel.new()
	game.result_panel.visible = false
	game.sync_loader = SyncLoaderPanel.new()
	game.net = SupabaseClient.new()
	game.net.fake_transport = true
	game.generals = Generals.new()
	game.research = Research.new()
	game.grid = BuildGrid.new(TerrainMap.generate(1337))
	var objective := game.grid.place(game.grid.manor_spot(64), BuildingTypes.Kind.MANOR, 3)
	game.battle_view = BattleView.new()
	game.battle_view.battle = Battle.create_squads(game.grid, objective, [[U.ARCHER, 5], [U.AXE_WARRIOR, 8]], [],
			Vector2i(32, 60), 1)
	game.battle_view.pause()
	game._attacking = true
	game._pve.state = PveReport.State.STARTED
	game._pve.attack_id = ID
	game._pve.bot_idx = 0
	game._battle_ids = [1, 2] as Array[int]
	game._battle_army = [[U.ARCHER, 5], [U.AXE_WARRIOR, 8]]
	game._verify.add_interrupted(ID, true, 0, game._now_unix())
	game._quick = true
	game._skip_id = ID
	game.sync_loader.start_battle()
	return game


func _free(game: Game) -> void:
	for node: Node in [game.battle_view, game.hud, game.result_panel, game.sync_loader, game.net]:
		if node != null and not node.is_queued_for_deletion():
			node.free()
	game.free()


## Serwer przyjął: bitwa znika bez wyniku i strat z telefonu, a wynik serwera otwiera okno z poległymi.
func test_server_finishes_skipped_battle() -> bool:
	var game := _game()
	game._on_attack_finished({"status": AttackFinish.VERIFYING, "result": null, "loot": [] as Array[int]}, "")
	assert_true(game.battle_view == null and not game._attacking and game._pve.is_idle(), "bitwa zniknęła z telefonu")
	assert_true(game._verify.blocks_attack(game._now_unix()), "nowy atak czeka na wynik")
	assert_true(not game.result_panel.visible, "bez okna przed wynikiem")
	assert_eq(game.hud.message, VerifyWait.SKIP_PENDING_MESSAGE, "komunikat pod zasłoną")
	var won := BattleResult.new()
	won.won = true
	won.percent = 100
	game._verify_id = ID
	game._on_attack_finished({"status": AttackFinish.FINISHED, "result": won, "loot": [10, 5, 0, 1] as Array[int],
			"survivors": [5, 6] as Array[int]}, "")
	assert_true(game.result_panel.visible, "okno wyniku otwiera się samo")
	assert_eq(game.result_panel.got, [10, 5, 0, 1] as Array[int], "łup z serwera")
	assert_eq(game.result_panel.fallen, RecruitmentConfig.men(U.AXE_WARRIOR, 2), "polegli z serwera")
	assert_eq(game.bots_beaten, 1, "zamek odblokowany po wyniku serwera")
	assert_true(game._verify.entries.is_empty(), "nic już nie czeka")
	assert_true(game.sync_loader.curtain.advance(SyncCurtain.BATTLE_MIN_S), "zasłona schodzi")
	_free(game)
	return true


## Odmowa, brak sieci i starszy serwer: resztę liczy telefon, a wpis przerwany czeka na zwykły koniec bitwy.
func test_phone_finishes_when_server_cannot() -> bool:
	for error: String in [SupabaseClient.NETWORK_ERROR, AttackFinish.LOCAL, "unknown_field"]:
		var game := _game()
		game._on_attack_finished({}, error)
		assert_true(game.battle_view != null and game._attacking, "bitwa zostaje: %s" % error)
		assert_true(game.battle_view._skipping, "telefon liczy resztę: %s" % error)
		assert_true(not game._verify.blocks_attack(game._now_unix()), "bez blokady: %s" % error)
		_free(game)
	return true


## Serwer milczy: telefon zaczyna liczyć, a spóźniona zgoda serwera jeszcze przerywa liczenie.
func test_late_answer_takes_over() -> bool:
	var game := _game()
	game._on_skip_timeout("inny")
	assert_true(not game.battle_view._skipping, "zegar innego ataku nic nie robi")
	game._on_skip_timeout(ID)
	assert_true(game.battle_view._skipping, "po czasie liczy telefon")
	game._on_attack_finished({"status": AttackFinish.VERIFYING, "result": null, "loot": [] as Array[int]}, "")
	assert_true(game.battle_view == null, "zgoda serwera kończy liczenie")
	_free(game)
	return true


## Telefon skończył krótką resztę bitwy przed spóźnioną zgodą serwera: zgoda nic nie rusza, wynik telefonu dalej czeka na
## wysłanie, a następna odpowiedź należy już do niego.
func test_late_answer_after_phone_finished() -> bool:
	var game := _game()
	game._on_skip_timeout(ID)
	game.battle_view.free()
	game.battle_view = null
	game._attacking = false
	game._pve.reset()
	game._verify.settle(ID)
	var claimed := BattleResult.new()
	game._finish_result = claimed
	game._finish_body = AttackFinish.request(ID, claimed, 1, [5, 6] as Array[int], true)
	game._on_attack_finished({"status": AttackFinish.VERIFYING, "result": null, "loot": [] as Array[int]}, "")
	assert_true(game._finish_result == claimed and game._finish_body["attack_id"] == ID, "wynik telefonu dalej czeka")
	assert_true(game._verify.entries.is_empty() and not game.result_panel.visible, "bez drugiego wpisu i okna")
	assert_eq(game._skip_id, "", "następna odpowiedź idzie zwykłą drogą")
	_free(game)
	return true


## Serwer nie policzył bitwy: komunikat, że armia wraca, bez okna i bez dalszego pytania.
func test_lost_verification() -> bool:
	var game := _game()
	game._on_attack_finished({"status": AttackFinish.VERIFYING, "result": null, "loot": [] as Array[int]}, "")
	game._verify_id = ID
	game._on_attack_finished({"status": AttackFinish.FAILED, "result": null, "loot": [] as Array[int]}, "")
	assert_eq(game.hud.message, VerifyWait.SKIP_LOST_MESSAGE, "armia wraca bez łupu")
	assert_true(not game.result_panel.visible and game._verify.entries.is_empty(), "koniec czekania")
	_free(game)
	return true
