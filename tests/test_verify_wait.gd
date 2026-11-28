extends TestCase
## Czekanie na wynik weryfikacji (#417, ADR 0022): odpowiedź `finish_attack` ze statusem verifying i failed,
## lista ataków w weryfikacji (najwyżej 8, 24 h, próby po 5, 10, 20, 30 s, potem co 60 s), plik, który
## przetrwa zamknięcie gry, porównanie wyniku serwera z wynikiem telefonu i teksty, które mieszczą się w UI.

const TEST_PATH := "user://test_attack_verify.json"
const NOW := 1_800_000_000


func _body(id: String, won: bool = true, percent: int = 60, loot: Array[int] = [600, 240, 120, 18]) -> Dictionary:
	var r := BattleResult.new()
	r.won = won
	r.percent = percent
	r.stars = [percent > 0, percent >= 50, won] as Array[bool]
	r.loot = loot
	r.destroyed_ids = [12, 7] as Array[int]
	return AttackFinish.request(id, r, 2, [5, 3] as Array[int])


func _server(won: bool, percent: int) -> BattleResult:
	var r := BattleResult.new()
	r.won = won
	r.percent = percent
	r.stars = [percent > 0, percent >= 50, won] as Array[bool]
	return r


## Odpowiedź serwera: finished z łupem, verifying z wynikiem telefonu bez łupu, failed bez niczego.
func test_parse_statuses() -> bool:
	var fin := AttackFinish.parse_response(JSON.parse_string(
			'{"status":"finished","result":{"won":true,"percent":60,"stars":[true,true,true]},"loot":[20,5,0,0]}'))
	assert_eq(fin["status"], AttackFinish.FINISHED, "finished")
	assert_eq(fin["loot"], [20, 5, 0, 0] as Array[int], "łup z serwera")
	assert_eq((fin["result"] as BattleResult).percent, 60, "wynik z serwera")
	var ver := AttackFinish.parse_response(JSON.parse_string(
			'{"status":"verifying","result":{"won":true,"percent":100,"stars":[true,true,true]},"loot":null}'))
	assert_eq(ver["status"], AttackFinish.VERIFYING, "verifying")
	assert_true((ver["loot"] as Array[int]).is_empty(), "verifying: bez łupu")
	assert_eq((ver["result"] as BattleResult).percent, 100, "verifying: wynik z telefonu")
	var lost := AttackFinish.parse_response({"status": "failed"})
	assert_eq(lost["status"], AttackFinish.FAILED, "failed")
	assert_true(lost["result"] == null, "failed: bez wyniku")
	assert_true(AttackFinish.parse_response({"status": "verifying"}).is_empty(), "verifying bez wyniku")
	assert_true(AttackFinish.parse_response({"status": "verifying", "result": {"won": "tak"}}).is_empty(),
			"verifying ze złym wynikiem")
	assert_true(AttackFinish.parse_response({"status": "zweryfikowany"}).is_empty(), "nieznany status")
	assert_true(AttackFinish.parse_response("verifying").is_empty(), "nie słownik")
	assert_true(AttackFinish.parse_response(null).is_empty(), "null")
	return true


## Klient przekazuje status dalej; niepełna odpowiedź to błąd sieci (ponowienie zwróci zapisany wynik).
func test_client_passes_status() -> bool:
	var c := SupabaseClient.new()
	c.fake_transport = true
	var got: Array = []
	c.attack_finished.connect(func(finish: Dictionary, error: String) -> void: got.append([finish, error]))
	c.handle_attack(SupabaseClient.AttackCall.FINISH, HTTPRequest.RESULT_SUCCESS, 200,
			'{"status":"verifying","result":{"won":false,"percent":20,"stars":[true,false,false]},"loot":null}')
	assert_eq(got[0][1], "", "verifying to nie błąd")
	assert_eq((got[0][0] as Dictionary)["status"], AttackFinish.VERIFYING, "status verifying")
	c.handle_attack(SupabaseClient.AttackCall.FINISH, HTTPRequest.RESULT_SUCCESS, 200, '{"status":"failed"}')
	assert_eq((got[1][0] as Dictionary)["status"], AttackFinish.FAILED, "status failed")
	c.handle_attack(SupabaseClient.AttackCall.FINISH, HTTPRequest.RESULT_SUCCESS, 200, '{"status":"verifying"}')
	assert_eq(got[2][1], SupabaseClient.NETWORK_ERROR, "niepełne verifying: ponowienie")
	assert_true((got[2][0] as Dictionary).is_empty(), "bez treści")
	c.free()
	return true


