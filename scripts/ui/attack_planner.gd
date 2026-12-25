class_name AttackPlanner
extends Node2D
## Planowanie ataku (#17, notatka Interfejs): mapa zamku-celu (BotCastle) ze strefą rozstawienia
## przy krawędzi mapy i strzałkami planu. Na dole pasek oddziałów, w kolumnie przyciski
## (AttackPanel). Gracz wybiera oddział, przyciskami ustawia manewr, start i odwrót, a dotykiem mapy
## cel (budynek) i trasę (do 3 punktów na trawie); koniec strzałki (domyślnie donżon) przeciąga
## na inny budynek. Plan zapisuje się w grze (SaveGame, wersja 6).
## Mgła wojny (#28, #355, #828): przy planowaniu cały obszar zamku zakrywają chmury (FogClouds); odsłonięty przez zwiad fragment
## zamku (ScoutIntel) pokazuje budynki, oddziały załogi, patrole i pułapki. W bitwie mgła znika.
## Ten węzeł rysuje mapę w pikselach świata; logika edycji planu to funkcje statyczne.

## Strefa rozstawienia: tyle kratek wokół wejścia na mapę.
const ZONE_RADIUS := 2
## Start: kolejne wartości przycisku Start po „od razu” (sekundy), potem czekanie na inne oddziały.
const START_SECONDS: Array[int] = [10, 20, 30]
## Odwrót: kolejne wartości przycisku Odwrót (procent strat; 0 = nigdy).
const RETREAT_STEPS: Array[int] = [0, 30, 50, 70]
const HINT := "Dotknij budynku: cel, trawy, mgły: trasa"
## Przeciąganie końca strzałki: na budynek albo w ciemno pod mgłę (#1323).
const END_DRAG := "Przenieś koniec: na budynek albo mgłę"
## Cel na kratce pod mgłą (#28, #1323): ten sam napis dla ukrytego budynku i pustego miejsca.
const FOG_TARGET := "Cel: miejsce pod mgłą"
## Bombardowanie (#1089): donżon nie może być celem.
const BOMBARDMENT_HINT := "Bombardowanie: wskaż budynek, nie Donżon"
const WAGON_HINT := "Wóz: dotknij trawy, ostatni punkt to postój"
## Ostrzał (#314): obszar postoju łuczników na mapie, kratki wokół punktu postoju (3×3).
const HOLD_RADIUS := 1
## Ręczny postój Ostrzału (#730): nazwa rozkazu na pasku i komunikaty.
const MANUAL_HOLD_NAME := "Ostrzał: postój ręczny"
const HOLD_SET := "Postój: ręczny"
const HOLD_BAD := "Postój tylko na lądzie, poza budynkiem"
const HOLD_OUT_OF_RANGE := "Postój: ręczny. Cel poza zasięgiem"
const HOLD_DRAG := "Przenieś postój: upuść na trawę"
## Połowa celu dotyku końca strzałki (min. 12×12 px logicznych).
const END_HIT := 6
## Napis znacznika startu ataku na mapie (#601).
const START_BADGE := "Obóz"
const START2_BADGE := "Obóz 2"
## Mgła (#28, #355, #828): chmury nad całym obszarem zamku, bez zarysów budynków.
## Margines mgły wokół zabudowy, w kratkach (#355).
const FOG_MARGIN := 1
## Przezroczystość strzałek innych fal niż wybrana (ADR 0176).
const OTHER_WAVE_DIM := 0.3

var bot: BotCastle
var plan: AttackPlan
## Oddziały w ataku [rodzaj, liczba] ze wszystkich fal, w kolejności planu (oddział 1 = pierwszy).
var squads: Array = []
## Wielkości fal ataku (AttackPlan.wave_list, ADR 0176); puste: cała armia w jednej fali.
var waves: Array[int] = []
var age := 0
## Badania gracza: manewry bez zbadanej technologii (#12) są pomijane przy przełączaniu.
var research: Research
## Wybrany oddział (od 1).
var selected := 1
var textures: BuildingTextures
## Strzałki planu; w trakcie bitwy schowane, żeby nie zasłaniały walki.
var show_plan := true
var _terrain_tex: ImageTexture
## Epoka, w której narysowano _terrain_tex (drogi i most celu, #667).
var _terrain_age := -1
## Stan zniszczeń budynków celu w trwającej bitwie (BattleView.states_of); poza bitwą pusty.
var states: Dictionary = {}
## Podgląd przeciąganego końca strzałki (kratka); NO_TARGET = bez przeciągania.
var drag_end_cell := AttackPlan.NO_TARGET
## Podgląd przeciąganego postoju Ostrzału wybranego oddziału (#730); NO_TARGET, gdy nic nie jest przeciągane.
var drag_hold_cell := AttackPlan.NO_TARGET
## Co odsłonił zwiad (#28); pusty obszar = cały zamek we mgle.
var intel := ScoutIntel.new()
## Liga proporca Kwatery weteranów na Donżonie celu (#817, #832: z pokazu obrońcy); -1 bez proporca (bot).
var banner := -1
## Liga proporca na Dworze celu (#60, ADR 0157, z pokazu obrońcy); -1 bez proporca.
var pennant := -1
var _pennant := LeaguePennant.new()
## Flaga na Dworze celu (#1069, ADR 0241, z pokazu obrońcy); -1 bez flagi.
var castle_flag := CastleFlags.NONE
var _castle_flag := CastleFlagView.new()
## Teren, mgła i budynki celu pod planem: przeciąganie strzałek ich nie przerysowuje.
var _castle := CastleLayer.new()
## Chmury mgły (#828) liczone raz przy otwarciu planu i ich położenie na mapie w pikselach; null = bez mgły.
var _fog_tex: ImageTexture
var _fog_at := Vector2i.ZERO
## Lampki świąteczne na zamku celu (#729, ADR 0143: motyw jest globalny), nad budynkami, bez pory dnia.
var _lights := FairyLights.new()
## Klucz ostatnio policzonych lampek (cel, stan zniszczeń, mgła): _draw liczy je od nowa tylko po zmianie.
var _lights_key := 0


