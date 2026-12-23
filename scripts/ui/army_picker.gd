class_name ArmyPicker
extends Node2D
## Skład wyprawy (#653, #659, ADR 0063) w najwyżej 4 falach (#691, ADR 0070, ADR 0172): po „Planuj” na ekranie
## celów gracz układa oddziały w falach ataku. Lista ma wszystkie oddziały poza garnizonem Dworu i zwiadem.
## W ramkach epoki (#673): panel ze wstęgą i mieczem, nad nim zakładki „Fala 1” do „Fala 4” z licznikiem oddziałów
## względem limitu epoki, które wybierają aktywną falę. Oddziały to kafelki w 2 kolumnach: kwadrat z numerem fali,
## ikona klasy, nazwa, liczba i kolejność wejścia w fali („1.”, „2.” …). Kafelek z aktywnej fali jest jasny z zielonym
## numerem, wolny ciemny z pustym kwadratem, a z innej fali ciemny i przygaszony. Dotknięcie wolnego oddziału dodaje
## go na koniec aktywnej fali, oddziału z aktywnej fali go wyjmuje, a oddziału z innej fali przenosi go do aktywnej.
## Po przełączeniu zakładki jej oddziały są na górze listy, potem wolne, a na końcu z innych fal.
## Ruch ponad limit epoki, armii albo żywności (AttackPick.waves_limit) nie przechodzi i daje komunikat w pasku.
## Gdy w zamku stoi Dobosz (#1091, ADR 0230), oddziały aktywnej fali mają po prawej kwadrat z bębnem: dotknięcie przydziela
## im Dobosza albo go zabiera. Dobosz idzie z oddziałem także do innej fali, a własnego kafelka nie ma.
## Pod panelem suma wszystkich fal z ikonami: ludzie (#862), miejsca i żywność (pełny limit na czerwono). Dalej
## w kolorze proporców oddaje fale (w PvP dopiero wtedy rusza start ataku na serwerze), Wróć (strzała) wraca do
## wyboru celu. Przy wielu oddziałach strzałki z paskiem przewijają listę o rząd. Panel sam obsługuje dotyk, więc
## nic nie trafia do kamery ani do HUD.
@warning_ignore_start("integer_division")

## Zatwierdzony skład: fale i czy jedzie z nimi namiot medyka (#642).
signal confirmed(waves: Array, tent: bool)
signal closed
signal hint(message: String)
## Opłać nieopłacone machiny (#1327): złoto odejmuje serwer.
signal pay_requested

enum Target { NONE = -1, NEXT = 1, CLOSE = 2, UP = 3, TAB = 4, DOWN = 10, TENT = 11, PAY = 12, ROW = 100, DRUM = 1000 }

const TITLE := "Skład wyprawy"
const COLS := 2
## Wiersz namiotu medyka (#642): zysk po wygranej, a bez namiotu gdzie go zrobić.
const TENT_GAIN := "wróci %d%% rannych"
const TENT_MISSING := "brak, zrób w Szpitalu"
const TENT_MISSING_HINT := "Namiot medyka szkolisz w Szpitalu"
## Wiersz nieopłaconych machin (#1327) pod listą, nad namiotem: ile ich stoi i przycisk z kosztem w złocie.
const UNPAID_LABEL := "Nieopłacone machiny: %d"
const PAY_LABEL := "Opłać"
const PAY_SHORT_HINT := "Za mało złota, potrzeba %d"
const PAY_PAD := 10
const TILE_H := 16
const GAP := 3
## Zakładki fal nad panelem, przy prawej krawędzi: wysokość celu dotyku i odstęp tekstu od ramki. Na lewo od nich
## stoi wstęga, która wystaje nad panel.
const TAB_Y := Hud.BAR_H + 2
const TAB_H := 13
const TAB_PAD := 6
const PANEL_OUT := BuildPanel.PANEL_OUT
const PANEL_TOP := TAB_Y + TAB_H
const LIST_Y := PANEL_TOP + PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 3
## Kwadrat z numerem fali na kafelku i początek ikony klasy, nazwy.
const BOX := 10
const BADGE_X := 16
const NAME_X := 26
## Miejsce na kwadrat z bębnem przy prawej krawędzi kafelka (#1091); cel dotyku ma całą jego szerokość i wysokość.
const DRUM_W := 16
## Strzałki przewijania 12×12 z paskiem między nimi (jak Kolejka).
const ARROW := 12
const SCROLLBAR_W := 2
## Suma fal pod panelem: ikona, liczba, odstęp do następnej.
const LIMIT_GAP := 8
const NEXT_LABEL := "Dalej"
const CLOSE_LABEL := "Wróć"
const HINT := "Dotknij oddział: do fali albo z fali"
const DRUM_HINT := "Dotknij oddział albo bęben przy nim"
const DRUM_ADDED := "Dobosz idzie z oddziałem: %s"
const NO_DRUMMER := "Brak wolnego Dobosza, szkolą go Kwatery"
const EMPTY_HINT := "Dodaj co najmniej jeden oddział do fali 1"
const GAP_HINT := "Fala %d jest pusta: dodaj do niej oddział"
const FULL_HINT := "Fala %d pełna: najpierw wyjmij z niej oddział"

