class_name TargetPicker
extends Node2D
## Wybór celu ataku (#24), pierwszy ekran Wyprawy ze Strażnicy: zawsze 3 karty celów. Karta ma
## tylko portret władcy, imię gracza, nazwę zamku, siłę obrony (#310) i stan zwiadu na ten cel (#576),
## np. „Zwiad: 35% zamku” albo „Bez zwiadu”. Siła jest przedziałem, np. „Siła 200-250”
## (mgła wojny, #293): bot liczy ją w kliencie (Strength.bot_defense), gracza liczy serwer, a „?” znaczy,
## że serwer jej nie podał. Graczy dobiera serwer (TargetSearch, `find_targets`);
## puste miejsca, a bez sieci wszystkie trzy, zajmują zamki-boty. Kampania otwiera dotychczasową listę
## 20 zamków-botów (BotPicker), Planuj plan ataku na wybranym celu, a Wróć wraca do mapy.
## Planuj na karcie gracza zaczyna atak na serwerze (`start_attack`, #240) i otwiera plan na kopii
## jego zamku. Zwiad (#28): pierwsze kliknięcie Zwiad odsłania przycisk czasu (2, 10 albo 30 min,
## #317), kolejne wysyła Tropicieli na wybrany cel; pod kartami są stan i koszt zwiadu, które
## podaje main (scout_lines, brakujące surowce na czerwono). Wyszarzony Zwiad po dotknięciu mówi na pasku, czemu
## nie rusza (scout_blocked). Losuj (#313) losuje inne cele za złoto (cena i dostępność od main,
## TargetRefresh); nieudane szukanie zostawia poprzednią listę. Odwet (#41) z Historii obron otwiera ten ekran
## z kartą napastnika na pierwszym miejscu („Odwet:” przed nazwą zamku), a resztę zajmują boty. Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.

signal bot_chosen(index: int)
signal player_chosen(target: TargetSearch.Target)
signal bots_pressed
signal closed
## Zwiad (#28) na cel `target` na `duration` (indeks ScoutConfig.DURATION_S).
signal scout_requested(target: TargetSearch.Target, duration: int)
## Zmienił się wybrany cel albo długość zwiadu: main odświeża scout_lines.
signal scout_changed
## Dotknięto wyszarzonego Zwiadu: main mówi na pasku, czemu zwiad nie rusza (np. ile surowców brakuje).
signal scout_blocked
## Losuj (#313): gracz chce innych celów za złoto; main sprawdza złoto i woła begin_refresh.
signal refresh_requested
## Reklama talonu na zwiad (#636, ADR 0144): main puszcza reklamę za ofertę talonu.
signal scout_ad_requested

enum Target { NONE = -1, PLAN = 1, CLOSE = 2, BOTS = 3, SCOUT = 4, SCOUT_TIME = 5, REFRESH = 6, SCOUT_AD = 7, CARD = 100 }
## Stan szukania graczy (napis z prawej od tytułu).
enum Search { OFFLINE, SEARCHING, DONE, FAILED, LIMITED }

const TITLE := "Wyprawa: wybierz cel"
const SEARCH_TEXTS: Array[String] = ["Brak gońców: boty", "Szukam graczy...", "", "Goniec nie wrócił: boty",
		"Za często: boty"]
