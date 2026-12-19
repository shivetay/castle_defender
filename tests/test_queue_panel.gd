extends TestCase
## Ekran Kolejka (#163): wiersze z kolejki budowy i kolejek szkolenia (kolejność, poziomy, czasy,
## postęp, grupowanie według budynku rekrutacji) i badań (#1243), anulowanie z potwierdzeniem, cele dotyku
## i układ mieszczący się w 320×180.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const T0 := 1_700_000_000_000
const VIEW := Vector2(320, 180)


func _rich_economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1_000_000
	return e


func _grid() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 3)
	return grid


func _place(grid: BuildGrid, kind: int, level: int = 1) -> int:
	return grid.place(grid.spot_near(grid.buildings[grid.manor_id()].position, kind, 30), kind, level)


func test_building_rows_follow_queue() -> bool:
	var grid := _grid()
	var e := _rich_economy()
	var q := BuildQueue.new()
	var hut := _place(grid, K.LUMBER_HUT, 1)
	var spot := grid.spot_near(grid.buildings[grid.manor_id()].position, K.TOWER, 30)
	assert_eq(q.order_build(grid, e, spot.position, K.TOWER, T0), BuildQueue.Result.OK, "zlecenie wieży")
	var tower := q.placed_id
	assert_eq(q.order_upgrade(grid, e, hut, T0), BuildQueue.Result.OK, "ulepszenie chaty")
	var half := T0 + BuildConfig.time_ms(K.TOWER, 1) / 2
	var rows := QueuePanel.building_rows(q, half)
	assert_eq(rows.size(), 2, "dwa zlecenia")
	assert_eq(rows[0]["title"], "Stołp drewniany", "pierwsze w kolejności wykonania")
	assert_eq(rows[0]["level"], "nowy", "nowy budynek")
	assert_eq(int(rows[0]["progress"]), 500, "postęp pierwszego: połowa")
	assert_true(not bool(rows[0]["waiting"]), "pierwsze w budowie")
	assert_eq(rows[0]["time"], Hud.format_time(q.remaining_ms(tower, half)), "czas jak w kolejce")
	assert_eq(rows[1]["level"], "poz. 1→2", "ulepszenie")
	assert_true(bool(rows[1]["waiting"]), "drugie czeka")
	assert_eq(int(rows[1]["progress"]), -1, "czekające bez paska")
	assert_eq(rows[1]["time"], Hud.format_time(q.remaining_ms(hut, half)), "czas czekającego po pierwszym")
	assert_eq(QueuePanel.confirm_question(q, tower), "Anulować Stołp?", "pytanie w okienku")
	assert_eq(QueuePanel.refund_text(q, tower), "Zwrot: %s" % Hud.cost_text(BuildConfig.cost(K.TOWER, 1)),
			"okienko podaje zwrot")
	var inner := int(QueuePanel.CONFIRM_SIZE.x) - 2 * PixelUi.PANEL_BORDER - 4
	# najdroższe zlecenia każdego budynku mieszczą się w okienku anulowania
	for kind in BuildingTypes.NAMES.size():
		for level in range(1, BuildingTypes.MAX_LEVEL + 1):
			var o := BuildQueue.Order.new()
			o.kind = kind
			o.level = level
			o.cost = BuildConfig.cost(kind, level)
			o.building_id = 999
			var probe := BuildQueue.new()
			probe.orders.append(o)
			assert_true(PixelFont.text_width(QueuePanel.confirm_question(probe, 999)) <= inner
					and PixelFont.text_width(QueuePanel.refund_text(probe, 999)) <= inner,
					"%s poz. %d: pytanie i zwrot mieszczą się w okienku" % [BuildingTypes.NAMES[kind], level])
	return true


