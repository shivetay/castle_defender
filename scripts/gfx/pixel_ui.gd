class_name PixelUi
extends RefCounted
## Wspólny zestaw rysowania interfejsu (ADR 0063, skill `pixel-ui-design`): tokeny i prymitywy, z których
## HUD i panele składają przyciski, plakietki, dymki i tła. Panel nie rysuje własnej ramki ani przycisku
## obok zestawu. Funkcje są statyczne i bez stanu: dostają CanvasItem i prostokąt w całych pikselach.
## Kolory wyłącznie z Palette; przezroczystość tylko przez tokeny DIM_*.

## Przyciemnienia tła (Color(Palette.SHADOW, DIM_*)), od najlżejszego. Każda rola ma jeden token;
## nowa wartość dla istniejącej roli to błąd.
## Pasek komunikatu u dołu ekranu.
const DIM_LIGHT := 0.6
## Pasek celu samouczka, okienko pod ikoną przycisku, strzałka podglądu w spoczynku.
const DIM := 0.7
## Górny pasek surowców.
const DIM_BAR := 0.8
## Karta budynku i dymek z nazwą przycisku.
const DIM_CARD := 0.85
## Wciśnięta strzałka podglądu.
const DIM_PRESSED := 0.9
## Przyciemnienie portretu pod palcem.
const DIM_TINT := 0.4
## Wnętrze panelu i karty w ramce.
const DIM_PANEL := 0.92

## Margines okienka pod ikoną (z każdej strony) i odstęp dymka od przycisku.
const WELL_PAD := 2
const TIP_GAP := 3
## Kropka nowych ataków (#328).
const ALERT_SIZE := 4
## Plakietka z liczbą: wysokość i największa liczba pokazywana wprost (wyżej „9+”, review #191).
const BADGE_H := 9
const BADGE_MAX := 9
## Grubość ramki panelu i karty: obrys, jasna listwa, ciemna listwa.
const PANEL_BORDER := 3
## Wysokość wstęgi z tytułem karty i jej wysunięcie nad górną krawędź panelu.
const RIBBON_H := 11
const RIBBON_RISE := 5
## Jasna i ciemna listwa paska u góry i u dołu ekranu.
const BAR_EDGE := 2


## Materiał ramek w epoce `age` (ADR 0063): [ciemny, wypełnienie, jasna listwa, nit]. I drewno ze strzechą,
## II gont z kamieniem, III dachówka z wapieniem, IV łupek z szarym kamieniem. Tekst i statusy mają
## te same kolory w każdej epoce.
static func frame_ramp(age: int) -> Array[Color]:
	match clampi(age, 0, Ages.COUNT - 1):
		1:
			return [Palette.WOOD[0], Palette.SHINGLE[0], Palette.SHINGLE[2], Palette.STONE[2]]
		2:
			return [Palette.ROOF_TILE_RED[0], Palette.ROOF_TILE_RED[1], Palette.LIMESTONE[1], Palette.LIMESTONE[3]]
		3:
			return [Palette.SLATE[0], Palette.SLATE[1], Palette.GREY_STONE[1], Palette.GREY_STONE[3]]
	return [Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[3], Palette.THATCH[2]]


## Ramka z obrysem SHADOW, listwami 1 px (jasna u góry i z lewej, ciemna u dołu i z prawej, odwrócone, gdy
## `active`) i nitem w lewym górnym rogu. `disabled`: ciemne wypełnienie bez listew.
static func frame(ci: CanvasItem, r: Rect2, age: int, active: bool = false, disabled: bool = false) -> void:
	var c := frame_ramp(age)
	ci.draw_rect(r, Palette.SHADOW)
	var inner := r.grow(-1)
	ci.draw_rect(inner, c[0] if disabled or active else c[1])
	if disabled:
		return
	var lit: Color = c[0] if active else c[2]
	var dark: Color = c[2] if active else c[0]
	ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), lit)
	ci.draw_rect(Rect2(inner.position, Vector2(1, inner.size.y)), lit)
	ci.draw_rect(Rect2(inner.position.x, inner.end.y - 1, inner.size.x, 1), dark)
	ci.draw_rect(Rect2(inner.end.x - 1, inner.position.y, 1, inner.size.y), dark)
	ci.draw_rect(Rect2(inner.position, Vector2.ONE), c[3])


## Przycisk w ramce epoki: napis z cieniem, wciśnięty przesuwa treść o 1 px w dół, nieaktywny ma
## ciemne wypełnienie i przygaszony napis bez cienia.
static func framed_button(ci: CanvasItem, r: Rect2, label: String, age: int, active: bool, disabled: bool) -> void:
	frame(ci, r, age, active, disabled)
	var at := r if not active else Rect2(r.position + Vector2(0, 1), r.size)
	PixelFont.draw_centered(ci, at, label, Palette.WOOD[2] if disabled else Palette.INK, not disabled)


