extends TestCase
## Limit budynków produkcji i Magazynu na epokę Dworu (#1025, ADR 0145): Chata drwala, Pole, Kamieniołom i Rybak
## 4/6/8/10/12, Magazyn 5/6/7/8/9, z placami budowy i ruinami, plus najwyżej 4 miejsca ponad limit za złoto (300, 800, 1500, 2500 zł).
## Wytwórcy (ADR 0150): 4 w każdej epoce i te same miejsca za złoto, Odlewnia dział dalej jedna na zamek.
## Zamek już ponad limitem zostaje, ale nowego budynku ponad limit nie postawi. Te same liczby liczy serwer.

const K := BuildingTypes.Kind
const MIGRATION := "res://supabase/migrations/20270122100000_building_limits.sql"
## Limit wytwórców (ADR 0150): ostatnia wersja listy rodzajów i limitu.
const CRAFT_MIGRATION := "res://supabase/migrations/20270501130000_saltpetre_works.sql"
## Limity z jedną Kasztelanią: najnowsza `private.building_count_limit`.
const LIMIT_MIGRATION := "res://supabase/migrations/20270712100000_one_seal_house.sql"
const PRODUCERS: Array[int] = [K.LUMBER_HUT, K.FARM, K.QUARRY, K.FISHER]


func _grid(manor: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, manor)
	return grid


## Stawia `n` budynków `kind` na poziomie `level` w wolnych miejscach koło Dworu (bez kolejki).
func _add(grid: BuildGrid, kind: int, n: int, level: int = 1) -> void:
	var m := grid.buildings[grid.manor_id()]
	for i in n:
		var r := grid.spot_near(m.get_center() as Vector2i + Vector2i(8, 8), kind, 30)
		assert_true(r != Rect2i(), "miejsce na budynek %d" % i)
		grid.place(r, kind, level)


func _gold(amount: int) -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 1_000_000
		e.capacities[res] = 1_000_000
	e.amounts[EconomyConfig.Res.GOLD] = amount
	return e


## Wolne miejsce na Chatę drwala daleko od już postawionych.
func _free(grid: BuildGrid) -> Vector2i:
	var m := grid.buildings[grid.manor_id()]
	return grid.spot_near(m.get_center() as Vector2i - Vector2i(8, 8), K.LUMBER_HUT, 30).position


# --- Limit ---------------------------------------------------------------------------------------------

func test_count_limit_per_age() -> bool:
	for kind in PRODUCERS:
		assert_eq(BuildConfig.count_limit(kind, 1), 4, "%d: epoka I" % kind)
		assert_eq(BuildConfig.count_limit(kind, 5), 4, "%d: I.5" % kind)
		assert_eq(BuildConfig.count_limit(kind, 6), 6, "%d: II.1" % kind)
		assert_eq(BuildConfig.count_limit(kind, 11), 8, "%d: III" % kind)
		assert_eq(BuildConfig.count_limit(kind, 16), 10, "%d: IV" % kind)
		assert_eq(BuildConfig.count_limit(kind, 25), 12, "%d: V" % kind)
	var store: Array[int] = []
	for manor: int in [1, 6, 11, 16, 21]:
		store.append(BuildConfig.count_limit(K.WAREHOUSE, manor))
	assert_eq(store, [5, 6, 7, 8, 9] as Array[int], "Magazyn")
	assert_eq(BuildConfig.count_limit(K.TOWER, 25), -1, "baszta bez limitu")
	assert_eq(BuildConfig.count_limit(K.MILL, 25), -1, "Młyn bez limitu")
	return true


