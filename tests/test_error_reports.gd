extends TestCase
## Raporty błędów z gry (#500, ADR 0048): kolejka z deduplikacją, przycinanie, czyszczenie danych, limit kolejki
## i paczki, powrót paczki bez sieci, logger (rodzaje, wyciszenie przy wysyłce, wyłączenie) i wysyłka w kliencie.

const MIGRATION := "res://supabase/migrations/20261202090000_client_errors.sql"
const SESSION := "user://test_error_reports_session.json"
const SYNC := "user://test_error_reports_sync.json"


func test_same_error_bumps_count() -> bool:
	var q := ErrorReports.new()
	assert_true(q.add(Logger.ERROR_TYPE_SCRIPT, "Nonexistent function", "res://a.gd:1 @ f"), "pierwszy wpis")
	q.add(Logger.ERROR_TYPE_SCRIPT, "Nonexistent function", "res://a.gd:1 @ f")
	q.add(Logger.ERROR_TYPE_SCRIPT, "Nonexistent function", "res://a.gd:2 @ f")
	q.add(Logger.ERROR_TYPE_ERROR, "Nonexistent function", "res://a.gd:1 @ f")
	assert_eq(q.size(), 3, "inny stos albo rodzaj to osobny wpis")
	assert_eq(q.entries()[0].count, 2, "powtórka zwiększa licznik")
	return true


func test_skips_warnings_and_empty() -> bool:
	var q := ErrorReports.new()
	assert_true(not q.add(Logger.ERROR_TYPE_WARNING, "ostrzeżenie"), "ostrzeżeń nie zbieramy")
	assert_true(not q.add(Logger.ERROR_TYPE_ERROR, "   "), "pusty komunikat pomijany")
	assert_true(q.add(Logger.ERROR_TYPE_SHADER, "shader"), "shader zbieramy")
	assert_eq(q.entries()[0].kind, "shader", "nazwa rodzaju jak w bazie")
	return true


func test_trims_fields_and_count() -> bool:
	var q := ErrorReports.new()
	q.add(Logger.ERROR_TYPE_ERROR, "m".repeat(500), "s".repeat(3000), 999_999)
	var e: ErrorReports.Entry = q.entries()[0]
	assert_eq(e.message.length(), ErrorReports.MESSAGE_MAX, "komunikat przycięty")
	assert_eq(e.stack.length(), ErrorReports.STACK_MAX, "stos przycięty")
	assert_eq(e.count, ErrorReports.COUNT_MAX, "licznik obcięty")
	return true


func test_queue_drops_oldest() -> bool:
	var q := ErrorReports.new()
	for i in ErrorReports.QUEUE_MAX + 5:
		q.add(Logger.ERROR_TYPE_ERROR, "błąd %d" % i)
	assert_eq(q.size(), ErrorReports.QUEUE_MAX, "kolejka nie rośnie ponad limit")
	assert_eq(q.entries()[0].message, "błąd 5", "najstarsze odpadły")
	q.add(Logger.ERROR_TYPE_ERROR, "błąd 0")
	assert_eq(q.entries()[-1].message, "błąd 0", "odpadły wpis wraca jako nowy")
	return true


func test_batch_limit_and_restore() -> bool:
	var q := ErrorReports.new()
	for i in 25:
		q.add(Logger.ERROR_TYPE_ERROR, "błąd %d" % i)
	var batch := q.take_batch()
	assert_eq(batch.size(), ErrorReports.BATCH_MAX, "paczka do 20 wpisów")
	assert_eq(q.size(), 5, "reszta czeka")
	q.add(Logger.ERROR_TYPE_ERROR, "błąd 0")
	q.restore(batch)
	assert_eq(q.size(), 25, "paczka wróciła, powtórka sklejona z nią")
	assert_eq(q.entries()[0].message, "błąd 0", "paczka na początku kolejki")
	assert_eq(q.entries()[0].count, 2, "licznik powtórki doliczony do paczki")
	return true


func test_scrub_removes_secrets() -> bool:
	var text := "token eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.abcdEFGH od jan.kowalski@example.com " \
			+ "w /data/user/0/com.shivetay.dunhold/files/x.json klucz 0123456789abcdef0123456789abcdef01 " \
			+ "C:\\Users\\Jan\\AppData\\x.txt, plik res://scripts/main.gd i user://save.json"
	var out := ErrorReports.scrub(text)
	for secret: String in ["eyJ", "kowalski", "example.com", "/data/user", "0123456789abcdef", "Users", "Jan"]:
		assert_true(not out.contains(secret), "wycięte: %s" % secret)
	assert_true(out.contains("res://scripts/main.gd"), "ścieżka res:// zostaje")
	assert_true(out.contains("user://save.json"), "ścieżka user:// zostaje")
	assert_eq(ErrorReports.scrub("Invalid call. Nonexistent function 'foo' in base 'Nil'."),
			"Invalid call. Nonexistent function 'foo' in base 'Nil'.", "zwykły komunikat bez zmian")
	return true