## Próby po 5, 10, 20, 30 s, potem co 60 s (ADR 0022).
func test_backoff() -> bool:
	assert_eq(VerifyWait.next_delay(0), 5, "pierwsza próba po 5 s")
	assert_eq(VerifyWait.next_delay(1), 10, "druga po 10 s")
	assert_eq(VerifyWait.next_delay(2), 20, "trzecia po 20 s")
	assert_eq(VerifyWait.next_delay(3), 30, "czwarta po 30 s")
	assert_eq(VerifyWait.next_delay(4), 60, "potem co minutę")
	assert_eq(VerifyWait.next_delay(500), 60, "dalej co minutę")
	assert_eq(VerifyWait.next_delay(-3), 5, "zła liczba prób jak pierwsza")
	var w := VerifyWait.new()
	w.add(_body("a1"), false, -1, 2, NOW)
	assert_true(w.due(NOW + 4) == null, "przed 5 s nic nie idzie")
	var e := w.due(NOW + 5)
	assert_true(e != null and str(e.body["attack_id"]) == "a1", "po 5 s pierwsza próba")
	w.retry_later(e, NOW + 5)
	assert_true(w.due(NOW + 14) == null, "druga próba nie przed 10 s")
	assert_true(w.due(NOW + 15) != null, "druga próba po 10 s")
	w.wake(NOW + 6)
	assert_true(w.due(NOW + 6) != null, "start gry albo powrót z tła: próba od razu")
	return true


## Najwyżej 8 ataków: przy dziewiątym znika najstarszy; ten sam atak drugi raz nie dubluje wpisu.
func test_limit_and_duplicates() -> bool:
	var w := VerifyWait.new()
	for i in 9:
		w.add(_body("a%d" % i), false, -1, 0, NOW + i)
	assert_eq(w.entries.size(), VerifyWait.MAX_ENTRIES, "najwyżej 8 ataków")
	assert_true(w.find("a0") == null, "najstarszy znika")
	assert_true(w.find("a8") != null, "najnowszy zostaje")
	w.add(_body("a8"), true, 3, 0, NOW + 20)
	assert_eq(w.entries.size(), VerifyWait.MAX_ENTRIES, "ponowienie tego samego ataku bez nowego wpisu")
	assert_true(w.find("a8").bot and w.find("a8").bot_idx == 3, "wpis zaktualizowany")
	w.remove("a8")
	assert_true(w.find("a8") == null, "usunięty po odpowiedzi")
	return true


## Po 24 h wpis znika bez próby.
func test_ttl() -> bool:
	var w := VerifyWait.new()
	w.add(_body("old"), false, -1, 0, NOW)
	w.add(_body("new"), false, -1, 0, NOW + 3600)
	assert_true(not w.find("old").expired(NOW + VerifyWait.TTL_S - 1), "przed dobą czeka")
	assert_true(w.find("old").expired(NOW + VerifyWait.TTL_S), "po dobie wygasa")
	assert_true(w.prune(NOW + VerifyWait.TTL_S), "przycięcie coś zmieniło")
	assert_true(w.find("old") == null and w.find("new") != null, "znika tylko wygasły")
	assert_true(not w.prune(NOW + VerifyWait.TTL_S), "drugie przycięcie nic nie zmienia")
	var e := w.due(NOW + 3600 + VerifyWait.TTL_S)
	assert_true(e == null and w.entries.is_empty(), "wygasły nie idzie na serwer")
	return true


## Plik przetrwa zamknięcie gry: ta sama treść żądania (liczby całkowite po JSON-ie), pola wpisu i harmonogram.
func test_file_round_trip() -> bool:
	VerifyWait.clear(TEST_PATH)
	var w := VerifyWait.new()
	w.add(_body("a1"), false, -1, 4, NOW)
	var bot := _body("b1")
	bot.erase("destroyed")
	w.add(bot, true, 2, 1, NOW + 1)
	w.retry_later(w.find("b1"), NOW + 7)
	assert_eq(w.write(TEST_PATH), OK, "zapis do pliku")
	var back := VerifyWait.read(TEST_PATH)
	assert_eq(back.entries.size(), 2, "oba ataki czekają po ponownym starcie")
	assert_eq(JSON.stringify(back.find("a1").body), JSON.stringify(_body("a1")), "ta sama treść żądania")
	assert_true(back.find("a1").body["loot"] is Array[int], "łup w liczbach całkowitych")
	var b := back.find("b1")
	assert_true(b.bot and b.bot_idx == 2 and b.fallen == 1, "wyprawa na bota 2")
	assert_eq(b.tries, 1, "liczba prób")
	assert_eq(b.next_unix, NOW + 7 + 10, "termin następnej próby")
	assert_eq(b.added_unix, NOW + 1, "czas dodania")
	assert_true(not b.body.has("destroyed"), "zamek-bot bez ruin")
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(w.to_dict()), "ten sam plik po odczycie")
	VerifyWait.clear(TEST_PATH)
	assert_true(VerifyWait.read(TEST_PATH).entries.is_empty(), "po usunięciu nic nie czeka")
	return true


