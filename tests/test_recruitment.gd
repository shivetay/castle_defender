extends TestCase
## Rekrutacja (#89): koszt w surowcach i towarach, kolejki w budynkach klas, szkolenie w czasie
## (także offline), limit armii, globalny ekran Wojsko i ekran budynku, zapis.

const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const G := GoodsConfig.Good
const VIEW := Vector2(320, 180)


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek z Dworem 5, dwiema Strzelnicami i Koszarami; bogata gospodarka i pełna zbrojownia.
func _castle() -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var range_a := grid.place_kind(_free_cell(grid, K.ARCHERY_RANGE), K.ARCHERY_RANGE, 1)
	var range_b := grid.place_kind(_free_cell(grid, K.ARCHERY_RANGE), K.ARCHERY_RANGE, 1)
	var barracks := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1000
	var goods := Goods.new(T0)
	for good in GoodsConfig.count():
		goods.amounts[good] = 500
	var r := Research.new()
	for code in TechTree.codes():
		r.done[code] = true
	return {"grid": grid, "e": e, "goods": goods, "r": r, "range_a": range_a, "range_b": range_b,
			"barracks": barracks}


## Kryterium #89: bez towaru nie da się zacząć szkolenia.
func test_no_goods_no_training() -> bool:
	var c := _castle()
	var goods: Goods = c["goods"]
	var e: Economy = c["e"]
	goods.amounts[G.BOW] = 0
	var rec := Recruitment.new()
	var food := e.amounts[EconomyConfig.Res.FOOD]
	assert_eq(rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, c["grid"], e, goods, c["r"], 0, T0), Recruitment.Result.NO_GOODS,
			"Łucznik bez łuku")
	assert_eq(rec.orders.size(), 0, "nic w kolejce")
	assert_eq(e.amounts[EconomyConfig.Res.FOOD], food, "żywność nie zeszła")
	assert_eq(goods.amounts[G.ARROW], 500, "strzały nie zeszły")
	assert_eq(RecruitPanel.missing_text(U.ARCHER, goods), "Brak: Łuk (Łukmistrz)", "brak z budynkiem, który go robi")
	return true


func test_training_spends_cost_and_finishes_in_time() -> bool:
	var c := _castle()
	var goods: Goods = c["goods"]
	var e: Economy = c["e"]
	var rec := Recruitment.new()
	assert_eq(rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, c["grid"], e, goods, c["r"], 0, T0), Recruitment.Result.OK, "start")
	assert_eq(goods.amounts[G.BOW], 499, "łuk zszedł")
	assert_eq(goods.amounts[G.ARROW], 470, "30 strzał zeszło (#862)")
	assert_eq(e.amounts[EconomyConfig.Res.FOOD], 985, "15 żywności zeszło (#862)")
	assert_eq(rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, c["grid"], e, goods, c["r"], 0, T0), Recruitment.Result.OK, "drugi w kolejce")
	var t := RecruitmentConfig.supplied_ms(RecruitmentConfig.train_ms(U.ARCHER, 1), c["r"] as Research)
	assert_eq(rec.update(T0 + t - 1), [] as Array[int], "jeszcze trwa")
	assert_eq(rec.update(T0 + t), [U.ARCHER] as Array[int], "pierwszy wyszkolony")
	assert_eq(rec.army_of(U.ARCHER), 1, "w armii")
	# drugi zaczyna się w chwili końca pierwszego, także gdy gra wraca po długiej nieobecności
	assert_eq(rec.update(T0 + 100 * t), [U.ARCHER] as Array[int], "drugi po nieobecności")
	assert_eq(rec.army_of(U.ARCHER), 2, "dwóch łuczników")
	return true


## Kryterium #119: jednostkę da się zrekrutować tylko w budynku swojej klasy.
func test_only_in_building_of_its_class() -> bool:
	var c := _castle()
	var rec := Recruitment.new()
	assert_eq(rec.start(U.ARCHER, c["barracks"], Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0),
			Recruitment.Result.NO_BUILDING, "Łucznik nie w Kwaterach")
	assert_eq(rec.start(U.AXE_WARRIOR, c["barracks"], Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0),
			Recruitment.Result.OK, "Topornik w Kwaterach")
	assert_eq(rec.start(U.RIDER, 0, Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0), Recruitment.Result.NO_BUILDING,
			"bez Masztalni nie ma Jeźdźca")
	return true


func test_availability_reasons() -> bool:
	var c := _castle()
	var rec := Recruitment.new()
	var none := Research.new()
	assert_eq(rec.availability(U.SHIELDBEARER, c["grid"], none, 0), Recruitment.Result.NEEDS_TECH, "Tarczownik bez A21")
	assert_eq(rec.availability(U.SPEARMAN, c["grid"], c["r"], 0), Recruitment.Result.WRONG_AGE, "Włócznik w epoce II")
	assert_eq(rec.availability(U.TRACKER, c["grid"], c["r"], 0), Recruitment.Result.NO_BUILDING, "Tropiciel: brak Stanicy zwiadu")
	assert_eq(rec.availability(U.AXE_WARRIOR, c["grid"], none, 0), Recruitment.Result.OK, "Topornik od razu")
	assert_eq(RecruitPanel.state_text(rec, U.SHIELDBEARER, c["grid"], none, 0), "zbadaj A21", "powód na ekranie")
	return true


