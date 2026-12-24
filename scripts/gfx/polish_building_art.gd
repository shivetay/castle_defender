class_name PolishBuildingArt
extends RefCounted
## Własne rysunki budynków polskich władców (ADR 0238, makiety z #270): Dwór i Kapliczka Mieszka I w epokach I–III (#1355,
## Palatium) i Jana III w epokach IV–VI (#1356, Pałac). Dachy, bramę, Kwatery, Donżon, tarcze i akcenty pozostałych epok
## rysuje VikingBuildingArt, wspólnie z wikingami.
## Obrys w kratkach i statystyki się nie zmieniają.

const KINDS: Array[int] = [BuildingTypes.Kind.MANOR, BuildingTypes.Kind.CHAPEL]

## Dach rotundy przy kamiennym Palatium.
const ROTUNDA_ROOF: Array[Color] = [Palette.BRICK_RED[0], Palette.BRICK_RED[0], Palette.BRICK_RED[1], Palette.BRICK_RED[2]]

## Wzory rysunków, legenda w _legend(). Wieża przy domu epoki II (od poziomu 2).
const TOWER: Array[String] = ["...B....", "..BBb...", ".BBBbm..", "BBBBbbm.", ".xxxxy..", ".xKxKy..", ".xxxxy..", ".yyyyy.."]
## Kamienne Palatium z rotundą (epoka III), bez krzyża.
const PALACE: Array[String] = ["................", "................", "................", "...........RRr..", ".BBBBBBBBBRRRrr.",
		"BBBBBBBBBRRRRrrr", "bbbbbbbbbSSSsst.", "bbbbbbbbbSwSwst.", "mmmmmmmmmSSSsst.", "SSSSSSSSsSSSsst.", "SwSSwSSwsSwSwst.",
		"SwSSwSSwsSSSsst.", "SSSddSSSsSSSsst.", "sssddsssttttttt."]
## Drewniany posąg (Kapliczka epoki I): mały do poziomu 2 i wysoki o dwóch twarzach od 3.
const IDOL_SMALL: Array[String] = ["..mBBm..", "..BKBK..", "..mBBm..", "...Bb...", "...Bb..."]
const IDOL: Array[String] = ["...mm...", "..mBBm..", "..BKBK..", "..mBBm..", "...Bb...", "..mBbm..", "...Bb...", ".tssst.."]
## Kamienna rotunda (Kapliczka od epoki II), bez krzyża.
const ROTUNDA: Array[String] = ["...Bb...", "..BBbm..", ".BBBbbm.", ".SSSsst.", ".SSddst.", ".SSddst."]
const CROSS: Array[String] = [".G.", "GGG", ".G."]
## Pałac Jana: korpus między dwiema wieżami o cebulastych hełmach, bez gałek, attyki, gzymsu, portalu i proporca.
const ROYAL_PALACE: Array[String] = ["................", ".CCc........CCc.", "CCCcc......CCCcc", ".IIi........IIi.",
		".IwiNNNNNNNNIwi.", ".IIiNNNNNNNNIIi.", ".IIinnnnnnnnIIi.", ".iiiiiiiiiiiiii.", ".IwiIwIIIwIiIwi.", ".IIiIwIIIwIiIIi.",
		".IIiIIIIIIIiIIi.", ".IwiIwIddwIiIwi.", ".IIiIwIddwIiIIi.", ".tttttttttttttt."]
## Attyka z oknem nad środkiem korpusu.
const ATTIC: Array[String] = ["..GG..", ".GIIG.", "GIwwIG"]
## Barokowa Kaplica z cebulastym hełmem.
const BAROQUE_CHAPEL: Array[String] = ["...G....", "..CCc...", ".CCCcc..", "..IIi...", ".NNNNnn.", ".IwIIwi.", ".IIddIi.", ".IIddIi."]


static func draw(img: Image, look: VikingBuildingArt.Look, kind: int) -> void:
	if look.style == VikingBuildingArt.Style.JAN:
		if kind == BuildingTypes.Kind.MANOR:
			_draw_royal_palace(img, look)
		else:
			_paint(img, look, Vector2i.ZERO, BAROQUE_CHAPEL)
	elif kind == BuildingTypes.Kind.MANOR:
		_draw_palatium(img, look)
	elif look.age == 0:
		_draw_idol(img, look)
	else:
		_draw_rotunda(img, look)


## Palatium. Poziomy w epoce I jak w długim domu: 1 mała izba, 2 z dymnikiem, 3 dłuższy dom z tarczami, 4 ze skrzyżowanymi
## deskami, 5 z proporcem. Epoka II: gont, od 2 wieża. Epoka III: kamienny dom z rotundą, od 2 krzyż na niej. W obu od 3
## tarcze, od 4 deski szczytowe, od 5 proporzec.
static func _draw_palatium(img: Image, look: VikingBuildingArt.Look) -> void:
	var lv := look.level
	var heads := lv >= VikingBuildingArt.HEADS_LEVEL
	if look.age == 0:
		var r := Rect2i(2, 4, 12, 8) if lv < 3 else Rect2i(1, 3, 14, 9)
		VikingBuildingArt._longhouse(img, look, r, look.roof(VikingBuildingArt.POLE_THATCH), HouseKit.Tex.THATCH,
				2 if lv >= 3 else 0, heads, lv >= 2, lv >= 5)
		return
	if look.age == 1:
		VikingBuildingArt._longhouse(img, look, Rect2i(1, 4, 14, 9), look.roof(VikingBuildingArt.SHINGLE), HouseKit.Tex.SHINGLE,
				2 if lv >= 3 else 0, heads, false, lv >= 5)
		if lv >= 2:
			var tower := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
			_paint(tower, look, Vector2i(8, 0), TOWER)
			BuildingArt._outline_and_light(tower)
			img.blend_rect(tower, Rect2i(Vector2i.ZERO, tower.get_size()), Vector2i.ZERO)
		return
	_paint(img, look, Vector2i.ZERO, PALACE)
	if lv >= 5:
		VikingBuildingArt._flag(img, look, Vector2i(4, 3))
	BuildingArt._outline_and_light(img)
	if lv >= 2:
		_paint(img, look, Vector2i(11, 0), CROSS)
	if lv >= 3:
		VikingBuildingArt._shield_row(img, look, [Vector2i(0, 11), Vector2i(5, 11)])
	if heads:
		VikingBuildingArt._head(img, look, Vector2i(1, 4), -1)