var recruitment: Recruitment
## Zapas złota na opłatę machin (#1327).
var economy: Economy
## Prośba o opłatę jest w drodze: przycisk czeka na odpowiedź serwera.
var paying := false
## Oddziały do wyboru (id w kolejności zamku).
var ids: Array[int] = []
## Te same oddziały w kolejności kafelków (_select_wave).
var rows_order: Array[int] = []
## Fale (#691): ATTACK_WAVES list id w kolejności dotknięć (kolejność wejścia w fali).
var waves: Array = AttackPick.empty_waves()
## Fala, do której trafia dotknięty oddział (0: 1. fala).
var active := 0
## Limity zamku: AttackPick.caps.
var limits: Array[int] = [0, 0, 0]
## Wolne namioty medyka (#642) albo -1: bez wiersza namiotu (zamek przed epoką III). `tent`: gracz go zaznaczył.
var tents := -1
var tent := false
## Ile procent rannych wróci z namiotem po wygranej (Research.attack_wounded_percent).
var tent_percent := 0
## Pierwszy widoczny rząd kafelków (przewijanie strzałkami).
var first_row := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

## Przycisk do podświetlenia przez samouczek (#57, TutorialHints): Target albo NONE.
var hint_target: int = Target.NONE
var _pressed: int = Target.NONE


## Otwiera listę oddziałów `available` z falami `selected` (AttackPick.resolve_waves) w limitach `caps`
## (AttackPick.caps). Aktywna jest 1. fala. `tent_count` i `percent`: wiersz namiotu (`tents`, `tent_percent`); namiot
## zaznacza się za każdym razem od nowa, bo przegrany atak go zabiera.
func open(rec: Recruitment, available: Array[int], selected: Array, caps: Array[int], tent_count: int = -1,
		percent: int = 0) -> void:
	recruitment = rec
	ids = available.duplicate()
	waves = AttackPick.empty_waves()
	for i in mini(selected.size(), waves.size()):
		for id: int in selected[i] as Array:
			if ids.has(id) and wave_of(id) < 0:
				(waves[i] as Array).append(id)
	limits = caps.duplicate()
	tents = tent_count
	tent = false
	tent_percent = percent
	_select_wave(0)
	visible = true
	_pressed = Target.NONE
	if is_inside_tree():
		fit_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	hint.emit(_idle_hint())
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	fit_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if hint_target != Target.NONE:
		queue_redraw()  # puls ramki samouczka (#57)


## Granice treści z widoku `view` i strefy bezpiecznej `safe` (jak BotPicker.fit_bounds).
func fit_bounds(view: Vector2, safe: Rect2) -> bool:
	var bounds := Hud.content_bounds(view, safe)
	if bounds.x == content_left and bounds.y == content_right:
		return false
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()
	return true


## Panel listy od PANEL_TOP do rzędu przycisków.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left - PANEL_OUT, PANEL_TOP, right - left + 2 * PANEL_OUT, Hud.row_y(view) - 3 - PANEL_TOP)


## Dół listy kafelków; lista kończy się nad `footers` wierszami na dole panelu (namiot #642, machiny #1327).
static func list_bottom(view: Vector2, footers: int = 0) -> float:
	return Hud.row_y(view) - 3 - PixelUi.PANEL_BORDER - 2 - footers * (TILE_H + GAP)


