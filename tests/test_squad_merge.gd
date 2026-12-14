extends TestCase
## Łączenie oddziałów jednego rodzaju (Recruitment.merge): oddziały, które razem mieszczą się w
## RecruitmentConfig.SQUAD_SIZE, schodzą się do najwcześniejszego; garnizon Dworu łączy się tylko z garnizonem,
## a przy stratach czekających na serwer nic się nie łączy. Każdy wchłonięty oddział kosztuje
## RecruitmentConfig.MERGE_FOOD żywności.

const U := UnitTypes.Unit


## Gospodarka z zapasem żywności na każde łączenie.
func _rich() -> Economy:
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.FOOD] = 100_000
	return e


func _counts(r: Recruitment, unit: int) -> Array[int]:
	var out: Array[int] = []
	for s in r.squads_of(unit):
		out.append(s.count)
	return out


func test_three_small_squads_become_one() -> bool:
	var r := Recruitment.new()
	var first := r.add_squad(U.SHIELDBEARER, 3)
	r.add_squad(U.SHIELDBEARER, 3)
	r.add_squad(U.SHIELDBEARER, 4)
	assert_true(r.can_merge(U.SHIELDBEARER), "da się połączyć")
	assert_eq(r.merge(U.SHIELDBEARER, _rich()), Recruitment.Result.OK, "wynik łączenia")
	assert_eq(_counts(r, U.SHIELDBEARER), [10] as Array[int], "liczby w oddziałach")
	assert_eq(r.squads_of(U.SHIELDBEARER)[0].id, first, "zostaje najwcześniejszy oddział")
	assert_eq(r.army_size(), 10, "liczba jednostek się nie zmienia")
	assert_true(not r.can_merge(U.SHIELDBEARER), "nie łączy")
	return true


func test_only_whole_squads_that_fit() -> bool:
	var r := Recruitment.new()
	r.add_squad(U.SHIELDBEARER, 6)
	r.add_squad(U.SHIELDBEARER, 6)
	r.add_squad(U.SHIELDBEARER, 4)
	r.add_squad(U.SHIELDBEARER, 3)
	assert_eq(r.merge(U.SHIELDBEARER, _rich()), Recruitment.Result.OK, "wynik łączenia")
	# 4 dochodzi do pierwszej szóstki, 3 do drugiej; oddziałów się nie dzieli
	assert_eq(_counts(r, U.SHIELDBEARER), [10, 9] as Array[int], "liczby w oddziałach")
	return true


func test_nothing_to_merge() -> bool:
	var r := Recruitment.new()
	r.add_squad(U.SHIELDBEARER, 6)
	r.add_squad(U.SHIELDBEARER, 5)
	r.add_squad(U.ARCHER, 2)
	assert_true(not r.can_merge(U.SHIELDBEARER), "nie łączy")
	assert_eq(r.merge(U.SHIELDBEARER, _rich()), Recruitment.Result.NOTHING_TO_MERGE, "wynik łączenia")
	assert_eq(_counts(r, U.SHIELDBEARER), [6, 5] as Array[int], "liczby w oddziałach")
	return true


func test_other_units_untouched() -> bool:
	var r := Recruitment.new()
	r.add_squad(U.SHIELDBEARER, 2)
	r.add_squad(U.ARCHER, 2)
	r.add_squad(U.SHIELDBEARER, 2)
	r.add_squad(U.ARCHER, 2)
	assert_eq(r.merge(U.SHIELDBEARER, _rich()), Recruitment.Result.OK, "wynik łączenia")
	assert_eq(_counts(r, U.SHIELDBEARER), [4] as Array[int], "liczby w oddziałach")
	assert_eq(_counts(r, U.ARCHER), [2, 2] as Array[int], "liczby w oddziałach")
	return true