## Posąg. Poziomy: 1 mały słup, 2 udeptana ziemia, 3 wysoki posąg na kamieniach, 4 czerwone znaki, 5 dary u stóp.
static func _draw_idol(img: Image, look: VikingBuildingArt.Look) -> void:
	if look.level >= 2:
		VikingBuildingArt._trodden_ground(img)
	if look.level < 3:
		_paint(img, look, Vector2i(0, 3), IDOL_SMALL)
		return
	_paint(img, look, Vector2i.ZERO, IDOL)
	if look.level >= 4:
		for x: int in [2, 5]:
			PixelCanvas.px(img, x, 0, look.flag())
			PixelCanvas.px(img, x, 5, look.flag())
	if look.level >= 5:
		VikingBuildingArt._offerings(img, look)


## Rotunda. Poziomy w epoce II: 1 sama rotunda, 2 z krzyżem, 3 z oknami, 4 z niskimi apsydami, 5 z biało-czerwonymi
## tarczami przy wejściu. Epoka III jak II.5.
static func _draw_rotunda(img: Image, look: VikingBuildingArt.Look) -> void:
	_paint(img, look, Vector2i(0, 2), ROTUNDA)
	if look.level >= 2:
		_paint(img, look, Vector2i(2, 0), CROSS)
	if look.level >= 3:
		for x: int in [2, 5]:
			PixelCanvas.px(img, x, 6, Palette.WINDOW_GLOW[2])
	if look.level >= 4:
		for x: int in [0, 7]:
			PixelCanvas.px(img, x, 6, look.flag() if look.level >= 5 else Palette.LIMESTONE[2])
			PixelCanvas.px(img, x, 7, look.trim() if look.level >= 5 else Palette.LIMESTONE[1])


## Pałac Jana. Poziomy w epoce: 1 korpus z wieżami, 2 złote gałki na hełmach, 3 tarcze przy wejściu, 4 attyka i złoty
## gzyms, 5 złoty portal i proporzec. Epoka IV ma jasny tynk, V kremowy piaskowiec, a VI także okna w dachu i ogród od frontu.
static func _draw_royal_palace(img: Image, look: VikingBuildingArt.Look) -> void:
	var lv := look.level
	_paint(img, look, Vector2i.ZERO, ROYAL_PALACE)
	if look.age >= 5:
		for x: int in [9, 11]:
			PixelCanvas.px(img, x, 5, Palette.WINDOW_GLOW[2])
		for x in range(1, 15):
			if x < 7 or x > 8:
				PixelCanvas.px(img, x, 14, Palette.TURF_FRESH[2 if x % 2 == 0 else 0])
	if lv >= 4:
		_paint(img, look, Vector2i(5, 1), ATTIC)
		PixelCanvas.rect(img, Rect2i(1, 7, 14, 1), look.gold())
	if lv >= 5:
		PixelCanvas.rect(img, Rect2i(7, 9, 2, 2), look.gold())
		VikingBuildingArt._flag(img, look, Vector2i(4, 4))
	BuildingArt._outline_and_light(img)
	if lv >= 2:
		for x: int in [2, 13]:
			PixelCanvas.px(img, x, 0, look.gold())
	if lv >= 3:
		VikingBuildingArt._shield_row(img, look, [Vector2i(4, 10), Vector2i(9, 10)])


static func _paint(img: Image, look: VikingBuildingArt.Look, at: Vector2i, rows: Array[String]) -> void:
	var legend := _legend(look)
	for y in rows.size():
		for x in rows[y].length():
			if legend.has(rows[y][x]):
				PixelCanvas.px(img, at.x + x, at.y + y, legend[rows[y][x]])


## Dachy biorą kolory z rampy władcy, więc zimą od razu mają śnieg (VikingBuildingArt.Look.roof).
static func _legend(look: VikingBuildingArt.Look) -> Dictionary[String, Color]:
	var roof := look.roof(VikingBuildingArt.SHINGLE)
	var red := look.roof(ROTUNDA_ROOF)
	var tile := look.roof(VikingBuildingArt.RED_TILE)
	# jasny tynk epoki IV i zimą: śnieg nie bieli tego koloru, a piaskowiec tak (SnowCover)
	var wall := Palette.WARM_LIMESTONE if look.age <= 3 or look.snowy else Palette.SANDSTONE
	return {
		"B": roof[3], "b": roof[2], "m": roof[0], "R": red[3], "r": red[2], "G": look.gold(),
		"S": Palette.LIMESTONE[3], "s": Palette.LIMESTONE[1], "t": Palette.LIMESTONE[0],
		"x": Palette.TIMBER[3], "y": Palette.TIMBER[1],
		"N": tile[2], "n": tile[1], "C": Palette.WATER[2], "c": Palette.WATER[1], "I": wall[1], "i": wall[0],
		"w": Palette.WATER[0], "d": Palette.TIMBER[0], "K": Palette.BUILDING_OUTLINE,
	}
