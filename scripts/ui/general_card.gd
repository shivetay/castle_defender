class_name GeneralCard
extends RefCounted
## Okrąg generała na kartach planu ataku i Obrony (#597, ustalenia w issue): portret 22×22 (PortraitArt), a pod nim
## samo imię. Dotknięcie okręgu otwiera dymek premii w ramce epoki: imię z funkcją i poziomem, specjalizacja,
## perk główny i perk dodatkowy, a na dole przycisk Zmień, który przełącza generała (brak → generałowie po kolei).
## Bez generała okrąg jest szary z sylwetką i napisem „Brak”. Gracz bez żadnego generała dostaje w dymku tylko
## „Najpierw zwerbuj generała w Dworze”, bez przycisku. Tu są układ, teksty i rysowanie; stan dymka i dotyk
## trzymają panele (AttackPanel, DefensePanel).

const CIRCLE := PortraitArt.SIZE
## Odstęp imienia od okręgu.
const NAME_GAP := 1
const NONE_NAME := "Brak"
const NO_ROSTER := "Najpierw zwerbuj generała w Dworze"
const CHANGE_LABEL := "Zmień"
## Dymek: szerokość, odstęp pod kartą i margines treści od ramki.
const BUBBLE_W := 184
const BUBBLE_GAP := 2
const BUBBLE_PAD := 3
const BUTTON_GAP := 2


## Lewy górny róg okręgu w miejscu `slot` (np. AttackPanel.portrait_rect): na górze, wyśrodkowany.
static func circle_pos(slot: Rect2) -> Vector2:
	return Vector2(slot.position.x + floorf((slot.size.x - CIRCLE) / 2.0), slot.position.y)


## Imię pod okręgiem: samo imię generała `kind`, którego gracz ma, albo „Brak”.
static func short_name(g: Generals, kind: int) -> String:
	if g == null or kind < 0 or not g.has_general(kind):
		return NONE_NAME
	return Generals.GIVEN_NAMES[kind]


## Lewy górny róg imienia `name` pod okręgiem, wyśrodkowany w miejscu `slot`.
static func name_pos(slot: Rect2, name: String) -> Vector2:
	var x := slot.position.x + floorf((slot.size.x - PixelFont.text_width(name)) / 2.0)
	return Vector2(x, slot.position.y + CIRCLE + NAME_GAP)


## Linie dymka dla generała `kind`; `none_text` to napis bez generała („Atak bez generała”).
static func lines(g: Generals, kind: int, none_text: String) -> Array[String]:
	if g == null or g.roster.is_empty():
		return [NO_ROSTER]
	var gen := g.get_general(kind) if kind >= 0 else null
	if gen == null:
		return [none_text]
	var out: Array[String] = [Generals.label(gen), "Specjalizacja: %s" % Generals.spec_label(kind).to_lower(),
			Generals.MAIN_PERKS[kind]]
	if gen.perk != Generals.Perk.NONE:
		out.append("%s: %s" % [Generals.PERK_NAMES[gen.perk], Generals.PERK_DESC[gen.perk]])
	return out


## Czy dymek ma przycisk Zmień (gracz ma choć jednego generała).
static func can_change(g: Generals) -> bool:
	return g != null and not g.roster.is_empty()


## Dymek pod kartą `card`: `count` linii i przycisk Zmień (`change`), w ramce epoki.
static func bubble_rect(card: Rect2, count: int, change: bool) -> Rect2:
	var h := 2 * PixelUi.PANEL_BORDER + 2 * BUBBLE_PAD + count * PixelFont.LINE
	if change:
		h += BUTTON_GAP + int(Hud.BUTTON_SIZE.y)
	return Rect2(card.position.x, card.end.y + BUBBLE_GAP, BUBBLE_W, h)


## Lewy górny róg linii `i` dymka.
static func line_pos(bubble: Rect2, i: int) -> Vector2:
	var inset := PixelUi.PANEL_BORDER + BUBBLE_PAD
	return bubble.position + Vector2(inset, inset + i * PixelFont.LINE)


## Najszerszy napis linii dymka.
static func line_w() -> int:
	return BUBBLE_W - 2 * (PixelUi.PANEL_BORDER + BUBBLE_PAD)


## Przycisk Zmień w prawym dolnym rogu dymka.
static func change_rect(bubble: Rect2) -> Rect2:
	var inset := PixelUi.PANEL_BORDER + BUBBLE_PAD
	return Rect2(bubble.end - Vector2(inset, inset) - Hud.BUTTON_SIZE, Hud.BUTTON_SIZE)


## Okrąg generała `kind` (albo szary, gdy go nie ma) i imię pod nim, w miejscu `slot`.
static func draw_portrait(ci: CanvasItem, slot: Rect2, g: Generals, kind: int) -> void:
	var owned := g != null and kind >= 0 and g.has_general(kind)
	var tex := PortraitArt.general_texture(kind) if owned else PortraitArt.locked_texture()
	ci.draw_texture(tex, circle_pos(slot))
	var name := short_name(g, kind)
	PixelFont.draw_text(ci, name_pos(slot, name), name, Palette.INK if owned else Palette.WOOD[3])


## Dymek premii: ramka epoki, linie i (gdy `change`) przycisk Zmień.
static func draw_bubble(ci: CanvasItem, bubble: Rect2, text: Array[String], change: bool, pressed: bool) -> void:
	PixelUi.panel(ci, bubble, PixelUi.theme_age)
	for i in text.size():
		PixelFont.draw_text(ci, line_pos(bubble, i), ResearchPanel.fit_text(text[i], line_w()),
				Palette.INK if i == 0 else Palette.THATCH[2])
	if change:
		Hud.paint_button(ci, change_rect(bubble), CHANGE_LABEL, pressed, false)
