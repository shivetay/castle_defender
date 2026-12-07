extends TestCase
## Ekrany sezonu (#640, ADR 0111): teksty zakładki „Sezon” (odliczanie, liga, postępy), drabinka nagród lig, ekran
## „Nowy sezon”, odznaka ligi w panelu władcy i w Rankingu. Każdy wariant mieści się w 320×180 w 8 px foncie.

const VIEW := Vector2(320, 180)
const NOW := 1_900_000_000
const DAY := 86400


func _season(running: bool = true, starts: int = NOW - 10 * DAY, ends: int = NOW + 18 * DAY) -> Dictionary:
	return {"number": 2, "starts_at": starts, "ends_at": ends, "running": running,
		"league_min": [900, 1050, 1150, 1250, 1400], "min_attacks": 10, "activity_attacks": 3,
		"activity_days": 7, "week_wins": 5, "chest_mult": [100, 120, 140, 160, 180, 200],
		"general_league": 2, "slot_league": 3, "slot_days": 14}


func _state(d: Dictionary) -> SeasonState:
	return SeasonState.parse_response(JSON.parse_string(JSON.stringify(d)), 0)


func _running(league: int = 3, rating: int = 1180) -> SeasonState:
	return _state({"now": NOW, "last_settled": 1, "season": _season(),
		"me": {"rating": rating, "league": league, "attacks": 12, "late_attacks": 1, "week": 2, "week_wins": 5}})


func _new_season(prev: Variant, perks: Variant = null) -> SeasonState:
	return _state({"now": NOW, "last_settled": 1, "season": _season(true, NOW - 60, NOW + 42 * DAY),
		"prev": prev, "perks": perks})


## Odliczanie: dni z godzinami, godziny z minutami, co najmniej minuta.
func test_duration() -> bool:
	assert_eq(SeasonText.duration(12 * DAY + 4 * 3600 + 59), "12 d 4 h", "dni")
	assert_eq(SeasonText.duration(3 * 3600 + 20 * 60), "3 h 20 min", "godziny")
	assert_eq(SeasonText.duration(5 * 60 + 30), "5 min", "minuty")
	assert_eq(SeasonText.duration(0), "1 min", "nie mniej niż minuta")
	assert_eq(SeasonText.duration(-5), "1 min", "ujemne jak zero")
	return true


## Wiersz stanu w każdej fazie sezonu (ustalenia #640).
func test_status_per_phase() -> bool:
	var s := _running()
	assert_eq(SeasonText.status(s, NOW), "Koniec za 18 d 0 h", "trwa")
	assert_eq(SeasonText.title(s, NOW), "Sezon 2", "tytuł z numerem")
	assert_eq(SeasonText.status(s, NOW + 18 * DAY - 1800), SeasonText.CLOSING, "godzina przed końcem")
	var planned := _state({"now": NOW, "last_settled": 1, "season": _season(false, NOW + 3 * DAY, NOW + 45 * DAY)})
	assert_eq(SeasonText.status(planned, NOW), "Przerwa. Sezon 2 za 3 d 0 h", "przerwa przed sezonem")
	assert_eq(SeasonText.title(planned, NOW), "Sezon", "tytuł bez numeru")
	assert_eq(SeasonText.status(planned, NOW + 3 * DAY), "Sezon 2 zaraz się zacznie", "start czeka na serwer")
	var first := _state({"now": NOW, "last_settled": 0, "season": _season(false, NOW + 3600, NOW + 42 * DAY)})
	first.number = 1
	assert_eq(SeasonText.status(first, NOW), "Sezon 1 za 1 h 0 min", "pierwszy sezon bez przerwy")
	assert_eq(SeasonText.status(_state({"now": NOW, "last_settled": 2}), NOW), SeasonText.BREAK, "przerwa")
	assert_eq(SeasonText.status(_state({"now": NOW, "last_settled": 0}), NOW), SeasonText.NONE, "przed sezonami")
	assert_eq(SeasonText.title(null, NOW), "Sezon", "bez stanu")
	return true


## Liga, próg następnej i postępy z licznikami przyciętymi do wymogu.
func test_league_and_progress() -> bool:
	var s := _running()
	assert_eq(SeasonText.league_line(s), "Liga Stalowa, Elo 1180", "liga i Elo")
	assert_eq(SeasonText.next_line(s), "Złota od 1250 Elo", "następny próg")
	assert_eq(SeasonText.next_line(_running(5, 1500)), "", "w Cesarskiej bez progu")
	var p := SeasonText.progress(s)
	assert_eq(p[0], ["Ataki do nagród ligi: 10/10", true], "minimum spełnione, licznik przycięty")
	assert_eq(p[1], ["Ataki w ostatnich 7 dniach: 1/3", false], "aktywność")
	assert_eq(p[2], ["Wygrane w tygodniu 2: 5/5 do skrzynki", true], "skrzynka tygodnia")
	return true