func test_request_is_scrubbed() -> bool:
	var q := ErrorReports.new()
	q.add(Logger.ERROR_TYPE_SCRIPT, "błąd dla a@b.pl", "res://a.gd:3 @ f")
	q.add(Logger.ERROR_TYPE_ERROR, "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ")
	var body := ErrorReports.request(q.take_batch(), "0.9.1", "Android")
	var errors: Array = body["errors"]
	assert_eq(errors.size(), 2, "dwa wpisy")
	assert_eq(errors[0], {"kind": "script", "message": "błąd dla […]", "stack": "res://a.gd:3 @ f", "count": 1},
			"wpis w kształcie z migracji")
	assert_eq(errors[1]["message"], "[…]", "sam token zamieniony")
	assert_eq(body["version"], "0.9.1", "wersja")
	assert_eq(body["platform"], "Android", "platforma")
	return true


func test_message_and_stack_from_logger_args() -> bool:
	assert_eq(ErrorReports.message_of("p_index < 0", "Indeks poza zakresem"), "Indeks poza zakresem", "opis ma pierwszeństwo")
	assert_eq(ErrorReports.message_of("Nonexistent function", ""), "Nonexistent function", "bez opisu kod")
	assert_eq(ErrorReports.stack_of("_ready", "res://scripts/main.gd", 12, [] as Array[ScriptBacktrace]),
			"res://scripts/main.gd:12 @ _ready", "miejsce błędu")
	assert_eq(ErrorReports.stack_of("", "", 0, [] as Array[ScriptBacktrace]), "", "bez miejsca pusty stos")
	return true


func test_version_and_platform_format() -> bool:
	var v := ErrorReports.game_version()
	var r := RegEx.new()
	r.compile("^[0-9A-Za-z.+-]{1,32}$")
	assert_true(r.search(v) != null, "wersja w formacie serwera: %s" % v)
	r.compile("^[A-Za-z0-9 ._-]{1,32}$")
	assert_true(r.search(ErrorReports.platform()) != null, "platforma w formacie serwera")
	return true


func test_logger_kinds_mute_and_disable() -> bool:
	var log := ErrorLogger.new()
	log.record(Logger.ERROR_TYPE_SCRIPT, "skrypt", "res://a.gd", 4)
	log.record(Logger.ERROR_TYPE_WARNING, "ostrzeżenie")
	assert_eq(log.pending(), 1, "ostrzeżenie pominięte")
	log.muted = true
	log.record(Logger.ERROR_TYPE_ERROR, "błąd przy wysyłce")
	log.muted = false
	assert_eq(log.pending(), 1, "błąd przy wysyłce nie wraca do kolejki")
	var batch := log.take_batch()
	assert_eq(batch[0].stack, "res://a.gd:4 @ f", "stos z miejsca błędu")
	log.restore(batch)
	assert_eq(log.pending(), 1, "paczka wraca")
	log.set_enabled(false)
	assert_eq(log.pending(), 0, "wyłączenie czyści kolejkę")
	log.record(Logger.ERROR_TYPE_ERROR, "po wyłączeniu")
	log.restore(batch)
	assert_eq(log.pending(), 0, "wyłączony logger nic nie zbiera ani nie przyjmuje")
	return true


func _online_client() -> SupabaseClient:
	SupabaseSession.clear(SESSION)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION, SYNC)
	net.fake_transport = true
	return net


func _connect(net: SupabaseClient) -> void:
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000000500", "is_anonymous": true},
	}))


func _cleanup(net: SupabaseClient) -> void:
	net.free()
	SupabaseSession.clear(SESSION)
	SaveGame.delete(SYNC)


