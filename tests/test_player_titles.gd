extends TestCase
## Tytuły gracza (#1292, #1294, ADR 0208): dane (PlayerTitles), pokaz i stan Skarbca, żądanie wyboru, zakładka
## „Tytuły” (RulerTitles) z zakładkami na ekranie „Wygląd władcy”, złota linia w okienku władcy i na karcie celu
## oraz układ i teksty PL/EN w 320×180.

const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(400, 180)]
const VIEW := Vector2(320, 180)


## Stan Skarbca: tytuły Drewnianej, Kamiennej, Pionier i nieznany (150); na pokazie Kamieniarz Grodu.
func _response() -> Dictionary:
	return {
		"crests": [], "badges": [], "title": null, "legacy": [],
		"portrait_sets": [], "portrait_ornaments": [],
		"player_titles": [101, 1, 0, 150],
		"picks": {"title_hidden": false, "portrait_hidden": false, "player_title": 1},
		"legacy_picks": {},
		"showcase": {"player_title": 1},
	}


func _state(changes: Dictionary = {}) -> TreasuryNet.State:
	var r := _response()
	r.merge(changes, true)
	return TreasuryNet.parse_state(r)


func _en() -> void:
	Lang.load_translations()
	Lang.locale = "en"


func _pl() -> void:
	Lang.locale = "pl"


## Wszystkie tytuły, które klient zna.
static func _all_ids() -> Array[int]:
	var out: Array[int] = []
	for id in range(0, 256):
		if PlayerTitles.valid(id):
			out.append(id)
	return out


# --- Dane ----------------------------------------------------------------------------------------

func test_catalog_like_server() -> bool:
	assert_eq(_all_ids(), [0, 1, 2, 3, 4, 5, 100, 101, 102] as Array[int], "id jak w cosmetic_items")
	assert_eq(PlayerTitles.title_name(0), "Pan Palisady", "Drewniana")
	assert_eq(PlayerTitles.title_name(5), "Władca Twierdz", "Cesarska")
	assert_eq(PlayerTitles.title_name(100), "Wielki Tester", "Wielki Tester")
	assert_eq(PlayerTitles.title_name(-1), "", "bez tytułu: pusto")
	assert_eq(PlayerTitles.title_name(6), "", "nieznany: pusto")
	assert_eq(PlayerTitles.condition(4), "Sezon w lidze Złotej", "warunek ligowy")
	assert_eq(PlayerTitles.condition(101), "", "specjalne bez warunku")
	_en()
	assert_eq(PlayerTitles.title_name(100), "Grand Tester", "EN")
	assert_eq(PlayerTitles.title_name(3), "Terror of Sieges", "EN ligowy")
	assert_eq(PlayerTitles.title_name(2), "Iron Gate", "Żelazna Brama jak zamek bota: jeden klucz w strings.csv")
	for id in _all_ids():
		assert_true(PlayerTitles.title_name(id) != PlayerTitles.LEAGUE_NAMES[id] if PlayerTitles.is_league(id)
				else PlayerTitles.title_name(id) != PlayerTitles.SPECIAL_NAMES[id - PlayerTitles.SPECIAL_FIRST],
				"EN dla %d" % id)
	_pl()
	return true


func test_rows() -> bool:
	var rows := PlayerTitles.rows([1, 101] as Array[int])
	assert_eq(rows[0], Vector2i(PlayerTitles.NONE, 1), "najpierw bez tytułu")
	assert_eq(rows.slice(1, 3), [Vector2i(1, 1), Vector2i(101, 1)] as Array[Vector2i], "posiadane rosnąco")
	assert_eq(rows.slice(3), [Vector2i(0, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)] as Array[Vector2i],
			"niezdobyte ligowe na końcu, bez specjalnych")
	assert_eq(PlayerTitles.rows([150] as Array[int]).size(), 7, "nieznanego id nie ma na liście")
	return true


# --- Pokaz, stan i żądania -----------------------------------------------------------------------

