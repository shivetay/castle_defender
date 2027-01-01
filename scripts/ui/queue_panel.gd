class_name QueuePanel
extends Node2D
## Ekran Kolejka (#163) na całą mapę, w ramkach epoki jak Badania i panel budowy (#673): zakładki Budynki,
## Jednostki i Badania z czerwoną plakietką liczby zleceń, pod nimi lista w panelu, na dole stan kolejki albo
## armii i przyciski.
## - Budynki: zlecenia BuildQueue w kolejności wykonania (nazwa, „nowy” albo „poz. N→N+1”, czas). Trwające
##   to jasna ramka z paskiem postępu w kolorze proporców, czekające ciemne z klepsydrą przed czasem. Czerwony
##   krzyżyk przy wierszu otwiera okienko z pytaniem i zwrotem kosztu; Tak anuluje zlecenie. Dotknięcie wiersza
##   pokazuje budynek na mapie i zamyka ekran.
## - Jednostki: kolejki szkolenia pogrupowane według budynku rekrutacji (Koszary, Dom drużyny,
##   Strzelnica, Stajnia…), nagłówek grupy złotem z listwą: jednostka, oddział docelowy i czas.
## - Badania (#1243): trwające badanie z paskiem postępu i czekające z klepsydrą (kod z nazwą, czas do końca).
##   Dotknięcie wiersza otwiera ekran Badania na tej technologii; anulowanie i zakup miejsc są tylko tam.
## Pusta zakładka ma na środku panelu krótki tekst i Buduj, Wojsko albo Badania w kolorze proporców. Pod listą Budynków
## kwadraciki miejsc kolejki (zajęte złote, wolne ciemne) i przycisk z ceną i monetą („+100”), który kupuje od razu
## jedno miejsce za złoto (#447, ADR 0042), dopóki są miejsca do kupienia. Gdy wiersze się nie mieszczą,
## strzałki z paskiem przewijają listę. Przy budowie w toku i ofercie skrócenia za reklamę z wolnym limitem
## (#33, ADR 0074) przycisk „Reklama” na lewo od zakupu pokazuje reklamę z nagrodą; skrócenie daje dopiero
## serwer. Gdy w zamku są jeńcy (#1424), a coś się buduje, pod listą Budynków stoi pas „Jeńcy do budowy”
## z ich liczbą, skróceniem i ceną. Wróć (strzała) albo dotknięcie pustego miejsca wraca do mapy. Lista
## liczy się z danych co klatkę (tylko tekst i prostokąty, bez tekstur), więc czasy i paski idą na żywo.
@warning_ignore_start("integer_division")

signal closed
## Anulowanie zlecenia budowy (po Tak w okienku) i pokazanie budynku na mapie.
signal cancel_requested(building_id: int)
signal focus_requested(building_id: int)
## Przycisk z pustej zakładki: Buduj albo Wojsko (Badania: research_requested).
signal build_requested
signal army_requested
## Ekran Badania: na technologii z wiersza albo (pusty kod, przycisk z pustej zakładki) bez zmiany zaznaczenia.
signal research_requested(code: String)
## Zakup miejsca kolejki budowy za złoto (#447).
signal buy_slot_requested
## Skrócenie budowy za reklamę (#33): oferta z katalogu reklam.
signal ad_requested(offer_id: int)
## Jeńcy (#1424) do budowy w toku.
signal captives_requested(count: int)

enum Tab { BUILDINGS, UNITS, RESEARCH }
enum Target { NONE = -1, CLOSE = 1, ACTION = 2, UP = 3, BUY = 4, DOWN = 5, YES = 6, NO = 7, AD = 8, CAPTIVES = 9, TAB = 100,
		ROW = 200, CANCEL = 300 }

