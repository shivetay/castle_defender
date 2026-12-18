extends TestCase
## Limit armii i utrzymania przy starcie ataku (#249). Serwer (`public.begin_attack`) liczy z kopii
## zamku to samo co gra (Recruitment.army_limit, Recruitment.upkeep_limit), więc liczby w migracji
## muszą zgadzać się z grą, a klient wysyła tylko armię, która mieści się w obu limitach.

const MIGRATION := "res://supabase/migrations/20261120131426_army_limits.sql"
## Nowsza wersja private.food_production z Polem i spichlerzem (#35).
const FARM_MIGRATION := "res://supabase/migrations/20261120135657_farm_food.sql"
## Stawki i limity do poziomu 15 (#262, #104) mają najnowsze wersje funkcji.
const BALANCE_MIGRATION := "res://supabase/migrations/20270107100000_age_five_balance.sql"
## Najnowszy wzór `private.army_limit`: Dwór, Kwatery i budynki klas (ADR 0168).
const ARMY_MIGRATION := "res://supabase/migrations/20270222100000_army_limit_class_buildings.sql"
## Najnowsze utrzymanie jednostek (#470: Cyrulik).
const UNITS_MIGRATION := "res://supabase/migrations/20270310100000_barber_surgeon.sql"
## Znaczniki stawek Rybaka i Pola (ADR 0145, #1025).
const RATES_MIGRATION := "res://supabase/migrations/20270123100000_slower_ages_numbers.sql"
## Najnowsze `private.food_production` (#606: z G8 Trójpolówka).
const FOOD_MIGRATION := "res://supabase/migrations/20270309100000_code_three_field.sql"
const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := EconomyConfig.Res