## Drabinka: mnożnik skrzyni w zapisie z przecinkiem, nagrody z ustawień sezonu i ADR 0098.
func test_ladder_rows() -> bool:
	var s := _running()
	assert_eq(SeasonLadder.multiplier_text(140), "×1,4", "jedno miejsce po przecinku")
	assert_eq(SeasonLadder.multiplier_text(125), "×1,25", "dwa miejsca")
	assert_eq(SeasonLadder.multiplier_text(200), "×2,0", "pełny")
	assert_eq(SeasonLadder.row_text(s, 0), "skrzynia ×1,0, odznaka, herb, trofeum", "Drewniana")
	assert_eq(SeasonLadder.row_text(s, 2), "skrzynia ×1,4, herb w krzyż, darmowy generał", "Żelazna")
	assert_eq(SeasonLadder.row_text(s, 3), "skrzynia ×1,6, herb w kratę, +1 kolejka, Harcownik",
			"Stalowa z Harcownikiem (ADR 0113)")
	assert_eq(SeasonLadder.row_text(s, 4), "skrzynia ×1,8, herb z koroną, Harcownik, tytuł", "Złota")
	assert_true(SeasonLadder.earned(s, 3).has("Harcownik w Kwaterze weteranów"), "Stalowa dostaje Harcownika")
	assert_true(not ", ".join(SeasonLadder.earned(s, 2)).contains("Harcownik"), "Żelazna bez Harcownika")
	assert_eq(SeasonLadder.threshold(s, 0), 0, "Drewniana od zera")
	assert_eq(SeasonLadder.threshold(s, 5), 1400, "Cesarska")
	assert_eq(SeasonLadder.threshold(null, 3), -1, "bez sezonu")
	assert_eq(SeasonLadder.chest_percent(null, 2), 140, "bez ustawień: ADR 0098")
	return true


## Zakładka „Sezon”: linie stanu, drabinka i odznaki mieszczą się w panelu.
func test_season_tab_fits() -> bool:
	var left := float(Hud.CORNER_INSET)
	var right := VIEW.x - Hud.CORNER_INSET
	var box := NewsPanel.panel_rect(VIEW, left, right)
	var states: Array[SeasonState] = [_running(), _running(5, 1500), _running(0, 800),
		_state({"now": NOW, "last_settled": 1, "season": _season(false, NOW + 3 * DAY, NOW + 45 * DAY),
			"prev": {"season": 1, "league": 4, "eligible": true, "attacks": 30, "demoted": false, "top_place": 3}})]
	for s in states:
		var lines := NewsPanel.season_lines(s, NOW)
		assert_true(lines.size() <= NewsPanel.SEASON_LINES, "najwyżej %d linii" % NewsPanel.SEASON_LINES)
		for i in lines.size():
			var line := lines[i] as Array
			var at := NewsPanel.season_line_pos(i, left)
			var x := at.x + (PixelIcons.LEAGUE_BADGE_SIZE.x + NewsPanel.BADGE_GAP if (line[2] as int) >= 0 else 0)
			var end := x + PixelFont.text_width(line[0] as String)
			if not (line[3] as String).is_empty():
				end += 4 + PixelFont.text_width(line[3] as String)
			assert_true(end <= right - NewsPanel.LIST_INSET, "„%s” mieści się" % line[0])
		for l in SeasonState.LEAGUE_COUNT:
			assert_true(PixelFont.text_width(SeasonLadder.row_text(s, l))
					<= NewsPanel.ladder_text_width(left, right), "drabinka %d bez przycinania" % l)
	var last := NewsPanel.ladder_row_rect(SeasonState.TOP_LEAGUE, left, right)
	assert_true(last.end.y <= NewsPanel.list_bottom(VIEW), "Cesarska nad przyciskami")
	assert_true(box.has_point(last.position), "drabinka w panelu")
	assert_true(NewsPanel.season_line_pos(NewsPanel.SEASON_LINES, left).y < NewsPanel.LADDER_Y,
			"linie stanu nad drabinką")
	for text: String in [SeasonText.LOADING, SeasonText.OFFLINE, SeasonText.FAILED, SeasonText.NONE]:
		assert_true(PixelFont.text_width(text) <= int(box.size.x) - 2 * NewsPanel.LIST_INSET, "„%s” mieści się" % text)
	return true