const TAB_NAMES: Array[String] = ["Budynki", "Jednostki", "Badania"]
const TAB_Y := ResearchPanel.TAB_Y
const TAB_H := ResearchPanel.TAB_H
## Panel listy: pod zakładkami do rzędu przycisków, wysunięty o PANEL_OUT poza granice treści (jak Badania).
const PANEL_OUT := BuildPanel.PANEL_OUT
const LIST_Y := TAB_Y + TAB_H + PixelUi.PANEL_BORDER + 2
## Wiersz 14 px, żeby krzyżyk Anuluj miał 12 px wysokości (minimum celu dotyku z CLAUDE.md, review #183).
const ROW_H := 14
const ROW_GAP := 1
const CANCEL_SIZE := Vector2(16, 12)
## Kolumna poziomu albo oddziału w wierszu (od lewego brzegu nazwy) i miejsce na nazwę przed nią.
const SECOND_X := 90
const TITLE_W := SECOND_X - 4
## Strzałki przewijania 12×12 z paskiem między nimi (jak Ranking), przy prawym brzegu listy.
const ARROW := 12
const SCROLLBAR_W := 2
## Kwadraciki miejsc kolejki w stopce: SLOT_PIP×SLOT_PIP z odstępem SLOT_PIP_GAP, za młotkiem.
const SLOT_PIP := 7
const SLOT_PIP_GAP := 2
const CLOSE_LABEL := "Wróć"
const AD_LABEL := "Reklama"
const EMPTY_TEXTS: Array[String] = ["Nic się nie buduje", "Nikt się nie szkoli", "Nic się nie bada"]
const ACTION_LABELS: Array[String] = ["Buduj", "Wojsko", "Badania"]
const ACTION_SIZE := Vector2(64, 16)
## Cena z monetą na przycisku zakupu miejsca.
const BUY_LABEL := "+%d Zł"
## Okienko potwierdzenia anulowania (jak potwierdzenia w Ustawieniach).
const CONFIRM_TITLE := "Anuluj budowę"
const CONFIRM_SIZE := Vector2(210, 62)
const CONFIRM_BUTTON := Vector2(80, 16)
const YES_LABEL := "Tak, anuluj"
const NO_LABEL := "Nie"
## Kolejność grup na zakładce Jednostki: budynki klas, potem jednostki specjalne.
const RECRUIT_ORDER: Array[int] = [BuildingTypes.Kind.BARRACKS, BuildingTypes.Kind.WARBAND_HOUSE,
		BuildingTypes.Kind.ARCHERY_RANGE, BuildingTypes.Kind.STABLE, BuildingTypes.Kind.TAR_KILN,
		BuildingTypes.Kind.SCOUT_HOUSE, BuildingTypes.Kind.HEADQUARTERS]

var queue: BuildQueue
var recruitment: Recruitment
var research: Research
var grid: BuildGrid
## Złoto na zakup miejsca: bez niego cena jest czerwona (null w testach: cena zwykła).
var economy: Economy
var now_ms := 0
var tab := Tab.BUILDINGS
## Pierwszy widoczny wiersz (przewijanie strzałkami).
var first := 0
## Budynek, którego anulowanie czeka na Tak w okienku (0: okienka nie ma).
var confirm_id := 0
## Oferta skrócenia budowy za reklamę z wolnym limitem (#33); null: bez przycisku Reklama.
var ad_offer: ShopNet.Offer
## Reklama w toku (przycisk pokazuje „...”).
var ad_busy := false
## Jeńcy z serwera (#1424, ADR 0256); null: stan nieznany, bez pasa.
var captives: CaptivesNet.Status
## Wysłanie jeńców w drodze (pas nieaktywny).
var captives_busy := false
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE


## Otwiera ekran: pierwsza zakładka z czymś w toku, inaczej Budynki.
func open() -> void:
	visible = true
	_pressed = Target.NONE
	confirm_id = 0
	first = 0
	tab = maxi(0, counts().find_custom(func(n: int) -> bool: return n > 0))


## Liczba zleceń na zakładkach (indeks = Tab).
func counts() -> Array[int]:
	return [queue.orders.size(), recruitment.orders.size(), research.planned_count()]


func close() -> void:
	visible = false
	confirm_id = 0
	closed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	drop_finished_confirm()
	queue_redraw()


## Zamyka okienko anulowania, gdy budowa skończyła się, zanim gracz odpowiedział.
func drop_finished_confirm() -> void:
	if confirm_id != 0 and queue.order_for(confirm_id) == null:
		confirm_id = 0


# --- Dane wierszy (statyczne, testowane bez ekranu) ------------------------------------------------