## Globalny ekran Wojsko: szkolenie trafia do budynku z najkrótszą kolejką (przy remisie niższe id).
func test_global_training_picks_shortest_queue() -> bool:
	var c := _castle()
	var rec := Recruitment.new()
	var a: int = c["range_a"]
	var b: int = c["range_b"]
	assert_eq(rec.start_any(U.ARCHER, Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0), Recruitment.Result.OK, "1")
	assert_eq(rec.last_building, mini(a, b), "remis: niższe id")
	rec.start_any(U.ARCHER, Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0)
	assert_eq(rec.last_building, maxi(a, b), "drugi do pustej kolejki")
	assert_eq(rec.queue_of(a).size(), 1, "kolejki wyrównane")
	assert_eq(rec.queue_of(b).size(), 1, "kolejki wyrównane")
	# Strzelnice poziom 1 mieszczą po 2 w kolejce: łącznie 4, piąty się nie zmieści
	for i in 2:
		rec.start_any(U.ARCHER, Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0)
	assert_eq(rec.start_any(U.ARCHER, Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0), Recruitment.Result.QUEUE_FULL,
			"obie kolejki pełne")
	return true


func test_army_limit_counts_training_units() -> bool:
	var c := _castle()
	var grid: BuildGrid = c["grid"]
	var rec := Recruitment.new()
	var limit := Recruitment.army_limit(grid)
	assert_eq(limit, RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE[0] * 5 + RecruitmentConfig.ARMY_PER_LEVEL[K.BARRACKS]
			+ 2 * RecruitmentConfig.ARMY_PER_LEVEL[K.ARCHERY_RANGE], "Dwór 5, Kwatery 1 i dwa Place łucznicze 1")
	# Rybak daje żywność na całą armię (#214), więc test sprawdza sam limit miejsc (od #105 każda jednostka je)
	grid.place_kind(_free_cell(grid, K.FISHER), K.FISHER, 5)
	assert_true(Recruitment.upkeep_limit(grid, c["r"]) >= limit, "żywności na całą armię")
	var left := limit - 1
	while left > 0:
		rec.add_squad(U.PEASANT, mini(left, RecruitmentConfig.SQUAD_SIZE))
		left -= RecruitmentConfig.SQUAD_SIZE
	assert_eq(rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, grid, c["e"], c["goods"], c["r"], 0, T0), Recruitment.Result.OK, "ostatnie miejsce")
	assert_eq(rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, grid, c["e"], c["goods"], c["r"], 0, T0), Recruitment.Result.ARMY_FULL,
			"limit liczy też szkolonych")
	return true


func test_higher_level_trains_faster_and_more() -> bool:
	assert_true(RecruitmentConfig.train_ms(U.ARCHER, 5) < RecruitmentConfig.train_ms(U.ARCHER, 1), "szybciej")
	assert_true(RecruitmentConfig.training_slots(5) > RecruitmentConfig.training_slots(1), "dłuższa kolejka")
	return true


func test_demolished_building_drops_its_queue() -> bool:
	var c := _castle()
	var rec := Recruitment.new()
	rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0)
	rec.drop_building(c["range_a"])
	assert_eq(rec.orders.size(), 0, "kolejka rozebranego budynku znika")
	return true


func test_save_round_trip_and_migration() -> bool:
	var c := _castle()
	var grid: BuildGrid = c["grid"]
	var rec := Recruitment.new()
	rec.add_squad(U.AXE_WARRIOR, 3)
	rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, grid, c["e"], c["goods"], c["r"], 0, T0)
	rec.start(U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, grid, c["e"], c["goods"], c["r"], 0, T0)
	var d := SaveGame.to_dict(1337, grid, c["e"], BuildQueue.new(), c["r"], c["goods"], rec)
	var s := SaveGame.from_dict(JSON.parse_string(JSON.stringify(d)) as Dictionary, T0)
	assert_true(s != null, "zapis czytelny")
	if s != null:
		assert_eq(s.recruitment.save_data(), rec.save_data(), "armia i kolejki po odczycie")
	var v3 := d.duplicate(true)
	v3["version"] = 3
	v3.erase("recruitment")
	var old := SaveGame.from_dict(v3, T0)
	assert_true(old != null and old.recruitment.army_size() == 0 and old.recruitment.orders.is_empty(), "wersja 3 → pusta armia")
	return true


