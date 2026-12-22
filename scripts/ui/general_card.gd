class_name GeneralCard
extends RefCounted
## Medalion generała na planie ataku, Obronie, w bitwie i w raporcie (#597, ustalenia w issue): okrąg z portretem
## 22×22 (PortraitArt) i ciemna plakietka z samym imieniem na dolnym brzegu okręgu, bez ramki karty. Dotknięcie
## medalionu na planie ataku i Obronie otwiera dymek premii w ramce epoki: imię z funkcją i poziomem, specjalizacja,
## perk główny i perk dodatkowy, a na dole przycisk Zmień, który przełącza generała (brak → generałowie po kolei).
## Bez generała okrąg jest szary z sylwetką, a na plakietce „Brak”. Gracz bez żadnego generała dostaje w dymku tylko
## „Najpierw zwerbuj generała w Dworze”, bez przycisku. Tu są układ, teksty i rysowanie; stan dymka i dotyk
## trzymają panele (AttackPanel, DefensePanel).

const CIRCLE := PortraitArt.SIZE
## Plakietka z imieniem: szersza od okręgu (mieści najdłuższe imię, Dobromir z epoki V, #114), nachodzi PLATE_RISE px
## na jego dolny brzeg.
const PLATE_W := 42
const PLATE_H := 9
const PLATE_RISE := 4
## Cały medalion: okrąg i plakietka.
const MEDAL := Vector2(PLATE_W, CIRCLE + PLATE_H - PLATE_RISE)
const NONE_NAME := "Brak"
const NO_ROSTER := "Najpierw zwerbuj generała w Dworze"
const CHANGE_LABEL := "Zmień"
## Dymek: szerokość, odstęp pod kartą i margines treści od ramki.
const BUBBLE_W := 184
const BUBBLE_GAP := 2
const BUBBLE_PAD := 3
const BUTTON_GAP := 2


## Medalion w miejscu `slot` (np. AttackPanel.portrait_rect): na górze, wyśrodkowany.
static func medal_rect(slot: Rect2) -> Rect2:
	return Rect2(Vector2(slot.position.x + floorf((slot.size.x - MEDAL.x) / 2.0), slot.position.y), MEDAL)


## Lewy górny róg okręgu w medalionie `medal`.
static func circle_pos(medal: Rect2) -> Vector2:
	return Vector2(medal.position.x + floorf((MEDAL.x - CIRCLE) / 2.0), medal.position.y)


## Plakietka z imieniem na dolnym brzegu okręgu.
static func plate_rect(medal: Rect2) -> Rect2:
	return Rect2(Vector2(medal.position.x, medal.position.y + CIRCLE - PLATE_RISE), Vector2(PLATE_W, PLATE_H))


## Imię na plakietce: samo imię generała `kind`, którego gracz ma, albo „Brak”.
static func short_name(g: Generals, kind: int) -> String:
	if g == null or kind < 0 or not g.has_general(kind):
		return Lang.t(NONE_NAME)
	return Generals.GIVEN_NAMES[kind]



## Linie dymka dla generała `kind`; `none_text` to napis bez generała („Atak bez generała”).
static func lines(g: Generals, kind: int, none_text: String) -> Array[String]:
	if g == null or g.roster.is_empty():
		return [Lang.t(NO_ROSTER)]
	var gen := g.get_general(kind) if kind >= 0 else null
	if gen == null:
		return [none_text]
	var out: Array[String] = [Generals.label(gen), Lang.t("Specjalizacja: %s") % Generals.spec_label(kind).to_lower(),
			Lang.t(Generals.MAIN_PERKS[kind])]
	if gen.perk != Generals.Perk.NONE:
		var text := "%s: %s" % [Lang.t(Generals.PERK_NAMES[gen.perk]), Lang.t(Generals.PERK_DESC[gen.perk])]
		if PixelFont.text_width(text) <= line_w():
			out.append(text)
		else:  # za długi na jedną linię (#1184): nazwa, a pod nią opis
			out.append("%s:" % Lang.t(Generals.PERK_NAMES[gen.perk]))
			out.append(Lang.t(Generals.PERK_DESC[gen.perk]))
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


## Medalion generała `kind` gracza (albo szary „Brak”, gdy go nie ma) w miejscu `slot`.
static func draw_portrait(ci: CanvasItem, slot: Rect2, g: Generals, kind: int) -> void:
	var owned := g != null and kind >= 0 and g.has_general(kind)
	draw_medal(ci, medal_rect(slot), kind if owned else -1)


## Medalion `medal`: okrąg z portretem generała `kind` i plakietka z imieniem; -1: szary okrąg i „Brak”.
static func draw_medal(ci: CanvasItem, medal: Rect2, kind: int) -> void:
	var owned := kind >= 0 and kind < Generals.count()
	ci.draw_texture(PortraitArt.general_texture(kind) if owned else PortraitArt.locked_texture(), circle_pos(medal))
	var plate := plate_rect(medal)
	ci.draw_rect(plate, Palette.GENERAL_RING if owned else Palette.LOCKED[0])
	ci.draw_rect(plate.grow(-1), Palette.SHADOW)
	PixelFont.draw_centered(ci, plate, Generals.GIVEN_NAMES[kind] if owned else Lang.t(NONE_NAME),
			Palette.INK if owned else Palette.WOOD[3])


## Dymek premii: ramka epoki, linie i (gdy `change`) przycisk Zmień.
static func draw_bubble(ci: CanvasItem, bubble: Rect2, text: Array[String], change: bool, pressed: bool) -> void:
	PixelUi.panel(ci, bubble, PixelUi.theme_age)
	for i in text.size():
		PixelFont.draw_text(ci, line_pos(bubble, i), ResearchPanel.fit_text(text[i], line_w()),
				Palette.INK if i == 0 else Palette.THATCH[2])
	if change:
		Hud.paint_button(ci, change_rect(bubble), Lang.t(CHANGE_LABEL), pressed, false)
