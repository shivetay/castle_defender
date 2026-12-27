extends TestCase
## Ekran Skład wyprawy (#653, #659, ADR 0063) w najwyżej 4 falach (#691, ADR 0070, ADR 0172): oddziały do fal w limitach, zakładki
## fal, suma z ikonami, przewijanie i cele dotyku. Bez rysowania: sama logika panelu i układ w 320×180.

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
		p.confirmed.connect(func(out: Array, _tent: bool, _wagons: int) -> void: got.append(out))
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
	assert_eq(p.page_ids().slice(0, 4), [6, 7, 8, 9] as Array[int], "pusta fala: najpierw wolne")
	p._activate(ArmyPicker.Target.ROW)
	assert_eq(p.page_ids()[0], 6, "kafelki nie skaczą po dotknięciu")
	p._activate(ArmyPicker.Target.DOWN)
	assert_eq(p.first_row, 1, "lista przewinięta")
	p._activate(ArmyPicker.Target.TAB + 2)
	assert_eq(p.first_row, 0, "zakładka wraca na górę listy")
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
	p.confirmed.connect(func(w: Array, _tent: bool, _wagons: int) -> void: got.append_array(w))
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


func test_totals_fit_and_count() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.BALLISTA, 1)
	var caps: Array[int] = [8, 999, 999]
	var sum := ArmyPicker.totals(rec, [[a], [b]])
	assert_eq(sum, [151, 11, 26] as Array[int], "ludzie (#862), miejsca i żywność obu fal (ADR 0145: ×2)")
	assert_eq(ArmyPicker.total_text(sum, caps, 0), "151 ludzi", "ludzie bez limitu")
	assert_eq(ArmyPicker.total_text(sum, caps, 1), "11/999", "miejsca względem limitu")
	var room := ArmyPicker.next_rect(VIEW, RIGHT).position.x - LEFT
	assert_true(ArmyPicker.totals_width([9999, 999, 9999] as Array[int], [8, 999, 9999] as Array[int]) < room,
			"suma nie wchodzi pod Dalej")
	for t: String in [ArmyPicker.HINT, ArmyPicker.EMPTY_HINT, ArmyPicker.GAP_HINT, ArmyPicker.FULL_HINT]:
		assert_true(PixelFont.text_width(t) <= int(RIGHT - LEFT), "podpowiedź mieści się: %s" % t)
	return true


## Zakładki „Fala N L/L” przy najwyższym limicie epoki, po polsku i angielsku: cel dotyku co najmniej 12×12, bez
## nakładania na wstęgę i na siebie, nad listą, w granicach treści.
func test_tabs_layout() -> bool:
	var limit := 8
	Lang.load_translations()
	for locale: String in ["en", "pl"]:
		Lang.locale = locale
		var last_end := PixelUi.ribbon_rect(ArmyPicker.panel_rect(VIEW, LEFT, RIGHT), Lang.t(ArmyPicker.TITLE), false,
				PixelIcons.BATTLE_SWORD).end.x
		for i in BattleConfig.ATTACK_WAVES:
			var r := ArmyPicker.tab_rect(i, RIGHT, limit)
			assert_true(r.size.x >= 12 and r.size.y >= 12, "zakładka co najmniej 12×12")
			assert_true(r.position.x > last_end, "%s: zakładka za wstęgą i za poprzednią" % locale)
			assert_true(r.end.y + PixelUi.TAB_JOIN <= ArmyPicker.LIST_Y, "nad listą")
			assert_true(PixelFont.text_width(ArmyPicker.tab_label(i, limit, limit)) <= int(r.size.x) - 4, "napis się mieści")
			assert_eq(ArmyPicker.target_at(r.get_center(), VIEW, LEFT, RIGHT, 0, 1, limit), ArmyPicker.Target.TAB + i,
					"dotyk w falę %d" % (i + 1))
			last_end = r.end.x
		assert_true(last_end <= RIGHT, "w granicach treści")
	return true


## Opłać (#1327): wiersz tylko przy nieopłaconych machinach, prośba tylko ze złotem i raz naraz, a po opłacie
## machina od razu wchodzi do fali.
func test_pay_unpaid_machines() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 5)
	var treb := rec.add_squad(U.TREBUCHET, 1)
	var p := _picker(rec, [[a]], [3, 30, 60] as Array[int])
	p.economy = Economy.new(0)
	p.economy.amounts[EconomyConfig.Res.GOLD] = 2
	var asked: Array = []
	var hints: Array[String] = []
	p.pay_requested.connect(func() -> void: asked.append(true))
	p.hint.connect(func(text: String) -> void: hints.append(text))
	assert_eq(p.unpaid_cost(), 0, "opłacone: bez wiersza")
	rec.siege_unpaid = {U.TREBUCHET: 1}
	assert_eq(p.unpaid_cost(), 3, "Trebusz za 3 złota")
	assert_eq(p.toggle(treb), AttackPick.limit_message(AttackPick.Limit.UNPAID), "nieopłacony nie wchodzi")
	p._activate(ArmyPicker.Target.PAY)
	assert_eq(asked.size(), 0, "za mało złota: bez prośby")
	assert_eq(hints, [Lang.t(ArmyPicker.PAY_SHORT_HINT) % 3] as Array[String], "ile potrzeba")
	p.economy.amounts[EconomyConfig.Res.GOLD] = 3
	p._activate(ArmyPicker.Target.PAY)
	p.paying = true
	p._activate(ArmyPicker.Target.PAY)
	assert_eq(asked.size(), 1, "drugie dotknięcie w trakcie nic nie wysyła")
	rec.siege_unpaid = {}
	assert_eq(p.toggle(treb), "", "po opłacie wchodzi do fali")
	p.free()
	return true


