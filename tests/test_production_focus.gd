extends TestCase
## Skupienie produkcji (#981, ADR 0147): wagi przepisów dzielą moc budynku, równe wagi dają dawne tempo, zapis
## i wczytanie wag, zakładka Produkcja w statystykach (podzakładki, wiersze, przyciski) i układ na 320×180.

const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const VIEW := Vector2(320, 180)
const T0 := 1_000_000
const HOUR := 3600 * 1000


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


func _recipe(producer: String, out_good: int, min_level: int = 1) -> int:
	for i in GoodsConfig.RECIPES.size():
		var row: Array = GoodsConfig.RECIPES[i]
		if row[0] == producer and (row[5] as Dictionary).has(out_good) and int(row[1]) >= min_level:
			return i
	return -1


func _rich_economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1_000_000
	return e


func test_even_weights_keep_old_rate() -> bool:
	var even: Array[int] = []
	for i in GoodsConfig.RECIPES.size():
		even.append(GoodsConfig.FOCUS_DEFAULT)
	for recipe in GoodsConfig.RECIPES.size():
		for level in range(1, GoodsConfig.LEVEL_PERCENT.size() + 1):
			assert_eq(GoodsConfig.focused_cycles_per_hour(recipe, level, even), GoodsConfig.cycles_per_hour(recipe, level),
				"przepis %d, poziom %d: równe wagi to dawne tempo" % [recipe, level])
	assert_eq(Goods.new(T0).focus, even, "nowa zbrojownia ma równe wagi")
	return true


func test_focus_shifts_building_capacity() -> bool:
	var plate := _recipe("armorer", G.PLATE_ARMOR)
	var focus: Array[int] = []
	for i in GoodsConfig.RECIPES.size():
		focus.append(0)
	focus[plate] = GoodsConfig.FOCUS_MAX
	for level in [1, 16, 21, 25]:
		var active := GoodsConfig.recipes_at("armorer", level)
		assert_eq(GoodsConfig.focused_cycles_per_hour(plate, level, focus),
			GoodsConfig.cycles_per_hour(plate, level) * active.size(), "poziom %d: cała moc na zbroje płytowe" % level)
		for r in active:
			if r != plate:
				assert_eq(GoodsConfig.focused_cycles_per_hour(r, level, focus), 0, "inne pancerze stoją")
	# każdy podział mieści się w mocy budynku: suma udziałów najwyżej tyle przepisów, ile czynnych
	var rng := RandomNumberGenerator.new()
	rng.seed = 981
	for trial in 200:
		var w: Array[int] = []
		for i in GoodsConfig.RECIPES.size():
			w.append(rng.randi_range(0, GoodsConfig.FOCUS_MAX))
		for producer: String in GoodsConfig.PRODUCERS:
			for level in [1, 3, 11, 16, 21]:
				var active := GoodsConfig.recipes_at(producer, level)
				var used := 0.0
				for r in active:
					used += float(GoodsConfig.focused_cycles_per_hour(r, level, w)) / GoodsConfig.cycles_per_hour(r, level)
				assert_true(used <= active.size() + 0.0001, "%s %d: najwyżej moc budynku" % [producer, level])
	# budynek z jednym przepisem nie zależy od wag
	focus[_recipe("hunter", G.RAW_HIDE)] = 0
	assert_eq(GoodsConfig.focused_cycles_per_hour(_recipe("hunter", G.RAW_HIDE), 1, focus),
		GoodsConfig.cycles_per_hour(_recipe("hunter", G.RAW_HIDE), 1), "Chata łowczego bez skupienia")
	# wszystkie wagi 0: budynek stoi
	for r in GoodsConfig.recipes_of("armorer"):
		focus[r] = 0
	assert_eq(GoodsConfig.focused_cycles_per_hour(plate, 1, focus), 0, "same zera: stoi")
	return true