## Wiersz namiotu medyka na dole panelu, na całą szerokość treści.
static func tent_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left, list_bottom(view) - TILE_H, right - left, TILE_H)


## Wiersz nieopłaconych machin (#1327): na dole panelu, a z wierszem namiotu (`with_tent`) nad nim.
static func unpaid_rect(view: Vector2, left: float, right: float, with_tent: bool) -> Rect2:
	return Rect2(left, list_bottom(view, 1 if with_tent else 0) - TILE_H, right - left, TILE_H)


## Przycisk Opłać przy prawej krawędzi wiersza machin `row`, na szerokość napisu z kosztem `cost`.
static func pay_rect(row: Rect2, cost: int) -> Rect2:
	var w := PixelUi.cost_button_width(Lang.t(PAY_LABEL), cost) + PAY_PAD
	return Rect2(row.end.x - w, row.position.y, w, row.size.y)


## Ile rzędów kafelków mieści panel.
static func rows_fit(view: Vector2, footers: int = 0) -> int:
	return maxi(1, int((list_bottom(view, footers) - LIST_Y + GAP) / (TILE_H + GAP)))


## Rzędy kafelków przy `n` oddziałach.
static func row_count(n: int) -> int:
	return (n + COLS - 1) / COLS


static func max_first_row(n: int, fit: int) -> int:
	return maxi(0, row_count(n) - fit)


## Kafelek `i` widocznej części listy; przy przewijanej liście (`scroll`) kolumny są węższe o strzałki.
static func tile_rect(left: float, right: float, i: int, scroll: bool = false) -> Rect2:
	var span := right - left - (ARROW + 2 if scroll else 0)
	var w := floorf((span - (COLS - 1) * GAP) / COLS)
	return Rect2(left + (i % COLS) * (w + GAP), LIST_Y + (i / COLS) * (TILE_H + GAP), w, TILE_H)


static func up_rect(right: float) -> Rect2:
	return Rect2(right - ARROW, LIST_Y, ARROW, ARROW)


static func down_rect(view: Vector2, right: float, footers: int = 0) -> Rect2:
	return Rect2(right - ARROW, list_bottom(view, footers) - ARROW, ARROW, ARROW)


static func next_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


## Napis zakładki fali `i`, np. „Fala 1 2/3”: oddziały fali względem limitu epoki.
static func tab_label(i: int, count: int, limit: int) -> String:
	return Lang.t("Fala %d %d/%d") % [i + 1, count, limit]


## Zakładka fali `i` przy prawej krawędzi treści. Szerokość z najdłuższego napisu (pełna fala), więc zakładki nie
## skaczą przy dotknięciach.
static func tab_rect(i: int, right: float, limit: int) -> Rect2:
	var w := PixelFont.text_width(tab_label(1, limit, limit)) + TAB_PAD
	var after := BattleConfig.ATTACK_WAVES - 1 - i
	return Rect2(right - (after + 1) * w - after * Hud.BUTTON_GAP, TAB_Y, w, TAB_H)


## Kwadrat z numerem fali na kafelku `r`.
static func box_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(3, floorf((r.size.y - BOX) / 2.0)), Vector2(BOX, BOX))


## Cel dotyku bębna na kafelku `r` (#1091): prawy brzeg kafelka.
static func drum_rect(r: Rect2) -> Rect2:
	return Rect2(r.end.x - DRUM_W, r.position.y, DRUM_W, r.size.y)


## Kolejność wejścia w fali (od 1), np. „1.” (font nie ma znaku #).
static func order_text(n: int) -> String:
	return "%d." % n