func test_panel_modes_and_layout() -> bool:
	assert_eq(RecruitPanel.units_for(-1).size(), UnitTypes.count(), "globalnie wszystkie jednostki")
	assert_eq(RecruitPanel.units_for(K.BARRACKS), [U.PEASANT, U.AXE_WARRIOR, U.MERCENARY, U.JAVELINEER, U.SPEARMAN,
			U.DIGGER, U.BUCKLER_SWORDSMAN, U.HAJDUK, U.VOLTIGEUR, U.CARPENTER, U.LADDERMAN] as Array[int],
			"Kwatery: lekka piechota i ludzie-inżynierowie (Puklerznik #468; Cieśla, Drabiniarz, #105; Drab #623; Hajduk #961; Woltyżer #1087); machiny"
			+ " od #662 w Warsztacie oblężniczym")
	assert_eq(RecruitPanel.units_for(K.STABLE), [U.RIDER, U.LANCER, U.KNIGHT, U.HUSSAR, U.CUIRASSIER, U.WAGON, U.MOUNTED_CROSSBOWMAN, U.REITER, U.DRAGOON, U.UHLAN] as Array[int],
			"Masztalnia: konnica i Wóz (Rycerz #469, Strzelec konny #624, Husarz #1254, Rajtar #965, Dragon #1255, Ułan i Kirasjer #1088)")
	assert_true(not RecruitPanel.recruits(K.MANOR), "Dwór nie szkoli")
	assert_true(RecruitPanel.recruits(K.TAR_KILN), "Smolarnia szkoli Żagwiarza")
	var b := Hud.content_bounds(VIEW, Rect2())
	# widok wszystkich jednostek ma zakładki epok (#105): każda epoka mieści się w 3 kolumnach i MAX_ROWS rzędach
	var all_units := RecruitPanel.units_for(-1)
	var per_era := 0
	for era in RecruitPanel.era_count(5):
		var list := RecruitPanel.of_era(all_units, era)
		per_era += list.size()
		var tiles := RecruitPanel.tile_rects(b.x, b.y, list.size())
		assert_eq(RecruitPanel.tile_cols(list.size()), RecruitPanel.TILE_COLS, "epoka %d: 3 kolumny" % (era + 1))
		for i in tiles.size():
			assert_true(tiles[i].size.y >= 12 and tiles[i].size.x >= 12, "kafelek ≥ 12×12")
			assert_true(tiles[i].end.y <= RecruitPanel.DETAIL_Y, "kafelki nad szczegółami")
			var name_w := PixelFont.text_width(UnitTypes.SHORT_NAMES[list[i]])
			var count := RecruitPanel.tile_count_text(99, 9, name_w, int(tiles[i].size.x) - 11)
			assert_true(9 + name_w + 2 + PixelFont.text_width(count) <= tiles[i].size.x - 2,
					"„%s” mieści się na kafelku" % UnitTypes.SHORT_NAMES[list[i]])
	assert_eq(per_era, UnitTypes.count(), "każda jednostka jest w zakładce swojej epoki")
	assert_eq(RecruitPanel.era_count(0), 1, "epoka I: jedna zakładka")
	assert_eq(RecruitPanel.era_count(1), 2, "epoka II: zakładki I i II")
	assert_eq(RecruitPanel.era_count(5), 6, "zakładki do epoki VI (od #1087)")
	var eras := RecruitPanel.era_rects(b.y, 4)
	var limit := RecruitPanel.limit_rect(b.x, b.y)
	for i in eras.size():
		var r := eras[i]
		assert_true(r.size.x >= 12 and r.size.y >= 12, "zakładka %d ≥ 12×12" % (i + 1))
		assert_true(r.position.x >= b.x and r.end.x <= b.y, "zakładka w obszarze treści, z dala od krawędzi")
		assert_true(r.end.y <= RecruitPanel.GRID_Y and not r.intersects(limit), "zakładka nad kafelkami, obok licznika")
		assert_true(PixelFont.text_width(RecruitPanel.ERA_LABELS[i]) + 2 <= r.size.x, "napis zakładki się mieści")
		assert_eq(RecruitPanel.target_at(r.get_center(), VIEW, b.x, b.y, 3, 0, 4), RecruitPanel.Target.ERA + i, "dotyk zakładki")
	var strength := RecruitPanel.strength_pos(b.x, eras[0].position.x - RecruitPanel.GAP, "⚔ 9999")
	assert_true(strength.x >= 0, "siła mieści się przed zakładkami")
	var tiles := RecruitPanel.tile_rects(b.x, b.y, RecruitPanel.of_era(all_units, 0).size())
	var three := RecruitPanel.tile_rects(b.x, b.y, 3)
	for unit in UnitTypes.count():
		assert_true(9 + PixelFont.text_width(UnitTypes.SHORT_NAMES[unit] + " 99+9") <= three[0].size.x,
				"„%s 99+9” mieści się na kafelku budynku" % UnitTypes.SHORT_NAMES[unit])
	assert_eq(RecruitPanel.tile_cols(20), 4, "ponad 15 kafelków: 4 kolumny")
	assert_eq(RecruitPanel.tile_cols(3), 3, "budynek: 3 kolumny")
	assert_eq(RecruitPanel.tile_count_text(5, 2, 20, 60), "5+2", "szeroki kafelek: ze szkolonymi")
	assert_eq(RecruitPanel.tile_count_text(5, 2, 55, 60), "5", "wąski: sami wyszkoleni")
	assert_true(RecruitPanel.DETAIL_Y + RecruitPanel.DETAIL_LINES * (PixelFont.LINE + 2) <= Hud.row_y(VIEW),
			"szczegóły nad przyciskami")
	var T := RecruitPanel.Target
	var n := tiles.size()
	assert_eq(RecruitPanel.target_at(tiles[n - 1].get_center(), VIEW, b.x, b.y, n), T.TILE + n - 1, "ostatni kafelek")
	assert_eq(RecruitPanel.target_at(RecruitPanel.train_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y, n), T.TRAIN, "Szkol")
	return true


## Szkolenie idzie przez Wojsko w kolumnie (#770): karta budynku wojskowego to Ulepsz, Rozbierz i Zamknij.
func test_hud_army_button_and_card_without_recruit() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var army := Hud.column_rect(b.y, Hud.column_targets(false).find(Hud.Target.ARMY), true)
	assert_eq(Hud.target_at(army.get_center(), VIEW, b.x, b.y, false, false), Hud.Target.ARMY, "Wojsko w kolumnie")
	assert_true(not Hud.card_buttons().has(Hud.CardButton.GENERALS), "zwykła karta bez rekrutacji")
	var plain := Hud.card_rects(VIEW)
	assert_true(plain[0].position.x >= b.x and plain[-1].end.x <= b.y, "karta mieści się na 320 px")
	assert_eq(Hud.target_at(plain[2].get_center(), VIEW, b.x, b.y, false, true), Hud.Target.CARD + Hud.CardButton.CLOSE,
			"zwykła karta: trzeci to Zamknij")
	return true


