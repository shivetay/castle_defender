class_name RulerPanel
extends Node2D
## Władca (#32, #308, #658) po dotknięciu portretu w HUD-zie: okienko w ramce epoki jak InfoPopup (#673),
## na wstędze imię władcy, pod nią portret (2×) na tarczy herbowej, gracz i zamek, perk wrodzony (tylko gdy władca go ma),
## a pod listwą perk z badań, który teraz działa: jego nazwa i opis premii (bez perka nic). Perka nie wybiera
## się tu: odblokowuje go badanie (RulerPerks), a linie i zamianę widać w Badaniach. Dotyk obsługują Poczta
## (#411) ze zwojem w lewym górnym rogu okienka (z kropką alertu, gdy są nowe wiadomości), pod nią odznaka ligi
## w trwającym sezonie (#640, ADR 0111), która otwiera Tablicę na zakładce Sezon, i Zamknij z X w prawym górnym rogu
## okienka. Pod graczem i zamkiem linia z ligą i Elo. Na prawo od Poczty kufer Skarbca (#832) z kropką alertu, gdy
## w kolekcji jest nagroda z sezonu, którego gracz jeszcze w Skarbcu nie oglądał.
## Władcy sezonowi (#871): na dole przycisk „Wybierz władcę” (serwer nie ma jeszcze wyboru na sezon, a gracz ma
## odblokowanych władców) albo tytuł draftu („Draft władców”, „Draft generałów”, #826), gdy gracz jest w trwającym
## drafcie top 4.
## Wygląd (#60, ADR 0158): pod tarczą ozdoba z pokazu (PortraitOrnaments), a dotknięcie dużego portretu otwiera
## ekran „Wygląd władcy” (RulerLookPanel).
## Tytuł gracza (#1292, ADR 0208): złota linia pod tarczą, nad graczem i zamkiem, tylko gdy gracz wybrał tytuł.

signal closed
signal mail_pressed
## Dotknięto odznaki ligi (#640): Tablica na zakładce Sezon.
signal season_pressed
## Dotknięto przycisku władców sezonowych (#871).
signal action_pressed
## Dotknięto kufra Skarbca (#832).
signal treasury_pressed
## Dotknięto dużego portretu (#60): ekran „Wygląd władcy”.
signal look_pressed

enum Target { NONE = -1, CLOSE = 100, MAIL = 101, SEASON = 102, ACTION = 103, TREASURY = 104, LOOK = 105 }

const CHOOSE_ACTION := "Wybierz władcę"
const ACTION_SIZE := Vector2(76, 14)

## Przyciski-ikony w górnych rogach okienka (#673): cel dotyku 14×14 px, ICON_INSET px od wewnętrznej
## krawędzi ramki.
const ICON_BUTTON := Vector2(14, 14)
const ICON_INSET := 2
## Okienko jak InfoPopup (#673): ta sama szerokość i margines treści od ramki.
const WIDTH := InfoPopup.WIDTH
const PAD := InfoPopup.PAD
const TEXT_W := WIDTH - 2 * PAD
## Portret władcy w skali 2× na tarczy herbowej (PixelUi.crest): PORTRAIT_INSET px od jej górnej krawędzi
## i boków, a pod portretem ostro zakończony dół tarczy.
const PORTRAIT_SCALE := 2
const PORTRAIT_INSET := 4
const CREST_SIZE := Vector2(PortraitArt.SIZE * PORTRAIT_SCALE + 2 * PORTRAIT_INSET, 64)
## Odstęp tekstu od ramki portretu i odstępy wokół listwy nad perkiem z badań.
const GAP := 4
## Z ozdobą pod tarczą (#60) linie zaczynają się o tyle px niżej: ozdoba wychodzi LARGE_DROP px pod tarczę.
const ORNAMENT_SPACE := PortraitOrnaments.LARGE_DROP - GAP
const RULE_GAP := 3
const LINE_H := PixelFont.LINE