## Budynki zwiadu (#392): jedna Stanica zwiadu (Dom zwiadowców) i jedna Wieża ogniowa na zamek, w każdej epoce.
func test_scout_buildings_one_per_castle() -> bool:
	for kind: int in [K.SCOUT_HOUSE, K.SIGNAL_TOWER]:
		assert_true(BuildingTypes.one_per_castle(kind), "%d: jeden na zamek" % kind)
		assert_true(not BuildConfig.has_building_slots(kind), "%d: bez miejsc za złoto" % kind)
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var first := grid.spot_near(grid.terrain.center(), kind, 30).position
		grid.place_kind(first, kind, 0)
		var research := Research.new()
		research.done["S1"] = true
		research.done["S2"] = true
		var queue := BuildQueue.new()
		assert_eq(queue.check_build(grid, _gold(5000), grid.spot_near(grid.terrain.center(), kind, 30).position, kind, research),
				BuildQueue.Result.ONE_PER_CASTLE, "%d: drugi nie, nawet gdy pierwszy w budowie" % kind)
	return true


## Jedna Kasztelania na zamek. Zamek z dwiema sprzed limitu zostaje i może je ulepszać, ale trzeciej nie postawi.
func test_one_seal_house_per_castle() -> bool:
	assert_true(BuildingTypes.one_per_castle(K.SEAL_HOUSE), "jedna na zamek")
	assert_true(not BuildConfig.has_building_slots(K.SEAL_HOUSE), "bez miejsc za złoto")
	var research := Research.new()
	research.done["O2"] = true
	var queue := BuildQueue.new()
	var grid := _grid(5)
	var center := grid.buildings[grid.manor_id()].get_center() as Vector2i
	assert_eq(queue.check_build(grid, _gold(0), grid.spot_near(center, K.SEAL_HOUSE, 30).position, K.SEAL_HOUSE, research),
			BuildQueue.Result.OK, "pierwsza wolno")
	_add(grid, K.SEAL_HOUSE, 1, 0)
	assert_eq(queue.check_build(grid, _gold(0), grid.spot_near(center, K.SEAL_HOUSE, 30).position, K.SEAL_HOUSE, research),
			BuildQueue.Result.ONE_PER_CASTLE, "druga nie, nawet gdy pierwsza w budowie")
	var old := _grid(5)
	_add(old, K.SEAL_HOUSE, 2)
	var copy := BuildGrid.new(old.terrain)
	copy.load_data(old.save_data())
	assert_eq(BuildPanel.built_count(copy.kinds, K.SEAL_HOUSE), 2, "dwie sprzed limitu zostają po wczytaniu")
	assert_eq(queue.check_build(copy, _gold(0), copy.spot_near(center, K.SEAL_HOUSE, 30).position, K.SEAL_HOUSE, research),
			BuildQueue.Result.ONE_PER_CASTLE, "trzeciej nie postawi")
	var id: int = copy.kinds.find_key(K.SEAL_HOUSE)
	assert_eq(queue.order_upgrade(copy, _gold(0), id, 0, research), BuildQueue.Result.OK, "starą ulepszy")
	for left: int in [1, 0]:
		assert_true(copy.remove(copy.kinds.find_key(K.SEAL_HOUSE)), "rozbiórka, zostaje %d" % left)
		var want := BuildQueue.Result.ONE_PER_CASTLE if left == 1 else BuildQueue.Result.OK
		assert_eq(BuildQueue.new().check_build(copy, _gold(0), copy.spot_near(center, K.SEAL_HOUSE, 30).position, K.SEAL_HOUSE,
				research), want, "nowa dopiero po rozbiórce obu (zostaje %d)" % left)
	return true


func test_craft_limit_every_age() -> bool:
	for kind in BuildingTypes.in_category(BuildingTypes.Category.PRODUCERS):
		if BuildingTypes.one_per_castle(kind):
			assert_true(not BuildConfig.has_building_slots(kind), "%d: jeden na zamek, bez miejsc za złoto" % kind)
			continue
		assert_true(BuildConfig.has_building_slots(kind), "%d: miejsca za złoto" % kind)
		for manor: int in [1, 6, 11, 16, 25]:
			assert_eq(BuildConfig.count_limit(kind, manor), 4, "%d: Dwór %d" % [kind, manor])
		assert_eq(BuildConfig.count_limit(kind, 25, 4), 8, "%d: 4 + 4 miejsca" % kind)
	assert_true(not BuildConfig.has_building_slots(K.FOUNDRY), "Odlewnia dział")
	return true