func test_client_sends_batch_and_restores_on_network_error() -> bool:
	var net := _online_client()
	var log := ErrorLogger.new()
	net.error_logger = log
	log.record(Logger.ERROR_TYPE_SCRIPT, "błąd")
	assert_true(not net.send_errors(), "bez sesji nic nie idzie")
	assert_eq(log.pending(), 1, "paczka czeka bez sieci")
	_connect(net)
	assert_true(net.send_errors(), "online paczka idzie")
	assert_eq(net.error_requests.size(), 1, "jedno żądanie")
	assert_eq(net.error_requests[0]["path"], ErrorReports.PATH, "Edge Function client_errors")
	assert_true(not net.send_errors(), "druga paczka czeka na odpowiedź")
	net.handle_errors(HTTPRequest.RESULT_CANT_CONNECT, 0)
	assert_eq(log.pending(), 1, "bez sieci paczka wraca")
	assert_true(net.send_errors(), "ponowienie")
	net.handle_errors(HTTPRequest.RESULT_SUCCESS, 200)
	assert_eq(log.pending(), 0, "po zapisie kolejka pusta")
	log.record(Logger.ERROR_TYPE_ERROR, "zły")
	net.send_errors()
	net.handle_errors(HTTPRequest.RESULT_SUCCESS, 400)
	assert_eq(log.pending(), 0, "odrzucona paczka przepada")
	assert_true(not net.send_errors(), "pusta kolejka: nic nie idzie")
	_cleanup(net)
	return true


func test_flush_sends_errors() -> bool:
	var net := _online_client()
	var log := ErrorLogger.new()
	net.error_logger = log
	_connect(net)
	net.sent_requests.clear()
	log.record(Logger.ERROR_TYPE_ERROR, "przy wyjściu")
	net.flush()
	assert_eq(net.error_requests.size(), 1, "wyjście z gry wysyła paczkę od razu")
	_cleanup(net)
	return true


func test_settings_toggle_on_account_screen() -> bool:
	var panel := SettingsPanel.new()
	var got: Array[bool] = []
	panel.error_reports_changed.connect(func(on: bool) -> void: got.append(on))
	assert_true(SettingsPanel.targets(SettingsPanel.Screen.ACCOUNT).has(SettingsPanel.Target.ERROR_REPORTS),
			"przełącznik na ekranie konta")
	panel.screen = SettingsPanel.Screen.ACCOUNT
	assert_eq(panel.label(SettingsPanel.Target.ERROR_REPORTS), SettingsPanel.ERROR_REPORTS_ON, "domyślnie wł.")
	panel.activate(SettingsPanel.Target.ERROR_REPORTS)
	assert_eq(got, [false] as Array[bool], "sygnał z nowym stanem")
	assert_eq(panel.label(SettingsPanel.Target.ERROR_REPORTS), SettingsPanel.ERROR_REPORTS_OFF, "etykieta wył.")
	var view := Vector2(320, 180)
	for r in SettingsPanel.button_rects(view, SettingsPanel.Screen.ACCOUNT):
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_true(PixelFont.text_width(SettingsPanel.ERROR_REPORTS_NOTE) <= 320, "podpowiedź mieści się w 320 px")
	assert_true(PixelFont.text_width(SettingsPanel.ERROR_REPORTS_OFF) <= int(SettingsPanel.BUTTON_SIZE.x) - 4,
			"etykieta mieści się w przycisku")
	panel.free()
	return true


func test_profile_keeps_setting_as_device_key() -> bool:
	var path := "user://test_error_reports_profile.json"
	SaveGame.delete(path)
	assert_true(PlayerProfile.read_error_reports(path), "domyślnie włączone")
	PlayerProfile.write_error_reports(path, false)
	assert_true(not PlayerProfile.read_error_reports(path), "zapisane wyłączenie")
	PlayerProfile.reset_account(path)
	assert_true(not PlayerProfile.read_error_reports(path), "ustawienie telefonu zostaje po utracie konta")
	SaveGame.delete(path)
	return true


## Granice klienta zgadzają się z migracją (znaczniki w komentarzach i w CHECK).
func test_limits_match_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("BATCH_MAX = %d" % ErrorReports.BATCH_MAX), "paczka")
	assert_true(sql.contains("MESSAGE_MAX = %d, STACK_MAX = %d, COUNT_MAX = %d" % [ErrorReports.MESSAGE_MAX,
			ErrorReports.STACK_MAX, ErrorReports.COUNT_MAX]), "pola")
	assert_true(sql.contains("between 1 and %d)" % ErrorReports.MESSAGE_MAX), "CHECK komunikatu")
	assert_true(sql.contains("<= %d)" % ErrorReports.STACK_MAX), "CHECK stosu")
	for kind: String in ErrorReports.KINDS.values():
		assert_true(sql.contains("'%s'" % kind), "rodzaj %s w bazie" % kind)
	return true