func _ready() -> void:
	add_child(_castle)
	add_child(_pennant)
	add_child(_castle_flag)
	add_child(_lights)


## Otwiera plan dla zamku `target` i oddziałów `army` w falach `army_waves` (AttackPlan.wave_list), na 1. fali. Rozkazy
## dopasowuje fit_plan.
func open(target: BotCastle, attack_plan: AttackPlan, army: Array, army_waves: Array[int], current_age: int,
		scout: ScoutIntel = null, banner_league: int = -1, pennant_league: int = -1,
		flag: int = CastleFlags.NONE) -> void:
	intel = scout if scout != null else ScoutIntel.new()
	banner = banner_league
	pennant = pennant_league
	castle_flag = flag
	if bot != target or _terrain_age != terrain_age(target):
		_terrain_age = terrain_age(target)
		_terrain_tex = ImageTexture.create_from_image(TerrainRenderer.render(target.grid.terrain, _terrain_age,
				GameTheme.current.has(GameTheme.Part.TERRAIN)))
	bot = target
	_render_fog()
	states = {}
	plan = attack_plan
	squads = army
	waves = army_waves
	age = current_age
	show_plan = true
	fit_plan(plan, squads.size(), AttackPlan.units_of(squads), waves)
	selected = clampi(selected, 1, maxi(1, wave_span(1).y))
	if AttackPlan.helper_at(AttackPlan.units_of(squads), selected):
		selected -= 1  # pomocnik nie ma kafelka, wybrany jest jego oddział
	visible = true
	queue_redraw()


## Lampki świąteczne celu (#729) liczone od nowa tylko po zmianie celu, zniszczeń albo mgły, a nie przy każdym
## przerysowaniu planu (przeciąganie strzałek).
func _refresh_lights(hidden: Dictionary) -> void:
	var k := [bot.get_instance_id(), bot.grid.levels.hash(), states.hash(), hidden.hash()].hash()
	if k == _lights_key:
		return
	_lights_key = k
	_lights.spots = FairyLights.spots_of(bot.grid, textures, states, hidden)
	_lights.queue_redraw()


## Epoka, w której rysuje się teren celu (drogi i most, #667): epoka obrońcy, czyli jego Dworu,
## tak samo dla bota i gracza, nie epoka atakującego.
static func terrain_age(target: BotCastle) -> int:
	return target.grid.age()


## Dopasowuje plan do `count` oddziałów w falach `wave_sizes` (bez nich jedna fala): rozkazy zostają przy swoich falach
## (AttackPlan.refit), a każdy oddział 1. fali ma rozkaz. Z `units` rozkaz, którego jednostka oddziału nie umie wykonać
## (np. inny skład armii), wraca do domyślnego manewru jednostki (Szturm, a dla Wozu Tabor, #235), a rozkaz rezerwy taki
## sam jak odziedziczony po 1. fali wypada (ADR 0176). Pomocnik (#1343) rozkazu nie ma: idzie przy swoim oddziale.
static func fit_plan(p: AttackPlan, count: int, units: Array[int] = [], wave_sizes: Array[int] = []) -> void:
	var sizes := wave_sizes if not wave_sizes.is_empty() else ([count] as Array[int])
	p.refit(sizes, units)
	for o in p.orders:
		var span := AttackPlan.wave_span(sizes, AttackPlan.wave_at(sizes, o.squad))
		if o.squad <= units.size() and not AttackPlan.unit_can(o.manoeuvre, units[o.squad - 1]):
			o.manoeuvre = AttackPlan.default_manoeuvre(units[o.squad - 1])
		if AttackPlan.uses_escort(o.manoeuvre) and not escort_ok(o, span.y, units, span.x):
			next_escort(o, span.y, units, span.x)  # Osłona (#106), Wieża oblężnicza (#458): wskazany oddział zniknął z armii
			if o.escort == 0:
				o.manoeuvre = AttackPlan.default_manoeuvre(units[o.squad - 1] if o.squad <= units.size() else -1)
		if not AttackPlan.uses_escort(o.manoeuvre):
			o.escort = 0
	for i in range(1, sizes[0] + 1):
		if p.order_for(i) == null and not AttackPlan.helper_at(units, i):
			p.add(i, AttackPlan.default_manoeuvre(units[i - 1] if i <= units.size() else -1))
	if units.size() < count:
		return
	var keep: Array[AttackPlan.Order] = []
	for o in p.orders:
		var wave := AttackPlan.wave_at(sizes, o.squad)
		if wave == 1 or not o.same_as(p.derived_order(o.squad, units, sizes[0], p.enters_second(o.squad, wave))):
			keep.append(o)
	p.orders = keep


## Rozkaz tuż po edit(), do sprawdzenia w settle(), czy coś się zmieniło.
var _created: AttackPlan.Order = null


func _wave_sizes() -> Array[int]:
	return waves if not waves.is_empty() else ([squads.size()] as Array[int])


func wave_count() -> int:
	return _wave_sizes().size()


## Fala wybranego oddziału (od 1): jej kafelki pokazuje panel.
func wave() -> int:
	return maxi(1, AttackPlan.wave_at(_wave_sizes(), selected))


## Pierwszy i ostatni oddział fali `of_wave`.
func wave_span(of_wave: int) -> Vector2i:
	return AttackPlan.wave_span(_wave_sizes(), of_wave)


## Oddziały fali `of_wave`, które mają kafelek i rozkaz: wszystkie poza pomocnikami (#1343).
func tile_squads(of_wave: int) -> Array[int]:
	var span := wave_span(of_wave)
	var units := AttackPlan.units_of(squads)
	var out: Array[int] = []
	for squad in range(span.x, span.y + 1):
		if not AttackPlan.helper_at(units, squad):
			out.append(squad)
	return out


## Czy oddział `squad` wchodzi z obozu 2 (ADR 0171), jak w bitwie (Battle._from_second).
func from_second(squad: int) -> bool:
	return bot != null and bot.spawn2 != AttackSide.NONE and plan.enters_second(squad, AttackPlan.wave_at(_wave_sizes(), squad))


## Kratka obozu, z którego wchodzi oddział `squad`.
func camp_of(squad: int) -> Vector2i:
	return bot.spawn2 if from_second(squad) else bot.spawn


