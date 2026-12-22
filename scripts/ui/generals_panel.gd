class_name GeneralsPanel
extends Node2D
## Generałowie (#31) z karty Dworu, na przyciemnionym zamku. Zakładki osiągniętych epok I, II, III… (#598,
## ADR 0052), otwiera się zakładka epoki zamku (albo najwyższej niższej, która ma już generałów); kropka na zakładce znaczy, że służy w niej twój generał.
## Gdy gracz ma unikalnych generałów (nagroda top 4, #826), za zakładkami epok jest zakładka TOP z nimi (do 4 wierszy).
## W zakładce po wierszu na generała epoki (do 3 zwykłych i 1 ze sklepu na końcu, Generals.kinds_in_age)
## z portretem, imieniem (#595), poziomem, doświadczeniem i perkami. Niezwerbowany ma przygaszony portret
## i specjalizację zamiast poziomu. Przycisk wiersza werbuje generała za złoto, szkoli go na kolejny
## poziom (Wyszkol: zużywa PD i złoto z zamku) albo otwiera wybór perka dodatkowego na poziomie 3 i 5: pierwszy za darmo,
## potem „Zmień perk” za Generals.PERK_CHANGE_GOLD, gdy epoka zamku daje jego tematowi więcej niż jeden (#1184);
## płatną zmianę potwierdza ten sam ekran co zwolnienie, z nazwą traconego perka. Gdy generał może i awansować, i zmienić
## perk (#1264), przycisk wiersza dzieli się na „Perk” i „Wyszkol”. Na poziomie 5 wybór perka ma dwie zakładki miejsc.
## Przy pełnym składzie niezwerbowany ma przygaszone „Limit 3/3” (dotknięcie mówi czemu). Generała ze sklepu
## (oznaczenie „ze sklepu”) przed kupnem przycisk „Targ” prowadzi do sklepu (#599). Pod przyciskiem
## służącego generała jest drugi: „Zwolnij” (zwykły znika na dobre) albo „Zdejmij” (kupiony idzie do rezerwy),
## oba z ekranem potwierdzenia (#788, ADR 0093). Generał w rezerwie ma „Przywróć 50 Zł”. Logikę
## i komunikaty liczy main.gd (Generals), panel tylko rysuje i oddaje dotyk.

signal closed
signal recruit_requested(kind: int)
signal promote_requested(kind: int)
signal perk_requested(kind: int, perk: int, slot: int)
signal shop_requested
signal dismiss_requested(kind: int)
signal restore_requested(kind: int)

enum Screen { LIST, PERKS, CONFIRM }
## Przycisk wiersza (+ rodzaj), Zwolnij/Zdejmij (+ rodzaj), wybór perka, Zamknij/Wróć, potwierdzenie zwolnienia albo
## zmiany perka, zakładka epoki (+ epoka), miejsce perka (+ miejsce) i lewa połowa podzielonego przycisku (+ rodzaj). Rodzajów jest więcej niż 20 (#114), więc każdy zakres ma 50 numerów.
enum Target { NONE = -1, ROW = 0, DISMISS = 50, PERK = 100, CLOSE = 200, CONFIRM = 250, TAB = 300, SLOT = 350, CHANGE = 400 }