func test_training_moves_with_squad_and_counts_to_limit() -> bool:
	var r := Recruitment.new()
	var first := r.add_squad(U.SHIELDBEARER, 3)
	var second := r.add_squad(U.SHIELDBEARER, 2)
	var third := r.add_squad(U.SHIELDBEARER, 6)
	var o := Recruitment.Order.new()
	o.unit = U.SHIELDBEARER
	o.squad_id = second
	r.orders.append(o)
	var o2 := Recruitment.Order.new()
	o2.unit = U.SHIELDBEARER
	o2.squad_id = first
	r.orders.append(o2)
	assert_eq(r.merge(U.SHIELDBEARER, _rich()), Recruitment.Result.OK, "wynik łączenia")
	# 3+1 i 2+1 dają 7; szóstka nie wchodzi (7 + 6 > 10)
	assert_eq(_counts(r, U.SHIELDBEARER), [5, 6] as Array[int], "liczby w oddziałach")
	assert_eq(o.squad_id, first, "szkolona jednostka trafi do połączonego oddziału")
	assert_eq(r.pending_for(first), 2, "szkoleni w pierwszym")
	assert_eq(r.squad(second), null, "drugi wchłonięty")
	assert_true(r.squad(third) != null, "szóstka zostaje")
	return true


func test_garrison_merges_only_with_garrison() -> bool:
	var r := Recruitment.new()
	var a := r.add_squad(U.SHIELDBEARER, 2)
	var b := r.add_squad(U.SHIELDBEARER, 2)
	var c := r.add_squad(U.SHIELDBEARER, 2)
	var d := r.add_squad(U.SHIELDBEARER, 2)
	var garrison: Array[int] = [b, d]
	assert_eq(r.merge(U.SHIELDBEARER, _rich(), garrison), Recruitment.Result.OK, "wynik łączenia")
	assert_eq(r.squad(a).count, 4, "oddział a po łączeniu")
	assert_eq(r.squad(b).count, 4, "oddział b po łączeniu")
	assert_eq(r.squad(c), null, "oddział c wchłonięty")
	assert_eq(r.squad(d), null, "oddział d wchłonięty")
	return true


func test_pending_losses_block_merge() -> bool:
	var r := Recruitment.new()
	var a := r.add_squad(U.SHIELDBEARER, 2)
	r.add_squad(U.SHIELDBEARER, 2)
	r.held.append({"attack": "x", "squad": a, "unit": U.SHIELDBEARER, "n": 1, "at_ms": 0})
	assert_true(not r.can_merge(U.SHIELDBEARER), "nie łączy")
	assert_eq(r.merge(U.SHIELDBEARER, _rich()), Recruitment.Result.LOSSES_PENDING, "wynik łączenia")
	assert_eq(_counts(r, U.SHIELDBEARER), [2, 2] as Array[int], "liczby w oddziałach")
	return true


func test_merge_is_deterministic() -> bool:
	var sizes: Array[int] = [5, 1, 4, 7, 2, 3, 9, 1]
	var results: Array = []
	for _run in 2:
		var r := Recruitment.new()
		for n in sizes:
			r.add_squad(U.SHIELDBEARER, n)
		r.merge(U.SHIELDBEARER, _rich())
		results.append(_counts(r, U.SHIELDBEARER))
	assert_eq(results[0], results[1], "kolejne łączenie")
	# 5+1+4, 7+2+1, 3, 9 → pierwszy pasujący wcześniejszy oddział
	assert_eq(results[0], [10, 10, 3, 9] as Array[int], "kolejne łączenie")
	return true


func test_merge_costs_food_per_absorbed_squad() -> bool:
	var r := Recruitment.new()
	r.add_squad(U.SHIELDBEARER, 3)
	r.add_squad(U.SHIELDBEARER, 3)
	r.add_squad(U.SHIELDBEARER, 4)
	var e := Economy.new(0)
	var need := 2 * RecruitmentConfig.MERGE_FOOD
	assert_eq(r.merge_cost(U.SHIELDBEARER)[EconomyConfig.Res.FOOD], need, "dwa wchłonięte oddziały")
	e.amounts[EconomyConfig.Res.FOOD] = need - 1
	assert_eq(r.merge(U.SHIELDBEARER, e), Recruitment.Result.NO_RESOURCES, "za mało żywności")
	assert_eq(_counts(r, U.SHIELDBEARER), [3, 3, 4] as Array[int], "bez żywności nic się nie łączy")
	assert_eq(e.amounts[EconomyConfig.Res.FOOD], need - 1, "żywność nie schodzi")
	e.amounts[EconomyConfig.Res.FOOD] = need
	assert_eq(r.merge(U.SHIELDBEARER, e), Recruitment.Result.OK, "żywności starcza")
	assert_eq(e.amounts[EconomyConfig.Res.FOOD], 0, "żywność zeszła")
	return true
