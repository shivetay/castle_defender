extends TestCase
## Wieża i brama stawiane przez gracza kratkę od siebie dosuwają się bez luki (ADR 0133). Gra nie stawia
## darmowej kratki muru (ADR 0132), więc zamiast niej przesuwa sam stawiany budynek o tę jedną kratkę.

const TOWER := BuildingTypes.Kind.TOWER
const GATE := BuildingTypes.Kind.GATE


## Lewy górny róg wolnej trawy `size` (bez budynków, wody i drogi) albo (-1, -1).
func _free_area(grid: BuildGrid, size: Vector2i) -> Vector2i:
	var n := grid.terrain.size
	for y in range(2, n - size.y - 2):
		for x in range(2, n - size.x - 2):
			if grid.can_place(Rect2i(x, y, size.x, size.y), BuildingTypes.Kind.PALISADE):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


func test_tower_slides_to_gate_on_its_right() -> bool:
	var grid := _grid()
	var o := _free_area(grid, Vector2i(12, 6)) + Vector2i(1, 2)
	grid.place(Rect2i(o, Vector2i(3, 1)), GATE, 1)
	var tapped := o + Vector2i(4, 0)  # luka na x+3
	assert_eq(grid.placement_for(tapped, TOWER, true), Rect2i(o + Vector2i(3, 0), Vector2i(2, 2)), "wieża przy bramie")
	var id := grid.place_kind(tapped, TOWER, 0, true)
	assert_eq(grid.buildings[id].position, o + Vector2i(3, 0), "postawiona bez luki")
	assert_true(not grid.is_fort_gap_any(o + Vector2i(3, 0)), "Komenda umocnień nie widzi luki")
	return true


func test_tower_slides_to_gate_on_its_left_and_from_lower_row() -> bool:
	var grid := _grid()
	var o := _free_area(grid, Vector2i(12, 6)) + Vector2i(1, 2)
	grid.place(Rect2i(o + Vector2i(5, 1), Vector2i(3, 1)), GATE, 1)
	# wieża 2×2 na x+2..x+3, wiersze y..y+1; brama w jej dolnym wierszu, luka na x+4
	assert_eq(grid.placement_for(o + Vector2i(2, 0), TOWER, true), Rect2i(o + Vector2i(3, 0), Vector2i(2, 2)),
			"wieża dosunięta w prawo do bramy")
	return true


func test_tower_slides_to_vertical_gate() -> bool:
	var grid := _grid()
	var o := _free_area(grid, Vector2i(6, 12)) + Vector2i(2, 1)
	grid.place(Rect2i(o, Vector2i(1, 3)), GATE, 1)
	var tapped := o + Vector2i(0, 4)  # luka na y+3
	assert_eq(grid.placement_for(tapped, TOWER, true), Rect2i(o + Vector2i(0, 3), Vector2i(2, 2)), "wieża pod bramą")
	return true


func test_gate_slides_to_tower() -> bool:
	var grid := _grid()
	var o := _free_area(grid, Vector2i(14, 6)) + Vector2i(1, 2)
	grid.place(Rect2i(o + Vector2i(8, 0), Vector2i(2, 2)), TOWER, 1)
	# dotknięcie na x+6: brama x+5..x+7 przylega już do wieży, bez przesunięcia
	assert_eq(grid.placement_for(o + Vector2i(6, 0), GATE, true), Rect2i(o + Vector2i(5, 0), Vector2i(3, 1)),
			"brama już przy wieży")
	# dotknięcie na x+5: brama x+4..x+6, luka na x+7, dosuwa się do x+5..x+7
	assert_eq(grid.placement_for(o + Vector2i(5, 0), GATE, true), Rect2i(o + Vector2i(5, 0), Vector2i(3, 1)),
			"brama dosunięta do wieży")
	return true


func test_no_slide_across_two_tiles_or_beside_gate_line() -> bool:
	var grid := _grid()
	var o := _free_area(grid, Vector2i(12, 8)) + Vector2i(1, 3)
	grid.place(Rect2i(o, Vector2i(3, 1)), GATE, 1)
	var far := o + Vector2i(5, 0)  # dwie puste kratki
	assert_eq(grid.placement_for(far, TOWER, true), Rect2i(far, Vector2i(2, 2)), "dwie kratki: wieża zostaje")
	# nad bramą z kratką odstępu: poza linią bramy, wieża zostaje
	var above := o + Vector2i(0, -3)
	assert_eq(grid.placement_for(above, TOWER, true), Rect2i(above, Vector2i(2, 2)), "nad bramą: bez przesunięcia")
	return true


func test_blocked_slide_keeps_tapped_spot() -> bool:
	var grid := _grid()
	var o := _free_area(grid, Vector2i(12, 6)) + Vector2i(1, 2)
	grid.place(Rect2i(o, Vector2i(3, 1)), GATE, 1)
	# druga kratka luki (dolny wiersz wieży) zajęta przez chatę: przesunięcie niemożliwe
	grid.place(Rect2i(o + Vector2i(3, 1), Vector2i.ONE), BuildingTypes.Kind.LUMBER_HUT, 1)
	var tapped := o + Vector2i(4, 0)
	assert_eq(grid.placement_for(tapped, TOWER, true), Rect2i(tapped, Vector2i(2, 2)), "wieża zostaje w dotkniętym miejscu")
	return true


## Generator zamków (bez `stick`) stawia dokładnie tam, gdzie każe: te same zamki z tego samego seeda.
func test_generator_placement_unchanged() -> bool:
	var grid := _grid()
	var o := _free_area(grid, Vector2i(12, 6)) + Vector2i(1, 2)
	grid.place(Rect2i(o, Vector2i(3, 1)), GATE, 1)
	var tapped := o + Vector2i(4, 0)
	assert_eq(grid.placement_for(tapped, TOWER), Rect2i(tapped, Vector2i(2, 2)), "bez stick bez przesunięcia")
	return true