## Anuluj otwiera okienko; Nie (albo dotknięcie obok) je zamyka, Tak anuluje: zlecenie znika, koszt wraca,
## a kolejne rusza.
func test_cancel_needs_confirmation() -> bool:
	var grid := _grid()
	var e := _rich_economy()
	var q := BuildQueue.new()
	var spot := grid.spot_near(grid.buildings[grid.manor_id()].position, K.TOWER, 30)
	q.order_build(grid, e, spot.position, K.TOWER, T0)
	var tower := q.placed_id
	var hut := _place(grid, K.LUMBER_HUT, 1)
	q.order_upgrade(grid, e, hut, T0)
	var panel := QueuePanel.new()
	panel.queue = q
	panel.recruitment = Recruitment.new()
	panel.research = Research.new()
	panel.grid = grid
	panel.now_ms = T0 + 1000
	panel.open()
	var cancelled: Array[int] = []
	panel.cancel_requested.connect(func(id: int) -> void:
		cancelled.append(id)
		q.cancel(grid, e, id, T0 + 1000))
	panel.activate(QueuePanel.Target.CANCEL + 0)
	assert_eq(cancelled.size(), 0, "pierwsze dotknięcie tylko pyta")
	assert_eq(panel.confirm_id, tower, "okienko czeka na Tak")
	var b := Hud.content_bounds(VIEW, Rect2())
	assert_eq(QueuePanel.target_at(QueuePanel.close_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y, 0, 2, 0, true, true),
			QueuePanel.Target.NO, "przy okienku reszta ekranu to Nie")
	assert_eq(QueuePanel.target_at(QueuePanel.confirm_button_rect(VIEW, true).get_center(), VIEW, b.x, b.y, 0, 2, 0,
			true, true), QueuePanel.Target.YES, "Tak w okienku")
	panel.activate(QueuePanel.Target.NO)
	assert_true(panel.confirm_id == 0 and cancelled.is_empty(), "Nie zamyka okienko bez anulowania")
	panel.confirm_id = tower
	panel.drop_finished_confirm()
	assert_eq(panel.confirm_id, tower, "budowa trwa: okienko zostaje")
	panel.confirm_id = 999
	panel.drop_finished_confirm()
	assert_eq(panel.confirm_id, 0, "skończona budowa zamyka okienko")
	panel.tab = QueuePanel.Tab.BUILDINGS
	e.amounts[0] = 0
	var wood := e.amounts[0]
	panel.activate(QueuePanel.Target.CANCEL + 0)
	panel.activate(QueuePanel.Target.YES)
	assert_eq(cancelled, [tower] as Array[int], "Tak anuluje")
	assert_true(not grid.buildings.has(tower), "plac budowy znika")
	assert_true(e.amounts[0] > wood, "koszt wraca")
	assert_eq(q.orders[0].building_id, hut, "kolejne zlecenie przechodzi do pracy")
	assert_eq(q.orders[0].start_ms, T0 + 1000, "i rusza od razu")
	panel.free()
	return true


func test_unit_rows_grouped_by_building() -> bool:
	var grid := _grid()
	var e := _rich_economy()
	var goods := Goods.new(T0)
	var research := Research.new()
	var r := Recruitment.new()
	var barracks := _place(grid, K.BARRACKS, 1)
	var barracks2 := _place(grid, K.BARRACKS, 1)
	var range_id := _place(grid, K.ARCHERY_RANGE, 1)
	for code: String in ["A39", "A40", "A41", "A44", "G18"]:
		research.done[code] = true
	for res in GoodsConfig.NAMES.size():
		goods.add(res, 100)
	assert_eq(r.start(U.ARCHER, range_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 0, T0), Recruitment.Result.OK,
			"łucznik w Strzelnicy")
	assert_eq(r.start(U.PEASANT, barracks2, Recruitment.NEW_SQUAD, grid, e, goods, research, 0, T0), Recruitment.Result.OK,
			"chłop w drugich Kwaterach")
	assert_eq(r.start(U.PEASANT, barracks, Recruitment.NEW_SQUAD, grid, e, goods, research, 0, T0), Recruitment.Result.OK,
			"chłop w Kwaterach")
	assert_eq(r.start(U.PEASANT, barracks, r.last_squad, grid, e, goods, research, 0, T0), Recruitment.Result.OK,
			"drugi chłop czeka")
	var rows := QueuePanel.unit_rows(r, grid, T0 + 5000)
	var titles: Array[String] = []
	for row in rows:
		titles.append(("# " if bool(row["header"]) else "") + (row["title"] as String))
	var peasant := UnitTypes.SHORT_NAMES[U.PEASANT]
	assert_eq(titles, ["# Kwatery żołdaków", peasant, peasant, "# Kwatery żołdaków 2", peasant, "# Plac łuczniczy", UnitTypes.SHORT_NAMES[U.ARCHER]]
			as Array[String], "grupy w kolejności budynków klas, w grupie po id")
	assert_true(int(rows[1]["progress"]) > 0, "trwające szkolenie z paskiem")
	assert_eq(int(rows[2]["progress"]), -1, "czekające bez paska")
	assert_true(bool(rows[2]["waiting"]), "czeka")
	assert_eq(rows[2]["time"], Hud.format_time(r.remaining_ms(barracks, T0 + 5000)), "czas ostatniego = koniec kolejki budynku")
	assert_true((rows[1]["squad"] as String).begins_with("oddz. "), "oddział docelowy")
	assert_eq(QueuePanel.army_text(r, grid),
			"Armia: 0 ludzi, 0/%d (+%d)" % [Recruitment.army_limit(grid), r.training_men()],
			"armia w ludziach, miejsca względem limitu i ludzie w szkoleniu (#862)")
	return true


