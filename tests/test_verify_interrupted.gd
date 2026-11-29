extends TestCase
## Raport porzuconego ataku (#431, ADR 0018 i 0023): atak z planem zatwierdzonym na serwerze czeka w pliku
## ataków w weryfikacji jako wpis bez wyniku z telefonu („przerwany”). Gdy bitwa skończy się zwyczajnie, wpis
## znika, a wynik idzie dawną drogą (PendingFinish). Gdy gra zgasła w trakcie bitwy, telefon pyta `finish_attack`
## w trybie samego statusu (`{"attack_id"}` bez wyniku) i dostaje verifying, finished, failed albo abandoned.

const TEST_PATH := "user://test_attack_verify_interrupted.json"
const NOW := 1_800_000_000
const ID := "0b6f6c1e-2b7a-4d8e-9c3f-5a1d2e3f4a5b"
const ID2 := "1c7a7d2f-3c8b-4e9f-8d4a-6b2e3f4a5b6c"


func _server(won: bool, percent: int) -> BattleResult:
	var r := BattleResult.new()
	r.won = won
	r.percent = percent
	r.stars = [percent > 0, percent >= 50, won] as Array[bool]
	return r


func _body(id: String) -> Dictionary:
	var r := _server(true, 60)
	r.loot = [600, 240, 120, 18] as Array[int]
	return AttackFinish.request(id, r, 2, [5, 3] as Array[int])


## Treść zapytania o sam status: tylko id ataku (bez wyniku, łupu, ocalałych i ruin).
func test_status_request() -> bool:
	assert_eq(AttackFinish.status_request(ID), {"attack_id": ID}, "samo id ataku")
	assert_true(not AttackFinish.status_request(ID).has("result"), "bez wyniku: tryb samego statusu")
	return true


## Odpowiedzi trybu samego statusu: verifying bez wyniku z telefonu, abandoned bez niczego, reszta jak dotąd.
func test_parse_status_mode() -> bool:
	var ver := AttackFinish.parse_response(JSON.parse_string('{"status":"verifying","result":null,"loot":null}'))
	assert_eq(ver["status"], AttackFinish.VERIFYING, "verifying bez wyniku z telefonu")
	assert_true(ver["result"] == null, "bez wyniku")
	assert_true((ver["loot"] as Array[int]).is_empty(), "bez łupu")
	var gone := AttackFinish.parse_response({"status": "abandoned"})
	assert_eq(gone["status"], AttackFinish.ABANDONED, "abandoned")
	assert_true(gone["result"] == null and (gone["loot"] as Array[int]).is_empty(), "abandoned bez wyniku i łupu")
	var fin := AttackFinish.parse_response(JSON.parse_string(
			'{"status":"finished","result":{"won":false,"percent":30,"stars":[true,false,false]},"loot":[10,0,0,0]}'))
	assert_eq(fin["status"], AttackFinish.FINISHED, "finished z wynikiem serwera")
	assert_eq((fin["result"] as BattleResult).percent, 30, "wynik serwera")
	# dawne zasady bez zmian: verifying bez pola wyniku albo ze złym wynikiem to odpowiedź niepełna
	assert_true(AttackFinish.parse_response({"status": "verifying"}).is_empty(), "verifying bez pola wyniku")
	assert_true(AttackFinish.parse_response({"status": "verifying", "result": 5}).is_empty(), "zły wynik")
	return true


## Klient przekazuje nowe statusy dalej (bez błędu), a 404 to odmowa serwera.
func test_client_passes_status_mode() -> bool:
	var c := SupabaseClient.new()
	c.fake_transport = true
	var got: Array = []
	c.attack_finished.connect(func(finish: Dictionary, error: String) -> void: got.append([finish, error]))
	c.handle_attack(SupabaseClient.AttackCall.FINISH, HTTPRequest.RESULT_SUCCESS, 200, '{"status":"abandoned"}')
	assert_eq(got[0][1], "", "abandoned to nie błąd")
	assert_eq((got[0][0] as Dictionary)["status"], AttackFinish.ABANDONED, "status abandoned")
	c.handle_attack(SupabaseClient.AttackCall.FINISH, HTTPRequest.RESULT_SUCCESS, 200,
			'{"status":"verifying","result":null,"loot":null}')
	assert_eq(got[1][1], "", "verifying bez wyniku to nie błąd")
	c.handle_attack(SupabaseClient.AttackCall.FINISH, HTTPRequest.RESULT_SUCCESS, 404,
			'{"error":"attack_not_found"}')
	assert_eq(got[2][1], "attack_not_found", "cudzy albo nieznany atak")
	c.free()
	return true