## Cel dotyku w punkcie `p` przy `shown` widocznych kafelkach, `total` oddziałach na liście i limicie epoki `limit`
## (zakładki). `unpaid`: koszt opłaty machin (#1327) albo 0 bez wiersza machin. `drums`: kafelki mają bębny (#1091).
static func target_at(p: Vector2, view: Vector2, left: float, right: float, shown: int, total: int,
		limit: int = 1, with_tent: bool = false, unpaid: int = 0, drums: bool = false) -> int:
	for i in BattleConfig.ATTACK_WAVES:
		if tab_rect(i, right, limit).has_point(p):
			return Target.TAB + i
	if next_rect(view, right).has_point(p):
		return Target.NEXT
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if with_tent and tent_rect(view, left, right).has_point(p):
		return Target.TENT
	if unpaid > 0 and pay_rect(unpaid_rect(view, left, right, with_tent), unpaid).has_point(p):
		return Target.PAY
	var footers := footer_count(with_tent, unpaid)
	var scroll := row_count(total) > rows_fit(view, footers)
	if scroll and up_rect(right).has_point(p):
		return Target.UP
	if scroll and down_rect(view, right, footers).has_point(p):
		return Target.DOWN
	for i in shown:
		var tile := tile_rect(left, right, i, scroll)
		if tile.has_point(p):
			return (Target.DRUM if drums and drum_rect(tile).has_point(p) else Target.ROW) + i
	return Target.NONE


## Liczba miejsc w oddziale na kafelku, np. „×10”.
static func count_text(count: int) -> String:
	return "×%d" % count


## Miejsce na nazwę na kafelku szerokości `w`: do liczby i kolejności wejścia.
static func name_width(w: float) -> int:
	return int(w) - NAME_X - 4 - PixelFont.text_width(count_text(99)) - order_width()


static func order_width() -> int:
	return PixelFont.text_width(order_text(99)) + 4


## Nazwa jednostki na kafelku: pełna, a gdy się nie mieści, skrót.
static func tile_name(unit: int, w: float) -> String:
	var name := UnitLook.own_name(unit)
	return name if PixelFont.text_width(name) <= name_width(w) else UnitLook.own_short(unit)


## Suma wszystkich fal `w`: [ludzie (#862), miejsca, żywność].
static func totals(rec: Recruitment, w: Array) -> Array[int]:
	var men := 0
	var units := 0
	var upkeep := 0
	for wave: Array in w:
		for id: int in wave:
			var s := rec.squad(id)
			if s != null:
				units += s.count
				men += RecruitmentConfig.men(s.unit, s.count)
				upkeep += s.count * UnitTypes.upkeep(s.unit)
	return [men, units, upkeep] as Array[int]


## Napis `i` pod panelem: ludzie bez limitu („225 ludzi”), miejsca i żywność względem limitu („15/20”).
static func total_text(sum: Array[int], caps: Array[int], i: int) -> String:
	return RecruitmentConfig.men_text(sum[0]) if i == 0 else "%d/%d" % [sum[i], caps[i]]


## Szerokość sumy pod panelem (ikona 12 px przy ludziach i miejscach, 7 px przy żywności).
static func totals_width(sum: Array[int], caps: Array[int]) -> int:
	var w := 0
	for i in 3:
		w += _total_icon_size(i) + 2 + PixelFont.text_width(total_text(sum, caps, i)) + (LIMIT_GAP if i < 2 else 0)
	return w


static func _total_icon_size(i: int) -> int:
	return PixelIcons.RES_SIZE if i == 2 else PixelIcons.HUD_MENU_SIZE


## Przełącza aktywną falę i układa od nowa listę od góry: najpierw oddziały tej fali w kolejności wejścia, potem
## wolne, na końcu z innych fal. Dotknięcie oddziału nie zmienia kolejności, więc kafelki nie skaczą pod palcem.
func _select_wave(wave: int) -> void:
	active = wave
	first_row = 0
	rows_order.assign(waves[active] as Array)
	rows_order.append_array(ids.filter(func(id: int) -> bool: return wave_of(id) < 0))
	for i in waves.size():
		if i != active:
			rows_order.append_array(waves[i] as Array)
	rows_order.assign(rows_order.filter(func(id: int) -> bool: return not AttackPick.is_drummer(recruitment, id)))


## Ile wierszy stoi pod listą: namiot i nieopłacone machiny (koszt `unpaid` > 0).
static func footer_count(with_tent: bool, unpaid: int) -> int:
	return (1 if with_tent else 0) + (1 if unpaid > 0 else 0)


## Koszt opłaty nieopłaconych machin (#1327); 0, gdy żadna nie stoi.
func unpaid_cost() -> int:
	return SiegeUpkeep.unpaid_cost(recruitment) if recruitment != null else 0