func test_empty_tabs_and_layout() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var fit := QueuePanel.rows_fit(VIEW)
	assert_true(fit >= 7, "lista mieści co najmniej 7 wierszy (jest %d)" % fit)
	var box := QueuePanel.panel_rect(VIEW, b.x, b.y)
	var last := QueuePanel.row_rect(b.x, b.y, fit - 1, true)
	assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(last), "ostatni wiersz w panelu")
	assert_true(box.end.y < Hud.row_y(VIEW), "panel nad rzędem przycisków")
	var cancel := QueuePanel.cancel_rect(last)
	assert_true(cancel.size.y >= 12 and cancel.size.x >= 12 and last.encloses(cancel), "Anuluj ≥ 12×12 w wierszu")
	for r: Rect2 in [QueuePanel.up_rect(b.y), QueuePanel.down_rect(VIEW, b.y)]:
		assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(r) and not r.intersects(last), "strzałka w panelu obok wierszy")
	assert_true(QueuePanel.row_rect(b.x, b.y, 0).size.x > last.size.x, "bez przewijania wiersz na całą szerokość")
	var action := QueuePanel.action_rect(VIEW, b.x, b.y)
	assert_true(box.encloses(action), "Buduj w panelu")
	for label: String in QueuePanel.ACTION_LABELS:
		assert_true(PixelFont.text_width(label) <= QueuePanel.ACTION_SIZE.x - 4, "„%s” mieści się" % label)
	for text: String in QueuePanel.EMPTY_TEXTS:
		assert_true(PixelFont.text_width(text) <= box.size.x - 8, "„%s” mieści się" % text)
	assert_true(PixelFont.text_width(Hud.queue_label(12)) <= Hud.BUTTON_SIZE.x - 2, "przycisk HUD z licznikiem")
	var tabs := QueuePanel.tab_rects(b.x, b.y)
	assert_true(tabs[-1].end.x <= b.y, "zakładki w granicy treści")
	var badge_w := PixelFont.text_width(PixelUi.badge_text(24)) + 2
	assert_true(PixelFont.text_width("Jednostki") + 2 * (badge_w + 5) <= tabs[1].size.x, "zakładka z plakietką mieści się")
	for kind in BuildingTypes.NAMES.size():
		assert_true(PixelFont.text_width(QueuePanel.row_title(kind)) <= QueuePanel.TITLE_W,
				"%s mieści się przed kolumną poziomu" % BuildingTypes.NAMES[kind])
	for unit in UnitTypes.count():
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[unit]) <= QueuePanel.TITLE_W, "jednostka mieści się")
	assert_eq(QueuePanel.row_title(K.CROSSBOW_WORKSHOP), "Kusze", "za długa nazwa: skrót")
	assert_true(3 + QueuePanel.SECOND_X + PixelFont.text_width("poz. II.5→III.1") + 4
			+ PixelFont.text_width(PixelFont.TIME_MARK + "1:30:00") + 4 + QueuePanel.CANCEL_SIZE.x + 1 <= last.size.x,
			"poziom, czas i Anuluj w jednym wierszu (także przewijanym)")
	for t: String in [QueuePanel.YES_LABEL, QueuePanel.NO_LABEL]:
		assert_true(PixelFont.text_width(t) <= QueuePanel.CONFIRM_BUTTON.x - 4, "„%s” w okienku" % t)
	var c := QueuePanel.confirm_rect(VIEW)
	for yes: bool in [true, false]:
		assert_true(c.grow(-PixelUi.PANEL_BORDER).encloses(QueuePanel.confirm_button_rect(VIEW, yes)), "Tak/Nie w okienku")
	assert_true(not QueuePanel.confirm_button_rect(VIEW, true).intersects(QueuePanel.confirm_button_rect(VIEW, false)),
			"Tak obok Nie")
	# cele dotyku
	var q := BuildQueue.new()
	assert_eq(QueuePanel.target_at(action.get_center(), VIEW, b.x, b.y, 0, 0, 0), QueuePanel.Target.ACTION,
			"pusta zakładka: Buduj")
	assert_eq(QueuePanel.target_at(action.get_center(), VIEW, b.x, b.y, 0, 3, 0), QueuePanel.Target.NONE,
			"z wierszami przycisku akcji nie ma")
	var r1 := QueuePanel.row_rect(b.x, b.y, 1)
	assert_eq(QueuePanel.target_at(r1.position + Vector2(5, 5), VIEW, b.x, b.y, 0, 3, 0), QueuePanel.Target.ROW + 1, "wiersz")
	assert_eq(QueuePanel.target_at(QueuePanel.cancel_rect(r1).get_center(), VIEW, b.x, b.y, 0, 3, 0),
			QueuePanel.Target.CANCEL + 1, "Anuluj w wierszu")
	assert_eq(QueuePanel.target_at(QueuePanel.cancel_rect(r1).get_center(), VIEW, b.x, b.y, 1, 3, 0),
			QueuePanel.Target.ROW + 1, "na zakładce Jednostki bez Anuluj")
	assert_eq(QueuePanel.target_at(QueuePanel.row_rect(b.x, b.y, 5).get_center(), VIEW, b.x, b.y, 0, 3, 0),
			QueuePanel.Target.NONE, "pod listą pusto (zamyka ekran)")
	assert_eq(QueuePanel.target_at(QueuePanel.down_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y, 1, fit + 2, 0),
			QueuePanel.Target.DOWN, "strzałka w dół przy przepełnionej liście")
	assert_eq(QueuePanel.target_at(QueuePanel.up_rect(b.y).get_center(), VIEW, b.x, b.y, 1, fit, 0),
			QueuePanel.Target.ROW, "bez przepełnienia bez strzałek: wiersz na całą szerokość")
	assert_eq(QueuePanel.max_first(fit + 2, fit), 2, "przewijanie do ostatniego wiersza")
	assert_eq(QueuePanel.max_first(3, fit), 0, "krótka lista bez przewijania")
	var rs := QueuePanel.row_rect(b.x, b.y, 1, true)
	assert_eq(QueuePanel.target_at(rs.get_center(), VIEW, b.x, b.y, 1, fit + 2, 2), QueuePanel.Target.ROW + 3,
			"wiersz po przewinięciu")
	# pusta zakładka i przyciski HUD
	assert_eq(Hud.queue_label(0), "Kolejka", "bez zleceń sama nazwa")
	assert_eq(Hud.queue_label(3), "Kolejka 3", "z licznikiem")
	assert_eq(Hud.queue_text_rect(b.y, "", "", "Epoka I · 550 r."), Rect2(), "bez budowy górny pasek nie otwiera Kolejki")
	var top := Hud.queue_text_rect(b.y, "0:42", "", "Epoka I · 550 r.")
	assert_true(top.has_point(Vector2(b.y - 5, 5)) and top.size.y >= 12, "czas budowy na górnym pasku to cel dotyku")
	assert_true(Hud.column_rect(b.y, Hud.column_targets(false).size() - 1, true).end.y < VIEW.y - Hud.BAR_H,
			"7 przycisków kolumny nad paskiem komunikatu")
	return true


