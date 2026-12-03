extends TestCase
## Miejsca kolejki budowy za złoto (#447, ADR 0042): ceny 100, potem +25% w dół, najwyżej 4 miejsca,
## zakup pobiera złoto, kolejka mieści więcej zleceń, zapis i odczyt, Dwór od poziomu 11 to Dom kasztelana.
## Te same ceny liczy `supabase/tests/database/queue_slots_test.sql`.

const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
const R := EconomyConfig.Res


func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var c := grid.terrain.center()
	grid.place_kind(c, K.MANOR)
	var economy := Economy.new(T0)
	return [grid, economy]


func _gold(economy: Economy, amount: int) -> void:
	economy.amounts[R.GOLD] = amount


func test_slot_prices() -> bool:
	assert_eq(BuildConfig.MAX_EXTRA_SLOTS, 4, "najwyżej 4 dokupione miejsca")
	var prices: Array[int] = []
	for owned in BuildConfig.MAX_EXTRA_SLOTS:
		prices.append(BuildConfig.slot_price(owned))
	assert_eq(prices, [100, 125, 156, 195] as Array[int], "100, potem każde +25% w dół")
	assert_eq(BuildConfig.slot_price(BuildConfig.MAX_EXTRA_SLOTS), -1, "po limicie nie ma ceny")
	assert_eq(BuildConfig.slots_gold_total(0), 0, "bez miejsc: 0")
	assert_eq(BuildConfig.slots_gold_total(2), 225, "dwa miejsca: 100 + 125")
	assert_eq(BuildConfig.slots_gold_total(4), 576, "cała ścieżka: 576")
	return true


func test_buy_slot_spends_gold_and_grows_queue() -> bool:
	var q := BuildQueue.new()
	var economy: Economy = _castle()[1]
	assert_eq(q.capacity(), 4, "bez zakupu 1 + 3")
	_gold(economy, 99)
	assert_eq(q.buy_slot(economy), BuildQueue.Result.NO_GOLD_SLOT, "za mało złota")
	assert_eq([q.extra_slots, economy.amounts[R.GOLD]], [0, 99], "nic nie pobrane")
	_gold(economy, 1000)
	assert_eq(q.buy_slot(economy), BuildQueue.Result.OK, "pierwsze miejsce")
	assert_eq([q.extra_slots, q.capacity(), economy.amounts[R.GOLD]], [1, 5, 900], "100 zł, kolejka 5")
	assert_eq(q.buy_slot(economy), BuildQueue.Result.OK, "drugie")
	assert_eq(economy.amounts[R.GOLD], 775, "drugie za 125")
	q.buy_slot(economy)
	q.buy_slot(economy)
	assert_eq([q.extra_slots, q.capacity(), economy.amounts[R.GOLD]], [4, 8, 424], "4 miejsca za 576")
	assert_eq(q.buy_slot(economy), BuildQueue.Result.SLOTS_MAX, "piątego nie ma")
	assert_eq(economy.amounts[R.GOLD], 424, "po limicie złoto zostaje")
	assert_true(q.message(BuildQueue.Result.SLOTS_MAX) != "", "komunikat limitu")
	assert_true(q.message(BuildQueue.Result.NO_GOLD_SLOT) != "", "komunikat braku złota")
	return true


func test_bought_slot_takes_order() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle[0]
	var economy: Economy = castle[1]
	var q := BuildQueue.new()
	var manor := grid.manor_id()
	# 4 zlecenia wprost (bez budynków na mapie), żeby kolejka była pełna
	for i in 4:
		var o := BuildQueue.Order.new()
		o.building_id = 1000 + i
		o.duration_ms = 1000
		q.orders.append(o)
	assert_true(q.is_full(), "4 zlecenia: pełna")
	assert_eq(q.order_upgrade(grid, economy, manor, T0), BuildQueue.Result.QUEUE_FULL, "bez zakupu: pełna")
	economy.amounts = [0, 0, 0, 100] as Array[int]
	q.buy_slot(economy)
	assert_true(not q.is_full(), "po zakupie jest miejsce")
	assert_eq(q.order_upgrade(grid, economy, manor, T0), BuildQueue.Result.NO_RESOURCES,
			"zlecenie przechodzi przez limit kolejki (dalej brakuje surowców)")
	return true


func test_save_and_load_slots() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle[0]
	var economy: Economy = castle[1]
	var q := BuildQueue.new()
	_gold(economy, 1000)
	q.buy_slot(economy)
	q.buy_slot(economy)
	var d := q.save_data()
	assert_eq(int(d["extra_slots"]), 2, "zapis liczby miejsc")
	var back := BuildQueue.new()
	back.load_data(d, grid, T0)
	assert_eq(back.extra_slots, 2, "odczyt")
	var bad := BuildQueue.new()
	bad.load_data({"orders": [], "extra_slots": 99}, grid, T0)
	assert_eq(bad.extra_slots, BuildConfig.MAX_EXTRA_SLOTS, "ponad limit: przycięte")
	bad.load_data({"orders": []}, grid, T0)
	assert_eq(bad.extra_slots, 0, "stary zapis bez pola: 0")
	assert_eq(BuildQueue.new().save_data(), BuildQueue.new().save_data(), "ten sam stan, ten sam zapis")
	return true


