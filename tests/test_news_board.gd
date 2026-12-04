extends TestCase
## Wieści na Tablicy (#707, ADR 0085): wpisy z danych (dziś w kodzie, docelowo z panelu admina, #761) przechodzą
## przez parser z granicami jak poczta; obejrzane id leży w osobnym pliku; herold czyta, gdy jest wieść nowsza od
## obejrzanej. Panel ma zakładkę Wieści, listę z datą, treść po dotknięciu i Wróć.

const K := BuildingTypes.Kind
const VIEW := Vector2(320, 180)
const NEWS_MIGRATION := "res://supabase/migrations/20261206110000_news.sql"


func _rows() -> Array:
	return [
		{"id": 1, "date": "2026-12-01", "title": "Pierwsza", "body": "Treść pierwszej wieści."},
		{"id": 3, "date": "2026-12-04", "title": "Trzecia", "body": "Najnowsza."},
		{"id": 2, "date": "2026-12-02", "title": "Druga", "body": "Środkowa."},
	]


func _path() -> String:
	return "user://test_news_%d.json" % Time.get_ticks_usec()


func test_parse_sorts_newest_first() -> bool:
	var list := NewsBoard.parse(_rows())
	assert_eq(list.size(), 3, "trzy wpisy")
	assert_eq(list[0].id, 3, "najnowszy na górze")
	assert_eq(list[1].id, 2, "potem drugi")
	assert_eq(list[2].id, 1, "najstarszy na dole")
	assert_eq(list[0].title, "Trzecia", "tytuł")
	assert_eq(list[0].body, "Najnowsza.", "treść")
	assert_eq(NewsBoard.latest_id(list), 3, "najwyższe id")
	assert_eq(NewsBoard.latest_id([] as Array[NewsBoard.Entry]), 0, "pusta lista: 0")
	return true


## Zły wiersz jest pomijany, tekst przycięty do granic poczty i do znaków fontu (dane będą z panelu admina, #761).
func test_parse_skips_bad_rows_and_clips_text() -> bool:
	var rows: Array = [
		"nie słownik",
		{"id": 0, "date": "2026-12-01", "title": "Zerowe id", "body": "x"},
		{"id": -4, "date": "2026-12-01", "title": "Ujemne id", "body": "x"},
		{"id": 5, "date": "2026-12-01", "title": "", "body": "Bez tytułu"},
		{"id": 6, "date": "2026-12-01", "title": "Bez treści", "body": ""},
		{"id": 7, "date": "4 grudnia", "title": "Zła data", "body": "x"},
		{"id": 8, "date": "2026-12-03", "title": "A".repeat(40), "body": "B".repeat(400)},
		{"id": 8, "date": "2026-12-03", "title": "Powtórzone id", "body": "x"},
		{"id": 9, "date": "2026-12-05", "title": "Ikona ✓", "body": "Ok"},
	]
	var list := NewsBoard.parse(rows)
	assert_eq(list.size(), 2, "zostają dwa poprawne wpisy")
	assert_eq(list[0].id, 9, "id 9")
	assert_eq(list[0].title, "Ikona ?", "znak spoza fontu jako ?")
	assert_eq(list[1].id, 8, "id 8 tylko raz")
	assert_eq(list[1].title.length(), NewsBoard.TITLE_MAX, "tytuł do 24 znaków")
	assert_eq(list[1].body.length(), NewsBoard.BODY_MAX, "treść do 240 znaków")
	assert_eq(NewsBoard.TITLE_MAX, MailNet.TITLE_MAX, "granice jak w poczcie")
	assert_eq(NewsBoard.BODY_MAX, MailNet.BODY_MAX, "granice jak w poczcie")
	assert_eq(NewsBoard.parse("zły typ").size(), 0, "nie tablica: pusto")
	return true


## Wpisy w grze przechodzą przez parser bez strat: id dodatnie i unikalne, data i długości w granicach.
func test_entries_in_game_are_valid() -> bool:
	var list := NewsBoard.entries()
	assert_true(not list.is_empty(), "co najmniej jedna wieść")
	assert_eq(list.size(), NewsBoard.ENTRIES.size(), "żaden wpis z gry nie odpada")
	for e in list:
		var raw: Dictionary = {}
		for r: Dictionary in NewsBoard.ENTRIES:
			if int(r["id"]) == e.id:
				raw = r
		assert_eq(e.title, raw["title"], "tytuł %d bez zmian" % e.id)
		assert_eq(e.body, raw["body"], "treść %d bez zmian" % e.id)
	return true