## Czy złota starcza na opłatę machin.
func can_pay() -> bool:
	return economy != null and economy.amounts[EconomyConfig.Res.GOLD] >= unpaid_cost()


func _footers() -> int:
	return footer_count(tents >= 0, unpaid_cost())


## Oddziały w widocznych rzędach.
func page_ids() -> Array[int]:
	var fit := rows_fit(_view(), _footers())
	first_row = clampi(first_row, 0, max_first_row(rows_order.size(), fit))
	var from := first_row * COLS
	return rows_order.slice(from, mini(from + fit * COLS, rows_order.size()))


## Fala oddziału `id` (od 0) albo -1, gdy nie idzie.
func wave_of(id: int) -> int:
	for i in waves.size():
		if (waves[i] as Array).has(id):
			return i
	return -1


## Kolejność wejścia oddziału `id` w jego fali (od 1) albo 0, gdy nie idzie.
func order_of(id: int) -> int:
	var i := wave_of(id)
	return squads_in((waves[i] as Array).slice(0, (waves[i] as Array).find(id) + 1)) if i >= 0 else 0


## Ile oddziałów limitu epoki jest na liście `wave`: bez Doboszów (#1091).
func squads_in(wave: Array) -> int:
	return wave.filter(func(id: int) -> bool: return not AttackPick.is_drummer(recruitment, id)).size()


## Czy w zamku stoi Dobosz do wyprawy (#1091): wtedy kafelki mają bębny.
func has_drums() -> bool:
	return recruitment != null and ids.any(func(id: int) -> bool: return AttackPick.is_drummer(recruitment, id))


## Czy oddział `id` może dostać Dobosza: idzie w aktywnej fali, a bęben na niego działa (machiny i wozy nie).
func can_drum(id: int) -> bool:
	var s := recruitment.squad(id)
	return has_drums() and s != null and wave_of(id) == active and not RecruitmentConfig.PIECE_UNITS.has(s.unit)


## Przydziela oddziałowi `id` pierwszego wolnego Dobosza (zaraz za nim na liście fali) albo go zabiera (#1091).
## Bez wolnego Dobosza i ponad limit nic nie zmienia i zwraca komunikat.
func toggle_drum(id: int) -> String:
	var wave := waves[active] as Array
	var has := AttackPick.drummer_of(recruitment, wave, id)
	if has > 0:
		wave.erase(has)
		return ""
	var free := ids.filter(func(d: int) -> bool: return AttackPick.is_drummer(recruitment, d) and wave_of(d) < 0)
	if free.is_empty():
		return Lang.t(NO_DRUMMER)
	var trial := waves.duplicate(true)
	(trial[active] as Array).insert(wave.find(id) + 1, free[0])
	var limit := AttackPick.waves_limit(recruitment, trial, limits)
	if limit != AttackPick.Limit.OK:
		return AttackPick.limit_message(limit)
	waves = trial
	return ""


func _idle_hint() -> String:
	return Lang.t(DRUM_HINT if has_drums() else HINT)


## Dotknięcie oddziału `id`: wolny idzie na koniec aktywnej fali, z aktywnej fali wypada, a z innej fali przechodzi
## na koniec aktywnej. Jego Dobosz (#1091) wypada albo przechodzi razem z nim. Ruch ponad limit nie przechodzi: zwraca komunikat.
func toggle(id: int) -> String:
	var at := wave_of(id)
	var drummer := AttackPick.drummer_of(recruitment, waves[at] as Array, id) if at >= 0 else 0
	if at == active:
		(waves[active] as Array).erase(id)
		(waves[active] as Array).erase(drummer)
		return ""
	var trial := waves.duplicate(true)
	if at >= 0:
		(trial[at] as Array).erase(id)
		(trial[at] as Array).erase(drummer)
	(trial[active] as Array).append(id)
	if drummer > 0:
		(trial[active] as Array).append(drummer)
	var limit := AttackPick.waves_limit(recruitment, trial, limits)
	if limit == AttackPick.Limit.AGE:
		return Lang.t(FULL_HINT) % (active + 1)
	if limit != AttackPick.Limit.OK:
		return AttackPick.limit_message(limit)
	waves = trial
	return ""


