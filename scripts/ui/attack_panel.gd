class_name AttackPanel
extends Control
## Przyciski planowania ataku (#17) nad mapą celu (AttackPlanner): kolumna przy prawej krawędzi
## (Manewr, Start, Odwrót, Wyczyść, Atakuj, Wróć), pasek oddziałów na dole i opis rozkazu
## wybranego oddziału. Dotknięcia poza przyciskami idą do mapy (cel i trasa); uchwyt końca
## strzałki (domyślnie donżon) przeciąga się na inny budynek bez ruszania kamery.
## Manewr otwiera listę manewrów, które jednostka oddziału umie wykonać (#106): dostępne z krótkim opisem,
## zablokowane epoką albo badaniem wyszarzone z tym, czego brakuje. Gdy manewrów jest więcej niż PICK_ROWS,
## ostatni wiersz „Więcej” przełącza stronę listy. Lista łapie wszystkie dotknięcia, a dotknięcie
## poza nią ją zamyka. Generał ataku (#31) ma kartę w lewym górnym rogu, pod górnym paskiem: okrąg z portretem
## i imieniem (#597, GeneralCard), którego dotknięcie otwiera dymek premii z przyciskiem Zmień.
## Obok niego napis o zwiadzie na ten cel (#576), np. „Zwiad: odsłonięte 35% zamku” albo „Bez zwiadu: zamek we mgle”.
## Na karcie jest też siła ataku z ikoną hełmu (#604), jak siła obrony z tarczą na karcie komendanta (Obrona).
## Pod kartą stoją dwa przyciski stron startu (ADR 0232): „Fale 1 i 3: <strona> ▸” i „Fale 2 i 4: <strona>/jak 1 i 3 ▸”
## (#834, ADR 0171). Przełączają strony odsłonięte udanym zwiadem (`scouted`), każda grupa fal inną; fale 1 i 3 mają
## też zawsze stronę domyślną, z drogi u dołu mapy. Bez stron do wyboru (i na zamku-bocie) przyciski są wyszarzone
## z notką, a przycisk fal 2 i 4 także bez rezerw.

signal attack_requested
signal back_requested
## Plan albo wybór zmienił się (mapa ma się przerysować, a gra zapisać).
signal changed(message: String)
## Sam komunikat dla paska, bez zmiany planu (bez zapisu gry).
signal hint(message: String)

## PANEL: dotknięcie dolnego panelu poza kafelkami (#673) nie idzie do mapy.
## GENERAL: okrąg generała na karcie, CHANGE: Zmień w dymku premii (#597).
## MORE_SQUADS: strzałka paska oddziałów, gdy wszystkie kafelki fali się nie mieszczą (ADR 0237).
## SIDE1: start fal 1 i 3 (ADR 0232), SIDE2: fal 2 i 4 (#834). WAVE + numer od 0: zakładka fali (ADR 0176).
enum Target { NONE = -1, MANOEUVRE, START, RETREAT, CLEAR, ATTACK, BACK, GENERAL, CHANGE, SIDE1, SIDE2, PANEL = 40, MORE_SQUADS = 50, WAVE = 60,
		SQUAD = 100,
		PICK = 200 }
const COLUMN: Array[int] = [Target.MANOEUVRE, Target.START, Target.RETREAT, Target.CLEAR, Target.ATTACK, Target.BACK]
const LABELS: Array[String] = ["Manewr", "Start", "Odwrót", "Wyczyść", "Atakuj", "Wróć"]
## Ikony wskaźników siły pod przyciskiem generała (#604): indeksy PixelIcons.MENU, czyli hełm Wojska
## i tarcza Obrony z głównej kolumny HUD-u (Hud.menu_icon).
const ARMY_ICON := 2
const DEFENCE_ICON := 3
const SQUAD_TILE := Vector2(44, 16)
## Co ile px stoją kafelki oddziałów i najwęższy kafelek, w którym mieści się „8×10” ze znakiem klasy i znacznikiem.
const SQUAD_STEP := int(SQUAD_TILE.x) + Hud.BUTTON_GAP
const SQUAD_TILE_MIN := 32
## Mała strzałka na końcu paska (Atak i Obrona, ADR 0237): przewija kafelki, które się nie zmieściły.
const MORE_W := 12
## Zakładki fal nad dolnym panelem (ADR 0176): wysokość celu dotyku i margines napisu.
const TAB_H := 14
const TAB_PAD := 12
## Pasek opisu rozkazu nad oddziałami.
const INFO_H := 10
## Wiersz listy manewrów: nazwa i pod nią opis albo powód, dlaczego niedostępny.
const PICK_H := 19
const PICK_GAP := 1
## Najwięcej wierszy listy manewrów (więcej nie zmieści się w panelu nad dolnym panelem, #673).
const PICK_ROWS := 5
## Dolny panel w ramce epoki (#673, też na ekranie Obrona): opis rozkazu i kafelki oddziałów. Ramka wystaje
## PANEL_OUT px poza treść, a nad opisem zostaje PANEL_TOP px.
const PANEL_OUT := 4
const PANEL_TOP := 2
## Napis kafelka oddziału: wcięcie znaku klasy od lewej ramki i znacznika od prawej.
const TILE_IN := 4
## Panel listy manewrów (#673): wstęga z oddziałem, wiersze od PICK_Y pod górą panelu, napisy z PICK_IN.
const PICK_Y := 9
const PICK_IN := 4
const PICK_TITLE := "Manewry"
const MORE_LABEL := "Więcej"
const CLEARED := "Cel i trasa wyczyszczone"
## Ostrzał (#730): Wyczyść wraca też do postoju liczonego przez bitwę.
const CLEARED_RANGED := "Wyczyszczone, postój: auto"
## Karta generała (#673) w lewym górnym rogu, bez ramki (#597): medalion z portretem i imieniem generała
## (GeneralCard), a obok na półprzezroczystym pasku siła ataku, zwiad i łup. Medalion otwiera dymek premii,
## w którym Zmień przełącza generała. CARD_W to szerokość całego obszaru karty (medalion i linie).
const CARD_W := 130
const PORTRAIT := GeneralCard.MEDAL
## Odstęp linii od medalionu i margines paska pod liniami.
const CARD_TEXT_GAP := 4
const LINES_PAD := 2
const CARD_ICON_W := 9
## Dymek premii bez generała ataku.
const NO_GENERAL := "Atak bez generała"
## Atakuj i Wróć odsunięte od przycisków rozkazu (#673).
const ATTACK_GAP := 3
## Odstęp opisu oddziału od startu i odwrotu w dolnym panelu (z marginesami 2 px po bokach).
const INFO_GAP := 8
## Wiersz „Więcej” na liście manewrów (następna strona, #106).
const MORE := -1
## Przyciski stron startu (#834, ADR 0232): SIDE_GAP px pod kartą generała i pod sobą, napis z SIDE_PAD px marginesu i strzałką ▸
## (SIDE_ARROW, 3×5 px) SIDE_ARROW_GAP px za napisem.
const SIDE_GAP := 3
const SIDE_PAD := 4
const SIDE_ARROW_GAP := 2
const SIDE_ARROW: Array[String] = ["X..", "XX.", "XXX", "XX.", "X.."]
## Notki, gdy strony nie da się zmienić (#834, ADR 0232): na gracza bez zwiadu innej strony, na zamku-bocie, bez fali 2
## (ADR 0171) i gdy jedyną inną stronę zajęła druga grupa fal.
const SIDE_NOTE_SCOUT := "Wybór strony: zwiad innej strony"
const SIDE_NOTE_BOT := "Na zamku-bocie jeden obóz"
const SIDE_NOTE_TAKEN := "Inną stronę mają już fale 2 i 4"
const SIDE2_NOTE_WAVE := "Drugi obóz: dodaj falę 2 w składzie"
## Pasek po wyborze strony fal 1 i 3 (ADR 0232) oraz po wyborze i po wyłączeniu drugiego obozu (ADR 0171).
const SIDE1_WAVE := "Fala 1 wejdzie z obozu 1: %s"
const SIDE1_WAVES := "Fale 1 i 3 wejdą z obozu 1: %s"
const SIDE2_WAVE := "Fala 2 wejdzie z obozu 2: %s"
const SIDE2_WAVES := "Fale 2 i 4 wejdą z obozu 2: %s"
const SIDE2_OFF := "Wszystkie fale z obozu 1"