func test_queue_refuses_fifth_craft() -> bool:
	var grid := _grid(21)
	_add(grid, K.TANNERY, 4)
	var queue := BuildQueue.new()
	var spot := grid.spot_near(grid.buildings[grid.manor_id()].get_center() as Vector2i - Vector2i(8, 8), K.TANNERY, 30)
	var research := Research.new()
	research.done[BuildConfig.required_tech(K.TANNERY)] = true
	assert_eq(queue.check_build(grid, _gold(0), spot.position, K.TANNERY, research), BuildQueue.Result.LIMIT,
			"piąta Garbarnia też przy Dworze V")
	assert_eq(queue.buy_building_slot(K.TANNERY, _gold(300)), BuildQueue.Result.OK, "miejsce za 300 zł")
	assert_eq(queue.count_limit(grid, K.TANNERY), 5, "limit 5")
	return true


func test_count_limit_with_slots() -> bool:
	assert_eq(BuildConfig.count_limit(K.LUMBER_HUT, 1, 1), 5, "+1 miejsce")
	assert_eq(BuildConfig.count_limit(K.WAREHOUSE, 25, 2), 11, "+2 miejsca w epoce V")
	assert_eq(BuildConfig.count_limit(K.FARM, 1, 7), 8, "najwyżej MAX_BUILDING_SLOTS")
	assert_eq(BuildConfig.count_limit(K.BASTION, 21, 2), 2, "Bastion bez miejsc za złoto")
	assert_eq(BuildConfig.building_slot_price(0), 300, "pierwsze 300 zł")
	assert_eq(BuildConfig.building_slot_price(1), 800, "drugie 800 zł")
	assert_eq(BuildConfig.building_slot_price(2), 1500, "trzecie 1500 zł")
	assert_eq(BuildConfig.building_slot_price(3), 2500, "czwarte 2500 zł")
	assert_eq(BuildConfig.building_slot_price(4), -1, "piątego nie ma")
	assert_true(BuildConfig.has_building_slots(K.QUARRY) and not BuildConfig.has_building_slots(K.BASTION), "rodzaje")
	return true


# --- Kolejka budowy ----------------------------------------------------------------------------------

func test_queue_refuses_over_limit() -> bool:
	var grid := _grid(1)
	_add(grid, K.LUMBER_HUT, 3)
	var e := _gold(0)
	var queue := BuildQueue.new()
	assert_eq(queue.order_build(grid, e, _free(grid), K.LUMBER_HUT, 0), BuildQueue.Result.OK, "czwarta: plac budowy")
	assert_eq(queue.check_build(grid, e, _free(grid), K.LUMBER_HUT), BuildQueue.Result.LIMIT,
			"piąta przy Dworze I: plac budowy liczy się do limitu")
	assert_true(not queue.message(BuildQueue.Result.LIMIT).is_empty(), "komunikat limitu")
	assert_eq(queue.check_build(grid, e, _free(grid), K.FARM), BuildQueue.Result.OK, "inny rodzaj ma swój limit")
	grid.levels[grid.manor_id()] = 6
	assert_eq(queue.check_build(grid, e, _free(grid), K.LUMBER_HUT), BuildQueue.Result.OK, "Dwór II: wolno")
	return true