## Wpis przerwany: samo id ataku, bez wyniku z telefonu; próby według tego samego harmonogramu.
func test_add_interrupted() -> bool:
	var w := VerifyWait.new()
	w.add_interrupted(ID, true, 3, NOW)
	var e := w.find(ID)
	assert_true(e != null and e.interrupted, "wpis przerwany")
	assert_eq(e.body, AttackFinish.status_request(ID), "treść odpytania: tryb samego statusu")
	assert_true(e.bot and e.bot_idx == 3, "wyprawa na bota 3")
	assert_eq(e.fallen, 0, "poległych telefon nie zna")
	assert_true(e.claimed() == null, "bez wyniku z telefonu")
	assert_true(w.due(NOW + 4) == null and w.due(NOW + 5) != null, "pierwsza próba po 5 s")
	w.add_interrupted(ID2, false, 7, NOW)
	assert_eq(w.find(ID2).bot_idx, -1, "atak na gracza bez numeru bota")
	w.add_interrupted("", false, -1, NOW)
	assert_eq(w.entries.size(), 2, "pusty id nie trafia na listę")
	return true


## Zwykły koniec bitwy usuwa wpis przerwany (wynik idzie przez PendingFinish), a wpisu z wynikiem nie rusza.
func test_settle() -> bool:
	var w := VerifyWait.new()
	w.add_interrupted(ID, false, -1, NOW)
	assert_true(w.settle(ID), "bitwa skończona: wpis znika")
	assert_true(w.find(ID) == null, "nie ma wpisu")
	assert_true(not w.settle(ID), "drugi raz nic")
	w.add(_body(ID2), false, -1, 1, NOW)
	assert_true(not w.settle(ID2), "wpis z wynikiem z telefonu zostaje")
	assert_true(w.find(ID2) != null, "czeka dalej na weryfikację")
	# wynik w weryfikacji tego samego ataku zastępuje wpis przerwany
	w.add_interrupted(ID, false, -1, NOW)
	w.add(_body(ID), false, -1, 2, NOW + 1)
	assert_true(not w.find(ID).interrupted, "wpis z wynikiem zamiast przerwanego")
	return true


## Wpisy przerwane liczą się do limitu 8 i 24 h jak pozostałe.
func test_limits() -> bool:
	var w := VerifyWait.new()
	for i in 9:
		w.add_interrupted("%08d-0000-4000-8000-000000000000" % i, false, -1, NOW + i)
	assert_eq(w.entries.size(), VerifyWait.MAX_ENTRIES, "najwyżej 8 wpisów")
	assert_true(w.find("00000000-0000-4000-8000-000000000000") == null, "najstarszy znika")
	assert_true(w.prune(NOW + 1 + VerifyWait.TTL_S), "po dobie znikają")
	assert_eq(w.entries.size(), 7, "znika tylko wygasły")
	return true


## Plik: wpis przerwany przetrwa zamknięcie gry, a plik sprzed #431 (bez pola) czyta się jak dotąd.
func test_file_round_trip() -> bool:
	VerifyWait.clear(TEST_PATH)
	var w := VerifyWait.new()
	w.add_interrupted(ID, true, 2, NOW)
	w.add(_body(ID2), false, -1, 3, NOW + 1)
	w.retry_later(w.find(ID), NOW + 9)
	assert_eq(w.write(TEST_PATH), OK, "zapis")
	var back := VerifyWait.read(TEST_PATH)
	assert_eq(back.entries.size(), 2, "oba wpisy po ponownym starcie")
	var e := back.find(ID)
	assert_true(e.interrupted and e.bot and e.bot_idx == 2, "wpis przerwany z numerem bota")
	assert_eq(e.body, {"attack_id": ID}, "treść samego statusu")
	assert_eq(e.tries, 1, "liczba prób")
	assert_true(not back.find(ID2).interrupted, "wpis z wynikiem nie jest przerwany")
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(w.to_dict()), "ten sam plik po odczycie")
	# plik sprzed #431: wpisy bez pola `interrupted`
	var old := w.to_dict()
	var entries := old["entries"] as Array
	entries.remove_at(0)
	(entries[0] as Dictionary).erase("interrupted")
	var legacy := VerifyWait.from_dict(JSON.parse_string(JSON.stringify(old)))
	assert_eq(legacy.entries.size(), 1, "stary wpis się czyta")
	assert_true(not legacy.find(ID2).interrupted, "stary wpis: z wynikiem z telefonu")
	VerifyWait.clear(TEST_PATH)
	return true


## Zły wpis przerwany odpada: z wynikiem w treści, bez id, z polem nie-bool.
func test_invalid_interrupted() -> bool:
	var w := VerifyWait.new()
	w.add_interrupted(ID, false, -1, NOW)
	var raw := w.to_dict()
	var entries := raw["entries"] as Array
	var with_result := (entries[0] as Dictionary).duplicate(true)
	(with_result["body"] as Dictionary)["result"] = {"won": true}
	(with_result["body"] as Dictionary)["attack_id"] = ID2
	var no_id := (entries[0] as Dictionary).duplicate(true)
	no_id["body"] = {"attack_id": ""}
	var bad_flag := (entries[0] as Dictionary).duplicate(true)
	bad_flag["interrupted"] = "tak"
	(bad_flag["body"] as Dictionary)["attack_id"] = "2d8b8e3a-4d9c-4fa0-9e5b-7c3f4a5b6c7d"
	entries.append_array([with_result, no_id, bad_flag])
	var back := VerifyWait.from_dict(JSON.parse_string(JSON.stringify(raw)))
	assert_eq(back.entries.size(), 1, "zostaje tylko dobry wpis")
	assert_true(back.find(ID) != null, "dobry wpis przerwany")
	# stary klient (bez #431) nie wyśle wpisu przerwanego: jego treść nie jest pełnym wynikiem
	assert_true(not PendingFinish.valid_body((entries[0] as Dictionary)["body"] as Dictionary),
			"treść bez wyniku nie przechodzi dawnej walidacji")
	return true


