class_name RecruitPanel
extends Node2D
## Ekran Wojsko (#89) na całą mapę, między górnym a dolnym paskiem HUD. Działa w dwóch trybach:
## - globalnym (przycisk Wojsko w HUD): wszystkie jednostki MVP, a Szkol wybiera budynek danego
##   rodzaju z najkrótszą kolejką,
## - budynku (przycisk Szkol na karcie budynku rekrutacji): tylko jednostki tego budynku.
## U góry stan armii, globalny limit miejsc i utrzymanie w żywności względem produkcji Ży (#214), pod spodem kafelki
## jednostek (ikona klasy, nazwa, liczba w armii i w szkoleniu). Lista pokazuje najpierw jednostki, które
## da się szkolić (#376); zablokowana jednostka, którą gracz ma w armii albo w szkoleniu, zostaje
## przygaszona. Na końcu stoją przygaszone jednostki z bieżącej epoki, którym brakuje widocznej
## w drzewku technologii albo budynku (#503): stan w szczegółach mówi, co zbadać lub postawić. Dotknięcie kafelka pokazuje szczegóły: koszt z utrzymaniem, brakujące towary
## z budynkiem, który je robi, szkolenie, a w ostatnim rzędzie wybór oddziału: Nowy albo istniejący
## oddział tego rodzaju z zajętymi miejscami (pełne, poza wybranym, są przygaszone). Gdy oddziały tego rodzaju razem mieszczą się
## w rozmiarze oddziału, na końcu rzędu stoi Połącz (Recruitment.merge, żywność za każdy wchłonięty oddział;
## bez niej przycisk jest przygaszony, a dotknięcie mówi koszt). Obok stoi Podziel (Recruitment.split, #1299, za darmo):
## dzieli na pół wybrany oddział, a gdy żaden z co najmniej 2 jednostkami nie jest wybrany, największy oddział tego rodzaju.
## Przed nimi stoi Rozwiąż (Recruitment.disband, ADR 0253): po potwierdzeniu odsyła na zawsze jednostki wybranego oddziału,
## bez zwrotu kosztu; bez wybranego oddziału jest przygaszony. Dlatego da się wybrać też pełny oddział.
## Przycisk Opis przełącza szczegóły: koszt → opis jednostki → produkcja cywilna (postawieni
## wytwórcy: chata drwala, drzewcarz i inni) → zapas zbrojowni (towary do jednostek) → koszt.
## Dolne przyciski są mniejsze niż w reszcie HUD-u, a między nimi stoi pasek zapasu zbrojowni:
## ikona towaru i liczba sztuk (dotknięcie pokazuje zapas z nazwami w szczegółach).

signal train_requested(unit: int, squad_id: int)
## Dotknięto Połącz: łączenie oddziałów rodzaju `unit` (Recruitment.merge).
signal merge_requested(unit: int)
## Dotknięto Podziel: podział oddziału rodzaju `unit`, najpierw `squad_id` (Recruitment.split).
signal split_requested(unit: int, squad_id: int)
## Potwierdzono Rozwiąż dla oddziału `squad_id` albo dotknięto go bez wybranego oddziału (Recruitment.NEW_SQUAD).
signal disband_requested(unit: int, squad_id: int)
signal closed
## Dotknięto licznika armii w tytule (okienko z limitem, InfoText.army).
signal limit_pressed

enum Target { NONE = -1, CLOSE = 1, TRAIN = 2, INFO = 3, LIMIT = 4, STOCK = 5, MERGE = 6, SPLIT = 7, DISBAND = 8, CONFIRM = 9, BACK = 10,
		TILE = 200, SQUAD = 300, ERA = 400 }
## Tryb szczegółów pod kafelkami: koszt, opis, produkcja cywilna albo zapas zbrojowni.
enum DetailMode { COST, INFO, PRODUCTION, STOCK }

const TITLE_Y := Hud.BAR_H + 3
const GRID_Y := TITLE_Y + 11
const TILE_COLS := 3
const TILE_H := 12
const GAP := 2
## Odstęp między rzędami kafelków (1 px, żeby szczegóły miały 4 linie).
const ROW_GAP := 1
const MAX_ROWS := 5
## Szczegóły pod kafelkami i listwą (#673): 4 px przerwy na listwę oddzielającą je od kafelków.
const DETAIL_Y := GRID_Y + MAX_ROWS * (TILE_H + ROW_GAP) + 4
## Linie szczegółów między kafelkami a rzędem oddziałów: nazwa i stan, koszt, braki (do 2 linii).
const DETAIL_LINES := 4
## Braki towarów (albo szkolenie) dostają najwyżej tyle linii.
const EXTRA_LINES := 2
## Linie szczegółów co 9 px (#673), żeby kafelki, szczegóły i oddziały zmieściły się w jednym panelu w ramce.
const LINE_STEP := PixelFont.LINE + 1
## Rząd wyboru oddziału na pełnej szerokości treści, tuż nad przyciskami Szkol i Zamknij (review #156:
## w rzędzie przycisków na wąskim ekranie mieściły się tylko dwa miejsca).
const SQUAD_Y := DETAIL_Y + DETAIL_LINES * LINE_STEP
const SQUAD_W := 40
const SQUAD_H := 12
## Panel w ramce epoki wokół kafelków, szczegółów i oddziałów (#673) wychodzi o PANEL_OUT px poza treść.
const PANEL_OUT := 4
## Rząd kosztu (#673): „Koszt:”, potem ikona i „masz/trzeba” każdego surowca i towaru, przerwa REQ_GAP.
const REQ_LABEL := "Koszt:"
const REQ_GAP := 6
## Kłódka zamiast licznika na kafelku jednostki, której nie da się szkolić (#673).
const LOCK_IN := 3
## Licznik na kafelku jednostki: odstęp od prawej krawędzi, z dala od ciemnej listwy ramki (#673).
const COUNT_IN := 4
## Początek miejsca na nazwę na kafelku jednostki: za ikoną klasy (2 px odstępu, ikona 5 px, 2 px przerwy).
const TILE_NAME_IN := 9
## Wcięcie tekstu szczegółów od granicy treści, z dala od ramki panelu (#673).
const TEXT_IN := 3
const NEW_SQUAD_LABEL := "Nowy"
const MERGE_LABEL := "Połącz"
const SPLIT_LABEL := "Podziel"
const DISBAND_LABEL := "Rozwiąż"
const BACK_LABEL := "Wróć"
## Ekran potwierdzenia Rozwiąż: pytanie, kto odchodzi, skutek i (gdy trwa) szkolenie do tego oddziału.
const CONFIRM_TITLE := "Rozwiązać oddział %s?"
const CONFIRM_LINES: Array[String] = ["Odejdzie na zawsze: %s (%s).", "Koszt szkolenia nie wraca."]
const CONFIRM_TRAINING := "Jednostki w szkoleniu zostają w kolejce."
const CONFIRM_Y := 60
## Dolne przyciski (Koszt/Opis, Szkol, Zamknij): mniejsze niż Hud.BUTTON_SIZE, żeby między nimi
## zmieścił się pasek zapasu; wciąż ponad minimum 12×12 px z CLAUDE.md.
const BUTTON_SIZE := Vector2(40, 12)
const BUTTON_GAP := 3
## Pasek zapasu zbrojowni: 2 rzędy po linii fontu, komórka to ikona 5 px, 1 px odstępu,
## liczba do 3 cyfr (11 px) i 1 px przerwy: przy 320 px mieści 9 kolumn, czyli 18 towarów jednostek (#466).
const STOCK_ROWS := 2
const STOCK_CELL_W := 18
const STOCK_GAP := 1
const TRAIN_LABEL := "Szkol"
const INFO_LABEL := "Opis"
const COST_LABEL := "Koszt"
const PROD_LABEL := "Prod."
const PROD_TITLE := "Produkcja cywilna"
const PROD_STATE := "wytwórcy"
const PROD_EMPTY := "Brak wytwórców. Postaw Chatę rębacza lub Drzewcarza (Buduj)."
const STOCK_LABEL := "Zapas"
const STOCK_TITLE := "Zbrojownia"
const STOCK_STATE := "zapas"
const STOCK_EMPTY := "Pusto. Wyprodukuj broń i zbroję u wytwórców (Buduj)."
## Ostrzeżenia przy zerowym zapasie amunicji (#504): obrońca strzela wtedy 2× wolniej.
const NO_ARROWS_WARNING := "Brak strzał: wieże i łucznicy 2× wolniej"
const NO_BOLTS_WARNING := "Brak bełtów: kusznicy 2× wolniej"
## Od tej epoki (indeks Ages, III) zbrojownia ostrzega też o bełtach Kusznika.
const BOLT_AGE := 2
const NO_AMMO_WARNING := "Brak strzał i bełtów: ostrzał 2× wolniej"
const CLOSE_LABEL := "Zamknij"
## Zakładki epok w widoku wszystkich jednostek (#105): po jednej na każdą osiągniętą epokę, przy prawej krawędzi
## wiersza tytułu, każda ERA_TAB_W×12 px (cel dotyku ≥ 12×12).
const ERA_LABELS: Array[String] = ["I", "II", "III", "IV", "V", "VI"]
const ERA_TAB_W := 14
## Napis zamiast kafelków, gdy nie da się szkolić żadnej jednostki (#376).
const EMPTY_TEXT := "Brak jednostek do szkolenia. Zbadaj technologię lub postaw budynek."

