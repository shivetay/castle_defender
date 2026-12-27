class_name DefensePlan
extends RefCounted
## Ustawienia obrony (#19, #20, notatki Koncept gry, Interfejs oraz Manewry i zadania): układ, którym
## zamek broni się sam, gdy gracz jest offline. Jak w planie ataku każdy oddział załogi z rekrutacji
## (#89) może dostać zadanie z listy predefiniowanej, z parametrami ustawianymi na mapie:
## - Obrona odcinka: oddział stoi na swoim miejscu (kratka trawy albo kratka przy wskazanym odcinku
##   wału, palisady, bramy czy wieży) i bije wrogów, którzy podejdą na HOLD_RADIUS kratek, ale dalej
##   ich nie ściga;
##   Strzelcy mogą stać na samym wale albo palisadzie (stanowisko na murze, Battle._wall_act);
## - Obrona murów (#399, ADR 0017): jawny rozkaz stanowiska na murze. Strzelcy stają na wale, palisadzie,
##   wieży albo Kopcu (jak Obrona odcinka na murze), piechota lekka i ciężka tylko na wale i palisadzie:
##   nie strzela i bije wręcz tylko wroga, który wszedł po drabinie (wall_task_post, Battle._wall_act);
## - Patrol: oddział krąży między 2–3 punktami, bije wroga w zasięgu wzroku i wraca na trasę;
## - Wypad konnicy (od epoki II): konnica czeka za bramą, a gdy wróg dojdzie pod bramę, wychodzi
##   przez nią, bije i wraca;
## - Przed murami (konnica, od epoki I, prośba właściciela 17.11.2026): konnica stoi na wskazanej
##   kratce, także na zewnątrz murów, bije wrogów do FIELD_RADIUS kratek od niej i wraca; przez własne
##   bramy przejeżdża;
## - Przy donżonie: oddział stoi jak przed #19;
## - Gaszenie pożarów (#35, piechota lekka, gdy zamek ma Studnię): oddział czeka przy wskazanej Studni
##   i gasi płonące budynki w jej pobliżu (Battle._firefight_act);
## - Garnizon Dworu (#81): oddział stacjonuje w Dworze. W bitwie stoi przy donżonie (strzelcy na nim),
##   ma +BattleConfig.GARRISON_HP_PERCENT wytrzymałości i nie idzie do ataku (pilnuje tego też serwer
##   w begin_attack). Dwór mieści RecruitmentConfig.garrison_capacity() jednostek; oddziały ponad
##   pojemność (w kolejności armii) stoją przy donżonie bez premii.
## - Rezerwa (#106, ADR 0030, epoka III i O26 Odwody): bez własnej kratki. Oddział czeka przy donżonie, idzie do
##   najbliższego zagrożenia (wyłom przed wrogiem na murze albo pod murem, Battle._refresh_threat), broni go jak
##   Obrona odcinka i wraca, gdy zagrożenie minie;
## - Odwrót do donżonu (#106, ADR 0030, epoka III i O27 Ostatnia linia): oddział broni posterunku jak Obrona
##   odcinka albo Obrona murów, a po pierwszym wyłomie albo wrogu wewnątrz murów wycofuje się do donżonu: strzelcy
##   na donżon, reszta pod niego (blokuje zdobycie).
## - Na machiny (#692, ADR 0087, konnica, epoka II i O30 Wycieczki na machiny): oddział stoi na wskazanej kratce jak
##   Przed murami, a gdy na polu jest machina atakującego (BattleConfig.HUNT_TARGETS), jedzie do najbliższej przez
##   własne bramy i ją bije, nie zatrzymując się na innych; bez machin bije najbliższego atakującego na całej mapie,
##   a bez wrogów wraca na kratkę. Bije tylko jednostki.
## - Kontrminy (#1263, ADR 0220, Górnik i Saper, epoka V i O18): oddział stoi na wskazanej kratce strefy, słyszy każdy podkop
##   do BattleConfig.COUNTERMINE_RADIUS kratek od niej i niszczy go z miejsca, zanim zawali mur (Battle._countermine_act).
## Oddział bez ustawionego zadania dostaje w bitwie zadanie domyślne według klasy (default_order,
## plan zatwierdzony przez właściciela): strzelcy na mur przy bramie (Obrona murów), piechota przy bramie, konnica
## na wypad, specjalni przy donżonie. Bez bramy i murów wszyscy stoją przy donżonie. Priorytet celów
## wież to jedno ustawienie na cały zamek. Pułapki (#100, TrapConfig) stoją na kratkach strefy obrony
## i są częścią tego samego układu, razem z fałszywym śladem (S4) i fałszywymi pułapkami (S6, #448), które widzi tylko
## zwiad przeciwnika. Komendant obrony (#31) to generał gracza (Generals): nie stoi na
## siatce, dowodzi całą obroną; gracz wybiera go na ekranie Obrona.
##
## Zadania są przypisane do id oddziału z rekrutacji (nie do jego miejsca w armii), więc nowy oddział
## nie przejmuje cudzego zadania. Układ to same liczby całkowite, więc ten sam układ i ten sam seed
## dają ten sam przebieg bitwy (powtórka, weryfikacja PvP).

## Nowe zadania dopisuje się na końcu: zapis trzyma numer zadania (WALL = 7, #399; RESERVE = 8 i RETREAT = 9, #106;
## HUNT = 10, #692; COUNTERMINE = 11, #1263).
enum Task { HOLD, PATROL, SORTIE, KEEP, FIELD, FIREFIGHT, GARRISON, WALL, RESERVE, RETREAT, HUNT, COUNTERMINE }
## Priorytet celów wież: najbliższy atakujący (jak dotąd), Taran, strzelcy, konnica. Wieża bierze
## najbliższego atakującego z wybranej grupy w swoim zasięgu, a gdy takiego nie ma, najbliższego.
enum TowerPriority { NEAREST, RAM, RANGED, CAVALRY }

const TASK_NAMES: Array[String] = ["Obrona odcinka", "Patrol", "Wypad konnicy", "Przy donżonie", "Przed murami",
		"Gaszenie pożarów", "Garnizon Dworu", "Obrona murów", "Rezerwa", "Odwrót do donżonu", "Na machiny",
		"Kontrminy"]