var planner: AttackPlanner
## Generałowie gracza (#31) i komendant obrony (nie dowodzi też atakiem); ustawia je main.gd.
var generals: Generals
var commander := -1
## Linia zwiadu na karcie generała (#576, #673: Scouting.plan_short; ustawia main); pusty: bez linii.
var scout_note := ""
## Strony odsłonięte zwiadem (#834, PlayerCastle.scouted_sides; ustawia main): wybór startu tylko na nich.
var scouted: Array[int] = []
## Cel to zamek-bot (#834): stron do wyboru nie ma.
var on_bot := false
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET
## Przycisk do podświetlenia przez samouczek (#57, TutorialHints): Target albo NONE.
var hint_target: int = Target.NONE
var _pressed := Target.NONE
## Pierwszy widoczny kafelek wybranej fali (przewija MORE_SQUADS).
var first_tile := 0
## Otwarta lista wyboru manewru i jej strona (od 0).
var picking := false
var pick_page := 0
## Otwarty dymek premii generała (#597).
var bubble := false
## Dotknięcie zamknęło listę: jego puszczenie nie trafia już do mapy.
var _swallow_release := false
## Przeciąganie uchwytu końca strzałki wybranego oddziału (nie rusza kamery).
var _drag_end := false
## Przeciągany jest obszar postoju Ostrzału (#730), a nie koniec strzałki.
var _drag_hold := false
## Palec, który trzyma uchwyt; dotknięcia innych palców w trakcie są połykane.
var _drag_index := -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		picking = false
		bubble = false
		first_tile = 0
		_drag_end = false
		_drag_hold = false
		_drag_index = -1
		if planner != null:
			planner.drag_end_cell = AttackPlan.NO_TARGET
			planner.drag_hold_cell = AttackPlan.NO_TARGET


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()


static func squad_rect(view: Vector2, left: float, i: int, step: int = SQUAD_STEP) -> Rect2:
	var w := maxi(SQUAD_TILE_MIN, step - Hud.BUTTON_GAP)
	return Rect2(left + i * step, Hud.row_y(view), w, SQUAD_TILE.y)


## Ile kafelków na stronę paska między `left` i `right`, gdy każdy zajmuje co najmniej `step` px, a między nimi zostaje `gap`:
## wszystkie `count` albo tyle, ile zostawia miejsce na strzałkę (more_rect).
static func page_size(left: float, right: float, count: int, step: int, gap: int) -> int:
	if count <= int((right - left + gap) / step):
		return count
	return maxi(1, int((right - left - MORE_W - Hud.BUTTON_GAP + gap) / step))


## Ile z `count` oddziałów fali widać naraz: 9 najwęższych kafelków co 1 px wypełnia ekran 320 px (U12, ADR 0237).
static func squads_shown(left: float, right: float, count: int) -> int:
	return page_size(left, right, count, SQUAD_TILE_MIN + 1, 1)


## Odstęp kafelków (początek do początku), przy którym strona z `count` oddziałów mieści się między `left` i `right`:
## do 6 oddziałów zwykły kafelek, potem węższy.
static func squad_step(left: float, right: float, count: int) -> int:
	var shown := squads_shown(left, right, count)
	var room := right - left - (float(MORE_W + Hud.BUTTON_GAP) if shown < count else 0.0)
	return clampi(int((room + Hud.BUTTON_GAP) / maxi(1, shown)), SQUAD_TILE_MIN + 1, SQUAD_STEP)


## Strzałka przewijania przy prawym końcu paska oddziałów.
static func more_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(right - MORE_W, Hud.row_y(view), MORE_W, SQUAD_TILE.y)


## Pierwszy kafelek po strzałce: następna strona, a po ostatniej znów pierwsza.
static func next_start(count: int, page: int, start: int) -> int:
	return 0 if start + page >= count else start + page


## Napis zakładki fali `i` (od 0).
static func tab_label(i: int) -> String:
	return Lang.t("Fala %d") % (i + 1)


## Zakładka fali `i` na górnej krawędzi dolnego panelu, od lewej (ADR 0176).
static func tab_rect(view: Vector2, left: float, right: float, i: int) -> Rect2:
	var w := PixelFont.text_width(tab_label(BattleConfig.ATTACK_WAVES - 1)) + TAB_PAD
	return Rect2(left + i * (w + Hud.BUTTON_GAP), panel_rect(view, left, right).position.y - TAB_H, w, TAB_H)


static func info_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left, Hud.row_y(view) - INFO_H - 2, right - left, INFO_H)


## Dolny panel (#673): od opisu nad kafelkami do paska komunikatu, na całą szerokość treści.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	var top := info_rect(view, left, right).position.y - PixelUi.PANEL_BORDER - PANEL_TOP
	return Rect2(left - PANEL_OUT, top, right - left + 2 * PANEL_OUT, view.y - Hud.BAR_H - top)


## Ile px od dołu ekranu zasłania dolny panel z paskiem komunikatu, a przy kilku falach (`waves`) też zakładki fal:
## o tyle kamera wyjeżdża za dół mapy (PanZoomCamera.bottom_inset) na ekranach Atak i Obrona.
static func covered_height(view: Vector2, waves: int = 1) -> float:
	return view.y - panel_rect(view, 0.0, view.x).position.y + (TAB_H if waves > 1 else 0)