var recruitment: Recruitment
var grid: BuildGrid
var economy: Economy
var goods: Goods
var research: Research
var age := 0
var selected := 0
## Oddział, do którego trafi następna jednostka (Recruitment.NEW_SQUAD = nowy).
var target_squad := Recruitment.NEW_SQUAD
## Zwraca oddziały garnizonu Dworu (DefensePlan.garrison_ids, ustawia main): łączą się tylko między sobą
## (Recruitment.merge). Bez niej żaden oddział nie jest w garnizonie.
var garrison_ids := Callable()
## Czy trwa premia za zaopatrzenie armii (#1376): () -> bool z main, bo panel nie ma zegara gry.
var supplied := Callable()
## Co pokazują szczegóły: koszt, opis, produkcję cywilną albo zapas zbrojowni.
var detail_mode := DetailMode.COST
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET
## Element do podświetlenia przez mini-samouczek (#251): TRAIN, CLOSE, kafelek TILE + i albo NONE.
var hint_target: int = Target.NONE

var _pressed: int = Target.NONE
## Oddział na ekranie potwierdzenia Rozwiąż albo Recruitment.NEW_SQUAD, gdy ekranu nie ma.
var _confirm_squad := Recruitment.NEW_SQUAD
## Wybrana zakładka epoki w widoku wszystkich jednostek (0 = epoka I); przy otwarciu bieżąca epoka.
var era_tab := 0


## Otwiera ekran wszystkich jednostek na zakładce bieżącej epoki.
func open() -> void:
	visible = true
	_pressed = Target.NONE
	detail_mode = DetailMode.COST
	era_tab = era_count(age) - 1
	var list := units()
	if not list.has(selected) and not list.is_empty():
		selected = list[0]
	select(selected)


## Otwiera ekran na zakładce epoki jednostki `unit` z nią zaznaczoną (Kwatera weteranów z karty Donżonu, #817).
## Jednostka spoza listy (np. z późniejszej epoki, -1) zostawia zakładkę bieżącej epoki i jej pierwszą jednostkę.
func open_unit(unit: int) -> void:
	open()
	if unit < 0 or UnitTypes.age(unit) >= era_count(age):
		return
	era_tab = UnitTypes.age(unit)
	var list := units()
	if list.has(unit):
		select(unit)
	elif not list.is_empty():
		select(list[0])


## Wybiera jednostkę i domyślny oddział: pierwszy jej oddział z wolnym miejscem albo nowy.
func select(unit: int) -> void:
	selected = unit
	target_squad = recruitment.default_squad(unit)
	_confirm_squad = Recruitment.NEW_SQUAD


func close() -> void:
	visible = false
	closed.emit()


## Widoczne jednostki epoki z wybranej zakładki (#105), w kolejności units_for (Chłop i inne
## ERA_I_ONLY na początku).
func units() -> Array[int]:
	var list := units_for(-1) if recruitment == null else visible_units(-1, recruitment, grid, research, age)
	return of_era(list, clampi(era_tab, 0, era_count(age) - 1))


## Jednostki z `list` z epoki `era` (UnitTypes.age), w tej samej kolejności.
static func of_era(list: Array[int], era: int) -> Array[int]:
	var out: Array[int] = []
	for unit in list:
		if UnitTypes.age(unit) == era:
			out.append(unit)
	return out


## Ile zakładek epok ma widok wszystkich jednostek w epoce `current_age`: każda osiągnięta epoka, w której są
## jednostki (co najmniej jedna zakładka).
static func era_count(current_age: int) -> int:
	var top := 0
	for unit in UnitTypes.count():
		top = maxi(top, UnitTypes.age(unit))
	return clampi(current_age, 0, top) + 1


