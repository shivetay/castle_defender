extends TestCase
## Nowy budynek od wybranej epoki zamku (#664, ADR 0064): przełącznik epok od FIRST_AGE rodzaju do epoki
## Dworu, poziom startowy to pierwszy poziom wybranej epoki, a koszt i czas to suma poziomów od startu
## rodzaju do niego, płacona jednym zleceniem. Zapis kolejki i serwer liczą to samo.

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const T := Hud.Target
const VIEW := Vector2(320, 180)
const T0 := 1_700_000_000_000
const MIGRATION := "res://supabase/migrations/20261203150000_build_from_age_level.sql"
## Czas nowego budynku od późniejszej epoki (#950).
const TIME_MIGRATION := "res://supabase/migrations/20270104100000_new_building_time.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


## Ekonomia z zapasem i pojemnością ponad każdy koszt w testach (zwrot przy anulowaniu się nie przycina).
func _rich(amount: int = 50000) -> Economy:
	var e := Economy.new(T0)
	e.capacities.assign([200000, 200000, 200000, 0])
	for res in EconomyConfig.count():
		e.amounts[res] = amount
	return e


## Zamek z Dworem na poziomie `manor_level`.
func _castle(manor_level: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, manor_level)
	return grid


## Wolna kratka, na której stanie budynek `kind` (spiralnie od środka mapy, stała dla seeda).
func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind, true) != Rect2i() \
						and (not BuildingTypes.is_wall(kind) or grid.segment_cells(p, kind, 3, false).size() == 3):
					return p
	return Vector2i(-1, -1)


func _sum_cost(kind: int, from: int, to: int) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0]
	for level in range(from, to + 1):
		var c := BuildConfig.cost(kind, level)
		for res in c.size():
			out[res] += c[res]
	return out


func test_build_ages_from_first_age_to_manor() -> bool:
	assert_eq(BuildConfig.build_ages(K.PALISADE, 11, null), [0, 1, 2] as Array[int], "Palisada przy Dworze 11")
	assert_eq(BuildConfig.build_ages(K.PALISADE, 5, null), [0] as Array[int], "Palisada w epoce I")
	assert_eq(BuildConfig.build_ages(K.TOWER, 16, null), [0, 1, 2, 3] as Array[int], "Wieża w epoce IV")
	assert_eq(BuildConfig.build_ages(K.MILL, 11, null), [1, 2] as Array[int], "Młyn od epoki II")
	assert_eq(BuildConfig.build_ages(K.MILL, 5, null), [] as Array[int], "Młyn przed epoką II: brak")
	assert_eq(BuildConfig.build_ages(K.CHARCOAL_BURNER, 11, null), [2] as Array[int], "Mielerz tylko epoka III")
	var u1 := _research(["U1"] as Array[String])
	assert_eq(BuildConfig.build_ages(K.CHAPEL, 11, u1), [0] as Array[int], "Kapliczka bez U3 tylko epoka I")
	var u3 := _research(["U1", "U3"] as Array[String])
	assert_eq(BuildConfig.build_ages(K.CHAPEL, 11, u3), [0, 1, 2] as Array[int], "Kapliczka po U3 do epoki zamku")
	assert_eq(BuildConfig.build_ages(K.KEEP, 11, null), [0] as Array[int], "bez poziomów: bez wyboru")
	return true


func test_age_start_level() -> bool:
	assert_eq(BuildConfig.age_start_level(K.PALISADE, 0), 1, "epoka I: poziom 1")
	assert_eq(BuildConfig.age_start_level(K.PALISADE, 1), 6, "epoka II: poziom 6")
	assert_eq(BuildConfig.age_start_level(K.PALISADE, 2), 11, "epoka III: poziom 11")
	assert_eq(BuildConfig.age_start_level(K.PALISADE, 3), 16, "epoka IV: poziom 16")
	assert_eq(BuildConfig.age_start_level(K.MILL, 0), 6, "nie niżej niż start rodzaju")
	assert_eq(BuildConfig.age_start_level(K.KEEP, 2), 1, "bez poziomów: start rodzaju")
	return true