## Wiersze zakładki Budynki: {id, title, level, time, progress (‰ albo -1), waiting}.
static func building_rows(q: BuildQueue, now: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in q.orders.size():
		var o := q.orders[i]
		out.append({
			"id": o.building_id,
			"title": row_title(o.kind, o.level),
			"level": level_text(o.level, o.kind, o.new_building),
			"time": Hud.format_time(q.remaining_ms(o.building_id, now)),
			"progress": q.progress_permille(o.building_id, now) if i < q.builders else -1,
			"waiting": i >= q.builders,
		})
	return out


## Nazwa budynku w wierszu: pełna, a gdy nie mieści się przed kolumną poziomu, skrócona. `level` to poziom,
## do którego rośnie budynek (od 11 nazwy epoki III, BuildingTypes.name_of).
static func row_title(kind: int, level: int = 0) -> String:
	var name := BuildingLook.own_name(kind, null, level)
	return name if PixelFont.text_width(name) <= TITLE_W else BuildingLook.own_short(kind, level)


## „nowy” dla postawienia, „poz. 1→2” dla ulepszenia, „poz. 5→II.1” dla wejścia w epokę II (#34).
## Budynek nowej epoki (`kind`, np. Młyn albo Węglarz, #462) stawia się od razu na jej pierwszym poziomie,
## więc to też „nowy”, a nie „poz. II.5→III.1”. Tak samo nowy budynek postawiony od wyższej epoki
## (`new_building`, #664, np. Mur kurtynowy od razu na 11).
static func level_text(level: int, kind: int = -1, new_building: bool = false) -> String:
	var first := BuildConfig.start_level(kind) if kind >= 0 else 1
	return Lang.t("nowy") if new_building or level <= first else Lang.t("poz. %s→%s") % [BuildConfig.short_level(kind, level - 1),
			BuildConfig.short_level(kind, level)]


## Wiersze zakładki Jednostki: nagłówek grupy {header: true, title} i zlecenia {title, squad, time,
## progress (‰ albo -1), waiting}. Grupy w kolejności RECRUIT_ORDER, w grupie budynki po id; drugi
## budynek tego samego rodzaju ma numer w nagłówku.
static func unit_rows(r: Recruitment, g: BuildGrid, now: int) -> Array[Dictionary]:
	var ids: Array[int] = []
	for o in r.orders:
		if not ids.has(o.building_id):
			ids.append(o.building_id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var ka := _kind_rank(g, a)
		var kb := _kind_rank(g, b)
		return ka < kb if ka != kb else a < b)
	var out: Array[Dictionary] = []
	var seen: Dictionary[int, int] = {}
	for id in ids:
		var kind: int = g.kinds.get(id, -1)
		var name := BuildingLook.own_name(kind) if kind >= 0 else "?"
		seen[kind] = int(seen.get(kind, 0)) + 1
		if seen[kind] > 1:
			name += " %d" % seen[kind]
		out.append({"header": true, "title": name})
		var q := r.queue_of(id)
		var t := now
		for i in q.size():
			var o := q[i]
			t = maxi(o.finish_ms(), now) if i == 0 else t + o.duration_ms
			var progress := -1
			if i == 0 and o.start_ms >= 0 and o.duration_ms > 0:
				progress = clampi((now - o.start_ms) * 1000 / o.duration_ms, 0, 1000)
			out.append({
				"header": false,
				"title": UnitLook.own_short(o.unit),
				"squad": Lang.t("oddz.") + " " + RecruitPanel.squad_label(r, o.unit, o.squad_id),
				"time": Hud.format_time(t - now),
				"progress": progress,
				"waiting": i > 0,
			})
	return out


static func _kind_rank(g: BuildGrid, id: int) -> int:
	var i := RECRUIT_ORDER.find(int(g.kinds.get(id, -1)))
	return i if i >= 0 else RECRUIT_ORDER.size()


## Wiersze zakładki Badania (#1243): {code, title, time, progress (‰ albo -1), waiting}, trwające pierwsze. Czas
## czekającego liczy się do końca jego badania: rusza na miejscu, które zwolni się najwcześniej.
static func research_rows(r: Research, now: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var free: Array[int] = []  # za ile zwalnia się każde miejsce
	for job in r.jobs:
		free.append(job.remaining_ms(now))
		out.append(_research_row(r, job.code, free[-1], job.progress_permille(now), false))
	for code in r.queue:
		free.sort()
		free[0] += r.time_of(code)
		out.append(_research_row(r, code, free[0], -1, true))
	return out


static func _research_row(r: Research, code: String, left_ms: int, progress: int, waiting: bool) -> Dictionary:
	return {
		"code": code,
		"title": ResearchPanel.title_of(r, code, true),
		"time": Hud.format_time(left_ms),
		"progress": progress,
		"waiting": waiting,
	}


## Stan armii pod listą Jednostek: ludzie (#862) i miejsca względem limitu, np. „Armia: 225 ludzi, 15/20 (+30)”
## (w nawiasie ludzie w szkoleniu).
static func army_text(r: Recruitment, g: BuildGrid) -> String:
	var text := Lang.t("Armia: %s, %d/%d") % [RecruitmentConfig.men_text(r.army_men()), r.army_size(),
			Recruitment.army_limit(g)]
	if r.training_size() > 0:
		text += " (+%d)" % r.training_men()
	return text


## Pytanie w okienku anulowania, np. „Anulować Wieża?”.
static func confirm_question(q: BuildQueue, id: int) -> String:
	var o := q.order_for(id)
	return "" if o == null else Lang.t("Anulować %s?") % BuildingLook.own_short(o.kind)


## Zwrot kosztu w okienku anulowania, np. „Zwrot: 120 Dr 40 Ka” (z ikonami surowców).
static func refund_text(q: BuildQueue, id: int) -> String:
	var o := q.order_for(id)
	return "" if o == null else Lang.t("Zwrot: %s") % Hud.cost_text(o.cost)


# --- Układ ----------------------------------------------------------------------------------------

## Zakładki nad panelem listy: równe, bez odstępu od panelu.
static func tab_rects(left: float, right: float) -> Array[Rect2]:
	var n := TAB_NAMES.size()
	var w := floorf((right - left - (n - 1) * ResearchPanel.GAP) / n)
	var out: Array[Rect2] = []
	for i in n:
		out.append(Rect2(left + i * (w + ResearchPanel.GAP), TAB_Y, w, TAB_H))
	return out


## Panel listy pod zakładkami, nad rzędem przycisków.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	var top := TAB_Y + TAB_H
	return Rect2(left - PANEL_OUT, top, right - left + 2 * PANEL_OUT, Hud.row_y(view) - 3 - top)


## Dolna granica wierszy (wnętrze panelu); z pasem jeńców (`strip`) o wiersz wyżej.
static func list_bottom(view: Vector2, strip: bool = false) -> float:
	return Hud.row_y(view) - 3 - PixelUi.PANEL_BORDER - 2 - (ROW_H + ROW_GAP if strip else 0)


## Ile wierszy mieści lista nad rzędem przycisków.
static func rows_fit(view: Vector2, strip: bool = false) -> int:
	return maxi(1, int((list_bottom(view, strip) - LIST_Y + ROW_GAP) / (ROW_H + ROW_GAP)))


## Pas jeńców (#1424): cała szerokość na dole panelu listy.
static func captives_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left, list_bottom(view) - ROW_H, right - left, ROW_H)


## Wiersz `slot`; przy przewijanej liście (`scroll`) węższy o kolumnę strzałek.
static func row_rect(left: float, right: float, slot: int, scroll: bool = false) -> Rect2:
	var w := right - left - (ARROW + 2 if scroll else 0)
	return Rect2(left, LIST_Y + slot * (ROW_H + ROW_GAP), w, ROW_H)


## Krzyżyk Anuluj przy prawym brzegu wiersza.
static func cancel_rect(row: Rect2) -> Rect2:
	return Rect2(row.end.x - CANCEL_SIZE.x - 1, row.position.y + 1, CANCEL_SIZE.x, CANCEL_SIZE.y)


static func up_rect(right: float) -> Rect2:
	return Rect2(right - ARROW, LIST_Y, ARROW, ARROW)


static func down_rect(view: Vector2, right: float, strip: bool = false) -> Rect2:
	return Rect2(right - ARROW, list_bottom(view, strip) - ARROW, ARROW, ARROW)


## Wróć w prawym dolnym rogu (strzała, jak Ranking i Wyprawa).
static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


## Zakup miejsca (#447): na lewo od Wróć, w rzędzie przycisków.
static func buy_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


## Reklama (#33): na lewo od zakupu miejsca, w rzędzie przycisków.
static func ad_rect(view: Vector2, right: float) -> Rect2:
	var b := buy_rect(view, right)
	return Rect2(b.position - Vector2(Hud.BUTTON_SIZE.x + Hud.BUTTON_GAP, 0), Hud.BUTTON_SIZE)


## Czy pokazać Reklamę: zakładka Budynki, coś się buduje i jest oferta skrócenia.
func shows_ad() -> bool:
	return tab == Tab.BUILDINGS and ad_offer != null and queue != null and not queue.orders.is_empty()


## Ilu jeńców pójdzie do budowy w toku (#1424): najwyżej tylu, ilu potrzeba do jej końca. 0: bez pasa.
func captives_count() -> int:
	if tab != Tab.BUILDINGS or captives == null or queue == null or grid == null:
		return 0
	return CaptivesNet.useful(captives.held, queue.longest_left_ms(now_ms), grid.age())


## Napis pasa jeńców, np. „Jeńcy do budowy: 6 (-1 h 30 min) za 15 Zł”.
static func captives_text(count: int, age: int) -> String:
	return Lang.t(CaptivesNet.SEND_TEXT) % [count, ShopNet.build_text(CaptivesNet.minutes(count, age)), CaptivesNet.SEND_GOLD]


## Buduj, Wojsko albo Badania na pustej zakładce: na środku panelu, pod tekstem.
static func action_rect(view: Vector2, left: float, right: float) -> Rect2:
	var p := panel_rect(view, left, right)
	return Rect2((p.get_center() + Vector2(-ACTION_SIZE.x / 2.0, 2)).floor(), ACTION_SIZE)


## Okienko potwierdzenia anulowania na środku ekranu.
static func confirm_rect(view: Vector2) -> Rect2:
	return Rect2(((view - CONFIRM_SIZE) / 2.0).floor(), CONFIRM_SIZE)


## Tak (z lewej) i Nie (z prawej) w okienku anulowania.
static func confirm_button_rect(view: Vector2, yes: bool) -> Rect2:
	var c := confirm_rect(view)
	var x: float = c.get_center().x + (-CONFIRM_BUTTON.x - 3.0 if yes else 3.0)
	return Rect2(Vector2(floorf(x), c.end.y - CONFIRM_BUTTON.y - PixelUi.PANEL_BORDER - 3), CONFIRM_BUTTON)


## Największy pierwszy wiersz przy `count` wierszach i `fit` widocznych.
static func max_first(count: int, fit: int) -> int:
	return maxi(0, count - fit)


## Cel pod punktem przy `count` wierszach listy od `start`. Wiersz to ROW + indeks, Anuluj to CANCEL + indeks
## (tylko zakładka Budynki), strzałki tylko przy przepełnionej liście, Buduj/Wojsko/Badania tylko przy pustej zakładce.
## Przy okienku anulowania (`confirming`) działają tylko Tak i Nie, a reszta ekranu to Nie.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, t: int, count: int, start: int,
		can_buy: bool = false, confirming: bool = false, can_ad: bool = false, strip: bool = false) -> int:
	if confirming:
		if confirm_button_rect(view, true).has_point(p):
			return Target.YES
		return Target.NO
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if can_ad and t == Tab.BUILDINGS and count > 0 and ad_rect(view, right).has_point(p):
		return Target.AD
	if can_buy and t == Tab.BUILDINGS and buy_rect(view, right).has_point(p):
		return Target.BUY
	if count == 0 and action_rect(view, left, right).has_point(p):
		return Target.ACTION
	if strip and captives_rect(view, left, right).has_point(p):
		return Target.CAPTIVES
	var fit := rows_fit(view, strip)
	var scroll := count > fit
	if scroll and up_rect(right).has_point(p):
		return Target.UP
	if scroll and down_rect(view, right, strip).has_point(p):
		return Target.DOWN
	var tab_i := Hud.hit(tab_rects(left, right), p)
	if tab_i >= 0:
		return Target.TAB + tab_i
	for slot in mini(fit, count - start):
		var r := row_rect(left, right, slot, scroll)
		if not r.has_point(p):
			continue
		if t == Tab.BUILDINGS and cancel_rect(r).has_point(p):
			return Target.CANCEL + start + slot
		return Target.ROW + start + slot
	return Target.NONE