## Zakładki epok przy prawej krawędzi wiersza tytułu, od epoki I.
static func era_rects(right: float, count: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var x := right - count * ERA_TAB_W - (count - 1) * GAP
	for i in count:
		out.append(Rect2(x + i * (ERA_TAB_W + GAP), TITLE_Y - 2, ERA_TAB_W, 12))
	return out


## Jednostki z units_for(kind), które da się teraz szkolić, i zablokowane, które gracz ma w armii
## albo w szkoleniu (#376). Bez technologii, budynku, w złej epoce i bez wojska odpadają.
static func trainable_units(kind: int, r: Recruitment, g: BuildGrid, res: Research, current_age: int) -> Array[int]:
	var out: Array[int] = []
	for unit: int in units_for(kind):
		if r.availability(unit, g, res, current_age) == Recruitment.Result.OK \
				or r.army_of(unit) > 0 or r.in_training(unit) > 0:
			out.append(unit)
	return out


## Lista Wojsko: trainable_units, a za nimi zablokowane jednostki z bieżącej epoki, którym brakuje
## technologii widocznej w drzewku (Research.is_visible) albo budynku (#503). Jednostki z późniejszej
## epoki i z ukrytą technologią zostają ukryte.
static func visible_units(kind: int, r: Recruitment, g: BuildGrid, res: Research, current_age: int) -> Array[int]:
	var out := trainable_units(kind, r, g, res, current_age)
	for unit: int in units_for(kind):
		if not out.has(unit) and is_hinted(unit, r, g, res, current_age):
			out.append(unit)
	return out


## Czy zablokowaną jednostkę podpowiadać na liście (#503): brakuje jej tylko technologii, którą
## gracz widzi w drzewku, albo budynku rekrutacji.
static func is_hinted(unit: int, r: Recruitment, g: BuildGrid, res: Research, current_age: int) -> bool:
	match r.availability(unit, g, res, current_age):
		Recruitment.Result.NEEDS_TECH:
			return res != null and res.is_visible(UnitTypes.required_tech(unit), current_age)
		Recruitment.Result.NO_BUILDING:
			var tech := UnitTypes.required_tech(unit)
			return tech.is_empty() or (res != null and res.is_visible(tech, current_age))
	return false


## Czy budynek rodzaju `kind` ma teraz kogo szkolić (karta pokazuje wtedy Szkol, #376).
static func recruits_now(kind: int, r: Recruitment, g: BuildGrid, res: Research, current_age: int) -> bool:
	return not trainable_units(kind, r, g, res, current_age).is_empty()


## Jednostki do szkolenia w budynku `kind` (wszystkie przy -1). Jednostki epoki I bez wymagań
## (Chłop) stoją na początku listy, bo od nich zaczyna się gra. Następca z ewolucji (ADR 0038) stoi
## zaraz za starszą jednostką, a starszą da się dalej szkolić (#663, ADR 0062).
static func units_for(kind: int) -> Array[int]:
	var out: Array[int] = []
	for unit: int in UnitTypes.ERA_I_ONLY:
		if kind < 0 or UnitTypes.building(unit) == kind:
			out.append(unit)
	for unit in UnitTypes.count():
		if UnitTypes.ERA_I_ONLY.has(unit) or UnitTypes.predecessor(unit) >= 0:
			continue
		var next := unit
		while next >= 0:
			if kind < 0 or UnitTypes.building(next) == kind:
				out.append(next)
			next = UnitTypes.successor(next)
	return out


## Czy budynek rodzaju `kind` szkoli jakąkolwiek jednostkę (karta pokazuje wtedy Szkol).
static func recruits(kind: int) -> bool:
	return not units_for(kind).is_empty()


func _process(_delta: float) -> void:
	if not visible:
		return
	# lista zmienia się w trakcie (badanie, budynek, epoka): wybór przechodzi na pierwszą widoczną
	var list := units()
	if not list.has(selected) and not list.is_empty():
		select(list[0])
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()


# --- Układ -----------------------------------------------------------------------------------

static func tile_rects(left: float, right: float, count: int) -> Array[Rect2]:
	var cols := tile_cols(count)
	var w := floorf((right - left - (cols - 1) * GAP) / cols)
	var out: Array[Rect2] = []
	for i in count:
		@warning_ignore("integer_division")
		var row := i / cols
		out.append(Rect2(left + (i % cols) * (w + GAP), GRID_Y + row * (TILE_H + ROW_GAP), w, TILE_H))
	return out


## Kolumny kafelków: TILE_COLS, a gdy tyle kolumn nie mieści `count` jednostek w MAX_ROWS rzędach
## (widok globalny z Wozem, #235), o jedną więcej.
static func tile_cols(count: int) -> int:
	return TILE_COLS if count <= TILE_COLS * MAX_ROWS else TILE_COLS + 1


## Licznik na kafelku: wyszkoleni i „+szkoleni”, ale bez „+szkoleni”, gdy z nazwą nie zmieści się
## w `room` px (wąskie kafelki widoku globalnego).
static func tile_count_text(army: int, training: int, name_w: int, room: int) -> String:
	var count := "%d" % army
	var full := count + ("+%d" % training if training > 0 else "")
	return full if name_w + 2 + PixelFont.text_width(full) <= room else count


## Panel w ramce epoki: od kafelków (z ramką nad nimi) do rzędu oddziałów, nad paskiem zapasu i przyciskami.
static func panel_rect(left: float, right: float) -> Rect2:
	var top := GRID_Y - PixelUi.PANEL_BORDER
	return Rect2(left - PANEL_OUT, top, right - left + 2 * PANEL_OUT, SQUAD_Y + SQUAD_H + 1 + PixelUi.PANEL_BORDER - top)


## Pozycje rzędu kosztu: [czy surowiec, surowiec albo towar, masz, trzeba], najpierw surowce, potem towary
## (towary w zamku epoki `castle_age`, UnitTypes.goods_cost).
static func requirement_items(unit: int, e: Economy, g: Goods, castle_age: int = 0) -> Array:
	var out: Array = []
	var res_cost := UnitTypes.resource_cost(unit)
	for res: int in res_cost:
		out.append([true, res, e.amounts[res] if e != null and res < e.amounts.size() else 0, int(res_cost[res])])
	var goods_cost := UnitTypes.goods_cost(unit, castle_age)
	for good: int in goods_cost:
		out.append([false, good, g.amounts[good] if g != null and good < g.amounts.size() else 0, int(goods_cost[good])])
	return out


## Napis pozycji kosztu: „masz/trzeba”, przy towarze z nazwą („0/1 Włócznia”), gdy `named`; surowiec ma tylko ikonę.
static func requirement_text(item: Array, named: bool = true) -> String:
	var text := "%d/%d" % [int(item[2]), int(item[3])]
	return text if item[0] or not named else "%s %s" % [text, Lang.t(GoodsConfig.NAMES[int(item[1])])]


static func requirement_width(item: Array, named: bool = true) -> int:
	var icon := PixelIcons.RES_SIZE if item[0] else PixelIcons.SIZE
	return icon + 1 + PixelFont.text_width(requirement_text(item, named))


## Szerokość rzędu kosztu z napisem REQ_LABEL.
static func requirement_row_width(items: Array, named: bool) -> int:
	var w := PixelFont.text_width(Lang.t(REQ_LABEL))
	for item: Array in items:
		w += REQ_GAP + requirement_width(item, named)
	return w


## Czy rząd kosztu mieści nazwy towarów w `width` px; inaczej towary mają same ikony i liczby (nazwy braków
## i tak stoją w linii „Brak:”).
static func requirement_named(items: Array, width: int) -> bool:
	return requirement_row_width(items, true) <= width


## Miejsca w rzędzie wyboru oddziału na całej szerokości treści: pierwsze to Nowy, dalej istniejące
## oddziały. Z `merge` koniec rzędu zajmuje Połącz (merge_rect), ze `split` przed nim Podziel (split_rect),
## a z `disband` przed nimi Rozwiąż (disband_rect).
static func squad_rects(left: float, right: float, count: int, merge: bool = false, split: bool = false,
		disband: bool = false) -> Array[Rect2]:
	if disband:
		right = disband_rect(right, merge, split).position.x - GAP
	elif split:
		right = split_rect(right, merge).position.x - GAP
	elif merge:
		right = merge_rect(right).position.x - GAP
	var fit := int((right - left + GAP) / (SQUAD_W + GAP))
	var out: Array[Rect2] = []
	for i in mini(count, fit):
		out.append(Rect2(left + i * (SQUAD_W + GAP), SQUAD_Y, SQUAD_W, SQUAD_H))
	return out


## Przycisk Połącz na prawym końcu rzędu oddziałów.
static func merge_rect(right: float) -> Rect2:
	return Rect2(right - SQUAD_W, SQUAD_Y, SQUAD_W, SQUAD_H)


## Przycisk Podziel: na prawym końcu rzędu oddziałów albo, z Połącz (`merge`), tuż przed nim.
static func split_rect(right: float, merge: bool) -> Rect2:
	return merge_rect(merge_rect(right).position.x - GAP if merge else right)


## Przycisk Rozwiąż: przed Połącz (`merge`) i Podziel (`split`), a bez nich na prawym końcu rzędu oddziałów.
static func disband_rect(right: float, merge: bool, split: bool) -> Rect2:
	return merge_rect(split_rect(right, merge).position.x - GAP) if split else split_rect(right, merge)


## Przyciski ekranu potwierdzenia, wyśrodkowane pod tekstem: Rozwiąż (lewy) i Wróć (prawy).
static func confirm_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(floorf(view.x / 2.0) - GAP - Hud.BUTTON_SIZE.x, CONFIRM_Y + 5 * PixelFont.LINE), Hud.BUTTON_SIZE)


static func back_rect(view: Vector2) -> Rect2:
	return Rect2(confirm_rect(view).position + Vector2(Hud.BUTTON_SIZE.x + 2 * GAP, 0), Hud.BUTTON_SIZE)


## Cel dotyku na ekranie potwierdzenia; reszta ekranu nie reaguje.
static func confirm_target_at(p: Vector2, view: Vector2) -> int:
	if confirm_rect(view).has_point(p):
		return Target.CONFIRM
	return Target.BACK if back_rect(view).has_point(p) else Target.NONE


## Linie ekranu potwierdzenia rozwiązania oddziału `id`.
static func confirm_texts(r: Recruitment, id: int) -> Array[String]:
	var s := r.squad(id)
	if s == null:
		return [] as Array[String]
	var out: Array[String] = [Lang.t(CONFIRM_TITLE) % squad_label(r, s.unit, id),
			Lang.t(CONFIRM_LINES[0]) % [UnitLook.own_short(s.unit), RecruitmentConfig.count_text(s.unit, s.count)],
			Lang.t(CONFIRM_LINES[1])]
	if r.pending_for(id) > 0:
		out.append(Lang.t(CONFIRM_TRAINING))
	return out


