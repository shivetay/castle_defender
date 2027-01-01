extends TestCase
## Warstwa zamku (CastleLayer): rysuje się od nowa tylko po zmianie obrazu. Strażnik LEKCJE L11: dotknięcie mapy
## dużego zamku nie może przerysowywać wszystkich budynków.

const K := BuildingTypes.Kind


func _grid() -> BuildGrid:
	var g := BuildGrid.new(TerrainMap.generate(1337))
	for i in 3:
		g.place_outline(Rect2i(20 + i, 20, 1, 1), K.PALISADE, 1)
	return g


func test_redraws_only_when_picture_changes() -> bool:
	var layer := CastleLayer.new()
	var g := _grid()
	var tex := BuildingTextures.new()
	var terrain := ImageTexture.new()
	var lines := ImageTexture.new()
	var under: Dictionary[Texture2D, Vector2i] = {terrain: Vector2i.ZERO}
	var same: Dictionary[Texture2D, Vector2i] = {terrain: Vector2i.ZERO}
	var with_lines: Dictionary[Texture2D, Vector2i] = {terrain: Vector2i.ZERO, lines: Vector2i.ZERO}
	assert_true(layer.show_behind_parent, "ramki rodzica leżą nad zamkiem")
	assert_true(layer.show_castle(g, tex, under), "pierwszy raz")
	assert_true(not layer.show_castle(g, tex, same), "dotknięcie bez zmiany zamku")
	var id := g.building_at(Vector2i(20, 20))
	g.levels[id] = 2
	assert_true(layer.show_castle(g, tex, under), "wyższy poziom")
	g.remove(id)
	assert_true(layer.show_castle(g, tex, under), "rozbiórka")
	g.place_outline(Rect2i(30, 30, 2, 2), K.BASTION, 21, 1)
	assert_true(layer.show_castle(g, tex, under), "nowy budynek")
	g.facings[g.building_at(Vector2i(30, 30))] = 3
	assert_true(layer.show_castle(g, tex, under), "obrót Bastionu")
	assert_true(layer.show_castle(g, tex, with_lines), "siatka budowy")
	assert_true(layer.show_castle(g, tex, with_lines, {2: BuildingTypes.State.CRACKED}), "zniszczenia")
	assert_true(layer.show_castle(g, tex, with_lines, {2: BuildingTypes.State.CRACKED}, {3: true}), "mgła")
	assert_true(layer.show_castle(g, tex, with_lines, {2: BuildingTypes.State.CRACKED}, {3: true}, 2), "proporzec")
	assert_true(not layer.show_castle(g, tex, with_lines, {2: BuildingTypes.State.CRACKED}, {3: true}, 2), "bez zmian")
	assert_true(layer.show_castle(_grid(), tex, under), "inny zamek")
	layer.free()
	return true


## Zamek rysuje tylko warstwa: main i plan ataku nie wołają CastleView.draw_all wprost ze swojego _draw.
func test_screens_draw_castle_through_layer() -> bool:
	for path: String in ["res://scripts/main.gd", "res://scripts/ui/attack_planner.gd"]:
		var src := FileAccess.get_file_as_string(path)
		assert_true(not src.contains("CastleView.draw_all("), "%s: zamek przez CastleLayer" % path)
		assert_true(src.contains(".show_castle("), "%s: woła warstwę" % path)
	return true


## L39: budynki rysują się jednym obrazem, a po zniszczeniach sklejony fragment daje to samo co sklejenie całości.
func test_patched_picture_matches_whole() -> bool:
	var g := BotCastle.generate(BotCastle.seed_for(1337, 0), 2).grid
	var tex := BuildingTextures.new()
	var layer := CastleLayer.new()
	var under: Dictionary[Texture2D, Vector2i] = {}
	var order := g.draw_order()
	layer.show_castle(g, tex, under)
	var intact := layer.picture().get_data()
	var states := {}
	for step in 12:
		states[order[(step * 37) % order.size()]] = BuildingTypes.State.RUBBLE
		if step % 4 == 3:
			states.erase(states.keys()[0])  # odbudowany wraca do całego
		layer.show_castle(g, tex, under, states)
		var whole := CastleLayer.new()
		whole.show_castle(g, tex, under, states)
		assert_true(layer.picture().get_data() == whole.picture().get_data(), "krok %d: fragment jak całość" % step)
		whole.free()
	assert_true(layer.picture().get_data() != intact, "zniszczenia widać na obrazie")
	layer.show_castle(g, tex, under)
	assert_true(layer.picture().get_data() == intact, "po bitwie zamek znów jest cały")
	layer.free()
	return true


## L39: mapa celu zakrywa własny zamek, więc warstwa pod nią się chowa; budynki idą na ekran jednym obrazem.
func test_castle_is_one_picture_and_covered_one_hides() -> bool:
	var layer := FileAccess.get_file_as_string("res://scripts/gfx/castle_layer.gd")
	assert_true(not layer.contains("CastleView.draw_all("), "budynki nie rysują się osobno")
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	assert_true(src.contains("planner.visibility_changed.connect(_hide_covered_castle)"), "main słucha mapy celu")
	var main: Node2D = preload("res://scripts/main.gd").new()
	main.castle_layer = CastleLayer.new()
	main.animations = CastleAnimations.new()
	main.planner = AttackPlanner.new()
	for covered: bool in [true, false]:
		main.planner.visible = covered
		main._hide_covered_castle()
		assert_eq(main.castle_layer.visible, not covered, "zamek przy mapie celu: %s" % covered)
		assert_eq(main.animations.visible, not covered, "animacje przy mapie celu: %s" % covered)
	for node: Node in [main.castle_layer, main.animations, main.planner, main]:
		node.free()
	return true


func _same(a: CastleView.Drawing, b: CastleView.Drawing) -> bool:
	return a.yard == b.yard and a.shadow == b.shadow and a.at == b.at and a.body == b.body and a.points == b.points


## #1157: po zmianie zniszczeń warstwa liczy od nowa tylko zmienione budynki i ich sąsiadów, a obraz jest taki sam jak
## z pełnego przeliczenia. Zamek bota ma wpusty palisady i przybudówki, które zależą od stanu sąsiada.
func test_damage_recomputes_only_changed_buildings() -> bool:
	var g := BotCastle.generate(BotCastle.seed_for(1337, 0), 0).grid
	var tex := BuildingTextures.new()
	var layer := CastleLayer.new()
	var under: Dictionary[Texture2D, Vector2i] = {}
	var order := g.draw_order()
	layer.show_castle(g, tex, under)
	var last := layer.drawings()
	var states := {}
	for step in range(0, order.size(), 3):
		states[order[step]] = BuildingTypes.State.RUBBLE
		if step > 0 and step % 2 == 0:
			states.erase(order[step / 2])  # ugaszony i odbudowany też wraca do całego
		assert_true(layer.show_castle(g, tex, under, states), "krok %d: nowy stan" % step)
		var now := layer.drawings()
		var fresh := 0
		for i in order.size():
			assert_true(_same(now[i], CastleView.drawing_of(g, tex, order[i], states)), "krok %d, budynek %d" % [step, i])
			if now[i] != last[i]:
				fresh += 1
		assert_true(fresh > 0 and fresh < order.size() / 2, "krok %d: przeliczone %d z %d" % [step, fresh, order.size()])
		last = now
	layer.free()
	return true