const NO_PLAYERS_TEXT := "Brak graczy: boty"
const PLAN_LABEL := "Planuj"
const CLOSE_LABEL := "Wróć"
## Kampania (#673, dawniej „Boty”): lista 20 zamków PvE do zdobywania po kolei; na przycisku ikona mapy.
const BOTS_LABEL := "Kampania"
## Zwiad, Planuj i Wróć mają ikony (PixelIcons.ACTION); napis pokazuje dymek pod palcem.
const SCOUT_LABEL := "Zwiad"
## Losuj (#673, dawniej „Nowe”): inne cele za złoto; koszt stoi przy monecie.
const REFRESH_LABEL := "Losuj"
## Siła obrony celu (#310) jako przedział (#293); „?”, gdy serwer jej nie podał.
const STRENGTH_LABEL := "Siła"
const UNKNOWN_STRENGTH_TEXT := "Siła ?"
## Karta Odwetu (#41): przedrostek nazwy zamku.
const REVENGE_PREFIX := "Odwet:"
## Górna krawędź wstęgi z tytułem (#673), tuż pod górnym paskiem.
const TITLE_Y := Hud.BAR_H + 1
const CARD_Y := Hud.BAR_H + 15
const CARD_GAP := 4
## Odstęp treści od brzegu karty: ramka panelu i 1 px powietrza.
const PAD := PixelUi.PANEL_BORDER + 1
## Tarcza herbowa pod portretem (#673, jak w widoku władcy): portret w ramce tarczy, z marginesem u góry;
## węższa tarcza zostawia miejsce na pełne imię gracza obok.
const CREST_SIZE := Vector2(PortraitArt.SIZE + 6, 32)
const PORTRAIT_INSET := Vector2(3, 4)
## Imię i siła na prawo od tarczy.
const SIDE_X := PAD + int(CREST_SIZE.x) + 3
## Wiersz nagród na pokaz (herb, odznaka, tytuł; #832, ADR 0108) pod siłą, obok tarczy: nick ma całą swoją linię.
const SHOWCASE_Y := PAD + 24
## Wiersz nazwy zamku, pod tarczą.
const CASTLE_Y := PAD + int(CREST_SIZE.y) + 2
## Wiersz stanu zwiadu (#576), pod nazwą zamku.
const MARK_Y := CASTLE_Y + PixelFont.LINE + 1
## Tytuł gracza (#1292, ADR 0208), pod stanem zwiadu: złota linia, gdy gracz celu wybrał tytuł.
const PLAYER_TITLE_Y := MARK_Y + PixelFont.LINE + 1
## Tarcza, pod nią nazwa zamku, stan zwiadu (#576) i tytuł gracza (#1292).
const CARD_H := PLAYER_TITLE_Y + PixelFont.LINE + PAD
## Kolor stanu zwiadu na karcie, po Scouting.Mark: bez zwiadu, w drodze, z danymi, bez danych.
const MARK_COLORS: Array[Color] = [Palette.WOOD[3], Palette.THATCH[2], Palette.VALID, Palette.ACCENT]
## Karta celu, którego serwer już nie da (AttackStart.target_gone): szara, z tym napisem w linii zwiadu
const GONE_TEXT := "Cel niedostępny"
const GONE_COLOR := Palette.WOOD[3]
## Pierwsza linia stanu zwiadu (#28) pod kartami.
const SCOUT_Y := CARD_Y + CARD_H + 3

var targets: Array[TargetSearch.Target] = []
var selected := 0
var search: int = Search.OFFLINE
var beaten := 0
## Epoka gracza: boty na kartach tylko do niej (#562, ADR 0052).
var age: int = BotRoster.AGES - 1
## Zwiad (#28): długość wybrana przyciskiem obok Zwiadu, czy da się go wysłać na wybrany cel
## i dwie linie stanu pod kartami (ustawia main). Przycisk czasu widać dopiero po kliknięciu
## Zwiad (#317).
var scout_duration := 1
var scout_enabled := false
var scout_time_open := false
## Bez surowców na zwiad nie ma Zwiadu, klepsydr ani pieczęci talonu (main); koszt z brakami zostaje pod kartami.
var scout_shown := true
var scout_lines: Array[String] = []
## Fragmenty kosztu w drugiej linii zwiadu, na które nie stać gracza (Hud.missing_tokens): na czerwono jak na karcie.
var scout_missing: PackedStringArray = []
## Reklama talonu na zwiad (#636, AdNet.PvpAd): pieczęć nad czasem zwiadu po odsłonięciu Zwiadu, przy READY i SPENT;
## main ukrywa ją (HIDDEN) przy zamku-bocie i bez reklam, a ACTIVE (talon czeka) zastępuje ją napisem w scout_lines.
var scout_ad: int = AdNet.PvpAd.HIDDEN
## Stan zwiadu na kartach (#576, ustawia main): klucz celu → (Scouting.Mark, procent zamku).
var scout_marks: Dictionary[String, Vector2i] = {}
## Klucze celów-graczy, które serwer odrzucił jako niedostępne; czyści je nowa lista z serwera
var _gone: Dictionary[String, bool] = {}
## Jeńcy z serwera (#1424, ADR 0256); null: stan nieznany, bez zapowiedzi.
var captives: CaptivesNet.Status
## Losuj (#313): cena następnego odświeżenia, czy gracz jest w sieci i czy stać go na nie (ustawia main).
var refresh_cost := TargetRefresh.BASE_COST
var refresh_online := false
var refresh_affordable := false
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