## Linie szczegółów jednostki, już zawinięte do `width` px: [tekst, kolor]. Nazwa i stan dzielą
## pierwszą linię, gdy się mieszczą; inaczej stan idzie do drugiej. Koszt i braki zawijają się
## po słowach, a całość mieści się w DETAIL_LINES.
static func detail_lines(name: String, state: String, cost: String, extra: String, extra_col: Color,
		width: int, max_lines: int = DETAIL_LINES) -> Array:
	var out: Array = []
	if PixelFont.text_width(name) + 6 + PixelFont.text_width(state) <= width:
		out.append([name, Palette.INK, state])
	else:
		for l in PixelFont.wrap(name, width, 1):
			out.append([l, Palette.INK, ""])
		out.append([PixelFont.wrap(state, width, 1)[0] if not state.is_empty() else "", Palette.THATCH[2], ""])
	var room := max_lines - out.size()
	var extra_lines := PixelFont.wrap(extra, width) if not extra.is_empty() else PackedStringArray()
	# braki mają pierwszeństwo (do EXTRA_LINES linii), koszt dostaje resztę, ale co najmniej jedną
	var cost_room := maxi(1, room - mini(extra_lines.size(), EXTRA_LINES))
	for l in PixelFont.wrap(cost, width, cost_room):
		out.append([l, Palette.INK, ""])
	room = mini(max_lines - out.size(), EXTRA_LINES)
	if room > 0 and not extra.is_empty():
		for l in PixelFont.wrap(extra, width, room):
			out.append([l, extra_col, ""])
	return out


## Czas szkolenia i utrzymanie jednej jednostki: żywność na godzinę, a przy machinie także złoto na dobę (#535).
## `supplied`: trwa premia za zaopatrzenie armii (#1376).
static func time_upkeep_text(unit: int, ruler: String = "", research: Research = null, supplied: bool = false) -> String:
	var time := Hud.time_text(ArmySupply.train_ms(Rulers.train_ms(
			RecruitmentConfig.supplied_ms(RecruitmentConfig.train_ms(unit, 1), research), ruler), supplied))
	var gold := SiegeUpkeep.rate(unit)
	if gold > 0:
		return Lang.t("%s, utrzym. %d Ży/h, %d Zł/24 h") % [time, UnitTypes.upkeep(unit), gold]
	return Lang.t("%s, utrzym. %d Ży/h") % [time, UnitTypes.upkeep(unit)]


## Oddziały do wyboru dla jednostki: NEW_SQUAD, a za nim jej oddziały w kolejności założenia. Jednostka spoza armii (#642)
## nie ma wyboru: trafia do swojego jedynego oddziału.
static func squad_options(r: Recruitment, unit: int) -> Array[int]:
	if UnitTypes.is_support(unit):
		return [] as Array[int]
	var out: Array[int] = [Recruitment.NEW_SQUAD]
	for sq in r.squads_of(unit):
		out.append(sq.id)
	return out


## Napis na miejscu oddziału, np. „Nowy” albo „2: 7/10” (numer oddziału tego rodzaju,
## jednostki wyszkolone i w szkoleniu, rozmiar oddziału).
static func squad_label(r: Recruitment, unit: int, squad_id: int) -> String:
	if squad_id == Recruitment.NEW_SQUAD:
		return Lang.t(NEW_SQUAD_LABEL)
	var list := r.squads_of(unit)
	for i in list.size():
		if list[i].id == squad_id:
			return "%d: %d/%d" % [i + 1, list[i].count + r.pending_for(squad_id), RecruitmentConfig.squad_size(unit)]
	return "?"


## Napis w miejscu rzędu oddziałów jednostki spoza armii (#642): ile jest wyszkolonych i że limit armii jej nie liczy.
static func support_text(r: Recruitment, unit: int) -> String:
	return Lang.t("Masz %d z %d. Jeden jedzie z atakiem, poza limitem armii.") % [r.army_of(unit), RecruitmentConfig.MAX_TENTS]


## Górna krawędź dolnych przycisków: dolny brzeg w tym samym miejscu co przyciski HUD-u.
static func button_y(view: Vector2) -> float:
	return view.y - Hud.BAR_H - BUTTON_SIZE.y - 4


static func train_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(Vector2(right - 2 * BUTTON_SIZE.x - BUTTON_GAP, button_y(view)), BUTTON_SIZE)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(Vector2(right - BUTTON_SIZE.x, button_y(view)), BUTTON_SIZE)


## Przycisk Opis/Prod./Zapas/Koszt w dolnym rzędzie przy lewej granicy treści: przełącza
## szczegóły między kosztem, opisem, produkcją cywilną i zapasem zbrojowni.
static func info_rect(view: Vector2, left: float) -> Rect2:
	return Rect2(Vector2(left, button_y(view)), BUTTON_SIZE)


## Pasek zapasu zbrojowni między przyciskiem trybu a Szkol: dwa rzędy po linii fontu, dolny
## kończy się z przyciskami. Pusty (bez pola), gdy na wąskim ekranie nie ma miejsca.
static func stock_rect(view: Vector2, left: float, right: float) -> Rect2:
	var x := info_rect(view, left).end.x + BUTTON_GAP
	var w := train_rect(view, right).position.x - BUTTON_GAP - x
	var h := STOCK_ROWS * PixelFont.LINE
	if w < STOCK_CELL_W:
		return Rect2()
	return Rect2(x, button_y(view) + BUTTON_SIZE.y - h, w, h)


## Liczba sztuk na pasku: do 3 cyfr, od tysiąca w tysiącach („1k”; zbrojownia mieści 1000).
static func stock_count_text(amount: int) -> String:
	if amount >= 1000:
		@warning_ignore("integer_division")
		return "%dk" % (amount / 1000)
	return "%d" % amount


## Kolor liczby na pasku: brak dla wybranej jednostki, pełny towar jak pełny magazyn na górnym pasku, pusty przygaszony.
static func stock_color(g: Goods, good: int, missing: Dictionary) -> Color:
	if missing.has(good):
		return Palette.ACCENT
	if g.is_full(good):
		return Palette.THATCH[2]
	return Palette.INK if g.amounts[good] > 0 else Palette.WOOD[2]


## Towary na pasku zapasu, który mieści `cells` komórek: wszystkie towary jednostek w stałej
## kolejności. Gdy się nie mieszczą, miejsce dostają najpierw towary z `missing` (brakujące
## wybranej jednostce), potem te, które leżą w zbrojowni, a na końcu reszta; wybrane stoją
## w stałej kolejności GoodsConfig (review #234).
static func stock_strip(g: Goods, cells: int, missing: Dictionary = {}) -> Array[int]:
	var all := unit_goods()
	if all.size() <= cells:
		return all
	var picked := {}
	for tier in 3:
		for good in all:
			if picked.size() >= cells:
				break
			var stocked := g != null and good < g.amounts.size() and g.amounts[good] > 0
			var take := missing.has(good) if tier == 0 else (stocked if tier == 1 else true)
			if take:
				picked[good] = true
	var out: Array[int] = []
	for good in all:
		if picked.has(good):
			out.append(good)
	return out


## Pozycje komórek paska zapasu (lewy górny róg linii), wierszami od lewej; zajęte kolumny stoją
## na środku paska (w całych pikselach).
static func stock_cells(r: Rect2, count: int) -> Array[Vector2]:
	var cols := int((r.size.x + STOCK_GAP) / STOCK_CELL_W) if r.has_area() else 0
	var out: Array[Vector2] = []
	var n := mini(count, cols * STOCK_ROWS)
	if n == 0:
		return out
	@warning_ignore("integer_division")
	var used := mini(cols, (n + STOCK_ROWS - 1) / STOCK_ROWS)
	var x0 := r.position.x + floorf((r.size.x - (used * STOCK_CELL_W - STOCK_GAP)) / 2.0)
	for i in n:
		@warning_ignore("integer_division")
		out.append(Vector2(x0 + (i % used) * STOCK_CELL_W, r.position.y + (i / used) * PixelFont.LINE))
	return out


