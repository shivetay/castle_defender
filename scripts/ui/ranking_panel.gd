class_name RankingPanel
extends Node2D
## Rankingi z karty Strażnicy, na przyciemnionym zamku. Trzy widoki o tym samym układzie: PvP (#27)
## Atak (punkty za ataki na graczy) i Obrona (punkty za obronę przed nimi) oraz osobny ranking PvE
## (#242, punkty za zdobyte zamki-boty). Każda tabela jest jednej epoki: zakładki otwartych epok (Ages.OPEN_COUNT)
## w kolumnie po lewej (ADR 0177), na start epoka gracza, a wybrana zostaje przy zmianie widoku. Wiersz: miejsce, portret władcy, imię gracza, nazwa zamku i punkty; własny wiersz jest
## w kolorze proporców epoki, a gdy gracz jest poza 20 najlepszymi, stoi pod nimi. Wygląd (#673): panel w ramce epoki
## z tytułem na wstędze, widoki na zakładkach nad panelem, wiersze w ramkach z portretem na tarczy herbowej,
## miejsca 1–3 w kolorach medali, strzałki przewijania przy liście i Wróć jako strzała. Punkty liczy serwer
## (RankingBoard), panel tylko je pokazuje. Lista przewija się przeciąganiem o całe wiersze.
## Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
## Czwarta zakładka, Chwała (#877, ADR 0100, 0114), to Sala chwały: top 4 każdego rozliczonego sezonu od najnowszego,
## w krótszych wierszach (miejsce, odznaka ligi z sezonu, nick), nad nimi skrzynia „Nagrody top 4”: dotknięcie
## pokazuje podium z nagrodami top 4 otwartego sezonu (trofeum zwycięzcy z miejscem i nagroda główna), a następne
## dotknięcie w dowolnym miejscu (także Wróć) je zamyka. Salę daje ta sama Edge Function (HallOfFame), dla wszystkich epok naraz.
@warning_ignore_start("integer_division")

## Gracz przełączył widok albo epokę: main prosi serwer o tabelę tego rodzaju (RankingBoard.Kind, także Salę chwały)
## i epoki.
signal table_changed(kind: int, age: int)
## Nowy komunikat do dolnego paska HUD-u (miejsce gracza, wczytywanie, błąd).
signal message_changed(text: String)
signal closed

enum Target { NONE = -1, ATTACK, DEFENSE, PVE, HALL, CLOSE, UP, DOWN, CHEST, ERA = 20 }
enum Load { OFFLINE, LOADING, DONE, FAILED }

## Tytuł według RankingBoard.Kind.
const TITLES: Array[String] = ["Ranking PvP", "Ranking PvP", "Ranking PvE", "Sala chwały"]
const LOAD_TEXTS: Array[String] = ["Brak gońców", "Wczytuję...", "", "Goniec nie wrócił"]
const OFFLINE_MESSAGE := "Ranking czeka na gońca z kancelarii"
const LOADING_MESSAGE := "Wczytuję ranking"
const FAILED_MESSAGE := "Kancelaria milczy, spróbuj później"
const EMPTY_TEXTS: Array[String] = ["Nikt w tej epoce nie atakował graczy",
	"Nikt w tej epoce nie bronił się przed graczem", "Nikt w tej epoce nie zdobył zamku-bota",
	"Sala chwały jest pusta"]