func _free_cell(grid: BuildGrid, kind: int, near_water: bool = false) -> Vector2i:
	for y in grid.terrain.size - 1:
		for x in grid.terrain.size - 1:
			var placed := grid.placement_for(Vector2i(x, y), kind)
			if placed != Rect2i() and (not near_water or grid.touches_water(placed)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Zamek z Dworem `manor` (20 miejsc przy 2) i bez Rybaka (20 Ży/h z samego grodu).
func _grid(manor: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, manor)
	return grid


## Liczby gry i serwera są te same (znaczniki w komentarzach migracji).
func test_server_constants_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var units_sql := FileAccess.get_file_as_string(UNITS_MIGRATION)
	assert_true(units_sql.contains("UPKEEP = %s" % str(UnitTypes.UPKEEP)), "utrzymanie jednostek")
	assert_true(units_sql.contains("array%s" % str(UnitTypes.UPKEEP)), "tabela w private.unit_upkeep")
	assert_true(sql.contains("ARMY_PER_MANOR_LEVEL = %d" % RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE[0]), "miejsca za Dwór")
	assert_true(sql.contains("FOOD_BASE = %d" % EconomyConfig.BASE_PER_HOUR[R.FOOD]), "żywność grodu")
	var balance := FileAccess.get_file_as_string(BALANCE_MIGRATION)
	var food_sql := FileAccess.get_file_as_string(FOOD_MIGRATION)
	var fisher: Array = EconomyConfig.BUILDING_PRODUCTION[K.FISHER]
	assert_eq(int(fisher[0]), R.FOOD, "Rybak daje żywność")
	assert_true(FileAccess.get_file_as_string(RATES_MIGRATION).contains("FISHER_FOOD = %s" % str(fisher[1])), "stawki Rybaka")
	assert_true(food_sql.contains("array%s" % str(fisher[1])), "tabela w private.food_production")
	var g2: Array = TechTree.PRODUCTION_BONUS["G2"]
	assert_eq(int(g2[0]), R.FOOD, "G2 dotyczy żywności")
	assert_true(sql.contains("G2 = %d procent" % int(g2[1])), "premia G2")
	assert_true(sql.contains("MANOR = %d, FISHER = %d, BARRACKS = %d" % [K.MANOR, K.FISHER, K.BARRACKS]),
			"rodzaje budynków")
	var per_age := RecruitmentConfig.ARMY_PER_MANOR_LEVEL_BY_AGE
	assert_eq(per_age.size(), Ages.COUNT, "miejsca za Dwór w każdej epoce")
	assert_true(balance.contains("ARMY_PER_MANOR_LEVEL_BY_AGE = %s" % str(per_age)), "Dwór w epokach I–III")
	var n := Ages.LEVELS_PER_AGE
	var army_sql := FileAccess.get_file_as_string(ARMY_MIGRATION)
	assert_true(army_sql.contains(("select coalesce((select %d * least(greatest(b.level, 1), %d) + %d * least(greatest(b.level - %d, 0), %d)"
			+ "\n        + %d * least(greatest(b.level - %d, 0), %d)") % [per_age[0], n, per_age[1], n, n, per_age[2], 2 * n, n]),
			"wzór Dworu w private.army_limit")
	for kind: int in RecruitmentConfig.ARMY_PER_LEVEL:
		assert_true(army_sql.contains("when %d then %d" % [kind, RecruitmentConfig.ARMY_PER_LEVEL[kind]]),
				"%s w private.army_limit" % BuildingTypes.name_of(kind))
	assert_eq(army_sql.count(" then "), RecruitmentConfig.ARMY_PER_LEVEL.size(), "serwer nie liczy innych budynków")
	assert_true(balance.contains("przycina poziom do 0..%d" % Ages.MAX_TOTAL_LEVEL), "najwyższy poziom")
	assert_true(balance.contains("least(greatest(b.lvl, 0), %d)::integer" % Ages.MAX_TOTAL_LEVEL), "poziom w castle_buildings")
	return true


## Pole i spichlerz (#35): nowa wersja private.food_production w osobnej migracji zna Rybaka i Pole.
func test_farm_food_on_server() -> bool:
	var sql := FileAccess.get_file_as_string(BALANCE_MIGRATION)
	assert_true(not sql.is_empty(), "migracja Pola jest")
	# stawki od #1025 (ADR 0145: −10%) w nowszej wersji `private.food_production`
	var food_sql := FileAccess.get_file_as_string(FOOD_MIGRATION)
	var fisher: Array = EconomyConfig.BUILDING_PRODUCTION[K.FISHER]
	var farm: Array = EconomyConfig.BUILDING_PRODUCTION[K.FARM]
	assert_eq(int(farm[0]), R.FOOD, "Pole daje żywność")
	assert_true(sql.contains("FOOD_BASE = %d" % EconomyConfig.BASE_PER_HOUR[R.FOOD]), "żywność grodu")
	assert_true(FileAccess.get_file_as_string(RATES_MIGRATION).contains("FISHER_FOOD = %s" % str(fisher[1])), "stawki Rybaka")
	assert_true(FileAccess.get_file_as_string(RATES_MIGRATION).contains("FARM_FOOD = %s" % str(farm[1])), "stawki Pola")
	assert_true(food_sql.contains("when %d then (array%s)" % [K.FISHER, str(fisher[1])]), "tabela Rybaka w funkcji")
	assert_true(food_sql.contains("when %d then (array%s)" % [K.FARM, str(farm[1])]), "tabela Pola w funkcji")
	var farm_sql := FileAccess.get_file_as_string(FARM_MIGRATION)
	assert_true(farm_sql.contains("FISHER = %d, FARM = %d" % [K.FISHER, K.FARM]), "rodzaje budynków")
	assert_true(farm_sql.contains("G2 = %d procent" % int((TechTree.PRODUCTION_BONUS["G2"] as Array)[1])), "premia G2")
	return true


## Serwer zna tylko Rybaka, Pole, G2 i G8 jako źródła żywności. Nowe źródło bez migracji rozjechałoby limity.
func test_food_sources_known_to_server() -> bool:
	for kind: int in EconomyConfig.BUILDING_PRODUCTION:
		var entry: Array = EconomyConfig.BUILDING_PRODUCTION[kind]
		if int(entry[0]) == R.FOOD:
			assert_true(kind == K.FISHER or kind == K.FARM, "żywność dają tylko Rybak i Pole")
	var food_sql := FileAccess.get_file_as_string(FOOD_MIGRATION)
	for code: String in TechTree.PRODUCTION_BONUS:
		var bonus: Array = TechTree.PRODUCTION_BONUS[code]
		if int(bonus[0]) == R.FOOD:
			assert_true(code in ["G2", "G8"], "premię do żywności dają tylko G2 i G8")
			assert_true(food_sql.contains("private.tech_level(p_castle, '%s') >= 1" % code), "%s w private.food_production" % code)
	assert_true(food_sql.contains("'G8') >= 1 then %d else 0 end" % int((TechTree.PRODUCTION_BONUS["G8"] as Array)[1])), "premia G8")
	return true


## Serwer czyta budynki z zapisu jako [id, rodzaj, poziom, ...], a badania z `research.done`.
func test_save_layout_read_by_server() -> bool:
	var grid := _grid(3)
	var entry := ((grid.save_data()["buildings"] as Array)[0]) as Array
	assert_eq(entry.size(), 7, "7 pól na budynek")
	assert_eq(int(entry[1]), K.MANOR, "rodzaj na drugim miejscu")
	assert_eq(int(entry[2]), 3, "poziom na trzecim")
	var research := Research.new()
	research.done["G2"] = true
	assert_true((research.save_data()["done"] as Array).has("G2"), "zbadane kody w research.done")
	return true


## ADR 0168: Kwatery dają 4 miejsca za poziom, Dwór drużyny, Plac łuczniczy i Masztalnia po 2, każdy budynek osobno,
## a plac budowy i inne budynki nic.
func test_class_buildings_raise_army_limit() -> bool:
	var grid := _grid(5)
	assert_eq(Recruitment.army_limit(grid), 50, "sam Dwór 5")
	grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 5)
	assert_eq(Recruitment.army_limit(grid), 70, "Kwatery 5: +20")
	for kind: int in [K.WARBAND_HOUSE, K.ARCHERY_RANGE, K.STABLE]:
		grid.place_kind(_free_cell(grid, kind), kind, 5)
	assert_eq(Recruitment.army_limit(grid), 100, "trzy budynki klas 5: po +10")
	grid.place_kind(_free_cell(grid, K.STABLE), K.STABLE, 3)
	assert_eq(Recruitment.army_limit(grid), 106, "druga Masztalnia też się liczy")
	grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 0)
	grid.place_kind(_free_cell(grid, K.SIEGE_WORKSHOP), K.SIEGE_WORKSHOP, 5)
	assert_eq(Recruitment.army_limit(grid), 106, "plac budowy i Warsztat machin bez miejsc")
	return true


