extends TestCase
## Zużycie towarów na serwerze (#493, ADR 0035): serwer liczy dolną granicę zużycia każdego towaru z przyrostu,
## rekrutacji, pułapek i wejść dalszych wytwórców. Test pilnuje, że migracja `*_goods_consumption.sql` zna te same
## liczby co gra (UnitTypes.goods_cost, TrapConfig.GOODS_COST, GoodsConfig.RECIPES) i że łańcuch spełnia założenia
## rachunku serwera (jedno wyjście przepisu z wejściami, wejścia od wcześniejszych wytwórców).

const MIGRATION := "res://supabase/migrations/20261130200000_goods_consumption.sql"
## Najnowsza wersja `private.goods_recipe_inputs` (#1087: karabin i granat).
const RECIPES_MIGRATION := "res://supabase/migrations/20270501150000_powder_from_saltpetre.sql"
## Najnowsze towary jednostek `private.unit_goods_cost` (#1089: artyleria epoki VI).
const UNITS_MIGRATION := "res://supabase/migrations/20270501140000_age_six_artillery.sql"
## Najnowsza wersja `private.goods_balance` (ADR 0156: towar z dwóch przepisów; #643: 47 towarów).
const BALANCE_MIGRATION := "res://supabase/migrations/20270501150000_powder_from_saltpetre.sql"


## {towar: ilość} jak w migracji: klucze rosnąco, np. {"6": 1, "8": 1}, pusty słownik to {}.
static func _dict(d: Dictionary) -> String:
	var keys: Array = d.keys()
	keys.sort()
	var parts: Array[String] = []
	for k: int in keys:
		parts.append("\"%d\": %d" % [k, int(d[k])])
	return "{" + ", ".join(parts) + "}"


static func _list(items: Array) -> String:
	var parts: Array[String] = []
	for d: Dictionary in items:
		parts.append(_dict(d))
	return "[" + ", ".join(parts) + "]"


func test_unit_goods_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(UNITS_MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var costs: Array = []
	for unit in UnitTypes.count():
		costs.append(UnitTypes.goods_cost(unit))
	var units := _list(costs)
	assert_true(sql.contains("UNIT_GOODS_COST = " + units), "towary jednostek w komentarzu")
	assert_true(sql.contains("'" + units + "'::jsonb"), "towary jednostek w funkcji")
	assert_eq(_dict(UnitTypes.goods_cost(2)), "{\"%d\": 1, \"%d\": 30}" % [GoodsConfig.Good.BOW, GoodsConfig.Good.ARROW],
			"Łucznik: łuk i 30 strzał (#862)")
	return true


func test_trap_goods_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var traps := _list(TrapConfig.GOODS_COST)
	assert_eq(TrapConfig.GOODS_COST.size(), TrapConfig.count(), "towary każdej pułapki")
	assert_true(sql.contains("TRAP_GOODS_COST = " + traps), "towary pułapek w komentarzu")
	assert_true(sql.contains("'" + traps + "'::jsonb"), "towary pułapek w funkcji")
	assert_true(sql.contains("for k in 0 .. %d loop" % (TrapConfig.count() - 1)), "wszystkie rodzaje pułapek")
	return true


func test_recipe_inputs_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(RECIPES_MIGRATION)
	var inputs: Array = []
	for row: Array in GoodsConfig.RECIPES:
		inputs.append(row[4])
	var text := _list(inputs)
	assert_true(sql.contains("GOODS_RECIPE_INPUTS = " + text), "wejścia towarów w komentarzu")
	assert_true(sql.contains("select '" + text + "'::jsonb"), "wejścia towarów w funkcji")
	var balance := FileAccess.get_file_as_string(BALANCE_MIGRATION)
	assert_true(balance.contains("v_n constant integer := %d;" % GoodsConfig.count()), "liczba towarów")
	return true


## Serwer zakłada, że przepis z wejściami towarów ma jedno wyjście towaru i że jego wejścia robią tylko wcześniejsze
## przepisy (kolejność GoodsConfig.RECIPES), więc liczy łańcuch od końca w jednym przebiegu. W tej samej kolejności
## liczy klient (Goods.advance, #508), więc długa nieobecność też liczy cały łańcuch w jednym przebiegu.
func test_chain_fits_server_rules() -> bool:
	for i in GoodsConfig.RECIPES.size():
		var row: Array = GoodsConfig.RECIPES[i]
		var goods_in: Dictionary = row[4]
		if goods_in.is_empty():
			continue
		assert_eq((row[5] as Dictionary).size(), 1, "przepis %d z wejściami ma jedno wyjście" % i)
		for good: int in goods_in:
			for j in GoodsConfig.RECIPES.size():
				if (GoodsConfig.RECIPES[j][5] as Dictionary).has(good):
					assert_true(j < i, "towar %d dla przepisu %d robi wcześniejszy przepis %d" % [good, i, j])
		var producer: String = row[0]
		assert_true(GoodsConfig.PRODUCERS.has(producer), "wytwórca %s w kolejności" % producer)
	return true


## Kody odrzucenia w kolejności etapów (ADR 0035).
func test_error_codes() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("(array['goods_too_fast', 'unit_no_goods', 'trap_no_goods', 'goods_no_inputs'])[v_stage]"),
			"cztery kody w kolejności")
	return true