func test_new_cost_is_sum_and_time_is_entry_level() -> bool:
	assert_eq(BuildConfig.new_cost(K.PALISADE, 11), [2530, 0, 630, 0] as Array[int], "Palisada na 11: suma 1..11")
	assert_eq(BuildConfig.new_cost(K.PALISADE, 11), _sum_cost(K.PALISADE, 1, 11), "suma kosztów poziomów")
	assert_eq(BuildConfig.new_cost(K.PALISADE, 1), BuildConfig.cost(K.PALISADE, 1), "poziom 1 jak dotąd")
	assert_eq(BuildConfig.new_cost(K.MILL, 6), BuildConfig.cost(K.MILL, 6), "Młyn na 6 jak dotąd")
	assert_eq(BuildConfig.new_cost(K.MILL, 11), _sum_cost(K.MILL, 6, 11), "Młyn na 11: suma 6..11")
	# czas (#950): poziom wejścia ×2, nie suma poziomów od startu rodzaju
	assert_eq(BuildConfig.new_time_ms(K.PALISADE, 11), 2 * BuildConfig.time_ms(K.PALISADE, 11), "czas: poziom 11 ×2")
	assert_eq(BuildConfig.new_time_ms(K.PALISADE, 11), 6400 * 1000, "Palisada od III.1: 6400 s (dawniej 13240 s)")
	assert_eq(BuildConfig.new_time_ms(K.TOWER, 16), 55 * 3600 * 1000, "Wieża od IV.1: 55 h (dawniej 127,6 h)")
	assert_eq(BuildConfig.new_time_ms(K.TOWER, 1), BuildConfig.time_ms(K.TOWER, 1), "poziom 1 jak dotąd")
	assert_eq(BuildConfig.new_time_ms(K.MILL, 6), BuildConfig.time_ms(K.MILL, 6), "Młyn na 6 (start rodzaju) jak dotąd")
	assert_eq(BuildConfig.new_time_ms(K.MILL, 11), 2 * BuildConfig.time_ms(K.MILL, 11), "Młyn od III.1: ×2")
	for kind in K.size():
		if not BuildingTypes.has_levels(kind) or kind == K.MANOR:
			continue
		for age in Ages.COUNT:
			var lv := BuildConfig.age_start_level(kind, age)
			var sum := 0
			for level in range(BuildConfig.start_level(kind), lv + 1):
				sum += BuildConfig.time_ms(kind, level)
			assert_true(BuildConfig.new_time_ms(kind, lv) <= sum, "nie dłużej niż dawna suma: %d od %d" % [kind, lv])
			assert_true(BuildConfig.new_time_ms(kind, lv) >= BuildConfig.time_ms(kind, lv), "nie krócej niż sam poziom: %d" % kind)
	var seg := BuildConfig.new_cost(K.PALISADE, 11, 3)
	assert_eq(seg[R.WOOD], 3 * 2530, "odcinek 3 kratek: materiały ×3")
	assert_eq(seg[R.GOLD], BuildConfig.SEGMENT_GOLD[2], "odcinek 3 kratek: dopłata w złocie jak przy poziomie 1")
	assert_eq(BuildConfig.new_cost(K.PALISADE, 1, 2), BuildConfig.segment_cost(K.PALISADE, 1, 2), "odcinek z poziomu 1 jak dotąd")
	return true


func test_order_build_from_age_three() -> bool:
	var grid := _castle(11)
	var e := _rich()
	var q := BuildQueue.new()
	var before := e.amounts.duplicate()
	var cell := _free_cell(grid, K.PALISADE)
	assert_eq(q.order_build(grid, e, cell, K.PALISADE, T0, null, 1, false, 2), BuildQueue.Result.OK, "zlecona w epoce III")
	var id := q.placed_id
	var o: BuildQueue.Order = q.orders[0]
	assert_eq(o.level, 11, "zlecenie na poziom 11")
	assert_eq(o.cost, [2530, 0, 630, 0] as Array[int], "koszt: suma 1..11")
	assert_eq(e.amounts[R.WOOD], before[R.WOOD] - 2530, "pobrane drewno")
	assert_eq(o.duration_ms, BuildConfig.new_time_ms(K.PALISADE, 11), "czas: poziom 11 ×2")
	assert_eq(grid.levels[id], 0, "plac budowy")
	assert_eq(q.orders.size(), 1, "jedno miejsce w kolejce")
	q.update(T0 + o.duration_ms, grid, e)
	assert_eq(grid.levels[id], 11, "po ukończeniu poziom 11")
	assert_eq(BuildingTypes.name_of(K.PALISADE, null, grid.levels[id]), "Mur kurtynowy", "nazwa epoki III")
	return true