## Pierwsza pusta fala (od 0), za którą jest niepusta, a bez żadnego oddziału 0; -1, gdy fale idą po kolei. Skład
## z luką nie przechodzi (ADR 0172): następne fale by się przesunęły i weszły z innego obozu, niż pokazuje zakładka.
func gap() -> int:
	var first := waves.find_custom(func(w: Array) -> bool: return w.is_empty())
	if first < 0:
		return -1
	var later := waves.slice(first + 1).any(func(w: Array) -> bool: return not w.is_empty())
	return first if first == 0 or later else -1


func can_confirm() -> bool:
	return gap() < 0


func _activate(t: int) -> void:
	if t >= Target.ROW:
		var rows := page_ids()
		var i := t - (Target.DRUM if t >= Target.DRUM else Target.ROW)
		if i < rows.size():
			var drum := t >= Target.DRUM and can_drum(rows[i])
			var why := toggle_drum(rows[i]) if drum else toggle(rows[i])
			if why.is_empty() and drum and AttackPick.drummer_of(recruitment, waves[active] as Array, rows[i]) > 0:
				why = Lang.t(DRUM_ADDED) % UnitLook.own_name(recruitment.squad(rows[i]).unit)
			hint.emit(why if not why.is_empty() else _idle_hint())
	elif t >= Target.TAB and t < Target.TAB + waves.size():
		_select_wave(t - Target.TAB)
	elif t == Target.UP:
		first_row = maxi(0, first_row - 1)
	elif t == Target.DOWN:
		first_row = mini(max_first_row(rows_order.size(), rows_fit(_view(), _footers())), first_row + 1)
	elif t == Target.TENT:
		tent = tents > 0 and not tent
		hint.emit(_idle_hint() if tents > 0 else Lang.t(TENT_MISSING_HINT))
	elif t == Target.PAY:
		if not can_pay():
			hint.emit(Lang.t(PAY_SHORT_HINT) % unpaid_cost())
		elif not paying:
			pay_requested.emit()
	elif t == Target.NEXT:
		if can_confirm():
			visible = false
			confirmed.emit(waves.duplicate(true), tent)
		else:
			var empty := gap()
			hint.emit(Lang.t(EMPTY_HINT) if empty == 0 else Lang.t(GAP_HINT) % (empty + 1))
	elif t == Target.CLOSE:
		close()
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
	var view := get_viewport_rect().size
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, view, content_left, content_right, page_ids().size(), rows_order.size(),
			limits[0], tents >= 0, unpaid_cost(), has_drums())
	if touch.pressed:
		_pressed = t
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
	var view := _view()
	var age := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, age)
	PixelUi.ribbon(self, box, Lang.t(TITLE), age, false, PixelIcons.BATTLE_SWORD)
	for i in waves.size():
		PixelUi.tab(self, tab_rect(i, content_right, limits[0]), tab_label(i, squads_in(waves[i] as Array), limits[0]),
				age, i == active, _pressed == Target.TAB + i)
	var rows := page_ids()
	var scroll := row_count(rows_order.size()) > rows_fit(view, _footers())
	for i in rows.size():
		var s := recruitment.squad(rows[i]) if recruitment != null else null
		if s != null:
			_draw_tile(tile_rect(content_left, content_right, i, scroll), rows[i], s, _pressed == Target.ROW + i,
					_pressed == Target.DRUM + i, age)
	if scroll:
		_draw_scroll(view, age)
	if tents >= 0:
		_draw_tent(tent_rect(view, content_left, content_right), age)
	if unpaid_cost() > 0:
		_draw_unpaid(unpaid_rect(view, content_left, content_right, tents >= 0), age)
	if recruitment != null:
		_draw_totals(view)
	var next := next_rect(view, content_right)
	if can_confirm():
		PixelUi.accent_button(self, next, Lang.t(NEXT_LABEL), age, _pressed == Target.NEXT)
	else:
		PixelUi.framed_button(self, next, Lang.t(NEXT_LABEL), age, false, true)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), age,
			_pressed == Target.CLOSE, false)
	var marked := hint_rect(hint_target, view, content_left, content_right, limits[0], rows.size(), scroll)
	if marked.has_area():
		TutorialHints.draw_frame(self, marked, Time.get_ticks_msec())  # samouczek (#57)


