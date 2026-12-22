class_name DefensePanel
extends Control
## Ustawienia obrony (#19, #20, notatka Interfejs): własny zamek w trybie edycji. Na dole pasek
## oddziałów załogi, nad nim opis wybranego oddziału, w kolumnie przy prawej krawędzi Zadanie, Wieże,
## Zdejmij i Gotowe. Gracz wybiera oddział na pasku, przyciskiem Zadanie zadanie z listy, a dotykiem kratki
## w strefie wokół donżonu jego miejsce. Lista zadań (#731) działa jak lista manewrów ataku (AttackPanel):
## panel ze wstęgą „Zadania: 1. Topornik”, wiersz z nazwą i opisem, ptaszek przy obecnym (albo domyślnym)
## zadaniu, zadania klasy niedostępne teraz (epoka, badanie, Studnia, pełny garnizon) wyszarzone z kłódką
## i powodem, strony z „Więcej”; dotknięcie poza listą ją zamyka. Miejsce: przy Obronie odcinka
## trawę albo odcinek wału, palisady, bramy czy wieży, przy Patrolu kolejne punkty trasy (do 3).
## Dotknięcie miejsca innego oddziału na mapie wybiera ten oddział. Strzelec przy Obronie odcinka
## może stanąć na samym wale albo palisadzie (dotknięcie muru), a Wypad konnicy wskazuje się bramą:
## mapa oznacza bramy do wyboru (#1205), jedyną bramę Wypad bierze od razu, a dotknięcie bramy przenosi
## też Wypad domyślny.
## Konnica może też stanąć Przed murami (dotknięcie trawy, także na zewnątrz).
## Oddział bez ustawionego zadania ma zadanie domyślne swojej klasy (DefensePlan.default_order), opis
## to podaje. Wieże zmieniają priorytet celów wież, Zdejmij wraca do zadania domyślnego. Mapę i zadania
## rysuje main; ten węzeł rysuje tylko przyciski. Pułapki (#100) przełączają pasek na rodzaje pułapek:
## dotknięcie kratki stawia wybraną (koszt schodzi od razu), dotknięcie pułapki ją usuwa (bez zwrotu),
## a Załoga wraca do oddziałów. Historia (#29, #328) otwiera listę ostatnich obron: po obejrzeniu ataku
## gracz wraca tu i od razu poprawia obronę. Karta komendanta (#31, #597) w lewym górnym rogu ma medalion z portretem
## i imieniem (GeneralCard) oraz siłę obrony, bez ramki. Medalion otwiera dymek premii, a jego Zmień przełącza komendanta obrony:
## brak, a potem każdy generał gracza poza generałem ataku. Komendant dowodzi całą obroną, nie stoi na mapie.
## Zadanie Garnizon Dworu (#81) daje się wybrać tylko, gdy oddział mieści się w pojemności Dworu
## (inaczej wiersz listy jest zablokowany); opis pokazuje zajęte miejsca garnizonu.
## Ślad (#448, S4, pod Zasięgiem): następne dotknięcie kratki zostawia tam fałszywy ślad wybranego oddziału, drugie
## dotknięcie przycisku go zdejmuje. W trybie pułapek Fałszywe (S6, przy gotowym Fałszywym stanowisku) przełącza stawianie
## na darmowe fałszywe pułapki.
## Dotknięcia poza przyciskami idą do mapy (kamera i tap()).

## Układ albo wybór zmienił się (mapa ma się przerysować, a gra zapisać).
signal changed(message: String)
signal back_requested
## Historia (#29, #328): lista ostatnich obron.
signal replays_requested
## Sam komunikat dla paska, bez zmiany planu (bez zapisu gry), np. otwarcie listy zadań (#731).
signal hint(message: String)

## PANEL: dotknięcie dolnego panelu poza kafelkami (#673) nie idzie do mapy.
## COMMANDER: okrąg komendanta na karcie, CHANGE: Zmień w dymku premii (#597).
enum Target { NONE = -1, CLEAR, BACK, TASK, TOWERS, TRAPS, CREW, REPLAYS, COMMANDER, REACH, CHANGE, TRACE, DECOYS, PANEL = 40, MORE = 50,
		SQUAD = 100, PICK = 200 }
const COLUMN: Array[int] = [Target.TASK, Target.TOWERS, Target.TRAPS, Target.CLEAR, Target.REPLAYS, Target.BACK]
const LABELS: Array[String] = ["Zadanie", "Wieże", "Pułapki", "Zdejmij", "Historia", "Gotowe"]
## Dymek premii bez komendanta (#597).
const NO_COMMANDER := "Obrona bez komendanta"
## Przełącznik zasięgu wież na mapie (#730), pod kartą komendanta.
const REACH_LABEL := "Zasięg"
## Fałszywy ślad oddziału i fałszywe pułapki (#448).
const TRACE_LABEL := "Ślad"
const TRACE_HINT := "Fałszywy ślad: dotknij kratki, gdzie zwiad ma go widzieć"
const DECOY_LABEL := "Fałszywe"
const DECOY_HINT := "Fałszywe pułapki: zwiad je widzi, w bitwie nie działają"
## Kolumna w trybie pułapek (#100).
const TRAP_COLUMN: Array[int] = [Target.CREW, Target.BACK]
const TRAP_LABELS: Array[String] = ["Załoga", "Gotowe"]
## Postawioną pułapkę usuwa jej dotknięcie (komunikat „Usunięto: …”).
const TRAP_HINT := "Wybierz pułapkę i dotknij kratki"
const MORE_LABEL := "Dalej"
const HINT := "Wybierz oddział i dotknij kratki w strefie"
const AT_KEEP := "przy donżonie"
## Podpowiedzi Obrony murów (#399): piechota tylko na wał i palisadę, strzelcy też na wieżę i Kopiec.
const WALL_HINT := "Obrona murów: dotknij wału lub ostrokołu"
const WALL_HINT_RANGED := "Obrona murów: mur, wieża, kopiec, droga kryta"
## Wstęga listy zadań (#731), jak AttackPanel.PICK_TITLE.
const PICK_TITLE := "Zadania"
## Dopisek przy zadaniu domyślnym oddziału bez ustawionego zadania (#731).
const DEFAULT_MARK := "(domyślne)"
const SQUAD_TILE := AttackPanel.SQUAD_TILE
const INFO_H := AttackPanel.INFO_H
## Napis kafelka pułapki: wcięcie od lewej ramki (znak pułapki albo kłódka), jak w kafelku oddziału.
const TILE_IN := AttackPanel.TILE_IN
## Odstępy w linii opisu pułapki: nazwa, rząd kosztu i stan po prawej.
const TRAP_GAP := 6

