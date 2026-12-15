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


## Zamek rysuje tylko warstwa: main i plan ataku nie wołają CastleView.draw_buildings wprost ze swojego _draw.
func test_screens_draw_castle_through_layer() -> bool:
	for path: String in ["res://scripts/main.gd", "res://scripts/ui/attack_planner.gd"]:
		var src := FileAccess.get_file_as_string(path)
		assert_true(not src.contains("CastleView.draw_buildings("), "%s: zamek przez CastleLayer" % path)
		assert_true(src.contains(".show_castle("), "%s: woła warstwę" % path)
	return true