## Druga linia pustej Sali chwały.
const HALL_EMPTY_HINT := "Top 4 sezonu trafia tu 48 h po jego końcu"
## Przyciski widoków w kolejności RankingBoard.Kind (i Target).
const TAB_LABELS: Array[String] = ["Atak", "Obrona", "PvE", "Chwała"]
const CLOSE_LABEL := "Wróć"
## Górna krawędź panelu: zakładki stoją na niej, wstęga z tytułem wystaje nad nią.
const PANEL_TOP := Hud.BAR_H + 15
const TAB_H := 12
const TAB_PAD := 10
## Pierwszy wiersz pod wstęgą.
const LIST_Y := PANEL_TOP + PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 1
## Wiersz w ramce 26 px (portret 22 na tarczy) i 1 px odstępu.
const ROW_H := 27
## Indeks linii z nickiem w row_lines (rysowana z nagrodami na pokaz, ShowcaseLine).
const NAME_LINE := 1
## Wiersze i strzałki od ramki panelu.
const LIST_INSET := PixelUi.PANEL_BORDER + 2
## Szerokość kolumny z miejscem (najwyżej „99999.” mieści się w kolumnie i nie zachodzi na portret).
const PLACE_W := 26
## Zakładki epok w kolumnie przy lewej ramce (ADR 0177): tylko epoki otwarte dla gracza, razem na wysokość listy.
const ERA_W := 18
const ERA_GAP := 2
## Złoty znacznik epoki gracza, gdy ogląda inną.
const ERA_MARK := 3
## Tarcza herbowa za portretem (#673, jak w widoku władcy).
const CREST_SIZE := Vector2(PortraitArt.SIZE + 2, 24)
## Strzałki przewijania 12×12 w kolumnie przy prawej ramce, między nimi pasek przewijania.
## Wiersz Sali chwały: linia tekstu z odznaką ligi (8 px) i 2 px odstępu.
const HALL_ROW_H := 10
## Skrzynia z nagrodami top 4 nad Salą: cel dotyku 12×12 i napis obok, potem 1 px odstępu.
const CHEST := 12
const CHEST_LABEL := "Nagrody top 4"
## Podium (#877): tytuł, stopnie w kolejności od lewej (2, 1, 3, 4) i ich wysokości według miejsca, stopka.
const PODIUM_TITLE := "Nagrody top 4 w tym sezonie"
const PODIUM_ORDER: Array[int] = [2, 1, 3, 4]
const PODIUM_STEP_H: Array[int] = [30, 24, 18, 12]
const PODIUM_GAP := 3
const PODIUM_FOOT := "Sala chwały i trofeum dla top 4 od Złotej, 48 h po końcu sezonu"
## Liga, w której kolorach rysuje się trofeum zwycięzcy na podium (Złota, próg top 4).
const PODIUM_LEAGUE := 4
const ARROW := 12
const SCROLLBAR_W := 2

var kind: int = RankingBoard.Kind.ATTACK
var rows: Array[RankingBoard.Row] = []
## Sala chwały (widok HALL).
var hall := HallOfFame.Board.new()
var load: int = Load.OFFLINE
## Epoka gracza i epoka oglądanej tabeli (0 = epoka I).
var player_age := 0
var view_age := 0
## Pierwszy widoczny wiersz.
var scroll := 0
## Podium z nagrodami top 4 otwarte nad Salą chwały.
var podium_open := false
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE
var _drag := 0.0
## Tabele z tego otwarcia, klucz (rodzaj, epoka): powrót do widoku albo epoki nie czeka drugi raz na serwer.
var _cache: Dictionary[Vector2i, Array] = {}
## Sala chwały z tego otwarcia; null, gdy jeszcze nie przyszła.
var _hall_cache: HallOfFame.Board


## Otwiera ranking `start_kind` na epoce gracza `age`; `online`: main poprosi serwer (table_changed).
func open(age: int, online: bool, start_kind: int = RankingBoard.Kind.ATTACK) -> void:
	player_age = age
	view_age = clampi(age, 0, Ages.OPEN_COUNT - 1)
	_cache.clear()
	_hall_cache = null
	visible = true
	podium_open = false
	_pressed = Target.NONE
	_show(start_kind, online)


## Odpowiedź serwera; odpowiedź na inny widok albo inną epokę niż bieżące trafia tylko do pamięci.
func set_rows(for_kind: int, for_age: int, new_rows: Array[RankingBoard.Row], ok: bool) -> void:
	if ok:
		_cache[Vector2i(for_kind, for_age)] = new_rows
	if for_kind != kind or for_age != view_age or load != Load.LOADING:
		return
	load = Load.DONE if ok else Load.FAILED
	rows = new_rows if ok else [] as Array[RankingBoard.Row]
	scroll = start_scroll(rows, visible_rows(_view()))
	message_changed.emit(message())
	queue_redraw()


