extends TestCase
## Test pgTAP z ciągami zapisów (goods_replay_test.sql) zgadza się z produkcją gry i obejmuje towary z dwóch przepisów.

const Replay := preload("res://tests/goods_replay.gd")


func test_fixture_is_current() -> bool:
	assert_true(FileAccess.get_file_as_string(Replay.PATH) == Replay.sql(),
			"%s nieaktualny: godot --headless --path . --script res://tools/make_goods_replay.gd" % Replay.PATH)
	return true


func test_castles_cover_goods_with_two_recipes() -> bool:
	var recipes := {}
	for row: Array in GoodsConfig.RECIPES:
		for good: int in row[5] as Dictionary:
			if not recipes.has(good):
				recipes[good] = []
			(recipes[good] as Array).append(row)
	var castles := Replay.castles()
	var pairs := 0
	for good: int in recipes:
		if (recipes[good] as Array).size() < 2:
			continue
		pairs += 1
		for row: Array in recipes[good] as Array:
			assert_true(_has_castle(castles, row[0] as String, ""), "%s: zamek wytwórcy" % GoodsConfig.NAMES[good])
			for input: int in row[4] as Dictionary:
				for other: Array in GoodsConfig.RECIPES:
					if (other[5] as Dictionary).has(input):
						assert_true(_has_castle(castles, row[0] as String, other[0] as String),
								"%s: zamek bez %s" % [GoodsConfig.NAMES[good], other[0]])
	assert_true(pairs >= 2, "cięciwy i strzały mają po dwa przepisy")
	return true


## Zamki ze wszystkimi dostawcami: jest krótki zapis, w którym przybywa towaru, a w zamku wytwórcy każdy jego czynny
## przepis coś daje (w zamkach ze wszystkimi żelaza nie starcza dla każdego), więc zmiana w produkcji nie opróżni
## ciągu po cichu.
func test_replay_produces_goods_in_short_saves() -> bool:
	for castle in Replay.castles():
		if castle["without"] != "":
			continue
		var run := Replay.cached(castle)
		var made := {}
		var previous := {}
		var short_growth := false
		for step: Array in run["steps"] as Array:
			var amounts: Dictionary = step[1]
			for good: String in amounts:
				made[int(good)] = true
				if int(step[0]) <= 8000 and int(amounts[good]) > int(previous.get(good, 0)):
					short_growth = true
			previous = amounts
		assert_true(short_growth, "%s: krótki zapis z nowym towarem" % castle["name"])
		if castle["target"] == "":
			continue
		for good in Replay.target_goods(castle):
			assert_true(made.has(good), "%s: powstaje %s" % [castle["name"], GoodsConfig.NAMES[good]])
	return true


func test_replay_is_deterministic() -> bool:
	var first: Dictionary = Replay.castles()[0]
	assert_eq(Replay.replay(first), Replay.replay(first), "ten sam zamek daje ten sam ciąg")
	return true


## Czy jest zamek badanego wytwórcy `producer` bez dostawcy `without` (pusty: ze wszystkimi).
func _has_castle(castles: Array[Dictionary], producer: String, without: String) -> bool:
	return castles.any(func(castle: Dictionary) -> bool:
		return castle["target"] == producer and castle["without"] == without)