## Kafelek oddziału w ramce epoki (#673, Atak i Obrona): znak klasy, napis `label` wyśrodkowany obok
## i znacznik `mark_col` po prawej, gdy `marked` (Obrona: zadanie z miejscem; Atak: rozkaz gotowy albo
## z problemem).
static func draw_squad_tile(ci: CanvasItem, r: Rect2, unit: int, label: String, active: bool, marked: bool = false,
		mark_col: Color = Palette.VALID) -> void:
	PixelUi.frame(ci, r, PixelUi.theme_age, active)
	var mark_x := r.position.x + TILE_IN
	var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	if PixelIcons.unit_region(unit).has_area():
		PixelIcons.draw_unit_badge(ci, Vector2(mark_x, r.position.y + floorf((r.size.y - PixelIcons.SIZE) / 2.0)), unit,
				UnitLook.own_ruler)
	else:
		PixelFont.draw_text(ci, Vector2(mark_x, text_y), Lang.short(UnitTypes.SHORT_NAMES[unit]).left(1), Palette.INK)
	var text_left := mark_x + PixelIcons.SIZE + 1
	var text_right := r.end.x - TILE_IN - 3
	var x := maxf(text_left, text_left + floorf((text_right - text_left - PixelFont.text_width(label)) / 2.0))
	PixelFont.draw_text(ci, Vector2(x, text_y), label, Palette.INK)
	if marked:
		ci.draw_rect(Rect2(r.end.x - TILE_IN - 2, r.position.y + floorf((r.size.y - 2) / 2.0), 2, 2), mark_col)


## Obszar karty generała (#673, #597): lewy górny róg pod górnym paskiem, medalion i linie obok, bez ramki.
static func card_rect(left: float) -> Rect2:
	return Rect2(left, Hud.BAR_H + 4, CARD_W, PORTRAIT.y)


## Medalion generała w karcie (#597); też cel dotyku dymka premii.
static func portrait_rect(left: float) -> Rect2:
	return Rect2(card_rect(left).position, PORTRAIT)


## Lewy górny róg linii `i` karty (0: siła, 1: zwiad, 2: łup), za medalionem generała.
static func card_line(left: float, i: int) -> Vector2:
	var p := portrait_rect(left)
	return Vector2(p.end.x + CARD_TEXT_GAP, p.position.y + LINES_PAD + i * PixelFont.LINE)


## Najszerszy napis linii karty: od linii do prawego brzegu karty (z marginesem paska).
static func card_text_w(left: float) -> int:
	return int(card_rect(left).end.x - LINES_PAD - card_line(left, 0).x)


## Półprzezroczysty pasek pod `count` liniami karty o szerokości `w` (z ikoną), żeby było je widać na mapie.
static func lines_rect(left: float, count: int, w: int) -> Rect2:
	var at := card_line(left, 0) - Vector2(LINES_PAD, LINES_PAD)
	return Rect2(at, Vector2(w + 2 * LINES_PAD, count * PixelFont.LINE + 2 * LINES_PAD))


## Rysuje pasek pod liniami karty.
static func draw_lines_backdrop(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, Color(Palette.SHADOW, PixelUi.DIM_BAR))


## Rodzaj generała ataku albo -1.
static func attack_kind_of(g: Generals) -> int:
	return g.attack_kind if g != null else -1


## Dymek premii generała ataku pod kartą (#597).
static func bubble_rect(left: float, g: Generals) -> Rect2:
	return GeneralCard.bubble_rect(card_rect(left), GeneralCard.lines(g, attack_kind_of(g), Lang.t(NO_GENERAL)).size(),
			GeneralCard.can_change(g))


## Łup na karcie, np. „Łup 115 (+100)”: wszyscy, a w nawiasie wozy.
static func card_loot(army: Array) -> String:
	var text := Lang.t("Łup %d") % BattleResult.army_capacity(army)
	var wagons := BattleResult.wagon_capacity(army)
	return text + (" (+%d)" % wagons if wagons > 0 else "")


## Napis przycisku strony fal 1 i 3 (ADR 0232) w ataku z `waves` falami: „Fale 1 i 3: Zachód” albo „Fala 1: Zachód”.
static func side1_label(side: int, waves: int) -> String:
	return (Lang.t("Fale 1 i 3: %s") if waves >= 3 else Lang.t("Fala 1: %s")) % Lang.t(AttackSide.NAMES[side])


## Napis przycisku strony fal 2 i 4 (#834, ADR 0232): „Fale 2 i 4: Wschód” albo „Fala 2: jak 1”, a bez fali 2 „Fala 2: brak”.
static func side2_label(side2: int, waves: int) -> String:
	var side := Lang.t("brak") if waves < 2 else (Lang.t("jak 1 i 3") if waves >= 3 else Lang.t("jak 1"))
	if side2 >= 0:
		side = Lang.t(AttackSide.NAMES[side2])
	return (Lang.t("Fale 2 i 4: %s") if waves >= 4 else Lang.t("Fala 2: %s")) % side


## Przyciski stron startu pod kartą generała: `target` SIDE1 wyżej, SIDE2 pod nim, oba szerokie na najdłuższy napis
## ze strzałką, wysokie jak przyciski.
static func side_rect(left: float, target: int) -> Rect2:
	var labels: Array[String] = []
	for waves in range(1, BattleConfig.ATTACK_WAVES + 1):
		labels.append(side2_label(-1, waves))
		for side in AttackSide.NAMES.size():
			labels.append(side1_label(side, waves))
			labels.append(side2_label(side, waves))
	var w := 0
	for text in labels:
		w = maxi(w, PixelFont.text_width(text))
	w += 2 * SIDE_PAD + SIDE_ARROW_GAP + SIDE_ARROW[0].length()
	var y := card_rect(left).end.y + SIDE_GAP
	if target == Target.SIDE2:
		y += Hud.BUTTON_SIZE.y + SIDE_GAP
	return Rect2(Vector2(left, y), Vector2(w, Hud.BUTTON_SIZE.y))


## Przycisk `i` kolumny: Atakuj i Wróć ATTACK_GAP px niżej niż przyciski rozkazu.
static func column_button_rect(right: float, i: int) -> Rect2:
	var r := Hud.column_rect(right, i)
	if COLUMN[i] == Target.ATTACK or COLUMN[i] == Target.BACK:
		r.position.y += ATTACK_GAP
	return r


## Opis wybranego oddziału w dolnym panelu (#673): numer w fali (`first`: jej pierwszy oddział), nazwa jednostki
## i manewr, np. „1. Topornik: Szturm frontalny”. Liczbę jednostek pokazuje kafelek. `inherited`: opis zamiast manewru
## dla oddziału rezerwy bez własnego rozkazu (AttackPlanner.inherited_text).
static func info_title(o: AttackPlan.Order, squads: Array, first: int = 1, inherited: String = "") -> String:
	var manoeuvre: String = inherited if not inherited.is_empty() else AttackPlanner.describe(o, first, AttackPlan.units_of(squads))[0]
	var n := AttackPlan.slots_in(AttackPlan.units_of(squads), first, o.squad)
	if o.squad < 1 or o.squad > squads.size():
		return "%d. %s" % [n, manoeuvre]
	var unit := int((squads[o.squad - 1] as Array)[0])
	return "%d. %s: %s" % [n, UnitLook.own_short(unit), manoeuvre]


