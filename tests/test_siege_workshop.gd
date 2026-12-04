extends TestCase
## Warsztat oblężniczy (#662, ADR 0088): budynek 2×2 od epoki I bez technologii, jeden na zamek, koszt jak Koszary.
## Szkoli machiny bez prochu (Taran, Kot, artyleria epok I–III, Wieża oblężnicza, Wóz bojowy). Działa zostają
## w Prochowni, a ludzie-inżynierowie w Koszarach i Kuźni. Zlecenia machin ze starych budynków znikają przy
## wczytaniu bez zwrotu, a serwer (`*_siege_workshop.sql`) zna nowy budynek, jego koszt i limit jednego.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const T0 := 1_700_000_000_000
const MIGRATION := "res://supabase/migrations/20261206130000_siege_workshop.sql"
const MACHINES: Array[int] = [U.RAM, U.MANTLET, U.BALLISTA, U.PERRIER, U.MANGONEL, U.TREBUCHET, U.SIEGE_TOWER,
		U.WAR_WAGON]


## Wolna kratka, na której stanie budynek `kind` (szukana spiralnie od środka, stała dla seeda).
func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _all_research() -> Research:
	var r := Research.new()
	for code in TechTree.codes():
		r.done[code] = true
	return r


## Zamek z Dworem na poziomie `manor`, bogatą gospodarką i pełną zbrojownią.
func _castle(manor: int = 5) -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, manor)
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 5000
	var goods := Goods.new(T0)
	for good in GoodsConfig.count():
		goods.amounts[good] = 500
	return {"grid": grid, "e": e, "goods": goods, "r": _all_research()}


func test_building_table() -> bool:
	assert_eq(BuildingTypes.NAMES[K.SIEGE_WORKSHOP], "Warsztat oblężniczy", "nazwa")
	assert_eq(K.SIEGE_WORKSHOP, 46, "rodzaj 46, za Tablicą (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.NAMES.size(), BuildingTypes.SHORT_NAMES.size(), "krótka nazwa dla każdego rodzaju")
	assert_eq(BuildingTypes.SIZES.size(), BuildingTypes.count(), "rozmiar dla każdego rodzaju")
	assert_eq(BuildingTypes.size_of(K.SIEGE_WORKSHOP), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.SIEGE_WORKSHOP), BuildingTypes.Category.MILITARY, "zakładka Wojsko")
	assert_true(BuildingTypes.BUILD_BAR.has(K.SIEGE_WORKSHOP), "na pasku budowy")
	assert_true(BuildingTypes.is_wooden(K.SIEGE_WORKSHOP), "z drewna (topór i ogień mają premię)")
	assert_true(BuildingTypes.has_levels(K.SIEGE_WORKSHOP), "ma poziomy")
	assert_true(BuildingTypes.one_per_castle(K.SIEGE_WORKSHOP), "jeden na zamek")
	assert_true(not BuildingTypes.one_per_castle(K.BARRACKS), "Koszar może być więcej")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.SIEGE_WORKSHOP])
			<= PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.ARCHERY_RANGE]), "krótka nazwa mieści się na kafelku")
	return true


func test_cost_time_and_no_tech() -> bool:
	assert_eq(BuildConfig.cost(K.SIEGE_WORKSHOP, 1), BuildConfig.cost(K.BARRACKS, 1), "koszt jak Koszary")
	assert_eq(BuildConfig.time_ms(K.SIEGE_WORKSHOP, 1), BuildConfig.time_ms(K.BARRACKS, 1), "czas jak Koszary")
	assert_eq(BuildConfig.required_tech(K.SIEGE_WORKSHOP), "", "bez technologii")
	assert_true(BuildConfig.is_unlocked(K.SIEGE_WORKSHOP, Research.new()), "od startu epoki I")
	assert_eq(BuildConfig.start_level(K.SIEGE_WORKSHOP), 1, "od poziomu 1")
	assert_eq(BuildConfig.max_level(K.SIEGE_WORKSHOP, Ages.MAX_TOTAL_LEVEL), Ages.MAX_TOTAL_LEVEL, "poziomy 1–20")
	return true


