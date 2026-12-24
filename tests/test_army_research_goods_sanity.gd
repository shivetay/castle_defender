extends TestCase
## Badania, wojsko i towary bez zaufanej edycji lokalnej (#281). Serwer (`*_army_research_goods_sanity.sql`)
## odrzuca zapis zamku z technologią bez wymagań, jednostką bez technologii, towarem ponad zbrojownię
## i przyrostem szybszym niż badanie, szkolenie albo produkcja w grze. Tabele w migracji muszą być te same
## co w grze; test składa je z klas gry i szuka w komentarzu i w funkcji migracji.

const MIGRATION := "res://supabase/migrations/20261124150000_army_research_goods_sanity.sql"
## Czasy badań do epoki VI (#1084). Drzewko sprawdzamy w najnowszej migracji z `private.tech_tree`
## (_latest_tree_migration), żeby kolejna wersja drzewka nie została przy starej migracji.
const TIME_MIGRATION := "res://supabase/migrations/20270501100000_age_six_balance.sql"
const MIGRATIONS_DIR := "res://supabase/migrations"
## Tempo wytwórców do poziomu 30 (#1084) ma najnowsza wersja `private.goods_plan`.
const BALANCE_MIGRATION := "res://supabase/migrations/20270501100000_age_six_balance.sql"
## Najnowsze przepisy (#965: pistolet Puszkarza).
const RECIPES_MIGRATION := "res://supabase/migrations/20270610100000_drummer.sql"
## Najnowsza liczba towarów (#965: pistolet).
const GOODS_MIGRATION := "res://supabase/migrations/20270610100000_drummer.sql"
## Najnowsze tabele jednostek (#1090: Minier i Pontonier, ADR 0235).
const UNITS_MIGRATION := "res://supabase/migrations/20270615100000_powder_miner_pontoneer.sql"
## Najnowsze `private.unit_rules` (#1090: Minier i Pontonier, ADR 0235).
const RULES_MIGRATION := "res://supabase/migrations/20270615100000_powder_miner_pontoneer.sql"


func _sql() -> String:
	return FileAccess.get_file_as_string(MIGRATION)


## Ścieżka najnowszej (po nazwie z datą) migracji, która definiuje `private.tech_tree`.
func _latest_tree_migration() -> String:
	var files: Array[String] = []
	files.assign(DirAccess.get_files_at(MIGRATIONS_DIR))
	files.sort()
	for i in range(files.size() - 1, -1, -1):
		var path := "%s/%s" % [MIGRATIONS_DIR, files[i]]
		if files[i].ends_with(".sql") and FileAccess.get_file_as_string(path).contains(
				"create or replace function private.tech_tree()"):
			return path
	return ""


## Drzewko jak `private.tech_tree`: {"kod": [epoka, ["wymagany", ...]], ...} w kolejności TechTree.TECHS.
func _tech_tree() -> String:
	var parts: Array[String] = []
	for row: Array in TechTree.TECHS:
		var req: Array[String] = []
		for code: String in row[5]:
			req.append("\"%s\"" % code)
		parts.append("\"%s\": [%d, [%s]]" % [row[0], int(row[3]), ", ".join(req)])
	return "{" + ", ".join(parts) + "}"


## Jednostki jak `private.unit_rules`: [[epoka, "technologia", budynek], ...] w kolejności UnitTypes.Unit.
func _unit_rules() -> String:
	var parts: Array[String] = []
	for unit in UnitTypes.count():
		parts.append("[%d, \"%s\", %d]" % [UnitTypes.age(unit), UnitTypes.required_tech(unit), UnitTypes.building(unit)])
	return "[" + ", ".join(parts) + "]"


## Przepisy jak `private.goods_recipes`: [[budynek wytwórcy, od poziomu, cykle/h, {"towar": ilość}], ...].
func _recipes() -> String:
	var parts: Array[String] = []
	for row: Array in GoodsConfig.RECIPES:
		var outs: Array[String] = []
		var goods: Array = (row[5] as Dictionary).keys()
		goods.sort()
		for good: int in goods:
			outs.append("\"%d\": %d" % [good, int(row[5][good])])
		parts.append("[%d, %d, %d, {%s}]" % [_producer_kind(row[0] as String), int(row[1]), int(row[2]), ", ".join(outs)])
	return "[" + ", ".join(parts) + "]"


