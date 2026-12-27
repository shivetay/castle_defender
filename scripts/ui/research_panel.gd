class_name ResearchPanel
extends Node2D
## Ekran drzewka badań (#12) na całą mapę, między górnym a dolnym paskiem HUD.
## U góry zakładki gałęzi (Atak, Obrona, Gospodarka, Użyteczne, Specjalne), pod nimi kafelki technologii
## z kodem. Kafelek pokazuje stan (TileState, #356): zbadana ma zielony kafelek z ptaszkiem w lewym rogu,
## zbadana z poziomami do zdobycia w tej epoce żółty (z klepsydrą, gdy kolejny poziom się bada),
## dostępna jest wypukła jak przycisk, w toku ma złoty napis, a niedostępna (brak wymaganej technologii,
## budynku badań gałęzi z #165 albo późniejsza epoka) jest ciemna i płaska z przygaszonym napisem;
## wykluczona perkiem innego władcy ma dodatkowo kłódkę. Technologia kluczowa ★ ma czerwony znacznik
## w prawym górnym rogu. Zaznaczony kafelek jest jaśniejszy i ma kremową ramkę na zewnątrz. Technologie z późniejszej epoki
## są ukryte do przejścia, także po zbadaniu wymagań (Research.is_visible, #562); ukryte nie pojawiają się też
## w ramkach, w „Odblokowuje” ani w „Powiązane”.
## Dotknięcie kafelka pokazuje szczegóły: nazwę, stan, efekt, koszt i czas, wymagania, jakie jednostki
## i budynki daje (#503), co technologia odblokowuje i z czym łączy się przez towary (TechLinks). Ramki na kafelkach: wymagane czerwone
## (zielone, gdy zbadane), odblokowywane złote, powiązane niebieskie. Badaj rozpoczyna badanie,
## Zamknij wraca do mapy. Gdy coś się bada, Badaj to „Do kolejki”, a przy czekającej technologii „Anuluj”
## (zwrot kosztu); przycisk z ceną na lewo od nich kupuje miejsce kolejki badań za złoto (#527, ADR 0102).
## Czekająca technologia ma kafelek jak w toku, a szczegóły linię z trwającym badaniem i kolejką.
## Zbadany kafelek S5 Doktryna (#107, ADR 0047) pokazuje skrót aktywnej doktryny i otwiera okno wyboru:
## 3 przyciski z nazwą, efektem i ceną („Darmowy wybór”, „100 zł”) albo czasem do końca blokady zmiany.
## Okno otwiera też Wybierz w miejscu Badaj, a zamyka Zamknij albo dotknięcie poza nim.
## Od epoki II (#619) na lewo od kafelków stoi kolumna podzakładek epok I … epoka gracza, jak na ekranie budowy
## (BuildPanel.age_tab_rects, #562): kafelki gałęzi pokazują tylko technologie wybranej epoki, więc gałąź mieści się
## w 3 rzędach także z technologiami epoki IV. Pusta epoka gałęzi ma napis EMPTY_AGE_LABEL.
## Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.

signal research_requested(code: String)
## Wybór doktryny zamku (#107, CastleDoctrine.Doctrine) z okna S5.
signal doctrine_requested(doctrine: int)
## Anulowanie czekającego badania (#527) przyciskiem Anuluj w miejscu Badaj.
signal cancel_requested(code: String)
## Zakup miejsca kolejki badań za złoto (#527, ADR 0102).
signal buy_slot_requested
signal closed

enum Target { NONE = -1, CLOSE = 1, START = 2, BUY = 3, TAB = 100, AGE_TAB = 150, TILE = 200, DOCTRINE = 300 }
## Stan kafelka technologii (#356), od niego zależy wygląd.
enum TileState { DONE, LEVELING, ACTIVE, AVAILABLE, LOCKED, PERK_LOCKED }

const TAB_Y := Hud.BAR_H + 3
const TAB_H := 14
const GRID_Y := TAB_Y + TAB_H + 4
## 12 kolumn po 3 rzędy: najdłuższa gałąź jednej epoki (Atak epoki I, 17 kafelków z perkiem władcy) mieści się
## nad szczegółami; od epoki II kafelki stoją za kolumną podzakładek epok (#619).
const TILE_COLS := 12
const TILE_H := 14
const GAP := 3
const DETAIL_Y := GRID_Y + 3 * (TILE_H + GAP) + 2
## Nazwa i stan, efekt, epoka z kosztem i czasem, wymagania, odblokowuje, powiązane, trwające badanie.
const DETAIL_LINES := 5
const LINE_STEP := PixelFont.LINE + 2
const START_LABEL := "Badaj"
## Przycisk startu dla kolejnego poziomu zbadanej doktryny.
const LEVEL_UP_LABEL := "Ulepsz"
const QUEUE_LABEL := "Do kolejki"
const CANCEL_LABEL := "Anuluj"
const CLOSE_LABEL := "Zamknij"
## Napis w podzakładce epoki bez technologii tej gałęzi (np. Specjalne w epoce IV).
const EMPTY_AGE_LABEL := "Brak technologii tej epoki"
## Przycisk w miejscu Badaj przy zbadanym S5: otwiera okno doktryn.
const PICK_LABEL := "Wybierz"
## Przyciski doktryn (#107): nazwa, efekt w 2 liniach i cena albo blokada, obok siebie w miejscu szczegółów.
const PICK_LINES := 4
const PICK_H := PICK_LINES * PixelFont.LINE + 4
## Ramka zaznaczonego kafelka (#356), inna niż kolory ramek powiązań.
const SELECTION_COLOR := Palette.INK
## Ptaszek zbadanej technologii (lewy górny róg) i kłódka perka wykluczonego przez innego władcę
## (prawy dolny róg).
const CHECK_MARK: Array[String] = ["...X", "X.X.", ".X.."]
## Znaczki stoją w rogach kafelka poza wierszami liter (#673): ptaszek i klepsydra w lewym górnym, kłódka
## w prawym dolnym, znacznik kluczowej w prawym górnym.
const LOCK_MARK: Array[String] = [".X.", "XXX", "XXX"]
## Klepsydra 3×3 badania w toku (#673).
const BUSY_MARK: Array[String] = ["XXX", ".X.", "XXX"]
## Znacznik linii kosztu w detail_lines (5. pole), rysowanej jako rząd kosztu.
const COST_LINE := "cost"
## Znacznik linii trwającego badania z paskiem postępu (running_lines).
const RUN_LINE := "run"