func test_showcase_parse() -> bool:
	assert_eq(Showcase.parse({"player_title": 4}).player_title, 4, "tytuł z pokazu")
	assert_eq(Showcase.parse({}).player_title, -1, "brak klucza: bez tytułu")
	for bad: Variant in [-1, 256, 1.5, "1", null, true]:
		assert_eq(Showcase.parse({"player_title": bad}).player_title, -1, "zła wartość %s" % str(bad))
	assert_eq(Showcase.parse({"title_league": 4, "player_title": 0}).title_league, 4, "stary tytuł ligi osobno")
	return true


func test_state_parse_and_round_trip() -> bool:
	var s := _state()
	assert_eq(s.player_titles, [0, 1, 101, 150] as Array[int], "tytuły rosnąco")
	assert_eq(s.shown_player_title(), 1, "wybrany tytuł")
	var bad := _state({"player_titles": [2, 2, -1, 256, "x", 0.5], "picks": {"player_title": 300}})
	assert_eq(bad.player_titles, [2] as Array[int], "tylko id w zakresie, bez powtórzeń")
	assert_eq(bad.shown_player_title(), -1, "wybór spoza zakresu: bez tytułu")
	assert_eq(_state({"picks": {"player_title": 3}}).shown_player_title(), -1, "wybór spoza kolekcji: bez tytułu")
	var again := TreasuryNet.parse_state(TreasuryNet.to_data(s))
	assert_eq(again.player_titles, s.player_titles, "plik: tytuły")
	assert_eq(again.player_title_pick, s.player_title_pick, "plik: wybór")
	return true


func test_requests() -> bool:
	assert_eq(TreasuryNet.player_title_request(4), {"action": "pick", "slot": "player_title", "title": 4}, "wybór")
	assert_eq(TreasuryNet.player_title_request(-1), {"action": "pick", "slot": "player_title", "hidden": true},
			"bez tytułu")
	for bad: int in [6, 99, 103, 256, 1000]:
		assert_eq(TreasuryNet.player_title_request(bad), TreasuryNet.player_title_request(-1), "id %d spoza katalogu: bez tytułu" % bad)
	return true


# --- Zakładka „Tytuły” --------------------------------------------------------------------------

func test_tap() -> bool:
	var t := RulerTitles.new()
	t.open(_state(), true)
	assert_eq(t.focus, 1, "podgląd na wybranym")
	assert_eq(t.rows().size(), 8, "bez tytułu, 3 znane posiadane, 4 niezdobyte")
	assert_eq(t.pages(), 2, "8 wierszy na dwóch stronach")
	assert_eq(t.tap(RulerTitles.Target.ROW + 1), TreasuryNet.player_title_request(0), "Drewniana: posiadana, żądanie")
	assert_true(t.busy, "czeka na serwer")
	assert_eq(t.tap(RulerTitles.Target.ROW + 2), {}, "w drodze lista nie reaguje")
	t.set_state(_state({"picks": {"player_title": 0}}), "")
	assert_true(not t.busy and t.focus == 0, "odpowiedź serwera")
	assert_eq(t.tap(RulerTitles.Target.ROW + 2), TreasuryNet.player_title_request(1), "inny posiadany")
	t.set_state(null, SupabaseClient.NETWORK_ERROR)
	assert_true(not t.busy and not t.online and t.focus == 0, "błąd: podgląd wraca do serwera")
	assert_true(not t.preview_lines().is_empty(), "błąd w podglądzie")
	t.open(_state(), true)
	assert_eq(t.tap(RulerTitles.Target.ROW + 4), {}, "niezdobyty: bez żądania")
	assert_true(t.focus == 2 and not t.busy, "niezdobyty tylko w podglądzie")
	assert_eq(t.preview_lines().size(), 2, "nazwa i warunek")
	assert_eq(t.tap(RulerTitles.Target.ROW), TreasuryNet.player_title_request(-1), "bez tytułu")
	t.open(_state(), false)
	assert_eq(t.tap(RulerTitles.Target.ROW + 1), {}, "offline: tylko podgląd")
	assert_true(t.focus == 0 and not t.busy, "offline: podgląd zmieniony")
	return true