# --- Dotyk ----------------------------------------------------------------------------------------

func rows() -> Array[Dictionary]:
	match tab:
		Tab.UNITS:
			return unit_rows(recruitment, grid, now_ms)
		Tab.RESEARCH:
			return research_rows(research, now_ms)
	return building_rows(queue, now_ms)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var view := get_viewport_rect().size
	# górny i dolny pasek HUD zostają aktywne tylko do oglądania: dotyk w nich nic nie robi
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, view, content_left, content_right, tab, rows().size(), first,
			queue.next_slot_price() >= 0, confirm_id != 0, shows_ad(), captives_count() > 0)
	if touch.pressed:
		_pressed = t
		return
	var was := _pressed
	_pressed = Target.NONE
	if t == was:
		if t != Target.NONE:
			SoundFx.click()
		activate(t)


## Działanie celu (też z testów). Dotknięcie pustego miejsca zamyka ekran.
func activate(t: int) -> void:
	if confirm_id != 0:
		var id := confirm_id
		confirm_id = 0
		if t == Target.YES:
			cancel_requested.emit(id)
		return
	if t == Target.NONE or t == Target.CLOSE:
		close()
		return
	if t >= Target.CANCEL:
		var row: Dictionary = rows()[t - Target.CANCEL]
		confirm_id = int(row["id"])
		return
	if t >= Target.ROW:
		var row: Dictionary = rows()[t - Target.ROW]
		if tab == Tab.BUILDINGS:
			# najpierw powrót do mapy, potem budynek (jego karta i komunikat zostają na wierzchu)
			close()
			focus_requested.emit(int(row["id"]))
		elif tab == Tab.RESEARCH:
			close()
			research_requested.emit(row["code"] as String)
		return
	if t >= Target.TAB:
		tab = t - Target.TAB
		first = 0
		return
	var fit := rows_fit(get_viewport_rect().size if is_inside_tree() else Vector2(320, 180), captives_count() > 0)
	match t:
		Target.AD:
			if shows_ad() and not ad_busy:
				ad_busy = true
				ad_requested.emit(ad_offer.id)
		Target.CAPTIVES:
			var count := captives_count()
			if count > 0 and not captives_busy:
				captives_busy = true
				captives_requested.emit(count)
		Target.BUY:
			buy_slot_requested.emit()
		Target.UP:
			first = maxi(0, first - 1)
		Target.DOWN:
			first = mini(max_first(rows().size(), fit), first + 1)
		Target.ACTION:
			close()
			match tab:
				Tab.BUILDINGS:
					build_requested.emit()
				Tab.UNITS:
					army_requested.emit()
				Tab.RESEARCH:
					research_requested.emit("")


