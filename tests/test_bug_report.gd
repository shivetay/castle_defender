extends TestCase
## Zgłoszenia błędów od graczy (#452, ADR 0056): czyszczenie i walidacja opisu, kategorie, ciało RPC z kontekstem,
## wyniki odpowiedzi (limit, brak sieci, odmowa), wysyłka w kliencie i formularz w Ustawieniach (ekran Konto).

const MIGRATION := "res://supabase/migrations/20261202160000_bug_reports.sql"
const SESSION := "user://test_bug_report_session.json"
const SYNC := "user://test_bug_report_sync.json"


func test_clean_description() -> bool:
	assert_eq(BugReport.clean_description("  Zamek\nznika\t "), "Zamek znika", "znaki sterujące na spacje, brzegi obcięte")
	assert_eq(BugReport.clean_description("x".repeat(600)).length(), BugReport.DESCRIPTION_MAX, "do 500 znaków")
	assert_true(not BugReport.is_valid("   krótki  "), "poniżej 10 znaków")
	assert_true(BugReport.is_valid("Zamek znika po bitwie"), "dość długi opis")
	return true


func test_categories_cycle() -> bool:
	assert_eq(BugReport.CATEGORIES[0], "other", "domyślnie inne")
	var seen: Array[String] = []
	var c: String = BugReport.CATEGORIES[0]
	for i in BugReport.CATEGORIES.size():
		seen.append(c)
		c = BugReport.next_category(c)
	assert_eq(c, BugReport.CATEGORIES[0], "po wszystkich wraca do pierwszej")
	assert_eq(seen.size(), BugReport.CATEGORIES.size(), "każda raz")
	assert_eq(BugReport.next_category("nieznana"), BugReport.CATEGORIES[0], "nieznana zaczyna od pierwszej")
	for cat: String in BugReport.CATEGORIES:
		assert_true(BugReport.CATEGORY_LABELS.has(cat), "etykieta %s" % cat)
	return true


func test_request_has_only_form_and_context() -> bool:
	var body := BugReport.request(" Zamek znika po bitwie ", "battle", "pl", BugReport.MODE_BATTLE, "0.9.1", "Android")
	assert_eq(body, {
		"p_description": "Zamek znika po bitwie",
		"p_category": "battle",
		"p_game_version": "0.9.1",
		"p_platform": "Android",
		"p_language": "pl",
		"p_mode": "battle",
	}, "opis, kategoria i kontekst, bez gracza, seeda i statusu")
	var odd := BugReport.request("Zamek znika po bitwie", "cheat", "de", "admin", "0.9.1", "Android")
	assert_eq(odd["p_category"], "other", "zła kategoria na inne")
	assert_eq(odd["p_language"], "pl", "zły język na polski")
	assert_eq(odd["p_mode"], BugReport.MODE_BUILD, "zły tryb na budowę")
	assert_eq(BugReport.language_code(1), "en", "drugi język to angielski")
	assert_eq(BugReport.language_code(9), "en", "indeks poza zakresem przycięty")
	return true


func test_result_of_response() -> bool:
	var ok := HTTPRequest.RESULT_SUCCESS
	assert_eq(BugReport.result_of(ok, 200, "true"), BugReport.Result.OK, "2xx")
	assert_eq(BugReport.result_of(HTTPRequest.RESULT_CANT_CONNECT, 0, ""), BugReport.Result.OFFLINE, "bez sieci")
	assert_eq(BugReport.result_of(ok, 503, ""), BugReport.Result.OFFLINE, "błąd serwera")
	assert_eq(BugReport.result_of(ok, 400, JSON.stringify({"code": "P0001", "message": "rate_limited"})),
			BugReport.Result.LIMITED, "limit z PostgREST")
	assert_eq(BugReport.result_of(ok, 400, JSON.stringify({"code": "P0001", "message": "bad_description"})),
			BugReport.Result.REJECTED, "odmowa")
	assert_eq(BugReport.result_of(ok, 400, "<html>"), BugReport.Result.REJECTED, "zła odpowiedź")
	for r: int in BugReport.MESSAGES:
		assert_true(PixelFont.text_width(BugReport.message(r)) <= 320, "komunikat %d mieści się w 320 px" % r)
	return true