## Od której epoki zadanie jest dostępne (0 = I), z notatki Manewry i zadania.
const TASK_AGE: Array[int] = [0, 0, 1, 0, 0, 0, 0, 0, 2, 2, 1, 4]
## Technologia obrońcy, która odblokowuje zadanie (#106, ADR 0030; Na machiny z O30, ADR 0087; Kontrminy z O18, ADR 0220); pusty napis: bez badań.
const TASK_TECH: Array[String] = ["", "", "", "", "", "", "", "", "O26", "O27", "O30", "O18"]
## Krótki opis zadania na liście wyboru (#731), jak AttackPlan.MANOEUVRE_DESC.
const TASK_DESC: Array[String] = ["Stoi przy odcinku i bije, kto podejdzie", "Krąży między 2-3 punktami trasy",
		"Czeka za bramą i wyjeżdża na wroga", "Stoi przy donżonie i go broni", "Stoi przed murami, bije wroga obok",
		"Czeka przy Studni i gasi pożary", "Stacjonuje w Dworze, ma więcej życia", "Staje na murze i broni go z góry",
		"Czeka przy donżonie, rusza na wyłom", "Broni posterunku, po wyłomie do donżonu",
		"Bije machiny wroga, bez nich szturm", "Słyszy podkop do 5 kratek i go niszczy"]
const TOWER_PRIORITY_NAMES: Array[String] = ["najbliższy", "taran", "strzelcy", "konnica"]
const NO_POST := Vector2i(-1, -1)
## Posterunek i pułapka stoją najwyżej radius() kratek (w pionie i poziomie) od środka donżonu: obrona
## skupia się na donżonie (#19), a strefa przy krawędzi mapy zostaje dla atakującego. Promień (#342,
## ADR 0007) to RADIUS przy Dworze 1, RADIUS_PER_MANOR_LEVEL za każdy kolejny poziom Dworu w epoce
## (w epoce II zostaje jak przy Dworze 5, ADR 0007 i #262; Dwór stoi zawsze na 5. poziomie epoki, ADR 0123,
## więc gracz ma od startu pełną premię Dworu) i RADIUS_PER_TECH_LEVEL za każdy poziom
## technologii REACH_TECH (O25 Wysunięte straże, BuildGrid.reach_level). Liczby TYMCZASOWE.
const RADIUS := 10
const RADIUS_PER_MANOR_LEVEL := 2
const RADIUS_PER_TECH_LEVEL := 1
const REACH_TECH := "O25"
## Patrol: najwięcej punktów trasy poza miejscem startu (razem 2–3 punkty).
const MAX_ROUTE := 2
## S4 Fałszywe ślady (#448, ADR 0188): technologia śladu oddziału (trace_squad).
const TRACE_TECH := "S4"
## S6 Fałszywe stanowiska (#448, ADR 0188): tyle fałszywych pułapek daje każde gotowe Fałszywe stanowisko.
const DECOY_TRAPS_PER_TOWER := 2


class Order:
	extends RefCounted
	var task := 0
	## Miejsce oddziału: kratka obrony odcinka albo pierwszy punkt patrolu (tam oddział staje na start).
	var post := Vector2i(-1, -1)
	## Kolejne punkty patrolu (0–MAX_ROUTE); przy Obronie odcinka puste.
	var route: Array[Vector2i] = []

	## Punkty trasy patrolu w kolejności obchodu, od miejsca startu.
	func patrol_points() -> Array[Vector2i]:
		var out: Array[Vector2i] = [post]
		out.append_array(route)
		return out


class Trap:
	extends RefCounted
	var kind := 0
	var cell := Vector2i.ZERO
	## Czy atakujący ją widzi: dopiero po zwiadzie (#28) albo reklamie Wywiad (#44).
	var revealed := false


## Id oddziału z rekrutacji → zadanie.
var orders: Dictionary[int, Order] = {}
## Pułapki (#100) w kolejności postawienia (ta kolejność to kolejność sprawdzania w bitwie).
var traps: Array[Trap] = []
## Fałszywe pułapki (#448, S6): zwiadowca widzi je jak prawdziwe, w bitwie ich nie ma. Darmowe, ponad limit pułapek,
## najwyżej decoy_limit.
var decoy_traps: Array[Trap] = []
## Fałszywy ślad (#448, S4): oddział `trace_squad` (0: brak śladu) raport zwiadu pokazuje tylko na kratce `trace_cell`.
## W bitwie oddział stoi na swoim prawdziwym miejscu.
var trace_squad := 0
var trace_cell := NO_POST
var tower_priority := 0
## Komendant obrony (#31): rodzaj generała (Generals.Kind) albo -1.
var commander := -1


func order_for(squad_id: int) -> Order:
	return orders.get(squad_id, null) as Order


## Zadanie oddziału `squad_id` (zakłada nowe albo zmienia istniejące) i je zwraca. Zmiana zadania
## zostawia miejsce, a czyści trasę patrolu. Wyjątek: Przy donżonie czyści też miejsce, bo oddział
## nie ma wtedy własnej kratki (review #184).
func set_task(squad_id: int, task: int) -> Order:
	var o := order_for(squad_id)
	if o == null:
		o = Order.new()
		orders[squad_id] = o
	if o.task != task:
		o.route.clear()
	o.task = task
	if task == Task.KEEP or task == Task.GARRISON or task == Task.RESERVE:
		o.post = NO_POST  # przy donżonie nie ma własnego miejsca (review #184), garnizon (#81) i Rezerwa (#106) też
	return o


## Czy oddział `squad_id` ma zadanie Garnizon Dworu (#81).
func in_garrison(squad_id: int) -> bool:
	var o := order_for(squad_id)
	return o != null and o.task == Task.GARRISON


## Id oddziałów w garnizonie, rosnąco (do zapisu i testów).
func garrison_ids() -> Array[int]:
	var out: Array[int] = []
	for id: int in orders:
		if orders[id].task == Task.GARRISON:
			out.append(id)
	out.sort()
	return out


## Jednostki w garnizonie: wyszkolone i szkolone do oddziałów garnizonu (#81).
func garrison_units(recruitment: Recruitment) -> int:
	var n := 0
	for id in garrison_ids():
		var s := recruitment.squad(id)
		if s != null:
			n += s.count + recruitment.pending_for(id)
	return n