func test_date_label() -> bool:
	assert_eq(NewsBoard.date_label("2026-12-04"), "4.12.2026", "polski zapis daty")
	assert_eq(NewsBoard.date_label("2027-01-15"), "15.01.2027", "miesiąc z zerem")
	return true


func test_has_news_by_seen_id() -> bool:
	var list := NewsBoard.parse(_rows())
	assert_true(NewsBoard.has_news(list, 0), "nic nie obejrzane: herold czyta")
	assert_true(NewsBoard.has_news(list, 2), "obejrzane do 2, jest 3")
	assert_true(not NewsBoard.has_news(list, 3), "wszystko obejrzane")
	assert_true(not NewsBoard.has_news([] as Array[NewsBoard.Entry], 0), "bez wieści bez herolda")
	return true


## Obejrzane id w osobnym pliku: brak albo uszkodzony plik to 0, zapis i odczyt wracają to samo.
func test_seen_id_round_trip() -> bool:
	var path := _path()
	assert_eq(NewsBoard.read_seen(path), 0, "brak pliku: 0")
	assert_eq(NewsBoard.write_seen(path, 7), OK, "zapis")
	assert_eq(NewsBoard.read_seen(path), 7, "odczyt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{zepsuty")
	f.close()
	assert_eq(NewsBoard.read_seen(path), 0, "uszkodzony plik: 0")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"seen_id\": -5}")
	f.close()
	assert_eq(NewsBoard.read_seen(path), 0, "ujemne id: 0")
	DirAccess.remove_absolute(path)
	return true


## Otwarcie Tablicy pokazuje Wieści i od razu oznacza wszystkie jako obejrzane (herold znika).
func test_panel_open_marks_all_seen() -> bool:
	var panel := NewsPanel.new()
	var got: Array[int] = []
	panel.seen.connect(func(id: int) -> void: got.append(id))
	panel.open(NewsBoard.parse(_rows()))
	assert_true(panel.visible, "panel widoczny")
	assert_eq(panel.tab, NewsPanel.Tab.NEWS, "zakładka Wieści")
	assert_eq(got, [3] as Array[int], "obejrzane do najnowszej")
	panel.open([] as Array[NewsBoard.Entry])
	assert_eq(got.size(), 1, "pusta lista nie zapisuje nic")
	panel.free()
	return true


func test_panel_row_opens_entry_and_back_returns() -> bool:
	var panel := NewsPanel.new()
	var closed := [0]
	panel.closed.connect(func() -> void: closed[0] += 1)
	panel.open(NewsBoard.parse(_rows()))
	var row := NewsPanel.row_rect(1, Hud.CORNER_INSET, VIEW.x - Hud.CORNER_INSET)
	var t := NewsPanel.target_at(row.get_center(), VIEW, Hud.CORNER_INSET, VIEW.x - Hud.CORNER_INSET, panel.open_id != 0)
	assert_eq(t, NewsPanel.Target.ROW + 1, "dotknięcie drugiego wiersza")
	panel.activate(t)
	assert_eq(panel.open_id, 2, "otwarta druga wieść (id 2)")
	var back := NewsPanel.close_rect(VIEW, VIEW.x - Hud.CORNER_INSET)
	t = NewsPanel.target_at(back.get_center(), VIEW, Hud.CORNER_INSET, VIEW.x - Hud.CORNER_INSET, true)
	assert_eq(t, NewsPanel.Target.CLOSE, "Wróć")
	panel.activate(t)
	assert_eq(panel.open_id, 0, "Wróć z wieści wraca do listy")
	assert_true(panel.visible, "panel dalej otwarty")
	panel.activate(NewsPanel.Target.CLOSE)
	assert_true(not panel.visible, "Wróć z listy zamyka")
	assert_eq(closed[0], 1, "sygnał closed")
	panel.free()
	return true


