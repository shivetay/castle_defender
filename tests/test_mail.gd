extends TestCase
## Poczta władcy (#411, ADR 0025): skrzynka z serwera (niezaufana: tekst ze znaków fontu, długości, nagrody
## w granicach, najwyżej 30 wiadomości), zwój nowych wiadomości, stan wierszy i odbioru, układ panelu na ekranie
## 320×180, odpowiedzi w kliencie (skrzynka, odbiór, kolejka odczytów) i liczby z migracji `*_mail.sql`.

const MIGRATION := "res://supabase/migrations/20261128210000_mail.sql"
const NOW_ISO := "2026-11-28T12:00:00.000000+00:00"


func _row(id: int, title: String, reward: Variant = null, read: bool = false, claimed: bool = false) -> Dictionary:
	return {"id": id, "title": title, "body": "Treść %d" % id, "reward": reward,
			"created_at": NOW_ISO, "expires_at": "2026-12-01T12:00:00+00:00",
			"read_at": NOW_ISO if read else null, "claimed_at": NOW_ISO if claimed else null, "server_now": NOW_ISO}


func test_inbox_parsing_and_limits() -> bool:
	var rows := [
		_row(3, "Dar", [300, 0, 0, 40]),
		_row(2, "Ogłoszenie", null, true),
		_row(1, "Za dużo", [99999, -5, 7, 9000]),
		_row(0, "Złe id"),
		_row(4, "", null),
		_row(5, "Pusta nagroda", [0, 0, 0, 0]),
		_row(6, "Zła nagroda", [1, 2]),
		"nie wiersz",
	]
	var list := MailNet.parse_inbox(rows)
	assert_eq(list.size(), 5, "wiadomości z dobrym id i tekstem, w kolejności serwera")
	assert_eq(list[0].reward, [300, 0, 0, 40] as Array[int], "nagroda")
	assert_eq(list[0].left_ms, 3 * 24 * 3600 * 1000, "wygasa za 3 doby według serwera")
	assert_true(list[1].read and not list[1].has_reward(), "przeczytane ogłoszenie bez nagrody")
	assert_eq(list[2].reward, [MailNet.RES_MAX, 0, 7, MailNet.GOLD_MAX] as Array[int], "nagroda przycięta do granic")
	assert_true(not list[3].has_reward(), "pusta nagroda to brak nagrody")
	assert_true(not list[4].has_reward(), "zła długość nagrody to brak nagrody")
	var many := []
	for i in 40:
		many.append(_row(i + 1, "W %d" % i))
	assert_eq(MailNet.parse_inbox(many).size(), MailNet.INBOX_MAX, "najwyżej 30 wiadomości")
	assert_eq(MailNet.parse_inbox({"error": "x"}).size(), 0, "zła odpowiedź: pusto")
	return true


func test_text_from_panel_is_safe() -> bool:
	assert_eq(MailNet.safe_text("  Witaj   władco!  ", 24), "Witaj władco!", "pojedyncze spacje, polskie litery")
	assert_eq(MailNet.safe_text("Dar @0 ♥", 24), "Dar ?0 ?", "znak ikony i nieznane znaki jako ?")
	assert_eq(MailNet.safe_text("x".repeat(300), MailNet.BODY_MAX).length(), MailNet.BODY_MAX, "treść do 240")
	assert_eq(MailNet.safe_text(12, 24), "", "nie tekst")
	var m := MailNet.message_from(_row(1, "Bardzo długi tytuł wiadomości z panelu"))
	assert_eq(m.title.length(), MailNet.TITLE_MAX, "tytuł do 24")
	return true


