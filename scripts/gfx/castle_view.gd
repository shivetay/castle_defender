class_name CastleView
extends RefCounted
## Rysowanie zamku z siatki budowy: budynki w kolejności rysowania z wpustami palisady. Wspólne dla
## własnego zamku (main) i zamku-celu ataku (#17), żeby oba wyglądały tak samo.


## Rysuje wszystkie budynki `grid` na `ci` (w pikselach mapy), z tekstur z `textures`.
## Najpierw podwórza (#667), potem cienie wszystkich budynków (#150), żeby żaden cień nie padał na sąsiedni
## budynek, a cień padał na podwórze.
## `states` (id → BuildingTypes.State) to stan zniszczeń w trwającej bitwie (BattleView.states_of);
## budynek spoza słownika jest cały. Bez tego zburzony odcinek muru wyglądał w bitwie na cały,
## a jednostki przechodziły przez wyłom, którego nie było widać.
## `hidden` (id → true) to budynki pominięte, np. zakryte mgłą w planie ataku (#28).
## `banner`: liga proporca Kwatery weteranów na Donżonie (#817, ADR 0113), -1 bez proporca. Własny zamek bierze ją
## z odblokowań i wyboru w Skarbcu, zamek innego gracza z jego pokazu (`showcase.legacy`, #832); bot nie ma proporca.
static func draw_buildings(ci: CanvasItem, grid: BuildGrid, textures: BuildingTextures,
		states: Dictionary = {}, hidden: Dictionary = {}, banner: int = -1) -> void:
	for id in grid.draw_order():
		if hidden.has(id):
			continue
		var yard := textures.ground(grid.kinds[id], display_level(grid, id), lean_of(grid, id), grid.cells_of(id))
		if yard != null:
			ci.draw_texture(yard, Vector2(draw_origin(grid, id)))
	for id in grid.draw_order():
		if hidden.has(id):
			continue
		var kind := grid.kinds[id]
		var sh := textures.shadow(kind, display_level(grid, id), int(states.get(id, BuildingTypes.State.INTACT)),
				grid.wall_mask(id, hidden), grid.is_vertical(id), lean_of(grid, id), grid.cells_of(id))
		ci.draw_texture(sh, Vector2(draw_origin(grid, id)))
	for id in grid.draw_order():
		if hidden.has(id):
			continue
		var kind := grid.kinds[id]
		draw_wall_stubs(ci, grid, textures, id, states, hidden)
		var tex := textures.draw_building(kind, display_level(grid, id), int(states.get(id, BuildingTypes.State.INTACT)),
				grid.wall_mask(id, hidden), grid.is_vertical(id), lean_of(grid, id), grid.cells_of(id), banner)
		ci.draw_texture(tex, Vector2(draw_origin(grid, id)))
		draw_eaves(ci, grid, textures, id, states, hidden)


## Poziom, z którym budynek `id` się rysuje. Tablica (#707, ADR 0085) stoi zawsze na poziomie 1, ale wygląda jak
## w epoce zamku (pierwszy poziom epoki Dworu). Trofeum sezonu (#822) rysuje się na poziomie z ligą i miejscem
## zwycięzcy (BuildingArt.trophy_level, #877); reszta na swoim poziomie.
static func display_level(grid: BuildGrid, id: int) -> int:
	if grid.kinds[id] == BuildingTypes.Kind.TROPHY:
		var t := grid.trophies.get(id, Vector3i.ZERO) as Vector3i
		return BuildingArt.trophy_level(t.y, t.z)
	if grid.kinds[id] == BuildingTypes.Kind.NOTICE_BOARD and grid.levels[id] > 0:
		return Ages.total_level(grid.age(), 1)
	return grid.levels[id]


## Lewy górny róg rysunku budynku `id` w pikselach mapy (cień, budynek, komin, flagi). Budynek leży
## na swoich kratkach także przy wale albo palisadzie (#511): wcześniej dosuwał się do muru o kilka
## pikseli (#149), więc palisada postawiona obok wyglądała, jakby przyciągała stojący budynek.
static func draw_origin(grid: BuildGrid, id: int) -> Vector2i:
	return texture_origin(grid.buildings[id].position, grid.kinds[id])