## Odpowiedź serwera z Salą chwały (#877); gdy gracz jest w innym widoku, trafia tylko do pamięci.
func set_hall(board: HallOfFame.Board, ok: bool) -> void:
	if ok:
		_hall_cache = board
	if kind != RankingBoard.Kind.HALL or load != Load.LOADING:
		return
	load = Load.DONE if ok else Load.FAILED
	hall = board if ok else HallOfFame.Board.new()
	scroll = 0
	message_changed.emit(message())
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


func status_text() -> String:
	return Lang.t(LOAD_TEXTS[load])


## Komunikat do dolnego paska: miejsce gracza albo zachęta, a bez tabeli stan wczytywania.
func message() -> String:
	match load:
		Load.DONE:
			if kind == RankingBoard.Kind.HALL:
				return HallOfFame.summary(hall)
			return RankingBoard.summary(rows, kind, view_age, player_age)
		Load.LOADING:
			return Lang.t(LOADING_MESSAGE)
		Load.FAILED:
			return Lang.t(FAILED_MESSAGE)
	return Lang.t(OFFLINE_MESSAGE)


func _show(new_kind: int, online: bool) -> void:
	kind = new_kind
	var key := Vector2i(kind, view_age)
	podium_open = false
	scroll = 0
	_drag = 0.0
	if kind == RankingBoard.Kind.HALL and _hall_cache != null:
		hall = _hall_cache
		load = Load.DONE
	elif _cache.has(key):
		# nowa lista: `rows` bywa tą samą tablicą co tabela innego widoku w pamięci
		var cached: Array[RankingBoard.Row] = []
		cached.assign(_cache[key])
		rows = cached
		load = Load.DONE
		scroll = start_scroll(rows, visible_rows(_view()))
	else:
		rows = [] as Array[RankingBoard.Row]
		hall = HallOfFame.Board.new()
		load = Load.LOADING if online else Load.OFFLINE
		if online:
			table_changed.emit(kind, view_age)
	message_changed.emit(message())
	queue_redraw()


## Rozmiar widoku (poza drzewem, w testach, ekran 320×180).
func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if bounds.x != content_left or bounds.y != content_right:
		content_left = bounds.x
		content_right = bounds.y
		queue_redraw()


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func title_text(age: int, for_kind: int = RankingBoard.Kind.ATTACK) -> String:
	if for_kind == RankingBoard.Kind.HALL:
		return Lang.t(TITLES[for_kind])  # Sala chwały jest wspólna dla wszystkich epok
	return "%s: %s" % [Lang.t(TITLES[clampi(for_kind, 0, TITLES.size() - 1)]), TargetSearch.age_label(age)]


## Panel listy: od PANEL_TOP do 3 px nad rzędem przycisków.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left, PANEL_TOP, right - left, Hud.row_y(view) - 3 - PANEL_TOP)


## Dolna granica wierszy: wnętrze panelu.
static func list_bottom(view: Vector2) -> float:
	return Hud.row_y(view) - 3 - PixelUi.PANEL_BORDER


## Ile całych wierszy mieści się w panelu pod wstęgą.
static func visible_rows(view: Vector2) -> int:
	return maxi(1, int((list_bottom(view) - LIST_Y + 1) / ROW_H))


## Pierwszy wiersz Sali chwały: pod skrzynią z nagrodami, gdy jest.
static func hall_top(has_reward: bool) -> float:
	return LIST_Y + (CHEST + 1 if has_reward else 0)


## Skrzynia z nagrodami top 4 przy lewym rogu listy, razem z napisem (cel dotyku).
static func chest_rect(left: float) -> Rect2:
	return Rect2(left + LIST_INSET, LIST_Y, CHEST + 3 + PixelFont.text_width(Lang.t(CHEST_LABEL)), CHEST)


## Okno podium: całe wnętrze panelu pod wstęgą.
static func podium_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left + LIST_INSET, LIST_Y, right - left - 2 * LIST_INSET, list_bottom(view) - LIST_Y)


