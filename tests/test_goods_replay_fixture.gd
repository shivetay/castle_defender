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
			assert_true(_has_castle(castles, row[0] as String, ""), "%s: zamek z wytwórcą" % GoodsConfig.NAMES[good])
			for input: int in row[4] as Dictionary:
				for other: Array in GoodsConfig.RECIPES:
					if (other[5] as Dictionary).has(input):
						assert_true(_has_castle(castles, row[0] as String, other[0] as String),
								"%s: zamek bez %s" % [GoodsConfig.NAMES[good], other[0]])
	assert_true(pairs >= 2, "cięciwy i strzały mają po dwa przepisy")
	return true


func test_replay_is_deterministic_and_produces_goods() -> bool:
	var castles := Replay.castles()
	for castle in castles:
		if (castle["name"] as String).contains(", bez: "):
			continue
		var steps := Replay.replay(castle)["steps"] as Array
		var made := steps.any(func(step: Array) -> bool: return not (step[1] as Dictionary).is_empty())
		assert_true(made, "%s: coś powstaje" % castle["name"])
	assert_eq(Replay.replay(castles[0]), Replay.replay(castles[0]), "ten sam zamek daje ten sam ciąg")
	return true


## Czy jest zamek z wytwórcą `producer` i bez wytwórcy `without` (pusty: bez warunku).
func _has_castle(castles: Array[Dictionary], producer: String, without: String) -> bool:
	for castle in castles:
		var kinds: Array = (castle["buildings"] as Array).map(func(b: Array) -> String: return b[0])
		if kinds.has(producer) and not kinds.has(without):
			return true
	return false