## Oddział ma jeden rodzaj jednostek; nowa jednostka trafia do wskazanego oddziału albo do nowego.
func test_training_into_existing_or_new_squad() -> bool:
	var c := _castle()
	var rec := Recruitment.new()
	var args: Array = [c["grid"], c["e"], c["goods"], c["r"], 0, T0]
	assert_eq(rec.callv("start", [U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD] + args), Recruitment.Result.OK, "nowy oddział")
	var first := rec.last_squad
	assert_eq(rec.squads.size(), 1, "jeden oddział")
	assert_eq(rec.callv("start", [U.ARCHER, c["range_b"], first] + args), Recruitment.Result.OK, "do istniejącego")
	assert_eq(rec.squads.size(), 1, "dalej jeden oddział")
	assert_eq(rec.pending_for(first), 2, "dwóch w drodze do oddziału")
	assert_eq(rec.callv("start", [U.AXE_WARRIOR, c["barracks"], first] + args), Recruitment.Result.WRONG_SQUAD,
			"Topornik nie wejdzie do oddziału łuczników")
	rec.update(T0 + 10 * RecruitmentConfig.train_ms(U.ARCHER, 1))
	assert_eq(rec.squad(first).count, 2, "obaj łucznicy w tym samym oddziale")
	assert_eq(rec.default_squad(U.ARCHER), first, "domyślnie oddział z wolnym miejscem")
	assert_eq(rec.default_squad(U.RIDER), Recruitment.NEW_SQUAD, "bez oddziału: nowy")
	return true


## Rozmiar oddziału liczy też jednostki w szkoleniu.
func test_squad_size_limit() -> bool:
	var c := _castle()
	var rec := Recruitment.new()
	var full := rec.add_squad(U.ARCHER, RecruitmentConfig.SQUAD_SIZE - 1)
	var args: Array = [c["grid"], c["e"], c["goods"], c["r"], 0, T0]
	assert_eq(rec.free_in_squad(full), 1, "jedno wolne miejsce")
	assert_eq(rec.callv("start", [U.ARCHER, c["range_a"], full] + args), Recruitment.Result.OK, "ostatnie miejsce")
	assert_eq(rec.free_in_squad(full), 0, "zajęte przez szkolonego")
	assert_eq(rec.callv("start", [U.ARCHER, c["range_b"], full] + args), Recruitment.Result.SQUAD_FULL, "oddział pełny")
	assert_eq(rec.default_squad(U.ARCHER), Recruitment.NEW_SQUAD, "pełny oddział: domyślnie nowy")
	assert_eq(RecruitPanel.squad_label(rec, U.ARCHER, full), "1: 10/10", "napis z jednostkami w szkoleniu")
	return true


## Globalny limit: ile zamek może utrzymać, z wolnymi miejscami po odjęciu szkolonych.
func test_free_army_counts_training() -> bool:
	var c := _castle()
	var grid: BuildGrid = c["grid"]
	var rec := Recruitment.new()
	var limit := Recruitment.army_limit(grid)
	assert_eq(rec.free_army(grid), limit, "pusta armia: cały limit wolny")
	rec.add_squad(U.AXE_WARRIOR, 5)
	rec.callv("start", [U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, grid, c["e"], c["goods"], c["r"], 0, T0])
	assert_eq(rec.free_army(grid), limit - 6, "5 w armii i 1 w szkoleniu")
	return true


## Polegli czekający na serwer (`held`) zajmują miejsca w armii do rozliczenia, bo zapis zamku wysyła ich jeszcze
## w oddziałach: szkolenie w ich miejsce w trakcie weryfikacji ataku dawało `army_over_limit` (LEKCJE, L33).
func test_unsettled_losses_keep_army_places() -> bool:
	var c := _castle()
	var grid: BuildGrid = c["grid"]
	var rec := Recruitment.new()
	var limit := Recruitment.army_limit(grid)
	var ids: Array[int] = []
	var alive: Array[int] = []
	while rec.army_size() < limit - 1:
		ids.append(rec.add_squad(U.AXE_WARRIOR, mini(RecruitmentConfig.SQUAD_SIZE, limit - 1 - rec.army_size())))
		alive.append(1)
	rec.apply_losses_held("atak", ids, alive, T0)
	var args := [c["range_a"], Recruitment.NEW_SQUAD, grid, c["e"], c["goods"], c["r"], 0, T0]
	assert_eq(rec.free_army(grid), 1, "wolne tylko miejsce sprzed ataku")
	assert_eq(rec.callv("start", [U.ARCHER] + args), Recruitment.Result.OK, "jedno wolne miejsce")
	assert_eq(rec.callv("start", [U.ARCHER] + args), Recruitment.Result.LOSSES_PENDING, "miejsca poległych czekają na serwer")
	var sent := Recruitment.server_data(rec.save_data())
	var total := (sent["orders"] as Array).size()
	for s: Variant in sent["squads"] as Array:
		total += int((s as Array)[2])
	assert_eq(total, limit, "zapis zamku mieści się w limicie serwera")
	var applied: Array = []
	for h in rec.held:
		applied.append([h["attack"], h["squad"], h["n"]])
	rec.settle_losses(applied)
	assert_eq(rec.free_army(grid), limit - ids.size() - 1, "po rozliczeniu miejsca poległych są wolne")
	assert_eq(rec.callv("start", [U.ARCHER] + args), Recruitment.Result.OK, "szkolenie znowu rusza")
	# stracony namiot medyka nie zajmował miejsca w armii, więc i czekając go nie zajmuje
	var tents := Recruitment.new()
	var tent := tents.add_squad(U.MEDIC_TENT, 1)
	tents.apply_losses_held("atak", [tent] as Array[int], [0] as Array[int], T0)
	assert_eq(tents.free_army(grid), limit, "namiot poza limitem armii")
	return true


func test_empty_squad_disappears_with_its_building() -> bool:
	var c := _castle()
	var rec := Recruitment.new()
	rec.callv("start", [U.ARCHER, c["range_a"], Recruitment.NEW_SQUAD, c["grid"], c["e"], c["goods"], c["r"], 0, T0])
	assert_eq(rec.squads.size(), 1, "oddział powstał przy zleceniu")
	rec.drop_building(c["range_a"])
	assert_eq(rec.squads.size(), 0, "pusty oddział bez szkolonych znika")
	return true