var plan: DefensePlan
## Generałowie gracza (#31) do wyboru komendanta; ustawia je main.gd.
var generals: Generals
## Zamek i epoka: do zadań domyślnych w opisie i do Wypadu konnicy (od epoki II).
var castle: BuildGrid
var age := 0
## Tryb pułapek (#100): wybrany rodzaj, a do wymagań i kosztu badania, surowce i zbrojownia gracza.
var trap_mode := false
var trap_kind := 0
## Stawianie fałszywych pułapek (#448) w trybie pułapek i czekanie na kratkę fałszywego śladu w trybie załogi.
var decoy_mode := false
var trace_mode := false
## Zasięg wszystkich wież na mapie (#730); przełącza go przycisk Zasięg, domyślnie wyłączony.
var show_tower_reach := false
var research: Research
## Rekrutacja gracza (#81): do pojemności garnizonu liczą się też jednostki w szkoleniu.
var recruitment: Recruitment
var economy: Economy
var goods: Goods
## Oddziały załogi [rodzaj, liczba] (Recruitment.defense_squads(), #648) i ich id z rekrutacji.
var squads: Array = []
var ids: Array[int] = []
## Wybrany oddział (indeks w `squads`) i pierwszy oddział widoczny na pasku.
var selected := 0
var first := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET
## Otwarta lista zadań wybranego oddziału (#731) i jej strona (od 0).
var picking := false
var pick_page := 0
## Otwarty dymek premii komendanta (#597).
var bubble := false
var _pressed := Target.NONE
## Dotknięcie zamknęło listę: jego puszczenie nie trafia już do mapy.
var _swallow_release := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()


## Otwiera edycję układu `p` dla załogi `army` (oddziały [rodzaj, liczba]) o id `squad_ids`.
func open(p: DefensePlan, army: Array, squad_ids: Array[int], castle_grid: BuildGrid = null, current_age: int = 0) -> void:
	plan = p
	castle = castle_grid
	age = current_age
	squads = army
	ids = squad_ids
	bubble = false
	selected = clampi(selected, 0, maxi(0, squads.size() - 1))
	first = 0
	# zawsze od załogi, nawet gdy ostatnio zamknięto ekran w trybie pułapek (review #186)
	trap_mode = false
	trap_kind = 0
	decoy_mode = false
	trace_mode = false
	picking = false
	pick_page = 0
	visible = true


func selected_id() -> int:
	return ids[selected] if selected >= 0 and selected < ids.size() else 0


# --- Układ paska (statyczne, testowane bez ekranu) -------------------------------------------------

## Ile kafelków mieści pasek oddziałów między `left` i `right`.
static func tiles_fit(left: float, right: float) -> int:
	return maxi(1, int((right - left + Hud.BUTTON_GAP) / (SQUAD_TILE.x + Hud.BUTTON_GAP)))


## Indeksy oddziałów widocznych na pasku od `start`. Gdy wszystkie się nie mieszczą, ostatni
## kafelek to Dalej (przewija pasek), więc oddziałów jest o jeden mniej.
static func visible_squads(count: int, fit: int, start: int) -> Array[int]:
	var cap := fit if count <= fit else maxi(1, fit - 1)
	var out: Array[int] = []
	for i in range(start, mini(count, start + cap)):
		out.append(i)
	return out


## Pierwszy oddział po Dalej: następna strona, a po ostatniej znów pierwsza.
static func next_first(count: int, fit: int, start: int) -> int:
	var cap := maxi(1, fit - 1)
	return 0 if start + cap >= count else start + cap


static func tile_rect(view: Vector2, left: float, slot: int) -> Rect2:
	return AttackPanel.squad_rect(view, left, slot)


## Dolny panel (#673): ten sam co na ekranie Atak.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return AttackPanel.panel_rect(view, left, right)


## Cel pod punktem: przycisk kolumny, Dalej, oddział (SQUAD + indeks) albo NONE.
static func column(traps_shown: bool) -> Array[int]:
	return TRAP_COLUMN if traps_shown else COLUMN


static func column_labels(traps_shown: bool) -> Array[String]:
	var out: Array[String] = []
	for s in TRAP_LABELS if traps_shown else LABELS:
		out.append(Lang.t(s))
	return out


## Cel pod punktem; `count` to liczba kafelków (oddziałów albo rodzajów pułapek w trybie pułapek), `decoys`: widać
## przycisk Ślad, a w trybie pułapek Fałszywe (#448, has_decoy_button).
static func target_at(p: Vector2, view: Vector2, left: float, right: float, count: int, start: int,
		traps_shown: bool = false, decoys: bool = false) -> int:
	var col := column(traps_shown)
	for i in col.size():
		if Hud.column_rect(right, i).has_point(p):
			return col[i]
	if not traps_shown and AttackPanel.portrait_rect(left).has_point(p):
		return Target.COMMANDER
	if not traps_shown and AttackPanel.card_rect(left).has_point(p):
		return Target.PANEL
	if not traps_shown and reach_rect(left).has_point(p):
		return Target.REACH
	if decoys and (decoys_rect(left) if traps_shown else trace_rect(left)).has_point(p):
		return Target.DECOYS if traps_shown else Target.TRACE
	var fit := tiles_fit(left, right)
	var shown := visible_squads(count, fit, start)
	for slot in shown.size():
		if tile_rect(view, left, slot).has_point(p):
			return Target.SQUAD + shown[slot]
	if count > fit and tile_rect(view, left, shown.size()).has_point(p):
		return Target.MORE
	if panel_rect(view, left, right).has_point(p):
		return Target.PANEL
	return Target.NONE


# --- Edycja ---------------------------------------------------------------------------------------

## Przycisk Zasięg (#730): lewa kolumna pod kartą komendanta (#597).
static func reach_rect(left: float) -> Rect2:
	return Rect2(Vector2(left, AttackPanel.card_rect(left).end.y + Hud.BUTTON_GAP), Hud.BUTTON_SIZE)


## Przycisk Ślad (#448): pod Zasięgiem.
static func trace_rect(left: float) -> Rect2:
	var r := reach_rect(left)
	return Rect2(Vector2(left, r.end.y + Hud.BUTTON_GAP), r.size)


## Przycisk Fałszywe (#448) w trybie pułapek: lewa kolumna na wysokości pierwszego przycisku prawej.
static func decoys_rect(left: float) -> Rect2:
	return Rect2(Vector2(left, Hud.column_rect(0.0, 0).position.y), Hud.BUTTON_SIZE)


## Czy widać przycisk Ślad (S4), a w trybie pułapek Fałszywe (gotowe Fałszywe stanowisko).
func has_decoy_button() -> bool:
	if trap_mode:
		return castle != null and DefensePlan.decoy_limit(castle) > 0
	return research != null and research.is_done(DefensePlan.TRACE_TECH)


# --- Zasięg (#730) ---------------------------------------------------------------------------------

## Zasięg jednostki obrońcy `unit` w kratkach z badaniami obrońcy `research` (A2), jak Battle.range_of.
static func unit_reach(unit: int, research: Research) -> int:
	return AttackPlanner.unit_range(unit, research)