const TITLE := "Generałowie"
const PERK_TITLE := "Perk dodatkowy: %s"
const PERK_CHANGE_TITLE := "Zmiana perka za %d Zł: %s"
const PERK_CHANGE_LABEL := "Zmień perk"
## Podzielony przycisk wiersza: lewa połowa zmienia perk, prawa szkoli.
const PERK_HALF_LABEL := "Perk"
const PERK_HALF_W := 30
const HALF_GAP := 2
## Zakładki miejsc na perk na poziomie PERK2_LEVEL, w miejscu zakładek epok.
const SLOT_LABEL := "Perk %d"
const SLOT_W := 48
## Potwierdzenie płatnej zmiany perka: pytanie z ceną, tracony i nowy perk.
const PERK_CONFIRM_LINES: Array[String] = ["Zmienić perk za %d Zł?", "Stracisz: %s", "Dostaniesz: %s"]
## Zakładki epok pod tytułem, wyśrodkowane.
const TAB_Y := 34
const TAB_W := 18
const TAB_H := 12
const TAB_GAP := 2
## Wiersze: 4 mieszczą się nad Zamknij (3 zwykłych i 1 ze sklepu), każdy z 3 liniami tekstu i dwoma przyciskami.
const ROW_Y := 48
const ROW_H := 25
const LEFT := 16
## Odstęp tekstu od portretu.
const PORTRAIT_GAP := 4
## Dwa przyciski jeden pod drugim w wierszu (12 px to najmniejszy cel dotyku).
const BUTTON_SIZE := Vector2(76, 12)
const PERK_SIZE := Vector2(240, 14)
const GAP := 4
const CLOSE_LABEL := "Zamknij"
const BACK_LABEL := "Wróć"
## Ekran potwierdzenia zwolnienia: portret pod tytułem, pod nim pytanie i skutki.
const CONFIRM_PORTRAIT_Y := 34
const CONFIRM_Y := 60
const DONE_LABEL := "Najwyższy poz."
const TRAIN_LABEL := "Wyszkol"
const SHOP_LABEL := "Targ"
const SHOP_TAG := "(ze sklepu)"
const UNIQUE_TAG := "(top 4)"
## Zakładka unikalnych generałów (#826): numer za epokami, napis na zakładce.
const UNIQUE_TAB := 9
const UNIQUE_TAB_LABEL := "TOP"
const FULL_LABEL := "Limit %d/%d"
const DISMISS_LABEL := "Zwolnij"
const RESERVE_LABEL := "Zdejmij"
const RESTORE_LABEL := "Przywróć %d Zł"
const RESERVE_STATUS := "W rezerwie · Poz. %d · PD %d"
const CONFIRM_TITLE := "Zwolnić: %s?"
const RESERVE_TITLE := "Zdjąć: %s?"
## Skutki zwolnienia na ekranie potwierdzenia: zwykły generał oraz kupiony w sklepie albo unikalny.
const DISMISS_LINES: Array[String] = ["Złoto i PD przepadną.", "Ponowna rekrutacja od poz. 1 za %d Zł."]
const RESERVE_LINES: Array[String] = ["Trafi do rezerwy z poziomem, PD i perkiem.", "Powrót na miejsce: %d Zł."]
const EMPTY_TAB := "Generałowie tej epoki wkrótce"
## Licznik złota z łupów PvP w wierszu i w komunikacie Wyszkol (#1158): zebrane (najwyżej wymóg) / wymóg.
const PVP_GOLD_STATUS := "łup PvP %d/%d"
## Następny poziom czeka na epokę zamku (Generals.LEVEL_AGE).
const LEVEL_AGE_STATUS := "poz. %d od epoki %s"
const PVP_GOLD_MISSING := "Brakuje złota z łupów PvP: %d/%d Zł"

var generals: Generals
var age := 0
## Wybrana zakładka (epoka 0..age albo UNIQUE_TAB).
var tab := 0
var screen := Screen.LIST
## Generał, któremu gracz wybiera perk (ekran PERKS) albo którego zwalnia lub któremu zmienia perk (ekran CONFIRM).
var perk_kind := -1
## Nowy perk do potwierdzenia na ekranie CONFIRM (#1184); -1: ekran pyta o zwolnienie.
var perk_pick := -1
## Miejsce na perk (0 albo 1), które gracz wybiera.
var perk_slot := 0
var _pressed: int = Target.NONE


func open(g: Generals, castle_age: int) -> void:
	generals = g
	age = castle_age
	tab = start_tab(castle_age)
	screen = Screen.LIST
	perk_kind = -1
	perk_pick = -1
	visible = true
	_pressed = Target.NONE
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Prostokąt przycisku wiersza `i` (z prawej, z marginesem od krawędzi).
static func row_button(view: Vector2, i: int) -> Rect2:
	return Rect2(Vector2(view.x - LEFT - BUTTON_SIZE.x, ROW_Y + i * ROW_H), BUTTON_SIZE)


## Czy przycisk wiersza generała `kind` dzieli się na „Perk” i „Wyszkol”: ma następny poziom i perk do zmiany.
static func splits(g: Generals, kind: int, castle_age: int) -> bool:
	var gen := g.get_general(kind)
	return gen != null and gen.empty_slot() < 0 and Generals.next_level_open(gen.level, castle_age) \
			and g.can_change_perk(kind, castle_age)