var research: Research
var economy: Economy
## Epoka gry (0 = I); technologii z późniejszej epoki nie da się badać.
var age := 0
## Siatka zamku: bez budynku badań gałęzi (#165) technologii nie da się badać.
var grid: BuildGrid
## Czas do liczenia pozostałego czasu badania (ustawia gra co klatkę).
var now_ms := 0
## Doktryna zamku (#107) do okna wyboru przy S5; null: bez okna.
var doctrine: CastleDoctrine
## Czy okno wyboru doktryny jest otwarte.
var picker := false
var branch := 0
## Wybrana podzakładka epoki (0 = I); bez podzakładek (epoka I) 0.
var age_tab := 0
var selected := ""
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE


func open() -> void:
	visible = true
	_pressed = Target.NONE
	picker = false
	if selected.is_empty() or not _is_shown(selected):
		age_tab = mini(age, last_tab_age()) if has_age_tabs(age) else 0
		_select_first()


func close() -> void:
	visible = false
	picker = false
	closed.emit()


func select(code: String) -> void:
	selected = code
	branch = TechTree.branch(code)
	age_tab = TechTree.age(code) if has_age_tabs(age) else 0


## Zaznacza pierwszą technologię gałęzi w wybranej podzakładce epoki; w pustej nic.
func _select_first() -> void:
	var codes := shown_codes(branch)
	if codes.is_empty():
		selected = ""
	else:
		select(codes[0])


## Kafelki gałęzi `b` widoczne w tej chwili: technologie wybranej podzakładki epoki (od epoki II), bez ukrytych.
func shown_codes(b: int) -> Array[String]:
	var codes := codes_in(b, age_tab, age)
	return research.visible_of(codes, age) if research != null else codes


## Czy drzewko gracza w epoce `player_age` ma podzakładki epok: dopiero od epoki II, jak budowa (#562).
static func has_age_tabs(player_age: int) -> bool:
	return player_age >= 1


## Technologie gałęzi `b` na kafelkach u gracza w epoce `player_age`: z podzakładkami tylko epoki `tab_age`,
## bez nich wszystkie do epoki gracza (ukryte po zbadaniu odsiewa dalej Research.visible_of).
static func codes_in(b: int, tab_age: int, player_age: int) -> Array[String]:
	var tabs := has_age_tabs(player_age)
	var out: Array[String] = []
	for code in TechTree.in_branch(b):
		if (tabs and TechTree.age(code) == tab_age) or (not tabs and TechTree.age(code) <= player_age):
			out.append(code)
	return out


## Lewa krawędź kafelków: od epoki II za kolumną podzakładek epok (w epoce V dwie kolumny, #957).
static func grid_left(left: float, player_age: int) -> float:
	return left + BuildPanel.age_tabs_width(player_age, last_tab_age()) + GAP if has_age_tabs(player_age) else left


## Podzakładki osiągniętych epok w tym samym miejscu i rozmiarze co na ekranie budowy, do ostatniej epoki
## z technologiami (last_tab_age).
static func age_tab_rects(left: float, player_age: int) -> Array[Rect2]:
	return BuildPanel.age_tab_rects(left, player_age, last_tab_age())


## Ostatnia epoka z technologiami w drzewku: epoka bez technologii (V do czasu jej technologii, #956) nie ma
## pustej podzakładki.
static func last_tab_age() -> int:
	var last := 0
	for code in TechTree.codes():
		last = maxi(last, TechTree.age(code))
	return last


func _is_shown(code: String) -> bool:
	return research == null or research.is_visible(code, age)


## Lista kodów bez ukrytych technologii.
func _shown_of(codes: Array[String]) -> Array[String]:
	return research.visible_of(codes, age) if research != null else codes


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()


# --- Układ -----------------------------------------------------------------------------------

static func tab_rects(left: float, right: float) -> Array[Rect2]:
	var n := TechTree.BRANCH_NAMES.size()
	var w := floorf((right - left - (n - 1) * GAP) / n)
	var out: Array[Rect2] = []
	for i in n:
		out.append(Rect2(left + i * (w + GAP), TAB_Y, w, TAB_H))
	return out


## Kafelki `count` technologii gałęzi, po TILE_COLS w rzędzie.
static func tile_rects(left: float, right: float, count: int) -> Array[Rect2]:
	var w := floorf((right - left - (TILE_COLS - 1) * GAP) / TILE_COLS)
	var out: Array[Rect2] = []
	for i in count:
		@warning_ignore("integer_division")
		var row := i / TILE_COLS
		out.append(Rect2(left + (i % TILE_COLS) * (w + GAP), GRID_Y + row * (TILE_H + GAP), w, TILE_H))
	return out


## Badaj i Zamknij w prawym dolnym rogu, pod prawym kciukiem, który otworzył Badania z kolumny.
static func start_rect(view: Vector2, right: float) -> Rect2:
	return BuildPanel.place_rect(view, right)


## Zakup miejsca kolejki badań (#527): na lewo od Badaj, w tym samym rzędzie.
static func buy_rect(view: Vector2, right: float) -> Rect2:
	var r := start_rect(view, right)
	return Rect2(r.position - Vector2(Hud.BUTTON_SIZE.x + Hud.BUTTON_GAP, 0), r.size)


## Zamknij w prawym dolnym rogu panelu szczegółów, jak na ekranie budowy (#673).
static func close_rect(view: Vector2, right: float) -> Rect2:
	return BuildPanel.close_rect(view, right)