## Linie stopki podium zawinięte do szerokości okna.
static func podium_foot(box: Rect2) -> PackedStringArray:
	return PixelFont.wrap(Lang.t(PODIUM_FOOT), int(box.size.x) - 8, 2)


## Stopnie podium w oknie `box` (indeks = miejsce - 1): kolumny w kolejności PODIUM_ORDER, nad stopką.
static func podium_steps(box: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	out.resize(PODIUM_ORDER.size())
	var col_w := floorf((box.size.x - 8 - PODIUM_GAP * (PODIUM_ORDER.size() - 1)) / PODIUM_ORDER.size())
	var base := box.end.y - 3 - podium_foot(box).size() * PixelFont.LINE - 2
	for i in PODIUM_ORDER.size():
		var place := PODIUM_ORDER[i]
		var h := PODIUM_STEP_H[place - 1]
		out[place - 1] = Rect2(box.position.x + 4 + i * (col_w + PODIUM_GAP), base - h, col_w, h)
	return out


## Ile wierszy Sali chwały mieści się w panelu.
static func hall_visible_rows(view: Vector2, has_reward: bool) -> int:
	return maxi(1, int((list_bottom(view) - hall_top(has_reward) + 1) / HALL_ROW_H))


## Wiersz `i` Sali chwały: od lewej ramki, bo Sala nie ma kolumny epok.
static func hall_row_rect(i: int, left: float, right: float, has_reward: bool) -> Rect2:
	var x := left + LIST_INSET
	return Rect2(x, hall_top(has_reward) + i * HALL_ROW_H, rows_right(right) - x, HALL_ROW_H - 1)


static func max_scroll(count: int, shown: int) -> int:
	return maxi(0, count - shown)


## Przewinięcie na start: od góry, chyba że własny wiersz jest niżej niż ekran; wtedy tak, żeby
## był ostatnim widocznym.
static func start_scroll(list: Array[RankingBoard.Row], shown: int) -> int:
	for i in list.size():
		if list[i].is_me:
			return clampi(i - shown + 1, 0, max_scroll(list.size(), shown))
	return 0


## Prawa krawędź wierszy: przed kolumną przewijania.
static func rows_right(right: float) -> float:
	return right - LIST_INSET - ARROW - 3


## Wiersz `i` tabeli, na prawo od kolumny epok.
static func row_rect(i: int, left: float, right: float) -> Rect2:
	var x := left + LIST_INSET + ERA_W + ERA_GAP
	return Rect2(x, LIST_Y + i * ROW_H, rows_right(right) - x, ROW_H - 1)


## Zakładka epoki `a` w kolumnie przy lewej ramce; wszystkie razem są tak wysokie jak widoczne wiersze.
static func era_rect(a: int, view: Vector2, left: float) -> Rect2:
	var room := visible_rows(view) * ROW_H - 1
	var h := floorf(float(room - (Ages.OPEN_COUNT - 1) * ERA_GAP) / Ages.OPEN_COUNT)
	return Rect2(left + LIST_INSET, LIST_Y + a * (h + ERA_GAP), ERA_W, h)


## Epoka pod punktem `p` albo -1.
static func era_at(p: Vector2, view: Vector2, left: float) -> int:
	for a in Ages.OPEN_COUNT:
		if era_rect(a, view, left).has_point(p):
			return a
	return -1


## Zakładki widoków (Atak, Obrona, PvE) na górnej krawędzi panelu, wyrównane do jego prawego rogu.
static func tab_rect(k: int, right: float) -> Rect2:
	var x := right - PixelUi.PANEL_BORDER
	for i in range(TAB_LABELS.size() - 1, k - 1, -1):
		x -= PixelFont.text_width(Lang.t(TAB_LABELS[i])) + TAB_PAD + (Hud.BUTTON_GAP if i < TAB_LABELS.size() - 1 else 0)
	return Rect2(x, PANEL_TOP - TAB_H, PixelFont.text_width(Lang.t(TAB_LABELS[k])) + TAB_PAD, TAB_H)


## Wstęga z tytułem przy lewym rogu panelu (wyśrodkowana nachodziłaby na zakładki).
static func ribbon_rect(view: Vector2, left: float, right: float, title: String) -> Rect2:
	return PixelUi.ribbon_rect(panel_rect(view, left, right), title)


static func up_rect(right: float) -> Rect2:
	return Rect2(right - LIST_INSET - ARROW, LIST_Y, ARROW, ARROW)


static func down_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(right - LIST_INSET - ARROW, list_bottom(view) - ARROW - 1, ARROW, ARROW)


## Tarcza za portretem w wierszu `r`.
static func crest_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(PLACE_W - 1, 1), CREST_SIZE)