## Lewa połowa podzielonego przycisku wiersza `i`: zmiana perka.
static func change_button(view: Vector2, i: int) -> Rect2:
	return Rect2(row_button(view, i).position, Vector2(PERK_HALF_W, BUTTON_SIZE.y))


## Prawa połowa podzielonego przycisku wiersza `i`: Wyszkol.
static func train_button(view: Vector2, i: int) -> Rect2:
	return row_button(view, i).grow_side(SIDE_LEFT, -(PERK_HALF_W + HALF_GAP))


## Zwolnij/Zdejmij tuż pod przyciskiem wiersza `i` (tylko przy służącym generale); z kolejnym wierszem dzieli
## je 1 px, a pomyłkę między przyciskami jednego generała łapie ekran potwierdzenia.
static func dismiss_button(view: Vector2, i: int) -> Rect2:
	return Rect2(row_button(view, i).position + Vector2(0, BUTTON_SIZE.y), BUTTON_SIZE)


## Przycisk potwierdzenia zwolnienia (lewy) i Wróć (prawy), wyśrodkowane pod opisem.
static func confirm_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(floorf(view.x / 2.0) - GAP / 2.0 - BUTTON_SIZE.x, CONFIRM_Y + 3 * PixelFont.LINE + GAP),
			BUTTON_SIZE)


static func confirm_back_rect(view: Vector2) -> Rect2:
	return Rect2(confirm_rect(view).position + Vector2(BUTTON_SIZE.x + GAP, 0), BUTTON_SIZE)


## Napis drugiego przycisku: Zwolnij (zwykły) albo Zdejmij (ze sklepu albo unikalny, do rezerwy).
static func dismiss_label(kind: int) -> String:
	return Lang.t(RESERVE_LABEL) if Generals.is_kept(kind) else Lang.t(DISMISS_LABEL)


## Tytuł i dwie linie skutków na ekranie potwierdzenia zwolnienia generała `kind`.
static func confirm_texts(kind: int) -> Array[String]:
	var shop := Generals.is_kept(kind)
	var lines := RESERVE_LINES if shop else DISMISS_LINES
	var cost := Generals.RESTORE_GOLD if shop else Generals.RECRUIT_GOLD
	return [(Lang.t(RESERVE_TITLE) if shop else Lang.t(CONFIRM_TITLE)) % Generals.full_name(kind), Lang.t(lines[0]), Lang.t(lines[1]) % cost]


## Pytanie o płatną zmianę perka generała `gen` na miejscu `slot` na `perk`: cena, tracony i nowy perk (#1184).
static func perk_confirm_texts(gen: Generals.General, perk: int, slot: int = 0) -> Array[String]:
	return [Lang.t(PERK_CONFIRM_LINES[0]) % Generals.PERK_CHANGE_GOLD, Lang.t(PERK_CONFIRM_LINES[1]) % perk_text(gen.perk_at(slot)),
			Lang.t(PERK_CONFIRM_LINES[2]) % perk_text(perk)]


## Nazwa perka dodatkowego z opisem.
static func perk_text(perk: int) -> String:
	return "%s: %s" % [Lang.t(Generals.PERK_NAMES[perk]), Lang.t(Generals.PERK_DESC[perk])]


## Zakładka na start: epoka zamku, a gdy jej generałów jeszcze nie ma, najwyższa niższa z generałami.
static func start_tab(castle_age: int) -> int:
	for a in range(maxi(castle_age, 0), -1, -1):
		if not Generals.kinds_in_age(a).is_empty():
			return a
	return 0


## Zamknij w prawym dolnym rogu treści, jak na innych ekranach.
static func close_rect(view: Vector2) -> Rect2:
	return Hud.right_corner_rect(view, view.x - Hud.CORNER_INSET)


## Zakładki po kolei: epoki I … `castle_age`, a za nimi UNIQUE_TAB, gdy gracz ma unikalnych generałów.
static func tab_ids(g: Generals, castle_age: int) -> Array[int]:
	var out: Array[int] = []
	for a in maxi(castle_age, 0) + 1:
		out.append(a)
	if g != null and not g.unique_owned().is_empty():
		out.append(UNIQUE_TAB)
	return out