## Przycisk z ikoną 12×12 (PixelIcons.HUD_MENU) w ramce epoki; liczba w plakietce przy lewym dolnym rogu,
## a wciśnięty pokazuje `label` w dymku po lewej.
static func framed_icon_button(ci: CanvasItem, r: Rect2, icon: int, label: String, age: int, active: bool,
		count: int) -> void:
	frame(ci, r, age, active)
	var at := icon_pos(r, PixelIcons.HUD_MENU_SIZE) + (Vector2(0, 1) if active else Vector2.ZERO)
	PixelIcons.draw_hud_menu(ci, at, icon)
	if count > 0:
		count_badge(ci, r, count)
	if active:
		framed_tooltip_left(ci, r, label, age)


## Dymek w ramce epoki z napisem `label` po lewej stronie przycisku `owner`.
static func framed_tooltip_left(ci: CanvasItem, owner: Rect2, label: String, age: int) -> void:
	var w := PixelFont.text_width(label) + 8
	var tip := Rect2(owner.position.x - w - TIP_GAP, owner.position.y + 2, w, owner.size.y - 4)
	frame(ci, tip, age)
	PixelFont.draw_centered(ci, tip, label, Palette.INK, true)


## Panel (karta, okienko) w ramce epoki: obrys, jasna i ciemna listwa, ciemne wnętrze DIM_PANEL,
## nity w czterech rogach.
static func panel(ci: CanvasItem, r: Rect2, age: int) -> void:
	var c := frame_ramp(age)
	ci.draw_rect(r, Palette.SHADOW)
	ci.draw_rect(r.grow(-1), c[2])
	ci.draw_rect(r.grow(-2), c[0])
	dim(ci, r.grow(-PANEL_BORDER), DIM_PANEL)
	for p: Vector2 in [r.position + Vector2(1, 1), Vector2(r.end.x - 2, r.position.y + 1),
			Vector2(r.position.x + 1, r.end.y - 2), r.end - Vector2(2, 2)]:
		ci.draw_rect(Rect2(p, Vector2.ONE), c[3])


## Wstęga z tytułem w kolorze proporców epoki, wysunięta nad górną krawędź panelu `owner` przy jego lewym rogu.
static func ribbon_rect(owner: Rect2, title: String) -> Rect2:
	return Rect2(owner.position.x + 6, owner.position.y - RIBBON_RISE, PixelFont.text_width(title) + 12, RIBBON_H)


static func ribbon(ci: CanvasItem, owner: Rect2, title: String, age: int) -> void:
	var r := ribbon_rect(owner, title)
	ci.draw_rect(r, Palette.SHADOW)
	ci.draw_rect(r.grow(-1), Palette.FLAG_ACCENTS[clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1)])
	ci.draw_rect(Rect2(r.position.x + 1, r.end.y - 2, r.size.x - 2, 1), Color(Palette.SHADOW, DIM))
	PixelFont.draw_text(ci, r.position + Vector2(6, 1), title, Palette.INK, true)


## Pasek u góry (`top`) albo u dołu ekranu: przyciemnienie DIM_BAR z listwą epoki od strony mapy.
static func screen_bar(ci: CanvasItem, r: Rect2, top: bool, age: int) -> void:
	dim(ci, r, DIM_BAR)
	var lit: Color = frame_ramp(age)[2]
	var y := r.end.y - BAR_EDGE if top else r.position.y
	ci.draw_rect(Rect2(r.position.x, y, r.size.x, 1), lit if top else Palette.SHADOW)
	ci.draw_rect(Rect2(r.position.x, y + 1, r.size.x, 1), Palette.SHADOW if top else lit)


## Przycisk-strzałka w ramce epoki.
static func framed_arrow_button(ci: CanvasItem, r: Rect2, dir: Vector2i, age: int, active: bool) -> void:
	frame(ci, r, age, active)
	arrow(ci, Rect2(r.position + (Vector2(0, 1) if active else Vector2.ZERO), r.size), dir, Palette.INK)


## Prostokąt przyciemnienia `alpha` (token DIM_*).
static func dim(ci: CanvasItem, r: Rect2, alpha: float) -> void:
	ci.draw_rect(r, Color(Palette.SHADOW, alpha))


## Przycisk z desek: jaśniejszy, gdy wciśnięty; wyszarzony napis, gdy nieaktywny.
static func button(ci: CanvasItem, r: Rect2, label: String, active: bool, disabled: bool) -> void:
	ci.draw_rect(r, Palette.WOOD[2] if active else Palette.WOOD[1])
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Palette.WOOD[3])
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Palette.WOOD[0])
	var col: Color = Palette.WOOD[0] if disabled else Palette.INK
	PixelFont.draw_centered(ci, r, label, col)