## Rozkaz wybranego oddziału do pokazania (order_of); zmiany idą przez edit().
func order() -> AttackPlan.Order:
	return order_of(selected) if plan != null else null


## Rozkaz oddziału `squad`: własny z planu, a dla oddziału rezerwy bez własnego ten, który da mu bitwa
## (AttackPlan.derived_order), jako kopia spoza planu.
func order_of(squad: int) -> AttackPlan.Order:
	var own := plan.order_for(squad)
	if own != null or not inherits(squad):
		return own
	return plan.derived_order(squad, AttackPlan.units_of(squads), _wave_sizes()[0], from_second(squad))


## Czy oddział `squad` z rezerwy nie ma własnego rozkazu i walczy według 1. fali (ADR 0176).
func inherits(squad: int) -> bool:
	return plan != null and AttackPlan.wave_at(_wave_sizes(), squad) > 1 and plan.order_for(squad) == null \
			and not AttackPlan.helper_at(AttackPlan.units_of(squads), squad)


## Opis oddziału rezerwy bez własnego rozkazu: po kim bierze rozkaz albo co zrobi bez wzoru w 1. fali.
func inherited_text(squad: int) -> String:
	var from := plan.source_for(squad, AttackPlan.units_of(squads), _wave_sizes()[0])
	if from > 0:
		return Lang.t("Jak oddział %d z fali 1") % AttackPlan.local_number(_wave_sizes(), from, AttackPlan.units_of(squads))
	return Lang.t("Bez trasy: stoi w obozie") if unit_of(squad) == UnitTypes.Unit.WAGON else Lang.t("Bez rozkazu: szturm Donżonu")


## Rozkaz wybranego oddziału do zmiany. Oddział rezerwy bez własnego dostaje kopię odziedziczonego; Osłona i Wieża
## oblężnicza szukają partnera w jego fali, a bez niego zostaje manewr domyślny. Po zmianie woła się settle().
func edit() -> AttackPlan.Order:
	if plan == null or not inherits(selected):
		return order()
	_created = _own_copy()
	var o := _own_copy()
	plan.orders.append(o)
	return o


## Odziedziczony rozkaz wybranego oddziału jako własny (edit).
func _own_copy() -> AttackPlan.Order:
	var o := order()
	var span := wave_span(wave())
	var units := AttackPlan.units_of(squads)
	if AttackPlan.uses_escort(o.manoeuvre):
		next_escort(o, span.y, units, span.x)
		if o.escort == 0:
			o.manoeuvre = AttackPlan.default_manoeuvre(unit_of(selected))
	return o


## Zdejmuje własny rozkaz oddziału rezerwy, który niczym nie różni się od odziedziczonego albo powstał w edit() i nic się
## w nim nie zmieniło (np. dotknięcie wody). `chosen`: gracz wybrał go wprost, więc drugi warunek się nie liczy.
func settle(chosen: bool = false) -> void:
	var made := _created
	_created = null
	var own := plan.order_for(selected) if plan != null else null
	if own == null or wave() == 1:
		return
	if (not chosen and made != null and own.same_as(made)) \
			or own.same_as(plan.derived_order(selected, AttackPlan.units_of(squads), _wave_sizes()[0], from_second(selected))):
		plan.orders.erase(own)


## Wyczyść: w 1. fali czyści cel i trasę (clear), a oddział rezerwy wraca do rozkazu po 1. fali.
func clear_selected() -> void:
	if wave() > 1:
		plan.orders.erase(plan.order_for(selected))
	else:
		clear(plan.order_for(selected))


# --- Edycja planu (statyczne, testowane bez ekranu) ------------------------------------------------

## Następny manewr dostępny w epoce `age`, (z `research`) odblokowany badaniami i (z `unit` ≥ 0)
## wykonalny dla jednostek oddziału, po ostatnim znów pierwszy (#12).
static func next_manoeuvre(m: int, current_age: int, research: Research = null, unit: int = -1) -> int:
	var n := AttackPlan.MANOEUVRE_NAMES.size()
	for step in range(1, n + 1):
		var cand := (m + step) % n
		if AttackPlan.missing(cand, unit, current_age, research).is_empty():
			return cand
	return m


## Czy oddział `escort` rozkazu `o` (osłaniany w Osłonie #106, z Wieżą w Wieży oblężniczej #458) jest w fali
## z oddziałami `first`..`last` i nie jest nim samym, a z `units` (rodzaje jednostek oddziałów) pasuje do manewru
## (AttackPlan.escort_fits).
static func escort_ok(o: AttackPlan.Order, last: int, units: Array[int] = [], first: int = 1) -> bool:
	return o.escort >= first and o.escort <= last and o.escort != o.squad \
			and (o.escort > units.size() or AttackPlan.escort_fits(o.manoeuvre, units[o.escort - 1]))


## Następny oddział `escort` rozkazu `o`: kolejny numer po obecnym (bez siebie, z `units` tylko pasujący do manewru,
## np. z Wieżą), po ostatnim pierwszy; 0, gdy w fali `first`..`last` nie ma takiego oddziału.
static func next_escort(o: AttackPlan.Order, last: int, units: Array[int] = [], first: int = 1) -> void:
	var count := last - first + 1
	var from := o.escort - first if o.escort >= first and o.escort <= last else -1
	for step in range(1, count + 1):
		var cand := first + (from + step) % count
		if cand != o.squad and (cand > units.size() or AttackPlan.escort_fits(o.manoeuvre, units[cand - 1])):
			o.escort = cand
			return
	o.escort = 0


## Jednostka oddziału `squad` (od 1) albo -1.
func unit_of(squad: int) -> int:
	return int((squads[squad - 1] as Array)[0]) if squad >= 1 and squad <= squads.size() else -1