## Przyciski 3 doktryn (#107) obok siebie w miejscu szczegółów.
static func picker_rects(left: float, right: float) -> Array[Rect2]:
	var n := CastleDoctrine.count()
	var w := floorf((right - left - (n - 1) * GAP) / n)
	var out: Array[Rect2] = []
	for i in n:
		out.append(Rect2(left + i * (w + GAP), BuildPanel.DETAIL_TOP + BuildPanel.BODY_Y - 2, w, PICK_H))
	return out


static func target_at(p: Vector2, view: Vector2, left: float, right: float, tile_count: int,
		with_picker: bool = false, player_age: int = 0, with_buy: bool = false) -> int:
	if with_picker:
		var pick := Hud.hit(picker_rects(left, right), p)
		if pick >= 0:
			return Target.DOCTRINE + pick
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if start_rect(view, right).has_point(p):
		return Target.START
	if with_buy and buy_rect(view, right).has_point(p):
		return Target.BUY
	var tab := Hud.hit(tab_rects(left, right), p)
	if tab >= 0:
		return Target.TAB + tab
	if has_age_tabs(player_age):
		var age_hit := Hud.hit(age_tab_rects(left, player_age), p)
		if age_hit >= 0:
			return Target.AGE_TAB + age_hit
	var tile := Hud.hit(tile_rects(grid_left(left, player_age), right, tile_count), p)
	if tile >= 0:
		return Target.TILE + tile
	return Target.NONE


# --- Teksty ------------------------------------------------------------------------------------

## Stan technologii po polsku, np. „zbadana”, „w toku 0:42”, „w kolejce 2”, „Epoka II”.
static func state_text(r: Research, code: String, current_age: int, now: int, grid: BuildGrid = null) -> String:
	if r.job_of(code) != null:
		return Lang.t("w toku %s") % Hud.format_time(r.job_of(code).remaining_ms(now))
	if r.queue.has(code):
		return Lang.t("w kolejce %d") % (r.queue.find(code) + 1)
	if r.is_done(code):
		if TechTree.is_leveled(code):
			return Lang.t("poziom %d/%d") % [r.level(code), TechTree.max_level(code, current_age)]
		return Lang.t("zbadana")
	if RulerPerks.is_locked(code, r.done, r.active_perk()):
		return Lang.t("inna umiejętność")
	if TechTree.age(code) > current_age:
		return TechTree.age_label(TechTree.age(code))
	if not r.missing(code).is_empty():
		return Lang.t("zablokowana")
	if grid != null and not Research.has_building(code, grid):
		return Lang.t("brak budynku")
	return Lang.t("dostępna")


## Kod i nazwa technologii, przy doktrynie z poziomami z poziomem: obecnym albo (`next`) tym,
## który da badanie, np. „G1 Karczowanie lasu, poziom 2”.
static func title_of(r: Research, code: String, next: bool = false) -> String:
	var title := "%s %s" % [code, TechTree.tech_name(code)]
	if TechTree.is_leveled(code):
		var lv := r.level(code)
		if next:
			lv += 1
		if lv > 1:
			title += Lang.t(", poziom %d") % lv
	return title


## Premia doktryny z poziomami jako tekst, np. „Premia +25%, następny poziom +30%”; pusty dla innych.
static func level_text(r: Research, code: String, current_age: int) -> String:
	if code == DefensePlan.REACH_TECH:
		return reach_text(r, current_age)
	if TechTree.AGE_LEVELED.has(code):
		return age_leveled_text(r, code, current_age)
	var base := doctrine_base(code)
	if not TechTree.is_leveled(code) or base <= 0:
		return ""
	var lv := r.level(code)
	var now_text := Lang.t("Premia +%d%%") % r.doctrine_percent(code, base) if lv > 0 else Lang.t("Premia +%d%%") % base
	if lv == 0 or lv >= TechTree.max_level(code, current_age):
		return now_text if lv > 0 else ""
	return Lang.t("%s, następny poziom +%d%%") % [now_text, base + TechTree.DOCTRINE_LEVEL_PERCENT * lv]


## Premia O25 Wysunięte straże (#342) jako tekst, np. „Strefa +2 kratki, następny poziom +3”; pusty
## przed zbadaniem.
static func reach_text(r: Research, current_age: int) -> String:
	var code := DefensePlan.REACH_TECH
	var lv := r.level(code)
	if lv == 0:
		return ""
	var now_text := Lang.t("Strefa +%d %s") % [lv * DefensePlan.RADIUS_PER_TECH_LEVEL, _cells(lv * DefensePlan.RADIUS_PER_TECH_LEVEL)]
	if lv >= TechTree.max_level(code, current_age):
		return now_text
	return Lang.t("%s, następny poziom +%d") % [now_text, (lv + 1) * DefensePlan.RADIUS_PER_TECH_LEVEL]


## Premia technologii z poziomem na epokę (TechTree.AGE_LEVELED, ADR 0244), np. „Limit pułapek +4, następny poziom +8”;
## pusty przed zbadaniem.
static func age_leveled_text(r: Research, code: String, current_age: int) -> String:
	var lv := r.level(code)
	if lv == 0:
		return ""
	var top := lv >= TechTree.max_level(code, current_age)
	if code == TrapConfig.LIMIT_TECH:
		var traps := Lang.t("Limit pułapek +%d") % (TrapConfig.TRAPS_PER_TECH_LEVEL * lv)
		return traps if top else Lang.t("%s, następny poziom +%d") % [traps, TrapConfig.TRAPS_PER_TECH_LEVEL * (lv + 1)]
	if code == BattleConfig.WEAPONS_TECH or code == BattleConfig.ARMOR_TECH:
		var per := BattleConfig.WEAPONS_PERCENT_PER_LEVEL if code == BattleConfig.WEAPONS_TECH else BattleConfig.ARMOR_PERCENT_PER_LEVEL
		var bonus := (Lang.t("Obrażenia żołnierzy +%d%%") if code == BattleConfig.WEAPONS_TECH else Lang.t("HP żołnierzy +%d%%")) % (per * lv)
		return bonus if top else Lang.t("%s, następny poziom +%d%%") % [bonus, per * (lv + 1)]
	var cut := Lang.t("Budowa i badania -%d%% czasu") % (ResearchConfig.WORK_CUT_PER_LEVEL * lv)
	return cut if top else Lang.t("%s, następny poziom -%d%%") % [cut, ResearchConfig.WORK_CUT_PER_LEVEL * (lv + 1)]