func test_default_age_keeps_first_level() -> bool:
	var grid := _castle(11)
	var e := _rich()
	var q := BuildQueue.new()
	assert_eq(q.order_build(grid, e, _free_cell(grid, K.PALISADE), K.PALISADE, T0), BuildQueue.Result.OK, "bez epoki")
	assert_eq(q.orders[0].level, 1, "bez wyboru epoki: poziom startowy rodzaju")
	assert_eq(q.order_build(grid, e, _free_cell(grid, K.LUMBER_HUT), K.LUMBER_HUT, T0, null, 1, false, 0),
			BuildQueue.Result.OK, "wcześniejsza epoka nie jest zablokowana")
	assert_eq(q.orders[1].level, 1, "Chata rębacza poziom 1 w epoce III")
	return true


func test_age_above_castle_and_missing_tech() -> bool:
	var grid := _castle(5)
	var e := _rich()
	var q := BuildQueue.new()
	var cell := _free_cell(grid, K.PALISADE)
	assert_eq(q.check_build(grid, e, cell, K.PALISADE, null, 1, false, 1), BuildQueue.Result.NEEDS_MANOR, "epoka II przy Dworze 5")
	assert_eq(q.order_build(grid, e, cell, K.PALISADE, T0, null, 1, false, 2), BuildQueue.Result.NEEDS_MANOR, "epoka III przy Dworze 5")
	assert_eq(q.orders.size(), 0, "nic nie zlecone")
	var castle := _castle(11)
	var u1 := _research(["U1"] as Array[String])
	var spot := _free_cell(castle, K.CHAPEL)
	assert_eq(q.order_build(castle, e, spot, K.CHAPEL, T0, u1, 1, false, 1), BuildQueue.Result.NEEDS_TECH, "Kaplica bez U3")
	var u3 := _research(["U1", "U3"] as Array[String])
	assert_eq(q.order_build(castle, e, spot, K.CHAPEL, T0, u3, 1, false, 1), BuildQueue.Result.OK, "Kaplica po U3")
	assert_eq(q.orders[0].level, 6, "Kaplica od poziomu 6")
	assert_eq(q.orders[0].cost, _sum_cost(K.CHAPEL, 1, 6), "koszt 1..6")
	return true


func test_no_resources_for_sum() -> bool:
	var grid := _castle(11)
	var e := _rich(0)
	e.amounts[R.WOOD] = 2529
	e.amounts[R.FOOD] = 10000
	var q := BuildQueue.new()
	var cell := _free_cell(grid, K.PALISADE)
	assert_eq(q.check_build(grid, e, cell, K.PALISADE, null, 1, false, 2), BuildQueue.Result.NO_RESOURCES, "podgląd: za mało na sumę")
	assert_eq(q.order_build(grid, e, cell, K.PALISADE, T0, null, 1, false, 2), BuildQueue.Result.NO_RESOURCES, "za mało na sumę")
	assert_eq(q.order_build(grid, e, cell, K.PALISADE, T0, null, 1, false, 0), BuildQueue.Result.OK, "na poziom 1 starczy")
	return true