func test_tabs_open_and_switch() -> bool:
	var grid := _grid()
	var panel := QueuePanel.new()
	panel.queue = BuildQueue.new()
	panel.recruitment = Recruitment.new()
	panel.research = Research.new()
	panel.grid = grid
	panel.recruitment.orders.append(Recruitment.Order.new())
	panel.open()
	assert_eq(panel.tab, QueuePanel.Tab.UNITS, "tylko szkolenie: otwiera Jednostki")
	var spot := grid.spot_near(grid.buildings[grid.manor_id()].position, K.TOWER, 30)
	panel.queue.order_build(grid, _rich_economy(), spot.position, K.TOWER, T0)
	panel.open()
	assert_eq(panel.tab, QueuePanel.Tab.BUILDINGS, "z budową: Budynki")
	var events: Array[String] = []
	panel.closed.connect(func() -> void: events.append("zamknij"))
	panel.focus_requested.connect(func(id: int) -> void: events.append("budynek %d" % id))
	panel.army_requested.connect(func() -> void: events.append("wojsko"))
	panel.activate(QueuePanel.Target.ROW + 0)
	assert_eq(events, ["zamknij", "budynek %d" % panel.queue.placed_id] as Array[String], "wiersz: mapa i budynek")
	panel.open()
	panel.activate(QueuePanel.Target.NONE)
	assert_true(not panel.visible, "dotknięcie pustego miejsca zamyka")
	panel.open()
	panel.tab = QueuePanel.Tab.UNITS
	panel.recruitment.orders.clear()
	panel.activate(QueuePanel.Target.ACTION)
	assert_eq(events[-1], "wojsko", "pusta zakładka Jednostki: Wojsko")
	panel.tab = QueuePanel.Tab.BUILDINGS
	var fit := QueuePanel.rows_fit(VIEW)
	for i in fit + 1:
		var o := BuildQueue.Order.new()
		o.building_id = 500 + i
		panel.queue.orders.append(o)
	panel.first = 0
	panel.activate(QueuePanel.Target.DOWN)
	panel.activate(QueuePanel.Target.DOWN)
	panel.activate(QueuePanel.Target.DOWN)
	assert_eq(panel.first, QueuePanel.max_first(panel.queue.orders.size(), fit), "w dół do końca listy")
	panel.activate(QueuePanel.Target.UP)
	panel.activate(QueuePanel.Target.UP)
	panel.activate(QueuePanel.Target.UP)
	assert_eq(panel.first, 0, "w górę do początku")
	panel.free()
	return true