## Kratki w zasięgu oddziału `squad_id` z jednostkami `unit` na jego posterunku z planu `plan`, z premią
## stanowiska (Battle.post_range_bonus). Oddział bez posterunku albo bez strzału z dystansu: pusto. Przy Kontrminach (#1263)
## kwadrat, w którym oddział słyszy podkop (Battle._heard_mine).
static func squad_reach(grid: BuildGrid, plan_: DefensePlan, unit: int, squad_id: int, research: Research) -> Array[Vector2i]:
	var o := plan_.order_for(squad_id)
	if o == null or o.post == DefensePlan.NO_POST or not grid.terrain.in_bounds(o.post):
		return []
	if o.task == DefensePlan.Task.COUNTERMINE:
		var heard: Array[Vector2i] = []
		var side := 2 * BattleConfig.COUNTERMINE_RADIUS + 1
		for i in side * side:
			@warning_ignore("integer_division")
			var c := o.post - Vector2i.ONE * BattleConfig.COUNTERMINE_RADIUS + Vector2i(i % side, i / side)
			if grid.terrain.in_bounds(c):
				heard.append(c)
		return heard
	var r := unit_reach(unit, research)
	if r < BattleConfig.RANGED_MIN_RANGE:
		return []
	r += Battle.post_range_bonus(grid, o.post, unit, o.task)
	return Battle.reach_cells(Battle.cell_origin(o.post), r, grid.terrain.size)


## Kratki w zasięgu strzał wszystkich zbudowanych wież i Fortów zewnętrznych (Battle.shoots_arrows) zamku `grid` (z premią Kopców), bez powtórzeń, w kolejności
## wierszami (PlanMarks.reach rysuje je jednym obszarem).
static func tower_reach(grid: BuildGrid) -> Array[Vector2i]:
	var inside: Dictionary[Vector2i, bool] = {}
	var ids_sorted: Array[int] = []
	ids_sorted.assign(grid.kinds.keys())
	ids_sorted.sort()
	for id in ids_sorted:
		if not Battle.shoots_arrows(grid.kinds[id]) or grid.levels[id] < 1:
			continue
		for c in Battle.reach_cells(Battle.structure_origin(grid.buildings[id]), Battle.planned_tower_range(grid, id),
				grid.terrain.size):
			inside[c] = true
	return _rows(grid, inside)


## Kratki w zasięgu dział w Basztach artyleryjskich zamku `grid` (#784): pierścień TOWER_GUN_MIN_RANGE–tower_gun_range
## od środka każdej baszty (jak Battle.gun_target), bez powtórzeń, wierszami. Pusto, gdy w bitwie działa by nie
## strzelały: bez O11 w badaniach obrońcy `research` albo bez zbudowanej Prochowni (Battle.gun_supplied), której nie
## potrzebuje tylko Reduta (#1085, OWN_POWDER_KINDS).
static func gun_reach(grid: BuildGrid, research: Research) -> Array[Vector2i]:
	if research == null or not research.is_done("O11"):
		return []
	var supplied := false
	for id: int in grid.kinds:
		if BattleConfig.TOWER_GUN_SUPPLY_KINDS.has(grid.kinds[id]) and grid.levels[id] >= 1:
			supplied = true
	var inside: Dictionary[Vector2i, bool] = {}
	for id: int in grid.kinds:
		if Battle.artillery_tower(grid.kinds[id], grid.levels[id]) \
				and (supplied or BattleConfig.OWN_POWDER_KINDS.has(grid.kinds[id])):
			for c in Battle.reach_cells(Battle.structure_origin(grid.buildings[id]),
					BattleConfig.tower_gun_range(grid.kinds[id]),
					grid.terrain.size, BattleConfig.TOWER_GUN_MIN_RANGE):
				inside[c] = true
	return _rows(grid, inside)


