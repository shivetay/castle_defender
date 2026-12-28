class_name DecorShop
extends RefCounted
## Zakładka Dekoracje w Targu (#1069, ADR 0159, ADR 0241): układ, podgląd i kafelki; stan i zakup trzyma ShopPanel.
## Podzakładki z rodzajami (Chorągwie, Ozdoby, Flagi zamku), pod nimi po lewej duży podgląd wybranego elementu z nazwą
## i przyciskiem (cena, „Załóż”), a po prawej kafelki wszystkich elementów rodzaju: najpierw te za pieniądze, niżej za
## złoto z gry. Zielony znak na kafelku: gracz już go ma. Obrazki kafelków powstają po kilka na klatkę (BUDGET_US)
## i leżą w cache, żeby otwarcie zakładki nie zatrzymało gry.

## Rodzaj elementu na podzakładkę.
const KINDS: Array[String] = [ShopNet.COSMETIC_SET, ShopNet.COSMETIC_ORNAMENT, ShopNet.COSMETIC_FLAG]
const LABELS: Array[String] = ["Chorągwie", "Ozdoby", "Flagi zamku"]
const SUB_H := 13
const GAP := 2
## Podgląd: tarcza jak w okienku władcy, pod nią do dwóch linii nazwy i przycisk.
const PREVIEW_W := 94
const CREST := RulerPanel.CREST_SIZE
const ORNAMENT := Vector2i(76, 33)
const ORNAMENT_DROP := 5
const NAME_LINES := 2
const BUTTON_H := 12
## Flaga w podglądzie w powiększeniu 2×.
const FLAG_ZOOM := 2
## Kafelek i obrazek w nim na rodzaj (jak KINDS).
const TILES: Array[Vector2] = [Vector2(25, 32), Vector2(36, 22), Vector2(23, 23)]
const SET_IMAGE := Vector2i(21, 27)
const MARK := 3
## Czas na nowe obrazki kafelków w jednej klatce; pierwszy powstaje zawsze.
const BUDGET_US := 8000

static var _tiles: Dictionary[String, Texture2D] = {}


static func top(view: Vector2) -> float:
	return sub_rect(view, 0, 1).end.y + GAP + 1


## Podzakładka `i` z `count` widocznych.
static func sub_rect(view: Vector2, i: int, count: int) -> Rect2:
	var w := floorf((ShopPanel.row_width() - (count - 1) * GAP) / count)
	return Rect2(ShopPanel.cards_left(view) + i * (w + GAP), ShopPanel.LIST_TOP, w, SUB_H)


static func preview_rect(view: Vector2) -> Rect2:
	return Rect2(ShopPanel.cards_left(view), top(view), PREVIEW_W, ShopPanel.list_bottom(view) - top(view))


static func button_rect(view: Vector2) -> Rect2:
	var p := preview_rect(view)
	return Rect2(p.position.x + 6, p.end.y - BUTTON_H - PixelUi.PANEL_BORDER - 1, p.size.x - 12, BUTTON_H)


static func name_rect(view: Vector2, lines: int) -> Rect2:
	var p := preview_rect(view)
	var h := lines * PixelFont.LINE
	return Rect2(p.position.x + PixelUi.PANEL_BORDER, button_rect(view).position.y - 1 - h, p.size.x - 2 * PixelUi.PANEL_BORDER, h)


static func crest_rect(view: Vector2) -> Rect2:
	var p := preview_rect(view)
	return Rect2(p.position + Vector2(floorf((p.size.x - CREST.x) / 2.0), PixelUi.PANEL_BORDER), CREST)


static func grid_rect(view: Vector2) -> Rect2:
	var p := preview_rect(view)
	var left := p.end.x + 4
	return Rect2(left, p.position.y, ShopPanel.cards_left(view) + ShopPanel.row_width() - left, p.size.y)


static func cols(view: Vector2, sub: int) -> int:
	return maxi(1, int((grid_rect(view).size.x + GAP) / (TILES[sub].x + GAP)))


static func rows(view: Vector2, sub: int) -> int:
	return maxi(1, int((grid_rect(view).size.y + GAP) / (TILES[sub].y + GAP)))


## Kafelek `i`-ty od pierwszego widocznego rzędu.
static func tile_rect(view: Vector2, sub: int, i: int) -> Rect2:
	var area := grid_rect(view)
	var n := cols(view, sub)
	var step := TILES[sub] + Vector2(GAP, GAP)
	var off := floorf((area.size.x - n * step.x + GAP) / 2.0)
	@warning_ignore("integer_division")
	return Rect2(area.position + Vector2(off + (i % n) * step.x, (i / n) * step.y), TILES[sub])


