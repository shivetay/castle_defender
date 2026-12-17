extends TestCase
## Wolniejsze epoki, część liczbowa (#1025, ADR 0145, punkty 4–6): przebudowa Dworu +2 h na każdym przejściu,
## produkcja Chaty drwala, Pola i spichlerza, Rybaka i Kamieniołomu −10% i utrzymanie jednostek ×2. Serwer liczy
## te same liczby (`*_slower_ages_numbers.sql`), bo odrzuca zapisy z szybszą budową i produkcją. Liczby TYMCZASOWE.

const MIGRATION := "res://supabase/migrations/20270123100000_slower_ages_numbers.sql"
const HOUR := 3600 * 1000
const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := EconomyConfig.Res


func _sql() -> String:
	return FileAccess.get_file_as_string(MIGRATION)


## Lista jak w migracji: „[1, 2, 3]”.
static func _list(a: Array) -> String:
	var parts: Array[String] = []
	for x: Variant in a:
		parts.append(_list(x as Array) if x is Array else str(x))
	return "[" + ", ".join(parts) + "]"


## Przebudowa Dworu: 10 h, 26 h, 50 h i 86 h; poziomy w środku epoki dalej bez czasu.
func test_manor_upgrade_times() -> bool:
	assert_eq(BuildConfig.time_ms(K.MANOR, 10), 10 * HOUR, "I → II: 10 h")
	assert_eq(BuildConfig.time_ms(K.MANOR, 15), 26 * HOUR, "II → III: 26 h")
	assert_eq(BuildConfig.time_ms(K.MANOR, 20), 50 * HOUR, "III → IV: 50 h")
	assert_eq(BuildConfig.time_ms(K.MANOR, 25), 86 * HOUR, "IV → V: 86 h")
	for level in range(1, Ages.MAX_TOTAL_LEVEL + 1):
		if level % Ages.LEVELS_PER_AGE != 0 or level == Ages.LEVELS_PER_AGE:
			assert_eq(BuildConfig.time_ms(K.MANOR, level), 0, "Dwór %d bez czasu" % level)
	return true


## Stawki to 90% dawnych (60/90/…/1900 i 40/60/…/1390), a gród dalej daje 20/h.
func test_production_is_ninety_percent() -> bool:
	assert_eq(EconomyConfig.BASE_PER_HOUR, [20, 20, 20, 0] as Array[int], "gród bez zmian")
	var big: Array = (EconomyConfig.BUILDING_PRODUCTION[K.LUMBER_HUT] as Array)[1]
	var small: Array = (EconomyConfig.BUILDING_PRODUCTION[K.QUARRY] as Array)[1]
	assert_eq([big[0], big[9], big[24]], [54, 396, 1710], "Chata drwala L1, II.5, V.5")
	assert_eq([small[0], small[9], small[24]], [36, 279, 1251], "Kamieniołom L1, II.5, V.5")
	assert_eq((EconomyConfig.BUILDING_PRODUCTION[K.FARM] as Array)[1], big, "Pole jak Chata drwala")
	assert_eq((EconomyConfig.BUILDING_PRODUCTION[K.FISHER] as Array)[1], small, "Rybak jak Kamieniołom")
	assert_eq(EconomyConfig.BUILDING_PRODUCTION.size(), 4, "tylko cztery budynki produkcji")
	return true


## Utrzymanie ×2: każda jednostka je parzystą liczbę żywności, piechota 2, konnica 4, Taran 10.
func test_upkeep_doubled() -> bool:
	assert_eq(UnitTypes.UPKEEP.size(), UnitTypes.count(), "utrzymanie dla każdej jednostki")
	for unit in UnitTypes.count():
		assert_true(UnitTypes.upkeep(unit) >= 2 and UnitTypes.upkeep(unit) % 2 == 0,
				"%s: utrzymanie ×2" % UnitTypes.unit_name(unit))
	assert_eq(UnitTypes.upkeep(U.AXE_WARRIOR), 2, "piechota 2")
	assert_eq(UnitTypes.upkeep(U.RIDER), 4, "konnica 4")
	assert_eq(UnitTypes.upkeep(U.RAM), 10, "Taran 10")
	return true


## Limit utrzymania to produkcja żywności: Pole L1 i gród żywią 37 toporników (74 Ży/h), a nie 80.
func test_upkeep_limit_with_new_numbers() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.buildings[1] = Rect2i()
	grid.kinds[1] = K.FARM
	grid.levels[1] = 1
	var r := Research.new()
	assert_eq(Recruitment.upkeep_limit(grid, r), 74, "20 + 54 Ży/h")
	@warning_ignore("integer_division")
	assert_eq(Recruitment.upkeep_limit(grid, r) / UnitTypes.upkeep(U.AXE_WARRIOR), 37, "37 toporników")
	return true


## Ten sam zamek liczy zawsze te same stawki i ten sam limit utrzymania (PvP i serwer na tym polegają).
func test_rates_deterministic() -> bool:
	var a := _castle()
	var b := _castle()
	assert_eq(Economy.rates(a, Research.new()), Economy.rates(b, Research.new()), "stawki")
	assert_eq(Recruitment.upkeep_limit(a, Research.new()), Recruitment.upkeep_limit(b, Research.new()), "limit")
	return true