# --- Rysowanie ------------------------------------------------------------------------------------

func _draw() -> void:
	if queue == null or recruitment == null or research == null:
		return
	var view := get_viewport_rect().size
	var age := PixelUi.theme_age
	var live := confirm_id == 0
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, age)
	var tabs := tab_rects(content_left, content_right)
	var badges := counts()
	for i in tabs.size():
		var label := Lang.t(TAB_NAMES[i])
		PixelUi.tab(self, tabs[i], label, age, i == tab, live and _pressed == Target.TAB + i)
		if badges[i] > 0:
			_draw_tab_badge(tabs[i], label, badges[i], i == tab)
	var list := rows()
	if list.is_empty():
		PixelFont.draw_centered(self, Rect2(box.position.x, box.get_center().y - 12, box.size.x, PixelFont.LINE),
				Lang.t(EMPTY_TEXTS[tab]), Palette.WOOD[3])
		PixelUi.accent_button(self, action_rect(view, content_left, content_right), Lang.t(ACTION_LABELS[tab]), age,
				live and _pressed == Target.ACTION)
	var captive_count := captives_count()
	var fit := rows_fit(view, captive_count > 0)
	var scroll := list.size() > fit
	first = clampi(first, 0, max_first(list.size(), fit))
	for slot in mini(fit, list.size() - first):
		_draw_row(row_rect(content_left, content_right, slot, scroll), list[first + slot], first + slot, live, age)
	if scroll:
		_draw_scroll(view, list.size(), fit, live, age)
	if captive_count > 0:
		PixelUi.framed_button(self, captives_rect(view, content_left, content_right),
				"..." if captives_busy else captives_text(captive_count, grid.age()), age,
				live and _pressed == Target.CAPTIVES, captives_busy)
	_draw_footer(view, age)
	var price := queue.next_slot_price()
	if tab == Tab.BUILDINGS and price >= 0:
		var short := economy != null and economy.amounts[EconomyConfig.Res.GOLD] < price
		var buy := buy_rect(view, content_right)
		PixelUi.framed_button(self, buy, "", age, live and _pressed == Target.BUY, false)
		PixelFont.draw_centered(self, buy, Lang.t(BUY_LABEL) % price, Palette.ACCENT if short else Palette.INK)
	if shows_ad():
		PixelUi.framed_button(self, ad_rect(view, content_right), "..." if ad_busy else Lang.t(AD_LABEL), age,
				live and _pressed == Target.AD, ad_busy)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), age,
			live and _pressed == Target.CLOSE, false)
	if not live:
		_draw_confirm(view, age)