## Napis na przycisku trybu szczegółów: następny tryb (Koszt → Opis → Prod. → Zapas → Koszt).
static func mode_button_label(mode: int) -> String:
	match mode:
		DetailMode.COST:
			return Lang.t(INFO_LABEL)
		DetailMode.INFO:
			return Lang.t(PROD_LABEL)
		DetailMode.PRODUCTION:
			return Lang.t(STOCK_LABEL)
		_:
			return Lang.t(COST_LABEL)


## Linie opisu jednostki [tekst, kolor, tekst z prawej] pod linią nazwy: rola (zawinięta) i przewagi.
static func info_lines(unit: int, width: int, room: int) -> Array:
	var out: Array = []
	var counters := PixelFont.wrap(UnitTypes.counters_text(unit), width, 2)
	for l in PixelFont.wrap(Lang.t(UnitTypes.ROLES[unit]), width, maxi(1, room - counters.size())):
		out.append([l, Palette.THATCH[2], ""])
	for l in counters:
		if out.size() < room:
			out.append([l, Palette.INK, ""])
	return out


## Licznik armii w tytule jako cel dotyku: lewa połowa wiersza tytułu, 12 px wysokości.
static func limit_rect(left: float, right: float) -> Rect2:
	return Rect2(left, TITLE_Y - 2, floorf((right - left) / 2.0), 12)


## Tytuł ekranu z licznikiem armii i utrzymaniem w żywności (#214), np. „♞ 180 (12/12) Ży 12/20 (?)” z ikoną rycerza:
## ludzie wyszkoleni i w szkoleniu (#862), w nawiasie zajęte miejsca względem limitu i utrzymanie (Ży/h)
## względem produkcji żywności. Znak zapytania mówi, że licznik da się dotknąć.
static func title_text(r: Recruitment, g: BuildGrid, res: Research = null) -> String:
	return PixelFont.KNIGHT_MARK + " %d (%d/%d) Ży %d/%d (?)" % [r.army_men() + r.training_men(), r.army_size() + r.training_size(),
			Recruitment.army_limit(g), r.upkeep_used(), Recruitment.upkeep_limit(g, res)]


## Wskaźnik siły armii (#263), np. „⚔ 145” z ikoną miecza: suma sił wyszkolonych jednostek (Strength.army).
static func strength_text(r: Recruitment) -> String:
	return PixelFont.SWORD_MARK + " %d" % Strength.army(r)


## Lewy górny róg wskaźnika siły: tuż za połową wiersza tytułu (licznik armii), albo Vector2(-1, -1),
## gdy nie mieści się przed `right` (zakładkami epok).
static func strength_pos(left: float, right: float, text: String) -> Vector2:
	var x := limit_rect(left, right).end.x + 2
	if x + PixelFont.text_width(text) + 4 > right:
		return Vector2(-1, -1)
	return Vector2(x, TITLE_Y)


## Czy licznik w tytule ma ostrzegać: brak miejsc albo utrzymanie na granicy lub ponad produkcją.
static func limit_warning(r: Recruitment, g: BuildGrid, res: Research) -> bool:
	return r.free_army(g) <= 0 or r.free_upkeep(g, res) <= 0

## Teksty produkcji postawionych wytwórców cywilnych z danych gry (EconomyConfig / GoodsConfig):
## np. „Chata drwala ×2: +150 Dr/h”, „Drzewcarz ×1: Topór kamienny 2/h, Oszczep 6/h”.
static func civilian_texts(g: BuildGrid, goods: Goods = null) -> PackedStringArray:
	var out: PackedStringArray = []
	if g == null:
		return out
	for kind: int in EconomyConfig.BUILDING_PRODUCTION:
		var n := 0
		var sum := 0
		var entry: Array = EconomyConfig.BUILDING_PRODUCTION[kind]
		var res: int = entry[0]
		var per_level: Array = entry[1]
		for id: int in g.buildings:
			if g.kinds[id] == kind and g.levels[id] >= 1:
				n += 1
				sum += int(per_level[clampi(g.levels[id], 1, per_level.size()) - 1])
		if n > 0:
			out.append("%s ×%d: +%d %s/h" % [BuildingLook.own_name(kind), n, sum, EconomyConfig.SHORT_NAMES[res]])
	var by_producer := Goods.producers(g)
	for producer: String in GoodsConfig.PRODUCERS:
		var levels: Array = by_producer.get(producer, [])
		if levels.is_empty():
			continue
		var goods_rate := {}
		var res_rate := {}
		for level: int in levels:
			for recipe in GoodsConfig.RECIPES.size():
				var row: Array = GoodsConfig.RECIPES[recipe]
				if row[0] != producer:
					continue
				var cph := GoodsConfig.focused_cycles_per_hour(recipe, level,
						goods.focus if goods != null else ([] as Array[int]))
				if cph <= 0:
					continue
				var factor := GoodsConfig.output_factor(recipe, by_producer)
				for good: int in row[5] as Dictionary:
					goods_rate[good] = int(goods_rate.get(good, 0)) + cph * factor * int((row[5] as Dictionary)[good])
				for res: int in row[6] as Dictionary:
					res_rate[res] = int(res_rate.get(res, 0)) + cph * int((row[6] as Dictionary)[res])
		var parts: PackedStringArray = []
		for recipe in GoodsConfig.RECIPES.size():
			var row: Array = GoodsConfig.RECIPES[recipe]
			if row[0] != producer:
				continue
			for good: int in row[5] as Dictionary:
				if goods_rate.has(good):
					parts.append("%s %d/h" % [Lang.t(GoodsConfig.NAMES[good]), int(goods_rate[good])])
					goods_rate.erase(good)
		for res: int in EconomyConfig.count():
			if res_rate.has(res):
				parts.append("+%d %s/h" % [int(res_rate[res]), EconomyConfig.SHORT_NAMES[res]])
		if not parts.is_empty():
			out.append("%s ×%d: %s" % [GoodsConfig.PRODUCER_NAMES[producer], levels.size(), ", ".join(parts)])
	return out


## Linie produkcji cywilnej [tekst, kolor, ""] pod tytułem trybu; puste, gdy brak postawionych wytwórców.
static func civilian_lines(g: BuildGrid, width: int, room: int, goods: Goods = null) -> Array:
	var out: Array = []
	var texts := civilian_texts(g, goods)
	if texts.is_empty():
		for l in PixelFont.wrap(Lang.t(PROD_EMPTY), width, room):
			out.append([l, Palette.THATCH[2], ""])
		return out
	for text in texts:
		if out.size() >= room:
			break
		for l in PixelFont.wrap(text, width, room - out.size()):
			out.append([l, Palette.INK, ""])
			if out.size() >= room:
				break
	return out


## Towary używane przy szkoleniu jednostek (broń, zbroja, koń…), w kolejności GoodsConfig.
static func unit_goods() -> Array[int]:
	var needed := {}
	for unit in UnitTypes.count():
		for good: int in UnitTypes.all_goods(unit):
			needed[good] = true
	var out: Array[int] = []
	for good in GoodsConfig.count():
		if needed.has(good):
			out.append(good)
	return out