## Kolor miejsca: 1–3 w kolorach medali (złoto, srebro, brąz), dalej INK.
static func place_color(place: int) -> Color:
	match place:
		1: return Palette.THATCH[2]
		2: return Palette.STONE[2]
		3: return Palette.WOOD[3]
	return Palette.INK


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


static func target_at(p: Vector2, view: Vector2, left: float, right: float) -> int:
	for k in TAB_LABELS.size():
		if tab_rect(k, right).has_point(p):
			return k  # Target.ATTACK, DEFENSE, PVE i HALL mają numery RankingBoard.Kind
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if up_rect(right).has_point(p):
		return Target.UP
	if down_rect(view, right).has_point(p):
		return Target.DOWN
	return Target.NONE


## Linie tekstu wiersza [pozycja względem wiersza, tekst, kolor], przycięte do szerokości `w`.
static func row_lines(r: RankingBoard.Row, w: int) -> Array:
	var points := str(r.points)
	var text_x := PLACE_W + PortraitArt.SIZE + 3
	var text_w := name_width(r, w)
	return [
		[Vector2(PLACE_W - 2 - PixelFont.text_width("%d." % r.place), 9), "%d." % r.place, place_color(r.place)],
		[Vector2(text_x, 4), TargetPicker.fit(r.player_name, text_w), Palette.INK],
		[Vector2(text_x, 13), TargetPicker.fit(r.castle_name, text_w), Palette.THATCH[2]],
		[Vector2(w - 4 - PixelFont.text_width(points), 9), points, Palette.INK],
	]


## Szerokość linii z nickiem i nazwą zamku: od portretu do odznaki ligi albo punktów.
static func name_width(r: RankingBoard.Row, w: int) -> int:
	return w - PLACE_W - PortraitArt.SIZE - 3 - PixelFont.text_width(str(r.points)) - 6 \
			- (badge_w() if r.league >= 0 else 0)


## Miejsce na odznakę ligi (#640) przed punktami: odznaka i odstęp.
static func badge_w() -> int:
	return PixelIcons.LEAGUE_BADGE_SIZE.x + 3


## Odznaka ligi w wierszu `r` (#640): na wysokości punktów, tuż przed nimi.
static func badge_pos(r: Rect2, row: RankingBoard.Row) -> Vector2:
	var points_x := r.size.x - 4 - PixelFont.text_width(str(row.points))
	return r.position + Vector2(points_x - badge_w(), 8)


## Linie wiersza Sali chwały [pozycja względem wiersza, tekst, kolor]: nagłówek „Sezon N” albo miejsce i nick
## (po odznace ligi), przycięty do szerokości `w`. Puste miejsce i usunięte konto są przygaszone.
static func hall_lines(l: HallOfFame.Line, w: int) -> Array:
	if l.place == 0:
		return [[Vector2(2, 1), Lang.t("Sezon %d") % SeasonNumbers.shown(l.season), Palette.THATCH[2]]]
	var text_x := PLACE_W + badge_w()
	var col := Palette.WOOD[3] if l.empty or l.deleted else Palette.INK
	return [
		[Vector2(PLACE_W - 2 - PixelFont.text_width("%d." % l.place), 1), "%d." % l.place, place_color(l.place)],
		[Vector2(text_x, 1), TargetPicker.fit(l.player_name, w - text_x - 2), col],
	]