## Start i odwrót po prawej w opisie; gdy nie mieszczą się w `room` px obok nazwy, odwrót bez słowa „strat”.
static func info_right(o: AttackPlan.Order, room: int, first: int = 1, units: Array[int] = []) -> String:
	var full: String = AttackPlanner.describe(o, first, units)[1]
	if PixelFont.text_width(full) <= room or o.retreat_percent <= 0:
		return full
	return Lang.t("Start: %s  Odwrót: %d%%") % [AttackPlanner.start_text(o, first, units), o.retreat_percent]


## Stan rozkazu oddziału `squad` na kafelku (#673): 1 gotowy (ma cel i nie ma problemu), -1 problem
## planu tego oddziału, 0 bez celu albo bez własnego rozkazu.
static func order_state(o: AttackPlan.Order, squad_count: int, age: int, research: Research, units: Array[int],
		waves: Array[int] = []) -> int:
	if o == null:
		return 0
	var one := AttackPlan.new()
	one.orders.append(o)
	# tylko jednostka tego oddziału: reguły całego planu (np. Wóz bez rozkazu) nie barwią cudzych kafelków;
	# pomocnicy zostają, bo nie liczą się do limitu fali
	var own: Array[int] = []
	for i in units.size():
		own.append(units[i] if i == o.squad - 1 or AttackPlan.is_helper(units[i]) else -1)
	if not one.problem(squad_count, age, research, own, waves).is_empty():
		return -1
	return 1 if o.target != AttackPlan.NO_TARGET else 0


## Siła ataku (#604): suma sił oddziałów planu [rodzaj, liczba] (Strength.unit_power, jak siła armii).
static func strength(squads: Array) -> int:
	var total := 0
	for sq: Array in squads:
		total += int(sq[1]) * Strength.unit_power(int(sq[0]))
	return total


static func strength_text(squads: Array) -> String:
	return Lang.t("Siła ataku %d") % strength(squads)


## Komunikat po zmianie generała ataku.
static func general_message(g: Generals) -> String:
	if g.roster.is_empty():
		return Lang.t("Najpierw zwerbuj generała w Dworze")
	var gen := g.get_general(g.attack_kind)
	return Lang.t("Generał ataku: %s") % Generals.label(gen) if gen != null else Lang.t("Atak bez generała")


## Panel listy manewrów (#673): od górnego paska (z miejscem na wstęgę) do kolumny przycisków, w wysokości
## `rows` wierszy (najwyżej PICK_ROWS).
static func picker_box(left: float, right: float, rows: int = PICK_ROWS) -> Rect2:
	var top := float(Hud.BAR_H + PixelUi.RIBBON_RISE + 1)
	var w := right - Hud.BUTTON_SIZE.x - Hud.BUTTON_GAP - left + PANEL_OUT
	var n := clampi(rows, 1, PICK_ROWS)
	var h := PICK_Y + n * PICK_H + (n - 1) * PICK_GAP + PixelUi.PANEL_BORDER + 1
	return Rect2(left - PANEL_OUT, top, w, h)


## Wiersz `i` listy manewrów w panelu listy: od lewej granicy treści do prawej ramki panelu.
static func pick_rect(right: float, left: float, i: int) -> Rect2:
	var box := picker_box(left, right)
	var w := box.end.x - PixelUi.PANEL_BORDER - 1 - left
	return Rect2(left, box.position.y + PICK_Y + i * (PICK_H + PICK_GAP), w, PICK_H)


## Linia łupu (#235) na karcie generała (#673).
static func capacity_rect(_view: Vector2, left: float, _right: float) -> Rect2:
	var at := card_line(left, 3)
	return Rect2(at, Vector2(card_text_w(left), PixelFont.LINE))


## Karta z łupem jest widoczna tylko przy zamkniętej liście manewrów: lista zajmuje lewy górny róg
## (review #252).
func capacity_visible() -> bool:
	return not picking


## Manewry na liście wyboru dla jednostki oddziału `unit`: Wóz ma sam Tabor (#235), inne jednostki te
## manewry poza Taborem, które umieją wykonać (#106; jednostka -1: wszystkie poza Taborem).
static func pick_list(unit: int) -> Array[int]:
	if unit == UnitTypes.Unit.WAGON:
		return [AttackPlan.Manoeuvre.CONVOY] as Array[int]
	var out: Array[int] = []
	for m in AttackPlan.MANOEUVRE_NAMES.size():
		if m != AttackPlan.Manoeuvre.CONVOY and (unit < 0 or AttackPlan.unit_can(m, unit)):
			out.append(m)
	return out


## Ile stron ma lista `n` manewrów: do PICK_ROWS jedna, inaczej po PICK_ROWS - 1 manewrów na stronę
## (ostatni wiersz to „Więcej”).
static func page_count(n: int) -> int:
	if n <= PICK_ROWS:
		return 1
	@warning_ignore("integer_division")
	return (n + PICK_ROWS - 2) / (PICK_ROWS - 1)


## Wiersze strony `page` listy `picks`: manewry, a przy kilku stronach na końcu MORE.
static func page_rows(picks: Array[int], page: int) -> Array[int]:
	var pages := page_count(picks.size())
	if pages == 1:
		return picks.duplicate()
	var per := PICK_ROWS - 1
	var from := clampi(page, 0, pages - 1) * per
	var out: Array[int] = picks.slice(from, mini(from + per, picks.size()))
	out.append(MORE)
	return out


## Cała lista manewrów (wiersze z lukami między nimi): dotknięcie w niej nie zamyka listy.
static func list_rect(left: float, right: float, rows: int = PICK_ROWS) -> Rect2:
	var first := pick_rect(right, left, 0)
	return first.merge(pick_rect(right, left, maxi(1, rows) - 1))


## Wiersz pod punktem na otwartej liście z `rows` wierszami albo -1.
static func pick_at(p: Vector2, left: float, right: float, rows: int = PICK_ROWS) -> int:
	for i in rows:
		if pick_rect(right, left, i).has_point(p):
			return i
	return -1


## Wiersze otwartej listy wybranego oddziału (bieżąca strona).
func _picks() -> Array[int]:
	return page_rows(_all_picks(), pick_page)


func _all_picks() -> Array[int]:
	var o := planner.order() if planner != null else null
	return pick_list(planner.unit_of(o.squad) if o != null else -1)


## Cel pod punktem: przycisk kolumny, oddział wybranej fali (SQUAD + numer od 0, `squad_count` kafelków), zakładka
## fali (WAVE + numer od 0, przy więcej niż jednej z `waves`) albo NONE. `first`: pierwszy widoczny kafelek.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, squad_count: int, waves: int = 1,
		first: int = 0) -> int:
	for i in COLUMN.size():
		if column_button_rect(right, i).has_point(p):
			return COLUMN[i]
	var step := squad_step(left, right, squad_count)
	var shown := squads_shown(left, right, squad_count)
	for i in mini(shown, squad_count - first):
		if squad_rect(view, left, i, step).has_point(p):
			return Target.SQUAD + first + i
	if shown < squad_count and more_rect(view, right).has_point(p):
		return Target.MORE_SQUADS
	if waves > 1:
		for i in waves:
			if tab_rect(view, left, right, i).has_point(p):
				return Target.WAVE + i
	if portrait_rect(left).has_point(p):
		return Target.GENERAL
	if card_rect(left).has_point(p):
		return Target.PANEL
	for side: int in [Target.SIDE1, Target.SIDE2]:
		if side_rect(left, side).has_point(p):
			return side
	if panel_rect(view, left, right).has_point(p):
		return Target.PANEL
	return Target.NONE