## Towary widoczne w zapasie zbrojowni: jednostkowe i towary epoki III, które gracz gromadzi, zanim jakakolwiek
## jednostka ich użyje: węgiel drzewny i żelazo (#462), broń z Kuźni (#463), pancerze z Płatnerza (#464)
## oraz kusze i bełty (#465), a z epoki IV hakownice z Rusznikarni (#620), topory żelazne, piki, napierśniki
## i kule (#621), proch z Prochowni (#616) oraz puklerze żelazne (#534), a także saletra na proch (#643).
static func stock_goods() -> Array[int]:
	var out := unit_goods()
	for good: int in [GoodsConfig.Good.CHARCOAL, GoodsConfig.Good.IRON, GoodsConfig.Good.SWORD,
			GoodsConfig.Good.HALBERD, GoodsConfig.Good.CHAIN_MAIL, GoodsConfig.Good.PLATE_ARMOR,
			GoodsConfig.Good.CROSSBOW, GoodsConfig.Good.BOLT, GoodsConfig.Good.ARQUEBUS, GoodsConfig.Good.IRON_AXE,
			GoodsConfig.Good.PIKE, GoodsConfig.Good.BREASTPLATE, GoodsConfig.Good.BULLET, GoodsConfig.Good.POWDER,
			GoodsConfig.Good.SALTPETRE]:
		if not out.has(good):
			out.append(good)
	return out


## Zapisy zapasu towarów ze zbrojowni (`goods.amounts`), np. „1 Łuk”, „40 Strzały”, „12 Żelazo”.
## Puste, gdy nic nie leży w magazynie.
static func stock_texts(g: Goods) -> PackedStringArray:
	var out: PackedStringArray = []
	if g == null:
		return out
	for good in stock_goods():
		if good < g.amounts.size() and g.amounts[good] > 0:
			out.append("%d %s" % [g.amounts[good], Lang.t(GoodsConfig.NAMES[good])])
	return out


## Ostrzeżenie o braku amunicji obrońcy (#504) albo "": strzały zawsze, bełty od epoki III (`bolts`).
static func ammo_warning(g: Goods, bolts: bool) -> String:
	if g == null:
		return ""
	var no_arrows := g.fire_rate_percent() < 100
	var no_bolts := bolts and g.bolt_fire_rate_percent() < 100
	if no_arrows and no_bolts:
		return Lang.t(NO_AMMO_WARNING)
	if no_arrows:
		return Lang.t(NO_ARROWS_WARNING)
	return Lang.t(NO_BOLTS_WARNING) if no_bolts else ""


## Linie zapasu zbrojowni [tekst, kolor, ""] pod tytułem trybu; podpowiedź, gdy pusto. Pierwsza linia to
## ostrzeżenie o braku amunicji (#504), gdy jest; bełty liczą się od epoki III (`bolts`).
static func stock_lines(g: Goods, width: int, room: int, bolts: bool = false) -> Array:
	var out: Array = []
	var warning := ammo_warning(g, bolts)
	if not warning.is_empty() and room > 1:
		for l in PixelFont.wrap(warning, width, 1):
			out.append([l, Palette.ACCENT, ""])
		room -= out.size()
	var texts := stock_texts(g)
	if texts.is_empty():
		for l in PixelFont.wrap(Lang.t(STOCK_EMPTY), width, room):
			out.append([l, Palette.THATCH[2], ""])
		return out
	for l in PixelFont.wrap(", ".join(texts), width, room):
		out.append([l, Palette.INK, ""])
	return out


## Prostokąt przycisku Szkol, Zamknij albo kafelka `t` (TILE + i z `count` kafelków); pusty dla innych celów.
static func hint_rect(t: int, view: Vector2, left: float, right: float, count: int) -> Rect2:
	if t == Target.TRAIN:
		return train_rect(view, right)
	if t == Target.CLOSE:
		return close_rect(view, right)
	if t >= Target.TILE and t < Target.SQUAD and t - Target.TILE < count:
		return tile_rects(left, right, count)[t - Target.TILE]
	return Rect2()


static func target_at(p: Vector2, view: Vector2, left: float, right: float, count: int, squad_count: int = 0,
		eras: int = 0, merge: bool = false, split: bool = false, disband: bool = false) -> int:
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	var era := Hud.hit(era_rects(right, eras), p) if eras > 0 else -1
	if era >= 0:
		return Target.ERA + era
	if limit_rect(left, right).has_point(p):
		return Target.LIMIT
	if info_rect(view, left).has_point(p):
		return Target.INFO
	if train_rect(view, right).has_point(p):
		return Target.TRAIN
	if stock_rect(view, left, right).has_point(p):
		return Target.STOCK
	if merge and merge_rect(right).has_point(p):
		return Target.MERGE
	if split and split_rect(right, merge).has_point(p):
		return Target.SPLIT
	if disband and disband_rect(right, merge, split).has_point(p):
		return Target.DISBAND
	var sq := Hud.hit(squad_rects(left, right, squad_count, merge, split, disband), p)
	if sq >= 0:
		return Target.SQUAD + sq
	var tile := Hud.hit(tile_rects(left, right, count), p)
	return Target.TILE + tile if tile >= 0 else Target.NONE


# --- Teksty ------------------------------------------------------------------------------------

## Dlaczego jednostki nie da się szkolić albo ilu ludzi daje jedno szkolenie, np. „1 → 15 ludzi” (#862).
static func state_text(r: Recruitment, unit: int, g: BuildGrid, res: Research, current_age: int) -> String:
	match r.availability(unit, g, res, current_age):
		Recruitment.Result.WRONG_AGE:
			return TechTree.age_label(UnitTypes.age(unit))
		Recruitment.Result.ERA_PASSED:
			return Lang.t("tylko epoka I")
		Recruitment.Result.NEEDS_TECH:
			return Lang.t("zbadaj %s") % UnitTypes.required_tech(unit)
		Recruitment.Result.NO_BUILDING:
			var kind := UnitTypes.building(unit)
			return Lang.t("brak: %s") % (BuildingTypes.name_of(kind, null, UnitTypes.min_building_level(unit)) if kind >= 0 else Lang.t("budynku"))
	return Lang.t("1 → %s") % RecruitmentConfig.count_text(unit, 1)


## Koszt w zamku epoki `castle_age` jako tekst, np. „10 Ży, 1 Łuk, 20 Strzały”.
static func cost_text(unit: int, castle_age: int = 0) -> String:
	var parts: PackedStringArray = []
	var res_cost := UnitTypes.resource_cost(unit)
	for res: int in res_cost:
		parts.append("%d %s" % [int(res_cost[res]), EconomyConfig.SHORT_NAMES[res]])
	var goods_cost := UnitTypes.goods_cost(unit, castle_age)
	for good: int in goods_cost:
		parts.append("%d %s" % [int(goods_cost[good]), Lang.t(GoodsConfig.NAMES[good])])
	return ", ".join(parts)


## Brakujące towary pogrupowane według budynku, który je robi, np. „Brak: Przeszywanica,
## Tarcza (Wytwórca zbroi skórzanych), 20 Strzały (Strzałmistrz)”. Nazwa budynku pada raz na
## grupę, a liczba tylko powyżej 1 (pięć towarów Rycerza konnego, #469), żeby tekst mieścił się w dwóch liniach.
## Pusty, gdy niczego nie brakuje.
static func missing_text(unit: int, g: Goods, castle_age: int = 0) -> String:
	var missing := Recruitment.missing_goods(unit, g, castle_age)
	if missing.is_empty():
		return ""
	var makers: PackedStringArray = []
	var groups := {}
	for good: int in missing:
		var maker := GoodsConfig.producer_name(good)
		if not groups.has(maker):
			groups[maker] = []  # Array, bo PackedStringArray w słowniku to kopia
			makers.append(maker)
		var n := int(missing[good])
		(groups[maker] as Array).append(Lang.t(GoodsConfig.NAMES[good]) if n == 1 else "%d %s" % [n, Lang.t(GoodsConfig.NAMES[good])])
	var parts: PackedStringArray = []
	for maker in makers:
		var goods_list := ", ".join(PackedStringArray(groups[maker] as Array))
		parts.append(goods_list if maker.is_empty() else "%s (%s)" % [goods_list, maker])
	return Lang.t("Brak:") + " " + ", ".join(parts)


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
	var view := get_viewport_rect().size
	var t := confirm_target_at(touch.position, view) if _confirm_squad != Recruitment.NEW_SQUAD \
			else target_at(touch.position, view, content_left, content_right, units().size(),
			squad_options(recruitment, selected).size(), era_count(age), can_merge(), can_split(), can_disband())
	if touch.pressed:
		_pressed = t
		return
	var was := _pressed
	_pressed = Target.NONE
	if was != Target.NONE and t == was:
		SoundFx.click()
		_activate(was)