func test_advance_follows_focus_and_is_deterministic() -> bool:
	var grid := _castle()
	_put(grid, K.ARMORER, 1)
	var producers := Goods.producers(grid)
	var run := func(focused: bool) -> Goods:
		var g := Goods.new(T0)
		g.amounts[G.IRON] = 1000
		g.amounts[G.LEATHER] = 1000
		if focused:
			g.set_focus(_recipe("armorer", G.CHAIN_MAIL), 0)
			g.set_focus(_recipe("armorer", G.PLATE_ARMOR), GoodsConfig.FOCUS_MAX)
		g.update(T0 + 10 * HOUR, producers, _rich_economy())
		return g
	var even: Goods = run.call(false)
	var focused: Goods = run.call(true)
	assert_eq(even.amounts[G.PLATE_ARMOR], even.amounts[G.CHAIN_MAIL], "równo: tyle samo obu")
	assert_eq(focused.amounts[G.CHAIN_MAIL], 0, "kolczugi stoją")
	assert_eq(focused.amounts[G.PLATE_ARMOR], 2 * even.amounts[G.PLATE_ARMOR], "zbroje płytowe ×2 (dwa przepisy)")
	var again: Goods = run.call(true)
	assert_eq(again.amounts, focused.amounts, "te same wagi, ten sam wynik")
	return true


func test_save_and_load_weights() -> bool:
	var g := Goods.new(T0)
	g.set_focus(3, 9)
	assert_eq(g.focus[3], GoodsConfig.FOCUS_MAX, "waga przycięta do maksimum")
	g.set_focus(4, -2)
	assert_eq(g.focus[4], 0, "waga nie poniżej 0")
	var loaded := Goods.new(T0)
	loaded.load_data(g.save_data())
	assert_eq(loaded.focus, g.focus, "wagi po wczytaniu")
	var old := g.save_data()
	old.erase("focus")
	var legacy := Goods.new(T0)
	legacy.load_data(old)
	assert_eq(legacy.focus, Goods.new(T0).focus, "zapis sprzed #981: równe wagi")
	var bad := g.save_data()
	bad["focus"] = [99, -5]
	legacy.load_data(bad)
	assert_eq(legacy.focus[0], GoodsConfig.FOCUS_MAX, "zła waga z zapisu przycięta")
	assert_eq(legacy.focus[1], 0, "ujemna waga z zapisu to 0")
	g.reset_focus("bowstring")
	assert_true(StatsPanel.is_even(g, GoodsConfig.recipes_of("bowstring")), "Równo: wagi wytwórcy równe")
	return true


func test_categories_cover_focus_producers() -> bool:
	var seen := {}
	for k in range(1, StatsPanel.SUB_PRODUCERS.size()):
		for producer: String in StatsPanel.SUB_PRODUCERS[k] as Array:
			assert_true(GoodsConfig.has_focus(producer), "%s ma kilka przepisów" % producer)
			assert_true(not seen.has(producer), "%s w jednej kategorii" % producer)
			seen[producer] = true
	for producer: String in GoodsConfig.PRODUCERS:
		assert_eq(seen.has(producer), GoodsConfig.has_focus(producer), "%s w kategorii, gdy ma kilka przepisów" % producer)
	assert_eq(StatsPanel.SUB_PRODUCERS.size(), StatsPanel.SUB_LABELS.size(), "lista na każdą podzakładkę")
	return true