## Odznaka ligi w wierszu Sali chwały: między miejscem a nickiem.
static func hall_badge_pos(r: Rect2) -> Vector2:
	return r.position + Vector2(PLACE_W, 1)


## Nowe przewinięcie po przeciągnięciu o `dy` px (w górę przewija w dół listy), o całe wiersze wysokości `row_h`;
## zwraca [przewinięcie, reszta przeciągnięcia].
static func drag_scroll(current: int, acc: float, dy: float, count: int, shown: int, row_h: int = ROW_H) -> Array:
	var total := acc + dy
	var steps := int(total / row_h)  # w stronę zera, więc reszta ma ten sam znak co przeciągnięcie
	var next := clampi(current - steps, 0, max_scroll(count, shown))
	return [next, total - steps * row_h]


## Liczba wierszy bieżącego widoku.
func _count() -> int:
	return hall.lines.size() if kind == RankingBoard.Kind.HALL else rows.size()


## Czy nad Salą stoi skrzynia z nagrodami (trwa sezon ze znaną nagrodą główną).
func has_chest() -> bool:
	return kind == RankingBoard.Kind.HALL and load == Load.DONE and not hall.top_reward_text.is_empty()


## Ile wierszy bieżącego widoku mieści się w panelu.
func _shown(view: Vector2) -> int:
	if kind == RankingBoard.Kind.HALL:
		return hall_visible_rows(view, not hall.top_reward_text.is_empty())
	return visible_rows(view)


func _activate(t: int) -> void:
	match t:
		Target.ATTACK, Target.DEFENSE, Target.PVE, Target.HALL:
			if t != kind:
				_show(t, load != Load.OFFLINE)
		Target.CHEST:
			podium_open = has_chest()
		Target.UP, Target.DOWN:
			var shown := _shown(_view())
			scroll = clampi(scroll + (1 if t == Target.DOWN else -1), 0, max_scroll(_count(), shown))
		Target.CLOSE:
			close()
		_:
			if t >= Target.ERA and t - Target.ERA != view_age:
				view_age = t - Target.ERA
				_show(kind, load != Load.OFFLINE)
	queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var drag := event as InputEventScreenDrag
	if drag != null:
		get_viewport().set_input_as_handled()
		var row_h := HALL_ROW_H if kind == RankingBoard.Kind.HALL else ROW_H
		var res := drag_scroll(scroll, _drag, drag.relative.y, _count(), _shown(view), row_h)
		_drag = res[1] as float
		if res[0] as int != scroll:
			scroll = res[0] as int
			queue_redraw()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	if podium_open:
		# podium zamyka dotknięcie w dowolnym miejscu, także Wróć (ranking zostaje otwarty)
		if not touch.pressed:
			podium_open = false
			SoundFx.click()
			queue_redraw()
		return
	var t := target_at(touch.position, view, content_left, content_right)
	if t == Target.NONE and has_chest() and chest_rect(content_left).has_point(touch.position):
		t = Target.CHEST
	if t == Target.NONE and kind != RankingBoard.Kind.HALL:
		var era := era_at(touch.position, view, content_left)
		if era >= 0:
			t = Target.ERA + era
	if touch.pressed:
		_pressed = t
		_drag = 0.0
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	if was != Target.NONE and t == was:
		SoundFx.click()
		_activate(was)
	queue_redraw()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, ta)
	for k in TAB_LABELS.size():
		PixelUi.tab(self, tab_rect(k, content_right), Lang.t(TAB_LABELS[k]), ta, k == kind, _pressed == k)
	PixelUi.ribbon(self, box, title_text(view_age, kind), ta)
	if kind != RankingBoard.Kind.HALL:
		_draw_eras(view)
	var shown := _shown(view)
	var list_x := hall_row_rect(0, content_left, content_right, false).position.x if kind == RankingBoard.Kind.HALL \
			else row_rect(0, content_left, content_right).position.x
	var list := Rect2(list_x, LIST_Y, box.end.x - LIST_INSET - list_x, list_bottom(view) - LIST_Y)
	if load == Load.DONE and _count() == 0:
		if kind == RankingBoard.Kind.HALL:
			_draw_chest()
			PixelFont.draw_centered(self, list.grow_individual(0, 0, 0, -PixelFont.LINE), Lang.t(EMPTY_TEXTS[kind]), Palette.WOOD[3])
			PixelFont.draw_centered(self, list.grow_individual(0, -PixelFont.LINE, 0, 0), Lang.t(HALL_EMPTY_HINT), Palette.WOOD[3])
		else:
			PixelFont.draw_centered(self, list, Lang.t(EMPTY_TEXTS[kind]), Palette.WOOD[3])
	elif load != Load.DONE:
		PixelFont.draw_centered(self, list, status_text(), Palette.WOOD[3])
	elif kind == RankingBoard.Kind.HALL:
		_draw_chest()
		var has_reward := not hall.top_reward_text.is_empty()
		for i in mini(shown, hall.lines.size() - scroll):
			_draw_hall_row(hall_row_rect(i, content_left, content_right, has_reward), hall.lines[scroll + i])
	else:
		for i in mini(shown, rows.size() - scroll):
			_draw_row(row_rect(i, content_left, content_right), rows[scroll + i])
	if podium_open:
		_draw_podium(podium_rect(view, content_left, content_right))
	else:
		_draw_scroll(view, shown)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)