## „kratka”, „kratki” albo „kratek” po liczbie `n`.
static func _cells(n: int) -> String:
	if n == 1:
		return Lang.t("kratka")
	if n % 10 >= 2 and n % 10 <= 4 and (n % 100 < 12 or n % 100 > 14):
		return Lang.t("kratki")
	return Lang.t("kratek")


## Premia doktryny na poziomie 1 w punktach procentowych: produkcja (G1, G2) z TechTree, bitwa (A1, A2)
## z BattleConfig; 0 dla innych.
static func doctrine_base(code: String) -> int:
	if TechTree.PRODUCTION_BONUS.has(code):
		return int((TechTree.PRODUCTION_BONUS[code] as Array)[1])
	match code:
		"A1":
			return BattleConfig.A1_WOOD_PERCENT - 100
		"A2":
			return BattleConfig.A2_RANGE_PERCENT - 100
	return 0


## Czy technologię da się jeszcze badać (niezbadana albo doktryna poniżej najwyższego poziomu w epoce).
static func can_research_more(r: Research, code: String, current_age: int) -> bool:
	if r.is_planned(code):
		return false
	return not r.is_done(code) or (TechTree.is_leveled(code) and r.level(code) < TechTree.max_level(code, current_age))


## Wymagania jako tekst: budynek badań gałęzi (#165, gdy to nie Dwór, który stoi zawsze) i kody
## z nazwami, a gdy to za szerokie, same kody.
static func requires_text(code: String, max_width: int) -> String:
	var reqs := TechTree.requires(code)
	var building := ResearchConfig.research_building(code)
	var head: PackedStringArray = []
	if building != BuildingTypes.Kind.MANOR:
		head.append(Lang.t(BuildingTypes.NAMES[building]))
	if reqs.is_empty() and head.is_empty():
		return Lang.t("Bez wymagań")
	var named := head.duplicate()
	for req in reqs:
		named.append("%s %s" % [req, TechTree.tech_name(req)])
	var text := Lang.t("Wymaga:") + " " + ", ".join(named)
	if PixelFont.text_width(text) <= max_width:
		return text
	## Za wąsko: skrót budynku (np. „Kwatery” zamiast „Kwatery żołdaków”, #400) i same kody technologii.
	var short: PackedStringArray = []
	if building != BuildingTypes.Kind.MANOR:
		short.append(Lang.short(BuildingTypes.SHORT_NAMES[building]))
	short.append_array(PackedStringArray(reqs))
	return fit_text(Lang.t("Wymaga:") + " " + ", ".join(short), max_width)


## Tekst przycięty do szerokości `max_width` (z wielokropkiem „...”).
static func fit_text(text: String, max_width: int) -> String:
	if PixelFont.text_width(text) <= max_width:
		return text
	var out := text
	while out.length() > 0 and PixelFont.text_width(out + "...") > max_width:
		out = out.substr(0, out.length() - 1)
	return out.strip_edges() + "..."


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
	var t := target_at(touch.position, get_viewport_rect().size, content_left, content_right,
			shown_codes(branch).size(), picker, age, research != null and research.next_slot_price() >= 0)
	if touch.pressed:
		_pressed = t
		return
	var was := _pressed
	_pressed = Target.NONE
	if was != Target.NONE and t == was:
		SoundFx.click()
		_activate(was)


func _activate(t: int) -> void:
	if t >= Target.DOCTRINE:
		var d := t - Target.DOCTRINE
		if can_pick(d):
			picker = false
			doctrine_requested.emit(d)
		return
	if t == Target.CLOSE and picker:
		picker = false
		return
	picker = false
	if t >= Target.TILE:
		select(shown_codes(branch)[t - Target.TILE])
		picker = can_open_picker()
	elif t >= Target.AGE_TAB:
		age_tab = t - Target.AGE_TAB
		_select_first()
	elif t >= Target.TAB:
		branch = t - Target.TAB
		_select_first()
	elif t == Target.START:
		if can_open_picker():
			picker = true
		elif research != null and research.queue.has(selected):
			cancel_requested.emit(selected)
		elif not selected.is_empty():
			research_requested.emit(selected)
	elif t == Target.BUY:
		buy_slot_requested.emit()
	elif t == Target.CLOSE:
		close()


## Widoczne technologie odblokowywane (`unlocks`) albo powiązane przez towary z `code`; bez zaznaczenia
## (pusta podzakładka epoki, #619) żadnych, więc zakładki nie dostają znaczników.
func links_of(code: String, unlocks: bool) -> Array[String]:
	if code.is_empty():
		return [] as Array[String]
	return _shown_of(TechLinks.unlocks(code) if unlocks else TechLinks.related(code))


## Czy zaznaczony kafelek otwiera okno doktryn (#107): zbadane S5.
func can_open_picker() -> bool:
	return doctrine != null and research != null and selected == CastleDoctrine.TECH \
			and research.is_done(CastleDoctrine.TECH)


## Czy doktrynę `d` da się teraz wybrać (przycisk w oknie jest aktywny).
func can_pick(d: int) -> bool:
	return doctrine != null and doctrine.check(d, research, economy, _now_s()) == CastleDoctrine.Result.OK


func _now_s() -> int:
	@warning_ignore("integer_division")
	return now_ms / 1000