## Wiersz machin nad wierszem namiotu, przycisk ≥ 12 px w panelu, a kafelki i strzałki nad oboma.
func test_pay_row_layout() -> bool:
	var inner := ArmyPicker.panel_rect(VIEW, LEFT, RIGHT).grow(-PixelUi.PANEL_BORDER)
	for tent: bool in [false, true]:
		var row := ArmyPicker.unpaid_rect(VIEW, LEFT, RIGHT, tent)
		var pay := ArmyPicker.pay_rect(row, 999)
		assert_true(inner.encloses(row) and row.encloses(pay) and pay.size.y >= 12, "wiersz i przycisk w panelu")
		assert_true(not tent or not row.intersects(ArmyPicker.tent_rect(VIEW, LEFT, RIGHT)), "nad namiotem")
		assert_true(ArmyPicker.BADGE_X + PixelFont.text_width(ArmyPicker.UNPAID_LABEL % 99) + 4 <= pay.position.x - row.position.x,
				"napis obok przycisku")
		var footers := ArmyPicker.footer_count(tent, 999)
		var fit := ArmyPicker.rows_fit(VIEW, footers)
		assert_true(fit >= 2, "zostają co najmniej 2 rzędy oddziałów")
		assert_true(not ArmyPicker.tile_rect(LEFT, RIGHT, fit * ArmyPicker.COLS - 1).intersects(row), "kafelki nad wierszem")
		assert_true(not ArmyPicker.down_rect(VIEW, RIGHT, footers).intersects(row), "strzałka nad wierszem")
		assert_true(not ArmyPicker.down_rect(VIEW, RIGHT, footers).intersects(ArmyPicker.up_rect(RIGHT)), "strzałki osobno")
		assert_eq(ArmyPicker.target_at(pay.get_center(), VIEW, LEFT, RIGHT, 0, 1, 2, tent, 999), ArmyPicker.Target.PAY, "cel dotyku")
		assert_true(ArmyPicker.target_at(pay.get_center(), VIEW, LEFT, RIGHT, 0, 1, 2, tent) != ArmyPicker.Target.PAY,
				"bez nieopłaconych bez celu")
	return true


## Kafelki w 2 kolumnach w panelu, strzałki tylko przy przepełnionej liście, przewijanie o rząd.
func test_scroll_and_touch_targets() -> bool:
	var fit := ArmyPicker.rows_fit(VIEW)
	assert_true(fit >= 4, "co najmniej 4 rzędy (jest %d)" % fit)
	var rec := Recruitment.new()
	for i in fit * ArmyPicker.COLS + 3:
		rec.add_squad(U.AXE_WARRIOR, 1)
	var p := _picker(rec, [], [8, 99, 99] as Array[int])
	assert_eq(p.page_ids().size(), fit * ArmyPicker.COLS, "pełny ekran kafelków")
	assert_eq(ArmyPicker.max_first_row(p.ids.size(), fit), 2, "dwa rzędy do przewinięcia")
	for i in 3:
		p._activate(ArmyPicker.Target.DOWN)
	assert_eq(p.first_row, 2, "w dół do końca")
	assert_eq(p.page_ids(), p.rows_order.slice(2 * ArmyPicker.COLS), "reszta po przewinięciu")
	p._activate(ArmyPicker.Target.UP)
	assert_eq(p.first_row, 1, "w górę o rząd")
	var inner := ArmyPicker.panel_rect(VIEW, LEFT, RIGHT).grow(-PixelUi.PANEL_BORDER)
	var last := ArmyPicker.tile_rect(LEFT, RIGHT, fit * ArmyPicker.COLS - 1, true)
	assert_true(last.size.y >= 12 and inner.encloses(last), "kafelek ≥ 12 px w panelu")
	assert_true(last.encloses(ArmyPicker.box_rect(last)), "kwadrat fali na kafelku")
	for r: Rect2 in [ArmyPicker.up_rect(RIGHT), ArmyPicker.down_rect(VIEW, RIGHT)]:
		assert_true(inner.encloses(r) and not r.intersects(last), "strzałka obok kafelków")
	assert_true(not ArmyPicker.tile_rect(LEFT, RIGHT, 0, true).intersects(ArmyPicker.tile_rect(LEFT, RIGHT, 1, true)),
			"kolumny się nie stykają")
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


## Nazwa każdej jednostki mieści się na najwęższym kafelku przed liczbą i kolejnością, po polsku i angielsku.
func test_tile_names_fit() -> bool:
	var w := ArmyPicker.tile_rect(LEFT, RIGHT, 0, true).size.x
	Lang.load_translations()
	for locale: String in ["en", "pl"]:
		Lang.locale = locale
		for unit in UnitTypes.count():
			var name := ArmyPicker.tile_name(unit, w)
			assert_true(PixelFont.text_width(name) <= ArmyPicker.name_width(w), "%s: „%s” mieści się" % [locale, name])
	assert_eq(ArmyPicker.count_text(5), "×5", "liczba w oddziale")
	return true