## Przycisk do podświetlenia przez samouczek (#57, TutorialHints): Target albo NONE.
var hint_target: int = Target.NONE
var _pressed: int = Target.NONE
## Trwa płatne odświeżenie: stara lista zostaje, a nieudane szukanie przywraca `_search_before`.
var _refreshing := false
var _search_before: int = Search.OFFLINE


## Otwiera ekran z 3 botami do epoki gracza `current_age` (#562); `online`: trwa szukanie graczy,
## wynik da `set_players`.
func open(beaten_count: int, online: bool, current_age: int = BotRoster.AGES - 1) -> void:
	beaten = beaten_count
	age = current_age
	targets = TargetSearch.fill([] as Array[TargetSearch.Target], beaten, age)
	_gone.clear()
	search = Search.SEARCHING if online else Search.OFFLINE
	selected = 0
	scout_time_open = false
	_refreshing = false
	visible = true
	_pressed = Target.NONE
	queue_redraw()


## Wynik szukania z serwera: gracze zajmują pierwsze karty, reszta zostaje dla botów.
## `limited`: serwer odrzucił szukanie z limitu, zostają boty.
func set_players(players: Array[TargetSearch.Target], ok: bool, limited: bool = false) -> void:
	if search != Search.SEARCHING:
		return
	if _refreshing:
		_refreshing = false
		if not ok:
			search = _search_before
			queue_redraw()
			return
	search = Search.DONE if ok else (Search.LIMITED if limited else Search.FAILED)
	if ok:
		targets = TargetSearch.fill(players, beaten, age)
		_gone.clear()
		selected = 0
	queue_redraw()


## Zaczyna płatne odświeżenie (#313): stan „szukam”, a karty zostają do odpowiedzi.
func begin_refresh() -> void:
	_search_before = search
	search = Search.SEARCHING
	_refreshing = true
	queue_redraw()


## Przerywa płatne odświeżenie (Wróć, Kampania albo Planuj w trakcie): stara lista i stan wracają,
## a spóźniona odpowiedź serwera jest pomijana, więc nic nie kosztuje.
func cancel_refresh() -> void:
	if not _refreshing:
		return
	_refreshing = false
	search = _search_before
	queue_redraw()


func is_refreshing() -> bool:
	return _refreshing


## Planuj (#490) działa na każdym wybranym celu: bot to atak PvE, gracz to atak PvP (#240); oprócz
## celu, którego serwer już nie da.
func plan_enabled() -> bool:
	var t := selected_target()
	return t != null and not is_gone(t)


## Zwiad da się wysłać, gdy main na to pozwala, a wybrany cel nie jest niedostępny.
func scout_ready() -> bool:
	var t := selected_target()
	return scout_enabled and t != null and not is_gone(t)


## Serwer odmówił ataku na gracza `t` jako na niedostępny cel: karta szarzeje do nowej listy.
## Bot nie znika, bo jego dostępność zna sam telefon.
func mark_gone(t: TargetSearch.Target) -> void:
	if t == null or t.is_bot:
		return
	_gone[t.key()] = true
	queue_redraw()


func is_gone(t: TargetSearch.Target) -> bool:
	return t != null and _gone.has(t.key())


## Losuj da się nacisnąć w sieci, ze złotem na cenę i gdy nic się nie szuka.
func refresh_enabled() -> bool:
	return refresh_online and refresh_affordable and search != Search.SEARCHING


static func refresh_label(cost: int) -> String:
	return "%s %d" % [Lang.t(REFRESH_LABEL), cost]


func close() -> void:
	cancel_refresh()
	visible = false
	closed.emit()