## Zły plik albo zły wpis nie idzie na serwer; dobre wpisy z tego samego pliku zostają.
func test_invalid_file() -> bool:
	assert_true(VerifyWait.from_dict({"version": 99, "entries": []}).entries.is_empty(), "inna wersja")
	assert_true(VerifyWait.from_dict({"version": VerifyWait.VERSION, "entries": "x"}).entries.is_empty(),
			"wpisy nie listą")
	var good := VerifyWait.new()
	good.add(_body("ok"), false, -1, 0, NOW)
	var raw := good.to_dict()
	var entries := raw["entries"] as Array
	var bad_body := (entries[0] as Dictionary).duplicate(true)
	(bad_body["body"] as Dictionary)["loot"] = [1, -2, 3, 4]
	var no_id := (entries[0] as Dictionary).duplicate(true)
	(no_id["body"] as Dictionary)["attack_id"] = ""
	var bad_bot := (entries[0] as Dictionary).duplicate(true)
	bad_bot["bot_idx"] = "trzy"
	var bad_time := (entries[0] as Dictionary).duplicate(true)
	bad_time["added_unix"] = "wczoraj"
	entries.append_array([bad_body, no_id, bad_bot, bad_time, 7, {"body": {}}])
	var back := VerifyWait.from_dict(JSON.parse_string(JSON.stringify(raw)))
	assert_eq(back.entries.size(), 1, "zostaje tylko dobry wpis")
	assert_true(back.find("ok") != null, "dobry wpis")
	for i in 12:
		entries.append((good.to_dict()["entries"] as Array)[0])
	assert_eq(VerifyWait.from_dict(raw).entries.size(), 1, "ten sam atak w pliku liczy się raz")
	return true


## Wynik serwera zgodny z telefonem: potwierdzenie; inny wynik albo łup: poprawka; failed: bez łupu.
func test_outcome() -> bool:
	var w := VerifyWait.new()
	w.add(_body("a1", true, 60, [600, 240, 120, 18] as Array[int]), false, -1, 0, NOW)
	var e := w.find("a1")
	var same := {"status": AttackFinish.FINISHED, "result": _server(true, 60), "loot": [600, 240, 120, 18] as Array[int]}
	assert_eq(VerifyWait.outcome(e, same, ""), VerifyWait.Outcome.CONFIRMED, "zgodny wynik")
	var percent := {"status": AttackFinish.FINISHED, "result": _server(true, 70), "loot": [600, 240, 120, 18] as Array[int]}
	assert_eq(VerifyWait.outcome(e, percent, ""), VerifyWait.Outcome.CORRECTED, "inny procent")
	var lost := {"status": AttackFinish.FINISHED, "result": _server(false, 20), "loot": [0, 0, 0, 0] as Array[int]}
	assert_eq(VerifyWait.outcome(e, lost, ""), VerifyWait.Outcome.CORRECTED, "przegrana według serwera")
	var loot := {"status": AttackFinish.FINISHED, "result": _server(true, 60), "loot": [500, 240, 120, 18] as Array[int]}
	assert_eq(VerifyWait.outcome(e, loot, ""), VerifyWait.Outcome.CORRECTED, "inny łup")
	var ver := {"status": AttackFinish.VERIFYING, "result": _server(true, 60), "loot": [] as Array[int]}
	assert_eq(VerifyWait.outcome(e, ver, ""), VerifyWait.Outcome.WAIT, "dalej w weryfikacji")
	var gone := {"status": AttackFinish.FAILED, "result": null, "loot": [] as Array[int]}
	assert_eq(VerifyWait.outcome(e, gone, ""), VerifyWait.Outcome.LOST, "weryfikacja się nie udała")
	assert_eq(VerifyWait.outcome(e, {}, SupabaseClient.NETWORK_ERROR), VerifyWait.Outcome.WAIT, "bez sieci czeka")
	assert_eq(VerifyWait.outcome(e, {}, ClientVersion.UPDATE_REQUIRED_ERROR), VerifyWait.Outcome.WAIT,
			"przed aktualizacją czeka")
	assert_eq(VerifyWait.outcome(e, {}, "attack_expired"), VerifyWait.Outcome.DROPPED, "odmowa serwera")
	return true