## Listy serwera z wersją EN (`*_mail_english.sql`): po angielsku tytuł i treść EN, po polsku polskie; list bez EN
## (z panelu) zostaje jak jest; polski tytuł zostaje kluczem do rozpoznania listu (draft).
func test_english_letters() -> bool:
	var row := _row(1, RulerNet.DRAFT_TITLE)
	row["title_en"] = "Ruler draft"
	row["body_en"] = "You are in the top 4"
	Lang.load_translations()
	Lang.locale = "en"
	var en := MailNet.message_from(row)
	var panel := MailNet.message_from(_row(2, "Od właścicielki"))
	var bad := row.duplicate()
	bad["body_en"] = 5
	var half := MailNet.message_from(bad)
	Lang.locale = "pl"
	var pl := MailNet.message_from(row)
	assert_eq([en.title, en.body], ["Ruler draft", "You are in the top 4"], "po angielsku wersja EN")
	assert_true(RulerNet.is_draft_letter(en), "draft rozpoznany po polskim tytule także po angielsku")
	assert_eq([pl.title, pl.body], [RulerNet.DRAFT_TITLE, "Treść 1"], "po polsku bez zmian")
	assert_eq(panel.title, "Od właścicielki", "list z panelu bez wersji EN")
	assert_eq(half.title, RulerNet.DRAFT_TITLE, "zła treść EN: cały list po polsku")
	return true


func test_news_and_row_states() -> bool:
	var list := MailNet.parse_inbox([
		_row(1, "Info", null, true),
		_row(2, "Dar", [10, 0, 0, 0], true, true),
	])
	assert_true(not MailNet.has_news(list), "przeczytane i odebrane: bez zwoju")
	assert_eq(MailPanel.row_tag(list[0]), "", "przeczytana bez nagrody")
	assert_eq(MailPanel.row_tag(list[1]), "Odebrane", "odebrana nagroda")
	list.append(MailNet.message_from(_row(3, "Nowa")))
	assert_true(MailNet.has_news(list), "nieprzeczytana: zwój")
	assert_eq(MailPanel.row_tag(list[2]), "Nowa", "nowa")
	var gift := MailNet.message_from(_row(4, "Dar", [0, 0, 0, 5], true))
	assert_true(gift.is_news(), "przeczytana z nagrodą do odebrania to dalej nowość")
	assert_eq(MailPanel.row_tag(gift), "Nagroda", "nagroda do odebrania")
	assert_eq(MailPanel.claim_label(gift, 0), "Odbierz", "Odbierz")
	assert_eq(MailPanel.claim_label(gift, 4), "...", "czeka na serwer")
	assert_eq(MailNet.reward_text([300, 0, 0, 40] as Array[int]), "300 Dr 40 Zł", "nagroda z ikonami")
	return true


func test_storage_hint() -> bool:
	var caps: Array[int] = [1000, 1000, 1000, 0]
	assert_true(not MailNet.fits_storage([300, 0, 0, 0] as Array[int], [800, 0, 0, 0] as Array[int], caps), "800 + 300 > 1000")
	assert_true(MailNet.fits_storage([200, 0, 0, 0] as Array[int], [800, 0, 0, 0] as Array[int], caps), "800 + 200 mieści się")
	assert_true(MailNet.fits_storage([0, 0, 0, 500] as Array[int], [0, 0, 0, 99999] as Array[int], caps), "złoto bez magazynu")
	return true


func test_claim_response() -> bool:
	var c := MailNet.parse_claim({"message_id": 7, "reward": [0, 100, 0, 0], "claimed_at": NOW_ISO})
	assert_eq(int(c["message_id"]), 7, "wiadomość")
	assert_eq(c["reward"], [0, 100, 0, 0] as Array[int], "nagroda")
	assert_true(MailNet.parse_claim({"message_id": 7, "reward": null}).is_empty(), "bez nagrody")
	assert_true(MailNet.parse_claim({"message_id": -1, "reward": [1, 0, 0, 0]}).is_empty(), "złe id")
	assert_eq(MailNet.claim_request(7), {"message_id": 7}, "treść żądania bez id gracza")
	assert_eq(MailNet.read_request(7), {"p_id": 7}, "odczyt po id wiadomości")
	assert_eq(MailNet.error_text("storage_full"), "Zwolnij miejsce w magazynie", "pełny magazyn")
	assert_eq(MailNet.error_text("already_claimed"), "Nagroda już odebrana", "drugi odbiór")
	assert_eq(MailNet.error_text("network"), "Poczta wymaga gońców", "brak sieci")
	return true