func _online_client() -> SupabaseClient:
	SupabaseSession.clear(SESSION)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION, SYNC)
	net.fake_transport = true
	return net


func test_client_sends_one_report_at_a_time() -> bool:
	var net := _online_client()
	var body := BugReport.request("Zamek znika po bitwie", "battle", "pl", BugReport.MODE_BUILD)
	var got: Array[int] = []
	net.bug_report_sent.connect(func(r: int) -> void: got.append(r))
	assert_true(not net.send_bug_report(body), "bez sesji nic nie idzie")
	assert_eq(net.bug_requests.size(), 0, "nic nie czeka w kolejce")
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000000452", "is_anonymous": true},
	}))
	assert_true(net.send_bug_report(body), "online zgłoszenie idzie")
	assert_eq(net.bug_requests[0]["path"], BugReport.PATH, "RPC submit_bug_report")
	assert_eq(net.bug_requests[0]["body"], body, "ciało bez zmian")
	assert_true(net.is_bug_report_pending(), "w drodze")
	assert_true(not net.send_bug_report(body), "drugie czeka na odpowiedź")
	net.handle_bug_report(HTTPRequest.RESULT_SUCCESS, 400, JSON.stringify({"message": "rate_limited"}))
	assert_eq(got, [BugReport.Result.LIMITED] as Array[int], "wynik w sygnale")
	assert_true(not net.is_bug_report_pending(), "po odpowiedzi wolne")
	net.free()
	SupabaseSession.clear(SESSION)
	SaveGame.delete(SYNC)
	return true


func test_settings_form_flow() -> bool:
	var panel := SettingsPanel.new()
	var sent: Array[String] = []
	panel.bug_report_submitted.connect(func(d: String, c: String) -> void: sent.append(c + ":" + d))
	assert_true(SettingsPanel.targets(SettingsPanel.Screen.ACCOUNT).has(SettingsPanel.Target.BUG_REPORT),
			"wejście na ekranie Konto")
	panel.screen = SettingsPanel.Screen.ACCOUNT
	panel.activate(SettingsPanel.Target.BUG_REPORT)
	assert_eq(panel.screen, SettingsPanel.Screen.BUG_REPORT, "formularz")
	assert_eq(panel.hint, SettingsPanel.BUG_PRIVACY, "ostrzeżenie o danych osobowych")
	panel.activate(SettingsPanel.Target.BUG_CATEGORY)
	assert_eq(panel.bug_category, BugReport.CATEGORIES[1], "rodzaj przełączony")
	assert_eq(panel.label(SettingsPanel.Target.BUG_CATEGORY), "Rodzaj: Awaria", "etykieta rodzaju")
	panel.bug_text = "krótko"
	panel.activate(SettingsPanel.Target.BUG_SEND)
	assert_eq(sent.size(), 0, "za krótki opis nie idzie")
	assert_eq(panel.hint, BugReport.message(BugReport.Result.TOO_SHORT), "komunikat o długości")
	panel.bug_text = " Gra zamyka się przy rekrutacji "
	panel.activate(SettingsPanel.Target.BUG_SEND)
	assert_eq(sent, ["crash:Gra zamyka się przy rekrutacji"] as Array[String], "sygnał z czystym opisem")
	assert_true(panel.bug_busy, "w drodze")
	panel.activate(SettingsPanel.Target.BUG_SEND)
	assert_eq(sent.size(), 1, "drugi raz nie wysyła")
	panel.show_bug_result(BugReport.Result.OFFLINE)
	assert_eq(panel.screen, SettingsPanel.Screen.BUG_REPORT, "bez sieci formularz zostaje")
	assert_eq(panel.bug_text, " Gra zamyka się przy rekrutacji ", "opis zostaje")
	panel.activate(SettingsPanel.Target.BUG_SEND)
	panel.show_bug_result(BugReport.Result.OK)
	assert_eq(panel.screen, SettingsPanel.Screen.ACCOUNT, "po wysłaniu powrót na Konto")
	assert_eq(panel.bug_text, "", "opis wyczyszczony")
	assert_eq(panel.bug_category, BugReport.CATEGORIES[0], "rodzaj od nowa")
	assert_eq(panel.hint, BugReport.message(BugReport.Result.OK), "podziękowanie")
	panel.free()
	return true


