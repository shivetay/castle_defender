extends TestCase
## Odcinki bez Kontrmin na karcie Kasztelanii (#711): które mury da się podkopać tak, że nikt z załogi tego nie usłyszy.

const MAIN := preload("res://scripts/main.gd")
const K := BuildingTypes.Kind


## Pusty zamek z rzędem palisady o `length` kratkach; zwraca [siatka, lewa kratka rzędu].
func _row(length: int) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	for y in range(2, grid.terrain.size - 2):
		for x in range(2, grid.terrain.size - length - 2):
			var at := Vector2i(x, y)
			if grid.can_place(Rect2i(at, Vector2i(length, 1))):
				for i in length:
					grid.place(Rect2i(at + Vector2i(i, 0), Vector2i.ONE), K.PALISADE, 1)
				return [grid, at]
	return []


func _order(task: int, post: Vector2i) -> DefensePlan.Order:
	var o := DefensePlan.Order.new()
	o.task = task
	o.post = post
	return o


func test_countermine_post_guards_five_cells() -> bool:
	var row := _row(12)
	var grid := row[0] as BuildGrid
	var at := row[1] as Vector2i
	var none: Array[DefensePlan.Order] = []
	assert_eq(MineRisk.unguarded(grid, none).size(), 12, "bez Kontrmin cały mur")
	var orders: Array[DefensePlan.Order] = [null, _order(DefensePlan.Task.COUNTERMINE, at + Vector2i(0, 1))]
	var expected: Array[int] = []
	for i in range(6, 12):
		expected.append(grid.building_at(at + Vector2i(i, 0)))
	assert_eq(MineRisk.unguarded(grid, orders), expected, "posterunek słyszy 5 kratek od siebie, dalej nie")
	var hold: Array[DefensePlan.Order] = [_order(DefensePlan.Task.HOLD, at + Vector2i(0, 1))]
	assert_eq(MineRisk.unguarded(grid, hold).size(), 12, "inne zadanie nie pilnuje podkopu")
	return true


func test_only_ready_minable_buildings() -> bool:
	var row := _row(3)
	var grid := row[0] as BuildGrid
	var at := row[1] as Vector2i
	var none: Array[DefensePlan.Order] = []
	grid.levels[grid.building_at(at)] = 0
	assert_eq(MineRisk.unguarded(grid, none).size(), 2, "plac budowy się nie liczy")
	grid.kinds[grid.building_at(at + Vector2i(1, 0))] = K.WELL
	assert_eq(MineRisk.unguarded(grid, none), [grid.building_at(at + Vector2i(2, 0))] as Array[int], "Studnia to nie mur")
	grid.kinds[grid.building_at(at + Vector2i(1, 0))] = K.BASTION
	assert_eq(MineRisk.unguarded(grid, none).size(), 2, "Bastion podkopie Saper")
	return true


func test_card_line() -> bool:
	Lang.load_translations()
	var r := Research.new()
	var check := SealCheck.new()
	check.revealed = true
	assert_eq(MAIN.mine_card_info(check, r, 4), "", "bez O18 karta milczy")
	r.done["O18"] = true
	assert_eq(MAIN.mine_card_info(check, r, 4), "Złote odcinki bez Kontrmin: 4", "liczba odcinków")
	assert_eq(MAIN.mine_card_info(check, r, 0), "Kontrminy pilnują całego muru", "wszystko pod strażą")
	check.revealed = false
	assert_eq(MAIN.mine_card_info(check, r, 4), "", "dopiero po Sprawdź")
	return true
