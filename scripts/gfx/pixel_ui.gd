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

## Margines okienka pod ikoną (z każdej strony) i odstęp dymka od przycisku.
const WELL_PAD := 2
const TIP_GAP := 3
## Kropka nowych ataków (#328).
const ALERT_SIZE := 4
## Plakietka z liczbą: wysokość i największa liczba pokazywana wprost (wyżej „9+”, review #191).
const BADGE_H := 9
const BADGE_MAX := 9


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
	ci.draw_rect(badge, Palette.ACCENT)
	PixelFont.draw_text(ci, badge.position + Vector2(1, 0), badge_text(count), Palette.INK)


## Kropka alertu ALERT_SIZE×ALERT_SIZE w prawym górnym rogu przycisku `owner`, nad ikoną.
static func alert_rect(owner: Rect2) -> Rect2:
	return Rect2(owner.end.x - ALERT_SIZE - 1, owner.position.y + 1, ALERT_SIZE, ALERT_SIZE)


static func alert_dot(ci: CanvasItem, owner: Rect2) -> void:
	ci.draw_rect(alert_rect(owner), Palette.ACCENT)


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