static func _producer_kind(producer: String) -> int:
	for kind: int in GoodsConfig.PRODUCER_KINDS:
		if GoodsConfig.PRODUCER_KINDS[kind] == producer:
			return kind
	return -1


func test_tech_tree_matches_game() -> bool:
	var path := _latest_tree_migration()
	var sql := FileAccess.get_file_as_string(path)
	assert_true(not sql.is_empty(), "migracja jest")
	var tree := _tech_tree()
	assert_true(sql.contains("TECH_TREE = " + tree), "drzewko w komentarzu")
	assert_true(sql.contains("select '" + tree + "'::jsonb"), "drzewko w funkcji")
	return true


## Czas badań na serwerze jest od migracji `*_research_fixed_cost.sql` stały w epoce
## (tests/test_research_fixed_cost.gd); tu zostaje sprawdzenie liczby badaczy.
func test_research_time_matches_game() -> bool:
	var sql := _sql()
	var tree := FileAccess.get_file_as_string(TIME_MIGRATION)
	assert_true(tree.contains("BASE_TIME_S = %s" % str(ResearchConfig.BASE_TIME_S)), "czasy epok w komentarzu")
	assert_true(sql.contains("RESEARCHERS = %d" % ResearchConfig.RESEARCHERS), "jeden badacz")
	return true


func test_unit_rules_match_game() -> bool:
	var sql := _sql()
	var units_sql := FileAccess.get_file_as_string(RULES_MIGRATION)
	var rules := _unit_rules()
	assert_true(units_sql.contains("UNIT_RULES = " + rules), "jednostki w komentarzu")
	assert_true(units_sql.contains("select '" + rules + "'::jsonb"), "jednostki w funkcji")
	assert_true(sql.contains("SQUAD_SIZE = %d" % RecruitmentConfig.SQUAD_SIZE), "rozmiar oddziału")
	var era := str(UnitTypes.ERA_I_ONLY)
	assert_true(sql.contains("ERA_I_ONLY = " + era), "jednostki tylko na epokę I w komentarzu")
	assert_eq(sql.count("= any (array%s)" % era), 2, "jednostki tylko na epokę I w funkcji")
	return true


## Czas szkolenia na serwerze (najnowsze `private.train_ms`, #387, #104 w BALANCE_MIGRATION) to
## RecruitmentConfig.train_ms dla każdej jednostki i poziomu 1–15 (wyższe jak 15).
func test_train_time_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(UNITS_MIGRATION)
	var times := str(RecruitmentConfig.TRAIN_TIME_S)
	var speed := str(RecruitmentConfig.TRAINING_SPEED_PERCENT)
	assert_true(sql.contains("TRAIN_TIME_S = " + times), "czasy w komentarzu")
	assert_true(sql.contains("coalesce((array%s)[p_unit + 1], 0)" % times), "czasy w funkcji")
	# tempo poziomów 1–30: najnowsze `private.train_ms` (#1084)
	var balance := FileAccess.get_file_as_string(BALANCE_MIGRATION)
	assert_true(balance.contains("TRAINING_SPEED_PERCENT = " + speed), "tempo w komentarzu")
	assert_true(balance.contains("(array%s)[least(greatest(p_level, 1), %d)]" % [speed, Ages.MAX_TOTAL_LEVEL]),
			"tempo w funkcji, poziom do 30")
	for unit in UnitTypes.count():
		for level in range(1, Ages.MAX_TOTAL_LEVEL + 3):
			var pct: int = RecruitmentConfig.TRAINING_SPEED_PERCENT[clampi(level, 1, Ages.MAX_TOTAL_LEVEL) - 1]
			@warning_ignore("integer_division")
			var server: int = RecruitmentConfig.TRAIN_TIME_S[unit] * 1000 * 100 / pct
			assert_eq(server, RecruitmentConfig.train_ms(unit, level), "jednostka %d poziom %d" % [unit, level])
	return true