func test_manor_named_castellan_house_in_age_three() -> bool:
	assert_eq(BuildingTypes.name_of(K.MANOR, null, 10), "Dwór", "epoka II: Dwór")
	assert_eq(BuildingTypes.name_of(K.MANOR, null, 11), "Dom kasztelana", "od poziomu 11: Dom kasztelana")
	assert_eq(BuildingTypes.name_of(K.MANOR, null, 15), "Dom kasztelana", "III.5")
	var short := BuildingTypes.short_name_of(K.MANOR, 11)
	assert_true(PixelFont.text_width(short) <= QueuePanel.TITLE_W, "krótka nazwa mieści się w wierszu kolejki")
	return true


func test_server_prices_match_game() -> bool:
	var sql := FileAccess.get_file_as_string("res://supabase/migrations/20261201170000_queue_slots.sql")
	var prices: Array[int] = []
	var sums: Array[int] = [0]
	for owned in BuildConfig.MAX_EXTRA_SLOTS:
		prices.append(BuildConfig.slot_price(owned))
		sums.append(BuildConfig.slots_gold_total(owned + 1))
	assert_true(sql.contains("SLOT_GOLD = %s" % str(prices).replace(" ", "").replace(",", ", ")),
			"znacznik SLOT_GOLD w migracji jak w grze")
	assert_true(sql.contains("array%s::bigint[]" % str(sums).replace(" ", "").replace(",", ", ")),
			"sumy cen w queue_slots_gold jak w grze")
	assert_true(sql.contains("private.json_int(p_castle -> 'queue' -> 'extra_slots', 0, %d)" % BuildConfig.MAX_EXTRA_SLOTS),
			"limit miejsc jak w grze")
	assert_true(sql.contains("> %d + private.queue_extra_slots(p_castle)" % (BuildConfig.BUILDERS + BuildConfig.MAX_WAITING)),
			"limit zleceń bez zakupu jak w grze")
	return true


func test_queue_panel_buy_button() -> bool:
	var view := Vector2(320, 180)
	var b := Hud.content_bounds(view, Rect2())
	var q := BuildQueue.new()
	assert_eq(QueuePanel.buy_price(q), 100, "cena na przycisku")
	for owned in BuildConfig.MAX_EXTRA_SLOTS:
		q.extra_slots = owned
		assert_true(PixelUi.cost_button_width(QueuePanel.BUY_LABEL, QueuePanel.buy_price(q)) <= Hud.BUTTON_SIZE.x - 4,
				"„+1”, cena i moneta mieszczą się")
	assert_eq(QueuePanel.footer_text(QueuePanel.Tab.BUILDINGS, q, Recruitment.new(), null), "Kolejka: 0/7",
			"stopka z dokupionymi miejscami")
	var pips := q.capacity() * (QueuePanel.SLOT_PIP + QueuePanel.SLOT_PIP_GAP) + PixelIcons.HUD_MENU_SIZE + 3
	assert_true(b.x + pips < QueuePanel.buy_rect(view, b.y).position.x, "kwadraciki miejsc nie wchodzą pod zakup")
	var buy := QueuePanel.buy_rect(view, b.y)
	assert_eq(QueuePanel.target_at(buy.get_center(), view, b.x, b.y, 0, 3, 0, true), QueuePanel.Target.BUY,
			"z wierszami: obok Wróć")
	assert_eq(QueuePanel.target_at(buy.get_center(), view, b.x, b.y, 0, 0, 0, true), QueuePanel.Target.BUY,
			"pusta lista: to samo miejsce")
	assert_eq(QueuePanel.target_at(QueuePanel.action_rect(view, b.x, b.y).get_center(), view, b.x, b.y, 0, 0, 0, true),
			QueuePanel.Target.ACTION, "Buduj zostaje")
	assert_eq(QueuePanel.target_at(buy.get_center(), view, b.x, b.y, 1, 3, 0, true), QueuePanel.Target.NONE,
			"na zakładce Jednostki bez zakupu")
	assert_eq(QueuePanel.target_at(buy.get_center(), view, b.x, b.y, 0, 3, 0, false), QueuePanel.Target.NONE,
			"po kupieniu wszystkich miejsc bez przycisku")
	q.extra_slots = BuildConfig.MAX_EXTRA_SLOTS
	assert_eq(QueuePanel.buy_price(q), -1, "po limicie bez przycisku")
	var panel := QueuePanel.new()
	panel.queue = q
	var hits: Array[int] = []
	panel.buy_slot_requested.connect(func() -> void: hits.append(1))
	panel.activate(QueuePanel.Target.BUY)
	assert_eq(hits.size(), 1, "dotknięcie wysyła prośbę o zakup")
	panel.free()
	return true
