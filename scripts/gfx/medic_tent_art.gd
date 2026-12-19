class_name MedicTentArt
extends RefCounted
## Namiot medyka na polu bitwy (#642, ADR 0194, makieta M2 A): płócienny namiot dwuspadowy ze znakiem medyków, stoi za
## startem atakującego. Symulacja bitwy go nie zna, to sam rysunek (BattleView). Znak medyków jest też na dachu Szpitala.

const SIZE := Vector2i(22, 15)
## Lewy górny róg namiotu względem kratki startu (px); gdy wychodzi za mapę, namiot staje po drugiej stronie startu.
const OFFSET := Vector2i(-20, -24)
const FLIP := Vector2i(6, 10)

static var _texture: ImageTexture


## Znak medyków 5×5: biały krzyż na zielonym polu (czerwony krzyż na bieli to znak chroniony).
static func cross(img: Image, at: Vector2i) -> void:
	PixelCanvas.rect(img, Rect2i(at, Vector2i(5, 5)), Palette.GRASS[1])
	PixelCanvas.rect(img, Rect2i(at + Vector2i(2, 1), Vector2i(1, 3)), Palette.LIMESTONE[3])
	PixelCanvas.rect(img, Rect2i(at + Vector2i(1, 2), Vector2i(3, 1)), Palette.LIMESTONE[3])


static func make_image() -> Image:
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var cloth := Palette.LIMESTONE
	for y in 11:
		@warning_ignore("integer_division")
		var half := y * 6 / 10
		for x in range(6 - half, 16 + half):
			var front := x <= 6 + half
			var col: Color = cloth[3] if front else cloth[2]
			if not front and (x - half) % 4 == 0:
				col = cloth[1]  # fałdy płótna
			@warning_ignore("integer_division")
			if front and y > 3 and absi(x - 6) <= (y - 3) / 3:
				col = Palette.SHADOW  # wejście
			if x == 6 - half or x == 6 + half or x == 15 + half or y == 0 or y == 10:
				col = Palette.WOOD[0]
			PixelCanvas.px(img, x, y + 3, col)
	cross(img, Vector2i(13, 6))
	PixelCanvas.rect(img, Rect2i(6, 0, 1, 3), Palette.WOOD[2])
	PixelCanvas.px(img, 0, 14, Palette.WOOD[3])
	PixelCanvas.px(img, 20, 14, Palette.WOOD[3])
	return img


static func texture() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(make_image())
	return _texture


## Lewy górny róg namiotu (px mapy) przy kratce startu `spawn` na mapie o boku `side` kratek, zawsze w całości na mapie.
static func origin(spawn: Vector2i, side: int) -> Vector2i:
	var at := spawn * TerrainMap.CELL
	var room := Vector2i(side, side) * TerrainMap.CELL - SIZE
	var p := at + OFFSET
	if p.x < 0:
		p.x = at.x + FLIP.x
	if p.y < 0:
		p.y = at.y + FLIP.y
	return p.clamp(Vector2i.ZERO, room)