## Czy oddział `squad_id` zmieści się w garnizonie Dworu zamku `grid` (#81). Oddział już w garnizonie
## się mieści. Liczą się też jednostki w szkoleniu, żeby garnizon nie przerósł Dworu po szkoleniu.
func garrison_fits(squad_id: int, recruitment: Recruitment, grid: BuildGrid) -> bool:
	if in_garrison(squad_id):
		return true
	var s := recruitment.squad(squad_id)
	if s == null or grid == null:
		return false
	var need := s.count + recruitment.pending_for(squad_id)
	return garrison_units(recruitment) + need <= RecruitmentConfig.garrison_capacity(grid)


## Oddziały z `ids` (Recruitment.defense_ids()) i `squads` ([rodzaj, liczba] w tej samej kolejności),
## które w bitwie są garnizonem z premią (#81): z zadaniem Garnizon Dworu, w kolejności armii, dopóki
## suma ich jednostek mieści się w pojemności Dworu. Przycina zapis spoza gry (kopia zamku z serwera),
## więc garnizon nigdy nie jest większy niż Dwór. Bez `grid` (testy, podgląd) nikt nie ma premii.
func battle_garrison(ids: Array[int], squads: Array, grid: BuildGrid) -> Array[bool]:
	var out: Array[bool] = []
	var room := RecruitmentConfig.garrison_capacity(grid) if grid != null else 0
	for i in ids.size():
		var n := int((squads[i] as Array)[1]) if i < squads.size() else 0
		var ok := in_garrison(ids[i]) and n <= room
		if ok:
			room -= n
		out.append(ok)
	return out


func post_for(squad_id: int) -> Vector2i:
	var o := order_for(squad_id)
	return o.post if o != null else NO_POST


## Obrona odcinka na kratce `cell` (zostawia zadanie Patrol, jeśli już było, i zaczyna jego trasę od nowa).
func set_post(squad_id: int, cell: Vector2i) -> void:
	var o := order_for(squad_id)
	if o == null:
		o = set_task(squad_id, Task.HOLD)
	o.post = cell
	o.route.clear()


## Zdejmuje ustawione zadanie: w bitwie oddział dostaje zadanie domyślne swojej klasy (default_order).
func clear_post(squad_id: int) -> void:
	orders.erase(squad_id)


## Oddział, którego miejsce albo punkt patrolu stoi na kratce `cell`, albo 0 (przy remisie najniższe id).
func squad_at(cell: Vector2i) -> int:
	var best := 0
	for id: int in orders:
		var o := orders[id]
		if (o.post == cell or o.route.has(cell)) and (best == 0 or id < best):
			best = id
	return best


## Komendant do bitwy: generał z `generals` (kopia) albo null, gdy komendanta nie ma albo gracz go
## nie ma w swoich generałach.
func commander_general(generals: Generals) -> Generals.General:
	if commander < 0 or generals == null:
		return null
	var g := generals.get_general(commander)
	return g.duplicate_general() if g != null else null


## Kolejny komendant przy przełączaniu: brak → generałowie po kolei, bez generała ataku (`attack_kind`).
func next_commander(generals: Generals, attack_kind: int = -1) -> int:
	var options: Array[int] = [-1]
	for g in generals.roster:
		if g.kind != attack_kind:
			options.append(g.kind)
	commander = options[(options.find(commander) + 1) % options.size()]
	return commander


## Usuwa zadania oddziałów, których nie ma już w armii (rozwiązane po stratach, #164), i oddziałów,
## które nie bronią zamku (#648, UnitTypes.in_defense): dawny Garnizon Dworu Tarana trzymałby go w domu
## przy ataku, a na ekranie Obrona nie da się go już zmienić. Ślad (#448) znika razem ze swoim oddziałem.
func prune(recruitment: Recruitment) -> void:
	for id: int in orders.keys():
		var s := recruitment.squad(id)
		if s == null or not UnitTypes.in_defense(s.unit):
			orders.erase(id)
	var traced := recruitment.squad(trace_squad)
	if trace_squad != 0 and (traced == null or not UnitTypes.in_defense(traced.unit)):
		clear_trace()


## Zadania oddziałów bitwy w kolejności `ids` (Recruitment.defense_ids()); null to oddział przy
## donżonie, a zadanie Garnizon Dworu (bez miejsca) to garnizon z premią (battle_garrison, #81). Z `squads` (Recruitment.defense_squads(), ta sama kolejność) i `grid` oddział bez
## ustawionego zadania dostaje zadanie domyślne swojej klasy (default_order); bez nich zostaje przy
## donżonie. Patrol bez punktów trasy (sam start) to jeszcze nie pętla, więc idzie do bitwy jako
## Obrona odcinka na swoim miejscu (review #181). Lista idzie do Battle.create_squads (kopie: bitwa
## nie zmienia układu). `research` to badania obrońcy: zadania z technologią (TASK_TECH, #106) bez niej przepadają
## (bez badań nie ma żadnego takiego zadania).
func battle_orders(ids: Array[int], squads: Array = [], grid: BuildGrid = null, age: int = 0,
		research: Research = null) -> Array[Order]:
	var out: Array[Order] = []
	var garrison := battle_garrison(ids, squads, grid)
	for i in ids.size():
		if garrison[i]:
			# garnizon Dworu (#81): przy donżonie z premią wytrzymałości (Battle.create_squads)
			var g := Order.new()
			g.task = Task.GARRISON
			out.append(g)
			continue
		var o := order_for(ids[i])
		var unit := int((squads[i] as Array)[0]) if i < squads.size() else -1
		var cls := UnitTypes.unit_class(unit) if unit >= 0 else -1
		if o != null and grid != null and not order_allowed(grid, o, cls, age, research, unit):
			o = null  # rozkaz spoza strefy, klasy albo epoki z zapisu spoza gry (#374, #378): jak brak rozkazu
		if o != null and o.task == Task.WALL and o.post == NO_POST:
			o = null  # Obrona murów bez wskazanego muru: zadanie domyślne (#399)
		if o == null and grid != null and i < squads.size():
			o = default_order(grid, cls, age)
		if o != null and o.task == Task.RESERVE:
			var rs := Order.new()  # Rezerwa (#106): bez własnej kratki, startuje przy donżonie
			rs.task = Task.RESERVE
			out.append(rs)
			continue
		if o == null or o.post == NO_POST or o.task == Task.KEEP or o.task == Task.GARRISON:
			out.append(null)
			continue
		var c := Order.new()
		c.task = Task.HOLD if o.task == Task.PATROL and o.route.is_empty() else o.task
		c.post = o.post
		c.route = o.route.duplicate()
		out.append(c)
	return out


