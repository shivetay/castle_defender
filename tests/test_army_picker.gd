extends TestCase
## Ekran Skład wyprawy (#653, #659, ADR 0063): zaznaczanie oddziałów w limitach, licznik, strony listy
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
	var text := ArmyPicker.counter_text(rec, [a] as Array[int], [8, 999, 999] as Array[int])
	assert_eq(text, "Oddziały 1/8, jedn. 10/999, Ży 10/999", "oddziały, jednostki i żywność")
	assert_true(PixelFont.text_width(text) <= int(RIGHT - LEFT), "licznik mieści się w 320 px")
	return true


func test_pages_and_touch_targets() -> bool:
	var rec := Recruitment.new()
	for i in ArmyPicker.ROWS + 2:
		rec.add_squad(U.AXE_WARRIOR, 1)
	var p := _picker(rec, [] as Array[int], [8, 99, 99] as Array[int])
	assert_eq(ArmyPicker.page_count(p.ids.size()), 2, "8 oddziałów na 2 stronach")
	assert_eq(p.page_ids().size(), ArmyPicker.ROWS, "pełna pierwsza strona")
	p.page = 1
	assert_eq(p.page_ids(), p.ids.slice(ArmyPicker.ROWS), "reszta na drugiej")
	var row := ArmyPicker.row_rect(LEFT, RIGHT, ArmyPicker.ROWS - 1)
	assert_true(row.size.y >= 12, "wiersz co najmniej 12 px")
	assert_true(row.end.y < ArmyPicker.counter_y(VIEW), "lista nad licznikiem")
	assert_true(ArmyPicker.counter_y(VIEW) + PixelFont.LINE <= Hud.row_y(VIEW), "licznik nad przyciskami")
	assert_eq(ArmyPicker.target_at(row.get_center(), VIEW, LEFT, RIGHT, ArmyPicker.ROWS, 2),
			ArmyPicker.Target.ROW + ArmyPicker.ROWS - 1, "dotyk w wiersz")
	assert_eq(ArmyPicker.target_at(ArmyPicker.next_rect(VIEW, RIGHT).get_center(), VIEW, LEFT, RIGHT, 0, 1),
			ArmyPicker.Target.NEXT, "Dalej")
	assert_eq(ArmyPicker.target_at(ArmyPicker.page_rect(VIEW, LEFT).get_center(), VIEW, LEFT, RIGHT, 0, 1),
			ArmyPicker.Target.NONE, "bez stron nie ma przycisku strony")
	p.free()
	return true


func test_row_text() -> bool:
	assert_eq(ArmyPicker.row_text(U.AXE_WARRIOR, 5), "%s: 5" % UnitTypes.unit_name(U.AXE_WARRIOR), "rodzaj i liczba")
	return true