## Co zrobić z odpowiedzią na wpis przerwany.
func test_outcome() -> bool:
	var w := VerifyWait.new()
	w.add_interrupted(ID, false, -1, NOW)
	var e := w.find(ID)
	var none: Array[int] = []
	var ver := {"status": AttackFinish.VERIFYING, "result": null, "loot": none}
	assert_eq(VerifyWait.outcome(e, ver, ""), VerifyWait.Outcome.WAIT, "verifying: czeka")
	var fin := {"status": AttackFinish.FINISHED, "result": _server(true, 80), "loot": [100, 50, 0, 7] as Array[int]}
	assert_eq(VerifyWait.outcome(e, fin, ""), VerifyWait.Outcome.RESOLVED, "finished: serwer dokończył bitwę")
	var lost := {"status": AttackFinish.FAILED, "result": null, "loot": none}
	assert_eq(VerifyWait.outcome(e, lost, ""), VerifyWait.Outcome.LOST, "failed: bez łupu")
	var gone := {"status": AttackFinish.ABANDONED, "result": null, "loot": none}
	assert_eq(VerifyWait.outcome(e, gone, ""), VerifyWait.Outcome.ABANDONED, "abandoned: bitwa przerwana")
	assert_eq(VerifyWait.outcome(e, {}, SupabaseClient.NETWORK_ERROR), VerifyWait.Outcome.WAIT, "bez sieci")
	assert_eq(VerifyWait.outcome(e, {}, "attack_not_found"), VerifyWait.Outcome.DROPPED, "odmowa")
	# wpis z wynikiem z telefonu dalej porównuje wynik (ADR 0023)
	w.add(_body(ID2), false, -1, 0, NOW)
	var same := {"status": AttackFinish.FINISHED, "result": _server(true, 60),
			"loot": [600, 240, 120, 18] as Array[int]}
	assert_eq(VerifyWait.outcome(w.find(ID2), same, ""), VerifyWait.Outcome.CONFIRMED, "zwykły wpis: potwierdzenie")
	return true


## Odblokowanie bota idzie za wynikiem serwera, jak przy poprawce (ADR 0023).
func test_resolved_unlock() -> bool:
	var w := VerifyWait.new()
	w.add_interrupted(ID, true, 2, NOW)
	var e := w.find(ID)
	assert_true(VerifyWait.unlocks(e, true, 2), "wygrana według serwera odblokowuje")
	assert_true(not VerifyWait.unlocks(e, false, 2), "przegrana według serwera nie")
	return true


## Teksty mieszczą się w oknie wyniku i w pasku komunikatu.
func test_texts_fit() -> bool:
	assert_true(PixelFont.text_width(VerifyWait.RESOLVED_NOTE) <= ResultPanel.SIZE.x - 8, "dopisek w oknie wyniku")
	for text: String in [VerifyWait.ABANDONED_MESSAGE, VerifyWait.LOST_MESSAGE]:
		assert_true(PixelFont.text_width(text) <= Hud.MESSAGE_MAX_WIDTH, "„%s” w pasku" % text)
	assert_eq(VerifyWait.RESOLVED_NOTE, "Kronikarz dokończył bitwę pod Twoją nieobecność", "tekst właścicielki")
	assert_eq(VerifyWait.ABANDONED_MESSAGE, "Bitwa przerwana: bez łupu", "tekst właścicielki")
	return true


## Spóźniona odpowiedź startu wyprawy (#457): bitwa poszła lokalnie, ale serwer ma atak z zatwierdzonym planem
## i rozstrzygnie go sam, więc wpis przerwany powstaje także wtedy. Bez planu, id albo z błędem: nic.
func test_late_bot_start() -> bool:
	var w := VerifyWait.new()
	var start := {"id": ID, "bot_idx": 4, "plan": [], "battle_seed": 7}
	assert_true(w.add_late_bot(start, "", NOW), "odpowiedź z planem: wpis")
	var e := w.find(ID)
	assert_true(e != null and e.interrupted and e.bot and e.bot_idx == 4, "wpis przerwany z botem")
	assert_true(not w.add_late_bot({"id": ID2, "bot_idx": 4}, "", NOW), "bez planu: serwer nie rozstrzygnie")
	assert_true(not w.add_late_bot({"id": ID2, "bot_idx": 4, "plan": []}, AttackStart.BOT_LOCKED, NOW), "błąd startu")
	assert_true(not w.add_late_bot({"bot_idx": 4, "plan": []}, "", NOW), "bez id")
	assert_true(not w.add_late_bot({"id": ID2, "plan": []}, "", NOW), "bez numeru bota")
	assert_eq(w.entries.size(), 1, "tylko jeden wpis")
	return true
