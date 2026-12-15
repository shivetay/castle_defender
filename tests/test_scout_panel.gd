extends TestCase
## Ekran Zwiady z karty Stanicy zwiadu: wiersz zwiadu w drodze (czas, postęp, czekanie na raport serwera), raporty od
## najnowszego, przycisk na karcie i układ mieszczący się w 320×180.

const U := UnitTypes.Unit
const O := ScoutConfig.Outcome
const B := Hud.CardButton
const T0 := 1_700_000_000_000
const VIEW := Vector2(320, 180)
const LEFT := 12.0
const RIGHT := 308.0


func _mission(s: Scouting, remote: String = "") -> void:
	var m := Scouting.Mission.new()
	m.target_key = "bot:1"
	m.target_name = "Gród"
	m.units = {U.TRACKER: 3}
	m.duration = 1
	m.start_ms = T0
	m.remote_id = remote
	s.mission = m


func _report(name: String, outcome: int, percent: int, returned: int) -> Scouting.Report:
	var rep := Scouting.Report.new()
	rep.target_key = name
	rep.target_name = name
	rep.outcome = outcome
	rep.percent = percent
	rep.sent = 5
	rep.returned = returned
	return rep


func test_mission_row() -> bool:
	var s := Scouting.new()
	assert_true(ScoutPanel.mission_row(s, T0).is_empty(), "nikt nie jest w drodze")
	_mission(s, "id")
	var total := ScoutConfig.duration_ms(1)
	@warning_ignore("integer_division")
	var row := ScoutPanel.mission_row(s, T0 + total / 2)
	assert_eq(row["name"], "Gród", "cel")
	assert_eq(row["scouts"], "3 zwiad.", "wysłani")
	@warning_ignore("integer_division")
	assert_eq(row["time"], "wróci za %s" % Hud.format_time(total / 2), "odliczanie")
	assert_eq(int(row["progress"]), 500, "połowa drogi")
	var due := ScoutPanel.mission_row(s, T0 + total + 5000)
	assert_eq(due["time"], "Zwiad wrócił: czekam na raport", "raport liczy serwer")
	assert_eq(int(due["progress"]), 1000, "pełny pasek")
	return true


func test_reports_newest_first() -> bool:
	var s := Scouting.new()
	s.reports = [_report("a", O.SUCCESS, 35, 5), _report("b", O.PARTIAL, 17, 3), _report("c", O.ESCAPED, 0, 5),
			_report("d", O.FAILED, 0, 0), _report("e", O.SUCCESS, 0, 5)] as Array[Scouting.Report]
	var rows := ScoutPanel.report_rows(s)
	var names: Array[String] = []
	var results: Array[String] = []
	for row in rows:
		names.append(row["name"] as String)
		results.append(row["result"] as String)
	assert_eq(names, ["e", "d", "c", "b", "a"] as Array[String], "od najnowszego")
	assert_eq(results, ["bez danych", "nieudany", "wykryty", "część: 17%", "35% zamku"] as Array[String], "wyniki")
	assert_eq(rows[3]["returned"], "wrócili 3/5", "ilu wróciło")
	return true


func test_card_button() -> bool:
	var buttons := Hud.card_buttons(false, false, false, false, false, false, true)
	assert_eq(buttons, [B.UPGRADE, B.DEMOLISH, B.SCOUTS, B.CLOSE] as Array[int], "Zwiady przed Zamknij")
	assert_true(not Hud.card_buttons().has(B.SCOUTS), "inne karty bez Zwiadów")
	var rects := Hud.card_rects(VIEW, false, false, false, false, false, false, true)
	var at := rects[2].get_center()
	assert_eq(Hud.target_at(at, VIEW, LEFT, RIGHT, false, true, false, false, false, false, false, false, false, false,
			false, false, false, false, true), Hud.Target.CARD + B.SCOUTS, "dotyk trafia w Zwiady")
	return true