var ruler_id := Rulers.DEFAULT
var ruler_name := ""
var player_line := ""
## Perk wrodzony władcy (Rulers.innate_perk); pusty, gdy władca go nie ma.
var innate_text := ""
var research: Research
var age := 0
## Nowe wiadomości w poczcie (czerwona kropka na zwoju).
var mail_news := false
## Nowa nagroda w Skarbcu (#832, czerwona kropka na kufrze).
var treasury_news := false
## Liga w trwającym sezonie (#640, 0 Drewniana..5 Cesarska) i linia z ligą i Elo; -1: bez odznaki i linii.
var league := -1
var league_line := ""
## Napis przycisku władców sezonowych (#871); pusty: bez przycisku.
var action_label := ""
## Zestaw portretu na pokazie (#60, ADR 0157, PortraitSets); -1: bez zestawu.
var portrait_set := -1
## Ozdoba pod portretem na pokazie (#60, ADR 0158, PortraitOrnaments); -1: bez ozdoby.
var portrait_ornament := -1
## Wygląd władcy na pokazie (#1352, PortraitArt.variants); 0: pierwszy.
var portrait_variant := 0
## Tytuł gracza na pokazie (#1292, PlayerTitles); -1: bez tytułu.
var player_title := PlayerTitles.NONE
var _pressed: int = Target.NONE