## Kolumna epok: wybrana w kolorze proporców, epoka gracza ze złotym znacznikiem, gdy ogląda inną.
func _draw_eras(view: Vector2) -> void:
	var ta := PixelUi.theme_age
	for a in Ages.OPEN_COUNT:
		var r := era_rect(a, view, content_left)
		var on := a == view_age
		PixelUi.frame(self, r, ta, on or _pressed == Target.ERA + a)
		if on:
			draw_rect(r.grow(-2), Palette.FLAG_ACCENTS[clampi(ta, 0, Palette.FLAG_ACCENTS.size() - 1)])
		PixelFont.draw_centered(self, r, BotRoster.age_name(a), Palette.INK if on else Palette.WOOD[3])
		if a == player_age and not on:
			draw_rect(Rect2(r.end.x - 2 - ERA_MARK, r.position.y + 2, ERA_MARK, ERA_MARK), Palette.THATCH[2])


## Wiersz w ramce epoki: własny w kolorze proporców z tekstem w INK, portret na tarczy herbowej, odznaka ligi
## przed punktami w trwającym sezonie (#640).
func _draw_row(r: Rect2, row: RankingBoard.Row) -> void:
	var ta := PixelUi.theme_age
	PixelUi.frame(self, r, ta)
	if row.is_me:
		draw_rect(r.grow(-2), Palette.FLAG_ACCENTS[clampi(ta, 0, Palette.FLAG_ACCENTS.size() - 1)])
	PortraitSets.draw_shield(self, crest_rect(r), row.showcase.portrait_set, ta)
	draw_texture(PortraitSets.portrait_texture(row.ruler, row.showcase.portrait_set, row.showcase.variant(row.ruler)),
			r.position + Vector2(PLACE_W, 1))
	var lines := row_lines(row, int(r.size.x))
	for k in lines.size():
		var line: Array = lines[k]
		var col := line[2] as Color
		if row.is_me:
			col = Palette.INK
		if k == NAME_LINE:
			# nick z herbem, odznaką i tytułem na pokaz (#832, ADR 0108)
			ShowcaseLine.draw(self, r.position + (line[0] as Vector2), row.showcase, row.player_name,
					name_width(row, int(r.size.x)), col)
		else:
			PixelFont.draw_text(self, r.position + (line[0] as Vector2), line[1] as String, col)
	PixelIcons.draw_league_badge(self, badge_pos(r, row), row.league)


