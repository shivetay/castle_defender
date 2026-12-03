extends TestCase
## Widok władcy jako okienko w ramce epoki (#673): okienko, ramka portretu i linie mieszczą się w ekranie
## i w ramce, a Poczta i Zamknij w rogach nie nachodzą na okienko.

const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(400, 180)]


func _research_with_perk() -> Research:
	var r := Research.new()
	r.done["A60"] = true
	r.done["A61"] = true
	return r


func test_box_fits_screen_and_keeps_corners_free() -> bool:
	for view in VIEWS:
		for head: int in [1, 2]:
			for perk: int in [0, 2]:
				var box := RulerPanel.box_rect(view, head, perk)
				var ribbon := PixelUi.ribbon_rect(box, Rulers.ruler_name(Rulers.DEFAULT), true)
				assert_eq(box.position, box.position.floor(), "okienko w całych pikselach")
				assert_true(Hud.backdrop_rect(view).encloses(box), "okienko nad dolnym paskiem")
				assert_true(ribbon.position.y >= 0, "wstęga w ekranie")
				for b: Rect2 in [RulerPanel.mail_rect(view), RulerPanel.close_rect(view)]:
					assert_true(not b.intersects(box) and not b.intersects(ribbon), "przycisk w rogu poza okienkiem")
	return true


func test_portrait_and_lines_inside_frame() -> bool:
	for view in VIEWS:
		for head: int in [1, 2]:
			for perk: int in [0, 2]:
				var box := RulerPanel.box_rect(view, head, perk)
				var inner := box.grow(-PixelUi.PANEL_BORDER)
				var frame := RulerPanel.portrait_frame_rect(box)
				var portrait := RulerPanel.portrait_rect(box)
				assert_eq(portrait.size, Vector2(PortraitArt.SIZE * 2, PortraitArt.SIZE * 2), "portret 2×")
				assert_eq(frame.position, frame.position.floor(), "ramka portretu w całych pikselach")
				assert_true(inner.encloses(frame), "ramka portretu w okienku")
				var ribbon := PixelUi.ribbon_rect(box, Rulers.ruler_name(Rulers.DEFAULT), true)
				assert_true(frame.position.y >= ribbon.end.y, "portret pod wstęgą")
				var last: float = RulerPanel.text_top(box) + head * RulerPanel.LINE_H
				if perk > 0:
					assert_true(RulerPanel.rule_y(box, head) >= last, "listwa pod liniami gracza")
					last = RulerPanel.perk_top(box, head) + perk * RulerPanel.LINE_H
				assert_true(last <= box.end.y - PixelUi.PANEL_BORDER - 2, "linie nad dolną ramką")
	return true


func test_lines_split_head_and_perk() -> bool:
	var r := _research_with_perk()
	assert_eq(RulerPanel.head_lines("Gracz", "").size(), 1, "bez perka wrodzonego jedna linia")
	assert_eq(RulerPanel.head_lines("Gracz", "Wrodzony").size(), 2, "perk wrodzony nad listwą")
	assert_eq(RulerPanel.perk_lines(Research.new(), 1).size(), 0, "bez perka z badań bez listwy")
	assert_eq(RulerPanel.perk_lines(r, 1).size(), 2, "nazwa i opis pod listwą")
	for entry: Array in RulerPanel.info_lines("Gracz: Bolesław · Zamek: Wawel", "", r, 1):
		assert_true(PixelFont.text_width(str(entry[0])) <= RulerPanel.TEXT_W, "„%s” mieści się" % entry[0])
	assert_true(RulerPanel.TEXT_W + 2 * RulerPanel.PAD <= RulerPanel.WIDTH, "tekst w ramce okienka")
	return true