func _target_under(at: Vector2) -> int:
	return target_at(at, get_viewport_rect().size, content_left, content_right, planner.tile_squads(planner.wave()).size(),
			planner.wave_count(), first_tile)


## Oddziały wybranej fali do siły i łupu na karcie, także pomocnicy, którzy kafelka nie mają (AttackPlanner.tile_squads).
func _wave_squads() -> Array:
	var span := planner.wave_span(planner.wave())
	return planner.squads.slice(span.x - 1, span.y)


func _input(event: InputEvent) -> void:
	if not visible or planner == null:
		return
	if _drag_end and event is InputEventScreenDrag:
		# drugi palec nie rusza kamery ani podglądu, dopóki uchwyt jest trzymany
		get_viewport().set_input_as_handled()
		var drag := event as InputEventScreenDrag
		if drag.index == _drag_index:
			_move_end_preview(drag.position)
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if _drag_end:
		get_viewport().set_input_as_handled()
		if not touch.pressed and touch.index == _drag_index:
			_finish_end_drag(touch.position)
		return
	if bubble and _bubble_input(touch):
		return
	var picks := _picks()
	if picking and picker_box(content_left, content_right, picks.size()).has_point(touch.position):
		# w panelu listy (z lukami między wierszami): wiersz wybiera manewr, reszta panelu nic nie robi
		get_viewport().set_input_as_handled()
		var row := pick_at(touch.position, content_left, content_right, picks.size())
		var hit := Target.PICK + row if row >= 0 else Target.NONE
		if touch.pressed:
			_pressed = hit
			return
		var was_row := _pressed
		_pressed = Target.NONE
		if hit != Target.NONE and hit == was_row:
			SoundFx.click()
			if picks[row] == MORE:
				next_page()
			else:
				choose(picks[row])
		return
	if _swallow_release and not touch.pressed:
		_swallow_release = false
		get_viewport().set_input_as_handled()
		return
	if picking and touch.pressed:
		# poza listą: zamyka ją, a przycisk albo oddział pod palcem działa od razu; mapa i sam Manewr
		# tylko zamykają listę (puszczenie palca nie stawia punktu trasy ani nie otwiera listy znowu)
		picking = false
		var under := _target_under(touch.position)
		if under == Target.NONE or under == Target.MANOEUVRE:
			get_viewport().set_input_as_handled()
			_pressed = Target.NONE
			_swallow_release = true
			hint.emit(Lang.t(AttackPlanner.HINT))
			return
	var t := _target_under(touch.position)
	if touch.pressed:
		_pressed = t
		if t != Target.NONE:
			get_viewport().set_input_as_handled()
			return
		# mapa: uchwyt końca strzałki zamiast kamery / punktu trasy
		var o := planner.order()
		if o != null and AttackPlanner.hit_end(o, planner.bot, _world_of(touch.position), _end_hit_world()):
			get_viewport().set_input_as_handled()
			_drag_end = true
			_drag_index = touch.index
			planner.drag_end_cell = AttackPlanner.end_cell(o, planner.bot)
			planner.queue_redraw()
			hint.emit(Lang.t(AttackPlanner.END_DRAG))
			return
		# obszar postoju Ostrzału (#730): przeciągnięcie ustawia ręczny postój
		var hold := AttackPlanner.fire_hold(o, planner.bot, planner.unit_of(o.squad), planner.research,
				AttackPlan.NO_TARGET, AttackPlan.NO_TARGET, planner.camp_of(o.squad), planner.intel) if o != null else AttackPlan.NO_TARGET
		if AttackPlanner.hit_hold(hold, planner.bot.grid.terrain.size, _world_of(touch.position)):
			get_viewport().set_input_as_handled()
			_drag_end = true
			_drag_hold = true
			_drag_index = touch.index
			planner.drag_hold_cell = hold
			planner.queue_redraw()
			hint.emit(Lang.t(AttackPlanner.HOLD_DRAG))
		return
	var was := _pressed
	_pressed = Target.NONE
	if was == Target.NONE:
		return
	get_viewport().set_input_as_handled()
	if t == was and was != Target.PANEL:
		SoundFx.click()
		activate(was)


## Dotknięcie przy otwartym dymku premii (#597): Zmień przełącza generała, reszta dymka nic nie robi, a dotknięcie
## poza dymkiem (także okręgu) tylko go zamyka. Zwraca true, gdy dotknięcie obsłużone.
func _bubble_input(touch: InputEventScreenTouch) -> bool:
	var box := bubble_rect(content_left, generals)
	get_viewport().set_input_as_handled()
	if box.has_point(touch.position):
		var hit := Target.CHANGE if GeneralCard.can_change(generals) \
				and GeneralCard.change_rect(box).has_point(touch.position) else Target.NONE
		if touch.pressed:
			_pressed = hit
			return true
		var was := _pressed
		_pressed = Target.NONE
		if hit != Target.NONE and hit == was:
			SoundFx.click()
			activate(hit)
		return true
	if touch.pressed:
		bubble = false
		_pressed = Target.NONE
		_swallow_release = true
	return true


## Połowa celu dotyku uchwytu w pikselach świata: na ekranie zawsze co najmniej 12×12 px
## logicznych, także przy oddaleniu 0,5×.
func _end_hit_world() -> float:
	var cam := get_viewport().get_camera_2d() as PanZoomCamera
	return AttackPlanner.END_HIT / PanZoomCamera.scale_of(cam.zoom_level) if cam != null else float(AttackPlanner.END_HIT)


## Piksel świata pod punktem ekranu (kamera planu; bez kamery: sam punkt).
func _world_of(screen: Vector2) -> Vector2:
	var cam := get_viewport().get_camera_2d() as PanZoomCamera
	return cam.screen_to_world(screen) if cam != null else screen


func _move_end_preview(screen: Vector2) -> void:
	var world := _world_of(screen)
	var cell := Vector2i((world / TerrainMap.CELL).floor())
	if _drag_hold:
		planner.drag_hold_cell = cell
	else:
		planner.drag_end_cell = cell
	planner.queue_redraw()


func _finish_end_drag(screen: Vector2) -> void:
	var was_hold := _drag_hold
	_drag_end = false
	_drag_hold = false
	_drag_index = -1
	planner.drag_end_cell = AttackPlan.NO_TARGET
	planner.drag_hold_cell = AttackPlan.NO_TARGET
	var o := planner.edit() if planner.bot != null else null
	if o == null:
		planner.queue_redraw()
		return
	var cell := Vector2i((_world_of(screen) / TerrainMap.CELL).floor())
	if was_hold:
		changed.emit(AttackPlanner.set_hold(o, planner.bot, cell, planner.unit_of(o.squad), planner.research, planner.intel))
	else:
		changed.emit(AttackPlanner.set_end(o, planner.bot.grid, cell, planner.intel))
	planner.queue_redraw()