## Układ na 320×180: wiersze, zakładka i Wróć mają co najmniej 12×12 px, mieszczą się w ekranie i nie zachodzą.
func test_panel_layout_fits_small_screen() -> bool:
	var left := float(Hud.CORNER_INSET)
	var right := VIEW.x - Hud.CORNER_INSET
	var screen := Rect2(Vector2.ZERO, VIEW)
	var shown := NewsPanel.visible_rows(VIEW)
	assert_true(shown >= 3, "co najmniej trzy wiersze naraz")
	var back := NewsPanel.close_rect(VIEW, right)
	var tab := NewsPanel.tab_rect(0, right)
	for r: Rect2 in [back, tab, NewsPanel.up_rect(right), NewsPanel.down_rect(VIEW, right)]:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku 12×12: %s" % r)
		assert_true(screen.encloses(r), "na ekranie: %s" % r)
	for i in shown:
		var r := NewsPanel.row_rect(i, left, right)
		assert_true(r.size.y >= 12, "wiersz %d co najmniej 12 px" % i)
		assert_true(r.end.y <= NewsPanel.list_bottom(VIEW), "wiersz %d w panelu" % i)
		assert_true(not r.intersects(back), "wiersz %d nie zachodzi na Wróć" % i)
	# najdłuższy tytuł i data mieszczą się w wierszu
	var w := int(NewsPanel.row_rect(0, left, right).size.x)
	var title := NewsPanel.row_title("W".repeat(NewsBoard.TITLE_MAX), "28.12.2026", w)
	assert_true(PixelFont.text_width(title) + PixelFont.text_width("28.12.2026") + 12 <= w, "tytuł i data w wierszu")
	# najdłuższa treść mieści się w panelu
	var lines := NewsPanel.body_lines("Wieść ".repeat(40).substr(0, NewsBoard.BODY_MAX), left, right)
	assert_true(lines.size() <= NewsPanel.body_max_lines(VIEW), "treść 240 znaków mieści się w panelu")
	return true


## Herold stoi przy Tablicy, na trawie pod nią, a bez Tablicy go nie ma.
func test_herald_spot_next_to_notice_board() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(64), K.MANOR)
	assert_eq(AmbientView.herald_spot(grid), Vector2i(-1, -1), "bez Tablicy bez herolda")
	grid.place_notice_board()
	var board := grid.buildings[grid.notice_board_id()]
	var spot := AmbientView.herald_spot(grid)
	var px := Rect2i(board.position * TerrainMap.CELL, board.size * TerrainMap.CELL)
	assert_true(px.grow(4).has_point(spot), "przy Tablicy")
	assert_true(spot.y >= px.end.y - 2, "przed deską (od południa)")
	var a := AmbientView.herald_spot(grid)
	assert_eq(a, spot, "zawsze to samo miejsce")
	return true


