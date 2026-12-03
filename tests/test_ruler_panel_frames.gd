extends TestCase
## Widok władcy jako okienko w ramce epoki (#673): okienko, ramka portretu i linie mieszczą się w ekranie
## i w ramce, a Poczta i Zamknij stoją w górnych rogach okienka, obok wstęgi i tarczy.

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
				var mail := RulerPanel.mail_rect(box)
				var close := RulerPanel.close_rect(box)
				assert_true(mail.position.x < close.position.x and not mail.intersects(close), "Poczta z lewej, Zamknij z prawej")
				for b: Rect2 in [mail, close]:
					assert_eq(b.position, b.position.floor(), "przycisk w całych pikselach")
					assert_true(b.size.x >= 12 and b.size.y >= 12, "przycisk co najmniej 12×12")
					assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(b), "przycisk w okienku")
					assert_true(not b.intersects(ribbon), "przycisk obok wstęgi")
					assert_true(not b.intersects(RulerPanel.crest_rect(box)), "przycisk obok tarczy")
	return true


func test_portrait_and_lines_inside_frame() -> bool:
	for view in VIEWS:
		for head: int in [1, 2]:
			for perk: int in [0, 2]:
				var box := RulerPanel.box_rect(view, head, perk)
				var inner := box.grow(-PixelUi.PANEL_BORDER)
				var frame := RulerPanel.crest_rect(box)
				var portrait := RulerPanel.portrait_rect(box)
				assert_true(frame.encloses(portrait), "portret na tarczy")
				var mid := int(portrait.end.y - frame.position.y) - 1
				assert_true(PixelUi.crest_half(frame, mid) * 2 >= 3 * PixelUi.PANEL_BORDER, "tarcza pod portretem")
				assert_eq(portrait.size, Vector2(PortraitArt.SIZE * 2, PortraitArt.SIZE * 2), "portret 2×")
				assert_eq(frame.position, frame.position.floor(), "tarcza w całych pikselach")
				assert_true(inner.encloses(frame), "tarcza w okienku")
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


func test_crest_shape_narrows_to_point() -> bool:
	var r := Rect2(0, 0, RulerPanel.CREST_SIZE.x, RulerPanel.CREST_SIZE.y)
	var half := int(r.size.x / 2.0)
	assert_eq(PixelUi.crest_half(r, 0), half, "prosta góra tarczy")
	var last := half
	for y in int(r.size.y):
		var h := PixelUi.crest_half(r, y)
		assert_true(h <= last, "tarcza nie rozszerza się w dół (wiersz %d)" % y)
		last = h
	assert_true(PixelUi.crest_half(r, int(r.size.y) - 1) <= 1, "ostrze na dole")
	return true