func test_segment_and_cancel_refund_everything() -> bool:
	var grid := _castle(11)
	var e := _rich()
	var q := BuildQueue.new()
	var before := e.amounts.duplicate()
	var cell := _free_cell(grid, K.PALISADE)
	assert_eq(q.order_build(grid, e, cell, K.PALISADE, T0, null, 3, false, 2), BuildQueue.Result.OK, "odcinek 3 kratek")
	var o: BuildQueue.Order = q.orders[0]
	assert_eq(o.level, 11, "odcinek na poziom 11")
	assert_eq(o.cost, BuildConfig.new_cost(K.PALISADE, 11, 3), "suma ×3 plus złoto")
	assert_eq(o.duration_ms, BuildConfig.new_time_ms(K.PALISADE, 11) * 3, "czas wejścia ×3")
	var ids: Array[int] = [o.building_id]
	ids.append_array(o.extra_ids)
	assert_eq(ids.size(), 3, "trzy kratki")
	assert_true(q.cancel(grid, e, o.building_id, T0 + 1000), "anulowane")
	assert_eq(e.amounts, before, "zwrot całego kosztu")
	for id in ids:
		assert_true(not grid.buildings.has(id), "plac budowy znika: %d" % id)
	return true


func test_cancel_new_building_from_age_two() -> bool:
	var grid := _castle(11)
	var e := _rich()
	var q := BuildQueue.new()
	var before := e.amounts.duplicate()
	assert_eq(q.order_build(grid, e, _free_cell(grid, K.TOWER), K.TOWER, T0, null, 1, false, 1), BuildQueue.Result.OK, "wieża II.1")
	var id := q.placed_id
	assert_true(q.cancel(grid, e, id, T0), "anulowane")
	assert_eq(e.amounts, before, "zwrot sumy 1..6")
	assert_true(not grid.buildings.has(id), "plac budowy znika także przy poziomie startowym ponad 1")
	return true


func test_save_load_keeps_order_level() -> bool:
	var grid := _castle(11)
	var e := _rich()
	var q := BuildQueue.new()
	assert_eq(q.order_build(grid, e, _free_cell(grid, K.PALISADE), K.PALISADE, T0, null, 1, false, 2), BuildQueue.Result.OK, "zlecona")
	var id := q.placed_id
	var data := q.save_data()
	var grid_data := grid.save_data()
	var grid2 := BuildGrid.new(grid.terrain)
	grid2.load_data(grid_data)
	var q2 := BuildQueue.new()
	assert_eq(q2.load_data(data, grid2, T0), 0, "nic nie pominięte")
	var o: BuildQueue.Order = q2.orders[0]
	assert_eq(o.level, 11, "poziom zlecenia zostaje")
	assert_eq(o.cost, [2530, 0, 630, 0] as Array[int], "koszt zostaje")
	assert_eq(o.duration_ms, BuildConfig.new_time_ms(K.PALISADE, 11), "czas zostaje")
	assert_true(o.new_building, "po odczycie to dalej nowy budynek")
	assert_eq(QueuePanel.level_text(o.level, o.kind, o.new_building), "nowy", "kolejka: nowy")
	q2.update(T0 + o.duration_ms, grid2, e)
	assert_eq(grid2.levels[id], 11, "po odczycie kończy się na 11")
	return true


func test_queue_panel_marks_new_building() -> bool:
	assert_eq(QueuePanel.level_text(11, K.PALISADE, true), "nowy", "nowa Palisada na 11")
	assert_eq(QueuePanel.level_text(11, K.PALISADE), "poz. II.5→III.1", "ulepszenie jak dotąd")
	return true


func test_build_panel_follows_chosen_age() -> bool:
	var e := _rich()
	var lines := BuildPanel.detail_lines(K.PALISADE, null, e, 296, RulerPerks.Perk.NONE, 2, 11)
	assert_true((lines[0][0] as String).begins_with("Mur kurtynowy"), "nazwa epoki III: %s" % lines[0][0])
	assert_true((lines[1][0] as String).contains(Hud.cost_text([2530, 0, 630, 0] as Array[int])), "koszt sumy: %s" % lines[1][0])
	var old := BuildPanel.detail_lines(K.PALISADE, null, e, 296, RulerPerks.Perk.NONE, 2, 1)
	assert_true((old[0][0] as String).begins_with("Ostrokół"), "epoka I: Ostrokół")
	assert_eq(BuildPanel.tile_label(K.PALISADE, 11), "Mur", "kafelek: krótka nazwa epoki")
	assert_eq(BuildPanel.tile_label(K.PALISADE, 1), "Ostrokół", "kafelek epoki I")
	return true


