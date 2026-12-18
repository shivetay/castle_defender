extends TestCase
## Statystyki Dworu (#564): przycisk na karcie Dworu, produkcja surowców i towarów, braki wejść, morale załogi,
## przyrost siły po kolejce, wiersze zakładek, dymek z budynkami źródłowymi (#1094), determinizm i układ panelu
## na 320×180.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const VIEW := Vector2(320, 180)
const T0 := 1_000_000


func _castle() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 1)
	grid.place(grid.keep_spot(64), K.KEEP, 1)
	return grid


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _put(grid: BuildGrid, kind: int, level: int = 1) -> int:
	var id := grid.place_kind(_free_cell(grid, kind), kind, level)
	assert_true(id > 0, "postawiono %s" % BuildingTypes.NAMES[kind])
	return id


func _recipe(producer: String, out_good: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		if GoodsConfig.RECIPES[i][0] == producer and (GoodsConfig.RECIPES[i][5] as Dictionary).has(out_good):
			return i
	return -1


func _train(r: Recruitment, unit: int, squad_id: int = 0) -> void:
	var o := Recruitment.Order.new()
	o.unit = unit
	o.squad_id = squad_id
	r.orders.append(o)


func test_manor_card_has_narrow_stats_button() -> bool:
	var buttons := Hud.card_buttons(false, false, false, true)
	assert_eq(buttons, [Hud.CardButton.UPGRADE, Hud.CardButton.DEMOLISH, Hud.CardButton.GENERALS, Hud.CardButton.STATS,
		Hud.CardButton.CLOSE] as Array[int], "Dwór: Statystyki przed Zamknij")
	assert_true(not Hud.card_buttons().has(Hud.CardButton.STATS), "inne karty bez Statystyk")
	assert_eq(Hud.card_buttons(false, false, true, true), [Hud.CardButton.CLOSE] as Array[int],
		"karta bez akcji ma pierwszeństwo")
	var b := Hud.content_bounds(VIEW, Rect2(Vector2.ZERO, VIEW))
	var rects := Hud.card_rects(VIEW, false, false, false, true)
	assert_eq(rects[3].size, Hud.CARD_BUTTON_SIZE, "węższy przycisk z ikoną")
	assert_true(rects[3].size.x >= 12 and rects[3].size.y >= 12, "cel co najmniej 12×12")
	assert_true(rects[0].position.x >= b.x and rects[-1].end.x <= b.y, "przyciski w granicach treści")
	for i in range(1, rects.size()):
		assert_eq(rects[i].position.x, rects[i - 1].end.x + Hud.BUTTON_GAP, "odstęp między przyciskami")
	var at := PixelUi.icon_pos(rects[3], PixelIcons.HUD_MENU_SIZE)
	assert_true(rects[3].grow(-2).encloses(Rect2(at, Vector2.ONE * PixelIcons.HUD_MENU_SIZE)), "ikona w ramce")
	assert_eq(Hud.target_at(rects[3].get_center(), VIEW, b.x, b.y, false, true, false, false, false, false,
		false, false, false, true), Hud.Target.CARD + Hud.CardButton.STATS, "dotknięcie Statystyk")
	assert_eq(Hud.target_rect(Hud.Target.CARD + Hud.CardButton.STATS, VIEW, b.x, b.y, false, true, false, false,
		false, false, false, false, false, true), rects[3], "prostokąt do podpowiedzi")
	assert_eq(Hud.card_label(Hud.CardButton.STATS), "Statystyki", "nazwa w dymku")
	return true


func test_goods_rates_are_output_minus_chain_use() -> bool:
	var grid := _castle()
	_put(grid, K.HUNTER)
	_put(grid, K.TANNERY)
	var hunt := GoodsConfig.cycles_per_hour(_recipe("hunter", G.RAW_HIDE), 1)
	var tan := GoodsConfig.cycles_per_hour(_recipe("tannery", G.LEATHER), 1)
	var rates := StatsPanel.goods_rates(grid)
	assert_eq(rates[G.RAW_HIDE], 2 * hunt - 2 * tan, "skóry: myśliwy minus garbarnia")
	assert_eq(rates[G.LEATHER], tan, "skóra wyprawiona z garbarni")
	assert_eq(rates[G.SWORD], 0, "bez Kuźni bez mieczy")
	return true


func test_resource_rates_add_workshops_and_upkeep() -> bool:
	var grid := _castle()
	var e := Economy.new(T0)
	var base := Economy.net_rates(grid, null, 5)
	_put(grid, K.HUNTER)
	var hunt := GoodsConfig.cycles_per_hour(_recipe("hunter", G.RAW_HIDE), 1)
	var rates := StatsPanel.resource_rates(grid, null, e, 5, T0)
	var with_hut := Economy.net_rates(grid, null, 5)
	assert_eq(rates[R.FOOD], with_hut[R.FOOD] + 2 * hunt, "myśliwy dokłada żywność")
	assert_eq(rates[R.WOOD], base[R.WOOD], "drewno bez zmian")
	e.set_boosts([PackedInt64Array([R.WOOD, T0 - 10, T0 + 10])])
	var boosted := StatsPanel.resource_rates(grid, null, e, 5, T0)
	assert_eq(boosted[R.WOOD], rates[R.WOOD] + Economy.rates(grid, null)[R.WOOD], "okno ×2 drewna")
	return true


func test_missing_input_marks_stalled_goods() -> bool:
	var grid := _castle()
	var e := Economy.new(T0)
	var goods := Goods.new(T0)
	_put(grid, K.TANNERY)
	var rates := StatsPanel.resource_rates(grid, null, e, 0, T0)
	var missing := StatsPanel.missing_inputs(grid, e, goods, rates)
	assert_eq(missing.get(G.LEATHER, ""), GoodsConfig.NAMES[G.RAW_HIDE], "garbarnia bez skór stoi")
	goods.add(G.RAW_HIDE, 10)
	assert_true(not StatsPanel.missing_inputs(grid, e, goods, rates).has(G.LEATHER), "zapas skór starcza")
	goods.amounts[G.RAW_HIDE] = 0
	_put(grid, K.HUNTER)
	assert_true(not StatsPanel.missing_inputs(grid, e, goods, rates).has(G.LEATHER), "myśliwy dorabia skóry")
	var strings := _castle_with(K.BOWSTRING)
	var none := StatsPanel.missing_inputs(strings, e, Goods.new(T0), rates)
	assert_eq(none.get(G.BOWSTRING, ""), GoodsConfig.NAMES[G.SINEW], "cięciwiarz bez ścięgien i lnu stoi")
	var sinew := Goods.new(T0)
	sinew.add(G.SINEW, 10)
	assert_true(not StatsPanel.missing_inputs(strings, e, sinew, rates).has(G.BOWSTRING),
		"cięciwa ze ścięgien: brak lnu nie zatrzymuje towaru")
	var rows := StatsPanel.armory_rows(_castle_with(K.TANNERY), null, e, Goods.new(T0), Recruitment.new(), T0)
	assert_eq(rows.size(), 2, "zużywane skóry i wyprawiona skóra")
	assert_eq(rows[0][2], GoodsConfig.NAMES[G.RAW_HIDE], "skóry z ujemnym tempem")
	assert_eq(rows[1][2], GoodsConfig.NAMES[G.LEATHER], "potem wyprawiona skóra")
	assert_true((rows[1][5] as String).ends_with(StatsPanel.MISSING_PREFIX + " " + GoodsConfig.NAMES[G.RAW_HIDE]),
		"dopisek o braku")
	assert_eq(rows[1][6], Palette.ACCENT, "brak na czerwono")
	assert_true(StatsPanel.armory_rows(_castle(), null, e, Goods.new(T0), Recruitment.new(), T0).is_empty(),
		"pusta zbrojownia bez wierszy")
	return true


## Pełny towar: zapas/pojemność i „pełny” jak w Gospodarce, także gdy wejścia brakuje; sztukę niżej bez dopisku.
func test_full_good_is_marked() -> bool:
	var G := GoodsConfig.Good
	var grid := _castle_with(BuildingTypes.Kind.TANNERY)
	var e := Economy.new(T0)
	var goods := Goods.new(T0)
	var cap := GoodsConfig.capacity(G.LEATHER)
	goods.add(G.LEATHER, cap)
	var line: Array = StatsPanel.armory_rows(grid, null, e, goods, Recruitment.new(), T0)[1]
	assert_eq(line[4], "%d/%d" % [cap, cap], "zapas i pojemność")
	assert_true((line[5] as String).ends_with(" " + StatsPanel.FULL_NOTE), "dopisek: pełny")
	assert_true(not (line[5] as String).contains(StatsPanel.MISSING_PREFIX), "pełny towar bez dopisku o braku")
	assert_true(line[6] != Palette.ACCENT, "pełny to nie brak")
	goods.amounts[G.LEATHER] = cap - 1
	line = StatsPanel.armory_rows(grid, null, e, goods, Recruitment.new(), T0)[1]
	assert_eq(line[4], str(cap - 1), "niepełny: sam zapas")
	assert_true(not (line[5] as String).contains(StatsPanel.FULL_NOTE), "niepełny bez dopisku")
	return true


func _castle_with(kind: int) -> BuildGrid:
	var grid := _castle()
	_put(grid, kind)
	return grid


func test_morale_parts_follow_battle() -> bool:
	var grid := _castle()
	var research := Research.new()
	var plan := DefensePlan.new()
	var gens := Generals.new()
	var parts := StatsPanel.morale_parts(grid, research, plan, gens)
	assert_eq(StatsPanel.morale(parts), BattleConfig.MORALE_START, "sam start")
	assert_eq(StatsPanel.morale(parts), BattleConfig.MORALE_START + BattleConfig.defender_morale_bonus(research, grid)
		+ RulerPerks.beloved_morale(grid.ruler_perk), "jak w bitwie")
	_put(grid, K.CHAPEL, 3)
	research.done["U1"] = true
	research.done["U3"] = true
	grid.ruler_perk = RulerPerks.Perk.BELOVED
	var g := Generals.General.new()
	g.kind = Generals.Kind.CHIEF
	gens.roster.append(g)
	plan.commander = Generals.Kind.CHIEF
	parts = StatsPanel.morale_parts(grid, research, plan, gens)
	assert_eq(parts.size(), 6, "start, kaplica, U1, U3, władca, komendant")
	var expected := BattleConfig.MORALE_START + BattleConfig.defender_morale_bonus(research, grid) \
		+ RulerPerks.beloved_morale(grid.ruler_perk) + Generals.CHIEF_MORALE
	assert_eq(StatsPanel.morale(parts), mini(expected, BattleConfig.MORALE_MAX), "suma źródeł z limitem")
	var seer := Generals.General.new()
	seer.kind = Generals.Kind.SEER
	seer.level = Generals.PERK_LEVEL
	seer.perk = Generals.Perk.SONG
	gens.roster.append(seer)
	plan.commander = Generals.Kind.SEER
	parts = StatsPanel.morale_parts(grid, research, plan, gens)
	assert_eq(int((parts[-1] as Array)[1]), Generals.SEER_MORALE + Generals.SONG_MORALE, "Wieszcz z Pieśnią")
	assert_eq(StatsPanel.morale([["Start", 70], ["x", 50]]), BattleConfig.MORALE_MAX, "najwyżej 100")
	return true


func test_growth_after_queue() -> bool:
	var grid := _castle()
	var r := Recruitment.new()
	var plan := DefensePlan.new()
	var queue := BuildQueue.new()
	assert_eq(StatsPanel.army_growth(r), 0, "pusta kolejka")
	_train(r, U.AXE_WARRIOR)
	_train(r, U.TRACKER)
	assert_eq(StatsPanel.army_growth(r), Strength.unit_power(U.AXE_WARRIOR), "Tropiciel nie walczy")
	var squad := r.add_squad(U.SHIELDBEARER, 0)
	plan.set_task(squad, DefensePlan.Task.GARRISON)
	_train(r, U.SHIELDBEARER, squad)
	var crew := Strength.defense_power(U.AXE_WARRIOR) \
		+ Strength.defense_power(U.SHIELDBEARER, BattleConfig.GARRISON_HP_PERCENT)
	assert_eq(StatsPanel.defense_growth(r, plan, grid, queue), crew, "szkoleni w garnizonie z premią")
	var tower := _put(grid, K.TOWER, 1)
	var o := BuildQueue.Order.new()
	o.building_id = tower
	o.kind = K.TOWER
	o.level = 2
	queue.orders.append(o)
	var gain := Strength.fort_power(K.TOWER, 2) - Strength.fort_power(K.TOWER, 1)
	assert_eq(StatsPanel.defense_growth(r, plan, grid, queue), crew + gain, "wieża po ulepszeniu")
	var hut := BuildQueue.Order.new()
	hut.building_id = _put(grid, K.LUMBER_HUT)
	hut.kind = K.LUMBER_HUT
	hut.level = 2
	queue.orders.append(hut)
	assert_eq(StatsPanel.defense_growth(r, plan, grid, queue), crew + gain, "chata to nie umocnienie")
	return true


func test_economy_rows_show_capacity_and_full() -> bool:
	var grid := _castle()
	var e := Economy.new(T0)
	var caps := Economy.capacities_for(grid)
	e.amounts[R.WOOD] = caps[R.WOOD]
	var rows := StatsPanel.economy_rows(grid, null, e, Recruitment.new(), T0)
	assert_eq(rows.size(), EconomyConfig.NAMES.size(), "wiersz na surowiec")
	assert_eq(rows[R.WOOD][4], "%d/%d" % [caps[R.WOOD], caps[R.WOOD]], "zapas z pojemnością")
	assert_true((rows[R.WOOD][5] as String).ends_with(StatsPanel.FULL_NOTE), "pełny magazyn")
	assert_eq(rows[R.GOLD][4], str(e.amounts[R.GOLD]), "złoto bez limitu")
	assert_eq(StatsPanel.rate_text(-3), "-3/h", "ujemna produkcja")
	assert_eq(StatsPanel.rate_color(-3), Palette.ACCENT, "na czerwono")
	return true


## Gotowy Poborca podatkowy (#372) pokazuje przy złocie stawkę skrzyni na dobę, plac budowy jeszcze nie.
func test_economy_rows_show_tax_per_day() -> bool:
	var grid := _castle()
	var e := Economy.new(T0)
	assert_true(not (StatsPanel.economy_rows(grid, null, e, Recruitment.new(), T0)[R.GOLD][5] as String).contains("24 h"),
			"bez Poborcy")
	var cell := Vector2i(-1, -1)
	for y in grid.terrain.size:
		for x in grid.terrain.size:
			if cell.x < 0 and grid.placement_for(Vector2i(x, y), BuildingTypes.Kind.TAX_COLLECTOR) != Rect2i():
				cell = Vector2i(x, y)
	var id := grid.place_kind(cell, BuildingTypes.Kind.TAX_COLLECTOR, 0)
	assert_true(not (StatsPanel.economy_rows(grid, null, e, Recruitment.new(), T0)[R.GOLD][5] as String).contains("24 h"),
			"plac budowy")
	grid.levels[id] = 1
	var gold: Array = StatsPanel.economy_rows(grid, null, e, Recruitment.new(), T0)[R.GOLD]
	assert_true((gold[5] as String).ends_with(StatsPanel.TAX_NOTE % TaxCollector.rate(grid.age())), "stawka na dobę")
	assert_eq(gold[6], Palette.VALID, "na zielono")
	return true


func test_army_rows_and_determinism() -> bool:
	var grid := _castle()
	var r := Recruitment.new()
	r.add_squad(U.AXE_WARRIOR, 4)
	_train(r, U.AXE_WARRIOR)
	var plan := DefensePlan.new()
	var rows := StatsPanel.army_rows(grid, null, r, plan, Generals.new(), BuildQueue.new())
	var labels: Array[String] = []
	for row: Array in rows:
		labels.append(row[2] as String)
	for want: String in ["Armia", "Żołnierze", "Utrzymanie", "Siła armii", "Siła obrony", "Start",
			UnitTypes.unit_name(U.AXE_WARRIOR)]:
		assert_true(labels.has(want), "wiersz %s" % want)
	var axe := rows[labels.find(UnitTypes.unit_name(U.AXE_WARRIOR))] as Array
	assert_eq(axe[4], "60", "wyszkoleni w ludziach (#862)")
	assert_eq(axe[5], StatsPanel.TRAINING_NOTE % 15, "w szkoleniu w ludziach")
	var strength := rows[labels.find("Siła armii")] as Array
	assert_eq(strength[4], str(Strength.army(r)), "siła teraz")
	assert_eq(strength[5], StatsPanel.QUEUE_NOTE % Strength.unit_power(U.AXE_WARRIOR), "przyrost po kolejce")
	var e := Economy.new(T0)
	var a := StatsPanel.build(grid, null, e, Goods.new(T0), r, plan, Generals.new(), BuildQueue.new(), T0)
	var b := StatsPanel.build(grid, null, e, Goods.new(T0), r, plan, Generals.new(), BuildQueue.new(), T0)
	assert_eq(a, b, "te same dane, te same wiersze")
	assert_eq(a.size(), StatsPanel.TAB_LABELS.size(), "cztery zakładki")
	return true


func test_layout_fits_screen() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2(Vector2.ZERO, VIEW))
	var box := StatsPanel.panel_rect(VIEW, b.x, b.y)
	var inner := box.grow(-PixelUi.PANEL_BORDER)
	var ribbon := StatsPanel.ribbon_rect(VIEW, b.x, b.y)
	var prev := Rect2()
	for k in StatsPanel.TAB_LABELS.size():
		var t := StatsPanel.tab_rect(k, b.y)
		assert_true(t.size.y >= 12, "zakładka co najmniej 12 px")
		assert_true(t.position.x >= box.position.x and t.end.x <= box.end.x, "zakładka nad panelem")
		assert_true(not t.intersects(ribbon), "zakładka nie zachodzi na wstęgę")
		assert_true(not t.intersects(prev), "zakładki obok siebie")
		assert_eq(StatsPanel.target_at(t.get_center(), VIEW, b.x, b.y), k, "dotknięcie zakładki")
		prev = t
	var shown := StatsPanel.visible_rows(VIEW)
	assert_true(shown >= 10, "co najmniej 10 wierszy na ekranie")
	assert_true(StatsPanel.row_rect(shown - 1, b.x, b.y).end.y <= inner.end.y - 1, "powietrze nad dolną ramką")
	for i in shown:
		var r := StatsPanel.row_rect(i, b.x, b.y)
		assert_true(inner.encloses(r), "wiersz %d w panelu" % i)
		assert_true(r.end.x < StatsPanel.up_rect(b.y).position.x, "wiersz przed strzałkami")
	assert_true(StatsPanel.row_rect(0, b.x, b.y).size.x >= StatsPanel.NOTE_X + 60, "miejsce na dopisek")
	for r: Rect2 in [StatsPanel.up_rect(b.y), StatsPanel.down_rect(VIEW, b.y), StatsPanel.close_rect(VIEW, b.y)]:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel co najmniej 12×12")
	assert_eq(StatsPanel.target_at(StatsPanel.close_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y),
		StatsPanel.Target.CLOSE, "Wróć")
	assert_eq(StatsPanel.drag_scroll(0, 0.0, -StatsPanel.ROW_H * 2.0, 20, shown)[0], 2, "przeciągnięcie w górę")
	assert_eq(StatsPanel.drag_scroll(0, 0.0, StatsPanel.ROW_H * 2.0, 20, shown)[0], 0, "nie przed początek")
	# długie napisy mieszczą się w kolumnach
	var w := int(StatsPanel.row_rect(0, b.x, b.y).size.x)
	for g in GoodsConfig.count():
		var row := StatsPanel.row(StatsPanel.Icon.GOOD, g, GoodsConfig.NAMES[g], "1000",
			"+120/h brak: %s" % GoodsConfig.NAMES[g])
		assert_true(StatsPanel.LABEL_X + PixelFont.text_width(StatsPanel.label_text(row))
			<= StatsPanel.VALUE_RIGHT - PixelFont.text_width("1000") - 2, "napis %s przed wartością" % GoodsConfig.NAMES[g])
		assert_true(StatsPanel.NOTE_X + PixelFont.text_width(StatsPanel.note_text(row, w)) <= w, "dopisek w wierszu")
	return true