func test_existing_castle_over_limit() -> bool:
	var grid := _grid(5)
	_add(grid, K.LUMBER_HUT, 9)
	var queue := BuildQueue.new()
	var copy := BuildGrid.new(grid.terrain)
	copy.load_data(grid.save_data())
	assert_eq(BuildPanel.built_count(copy.kinds, K.LUMBER_HUT), 9, "stare chaty zostają po wczytaniu")
	assert_eq(queue.check_build(copy, _gold(0), _free(copy), K.LUMBER_HUT), BuildQueue.Result.LIMIT, "nowej nie postawi")
	var hut := -1
	for id: int in copy.kinds:
		if copy.kinds[id] == K.LUMBER_HUT:
			hut = id
	assert_eq(queue.order_upgrade(copy, _gold(0), hut, 0), BuildQueue.Result.OK, "ulepszać może dalej")
	return true


func test_buy_slot() -> bool:
	var grid := _grid(1)
	_add(grid, K.LUMBER_HUT, 4)
	var queue := BuildQueue.new()
	var poor := _gold(299)
	assert_eq(queue.next_building_slot_price(K.LUMBER_HUT), 300, "cena pierwszego")
	assert_eq(queue.buy_building_slot(K.LUMBER_HUT, poor), BuildQueue.Result.NO_GOLD_LIMIT_SLOT, "bez złota")
	assert_eq(poor.amounts[EconomyConfig.Res.GOLD], 299, "nic nie pobrane")
	var e := _gold(1100)
	assert_eq(queue.buy_building_slot(K.LUMBER_HUT, e), BuildQueue.Result.OK, "pierwsze")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 800, "−300 zł")
	assert_eq(queue.count_limit(grid, K.LUMBER_HUT), 5, "limit 5")
	assert_eq(queue.check_build(grid, e, _free(grid), K.LUMBER_HUT), BuildQueue.Result.OK, "piąta wolno")
	assert_eq(queue.buy_building_slot(K.LUMBER_HUT, e), BuildQueue.Result.OK, "drugie")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 0, "−800 zł")
	var rich := _gold(4000)
	assert_eq(queue.buy_building_slot(K.LUMBER_HUT, rich), BuildQueue.Result.OK, "trzecie")
	assert_eq(queue.buy_building_slot(K.LUMBER_HUT, rich), BuildQueue.Result.OK, "czwarte")
	assert_eq(rich.amounts[EconomyConfig.Res.GOLD], 0, "−1500 i −2500 zł")
	assert_eq(queue.buy_building_slot(K.LUMBER_HUT, _gold(5000)), BuildQueue.Result.LIMIT_SLOTS_MAX, "piątego nie ma")
	assert_eq(queue.buy_building_slot(K.TOWER, _gold(5000)), BuildQueue.Result.LIMIT_SLOTS_MAX, "rodzaj bez limitu")
	grid.levels[grid.manor_id()] = 6
	assert_eq(queue.count_limit(grid, K.LUMBER_HUT), 10, "miejsca w każdej epoce: 6 + 4")
	return true


func test_slots_save_round_trip() -> bool:
	var grid := _grid(1)
	var queue := BuildQueue.new()
	assert_true(not queue.save_data().has("building_slots"), "bez zakupu bez pola")
	queue.building_slots = {K.WAREHOUSE: 2, K.FARM: 1}
	var saved := JSON.parse_string(JSON.stringify(queue.save_data())) as Dictionary
	var copy := BuildQueue.new()
	copy.load_data(saved, grid, 0)
	assert_eq(copy.building_slots, {K.WAREHOUSE: 2, K.FARM: 1} as Dictionary[int, int], "odczyt po JSON")
	assert_eq(BuildQueue.parse_building_slots({"4": 9, "3": 1, "x": 1, "28": 0}), {K.LUMBER_HUT: 4} as Dictionary[int, int],
			"przycięte do 4, bez rodzajów bez limitu i zer")
	assert_eq(BuildQueue.parse_building_slots(5), {} as Dictionary[int, int], "zły typ")
	return true


# --- Panel budowy ---------------------------------------------------------------------------------