## Czerwona plakietka z liczbą zleceń za nazwą zakładki (nieaktywna zakładka stoi TAB_DROP niżej).
func _draw_tab_badge(r: Rect2, label: String, count: int, active: bool) -> void:
	var text := PixelUi.badge_text(count)
	var w := PixelFont.text_width(text) + 2
	var x := floorf(r.get_center().x + PixelFont.text_width(label) / 2.0) + 4
	var y := r.position.y + (3.0 if active else 3.0 + PixelUi.TAB_DROP)
	var badge := Rect2(x, y, w, PixelUi.BADGE_H)
	draw_rect(badge.grow(1), Palette.SHADOW)
	draw_rect(badge, Palette.ACCENT)
	PixelFont.draw_text(self, badge.position + Vector2(1, 0), text, Palette.INK)


## Stopka: na Budynkach młotek, a na Badaniach księga i kwadraciki miejsc kolejki (zajęte złote, wolne ciemne),
## na Jednostkach miecz i stan armii.
func _draw_footer(view: Vector2, age: int) -> void:
	var y := Hud.row_y(view)
	var icon_y := y + floorf((Hud.BUTTON_SIZE.y - PixelIcons.HUD_MENU_SIZE) / 2.0)
	var x := content_left
	if tab == Tab.UNITS:
		PixelIcons.draw_battle(self, Vector2(x, icon_y), PixelIcons.BATTLE_SWORD)
		PixelFont.draw_text(self, Vector2(x + PixelIcons.HUD_MENU_SIZE + 3, y + 4),
				army_text(recruitment, grid), Palette.INK)
		return
	var on_research := tab == Tab.RESEARCH
	PixelIcons.draw_hud_menu(self, Vector2(x, icon_y), 1 if on_research else 0)
	var capacity := research.researchers() + research.waiting_capacity() if on_research else queue.capacity()
	var used := counts()[tab]
	x += PixelIcons.HUD_MENU_SIZE + 3
	var pip_y := y + floorf((Hud.BUTTON_SIZE.y - SLOT_PIP) / 2.0)
	for i in capacity:
		var pip := Rect2(x + i * (SLOT_PIP + SLOT_PIP_GAP), pip_y, SLOT_PIP, SLOT_PIP)
		draw_rect(pip, Palette.SHADOW)
		draw_rect(pip.grow(-1), Palette.THATCH[2] if i < used else PixelUi.frame_ramp(age)[0])


