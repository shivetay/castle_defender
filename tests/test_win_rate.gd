extends TestCase
## Pomiar odsetka wygranych (tools/win_rate.gd, #1364, #723, ADR 0240): te same bitwy w obu wersjach gry i progi decyzji.

const WinRate := preload("res://tools/win_rate.gd")


## Pomiar bez bitew: `per_age` bitew obu armii w każdej epoce, z nich `wins[epoka]` wygranych na armię.
static func _rows(wins: Array, per_age: int = 100, artillery_wins: Array = []) -> Dictionary:
	var text := WinRate.HEADER + "\n"
	for age in wins.size():
		for army: String in [WinRate.INFANTRY, WinRate.ARTILLERY]:
			var won := int(wins[age]) if army == WinRate.INFANTRY or artillery_wins.is_empty() else int(artillery_wins[age])
			for nr in per_age:
				text += "%d,maly,%s,100,%d,%d,60,50,czas\n" % [age + 1, army, nr, 1 if nr < won else 0]
	return WinRate.parse(text)


func test_same_battle_every_time() -> bool:
	var a := WinRate.row_of(0, "maly", WinRate.INFANTRY, 90, 0)
	assert_eq(a, WinRate.row_of(0, "maly", WinRate.INFANTRY, 90, 0), "ten sam zestaw daje ten sam wynik")
	assert_eq(a.split(",").size(), WinRate.HEADER.split(",").size(), "wiersz ma wszystkie pola")
	assert_eq(WinRate.parse(WinRate.HEADER + "\n" + a + "\n").size(), 1, "nagłówek nie jest bitwą")
	return true


func test_armies_fit_game_limits() -> bool:
	for age in Ages.COUNT:
		var limit := AttackPlan.max_squads(age)
		var most := limit * BattleConfig.ATTACK_WAVES * RecruitmentConfig.SQUAD_SIZE
		for army in WinRate.armies_of(age):
			var squads := WinRate.army_of(age, army, most)
			var sizes := WinRate.waves_of(squads.size(), limit)
			assert_true(AttackPlan.sizes_ok(sizes, limit, limit, squads.size(), AttackPlan.units_of(squads)),
					"fale epoki %d, %s" % [age + 1, army])
			var guns := 0
			for s: Array in squads:
				guns += 1 if BattleConfig.ARTILLERY.has(int(s[0])) else 0
				assert_true(UnitTypes.age(int(s[0])) <= age, "jednostka z epoki %d" % (age + 1))
			assert_eq(guns > 0, army == WinRate.ARTILLERY, "działa tylko w składzie z artylerią")
	return true


func test_big_castle_is_bigger() -> bool:
	for age in Ages.COUNT:
		var first := BotRoster.first_of_age(age)
		var small := WinRate.box_of(WinRate.castle_of(first + int(WinRate.RANKS["maly"][0]), false).grid)
		var big := WinRate.box_of(WinRate.castle_of(first + int(WinRate.RANKS["duzy"][0]), true).grid)
		assert_true(big.get_area() > small.get_area(), "duży zamek epoki %d" % (age + 1))
	return true


func test_mismatched_measurements_are_refused() -> bool:
	var rows := _rows([50])
	assert_eq(WinRate.mismatch(rows, rows), "", "te same bitwy")
	assert_true(not WinRate.mismatch(rows, _rows([50], 90)).is_empty(), "brakuje bitew")
	assert_true(not WinRate.mismatch({}, {}).is_empty(), "brak pomiarów")
	return true


## Progi ADR 0240: średnio ponad 3 punkty albo ponad 6 w jednej epoce.
func test_longer_battle_threshold() -> bool:
	var before := _rows([50, 50, 50, 50, 50, 50])
	assert_true(not WinRate.needs_longer_battle(before, before), "bez zmian")
	assert_true(not WinRate.needs_longer_battle(before, _rows([47, 47, 47, 47, 47, 47])), "równo 3 punkty")
	assert_true(WinRate.needs_longer_battle(before, _rows([46, 46, 46, 46, 46, 46])), "średnio 4 punkty")
	assert_true(not WinRate.needs_longer_battle(before, _rows([44, 50, 50, 50, 50, 50])), "równo 6 w jednej epoce")
	assert_true(WinRate.needs_longer_battle(before, _rows([43, 50, 50, 50, 50, 50])), "7 w jednej epoce")
	assert_true(not WinRate.needs_longer_battle(before, _rows([60, 60, 60, 60, 60, 60])), "wzrost nie wydłuża bitwy")
	return true


## Do oceny spadku wchodzą tylko zestawy od 10% wygranych; reszta zaniżałaby średnią (ADR 0240).
func test_sets_with_few_wins_do_not_dilute() -> bool:
	var before := _rows([50, 50, 50, 50, 50, 9], 100, [50, 50, 50, 50, 9, 0])
	var measurable := WinRate.measurable_keys(before)
	assert_eq(measurable[4].size(), 200, "epoka IV cała")
	assert_eq(measurable[5].size(), 100, "epoka V tylko z piechotą")
	assert_eq(measurable[6].size(), 0, "epoka VI nie do oceny")
	assert_eq(WinRate.measurable_keys(_rows([10]))[1].size(), 200, "równo 10% wchodzi")
	assert_eq(WinRate.blind_sets(before), ["5 maly artyleria", "6 maly piechota", "6 maly artyleria"] as Array[String],
			"zestawy nie do oceny")
	# Średnio 3,4 punktu spadku w zestawach, w których go widać; ze ślepymi zestawami wyszłoby 2,6, poniżej progu.
	var after := _rows([46, 46, 46, 46, 47, 9], 100, [47, 47, 47, 47, 9, 0])
	assert_true(WinRate.needs_longer_battle(before, after), "ślepe zestawy nie zaniżają średniej")
	var text := WinRate.comparison(before, after)
	assert_true(text.contains("5 maly artyleria, 6 maly piechota, 6 maly artyleria."), "lista w porównaniu")
	assert_true(text.contains("| 6 | 0 z 200 | brak | brak | nie do oceny |"), "wiersz epoki VI")
	return true


func test_nothing_to_judge() -> bool:
	var lost := _rows([0, 0, 0, 0, 0, 0])
	assert_true(WinRate.comparison(lost, lost).contains("Limit bitwy: nie do oceny"), "same przegrane")
	assert_true(not WinRate.comparison(_rows([50]), _rows([50])).contains("Nie do oceny"), "bez ślepych zestawów")
	assert_true(WinRate.needs_gun_rule(lost, _rows([0, 0, 0, 0, 0, 0], 100, [6, 6, 6, 6, 6, 6])), "zysk dział widać od zera")
	return true


func test_gun_rule_threshold() -> bool:
	var before := _rows([50, 50, 50, 50, 50, 50])
	var same := [50, 50, 50, 50, 50, 50]
	assert_true(not WinRate.needs_gun_rule(before, _rows(same, 100, [55, 55, 55, 55, 55, 55])), "równo 5 punktów")
	assert_true(WinRate.needs_gun_rule(before, _rows(same, 100, [56, 56, 56, 56, 56, 56])), "6 punktów")
	assert_true(not WinRate.needs_gun_rule(before, _rows([70, 70, 70, 70, 70, 70], 100, same)), "zyskuje tylko piechota")
	return true