## Bot odblokowuje się dopiero po wyniku serwera: pierwsza wygrana według serwera z kolejnym zamkiem kampanii.
func test_unlock_after_server() -> bool:
	var w := VerifyWait.new()
	w.add(_body("b1"), true, 2, 0, NOW)
	var e := w.find("b1")
	assert_true(VerifyWait.unlocks(e, true, 2), "wygrana z zamkiem 2 przy 2 zdobytych odblokowuje")
	assert_true(not VerifyWait.unlocks(e, false, 2), "przegrana według serwera nie odblokowuje")
	assert_true(not VerifyWait.unlocks(e, true, 3), "zamek już zdobyty")
	assert_true(not VerifyWait.unlocks(e, true, 1), "zamek poza postępem")
	w.add(_body("p1"), false, -1, 0, NOW)
	assert_true(not VerifyWait.unlocks(w.find("p1"), true, 0), "atak na gracza nie odblokowuje bota")
	w.add(_body("b9"), true, BotRoster.COUNT, 0, NOW)
	assert_true(not VerifyWait.unlocks(w.find("b9"), true, BotRoster.COUNT), "poza kampanią")
	assert_eq(VerifyWait.confirmed_message(e, true, 2), VerifyWait.CAPITULATION_PREFIX + BotRoster.title(3),
			"pierwsza wygrana: nazwa odblokowanego zamku bez „Odblokowany:”")
	assert_eq(VerifyWait.confirmed_message(e, false, 2), VerifyWait.CONFIRMED_MESSAGE, "bez odblokowania")
	assert_eq(VerifyWait.confirmed_message(w.find("b9"), true, BotRoster.COUNT), VerifyWait.CONFIRMED_MESSAGE,
			"poza kampanią")
	return true


## Teksty mieszczą się w pasku komunikatu (320 px, font 8 px) i w linii okna wyniku.
func test_texts_fit() -> bool:
	var line := ResultPanel.SIZE.x - 8
	for text: String in [VerifyWait.PENDING_NOTE, VerifyWait.BOT_PENDING_NOTE, VerifyWait.CORRECTED_NOTE]:
		assert_true(PixelFont.text_width(text) <= line, "„%s” w oknie wyniku" % text)
	for text: String in [VerifyWait.CONFIRMED_MESSAGE, VerifyWait.LOST_MESSAGE, VerifyWait.CORRECTED_NOTE]:
		assert_true(PixelFont.text_width(text) <= Hud.MESSAGE_MAX_WIDTH, "„%s” w pasku" % text)
	for i in BotRoster.COUNT:
		var text := VerifyWait.CAPITULATION_PREFIX + BotRoster.title(i)
		assert_true(PixelFont.text_width(text) <= Hud.MESSAGE_MAX_WIDTH, "„%s” w pasku" % text)
	return true


## Zaległy wynik wyprawy z pliku (#417): ta sama reguła odblokowania i ten sam komunikat co przy odpytaniu,
## a ponowne odblokowanie tego samego zamku nic nie daje (licznik już poszedł dalej).
func test_unlock_rule_for_resumed_bot() -> bool:
	assert_true(VerifyWait.unlocks_bot(2, true, 2), "wygrana z kolejnym zamkiem odblokowuje")
	assert_true(not VerifyWait.unlocks_bot(2, true, 3), "drugi raz ten sam zamek: bez podwójnego odblokowania")
	assert_true(not VerifyWait.unlocks_bot(2, false, 2), "przegrana według serwera")
	assert_true(not VerifyWait.unlocks_bot(-1, true, 0), "wynik bez numeru zamku (plik sprzed #417)")
	assert_true(not VerifyWait.unlocks_bot(BotRoster.COUNT, true, BotRoster.COUNT), "poza kampanią")
	assert_eq(VerifyWait.bot_message(2, true, 2), VerifyWait.CAPITULATION_PREFIX + BotRoster.title(3),
			"komunikat kapitulacji")
	assert_eq(VerifyWait.bot_message(2, true, 3), VerifyWait.CONFIRMED_MESSAGE, "bez odblokowania: potwierdzenie")
	var w := VerifyWait.new()
	w.add(_body("b1"), true, 2, 0, NOW)
	assert_eq(VerifyWait.confirmed_message(w.find("b1"), true, 2), VerifyWait.bot_message(2, true, 2),
			"odpytanie i zaległy wynik: ten sam komunikat")
	return true