## Prostokąty zakładek `ids` (tab_ids), wyśrodkowane pod tytułem.
static func tab_rects(view: Vector2, ids: Array[int]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var n := ids.size()
	var x0 := floorf((view.x - (n * TAB_W + (n - 1) * TAB_GAP)) / 2.0)
	for i in n:
		out.append(Rect2(x0 + i * (TAB_W + TAB_GAP), TAB_Y, TAB_W, TAB_H))
	return out


## Napis zakładki `id`: epoka albo TOP.
static func tab_label(id: int) -> String:
	return UNIQUE_TAB_LABEL if id == UNIQUE_TAB else BotRoster.age_name(id)


## Generałowie w zakładce `id`: epoki (Generals.kinds_in_age) albo unikalni, których gracz ma.
static func tab_kinds(g: Generals, id: int) -> Array[int]:
	return g.unique_owned() if id == UNIQUE_TAB else Generals.kinds_in_age(id)


## Czy w zakładce `id` służy choć jeden generał gracza (kropka na zakładce).
static func tab_has_general(g: Generals, id: int) -> bool:
	for k in tab_kinds(g, id):
		if g.has_general(k):
			return true
	return false


static func perk_rect(view: Vector2, i: int) -> Rect2:
	return Rect2(Vector2(floorf((view.x - PERK_SIZE.x) / 2.0), ROW_Y + i * (PERK_SIZE.y + GAP)), PERK_SIZE)


static func back_rect(view: Vector2, perk_count: int) -> Rect2:
	return Rect2(Vector2(floorf((view.x - BUTTON_SIZE.x) / 2.0), ROW_Y + perk_count * (PERK_SIZE.y + GAP) + GAP),
			BUTTON_SIZE)


## Zakładki miejsc na perk generała `gen`, wyśrodkowane pod tytułem; przy jednym miejscu żadnej.
static func slot_rects(view: Vector2, gen: Generals.General) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if gen.level < Generals.PERK2_LEVEL:
		return out
	var n := Generals.SLOT_LEVELS.size()
	var x0 := floorf((view.x - (n * SLOT_W + (n - 1) * TAB_GAP)) / 2.0)
	for i in n:
		out.append(Rect2(x0 + i * (SLOT_W + TAB_GAP), TAB_Y, SLOT_W, TAB_H))
	return out


## Portret w wierszu `i` po lewej stronie, wyrównany do góry.
static func portrait_rect(i: int) -> Rect2:
	return Rect2(Vector2(LEFT, ROW_Y + i * ROW_H), Vector2(PortraitArt.SIZE, PortraitArt.SIZE))


## Szerokość tekstu wiersza (od portretu do przycisku).
static func text_w(view: Vector2) -> int:
	return int(view.x - LEFT - text_left() - BUTTON_SIZE.x - GAP)


## Lewa krawędź tekstu wiersza (za portretem).
static func text_left() -> int:
	return LEFT + PortraitArt.SIZE + PORTRAIT_GAP


## Pierwsza linia wiersza: imię i funkcja, z dopiskiem przy generale ataku i przy generale ze sklepu.
static func row_title(g: Generals, kind: int) -> String:
	return Generals.full_name(kind) + (" " + Lang.t("(atak)") if g.attack_kind == kind else "") \
			+ (" " + Lang.t(SHOP_TAG) if Generals.is_shop(kind) else "") + (" " + Lang.t(UNIQUE_TAG) if Generals.is_unique(kind) else "")


## Napis przycisku wiersza generała `kind`: Werbuj, Targ, Limit, Wyszkol, Perk, Najwyższy poz. albo Przywróć
## (generał w rezerwie, #788), a gdy w epoce `castle_age` nie ma już poziomu, ale jest inny perk, Zmień perk (#1184).
static func row_label(g: Generals, kind: int, castle_age: int) -> String:
	if g.reserved(kind) != null:
		return Lang.t(FULL_LABEL) % [g.roster.size(), Generals.MAX] if g.roster.size() >= Generals.MAX \
				else Lang.t(RESTORE_LABEL) % Generals.RESTORE_GOLD
	var gen := g.get_general(kind)
	if gen != null and gen.empty_slot() < 0 and not Generals.next_level_open(gen.level, castle_age) \
			and g.can_change_perk(kind, castle_age):
		return Lang.t(PERK_CHANGE_LABEL)
	return button_label(gen, Generals.is_shop(kind), g.roster.size(), castle_age)


## Napis przycisku dla generała `gen` (null: niezwerbowany), `shop`: ze sklepu, `roster`: ilu służy,
## `castle_age`: epoka zamku.
static func button_label(gen: Generals.General, shop: bool, roster: int, castle_age: int) -> String:
	if gen == null:
		if shop:
			return Lang.t(SHOP_LABEL)
		if roster >= Generals.MAX:
			return Lang.t(FULL_LABEL) % [roster, Generals.MAX]
		return Lang.t("Werbuj %d Zł") % Generals.RECRUIT_GOLD
	if gen.empty_slot() >= 0:
		return Lang.t("Wybierz perk")
	if not Generals.next_level_open(gen.level, castle_age):
		return Lang.t(DONE_LABEL)
	return Lang.t(TRAIN_LABEL)


## Druga linia wiersza: poziom i doświadczenie (albo epoka, na którą czeka następny poziom) lub specjalizacja
## niezwerbowanego.
static func row_status(g: Generals, kind: int, castle_age: int) -> String:
	var gen := g.get_general(kind)
	var kept := g.reserved(kind)
	if kept != null:
		return Lang.t(RESERVE_STATUS) % [kept.level, kept.xp]
	if gen == null:
		return Lang.t("Specjalizacja: %s") % Generals.spec_label(kind).to_lower()
	if not Generals.next_level_open(gen.level, castle_age):
		var done := Lang.t("Poz. %d · PD %d") % [gen.level, gen.xp]
		if gen.level < Generals.MAX_LEVEL:
			done += " · " + Lang.t(LEVEL_AGE_STATUS) % [gen.level + 1, BotRoster.age_name(Generals.LEVEL_AGE[gen.level + 1])]
		return done
	var text := Lang.t("Poz. %d · PD %d/%d · %d Zł") % [gen.level, gen.xp, Generals.LEVEL_XP[gen.level + 1],
			Generals.LEVEL_GOLD[gen.level + 1]]
	var need := g.pvp_gold_need(kind)
	if need > 0:
		text += " · " + Lang.t(PVP_GOLD_STATUS) % [mini(g.pvp_gold, need), need]
	return text


## Komunikat po Wyszkol z wynikiem `result` (bez OK): brak złota z PvP podaje licznik (#1158), reszta z Generals.MESSAGES.
static func promote_message(g: Generals, kind: int, result: int) -> String:
	if result == Generals.Result.NO_PVP_GOLD:
		var need := g.pvp_gold_need(kind)
		return Lang.t(PVP_GOLD_MISSING) % [mini(g.pvp_gold, need), need]
	return Lang.t(Generals.MESSAGES[result])


## Przycisk wiersza przygaszony: najwyższy poziom albo pełny skład.
static func row_dimmed(g: Generals, kind: int, castle_age: int) -> bool:
	var label := row_label(g, kind, castle_age)
	return label == Lang.t(DONE_LABEL) or label.begins_with("Limit")


## Trzecia linia: perk główny i dodatkowe.
static func row_perks(g: Generals, kind: int) -> String:
	var gen := g.get_general(kind) if g.has_general(kind) else g.reserved(kind)
	var text := Lang.t(Generals.MAIN_PERKS[kind])
	if gen != null:
		for p in gen.perks():
			text = "%s; %s" % [text, Lang.t(Generals.PERK_NAMES[p])]
	return text


## Tytuł wyboru perka na miejsce `slot`: pierwszy wybór bez ceny, zmiana z ceną (#1184).
static func perk_title(g: Generals, kind: int, slot: int = 0) -> String:
	var gen := g.get_general(kind)
	if gen != null and gen.perk_at(slot) != Generals.Perk.NONE:
		return Lang.t(PERK_CHANGE_TITLE) % [Generals.PERK_CHANGE_GOLD, Generals.full_name(kind)]
	return Lang.t(PERK_TITLE) % Generals.full_name(kind)


func target_at(p: Vector2, view: Vector2) -> int:
	if screen == Screen.PERKS:
		var perks := Generals.perks_for(perk_kind, age)
		var gen := generals.get_general(perk_kind)
		var slots := slot_rects(view, gen)
		for i in slots.size():
			if slots[i].has_point(p):
				return Target.SLOT + i
		for i in perks.size():
			if perk_rect(view, i).has_point(p):
				# wybrany perk (z obu miejsc) jest przygaszony i nie reaguje
				return Target.NONE if gen.perks().has(perks[i]) else Target.PERK + perks[i]
		return Target.CLOSE if back_rect(view, perks.size()).has_point(p) else Target.NONE
	if screen == Screen.CONFIRM:
		if confirm_rect(view).has_point(p):
			return Target.CONFIRM
		return Target.CLOSE if confirm_back_rect(view).has_point(p) else Target.NONE
	var kinds := tab_kinds(generals, tab)
	for i in kinds.size():
		if splits(generals, kinds[i], age):
			if change_button(view, i).has_point(p):
				return Target.CHANGE + kinds[i]
			if train_button(view, i).has_point(p):
				return Target.ROW + kinds[i]
		elif row_button(view, i).has_point(p):
			return Target.ROW + kinds[i]
		if generals.has_general(kinds[i]) and dismiss_button(view, i).has_point(p):
			return Target.DISMISS + kinds[i]
	var ids := tab_ids(generals, age)
	var tabs := tab_rects(view, ids)
	for i in tabs.size():
		if tabs[i].has_point(p):
			return Target.TAB + ids[i]
	return Target.CLOSE if close_rect(view).has_point(p) else Target.NONE


## Dotknięcie przycisku `t`.
func activate(t: int) -> void:
	if t == Target.CLOSE:
		if screen != Screen.LIST:
			screen = Screen.PERKS if perk_pick >= 0 else Screen.LIST  # Wróć z pytania o perk: znów lista perków
			perk_pick = -1
			queue_redraw()
		else:
			close()
		return
	if t >= Target.CHANGE:
		_open_perks(t - Target.CHANGE, 0)
		return
	if t >= Target.SLOT:
		perk_slot = t - Target.SLOT
		queue_redraw()
		return
	if t >= Target.TAB:
		tab = t - Target.TAB
		queue_redraw()
		return
	if t == Target.CONFIRM:
		screen = Screen.LIST
		if perk_pick >= 0:
			perk_requested.emit(perk_kind, perk_pick, perk_slot)
			perk_pick = -1
		else:
			dismiss_requested.emit(perk_kind)
		queue_redraw()
		return
	if t >= Target.PERK:
		if generals.get_general(perk_kind).perk_at(perk_slot) != Generals.Perk.NONE:
			perk_pick = t - Target.PERK
			screen = Screen.CONFIRM
		else:
			perk_requested.emit(perk_kind, t - Target.PERK, perk_slot)
			screen = Screen.LIST
		queue_redraw()
		return
	if t >= Target.DISMISS:
		perk_kind = t - Target.DISMISS
		screen = Screen.CONFIRM
		queue_redraw()
		return
	var kind := t - Target.ROW
	var gen := generals.get_general(kind)
	if generals.reserved(kind) != null:
		restore_requested.emit(kind)
	elif gen == null and Generals.is_shop(kind):
		visible = false
		shop_requested.emit()
	elif gen == null:
		recruit_requested.emit(kind)
	elif gen.empty_slot() >= 0:
		_open_perks(kind, gen.empty_slot())
	elif Generals.next_level_open(gen.level, age):
		promote_requested.emit(kind)
	elif generals.can_change_perk(kind, age):
		_open_perks(kind, 0)
	queue_redraw()


## Ekran wyboru perka generała `kind` na miejsce `slot`.
func _open_perks(kind: int, slot: int) -> void:
	perk_kind = kind
	perk_slot = slot
	screen = Screen.PERKS
	queue_redraw()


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
	if generals == null:
		return
	var view := get_viewport_rect().size
	PixelUi.screen_backdrop(self, Hud.backdrop_rect(view))
	if screen == Screen.PERKS:
		_draw_perks(view)
		return
	if screen == Screen.CONFIRM:
		_draw_confirm(view)
		return
	PixelFont.draw_centered(self, Rect2(0, 22, view.x, 10), Lang.t(TITLE).to_upper(), Palette.THATCH[2])
	var ids := tab_ids(generals, age)
	var tabs := tab_rects(view, ids)
	for i in tabs.size():
		PixelUi.tab(self, tabs[i], tab_label(ids[i]), PixelUi.theme_age, ids[i] == tab, _pressed == Target.TAB + ids[i])
		if tab_has_general(generals, ids[i]):
			draw_rect(Rect2(tabs[i].end.x - 4, tabs[i].position.y + 2, 2, 2), Palette.VALID)
	var x := text_left()
	var w := text_w(view)
	var kinds := tab_kinds(generals, tab)
	if kinds.is_empty():
		PixelFont.draw_centered(self, Rect2(0, ROW_Y, view.x, ROW_H), Lang.t(EMPTY_TAB), Palette.THATCH[1])
	for i in kinds.size():
		var k := kinds[i]
		var y := ROW_Y + i * ROW_H
		var owned := generals.has_general(k)
		var name_col := Palette.INK if generals.owns(k) else Palette.THATCH[1]
		draw_texture(PortraitArt.general_texture(k), portrait_rect(i).position,
				Color.WHITE if generals.owns(k) else Palette.LOCKED[1])
		PixelFont.draw_text(self, Vector2(x, y), PixelFont._fit(row_title(generals, k), w), name_col)
		PixelFont.draw_text(self, Vector2(x, y + PixelFont.LINE), PixelFont._fit(row_status(generals, k, age), w),
				Palette.THATCH[2])
		PixelFont.draw_text(self, Vector2(x, y + 2 * PixelFont.LINE), PixelFont._fit(row_perks(generals, k), w),
				Palette.WOOD[3])
		var split := splits(generals, k, age)
		if split:
			Hud.paint_button(self, change_button(view, i), Lang.t(PERK_HALF_LABEL), _pressed == Target.CHANGE + k, false)
		Hud.paint_button(self, train_button(view, i) if split else row_button(view, i), row_label(generals, k, age), _pressed == Target.ROW + k,
				row_dimmed(generals, k, age))
		if owned:
			Hud.paint_button(self, dismiss_button(view, i), dismiss_label(k), _pressed == Target.DISMISS + k, false)
	Hud.paint_button(self, close_rect(view), Lang.t(CLOSE_LABEL), _pressed == Target.CLOSE, false)


## Potwierdzenie zwolnienia (#788) albo zmiany perka (#1184): portret, pytanie, dwie linie skutków, przycisk i Wróć.
func _draw_confirm(view: Vector2) -> void:
	var texts := perk_confirm_texts(generals.get_general(perk_kind), perk_pick, perk_slot) if perk_pick >= 0 else confirm_texts(perk_kind)
	PixelFont.draw_centered(self, Rect2(0, 22, view.x, 10), Lang.t(TITLE).to_upper(), Palette.THATCH[2])
	draw_texture(PortraitArt.general_texture(perk_kind),
			Vector2(floorf((view.x - PortraitArt.SIZE) / 2.0), CONFIRM_PORTRAIT_Y))
	for i in texts.size():
		PixelFont.draw_centered(self, Rect2(0, CONFIRM_Y + i * PixelFont.LINE, view.x, PixelFont.LINE), texts[i],
				Palette.INK if i == 0 else Palette.THATCH[2])
	var label := Lang.t(PERK_CHANGE_LABEL) if perk_pick >= 0 else dismiss_label(perk_kind)
	Hud.paint_button(self, confirm_rect(view), label, _pressed == Target.CONFIRM, false)
	Hud.paint_button(self, confirm_back_rect(view), Lang.t(BACK_LABEL), _pressed == Target.CLOSE, false)


func _draw_perks(view: Vector2) -> void:
	PixelFont.draw_centered(self, Rect2(0, 22, view.x, 10), perk_title(generals, perk_kind, perk_slot), Palette.THATCH[2])
	var gen := generals.get_general(perk_kind)
	var slots := slot_rects(view, gen)
	for i in slots.size():
		PixelUi.tab(self, slots[i], Lang.t(SLOT_LABEL) % (i + 1), PixelUi.theme_age, i == perk_slot, _pressed == Target.SLOT + i)
	var perks := Generals.perks_for(perk_kind, age)
	for i in perks.size():
		var p := perks[i]
		Hud.paint_button(self, perk_rect(view, i), perk_text(p),
				_pressed == Target.PERK + p, gen.perks().has(p))
	Hud.paint_button(self, back_rect(view, perks.size()), Lang.t(BACK_LABEL), _pressed == Target.CLOSE, false)