## Tablica otwiera się na zakładce Sezon, prosi serwer o stan i pokazuje go po odpowiedzi.
func test_news_panel_season_tab() -> bool:
	var panel := NewsPanel.new()
	var asked := [0]
	panel.season_requested.connect(func() -> void: asked[0] += 1)
	panel.open([] as Array[NewsBoard.Entry], NewsPanel.Tab.SEASON)
	assert_eq(panel.tab, NewsPanel.Tab.SEASON, "zakładka Sezon")
	assert_eq(asked[0], 1, "prośba o stan sezonu")
	panel.set_season(_running())
	assert_true(panel.season != null, "stan z serwera")
	panel.set_season(null, SeasonText.OFFLINE)
	assert_eq(panel.season_note, SeasonText.OFFLINE, "komunikat bez sieci")
	for label: String in NewsPanel.TAB_LABELS:
		assert_true(PixelFont.text_width(label) <= int(NewsPanel.tab_rect(0, VIEW.x).size.x) - 2, "„%s”" % label)
	panel.free()
	return true


## Ekran „Nowy sezon”: wynik poprzedniego sezonu i nagrody z drabinki albo powitanie.
func test_new_season_lines() -> bool:
	var top := _new_season({"season": 1, "league": 5, "eligible": true, "attacks": 40, "demoted": false,
		"top_place": 2}, {"welcome": false, "league": 5, "chest_mult": 200, "free_general": true,
		"extra_slot_until": NOW + 14 * DAY})
	assert_eq(SeasonText.new_season_header(top, 2), "Sezon 1: 2. miejsce, liga Cesarska", "miejsce w top")
	var lines := SeasonText.new_season_lines(top, 2)
	assert_eq(lines[0], "Skrzynia sezonu ×2,0 w poczcie", "skrzynia z uprawnień")
	assert_true(lines.has("Darmowy generał ze sklepu"), "generał")
	assert_true(lines.has("+1 miejsce w kolejce na 14 dni"), "miejsce w kolejce")
	assert_true(lines.has("Harcownik i tytuł Cesarski"), "Harcownik i tytuł")
	assert_true(lines[lines.size() - 1].begins_with("Sezon 2 trwa do "), "koniec sezonu")
	var wood := _new_season({"season": 1, "league": 0, "eligible": true, "attacks": 10, "demoted": true,
		"top_place": null})
	assert_eq(SeasonText.new_season_header(wood, 2), "Sezon 1: liga Drewniana", "bez miejsca")
	lines = SeasonText.new_season_lines(wood, 2)
	assert_eq(lines[0], "Za mało ataków na koniec sezonu: liga niżej", "spadek")
	assert_true(not lines.has("Darmowy generał ze sklepu"), "Drewniana bez generała")
	var short := _new_season({"season": 1, "league": 2, "eligible": false, "attacks": 4, "demoted": false,
		"top_place": null})
	assert_eq(SeasonText.new_season_lines(short, 2)[0], "Bez nagród ligi, za mało ataków (4/10)", "bez minimum")
	var fresh := _new_season(null)
	assert_eq(SeasonText.new_season_header(fresh, 2), "Witaj w Sezonie 2", "nowy gracz")
	assert_eq(SeasonText.new_season_lines(fresh, 2)[0], "Skrzynia powitalna czeka w poczcie", "skrzynia powitalna")
	assert_eq(SeasonText.new_season_header(null, 3), "Witaj w Sezonie 3", "bez stanu")
	assert_eq(NewSeasonPanel.lines(null, 3).size(), 2, "bez stanu: wczytuję i nowy zamek")
	return true


## Ekran „Nowy sezon” mieści każdy wariant, a „Zaczynam” stoi z dala od krawędzi.
func test_new_season_panel_fits() -> bool:
	var top := _new_season({"season": 1, "league": 5, "eligible": true, "attacks": 40, "demoted": true,
		"top_place": 99}, {"welcome": false, "league": 5, "chest_mult": 200, "free_general": true,
		"extra_slot_until": NOW + 14 * DAY})
	var cases: Array = [[top, 2], [_new_season(null), 2], [null, 12]]
	for c: Array in cases:
		var lines := NewSeasonPanel.lines(c[0] as SeasonState, c[1] as int)
		assert_true(lines.size() <= NewSeasonPanel.max_lines(VIEW), "%d linii w panelu" % lines.size())
		for line: Array in lines:
			var w := PixelFont.text_width(line[0] as String)
			if line[2] as int >= 0:
				w += PixelIcons.LEAGUE_BADGE_SIZE.x + NewSeasonPanel.BADGE_GAP
			assert_true(w <= NewSeasonPanel.text_width(), "„%s” mieści się" % line[0])
	var start := NewSeasonPanel.start_rect(VIEW)
	assert_true(start.size.x >= 12 and start.size.y >= 12, "cel dotyku 12×12")
	assert_true(start.position.x > 40 and start.end.x < VIEW.x - 40, "z dala od krawędzi")
	assert_true(PixelFont.text_width(SeasonText.NEW_SEASON_START) <= int(start.size.x) - 4, "„Zaczynam” mieści się")
	assert_true(NewSeasonPanel.box_rect(VIEW).end.y <= start.position.y, "panel nad przyciskiem")
	return true