func test_panel_limit_and_buy_button() -> bool:
	var panel := BuildPanel.new()
	panel.manor_level = 1
	panel.selected = K.LUMBER_HUT
	panel.built_kinds = {1: K.LUMBER_HUT, 2: K.LUMBER_HUT, 3: K.LUMBER_HUT}
	assert_true(not panel.is_full(panel.selected) and panel.can_place(), "3 z 4: Postaw")
	assert_eq(panel.slot_price(), -1, "bez przycisku przed limitem")
	panel.built_kinds[4] = K.LUMBER_HUT
	assert_true(panel.is_full(panel.selected) and not panel.can_place(), "4 z 4: limit")
	assert_eq(panel.slot_price(), 300, "Dokup za 300 zł")
	panel.building_slots = {K.LUMBER_HUT: 1}
	assert_true(not panel.is_full(panel.selected), "z kupionym miejscem: 4 z 5")
	panel.built_kinds[5] = K.LUMBER_HUT
	assert_eq(panel.slot_price(), 800, "drugie za 800 zł")
	panel.building_slots = {K.LUMBER_HUT: 2}
	panel.built_kinds[6] = K.LUMBER_HUT
	assert_eq(panel.slot_price(), 1500, "trzecie za 1500 zł")
	panel.building_slots = {K.LUMBER_HUT: 4}
	panel.built_kinds[7] = K.LUMBER_HUT
	panel.built_kinds[8] = K.LUMBER_HUT
	assert_true(panel.is_full(panel.selected), "8 z 8")
	assert_eq(panel.slot_price(), -1, "po czterech bez przycisku")
	var lines := BuildPanel.slot_confirm_lines(K.LUMBER_HUT)
	assert_true(lines[1].contains("do końca sezonu"), "okno mówi, jak długo")
	panel.free()
	return true


func test_panel_shows_count_of_limit() -> bool:
	var panel := BuildPanel.new()
	panel.manor_level = 1
	panel.selected = K.LUMBER_HUT
	assert_eq(panel.title_state(), "Limit 0/4", "licznik od zera zamiast „dostępny”")
	panel.built_kinds = {1: K.LUMBER_HUT}
	assert_eq(panel.title_state(), "Limit 1/4", "po postawieniu")
	panel.selected = K.TAX_COLLECTOR
	assert_eq(panel.title_state(), "zbadaj G28", "przed badaniem mówi, czego brakuje")
	panel.built_kinds = {2: K.TAX_COLLECTOR}
	assert_true(panel.is_full(K.TAX_COLLECTOR) and not panel.can_place(), "Poborca już stoi: bez Postaw")
	assert_eq(panel.title_state(), "Limit 1/1", "jedyny na zamek")
	panel.research = Research.new()
	panel.research.done["O2"] = true
	panel.selected = K.SEAL_HOUSE
	assert_true(panel.can_place(), "pierwsza Kasztelania: Postaw")
	panel.built_kinds = {3: K.SEAL_HOUSE}
	assert_true(not panel.can_place(), "Kasztelania już stoi: bez Postaw")
	assert_eq(panel.title_state(), "Limit 1/1", "Kasztelania: jedna na zamek")
	panel.free()
	return true


func test_panel_buttons_fit() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := 320.0 - Hud.CORNER_INSET
	# wszystkie epoki gry, także zamknięte: otwarcie epoki nie może zepsuć rzędu
	var ages := BuildConfig.build_ages(K.LUMBER_HUT, Ages.MAX_TOTAL_LEVEL, null).size()
	assert_eq(ages, Ages.COUNT, "Chata drwala ma przycisk każdej epoki")
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		if locale == "en":
			Lang.load_translations()
		for price in BuildConfig.BUILDING_SLOT_GOLD:
			var r := BuildPanel.slot_rect(view, right, price)
			assert_true(r.size.x >= 12 and r.size.y >= 12, "%s: cel dotyku" % locale)
			var age_rects := BuildPanel.build_age_rects(view, left, right, ages)
			assert_true(age_rects.back().end.x + BuildPanel.GAP <= r.position.x, "%s: przycisk nie wchodzi na epoki" % locale)
			assert_true(PixelFont.text_width(Lang.t(BuildPanel.SLOT_YES_LABEL) % price) <= Hud.BUTTON_SIZE.x - 2,
					"%s: Kup mieści się w przycisku" % locale)
		for l in BuildPanel.slot_confirm_lines(K.WAREHOUSE):
			assert_true(PixelFont.text_width(l) <= right - left - 2 * BuildPanel.TEXT_IN, "%s: „%s” w jednej linii" % [locale, l])
	Lang.locale = "pl"
	return true