## Następny start: od razu → po 10, 20, 30 s → po zadaniu oddziału `first`..`last` swojej fali (bez siebie i pomocników
## z `units`) → od razu.
static func next_start(o: AttackPlan.Order, last: int, first: int = 1, units: Array[int] = []) -> void:
	var options: Array[Vector2i] = [Vector2i(AttackPlan.Start.NOW, 0)]
	for s in START_SECONDS:
		# Wóz i tak czeka WAGON_DELAY_S sekund: krótsze czasy nic by nie zmieniły (#235)
		if o.manoeuvre != AttackPlan.Manoeuvre.CONVOY or s > AttackPlan.WAGON_DELAY_S:
			options.append(Vector2i(AttackPlan.Start.AFTER_SECONDS, s))
	for i in range(first, last + 1):
		if i != o.squad and not AttackPlan.helper_at(units, i):
			options.append(Vector2i(AttackPlan.Start.AFTER_SQUAD, i))
	var cur := options.find(Vector2i(o.start, o.start_value if o.start != AttackPlan.Start.NOW else 0))
	var nxt := options[(cur + 1) % options.size()]
	o.start = nxt.x
	o.start_value = nxt.y


static func next_retreat(percent: int) -> int:
	var i := RETREAT_STEPS.find(percent)
	return RETREAT_STEPS[(i + 1) % RETREAT_STEPS.size()]


## Budynek na kratce `cell`, który może być celem rozkazu, albo 0. Trofeum sezonu (#822) w bitwie jest jak pusta
## kratka, więc dotknięcie go działa jak dotknięcie trawy.
static func target_id(grid: BuildGrid, cell: Vector2i) -> int:
	var id := grid.building_at(cell)
	return 0 if id != 0 and BuildingTypes.is_decoration(grid.kinds[id]) else id


## Budynek na kratce `cell`, o którym gracz wie (#1323): target_id tylko odsłonięty przez zwiad `scout`, a ukryty daje 0
## jak trawa, żeby edycja planu go nie zdradzała. Bez `scout` (zamek bez mgły) to samo co target_id.
static func seen_id(grid: BuildGrid, cell: Vector2i, scout: ScoutIntel) -> int:
	var id := target_id(grid, cell)
	return 0 if id != 0 and scout != null and not scout.shows(grid.buildings[id]) else id


## Czy kratkę `cell` zakrywa mgła (#1323): w obszarze zamku, poza zwiadem i bez odsłoniętego budynku.
static func in_fog(grid: BuildGrid, cell: Vector2i, scout: ScoutIntel) -> bool:
	return scout != null and not scout.covers(cell) and seen_id(grid, cell, scout) == 0 and fog_area(grid).has_point(cell)


## Czy budynek na kratce `cell` może być celem manewru `m`: Bombardowanie (#1089, ADR 0184) nie bierze donżonu. Miejsca donżonu
## zwiad nie chowa (to domyślny koniec strzałki), więc odmowa niczego nie zdradza.
static func target_fits(m: int, grid: BuildGrid, cell: Vector2i) -> bool:
	return m != AttackPlan.Manoeuvre.BOMBARDMENT or cell == AttackPlan.NO_TARGET or target_id(grid, cell) != grid.keep_id()


## Dotknięcie kratki `cell` mapy celu: budynek staje się celem rozkazu, trawa i kratka pod mgłą (#1323) dodaje punkt trasy
## (czwarty punkt zaczyna trasę od nowa). Tabor (#235) nie ma celu-budynku: ostatni punkt trasy
## to postój Wozu. Zwraca komunikat dla paska.
static func tap(o: AttackPlan.Order, grid: BuildGrid, cell: Vector2i, scout: ScoutIntel = null) -> String:
	if not grid.terrain.in_bounds(cell):
		return Lang.t(HINT)
	var id := seen_id(grid, cell, scout)
	if id != 0 and o.manoeuvre == AttackPlan.Manoeuvre.CONVOY:
		return Lang.t(WAGON_HINT)
	if id != 0 and not target_fits(o.manoeuvre, grid, cell):
		return Lang.t(BOMBARDMENT_HINT)
	if id != 0:
		o.target = cell
		return target_text(grid, id)
	if grid.terrain.get_tile(cell) == TerrainMap.Tile.WATER:
		return Lang.t("Trasa nie prowadzi przez wodę")
	if o.waypoints.size() >= AttackPlan.MAX_WAYPOINTS:
		o.waypoints.clear()
	o.waypoints.append(cell)
	var label := Lang.t("Marsz od postoju") if o.manoeuvre == AttackPlan.Manoeuvre.RANGED else Lang.t("Trasa")
	return Lang.t("%s: punkt %d z %d") % [label, o.waypoints.size(), AttackPlan.MAX_WAYPOINTS]


## Kratka końca strzałki: wskazany cel albo środek donżonu (domyślny koniec). Tabor: ostatni punkt
## trasy, a bez trasy brak końca (Wóz stoi na wejściu).
static func end_cell(o: AttackPlan.Order, b: BotCastle) -> Vector2i:
	if o.manoeuvre == AttackPlan.Manoeuvre.CONVOY:
		return o.waypoints[-1] if not o.waypoints.is_empty() else AttackPlan.NO_TARGET
	if o.target != AttackPlan.NO_TARGET:
		return o.target
	if b != null and b.grid.buildings.has(b.objective):
		return b.grid.buildings[b.objective].get_center()
	return AttackPlan.NO_TARGET


## Czy `world` (piksele świata) trafia w uchwyt końca strzałki rozkazu. `half` to połowa celu
## dotyku w pikselach świata (przy zoomie innym niż 1× panel przelicza END_HIT, żeby na ekranie
## było zawsze co najmniej 12×12 px logicznych).
static func hit_end(o: AttackPlan.Order, b: BotCastle, world: Vector2, half: float = END_HIT) -> bool:
	var end := end_cell(o, b)
	if end == AttackPlan.NO_TARGET:
		return false
	var d := (world - Vector2(cell_center_px(end))).abs()
	return d.x <= half and d.y <= half