func _draw_row(r: Rect2, row: Dictionary, i: int, live: bool, age: int) -> void:
	if bool(row.get("header", false)):
		var title := row["title"] as String
		PixelFont.draw_text(self, r.position + Vector2(1, 3), title, Palette.THATCH[2])
		var lx := r.position.x + PixelFont.text_width(title) + 5
		PixelUi.divider_line(self, lx, r.end.x, r.position.y + 6)
		return
	var waiting := bool(row["waiting"])
	var pressed := live and _pressed == Target.ROW + i
	PixelUi.frame(self, r, age, pressed, waiting and not pressed)
	var x := r.position.x + 3
	var second: String = row.get("level", row.get("squad", "")) as String
	PixelFont.draw_text(self, Vector2(x + SECOND_X, r.position.y + 3), second, Palette.THATCH[2])
	var right := r.end.x - 3
	if tab == Tab.BUILDINGS:
		var c := cancel_rect(r)
		PixelUi.frame(self, c, age, live and _pressed == Target.CANCEL + i or confirm_id == int(row["id"]))
		PixelUi.close_cross(self, c, Palette.ACCENT)
		right = c.position.x - 4
	var time := (PixelFont.TIME_MARK + (row["time"] as String)) if waiting else row["time"] as String
	PixelFont.draw_right(self, right, r.position.y + 3, time, Palette.WOOD[3] if waiting else Palette.INK)
	var name := row["title"] as String
	if tab == Tab.RESEARCH:
		name = ResearchPanel.fit_text(name, int(right - x) - PixelFont.text_width(time) - 4)
	PixelFont.draw_text(self, Vector2(x, r.position.y + 3), name, Palette.WOOD[3] if waiting else Palette.INK)
	var progress := int(row["progress"])
	if progress >= 0:
		# pasek postępu 2 px u dołu wiersza, w kolorze proporców epoki, w całych pikselach
		var w := int(r.size.x) - 4
		var fill := w * progress / 1000
		var bar := Rect2(r.position.x + 2, r.end.y - 4, w, 2)
		draw_rect(bar, PixelUi.frame_ramp(age)[0])
		draw_rect(Rect2(bar.position, Vector2(fill, 2)),
				Palette.FLAG_ACCENTS[clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1)])