## Produkcja w opisie idzie za wybraną epoką, nie za poziomem 1 (#841).
func test_build_panel_production_follows_chosen_age() -> bool:
	var lv := Ages.total_level(2, 1)
	var rate := int((EconomyConfig.BUILDING_PRODUCTION[K.LUMBER_HUT][1] as Array)[lv - 1])
	assert_true(BuildPanel.describe(K.LUMBER_HUT, 2, lv).contains("+%d Dr/h" % rate), "Chata rębacza z epoki III")
	assert_true(BuildPanel.describe(K.LUMBER_HUT, 0, 1).contains("+54 Dr/h"), "epoka I: poziom 1")
	assert_true(BuildPanel.describe(K.LUMBER_HUT).contains("+54 Dr/h"), "bez poziomu: start rodzaju")
	var cap := EconomyConfig.WAREHOUSE_CAPACITY[lv - 1]
	assert_true(BuildPanel.describe(K.WAREHOUSE, 2, lv).contains("+%d pojemności" % cap), "Magazyn z epoki III")
	var top := Ages.total_level(3, 1)
	assert_true(BuildPanel.input_usage(K.FORGE, top) != BuildPanel.input_usage(K.FORGE), "zużycie Kuźni z epoki IV")
	var lines := BuildPanel.detail_lines(K.LUMBER_HUT, null, _rich(), 296, RulerPerks.Perk.NONE, 2, lv)
	var text := ""
	for l: Array in lines:
		text += l[0] as String + " "
	assert_true(text.contains("+%d Dr/h" % rate), "szczegóły panelu: %s" % text)
	return true


func test_build_panel_age_switch_layout() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var ages: Array[int] = [0, 1, 2, 3]
	var rects := BuildPanel.build_age_rects(VIEW, b.x, b.y, ages.size())
	assert_eq(rects.size(), 4, "przycisk na epokę")
	var place := BuildPanel.place_rect(VIEW, b.y)
	for i in rects.size():
		var r := rects[i]
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel ≥ 12×12")
		assert_true(r.position.x >= b.x and r.end.x <= place.position.x, "w granicach treści, przed Postaw")
		assert_true(PixelFont.text_width(BuildPanel.age_tab_label(ages[i])) <= r.size.x - 2, "napis mieści się")
		assert_eq(BuildPanel.target_at(r.get_center(), VIEW, b.x, b.y, 0, 0, 3, ages.size()), BuildPanel.Target.BUILD_AGE + i,
				"dotknięcie epoki %d" % i)
	assert_eq(BuildPanel.build_age_rects(VIEW, b.x, b.y, 1).size(), 0, "jedna epoka: bez przełącznika")
	return true


func test_build_panel_selects_castle_age_by_default() -> bool:
	var panel := BuildPanel.new()
	panel.age = 2
	panel.manor_level = 11
	panel.select(K.PALISADE)
	assert_eq(panel.build_age, 2, "domyślnie epoka zamku")
	panel.select(K.CHARCOAL_BURNER)
	assert_eq(panel.build_age, 2, "Mielerz: epoka III")
	panel.free()
	return true