## Czy rozkaz `o` oddziału klasy `unit_class` w epoce `age` dopuszcza ekran Obrona: zadanie jest na
## liście task_options tej klasy i epoki (Studnia z `grid`, #378), a każdy punkt (miejsce i punkty
## trasy patrolu) przechodzi post_problem; strzelcy z Obroną odcinka mogą też stać na stanowisku
## (station_post, #374). Zapis spoza gry (kopia zamku z serwera) może mieć dowolne zadania i kratki,
## a bitwa liczy się tylko z dozwolonych. Klasa -1 (nieznana: testy, podgląd) nie sprawdza zadania.
## Rozkaz bez własnej kratki jest dozwolony. `unit` to jednostka oddziału: bez niej nie ma Kontrmin (#1263).
static func order_allowed(grid: BuildGrid, o: Order, unit_class: int, age: int = 0, research: Research = null,
		unit: int = -1) -> bool:
	# klasa -1 to nieznany oddział, ale też inżynierowie (UnitTypes.ENGINEERING), więc Kontrminy sprawdzamy zawsze
	if (unit_class >= 0 or o.task == Task.COUNTERMINE) \
			and not task_allowed(o.task, unit_class, age, grid.has_built(BuildingTypes.Kind.WELL), research, unit):
		return false
	if o.task < 0 or o.task >= TASK_TECH.size():
		return false  # numer zadania spoza gry (zapis z serwera)
	if not TASK_TECH[o.task].is_empty() and (research == null or not research.is_done(TASK_TECH[o.task])):
		return false  # Rezerwa i Odwrót (#106) tylko z technologią, także dla nieznanej klasy
	if o.post == NO_POST or o.task == Task.KEEP or o.task == Task.GARRISON or o.task == Task.RESERVE:
		return true
	if o.task == Task.RETREAT and (post_problem(grid, o.post).is_empty() or wall_task_post(grid, o.post, unit_class)):
		return true  # Odwrót do donżonu (#106): posterunek jak Obrona odcinka albo Obrona murów
	if o.task == Task.FIREFIGHT and beside_id(grid, o.post, BuildingTypes.Kind.WELL) == 0:
		return false  # Gaszenie tuż przy Studni (#379)
	if o.task == Task.SORTIE and beside_id(grid, o.post, BuildingTypes.Kind.GATE) == 0:
		return false  # Wypad tuż przy bramie (#379)
	if o.task == Task.WALL:
		return wall_task_post(grid, o.post, unit_class)  # Obrona murów tylko na murze (#399)
	for p in o.patrol_points():
		if post_problem(grid, p).is_empty():
			continue
		if o.task == Task.HOLD and p == o.post and unit_class == RecruitmentConfig.UnitClass.RANGED \
				and station_post(grid, p):
			continue
		return false
	return true


## Zadania do wyboru dla oddziału klasy `unit_class` (RecruitmentConfig.UnitClass) w epoce `age`, w
## kolejności przycisku Zadanie na ekranie Obrona: Obrona odcinka, Obrona murów (strzelcy i piechota,
## #399), Patrol, dla konnicy Przed murami,
## Wypad konnicy (od TASK_AGE) i Na machiny (#692), dla piechoty lekkiej Gaszenie pożarów, gdy zamek ma Studnię
## (`has_well`, #35), Rezerwa i Odwrót do donżonu dla klas bojowych (od epoki III, z technologią z `research`,
## #106), Garnizon Dworu (#81), na końcu Przy donżonie. Jedno źródło reguł dla ekranu
## (DefensePanel.task_options) i bitwy (order_allowed, #378). Kontrminy (#1263) ma tylko `unit`, która umie Podkop.
static func task_options(unit_class: int, age: int, has_well: bool = false, research: Research = null,
		unit: int = -1) -> Array[int]:
	var out: Array[int] = []
	for t in class_tasks(unit_class, unit):
		if task_missing(t, age, has_well, research).is_empty():
			out.append(t)
	return out


## Wszystkie zadania, które klasa `unit_class` może dostać w jakiejś epoce, przy Studni i po badaniach, w kolejności
## listy wyboru (#731). Dostępne teraz wybiera z nich task_options (task_missing). Górnik i Saper (`unit`) mają też
## Kontrminy (#1263).
static func class_tasks(unit_class: int, unit: int = -1) -> Array[int]:
	var out: Array[int] = [Task.HOLD]
	if can_man_walls(unit_class):
		out.append(Task.WALL)
	out.append(Task.PATROL)
	if unit_class == RecruitmentConfig.UnitClass.FAST:
		out.append(Task.FIELD)
		out.append(Task.SORTIE)
		out.append(Task.HUNT)
	if unit_class == RecruitmentConfig.UnitClass.LIGHT:
		out.append(Task.FIREFIGHT)
	if UnitTypes.in_defense(unit) and AttackPlan.unit_can(AttackPlan.Manoeuvre.MINE, unit):
		out.append(Task.COUNTERMINE)
	if unit_class != RecruitmentConfig.UnitClass.SPECIAL and unit_class != UnitTypes.ENGINEERING:
		out.append(Task.RESERVE)
		out.append(Task.RETREAT)
	out.append(Task.GARRISON)
	out.append(Task.KEEP)
	return out


## Czego brakuje do zadania `task` z class_tasks w epoce `age` (#731): epoka, Studnia (Gaszenie pożarów)
## albo badanie (Rezerwa, Odwrót do donżonu; bez `research` też brak), np. „epoka III, O26 Odwody”. Pusty napis:
## dostępne. Klasy oddziału nie sprawdza (class_tasks).
static func task_missing(task: int, age: int, has_well: bool = false, research: Research = null) -> String:
	if task < 0 or task >= TASK_NAMES.size():
		return Lang.t("nieznane zadanie")
	var parts: PackedStringArray = []
	if TASK_AGE[task] > age:
		parts.append(Lang.t("epoka %s") % ["I", "II", "III", "IV", "V", "VI"][clampi(TASK_AGE[task], 0, 5)])
	if task == Task.FIREFIGHT and not has_well:
		parts.append(Lang.t(BuildingTypes.NAMES[BuildingTypes.Kind.WELL]))
	var tech: String = TASK_TECH[task]
	if not tech.is_empty() and (research == null or not research.is_done(tech)):
		parts.append("%s %s" % [tech, TechTree.tech_name(tech)])
	return ", ".join(parts)