func test_goods_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(GOODS_MIGRATION)
	var recipes := _recipes()
	var recipes_sql := FileAccess.get_file_as_string(RECIPES_MIGRATION)
	assert_true(recipes_sql.contains("GOODS_RECIPES = " + recipes), "przepisy w komentarzu")
	assert_true(recipes_sql.contains("select '" + recipes + "'::jsonb"), "przepisy w funkcji")
	assert_true(sql.contains("GOODS_COUNT = %d" % GoodsConfig.count()), "liczba towarów")
	# zapis starszego klienta (22 towary przed #462, 24 przed #463, 26 przed #464, 28 przed #465, 30 przed #620,
	# 31 przed #621, 35 przed #616, 36 przed #534, 37 przed #819, 38 przed #962, 40 przed #963, 41 przed #964, 42 przed #470, 44 przed #1087, 46 przed #643, 47 przed #965, 48 przed #1091) dalej przechodzi
	assert_true(sql.contains("jsonb_array_length(v_amounts) not in (22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42, 44, 46, 47, 48, %d)" % GoodsConfig.count()),
			"liczba towarów w funkcji")
	assert_eq(sql.count("generate_series(0, %d)" % (GoodsConfig.count() - 1)), 2, "towary w zapasach i planie produkcji")
	assert_true(sql.contains("ARMORY_CAPACITY = %d" % GoodsConfig.ARMORY_CAPACITY), "pojemność zbrojowni")
	assert_true(sql.contains("if x > %d then" % GoodsConfig.ARMORY_CAPACITY), "pojemność w funkcji")
	for good in GoodsConfig.count():
		assert_eq(GoodsConfig.capacity(good), GoodsConfig.ARMORY_CAPACITY, "jedna pojemność dla towaru %d" % good)
	var pct := str(GoodsConfig.LEVEL_PERCENT)
	var balance := FileAccess.get_file_as_string(BALANCE_MIGRATION)
	assert_true(balance.contains("LEVEL_PERCENT = " + pct), "tempo poziomów w komentarzu")
	assert_true(balance.contains("(array%s)[least(b.lvl, %d)]" % [pct, Ages.MAX_TOTAL_LEVEL]), "tempo poziomów w funkcji")
	for recipe in GoodsConfig.RECIPES.size():
		assert_true(_producer_kind(GoodsConfig.RECIPES[recipe][0] as String) >= 0, "wytwórca %d ma budynek" % recipe)
	return true


## Zapisy gry mają pola, z których serwer liczy przyrost: oddziały [id, rodzaj, liczba], zlecenia
## z `unit` i `building_id`, misję zwiadu z `units` i trwające badanie z `code`.
func test_saves_have_server_fields() -> bool:
	var r := Recruitment.new()
	var id := r.add_squad(UnitTypes.Unit.AXE_WARRIOR, 3)
	var o := Recruitment.Order.new()
	o.unit = UnitTypes.Unit.AXE_WARRIOR
	o.building_id = 7
	o.squad_id = id
	r.orders.append(o)
	var saved: Dictionary = r.save_data()
	assert_eq(str((saved["squads"] as Array)[0]), str([id, UnitTypes.Unit.AXE_WARRIOR, 3]), "oddział [id, rodzaj, liczba]")
	var order: Dictionary = (saved["orders"] as Array)[0]
	assert_eq(int(order["unit"]), UnitTypes.Unit.AXE_WARRIOR, "rodzaj w zleceniu")
	assert_eq(int(order["building_id"]), 7, "budynek w zleceniu")
	var research := Research.new()
	research.jobs = [Research.Job.new("A1", 0, 0, [] as Array[int])]
	var rd: Dictionary = research.save_data()
	assert_eq(str((rd["active"] as Dictionary)["code"]), "A1", "kod trwającego badania")
	var goods := Goods.new(0)
	assert_eq(((goods.save_data()["amounts"]) as Array).size(), GoodsConfig.count(), "zapasy wszystkich towarów")
	var sql := _sql()
	assert_true(sql.contains("p_castle -> 'research' -> 'active' -> 'code'"), "serwer czyta trwające badanie")
	assert_true(sql.contains("p_castle -> 'scout' -> 'mission' -> 'units'"), "serwer czyta zwiadowców na misji")
	assert_true(sql.contains("x.e -> 'building_id'"), "serwer czyta budynek zlecenia")
	return true