func test_squad_picker_layout() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var rects := RecruitPanel.squad_rects(b.x, b.y, 10)
	assert_true(rects.size() >= 4, "mieści się Nowy i co najmniej 3 oddziały")
	for r in rects:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel ≥ 12×12")
		assert_true(r.position.x >= b.x and r.end.x <= b.y, "w granicach treści")
		assert_true(r.end.y <= Hud.row_y(VIEW), "nad przyciskami Szkol i Zamknij")
		assert_true(r.position.y >= RecruitPanel.DETAIL_Y + RecruitPanel.DETAIL_LINES * RecruitPanel.LINE_STEP,
				"pod szczegółami")
		assert_true(PixelFont.text_width("9: 10/10") <= r.size.x - 4, "napis oddziału mieści się")
	# review #156: telefon ze strefą bezpieczną zwęża treść; Nowy i 3 oddziały mieszczą się dalej
	for width: int in [200, 240]:
		var narrow := RecruitPanel.squad_rects(40, 40 + width, 10)
		assert_true(narrow.size() >= 4, "%d px treści: Nowy i co najmniej 3 oddziały" % width)
	# #1299: z Połącz i Podziel na końcu rzędu mieszczą się Nowy i 4 oddziały, przyciski bez nakładania
	var both := RecruitPanel.squad_rects(b.x, b.y, 10, true, true)
	var merge_r := RecruitPanel.merge_rect(b.y)
	var split_r := RecruitPanel.split_rect(b.y, true)
	assert_true(both.size() >= 5, "z Połącz i Podziel: Nowy i co najmniej 4 oddziały")
	assert_true(both[-1].end.x <= split_r.position.x and split_r.end.x <= merge_r.position.x, "bez nakładania")
	assert_true(split_r.position.x >= b.x and merge_r.end.x <= b.y, "przyciski w granicach treści")
	assert_eq(RecruitPanel.split_rect(b.y, false), merge_r, "bez Połącz Podziel stoi na końcu")
	assert_eq(RecruitPanel.target_at(split_r.get_center(), VIEW, b.x, b.y, 13, 2, 0, true, true),
			RecruitPanel.Target.SPLIT, "dotknięcie Podziel")
	assert_eq(RecruitPanel.target_at(merge_r.get_center(), VIEW, b.x, b.y, 13, 2, 0, true, true),
			RecruitPanel.Target.MERGE, "dotknięcie Połącz")
	var rec := Recruitment.new()
	var sq := rec.add_squad(U.ARCHER, 4)
	assert_eq(RecruitPanel.squad_options(rec, U.ARCHER), [Recruitment.NEW_SQUAD, sq] as Array[int], "Nowy i oddział łuczników")
	assert_eq(RecruitPanel.squad_options(rec, U.RIDER), [Recruitment.NEW_SQUAD] as Array[int], "konnica: tylko Nowy")
	assert_eq(RecruitPanel.target_at(rects[1].get_center(), VIEW, b.x, b.y, 13, 2), RecruitPanel.Target.SQUAD + 1,
			"dotknięcie oddziału")
	return true


## Review PR 146: Taran i Kopacz (inżynieria) szkolą się w Koszarach, choć Koszary to budynek
## klasy lekkiej; budynek bierze się z danych jednostki (UnitTypes.building), nie z klasy.
func test_engineering_trains_in_its_building() -> bool:
	var c := _castle()
	var rec := Recruitment.new()
	var args: Array = [c["grid"], c["e"], c["goods"], c["r"], 1, T0]
	assert_eq(rec.callv("start", [U.DIGGER, c["barracks"], Recruitment.NEW_SQUAD] + args), Recruitment.Result.OK,
			"Kopacz w Kwaterach")
	assert_eq(rec.callv("start", [U.RAM, c["barracks"], Recruitment.NEW_SQUAD] + args), Recruitment.Result.NO_BUILDING,
			"Taran już nie w Kwaterach (#662)")
	var grid: BuildGrid = c["grid"]
	var workshop := grid.place_kind(_free_cell(grid, K.SIEGE_WORKSHOP), K.SIEGE_WORKSHOP, 1)
	assert_eq(rec.callv("start", [U.RAM, workshop, Recruitment.NEW_SQUAD] + args), Recruitment.Result.OK,
			"Taran w Warsztacie oblężniczym (epoka II)")
	assert_eq(rec.callv("start", [U.DIGGER, c["range_a"], Recruitment.NEW_SQUAD] + args), Recruitment.Result.NO_BUILDING,
			"Kopacz nie w Strzelnicy")
	return true


## check() mówi to samo co start(), ale niczego nie zmienia (przycisk Szkol gaśnie przy każdej
## przeszkodzie, review #147).
func test_check_matches_start_without_side_effects() -> bool:
	var c := _castle()
	var e: Economy = c["e"]
	var goods: Goods = c["goods"]
	var rec := Recruitment.new()
	assert_eq(rec.check_any(U.ARCHER, Recruitment.NEW_SQUAD, c["grid"], e, goods, c["r"], 0), Recruitment.Result.OK, "można")
	assert_eq(rec.orders.size(), 0, "check niczego nie kolejkuje")
	assert_eq(e.amounts[EconomyConfig.Res.FOOD], 1000, "check nie wydaje surowców")
	e.amounts[EconomyConfig.Res.FOOD] = 0
	assert_eq(rec.check_any(U.ARCHER, Recruitment.NEW_SQUAD, c["grid"], e, goods, c["r"], 0), Recruitment.Result.NO_RESOURCES,
			"bez żywności")
	assert_eq(rec.start_any(U.ARCHER, Recruitment.NEW_SQUAD, c["grid"], e, goods, c["r"], 0, T0), Recruitment.Result.NO_RESOURCES,
			"start mówi to samo")
	e.amounts[EconomyConfig.Res.FOOD] = 1000
	var squad := rec.add_squad(U.ARCHER, RecruitmentConfig.SQUAD_SIZE)
	assert_eq(rec.check(U.ARCHER, c["range_a"], squad, c["grid"], e, goods, c["r"], 0), Recruitment.Result.SQUAD_FULL,
			"pełny oddział")
	return true



