class_name RulerOfferCard
extends RefCounted
## Sprzedaż władcy za pieniądze w zakładce Władcy Targu (#1217, ADR 0192), a przy Mieszku i Janie jego portretu (#1357): kafelek (nazwa, portret z dekoracjami władcy,
## cena albo stan) i okno po dotknięciu (osada w jego stylu, plus i minus perka, trzy informacje przed zapłatą, przycisk
## z ceną). Układ i rysunek; stan i dotyk trzyma ShopPanel.

## Kafelki na stronie; dalsze strony przesuwa palec, jak listę ofert.
const PER_PAGE := 4
const TILE := Vector2(69, 108)
const TILE_GAP := 4
const TILE_TOP := 5
const CREST_Y := 19
## Ozdoba pod tarczą na kafelku i w oknie, węższa niż w okienku władcy.
const ORNAMENT := Vector2i(62, 26)
const ORNAMENT_DROP := 4
const WINDOW := Vector2(300, 162)
## Zawartość okna względem jego rogu: obrazek po lewej, portret i perk w prawej kolumnie, informacje pod obrazkiem.
const SCENE_AT := Vector2(8, 12)
const SIDE_X := 140
const CREST_AT_Y := 8
const PERK_Y := 81
const PERK_STEP := 11
const INFO_Y := 103
const INFO_STEP := 11
const BUTTON := Vector2(74, 14)
const BUTTON_Y := 140
## Informacje przed zapłatą (ADR 0192, pkt 11): wiking, Mieszko albo Jan z pierwszym portretem i sam drugi portret.
const INFO: Array[String] = ["Wybierasz go przy nowym zamku", "Epoki I-II: wał zamiast ostrokołu",
		"Liczby premii mogą się zmienić"]
const INFO_PORTRAIT: Array[String] = ["Wybierasz go przy nowym zamku", "Dostajesz władcę, ten portret i dekoracje",
		"Liczby premii mogą się zmienić"]
const INFO_SECOND: Array[String] = ["Masz już tego władcę, kupujesz sam portret", "Portret zmienia tylko wygląd",
		"Założysz go na ekranie Wygląd władcy"]


## Kafelek `i`-ty z `count`, razem na środku pod zakładkami.
static func tile_rect(view: Vector2, i: int, count: int) -> Rect2:
	var width := count * TILE.x + (count - 1) * TILE_GAP
	return Rect2(Vector2(floorf((view.x - width) / 2.0) + i * (TILE.x + TILE_GAP), ShopPanel.LIST_TOP + TILE_TOP), TILE)


static func tile_button_rect(tile: Rect2) -> Rect2:
	var size := Vector2(tile.size.x - 6, ShopPanel.BUTTON_H)
	return Rect2(tile.position + Vector2(3, tile.size.y - size.y - 6), size)


static func window_rect(view: Vector2) -> Rect2:
	return Rect2(((view - WINDOW) / 2.0).floor() + Vector2(0, 1), WINDOW)


## Przycisk z ceną (lewy) i Anuluj (prawy).
static func buy_rect(view: Vector2) -> Rect2:
	var box := window_rect(view)
	return Rect2(Vector2(floorf(box.get_center().x) - 2 - BUTTON.x, box.position.y + BUTTON_Y), BUTTON)


static func cancel_rect(view: Vector2) -> Rect2:
	return Rect2(buy_rect(view).position + Vector2(BUTTON.x + 4, 0), BUTTON)


## Perk w dwóch liniach: plus i minus.
static func perk_lines(ruler: String) -> PackedStringArray:
	var perk := Rulers.innate_perk(ruler)
	return PackedStringArray(["+ " + perk.get_slice(", ", 0), "- " + perk.get_slice(", ", 1)])


static func info_lines(o: ShopNet.Offer) -> Array[String]:
	if Rulers.is_viking(o.ruler):
		return INFO
	return INFO_SECOND if o.ruler_owned else INFO_PORTRAIT


## Tarcza władcy ze sprzedawanym portretem oraz zestawem i ozdobą, które dostaje się razem z władcą.
static func _draw_crest(ci: CanvasItem, at: Vector2, o: ShopNet.Offer) -> void:
	var crest := Rect2(at, RulerPanel.CREST_SIZE)
	var age := PixelUi.theme_age
	var i := Rulers.CASTLE_RULERS.find(o.ruler)
	var set_id := PortraitSets.VIKING_FIRST + i
	PortraitOrnaments.draw_under(ci, crest, PortraitOrnaments.RULER[i], ORNAMENT,
			ORNAMENT_DROP, set_id, age)
	PortraitSets.draw_shield(ci, crest, set_id, age)
	ci.draw_texture_rect(PortraitSets.portrait_texture(o.ruler, set_id, o.portrait), RulerPanel.portrait_in(crest), false)


static func draw_tile(ci: CanvasItem, tile: Rect2, o: ShopNet.Offer, state: int, pressed: bool) -> void:
	PixelUi.panel(ci, tile, PixelUi.theme_age, pressed)
	PixelFont.draw_centered(ci, Rect2(tile.position + Vector2(0, 6), Vector2(tile.size.x, PixelFont.LINE)), o.name, Palette.INK)
	_draw_crest(ci, tile.position + Vector2(floorf((tile.size.x - RulerPanel.CREST_SIZE.x) / 2.0), CREST_Y), o)
	_draw_price(ci, tile_button_rect(tile), o, state, pressed)


static func draw_window(ci: CanvasItem, view: Vector2, o: ShopNet.Offer, state: int, pressed: int, scene: RulerScene) -> void:
	var box := window_rect(view)
	PixelUi.popup(ci, view, box, o.name)
	var picture := Rect2(box.position + SCENE_AT, RulerScene.SIZE)
	ci.draw_rect(picture.grow(1), Palette.SHADOW)
	scene.draw(ci, picture.position, o.ruler)
	var side := Rect2(box.position + Vector2(SIDE_X, PERK_Y), Vector2(box.size.x - SIDE_X - PixelUi.PANEL_BORDER, PixelFont.LINE))
	_draw_crest(ci, Vector2(side.position.x + floorf((side.size.x - RulerPanel.CREST_SIZE.x) / 2.0), box.position.y + CREST_AT_Y), o)
	var perk := perk_lines(o.ruler)
	PixelFont.draw_centered(ci, side, perk[0], Palette.VALID)
	side.position.y += PERK_STEP
	PixelFont.draw_centered(ci, side, perk[1], Palette.ACCENT)
	var info := info_lines(o)
	for i in info.size():
		PixelFont.draw_text(ci, box.position + Vector2(SCENE_AT.x, INFO_Y + i * INFO_STEP), Lang.t(info[i]),
				Palette.INK if i == 0 else Palette.THATCH[2])
	_draw_price(ci, buy_rect(view), o, state, pressed == ShopPanel.Target.CONFIRM_BUY)
	Hud.paint_button(ci, cancel_rect(view), Lang.t(ShopPanel.CONFIRM_CANCEL_LABEL if state == ShopPanel.CardState.READY
			else ShopPanel.CLOSE_LABEL), pressed == ShopPanel.Target.CONFIRM_CANCEL, false)


static func _draw_price(ci: CanvasItem, r: Rect2, o: ShopNet.Offer, state: int, pressed: bool) -> void:
	var label := ShopPanel.button_label(state, o, 0)
	if state == ShopPanel.CardState.READY:
		PixelUi.accent_button(ci, r, label, PixelUi.theme_age, pressed)
	else:
		Hud.paint_button(ci, r, label, false, true)
