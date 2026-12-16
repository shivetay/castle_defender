extends TestCase
## Ekran Skład wyprawy (#653, #659, ADR 0063) w najwyżej 4 falach (#691, ADR 0070, ADR 0172): oddziały do fal w limitach, zakładki
## fal, licznik, strony listy i cele dotyku. Bez rysowania: sama logika panelu i układ w 320×180.

const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)
const LEFT := float(Hud.CORNER_INSET)
const RIGHT := 320.0 - Hud.CORNER_INSET


func _picker(rec: Recruitment, selected: Array, caps: Array[int]) -> ArmyPicker:
	var p := ArmyPicker.new()
	p.open(rec, rec.attack_ids(), selected, caps)
	return p


func test_toggle_respects_limits() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.AXE_WARRIOR, 5)
	var ballista := rec.add_squad(U.BALLISTA, 1)
	var p := _picker(rec, [[a, b], []], [2, 30, 60] as Array[int])
	assert_eq(p.toggle(ballista), Lang.t(ArmyPicker.FULL_HINT) % 1, "trzeci oddział ponad limit fali")
	assert_eq(p.waves, [[a, b], [], [], []], "wybór bez zmian")
	assert_eq(p.toggle(a), "", "odznaczenie zawsze przechodzi")
	assert_eq(p.toggle(ballista), "", "teraz balista się mieści")
	assert_eq(p.waves, [[b, ballista], [], [], []], "w kolejności dotknięć")
	assert_eq(p.order_of(ballista), 2, "balista wchodzi druga")
	p.toggle(b)
	p.toggle(ballista)
	assert_true(not p.can_confirm(), "bez oddziałów 1. fali Dalej nieaktywne")
	p.free()
	return true


## Dotknięcie w drugiej fali: wolny oddział idzie na jej koniec, oddział z 1. fali przechodzi, a własny wypada.
func test_toggle_moves_between_waves() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.ARCHER, 5)
	var c := rec.add_squad(U.AXE_WARRIOR, 5)
	var p := _picker(rec, [[a, b], []], [2, 30, 60] as Array[int])
	p.active = 1
	assert_eq(p.toggle(c), "", "wolny do 2. fali")
	assert_eq(p.toggle(a), "", "z 1. fali do 2.")
	assert_eq(p.waves, [[b], [c, a], [], []], "kolejność wejścia w fali")
	assert_eq(p.wave_of(a), 1, "a w 2. fali")
	assert_eq(p.toggle(b), Lang.t(ArmyPicker.FULL_HINT) % 2, "3. oddział ponad limit 2. fali")
	assert_eq(p.toggle(c), "", "własny wypada")
	assert_eq(p.waves, [[b], [a], [], []], "c wolny")
	assert_eq(p.wave_of(c), -1, "c nie idzie")
	assert_eq(p.order_of(c), 0, "bez kolejności")
	assert_true(p.can_confirm(), "1. fala niepusta")
	p.free()
	return true


## Pusta fala w środku (ADR 0172): Dalej nie przechodzi i mówi, która fala jest pusta; puste fale na końcu są w porządku.
func test_gap_blocks_confirm() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.AXE_WARRIOR, 5)
	var c := rec.add_squad(U.AXE_WARRIOR, 3)
	var got: Array = []
	var hints: Array[String] = []
	for w: Array in [[[a], [], [b], []], [[a], [b], [], [c]], [[], [a], [], []], [[a], [b], [c], []]]:
		var p := _picker(rec, w, [2, 30, 60] as Array[int])
		p.confirmed.connect(func(out: Array) -> void: got.append(out))
		p.hint.connect(func(text: String) -> void: hints.append(text))
		p._activate(ArmyPicker.Target.NEXT)
		p.free()
	assert_eq(hints, [Lang.t(ArmyPicker.GAP_HINT) % 2, Lang.t(ArmyPicker.GAP_HINT) % 3, Lang.t(ArmyPicker.EMPTY_HINT)] as Array[String],
			"komunikat wskazuje pustą falę")
	assert_eq(got, [[[a], [b], [c], []]], "przechodzi tylko skład bez luki")
	return true


## Repro z zamku test10 (0.22.0): 15 oddziałów przy limicie 5 na falę. Na początku wypełniona jest tylko fala 1, więc
## wolny oddział od razu wchodzi do fali 3; lista zaczyna się od oddziałów wybranej fali, potem wolne, potem reszta.
func test_fresh_army_fills_third_wave() -> bool:
	var rec := Recruitment.new()
	for i in 15:
		rec.add_squad(U.AXE_WARRIOR, 4)
	var caps: Array[int] = [5, 100, 999]
	var p := _picker(rec, AttackPick.new().resolve_waves(rec, [] as Array[int], caps), caps)
	assert_eq(p.waves, [[1, 2, 3, 4, 5], [], [], []], "na początku tylko fala 1")
	p._activate(ArmyPicker.Target.TAB + 1)
	assert_eq(p.page_ids(), [6, 7, 8, 9, 10, 11] as Array[int], "pusta fala: najpierw wolne")
	p._activate(ArmyPicker.Target.ROW)
	assert_eq(p.page_ids()[0], 6, "wiersze nie skaczą po dotknięciu")
	p.page = 1
	p._activate(ArmyPicker.Target.TAB + 2)
	assert_eq(p.page, 0, "zakładka wraca na 1. stronę")
	p._activate(ArmyPicker.Target.ROW + 1)
	p._activate(ArmyPicker.Target.ROW)
	assert_eq(p.waves, [[1, 2, 3, 4, 5], [6], [8, 7], []], "wolne oddziały w fali 3")
	p._activate(ArmyPicker.Target.TAB + 2)
	assert_eq(p.rows_order, [8, 7, 9, 10, 11, 12, 13, 14, 15, 1, 2, 3, 4, 5, 6] as Array[int], "fala 3, wolne, inne fale")
	p._activate(ArmyPicker.Target.TAB)
	assert_eq(p.toggle(9), Lang.t(ArmyPicker.FULL_HINT) % 1, "pełna fala mówi, co zrobić")
	p.free()
	return true