## Jednostka poziomu 0 (po teście na telefonie): Chłop szkoli się w Koszarach od startu, bez
## technologii i bez towarów, za samą żywność; tylko w epoce I.
func test_peasant_needs_no_tech_and_no_goods() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 1)
	var barracks := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	var e := Economy.new(T0)
	var goods := Goods.new(T0)
	var rec := Recruitment.new()
	assert_eq(UnitTypes.required_tech(U.PEASANT), "", "bez technologii")
	assert_true(UnitTypes.goods_cost(U.PEASANT).is_empty(), "bez towarów")
	var food := e.amounts[EconomyConfig.Res.FOOD]
	assert_eq(rec.start(U.PEASANT, barracks, Recruitment.NEW_SQUAD, grid, e, goods, Research.new(), 0, T0),
			Recruitment.Result.OK, "od startu, bez badań i pustą zbrojownią")
	assert_eq(e.amounts[EconomyConfig.Res.FOOD], food - 6, "zeszło 6 żywności (review #158, #862)")
	assert_eq(rec.availability(U.PEASANT, grid, Research.new(), 1), Recruitment.Result.ERA_PASSED, "w epoce II już nie")
	assert_eq(rec.check(U.PEASANT, barracks, Recruitment.NEW_SQUAD, grid, e, goods, Research.new(), 1),
			Recruitment.Result.ERA_PASSED, "check w epoce II")
	assert_eq(rec.start(U.PEASANT, barracks, Recruitment.NEW_SQUAD, grid, e, goods, Research.new(), 1, T0),
			Recruitment.Result.ERA_PASSED, "start w epoce II")
	assert_eq(RecruitPanel.units_for(-1)[0], U.PEASANT, "pierwszy na liście Wojsko")
	assert_eq(RecruitPanel.units_for(K.BARRACKS)[0], U.PEASANT, "pierwszy w Kwaterach")
	assert_eq(Recruitment.MESSAGES.size(), Recruitment.Result.size(), "komunikat dla każdego wyniku")
	return true


## Telefon: długie teksty w szczegółach zawijają się po słowach i nie wychodzą poza ekran.
func test_long_details_wrap_inside_the_panel() -> bool:
	var g := Goods.new(T0)
	for width: int in [200, 240, 296]:
		var missing := RecruitPanel.missing_text(U.REFLEX_ARCHER, g)
		var lines := RecruitPanel.detail_lines(UnitTypes.unit_name(U.REFLEX_ARCHER), "Epoka II",
				"Koszt: " + RecruitPanel.cost_text(U.REFLEX_ARCHER) + ", 0:35", missing, Palette.ACCENT, width)
		assert_true(lines.size() <= RecruitPanel.DETAIL_LINES, "najwyżej %d linii przy %d px" % [RecruitPanel.DETAIL_LINES, width])
		for l: Array in lines:
			var w := PixelFont.text_width(l[0] as String)
			if not (l[2] as String).is_empty():
				w += 6 + PixelFont.text_width(l[2] as String)
			assert_true(w <= width, "linia „%s” mieści się w %d px" % [l[0], width])
		var has_missing := false
		for l: Array in lines:
			if (l[1] as Color) == Palette.ACCENT:
				has_missing = true
		assert_true(has_missing, "braki widać przy %d px" % width)
	assert_true(RecruitPanel.DETAIL_Y + RecruitPanel.DETAIL_LINES * RecruitPanel.LINE_STEP <= Hud.row_y(VIEW),
			"szczegóły nad rzędem przycisków")
	return true


func test_wrap_splits_on_words() -> bool:
	var lines := PixelFont.wrap("jeden dwa trzy cztery piec szesc", PixelFont.text_width("jeden dwa"))
	assert_eq(lines[0], "jeden dwa", "pierwsza linia")
	assert_true(lines.size() >= 3, "kilka linii")
	var cut := PixelFont.wrap("jeden dwa trzy cztery piec szesc", PixelFont.text_width("jeden dwa"), 2)
	assert_eq(cut.size(), 2, "limit linii")
	assert_true(cut[1].ends_with("..."), "ucięty tekst kończy się kropkami")
	assert_eq(PixelFont.wrap("", 50).size(), 0, "pusty tekst")
	assert_eq(PixelFont.wrap("bardzo dlugi tekst", 2, 1)[0], "", "szerokość mniejsza niż wielokropek: pusto, nic nie wystaje")
	return true


