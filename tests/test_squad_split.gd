extends TestCase
## Dzielenie oddziału na pół (Recruitment.split, #1299): połowa wyszkolonych (w dół) przechodzi do nowego oddziału,
## za darmo; oddział źródłowy zachowuje id i zlecenia szkolenia. Przy stratach czekających na serwer nic się nie dzieli.

const U := UnitTypes.Unit


func _counts(r: Recruitment, unit: int) -> Array[int]:
	var out: Array[int] = []
	for s in r.squads_of(unit):
		out.append(s.count)
	return out


func test_halves_largest_squad() -> bool:
	var r := Recruitment.new()
	r.add_squad(U.SHIELDBEARER, 4)
	var big := r.add_squad(U.SHIELDBEARER, 9)
	assert_true(r.can_split(U.SHIELDBEARER), "da się podzielić")
	assert_eq(r.split(U.SHIELDBEARER), Recruitment.Result.OK, "wynik podziału")
	assert_eq(_counts(r, U.SHIELDBEARER), [4, 5, 4] as Array[int], "9 → 5 i 4, nowy na końcu")
	assert_eq(r.squad(big).count, 5, "źródłowy zachowuje id i większą połowę")
	assert_eq(r.army_size(), 13, "liczba jednostek się nie zmienia")
	return true


func test_preferred_squad_is_split() -> bool:
	var r := Recruitment.new()
	var small := r.add_squad(U.SHIELDBEARER, 4)
	r.add_squad(U.SHIELDBEARER, 10)
	assert_eq(r.split(U.SHIELDBEARER, small), Recruitment.Result.OK, "wynik podziału")
	assert_eq(_counts(r, U.SHIELDBEARER), [2, 10, 2] as Array[int], "dzieli wskazany oddział")
	return true


func test_preferred_of_other_kind_falls_back_to_largest() -> bool:
	var r := Recruitment.new()
	var archers := r.add_squad(U.ARCHER, 6)
	r.add_squad(U.SHIELDBEARER, 6)
	assert_eq(r.split(U.SHIELDBEARER, archers), Recruitment.Result.OK, "wynik podziału")
	assert_eq(_counts(r, U.SHIELDBEARER), [3, 3] as Array[int], "dzieli oddział wybranej jednostki")
	assert_eq(_counts(r, U.ARCHER), [6] as Array[int], "inny rodzaj bez zmian")
	return true


func test_nothing_to_split() -> bool:
	var r := Recruitment.new()
	r.add_squad(U.SHIELDBEARER, 1)
	r.add_squad(U.ARCHER, 8)
	assert_true(not r.can_split(U.SHIELDBEARER), "jednej jednostki nie dzieli")
	assert_eq(r.split(U.SHIELDBEARER), Recruitment.Result.NOTHING_TO_SPLIT, "wynik podziału")
	assert_eq(_counts(r, U.SHIELDBEARER), [1] as Array[int], "liczby w oddziałach")
	return true


func test_training_stays_with_source() -> bool:
	var r := Recruitment.new()
	var a := r.add_squad(U.SHIELDBEARER, 6)
	var o := Recruitment.Order.new()
	o.unit = U.SHIELDBEARER
	o.squad_id = a
	r.orders.append(o)
	assert_eq(r.split(U.SHIELDBEARER), Recruitment.Result.OK, "wynik podziału")
	var made := r.squads_of(U.SHIELDBEARER)[1].id
	assert_eq(o.squad_id, a, "szkolona jednostka trafi do źródłowego")
	assert_eq(r.pending_for(made), 0, "nowy bez zleceń")
	assert_true(made != a, "nowe id")
	return true


func test_defense_orders_stay_with_source() -> bool:
	var r := Recruitment.new()
	var a := r.add_squad(U.SHIELDBEARER, 8)
	var plan := DefensePlan.new()
	var order := plan.set_task(a, DefensePlan.Task.PATROL)
	assert_eq(r.split(U.SHIELDBEARER), Recruitment.Result.OK, "wynik podziału")
	var made := r.squads_of(U.SHIELDBEARER)[1].id
	assert_eq(plan.order_for(a), order, "źródłowy zachowuje rozkaz")
	assert_eq(plan.order_for(made), null, "nowy bez rozkazu, jak świeżo wyszkolony")
	return true


func test_pending_losses_block_split() -> bool:
	var r := Recruitment.new()
	var a := r.add_squad(U.SHIELDBEARER, 6)
	r.held.append({"attack": "x", "squad": a, "unit": U.SHIELDBEARER, "n": 1, "at_ms": 0})
	assert_true(not r.can_split(U.SHIELDBEARER), "nie dzieli")
	assert_eq(r.split(U.SHIELDBEARER), Recruitment.Result.LOSSES_PENDING, "wynik podziału")
	assert_eq(_counts(r, U.SHIELDBEARER), [6] as Array[int], "liczby w oddziałach")
	return true


func test_split_survives_save() -> bool:
	var r := Recruitment.new()
	r.add_squad(U.SHIELDBEARER, 7)
	r.split(U.SHIELDBEARER)
	var loaded := Recruitment.new()
	loaded.load_data(r.save_data(), BuildGrid.new(TerrainMap.generate(1337)), 0)
	assert_eq(_counts(loaded, U.SHIELDBEARER), [4, 3] as Array[int], "po wczytaniu")
	assert_eq(loaded.add_squad(U.ARCHER), r.add_squad(U.ARCHER), "kolejne id bez kolizji")
	return true


func test_split_is_deterministic() -> bool:
	var results: Array = []
	for _run in 2:
		var r := Recruitment.new()
		r.add_squad(U.SHIELDBEARER, 10)
		for _i in 3:
			r.split(U.SHIELDBEARER)
		results.append(_counts(r, U.SHIELDBEARER))
	assert_eq(results[0], results[1], "kolejne dzielenie")
	# 10 → 5+5, potem pierwsza 5 → 3+2, potem druga 5 → 3+2
	assert_eq(results[0], [3, 3, 2, 2] as Array[int], "kolejne dzielenie")
	return true
