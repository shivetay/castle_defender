class_name CastleLayer
extends Node2D
## Teren i budynki zamku na osobnej warstwie pod rysunkiem rodzica (własny zamek w main, cel w AttackPlanner).
## Rodzic przy każdym swoim rysowaniu woła `show_castle`, a warstwa rysuje się od nowa tylko, gdy zmieniło się coś,
## od czego zależy obraz. Dotknięcie mapy przesuwa więc samą ramkę zaznaczenia, a nie kilkuset budynków.

var _grid: BuildGrid
var _textures: BuildingTextures
## Tekstury pod budynkami w kolejności rysowania (teren, siatka budowy, mgła) → lewy górny róg w pikselach mapy.
var _under: Dictionary[Texture2D, Vector2i] = {}
var _states: Dictionary = {}
var _hidden: Dictionary = {}
var _banner := -1
var _key: Array = []


func _init() -> void:
	show_behind_parent = true


## Ustawia zamek do narysowania; parametry od `states` jak w CastleView.draw_buildings. Zwraca, czy warstwa
## poprosiła o przerysowanie.
func show_castle(grid: BuildGrid, textures: BuildingTextures, under: Dictionary[Texture2D, Vector2i],
		states: Dictionary = {}, hidden: Dictionary = {}, banner: int = -1) -> bool:
	# hasze słowników, a nie licznik zmian: poziomy budynków zmienia też BuildQueue, wprost w siatce
	var key: Array = [grid.get_instance_id(), grid.buildings.hash(), grid.kinds.hash(), grid.levels.hash(),
			grid.facings.hash(), grid.trophies.hash(), textures.get_instance_id(), under.hash(), states.hash(),
			hidden.hash(), banner]
	if key == _key:
		return false
	_key = key
	_grid = grid
	_textures = textures
	_under = under
	_states = states
	_hidden = hidden
	_banner = banner
	queue_redraw()
	return true


func _draw() -> void:
	if _grid == null:
		return
	for tex in _under:
		draw_texture(tex, Vector2(_under[tex]))
	CastleView.draw_buildings(self, _grid, _textures, _states, _hidden, _banner)