func status_text() -> String:
	if search == Search.DONE and not targets.is_empty() and targets[0].is_bot:
		return Lang.t(NO_PLAYERS_TEXT)
	return Lang.t(SEARCH_TEXTS[search])


func selected_target() -> TargetSearch.Target:
	return targets[selected] if selected >= 0 and selected < targets.size() else null


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if bounds.x != content_left or bounds.y != content_right or hint_target != Target.NONE:  # puls ramki samouczka
		content_left = bounds.x
		content_right = bounds.y
		queue_redraw()


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func card_width(left: float, right: float) -> float:
	return floorf((right - left - (TargetSearch.COUNT - 1) * CARD_GAP) / TargetSearch.COUNT)


static func card_rects(left: float, right: float) -> Array[Rect2]:
	var w := card_width(left, right)
	var out: Array[Rect2] = []
	for i in TargetSearch.COUNT:
		out.append(Rect2(left + i * (w + CARD_GAP), CARD_Y, w, CARD_H))
	return out


## Owner wstęgi z tytułem: szerokość treści, wstęga wyśrodkowana nad nią.
static func title_owner(left: float, right: float) -> Rect2:
	return Rect2(left, TITLE_Y + PixelUi.RIBBON_RISE, right - left, 0)


## Tarcza herbowa w karcie `card`; portret stoi na niej (portrait_pos).
static func crest_rect(card: Rect2) -> Rect2:
	return Rect2(card.position + Vector2(PAD, PAD), CREST_SIZE)


static func portrait_pos(card: Rect2) -> Vector2:
	return portrait_at(crest_rect(card))


## Portret na tarczy `crest` (też w podglądzie ekranu „Wygląd władcy”).
static func portrait_at(crest: Rect2) -> Vector2:
	return crest.position + PORTRAIT_INSET


## Stan szukania graczy: po prawej, w rzędzie Losuj (u góry nie mieści się obok wstęgi). Zwraca
## prawy brzeg i wysokość wiersza tekstu.
static func status_pos(view: Vector2, right: float) -> Vector2:
	var r := refresh_rect(view, Hud.CORNER_INSET)
	return Vector2(right, floorf(r.get_center().y - PixelFont.LINE / 2.0))


static func plan_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


## Kampania: w lewym dolnym rogu treści, z dala od Planuj.
static func bots_rect(view: Vector2, left: float) -> Rect2:
	return Rect2(Vector2(left, Hud.row_y(view)), Hud.BUTTON_SIZE)


## Długość zwiadu (#28): na prawo od Botów (tylko gdy `scout_time_open`, #317).
static func scout_time_rect(view: Vector2, left: float) -> Rect2:
	return Rect2(Vector2(left + Hud.BUTTON_SIZE.x + Hud.BUTTON_GAP, Hud.row_y(view)), Hud.BUTTON_SIZE)


## Odstęp między klepsydrami na przycisku długości zwiadu.
const HOURGLASS_GAP := 2


## Klepsydry 7×7 na przycisku długości zwiadu `r` (zamiast „2 min”, „10 min”, „30 min”): tyle, ile długość
## `duration` + 1, wyśrodkowane; wciśnięty przycisk przesuwa je o 1 px w dół.
static func hourglass_positions(r: Rect2, duration: int, active: bool = false) -> Array[Vector2]:
	var n := duration + 1
	var w := n * PixelIcons.RES_SIZE + (n - 1) * HOURGLASS_GAP
	var at := (r.position + (r.size - Vector2(w, PixelIcons.RES_SIZE)) / 2.0).floor() + (Vector2(0, 1) if active else Vector2.ZERO)
	var out: Array[Vector2] = []
	for i in n:
		out.append(at + Vector2(i * (PixelIcons.RES_SIZE + HOURGLASS_GAP), 0))
	return out


## Zwiad (#28): obok Botów, a po odsłonięciu czasu (#317) na prawo od długości, z dala od Planuj.
static func scout_rect(view: Vector2, left: float, time_open: bool = true) -> Rect2:
	var slot := 2 if time_open else 1
	return Rect2(Vector2(left + slot * (Hud.BUTTON_SIZE.x + Hud.BUTTON_GAP), Hud.row_y(view)), Hud.BUTTON_SIZE)