func test_source_buildings_of_resources_and_goods() -> bool:
	var I := StatsPanel.Icon
	assert_eq(StatsPanel.source_kinds(I.RES, R.WOOD), [K.LUMBER_HUT] as Array[int], "drewno z Chaty drwala")
	assert_eq(StatsPanel.source_kinds(I.RES, R.STONE), [K.QUARRY] as Array[int], "kamień z Kamieniołomu")
	var food := StatsPanel.source_kinds(I.RES, R.FOOD)
	for kind: int in [K.FISHER, K.FARM, K.HUNTER]:
		assert_true(food.has(kind), "żywność z %s" % BuildingTypes.NAMES[kind])
	assert_eq(StatsPanel.source_kinds(I.RES, R.GOLD), [K.TAX_COLLECTOR, K.GOLD_MINE] as Array[int],
		"złoto z Poborcy i Kopalni")
	assert_eq(StatsPanel.source_kinds(I.GOOD, G.LEATHER), [K.TANNERY] as Array[int], "skóra z Garbarni")
	assert_eq(StatsPanel.source_kinds(I.GOOD, G.RAW_HIDE), [K.HUNTER] as Array[int], "skóra surowa od łowczego")
	for g in GoodsConfig.count():
		assert_true(not StatsPanel.source_kinds(I.GOOD, g).is_empty(), "każdy towar ma wytwórcę: %s" % GoodsConfig.NAMES[g])
	assert_true(StatsPanel.source_kinds(I.UNIT, 0).is_empty(), "jednostka bez źródła")
	assert_eq(StatsPanel.source_text(null, I.RES, R.GOLD), "%s, %s" % [BuildingTypes.name_of(K.TAX_COLLECTOR),
		BuildingTypes.name_of(K.GOLD_MINE)], "nazwy po przecinku")
	return true