## Skrzynia „Nagrody top 4” nad Salą chwały, gdy trwa sezon ze znaną nagrodą główną.
func _draw_chest() -> void:
	if hall.top_reward_text.is_empty():
		return
	var r := chest_rect(content_left)
	var on := _pressed == Target.CHEST or podium_open
	PixelIcons.draw_chest(self, Rect2(r.position, Vector2(CHEST, CHEST)), on)
	PixelFont.draw_text(self, r.position + Vector2(CHEST + 3, 2), Lang.t(CHEST_LABEL), Palette.THATCH[2], on)


## Podium z nagrodami top 4 (#877): okno w ramce epoki na liście, stopnie 2–1–3–4 z numerem miejsca (kolory medali
## giną na drewnie stopnia, więc INK), nad każdym
## trofeum zwycięzcy z tym miejscem (w kolorach Złotej) i nagroda główna, pod nimi stopka z progiem i czasem.
func _draw_podium(box: Rect2) -> void:
	var ta := PixelUi.theme_age
	PixelUi.panel(self, box, ta)
	PixelFont.draw_centered(self, Rect2(box.position.x, box.position.y + 3, box.size.x, PixelFont.LINE), Lang.t(PODIUM_TITLE),
			Palette.THATCH[2])
	var steps := podium_steps(box)
	var words := PixelFont.wrap(Lang.t(hall.top_reward_text), int(steps[0].size.x), 2)
	for place in range(1, steps.size() + 1):
		var s := steps[place - 1]
		PixelUi.frame(self, s, ta)
		PixelFont.draw_centered(self, s, "%d." % place, Palette.INK)
		var trophy_y := s.position.y - 10
		draw_texture(BuildPanel.trophy_texture(PODIUM_LEAGUE, place), Vector2(floorf(s.get_center().x - 4), trophy_y))
		for i in words.size():
			var y := trophy_y - 2 - (words.size() - i) * PixelFont.LINE
			PixelFont.draw_centered(self, Rect2(s.position.x, y, s.size.x, PixelFont.LINE), words[i], Palette.INK)
	var foot := podium_foot(box)
	for i in foot.size():
		var y := box.end.y - 3 - (foot.size() - i) * PixelFont.LINE
		PixelFont.draw_centered(self, Rect2(box.position.x, y, box.size.x, PixelFont.LINE), foot[i], Palette.WOOD[3])


## Wiersz Sali chwały: nagłówek sezonu z kreską pod spodem albo miejsce; własny wpis w kolorze proporców epoki.
func _draw_hall_row(r: Rect2, l: HallOfFame.Line) -> void:
	var ta := PixelUi.theme_age
	if l.place == 0:
		draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), PixelUi.frame_ramp(ta)[0])
	elif l.is_me:
		draw_rect(r, Palette.FLAG_ACCENTS[clampi(ta, 0, Palette.FLAG_ACCENTS.size() - 1)])
	for line: Array in hall_lines(l, int(r.size.x)):
		var col := line[2] as Color
		if l.is_me:
			col = Palette.INK
		PixelFont.draw_text(self, r.position + (line[0] as Vector2), line[1] as String, col)
	if l.league >= 0:
		PixelIcons.draw_league_badge(self, hall_badge_pos(r), l.league)


## Strzałki przewijania i pasek między nimi, gdy wiersze się nie mieszczą.
func _draw_scroll(view: Vector2, shown: int) -> void:
	var count := _count()
	if count <= shown:
		return
	var ta := PixelUi.theme_age
	var up := up_rect(content_right)
	var down := down_rect(view, content_right)
	PixelUi.framed_arrow_button(self, up, Vector2i.UP, ta, _pressed == Target.UP)
	PixelUi.framed_arrow_button(self, down, Vector2i.DOWN, ta, _pressed == Target.DOWN)
	var x := floorf(up.get_center().x - SCROLLBAR_W / 2.0)
	var top := up.end.y + 2
	var h := down.position.y - 2 - top
	draw_rect(Rect2(x, top, SCROLLBAR_W, h), PixelUi.frame_ramp(ta)[0])
	var thumb := maxi(4, int(h) * shown / count)
	var y := top + (h - thumb) * scroll / max_scroll(count, shown)
	draw_rect(Rect2(x, y, SCROLLBAR_W, thumb), Palette.THATCH[2])