func test_panel_layout_fits_screen() -> bool:
	for view: Vector2 in [Vector2(320, 180), Vector2(400, 180)]:
		var close := MailPanel.close_rect(view)
		var back := MailPanel.back_rect(view)
		var claim := MailPanel.claim_rect(view)
		var box := MailPanel.box_rect(view)
		for r: Rect2 in [close, back, claim]:
			assert_true(box.encloses(r), "przycisk %s w okienku" % r)
			assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku co najmniej 12×12")
		assert_true(not back.intersects(close) and not claim.intersects(close), "Wróć, Zamknij i Odbierz osobno")
		assert_true(box.position.x >= 12 and box.end.x <= view.x - 12, "okienko z dala od krawędzi")
		assert_true(box.end.y <= Hud.backdrop_rect(view).end.y, "okienko nad dolnym paskiem")
		assert_true(MailPanel.row_rect(view, 0).size.y >= 12, "wiersz co najmniej 12 px")
		assert_true(MailPanel.row_rect(view, 0).position.y >= close.end.y, "lista pod Zamknij")
		var rows := MailPanel.visible_rows(view.y)
		assert_true(rows >= 6, "co najmniej 6 wiadomości naraz")
		assert_true(MailPanel.row_rect(view, rows - 1).end.y <= MailPanel.list_bottom(view), "ostatni wiersz w okienku")
		assert_true(not MailPanel.row_rect(view, 0, true).intersects(MailPanel.up_rect(view)), "strzałka obok wiersza")
		assert_true(MailPanel.info_y(view) > MailPanel.LIST_TOP + MailPanel.BODY_LINES * PixelFont.LINE, "nagroda pod treścią")
		var ruler_box := RulerPanel.box_rect(view, 1, 2)
		var mail := RulerPanel.mail_rect(ruler_box)
		assert_true(not mail.intersects(RulerPanel.close_rect(ruler_box)), "Poczta obok Zamknij")
		assert_true(mail.position.x >= 12, "Poczta z dala od krawędzi")
	assert_true(PixelFont.text_width(MailNet.STORAGE_FULL) <= 248, "komunikat o magazynie mieści się")
	assert_true(PixelFont.text_width(MailNet.NO_CONNECTION) <= 248, "brak połączenia mieści się")
	assert_true(PixelFont.text_width(MailPanel.CLAIMED_LABEL) <= int(MailPanel.BUTTON_SIZE.x) - 4, "Odebrane na przycisku")
	var portrait := Rect2(10, 14, 22, 22)
	assert_true(portrait.encloses(Rect2(Hud.mail_badge_pos(portrait) - Vector2.ONE, Vector2(7, 7))), "zwój w portrecie")
	return true