## Strzałki i pasek przewijania przy prawym brzegu listy (jak Ranking).
func _draw_scroll(view: Vector2, count: int, fit: int, live: bool, age: int) -> void:
	var up := up_rect(content_right)
	var down := down_rect(view, content_right, captives_count() > 0)
	PixelUi.framed_arrow_button(self, up, Vector2i.UP, age, live and _pressed == Target.UP)
	PixelUi.framed_arrow_button(self, down, Vector2i.DOWN, age, live and _pressed == Target.DOWN)
	var x := floorf(up.get_center().x - SCROLLBAR_W / 2.0)
	var top := up.end.y + 2
	var h := down.position.y - 2 - top
	draw_rect(Rect2(x, top, SCROLLBAR_W, h), PixelUi.frame_ramp(age)[0])
	var thumb := maxi(4, int(h) * fit / count)
	var y := top + (h - thumb) * first / maxi(1, max_first(count, fit))
	draw_rect(Rect2(x, y, SCROLLBAR_W, thumb), Palette.THATCH[2])


## Okienko anulowania: pytanie, zwrot kosztu z ikonami, Tak (czerwony napis) i Nie.
func _draw_confirm(view: Vector2, age: int) -> void:
	var c := confirm_rect(view)
	PixelUi.popup(self, view, c, Lang.t(CONFIRM_TITLE))
	PixelFont.draw_centered(self, Rect2(c.position.x, c.position.y + 10, c.size.x, PixelFont.LINE),
			confirm_question(queue, confirm_id), Palette.INK)
	PixelFont.draw_centered(self, Rect2(c.position.x, c.position.y + 21, c.size.x, PixelFont.LINE),
			refund_text(queue, confirm_id), Palette.THATCH[2])
	var yes := confirm_button_rect(view, true)
	PixelUi.framed_button(self, yes, "", age, _pressed == Target.YES, false)
	PixelFont.draw_centered(self, yes, Lang.t(YES_LABEL), Palette.ACCENT)
	PixelUi.framed_button(self, confirm_button_rect(view, false), Lang.t(NO_LABEL), age, _pressed == Target.NO, false)