## Kratki `inside` wierszami, od góry (PlanMarks.reach rysuje je jednym obszarem).
static func _rows(grid: BuildGrid, inside: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in grid.terrain.size:
		for x in grid.terrain.size:
			if inside.has(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


## Kolejny komendant obrony (#31): brak → generałowie gracza po kolei (bez generała ataku) → brak.
## Zwraca komunikat.
static func next_commander(p: DefensePlan, g: Generals) -> String:
	if g == null or g.roster.is_empty():
		return Lang.t("Najpierw zwerbuj generała w Dworze")
	p.next_commander(g, g.attack_kind)
	return commander_text(p, g)


## Rodzaj komendanta obrony albo -1.
static func commander_of(p: DefensePlan) -> int:
	return p.commander if p != null else -1


## Dymek premii komendanta pod kartą (#597).
static func bubble_rect(left: float, p: DefensePlan, g: Generals) -> Rect2:
	return GeneralCard.bubble_rect(AttackPanel.card_rect(left), GeneralCard.lines(g, commander_of(p), Lang.t(NO_COMMANDER)).size(),
			GeneralCard.can_change(g))


## Wskaźnik siły obrony (#263), np. „Siła obrony 245”: załoga, pułapki i umocnienia (Strength.defense).
static func strength_text(r: Recruitment, p: DefensePlan, g: BuildGrid) -> String:
	return Lang.t("Siła obrony %d") % Strength.defense(r, p, g)


## Lewy górny róg siły obrony na karcie komendanta (#597): pierwsza linia obok okręgu, jak siła ataku.
static func strength_pos(left: float) -> Vector2:
	return AttackPanel.card_line(left, 0)


## Opis komendanta: „Komendant: brak” albo „Komendant: Wódz drużyny, poz. 2”.
static func commander_text(p: DefensePlan, g: Generals) -> String:
	if p.commander < 0 or g == null or not g.has_general(p.commander):
		return Lang.t("Komendant: brak")
	return Lang.t("Komendant: %s") % Generals.label(g.get_general(p.commander))


## Zadanie oddziału jako tekst: „przy donżonie”, „Obrona odcinka”, „Patrol 2/3 pkt”; bez miejsca
## z prośbą o dotknięcie mapy.
static func task_text(o: DefensePlan.Order, g: BuildGrid = null) -> String:
	if o == null:
		return Lang.t(AT_KEEP)
	if o.task == DefensePlan.Task.KEEP or o.task == DefensePlan.Task.GARRISON or o.task == DefensePlan.Task.RESERVE:
		return Lang.t(DefensePlan.TASK_NAMES[o.task])
	if o.post == DefensePlan.NO_POST:
		return Lang.t("%s: dotknij mapy") % Lang.t(DefensePlan.TASK_NAMES[o.task])
	if o.task == DefensePlan.Task.PATROL:
		if o.route.is_empty():
			return Lang.t("Patrol 1/%d: dodaj punkt") % (DefensePlan.MAX_ROUTE + 1)
		return Lang.t("Patrol %d/%d pkt") % [o.route.size() + 1, DefensePlan.MAX_ROUTE + 1]
	var station := o.task == DefensePlan.Task.HOLD or o.task == DefensePlan.Task.WALL
	if station and g != null and DefensePlan.wall_post(g, o.post):
		return Lang.t("Na murze")
	if station and g != null and DefensePlan.station_post(g, o.post):
		var on := g.building_at(o.post)
		if on != 0 and g.kinds[on] == BuildingTypes.Kind.COVERED_WAY:
			return Lang.t("Przed fosą")
		return Lang.t("Na kopcu") if on != 0 and g.kinds[on] == BuildingTypes.Kind.MOUND else Lang.t("Na wieży")
	return Lang.t(DefensePlan.TASK_NAMES[o.task])


## Opis zadania domyślnego oddziału klasy `unit_class` („domyślnie: Obrona murów” itd.); bez murów
## i bramy „przy donżonie”.
static func default_text(g: BuildGrid, unit_class: int, current_age: int) -> String:
	var o := DefensePlan.default_order(g, unit_class, current_age) if g != null else null
	if o == null:
		return Lang.t(AT_KEEP)
	if o.task == DefensePlan.Task.SORTIE:
		return Lang.t("domyślnie: wypad")
	if o.task == DefensePlan.Task.WALL:
		return Lang.t("domyślnie: %s") % Lang.t(DefensePlan.TASK_NAMES[DefensePlan.Task.WALL])
	if DefensePlan.wall_post(g, o.post):
		return Lang.t("domyślnie: na murze")
	return Lang.t("domyślnie: przy bramie")


func unit_of(i: int) -> int:
	return int((squads[i] as Array)[0])


func unit_class_of(i: int) -> int:
	return UnitTypes.unit_class(unit_of(i))


## Opis oddziału na pasku nad kafelkami: [numer, rodzaj i liczba; zadanie].
func describe(i: int) -> Array[String]:
	var sq: Array = squads[i]
	var o := plan.order_for(ids[i])
	var text := task_text(o, castle) if o != null else default_text(castle, unit_class_of(i), age)
	if o != null and o.task == DefensePlan.Task.GARRISON:
		text += " " + garrison_text()
	return ["%d. %s ×%d" % [i + 1, UnitLook.own_name(int(sq[0])), int(sq[1])], text]


## Gdzie stoi oddział na stanowisku `cell` (mur, wieża, Kopiec albo Droga kryta), małą literą do komunikatu.
static func station_where(grid: BuildGrid, cell: Vector2i) -> String:
	if DefensePlan.wall_post(grid, cell):
		return Lang.t("na murze")
	if grid.kinds[grid.building_at(cell)] == BuildingTypes.Kind.COVERED_WAY:
		return Lang.t("przed fosą")
	return Lang.t("na kopcu") if grid.kinds[grid.building_at(cell)] == BuildingTypes.Kind.MOUND else Lang.t("na wieży")


## Dotknięcie kratki `cell` własnego zamku. Miejsce innego oddziału go wybiera. Odcinek umocnień
## (wał, palisada, brama, wieża) w strefie daje miejsce tuż przy nim od strony donżonu, a strzelcom
## stanowisko na murze albo na wieży (#232). Przy Patrolu kolejne dotknięcia dodają punkty trasy
## (czwarte zaczyna trasę od nowa), inaczej kratka staje się miejscem Obrony odcinka. Zwraca komunikat
## dla paska. Fałszywy ślad (#448) znika, gdy na jego kratce stanie inny oddział.
func tap(grid: BuildGrid, cell: Vector2i) -> String:
	var message := _tap_cell(grid, cell)
	plan.clear_crowded_trace()
	return message


func _tap_cell(grid: BuildGrid, cell: Vector2i) -> String:
	if trap_mode:
		return tap_trap(grid, cell)
	if squads.is_empty():
		return Lang.t("Najpierw wyszkol wojsko: Kwatery i Wojsko")
	if trace_mode:
		return tap_trace(grid, cell)
	var holder := plan.squad_at(cell)
	if holder != 0 and holder != selected_id() and ids.has(holder):
		select(ids.find(holder))
		return Lang.t("Oddział %d: %s") % [selected + 1, task_text(plan.order_for(holder), grid)]
	var o := plan.order_for(selected_id())
	var patrol := o != null and o.task == DefensePlan.Task.PATROL
	# Na machiny (#692) stoi na kratce trawy jak Przed murami
	var field := o != null and (o.task == DefensePlan.Task.FIELD or o.task == DefensePlan.Task.HUNT)
	var id := grid.building_at(cell) if grid.terrain.in_bounds(cell) else 0
	if o != null and o.task == DefensePlan.Task.KEEP:
		return Lang.t("Przy donżonie: zmień Zadanie, żeby wskazać miejsce")
	if o != null and o.task == DefensePlan.Task.GARRISON:
		return Lang.t("Garnizon Dworu: zmień Zadanie, żeby wskazać miejsce")
	if o != null and o.task == DefensePlan.Task.RESERVE:
		return Lang.t("Rezerwa czeka przy donżonie: zmień Zadanie, żeby wskazać miejsce")
	if o != null and o.task == DefensePlan.Task.FIREFIGHT:
		# Gaszenie pożarów (#35) wskazuje się Studnią: oddział czeka tuż przy niej
		if id == 0 or grid.kinds[id] != BuildingTypes.Kind.WELL or grid.levels[id] < 1 \
				or not DefensePlan.zone(grid).has_point(cell):
			return Lang.t("Gaszenie: dotknij Studni")
		var beside := DefensePlan.section_post(grid, id)
		if beside == DefensePlan.NO_POST:
			return Lang.t("Studnia: brak miejsca obok")
		o.post = beside
		return Lang.t("Oddział %d: gasi pożary przy Studni") % (selected + 1)
	var on_gate := id != 0 and grid.kinds[id] == BuildingTypes.Kind.GATE
	if o != null and o.task == DefensePlan.Task.SORTIE and not on_gate:
		return Lang.t("Wypad: dotknij bramy")
	if on_gate and current_task() == DefensePlan.Task.SORTIE:
		# Wypad konnicy, także domyślny (#1205), wskazuje się bramą: oddział czeka tuż za nią, od strony donżonu
		var why := DefensePlan.sortie_problem(grid, id)
		if not why.is_empty():
			return why
		return _sortie_through(grid, id)
	if o != null and o.task == DefensePlan.Task.WALL:
		# Obrona murów (#399): strzelcy na mur, wieżę, Kopiec albo Drogę krytą, piechota tylko na wał i palisadę
		var cls := unit_class_of(selected)
		if not DefensePlan.wall_task_post(grid, cell, cls):
			return Lang.t(WALL_HINT_RANGED) if cls == RecruitmentConfig.UnitClass.RANGED else Lang.t(WALL_HINT)
		plan.set_post(selected_id(), cell)
		return Lang.t("Oddział %d: %s, %s") % [selected + 1, station_where(grid, cell), BuildingLook.own_name(grid.kinds[id])]
	if not patrol and not field and DefensePlan.station_post(grid, cell) \
			and unit_class_of(selected) == RecruitmentConfig.UnitClass.RANGED:
		# strzelcy stają na samym murze (#20), na wieży (#232), na Kopcu (#35) albo na Drodze krytej (#1257)
		plan.set_post(selected_id(), cell)
		return Lang.t("Oddział %d: %s, %s") % [selected + 1, station_where(grid, cell), BuildingLook.own_name(grid.kinds[id])]
	# odcinek umocnień przyciąga tylko Obronę odcinka; punkt patrolu stawia się na trawie (review #181)
	var section := ""
	if not patrol and not field and id != 0 and DefensePlan.is_section(grid.kinds[id]) and DefensePlan.zone(grid).has_point(cell):
		section = BuildingLook.own_name(grid.kinds[id])
		cell = DefensePlan.section_post(grid, id)
		if cell == DefensePlan.NO_POST:
			return Lang.t("%s: brak miejsca od środka") % section
	var problem := DefensePlan.post_problem(grid, cell)
	if not problem.is_empty():
		return problem
	if patrol:
		if o.post == DefensePlan.NO_POST or o.route.size() >= DefensePlan.MAX_ROUTE:
			o.post = cell
			o.route.clear()
		else:
			o.route.append(cell)
		return Lang.t("Oddział %d: patrol, punkt %d z %d") % [selected + 1, o.route.size() + 1, DefensePlan.MAX_ROUTE + 1]
	plan.set_post(selected_id(), cell)
	if field:
		return Lang.t("Oddział %d: %s") % [selected + 1, Lang.t("na machiny") if o.task == DefensePlan.Task.HUNT else Lang.t("przed murami")]
	if o != null and o.task == DefensePlan.Task.COUNTERMINE:
		return Lang.t("Oddział %d: %s") % [selected + 1, task_text(o)]
	if not section.is_empty():
		return Lang.t("Oddział %d: obrona odcinka, %s") % [selected + 1, section]
	return Lang.t("Oddział %d: obrona odcinka") % (selected + 1)


## Wypad wybranego oddziału przez bramę `gate` zamku `grid` (#1205). Zwraca komunikat.
func _sortie_through(grid: BuildGrid, gate: int) -> String:
	plan.set_task(selected_id(), DefensePlan.Task.SORTIE).post = DefensePlan.gate_post(grid, gate)
	return Lang.t("Oddział %d: wypad przez bramę") % (selected + 1)


## Dotknięcie kratki po przycisku Ślad (#448): fałszywy ślad wybranego oddziału staje na `cell` (zamek ma jeden ślad,
## więc poprzedni znika). Złe miejsce zostawia tryb śladu włączony.
func tap_trace(grid: BuildGrid, cell: Vector2i) -> String:
	var problem := plan.trace_problem(grid, selected_id(), unit_class_of(selected), cell)
	if not problem.is_empty():
		return problem
	plan.set_trace(selected_id(), cell)
	trace_mode = false
	return Lang.t("Oddział %d: fałszywy ślad dla zwiadu") % (selected + 1)


## Dotknięcie kratki w trybie pułapek (#100): pułapka na kratce znika (bez zwrotu kosztu), inaczej
## staje wybrana, gdy spełnia wymagania (epoka, technologia, budynki), limit zamku, miejsce i koszt.
## Fałszywa pułapka (#448) znika od dotknięcia w obu trybach, a przy `decoy_mode` staje nowa, bez kosztu.
func tap_trap(grid: BuildGrid, cell: Vector2i) -> String:
	var decoy := plan.decoy_trap_at(cell)
	if decoy != null:
		plan.remove_decoy_trap(cell)
		return Lang.t("Usunięto: %s") % Lang.t(TrapConfig.NAMES[decoy.kind])
	if decoy_mode:
		return _tap_decoy_trap(grid, cell)
	var existing := plan.trap_at(cell)
	if existing != null:
		plan.remove_trap(cell)
		return Lang.t("Usunięto: %s") % Lang.t(TrapConfig.NAMES[existing.kind])
	var problem := TrapConfig.requirement_problem(trap_kind, grid, research, age)
	if not problem.is_empty():
		return problem
	var limit := TrapConfig.limit_for(grid)
	if plan.traps.size() >= limit:
		if grid.top_level(BuildingTypes.Kind.SIEGE_WORKSHOP) < TrapConfig.WORKSHOP_LIMIT_MAX:
			return Lang.t("Limit pułapek: %d (więcej: Warsztat machin)") % limit
		return Lang.t("Limit pułapek: %d (wyższy Dwór da więcej)") % limit
	problem = plan.trap_place_problem(grid, trap_kind, cell)
	if not problem.is_empty():
		return problem
	var cost: Array[int] = []
	cost.assign(TrapConfig.COST[trap_kind])
	var needed: Dictionary = TrapConfig.GOODS_COST[trap_kind]
	if economy != null and not economy.can_afford(cost):
		return Lang.t("Brak surowców: %s") % TrapConfig.cost_text(trap_kind)
	if goods != null:
		for good: int in needed:
			if goods.amounts[good] < int(needed[good]):
				return Lang.t("Brak towarów: %s") % TrapConfig.cost_text(trap_kind)
	if economy != null:
		economy.spend(cost)
	if goods != null:
		goods.take(needed)
	plan.add_trap(trap_kind, cell)
	return Lang.t("Postawiono: %s (%d/%d)") % [Lang.t(TrapConfig.NAMES[trap_kind]), plan.traps.size(), limit]


func _tap_decoy_trap(grid: BuildGrid, cell: Vector2i) -> String:
	var problem := TrapConfig.requirement_problem(trap_kind, grid, research, age)
	if not problem.is_empty():
		return problem
	var limit := DefensePlan.decoy_limit(grid)
	if plan.decoy_traps.size() >= limit:
		return Lang.t("Limit fałszywych pułapek: %d") % limit
	problem = plan.trap_place_problem(grid, trap_kind, cell)
	if not problem.is_empty():
		return problem
	plan.add_decoy_trap(trap_kind, cell)
	return Lang.t("Fałszywa pułapka: %s (%d/%d)") % [Lang.t(TrapConfig.NAMES[trap_kind]), plan.decoy_traps.size(), limit]


## Opis wybranej pułapki na pasku nad kafelkami: [nazwa; zajęte miejsca albo „zablokowana”]. Koszt rysuje
## _draw_traps_bar jako rząd „masz/trzeba”.
func trap_describe() -> Array[String]:
	var left: String = Lang.t(TrapConfig.NAMES[trap_kind])
	var problem := TrapConfig.requirement_problem(trap_kind, castle, research, age) if castle != null else ""
	var right := "%d/%d" % [plan.traps.size(), TrapConfig.limit_for(castle) if castle != null else TrapConfig.limit(1)]
	if decoy_mode and castle != null:
		right = "%d/%d" % [plan.decoy_traps.size(), DefensePlan.decoy_limit(castle)]
	return [left, Lang.t("zablokowana") if not problem.is_empty() else right]


## Zadania do wyboru dla oddziału klasy `unit_class` w epoce `current_age`, w kolejności przycisku
## Zadanie. Reguły są w DefensePlan.task_options, z której korzysta też bitwa (#378); Rezerwa i Odwrót do
## donżonu (#106) tylko z badaniami `res`.
static func task_options(unit_class: int, current_age: int, has_well: bool = false, res: Research = null) -> Array[int]:
	return DefensePlan.task_options(unit_class, current_age, has_well, res)


## Zadania na liście wyboru (#731) dla oddziału klasy `unit_class`: wszystkie, które klasa może dostać
## (DefensePlan.class_tasks), także te, których epoka, badanie albo Studnia jeszcze nie dają. `unit` dokłada Kontrminy
## Górnikowi i Saperowi (#1263).
static func pick_list(unit_class: int, unit: int = -1) -> Array[int]:
	return DefensePlan.class_tasks(unit_class, unit)


## Napis wstęgi listy zadań: „Zadania: 1. Topornik”.
static func picker_title(index: int, unit: int) -> String:
	return "%s: %d. %s" % [Lang.t(PICK_TITLE), index + 1, UnitLook.own_short(unit)] if unit >= 0 else Lang.t(PICK_TITLE)


## Co dotknąć na mapie po wyborze zadania `task` bez miejsca (#731) dla klasy `unit_class`; pusty napis:
## zadanie bez miejsca.
static func place_hint(task: int, unit_class: int) -> String:
	match task:
		DefensePlan.Task.HOLD:
			return Lang.t("Obrona odcinka: dotknij kratki lub muru")
		DefensePlan.Task.WALL:
			return Lang.t(WALL_HINT_RANGED) if unit_class == RecruitmentConfig.UnitClass.RANGED else Lang.t(WALL_HINT)
		DefensePlan.Task.PATROL:
			return Lang.t("Patrol: dotknij trawy, do 3 punktów")
		DefensePlan.Task.SORTIE:
			return Lang.t("Wypad: dotknij bramy")
		DefensePlan.Task.FIELD:
			return Lang.t("Przed murami: dotknij trawy")
		DefensePlan.Task.HUNT:
			return Lang.t("Na machiny: dotknij trawy")
		DefensePlan.Task.FIREFIGHT:
			return Lang.t("Gaszenie: dotknij Studni")
		DefensePlan.Task.RETREAT:
			return Lang.t("Odwrót: dotknij posterunku")
		DefensePlan.Task.COUNTERMINE:
			return Lang.t("Kontrminy: dotknij kratki lub muru")
	return ""


## Zadanie wybranego oddziału na liście: ustawione albo domyślne jego klasy (DefensePlan.default_order).
func current_task() -> int:
	var o := plan.order_for(selected_id()) if plan != null else null
	if o != null:
		return o.task
	var d := DefensePlan.default_order(castle, unit_class_of(selected), age) if castle != null else null
	return d.task if d != null else DefensePlan.Task.KEEP


## Czego brakuje wybranemu oddziałowi do zadania `task` (#731): epoka, badanie, Studnia
## (DefensePlan.task_missing) albo miejsce w Dworze dla Garnizonu (#81). Pusty napis: dostępne.
func task_missing(task: int) -> String:
	var well := castle != null and castle.has_built(BuildingTypes.Kind.WELL)
	var why := DefensePlan.task_missing(task, age, well, research)
	if not why.is_empty():
		return why
	if task == DefensePlan.Task.GARRISON and (recruitment == null
			or not plan.garrison_fits(selected_id(), recruitment, castle)):
		return (Lang.t("Garnizon pełny") + " " + garrison_text()).strip_edges()
	return ""


## Druga linia wiersza zablokowanego zadania: „Wymaga: …”, a przy pełnym Dworze sam stan garnizonu.
static func lock_line(task: int, why: String) -> String:
	return why if task == DefensePlan.Task.GARRISON and why.begins_with(Lang.t("Garnizon pełny")) else Lang.t("Wymaga:") + " " + why


## Wiersze otwartej listy wybranego oddziału (bieżąca strona, z AttackPanel.MORE przy kilku stronach).
func picks() -> Array[int]:
	return AttackPanel.page_rows(_all_picks(), pick_page)


func _all_picks() -> Array[int]:
	return pick_list(unit_class_of(selected), unit_of(selected)) if not squads.is_empty() else [] as Array[int]


## Następna strona listy zadań (wiersz „Więcej”), po ostatniej znów pierwsza.
func next_page() -> void:
	var pages := AttackPanel.page_count(_all_picks().size())
	pick_page = (pick_page + 1) % pages
	hint.emit(Lang.t("Zadania: strona %d z %d") % [pick_page + 1, pages])
	queue_redraw()


## Wybór zadania `task` z listy (też z testów): dostępne staje się zadaniem wybranego oddziału i zamyka listę,
## a pasek mówi, co dotknąć na mapie (place_hint); niedostępne zostawia listę otwartą i mówi, czego brakuje.
## Wypad i Gaszenie biorą miejsce dopiero z dotknięcia bramy albo Studni (jedyną bramę Wypad
## bierze od razu, #1205); miejsce, którego nowe zadanie nie
## dopuszcza (np. kratka muru po zmianie Obrony murów na Patrol, #399), znika.
func choose(task: int) -> void:
	if selected_id() == 0 or not _all_picks().has(task):
		return
	var why := task_missing(task)
	if not why.is_empty():
		hint.emit(why if why.begins_with(Lang.t("Garnizon pełny")) else "%s: %s" % [Lang.t(DefensePlan.TASK_NAMES[task]), why])
		return
	picking = false
	var o := plan.set_task(selected_id(), task)
	if o.task == DefensePlan.Task.GARRISON:
		changed.emit(Lang.t("Oddział %d: Garnizon Dworu %s") % [selected + 1, garrison_text()])
		return
	if o.task == DefensePlan.Task.SORTIE or o.task == DefensePlan.Task.FIREFIGHT:
		o.post = DefensePlan.NO_POST  # brama albo Studnia do wskazania
		var gates := DefensePlan.sortie_gates(castle) if o.task == DefensePlan.Task.SORTIE and castle != null else [] as Array[int]
		if gates.size() == 1:
			changed.emit(_sortie_through(castle, gates[0]))
			return
	elif castle != null and o.post != DefensePlan.NO_POST \
			and not DefensePlan.order_allowed(castle, o, unit_class_of(selected), age, research, unit_of(selected)):
		o.post = DefensePlan.NO_POST
	var place := place_hint(o.task, unit_class_of(selected))
	if o.post == DefensePlan.NO_POST and not place.is_empty():
		changed.emit(place)
		return
	changed.emit(Lang.t("Oddział %d: %s") % [selected + 1, task_text(o, castle)])


## Zajęte miejsca garnizonu Dworu i pojemność (#81), np. „8/12”.
func garrison_text() -> String:
	if recruitment == null or castle == null:
		return ""
	return "%d/%d" % [plan.garrison_units(recruitment), RecruitmentConfig.garrison_capacity(castle)]


static func tower_text(priority: int) -> String:
	return Lang.t("Wieże: najpierw %s") % Lang.t(DefensePlan.TOWER_PRIORITY_NAMES[priority])


## Wybiera oddział `i` i przewija pasek tak, żeby było go widać.
func select(i: int) -> void:
	selected = clampi(i, 0, maxi(0, squads.size() - 1))
	var fit := tiles_fit(content_left, content_right)
	var guard := 0
	first = 0
	while not visible_squads(squads.size(), fit, first).has(selected) and guard < squads.size():
		first = next_first(squads.size(), fit, first)
		guard += 1


func _input(event: InputEvent) -> void:
	if not visible or plan == null:
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if bubble and _bubble_input(touch):
		return
	if _picker_input(touch):
		return
	var count := TrapConfig.count() if trap_mode else squads.size()
	var t := target_at(touch.position, get_viewport_rect().size, content_left, content_right, count, first if not trap_mode else 0,
			trap_mode, has_decoy_button())
	if touch.pressed:
		_pressed = t
		if t != Target.NONE:
			get_viewport().set_input_as_handled()
		return
	var was := _pressed
	_pressed = Target.NONE
	if was == Target.NONE:
		return
	get_viewport().set_input_as_handled()
	if t == was and was != Target.PANEL:
		SoundFx.click()
		activate(was)


## Dotknięcie przy otwartym dymku premii (#597), jak w AttackPanel: Zmień przełącza komendanta, reszta dymka nic
## nie robi, a dotknięcie poza nim tylko go zamyka. Zwraca true, gdy dotknięcie obsłużone.
func _bubble_input(touch: InputEventScreenTouch) -> bool:
	var box := bubble_rect(content_left, plan, generals)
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


## Dotknięcie przy otwartej liście zadań (#731), jak w AttackPanel: wiersz wybiera zadanie, reszta panelu nic
## nie robi, a dotknięcie poza listą ją zamyka; przycisk albo oddział pod palcem działa od razu, mapa i sam
## przycisk Zadanie tylko zamykają listę. Zwraca true, gdy dotknięcie obsłużone.
func _picker_input(touch: InputEventScreenTouch) -> bool:
	var rows := picks()
	if picking and AttackPanel.picker_box(content_left, content_right, rows.size()).has_point(touch.position):
		get_viewport().set_input_as_handled()
		var row := AttackPanel.pick_at(touch.position, content_left, content_right, rows.size())
		var hit := Target.PICK + row if row >= 0 else Target.NONE
		if touch.pressed:
			_pressed = hit
			return true
		var was_row := _pressed
		_pressed = Target.NONE
		if hit != Target.NONE and hit == was_row:
			SoundFx.click()
			if rows[row] == AttackPanel.MORE:
				next_page()
			else:
				choose(rows[row])
		return true
	if _swallow_release and not touch.pressed:
		_swallow_release = false
		get_viewport().set_input_as_handled()
		return true
	if picking and touch.pressed:
		picking = false
		var under := target_at(touch.position, get_viewport_rect().size, content_left, content_right, squads.size(), first, false,
				has_decoy_button())
		if under == Target.NONE or under == Target.TASK:
			get_viewport().set_input_as_handled()
			_pressed = Target.NONE
			_swallow_release = true
			hint.emit(Lang.t(HINT))
			return true
	return false


## Działanie przycisku (też z testów).
func activate(t: int) -> void:
	if t != Target.TASK and t != Target.PANEL:
		picking = false
	if t < Target.SQUAD and t != Target.TRACE:
		trace_mode = false  # inny przycisk niż oddział odwołuje czekający ślad (#448)
	if trap_mode and t >= Target.SQUAD:
		trap_kind = clampi(t - Target.SQUAD, 0, TrapConfig.count() - 1)
		var problem := TrapConfig.requirement_problem(trap_kind, castle, research, age) if castle != null else ""
		changed.emit(problem if not problem.is_empty() else "%s: %s" % [Lang.t(TrapConfig.NAMES[trap_kind]), TrapConfig.cost_text(trap_kind)])
		return
	if t == Target.TRAPS:
		trap_mode = true
		changed.emit(Lang.t(TRAP_HINT))
		return
	if t == Target.CREW:
		trap_mode = false
		decoy_mode = false
		changed.emit(Lang.t(HINT))
		return
	if t >= Target.SQUAD:
		select(t - Target.SQUAD)
		changed.emit(Lang.t("Oddział %d: %s") % [selected + 1, Lang.t(HINT)])
		return
	match t:
		Target.MORE:
			first = next_first(squads.size(), tiles_fit(content_left, content_right), first)
			changed.emit(Lang.t(HINT))
		Target.BACK:
			back_requested.emit()
		Target.REPLAYS:
			replays_requested.emit()
		Target.COMMANDER:
			bubble = not bubble
		Target.CHANGE:
			changed.emit(next_commander(plan, generals))
		Target.REACH:
			show_tower_reach = not show_tower_reach
			changed.emit(Lang.t("Zasięg wież: %s") % (Lang.t("widać") if show_tower_reach else Lang.t("ukryty")))
		Target.TRACE:
			if plan.trace_squad == selected_id() and not trace_mode:
				plan.clear_trace()
				changed.emit(Lang.t("Oddział %d: bez fałszywego śladu") % (selected + 1))
			else:
				trace_mode = not trace_mode
				hint.emit(Lang.t(TRACE_HINT) if trace_mode else Lang.t(HINT))
		Target.DECOYS:
			decoy_mode = not decoy_mode
			hint.emit(Lang.t(DECOY_HINT) if decoy_mode else Lang.t(TRAP_HINT))
		Target.TOWERS:
			plan.tower_priority = (plan.tower_priority + 1) % DefensePlan.TOWER_PRIORITY_NAMES.size()
			changed.emit(tower_text(plan.tower_priority))
		Target.TASK:
			if selected_id() != 0:
				picking = not picking
				pick_page = 0
				hint.emit(Lang.t("Oddział %d: wybierz zadanie") % (selected + 1) if picking else Lang.t(HINT))
		Target.CLEAR:
			if selected_id() != 0:
				plan.clear_post(selected_id())
				changed.emit(Lang.t("Oddział %d: %s") % [selected + 1, default_text(castle, unit_class_of(selected), age)])


func _draw() -> void:
	if plan == null:
		return
	_draw_screen()
	if bubble and not trap_mode and not picking:
		var box := bubble_rect(content_left, plan, generals)
		GeneralCard.draw_bubble(self, box, GeneralCard.lines(generals, commander_of(plan), Lang.t(NO_COMMANDER)),
				GeneralCard.can_change(generals), _pressed == Target.CHANGE)


## Karta komendanta (#597): medalion komendanta z imieniem, a obok na pasku siła obrony z ikoną tarczy.
func _draw_card() -> void:
	GeneralCard.draw_portrait(self, AttackPanel.portrait_rect(content_left), generals, commander_of(plan))
	var at := strength_pos(content_left)
	var w := AttackPanel.card_text_w(content_left) - AttackPanel.CARD_ICON_W
	var text := ResearchPanel.fit_text(strength_text(recruitment, plan, castle), w)
	AttackPanel.draw_lines_backdrop(self, AttackPanel.lines_rect(content_left, 1,
			PixelFont.text_width(text) + AttackPanel.CARD_ICON_W))
	PixelIcons.draw_menu(self, Vector2(at.x - 1, at.y + PixelFont.icon_top(PixelIcons.MENU_SIZE)), AttackPanel.DEFENCE_ICON)
	PixelFont.draw_text(self, at + Vector2(AttackPanel.CARD_ICON_W, 0), text, Palette.INK)


## Przyciski, karta komendanta, dolny panel i lista zadań (bez dymka premii).
func _draw_screen() -> void:
	var view := get_viewport_rect().size
	var col := column(trap_mode)
	var labels := column_labels(trap_mode)
	for i in col.size():
		Hud.paint_button(self, Hud.column_rect(content_right, i), labels[i], _pressed == col[i], false)
	if not trap_mode and not picking:
		_draw_card()
		# włączony zasięg wież: przycisk wciśnięty
		Hud.paint_button(self, reach_rect(content_left), Lang.t(REACH_LABEL), _pressed == Target.REACH or show_tower_reach, false)
		if has_decoy_button():
			# wciśnięty: czeka na kratkę albo wybrany oddział ma już ślad (#448)
			Hud.paint_button(self, trace_rect(content_left), Lang.t(TRACE_LABEL), _pressed == Target.TRACE or trace_mode
					or (plan.trace_squad != 0 and plan.trace_squad == selected_id()), false)
	if trap_mode and has_decoy_button():
		Hud.paint_button(self, decoys_rect(content_left), Lang.t(DECOY_LABEL), _pressed == Target.DECOYS or decoy_mode, false)
	if not trap_mode and squads.is_empty():
		return
	PixelUi.panel(self, panel_rect(view, content_left, content_right), PixelUi.theme_age)
	if trap_mode:
		_draw_traps_bar(view)
		return
	var info := AttackPanel.info_rect(view, content_left, content_right)
	var text := describe(selected)
	PixelFont.draw_text(self, info.position + Vector2(2, 1), text[0], Palette.INK)
	PixelFont.draw_right(self, info.end.x - 2, info.position.y + 1, text[1], Palette.THATCH[2])
	var fit := tiles_fit(content_left, content_right)
	var shown := visible_squads(squads.size(), fit, first)
	for slot in shown.size():
		_draw_tile(tile_rect(view, content_left, slot), shown[slot])
	if squads.size() > fit:
		Hud.paint_button(self, tile_rect(view, content_left, shown.size()), Lang.t(MORE_LABEL), _pressed == Target.MORE, false)
	if picking:
		_draw_picker()


## Lista zadań wybranego oddziału (#731) w panelu ze wstęgą, wierszami jak lista manewrów ataku
## (AttackPanel.draw_pick_row): ptaszek przy obecnym zadaniu (przy domyślnym z dopiskiem), zablokowane z kłódką.
func _draw_picker() -> void:
	var rows := picks()
	var box := AttackPanel.picker_box(content_left, content_right, rows.size())
	PixelUi.panel(self, box, PixelUi.theme_age)
	PixelUi.ribbon(self, box, picker_title(selected, int((squads[selected] as Array)[0])), PixelUi.theme_age)
	var pages := AttackPanel.page_count(_all_picks().size())
	var current := current_task()
	var defaulted := plan.order_for(selected_id()) == null
	for row in rows.size():
		var task := rows[row]
		var r := AttackPanel.pick_rect(content_right, content_left, row)
		var pressed := _pressed == Target.PICK + row
		if task == AttackPanel.MORE:
			AttackPanel.draw_more_row(self, r, pick_page, pages, pressed)
			continue
		var why := task_missing(task)
		var chosen := task == current
		var title: String = Lang.t(DefensePlan.TASK_NAMES[task]) + (" " + Lang.t(DEFAULT_MARK) if chosen and defaulted else "")
		AttackPanel.draw_pick_row(self, r, title, Lang.t(DefensePlan.TASK_DESC[task]) if why.is_empty() else lock_line(task, why),
				chosen, not why.is_empty(), pressed)


## Koszt pułapki `kind` jako pozycje rzędu „masz/trzeba” (RecruitPanel.draw_requirements, #673).
static func trap_items(kind: int, e: Economy, g: Goods) -> Array:
	var cost: Array[int] = []
	cost.assign(TrapConfig.COST[kind])
	var out := RecruitPanel.resource_items(cost, e.amounts if e != null else [] as Array[int])
	var goods_cost: Dictionary = TrapConfig.GOODS_COST[kind]
	for good: int in goods_cost:
		out.append([false, good, g.amounts[good] if g != null and good < g.amounts.size() else 0, int(goods_cost[good])])
	return out


func trap_locked(kind: int) -> bool:
	return castle != null and not TrapConfig.requirement_problem(kind, castle, research, age).is_empty()


## Pasek pułapek: nazwa wybranej, jej koszt „masz/trzeba” z ikonami, stan po prawej i kafelek każdego
## rodzaju w ramce epoki; zablokowany ma kłódkę zamiast znaku pułapki.
func _draw_traps_bar(view: Vector2) -> void:
	var info := AttackPanel.info_rect(view, content_left, content_right)
	var text := trap_describe()
	var at := info.position + Vector2(2, 1)
	var right := info.end.x - 2
	PixelFont.draw_text(self, at, text[0], Palette.INK)
	PixelFont.draw_right(self, right, at.y, text[1], Palette.THATCH[2])
	var cost_at := Vector2(at.x + PixelFont.text_width(text[0]) + TRAP_GAP, at.y)
	if decoy_mode:
		PixelFont.draw_text(self, cost_at, Lang.t("fałszywa, za darmo"), Palette.THATCH[2])
	else:
		RecruitPanel.draw_requirements(self, cost_at, right - PixelFont.text_width(text[1]) - TRAP_GAP,
				trap_items(trap_kind, economy, goods))
	for k in TrapConfig.count():
		var r := tile_rect(view, content_left, k)
		var active := _pressed == Target.SQUAD + k or trap_kind == k
		var locked := trap_locked(k)
		PixelUi.frame(self, r, PixelUi.theme_age, active, locked and not active)
		var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
		var mark_x := r.position.x + TILE_IN
		if locked:
			PixelIcons.draw_lock(self, Vector2(mark_x, r.position.y + floorf((r.size.y - PixelIcons.RES_SIZE) / 2.0)))
		else:
			PixelFont.draw_text(self, Vector2(mark_x, text_y), TrapConfig.GLYPHS[k], Palette.THATCH[2])
		var name_left := mark_x + PixelIcons.RES_SIZE + 1
		var name: String = Lang.short(TrapConfig.SHORT_NAMES[k])
		var name_x := maxf(name_left, name_left + floorf((r.end.x - TILE_IN - name_left - PixelFont.text_width(name)) / 2.0))
		PixelFont.draw_text(self, Vector2(name_x, text_y), name, Palette.WOOD[2] if locked and not active else Palette.INK)


## Kafelek oddziału w ramce epoki (AttackPanel.draw_squad_tile) ze znacznikiem zadania z miejscem.
func _draw_tile(r: Rect2, i: int) -> void:
	var sq: Array = squads[i]
	AttackPanel.draw_squad_tile(self, r, int(sq[0]), "%d×%d" % [i + 1, int(sq[1])],
			_pressed == Target.SQUAD + i or selected == i, plan.post_for(ids[i]) != DefensePlan.NO_POST)