## Reklama talonu (#636): pieczęć 16×16 nad przyciskiem czasu zwiadu, w rzędzie Losuj.
static func scout_ad_rect(view: Vector2, left: float) -> Rect2:
	var time := scout_time_rect(view, left)
	var size := float(PixelIcons.AD_SEAL_SIZE)
	return Rect2(time.position.x + floorf((time.size.x - size) / 2), refresh_rect(view, left).position.y, size, size)


## Nowe (#313): nad Botami, po lewej, z dala od Planuj (dolny rząd bywa pełny przy czasie zwiadu).
static func refresh_rect(view: Vector2, left: float) -> Rect2:
	return Rect2(Vector2(left, Hud.row_y(view) - Hud.BUTTON_SIZE.y - Hud.BUTTON_GAP), Hud.BUTTON_SIZE)


static func target_at(p: Vector2, view: Vector2, left: float, right: float, time_open: bool = true,
		scout_ad_shown: bool = false, scout_button: bool = true) -> int:
	if plan_rect(view, right).has_point(p):
		return Target.PLAN
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if bots_rect(view, left).has_point(p):
		return Target.BOTS
	if scout_button and time_open and scout_time_rect(view, left).has_point(p):
		return Target.SCOUT_TIME
	if scout_button and scout_rect(view, left, time_open).has_point(p):
		return Target.SCOUT
	if refresh_rect(view, left).has_point(p):
		return Target.REFRESH
	if scout_button and time_open and scout_ad_shown and scout_ad_rect(view, left).has_point(p):
		return Target.SCOUT_AD
	var cards := card_rects(left, right)
	for i in cards.size():
		if cards[i].has_point(p):
			return Target.CARD + i
	return Target.NONE


## Linie tekstu karty [pozycja względem karty, tekst, kolor], przycięte do szerokości karty:
## imię i siła obok tarczy z portretem, nazwa zamku pod nią.
static func card_lines(t: TargetSearch.Target, w: int, mark: Vector2i = Vector2i(Scouting.Mark.NONE, 0),
		gone: bool = false) -> Array:
	var side := w - SIDE_X - PAD
	var m := clampi(mark.x, 0, MARK_COLORS.size() - 1)
	if gone:
		return [
			[Vector2(SIDE_X, PAD + 4), fit(t.player_name, side), GONE_COLOR],
			[Vector2(SIDE_X, PAD + 14), fit(strength_text(t), side), GONE_COLOR],
			[Vector2(PAD, CASTLE_Y), fit(castle_text(t), w - 2 * PAD), GONE_COLOR],
			[Vector2(PAD, MARK_Y), fit(Lang.t(GONE_TEXT), w - 2 * PAD), GONE_COLOR],
		]
	var out: Array = [
		[Vector2(SIDE_X, PAD + 4), fit(t.player_name, side), Palette.INK],
		[Vector2(SIDE_X, PAD + 14), fit(strength_text(t), side), Palette.THATCH[2]],
		[Vector2(PAD, CASTLE_Y), fit(castle_text(t), w - 2 * PAD),
				Palette.ACCENT if not t.revenge_of.is_empty() else Palette.THATCH[2]],
		[Vector2(PAD, MARK_Y), fit(Scouting.card_text(m, mark.y), w - 2 * PAD), MARK_COLORS[m]],
	]
	var title := PlayerTitles.title_name(t.showcase.player_title) if t.showcase != null else ""
	if not title.is_empty():
		out.append([Vector2(PAD, PLAYER_TITLE_Y), fit(title, w - 2 * PAD), Palette.GOLD[1]])
	return out


## Nazwa zamku na karcie; przy Odwecie (#41) z przedrostkiem „Odwet:”.
static func castle_text(t: TargetSearch.Target) -> String:
	return t.castle_name if t.revenge_of.is_empty() else Lang.t(REVENGE_PREFIX) + " " + t.castle_name


## Stan zwiadu na cel `t` (#576): (Scouting.Mark, procent); cel bez wpisu jest bez zwiadu.
func scout_mark(t: TargetSearch.Target) -> Vector2i:
	return scout_marks.get(t.key(), Vector2i(Scouting.Mark.NONE, 0)) as Vector2i


