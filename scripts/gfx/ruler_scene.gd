class_name RulerScene
extends RefCounted
## Obrazek osady do okna sprzedaży władcy w Targu (#1217, #1357): mała, zawsze ta sama osada w jego stylu (epoka II, a u Jana
## V, bo jego barok zaczyna się od epoki IV), rysowana tym samym kodem co zamek (CastleView). Rysunki liczy raz na władcę.

## Obrazek w pikselach logicznych; osada zajmuje całą szerokość.
const SIZE := Vector2i(16 * TerrainMap.CELL, 84)
## Ile trawy widać nad wałem.
const TOP := 2
const LEVEL := 10
const JAN_LEVEL := 25
## Odcień trawy (wysokość w TerrainMap), jaśniejszy od nizin, żeby budynki się odcinały.
const GRASS := 1
## Wał (u Jana mur) 16×10 kratek z bramą na środku dolnego boku.
const CELLS := Vector2i(16, 10)
const GATE := Rect2i(6, 9, 3, 1)
## Budynki osady: kratki i rodzaj.
const BUILDINGS: Dictionary[Rect2i, int] = {
	Rect2i(6, 2, 2, 2): BuildingTypes.Kind.MANOR,
	Rect2i(2, 2, 3, 3): BuildingTypes.Kind.BARRACKS,
	Rect2i(9, 2, 3, 2): BuildingTypes.Kind.WARBAND_HOUSE,
	Rect2i(13, 2, 1, 1): BuildingTypes.Kind.CHAPEL,
	Rect2i(2, 6, 2, 2): BuildingTypes.Kind.LUMBER_HUT,
	Rect2i(10, 5, 2, 2): BuildingTypes.Kind.FORGE,
	Rect2i(12, 6, 2, 2): BuildingTypes.Kind.HUNTER,
}

var _textures := BuildingTextures.new()
## Podłoże: czy pustynia → tekstura.
## Podłoże według terenu władcy: x pustynia, y wiśnie.
var _ground: Dictionary[Vector2i, ImageTexture] = {}
var _drawings: Dictionary[String, Array] = {}


## Osada władcy `ruler` na samej trawie (u władców pustyni na piasku, u władców Japonii z wiśniami).
static func village(ruler: String) -> BuildGrid:
	var map := TerrainMap.new()
	map.size = CELLS.x
	map.tiles.resize(map.size * map.size)
	map.heights.resize(map.size * map.size)
	map.heights.fill(GRASS)
	var grid := BuildGrid.new(map)
	grid.ruler = ruler
	var level := JAN_LEVEL if ruler == Rulers.JAN else LEVEL
	var wall := BuildingTypes.Kind.PALISADE if ruler == Rulers.JAN else BuildingTypes.Kind.RAMPART
	for x in CELLS.x:
		for y in CELLS.y:
			var c := Vector2i(x, y)
			if (x == 0 or y == 0 or x == CELLS.x - 1 or y == CELLS.y - 1) and not GATE.has_point(c):
				grid.place_outline(Rect2i(c, Vector2i.ONE), wall, level)
	grid.place_outline(GATE, BuildingTypes.Kind.GATE, level)
	for r in BUILDINGS:
		grid.place_outline(r, BUILDINGS[r], level)
	return grid


## Rysuje osadę władcy `ruler` od punktu `at`.
func draw(ci: CanvasItem, at: Vector2, ruler: String) -> void:
	var desert := Rulers.has_desert(ruler)
	var cherries := Rulers.has_cherries(ruler)
	var land := Vector2i(int(desert), int(cherries))
	if not _drawings.has(ruler):
		var grid := village(ruler)
		if not _ground.has(land):
			_ground[land] = ImageTexture.create_from_image(TerrainRenderer.render(grid.terrain, 0, false, desert, cherries))
		var list: Array[CastleView.Drawing] = []
		for id in grid.draw_order():
			list.append(CastleView.drawing_of(grid, _textures, id))
		_drawings[ruler] = list
	ci.draw_texture_rect_region(_ground[land], Rect2(at, SIZE), Rect2(Vector2.ZERO, SIZE))
	ci.draw_set_transform(at + Vector2(0, TOP))
	CastleView.draw_all(ci, _drawings[ruler])
	ci.draw_set_transform(Vector2.ZERO)