## Działanie przycisku (też z testów).
func activate(t: int) -> void:
	var o := planner.order() if planner != null else null
	if t >= Target.SQUAD:
		picking = false
		var n := t - Target.SQUAD + 1
		planner.selected = planner.tile_squads(planner.wave())[n - 1]
		changed.emit(Lang.t("Oddział %d: %s") % [n, Lang.t(AttackPlanner.HINT)])
		return
	if t >= Target.WAVE:
		picking = false
		var wave := t - Target.WAVE + 1
		first_tile = 0
		planner.selected = planner.wave_span(wave).x
		changed.emit(Lang.t("Fala %d wchodzi z obozu %d") % [wave, 2 if planner.from_second(planner.selected) else 1])
		return
	match t:
		Target.MORE_SQUADS:
			var count := planner.tile_squads(planner.wave()).size()
			first_tile = next_start(count, squads_shown(content_left, content_right, count), first_tile)
			return
		Target.ATTACK:
			attack_requested.emit()
			return
		Target.BACK:
			back_requested.emit()
			return
		Target.GENERAL:
			picking = false
			bubble = not bubble
			return
		Target.CHANGE:
			if generals != null:
				generals.next_attack(commander)
				changed.emit(general_message(generals))
			return
		Target.SIDE1:
			next_first()
			return
		Target.SIDE2:
			next_second()
			return
	if o == null:
		return
	var span := planner.wave_span(planner.wave())
	var units := AttackPlan.units_of(planner.squads)
	match t:
		Target.MANOEUVRE:
			picking = not picking
			pick_page = 0
			hint.emit(Lang.t("Oddział %d: wybierz manewr") % AttackPlan.slots_in(units, span.x, o.squad) if picking else Lang.t(AttackPlanner.HINT))
		Target.START:
			o = planner.edit()
			AttackPlanner.next_start(o, span.y, span.x, units)
			changed.emit(Lang.t("Start: %s") % AttackPlanner.start_text(o, span.x, units))
		Target.RETREAT:
			o = planner.edit()
			o.retreat_percent = AttackPlanner.next_retreat(o.retreat_percent)
			changed.emit(Lang.t("Odwrót: %s") % AttackPlanner.retreat_text(o.retreat_percent))
		Target.CLEAR:
			planner.clear_selected()
			if planner.inherits(planner.selected):
				changed.emit(planner.inherited_text(planner.selected))
				return
			changed.emit(Lang.t(CLEARED_RANGED) if o.manoeuvre == AttackPlan.Manoeuvre.RANGED else Lang.t(CLEARED))


## Strona pierwszego startu na mapie celu: z planu (ADR 0232), a bez wyboru domyślna, z drogi wejścia.
func current_side() -> int:
	if planner == null or planner.bot == null:
		return AttackSide.Side.SOUTH
	if planner.plan != null and planner.plan.side >= 0:
		return planner.plan.side
	return AttackSide.default_side(planner.bot.grid.terrain)


## Strony pierwszego startu do wyboru (ADR 0232): domyślna i odsłonięte zwiadem, bez strony fal 2 i 4; na bocie żadna.
func first_options() -> Array[int]:
	if on_bot or planner == null or planner.plan == null or planner.bot == null:
		return [] as Array[int]
	return AttackSide.first_options(planner.bot.grid.terrain, scouted, planner.plan.side2)


## Czy przycisk fal 1 i 3 jest wyszarzony: na bocie i bez odsłoniętej strony innej niż domyślna.
func first_locked() -> bool:
	return on_bot or planner == null or planner.bot == null \
			or AttackSide.first_options(planner.bot.grid.terrain, scouted, -1).size() < 2


## Strony drugiego startu do wyboru (#834): odsłonięte zwiadem, z lądem, inne niż pierwszy start; na bocie
## i bez fali 2 żadna.
func second_options() -> Array[int]:
	return _open_sides() if planner != null and planner.wave_count() > 1 else ([] as Array[int])


## Strony drugiego startu bez względu na fale.
func _open_sides() -> Array[int]:
	if on_bot or planner == null or planner.plan == null or planner.bot == null:
		return [] as Array[int]
	return AttackSide.second_options(planner.bot.grid.terrain, scouted, current_side())


## Dopasowuje drugi start do pierwszego (#834): strona spoza listy znika, a znaczniki obu startów na mapie planu idą
## za planem.
func fit_sides() -> void:
	if planner == null or planner.plan == null or planner.bot == null:
		return
	if not second_options().has(planner.plan.side2):
		planner.plan.side2 = -1
	planner.bot.spawn = AttackSide.start_cell(planner.bot.grid.terrain, planner.plan.side)
	planner.bot.spawn2 = AttackSide.second_cell(planner.bot.grid.terrain, planner.plan.side2, planner.bot.spawn)


## Notka wyszarzonego drugiego startu: dlaczego nie ma stron do wyboru.
func _side2_note() -> String:
	if on_bot:
		return Lang.t(SIDE_NOTE_BOT)
	return Lang.t(SIDE_NOTE_SCOUT) if _open_sides().is_empty() else Lang.t(SIDE2_NOTE_WAVE)


## Następna strona fal 1 i 3 (ADR 0232): domyślna, strony z listy po kolei i znów domyślna. Bez innej strony tylko notka.
func next_first() -> void:
	if first_locked():
		hint.emit(Lang.t(SIDE_NOTE_BOT if on_bot else SIDE_NOTE_SCOUT))
		return
	var options := first_options()
	if options.size() < 2:
		hint.emit(Lang.t(SIDE_NOTE_TAKEN))
		return
	var side := options[(options.find(current_side()) + 1) % options.size()]
	planner.plan.side = -1 if side == AttackSide.default_side(planner.bot.grid.terrain) else side
	fit_sides()
	changed.emit(first_message(side, planner.wave_count()))


## Pasek po zmianie strony fal 1 i 3, np. „Fale 1 i 3 wejdą z obozu 1: Zachód”.
static func first_message(side: int, waves: int) -> String:
	return Lang.t(SIDE1_WAVES if waves >= 3 else SIDE1_WAVE) % Lang.t(AttackSide.NAMES[side])


## Następny drugi start (#834): brak, strony z listy po kolei i znów brak. Bez stron do wyboru tylko notka. Pasek
## mówi, skąd wejdzie fala 2 (ADR 0171).
func next_second() -> void:
	if planner == null or planner.plan == null or planner.bot == null:
		return
	var options := second_options()
	if options.is_empty():
		hint.emit(_side2_note())
		return
	planner.plan.clear_squad_camps()
	planner.plan.side2 = AttackSide.next_second(options, planner.plan.side2)
	fit_sides()
	changed.emit(second_message(planner.plan.side2, planner.wave_count()))