## Lewy górny róg ikony `size`×`size` wyśrodkowanej w `r`.
static func icon_pos(r: Rect2, size: int) -> Vector2:
	return r.position + ((r.size - Vector2(size, size)) / 2.0).floor()


## Ciemne okienko pod ikoną `size`×`size` z lewym górnym rogiem w `at`, żeby drewniane ikony
## odcinały się od deski.
static func well(ci: CanvasItem, at: Vector2, size: int) -> void:
	dim(ci, Rect2(at - Vector2(WELL_PAD, WELL_PAD), Vector2(size + 2 * WELL_PAD, size + 2 * WELL_PAD)), DIM)


## Przycisk z ikoną menu (PixelIcons.MENU): deska jak w button, ikona pośrodku na okienku, liczba
## w plakietce przy lewym dolnym rogu. Wciśnięty pokazuje `label` w dymku po lewej.
static func icon_button(ci: CanvasItem, r: Rect2, icon: int, label: String, active: bool, count: int) -> void:
	button(ci, r, "", active, false)
	var at := icon_pos(r, PixelIcons.MENU_SIZE)
	well(ci, at, PixelIcons.MENU_SIZE)
	PixelIcons.draw_menu(ci, at, icon)
	if count > 0:
		count_badge(ci, r, count)
	if active:
		tooltip_left(ci, r, label)


## Tekst plakietki: liczba albo „9+”, żeby plakietka nie rosła w lewo nad mapę.
static func badge_text(count: int) -> String:
	return str(count) if count <= BADGE_MAX else "%d+" % BADGE_MAX


## Prostokąt plakietki z liczbą `count` przy lewym dolnym rogu przycisku `owner`.
static func badge_rect(owner: Rect2, count: int) -> Rect2:
	var w := PixelFont.text_width(badge_text(count)) + 2
	return Rect2(owner.position.x - w + 3, owner.end.y - 8, w, BADGE_H)


## Czerwona plakietka z liczbą zleceń przy lewym dolnym rogu przycisku `owner`.
static func count_badge(ci: CanvasItem, owner: Rect2, count: int) -> void:
	var badge := badge_rect(owner, count)
	ci.draw_rect(badge.grow(1), Palette.SHADOW)
	ci.draw_rect(badge, Palette.ACCENT)
	PixelFont.draw_text(ci, badge.position + Vector2(1, 0), badge_text(count), Palette.INK)


## Kropka alertu ALERT_SIZE×ALERT_SIZE w prawym górnym rogu przycisku `owner`, nad ikoną.
static func alert_rect(owner: Rect2) -> Rect2:
	return Rect2(owner.end.x - ALERT_SIZE - 1, owner.position.y + 1, ALERT_SIZE, ALERT_SIZE)


static func alert_dot(ci: CanvasItem, owner: Rect2) -> void:
	var r := alert_rect(owner)
	ci.draw_rect(r.grow(1), Palette.SHADOW)
	ci.draw_rect(r, Palette.ACCENT)


## Dymek z napisem `label` po lewej stronie przycisku `owner`, tej samej wysokości.
static func tooltip_left(ci: CanvasItem, owner: Rect2, label: String) -> void:
	var w := PixelFont.text_width(label) + 6
	var tip := Rect2(owner.position.x - w - TIP_GAP, owner.position.y, w, owner.size.y)
	dim(ci, tip, DIM_CARD)
	PixelFont.draw_centered(ci, tip, label, Palette.INK)


## Trójkąt strzałki w kierunku `dir`, wyśrodkowany w `r`, z pasków 1 px (bez obrotu i filtrowania).
static func arrow(ci: CanvasItem, r: Rect2, dir: Vector2i, col: Color) -> void:
	var c := r.position + (r.size * 0.5).floor()
	for i in 4:
		# i = 0 to czubek; pasek ma 2i+1 px w poprzek kierunku
		var along := 2 - i
		if dir.x == 0:
			ci.draw_rect(Rect2(c.x - i - 1, c.y + along * dir.y - (1 if dir.y > 0 else 0), 2 * i + 2, 1), col)
		else:
			ci.draw_rect(Rect2(c.x + along * dir.x - (1 if dir.x > 0 else 0), c.y - i - 1, 1, 2 * i + 2), col)


## Przycisk-strzałka: przyciemnione pole (mocniej, gdy wciśnięte) i strzałka w kolorze tekstu.
static func arrow_button(ci: CanvasItem, r: Rect2, dir: Vector2i, active: bool) -> void:
	dim(ci, r, DIM_PRESSED if active else DIM)
	arrow(ci, r, dir, Palette.INK)