func test_production_rows() -> bool:
	var grid := _castle()
	var goods := Goods.new(T0)
	assert_true(StatsPanel.production_rows(grid, goods, StatsPanel.Sub.GENERAL).is_empty(), "bez wytwórców pusto")
	_put(grid, K.BOWSTRING, 1)
	_put(grid, K.HUNTER, 1)
	var general := StatsPanel.production_rows(grid, goods, StatsPanel.Sub.GENERAL)
	assert_eq(general.size(), 1, "Chata łowczego ma jeden przepis, Cięciwiarz dwa")
	assert_eq(general[0][2], GoodsConfig.PRODUCER_NAMES["bowstring"], "wiersz Cięciwiarza")
	assert_eq(general[0][5], StatsPanel.EVEN_NOTE, "równo")
	assert_eq(int(general[0][7]), StatsPanel.RowControl.NONE, "bez przycisku Równo, gdy równo")
	var archery := StatsPanel.production_rows(grid, goods, StatsPanel.Sub.ARCHERY)
	assert_eq(archery.size(), 3, "nagłówek i dwa przepisy")
	var flax := _recipe("bowstring", G.BOWSTRING) + 1
	assert_eq(archery[2][2], "%s (%s)" % [GoodsConfig.NAMES[G.BOWSTRING], GoodsConfig.NAMES[G.FLAX]],
		"ten sam towar z różnych wejść ma wejście w nawiasie")
	assert_eq(int(archery[2][7]), StatsPanel.RowControl.FOCUS, "przyciski −/+")
	assert_eq(int(archery[2][8]), flax, "przepis z lnu")
	assert_eq(archery[2][5], "50%", "połowa mocy")
	assert_true(StatsPanel.production_rows(grid, goods, StatsPanel.Sub.WEAPONS).is_empty(), "Broń pusta")
	goods.set_focus(flax, GoodsConfig.FOCUS_MAX)
	general = StatsPanel.production_rows(grid, goods, StatsPanel.Sub.GENERAL)
	assert_eq(general[0][5], StatsPanel.FOCUS_NOTE % archery[2][2], "skupienie na cięciwie z lnu")
	assert_eq(int(general[0][7]), StatsPanel.RowControl.RESET, "przycisk Równo")
	archery = StatsPanel.production_rows(grid, goods, StatsPanel.Sub.ARCHERY)
	assert_eq(archery[2][5], "66%", "4 z 6 wag, w dół")
	assert_eq(archery[2][4], "%d/h" % goods.cycles_per_hour(flax, Goods.producers(grid)), "tempo z wagami")
	# waga zablokowanego przepisu (łuk refleksyjny od poziomu 3) nie robi skupienia
	var reflex := _recipe("bowyer", G.REFLEX_BOW)
	goods.set_focus(reflex, 0)
	var bowyer_active := GoodsConfig.recipes_at("bowyer", 1)
	assert_eq(bowyer_active, [reflex - 1] as Array[int], "Łukmistrz 1: tylko łuki")
	assert_true(StatsPanel.is_even(goods, bowyer_active), "zablokowany przepis z inną wagą nie robi skupienia")
	# przepisy z wyższego progu poziomu pojawiają się dopiero z poziomem
	var grid2 := _castle()
	_put(grid2, K.BOWYER, 1)
	var tips := StatsPanel.production_rows(grid2, goods, StatsPanel.Sub.GENERAL)
	assert_eq(tips.size(), 1, "Łukmistrz 1 ma jeden czynny przepis: w Ogólnych sama wskazówka")
	assert_eq(tips[0][2], StatsPanel.UNLOCK_TIP, "wskazówka o poziomie budynku")
	return true


func test_unlock_tip_shows_building_level() -> bool:
	var goods := Goods.new(T0)
	# Łukmistrz 1: jeden przepis bez przycisków i próg łuku refleksyjnego
	var grid := _castle()
	_put(grid, K.BOWYER, 1)
	var rows := StatsPanel.production_rows(grid, goods, StatsPanel.Sub.ARCHERY)
	assert_eq(rows.size(), 3, "nagłówek, łuk i wskazówka")
	assert_eq(int(rows[1][7]), StatsPanel.RowControl.NONE, "jeden przepis bez −/+")
	assert_eq(rows[2][2], "Od poz. 3: %s" % GoodsConfig.NAMES[G.REFLEX_BOW], "próg Łukmistrza")
	assert_eq(int(rows[2][7]), StatsPanel.RowControl.NONE, "wskazówka bez przycisków")
	# Kuźnia: próg epoki IV do poziomu 15, od 16 nic, bo epoka V jest zamknięta; liczy się najwyższy budynek
	assert_eq(StatsPanel.next_unlock_level({"forge": [11, 15] as Array[int]}, "forge"), 16, "Kuźnia III.5")
	assert_eq(StatsPanel.next_unlock_level({"forge": [11, 16] as Array[int]}, "forge"),
		21 if Ages.OPEN_COUNT > 4 else 0, "Kuźnia IV.1")
	assert_eq(StatsPanel.next_unlock_level({"fletcher": [10] as Array[int]}, "fletcher"), 11, "najbliższy próg")
	assert_eq(StatsPanel.next_unlock_level({}, "forge"), 0, "bez budynku bez wskazówki")
	assert_eq(StatsPanel.unlock_text("forge", 16), "Od poz. IV.1: %s, %s, %s" % [GoodsConfig.NAMES[G.IRON_AXE],
		GoodsConfig.NAMES[G.PIKE], GoodsConfig.NAMES[G.IRON_BUCKLER]], "wszystkie wyroby progu")
	return true