## Zakładki fal: dotyk przełącza aktywną falę, a Dalej oddaje obie fale.
func test_tabs_switch_and_confirm() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.ARCHER, 5)
	var c := rec.add_squad(U.ARCHER, 4)
	var d := rec.add_squad(U.ARCHER, 3)
	var p := _picker(rec, [[a], [b, d], [c]], [3, 30, 60] as Array[int])
	var got: Array = []
	p.confirmed.connect(func(w: Array) -> void: got.append_array(w))
	p._activate(ArmyPicker.Target.TAB + 1)
	assert_eq(p.active, 1, "2. fala aktywna")
	p._activate(ArmyPicker.Target.TAB)
	assert_eq(p.active, 0, "1. fala aktywna")
	p._activate(ArmyPicker.Target.TAB + 3)
	assert_eq(p.active, 3, "4. fala aktywna")
	assert_eq(p.toggle(d), "", "z 2. fali do 4.")
	p._activate(ArmyPicker.Target.NEXT)
	assert_eq(got, [[a], [b], [c], [d]], "wszystkie fale")
	p.free()
	return true


func test_counter_fits_and_counts() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.BALLISTA, 1)
	var text := ArmyPicker.counter_text(rec, [[a], [b]], [8, 999, 999] as Array[int])
	assert_eq(text, "Razem: 151 ludzi, miejsca 11/999, Ży 26/999", "ludzie (#862), miejsca i żywność obu fal (ADR 0145: ×2)")
	assert_true(PixelFont.text_width(text) <= int(RIGHT - LEFT), "licznik mieści się w 320 px")
	for t: String in [ArmyPicker.HINT, ArmyPicker.EMPTY_HINT, ArmyPicker.GAP_HINT, ArmyPicker.FULL_HINT]:
		assert_true(PixelFont.text_width(t) <= int(RIGHT - LEFT), "podpowiedź mieści się: %s" % t)
	return true


## Zakładki „Fala N L/L” przy najwyższym limicie epoki: cel dotyku co najmniej 12×12, bez nakładania na tytuł
## i na siebie, nad listą, w granicach treści.
func test_tabs_layout() -> bool:
	var limit := 8
	var title_end := LEFT + PixelFont.text_width(ArmyPicker.TITLE)
	var last_end := title_end
	for i in BattleConfig.ATTACK_WAVES:
		var r := ArmyPicker.tab_rect(i, RIGHT, limit)
		assert_true(r.size.x >= 12 and r.size.y >= 12, "zakładka co najmniej 12×12")
		assert_true(r.position.x > last_end, "zakładka za tytułem i za poprzednią")
		assert_true(r.end.y + PixelUi.TAB_JOIN <= ArmyPicker.row_rect(LEFT, RIGHT, 0).position.y, "nad listą")
		assert_true(PixelFont.text_width(ArmyPicker.tab_label(i, limit, limit)) <= int(r.size.x) - 2, "napis się mieści")
		assert_eq(ArmyPicker.target_at(r.get_center(), VIEW, LEFT, RIGHT, 0, 1, limit), ArmyPicker.Target.TAB + i,
				"dotyk w falę %d" % (i + 1))
		last_end = r.end.x
	assert_true(last_end <= RIGHT, "w granicach treści")
	var row := ArmyPicker.row_rect(LEFT, RIGHT, 0)
	var box := ArmyPicker.box_rect(row)
	assert_true(row.encloses(box), "kwadrat fali w wierszu")
	assert_true(PixelFont.text_width(ArmyPicker.order_text(16)) < row.size.x / 4, "kolejność wąska")
	return true


func test_pages_and_touch_targets() -> bool:
	var rec := Recruitment.new()
	for i in ArmyPicker.ROWS + 2:
		rec.add_squad(U.AXE_WARRIOR, 1)
	var p := _picker(rec, [] as Array[int], [8, 99, 99] as Array[int])
	assert_eq(ArmyPicker.page_count(p.ids.size()), 2, "8 oddziałów na 2 stronach")
	assert_eq(p.page_ids().size(), ArmyPicker.ROWS, "pełna pierwsza strona")
	p.page = 1
	assert_eq(p.page_ids(), p.rows_order.slice(ArmyPicker.ROWS), "reszta na drugiej")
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