static func max_first(view: Vector2, sub: int, count: int) -> int:
	return maxi(0, ceili(count / float(cols(view, sub))) - rows(view, sub))


## Klucz elementu niezależny od katalogu: rodzaj i id.
static func item_key(o: ShopNet.Offer) -> String:
	return "%s:%d" % [o.cosmetic_kind, o.cosmetic_item]


## Nazwa elementu w podglądzie, najwyżej NAME_LINES linii.
static func name_lines(o: ShopNet.Offer) -> PackedStringArray:
	return PixelFont.wrap(o.name, PREVIEW_W - 2 * PixelUi.PANEL_BORDER, NAME_LINES)


## Obrazek kafelka z cache; null: jeszcze go nie ma.
static func cached(o: ShopNet.Offer, age: int) -> Texture2D:
	return _tiles.get(_tile_key(o, age))


static func _tile_key(o: ShopNet.Offer, age: int) -> String:
	return "%s:%d" % [item_key(o), age]


static func make_tile(o: ShopNet.Offer, age: int) -> Texture2D:
	var tex: Texture2D
	match o.cosmetic_kind:
		ShopNet.COSMETIC_SET:
			tex = PortraitSets.shield_texture(o.cosmetic_item, SET_IMAGE, age)
		ShopNet.COSMETIC_ORNAMENT:
			tex = PortraitOrnaments.texture(o.cosmetic_item, PortraitOrnaments.TILE, PortraitSets.NONE, age)
		_:
			tex = CastleFlags.texture(o.cosmetic_item)
	_tiles[_tile_key(o, age)] = tex
	return tex


# --- Rysowanie ---------------------------------------------------------------------------------

## Kafelki widocznych rzędów; zwraca true, gdy część obrazków powstanie dopiero w następnej klatce.
static func draw_tiles(ci: CanvasItem, view: Vector2, sub: int, list: Array[ShopNet.Offer], first: int,
		chosen: ShopNet.Offer, pressed: int) -> bool:
	var age := PixelUi.theme_age
	var start := first * cols(view, sub)
	var began := Time.get_ticks_usec()
	var made := false
	var waiting := false
	for i in range(start, mini(list.size(), start + rows(view, sub) * cols(view, sub))):
		var o := list[i]
		var r := tile_rect(view, sub, i - start)
		PixelUi.panel(ci, r, age, o == chosen or pressed == i)
		var tex := cached(o, age)
		if tex == null and (not made or Time.get_ticks_usec() - began < BUDGET_US):
			tex = make_tile(o, age)
			made = true
		if tex == null:
			waiting = true
		else:
			ci.draw_texture(tex, (r.get_center() - tex.get_size() / 2.0).floor())
		if o.owned:
			var m := Rect2(r.end - Vector2(MARK + 3, MARK + 3), Vector2(MARK + 2, MARK + 2))
			ci.draw_rect(m, Palette.SHADOW)
			ci.draw_rect(m.grow(-1), Palette.VALID)
	return waiting


## Podgląd elementu `o` na wyglądzie gracza (`set_id`, `variant`): zestaw na portrecie, ozdoba pod zestawem gracza,
## flaga na maszcie. Przycisk rysuje ShopPanel.
static func draw_preview(ci: CanvasItem, view: Vector2, o: ShopNet.Offer, ruler: String, set_id: int, variant: int) -> void:
	var age := PixelUi.theme_age
	PixelUi.panel(ci, preview_rect(view), age)
	var crest := crest_rect(view)
	if o.cosmetic_kind == ShopNet.COSMETIC_FLAG:
		var size := Vector2(CastleFlags.SIZE * FLAG_ZOOM)
		ci.draw_texture_rect(CastleFlags.texture(o.cosmetic_item), Rect2((crest.get_center() - size / 2.0).floor(), size), false)
	else:
		var worn := set_id
		if o.cosmetic_kind == ShopNet.COSMETIC_SET:
			worn = o.cosmetic_item
		PortraitSets.draw_shield(ci, crest, worn, age)
		if o.cosmetic_kind == ShopNet.COSMETIC_ORNAMENT:
			PortraitOrnaments.draw_under(ci, crest, o.cosmetic_item, ORNAMENT, ORNAMENT_DROP, worn, age)
		ci.draw_texture_rect(PortraitSets.portrait_texture(ruler, worn, variant), RulerPanel.portrait_in(crest), false)
	var lines := name_lines(o)
	var box := name_rect(view, lines.size())
	for j in lines.size():
		PixelFont.draw_centered(ci, Rect2(box.position.x, box.position.y + j * PixelFont.LINE, box.size.x, PixelFont.LINE),
				lines[j], Palette.INK)