## Wskazówki mieszczą się w wierszu po polsku i po angielsku.
func test_unlock_tips_fit_row() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2(Vector2.ZERO, VIEW))
	var room := StatsPanel.row_rect(0, b.x, b.y, StatsPanel.Tab.PRODUCTION).size.x - StatsPanel.LABEL_X
	Lang.load_translations()
	var server_locale := TranslationServer.get_locale()
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		TranslationServer.set_locale(locale)
		var texts: Array[String] = [Lang.t(StatsPanel.UNLOCK_TIP)]
		for row: Array in GoodsConfig.RECIPES:
			if int(row[1]) > 1:
				texts.append(StatsPanel.unlock_text(row[0] as String, int(row[1])))
		for text in texts:
			assert_true(Lang.has_en(StatsPanel.UNLOCK_TIP) and Lang.has_en(StatsPanel.UNLOCK_NOTE), "EN wskazówek")
			assert_true(PixelFont.text_width(text) <= room, "%s: „%s” %d w %d px" % [locale, text,
				PixelFont.text_width(text), int(room)])
	Lang.locale = "pl"
	TranslationServer.set_locale(server_locale)
	return true


func test_production_tab_layout_and_touch() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2(Vector2.ZERO, VIEW))
	var box := StatsPanel.panel_rect(VIEW, b.x, b.y)
	var inner := box.grow(-PixelUi.PANEL_BORDER)
	var tab := StatsPanel.Tab.PRODUCTION
	var prev := Rect2()
	for k in StatsPanel.SUB_LABELS.size():
		var s := StatsPanel.sub_rect(k, b.x)
		assert_true(s.size.y >= 12, "podzakładka co najmniej 12 px")
		assert_true(inner.encloses(s), "podzakładka w panelu")
		assert_true(not s.intersects(prev), "podzakładki obok siebie")
		assert_true(s.end.x < StatsPanel.up_rect(b.y).position.x, "przed strzałkami")
		assert_eq(StatsPanel.target_at(s.get_center(), VIEW, b.x, b.y, tab), StatsPanel.SUB_TARGET + k, "dotknięcie")
		prev = s
	var shown := StatsPanel.visible_rows(VIEW, tab)
	assert_true(shown >= 5, "co najmniej 5 wierszy Produkcji")
	assert_true(StatsPanel.row_rect(0, b.x, b.y, tab).position.y >= prev.end.y, "lista pod podzakładkami")
	for i in shown:
		assert_true(inner.encloses(StatsPanel.row_rect(i, b.x, b.y, tab)), "wiersz %d w panelu" % i)
	var row := StatsPanel.row_rect(0, b.x, b.y, tab)
	var minus := StatsPanel.control_rect(row, StatsPanel.RowControl.FOCUS, 0)
	var plus := StatsPanel.control_rect(row, StatsPanel.RowControl.FOCUS, 1)
	var reset := StatsPanel.control_rect(row, StatsPanel.RowControl.RESET, 0)
	for r: Rect2 in [minus, plus, reset]:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel co najmniej 12×12")
		assert_true(row.encloses(r), "przycisk w wierszu")
	assert_true(not minus.intersects(plus), "−/+ osobno")
	assert_true(row.position.x + StatsPanel.SHARE_X + PixelFont.text_width("100%") <= row.end.x, "udział w wierszu")
	var list: Array = [StatsPanel.header("Kuźnia"), StatsPanel.row(StatsPanel.Icon.GOOD, G.SWORD, "Miecz")]
	list[1][7] = StatsPanel.RowControl.FOCUS
	list[1][8] = 22
	var r1 := StatsPanel.row_rect(1, b.x, b.y, tab)
	assert_eq(StatsPanel.target_at(StatsPanel.control_rect(r1, StatsPanel.RowControl.FOCUS, 1).get_center(), VIEW, b.x,
		b.y, tab, list, 0), StatsPanel.ROW_TARGET + 3, "plus w wierszu 1")
	assert_eq(StatsPanel.target_at(StatsPanel.control_rect(row, StatsPanel.RowControl.FOCUS, 1).get_center(), VIEW,
		b.x, b.y, tab, list, 0), StatsPanel.Target.NONE, "nagłówek bez przycisków")
	# Ogólne: nazwa wytwórcy przed dopiskiem, a „skupienie: <najdłuższy wyrób>” przed przyciskiem Równo
	var reset_x := int(reset.position.x - row.position.x) - 2
	for producer: String in GoodsConfig.PRODUCERS:
		if not GoodsConfig.has_focus(producer):
			continue
		assert_true(StatsPanel.LABEL_X + PixelFont.text_width(GoodsConfig.PRODUCER_NAMES[producer] as String) + 2
			<= StatsPanel.GENERAL_NOTE_X, "%s przed dopiskiem" % producer)
		var active := GoodsConfig.recipes_of(producer)
		for recipe in active:
			var note := StatsPanel.FOCUS_NOTE % StatsPanel.recipe_label(recipe, active)
			assert_true(StatsPanel.GENERAL_NOTE_X + PixelFont.text_width(note) <= reset_x, "„%s” przed Równo" % note)
	# najdłuższe napisy przepisów mieszczą się przed kolumną wartości
	for producer: String in GoodsConfig.PRODUCERS:
		var active := GoodsConfig.recipes_at(producer, GoodsConfig.LEVEL_PERCENT.size())
		for recipe in active:
			var label := StatsPanel.recipe_label(recipe, active)
			var item := StatsPanel.row(StatsPanel.Icon.GOOD, 0, label, "999/h", "100%")
			item[7] = StatsPanel.RowControl.FOCUS
			assert_eq(StatsPanel.label_text(item), label, "%s mieści się bez przycięcia" % label)
	return true