## Dolna linia przycisku doktryny `d`: aktywna, cena wyboru albo czas do końca blokady zmiany.
static func pick_status(state: CastleDoctrine, d: int, now_s: int) -> String:
	if state.active == d:
		return Lang.t("aktywna")
	if state.price() == 0:
		return Lang.t("Darmowy wybór")
	var left := state.cooldown_left_s(now_s)
	if left > 0:
		return Lang.t("za %s") % Hud.format_time(left * 1000)
	return Lang.t("%d Zł") % state.price()


## Linia szczegółów zbadanego S5 (#107): aktywna doktryna albo zachęta do wyboru.
static func doctrine_text(state: CastleDoctrine) -> String:
	if CastleDoctrine.is_known(state.active):
		return Lang.t("Doktryna: %s, zmiana %d Zł") % [CastleDoctrine.doctrine_name(state.active), CastleDoctrine.CHANGE_GOLD]
	return Lang.t("Doktryna: brak, pierwszy wybór darmowy")


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	if research == null:
		return
	var view := get_viewport_rect().size
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var theme := PixelUi.theme_age
	var reqs := TechTree.requires(selected)
	var next := links_of(selected, true)
	var linked := links_of(selected, false)
	PixelUi.panel(self, BuildPanel.grid_box(content_left, content_right), theme)
	var tabs := tab_rects(content_left, content_right)
	for i in tabs.size():
		PixelUi.tab(self, tabs[i], Lang.t(TechTree.BRANCH_NAMES[i]), theme, i == branch, _pressed == Target.TAB + i)
		var mark := tab_marker(i, reqs, next, linked)
		if i != branch and mark.a > 0.0:
			# powiązanie w innej gałęzi: pasek w kolorze ramki na dole zakładki (review #157)
			draw_rect(Rect2(tabs[i].position.x + 2, tabs[i].end.y - 3, tabs[i].size.x - 4, 2), mark)
	if has_age_tabs(age):
		var ages := age_tab_rects(content_left, age)
		for i in ages.size():
			PixelUi.framed_button(self, ages[i], BuildPanel.age_tab_label(i), theme,
					i == age_tab or _pressed == Target.AGE_TAB + i, false)
			var age_mark := tab_marker(branch, reqs, next, linked, i)
			if i != age_tab and age_mark.a > 0.0:
				draw_rect(Rect2(ages[i].position.x + 2, ages[i].end.y - 3, ages[i].size.x - 4, 2), age_mark)
	var codes := shown_codes(branch)
	var left := grid_left(content_left, age)
	if codes.is_empty():
		PixelFont.draw_text(self, Vector2(left, GRID_Y + 3), Lang.t(EMPTY_AGE_LABEL), Palette.THATCH[2])
	var tiles := tile_rects(left, content_right, codes.size())
	for i in codes.size():
		var frame := link_color(codes[i], reqs, next, linked, research.is_done(codes[i]))
		_draw_tile(tiles[i], codes[i], codes[i] == selected or _pressed == Target.TILE + i, frame)
	var box := BuildPanel.detail_box(view, content_left, content_right)
	PixelUi.panel(self, box, theme)
	if picker and can_open_picker():
		_draw_picker()
	else:
		_draw_details(box)
	var can_start := not selected.is_empty() and research.check(selected, age, grid) == Research.Result.OK \
			and economy != null and economy.can_afford(research.cost_of(selected))
	var label := start_label(research, selected)
	if can_open_picker():
		label = Lang.t(PICK_LABEL)
		can_start = true
	elif research.queue.has(selected):
		can_start = true
	Hud.paint_button(self, start_rect(view, content_right), label, _pressed == Target.START, not can_start)
	if research.next_slot_price() >= 0:
		Hud.paint_button(self, buy_rect(view, content_right), buy_label(research), _pressed == Target.BUY, false)
	Hud.paint_button(self, close_rect(view, content_right), Lang.t(CLOSE_LABEL), _pressed == Target.CLOSE, false)


## Napis na przycisku w miejscu Badaj (#527): Anuluj przy czekającej technologii, Do kolejki, gdy nie ma wolnego miejsca,
## Ulepsz przy kolejnym poziomie doktryny, inaczej Badaj.
static func start_label(r: Research, code: String) -> String:
	if r.queue.has(code):
		return Lang.t(CANCEL_LABEL)
	if r.is_full() and r.job_of(code) == null:
		return Lang.t(QUEUE_LABEL)
	return Lang.t(LEVEL_UP_LABEL) if r.is_level_up(code) else Lang.t(START_LABEL)


## Napis na przycisku zakupu miejsca kolejki badań, np. „+100 zł”; pusty, gdy kupiono już wszystkie.
static func buy_label(r: Research) -> String:
	var price := r.next_slot_price()
	return "" if price < 0 else Lang.t("+%d Zł") % price


## Linia trwającego badania z kolejką (#527), np. „Trwa: A1 Łucznictwo 0:42; kolejka 1/2: G2”.
static func queue_text(r: Research, now: int) -> String:
	var job := r.jobs[0]
	return with_queue(r, Lang.t("Trwa: %s %s, %s") % [job.code, TechTree.tech_name(job.code), Hud.format_time(job.remaining_ms(now))])


## Tekst `text` ze stanem kolejki badań, np. „…; kolejka 1/2: G2”.
static func with_queue(r: Research, text: String) -> String:
	return Lang.t("%s; kolejka %d/%d%s") % [text, r.queue.size(), r.waiting_capacity(),
			"" if r.queue.is_empty() else ": " + ", ".join(PackedStringArray(r.queue))]


