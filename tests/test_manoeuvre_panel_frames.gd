extends TestCase
## Manewry i Atak w ramkach epoki (#673): lista manewrów w panelu ze wstęgą nad dolnym panelem, panel
## kurczy się do liczby wierszy, „Unosi łupu” stoi nad dolnym panelem, dotknięcie panelu nie idzie do mapy,
## a kafelek oddziału jest wspólny dla Ataku i Obrony.

const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const VIEW := Vector2(320, 180)


func test_picker_panel_above_bottom_panel() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var bottom := AttackPanel.panel_rect(VIEW, b.x, b.y)
	var column := Hud.column_rect(b.y, 0)
	for rows in range(1, AttackPanel.PICK_ROWS + 1):
		var box := AttackPanel.picker_box(b.x, b.y, rows)
		var inner := box.grow(-PixelUi.PANEL_BORDER)
		assert_true(box.end.y <= bottom.position.y, "%d wierszy: panel listy nad dolnym panelem" % rows)
		assert_true(box.end.x < column.position.x, "%d wierszy: obok kolumny przycisków" % rows)
		assert_true(PixelUi.ribbon_rect(box, "Manewry: 1. Topornik").position.y >= Hud.BAR_H, "wstęga pod górnym paskiem")
		for i in rows:
			var row := AttackPanel.pick_rect(b.y, b.x, i)
			assert_true(inner.encloses(row), "%d wierszy: wiersz %d w ramce panelu" % [rows, i])
			assert_true(row.size.y >= 2 * PixelFont.LINE + 2, "dwie linie napisu w wierszu")
	assert_true(AttackPanel.picker_box(b.x, b.y, 2).size.y < AttackPanel.picker_box(b.x, b.y, 5).size.y,
			"krótka strona: mniejszy panel")
	return true


func test_picker_titles_fit_ribbon() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var box := AttackPanel.picker_box(b.x, b.y)
	for u in UnitTypes.count():
		var title := AttackPanel.picker_title(9, u)
		assert_true(PixelUi.ribbon_rect(box, title).end.x <= box.end.x - PixelUi.PANEL_BORDER, "„%s” mieści się na wstędze" % title)
	assert_eq(AttackPanel.picker_title(1, U.AXE_WARRIOR), "Manewry: 1. %s" % UnitTypes.SHORT_NAMES[U.AXE_WARRIOR], "napis wstęgi")
	return true


func test_capacity_and_panel_taps() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var bottom := AttackPanel.panel_rect(VIEW, b.x, b.y)
	var cap := AttackPanel.capacity_rect(VIEW, b.x, b.y)
	assert_true(cap.end.y <= bottom.position.y, "Unosi łupu nad dolnym panelem")
	var inner := bottom.grow(-PixelUi.PANEL_BORDER)
	assert_true(inner.encloses(AttackPanel.info_rect(VIEW, b.x, b.y)), "opis rozkazu w ramce")
	var most := AttackPlan.max_squads(Ages.COUNT - 1)
	for i in most:
		var r := AttackPanel.squad_rect(VIEW, b.x, i, AttackPanel.squad_step(b.x, b.y, most))
		assert_true(inner.encloses(r), "kafelek %d w ramce" % i)
	var info := AttackPanel.info_rect(VIEW, b.x, b.y)
	assert_eq(AttackPanel.target_at(info.get_center(), VIEW, b.x, b.y, 2), AttackPanel.Target.PANEL, "opis zostaje w panelu")
	assert_eq(AttackPanel.target_at(AttackPanel.squad_rect(VIEW, b.x, 1).get_center(), VIEW, b.x, b.y, 2),
			AttackPanel.Target.SQUAD + 1, "kafelek wybiera oddział")
	assert_eq(AttackPanel.target_at(Vector2(150, 80), VIEW, b.x, b.y, 2), AttackPanel.Target.NONE, "mapa")
	var planner := AttackPlanner.new()
	planner.plan = AttackPlan.new()
	planner.squads = [[U.PEASANT, 5], [U.PEASANT, 3]]
	AttackPlanner.fit_plan(planner.plan, 2)
	var panel := AttackPanel.new()
	panel.planner = planner
	panel.activate(AttackPanel.Target.PANEL)
	assert_eq(planner.selected, 1, "panel nie zmienia wyboru")
	assert_true(not panel.picking, "ani nie otwiera listy")
	panel.free()
	planner.free()
	return true


## Kafelek oddziału (Atak i Obrona): napis „numer×liczba” mieści się między znakiem klasy a znacznikiem.
func test_squad_tile_label_fits() -> bool:
	var room := AttackPanel.SQUAD_TILE_MIN - 2 * AttackPanel.TILE_IN - PixelIcons.SIZE - 1 - 3
	assert_true(PixelFont.text_width("9×99") <= room, "„9×99” mieści się w najwęższym kafelku")
	assert_eq(DefensePanel.TILE_IN, AttackPanel.TILE_IN, "Obrona i Atak: ten sam kafelek")
	assert_eq(DefensePanel.panel_rect(VIEW, 12, 308), AttackPanel.panel_rect(VIEW, 12, 308), "i ten sam dolny panel")
	return true


## „Rezerwa: M oddz.” (#691) w wierszu kafelków 1. fali: przy 4 oddziałach pełny napis obok kafelków, w epoce I (5)
## bez „oddz.”, od II skrót, zawsze w ramce panelu i za kafelkami.
func test_reserve_line_fits() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var inner := AttackPanel.panel_rect(VIEW, b.x, b.y).grow(-PixelUi.PANEL_BORDER)
	for age in Ages.COUNT:
		var tiles := AttackPlan.max_squads(age)
		var m := tiles
		var text := AttackPanel.reserve_fit(VIEW, b.x, b.y, tiles, m)
		assert_eq(text, ("Rezerwa: %d" if age == 0 else "Rez. %d") % m, "epoka %d: napis" % age)
		var r := AttackPanel.reserve_rect(VIEW, b.y, text)
		assert_true(r.position.x > AttackPanel.squad_rect(VIEW, b.x, tiles - 1, AttackPanel.squad_step(b.x, b.y, tiles)).end.x, "epoka %d: za kafelkami" % age)
		assert_true(inner.encloses(r), "epoka %d: w ramce panelu" % age)
	assert_eq(AttackPanel.reserve_fit(VIEW, b.x, b.y, 4, 4), AttackPanel.reserve_text(4), "4 oddziały: pełny napis")
	assert_eq(AttackPanel.reserve_text(2), "Rezerwa: 2 oddz.", "napis")
	return true
