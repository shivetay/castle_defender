extends TestCase
## Oko nowego raportu zwiadu przy portrecie i okno raportu (Atakuj, Odrzuć): stan w zapisie, cel ataku, układ i dotyk.

const U := UnitTypes.Unit
const O := ScoutConfig.Outcome
const T := ScoutNotice.Target
const T0 := 1_700_000_000_000
const VIEW := Vector2(320, 180)
const PLAYER := "11111111-2222-3333-4444-555555555555"


func _mission(key: String, remote: String = "") -> Scouting.Mission:
	var m := Scouting.Mission.new()
	m.target_key = key
	m.target_name = "Gród"
	m.units = {U.TRACKER: 3}
	m.start_ms = T0
	m.remote_id = remote
	return m


func _report(outcome: int, percent: int) -> Scouting.Report:
	var rep := Scouting.Report.new()
	rep.target_key = "bot:4"
	rep.target_name = "Bardzo długa nazwa zamku nad rzeką"
	rep.outcome = outcome
	rep.percent = percent
	rep.sent = 10
	rep.returned = 10
	return rep


func test_finished_scout_waits_for_decision() -> bool:
	var s := Scouting.new()
	s.mission = _mission("bot:3")
	assert_true(s.unseen_report() == null, "zwiad w drodze: bez oka")
	var rep := s.update(s.mission.finish_ms(), Recruitment.new())
	assert_true(rep != null and s.unseen_report() == rep, "po powrocie raport czeka")
	var back := Scouting.new()
	back.load_data(s.save_data(), T0)
	assert_true(back.unseen_report() != null, "oko przeżywa zapis gry")
	rep.unseen = false
	assert_true(s.unseen_report() == null and s.reports.size() == 1, "Odrzuć: oko gaśnie, raport zostaje")
	back.load_data(s.save_data(), T0)
	assert_true(back.unseen_report() == null, "decyzja w zapisie")
	return true


func test_old_save_has_no_eye() -> bool:
	var s := Scouting.new()
	s.load_data({"reports": [{"key": "bot:1", "name": "a", "outcome": O.SUCCESS, "percent": 30}]}, T0)
	assert_eq(s.reports.size(), 1, "raport ze starego zapisu")
	assert_true(s.unseen_report() == null, "stare raporty bez oka")
	return true


func test_newest_first() -> bool:
	var s := Scouting.new()
	var a := _report(O.SUCCESS, 30)
	var b := _report(O.SUCCESS, 30)
	a.unseen = true
	b.unseen = true
	s.reports = [a, b] as Array[Scouting.Report]
	assert_true(s.unseen_report() == b, "najnowszy")
	b.unseen = false
	assert_true(s.unseen_report() == a, "potem starszy")
	return true


func test_player_report_target() -> bool:
	var s := Scouting.new()
	s.mission = _mission("gracz:" + PLAYER, "id")
	s.mission.revenge_of = "atak"
	s.mission.ruler = Rulers.SALADYN
	var back := Scouting.new()
	back.load_data(s.save_data(), T0)
	var rows: Array[Dictionary] = [{"id": "id", "finished": true, "outcome": O.ESCAPED, "returned": 3, "percent": 0}]
	var rep := back.apply_reports(rows, Recruitment.new(), back.mission.finish_ms())
	assert_true(rep != null and rep.unseen, "raport serwera czeka na decyzję")
	var t := rep.target()
	assert_true(not t.is_bot, "gracz")
	assert_eq(t.player_id, PLAYER, "id obrońcy")
	assert_eq(t.revenge_of, "atak", "Odwet zostaje Odwetem")
	assert_eq(t.key(), rep.target_key, "ten sam klucz")
	assert_eq(t.ruler, Rulers.SALADYN, "władca celu dla pustyni w planie (#1407)")
	var saved := back.save_data()
	var kept := Scouting.new()
	kept.load_data(saved, T0)
	assert_eq(kept.reports[0].target().ruler, Rulers.SALADYN, "władca w zapisanym raporcie")
	((saved["reports"] as Array)[0] as Dictionary).erase("ruler")
	kept.load_data(saved, T0)
	assert_eq(kept.reports[0].target().ruler, Rulers.DEFAULT, "stary raport bez władcy")
	var bot := _report(O.SUCCESS, 30).target()
	assert_true(bot.is_bot and bot.bot_idx == 4, "zamek-bot po numerze")
	return true