## Kafelek technologii w ramce epoki (#673). Stan widać po kształcie i znaczku, nie tylko po kolorze: zbadana
## zielona z ptaszkiem, z poziomami do zdobycia żółta z ciemnym kodem, w toku z klepsydrą i złotym kodem,
## dostępna wypukła, niedostępna płaska i ciemna
## z kłódką (wykluczona perkiem innego władcy: kłódka w kolorze blokady). Kluczowa ★ ma czerwony znacznik.
func _draw_tile(r: Rect2, code: String, active: bool, frame: Color) -> void:
	var state := tile_state(research, code, age, grid)
	var locked := state == TileState.LOCKED or state == TileState.PERK_LOCKED
	PixelUi.frame(self, r, PixelUi.theme_age, active, locked and not active)
	var known := state == TileState.DONE or state == TileState.LEVELING
	if known:
		draw_rect(r.grow(-2), state_color(state, active))
	var col := tile_text_color(state, active)
	if known:
		var mark_col := Palette.VALID if state == TileState.DONE else Palette.SHADOW
		if state == TileState.DONE:
			_draw_mark(r.position + Vector2(1, 1), CHECK_MARK, mark_col)
		elif research.is_planned(code):
			_draw_mark(r.position + Vector2(1, 1), BUSY_MARK, mark_col)
		# kolejne poziomy: znaczek za każdy poziom ponad pierwszy w lewym dolnym rogu
		for i in research.level(code) - 1:
			draw_rect(Rect2(r.position.x + 2 + 3 * i, r.end.y - 4, 2, 2), mark_col)
	elif state == TileState.ACTIVE:
		_draw_mark(r.position + Vector2(1, 1), BUSY_MARK, Palette.THATCH[2])
	elif locked:
		_draw_mark(Vector2(r.end.x - 4, r.end.y - 4), LOCK_MARK,
				Palette.LOCKED[1] if state == TileState.PERK_LOCKED else Palette.WOOD[3])
	var label := code
	if code == CastleDoctrine.TECH and known and doctrine != null \
			and CastleDoctrine.is_known(doctrine.active):
		label = Lang.short(CastleDoctrine.SHORT_NAMES[doctrine.active])  # aktywna doktryna (#107)
	PixelFont.draw_centered(self, r, label, col)
	if TechTree.is_key(code):
		draw_rect(Rect2(r.end.x - 3, r.position.y + 1, 2, 2), Palette.ACCENT)
	if frame.a > 0.0:
		_draw_frame(r, frame)
	if active:
		_draw_frame(selection_rect(r), SELECTION_COLOR)


func _draw_frame(r: Rect2, col: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), col)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), col)
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), col)
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), col)


## Znaczek z wierszy pikseli („X” zapalony) z lewym górnym rogiem w `at`.
func _draw_mark(at: Vector2, rows: Array[String], col: Color) -> void:
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "X":
				draw_rect(Rect2(at.x + x, at.y + y, 1, 1), col)


## Stan kafelka technologii `code`: zbadana do końca, zbadana z poziomami do zdobycia w tej epoce
## (także gdy kolejny poziom się bada albo czeka), w toku,
## wykluczona perkiem innego władcy, niedostępna (późniejsza epoka, brak wymagań albo budynku badań)
## albo dostępna.
static func tile_state(r: Research, code: String, current_age: int, grid: BuildGrid = null) -> TileState:
	if r.is_done(code):
		return TileState.LEVELING if r.is_planned(code) or can_research_more(r, code, current_age) else TileState.DONE
	if r.is_planned(code):
		return TileState.ACTIVE
	if RulerPerks.is_locked(code, r.done, r.active_perk()):
		return TileState.PERK_LOCKED
	if TechTree.age(code) > current_age or not r.missing(code).is_empty() \
			or (grid != null and not Research.has_building(code, grid)):
		return TileState.LOCKED
	return TileState.AVAILABLE


## Ramka zaznaczenia: 1 px na zewnątrz kafelka, w odstępie GAP, żeby nie myliła się z ramkami powiązań.
static func selection_rect(tile: Rect2) -> Rect2:
	return tile.grow(1)


## Kolor ramki kafelka `code` względem zaznaczonej technologii: wymagana czerwona (spełniona wyblakła
## czerwień SKIN, żeby była widoczna na zielonym kafelku zbadanej, review #157, i nie myliła się
## z ptaszkiem ani z kremowym zaznaczeniem, #356), odblokowywana złota, powiązana niebieska; przezroczysty, gdy brak powiązania.
static func link_color(code: String, reqs: Array[String], next: Array[String], linked: Array[String],
		done: bool) -> Color:
	if reqs.has(code):
		return Palette.SKIN if done else Palette.ACCENT
	if next.has(code):
		return Palette.THATCH[2]
	if linked.has(code):
		return Palette.WATER[2]
	return Color(0, 0, 0, 0)


## Znacznik zakładki gałęzi `i`, w której leży coś powiązanego z zaznaczoną technologią (ramki
## widać tylko w bieżącej zakładce): kolor najważniejszego powiązania albo przezroczysty. Z `only_age` tylko technologie
## tej epoki: znacznik podzakładki epoki w bieżącej gałęzi (#619).
static func tab_marker(i: int, reqs: Array[String], next: Array[String], linked: Array[String],
		only_age: int = -1) -> Color:
	var best := Color(0, 0, 0, 0)
	for code in TechTree.in_branch(i):
		if only_age >= 0 and TechTree.age(code) != only_age:
			continue
		if reqs.has(code):
			return Palette.ACCENT
		if next.has(code):
			best = Palette.THATCH[2]
		elif linked.has(code) and best.a == 0.0:
			best = Palette.WATER[2]
	return best


## Tło kafelka zbadanej albo zwykłej pozycji listy (wybór bota, celu, ranking): zielone albo drewniane,
## zaznaczony jaśniejszy.
static func tile_color(done: bool, active: bool) -> Color:
	return state_color(TileState.DONE if done else TileState.AVAILABLE, active)


## Tło kafelka technologii w stanie `state`: zbadana zielona (trawa), z poziomami do zdobycia
## żółta (strzecha), dostępna i w toku drewniana jak przycisk,
## niedostępna ciemna i płaska; zaznaczony kafelek jest jaśniejszy.
static func state_color(state: TileState, active: bool) -> Color:
	match state:
		TileState.DONE:
			return Palette.GRASS[2] if active else Palette.GRASS[0]
		TileState.LEVELING:
			return Palette.THATCH[2] if active else Palette.THATCH[1]
		TileState.LOCKED, TileState.PERK_LOCKED:
			return Palette.WOOD[1] if active else Palette.WOOD[0]
	return Palette.WOOD[2] if active else Palette.WOOD[1]


