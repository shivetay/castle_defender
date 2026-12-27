class_name DuelIcon
extends RefCounted
## Dwaj konni rycerze walczący na miecze (zasłona po Pomiń, SyncCurtain.Mode.BATTLE), zapisani w kodzie jako
## wzory znaków jak SmithIcon. Rycerz patrzy w prawo; przeciwnik to jego lustrzane odbicie w innych barwach.
## Klatka to BASE z nałożonymi nogami konia (LEGS) i ręką z mieczem (ARMS). Atlas powstaje raz i jest w cache.

## Rozmiar jednego rycerza (px).
const W := 30
const H := 27
enum Legs { STAND, STRETCH, GATHER }
enum Arm { UP, MID, HIT }
## Wiersz, od którego zaczynają się nogi konia.
const LEGS_Y := 22
## Iskry w miejscu, gdzie stykają się miecze: wiersz i przesunięcia od środka (px).
const SPARK_Y := 5
const SPARKS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -2), Vector2i(-1, -3), Vector2i(-3, -2),
		Vector2i(2, -2), Vector2i(-4, 2), Vector2i(3, 2)]

## Legenda: znak → kolor palety. '.' to przezroczystość. Barwy rycerza (t, T, p) i maść konia (h, H, j) z TEAMS.
const LEGEND := {
	"k": Palette.WOOD[0], "d": Palette.GENERAL_METAL[0], "S": Palette.GENERAL_METAL[1], "L": Palette.GENERAL_METAL[2],
	"g": Palette.THATCH[2], "b": Palette.WOOD[2], "m": Palette.WOOD[1],
}
## Lewy: kasztan w błękicie. Prawy: siwek w czerwieni.
const TEAMS: Array[Dictionary] = [
	{"t": Palette.SIDE_DEFENDER, "T": Palette.WATER[1], "p": Palette.SIDE_DEFENDER,
		"j": Palette.TIMBER[1], "h": Palette.TIMBER[2], "H": Palette.TIMBER[3]},
	{"t": Palette.ROOF_TILE_RED[1], "T": Palette.ROOF_TILE_RED[0], "p": Palette.ROOF_TILE_RED[2],
		"j": Palette.GREY_STONE[1], "h": Palette.GREY_STONE[2], "H": Palette.GREY_STONE[3]},
]

const BASE: Array[String] = [
	"..............................",
	"..............................",
	"............pp................",
	"...........ppp................",
	"..........ppkkkk..............",
	"...........kSLLk..............",
	"...........kSkkk..............",
	"...........kSSLk.......k.k....",
	"............kkk.......kHkHk...",
	"..........kttttk....mmkHhhk...",
	".........kTttttk...mmkHhkhHk..",
	".........kTttttk..mmkHhhhhhHk.",
	".........kTttttk.mmkHhhhkhhhk.",
	"..kkk....kTttttkkmkHhhhk.kkk..",
	".kjjjkkkkkkSSkkkkkHhhhhk......",
	"kjjkHHHHHkbSSbbkHHHhhhhk......",
	"kjkHhhttttSSStttttthhhhk......",
	"kjkhhttttttSStttttttthhk......",
	"kjkhhtttttkSSktttttttthk......",
	"kjkhhTtTtTkddkTtTtTtThk.......",
	".kkhhhhhhhhkkhhhhhhhhhk.......",
	"...kjhhhkkkkkkkkkkhhhjk.......",
]

const LEGS: Array = [
	[
		"...kjhk.kjhk.....khhkkjhk.....",
		"...kjhk..kjk.....khhk.kjk.....",
		"...kjk...kjk......khk.kjk.....",
		"...kjk...kjk......khk.kjk.....",
		"...kkk...kkk......kkk.kkk.....",
	],
	[
		"..kjhk....kjhk....kjhkkhhk....",
		".kjhk......kjhk....kjk.khhk...",
		"kjhk........kjhk..kjk...khhk..",
		"kjk..........kjk.kjk.....khk..",
		"kk............kk.kk.......kk..",
	],
	[
		"...kjhkkjhk......khhkjhk......",
		"....kjhkjk.......khhkjk.......",
		".....khkjk......khhkkjk.......",
		"....khkkjk......khk..kjk......",
		"....kk..kk......kk...kk.......",
	],
]

const ARMS: Array = [
	[
		"..................L...........",
		"..................L...........",
		"..................L...........",
		".................LL...........",
		".................L............",
		"................LL............",
		"................g.............",
		".................g............",
		".................SS...........",
		"...............tt.............",
		"..............tt..............",
		"..............................",
		"..............................",
		"..............................",
	],
	[
		"..............................",
		"........................L.....",
		".......................LL.....",
		"......................LL......",
		".....................LL.......",
		"....................LL........",
		"..................gLL.........",
		"..................S...........",
		".................Sg...........",
		"...............tt.............",
		"..............tt..............",
		"..............................",
		"..............................",
		"..............................",
	],
	[
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"........................LLLLLL",
		"....................LLLLLL....",
		"...................gLL........",
		"..................SS..........",
		"................tt.g..........",
		"..............tt..............",
		"..............................",
		"..............................",
		"..............................",
	],
]

static var _atlas: ImageTexture


## Znak klatki w punkcie (x, y): ręka przed nogami i tułowiem.
static func _char_at(legs: int, arm: int, x: int, y: int) -> String:
	var over: Array = ARMS[arm]
	if y < over.size() and String(over[y])[x] != ".":
		return String(over[y])[x]
	return BASE[y][x] if y < LEGS_Y else String((LEGS[legs] as Array)[y - LEGS_Y])[x]


## Obraz atlasu: kolumny to klatki (nogi × ręka), wiersze to rycerze z TEAMS; drugi jest odbity w lewo.
static func make_atlas() -> Image:
	var img := Image.create(W * LEGS.size() * ARMS.size(), H * TEAMS.size(), false, Image.FORMAT_RGBA8)
	for team in TEAMS.size():
		var colors := LEGEND.merged(TEAMS[team])
		for frame in LEGS.size() * ARMS.size():
			for y in H:
				for x in W:
					@warning_ignore("integer_division")
					var ch := _char_at(frame / ARMS.size(), frame % ARMS.size(), x, y)
					if ch != ".":
						var px := x if team == 0 else W - 1 - x
						img.set_pixel(frame * W + px, team * H + y, colors[ch] as Color)
	return img


## Rysuje pojedynek w skali całkowitej `scale`: `top` to środek górnej krawędzi, `gap` to odległość każdego rycerza
## od środka (px wzoru). Przy ciosie (Arm.HIT) z bliska lecą iskry.
static func draw(ci: CanvasItem, top: Vector2, legs: int, arm: int, gap: int, scale: int = 1) -> void:
	if _atlas == null:
		_atlas = ImageTexture.create_from_image(make_atlas())
	var at := top.floor()
	var size := Vector2(W, H)
	var column := (legs * ARMS.size() + arm) * W
	ci.draw_texture_rect_region(_atlas, Rect2(at - Vector2(W + gap, 0) * scale, size * scale),
			Rect2(Vector2(column, 0), size))
	ci.draw_texture_rect_region(_atlas, Rect2(at + Vector2(gap, 0) * scale, size * scale),
			Rect2(Vector2(column, H), size))
	if arm == Arm.HIT and gap == 0:
		for i in SPARKS.size():
			var color := Palette.INK if i < 2 else (Palette.THATCH[2] if i % 2 == 0 else Palette.ACCENT)
			ci.draw_rect(Rect2(at + Vector2(SPARKS[i].x, SPARKS[i].y + SPARK_Y) * scale, Vector2.ONE * scale), color)
