class_name CastleView
extends RefCounted
## Rysowanie zamku z siatki budowy: budynki w kolejności rysowania z wpustami palisady. Wspólne dla
## własnego zamku (main) i zamku-celu ataku (#17), żeby oba wyglądały tak samo.


## Gotowy rysunek jednego budynku: tekstury i ich lewe górne rogi w pikselach mapy. CastleLayer trzyma go, póki nie
## zmieni się budynek albo sąsiedni mur (#1157).
class Drawing:
	extends RefCounted
	## Podwórze (#667) albo null.
	var yard: Texture2D
	var shadow: Texture2D
	## Róg podwórza i cienia.
	var at := Vector2.ZERO
	## Wpusty palisady, budynek i okapy w kolejności rysowania.
	var body: Array[Texture2D] = []
	var points: Array[Vector2] = []

	func add(tex: Texture2D, p: Vector2) -> void:
		body.append(tex)
		points.append(p)

	## Prostokąt całego rysunku w pikselach mapy, z cieniem, wpustami i okapami.
	func bounds() -> Rect2i:
		var out := Rect2i(Vector2i(at), Vector2i(shadow.get_size()))
		if yard != null:
			out = out.merge(Rect2i(Vector2i(at), Vector2i(yard.get_size())))
		for i in body.size():
			out = out.merge(Rect2i(Vector2i(points[i]), Vector2i(body[i].get_size())))
		return out


## Rysunek budynku `id` z tekstur z `plain`.
## `states` (id → BuildingTypes.State) to stan zniszczeń w trwającej bitwie (BattleView.states_of);
## budynek spoza słownika jest cały. Bez tego zburzony odcinek muru wyglądał w bitwie na cały,
## a jednostki przechodziły przez wyłom, którego nie było widać. Poza własnym stanem rysunek zależy tylko od stanu
## murów, które stykają się z nim bokiem (wpusty i okapy).
## `hidden` (id → true) to budynki pominięte, np. zakryte mgłą w planie ataku (#28).
## `banner`: liga proporca Kwatery weteranów na Donżonie (#817, ADR 0113), -1 bez proporca. Własny zamek bierze ją
## z odblokowań i wyboru w Skarbcu, zamek innego gracza z jego pokazu (`showcase.legacy`, #832); bot nie ma proporca.
## Styl budynków (wiking, #1215) idzie za władcą zamku (BuildGrid.ruler).
static func drawing_of(grid: BuildGrid, plain: BuildingTextures, id: int, states: Dictionary = {},
		hidden: Dictionary = {}, banner: int = -1) -> Drawing:
	var out := Drawing.new()
	var textures := plain.styled(grid.ruler)
	var kind := display_kind(grid, id)
	var level := display_level(grid, id)
	var state := int(states.get(id, BuildingTypes.State.INTACT))
	var mask := grid.wall_mask(id, hidden)
	var vertical := grid.is_vertical(id)
	var lean := lean_of(grid, id)
	var cells := grid.cells_of(id)
	out.at = Vector2(draw_origin(grid, id))
	out.yard = textures.ground(kind, level, lean, cells)
	out.shadow = textures.shadow(kind, level, state, mask, vertical, lean, cells)
	_add_wall_stubs(out, grid, textures, id, states, hidden)
	out.add(textures.draw_building(kind, level, state, mask, vertical, lean, cells, banner), out.at)
	var shield := VikingBuildingArt.shield_for(textures.style, kind, level, state, grid.buildings[id].position)
	if shield != null:
		out.add(shield, out.at + Vector2(VikingBuildingArt.SHIELD_AT))
	_add_eaves(out, grid, textures, id, states, hidden)
	return out


## Rysuje budynki na `ci` w podanej kolejności. Najpierw podwórza (#667), potem cienie wszystkich budynków (#150),
## żeby żaden cień nie padał na sąsiedni budynek, a cień padał na podwórze.
static func draw_all(ci: CanvasItem, drawings: Array[Drawing]) -> void:
	for d in drawings:
		if d.yard != null:
			ci.draw_texture(d.yard, d.at)
	for d in drawings:
		ci.draw_texture(d.shadow, d.at)
	for d in drawings:
		for i in d.body.size():
			ci.draw_texture(d.body[i], d.points[i])


## To samo co draw_all, ale na obrazie `img` w pikselach mapy i tylko w prostokącie `area`, który najpierw czyści.
static func blend_all(img: Image, drawings: Array[Drawing], area: Rect2i) -> void:
	img.fill_rect(area, Color(Palette.SHADOW, 0.0))
	var inside: Array[Drawing] = []
	for d in drawings:
		if area.intersects(d.bounds()):
			inside.append(d)
	for d in inside:
		if d.yard != null:
			_blend(img, d.yard, d.at, area)
	for d in inside:
		_blend(img, d.shadow, d.at, area)
	for d in inside:
		for i in d.body.size():
			_blend(img, d.body[i], d.points[i], area)