# --- Serwer -----------------------------------------------------------------------------------------

func test_server_numbers_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var limits := FileAccess.get_file_as_string(LIMIT_MIGRATION)
	assert_true(limits.contains("PRODUCER_LIMIT = %s" % str(BuildConfig.COUNT_LIMITS[K.LUMBER_HUT])), "znacznik limitu produkcji")
	assert_true(limits.contains("WAREHOUSE_LIMIT = %s" % str(BuildConfig.COUNT_LIMITS[K.WAREHOUSE])), "znacznik limitu Magazynu")
	assert_true(sql.contains("BUILDING_SLOT_GOLD = %s" % str(BuildConfig.BUILDING_SLOT_GOLD)), "znacznik cen miejsc")
	assert_true(limits.contains("when p_kind in (%d, %d, %d) then 1" % [K.SCOUT_HOUSE, K.SEAL_HOUSE, K.SIGNAL_TOWER]),
			"po jednym budynku zwiadu i Kasztelanii w SQL")
	var craft := FileAccess.get_file_as_string(CRAFT_MIGRATION)
	assert_true(limits.contains("CRAFT_LIMIT = %s" % str(BuildConfig.CRAFT_LIMIT)), "znacznik limitu wytwórców")
	assert_true(limits.contains("array%s::bigint[]" % str(BuildConfig.CRAFT_LIMIT)), "limity wytwórców w SQL")
	for kind: int in BuildConfig.COUNT_LIMITS:
		assert_true(craft.contains("'%d'" % kind), "rodzaj %d w liście rodzajów z miejscami" % kind)
	# lista rodzajów z limitem wytwórców: ostatnie `when p_kind in (...)` przed CRAFT_LIMIT w SQL
	var head := craft.rfind("when p_kind in (", craft.rfind("array%s::bigint[]" % str(BuildConfig.CRAFT_LIMIT)))
	var tail := craft.find(")", head)
	var sql_kinds: Array[int] = []
	for part in craft.substr(head + 16, tail - head - 16).split(","):
		sql_kinds.append(int(part.strip_edges()))
	sql_kinds.sort()
	var game_kinds: Array[int] = []
	for kind: int in BuildConfig.COUNT_LIMITS:
		if BuildConfig.COUNT_LIMITS[kind] == BuildConfig.CRAFT_LIMIT:
			game_kinds.append(kind)
	game_kinds.sort()
	assert_eq(sql_kinds, game_kinds, "wytwórcy w limicie SQL jak w grze")
	var slots := craft.substr(craft.find("function private.building_slot_kinds()"), 400)
	assert_true(slots.contains("'%d'" % K.HERBALIST) and not slots.contains("'%d'" % K.FOUNDRY), "Odlewnia dział bez miejsc")
	var sums: Array[int] = [0]
	for p in BuildConfig.BUILDING_SLOT_GOLD:
		sums.append(sums.back() + p)
	assert_true(sql.contains("array%s::bigint[]" % str(sums)), "sumy cen jak w grze")
	assert_true(limits.contains("array%s::bigint[]" % str(BuildConfig.COUNT_LIMITS[K.FARM])), "limity produkcji w SQL")
	assert_true(limits.contains("array%s::bigint[]" % str(BuildConfig.COUNT_LIMITS[K.WAREHOUSE])), "limity Magazynu w SQL")
	return true