## Kryterium: armia ponad limit miejsc nie idzie do ataku, obcięta o całe oddziały od końca.
func test_fit_attack_slot_limit() -> bool:
	var grid := _grid(2)
	assert_eq(Recruitment.army_limit(grid), 20, "Dwór 2: 20 miejsc")
	# Chłopi jedzą 2 Ży/h (ADR 0145): 20 chłopów je 40, a gród z Rybakiem 1 daje 56, więc blokuje dopiero limit miejsc
	grid.place_kind(_free_cell(grid, K.FISHER, true), K.FISHER, 1)
	var army: Array = [[U.PEASANT, 10], [U.PEASANT, 10], [U.PEASANT, 5]]
	assert_eq(Recruitment.fit_attack(army, grid, Research.new()), [[U.PEASANT, 10], [U.PEASANT, 10]],
			"trzeci oddział przekroczyłby 20 miejsc i zostaje")
	assert_eq(Recruitment.fit_attack([[U.PEASANT, 10], [U.PEASANT, 10]], grid, Research.new()).size(), 2,
			"równo w limicie przechodzi")
	return true


## Kryterium: armia, której utrzymanie przekracza produkcję żywności, nie idzie do ataku.
func test_fit_attack_upkeep_limit() -> bool:
	var grid := _grid(5)
	var research := Research.new()
	assert_eq(Recruitment.upkeep_limit(grid, research), 20, "sam gród: 20 Ży/h")
	# konny je 4, topornik 2 (ADR 0145)
	var army: Array = [[U.RIDER, 5], [U.AXE_WARRIOR, 1]]
	assert_eq(Recruitment.fit_attack(army, grid, research), [[U.RIDER, 5]], "jeźdźcy jedzą 20, topornik już nie")
	grid.place_kind(_free_cell(grid, K.FISHER, true), K.FISHER, 1)
	assert_eq(Recruitment.fit_attack(army, grid, research), army, "z Rybakiem całość się mieści")
	return true


## Kolejność oddziałów zostaje, a wynik jest ten sam przy każdym wywołaniu.
func test_fit_attack_keeps_prefix_and_is_deterministic() -> bool:
	var grid := _grid(1)
	var army: Array = [[U.AXE_WARRIOR, 4], [U.RIDER, 3], [U.AXE_WARRIOR, 4]]
	var a := Recruitment.fit_attack(army, grid, Research.new())
	assert_eq(a, Recruitment.fit_attack(army, grid, Research.new()), "ten sam zamek → ta sama armia")
	assert_eq(a, army.slice(0, a.size()), "początek listy w tej samej kolejności")
	assert_eq(a.size(), 2, "trzeci oddział przekroczyłby 10 miejsc")
	return true


## Odmowy serwera mają czytelne komunikaty mieszczące się w pasku (font 8 px, 320 px).
func test_error_messages() -> bool:
	for code: String in ["army_over_limit", "army_over_upkeep", "unsupported_version"]:
		var text := AttackStart.error_message(code)
		assert_true(text != AttackStart.error_message("cokolwiek"), "%s: własny komunikat" % code)
		assert_true(text.length() <= 50, "%s: mieści się w pasku" % code)
	return true


## #354, ADR 0008: wersja gry bez packa na serwerze nie atakuje, a gracz wie, że ma zaktualizować grę.
func test_unsupported_version_asks_for_update() -> bool:
	assert_true(AttackStart.error_message("unsupported_version").contains("Zaktualizuj"), "komunikat o aktualizacji")
	assert_eq(SupabaseClient.edge_error(HTTPRequest.RESULT_SUCCESS, 409, '{"error":"unsupported_version"}'),
			"unsupported_version", "kod 409 dochodzi do komunikatu")
	assert_true(AttackLaunch.request("x", AttackPlan.new())["sim_version"] as int > 0, "wersja symulacji w żądaniu")
	return true