func test_form_layout_fits() -> bool:
	var view := Vector2(320, 180)
	var rects := SettingsPanel.button_rects(view, SettingsPanel.Screen.BUG_REPORT)
	assert_eq(rects.size(), SettingsPanel.targets(SettingsPanel.Screen.BUG_REPORT).size(), "prostokąt na cel")
	for i in rects.size():
		assert_true(rects[i].size.x >= 12 and rects[i].size.y >= 12, "cel dotyku co najmniej 12×12")
		assert_true(rects[i].position.x >= 16 and rects[i].end.x <= view.x - 16, "z dala od krawędzi")
		for j in range(i + 1, rects.size()):
			assert_true(not rects[i].intersects(rects[j]), "cele się nie nakładają")
	# licznik pod polem nie wchodzi na Wyślij, a okienko z podpowiedzią kończy się nad stopką
	var field := SettingsPanel.bug_field_rect(view)
	var send := SettingsPanel.target_rect(view, SettingsPanel.Screen.BUG_REPORT, SettingsPanel.Target.BUG_SEND)
	assert_true(field.end.y + 1 + PixelFont.LINE <= send.position.y, "licznik nad Wyślij")
	assert_true(SettingsPanel.box_rect(view, SettingsPanel.Screen.BUG_REPORT).end.y <= view.y - SettingsPanel.FOOTER_Y, "okienko nad stopką")
	assert_true(SettingsPanel.box_rect(view, SettingsPanel.Screen.ACCOUNT).end.y <= view.y - SettingsPanel.FOOTER_Y, "ekran Konto nad stopką")
	var long := "słowo ".repeat(100)
	assert_eq(SettingsPanel.bug_lines(long).size(), SettingsPanel.BUG_FIELD_LINES, "w polu ostatnie 4 linie")
	for line in SettingsPanel.bug_lines(long):
		assert_true(PixelFont.text_width(line) <= int(SettingsPanel.BUG_FIELD_SIZE.x) - 6, "linia mieści się w polu")
	assert_eq(SettingsPanel.bug_counter(" abc "), "3/500", "licznik znaków")
	for text: String in [SettingsPanel.BUG_PRIVACY, SettingsPanel.BUG_PLACEHOLDER, "Rodzaj: Awaria"]:
		assert_true(PixelFont.text_width(text) <= int(SettingsPanel.BUTTON_SIZE.x) * 2, "tekst %s krótki" % text)
	assert_true(PixelFont.text_width("Rodzaj: Awaria") <= int(SettingsPanel.BUTTON_SIZE.x) - 4, "rodzaj w przycisku")
	return true


## Granice klienta zgadzają się z migracją.
func test_limits_match_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("DESCRIPTION_MIN = %d, DESCRIPTION_MAX = %d" % [BugReport.DESCRIPTION_MIN,
			BugReport.DESCRIPTION_MAX]), "długość opisu")
	assert_true(sql.contains("between 1 and %d)" % BugReport.DESCRIPTION_MAX), "CHECK opisu")
	for cat: String in BugReport.CATEGORIES:
		assert_true(sql.contains("'%s'" % cat), "kategoria %s w bazie" % cat)
	for code: String in BugReport.LANGUAGE_CODES:
		assert_true(sql.contains("'%s'" % code), "język %s w bazie" % code)
	for mode: String in [BugReport.MODE_MENU, BugReport.MODE_BUILD, BugReport.MODE_BATTLE]:
		assert_true(sql.contains("'%s'" % mode), "tryb %s w bazie" % mode)
	assert_true(sql.contains(BugReport.PATH.get_file()), "nazwa RPC")
	return true
