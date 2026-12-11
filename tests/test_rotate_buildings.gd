extends TestCase
## Obracanie budynków 3×2 przy stawianiu (#368): przycisk orientacji w kolumnie budowy stawia budynek
## jako 2×3. Orientacja wynika z zapisanego prostokąta, więc zapis się nie zmienia, a ulepszenie jej nie rusza.

const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


## Kratka, przy której zwykły budynek `kind` staje w danej orientacji (spiralnie od środka, bez przyklejania).
func _free_cell(grid: BuildGrid, kind: int, rotated: bool) -> Vector2i:
	var c := grid.terrain.center() + Vector2i(6, 6)
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind, false, rotated).has_area():
					return p
	return Vector2i(-1, -1)


func test_only_three_by_two_kinds_rotate() -> bool:
	for kind in BuildingTypes.SIZES.size():
		var s := BuildingTypes.size_of(kind)
		assert_eq(BuildingTypes.can_rotate(kind), s == Vector2i(3, 2), "obraca się tylko 3×2: %d" % kind)
	assert_true(BuildingTypes.can_rotate(K.STABLE), "Masztalnia")
	assert_true(not BuildingTypes.can_rotate(K.GATE), "brama ma własną orientację w linii")
	assert_true(not BuildingTypes.can_rotate(K.BARRACKS), "Koszary 3×3")
	assert_eq(BuildingTypes.placed_size(K.STABLE, true), Vector2i(2, 3), "obrócona Masztalnia 2×3")
	assert_eq(BuildingTypes.placed_size(K.STABLE, false), Vector2i(3, 2), "bez obrotu 3×2")
	assert_eq(BuildingTypes.placed_size(K.TANNERY, true), Vector2i(2, 2), "2×2 bez zmian")
	return true


func test_rotated_candidates_use_two_by_three() -> bool:
	var grid := _grid()
	var c := _free_cell(grid, K.WAREHOUSE, true)
	assert_eq(grid.placement_candidates(c, K.WAREHOUSE, false, true), [Rect2i(c, Vector2i(2, 3))] as Array[Rect2i],
			"obrócony Magazyn 2×3 od dotkniętej kratki")
	assert_eq(grid.placement_candidates(c, K.TANNERY, false, true), [Rect2i(c, Vector2i(2, 2))] as Array[Rect2i],
			"budynek 2×2 ignoruje obrót")
	return true


func test_order_build_places_rotated_and_upgrade_keeps_it() -> bool:
	var grid := _grid()
	var economy := Economy.new(T0)
	for res in EconomyConfig.Res.size():
		economy.add(res, 100000)
	var q := BuildQueue.new()
	var c := _free_cell(grid, K.WAREHOUSE, true)
	assert_eq(q.check_build(grid, economy, c, K.WAREHOUSE, null, 1, true), BuildQueue.Result.OK, "sprawdzenie przechodzi")
	assert_eq(q.order_build(grid, economy, c, K.WAREHOUSE, T0, null, 1, true), BuildQueue.Result.OK, "zlecenie przechodzi")
	var id := q.placed_id
	assert_eq(grid.buildings[id].size, Vector2i(2, 3), "stoi jako 2×3")
	assert_true(grid.is_vertical(id), "pionowo")
	assert_eq(grid.cells_of(id), Vector2i(2, 3), "rysunek dostaje obrys 2×3")
	assert_true(grid.upgrade(id), "ulepszenie")
	assert_eq(grid.buildings[id].size, Vector2i(2, 3), "ulepszenie zachowuje orientację")
	var copy := _grid()
	copy.load_data(grid.save_data())
	assert_eq(copy.buildings[id].size, Vector2i(2, 3), "zapis i wczytanie zachowują 2×3")
	return true


func test_preview_frame_follows_orientation() -> bool:
	var grid := _grid()
	var c := _free_cell(grid, K.STABLE, true)
	var p := BuildPreview.new(c, K.STABLE)
	assert_eq(p.frame(grid).size, Vector2i(3, 2), "domyślnie poziomo")
	p.reshape(1, true)
	assert_true(p.vertical, "budynek 3×2 przyjmuje orientację")
	assert_eq(p.frame(grid).size, Vector2i(2, 3), "ramka od razu 2×3")
	var hut := BuildPreview.new(c, K.LUMBER_HUT, 1, true)
	assert_true(not hut.vertical, "2×2 bez orientacji")
	return true


func test_rotation_is_deterministic() -> bool:
	var a := _grid()
	var b := _grid()
	var c := _free_cell(a, K.FARM, true)
	assert_eq(a.placement_for(c, K.FARM, true, true), b.placement_for(c, K.FARM, true, true), "ten sam wynik")
	return true


func test_hud_orient_button_for_three_by_two() -> bool:
	const T := Hud.Target
	assert_eq(Hud.column_targets(true, false, false, false, false, true), [T.DONE, T.CHANGE, T.CANCEL, T.ORIENT] as Array[int],
			"budynek 3×2: sama orientacja pod Anuluj")
	assert_eq(Hud.column_targets(true, false, true, false, false, true),
			[T.DONE, T.CHANGE, T.CANCEL, T.LENGTH, T.ORIENT] as Array[int], "odcinek bez podwójnej orientacji")
	var hud := Hud.new()
	hud.selected_kind = K.ARCHERY_RANGE
	hud.set_building(true)
	assert_true(hud.shows_rotate(), "Strzelnica ma przycisk orientacji")
	assert_true(not hud.shows_segment(), "bez długości odcinka")
	assert_eq(hud.orient_label(), "3×2", "etykieta poziomo")
	hud.segment_vertical = true
	assert_eq(hud.orient_label(), "2×3", "etykieta pionowo")
	hud.selected_kind = K.PALISADE
	assert_eq(hud.orient_label(), Lang.t(Hud.VERTICAL_LABEL), "odcinek dalej Pionowo/Poziomo")
	hud.selected_kind = K.TANNERY
	assert_true(not hud.shows_rotate(), "2×2 bez orientacji")
	hud.free()
	assert_true(PixelFont.text_width("3×2") <= Hud.BUTTON_SIZE.x - 2, "etykieta mieści się na przycisku")
	return true