func test_machines_train_in_workshop() -> bool:
	for u in MACHINES:
		assert_eq(UnitTypes.building(u), K.SIEGE_WORKSHOP, "%s z Warsztatu" % UnitTypes.unit_name(u))
	for u: int in [U.FIELD_GUN, U.CULVERIN, U.BOMBARD]:
		assert_eq(UnitTypes.building(u), K.POWDER_HOUSE, "%s zostaje w Prochowni" % UnitTypes.unit_name(u))
	for u: int in [U.DIGGER, U.CARPENTER, U.LADDERMAN]:
		assert_eq(UnitTypes.building(u), K.BARRACKS, "%s zostaje w Koszarach" % UnitTypes.unit_name(u))
	assert_eq(UnitTypes.building(U.MINER), K.FORGE, "Górnik zostaje w Kuźni")
	var listed := RecruitPanel.units_for(K.SIEGE_WORKSHOP)
	assert_eq(listed.size(), MACHINES.size(), "Warsztat szkoli tylko machiny")
	for u in MACHINES:
		assert_true(listed.has(u), "%s na liście Warsztatu" % UnitTypes.unit_name(u))
		assert_true(not RecruitPanel.units_for(K.BARRACKS).has(u), "%s nie w Koszarach" % UnitTypes.unit_name(u))
		assert_true(not RecruitPanel.units_for(K.FORGE).has(u), "%s nie w Kuźni" % UnitTypes.unit_name(u))
	return true


func test_ram_needs_workshop() -> bool:
	var c := _castle(6)
	var grid: BuildGrid = c["grid"]
	var rec := Recruitment.new()
	grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	assert_eq(rec.availability(U.RAM, grid, c["r"], 1), Recruitment.Result.NO_BUILDING, "Koszary już nie szkolą Tarana")
	var workshop := grid.place_kind(_free_cell(grid, K.SIEGE_WORKSHOP), K.SIEGE_WORKSHOP, 1)
	assert_eq(rec.availability(U.RAM, grid, c["r"], 1), Recruitment.Result.OK, "Taran z Warsztatu")
	assert_eq(rec.availability(U.RAM, grid, Research.new(), 1), Recruitment.Result.NEEDS_TECH, "Taran dalej wymaga A6")
	assert_eq(rec.start(U.RAM, workshop, Recruitment.NEW_SQUAD, grid, c["e"], c["goods"], c["r"], 1, T0),
			Recruitment.Result.OK, "szkolenie w Warsztacie")
	assert_eq(rec.queue_of(workshop).size(), 1, "zlecenie w kolejce Warsztatu")
	return true


## Drugiego Warsztatu nie da się postawić, także gdy pierwszy jest dopiero placem budowy.
func test_one_per_castle() -> bool:
	var c := _castle()
	var grid: BuildGrid = c["grid"]
	var queue := BuildQueue.new()
	var cell := _free_cell(grid, K.SIEGE_WORKSHOP)
	assert_eq(queue.check_build(grid, c["e"], cell, K.SIEGE_WORKSHOP, Research.new()), BuildQueue.Result.OK,
			"pierwszy bez technologii")
	assert_eq(queue.order_build(grid, c["e"], cell, K.SIEGE_WORKSHOP, T0, Research.new()), BuildQueue.Result.OK,
			"plac budowy")
	var second := _free_cell(grid, K.SIEGE_WORKSHOP)
	assert_eq(queue.check_build(grid, c["e"], second, K.SIEGE_WORKSHOP, Research.new()),
			BuildQueue.Result.ONE_PER_CASTLE, "drugi nie, gdy pierwszy w budowie")
	var before: Array[int] = (c["e"] as Economy).amounts.duplicate()
	assert_eq(queue.order_build(grid, c["e"], second, K.SIEGE_WORKSHOP, T0, Research.new()),
			BuildQueue.Result.ONE_PER_CASTLE, "zlecenie odrzucone")
	assert_eq((c["e"] as Economy).amounts, before, "nic nie pobrane")
	assert_true(not queue.message(BuildQueue.Result.ONE_PER_CASTLE).is_empty(), "komunikat dla gracza")
	assert_eq(BuildQueue.MESSAGES.size(), BuildQueue.Result.size(), "komunikat dla każdego wyniku")
	var barracks := _free_cell(grid, K.BARRACKS)
	assert_eq(queue.check_build(grid, c["e"], barracks, K.BARRACKS, Research.new()), BuildQueue.Result.OK,
			"Koszar limit nie dotyczy")
	return true


