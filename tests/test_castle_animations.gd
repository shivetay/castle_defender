extends TestCase
## Warstwa ruchomych znaków nad zamkiem: rysuje się tylko, gdy coś się rusza, i raz po zatrzymaniu.


func _layer() -> CastleAnimations:
	var layer := CastleAnimations.new()
	layer.grid = BuildGrid.new(TerrainMap.generate(1337))
	layer.queue = BuildQueue.new()
	return layer


func test_redraws_only_while_building() -> bool:
	var layer := _layer()
	assert_true(not layer.tick(1000), "pusta kolejka: bez rysowania")
	layer.queue.orders.append(BuildQueue.Order.new())
	assert_true(layer.tick(1016), "budowa: pasek rośnie co klatkę")
	assert_true(layer.tick(1032), "budowa trwa")
	layer.queue.orders.clear()
	assert_true(layer.tick(1048), "po budowie raz, żeby pasek zniknął")
	assert_true(not layer.tick(1064), "potem znów bez rysowania")
	layer.free()
	return true


func test_age_animation_ends_by_itself() -> bool:
	var layer := _layer()
	layer.age_start_ms = 1000
	assert_true(layer.tick(1000), "początek przebudowy Dworu")
	assert_true(layer.tick(1000 + CastleAnimations.AGE_ANIM_MS - 1), "ostatnia klatka")
	assert_true(layer.tick(1000 + CastleAnimations.AGE_ANIM_MS), "raz po końcu")
	assert_eq(layer.age_start_ms, -1, "animacja skończona")
	assert_true(not layer.tick(1000 + CastleAnimations.AGE_ANIM_MS + 16), "potem bez rysowania")
	layer.free()
	return true


func test_watch_hint_pulses() -> bool:
	var layer := _layer()
	layer.watch_hint = true
	assert_true(layer.tick(1000), "ramka samouczka pulsuje")
	layer.watch_hint = false
	assert_true(layer.tick(1016), "raz, żeby ramka zniknęła")
	assert_true(not layer.tick(1032), "potem bez rysowania")
	layer.free()
	return true


## Strażnik (LEKCJE L11): `_process` w main nie przerysowuje zamku co klatkę. Wolno tylko przy włączeniu
## i wyłączeniu siatki budowy; to, co się rusza, idzie na osobną warstwę.
func test_main_process_does_not_redraw_castle_every_frame() -> bool:
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var from := src.find("\nfunc _process(")
	assert_true(from >= 0, "main ma _process")
	var body := src.substr(from, src.find("\n\n\n", from) - from)
	assert_eq(body.count("queue_redraw()"), 1, "jedno przerysowanie, przy przełączeniu siatki budowy")
	assert_true(body.contains("_grid_shown = not _grid_shown\n\t\tqueue_redraw()"), "i tylko po zmianie siatki")
	return true