func test_layout_fits() -> bool:
	var inner := RankingPanel.panel_rect(VIEW, LEFT, RIGHT).grow(-PixelUi.PANEL_BORDER)
	var fit := ScoutPanel.rows_fit(VIEW)
	assert_true(inner.encloses(ScoutPanel.mission_rect(LEFT, RIGHT)), "zwiad w drodze w panelu")
	assert_true(inner.encloses(ScoutPanel.row_rect(LEFT, RIGHT, fit - 1)), "ostatni raport w panelu")
	for r: Rect2 in [ScoutPanel.close_rect(VIEW, RIGHT), ScoutPanel.more_rect(VIEW, RIGHT)]:
		assert_true(r.size.x >= 12 and r.size.y >= 12 and r.end.x <= RIGHT, "cel dotyku w treści")
		assert_true(not r.intersects(RankingPanel.panel_rect(VIEW, LEFT, RIGHT)), "przycisk pod panelem")
	var more := ScoutPanel.more_rect(VIEW, RIGHT).get_center()
	assert_eq(ScoutPanel.target_at(more, VIEW, LEFT, RIGHT, fit), ScoutPanel.Target.NONE, "bez Dalej, gdy się mieści")
	assert_eq(ScoutPanel.target_at(more, VIEW, LEFT, RIGHT, fit + 1), ScoutPanel.Target.MORE, "Dalej")
	assert_eq(ScoutPanel.target_at(inner.get_center(), VIEW, LEFT, RIGHT, 0), ScoutPanel.Target.PANEL, "panel nie zamyka")
	return true


func test_texts_fit() -> bool:
	Lang.load_translations()
	var w := int(ScoutPanel.row_rect(LEFT, RIGHT, 0).size.x)
	for code: String in ["pl", "en"]:
		Lang.locale = code
		for text: String in [ScoutPanel.TITLE, ScoutPanel.MISSION_HEADER, ScoutPanel.REPORTS_HEADER, ScoutPanel.NO_MISSION,
				ScoutPanel.NO_REPORTS, ScoutPanel.WAITING]:
			assert_true(Lang.has_en(text), "EN dla „%s”" % text)
		for rep: Scouting.Report in [_report("x", O.SUCCESS, 80, 5), _report("x", O.PARTIAL, 80, 5),
				_report("x", O.ESCAPED, 0, 5), _report("x", O.FAILED, 0, 0), _report("x", O.SUCCESS, 0, 5)]:
			var returned := PixelFont.text_width(Lang.t("wrócili %d/%d") % [5, 5])
			assert_true(ScoutPanel.RESULT_X + PixelFont.text_width(ScoutPanel.result_text(rep)) + ScoutPanel.TEXT_GAP
					<= w - 3 - returned, "%s: „%s” mieści się" % [code, ScoutPanel.result_text(rep)])
		var s := Scouting.new()
		_mission(s, "id")
		var row := ScoutPanel.mission_row(s, T0 + ScoutConfig.duration_ms(1))
		var taken := PixelFont.text_width(row["time"] as String) + PixelFont.text_width(row["scouts"] as String) \
				+ 3 * ScoutPanel.TEXT_GAP + 3
		assert_true(w - taken - ScoutPanel.MISSION_TEXT_X >= 50, "%s: zostaje miejsce na nazwę celu" % code)
	Lang.locale = "pl"
	return true


func test_paging_and_close() -> bool:
	var s := Scouting.new()
	for i in Scouting.MAX_REPORTS:
		s.reports.append(_report("c%d" % i, O.SUCCESS, 20, 5))
	var panel := ScoutPanel.new()
	panel.open(s, T0)
	panel.activate(ScoutPanel.Target.MORE)
	assert_eq(panel.first, ScoutPanel.rows_fit(VIEW), "następna strona")
	panel.activate(ScoutPanel.Target.MORE)
	assert_eq(panel.first, 0, "po ostatniej znów pierwsza")
	panel.activate(ScoutPanel.Target.PANEL)
	assert_true(panel.visible, "dotyk panelu nic nie robi")
	panel.activate(ScoutPanel.Target.CLOSE)
	assert_true(not panel.visible, "Wróć zamyka")
	panel.free()
	return true