## Ustawia koniec trasy na budynek w kratce `cell` (przeciągnięcie uchwytu). Trawa i woda
## nie zmieniają celu, a każda kratka pod mgłą nim zostaje (#1323: cel w ciemno; gdy nic tam nie stoi, bitwa wybiera
## cel sama). Tabor (#235): przenosi postój (ostatni punkt trasy) na trawę.
## Zwraca komunikat dla paska.
static func set_end(o: AttackPlan.Order, grid: BuildGrid, cell: Vector2i, scout: ScoutIntel = null) -> String:
	if o.manoeuvre == AttackPlan.Manoeuvre.CONVOY:
		if not grid.terrain.in_bounds(cell) or seen_id(grid, cell, scout) != 0 \
				or grid.terrain.get_tile(cell) == TerrainMap.Tile.WATER or o.waypoints.is_empty():
			return Lang.t(WAGON_HINT)
		o.waypoints[-1] = cell
		return Lang.t("Postój Wozu przeniesiony")
	if not grid.terrain.in_bounds(cell):
		return Lang.t("Koniec trasy: wskaż budynek")
	var id := seen_id(grid, cell, scout)
	if id == 0 and not in_fog(grid, cell, scout):
		return Lang.t("Koniec trasy: wskaż budynek")
	if not target_fits(o.manoeuvre, grid, cell):
		return Lang.t(BOMBARDMENT_HINT)
	o.target = cell
	return target_text(grid, id) if id != 0 else Lang.t(FOG_TARGET)


## Komunikat celu: rodzaj widocznego budynku.
static func target_text(grid: BuildGrid, id: int) -> String:
	return Lang.t("Cel: %s") % Lang.t(BuildingTypes.NAMES[CastleView.display_kind(grid, id)])


static func clear(o: AttackPlan.Order) -> void:
	o.target = AttackPlan.NO_TARGET
	o.waypoints.clear()
	o.hold = AttackPlan.NO_TARGET  # postój znów liczy bitwa (#730)


## Plan `p` na nowy zamek-cel: znika wszystko, co dotyczyło poprzedniego (cele, trasy, postoje, start i odwrót
## oddziałów oraz strony startu, #601, #834). Manewry zostają.
static func new_target(p: AttackPlan) -> void:
	for o in p.orders:
		clear(o)
		o.start = AttackPlan.Start.NOW
		o.start_value = 0
		o.retreat_percent = 0
	p.side = -1
	p.side2 = -1


## Start rozkazu na pasku. Wóz (#235) rusza najwcześniej po AttackPlan.WAGON_DELAY_S sekundach,
## więc krótszy czas pokazuje się jako to opóźnienie. `first`: pierwszy oddział fali, od którego liczą się numery
## (z `units` bez pomocników, AttackPlan.slots_in).
static func start_text(o: AttackPlan.Order, first: int = 1, units: Array[int] = []) -> String:
	var wagon := o.manoeuvre == AttackPlan.Manoeuvre.CONVOY
	match o.start:
		AttackPlan.Start.AFTER_SECONDS:
			return Lang.t("po %d s") % (maxi(o.start_value, AttackPlan.WAGON_DELAY_S) if wagon else o.start_value)
		AttackPlan.Start.AFTER_SQUAD:
			return Lang.t("po oddz. %d") % AttackPlan.slots_in(units, first, o.start_value)
	return Lang.t("po %d s") % AttackPlan.WAGON_DELAY_S if wagon else Lang.t("od razu")


static func retreat_text(percent: int) -> String:
	return Lang.t("nigdy") if percent <= 0 else Lang.t("%d%% strat") % percent


## Opis rozkazu na pasku nad oddziałami: [manewr, start i odwrót]; `first` i `units` jak w start_text.
static func describe(o: AttackPlan.Order, first: int = 1, units: Array[int] = []) -> Array[String]:
	var name := Lang.t(AttackPlan.MANOEUVRE_NAMES[o.manoeuvre])
	if o.manoeuvre == AttackPlan.Manoeuvre.COVER and o.escort > 0:
		name = Lang.t("Osłona oddziału %d") % AttackPlan.slots_in(units, first, o.escort)
	elif o.manoeuvre == AttackPlan.Manoeuvre.SIEGE and o.escort > 0:
		name = Lang.t("Wieża oddziału %d") % AttackPlan.slots_in(units, first, o.escort)
	elif o.manoeuvre == AttackPlan.Manoeuvre.RANGED and o.hold != AttackPlan.NO_TARGET:
		name = Lang.t(MANUAL_HOLD_NAME)
	return [name, Lang.t("Start: %s  Odwrót: %s") % [start_text(o, first, units), retreat_text(o.retreat_percent)]]


## Zasięg jednostki `unit` w kratkach, jak w bitwie (Battle.range_of): łucznicy z badaniem A2
## strzelają dalej.
static func unit_range(unit: int, research: Research = null) -> int:
	var r := UnitTypes.attack_range(unit)
	if research != null and (unit == UnitTypes.Unit.ARCHER or unit == UnitTypes.Unit.REFLEX_ARCHER) \
			and research.is_done("A2"):
		@warning_ignore("integer_division")
		r = r * research.doctrine_percent("A2", BattleConfig.A2_RANGE_PERCENT) / 100
	return r


## Punkt postoju Ostrzału (#314): ta sama kratka, którą wyznaczy bitwa (Battle.fire_hold_cell),
## dla celu rozkazu (albo `end_override` przy przeciąganiu). Ręczny postój (#730: `hold_override` przy
## przeciąganiu albo `o.hold`) to Battle.manual_hold_cell, także bez celu. NO_TARGET, gdy rozkaz to nie Ostrzał,
## jednostka nie strzela z dystansu albo nie ma ani celu, ani ręcznego postoju. `camp`: obóz oddziału (camp_of),
## bez niego pierwszy. Ze zwiadem `scout` ukryte budynki się nie liczą (#1323), więc w bitwie postój może się od
## podglądu różnić.
static func fire_hold(o: AttackPlan.Order, b: BotCastle, unit: int, research: Research = null,
		end_override: Vector2i = AttackPlan.NO_TARGET, hold_override: Vector2i = AttackPlan.NO_TARGET,
		camp: Vector2i = AttackPlan.NO_TARGET, scout: ScoutIntel = null) -> Vector2i:
	if o.manoeuvre != AttackPlan.Manoeuvre.RANGED or unit < 0:
		return AttackPlan.NO_TARGET
	var r := unit_range(unit, research)
	if r < BattleConfig.RANGED_MIN_RANGE:
		return AttackPlan.NO_TARGET
	var grid := b.grid
	var free := func(c: Vector2i) -> bool: return grid.terrain.is_walkable(c) and seen_id(grid, c, scout) == 0
	var manual := hold_override if hold_override != AttackPlan.NO_TARGET else o.hold
	if manual != AttackPlan.NO_TARGET:
		return Battle.manual_hold_cell(manual, grid.terrain.size, free)
	var goal := end_override if end_override != AttackPlan.NO_TARGET else end_cell(o, b)
	var rect := goal_rect(b, goal, scout)
	if not rect.has_area():
		return AttackPlan.NO_TARGET
	return Battle.fire_hold_cell(camp if camp != AttackPlan.NO_TARGET else b.spawn, rect, r, grid.terrain.size, free,
			UnitTypes.min_range(unit))