## Wieści z panelu admina (#761, ADR 0086): w kodzie zostaje tylko pierwsze ogłoszenie jako zapas bez sieci,
## z tym samym id i tekstem co wiersz z migracji `*_news.sql`.
func test_code_keeps_only_first_announcement() -> bool:
	assert_eq(NewsBoard.ENTRIES.size(), 1, "w kodzie jeden wpis")
	var e: Dictionary = NewsBoard.ENTRIES[0]
	assert_eq(int(e["id"]), 1, "id 1 jak w bazie")
	assert_eq(e["title"], "Tablica przy Dworze", "tytuł pierwszego ogłoszenia")
	var sql := FileAccess.get_file_as_string(NEWS_MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	var joined := RegEx.create_from_string("'\\s*\\|\\|\\s*'").sub(sql, "", true)
	assert_true(joined.contains("(1, date '%s', '%s'," % [e["date"], e["title"]]), "ten sam wiersz w migracji")
	assert_true(joined.contains("'%s'" % e["body"]), "ta sama treść w migracji")
	return true


## Kontrakt z bazą: granice jak w kliencie, gracz czyta bez updated_by, klient prosi tylko o swoje kolumny.
func test_list_path_matches_migration() -> bool:
	var sql := FileAccess.get_file_as_string(NEWS_MIGRATION)
	assert_true(sql.contains("char_length(title) between 1 and %d" % NewsBoard.TITLE_MAX), "tytuł do 24")
	assert_true(sql.contains("char_length(body) between 1 and %d" % NewsBoard.BODY_MAX), "treść do 240")
	assert_true(sql.contains("grant select (id, published_on, title, body, archived_at, created_at, updated_at)"),
			"SELECT kolumnowy bez updated_by")
	assert_true(NewsBoard.LIST_PATH.begins_with("/rest/v1/news?"), "tabela news")
	assert_true(NewsBoard.LIST_PATH.contains("select=id,date:published_on,title,body"), "kolumny dla parsera")
	assert_true(not NewsBoard.LIST_PATH.contains("updated_by"), "bez updated_by")
	assert_true(NewsBoard.LIST_PATH.contains("limit=%d" % NewsBoard.LIST_MAX), "limit jak lista")
	return true


## Kopia z serwera w pliku: brak pliku to wpis z kodu, zapisana lista (także pusta) wraca bez zmian.
func test_cache_round_trip() -> bool:
	var path := _path()
	assert_eq(NewsBoard.cached_or_default(path).size(), NewsBoard.ENTRIES.size(), "bez kopii: wpis z kodu")
	var list := NewsBoard.parse(_rows())
	assert_eq(NewsBoard.save_cache(path, list), OK, "zapis kopii")
	var back := NewsBoard.cached_or_default(path)
	assert_eq(back.size(), 3, "trzy wpisy z kopii")
	assert_eq(back[0].id, 3, "najnowszy na górze")
	assert_eq(back[0].date, "2026-12-04", "data")
	assert_eq(back[2].body, "Treść pierwszej wieści.", "treść")
	assert_eq(NewsBoard.save_cache(path, [] as Array[NewsBoard.Entry]), OK, "pusta lista")
	assert_eq(NewsBoard.cached_or_default(path).size(), 0, "wszystkie wycofane: pusto, bez wpisu z kodu")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{zepsuty")
	f.close()
	assert_eq(NewsBoard.cached_or_default(path).size(), NewsBoard.ENTRIES.size(), "uszkodzona kopia: wpis z kodu")
	DirAccess.remove_absolute(path)
	return true


## Online: wieści idą z serwera po połączeniu, potem co REFRESH_S; odpowiedź trafia do listy i kopii,
## a błąd zostawia poprzednią listę.
func test_client_loads_news_when_online() -> bool:
	var session_path := "user://test_news_session.json"
	var cache := _path()
	SupabaseSession.clear(session_path)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), session_path, "user://test_news_sync.json")
	net.news_path = cache
	net.news = NewsBoard.cached_or_default(cache)
	net.fake_transport = true
	var got: Array[bool] = []
	net.news_loaded.connect(func(ok: bool) -> void: got.append(ok))
	net._process(0.0)
	assert_eq(net.news_requests, 0, "bez połączenia nic")
	assert_eq(NewsBoard.latest_id(net.news), 1, "bez sieci wpis z kodu")
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000000761", "is_anonymous": true},
	}))
	net._process(0.0)
	net._process(0.0)
	assert_eq(net.news_requests, 1, "po połączeniu jedno pobranie")
	net.handle_news(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify([
		{"id": 2, "date": "2026-12-06", "title": "Z panelu", "body": "Pierwsza wieść z panelu."},
		{"id": 1, "date": "2026-12-04", "title": "Tablica przy Dworze", "body": "Treść."},
	]))
	assert_eq(got, [true] as Array[bool], "news_loaded(true)")
	assert_eq(NewsBoard.latest_id(net.news), 2, "wieść z panelu")
	assert_eq(NewsBoard.cached_or_default(cache).size(), 2, "kopia zapisana")
	net._process(0.0)
	assert_eq(net.news_requests, 1, "świeże wieści: bez ponownego pobrania")
	net.load_news()
	net.handle_news(HTTPRequest.RESULT_SUCCESS, 500, "zły")
	assert_eq(got, [true, false] as Array[bool], "news_loaded(false)")
	assert_eq(NewsBoard.latest_id(net.news), 2, "błąd zostawia listę")
	net.free()
	SupabaseSession.clear(session_path)
	SaveGame.delete("user://test_news_sync.json")
	DirAccess.remove_absolute(cache)
	return true