func test_panel_emits_focus_signals() -> bool:
	var panel := StatsPanel.new()
	var grid := _castle()
	_put(grid, K.BOWSTRING, 1)
	var goods := Goods.new(T0)
	var tabs: Array = [[], [], [], []]
	tabs[StatsPanel.Tab.PRODUCTION] = [StatsPanel.production_rows(grid, goods, StatsPanel.Sub.GENERAL),
		[], [], StatsPanel.production_rows(grid, goods, StatsPanel.Sub.ARCHERY)]
	panel.set_rows(tabs)
	var got: Array = []
	panel.focus_changed.connect(func(recipe: int, value: int) -> void: got.append([recipe, value]))
	panel.focus_reset.connect(func(producer: String) -> void: got.append([producer]))
	panel._activate(StatsPanel.Target.PRODUCTION)
	panel._activate(StatsPanel.SUB_TARGET + StatsPanel.Sub.ARCHERY)
	assert_eq(panel.rows().size(), 3, "lista Strzelectwa")
	panel._activate(StatsPanel.ROW_TARGET + 2 * 1 + 1)
	panel._activate(StatsPanel.ROW_TARGET + 2 * 2)
	panel._activate(StatsPanel.ROW_TARGET + 2 * 0)
	var sinew := _recipe("bowstring", G.BOWSTRING)
	assert_eq(got, [[sinew, GoodsConfig.FOCUS_DEFAULT + 1], [sinew + 1, GoodsConfig.FOCUS_DEFAULT - 1]],
		"plus i minus; nagłówek nic nie wysyła")
	panel.free()
	return true