func test_hud_age_button() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	assert_eq(Hud.column_targets(true, false, false, true), [T.DONE, T.CHANGE, T.CANCEL, T.AGE] as Array[int], "epoka pod Anuluj")
	assert_eq(Hud.column_targets(true, false, true, true), [T.DONE, T.CHANGE, T.CANCEL, T.LENGTH, T.ORIENT, T.AGE] as Array[int],
			"przy odcinku pod orientacją")
	assert_eq(Hud.column_targets(true), [T.DONE, T.CHANGE, T.CANCEL] as Array[int], "bez wyboru jak dotąd")
	for age in Ages.COUNT:
		assert_true(PixelFont.text_width(Hud.age_label(age)) <= Hud.BUTTON_SIZE.x - 2, "napis %s mieści się" % Hud.age_label(age))
	var r := Hud.target_rect(T.AGE, VIEW, b.x, b.y, true, false, false, false, false, false, true, true)
	assert_true(r.has_area() and r.end.y <= Hud.row_y(VIEW), "przycisk nad dolnym rzędem")
	# kolumna trybu budowy (#673): pierwsze wiersze w miejscach ikon, dodatkowe ciasno pod nimi, bez nakładania
	assert_eq(Hud.column_targets(false).size(), Hud.ICON_ROWS, "wiersze ikon przy oglądaniu zamku")
	var full := Hud.column_targets(true, false, true, true)
	for i in full.size():
		var row := Hud.mode_column_rect(b.y, i)
		assert_true(row.end.y <= Hud.row_y(VIEW), "wiersz %d nad dolnym rzędem" % i)
		if i > 0:
			assert_true(row.position.y >= Hud.mode_column_rect(b.y, i - 1).end.y + Hud.BUTTON_GAP, "wiersz %d pod poprzednim" % i)
		if i < Hud.ICON_ROWS:
			assert_eq(row.get_center().y, Hud.mode_column_rect(b.y, i, true).get_center().y, "wiersz %d w miejscu ikony" % i)
	assert_eq(Hud.target_at(r.get_center(), VIEW, b.x, b.y, true, false, false, false, false, false, true, true),
			T.AGE, "dotknięcie")
	var hud := Hud.new()
	hud.building = true
	hud.build_ages.assign([0, 1, 2])
	hud.build_age = 2
	assert_true(hud.shows_age_switch(), "widać przełącznik")
	hud.next_build_age()
	assert_eq(hud.build_age, 0, "po III wraca do I")
	hud.next_build_age()
	assert_eq(hud.build_age, 1, "dalej II")
	hud.build_ages.assign([2])
	assert_true(not hud.shows_age_switch(), "jedna epoka: bez przełącznika")
	hud.free()
	return true


func test_preview_checks_chosen_age() -> bool:
	var grid := _castle(5)
	var e := _rich()
	var q := BuildQueue.new()
	var p := BuildPreview.new(_free_cell(grid, K.PALISADE), K.PALISADE, 1, false, 2)
	assert_eq(p.age, 2, "podgląd trzyma epokę")
	assert_eq(p.check(grid, e, q, null), BuildQueue.Result.NEEDS_MANOR, "podgląd sprawdza epokę")
	p.age = 0
	assert_eq(p.check(grid, e, q, null), BuildQueue.Result.OK, "epoka I wolno")
	return true


func test_build_message_follows_age() -> bool:
	var msg: String = load("res://scripts/main.gd").build_message(K.PALISADE, RulerPerks.Perk.NONE, 1, 11)
	assert_true(msg.begins_with("Mur kurtynowy"), "nazwa epoki III: %s" % msg)
	assert_true(msg.contains(Hud.cost_text([2530, 0, 630, 0] as Array[int])), "koszt sumy")
	return true


## Serwer liczy czas nowego budynku jak BuildConfig.new_time_ms (#950): poziom wejścia ×NEW_BUILDING_TIME_PERCENT.
func test_server_new_building_time() -> bool:
	var sql := FileAccess.get_file_as_string(TIME_MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("NEW_BUILDING_TIME_PERCENT = %d" % BuildConfig.NEW_BUILDING_TIME_PERCENT), "procent w komentarzu")
	for name: String in ["private.new_building_ms", "private.build_need_ms", "private.queue_head_ms"]:
		assert_true(sql.contains("create or replace function %s(" % name), name)
	assert_eq(sql.count("* %d / 100" % BuildConfig.NEW_BUILDING_TIME_PERCENT), 1, "procent w new_building_ms")
	assert_true(sql.contains("then %d else 100 end / 100" % BuildConfig.NEW_BUILDING_TIME_PERCENT), "procent w queue_head_ms")
	return true