## Kolor kodu na kafelku: w toku złoty, niedostępna przygaszona, ale czytelna (na jaśniejszym tle
## zaznaczenia jaśniejsza), na żółtym tle poziomów do zdobycia ciemna, reszta kremowa.
static func tile_text_color(state: TileState, active: bool) -> Color:
	match state:
		TileState.ACTIVE:
			return Palette.THATCH[2]
		TileState.LEVELING:
			return Palette.SHADOW
		TileState.LOCKED, TileState.PERK_LOCKED:
			return Palette.WOOD[3] if active else Palette.WOOD[2]
	return Palette.INK


## Linie szczegółów technologii [tekst, kolor, tekst z prawej], zawinięte do `width` px i najwyżej
## DETAIL_LINES. Kolejność ważności: tytuł ze stanem, efekt, koszt, wymaga, daje, odblokowuje, powiązane,
## trwające badanie; czego nie da się zmieścić, wypada od końca. Z U10 (#1253) trwające badania mają własne wiersze
## z paskiem na dole i to powiązania ustępują im miejsca.
static func detail_lines(r: Research, code: String, current_age: int, now: int, width: int,
		amounts: Array[int] = [], grid: BuildGrid = null, doctrine_state: CastleDoctrine = null) -> Array:
	var head: Array = []
	var title := title_of(r, code)
	if TechTree.is_key(code):
		title += " " + Lang.t("(kluczowa)")
	var state := state_text(r, code, current_age, now, grid)
	head.append([fit_text(title, width - PixelFont.text_width(state) - 6), Palette.INK, state])
	var effect := PixelFont.wrap(Lang.t(TechTree.effect(code)), width, 2)
	var bonus := level_text(r, code, current_age)
	if not bonus.is_empty():
		head.append([fit_text(bonus, width), Palette.VALID, ""])
	if code == CastleDoctrine.TECH and r.is_done(code) and doctrine_state != null:
		head.append([fit_text(doctrine_text(doctrine_state), width), Palette.VALID, ""])
	if can_research_more(r, code, current_age):
		# 5. pole COST_LINE: panel rysuje tę linię jako rząd kosztu „masz/trzeba” z klepsydrą (#673)
		head.append([fit_text("%s, %s, %s" % [TechTree.age_label(TechTree.age(code)), Hud.cost_text(r.cost_of(code)),
				Hud.format_time(r.time_of(code))], width), Palette.INK, "", Hud.missing_tokens(r.cost_of(code), amounts),
				COST_LINE])
	var running := running_lines(r, code, now, width)
	var room := DETAIL_LINES - running.size()
	var links: Array = []
	# brakujący budynek badań na czerwono, jak brakujące surowce
	var missing_building := PackedStringArray()
	if grid != null and not Research.has_building(code, grid) and not r.is_done(code):
		missing_building.append(Lang.t(BuildingTypes.NAMES[ResearchConfig.research_building(code)]))
	links.append([requires_text(code, width), Palette.INK, "", missing_building])
	var gives := gives_text(code, width)
	if not gives.is_empty():
		links.append([gives, Palette.THATCH[2], ""])
	var next := r.visible_of(TechLinks.unlocks(code), current_age)
	if not next.is_empty():
		links.append([codes_text(Lang.t("Odblokowuje:") + " ", next, width), Palette.THATCH[2], ""])
	var linked := r.visible_of(TechLinks.related(code), current_age)
	if not linked.is_empty():
		links.append([codes_text(Lang.t("Powiązane:") + " ", linked, width), Palette.WATER[2], ""])
	# brak miejsca: odblokowuje i powiązane w jednej linii, same kody
	var first_link := 2 if not gives.is_empty() else 1
	if head.size() + 1 + links.size() > room and not next.is_empty() and not linked.is_empty():
		links.resize(first_link)
		links.append([fit_text(Lang.t("Odblokowuje: %s; powiązane: %s") % [", ".join(PackedStringArray(next)),
				", ".join(PackedStringArray(linked))], width), Palette.THATCH[2], ""])
	# dalej brak miejsca: „Daje” (krótkie nazwy) dzieli linię z resztą powiązań, same kody (#503)
	if head.size() + 1 + links.size() > room and links.size() > 2 and not gives.is_empty():
		var rest := PackedStringArray()
		if not next.is_empty():
			rest.append(Lang.t("odbl.") + " " + ", ".join(PackedStringArray(next)))
		if not linked.is_empty():
			rest.append(Lang.t("powiąz.") + " " + ", ".join(PackedStringArray(linked)))
		links.resize(1)
		links.append([fit_text(Lang.t("Daje: %s; %s") % [", ".join(gives_names(code, true)), "; ".join(rest)], width),
				Palette.THATCH[2], ""])
	var tail: Array = []
	if r.researchers() == 1 and r.is_busy() and r.job_of(code) == null:
		tail.append([fit_text(queue_text(r, now), width), Palette.WOOD[3], ""])
	# zablokowana technologia przy dwóch trwających badaniach: wymagania są ważniejsze od kosztu
	if running.size() > 1 and (not r.missing(code).is_empty() or not missing_building.is_empty()):
		head.insert(1, links.pop_front())
	# efekt dostaje drugą linię tylko wtedy, gdy zostaje miejsce po powiązaniach
	var fixed := head.size() + links.size() + tail.size() + 1
	var out: Array = [head[0]]
	for i in mini(effect.size(), maxi(1, room - fixed + 1)):
		out.append([effect[i], Palette.VALID, ""])
	out.append_array(head.slice(1))
	out.append_array(links)
	out.append_array(tail)
	return out.slice(0, room) + running