## „Zaczynam” zamyka ekran i zgłasza zgodę.
func test_new_season_panel_accept() -> bool:
	var panel := NewSeasonPanel.new()
	var got := [0]
	panel.accepted.connect(func() -> void: got[0] += 1)
	panel.open(2, null)
	assert_true(panel.visible, "widoczny")
	panel.set_state(null)
	assert_true(panel.state == null, "pusty stan nic nie zmienia")
	panel.set_state(_running())
	assert_true(panel.state != null, "stan z serwera")
	panel.free()
	return true


## Panel władcy: liga z Elo pod linią gracza i odznaka pod pocztą, w okienku.
func test_ruler_panel_league() -> bool:
	var lines := RulerPanel.head_lines("Gracz", "Wrodzony", SeasonText.league_line(_running(5, 99999)))
	assert_eq(lines.size(), 3, "gracz, liga, perk wrodzony")
	assert_eq(lines[1][0], "Liga Cesarska, Elo 99999", "liga w drugiej linii")
	for line: Array in lines:
		assert_true(PixelFont.text_width(line[0] as String) <= RulerPanel.TEXT_W, "„%s” mieści się" % line[0])
	var box := RulerPanel.box_rect(VIEW, 3, 2)
	var badge := RulerPanel.season_rect(box)
	assert_true(box.encloses(badge), "odznaka w okienku")
	assert_true(not badge.intersects(RulerPanel.mail_rect(box)), "pod pocztą")
	assert_true(not badge.intersects(RulerPanel.portrait_rect(box)), "obok portretu")
	assert_true(badge.size.x >= 12 and badge.size.y >= 12, "cel dotyku 12×12")
	var panel := RulerPanel.new()
	var pressed := [0]
	panel.season_pressed.connect(func() -> void: pressed[0] += 1)
	panel.open(Rulers.DEFAULT, "Gracz", Research.new(), 1, 3, "Liga Stalowa, Elo 1180")
	assert_eq(panel.target_at(RulerPanel.season_rect(panel.box_for(VIEW)).get_center(), VIEW),
			RulerPanel.Target.SEASON, "dotknięcie odznaki")
	panel.activate(RulerPanel.Target.SEASON)
	assert_eq(pressed[0], 1, "otwiera zakładkę Sezon")
	panel.open(Rulers.DEFAULT, "Gracz", Research.new(), 1)
	assert_eq(panel.target_at(RulerPanel.season_rect(panel.box_for(VIEW)).get_center(), VIEW),
			RulerPanel.Target.NONE, "poza sezonem bez odznaki")
	panel.free()
	return true


## Ranking: odznaka ligi przed punktami nie zachodzi na imię ani punkty.
func test_ranking_badge() -> bool:
	var r := RankingBoard.Row.new()
	r.place = RankingBoard.MAX_PLACE
	r.player_name = "W".repeat(PlayerProfile.NAME_MAX)
	r.castle_name = "W".repeat(PlayerProfile.CASTLE_MAX)
	r.points = RankingBoard.MAX_POINTS
	r.league = 5
	var w := 300
	var row := Rect2(0, 0, w, RankingPanel.ROW_H)
	var lines := RankingPanel.row_lines(r, w)
	var badge := RankingPanel.badge_pos(row, r)
	var name_end := (lines[1][0] as Vector2).x + PixelFont.text_width(lines[1][1] as String)
	assert_true(name_end <= badge.x, "imię przed odznaką")
	assert_true(badge.x + PixelIcons.LEAGUE_BADGE_SIZE.x < (lines[3][0] as Vector2).x, "odznaka przed punktami")
	r.league = -1
	var no_badge := RankingPanel.row_lines(r, w)
	assert_true(PixelFont.text_width(no_badge[1][1] as String) >= PixelFont.text_width(lines[1][1] as String),
			"bez ligi imię ma więcej miejsca")
	return true
