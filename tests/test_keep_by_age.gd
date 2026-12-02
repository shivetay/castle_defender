extends TestCase
## Donżon rośnie z epoką (#103, ADR 0027): pierwszy poziom epoki (1 / 6 / 11), na karcie „poziom 1 / 2 / 3”,
## skok za darmo w chwili, gdy Dwór kończy przebudowę na nową epokę. Stary zapis z donżonem 1 dostaje poziom
## swojej epoki. Nazwy: Wieża grodowa, Wieża na kopcu, Donżon. Wytrzymałość z poziomu (BattleConfig.building_hp).

const HOUR := 3600 * 1000
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
const KEYS: Array[String] = ["O1", "G1", "A7", "G6"]
const MAIN := preload("res://scripts/main.gd")


func _research() -> Research:
	var r := Research.new()
	for code in KEYS:
		r.done[code] = true
	return r


func _rich_economy() -> Economy:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


## Zamek z Dworem na poziomie `manor` i donżonem na poziomie 1 (jak dziś zakłada go gra).
func _castle(manor: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, manor)
	grid.place(grid.keep_spot(WorldSeed.KEEP_MAX_RING), K.KEEP)
	return grid


func test_keep_level_per_age() -> bool:
	assert_eq(BuildGrid.keep_level_for_age(0), 1, "epoka I: poziom 1")
	assert_eq(BuildGrid.keep_level_for_age(1), 6, "epoka II: poziom 6")
	assert_eq(BuildGrid.keep_level_for_age(2), 11, "epoka III: poziom 11")
	assert_eq(BuildGrid.keep_level_for_age(3), 16, "epoka IV: poziom 16 (#607)")
	assert_eq(BuildGrid.keep_level_for_age(9), 16, "najwyżej ostatnia epoka")
	assert_eq(MAIN.keep_status(1), "poziom 1", "karta: epoka I")
	assert_eq(MAIN.keep_status(6), "poziom 2", "karta: epoka II")
	assert_eq(MAIN.keep_status(11), "poziom 3", "karta: epoka III")
	return true


func test_keep_names() -> bool:
	assert_eq(BuildingTypes.name_of(K.KEEP, null, 1), "Wieża grodowa", "epoka I")
	assert_eq(BuildingTypes.name_of(K.KEEP, null, 6), "Wieża na kopcu", "epoka II")
	assert_eq(BuildingTypes.name_of(K.KEEP, null, 11), "Donżon", "epoka III")
	assert_eq(BuildingTypes.name_of(K.TOWER, null, 6), "Wieża drewniana", "Wieża epoki II bez zmiany nazwy")
	assert_true(PixelFont.text_width(QueuePanel.row_title(K.KEEP, 6)) <= QueuePanel.TITLE_W, "nazwa mieści się w kolejce")
	return true


func test_sync_sets_age_level() -> bool:
	var grid := _castle(3)
	assert_true(not grid.sync_keep_level(), "epoka I: bez zmian")
	assert_eq(grid.levels[grid.keep_id()], 1, "donżon 1")
	grid = _castle(8)
	assert_true(grid.sync_keep_level(), "epoka II: zmiana")
	assert_eq(grid.levels[grid.keep_id()], 6, "donżon 6")
	assert_true(not grid.sync_keep_level(), "drugi raz bez zmian")
	var empty := BuildGrid.new(TerrainMap.generate(1337))
	assert_true(not empty.sync_keep_level(), "bez donżonu nic")
	return true


## Ukończona przebudowa Dworu na nową epokę podnosi donżon od razu, bez kosztu i bez zlecenia.
func test_keep_grows_when_manor_enters_age() -> bool:
	var grid := _castle(5)
	var q := BuildQueue.new()
	var economy := _rich_economy()
	assert_eq(q.order_upgrade(grid, economy, grid.manor_id(), T0, _research()), BuildQueue.Result.OK, "przebudowa na II.1")
	q.update(T0 + 100 * HOUR, grid, economy, _research())
	assert_eq(grid.manor_level(), 6, "Dwór II.1")
	assert_eq(grid.levels[grid.keep_id()], 6, "donżon epoki II")
	assert_true(q.orders.is_empty(), "donżon bez zlecenia w kolejce (za darmo)")
	grid.levels[grid.manor_id()] = 10
	economy = _rich_economy()
	assert_eq(q.order_upgrade(grid, economy, grid.manor_id(), T0 + 100 * HOUR, _research()), BuildQueue.Result.OK,
			"przebudowa na III.1")
	q.update(T0 + 300 * HOUR, grid, economy, _research())
	assert_eq(grid.levels[grid.keep_id()], 11, "Donżon epoki III")
	assert_true(BattleConfig.building_hp(K.KEEP, 11) > BattleConfig.building_hp(K.KEEP, 6), "wyżej: więcej wytrzymałości")
	assert_true(BattleConfig.building_hp(K.KEEP, 6) > BattleConfig.building_hp(K.KEEP, 1), "epoka II mocniejsza niż I")
	return true


## Stary zapis (donżon 1 przy Dworze epoki II) po wczytaniu ma donżon swojej epoki, a zapis to zachowuje.
func test_old_save_gets_age_keep() -> bool:
	var grid := _castle(7)
	var d := SaveGame.to_dict(1337, grid, _rich_economy(), BuildQueue.new(), _research())
	var s := SaveGame.from_dict(d, T0)
	assert_true(s != null, "zapis się wczytuje")
	assert_eq(s.grid.levels[s.grid.keep_id()], 6, "donżon epoki II po wczytaniu")
	var again := SaveGame.from_dict(SaveGame.to_dict(1337, s.grid, s.economy, s.queue, s.research), T0)
	assert_eq(again.grid.levels[again.grid.keep_id()], 6, "po zapisie i odczycie bez zmian")
	return true


func test_keep_by_age_battle_is_deterministic() -> bool:
	var grid := _castle(11)
	grid.sync_keep_level()
	var att := [[UnitTypes.Unit.AXE_WARRIOR, 6], [UnitTypes.Unit.ARCHER, 4]]
	var dfn := [[UnitTypes.Unit.ARCHER, 3]]
	var first := Battle.create_squads(grid, grid.keep_id(), att, dfn, Vector2i(32, 60), 26)
	assert_eq(first.structures[grid.keep_id()].max_hp, BattleConfig.building_hp(K.KEEP, 11), "HP Donżonu z poziomu 11")
	first.run()
	for i in 5:
		var b := Battle.create_squads(grid, grid.keep_id(), att, dfn, Vector2i(32, 60), 26)
		b.run()
		if b.checksum() != first.checksum() or b.tick != first.tick:
			assert_true(false, "uruchomienie %d różni się" % (i + 2))
			break
	return true


## Serwer zna te same poziomy donżonu co gra (migracja `keep_by_age`).
func test_server_keep_levels_match() -> bool:
	var sql := FileAccess.get_file_as_string("res://supabase/migrations/20261129100000_keep_by_age.sql")
	assert_true(not sql.is_empty(), "migracja jest w repo")
	var levels := "%d, %d, %d" % [BuildGrid.keep_level_for_age(0), BuildGrid.keep_level_for_age(1),
			BuildGrid.keep_level_for_age(2)]
	assert_true(sql.contains("(array[%s])[private.castle_age(p_castle) + 1]" % levels), "najwyższy donżon z epoki zamku")
	assert_true(sql.contains("b.kind = 21 and b.level not in (%s)" % levels), "tylko poziomy epok")
	assert_eq(BuildingTypes.Kind.KEEP, 21, "KEEP = 21 jak w SQL")
	return true