func test_stale_player_intel() -> bool:
	var rep := _report(O.SUCCESS, 35)
	rep.finished_ms = T0
	assert_true(not rep.is_stale(T0 + 2 * Scouting.INTEL_MS), "raport o bocie się nie starzeje")
	rep.target_key = "gracz:" + PLAYER
	var last := T0 + Scouting.INTEL_MS - 1
	assert_true(not rep.is_stale(last) and rep.is_stale(last + 1), "dane o graczu ważne 24 h, jak na serwerze")
	assert_true(" ".join(ScoutNotice.content_lines(rep, last)).contains("odsłoni"), "świeże dane")
	for lang in ["pl", "en"] as Array[String]:
		TranslationServer.set_locale(lang)
		var lines := ScoutNotice.content_lines(rep, last + 1)
		for line in lines:
			assert_true(PixelFont.text_width(line) <= ScoutNotice.WIDTH - 2 * PixelUi.PANEL_PAD, "mieści się: " + line)
		assert_true(Rect2(0, Hud.BAR_H, 320, 180 - 2 * Hud.BAR_H).encloses(ScoutNotice.panel_rect(VIEW, lines.size())), "okno na ekranie")
	TranslationServer.set_locale("pl")
	assert_true(" ".join(ScoutNotice.content_lines(rep, last + 1)).contains("starsze niż doba"), "stare dane")
	return true


func test_eye_rect() -> bool:
	var portrait := Hud.portrait_rect(12.0, false)
	var taken: Array[Rect2] = [portrait, Hud.tax_rect(portrait), Hud.gift_rect(portrait, true)]
	var eye := Hud.scout_news_rect(portrait, true, true)
	for r in taken:
		assert_true(not eye.intersects(r), "oko nie zachodzi na portret, skrzynię i dar")
	assert_true(eye.size.x >= 12 and eye.size.y >= 12, "cel dotyku 12×12")
	assert_eq(Hud.scout_news_rect(portrait, false, false), Hud.tax_rect(portrait), "samo oko tuż przy portrecie")
	return true


func test_notice_layout() -> bool:
	for lang in ["pl", "en"] as Array[String]:
		TranslationServer.set_locale(lang)
		for o in [O.SUCCESS, O.PARTIAL, O.ESCAPED, O.FAILED] as Array[int]:
			var lines := ScoutNotice.content_lines(_report(o, 35 if o == O.SUCCESS or o == O.PARTIAL else 0), T0)
			for line in lines:
				assert_true(PixelFont.text_width(line) <= ScoutNotice.WIDTH - 2 * PixelUi.PANEL_PAD, "mieści się: " + line)
			var p := ScoutNotice.panel_rect(VIEW, lines.size())
			assert_true(Rect2(0, Hud.BAR_H, 320, 180 - 2 * Hud.BAR_H).encloses(p), "okno na ekranie")
			assert_true(p.encloses(ScoutNotice.attack_rect(VIEW, lines.size())), "Atakuj w oknie")
			assert_true(p.encloses(ScoutNotice.dismiss_rect(VIEW, lines.size())), "Odrzuć w oknie")
	TranslationServer.set_locale("pl")
	return true


func test_notice_touch() -> bool:
	assert_eq(ScoutNotice.target_at(ScoutNotice.attack_rect(VIEW, 3).get_center(), VIEW, 3), T.ATTACK, "Atakuj")
	assert_eq(ScoutNotice.target_at(ScoutNotice.dismiss_rect(VIEW, 3).get_center(), VIEW, 3), T.DISMISS, "Odrzuć")
	assert_eq(ScoutNotice.target_at(Vector2(2, 90), VIEW, 3), T.OUTSIDE, "obok okna")
	var got: Array[String] = []
	var n := ScoutNotice.new()
	n.attack_requested.connect(func(_r: Scouting.Report) -> void: got.append("atak"))
	n.dismissed.connect(func(_r: Scouting.Report) -> void: got.append("odrzuć"))
	n.closed.connect(func() -> void: got.append("zamknij"))
	for t in [T.PANEL, T.ATTACK, T.DISMISS, T.OUTSIDE] as Array[int]:
		n.open(_report(O.SUCCESS, 35), T0)
		n.choose(t)
	assert_eq(got, ["atak", "odrzuć", "zamknij"] as Array[String], "sygnały")
	n.free()
	return true