func _activate(t: int) -> void:
	if t >= Target.ERA:
		era_tab = t - Target.ERA
		var list := units()
		if not list.is_empty() and not list.has(selected):
			select(list[0])
	elif t >= Target.SQUAD:
		target_squad = squad_options(recruitment, selected)[t - Target.SQUAD]
	elif t >= Target.TILE:
		select(units()[t - Target.TILE])
	elif t == Target.TRAIN:
		train_requested.emit(selected, target_squad)
	elif t == Target.INFO:
		detail_mode = (detail_mode + 1) % DetailMode.size()
	elif t == Target.STOCK:
		detail_mode = DetailMode.STOCK
	elif t == Target.LIMIT:
		limit_pressed.emit()
	elif t == Target.MERGE:
		merge_requested.emit(selected)
	elif t == Target.SPLIT:
		split_requested.emit(selected, target_squad)
	elif t == Target.DISBAND:
		if disband_ready():
			_confirm_squad = target_squad
		else:
			disband_requested.emit(selected, Recruitment.NEW_SQUAD)
	elif t == Target.CONFIRM:
		var id := _confirm_squad
		_confirm_squad = Recruitment.NEW_SQUAD
		disband_requested.emit(selected, id)
	elif t == Target.BACK:
		_confirm_squad = Recruitment.NEW_SQUAD
	elif t == Target.CLOSE:
		close()


# --- Rysowanie ---------------------------------------------------------------------------------

## Oddziały garnizonu Dworu z `garrison_ids`.
func garrison() -> Array[int]:
	var out: Array[int] = []
	if garrison_ids.is_valid():
		out.assign(garrison_ids.call() as Array)
	return out


## Czy pokazać Połącz: wybrana jednostka jest na liście, a jej oddziały da się połączyć.
func can_merge() -> bool:
	return units().has(selected) and not UnitTypes.is_support(selected) and recruitment.can_merge(selected, garrison())


## Czy pokazać Podziel: wybrana jednostka jest na liście, a jeden z jej oddziałów da się podzielić.
func can_split() -> bool:
	return units().has(selected) and not UnitTypes.is_support(selected) and recruitment.can_split(selected, target_squad)


## Czy pokazać Rozwiąż: wybrana jednostka jest na liście i ma oddział z wyszkolonymi.
func can_disband() -> bool:
	return units().has(selected) and not UnitTypes.is_support(selected) and recruitment.can_disband(selected)


## Czy wybrany jest oddział z wyszkolonymi jednostkami, więc Rozwiąż wie, kogo odesłać.
func disband_ready() -> bool:
	var s := recruitment.squad(target_squad)
	return s != null and s.unit == selected and s.count > 0


## Wynik próby szkolenia wybranej jednostki do `target_squad`, bez zmiany stanu. Przycisk Szkol
## gaśnie przy każdej przeszkodzie: pełna armia, kolejka albo oddział, brak surowców lub towarów.
func train_check() -> Recruitment.Result:
	if not units().has(selected):
		return Recruitment.Result.NO_BUILDING
	return recruitment.check_any(selected, target_squad, grid, economy, goods, research, age)


func _draw() -> void:
	if recruitment == null:
		return
	var view := get_viewport_rect().size
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	if _confirm_squad != Recruitment.NEW_SQUAD:
		_draw_confirm(view)
		return
	var full := limit_warning(recruitment, grid, research)
	PixelFont.draw_text(self, Vector2(content_left, TITLE_Y), title_text(recruitment, grid, research),
			Palette.ACCENT if full else Palette.INK)
	var tabs := era_rects(content_right, era_count(age))
	for i in tabs.size():
		PixelUi.framed_button(self, tabs[i], ERA_LABELS[i], PixelUi.theme_age, _pressed == Target.ERA + i or i == era_tab,
				false)
	var right := tabs[0].position.x - GAP
	var strength := strength_text(recruitment)
	var at := strength_pos(content_left, right, strength)
	if at.x >= 0:
		PixelFont.draw_text(self, at, strength, Palette.INK)
	PixelUi.panel(self, panel_rect(content_left, content_right), PixelUi.theme_age)
	PixelUi.divider_line(self, content_left, content_right, DETAIL_Y - 3)
	var list := units()
	var tiles := tile_rects(content_left, content_right, list.size())
	for i in list.size():
		_draw_tile(tiles[i], list[i], list[i] == selected or _pressed == Target.TILE + i)
	if list.is_empty():
		_draw_empty()
	# przy pustej liście nie ma wybranej jednostki: tylko produkcja i zapas zbrojowni (review PR 381)
	if not list.is_empty() or detail_mode == DetailMode.PRODUCTION or detail_mode == DetailMode.STOCK:
		_draw_details()
	var can_train := train_check() == Recruitment.Result.OK
	Hud.paint_button(self, train_rect(view, content_right), Lang.t(TRAIN_LABEL), _pressed == Target.TRAIN, not can_train)
	Hud.paint_button(self, info_rect(view, content_left), mode_button_label(detail_mode),
			_pressed == Target.INFO or detail_mode != DetailMode.COST, false)
	Hud.paint_button(self, close_rect(view, content_right), Lang.t(CLOSE_LABEL), _pressed == Target.CLOSE, false)
	_draw_stock(view)
	var hint := hint_rect(hint_target, view, content_left, content_right, list.size())
	if hint.has_area():
		TutorialHints.draw_frame(self, hint, Time.get_ticks_msec())


## Potwierdzenie Rozwiąż: pytanie, skutki i przyciski Rozwiąż oraz Wróć.
func _draw_confirm(view: Vector2) -> void:
	var texts := confirm_texts(recruitment, _confirm_squad)
	for i in texts.size():
		PixelFont.draw_centered(self, Rect2(0, CONFIRM_Y + i * PixelFont.LINE, view.x, PixelFont.LINE), texts[i],
				Palette.INK if i == 0 else Palette.THATCH[2])
	Hud.paint_button(self, confirm_rect(view), Lang.t(DISBAND_LABEL), _pressed == Target.CONFIRM, false)
	Hud.paint_button(self, back_rect(view), Lang.t(BACK_LABEL), _pressed == Target.BACK, false)


## Napis pustej listy, łamany na szerokość ekranu.
func _draw_empty() -> void:
	var y := float(GRID_Y)
	for line in PixelFont.wrap(Lang.t(EMPTY_TEXT), int(content_right - content_left)):
		PixelFont.draw_text(self, Vector2(content_left, y), line, Palette.WOOD[3])
		y += LINE_STEP


## Pasek zapasu: ikona towaru i liczba sztuk. Kolor liczby daje stock_color.
func _draw_stock(view: Vector2) -> void:
	var r := stock_rect(view, content_left, content_right)
	if not r.has_area() or goods == null:
		return
	if _pressed == Target.STOCK:
		draw_rect(r, Palette.WOOD[1])
	var cols := int((r.size.x + STOCK_GAP) / STOCK_CELL_W)
	var missing := Recruitment.missing_goods(selected, goods, age) if units().has(selected) else {}
	var strip := stock_strip(goods, cols * STOCK_ROWS, missing)
	var cells := stock_cells(r, strip.size())
	for i in cells.size():
		var good := strip[i]
		PixelIcons.draw_good(self, cells[i] + Vector2(0, PixelFont.icon_top(PixelIcons.SIZE)), good)
		PixelFont.draw_text(self, cells[i] + Vector2(PixelIcons.SIZE + 1, 0), stock_count_text(goods.amounts[good]),
				stock_color(goods, good, missing))