## Czy zadanie `task` jest dostępne dla klasy `unit_class` w epoce `age` (task_options).
static func task_allowed(task: int, unit_class: int, age: int, has_well: bool = false, research: Research = null,
		unit: int = -1) -> bool:
	return task_options(unit_class, age, has_well, research, unit).has(task)


## Czy klasa `unit_class` może dostać Obronę murów (#399, ADR 0017): strzelcy i piechota lekka i ciężka.
## Klasa -1 (nieznana: testy, podgląd) też, jak w order_allowed.
static func can_man_walls(unit_class: int) -> bool:
	return unit_class < 0 or unit_class == RecruitmentConfig.UnitClass.RANGED \
			or unit_class == RecruitmentConfig.UnitClass.LIGHT or unit_class == RecruitmentConfig.UnitClass.HEAVY


## Czy kratka `cell` to miejsce Obrony murów dla klasy `unit_class` (#399, ADR 0017): strzelcy (i klasa
## -1) na stanowisku strzelców (station_post: mur, wieża, Kopiec, Droga kryta), piechota lekka i ciężka tylko na wale
## albo palisadzie (wall_post), inne klasy nigdzie.
static func wall_task_post(grid: BuildGrid, cell: Vector2i, unit_class: int) -> bool:
	if unit_class < 0 or unit_class == RecruitmentConfig.UnitClass.RANGED:
		return station_post(grid, cell)
	return can_man_walls(unit_class) and wall_post(grid, cell)