## Zapis sprzed #662: Taran w kolejce Koszar znika przy wczytaniu bez zwrotu, Topornik w tych samych Koszarach
## i wyszkolone machiny zostają (ADR 0088).
func test_old_machine_orders_dropped_on_load() -> bool:
	var c := _castle(6)
	var grid: BuildGrid = c["grid"]
	var barracks := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	var forge := grid.place_kind(_free_cell(grid, K.FORGE), K.FORGE, 11)
	var data := {
		"squads": [[1, U.RAM, 2], [2, U.AXE_WARRIOR, 0], [3, U.TREBUCHET, 0]],
		"next_squad": 4,
		"orders": [
			{"unit": U.RAM, "building_id": barracks, "squad_id": 1, "duration_ms": 90000, "start_ms": T0},
			{"unit": U.AXE_WARRIOR, "building_id": barracks, "squad_id": 2, "duration_ms": 20000, "start_ms": -1},
			{"unit": U.TREBUCHET, "building_id": forge, "squad_id": 3, "duration_ms": 120000, "start_ms": T0},
		],
		"held": [],
	}
	var rec := Recruitment.new()
	var before: Array[int] = (c["e"] as Economy).amounts.duplicate()
	assert_eq(rec.load_data(data, grid, T0), 2, "dwa zlecenia machin pominięte")
	assert_eq(rec.orders.size(), 1, "zostaje Topornik")
	assert_eq(rec.orders[0].unit, U.AXE_WARRIOR, "Topornik w Koszarach")
	assert_eq(rec.orders[0].start_ms, T0, "Topornik jest teraz pierwszy i rusza od razu")
	assert_eq(rec.army_of(U.RAM), 2, "wyszkolone Tarany zostają")
	assert_true(rec.squads_of(U.TREBUCHET).is_empty(), "pusty oddział Trebusza bez zlecenia znika")
	assert_eq((c["e"] as Economy).amounts, before, "bez zwrotu kosztu")
	# po wczytaniu Taran z Warsztatu szkoli się normalnie
	var workshop := grid.place_kind(_free_cell(grid, K.SIEGE_WORKSHOP), K.SIEGE_WORKSHOP, 1)
	var again := Recruitment.new()
	data["orders"] = [{"unit": U.RAM, "building_id": workshop, "squad_id": 1, "duration_ms": 90000, "start_ms": T0}]
	assert_eq(again.load_data(data, grid, T0), 0, "zlecenie w Warsztacie zostaje")
	assert_eq(again.queue_of(workshop).size(), 1, "Taran w kolejce Warsztatu")
	return true


## Rysunek w kodzie: każdy poziom epok I–IV daje niepusty, ten sam obraz dla tych samych danych.
func test_art_is_drawn_and_deterministic() -> bool:
	for level in range(1, Ages.MAX_TOTAL_LEVEL + 1):
		var a := BuildingArt.make_image(K.SIEGE_WORKSHOP, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.SIEGE_WORKSHOP, level, BuildingTypes.State.INTACT)
		assert_true(not a.is_invisible(), "poziom %d narysowany" % level)
		assert_eq(a.get_data(), b.get_data(), "poziom %d deterministyczny" % level)
	var site := BuildingArt.make_image(K.SIEGE_WORKSHOP, 0, BuildingTypes.State.INTACT)
	assert_true(not site.is_invisible(), "plac budowy")
	return true


func test_server_knows_workshop() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("\"%d\": %s}" % [K.SIEGE_WORKSHOP, str(BuildConfig.BASE_COST[K.SIEGE_WORKSHOP])]),
			"koszt Warsztatu w `private.build_cost`")
	assert_true(sql.contains("where b.kind = %d) > 1 then" % K.SIEGE_WORKSHOP), "drugi Warsztat to `bad_building`")
	for u in MACHINES:
		assert_true(sql.contains("UNIT_RULES = ") and sql.contains("\"%s\", %d]" % [UnitTypes.required_tech(u),
				K.SIEGE_WORKSHOP]), "%s z Warsztatu na serwerze" % UnitTypes.unit_name(u))
	assert_true(sql.contains("grant execute on function private.unit_rules() to service_role"), "uprawnienia jak dotąd")
	return true