func test_panel_flow() -> bool:
	var panel := MailPanel.new()
	var e := Economy.new(0)
	panel.open(e)
	assert_true(panel.loading, "wczytywanie po otwarciu")
	panel.set_messages(MailNet.parse_inbox([_row(5, "Dar", [10, 0, 0, 0]), _row(6, "Info")]), true)
	var reads: Array[int] = []
	var claims: Array[int] = []
	panel.read_requested.connect(func(id: int) -> void: reads.append(id))
	panel.claim_requested.connect(func(id: int) -> void: claims.append(id))
	panel.activate(MailPanel.Target.ROW + 0)
	assert_eq(panel.open_id, 5, "dotknięcie wiersza otwiera wiadomość")
	assert_eq(reads, [5] as Array[int], "otwarcie oznacza jako przeczytaną")
	panel.activate(MailPanel.Target.CLAIM)
	assert_eq(claims, [5] as Array[int], "Odbierz pyta serwer")
	panel.activate(MailPanel.Target.CLAIM)
	assert_eq(claims.size(), 1, "drugie dotknięcie w trakcie nic nie wysyła")
	panel.claim_done({"message_id": 5, "reward": [10, 0, 0, 0]})
	assert_true(panel.messages[0].claimed, "odebrana")
	assert_eq(panel.status, "Odebrano: 10 Dr", "komunikat odbioru")
	panel.activate(MailPanel.Target.CLAIM)
	assert_eq(claims.size(), 1, "odebranej nie odbiera się drugi raz")
	panel.activate(MailPanel.Target.BACK)
	assert_eq(panel.open_id, 0, "Wróć do listy")
	panel.activate(MailPanel.Target.ROW + 0)
	assert_eq(reads.size(), 1, "ponowne otwarcie nie wysyła odczytu")
	assert_true(not panel.has_news() or panel.messages[1].is_news(), "zostaje tylko nieprzeczytana Info")
	panel.activate(MailPanel.Target.BACK)
	panel.activate(MailPanel.Target.ROW + 1)
	assert_true(not panel.has_news(), "wszystko przeczytane i odebrane: bez zwoju")
	# pełny magazyn według telefonu: bez żądania
	e.amounts[EconomyConfig.Res.WOOD] = e.capacities[EconomyConfig.Res.WOOD]
	panel.set_messages(MailNet.parse_inbox([_row(9, "Duży", [10, 0, 0, 0], true)]), true)
	panel.open_message(9)
	panel.activate(MailPanel.Target.CLAIM)
	assert_eq(claims.size(), 1, "pełny magazyn: bez żądania")
	assert_eq(panel.status, MailNet.STORAGE_FULL, "komunikat o magazynie")
	panel.pending_claim = 9
	panel.claim_failed("already_claimed")
	assert_true(panel.messages[0].claimed, "serwer: już odebrana")
	panel.claim_failed("network")
	assert_true(panel.offline, "brak sieci")
	panel.free()
	return true


## Liczby klienta to liczby z migracji (CHECK w bazie).
func test_limits_match_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("MAIL_RES_MAX = %d, MAIL_GOLD_MAX = %d" % [MailNet.RES_MAX, MailNet.GOLD_MAX]), "granice nagrody")
	assert_true(sql.contains("reward[1] between 0 and %d" % MailNet.RES_MAX), "drewno w CHECK")
	assert_true(sql.contains("reward[4] between 0 and %d" % MailNet.GOLD_MAX), "złoto w CHECK")
	assert_true(sql.contains("char_length(title) between 1 and %d" % MailNet.TITLE_MAX), "tytuł")
	assert_true(sql.contains("char_length(body) between 1 and %d" % MailNet.BODY_MAX), "treść")
	assert_true(sql.contains("MAIL_INBOX_MAX = %d" % MailNet.INBOX_MAX), "skrzynka")
	assert_true(sql.contains("limit %d" % MailNet.INBOX_MAX), "limit w mail_inbox")
	assert_true(sql.contains("interval '365 days'"), "wygasanie do 365 dni")
	assert_eq(MailNet.MAX_LEFT_MS, 365 * 24 * 3600 * 1000, "najdłuższe wygasanie")
	assert_eq(EconomyConfig.count(), 4, "nagroda to 4 surowce jak w bazie")
	return true