func test_pages() -> bool:
	var t := RulerTitles.new()
	t.open(_state({"player_titles": [100, 101, 102], "picks": {"player_title": 102}}), true)
	assert_eq(t.rows().size(), 10, "bez tytułu, 3 specjalne, 6 ligowych")
	assert_eq(t.pages(), 2, "dwie strony")
	assert_eq(t.page, 0, "wybrany na pierwszej stronie")
	assert_eq(t.page_rows().size(), RulerTitles.ROWS - 1, "strona bez wiersza strzałki")
	assert_eq(t.tap(RulerTitles.Target.MORE), {}, "strzałka bez żądania")
	assert_eq(t.page, 1, "druga strona")
	assert_eq(t.page_rows().size(), 10 - (RulerTitles.ROWS - 1), "reszta na drugiej stronie")
	t.tap(RulerTitles.Target.MORE)
	assert_eq(t.page, 0, "po ostatniej pierwsza")
	return true


func test_layout() -> bool:
	for view in VIEWS:
		var left := float(Hud.CORNER_INSET)
		var right := view.x - Hud.CORNER_INSET
		var area := RulerLookPanel.area_rect(view, left, right)
		var panel := RulerLookPanel.panel_rect(view, left, right)
		var ribbon := PixelUi.ribbon_rect(panel, RulerLookPanel.TITLE)
		var crest := RulerLook.ruler_crest_rect(area)
		var under := PortraitOrnaments.rect_under(crest, PortraitOrnaments.LARGE, PortraitOrnaments.LARGE_DROP)
		var preview := RulerTitles.preview_rect(area)
		assert_true(area.encloses(preview) and not preview.intersects(under), "podgląd pod tarczą z ozdobą")
		assert_true(preview.size.y >= 2 * PixelFont.LINE, "dwie linie podglądu")
		for i in RulerTitles.ROWS:
			var r := RulerTitles.row_rect(area, i)
			assert_true(area.encloses(r), "wiersz %d w treści" % i)
			assert_true(r.size.y >= 12 and r.size.x >= 12, "wiersz %d ≥ 12 px" % i)
			assert_true(not r.intersects(under), "wiersz %d obok podglądu" % i)
			if i > 0:
				assert_true(not r.intersects(RulerTitles.row_rect(area, i - 1)), "wiersze %d osobno" % i)
		for locale: String in ["pl", "en"]:
			if locale == "en":
				_en()
			var tabs: Array[Rect2] = []
			for k in RulerLookPanel.TAB_LABELS.size():
				var tr := RulerLookPanel.tab_rect(k, right)
				assert_true(tr.size.y >= 12 and tr.end.x <= right and tr.end.y <= panel.position.y, "%s: zakładka %d" % [locale, k])
				assert_true(tr.position.x >= ribbon.end.x, "%s: zakładka %d obok wstęgi" % [locale, k])
				for other in tabs:
					assert_true(not tr.intersects(other), "%s: zakładki osobno" % locale)
				tabs.append(tr)
			var row_w := int(RulerTitles.row_rect(area, 0).size.x) - 2 * RulerTitles.ROW_PAD - PixelIcons.LEAGUE_BADGE_SIZE.x \
					- 2 - RulerLook.MARK - 2
			for id in _all_ids():
				var title := PlayerTitles.title_name(id)
				assert_true(PixelFont.text_width(title) <= row_w, "%s: „%s” w wierszu" % [locale, title])
				assert_true(PixelFont.wrap(title, int(preview.size.x)).size() <= 2, "%s: „%s” w podglądzie" % [locale, title])
				assert_true(PixelFont.text_width(title) <= RulerPanel.TEXT_W, "%s: „%s” w okienku władcy" % [locale, title])
				if PlayerTitles.is_league(id):
					var cond := PlayerTitles.condition(id)
					assert_true(PixelFont.wrap(title, int(preview.size.x)).size() + PixelFont.wrap(cond, int(preview.size.x)).size()
							<= int((preview.size.y + 1) / PixelFont.LINE) + 1, "%s: „%s” z warunkiem" % [locale, title])
			assert_true(PixelFont.text_width(Lang.t(RulerTitles.NONE_NAME)) <= row_w, "%s: bez tytułu" % locale)
			_pl()
	return true