## Wiersze trwających badań z U10 (#1253), bez zaznaczonego `code`, który ma czas przy tytule: nazwa, czas i pasek
## (5. pole RUN_LINE, 6. promile). Ostatni wiersz ma stan kolejki. Bez U10 pusto, zostaje jedna linia queue_text.
static func running_lines(r: Research, code: String, now: int, width: int) -> Array:
	var out: Array = []
	if r.researchers() == 1:
		return out
	var others := r.jobs.filter(func(job: Research.Job) -> bool: return job.code != code)
	for job: Research.Job in others:
		var time := Hud.format_time(job.remaining_ms(now))
		var text := Lang.t("Trwa: %s") % title_of(r, job.code, true)
		if job == others[-1]:
			text = with_queue(r, text)
		out.append([fit_text(text, width - PixelFont.text_width(time) - 6), Palette.WOOD[3], time, PackedStringArray(),
				RUN_LINE, job.progress_permille(now)])
	return out


## Co technologia daje (#503): jednostki i budynki, które jej wymagają, np. „Daje: Tarczownik”.
## Pełne nazwy, a gdy to za szerokie, krótkie (SHORT_NAMES); pusty napis, gdy nic nie daje.
static func gives_text(code: String, max_width: int) -> String:
	var full := gives_names(code, false)
	if full.is_empty():
		return ""
	var text := Lang.t("Daje:") + " " + ", ".join(full)
	if PixelFont.text_width(text) <= max_width:
		return text
	return fit_text(Lang.t("Daje:") + " " + ", ".join(gives_names(code, true)), max_width)


## Nazwy jednostek i budynków, które daje technologia `code` (pełne albo krótkie). Budynek, który
## nazywa już efekt technologii („budynek Drzewcarz”), nie powtarza się.
static func gives_names(code: String, short: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	for unit in TechLinks.units_of(code):
		out.append(UnitLook.own_short(unit) if short else UnitLook.own_name(unit))
	var effect := TechTree.effect(code)
	for kind in TechLinks.buildings_of(code):
		if effect.contains(BuildingTypes.NAMES[kind]):
			continue
		out.append(Lang.short(BuildingTypes.SHORT_NAMES[kind]) if short else Lang.t(BuildingTypes.NAMES[kind]))
	return out


## Lista kodów z nazwami („Odblokowuje: A22 Kopia rycerska”), a gdy to za szerokie, same kody.
static func codes_text(prefix: String, list: Array[String], max_width: int) -> String:
	var named: PackedStringArray = []
	for c in list:
		named.append("%s %s" % [c, TechTree.tech_name(c)])
	var text := prefix + ", ".join(named)
	if PixelFont.text_width(text) <= max_width:
		return text
	return fit_text(prefix + ", ".join(PackedStringArray(list)), max_width)


## Szczegóły zaznaczonej technologii: do DETAIL_LINES linii między kafelkami a rzędem przycisków.
## Szczegóły w panelu `box` (#673): tytuł ze stanem na wstędze, koszt jako rząd „masz/trzeba” z klepsydrą.
func _draw_details(box: Rect2) -> void:
	if selected.is_empty():
		return
	var left := content_left + BuildPanel.TEXT_IN
	var right := content_right - BuildPanel.TEXT_IN
	var amounts: Array[int] = economy.amounts if economy != null else [] as Array[int]
	var lines := detail_lines(research, selected, age, now_ms, int(right - left), amounts, grid, doctrine)
	var y := box.position.y + BuildPanel.BODY_Y
	for i in lines.size():
		var l: Array = lines[i]
		if i == 0:
			PixelUi.ribbon(self, box, l[0] as String, PixelUi.theme_age)
			PixelFont.draw_right(self, right, box.position.y + 4, l[2] as String, Palette.THATCH[2], true)
			continue
		if l.size() > 4 and l[4] == COST_LINE:
			RecruitPanel.draw_requirements(self, Vector2(left, y), right,
					RecruitPanel.resource_items(research.cost_of(selected), amounts), Hud.time_text(research.time_of(selected)))
		else:
			var tokens: PackedStringArray = l[3] if l.size() > 3 else PackedStringArray()
			Hud.draw_highlighted(self, Vector2(left, y), l[0] as String, l[1] as Color, tokens, Palette.ACCENT)
			if not (l[2] as String).is_empty():
				PixelFont.draw_right(self, right, y, l[2] as String, Palette.THATCH[2])
			if l.size() > 5 and l[4] == RUN_LINE:
				# pasek 1 px pod tekstem, w całych pikselach
				var w := int(right - left)
				var bar_y := y + PixelFont.LINE
				draw_rect(Rect2(left, bar_y, w, 1), PixelUi.frame_ramp(PixelUi.theme_age)[0])
				draw_rect(Rect2(left, bar_y, w * int(l[5]) / 1000, 1), Palette.THATCH[2])
		y += LINE_STEP


## Okno doktryn (#107) w miejscu szczegółów: 3 przyciski z nazwą, efektem i ceną albo blokadą.
func _draw_picker() -> void:
	var rects := picker_rects(content_left, content_right)
	var now_s := _now_s()
	for d in rects.size():
		var r := rects[d]
		var enabled := can_pick(d)
		PixelUi.frame(self, r, PixelUi.theme_age, _pressed == Target.DOCTRINE + d, not enabled)
		var text_w := int(r.size.x) - 4
		var x := r.position.x + 2
		var y := r.position.y + 2
		var name_col: Color = Palette.VALID if doctrine.active == d else Palette.INK
		PixelFont.draw_text(self, Vector2(x, y), fit_text(CastleDoctrine.doctrine_name(d), text_w), name_col)
		var lines := PixelFont.wrap(Lang.t(CastleDoctrine.effect(d)), text_w, PICK_LINES - 2)
		for i in lines.size():
			PixelFont.draw_text(self, Vector2(x, y + (i + 1) * PixelFont.LINE), lines[i],
					Palette.WOOD[3] if not enabled else Palette.INK)
		PixelFont.draw_text(self, Vector2(x, y + (PICK_LINES - 1) * PixelFont.LINE),
				fit_text(pick_status(doctrine, d, now_s), text_w), Palette.THATCH[2])
