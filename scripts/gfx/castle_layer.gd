class_name CastleLayer
extends Node2D
## Teren i budynki zamku na osobnej warstwie pod rysunkiem rodzica (własny zamek w main, cel w AttackPlanner).
## Rodzic przy każdym swoim rysowaniu woła `show_castle`, a warstwa rysuje się od nowa tylko, gdy zmieniło się coś,
## od czego zależy obraz. Dotknięcie mapy przesuwa więc samą ramkę zaznaczenia, a nie kilkuset budynków.
## Po zmianie samych zniszczeń (bitwa) liczy od nowa tylko zmienione budynki i te, które się z nimi stykają (#1157):
## przeliczenie kilkuset budynków trwa dłużej niż klatka.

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
		_drawings.erase(id)
		var r := _grid.buildings[id]
		for x in range(r.position.x, r.end.x):
			_drawings.erase(_grid.building_at(Vector2i(x, r.position.y - 1)))
			_drawings.erase(_grid.building_at(Vector2i(x, r.end.y)))
		for y in range(r.position.y, r.end.y):
			_drawings.erase(_grid.building_at(Vector2i(r.position.x - 1, y)))
			_drawings.erase(_grid.building_at(Vector2i(r.end.x, y)))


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
	CastleView.draw_all(self, drawings())