## Napis siły na karcie jako przedział, np. „Siła 200-250”, albo „Siła ?”, gdy jej nie znamy.
static func strength_text(t: TargetSearch.Target) -> String:
	return Lang.t(UNKNOWN_STRENGTH_TEXT) if t.strength < 0 else "%s %s" % [Lang.t(STRENGTH_LABEL), Strength.range_text(t.strength)]


## Jedna linia najwyżej `width` px (z „...”, gdy się nie mieści); pusty tekst zostaje pusty.
static func fit(text: String, width: int) -> String:
	var lines := PixelFont.wrap(text, width, 1)
	return lines[0] if not lines.is_empty() else ""


func _activate(t: int) -> void:
	if t >= Target.CARD:
		if t - Target.CARD >= targets.size():
			return  # puste miejsce po karcie: nowy gracz ma mniej botów (#386)
		selected = t - Target.CARD
		scout_changed.emit()
	elif t == Target.SCOUT_TIME:
		if scout_time_open:
			scout_duration = (scout_duration + 1) % ScoutConfig.duration_count()
			scout_changed.emit()
	elif t == Target.SCOUT:
		# pierwsze kliknięcie tylko odsłania czas (#317); wysyłka od drugiego
		if not scout_time_open:
			scout_time_open = true
			scout_changed.emit()
		else:
			var target := selected_target()
			if is_gone(target):
				pass  # karta mówi, że cel niedostępny: zwiad by przepadł na serwerze
			elif target != null and scout_enabled:
				scout_requested.emit(target, scout_duration)
			elif target != null:
				scout_blocked.emit()
	elif t == Target.PLAN:
		var target := selected_target()
		if target == null or is_gone(target):
			return
		if target.is_bot:
			bot_chosen.emit(target.bot_idx)
		else:
			player_chosen.emit(target)
	elif t == Target.REFRESH:
		if refresh_enabled():
			refresh_requested.emit()
	elif t == Target.SCOUT_AD:
		scout_ad_requested.emit()
	elif t == Target.BOTS:
		bots_pressed.emit()
	elif t == Target.CLOSE:
		close()
	queue_redraw()


