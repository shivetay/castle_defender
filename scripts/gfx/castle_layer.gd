class_name CastleLayer
extends Node2D
## Teren i budynki zamku na osobnej warstwie pod rysunkiem rodzica (własny zamek w main, cel w AttackPlanner).
## Rodzic przy każdym swoim rysowaniu woła `show_castle`, a warstwa rysuje się od nowa tylko, gdy zmieniło się coś,
## od czego zależy obraz. Dotknięcie mapy przesuwa więc samą ramkę zaznaczenia, a nie kilkuset budynków.
## Po zmianie samych zniszczeń (bitwa) liczy od nowa tylko zmienione budynki i te, które się z nimi stykają (#1157):
## przeliczenie kilkuset budynków trwa dłużej niż klatka.
## Budynki są sklejone w jeden obraz (L39): każdy rysowany osobno to kilka tekstur, a karta graficzna telefonu
## powtarza w każdej klatce obrazu każde wywołanie rysowania, także budynku poza ekranem.

## Przy tylu zmienionych budynkach naraz cały obraz skleja się od nowa, zamiast poprawiać każdy fragment osobno.
const MAX_PATCHES := 8

var _grid: BuildGrid
var _textures: BuildingTextures
## Tekstury pod budynkami w kolejności rysowania (teren, siatka budowy, mgła) → lewy górny róg w pikselach mapy.
var _under: Dictionary[Texture2D, Vector2i] = {}
var _states: Dictionary = {}
var _hidden: Dictionary = {}
var _banner := -1
var _key: Array = []
## Gotowe rysunki budynków (id → CastleView.Drawing).
var _drawings: Dictionary[int, CastleView.Drawing] = {}
## Budynki sklejone w jeden przezroczysty obraz wielkości mapy i jego tekstura; null przed pierwszym rysowaniem.
var _picture: Image
var _picture_tex: ImageTexture
## Fragmenty obrazu (px mapy) do sklejenia od nowa po zmianie zniszczeń; `_stale` to cały obraz.
var _patches: Array[Rect2i] = []
var _stale := true
## Obraz zmienił się od wysłania tekstury na kartę graficzną.
var _picture_changed := false


func _init() -> void:
	show_behind_parent = true


## Ustawia zamek do narysowania; parametry od `states` jak w CastleView.drawing_of. Zwraca, czy warstwa
## poprosiła o przerysowanie.
func show_castle(grid: BuildGrid, textures: BuildingTextures, under: Dictionary[Texture2D, Vector2i],
		states: Dictionary = {}, hidden: Dictionary = {}, banner: int = -1) -> bool:
	# hasze słowników, a nie licznik zmian: poziomy budynków zmienia też BuildQueue, wprost w siatce
	var key: Array = [grid.get_instance_id(), grid.buildings.hash(), grid.kinds.hash(), grid.levels.hash(),
			grid.facings.hash(), grid.trophies.hash(), grid.decoy_level, grid.ruler, textures.get_instance_id(), textures.winter, textures.festive,
			under.hash(), hidden.hash(), banner]
	if key == _key:
		if states == _states:
			return false
		_forget_changed(states)
	else:
		_drawings.clear()
		_stale = true
	_key = key
	_grid = grid
	_textures = textures
	_under = under
	_states = states.duplicate()
	_hidden = hidden
	_banner = banner
	queue_redraw()
	return true


## Wyrzuca rysunki budynków, których stan zniszczeń się zmienił, i budynków stykających się z nimi bokiem (wpust i okap
## mają stan sąsiedniego muru).
func _forget_changed(states: Dictionary) -> void:
	for id: int in _grid.buildings:
		if states.get(id) == _states.get(id):
			continue
		var r := _grid.buildings[id]
		var touched: Dictionary[int, bool] = {id: true}
		for x in range(r.position.x, r.end.x):
			touched[_grid.building_at(Vector2i(x, r.position.y - 1))] = true
			touched[_grid.building_at(Vector2i(x, r.end.y))] = true
		for y in range(r.position.y, r.end.y):
			touched[_grid.building_at(Vector2i(r.position.x - 1, y))] = true
			touched[_grid.building_at(Vector2i(r.end.x, y))] = true
		touched.erase(0)
		var patch := Rect2i(r.position * TerrainMap.CELL, r.size * TerrainMap.CELL)
		for n in touched:
			if _drawings.has(n):
				patch = patch.merge(_drawings[n].bounds())
				_drawings.erase(n)
			if not _hidden.has(n):
				_drawings[n] = CastleView.drawing_of(_grid, _textures, n, states, _hidden, _banner)
				patch = patch.merge(_drawings[n].bounds())
		_patches.append(patch)


## Rysunki widocznych budynków w kolejności rysowania; brakujące liczy.
func drawings() -> Array[CastleView.Drawing]:
	var out: Array[CastleView.Drawing] = []
	for id in _grid.draw_order():
		if _hidden.has(id):
			continue
		if not _drawings.has(id):
			_drawings[id] = CastleView.drawing_of(_grid, _textures, id, _states, _hidden, _banner)
		out.append(_drawings[id])
	return out


func _draw() -> void:
	if _grid == null:
		return
	for tex in _under:
		draw_texture(tex, Vector2(_under[tex]))
	var fresh := picture()
	if _picture_tex == null or _picture_tex.get_width() != fresh.get_width():
		_picture_tex = ImageTexture.create_from_image(fresh)
	elif _picture_changed:
		_picture_tex.update(fresh)
	_picture_changed = false
	draw_texture(_picture_tex, Vector2.ZERO)


## Budynki sklejone w jeden obraz wielkości mapy; skleja od nowa tylko to, co zmieniło się od ostatniego razu.
func picture() -> Image:
	var side := _grid.terrain.size * TerrainMap.CELL
	if _picture == null or _picture.get_width() != side:
		_picture = Image.create(side, side, false, Image.FORMAT_RGBA8)
		_stale = true
	var whole := Rect2i(0, 0, side, side)
	if _stale or _patches.size() > MAX_PATCHES:
		_patches = [whole]
	if not _patches.is_empty():
		var all := drawings()
		for patch in _patches:
			CastleView.blend_all(_picture, all, patch.intersection(whole))
		_picture_changed = true
	_patches = []
	_stale = false
	return _picture