## Badania w epoce II: `codes` po kolei, pierwsze trwa od T0, reszta czeka.
func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	r.extra_slots = ResearchConfig.MAX_EXTRA_SLOTS
	for code in codes:
		assert_eq(r.start(code, 1, _rich_economy(), T0), Research.Result.OK, "zlecenie badania %s" % code)
	return r


func test_research_rows_follow_queue() -> bool:
	assert_true(QueuePanel.research_rows(Research.new(), T0).is_empty(), "bez badań pusto")
	assert_eq(Research.new().planned_count(), 0, "bez badań licznik 0")
	assert_eq(Research.new().progress_permille(T0), -1, "bez badań bez postępu")
	var r := _research(["G1", "A1"] as Array[String])
	assert_eq(r.planned_count(), 2, "trwające i czekające razem")
	var half := r.duration_ms / 2
	var rows := QueuePanel.research_rows(r, T0 + half)
	assert_eq(rows.size(), 2, "wiersz na badanie")
	assert_eq(rows[0]["title"], ResearchPanel.title_of(r, "G1", true), "kod i nazwa")
	assert_eq(rows[0]["progress"], 500, "połowa trwającego")
	assert_eq(rows[0]["waiting"], false, "pierwsze trwa")
	assert_eq(rows[0]["time"], Hud.format_time(half), "czas trwającego")
	assert_eq(rows[1]["code"], "A1", "drugie czeka")
	assert_eq(rows[1]["waiting"], true, "klepsydra przy czekającym")
	assert_eq(rows[1]["progress"], -1, "czekające bez paska")
	assert_eq(rows[1]["time"], Hud.format_time(half + r.time_of("A1")), "czas do końca razem z trwającym")
	assert_eq(r.progress_permille(T0 + r.duration_ms * 2), 1000, "postęp najwyżej 1000")
	var most := ResearchConfig.RESEARCHERS + ResearchConfig.FREE_WAITING + ResearchConfig.MAX_EXTRA_SLOTS
	assert_true(most <= QueuePanel.rows_fit(VIEW), "pełna kolejka badań bez przewijania")
	return true


func test_research_tab_opens_research() -> bool:
	var panel := QueuePanel.new()
	panel.queue = BuildQueue.new()
	panel.recruitment = Recruitment.new()
	panel.research = _research(["G1", "A1"] as Array[String])
	panel.grid = _grid()
	panel.now_ms = T0
	var events: Array[String] = []
	panel.closed.connect(func() -> void: events.append("zamknij"))
	panel.research_requested.connect(func(code: String) -> void: events.append("badania:" + code))
	panel.open()
	assert_eq(panel.tab, QueuePanel.Tab.RESEARCH, "tylko badania: otwiera Badania")
	panel.activate(QueuePanel.Target.ROW + 1)
	assert_eq(events, ["zamknij", "badania:A1"] as Array[String], "wiersz: ekran Badania na technologii")
	panel.research = Research.new()
	panel.open()
	assert_eq(panel.tab, QueuePanel.Tab.BUILDINGS, "bez zleceń: Budynki")
	panel.activate(QueuePanel.Target.TAB + QueuePanel.Tab.RESEARCH)
	panel.activate(QueuePanel.Target.ACTION)
	assert_eq(events[-1], "badania:", "pusta zakładka: przycisk Badania")
	panel.free()
	return true
