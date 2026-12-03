extends TestCase
## Ekran Skład wyprawy (#653, #659, ADR 0063): zaznaczanie oddziałów w limitach, limity z ikonami, przewijanie
## i cele dotyku. Bez rysowania: sama logika panelu i układ w 320×180.

const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)
const LEFT := float(Hud.CORNER_INSET)
const RIGHT := 320.0 - Hud.CORNER_INSET


func _picker(rec: Recruitment, selected: Array[int], caps: Array[int]) -> ArmyPicker:
	var p := ArmyPicker.new()
	p.open(rec, rec.attack_ids(), selected, caps)
	return p


func test_toggle_respects_limits() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.AXE_WARRIOR, 5)
	var ballista := rec.add_squad(U.BALLISTA, 1)
	var p := _picker(rec, [a, b] as Array[int], [2, 30, 30] as Array[int])
	assert_eq(p.toggle(ballista), AttackPick.limit_message(AttackPick.Limit.AGE), "trzeci oddział ponad limit epoki")
	assert_eq(p.picked, [a, b] as Array[int], "wybór bez zmian")
	assert_eq(p.toggle(a), "", "odznaczenie zawsze przechodzi")
	assert_eq(p.toggle(ballista), "", "teraz balista się mieści")
	assert_eq(p.picked, [b, ballista] as Array[int], "w kolejności zamku")
	p.toggle(b)
	p.toggle(ballista)
	assert_true(not p.can_confirm(), "bez oddziałów Dalej nieaktywne")
	p.free()
	return true


func test_counter_fits_and_counts() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	rec.add_squad(U.BALLISTA, 1)
	var values := ArmyPicker.counter_values(rec, [a] as Array[int])
	assert_eq(values, [1, 10, 10 * UnitTypes.upkeep(U.AXE_WARRIOR)] as Array[int], "oddziały, jednostki i żywność")
	var caps: Array[int] = [8, 999, 999]
	assert_eq(ArmyPicker.limit_text(values, caps, 0), "1/8", "oddziały względem limitu")
	var widest: Array[int] = [8, 999, 9999]
	var room := ArmyPicker.next_rect(VIEW, RIGHT).position.x - LEFT
	assert_true(ArmyPicker.limits_width(widest, [8, 999, 9999] as Array[int]) < room, "limity nie wchodzą pod Dalej")
	return true


## Kafelki w 2 kolumnach w panelu, strzałki tylko przy przepełnionej liście, przewijanie o rząd.
func test_pages_and_touch_targets() -> bool:
	var fit := ArmyPicker.rows_fit(VIEW)
	assert_true(fit >= 4, "co najmniej 4 rzędy (jest %d)" % fit)
	var rec := Recruitment.new()
	for i in fit * ArmyPicker.COLS + 3:
		rec.add_squad(U.AXE_WARRIOR, 1)
	var p := _picker(rec, [] as Array[int], [8, 99, 99] as Array[int])
	assert_eq(p.page_ids().size(), fit * ArmyPicker.COLS, "pełny ekran kafelków")
	assert_eq(ArmyPicker.max_first_row(p.ids.size(), fit), 2, "dwa rzędy do przewinięcia")
	p._activate(ArmyPicker.Target.DOWN)
	p._activate(ArmyPicker.Target.DOWN)
	p._activate(ArmyPicker.Target.DOWN)
	assert_eq(p.first_row, 2, "w dół do końca")
	assert_eq(p.page_ids(), p.ids.slice(2 * ArmyPicker.COLS), "reszta po przewinięciu")
	p._activate(ArmyPicker.Target.UP)
	assert_eq(p.first_row, 1, "w górę o rząd")
	var box := ArmyPicker.panel_rect(VIEW, LEFT, RIGHT)
	assert_true(box.position.y - PixelUi.RIBBON_RISE >= Hud.BAR_H, "wstęga pod górnym paskiem")
	var last := ArmyPicker.tile_rect(LEFT, RIGHT, fit * ArmyPicker.COLS - 1, true)
	assert_true(last.size.y >= 12 and box.grow(-PixelUi.PANEL_BORDER).encloses(last), "kafelek ≥ 12 px w panelu")
	for r: Rect2 in [ArmyPicker.up_rect(RIGHT), ArmyPicker.down_rect(VIEW, RIGHT)]:
		assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(r) and not r.intersects(last), "strzałka obok kafelków")
	assert_true(not ArmyPicker.tile_rect(LEFT, RIGHT, 0, true).intersects(ArmyPicker.tile_rect(LEFT, RIGHT, 1, true)),
			"kolumny się nie stykają")
	var widest := ""
	for unit in UnitTypes.count():
		if PixelFont.text_width(UnitTypes.SHORT_NAMES[unit]) > PixelFont.text_width(widest):
			widest = UnitTypes.SHORT_NAMES[unit]
	assert_true(12 + PixelFont.text_width(widest) + 4 + PixelFont.text_width(ArmyPicker.count_text(99)) + 9 <= last.size.x,
			"najdłuższa nazwa i liczba w kafelku")
	assert_eq(ArmyPicker.target_at(last.get_center(), VIEW, LEFT, RIGHT, fit * ArmyPicker.COLS, p.ids.size()),
			ArmyPicker.Target.ROW + fit * ArmyPicker.COLS - 1, "dotyk w kafelek")
	assert_eq(ArmyPicker.target_at(ArmyPicker.down_rect(VIEW, RIGHT).get_center(), VIEW, LEFT, RIGHT, 0, p.ids.size()),
			ArmyPicker.Target.DOWN, "strzałka w dół")
	assert_eq(ArmyPicker.target_at(ArmyPicker.up_rect(RIGHT).get_center(), VIEW, LEFT, RIGHT, 0, 2),
			ArmyPicker.Target.NONE, "krótka lista bez strzałek")
	assert_eq(ArmyPicker.target_at(ArmyPicker.next_rect(VIEW, RIGHT).get_center(), VIEW, LEFT, RIGHT, 0, 1),
			ArmyPicker.Target.NEXT, "Dalej")
	p.free()
	return true


func test_count_text() -> bool:
	assert_eq(ArmyPicker.count_text(5), "×5", "liczba w oddziale")
	return true