## Strona przybudówki budynku `id` (BuildingArt.Lean): od muru, do którego przylega (#149).
static func lean_of(grid: BuildGrid, id: int) -> int:
	if not BuildingArt.can_lean(grid.kinds[id]):
		return BuildingArt.Lean.NONE
	return BuildingArt.lean_from((grid.wall_side(id)[0]) as Vector2i)


## Lewy górny róg tekstury budynku w pikselach mapy. Rzut z góry: obraz leży dokładnie na kratkach.
static func texture_origin(cell: Vector2i, _kind: int) -> Vector2i:
	return cell * TerrainMap.CELL


## Wpusty: na kratce budynku przy sąsiedniej palisadzie rysuje się jej krótki odcinek (od krawędzi
## do środka kratki), a budynek przykrywa go zaraz potem. Linia dochodzi wtedy do korpusu.
## Wpust zburzonego odcinka ma jego stan (`states`), żeby przy wyłomie nie sterczał cały kawałek muru.
static func draw_wall_stubs(ci: CanvasItem, grid: BuildGrid, textures: BuildingTextures, id: int,
		states: Dictionary = {}, hidden: Dictionary = {}) -> void:
	for stub in grid.wall_stubs(id):
		var c := Vector2i(stub.x, stub.y)
		var wall := grid.building_at(c + dir_of(stub.z))
		if hidden.has(wall):
			continue  # wpust zdradziłby rodzaj ukrytego muru (#28)
		var kind := grid.kinds[wall]
		var tex := textures.draw_building(kind, grid.levels[wall], int(states.get(wall, BuildingTypes.State.INTACT)), stub.z)
		ci.draw_texture(tex, Vector2(texture_origin(c, kind)))


## Okap przybudówki (#830): na każdej kratce boku przy wale albo palisadzie dach dochodzi do lica muru,
## bez pasa trawy. Przy ukrytym murze okapu nie ma, bo zdradzałby jego grubość (#28).
static func draw_eaves(ci: CanvasItem, grid: BuildGrid, textures: BuildingTextures, id: int,
		states: Dictionary = {}, hidden: Dictionary = {}) -> void:
	var lean := lean_of(grid, id)
	if lean == BuildingArt.Lean.NONE:
		return
	var dir := BuildingArt.lean_dir(lean)
	var r := grid.buildings[id]
	var kind := grid.kinds[id]
	var level := display_level(grid, id)
	var state := int(states.get(id, BuildingTypes.State.INTACT))
	var cells := grid.cells_of(id)
	var size := BuildingArt.image_size(kind, false, cells)
	var count := r.size.x if dir.y != 0 else r.size.y
	for index in count:
		var edge := Vector2i(r.position.x + index, r.position.y if dir.y < 0 else r.end.y - 1) if dir.y != 0 \
				else Vector2i(r.position.x if dir.x < 0 else r.end.x - 1, r.position.y + index)
		var wall := grid.building_at(edge + dir)
		if wall == 0 or hidden.has(wall) or not BuildingTypes.is_wall(grid.kinds[wall]):
			continue
		var tex := textures.eave(kind, level, state, lean, cells, grid.kinds[wall], grid.levels[wall],
				int(states.get(wall, BuildingTypes.State.INTACT)), grid.wall_mask(wall), index)
		if tex != null:
			ci.draw_texture(tex, Vector2(draw_origin(grid, id) + BuildingArt.eave_origin(size, lean, index)))


static func dir_of(bit: int) -> Vector2i:
	match bit:
		BuildingTypes.N:
			return Vector2i.UP
		BuildingTypes.E:
			return Vector2i.RIGHT
		BuildingTypes.S:
			return Vector2i.DOWN
	return Vector2i.LEFT


## Ramka 1 px wewnątrz prostokąta, z czterech pełnych pasków na całych pikselach.
static func draw_frame(ci: CanvasItem, r: Rect2i, col: Color) -> void:
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), col)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), col)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), col)