## Pasek po zmianie drugiego startu, np. „Fala 2 wejdzie z obozu 2: Wschód”.
static func second_message(side2: int, waves: int = 2) -> String:
	if side2 < 0:
		return Lang.t(SIDE2_OFF)
	return Lang.t(SIDE2_WAVES if waves >= 4 else SIDE2_WAVE) % Lang.t(AttackSide.NAMES[side2])


## Czego brakuje oddziałowi wybranemu w planie do manewru `m` (pusty napis: dostępny).
func missing_for(m: int) -> String:
	var o := planner.order()
	if o == null:
		return ""
	return AttackPlan.missing(m, planner.unit_of(o.squad), planner.age, planner.research)


## Następna strona listy manewrów (wiersz „Więcej”), po ostatniej znów pierwsza.
func next_page() -> void:
	var pages := page_count(_all_picks().size())
	pick_page = (pick_page + 1) % pages
	hint.emit(Lang.t("Manewry: strona %d z %d") % [pick_page + 1, pages])
	queue_redraw()


## Wybór manewru `m` z listy (też z testów): dostępny staje się rozkazem i zamyka listę, niedostępny
## zostawia listę otwartą i mówi na pasku, czego brakuje. Osłona (#106) dostaje osłaniany oddział
## (AttackPlanner.next_escort), a jej ponowny wybór przełącza go na kolejny; tak samo Wieża oblężnicza (#458)
## oddział z Wieżą.
func choose(m: int) -> void:
	var o := planner.order()
	if o == null or m < 0 or m >= AttackPlan.MANOEUVRE_NAMES.size():
		return
	var why := missing_for(m)
	if not why.is_empty():
		hint.emit("%s: %s" % [Lang.t(AttackPlan.MANOEUVRE_NAMES[m]), why])
		return
	o = planner.edit()
	if AttackPlan.uses_escort(m):
		var span := planner.wave_span(planner.wave())
		var units := AttackPlan.units_of(planner.squads)
		var was := o.manoeuvre
		var was_escort := o.escort
		o.manoeuvre = m
		if was == m or not AttackPlanner.escort_ok(o, span.y, units, span.x):
			AttackPlanner.next_escort(o, span.y, units, span.x)
		if o.escort == 0:
			o.manoeuvre = was  # rozkaz bez zmian
			o.escort = was_escort
			planner.settle()
			hint.emit(Lang.t("Osłona: potrzebny drugi oddział") if m == AttackPlan.Manoeuvre.COVER \
					else Lang.t("Wieża oblężnicza: potrzebny oddział z Wieżą"))
			return
	else:
		o.escort = 0
	o.manoeuvre = m
	if m != AttackPlan.Manoeuvre.RANGED:
		o.hold = AttackPlan.NO_TARGET  # ręczny postój ma tylko Ostrzał (#730)
	if planner.bot != null and not AttackPlanner.target_fits(m, planner.bot.grid, o.target):
		o.target = AttackPlan.NO_TARGET  # Bombardowanie (#1089) nie bierze donżonu z poprzedniego manewru
	picking = false
	planner.settle(true)
	changed.emit(AttackPlanner.describe(o, planner.wave_span(planner.wave()).x, AttackPlan.units_of(planner.squads))[0])


func _draw() -> void:
	if planner == null:
		return
	var view := get_viewport_rect().size
	for i in COLUMN.size():
		var r := column_button_rect(content_right, i)
		if COLUMN[i] == Target.ATTACK:
			PixelUi.accent_button(self, r, Lang.t(LABELS[i]), PixelUi.theme_age, _pressed == COLUMN[i])
		else:
			Hud.paint_button(self, r, Lang.t(LABELS[i]), _pressed == COLUMN[i], false)
	if not picking:
		_draw_card()
		_draw_sides()
	var o := planner.order()
	var span := planner.wave_span(planner.wave())
	var units := AttackPlan.units_of(planner.squads)
	PixelUi.panel(self, panel_rect(view, content_left, content_right), PixelUi.theme_age)
	if planner.wave_count() > 1:
		for i in planner.wave_count():
			PixelUi.tab(self, tab_rect(view, content_left, content_right, i), tab_label(i), PixelUi.theme_age,
					planner.wave() == i + 1, _pressed == Target.WAVE + i)
	if o != null:
		var info := info_rect(view, content_left, content_right)
		var inherited := planner.inherited_text(o.squad) if planner.inherits(o.squad) else ""
		var title := info_title(o, planner.squads, span.x, inherited)
		PixelFont.draw_text(self, info.position + Vector2(2, 1), title, Palette.INK)
		if inherited.is_empty():
			PixelFont.draw_right(self, info.end.x - 2, info.position.y + 1,
					info_right(o, int(info.size.x) - INFO_GAP - PixelFont.text_width(title), span.x, units), Palette.THATCH[2])
	var tiles := planner.tile_squads(planner.wave())
	var step := squad_step(content_left, content_right, tiles.size())
	var shown := squads_shown(content_left, content_right, tiles.size())
	for i in range(first_tile, mini(first_tile + shown, tiles.size())):
		var squad := tiles[i]
		var sq: Array = planner.squads[squad - 1]
		var state := order_state(planner.plan.order_for(squad) if planner.plan != null else null, planner.squads.size(),
				planner.age, planner.research, units, planner.waves)
		var tile := squad_rect(view, content_left, i - first_tile, step)
		draw_squad_tile(self, tile, int(sq[0]), "%d×%d" % [i + 1, int(sq[1])],
				_pressed == Target.SQUAD + i or planner.selected == squad, state != 0,
				Palette.VALID if state > 0 else Palette.ACCENT)
		if AttackPlan.helper_at(units, squad + 1):
			PixelIcons.draw_unit_badge(self, Vector2(tile.end.x - PixelIcons.SIZE - 1, tile.position.y - 1), units[squad])  # pomocnik (#1343)
	if shown < tiles.size():
		PixelUi.framed_arrow_button(self, more_rect(view, content_right), Vector2i.RIGHT, PixelUi.theme_age, _pressed == Target.MORE_SQUADS)
	if picking:
		_draw_picker()
	elif bubble:
		var box := bubble_rect(content_left, generals)
		GeneralCard.draw_bubble(self, box, GeneralCard.lines(generals, attack_kind_of(generals), Lang.t(NO_GENERAL)),
				GeneralCard.can_change(generals), _pressed == Target.CHANGE)
	if hint_target == Target.ATTACK and not picking:
		TutorialHints.draw_frame(self, column_button_rect(content_right, COLUMN.find(Target.ATTACK)), Time.get_ticks_msec())