## Prostokąt celu na kratce `goal` do liczenia zasięgu: jak target_frame (cel pod mgłą to sama kratka, #1323), a domyślny
## koniec strzałki, środek Donżonu, zawsze daje cały Donżon.
static func goal_rect(b: BotCastle, goal: Vector2i, scout: ScoutIntel) -> Rect2i:
	if b.grid.buildings.has(b.objective) and b.grid.buildings[b.objective].get_center() == goal:
		return b.grid.buildings[b.objective]
	return target_frame(b.grid, scout, goal)


## Czy `world` (piksele świata) trafia w obszar postoju Ostrzału `hold` (3×3 kratki, więcej niż 12×12 px
## logicznych przy każdym zoomie), który przeciąga się palcem (#730).
static func hit_hold(hold: Vector2i, size: int, world: Vector2) -> bool:
	if hold == AttackPlan.NO_TARGET:
		return false
	var r := hold_rect(hold, size)
	return Rect2(r.position * TerrainMap.CELL, r.size * TerrainMap.CELL).has_point(world)


## Ręczny postój Ostrzału na kratce `cell` (#730, ADR 0073): tylko na mapie, na lądzie i poza budynkiem, o którym
## gracz wie (seen_id ze zwiadem `scout`, #1323).
## Zwraca komunikat dla paska; z celem poza zasięgiem z postoju (także w martwej strefie artylerii, #751) ostrzega,
## ale postój ustawia.
static func set_hold(o: AttackPlan.Order, b: BotCastle, cell: Vector2i, unit: int, research: Research = null,
		scout: ScoutIntel = null) -> String:
	if o.manoeuvre != AttackPlan.Manoeuvre.RANGED:
		return Lang.t(HINT)
	var grid := b.grid
	if not grid.terrain.in_bounds(cell) or not grid.terrain.is_walkable(cell) or seen_id(grid, cell, scout) != 0:
		return Lang.t(HOLD_BAD)
	o.hold = cell
	var rect := goal_rect(b, end_cell(o, b), scout)
	if rect.has_area() and unit >= 0 and not Battle.cell_rect_in_range(cell, rect,
			maxi(BattleConfig.RANGED_MIN_RANGE, unit_range(unit, research)), UnitTypes.min_range(unit)):
		return Lang.t(HOLD_OUT_OF_RANGE)
	return Lang.t(HOLD_SET)


## Kratki w zasięgu oddziału z jednostkami `unit` stojącego na postoju `hold` (#730), z badaniami atakującego
## `research` (A2), w modelu bitwy (Battle.reach_cells). Artyleria ma pierścień bez martwej strefy (#751). Bez postoju
## albo dla jednostki bez strzału z dystansu pusto.
static func hold_reach(hold: Vector2i, unit: int, research: Research, size: int) -> Array[Vector2i]:
	if hold == AttackPlan.NO_TARGET or unit < 0:
		return []
	var r := unit_range(unit, research)
	if r < BattleConfig.RANGED_MIN_RANGE:
		return []
	return Battle.reach_cells(Battle.cell_origin(hold), r, size, UnitTypes.min_range(unit))


## Obszar postoju Ostrzału w kratkach: 3×3 wokół punktu `hold`, przycięty do mapy.
static func hold_rect(hold: Vector2i, size: int) -> Rect2i:
	var r := Rect2i(hold - Vector2i.ONE * HOLD_RADIUS, Vector2i.ONE * (2 * HOLD_RADIUS + 1))
	return r.intersection(Rect2i(0, 0, size, size))


## Punkty strzałki rozkazu w kratkach: wejście, trasa (z punktem obejścia dla Oskrzydlenia
## bez trasy) i cel (wskazany budynek albo donżon). Z `end_override` zamiast celu (podgląd przeciągania).
## Ostrzał z punktem postoju `hold` (#314): strzałka zaczyna się na postoju. Bez linii marszu i z celem
## w zasięgu postoju to sam postój (na mapie tylko obszar); z linią marszu albo celem poza zasięgiem
## linia biegnie z postoju przez punkty trasy do celu, jak przy wyznaczaniu celu. Zasięg to pierścień
## `unit_near`–`unit_reach` (martwa strefa artylerii, #751). `camp`: obóz oddziału, bez niego pierwszy. `scout`: zwiad
## (goal_rect).
static func arrow_cells(o: AttackPlan.Order, b: BotCastle, end_override: Vector2i = AttackPlan.NO_TARGET,
		hold: Vector2i = AttackPlan.NO_TARGET, unit_reach: int = 0, unit_near: int = 0,
		camp: Vector2i = AttackPlan.NO_TARGET, scout: ScoutIntel = null) -> Array[Vector2i]:
	if hold != AttackPlan.NO_TARGET:
		var out_hold: Array[Vector2i] = [hold]
		var goal_cell := end_override if end_override != AttackPlan.NO_TARGET else end_cell(o, b)
		var rect := goal_rect(b, goal_cell, scout)
		var reach := maxi(BattleConfig.RANGED_MIN_RANGE, unit_reach)
		if o.waypoints.is_empty() and rect.has_area() and Battle.cell_rect_in_range(hold, rect, reach, unit_near):
			return out_hold
		out_hold.append_array(o.waypoints)
		out_hold.append(goal_cell)
		return out_hold
	var start := camp if camp != AttackPlan.NO_TARGET else b.spawn
	var out: Array[Vector2i] = [start]
	if o.manoeuvre == AttackPlan.Manoeuvre.CONVOY:
		# Tabor: sama trasa, z podglądem przenoszonego postoju
		out.append_array(o.waypoints)
		if end_override != AttackPlan.NO_TARGET and out.size() > 1:
			out[-1] = end_override
		return out
	var goal := end_override if end_override != AttackPlan.NO_TARGET else end_cell(o, b)
	if o.manoeuvre == AttackPlan.Manoeuvre.FLANK and o.waypoints.is_empty() and goal != AttackPlan.NO_TARGET:
		# ten sam punkt obejścia, który wyznaczy bitwa (Battle.set_plan)
		out.append(Battle.flank_point_between(start, goal, o.flank_left, b.grid.terrain.size))
	out.append_array(o.waypoints)
	if goal != AttackPlan.NO_TARGET:
		out.append(goal)
	return out