## Odpowiedzi poczty w kliencie: skrzynka, odbiór, błąd serwera, brak sieci (bez sieci, handle_mail).
func test_client_handles_mail_responses() -> bool:
	var net := SupabaseClient.new()
	var loaded: Array = []
	var claimed: Array = []
	net.mail_loaded.connect(func(m: Array[MailNet.Message], ok: bool) -> void: loaded.append([m.size(), ok]))
	net.mail_claimed.connect(func(c: Dictionary, e: String) -> void: claimed.append([c.get("message_id", 0), e]))
	net.handle_mail(SupabaseClient.MailCall.INBOX, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify([_row(1, "A")]))
	net.handle_mail(SupabaseClient.MailCall.INBOX, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_eq(loaded, [[1, true], [0, false]], "skrzynka i brak sieci")
	net.handle_mail(SupabaseClient.MailCall.CLAIM, HTTPRequest.RESULT_SUCCESS, 200,
			JSON.stringify({"message_id": 1, "reward": [5, 0, 0, 0]}))
	net.handle_mail(SupabaseClient.MailCall.CLAIM, HTTPRequest.RESULT_SUCCESS, 409, "{\"error\": \"already_claimed\"}")
	net.handle_mail(SupabaseClient.MailCall.CLAIM, HTTPRequest.RESULT_TIMEOUT, 0, "")
	assert_eq(claimed, [[1, ""], [0, "already_claimed"], [0, "network"]], "odbiór, drugi odbiór, brak sieci")
	assert_true(not net.is_mail_pending(), "nic nie czeka")
	assert_true(not net.load_mail(), "bez połączenia poczta się nie wczytuje")
	net.mark_mail_read(3)
	assert_eq(net.mail_reads_waiting(), [3] as Array[int], "odczyt offline czeka w kolejce")
	net.handle_mail(SupabaseClient.MailCall.READ, HTTPRequest.RESULT_TIMEOUT, 0, "")
	assert_eq(net.mail_reads_waiting(), [3] as Array[int], "brak sieci: odczyt zostaje")
	net.handle_mail(SupabaseClient.MailCall.READ, HTTPRequest.RESULT_SUCCESS, 200, "true")
	assert_eq(net.mail_reads_waiting(), [] as Array[int], "serwer przyjął odczyt")
	net.free()
	return true


## Online: skrzynka idzie po połączeniu, potem dopiero po REFRESH_S; odczyt czeka na wolne połączenie.
func test_client_refreshes_when_online() -> bool:
	var session_path := "user://test_mail_session.json"
	SupabaseSession.clear(session_path)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), session_path, "user://test_mail_sync.json")
	net.flags_path = "user://test_mail_flags.json"
	net.fake_transport = true
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000000411", "is_anonymous": true},
	}))
	net.mail_requests.clear()
	net._process(0.0)
	var inbox := net.mail_requests.filter(func(r: Dictionary) -> bool: return r.get("path") == MailNet.INBOX_PATH)
	assert_eq(inbox.size(), 1, "po połączeniu jedno pobranie skrzynki")
	net.mark_mail_read(8)
	assert_eq(net.mail_reads_waiting(), [8] as Array[int], "odczyt czeka, aż skrzynka wróci")
	net.handle_mail(SupabaseClient.MailCall.INBOX, HTTPRequest.RESULT_SUCCESS, 200, "[]")
	net._process(0.0)
	var reads := net.mail_requests.filter(func(r: Dictionary) -> bool: return r.get("path") == MailNet.READ_PATH)
	assert_eq(reads.size(), 1, "odczyt wysłany po skrzynce")
	assert_eq(reads[0]["body"], {"p_id": 8}, "odczyt z id wiadomości")
	net.handle_mail(SupabaseClient.MailCall.READ, HTTPRequest.RESULT_SUCCESS, 200, "true")
	net._process(0.0)
	inbox = net.mail_requests.filter(func(r: Dictionary) -> bool: return r.get("path") == MailNet.INBOX_PATH)
	assert_eq(inbox.size(), 1, "świeża skrzynka: bez ponownego pobrania")
	net.free()
	SupabaseSession.clear(session_path)
	SaveGame.delete("user://test_mail_sync.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_mail_flags.json"))
	return true