## Karta generała (#673, #597): medalion generała z imieniem, a obok na pasku siła ataku, zwiad i łup z ikonami.
func _draw_card() -> void:
	GeneralCard.draw_portrait(self, portrait_rect(content_left), generals, attack_kind_of(generals))
	var w := card_text_w(content_left)
	var lines: Array = [[strength_text(_wave_squads()), -1], [scout_note, UnitTypes.Unit.SCOUT],
			[card_loot(_wave_squads()), UnitTypes.Unit.WAGON]]
	var widest := 0
	for line: Array in lines:
		widest = maxi(widest, PixelFont.text_width(ResearchPanel.fit_text(line[0] as String, w - CARD_ICON_W)))
	draw_lines_backdrop(self, lines_rect(content_left, lines.size(), mini(w, widest + CARD_ICON_W)))
	for k in lines.size():
		var text: String = lines[k][0]
		if text.is_empty():
			continue
		var at := card_line(content_left, k)
		var icon_y := at.y + PixelFont.icon_top(PixelIcons.SIZE)
		if int(lines[k][1]) < 0:
			PixelIcons.draw_menu(self, Vector2(at.x - 1, at.y + PixelFont.icon_top(PixelIcons.MENU_SIZE)), ARMY_ICON)
		else:
			PixelIcons.draw_unit(self, Vector2(at.x, icon_y), int(lines[k][1]))
		PixelFont.draw_text(self, at + Vector2(CARD_ICON_W, 0), ResearchPanel.fit_text(text, w - CARD_ICON_W),
				Palette.INK if k == 0 else Palette.THATCH[2])


## Przyciski stron startu (#834, ADR 0232), wyszarzone bez stron do wyboru.
func _draw_sides() -> void:
	var waves := planner.wave_count()
	_draw_side_button(side_rect(content_left, Target.SIDE1), side1_label(current_side(), waves), first_locked(), Target.SIDE1)
	_draw_side_button(side_rect(content_left, Target.SIDE2), side2_label(planner.plan.side2 if planner.plan != null else -1, waves),
			second_options().is_empty(), Target.SIDE2)


## Jeden przycisk strony: napis i strzałka ▸ w ramce epoki, wyszarzony przy `locked`.
func _draw_side_button(r: Rect2, text: String, locked: bool, target: int) -> void:
	PixelUi.frame(self, r, PixelUi.theme_age, _pressed == target, locked)
	var col: Color = Palette.WOOD[2] if locked else Palette.INK
	var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	PixelFont.draw_text(self, Vector2(r.position.x + SIDE_PAD, text_y), text, col)
	var arrow_y := r.position.y + floorf((r.size.y - SIDE_ARROW.size()) / 2.0)
	PixelUi.mark(self, Vector2(r.end.x - SIDE_PAD - SIDE_ARROW[0].length(), arrow_y), SIDE_ARROW, col)


## Druga linia wiersza niedostępnego manewru: „Niedostępne: …”, gdy jednostka oddziału go nie umie
## (stała niezdolność), inaczej „Wymaga: …” (epoka, badanie).
static func reason_line(m: int, unit: int, why: String) -> String:
	var unit_ok := unit < 0 or AttackPlan.unit_can(m, unit)
	return (Lang.t("Wymaga:") + " " if unit_ok else Lang.t("Niedostępne:") + " ") + why


## Napis wstęgi listy manewrów: „Manewry: 1. Topornik”.
static func picker_title(squad: int, unit: int) -> String:
	return "%s: %d. %s" % [Lang.t(PICK_TITLE), squad, UnitLook.own_short(unit)] if unit >= 0 else Lang.t(PICK_TITLE)


## Lista manewrów w panelu ze wstęgą (#673): każdy manewr w ramce epoki z nazwą i opisem; wybrany
## wciśnięty z ptaszkiem, zablokowany ciemny z kłódką i czerwonym „Wymaga: …”, Więcej z numerem strony.
func _draw_picker() -> void:
	var o := planner.order()
	if o == null:
		return
	var theme := PixelUi.theme_age
	var picks := _picks()
	var box := picker_box(content_left, content_right, picks.size())
	var unit := planner.unit_of(o.squad)
	PixelUi.panel(self, box, theme)
	PixelUi.ribbon(self, box, picker_title(AttackPlan.local_number(planner.waves, o.squad, AttackPlan.units_of(planner.squads)), unit), theme)
	var pages := page_count(_all_picks().size())
	for row in picks.size():
		var m := picks[row]
		var r := pick_rect(content_right, content_left, row)
		var pressed := _pressed == Target.PICK + row
		if m == MORE:
			draw_more_row(self, r, pick_page, pages, pressed)
			continue
		var why := missing_for(m)
		var locked := not why.is_empty()
		draw_pick_row(self, r, Lang.t(AttackPlan.MANOEUVRE_NAMES[m]),
				Lang.t(AttackPlan.MANOEUVRE_DESC[m]) if not locked else reason_line(m, unit, why), o.manoeuvre == m, locked, pressed)


## Wiersz „Więcej” listy wyboru (#106) ze stroną `page` (od 0) z `pages`; też na liście zadań obrony (#731).
static func draw_more_row(ci: CanvasItem, r: Rect2, page: int, pages: int, pressed: bool) -> void:
	var at := r.position + Vector2(PICK_IN, 2)
	PixelUi.frame(ci, r, PixelUi.theme_age, pressed)
	PixelFont.draw_text(ci, at, Lang.t(MORE_LABEL), Palette.INK)
	PixelFont.draw_text(ci, at + Vector2(0, PixelFont.LINE), Lang.t("strona %d z %d") % [page + 1, pages], Palette.THATCH[2])


## Wiersz listy wyboru (manewry, zadania obrony #731) w ramce epoki: nazwa `title` i pod nią `line` (opis albo
## powód blokady). Wybrany (`chosen`) wciśnięty z ptaszkiem, zablokowany ciemny z kłódką i czerwoną drugą linią.
static func draw_pick_row(ci: CanvasItem, r: Rect2, title: String, line: String, chosen: bool, locked: bool,
		pressed: bool) -> void:
	var at := r.position + Vector2(PICK_IN, 2)
	PixelUi.frame(ci, r, PixelUi.theme_age, chosen or pressed, locked and not pressed)
	var mark_x := r.end.x - PICK_IN - PixelIcons.RES_SIZE
	var mark_y := r.position.y + floorf((r.size.y - PixelIcons.RES_SIZE) / 2.0)
	if locked:
		PixelIcons.draw_lock(ci, Vector2(mark_x, mark_y))
	elif chosen:
		draw_check(ci, Vector2(mark_x, mark_y + 1))
	var text_w := int(mark_x - at.x) - 2
	PixelFont.draw_text(ci, at, ResearchPanel.fit_text(title, text_w), Palette.WOOD[2] if locked else Palette.INK)
	PixelFont.draw_text(ci, at + Vector2(0, PixelFont.LINE), ResearchPanel.fit_text(line, text_w),
			Palette.ACCENT if locked else Palette.THATCH[2])


## Ptaszek wybranego manewru: 7×5 px w kolorze VALID.
const CHECK_ROWS: Array[String] = ["......X", ".....X.", "X...X..", ".X.X...", "..X...."]


static func draw_check(ci: CanvasItem, at: Vector2) -> void:
	for y in CHECK_ROWS.size():
		for x in CHECK_ROWS[y].length():
			if CHECK_ROWS[y][x] == "X":
				ci.draw_rect(Rect2(at.x + x, at.y + y, 1, 1), Palette.VALID)