## Piksele odcinka od `a` do `b` (algorytm Bresenhama, całe piksele).
static func line_pixels(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := Vector2i(absi(b.x - a.x), -absi(b.y - a.y))
	var s := Vector2i(1 if a.x < b.x else -1, 1 if a.y < b.y else -1)
	var err := d.x + d.y
	var p := a
	while true:
		out.append(p)
		if p == b:
			break
		var e2 := 2 * err
		if e2 >= d.y:
			err += d.y
			p.x += s.x
		if e2 <= d.x:
			err += d.x
			p.y += s.y
	return out


static func cell_center_px(c: Vector2i) -> Vector2i:
	@warning_ignore("integer_division")
	return c * TerrainMap.CELL + Vector2i.ONE * (TerrainMap.CELL / 2)


## Środek znacznika startu (#601) obok strefy startu przy kratce wejścia `spawn`, wzdłuż krawędzi mapy (strzałki
## oddziałów idą od wejścia w głąb mapy, a numer oddziału stoi na samym wejściu): przy lewej i prawej krawędzi pod
## strefą (przy dolnym rogu nad nią), bo nad strefą przy krawędzi stoi kolumna HUD z przyciskiem strony (review #762),
## przy górnej i dolnej na prawo od niej (przy prawym rogu na lewo). Cały znacznik leży na mapie `size`×`size` kratek.
static func start_badge_center(spawn: Vector2i, size: int, label: String = Lang.t(START_BADGE)) -> Vector2i:
	var c := cell_center_px(spawn)
	var half := PlanMarks.badge_rect(Vector2i.ZERO, label).size / 2
	var reach := (ZONE_RADIUS + 1) * TerrainMap.CELL
	var px := size * TerrainMap.CELL
	if spawn.x == 0 or spawn.x == size - 1:
		c.y += reach + half.y if c.y + reach + 2 * half.y <= px else -(reach + half.y)
	else:
		c.x += reach + half.x if c.x + reach + 2 * half.x <= px else -(reach + half.x)
	var r := PlanMarks.badge_rect(c, label)
	c.x += maxi(0, -r.position.x) - maxi(0, r.end.x - px)
	c.y += maxi(0, -r.position.y) - maxi(0, r.end.y - px)
	return c


static func zone_rect(spawn: Vector2i, size: int) -> Rect2i:
	var r := Rect2i(spawn - Vector2i.ONE * ZONE_RADIUS, Vector2i.ONE * (2 * ZONE_RADIUS + 1))
	return r.intersection(Rect2i(0, 0, size, size))


# --- Rysowanie mapy -------------------------------------------------------------------------------

func _draw() -> void:
	if bot == null:
		return
	var under: Dictionary[Texture2D, Vector2i] = {_terrain_tex: Vector2i.ZERO}
	if show_plan:
		# najpierw mgła, na niej odsłonięte budynki: budynek częściowo w obszarze zwiadu widać w całości
		if _fog_tex != null:
			under[_fog_tex] = _fog_at
		var hidden := hidden_ids(bot.grid, intel)
		_castle.show_castle(bot.grid, textures, under, states, hidden, banner)
		_refresh_lights(hidden)
		_pennant.show_at(LeaguePennant.spot_of(bot.grid, states, hidden), pennant)
		_castle_flag.show_at(CastleFlagView.spot_of(bot.grid, states, hidden), castle_flag)
		_draw_intel()
	else:
		_castle.show_castle(bot.grid, textures, under, states, {}, banner)
		_refresh_lights({})
		_pennant.show_at(LeaguePennant.spot_of(bot.grid, states), pennant)
		_castle_flag.show_at(CastleFlagView.spot_of(bot.grid, states), castle_flag)
	PlanMarks.zone(self, zone_rect(bot.spawn, bot.grid.terrain.size), Palette.VALID, 0.15)
	if bot.spawn2 != AttackSide.NONE:
		PlanMarks.zone(self, zone_rect(bot.spawn2, bot.grid.terrain.size), Palette.VALID, 0.15)
	if plan == null or not show_plan:
		return
	# znacznik startu (#601): strona wejścia armii, przy krawędzi mapy wsunięty w mapę; drugi start (#834) obok swojej
	PlanMarks.badge(self, start_badge_center(bot.spawn, bot.grid.terrain.size), Lang.t(START_BADGE), Palette.VALID)
	if bot.spawn2 != AttackSide.NONE:
		PlanMarks.badge(self, start_badge_center(bot.spawn2, bot.grid.terrain.size, Lang.t(START2_BADGE)), Lang.t(START2_BADGE), Palette.VALID)
	# najpierw inne fale (przygaszone, tylko z własnym rozkazem), potem reszta wybranej fali, na wierzchu wybrany
	var span := wave_span(wave())
	for o in plan.orders:
		if o.squad < span.x or o.squad > span.y:
			_draw_arrow(o, Color(Palette.THATCH[1], OTHER_WAVE_DIM))
	for squad in range(span.x, span.y + 1):
		var o := order_of(squad)
		if squad != selected and o != null:
			_draw_arrow(o, Color(Palette.THATCH[1], 0.8))
	var sel := order()
	if sel != null:
		_draw_arrow(sel, Palette.INK)
		var mark := drag_end_cell if drag_end_cell != AttackPlan.NO_TARGET else sel.target
		if mark != AttackPlan.NO_TARGET:
			var r := target_frame(bot.grid, intel, mark)
			if r.has_area():
				CastleView.draw_frame(self, Rect2i(r.position * TerrainMap.CELL, r.size * TerrainMap.CELL), Palette.ACCENT)


## Chmury mgły (#828) dla celu `bot` i zwiadu `intel`: tekstura raz na otwarcie planu, z seeda zamku.
func _render_fog() -> void:
	var rects := fog_rects(fog_area(bot.grid), intel.region)
	var size := bot.grid.terrain.size
	var img := FogClouds.render(rects, intel.region, size, bot.seed_value)
	_fog_tex = ImageTexture.create_from_image(img) if img != null else null
	_fog_at = FogClouds.bounds(rects, size).position


## Budynki poza fragmentem odsłoniętym przez zwiad (#28): id → true.
static func hidden_ids(grid: BuildGrid, scout: ScoutIntel) -> Dictionary:
	var out := {}
	for id: int in grid.buildings:
		if scout == null or not scout.shows(grid.buildings[id]):
			out[id] = true
	return out


## Obszar mgły (#355): prostokąt zabudowy powiększony o FOG_MARGIN, przycięty do mapy.
static func fog_area(grid: BuildGrid) -> Rect2i:
	var box := ScoutIntel.castle_rect(grid)
	if not box.has_area():
		return ScoutIntel.NONE
	return box.grow(FOG_MARGIN).intersection(Rect2i(0, 0, grid.terrain.size, grid.terrain.size))


## Mgła `area` bez odsłoniętego obszaru `region` (#355): najwyżej 4 rozłączne prostokąty
## (pas górny, dolny, lewy, prawy), które razem pokrywają resztę bez dziur.
static func fog_rects(area: Rect2i, region: Rect2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if not area.has_area():
		return out
	var cut := area.intersection(region) if region.has_area() else ScoutIntel.NONE
	if not cut.has_area():
		out.append(area)
		return out
	var parts: Array[Rect2i] = [
		Rect2i(area.position.x, area.position.y, area.size.x, cut.position.y - area.position.y),
		Rect2i(area.position.x, cut.end.y, area.size.x, area.end.y - cut.end.y),
		Rect2i(area.position.x, cut.position.y, cut.position.x - area.position.x, cut.size.y),
		Rect2i(cut.end.x, cut.position.y, area.end.x - cut.end.x, cut.size.y),
	]
	for r in parts:
		if r.has_area():
			out.append(r)
	return out


## Ramka celu na kratce `cell` (#355): odsłonięty budynek w całości, kratka pod mgłą jako ona sama,
## czy stoi na niej budynek, czy nie (#1323); pusta kratka poza mgłą bez ramki.
static func target_frame(grid: BuildGrid, scout: ScoutIntel, cell: Vector2i) -> Rect2i:
	var id := seen_id(grid, cell, scout)
	if id != 0:
		return grid.buildings[id]
	return Rect2i(cell, Vector2i.ONE) if in_fog(grid, cell, scout) else ScoutIntel.NONE


## Odsłonięty przez zwiad fragment (#28) w przerywanej ramce, z oddziałami załogi, patrolami i pułapkami
## wroga (#673: patrol czerwoną pętlą z kierunkiem, pułapki z ikoną jak na ekranie obrony).
func _draw_intel() -> void:
	if intel.is_empty():
		return
	PlanMarks.dashed_frame(self, Rect2i(intel.region.position * TerrainMap.CELL, intel.region.size * TerrainMap.CELL),
			Palette.THATCH[2])
	for points: Array in intel.patrols:
		var cells: Array[Vector2i] = []
		cells.assign(points)
		PlanMarks.patrol(self, cells, Palette.ACCENT)
	for e: Array in intel.squads:
		var at := (e[1] as Vector2i) * TerrainMap.CELL
		draw_rect(Rect2(at.x, at.y, TerrainMap.CELL, TerrainMap.CELL), Color(Palette.SHADOW, PixelUi.DIM))
		CastleView.draw_frame(self, Rect2i(at, Vector2i.ONE * TerrainMap.CELL), Palette.ACCENT)
		var cls := int(e[0])
		if PixelIcons.class_region(cls).has_area():
			PixelIcons.draw_class(self, Vector2(at + Vector2i(2, 2)), cls)
	for e: Array in intel.traps:
		PlanMarks.trap(self, e[1] as Vector2i, int(e[0]))


## Trasa oddziału (#673) od obozu jego fali: kreska z obrysem, romby punktów trasy, grot przy celu, a przy starcie
## numer oddziału w jego fali.
func _draw_arrow(o: AttackPlan.Order, col: Color) -> void:
	var preview := drag_end_cell if o.squad == selected else AttackPlan.NO_TARGET
	var hold_preview := drag_hold_cell if o.squad == selected else AttackPlan.NO_TARGET
	var unit := unit_of(o.squad)
	var camp := camp_of(o.squad)
	var hold := fire_hold(o, bot, unit, research, preview, hold_preview, camp, intel)
	var cells := arrow_cells(o, bot, preview, hold, unit_range(unit, research) if unit >= 0 else 0,
			UnitTypes.min_range(unit) if unit >= 0 else 0, camp, intel)
	if hold != AttackPlan.NO_TARGET:
		if o.squad == selected:
			# zasięg wybranego oddziału z postoju (#730), pod obszarem postoju
			PlanMarks.reach(self, hold_reach(hold, unit, research, bot.grid.terrain.size), Palette.SIDE_ATTACKER)
		# Ostrzał (#314): obszar postoju łuczników, jasna zieleń
		PlanMarks.zone(self, hold_rect(hold, bot.grid.terrain.size), Palette.VALID, 0.35 * col.a)
		if cells.size() < 2:
			return
	PlanMarks.route(self, cells, o.waypoints,
			AttackPlan.local_number(_wave_sizes(), o.squad, AttackPlan.units_of(squads)), col)