func test_resource_and_good_rows_show_source_tip() -> bool:
	var grid := _castle()
	_put(grid, K.HUNTER)
	var tabs := StatsPanel.build(grid, null, Economy.new(T0), Goods.new(T0), Recruitment.new(), DefensePlan.new(),
		Generals.new(), BuildQueue.new(), T0)
	for item: Array in tabs[StatsPanel.Tab.ECONOMY] as Array:
		assert_eq(item[10], StatsPanel.source_text(grid, StatsPanel.Icon.RES, int(item[1])), "dymek surowca")
	var armory: Array = tabs[StatsPanel.Tab.ARMORY]
	assert_true(not armory.is_empty(), "łowczy daje towary")
	for item: Array in armory:
		assert_eq(item[10], BuildingTypes.name_of(K.HUNTER, null, 1), "dymek towaru łowczego")
	for item: Array in tabs[StatsPanel.Tab.ARMY] as Array:
		assert_eq(item[10], "", "Wojsko bez dymków")
	# dotknięcie wiersza z dymkiem, dymek w panelu i nad wierszem przy dole listy
	var b := Hud.content_bounds(VIEW, Rect2(Vector2.ZERO, VIEW))
	var list: Array = tabs[StatsPanel.Tab.ECONOMY]
	var first := StatsPanel.row_rect(0, b.x, b.y)
	assert_eq(StatsPanel.target_at(first.get_center(), VIEW, b.x, b.y, StatsPanel.Tab.ECONOMY, list, 0),
		StatsPanel.TIP_TARGET, "wiersz pierwszego surowca")
	assert_eq(StatsPanel.target_at(first.get_center(), VIEW, b.x, b.y, StatsPanel.Tab.ECONOMY, list, 1),
		StatsPanel.TIP_TARGET + 1, "z przewinięciem")
	var bottom := StatsPanel.list_bottom(VIEW)
	var tip := StatsPanel.tip_rect(first, str(list[2][10]), bottom)
	assert_true(tip.position.y >= first.end.y and tip.end.y <= bottom, "dymek pod wierszem")
	assert_true(tip.position.x >= first.position.x and tip.end.x <= first.end.x, "dymek w szerokości wiersza")
	var last := StatsPanel.row_rect(StatsPanel.visible_rows(VIEW) - 1, b.x, b.y)
	var up := StatsPanel.tip_rect(last, "x".repeat(200), bottom)
	assert_true(up.end.y <= last.position.y, "przy dole listy nad wierszem")
	assert_true(up.position.x >= last.position.x and up.end.x <= last.end.x, "długi dymek przycięty do wiersza")
	return true


## Odświeżenie, które skraca listę (towar znika ze Zbrojowni), chowa dymek: przytrzymany wiersz mógł się przesunąć.
func test_tip_hides_when_rows_change() -> bool:
	var p := StatsPanel.new()
	var one := StatsPanel.row(StatsPanel.Icon.RES, 0, "a")
	var two := StatsPanel.row(StatsPanel.Icon.RES, 1, "b")
	p.set_rows([[one, two], [], [], [[], [], [], []]])
	p.set("_pressed", StatsPanel.TIP_TARGET + 1)
	p.set_rows([[one, two], [], [], [[], [], [], []]])
	assert_eq(p.get("_pressed"), StatsPanel.TIP_TARGET + 1, "ta sama lista: dymek zostaje")
	p.set_rows([[one], [], [], [[], [], [], []]])
	assert_eq(p.get("_pressed"), StatsPanel.Target.NONE, "krótsza lista: dymek znika")
	p.free()
	return true