static func _blend(img: Image, tex: Texture2D, at: Vector2, area: Rect2i) -> void:
	var src := BuildingTextures.image_of(tex)
	var part := Rect2i(Vector2i(at), src.get_size()).intersection(area)
	if part.has_area():
		img.blend_rect(src, Rect2i(part.position - Vector2i(at), part.size), part.position)


## Rodzaj, z którym budynek `id` się rysuje: Fałszywe stanowisko (#448) w oczach atakującego (BuildGrid.decoy_level > 0)
## to Baszta czworoboczna, także jako plac budowy. Reszta to swój rodzaj.
static func display_kind(grid: BuildGrid, id: int) -> int:
	if grid.decoy_level > 0 and grid.kinds[id] == BuildingTypes.Kind.DECOY_TOWER:
		return BuildingTypes.Kind.TOWER
	return grid.kinds[id]


## Poziom, z którym budynek `id` się rysuje. Tablica (#707, ADR 0085) stoi zawsze na poziomie 1, ale wygląda jak
## w epoce zamku (pierwszy poziom epoki Dworu). Trofeum sezonu (#822) rysuje się na poziomie z ligą i miejscem
## zwycięzcy (BuildingArt.trophy_level, #877), a Fałszywe stanowisko udające basztę (#448) na BuildGrid.decoy_level;
## reszta na swoim poziomie.
static func display_level(grid: BuildGrid, id: int) -> int:
	if grid.kinds[id] == BuildingTypes.Kind.TROPHY:
		var t := grid.trophies.get(id, Vector3i.ZERO) as Vector3i
		return BuildingArt.trophy_level(t.y, t.z)
	if grid.kinds[id] == BuildingTypes.Kind.NOTICE_BOARD and grid.levels[id] > 0:
		return Ages.total_level(grid.age(), 1)
	if grid.kinds[id] == BuildingTypes.Kind.DECOY_TOWER and grid.decoy_level > 0 and grid.levels[id] > 0:
		return grid.decoy_level
	return grid.levels[id]


## Lewy górny róg rysunku budynku `id` w pikselach mapy (cień, budynek, komin, flagi). Budynek leży
## na swoich kratkach także przy wale albo palisadzie (#511): wcześniej dosuwał się do muru o kilka
## pikseli (#149), więc palisada postawiona obok wyglądała, jakby przyciągała stojący budynek.
static func draw_origin(grid: BuildGrid, id: int) -> Vector2i:
	return texture_origin(grid.buildings[id].position, grid.kinds[id])


## Strona przybudówki budynku `id` (BuildingArt.Lean): od muru, do którego przylega (#149).
static func lean_of(grid: BuildGrid, id: int) -> int:
	if not BuildingArt.can_lean(display_kind(grid, id)):
		return BuildingArt.Lean.NONE
	return BuildingArt.lean_from((grid.wall_side(id)[0]) as Vector2i)


## Lewy górny róg tekstury budynku w pikselach mapy. Rzut z góry: obraz leży dokładnie na kratkach.
static func texture_origin(cell: Vector2i, _kind: int) -> Vector2i:
	return cell * TerrainMap.CELL


## Wpusty: na kratce budynku przy sąsiedniej palisadzie rysuje się jej krótki odcinek (od krawędzi
## do środka kratki), a budynek przykrywa go zaraz potem. Linia dochodzi wtedy do korpusu.
## Wpust zburzonego odcinka ma jego stan (`states`), żeby przy wyłomie nie sterczał cały kawałek muru.
static func _add_wall_stubs(out: Drawing, grid: BuildGrid, textures: BuildingTextures, id: int,
		states: Dictionary, hidden: Dictionary) -> void:
	for stub in grid.wall_stubs(id):
		var c := Vector2i(stub.x, stub.y)
		var wall := grid.building_at(c + dir_of(stub.z))
		if hidden.has(wall):
			continue  # wpust zdradziłby rodzaj ukrytego muru (#28)
		var kind := grid.kinds[wall]
		var tex := textures.draw_building(kind, grid.levels[wall], int(states.get(wall, BuildingTypes.State.INTACT)), stub.z)
		out.add(tex, Vector2(texture_origin(c, kind)))


## Okap przybudówki (#830): na każdej kratce boku przy wale albo palisadzie dach dochodzi do lica muru,
## bez pasa trawy. Przy ukrytym murze okapu nie ma, bo zdradzałby jego grubość (#28).
static func _add_eaves(out: Drawing, grid: BuildGrid, textures: BuildingTextures, id: int,
		states: Dictionary, hidden: Dictionary) -> void:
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
			out.add(tex, Vector2(draw_origin(grid, id) + BuildingArt.eave_origin(size, lean, index)))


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