## Pieczęć talonu widać po odsłonięciu Zwiadu, gdy reklamę da się obejrzeć albo limit doby minął.
func shows_scout_ad() -> bool:
	return scout_shown and scout_time_open and (scout_ad == AdNet.PvpAd.READY or scout_ad == AdNet.PvpAd.SPENT)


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
	var t := target_at(touch.position, view, content_left, content_right, scout_time_open, shows_scout_ad(),
			scout_shown)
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
	var view := get_viewport_rect().size
	var age := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	PixelUi.ribbon(self, title_owner(content_left, content_right), Lang.t(TITLE), age, true)
	var cards := card_rects(content_left, content_right)
	for i in mini(cards.size(), targets.size()):
		_draw_card(cards[i], targets[i], i)
	PixelUi.action_button(self, bots_rect(view, content_left), PixelIcons.ACTION_MAP, Lang.t(BOTS_LABEL), age,
			_pressed == Target.BOTS, false, false, hint_target == Target.BOTS)
	if scout_shown and scout_time_open:
		var time_rect := scout_time_rect(view, content_left)
		var time_active := _pressed == Target.SCOUT_TIME
		PixelUi.frame(self, time_rect, age, time_active)
		for at in hourglass_positions(time_rect, scout_duration, time_active):
			PixelIcons.draw_mark(self, at, PixelFont.MARKS.find(PixelFont.TIME_MARK))
	if scout_shown:
		PixelUi.action_button(self, scout_rect(view, content_left, scout_time_open), PixelIcons.ACTION_SCOUT,
				Lang.t(SCOUT_LABEL), age, _pressed == Target.SCOUT, not scout_ready(), false, hint_target == Target.SCOUT)
	# Losuj to dwie strzałki z ceną w złocie (prośba właścicielki), nazwa zostaje w REFRESH_LABEL dla komunikatów
	PixelUi.icon_cost_button(self, refresh_rect(view, content_left),
			func(at: Vector2, col: Color) -> void: PixelIcons.draw_refresh(self, at, col),
			refresh_cost, EconomyConfig.Res.GOLD, age, _pressed == Target.REFRESH, not refresh_enabled(),
			refresh_online and not refresh_affordable)
	if shows_scout_ad():
		PixelIcons.draw_ad_seal(self, scout_ad_rect(view, content_left), true, _pressed == Target.SCOUT_AD,
				scout_ad == AdNet.PvpAd.SPENT)
	var status := status_text()
	var at := status_pos(view, content_right)
	if not status.is_empty():
		PixelFont.draw_right(self, at.x, at.y, status, Palette.WOOD[3])
	elif not is_gone(selected_target()):
		PixelFont.draw_right(self, at.x, at.y, CaptivesNet.target_text(captives, selected_target()), Palette.THATCH[2])
	var w := int(content_right - content_left)
	for i in mini(scout_lines.size(), 2):
		# brakujące surowce w koszcie zwiadu na czerwono, jak koszt ulepszenia na karcie budynku
		Hud.draw_highlighted(self, Vector2(content_left, SCOUT_Y + i * (PixelFont.LINE + 1)), fit(scout_lines[i], w),
				Palette.THATCH[2] if i == 0 else Palette.THATCH[1], scout_missing if i == 1 else PackedStringArray(),
				Palette.ACCENT)
	# Planuj i Wróć na końcu: dymek wciśniętego przycisku idzie w lewo nad sąsiada
	PixelUi.action_button(self, plan_rect(view, content_right), PixelIcons.ACTION_PLAN, Lang.t(PLAN_LABEL), age,
			_pressed == Target.PLAN, not plan_enabled(), true, hint_target == Target.PLAN)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), age,
			_pressed == Target.CLOSE, false, false, hint_target == Target.CLOSE)
	var hint := hint_rect(hint_target, view, content_left, content_right)
	if hint.has_area():
		TutorialHints.draw_frame(self, hint, Time.get_ticks_msec())


## Prostokąt celu `t` do podświetlenia przez samouczek (#57): karta, Planuj albo Kampania; pusty dla reszty.
static func hint_rect(t: int, view: Vector2, left: float, right: float) -> Rect2:
	if t == Target.PLAN:
		return plan_rect(view, right)
	if t == Target.BOTS:
		return bots_rect(view, left)
	var cards := card_rects(left, right)
	if t >= Target.CARD and t - Target.CARD < cards.size():
		return cards[t - Target.CARD]
	return Rect2()


## Karta celu w ramce epoki (#673): wybrana (albo wciśnięta) jasna z tekstem w INK; stany zwiadu
## z danymi i bez danych zostają w swoich kolorach.
func _draw_card(r: Rect2, t: TargetSearch.Target, i: int) -> void:
	var gone := is_gone(t)
	var active := not gone and (i == selected or _pressed == Target.CARD + i)
	PixelUi.panel(self, r, PixelUi.theme_age, active)
	RulerLook.draw_card_crest(self, crest_rect(r), t.ruler, t.showcase.portrait_set, t.showcase.portrait_ornament,
			t.showcase.variant(t.ruler), PixelUi.theme_age)
	var o := r.position
	var lines := card_lines(t, int(r.size.x), scout_mark(t), gone)
	for k in lines.size():
		var line: Array = lines[k]
		var col := line[2] as Color
		if active and col != Palette.VALID and col != Palette.ACCENT and col != Palette.GOLD[1]:
			col = Palette.INK
		PixelFont.draw_text(self, o + (line[0] as Vector2), line[1] as String, col)
	ShowcaseLine.draw(self, o + Vector2(SIDE_X, SHOWCASE_Y), t.showcase, "", int(r.size.x) - SIDE_X - PAD,
			GONE_COLOR if gone else Palette.INK)
	if t.is_bot:
		# znacznik zamku-bota w prawym górnym rogu (epoka II jak na liście botów: czerwony)
		draw_rect(Rect2(r.end.x - PAD - 2, r.position.y + PAD, 2, 2),
				Palette.ACCENT if t.age >= 1 else Palette.WOOD[3])