## Prostokąt celu `t` do podświetlenia przez samouczek (#57): zakładka, kafelek albo Dalej; pusty dla reszty
## i dla kafelka, którego nie widać (`shown`).
static func hint_rect(t: int, view: Vector2, left: float, right: float, limit: int, shown: int,
		scroll: bool = false) -> Rect2:
	if t == Target.NEXT:
		return next_rect(view, right)
	if t >= Target.TAB and t < Target.TAB + BattleConfig.ATTACK_WAVES:
		return tab_rect(t - Target.TAB, right, limit)
	if t >= Target.ROW and t - Target.ROW < shown:
		return tile_rect(left, right, t - Target.ROW, scroll)
	return Rect2()


## Kafelek oddziału `id`: w aktywnej fali jasny z numerem fali w kwadracie VALID, w innej fali ciemny, przygaszony,
## z numerem INK na ciemnym kwadracie, wolny ciemny z pustym kwadratem; po prawej kolejność wejścia w fali.
func _draw_tile(r: Rect2, id: int, s: Recruitment.Squad, pressed: bool, drum_pressed: bool, age: int) -> void:
	var at := wave_of(id)
	var mine := at >= 0 and at == active
	var other := at >= 0 and not mine
	pressed = pressed or (drum_pressed and not can_drum(id))
	PixelUi.frame(self, r, age, pressed, not mine and not pressed)
	if at >= 0 and has_drums():
		_draw_drum(drum_rect(r), id, AttackPick.drummer_of(recruitment, waves[at] as Array, id) > 0, drum_pressed, age)
	var end := r.end.x - (DRUM_W if has_drums() else 0)
	var col: Color = Palette.WOOD[3] if other else Palette.INK
	var box := box_rect(r)
	draw_rect(box, Palette.SHADOW)
	draw_rect(box.grow(-1), Palette.VALID if mine else PixelUi.frame_ramp(age)[0])
	var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	if at >= 0:
		PixelFont.draw_centered(self, box, str(at + 1), Palette.SHADOW if mine else Palette.INK)
		PixelFont.draw_right(self, end - 4, text_y, order_text(order_of(id)), col)
	PixelIcons.draw_unit_badge(self, r.position + Vector2(BADGE_X, floorf((r.size.y - PixelIcons.SIZE) / 2.0)), s.unit)
	PixelFont.draw_text(self, Vector2(r.position.x + NAME_X, text_y), tile_name(s.unit, end - r.position.x), col)
	PixelFont.draw_right(self, end - 4 - order_width(), text_y, count_text(s.count),
			Palette.WOOD[3] if other else Palette.THATCH[2])


## Bęben na kafelku (#1091): z Doboszem ikona na zielonym kwadracie, bez niego na ciemnym, a w oddziale, który Dobosza
## teraz nie dostanie (inna fala, machina), nic.
func _draw_drum(r: Rect2, id: int, assigned: bool, pressed: bool, age: int) -> void:
	if not assigned and not can_drum(id):
		return
	var box := Rect2(r.position + Vector2(floorf((r.size.x - BOX) / 2.0), floorf((r.size.y - BOX) / 2.0)), Vector2(BOX, BOX))
	draw_rect(box, Palette.INK if pressed else Palette.SHADOW)
	draw_rect(box.grow(-1), Palette.VALID if assigned else PixelUi.frame_ramp(age)[0])
	PixelIcons.draw_unit(self, box.position + Vector2(3, 3), UnitTypes.Unit.DRUMMER)