func open(id: String, line: String, castle_research: Research, castle_age: int, league_now: int = -1,
		league_text: String = "") -> void:
	league = league_now
	league_line = league_text if league_now >= 0 else ""
	ruler_id = id
	ruler_name = Rulers.ruler_name(id)
	player_line = line
	innate_text = Rulers.innate_perk(id)
	research = castle_research
	age = castle_age
	visible = true
	_pressed = Target.NONE
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Poczta (#411, #658): zwój w lewym górnym rogu okienka `box`.
static func mail_rect(box: Rect2) -> Rect2:
	var inner := box.grow(-PixelUi.PANEL_BORDER - ICON_INSET)
	return Rect2(inner.position, ICON_BUTTON)


## Skarbiec (#832): kufer na prawo od Poczty.
static func treasury_rect(box: Rect2) -> Rect2:
	var mail := mail_rect(box)
	return Rect2(mail.position + Vector2(ICON_BUTTON.x + ICON_INSET, 0), ICON_BUTTON)


## Odznaka ligi (#640): pod zwojem poczty, przy lewej krawędzi okienka `box`.
static func season_rect(box: Rect2) -> Rect2:
	var mail := mail_rect(box)
	return Rect2(mail.position + Vector2(0, ICON_BUTTON.y + ICON_INSET), ICON_BUTTON)


## Zamknij (#658): X w prawym górnym rogu okienka `box`.
static func close_rect(box: Rect2) -> Rect2:
	var inner := box.grow(-PixelUi.PANEL_BORDER - ICON_INSET)
	return Rect2(Vector2(inner.end.x - ICON_BUTTON.x, inner.position.y), ICON_BUTTON)


## Okienko z `head` liniami pod portretem i `perk` liniami perka z badań (0, gdy perka nie ma), wyśrodkowane
## nad dolnym paskiem HUD-u.
## Z `action` na dole jest jeszcze przycisk władców sezonowych, a z `ornament` miejsce na ozdobę pod tarczą.
static func box_rect(view: Vector2, head: int, perk: int, action: bool = false, ornament: bool = false) -> Rect2:
	var h := PAD + int(CREST_SIZE.y) + GAP + head * LINE_H + PAD + (ORNAMENT_SPACE if ornament else 0)
	if perk > 0:
		h += 2 * RULE_GAP + 2 + perk * LINE_H
	if action:
		h += int(ACTION_SIZE.y) + GAP
	var area := Hud.backdrop_rect(view)
	return Rect2(floorf((view.x - WIDTH) / 2.0), floorf(area.position.y + (area.size.y - h) / 2.0), WIDTH, h)


## Przycisk władców sezonowych (#871) na środku dołu okienka `box`.
static func action_rect(box: Rect2) -> Rect2:
	return Rect2(Vector2(floorf(box.get_center().x - ACTION_SIZE.x / 2.0), box.end.y - PAD - ACTION_SIZE.y),
			ACTION_SIZE)


## Tarcza herbowa u góry okienka `box`, pod wstęgą z imieniem.
static func crest_rect(box: Rect2) -> Rect2:
	return Rect2(floorf(box.get_center().x - CREST_SIZE.x / 2.0), box.position.y + PAD, CREST_SIZE.x, CREST_SIZE.y)


## Portret 2× w górnej, prostej części tarczy.
static func portrait_rect(box: Rect2) -> Rect2:
	return portrait_in(crest_rect(box))


## Portret 2× na tarczy `crest` (też w podglądzie ekranu „Wygląd władcy”).
static func portrait_in(crest: Rect2) -> Rect2:
	var side := float(PortraitArt.SIZE * PORTRAIT_SCALE)
	return Rect2(crest.position + Vector2(PORTRAIT_INSET, PORTRAIT_INSET), Vector2(side, side))


## Pierwsza linia tekstu pod portretem (z `ornament` pod ozdobą).
static func text_top(box: Rect2, ornament: bool = false) -> float:
	return crest_rect(box).end.y + GAP + (ORNAMENT_SPACE if ornament else 0)


## Wysokość listwy nad perkiem z badań (pod `head` liniami).
static func rule_y(box: Rect2, head: int, ornament: bool = false) -> float:
	return text_top(box, ornament) + head * LINE_H + RULE_GAP


## Pierwsza linia perka z badań.
static func perk_top(box: Rect2, head: int, ornament: bool = false) -> float:
	return rule_y(box, head, ornament) + 2 + RULE_GAP


## Nazwa perka z technologii, który działa w zamku z epoki `castle_age`; pusta, gdy perka jeszcze nie ma.
static func tech_name(r: Research, castle_age: int) -> String:
	var p := RulerPerks.from_research(r, castle_age)
	return Lang.t(RulerPerks.NAMES[p]) if RulerPerks.is_known(p) else ""


## Opis premii perka z technologii; pusty, gdy perka jeszcze nie ma.
static func effect_line(r: Research, castle_age: int) -> String:
	var p := RulerPerks.from_research(r, castle_age)
	return Lang.t(RulerPerks.DESC[p]) if RulerPerks.is_known(p) else ""


## Linie pod portretem: [tekst, kolor]. Tytuł gracza (#1292, gdy wybrany), gracz i zamek, liga z Elo w trwającym
## sezonie (#640) i perk wrodzony (gdy władca go ma).
static func head_lines(line: String, innate: String, league_text: String = "", title: String = "") -> Array[Array]:
	var out: Array[Array] = []
	if not title.is_empty():
		out.append([title, Palette.GOLD[1]])
	out.append([line, Palette.THATCH[2]])
	if not league_text.is_empty():
		out.append([league_text, Palette.INK])
	if not innate.is_empty():
		out.append([innate, Palette.INK])
	return out


## Linie pod listwą: nazwa i opis premii perka z badań; puste, gdy perka jeszcze nie ma.
static func perk_lines(r: Research, castle_age: int) -> Array[Array]:
	var out: Array[Array] = []
	var tech := tech_name(r, castle_age)
	if not tech.is_empty():
		out.append([tech, Palette.THATCH[2]])
		out.append([effect_line(r, castle_age), Palette.WOOD[3]])
	return out


## Wszystkie linie okienka po kolei: head_lines, a pod nimi perk_lines.
static func info_lines(line: String, innate: String, r: Research, castle_age: int) -> Array[Array]:
	var out := head_lines(line, innate)
	out.append_array(perk_lines(r, castle_age))
	return out


## Okienko dla obecnych linii władcy na ekranie `view`.
func box_for(view: Vector2) -> Rect2:
	return box_rect(view, head_lines(player_line, innate_text, league_line, title_text()).size(),
			perk_lines(research, age).size(),
			not action_label.is_empty(), has_ornament())


## Nazwa tytułu gracza do linii pod tarczą; pusta bez tytułu albo dla nieznanego id.
func title_text() -> String:
	return PlayerTitles.title_name(player_title)


## Czy pod tarczą jest ozdoba, którą klient umie narysować.
func has_ornament() -> bool:
	return PortraitOrnaments.valid(portrait_ornament)


func target_at(p: Vector2, view: Vector2) -> int:
	var box := box_for(view)
	if close_rect(box).has_point(p):
		return Target.CLOSE
	if mail_rect(box).has_point(p):
		return Target.MAIL
	if treasury_rect(box).has_point(p):
		return Target.TREASURY
	if league >= 0 and season_rect(box).has_point(p):
		return Target.SEASON
	if not action_label.is_empty() and action_rect(box).has_point(p):
		return Target.ACTION
	if crest_rect(box).has_point(p):
		return Target.LOOK
	return Target.NONE


func activate(t: int) -> void:
	if t == Target.CLOSE:
		close()
	elif t == Target.MAIL:
		visible = false
		mail_pressed.emit()
	elif t == Target.SEASON:
		visible = false
		season_pressed.emit()
	elif t == Target.ACTION:
		visible = false
		action_pressed.emit()
	elif t == Target.TREASURY:
		visible = false
		treasury_pressed.emit()
	elif t == Target.LOOK:
		visible = false
		look_pressed.emit()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, get_viewport_rect().size)
	if touch.pressed:
		_pressed = t
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	queue_redraw()
	if was != Target.NONE and t == was:
		SoundFx.click()
		activate(was)


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	if research == null:
		return
	var view := get_viewport_rect().size
	var head := head_lines(player_line, innate_text, league_line, title_text())
	var perk := perk_lines(research, age)
	var box := box_for(view)
	PixelUi.popup(self, view, box, ruler_name)
	var orn := has_ornament()
	RulerLook.draw_ruler_crest(self, crest_rect(box), ruler_id, portrait_set, portrait_ornament, portrait_variant,
			PixelUi.theme_age)
	_draw_lines(box, head, text_top(box, orn))
	if not perk.is_empty():
		var inner := box.grow(-PAD)
		PixelUi.divider_line(self, inner.position.x, inner.end.x, rule_y(box, head.size(), orn))
		_draw_lines(box, perk, perk_top(box, head.size(), orn))
	var mail := mail_rect(box)
	Hud.paint_button(self, mail, "", _pressed == Target.MAIL, false)
	PixelIcons.draw_scroll(self, PixelUi.icon_pos(mail, PixelIcons.SIZE))
	if mail_news:
		PixelUi.alert_dot(self, mail)
	var treasury := treasury_rect(box)
	Hud.paint_button(self, treasury, "", _pressed == Target.TREASURY, false)
	PixelIcons.draw_treasury(self, treasury)
	if treasury_news:
		PixelUi.alert_dot(self, treasury)
	if league >= 0:
		var season_r := season_rect(box)
		Hud.paint_button(self, season_r, "", _pressed == Target.SEASON, false)
		PixelIcons.draw_league_badge(self, (season_r.get_center() - Vector2(PixelIcons.LEAGUE_BADGE_SIZE) / 2).floor(),
				league)
	if not action_label.is_empty():
		Hud.paint_button(self, action_rect(box), action_label, _pressed == Target.ACTION, false)
	var close_r := close_rect(box)
	Hud.paint_button(self, close_r, "", _pressed == Target.CLOSE, false)
	_draw_cross(close_r)


func _draw_lines(box: Rect2, lines: Array[Array], top: float) -> void:
	var y := top
	for entry: Array in lines:
		var col: Color = entry[1]
		PixelFont.draw_centered(self, Rect2(box.position.x, y, box.size.x, LINE_H), PixelFont._fit(str(entry[0]), TEXT_W),
				col)
		y += LINE_H


## Pikselowy X 7×7 na środku przycisku Zamknij.
func _draw_cross(r: Rect2) -> void:
	PixelUi.close_cross(self, r)
