class_name BrandIcons
extends RefCounted
## Ikony 9×9 na ekranie tytułowym (#657), zapisane w kodzie jako wzory znaków jak PixelIcons:
## litera „G” Google na jasnym kafelku, buźka Discorda na kafelku w kolorze „blurple” i zielony
## znacznik 5×5 (konto Google powiązane). Kolory z Palette.BRAND i Palette.UI. Tekstury powstają
## raz, przy pierwszym użyciu, i są trzymane w cache.

enum Icon { GOOGLE, DISCORD, CHECK }

const SIZE := 9

## Legenda wzorów: znak → kolor palety. '.' to przezroczystość.
const LEGEND := {
	"i": Palette.INK, "b": Palette.GOOGLE_COLORS[0], "r": Palette.GOOGLE_COLORS[1],
	"y": Palette.GOOGLE_COLORS[2], "g": Palette.GOOGLE_COLORS[3], "d": Palette.DISCORD_BLURPLE,
	"v": Palette.VALID,
}

const PATTERNS: Array = [
	[".iiiiiii.", "iiirrrrii", "iiriiiiri", "iyiiiiiii", "iyiiibbbi", "iyiiiiibi", "iigiiibii", "iiigggiii",
		".iiiiiii."],
	[".ddddddd.", "ddddddddd", "ddidddidd", "diiiiiiid", "diddiddid", "diiiiiiid", "ddiidiidd", "ddddddddd",
		".ddddddd."],
	["....v", "...vv", "v.vv.", "vvv..", ".v..."],
]

static var _textures: Array[ImageTexture] = []


## Obraz ikony `icon` (wzór z PATTERNS, rozmiar z jego wierszy).
static func make_image(icon: int) -> Image:
	var rows: Array = PATTERNS[icon]
	var h := rows.size()
	var w := (rows[0] as String).length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var row: String = rows[y]
		for x in w:
			var ch := row[x]
			if ch != ".":
				img.set_pixel(x, y, LEGEND[ch] as Color)
	return img


static func texture(icon: int) -> ImageTexture:
	if _textures.is_empty():
		for i in PATTERNS.size():
			_textures.append(ImageTexture.create_from_image(make_image(i)))
	return _textures[icon]


## Rysuje ikonę lewym górnym rogiem w `pos` (całe piksele).
static func draw(ci: CanvasItem, pos: Vector2, icon: int) -> void:
	ci.draw_texture(texture(icon), pos.floor())