## Serwer liczy zlecenie nowego budynku od startu rodzaju do poziomu zlecenia (migracja #664).
func test_server_counts_new_building_range() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	for name: String in ["private.build_paid", "private.queue_head_ms", "private.segment_orders"]:
		assert_true(sql.contains("create or replace function %s(" % name), name)
	var starts := "case when b.kind = %d then %d when b.kind in (%s) then %d else 1 end" % [K.MILL,
			BuildConfig.start_level(K.MILL), ", ".join([K.CHARCOAL_BURNER, K.ORE_MINE, K.FORGE, K.ARMORER,
			K.CROSSBOW_WORKSHOP, K.WATER_MOAT, K.ROUND_TOWER].map(func(k: int) -> String: return str(k))),
			Ages.total_level(2, 1)]
	assert_true(sql.contains(starts), "poziomy startowe rodzajów jak BuildConfig.FIRST_AGE")
	# Rusznikarnia (#620) stoi od 16 w nowszej migracji (`*_gunsmith.sql`)
	var gunsmith := FileAccess.get_file_as_string("res://supabase/migrations/20261203190000_gunsmith.sql")
	assert_true(gunsmith.contains("when b.kind = %d then %d else 1 end" % [K.GUNSMITH, BuildConfig.start_level(K.GUNSMITH)]),
			"Puszkarz od 16 na serwerze")
	# Prochownia (#616) stoi od 16 razem z Rusznikarnią w `*_powder_house.sql`
	var powder := FileAccess.get_file_as_string("res://supabase/migrations/20261204190000_powder_house.sql")
	assert_true(powder.contains("when b.kind in (%d, %d) then %d else 1 end" % [K.GUNSMITH, K.POWDER_HOUSE,
			BuildConfig.start_level(K.POWDER_HOUSE)]), "Prochownia od 16 na serwerze")
	for kind: int in BuildConfig.FIRST_AGE:
		# Częstokół (#390) stoi od 6 jak Młyn w `*_stakes.sql` (test_stakes), a Powroźnik (#819) w `*_ropemaker.sql`
		# (test_ropemaker), Odlewnia dział (#960) i Bastion (#959) od 21 w `*_foundry.sql` i `*_bastion.sql`, a Odlewnia
		# złota (#1038) od 4 w skali budynków złota w `*_gold_foundry.sql` (test_gold_foundry), a Kantor (#1040) od 10
		# w `*_exchange.sql` (test_exchange), a obrona epoki VI (#1085) od 26 w `*_age_six_defense.sql` (test_age_six_defense), Saletrzarnia (#643) od 16
		# w `*_saltpetre_works.sql` (test_saltpetre_works), a Śluza (#1273) od 16 w `*_sluice.sql` (test_sluice), a Barbakan (#615)
		# od 16 w `*_barbican.sql` (test_barbican), a Rawelin (#1256) od 21 w `*_ravelin.sql` (test_ravelin),
		# a Droga kryta (#1257) od 21 w `*_covered_way.sql` (test_covered_way), a Sztab i Magazyn kazamatowy (#1086) od 26 (test_headquarters, test_casemate_store)
		assert_true(BuildConfig.start_level(kind) == 6 and kind in [K.MILL, K.STAKES, K.ROPEMAKER] or BuildConfig.start_level(kind) == 11
				or kind in [K.GUNSMITH, K.POWDER_HOUSE, K.SALTPETRE_WORKS, K.SLUICE, K.BARBICAN] and BuildConfig.start_level(kind) == 16
				or kind in [K.FOUNDRY, K.BASTION, K.RAVELIN, K.COVERED_WAY] and BuildConfig.start_level(kind) == 21
				or kind in [K.GLACIS, K.CASEMATE, K.REDOUBT, K.LUNETTE, K.HEADQUARTERS, K.CASEMATE_STORE] and BuildConfig.start_level(kind) == 26
				or kind == K.GOLD_FOUNDRY and BuildConfig.start_level(kind) == 4
				or kind == K.EXCHANGE and BuildConfig.start_level(kind) == 10,
				"FIRST_AGE w migracji: %d" % kind)
	return true