## Telefon: braki Drużynnika (trzy towary jednego wytwórcy) mieszczą się w dwóch liniach, bez ucinania.
## Nazwa budynku pada raz na grupę towarów.
func test_missing_goods_fit_in_two_lines() -> bool:
	var g := Goods.new(T0)
	var miss := RecruitPanel.missing_text(U.GAMBESON_WARRIOR, g)
	assert_eq(miss.count("Skórnik"), 1, "budynek raz na grupę")
	assert_true(miss.contains("Przeszywanica") and miss.contains("Tarcza") and miss.contains("Zbroja skórzana"), "wszystkie towary")
	for width: int in [240, 296]:
		for unit in UnitTypes.count():
			var m := RecruitPanel.missing_text(unit, g)
			if m.is_empty():
				continue
			var cost := "Koszt: " + RecruitPanel.cost_text(unit) + ", 0:50"
			var lines := RecruitPanel.detail_lines(UnitTypes.unit_name(unit), "zbadaj A46", cost, m, Palette.ACCENT, width)
			var shown := PackedStringArray()
			for l: Array in lines:
				if (l[1] as Color) == Palette.ACCENT:
					shown.append(l[0] as String)
			assert_true(shown.size() <= RecruitPanel.EXTRA_LINES, "%s: braki w najwyżej 2 liniach" % UnitTypes.unit_name(unit))
			assert_eq(" ".join(shown), m, "%s przy %d px: braki w całości, bez ucinania" % [UnitTypes.unit_name(unit), width])
	return true


func test_info_button_layout() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var info := RecruitPanel.info_rect(VIEW, b.x)
	assert_true(not info.intersects(RecruitPanel.train_rect(VIEW, b.y)), "Opis nie na Szkol")
	for r in RecruitPanel.squad_rects(b.x, b.y, 5):
		assert_true(not info.intersects(r), "Opis pod rzędem oddziałów")
	assert_eq(RecruitPanel.target_at(info.get_center(), VIEW, b.x, b.y, UnitTypes.count()), RecruitPanel.Target.INFO, "dotknięcie Opis")
	# wąska treść: Opis, Szkol i Zamknij mieszczą się obok siebie
	var narrow_info := RecruitPanel.info_rect(VIEW, 60)
	assert_true(narrow_info.end.x <= RecruitPanel.train_rect(VIEW, 260).position.x, "200 px treści: bez nakładania")
	return true


## Pasek zapasu zbrojowni (ikony towarów) między małymi przyciskami na dole ekranu Wojsko.
func test_stock_strip_layout() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var info := RecruitPanel.info_rect(VIEW, b.x)
	var train := RecruitPanel.train_rect(VIEW, b.y)
	var close := RecruitPanel.close_rect(VIEW, b.y)
	var strip := RecruitPanel.stock_rect(VIEW, b.x, b.y)
	assert_true(RecruitPanel.BUTTON_SIZE.x >= 12 and RecruitPanel.BUTTON_SIZE.y >= 12, "przyciski co najmniej 12×12")
	assert_true(RecruitPanel.BUTTON_SIZE.x < Hud.BUTTON_SIZE.x and RecruitPanel.BUTTON_SIZE.y < Hud.BUTTON_SIZE.y,
			"przyciski mniejsze niż w HUD-zie")
	assert_eq(close.end.y, Hud.right_corner_rect(VIEW, b.y).end.y, "dolny brzeg jak w HUD-zie")
	assert_true(strip.size.y >= 12, "pasek jest celem dotyku")
	for r: Rect2 in [info, train, close]:
		assert_true(not strip.intersects(r), "pasek nie na przyciskach")
	for r in RecruitPanel.squad_rects(b.x, b.y, 5):
		assert_true(not strip.intersects(r), "pasek pod rzędem oddziałów")
	assert_true(strip.end.y <= VIEW.y - Hud.BAR_H, "pasek nad dolnym paskiem")
	# 320 px mieści 9 kolumn po 2 rzędy, czyli 18 komórek. Od #467 (kusza i bełty Kusznika) towarów jednostek
	# jest 20, więc stock_strip wybiera: najpierw brakujące wybranej jednostce, potem leżące w zbrojowni.
	var cols := int((strip.size.x + RecruitPanel.STOCK_GAP) / RecruitPanel.STOCK_CELL_W)
	var room := cols * RecruitPanel.STOCK_ROWS
	assert_eq(room, 18, "320 px: 18 komórek paska")
	var cells := RecruitPanel.stock_cells(strip, RecruitPanel.unit_goods().size())
	assert_eq(cells.size(), mini(room, RecruitPanel.unit_goods().size()), "320 px: pełny pasek")
	var empty := Goods.new(0)
	var xbow := RecruitPanel.stock_strip(empty, room, Recruitment.missing_goods(UnitTypes.Unit.CROSSBOWMAN, empty))
	assert_eq(xbow.size(), room, "pasek pełny")
	assert_true(xbow.has(GoodsConfig.Good.CROSSBOW) and xbow.has(GoodsConfig.Good.BOLT), "brakująca kusza i bełty na pasku")
	var early := RecruitPanel.stock_strip(empty, room)
	assert_true(not early.has(GoodsConfig.Good.CROSSBOW) and not early.has(GoodsConfig.Good.BOLT),
			"bez Kusznika i bez zapasu kusza i bełty ustępują towarom epok I–II")
	for c in cells:
		assert_true(strip.has_point(c) and c.x + RecruitPanel.STOCK_CELL_W - RecruitPanel.STOCK_GAP <= strip.end.x, "komórka w pasku")
	assert_true(PixelIcons.SIZE + 1 + PixelFont.text_width("999") + RecruitPanel.STOCK_GAP <= RecruitPanel.STOCK_CELL_W, "liczba mieści się w komórce")
	var n := UnitTypes.count()
	assert_eq(RecruitPanel.target_at(strip.get_center(), VIEW, b.x, b.y, n), RecruitPanel.Target.STOCK, "dotknięcie paska")
	assert_true(not RecruitPanel.stock_rect(VIEW, 60, 160).has_area(), "100 px treści: bez paska")
	return true