## Miejsca oddziałów bitwy (NO_POST bez zadania), w kolejności `ids`.
func battle_posts(ids: Array[int]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for id in ids:
		out.append(post_for(id))
	return out


## Zadania z samych miejsc: Obrona odcinka na każdej kratce, NO_POST to brak zadania (testy, podgląd).
static func hold_orders(posts: Array[Vector2i]) -> Array[Order]:
	var out: Array[Order] = []
	for p in posts:
		if p == NO_POST:
			out.append(null)
			continue
		var o := Order.new()
		o.post = p
		out.append(o)
	return out


## Środek donżonu (kratka), wokół którego liczy się strefa obrony; NO_POST bez donżonu.
static func keep_center(grid: BuildGrid) -> Vector2i:
	var keep := grid.keep_id()
	if keep == 0:
		return NO_POST
	return grid.buildings[keep].get_center()


## Promień strefy obrony przy Dworze `manor_level` i technologii REACH_TECH na poziomie `tech_level`.
static func radius_for(manor_level: int, tech_level: int) -> int:
	return RADIUS + RADIUS_PER_MANOR_LEVEL * (clampi(manor_level, 1, Ages.LEVELS_PER_AGE) - 1) \
			+ RADIUS_PER_TECH_LEVEL * maxi(0, tech_level)


## Promień strefy obrony zamku `grid` (poziom Dworu i BuildGrid.reach_level).
static func radius(grid: BuildGrid) -> int:
	return radius_for(grid.manor_level(), grid.reach_level)


## Poziom technologii REACH_TECH w badaniach `research` (0 bez badań albo niezbadana); ustawia
## BuildGrid.reach_level.
static func reach_level(research: Research) -> int:
	return research.level(REACH_TECH) if research != null else 0


## Strefa obrony: kratki, na których może stać posterunek i pułapka (przycięta do terenu zamku, bez pasa, #1364).
static func zone(grid: BuildGrid) -> Rect2i:
	var c := keep_center(grid)
	if c == NO_POST:
		return Rect2i()
	var rad := radius(grid)
	var r := Rect2i(c - Vector2i.ONE * rad, Vector2i.ONE * (2 * rad + 1))
	return r.intersection(grid.terrain.core_rect())


## Pusty napis, gdy na kratce `cell` może stać posterunek; inaczej powód po polsku (pasek komunikatu).
static func post_problem(grid: BuildGrid, cell: Vector2i) -> String:
	if not grid.terrain.in_bounds(cell):
		return Lang.t("Poza mapą")
	if not grid.terrain.in_core(cell):
		return Lang.t(BuildGrid.STRIP_HINT)
	if not zone(grid).has_point(cell):
		return Lang.t("Za daleko od donżonu: najwyżej %d kratek") % radius(grid)
	if grid.terrain.get_tile(cell) == TerrainMap.Tile.WATER:
		return Lang.t("Załoga nie stanie w wodzie")
	var id := grid.building_at(cell)
	if id != 0:
		return Lang.t("Tu stoi %s") % BuildingLook.own_name(grid.kinds[id])
	return ""


## Zadanie domyślne oddziału klasy `unit_class` (RecruitmentConfig.UnitClass) na zamku `grid` w epoce
## `age`, albo null (przy donżonie): strzelcy z Obroną murów na odcinek wału albo palisady najbliżej bramy (bez bramy
## najbliżej donżonu), piechota lekka i ciężka przy bramie od środka, konnica na wypad (przed epoką II
## jak piechota), specjalni przy donżonie. Brama i mury muszą stać w strefie obrony.
static func default_order(grid: BuildGrid, unit_class: int, age: int = 0) -> Order:
	var gate := main_gate(grid)
	var o := Order.new()
	match unit_class:
		RecruitmentConfig.UnitClass.RANGED:
			o.task = Task.WALL  # #399: w bitwie to samo co Obrona odcinka na murze
			o.post = default_wall_post(grid, gate)
		RecruitmentConfig.UnitClass.LIGHT, RecruitmentConfig.UnitClass.HEAVY:
			o.post = section_post(grid, gate) if gate != 0 else NO_POST
		RecruitmentConfig.UnitClass.FAST:
			o.post = section_post(grid, gate) if gate != 0 else NO_POST
			if age >= TASK_AGE[Task.SORTIE]:
				o.task = Task.SORTIE
		_:
			return null
	return o if o.post != NO_POST else null


## Brama zamku w strefie obrony (najniższe id) albo 0.
static func main_gate(grid: BuildGrid) -> int:
	var z := zone(grid)
	var best := 0
	for id: int in grid.buildings:
		if grid.kinds[id] == BuildingTypes.Kind.GATE and grid.levels[id] >= 1 and z.intersects(grid.buildings[id]) \
				and (best == 0 or id < best):
			best = id
	return best


## Kratka wału albo palisady w strefie najbliżej bramy `gate` (bez bramy: najbliżej donżonu), przy
## remisie najniższe id; NO_POST bez murów.
static func default_wall_post(grid: BuildGrid, gate: int) -> Vector2i:
	var target := grid.buildings[gate].get_center() if gate != 0 else keep_center(grid)
	var z := zone(grid)
	var best := NO_POST
	var best_d := -1
	var best_id := 0
	for id: int in grid.buildings:
		var c := grid.buildings[id].position
		if not BuildingTypes.is_wall(grid.kinds[id]) or grid.levels[id] < 1 or not z.has_point(c):
			continue
		var d := (c - target).length_squared()
		if best_d < 0 or d < best_d or (d == best_d and id < best_id):
			best = c
			best_d = d
			best_id = id
	return best


## Czy kratka `cell` to stanowisko na murze: gotowy wał albo palisada w strefie obrony (#20).
static func wall_post(grid: BuildGrid, cell: Vector2i) -> bool:
	if not grid.terrain.in_bounds(cell) or not zone(grid).has_point(cell):
		return false
	var id := grid.building_at(cell)
	return id != 0 and BuildingTypes.is_wall(grid.kinds[id]) and grid.levels[id] >= 1


## Czy kratka `cell` to stanowisko strzelców: mur (wall_post), gotowa wieża drewniana (#232), Kopiec (#35),
## Pomost strzelecki (#389) albo Droga kryta (#1257) w strefie obrony. Na donżonie strzelcy stają sami, gdy oddział stoi przy donżonie.
static func station_post(grid: BuildGrid, cell: Vector2i) -> bool:
	if wall_post(grid, cell):
		return true
	if not grid.terrain.in_bounds(cell) or not zone(grid).has_point(cell):
		return false
	var id := grid.building_at(cell)
	return id != 0 and (BuildingTypes.is_tower(grid.kinds[id]) or grid.kinds[id] == BuildingTypes.Kind.MOUND \
			or grid.kinds[id] == BuildingTypes.Kind.PLATFORM or grid.kinds[id] == BuildingTypes.Kind.COVERED_WAY) and grid.levels[id] >= 1


## Czy budynek rodzaju `kind` to odcinek obrony (wał, palisada, Pomost strzelecki, brama, wieża).
static func is_section(kind: int) -> bool:
	return BuildingTypes.is_wall_line(kind) or kind == BuildingTypes.Kind.GATE or BuildingTypes.is_tower(kind)


## Kratka obrony odcinka `id`: wolna kratka strefy stykająca się z budynkiem bokiem (nie po skosie),
## najbliżej donżonu (od środka zamku), przy remisie pierwsza w kolejności wierszy. NO_POST, gdy
## takiej nie ma. `own`: tylko kratka, którą beside_id wiąże z tym budynkiem, a nie z sąsiednim tego rodzaju.
static func section_post(grid: BuildGrid, id: int, own: bool = false) -> Vector2i:
	var r := grid.buildings[id]
	var c := keep_center(grid)
	var best := NO_POST
	var best_d := -1
	var g := r.grow(1)
	for y in range(g.position.y, g.end.y):
		for x in range(g.position.x, g.end.x):
			var p := Vector2i(x, y)
			if not touches_side(r, p) or not post_problem(grid, p).is_empty():
				continue
			var d := (p - c).length_squared()
			if (best_d < 0 or d < best_d) and (not own or beside_id(grid, p, grid.kinds[id]) == id):
				best = p
				best_d = d
	return best


## Miejsce Wypadu przy bramie `id` (#1205): bitwa wiąże oddział stojący na nim właśnie z tą bramą.
static func gate_post(grid: BuildGrid, id: int) -> Vector2i:
	return section_post(grid, id, true)


## Pusty napis, gdy oddział może robić Wypad przez bramę `id` (#1205); inaczej powód po polsku.
static func sortie_problem(grid: BuildGrid, id: int) -> String:
	if grid.levels[id] < 1:
		return Lang.t("Brama w budowie: wskaż gotową")
	if not zone(grid).intersects(grid.buildings[id]):
		return Lang.t("Za daleko od donżonu: najwyżej %d kratek") % radius(grid)
	return Lang.t("Wrota: brak miejsca od środka") if gate_post(grid, id) == NO_POST else ""


## Bramy, przez które można zrobić Wypad (#1205), od najniższego id.
static func sortie_gates(grid: BuildGrid) -> Array[int]:
	var out: Array[int] = []
	for id: int in grid.buildings:
		if grid.kinds[id] == BuildingTypes.Kind.GATE and sortie_problem(grid, id).is_empty():
			out.append(id)
	out.sort()
	return out


## Brama Wypadu z rozkazu `o` albo 0, gdy jeszcze nie jest wskazana.
static func sortie_gate(grid: BuildGrid, o: Order) -> int:
	return beside_id(grid, o.post, BuildingTypes.Kind.GATE) if o.post != NO_POST else 0


## Czy kratka `p` leży poza prostokątem `r` i styka się z nim bokiem (nie po skosie).
static func touches_side(r: Rect2i, p: Vector2i) -> bool:
	if r.has_point(p) or not r.grow(1).has_point(p):
		return false
	return (p.x >= r.position.x and p.x < r.end.x) or (p.y >= r.position.y and p.y < r.end.y)


## Gotowy budynek rodzaju `kind` (poziom ≥ 1) w strefie obrony, z którym wolna kratka `cell` styka się
## bokiem (przy kilku najniższe id), albo 0. Miejsce Gaszenia przy Studni i Wypadu przy bramie (#379).
static func beside_id(grid: BuildGrid, cell: Vector2i, kind: int) -> int:
	if not post_problem(grid, cell).is_empty():
		return 0
	var z := zone(grid)
	var best := 0
	for id: int in grid.buildings:
		if grid.kinds[id] != kind or grid.levels[id] < 1 or not z.intersects(grid.buildings[id]):
			continue
		if touches_side(grid.buildings[id], cell) and (best == 0 or id < best):
			best = id
	return best


# --- Fałszywy ślad (#448, S4) ----------------------------------------------------------------------------

func set_trace(squad_id: int, cell: Vector2i) -> void:
	trace_squad = squad_id
	trace_cell = cell


func clear_trace() -> void:
	trace_squad = 0
	trace_cell = NO_POST


## Pusty napis, gdy oddział `squad_id` klasy `unit_class` może zostawić ślad na kratce `cell`: miejsce jak zwykły
## posterunek tej klasy (wolna kratka strefy albo stanowisko na murze), nie zajęte przez inny oddział; inaczej powód.
func trace_problem(grid: BuildGrid, squad_id: int, unit_class: int, cell: Vector2i) -> String:
	var problem := post_problem(grid, cell)
	if not problem.is_empty() and not wall_task_post(grid, cell, unit_class):
		return problem
	return Lang.t("Tu stoi inny oddział") if _other_squad_at(squad_id, cell) else ""


## Zdejmuje ślad, na którego kratce stanął inny oddział.
func clear_crowded_trace() -> void:
	if trace_squad != 0 and _other_squad_at(trace_squad, trace_cell):
		clear_trace()


func _other_squad_at(squad_id: int, cell: Vector2i) -> bool:
	for id: int in orders:
		if id != squad_id and orders[id].post == cell:
			return true
	return false


# --- Pułapki (#100) -----------------------------------------------------------------------------------

func trap_at(cell: Vector2i) -> Trap:
	return _trap_in(traps, cell)


## Fałszywa pułapka (#448) na kratce `cell` albo null.
func decoy_trap_at(cell: Vector2i) -> Trap:
	return _trap_in(decoy_traps, cell)


static func _trap_in(list: Array[Trap], cell: Vector2i) -> Trap:
	for t in list:
		if t.cell == cell:
			return t
	return null


func add_trap(kind: int, cell: Vector2i) -> Trap:
	return _add_to(traps, kind, cell)


func add_decoy_trap(kind: int, cell: Vector2i) -> Trap:
	return _add_to(decoy_traps, kind, cell)


static func _add_to(list: Array[Trap], kind: int, cell: Vector2i) -> Trap:
	var t := Trap.new()
	t.kind = kind
	t.cell = cell
	list.append(t)
	return t


func remove_trap(cell: Vector2i) -> bool:
	var t := trap_at(cell)
	if t == null:
		return false
	traps.erase(t)
	return true


func remove_decoy_trap(cell: Vector2i) -> bool:
	var t := decoy_trap_at(cell)
	if t == null:
		return false
	decoy_traps.erase(t)
	return true


## Ile fałszywych pułapek mieści zamek `grid` (#448): DECOY_TRAPS_PER_TOWER za każde gotowe Fałszywe stanowisko.
## Tak samo liczy `private.defense_problem`.
static func decoy_limit(grid: BuildGrid) -> int:
	var n := 0
	for id: int in grid.kinds:
		if grid.kinds[id] == BuildingTypes.Kind.DECOY_TOWER and grid.levels[id] >= 1:
			n += 1
	return n * DECOY_TRAPS_PER_TOWER


## Usuwa ostatnio postawione pułapki ponad limit zamku `grid` (#1120: po rozbiórce Warsztatu oblężniczego; #448: fałszywe
## po rozbiórce Fałszywego stanowiska), bo serwer odrzuca zapis z układem ponad limit. Zwraca, ile usunięto.
func trim_traps(grid: BuildGrid) -> int:
	var extra := maxi(0, traps.size() - TrapConfig.limit_for(grid))
	if extra > 0:
		traps.resize(traps.size() - extra)
	var decoys := maxi(0, decoy_traps.size() - decoy_limit(grid))
	if decoys > 0:
		decoy_traps.resize(decoy_traps.size() - decoys)
	return extra + decoys


## Ile pułapek zniknie po rozbiórce budynku rodzaju `kind` (#1120): Warsztat oblężniczy podnosi limit pułapek,
## a Fałszywe stanowisko (#448) daje fałszywe.
func traps_lost_with(grid: BuildGrid, kind: int) -> int:
	if kind == BuildingTypes.Kind.DECOY_TOWER:
		return clampi(decoy_traps.size() - decoy_limit(grid) + DECOY_TRAPS_PER_TOWER, 0, decoy_traps.size())
	if kind != BuildingTypes.Kind.SIEGE_WORKSHOP:
		return 0
	return maxi(0, traps.size() - TrapConfig.limit(grid.manor_level()) - grid.trap_bonus)


## Przepisuje kratki pułapek, także fałszywych (#448), do `grid.trap_cells` (#341): budynek nie stanie na pułapce.
func mark_traps(grid: BuildGrid) -> void:
	grid.trap_cells.clear()
	for t in traps:
		grid.trap_cells[t.cell] = t.kind
	for t in decoy_traps:
		grid.trap_cells[t.cell] = t.kind


## Pusty napis, gdy na kratce `cell` może stanąć pułapka `kind` (strefa, wolna kratka, miejsce według
## TrapConfig.PLACE, bez innej pułapki); inaczej powód po polsku.
func trap_place_problem(grid: BuildGrid, kind: int, cell: Vector2i) -> String:
	var problem := post_problem(grid, cell)
	if not problem.is_empty():
		return problem
	if trap_at(cell) != null or decoy_trap_at(cell) != null:
		return Lang.t("Tu już jest pułapka")
	var keep := keep_center(grid)
	var here := (cell - keep).length_squared()
	match TrapConfig.PLACE[kind]:
		TrapConfig.Place.BEFORE_WALL:
			for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				if wall_post(grid, cell + d) and here > (cell + d - keep).length_squared():
					return ""
			return Lang.t("%s: tuż przed wałem albo ostrokołem, od zewnątrz") % Lang.t(TrapConfig.NAMES[kind])
		TrapConfig.Place.NEAR_WALL:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var n := cell + Vector2i(dx, dy)
					var id := grid.building_at(n) if grid.terrain.in_bounds(n) else 0
					if id != 0 and grid.levels[id] >= 1 and (BuildingTypes.is_wall(grid.kinds[id]) \
							or BuildingTypes.is_tower(grid.kinds[id])):
						return ""
			return Lang.t("%s: przy murze albo wieży") % Lang.t(TrapConfig.NAMES[kind])
		TrapConfig.Place.BEFORE_GATE:
			for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				var n := cell + d
				var id := grid.building_at(n) if grid.terrain.in_bounds(n) else 0
				if id != 0 and grid.kinds[id] == BuildingTypes.Kind.GATE and grid.levels[id] >= 1 \
						and here > (grid.buildings[id].get_center() - keep).length_squared():
					return ""
			return Lang.t("%s: tuż przed bramą, od zewnątrz") % Lang.t(TrapConfig.NAMES[kind])
	return ""


## Pułapki do bitwy na zamku `grid` (#374): tylko te, które ekran Obrona by postawił, czyli spełnione
## wymagania (TrapConfig.requirement_problem z badaniami `research` i epoką `age`) i miejsce
## (trap_place_problem), w kolejności postawienia i najwyżej TrapConfig.limit_for. Kopie: bitwa nie
## zmienia układu, a zapis zostaje bez zmian (np. pułapka przed zburzonym wałem wraca z wałem).
func battle_traps(grid: BuildGrid, research: Research, age: int) -> Array[Trap]:
	var ok := DefensePlan.new()
	var limit := TrapConfig.limit_for(grid)
	for t in traps:
		if ok.traps.size() >= limit:
			break
		if not TrapConfig.requirement_problem(t.kind, grid, research, age).is_empty() \
				or not ok.trap_place_problem(grid, t.kind, t.cell).is_empty():
			continue
		ok.add_trap(t.kind, t.cell).revealed = t.revealed
	return ok.traps


## Układ do zapisu gry i na serwer, w kratkach zapisu (TerrainMap.to_save).
func to_dict() -> Dictionary:
	var ids: Array[int] = []
	for id: int in orders:
		ids.append(id)
	ids.sort()
	var list: Array = []
	for id in ids:
		var o := orders[id]
		var route: Array = []
		for p in o.route:
			var w := TerrainMap.to_save(p)
			route.append([w.x, w.y])
		var post := TerrainMap.to_save(o.post)
		list.append([id, o.task, post.x, post.y, route])
	var trap_list: Array = []
	for t in traps:
		var at := TerrainMap.to_save(t.cell)
		trap_list.append([t.kind, at.x, at.y, 1 if t.revealed else 0])
	var out := {"orders": list, "tower_priority": tower_priority, "traps": trap_list, "commander": commander}
	if not decoy_traps.is_empty():
		out["decoy_traps"] = decoy_traps.map(func(t: Trap) -> Array:
			var at := TerrainMap.to_save(t.cell)
			return [t.kind, at.x, at.y])
	if trace_squad != 0:
		var at := TerrainMap.to_save(trace_cell)
		out["trace"] = [trace_squad, at.x, at.y]
	return out


## Układ z danych zapisu (JSON daje liczby jako float, więc wszystko idzie przez int()). Złe wpisy
## są pomijane. Kratki zapisu zmieniają się na kratki mapy (TerrainMap.from_save).
static func from_dict(d: Dictionary) -> DefensePlan:
	var p := DefensePlan.new()
	for e: Variant in d.get("traps", []) as Array:
		if not e is Array or (e as Array).size() < 3:
			continue
		var a := e as Array
		var kind := int(a[0])
		var cell := TerrainMap.from_save(Vector2i(int(a[1]), int(a[2])))
		if kind < 0 or kind >= TrapConfig.count() or p.trap_at(cell) != null:
			continue
		p.add_trap(kind, cell).revealed = a.size() > 3 and int(a[3]) != 0
	for e: Variant in _entries(d.get("decoy_traps")):
		var cell := TerrainMap.from_save(Vector2i(int(e[1]), int(e[2])))
		if int(e[0]) >= 0 and int(e[0]) < TrapConfig.count() and p.trap_at(cell) == null and p.decoy_trap_at(cell) == null:
			p.add_decoy_trap(int(e[0]), cell)
	for e: Variant in _entries([d.get("trace")]):
		if int(e[0]) > 0 and int(e[1]) >= 0 and int(e[2]) >= 0:
			p.trace_squad = int(e[0])
			p.trace_cell = TerrainMap.from_save(Vector2i(int(e[1]), int(e[2])))
	p.tower_priority = clampi(int(d.get("tower_priority", 0)), 0, TOWER_PRIORITY_NAMES.size() - 1)
	var cmd := Generals._int_of(d.get("commander"), -1)
	p.commander = cmd if cmd >= 0 and cmd < Generals.count() else -1
	for e: Variant in d.get("orders", []) as Array:
		if not e is Array:
			continue
		var a := e as Array
		if a.size() < 4 or int(a[0]) <= 0 or int(a[1]) < 0 or int(a[1]) >= TASK_NAMES.size():
			continue
		var o := p.set_task(int(a[0]), int(a[1]))
		o.post = TerrainMap.from_save(Vector2i(int(a[2]), int(a[3])))
		if o.task == Task.PATROL and a.size() > 4 and a[4] is Array:
			for w: Variant in a[4] as Array:
				if w is Array and (w as Array).size() >= 2 and o.route.size() < MAX_ROUTE:
					o.route.append(TerrainMap.from_save(Vector2i(int((w as Array)[0]), int((w as Array)[1]))))
	return p


## Trójki liczb z listy `raw` zapisu (fałszywe pułapki i ślad, #448); reszta odpada.
static func _entries(raw: Variant) -> Array:
	if not raw is Array:
		return []
	return (raw as Array).filter(func(e: Variant) -> bool:
		return e is Array and (e as Array).size() == 3 \
				and (e as Array).all(func(n: Variant) -> bool: return n is int or n is float))


## Wersja 7 zapisu (#19): same posterunki [id, x, y] → Obrona odcinka.
static func from_v7(d: Dictionary) -> Dictionary:
	var list: Array = []
	for e: Variant in d.get("posts", []) as Array:
		if e is Array and (e as Array).size() >= 3:
			var a := e as Array
			list.append([a[0], Task.HOLD, a[1], a[2], []])
	return {"orders": list, "tower_priority": TowerPriority.NEAREST}