func _castle() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(4242))
	var kinds: Array[int] = [K.LUMBER_HUT, K.FARM, K.FISHER, K.QUARRY]
	for i in kinds.size():
		grid.buildings[i + 1] = Rect2i()
		grid.kinds[i + 1] = kinds[i]
		grid.levels[i + 1] = 3 + i
	return grid


## Znaczniki w komentarzu i tabele w funkcjach migracji to liczby gry; gracz nie woła tych funkcji.
func test_server_migration_matches_game() -> bool:
	var sql := _sql()
	assert_true(not sql.is_empty(), "migracja jest")
	var manor := _list(BuildConfig.MANOR_TIME_S.slice(0, 25))
	assert_true(sql.contains("MANOR_TIME_S = " + manor), "czasy Dworu w komentarzu")
	assert_true(sql.contains("when p_kind = %d then (array%s)" % [K.MANOR, manor]), "czasy Dworu w funkcji")
	# ta migracja zna poziomy do 25; nowsze pilnuje test_age_six
	var fisher: Array = ((EconomyConfig.BUILDING_PRODUCTION[K.FISHER] as Array)[1] as Array).slice(0, 25)
	var farm: Array = ((EconomyConfig.BUILDING_PRODUCTION[K.FARM] as Array)[1] as Array).slice(0, 25)
	assert_true(sql.contains("FISHER_FOOD = " + _list(fisher)), "Rybak w komentarzu")
	assert_true(sql.contains("FARM_FOOD = " + _list(farm)), "Pole w komentarzu")
	assert_true(sql.contains("when %d then (array%s)" % [K.FISHER, _list(fisher)]), "Rybak w food_production")
	assert_true(sql.contains("when %d then (array%s)" % [K.FARM, _list(farm)]), "Pole w food_production")
	# 43 rodzaje jednostek w tej migracji; nowsze pilnuje test_attack_limits
	var upkeep := _list(UnitTypes.UPKEEP.slice(0, 43))
	assert_true(sql.contains("UPKEEP = " + upkeep), "utrzymanie w komentarzu")
	assert_true(sql.contains("select coalesce((array%s)[unit + 1], 0)" % upkeep), "utrzymanie w unit_upkeep")
	for f: String in ["build_time_ms(bigint, bigint)", "food_production(jsonb)", "production_max(jsonb, jsonb)",
			"unit_upkeep(integer)"]:
		assert_true(sql.contains("revoke all on function private.%s from public, anon, authenticated;" % f), f)
	assert_true(not sql.contains("to authenticated") and not sql.contains("to anon"), "bez uprawnień dla klienta")
	return true


## Zamek z Dworem na poziomie 5 i Chatą rębacza (id 1) do zleceń z zapisu.
func _manor_castle() -> BuildGrid:
	var grid := _castle()
	grid.buildings[10] = Rect2i()
	grid.kinds[10] = K.MANOR
	grid.levels[10] = 5
	return grid


func _load_manor_order(grid: BuildGrid, duration_ms: int) -> BuildQueue:
	var q := BuildQueue.new()
	q.load_data({"orders": [{"building_id": 10, "level": 10, "cost": [0, 0, 0, 0], "duration_ms": duration_ms,
			"start_ms": 0}, {"building_id": 1, "level": 4, "cost": [0, 0, 0, 0], "duration_ms": 1000}]}, grid, 0)
	return q


## Przebudowa Dworu zlecona starym klientem (8 h) wczytuje się z nowym czasem 10 h (#1028), bo serwer liczy już
## nowe czasy; koniec i postęp liczą się od tego samego początku.
func test_old_manor_order_stretches_on_load() -> bool:
	var q := _load_manor_order(_manor_castle(), 8 * HOUR)
	assert_eq(q.orders[0].duration_ms, 10 * HOUR, "8 h → 10 h")
	assert_eq(q.orders[0].start_ms, 0, "początek bez zmian")
	assert_eq(q.orders[0].finish_ms(), 10 * HOUR, "koniec po 10 h")
	assert_eq(q.progress_permille(10, 4 * HOUR), 400, "postęp z nowego czasu")
	assert_eq(q.orders[1].duration_ms, 1000, "zlecenie innego budynku bez zmian")
	return true


## Perk Budowniczy skraca wydłużony czas tak jak nowe zlecenie, a dłuższe zlecenie się nie skraca.
func test_manor_order_stretch_keeps_perk_and_never_shortens() -> bool:
	var grid := _manor_castle()
	grid.ruler_perk = RulerPerks.Perk.BUILDER
	var with_perk := BuildQueue.time_ms(BuildConfig.time_ms(K.MANOR, 10), K.MANOR, RulerPerks.Perk.BUILDER)
	assert_eq(_load_manor_order(grid, 8 * HOUR).orders[0].duration_ms, with_perk, "8 h → czas z perkiem")
	assert_eq(_load_manor_order(_manor_castle(), 12 * HOUR).orders[0].duration_ms, 12 * HOUR, "12 h zostaje")
	return true