## Pasek zapasu: liczby i wybór towarów, gdy wszystkie się nie mieszczą.
func test_stock_strip_contents() -> bool:
	assert_eq(RecruitPanel.stock_count_text(0), "0", "zero")
	assert_eq(RecruitPanel.stock_count_text(999), "999", "trzy cyfry")
	assert_eq(RecruitPanel.stock_count_text(1000), "1k", "tysiąc skrótem")
	var full := Goods.new(T0)
	var bow := GoodsConfig.Good.BOW
	assert_eq(RecruitPanel.stock_color(full, bow, {}), Palette.WOOD[2], "pusty przygaszony")
	full.add(bow, GoodsConfig.capacity(bow) - 1)
	assert_eq(RecruitPanel.stock_color(full, bow, {}), Palette.INK, "zwykły zapas")
	full.add(bow, 1)
	assert_eq(RecruitPanel.stock_color(full, bow, {}), Palette.THATCH[2], "pełny jak pełny magazyn")
	assert_eq(RecruitPanel.stock_color(full, bow, {bow: 1}), Palette.ACCENT, "brak ma pierwszeństwo")
	var g := Goods.new(T0)
	var all := RecruitPanel.unit_goods()
	assert_eq(RecruitPanel.stock_strip(g, 99), all, "miejsce na wszystkie: stała kolejność")
	assert_true(all.has(G.BOW) and all.has(G.SPEAR) and all.has(G.ARROW), "łuki, włócznie i strzały na pasku")
	assert_eq(RecruitPanel.stock_strip(g, 4).size(), 4, "mało miejsca i pusta zbrojownia: pierwsze towary")
	g.amounts[G.ARROW] = 40
	g.amounts[G.SPEAR] = 3
	assert_eq(RecruitPanel.stock_strip(g, 2), [G.SPEAR, G.ARROW] as Array[int], "mało miejsca: najpierw towary w zapasie")
	var missing := Recruitment.missing_goods(U.ARCHER, g)
	assert_true(missing.has(G.BOW), "Łucznikowi brakuje łuku")
	assert_eq(RecruitPanel.stock_strip(g, 2, missing), [G.SPEAR, G.BOW] as Array[int],
			"mało miejsca: brakujący łuk przed zapasem, w stałej kolejności")
	var wide := RecruitPanel.stock_strip(g, 4, missing)
	assert_true(wide.has(G.BOW) and wide.has(G.SPEAR) and wide.has(G.ARROW), "brak, potem zapas, potem reszta")
	assert_eq(wide.size(), 4, "pasek wypełniony do końca")
	return true


## Wojsko w ramce epoki (#673): jeden panel obejmuje kafelki (także 5 rzędów), szczegóły i oddziały, stoi pod
## tytułem i nad paskiem zapasu i dolnymi przyciskami.
func test_framed_panel_holds_tiles_details_and_squads() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var panel := RecruitPanel.panel_rect(b.x, b.y)
	var inner := panel.grow(-PixelUi.PANEL_BORDER)
	var count := RecruitPanel.TILE_COLS * RecruitPanel.MAX_ROWS
	for t in RecruitPanel.tile_rects(b.x, b.y, count):
		assert_true(inner.encloses(t), "kafelek w ramce")
		assert_true(t.end.y <= RecruitPanel.DETAIL_Y - 3, "kafelek nad listwą")
	for r in RecruitPanel.squad_rects(b.x, b.y, 9):
		assert_true(inner.encloses(r), "oddział w ramce")
	assert_true(RecruitPanel.DETAIL_Y + RecruitPanel.DETAIL_LINES * RecruitPanel.LINE_STEP <= RecruitPanel.SQUAD_Y,
			"szczegóły nad oddziałami")
	assert_true(panel.position.y >= RecruitPanel.TITLE_Y + PixelFont.LINE, "panel pod tytułem")
	assert_true(panel.end.y <= RecruitPanel.stock_rect(VIEW, b.x, b.y).position.y, "panel nad paskiem zapasu")
	assert_true(panel.end.y <= RecruitPanel.button_y(VIEW), "panel nad przyciskami")
	return true


## Rząd kosztu (#673): ikona i „masz/trzeba” każdego surowca i towaru jednostki, przy towarze z nazwą.
func test_requirement_row() -> bool:
	var e := Economy.new(0)
	e.amounts.fill(0)
	var g := Goods.new(0)
	var items := RecruitPanel.requirement_items(U.SPEARMAN, e, g)
	var res_cost := UnitTypes.resource_cost(U.SPEARMAN)
	var goods_cost := UnitTypes.goods_cost(U.SPEARMAN)
	assert_eq(items.size(), res_cost.size() + goods_cost.size(), "każdy surowiec i towar")
	for item: Array in items:
		assert_eq(int(item[2]), 0, "pusty magazyn: masz 0")
		var need: int = int(res_cost[item[1]]) if item[0] else int(goods_cost[item[1]])
		assert_eq(int(item[3]), need, "trzeba tyle, ile kosztuje")
		var text := RecruitPanel.requirement_text(item)
		assert_true(text.begins_with("0/%d" % need), "masz/trzeba: %s" % text)
		if not item[0]:
			assert_true(text.ends_with(GoodsConfig.NAMES[int(item[1])]), "towar z nazwą")
	var width := int(Hud.content_bounds(VIEW, Rect2()).y - Hud.content_bounds(VIEW, Rect2()).x) - 2 * RecruitPanel.TEXT_IN
	e.amounts.fill(99999)
	g.amounts.fill(999)
	for unit in UnitTypes.count():
		var items2 := RecruitPanel.requirement_items(unit, e, g)
		var named := RecruitPanel.requirement_named(items2, width)
		var w := RecruitPanel.requirement_row_width(items2, named)
		assert_true(w <= width, "%s: rząd kosztu mieści się (%d px)" % [UnitTypes.SHORT_NAMES[unit], w])
	assert_true(RecruitPanel.requirement_named(RecruitPanel.requirement_items(U.SPEARMAN, e, g), width), "krótki rząd z nazwą")
	return true