## Wiersz namiotu medyka (#642): kwadrat wyboru z ptaszkiem, ikona, nazwa, ilu rannych wróci po wygranej i ile namiotów
## stoi. Bez namiotu przygaszony, z napisem, gdzie go zrobić.
func _draw_tent(r: Rect2, age: int) -> void:
	PixelUi.frame(self, r, age, _pressed == Target.TENT, not tent)
	var box := box_rect(r)
	draw_rect(box, Palette.SHADOW)
	draw_rect(box.grow(-1), PixelUi.frame_ramp(age)[0])
	if tent:
		PixelUi.mark(self, box.position + Vector2(2, 3), ResearchPanel.CHECK_MARK, Palette.VALID)
	var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	var unit := UnitTypes.Unit.MEDIC_TENT
	PixelIcons.draw_unit_badge(self, r.position + Vector2(BADGE_X, floorf((r.size.y - PixelIcons.SIZE) / 2.0)), unit)
	var name := UnitTypes.unit_name(unit)
	PixelFont.draw_text(self, Vector2(r.position.x + NAME_X, text_y), name, Palette.INK if tents > 0 else Palette.WOOD[3])
	if tents <= 0:
		PixelFont.draw_right(self, r.end.x - 4, text_y, Lang.t(TENT_MISSING), Palette.WOOD[3])
		return
	PixelFont.draw_text(self, Vector2(r.position.x + NAME_X + PixelFont.text_width(name) + 8, text_y),
			Lang.t(TENT_GAIN) % tent_percent, Palette.VALID)
	PixelFont.draw_right(self, r.end.x - 4, text_y, count_text(tents), Palette.THATCH[2])


## Wiersz nieopłaconych machin (#1327): ikona machiny, ile sztuk stoi i przycisk Opłać z kosztem i monetą.
func _draw_unpaid(r: Rect2, age: int) -> void:
	PixelUi.frame(self, r, age, false, true)
	var unit := int(SiegeUpkeep.unpaid_owned(recruitment).keys()[0])
	PixelIcons.draw_unit_badge(self, r.position + Vector2(4, floorf((r.size.y - PixelIcons.SIZE) / 2.0)), unit)
	PixelFont.draw_text(self, Vector2(r.position.x + BADGE_X, r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)),
			Lang.t(UNPAID_LABEL) % SiegeUpkeep.unpaid_count(recruitment), Palette.INK)
	var cost := unpaid_cost()
	PixelUi.cost_button(self, pay_rect(r, cost), Lang.t(PAY_LABEL), cost, EconomyConfig.Res.GOLD, age,
			_pressed == Target.PAY, paying or not can_pay(), not can_pay())


## Suma wszystkich fal pod panelem: miecz i ludzie, ikona Wojska i miejsca, jabłko i żywność; pełny limit na czerwono.
func _draw_totals(view: Vector2) -> void:
	var sum := totals(recruitment, waves)
	var y := Hud.row_y(view)
	var x := content_left
	for i in 3:
		var icon := _total_icon_size(i)
		var at := Vector2(x, y + floorf((Hud.BUTTON_SIZE.y - icon) / 2.0))
		match i:
			0:
				PixelIcons.draw_battle(self, at, PixelIcons.BATTLE_SWORD)
			1:
				PixelIcons.draw_hud_menu(self, at, 2)
			_:
				PixelIcons.draw_resource(self, at, EconomyConfig.Res.FOOD)
		x += icon + 2
		var text := total_text(sum, limits, i)
		PixelFont.draw_text(self, Vector2(x, y + 4), text, Palette.ACCENT if i > 0 and sum[i] >= limits[i] else Palette.INK)
		x += PixelFont.text_width(text) + LIMIT_GAP


## Strzałki i pasek przewijania przy prawym brzegu listy (jak Kolejka).
func _draw_scroll(view: Vector2, age: int) -> void:
	var up := up_rect(content_right)
	var down := down_rect(view, content_right, _footers())
	PixelUi.framed_arrow_button(self, up, Vector2i.UP, age, _pressed == Target.UP)
	PixelUi.framed_arrow_button(self, down, Vector2i.DOWN, age, _pressed == Target.DOWN)
	var x := floorf(up.get_center().x - SCROLLBAR_W / 2.0)
	var top := up.end.y + 2
	var h := down.position.y - 2 - top
	draw_rect(Rect2(x, top, SCROLLBAR_W, h), PixelUi.frame_ramp(age)[0])
	var fit := rows_fit(view, _footers())
	var total := row_count(rows_order.size())
	var thumb := maxi(4, int(h) * fit / total)
	var y := top + (h - thumb) * first_row / maxi(1, max_first_row(rows_order.size(), fit))
	draw_rect(Rect2(x, y, SCROLLBAR_W, thumb), Palette.THATCH[2])


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)