## Kafelek jednostki w ramce epoki (#673): ikona klasy, nazwa i licznik; jednostka, której nie da się szkolić,
## ma kłódkę zamiast pustego licznika.
func _draw_tile(r: Rect2, unit: int, active: bool) -> void:
	var available := recruitment.availability(unit, grid, research, age) == Recruitment.Result.OK
	PixelUi.frame(self, r, PixelUi.theme_age, active, not available and not active)
	var col: Color = Palette.INK if available or active else Palette.WOOD[2]
	var icon_y := r.position.y + floorf((r.size.y - PixelIcons.SIZE) / 2.0)
	PixelIcons.draw_unit_badge(self, Vector2(r.position.x + 2, icon_y), unit, UnitLook.own_ruler)
	var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	var name: String = UnitLook.own_short(unit)
	var army := recruitment.army_of(unit)
	var training := recruitment.in_training(unit)
	# nazwa wyśrodkowana między ikoną klasy a licznikiem albo kłódką (#673)
	var name_left := r.position.x + TILE_NAME_IN
	var name_right := r.end.x - LOCK_IN - PixelIcons.RES_SIZE - 1
	if not available and army + training == 0:
		var lock_y := r.position.y + floorf((r.size.y - PixelIcons.RES_SIZE) / 2.0)
		PixelIcons.draw_lock(self, Vector2(r.end.x - LOCK_IN - PixelIcons.RES_SIZE, lock_y))
	else:
		var count := tile_count_text(army, training, PixelFont.text_width(name), int(r.size.x) - TILE_NAME_IN - COUNT_IN)
		PixelFont.draw_right(self, r.end.x - COUNT_IN, text_y, count, Palette.VALID if available else col)
		name_right = r.end.x - COUNT_IN - PixelFont.text_width(count) - 1
	var name_x := maxf(name_left, name_left + floorf((name_right - name_left - PixelFont.text_width(name)) / 2.0))
	PixelFont.draw_text(self, Vector2(name_x, text_y), name, col)


func _draw_details() -> void:
	var left := content_left + TEXT_IN
	var right := content_right - TEXT_IN
	var width := int(right - left)
	var ruler := recruitment.ruler if recruitment != null else ""
	var cost := time_upkeep_text(selected, ruler, research, supplied.is_valid() and bool(supplied.call()))
	var extra := missing_text(selected, goods, age)
	var extra_col: Color = Palette.ACCENT
	var queued := recruitment.orders.size()
	if extra.is_empty() and queued > 0:
		extra = Lang.t("W szkoleniu: %d") % queued
		extra_col = Palette.WOOD[3]
	var state := state_text(recruitment, selected, grid, research, age)
	# w trybie kosztu jedna linia idzie na rząd kosztu z ikonami (#673)
	var lines := detail_lines(UnitLook.own_full_name(selected), state, cost, extra, extra_col, width, DETAIL_LINES - 1)
	var req_at := 1 if (lines[0][2] as String) == state else 2
	if detail_mode == DetailMode.INFO:
		lines = lines.slice(0, 1) + info_lines(selected, width, DETAIL_LINES - 1)
		req_at = -1
	elif detail_mode == DetailMode.PRODUCTION:
		lines = detail_lines(Lang.t(PROD_TITLE), Lang.t(PROD_STATE), "", "", Palette.INK, width).slice(0, 1)
		lines.append_array(civilian_lines(grid, width, DETAIL_LINES - 1, goods))
		req_at = -1
	elif detail_mode == DetailMode.STOCK:
		lines = detail_lines(Lang.t(STOCK_TITLE), Lang.t(STOCK_STATE), "", "", Palette.INK, width).slice(0, 1)
		lines.append_array(stock_lines(goods, width, DETAIL_LINES - 1, age >= BOLT_AGE))
		req_at = -1
	var y := float(DETAIL_Y)
	for i in lines.size():
		if i == req_at:
			_draw_requirements(Vector2(left, y), right)
			y += LINE_STEP
		var l: Array = lines[i]
		PixelFont.draw_text(self, Vector2(left, y), l[0] as String, l[1] as Color)
		if not (l[2] as String).is_empty():
			PixelFont.draw_right(self, right, y, l[2] as String, Palette.THATCH[2])
		y += LINE_STEP
	if units().has(selected):
		_draw_squads()


## Rząd kosztu (#673): „Koszt:”, potem ikona surowca albo towaru i „masz/trzeba”, zielone, gdy starcza,
## czerwone, gdy brakuje (słowo „Brak:” pod spodem mówi to samo bez koloru).
func _draw_requirements(at: Vector2, right: float) -> void:
	draw_requirements(self, at, right, requirement_items(selected, economy, goods, age))


## Rząd kosztu z pozycji `items` (requirement_items) od `at` do `right`; za pozycjami opcjonalny `suffix`
## (np. czas z klepsydrą) w kolorze treści. Wspólny dla Wojska i Badań (#673).
static func draw_requirements(ci: CanvasItem, at: Vector2, right: float, items: Array, suffix: String = "") -> void:
	PixelFont.draw_text(ci, at, Lang.t(REQ_LABEL), Palette.THATCH[2])
	var x := at.x + PixelFont.text_width(Lang.t(REQ_LABEL)) + REQ_GAP
	var room := int(right - at.x) - (REQ_GAP + PixelFont.text_width(suffix) if not suffix.is_empty() else 0)
	var named := requirement_named(items, room)
	for item: Array in items:
		var w := requirement_width(item, named)
		if x + w > right:
			break
		var size := PixelIcons.RES_SIZE if item[0] else PixelIcons.SIZE
		var icon_at := Vector2(x, at.y + PixelFont.icon_top(size))
		if item[0]:
			PixelIcons.draw_resource(ci, icon_at, int(item[1]))
		else:
			PixelIcons.draw_good(ci, icon_at, int(item[1]))
		var ok := int(item[2]) >= int(item[3])
		PixelFont.draw_text(ci, Vector2(x + size + 1, at.y), requirement_text(item, named),
				Palette.VALID if ok else Palette.ACCENT)
		x += w + REQ_GAP
	if not suffix.is_empty() and x + PixelFont.text_width(suffix) <= right:
		PixelFont.draw_text(ci, Vector2(x, at.y), suffix, Palette.INK)


## Pozycje rzędu kosztu z kosztu w surowcach `cost` (Economy, np. Research.cost_of) i zapasu `amounts`.
static func resource_items(cost: Array[int], amounts: Array[int]) -> Array:
	var out: Array = []
	for res in cost.size():
		if cost[res] > 0:
			out.append([true, res, amounts[res] if res < amounts.size() else 0, cost[res]])
	return out


## Rząd wyboru oddziału: Nowy i oddziały wybranej jednostki; pełne, poza wybranym, są przygaszone.
func _draw_squads() -> void:
	if UnitTypes.is_support(selected):
		PixelFont.draw_text(self, Vector2(content_left + TEXT_IN, SQUAD_Y + 2), support_text(recruitment, selected), Palette.THATCH[2])
		return
	var options := squad_options(recruitment, selected)
	var merge := can_merge()
	var split := can_split()
	var disband := can_disband()
	var rects := squad_rects(content_left, content_right, options.size(), merge, split, disband)
	for i in rects.size():
		var sq := options[i]
		var full := sq != Recruitment.NEW_SQUAD and recruitment.free_in_squad(sq) <= 0
		PixelUi.framed_button(self, rects[i], squad_label(recruitment, selected, sq), PixelUi.theme_age,
				sq == target_squad or _pressed == Target.SQUAD + i, full and sq != target_squad)
	if merge:
		var afford := economy.can_afford(recruitment.merge_cost(selected, garrison()))
		PixelUi.framed_button(self, merge_rect(content_right), Lang.t(MERGE_LABEL), PixelUi.theme_age,
				_pressed == Target.MERGE, not afford)
	if split:
		PixelUi.framed_button(self, split_rect(content_right, merge), Lang.t(SPLIT_LABEL), PixelUi.theme_age,
				_pressed == Target.SPLIT, false)
	if disband:
		PixelUi.framed_button(self, disband_rect(content_right, merge, split), Lang.t(DISBAND_LABEL), PixelUi.theme_age,
				_pressed == Target.DISBAND, not disband_ready())