func test_panel_tabs() -> bool:
	var p := RulerLookPanel.new()
	var picks: Array = []
	p.pick_requested.connect(func(body: Dictionary) -> void: picks.append(body))
	p.open(_state(), true, Rulers.DEFAULT)
	assert_eq(p.tab, RulerLookPanel.Tab.LOOK, "otwiera się na Portret")
	var titles_tab := RulerLookPanel.tab_rect(RulerLookPanel.Tab.TITLES, p.content_right)
	assert_eq(p.target_at(titles_tab.get_center(), VIEW), RulerLookPanel.Target.TAB + RulerLookPanel.Tab.TITLES, "dotyk zakładki")
	p.activate(RulerLookPanel.Target.TAB + RulerLookPanel.Tab.TITLES)
	assert_eq(p.tab, RulerLookPanel.Tab.TITLES, "zakładka Tytuły")
	var area := RulerLookPanel.area_rect(VIEW, p.content_left, p.content_right)
	assert_eq(p.target_at(RulerTitles.row_rect(area, 0).get_center(), VIEW), RulerTitles.Target.ROW, "dotyk wiersza")
	p.activate(RulerTitles.Target.ROW)
	assert_eq(picks, [TreasuryNet.player_title_request(-1)], "wybór wysłany")
	p.set_state(_state({"picks": {"player_title": -1}}), "")
	assert_true(not p.titles.busy and p.titles.focus == -1, "odpowiedź w zakładce")
	p.set_busy()
	assert_true(p.look.busy and p.titles.busy, "ładowanie blokuje obie zakładki")
	p.open(_state(), true, Rulers.DEFAULT)
	assert_eq(p.tab, RulerLookPanel.Tab.LOOK, "ponowne otwarcie na Portret")
	p.free()
	return true


# --- Okienko władcy i karta celu ------------------------------------------------------------------

func test_ruler_panel_line() -> bool:
	var without := RulerPanel.head_lines("Gracz", "")
	var with := RulerPanel.head_lines("Gracz", "", "", "Pan Palisady")
	assert_eq(with.size(), without.size() + 1, "jedna linia więcej")
	assert_eq(with[0], ["Pan Palisady", Palette.GOLD[1]], "tytuł złotą linią pod tarczą")
	assert_eq(with[1][0], "Gracz", "gracz i zamek pod tytułem")
	var p := RulerPanel.new()
	p.player_title = 4
	assert_eq(p.title_text(), "Złoty Kasztelan", "tytuł z id")
	p.player_title = 150
	assert_eq(p.title_text(), "", "nieznany id: bez linii")
	p.free()
	return true


func test_target_card_line() -> bool:
	var t := TargetSearch.Target.new()
	t.player_name = "Gracz"
	t.castle_name = "Gród"
	t.showcase = Showcase.parse({"player_title": 5})
	var w := int(TargetPicker.card_width(Hud.CORNER_INSET, VIEW.x - Hud.CORNER_INSET))
	var lines := TargetPicker.card_lines(t, w)
	var last: Array = lines[lines.size() - 1]
	assert_eq(last[1], "Władca Twierdz", "tytuł na karcie")
	assert_true((last[0] as Vector2).y + PixelFont.LINE <= TargetPicker.CARD_H, "w wysokości karty")
	t.showcase = Showcase.new()
	assert_eq(TargetPicker.card_lines(t, w).size(), lines.size() - 1, "bez tytułu bez linii")
	return true
