class_name Battle
extends RefCounted
## Deterministyczna symulacja bitwy (#14): stały krok 30 Hz, tylko liczby całkowite w logice,
## własny RNG z seedem (BattleRng), szukanie drogi przez AStarGrid2D i pełne oddzielenie od
## rysowania (ten obiekt nie zna żadnego węzła sceny). Ten sam zamek, te same armie i ten sam seed
## dają zawsze ten sam przebieg i wynik, co umożliwia powtórki i weryfikację na serwerze.
##
## Atakujący idą do celu (`objective`, w grze donżon, #120), po drodze walczą z obrońcami,
## a umocnienia na drodze burzą. Obrońcy bronią się przy celu i ruszają na wroga, który podejdzie.
## Wieże strzelają do atakujących. Atakujący wygrywa, gdy cel padnie albo gdy jego piechota
## utrzyma się przy celu przez CAPTURE_S sekund bez obrońców w pobliżu (zdobycie). Obrońca wygrywa,
## gdy atakujący zostaną wybici albo minie limit czasu. Zniszczenie innych budynków, także Dworu,
## nie kończy bitwy.

enum Side { ATTACKER, DEFENDER }
enum Winner { NONE = -1, ATTACKER, DEFENDER }
## ATTACKERS_ROUTED: żaden atakujący nie walczy, bo reszta się wycofała (#98).
enum EndReason { NONE, DESTROYED, CAPTURED, ATTACKERS_DEAD, TIME_LIMIT, ATTACKERS_ROUTED }
## Zdarzenia dla efektów bitwy (#101): strzał (od strzelca do celu), uderzenie w budynek, zawalenie, leczenie (#470).
enum Fx { SHOT, HIT, COLLAPSE, HEAL }
## Stan oddziału w liczniku obok generała (squad_tally): na polu, w rezerwie, która jeszcze nie weszła, albo rozbity.
enum SquadState { FIELD, RESERVE, BROKEN }
## Strzelec „wieża” w zdarzeniu SHOT (wieża nie jest jednostką).
const FX_TOWER := -1
## Strzelec w zdarzeniu SHOT: działo w Baszcie artyleryjskiej (#629), kula zamiast strzały.
const FX_GUN := -2
## Strzelec w zdarzeniu SHOT: machikuły (#445), kamień z korony muru.
const FX_STONES := -3
## Strzelec w zdarzeniu SHOT: łucznik na stanowisku ze strzałą zapalającą (O34, ADR 0246).
const FX_FIRE_ARROW := -4
## Brak zagrożenia dla Rezerwy (#106).
const NO_THREAT := Vector2i(-1, -1)

## Siatka szukania wroga (_near_refresh): bok pola w kratkach i o ile podjednostek jednostka może się przesunąć w jednym
## kroku, zanim siatka się unieważni.
const NEAR_CELLS := 4
const NEAR_MARGIN := BattleConfig.SUB
## Pierścień, gdy strona nie ma jednostek (_near_ring).
const NO_RING := 1 << 20
## Zadania obrońcy, które bez wroga w zasięgu wzroku tylko trzymają miejsce (_rest).
const REST_TASKS: Array[int] = [DefensePlan.Task.HOLD, DefensePlan.Task.KEEP, DefensePlan.Task.GARRISON,
		DefensePlan.Task.WALL, DefensePlan.Task.FIELD]


class Fighter:
	extends RefCounted
	var id := 0
	var unit := 0
	var side := 0
	## Pozycja w podjednostkach (kratka × BattleConfig.SUB).
	var x := 0
	var y := 0
	var hp := 0
	var cooldown := 0
	var target := 0  ## id wrogiej jednostki albo 0
	var path: Array[Vector2i] = []
	var path_index := 0
	var repath_in := 0
	## Kratka, do której prowadzi `path` (cel ataku albo wróg).
	var path_goal := Vector2i(-1, -1)
	## Kratka, wokół której obrońca trzyma pozycję.
	var post := Vector2i.ZERO
	## Kratka, na którą jednostka wycofuje się po złamaniu oddziału (#98): miejsce startu atakującego,
	## a dla obrońcy kratka przy donżonie, także gdy jego oddział stał na wysuniętym posterunku (#19).
	var rally := Vector2i.ZERO
	## Stanowisko (#20, #232): id wału, palisady, wieży albo donżonu, na którym jednostka stoi, albo 0.
	var wall := 0
	## Pułapki (#100): ile ticków jednostka jeszcze stoi (Wilczy dół) i ile jeszcze płonie.
	var stun := 0
	var fire := 0
	## Płonie od Wrzącej smoły (#790: płonięcie liczy się do pułapek Mistrza pułapek).
	var pitch_fire := false
	## Numer oddziału po swojej stronie (od 1, w kolejności armii).
	var squad := 0
	## Kopijnik już zaszarżował (szarża działa tylko w pierwszym uderzeniu).
	var charged := false
	## A67 Ostrzenie broni (ADR 0244): setne części obrażeń, które czekają na następne trafienie.
	var edge := 0
	## Dragon zsiadł przy pierwszym strzale i walczy pieszo (#1255, BattleConfig.DISMOUNT_UNITS).
	var dismounted := false
	## Oddział jednostki się złamał i ona wraca na start (#98).
	var retreating := false
	## Plan ataku (#18): ile punktów trasy oddziału jednostka już minęła, ile ticków wspina się
	## po drabinie i czy jest już po drugiej stronie muru.
	var wp := 0
	var climb := 0
	var climbed := false
	## Manewr Wieża oblężnicza (#458, ADR 0049): id Wieży, w której jednostka jedzie (0: nie jedzie; w środku nikt jej
	## nie trafi), i czy wysiadła z rozbitej Wieży (wtedy idzie jak w Szturmie z drabinami).
	var aboard := 0
	var bailed := false
	## Priorytety celów (#756, ADR 0094): id baszty, którą atakujący burzy, bo stanął w jej zasięgu, albo 0.
	## Trzyma się, aż baszta padnie, jednostka się wycofa albo minie KEEP_FIRST_S (ADR 0257).
	var tower := 0
	## Rozstawianie działa epoki VI (#1089): ile ticków działo jeszcze stoi przed strzałem i gdzie stało w ostatnim ticku.
	var deploy := 0
	var stood := Vector2i(-1, -1)
	## Gospodarka i Wytwórcy w polu widzenia (#1195): id budynku, który atakujący burzy, gdy nie ma już wroga
	## w polu widzenia, albo 0. Trzyma się, aż budynek padnie, jednostka się wycofa, zobaczy donżon albo minie
	## KEEP_FIRST_S (ADR 0197).
	var economy := 0
	## Czy jednostka widziała już cel bitwy (donżon): od tej chwili nie bierze Gospodarki ani Wytwórców, także gdy
	## obejście muru odsunie ją od donżonu (ADR 0197).
	var saw_objective := false
	## Mokry proch (#1273): ile ticków jednostka jeszcze nie strzela po fosie wodnej zamku ze Śluzą.
	var wet := 0
	## Salwa oddziału (#1001): krok, od którego nabity strzelec czeka na resztę, i ostatni krok, w którym celował.
	var aim_from := 0
	var aim_last := -1
	## Mina Miniera (#1090): id budynku, pod który ją zakłada (0: jeszcze nie wybrał, -1: nie ma czego wysadzić), i ile
	## górniko-ticków już pracuje.
	var charge := 0
	var fuse := 0
	## Ostatni cel artylerii (artillery_target): budynek albo null, i skąd oraz z jakim zasięgiem był szukany.
	## Budynków nie przybywa, więc z tego samego miejsca wynik zmienia tylko upadek celu.
	var aim: Structure
	var aim_x := -1
	var aim_y := -1
	var aim_range := -1
	## Obrońca odpoczywa na swoim miejscu, póki najbliższe pole siatki z atakującym leży co najmniej tyle pól dalej
	## (_rest); 0: nie odpoczywa.
	var rest_ring := 0

	func cell() -> Vector2i:
		@warning_ignore("integer_division")
		return Vector2i(x / BattleConfig.SUB, y / BattleConfig.SUB)

	func alive() -> bool:
		return hp > 0


## Pułapka w bitwie (#100): rodzaj i kratka z ustawień obrony, czy już zadziałała, do którego ticku
## działa (Kolczatka, Płonące strzały) i kratki, na których działa (Zrzucane kłody, Wrząca smoła).
class TrapState:
	extends RefCounted
	var kind := 0
	var cell := Vector2i.ZERO
	var fired := false
	var until := 0
	var area: Array[Vector2i] = []


class Structure:
	extends RefCounted
	var id := 0
	var kind := 0
	var rect := Rect2i()
	var hp := 0
	var max_hp := 0
	## Poziom budynku narastająco 1–15 (Kopiec, #35: od poziomu zależy premia zasięgu sąsiednich wież;
	## od poziomu 11 mur, baszta i donżon są z kamienia, ADR 0026).
	var level := 0
	## Wytrzymałość z poziomu budynku, przed premiami z badań (#12, O2 liczy się od niej).
	var base_hp := 0
	var cooldown := 0
	## Ile ticków budynek jeszcze płonie (Podpalacz).
	var burning := 0
	## Brona tej bramy już opadła (O7, #443): drugi upadek burzy bramę.
	var portcullis := false
	## Prochownia już wybuchła (#616, ADR 0077): wybuch jest tylko raz.
	var exploded := false
	## Ticki do następnej kuli działa w Baszcie artyleryjskiej (#629), osobno od strzał (`cooldown`).
	var gun_cooldown := 0
	## Czy budynek może strzelać (strzały, obsadzony donżon, działa). Reszta bez ognia nie ma co robić w kroku bitwy.
	var armed := false


var tick := 0
var winner: int = Winner.NONE
var end_reason: int = EndReason.NONE
## Ile ticków z rzędu piechota atakującego trzyma cel bez obrońców w pobliżu.
var capture_ticks := 0
## Morale oddziałów (#98): klucz _squad_key(strona, oddział) → 0..MORALE_MAX.
var morale: Dictionary[int, int] = {}
## Początkowa liczebność oddziałów (ten sam klucz), do straty morale za poległego.
var squad_size: Dictionary[int, int] = {}
var fighters: Array[Fighter] = []
var structures: Dictionary[int, Structure] = {}
var objective := 0
## Ile procent tempa strzelania mają wieże, donżon i łucznicy obrońcy (zbrojownia bez strzał: 50%, #88,
## #504). Ustawia je set_ammo() ze stanu zbrojowni obrońcy na starcie; bitwa strzał nie zużywa.
var arrow_fire_percent := 100
## Ile procent tempa strzelania mają Kusznicy obrońcy (zbrojownia bez bełtów: 50%, #504).
var bolt_fire_percent := 100
## Zbadane technologie stron (#12; klucz Side → {kod: true}), które działają w bitwie: A1 Hartowane
## topory, A2 Łuk kompozytowy, A7 Strzemię, O2 Zaostrzone pale, O3 Fosa z kolcami. Ustawia je
## apply_research() przed startem.
var techs: Dictionary[int, Dictionary] = {Side.ATTACKER: {}, Side.DEFENDER: {}}
## Ustawienia obrony (#19, #20): zadanie oddziału obrońcy (klucz: numer oddziału), punkty patrolu
## (kratki, na których da się stanąć) i priorytet celów wież (DefensePlan.TowerPriority).
var defence: Dictionary[int, DefensePlan.Order] = {}
## Garnizon Dworu (#81): numery oddziałów obrońcy z premią wytrzymałości (DefensePlan.battle_garrison).
var garrison: Dictionary[int, bool] = {}
var tower_priority := 0
var _patrol: Dictionary[int, Array] = {}
## Wypad konnicy (#20): brama oddziału (klucz: numer oddziału obrońcy) i oddziały, które już wyszły.
var _sortie_gate: Dictionary[int, int] = {}
var _sortie_out: Dictionary[int, bool] = {}
## Na machiny (#692): klucz oddziału (_squad_key) → id ściganego wroga (0: brak) i tick następnego wyboru celu.
var _hunt_prey: Dictionary[int, int] = {}
var _hunt_pick_at: Dictionary[int, int] = {}
## Harcownik (#817, ADR 0113): kratka odskoku jednostki (id → kratka) i krok, od którego wolno odskoczyć znowu.
## Rajtar (#965, ADR 0205) trzyma tu kratkę karakolu i krok, w którym karakol się kończy.
var _jump_to: Dictionary[int, Vector2i] = {}
var _jump_ready: Dictionary[int, int] = {}
## Oddziały dziedzictwa obrońcy poza pierwszym (#817, UnitTypes.MAX_LEGACY_SQUADS): stoją i nie walczą.
var _idle_legacy: Dictionary[int, bool] = {}
## Pułapki obrońcy (#100) w kolejności z ustawień obrony.
var traps: Array[TrapState] = []
## Fosa sucha obrońcy (#35): kratka → poziom fosy. Fosa nie jest budynkiem bitwy (structures): nie
## blokuje drogi i nie da się jej zburzyć, tylko spowalnia atakujących, a z O3 ich rani.
var moat: Dictionary[Vector2i, int] = {}
## Fosa wodna obrońcy (#446, ADR 0037): kratka → poziom. Jak sucha nie jest budynkiem bitwy, ale atakujący idzie
## po niej wpław (WATER_MOAT_SPEED_PERCENT) i dostaje więcej od strzał i kul (exposed_damage), Taran atakującego jej nie
## przejedzie, a kolców O3 w niej nie ma.
var water_moat: Dictionary[Vector2i, int] = {}
## Częstokół obrońcy (#390, O4, ADR 0092): kratka → poziom. Jak fosa nie jest budynkiem bitwy i nie blokuje drogi,
## ale rani i spowalnia tylko konnicę atakującego (UnitClass.FAST).
var stakes: Dictionary[Vector2i, int] = {}
## Stok obrońcy (#1085, O20, ADR 0180): kratka → poziom. Jak fosa nie jest budynkiem bitwy i nie blokuje drogi. Kula nad nim
## rykoszetuje (ricochet), a atakujący na nim dostaje więcej od strzał i kul obrońcy (exposed_damage).
var glacis: Dictionary[Vector2i, int] = {}
## Droga kryta obrońcy (#1257, O16, ADR 0210): kratka → poziom. Jak fosa nie jest budynkiem bitwy i nie blokuje drogi.
## Osłania od strzał strzelców obrońcy, którzy na niej stoją (covered_way_damage); atakującemu nic nie daje.
var covered_way: Dictionary[Vector2i, int] = {}
## Oddziały z Drogi krytej, do których podszedł wróg przy zadaniu Odwrót do donżonu (_check_covered_way): true, gdy się
## wycofują, false, gdy nie mają którędy i walczą dalej. Wchodzi do skrótu stanu.
var _withdrawn: Dictionary[int, bool] = {}
## Śluza obrońcy (#1273, ADR 0196): id budynku bitwy albo 0. Stoi jedna na zamek, a moczy proch na całej fosie wodnej (_soak).
var sluice := 0
## Obrażenia kuli z działa obrońcy (_gun_act): z epoki jego Dworu (ADR 0248), stałe przez całą bitwę.
var tower_gun_attack := BattleConfig.TOWER_GUN_ATTACK
## Barbakan obrońcy (#615, ADR 0200): id budynku bitwy → id Bramy bitwy, przed którą stoi (BuildGrid.barbican_gate). Taran
## rozbija go przed tą bramą (_ram_act), a konnica obrońcy jedzie przez niego jak przez bramę (_walk).
var _barbican_gate: Dictionary[int, int] = {}
## Szyja (#615): kratki zburzonego Barbakanu → id jego Bramy. Atakujący idzie po nich wolniej i co sekundę traci HP, póki
## brama stoi (_in_neck). Wchodzi do skrótu stanu.
var neck: Dictionary[Vector2i, int] = {}
## Osłona Rawelinu (#1256, ADR 0207): id Muru, Bramy albo baszty obrońcy → id Rawelinów, które ją osłaniają (ravelin_covers).
## Liczona raz przy starcie; czy Rawelin stoi, mówi jego HP, które już jest w skrócie stanu.
var _ravelin_cover: Dictionary[int, Array] = {}
## Kładki Cieśli (#105, ADR 0046): kratki fosy (suchej albo wodnej), na których atakujący już nie zwalnia, a kolce O3
## nie ranią. Postęp budowy: kratka → ile ticków już pracowano (raz na tick, ilu by Cieśli nie było) i tick
## ostatniej pracy. Wszystko wchodzi do skrótu stanu.
var bridges: Dictionary[Vector2i, bool] = {}
var _bridge_work: Dictionary[Vector2i, int] = {}
var _bridge_tick: Dictionary[Vector2i, int] = {}
## Kratki suchej fosy zasypane przez Kopacza (#1343, ADR 0234): dla atakującego to zwykły teren, także dla machin.
var filled: Dictionary[Vector2i, bool] = {}
## Kratka fosy, do której pomocnik (id jednostki) poszedł budować albo zasypywać (_moat_job).
var _moat_jobs: Dictionary[int, Vector2i] = {}
## Mosty Pontoniera (#1090, ADR 0235): kratki Fosy zalewowej, które dla atakującego są zwykłym terenem, także dla machin, i postęp
## budowy (kratka → ile ticków pracowano, raz na tick, i tick ostatniej pracy).
var pontoons: Dictionary[Vector2i, bool] = {}
var _pontoon_work: Dictionary[Vector2i, int] = {}
var _pontoon_tick: Dictionary[Vector2i, int] = {}
## Pontonierzy: oddział → Pontonier, który przy nim idzie (_find_helpers).
var _pontoneers: Dictionary[int, Fighter] = {}
## Oddziały ataku, które są pomocnikami (#1343, AttackPlan.helper_at), i Koty: oddział → Kot, który przy nim idzie.
## Liczone przy pierwszym użyciu, bo skład się w bitwie nie zmienia.
var _helper_squads: Dictionary[int, bool] = {}
var _mantlets: Dictionary[int, Fighter] = {}
var _helpers_ready := false
## Przeszkody bez wytrzymałości (#408, BuildingTypes.is_obstacle: Targ): kratki, na które nikt nie wejdzie.
## Nie są budynkami bitwy (structures), więc nie są celem, nie da się ich zburzyć i nie wchodzą do skrótu stanu.
var obstacles: Dictionary[Vector2i, bool] = {}
## Gaszenie pożarów (#35): Studnia oddziału obrońcy (klucz: numer oddziału) albo 0.
var _fire_well: Dictionary[int, int] = {}
## Kopce przy wieżach (#35): id wieży drewnianej albo donżonu → id Kopców, które stykają się z nią bokiem.
var _mounds_by: Dictionary[int, Array] = {}

var _terrain: TerrainMap
var _cells: PackedInt32Array
var _astar := AStarGrid2D.new()
## Drogi Tarana: tylko do bram, inne budynki i Fosa wodna (#446) są dla niego nieprzechodnie.
var _ram_astar := AStarGrid2D.new()
## Drogi konnicy obrońcy (Wypad #20, konnica w polu): jak drogi Tarana, ale przez własną Fosę wodną (ADR 0037).
var _rider_astar := AStarGrid2D.new()
## Drogi wycofania (#98): każdy żywy budynek jest nieprzechodni, więc wycofany oddział omija mury
## i wraca przez bramy wyłomów, zamiast stać w murze.
var _retreat_astar := AStarGrid2D.new()
## Drogi Tarana i Wieży oblężniczej z Pontonierem (#1090): jak drogi Tarana, ale przez fosę wodną, z ceną budowy mostu. Null,
## póki nikt ich nie potrzebuje (_machine_grid).
var _pontoon_astar: AStarGrid2D
## Spójne obszary siatek dróg (_areas_of): liczone przy pierwszym użyciu, a zburzony budynek je łączy (_destroy).
var _areas: Dictionary[AStarGrid2D, PathAreas] = {}
## Siatka szukania wroga (_enemy_for): żywe jednostki z początku kroku w polach NEAR_CELLS × NEAR_CELLS kratek, osobno
## dla stron, i prostokąt zajętych pól strony. Nieaktualna po przeskoku jednostki (_put; jadących w Wieży
## oblężniczej nikt nie szuka, więc ich jazda jej nie zmienia); poza krokiem (testy, widok)
## liczy się przy każdym pytaniu. Nie należy do stanu bitwy: wynik jest ten sam co przy przejrzeniu wszystkich.
var _near: Array = []
var _near_width := 0
var _near_area: Array[Rect2i] = [Rect2i(), Rect2i()]
## Zajęte pola strony i pierścień, w którym leży najbliższe z nich, licząc od danego pola (indeks jak w _near; -1: nie
## policzone, _near_ring). Bez wroga w pobliżu nikt nie przegląda pustych pól.
var _near_used: Array[Array] = [[], []]
var _near_rings := PackedInt32Array()
## Żywe jednostki stron z początku kroku, w kolejności jednostek.
var _live: Array = [[], []]
var _near_stale := true
var _stepping := false
## Salwa oddziału (#1001): strzelcy celujący w tym kroku jako pary [strzelec, cel], osobno dla oddziałów (_squad_key).
## Pusta poza krokiem.
var _aiming: Dictionary[int, Array] = {}
var _rng: BattleRng
var _next_id := 1
## Czy zapisywać zdarzenia dla efektów (#101). Włącza je tylko widok; symulacja ich nie czyta
## i nie liczy w sumie kontrolnej, więc efekty nie zmieniają przebiegu. Bez widoku lista nie rośnie.
var record_fx := false
## Plan ataku (#18) albo null: wtedy każdy oddział atakującego idzie jak w Szturmie frontalnym na cel.
var plan: AttackPlan
## Stan rozkazów oddziałów (klucz _squad_key): wystartował, wykonał zadanie (sygnał dla Start.AFTER_SQUAD),
## wycofuje się z rozkazu, polegli, trasa (punkty), budynek-cel manewru i punkt ostrzału (Ostrzał).
var _sq_started: Dictionary[int, bool] = {}
var _sq_done: Dictionary[int, bool] = {}
var _sq_retreat: Dictionary[int, bool] = {}
## Karczma (#525, ADR 0242): ile ticków załoga walczy po załamaniu morale (0 bez Karczmy) i tick, w którym kończy się
## odwaga oddziału. Wpis zostaje do końca bitwy, więc oddział dostaje odwagę raz.
var courage_ticks := 0
var _courage: Dictionary[int, int] = {}
## Tick pierwszego trafienia oddziału z premią Taktyka (#1265); pusty bez tego perka.
var _sq_first_hit: Dictionary[int, int] = {}
var _sq_dead: Dictionary[int, int] = {}
var _sq_route: Dictionary[int, Array] = {}
var _sq_goal: Dictionary[int, int] = {}
## Baszty bitwy po id rosnąco (_list_towers, #756), ich punkty strzału (structure_origin) i największy zasięg którejkolwiek.
var _towers: Array[Structure] = []
var _tower_at: Array[Vector2i] = []
var _towers_reach := 0
var _towers_listed := false
## Budynki Gospodarki i Wytwórców po id rosnąco (_economy_list, #1195).
var _economy: TargetList
## Odcinki muru, bramy i drewno do szukania najbliższego (_nearest_wall, _nearest_gate, _nearest_wood), spisane raz.
var _walls: TargetList
var _gates: TargetList
var _wood: TargetList
## Budynki, w które machina danego rodzaju strzela najpierw (_artillery_wants): rodzaj → lista w kolejności budynków.
var _aim_lists: Dictionary[int, TargetList] = {}
## Zasięgi (_full_range) według strony i rodzaju, -1: nie policzony. Puste po zmianie badań albo generała.
var _ranges := PackedInt32Array()
## Jednostki po id, żeby cel nie wymagał przeglądania wszystkich (_fighter_by_id).
var _by_id: Dictionary[int, Fighter] = {}
## Ostrzał: jedna kratka postoju na oddział (ustalana raz); stąd oddział strzela, bez dalszego marszu.
var _sq_fire: Dictionary[int, Vector2i] = {}
## Fałszywy atak (#106): tick, w którym oddział doszedł pod swój odcinek (od niego liczy się FEINT_S).
var _sq_feint: Dictionary[int, int] = {}
## Wieża oblężnicza (#458): id Wieży → tick, od którego może z niej wysiąść następny piechur (od dotknięcia muru).
var _tower_next: Dictionary[int, int] = {}
## Podkop (#460): id odcinka muru → ile ticków górnicy już pod nim kopią (suma po górnikach; Cieśla tego nie cofa).
var mine_work: Dictionary[int, int] = {}
## Kontrminy (#1263): id odcinka → ile górniko-ticków załoga już kopie pod jego podkop, i odcinki, pod którymi podkop
## zniszczono (nikt ich już nie podkopie).
var countermine_work: Dictionary[int, int] = {}
var countermined: Dictionary[int, bool] = {}
## Osłona (#106): numer osłanianego oddziału atakującego → numery oddziałów, które go osłaniają (z planu).
var _covers: Dictionary[int, Array] = {}
## Pierwsza jednostka każdego oddziału (klucz _squad_key), do tempa marszu Osłony (oddział ma jeden rodzaj).
var _sq_first: Dictionary[int, Fighter] = {}
## Żywi w oddziale (klucz _squad_key), liczeni raz na tick (_alive_in), i tick tego liczenia.
var _sq_alive: Dictionary[int, int] = {}
var _sq_alive_tick := -1
## Rezerwa (#106): czy obrońca ma oddział z Rezerwą, bieżące zagrożenie (kratka, do której Rezerwa idzie;
## NO_THREAT bez zagrożenia) i tick ostatniego szukania.
var _has_reserve := false
var _threat := NO_THREAT
var _threat_tick := -1
## Odwrót do donżonu (#106): czy obrońca ma oddział z Odwrotem, czy mury już upadły (pierwszy wyłom albo
## atakujący wewnątrz murów; zostaje do końca bitwy), kratki wewnątrz murów (1: nieosiągalna z wejścia
## atakującego bez przejścia przez umocnienia) i kratka pod donżonem każdego wycofanego (id jednostki).
var _has_retreat := false
var _walls_fallen := false
var _inside := PackedByteArray()
## Czy _inside jest już policzone (Odwrót do donżonu albo machina z BattleConfig.INSIDE_ARTILLERY w armii, _ensure_inside).
var _inside_ready := false
var _fallback: Dictionary[int, Vector2i] = {}
## Generałowie (#31): strona → generał (kopia z Generals). Generał nie stoi na siatce: dowodzi całą
## stroną, a jego perki działają na wszystkie jej oddziały. Strona bez wpisu walczy bez generała.
var generals: Dictionary[int, Generals.General] = {}
## Perki władców (#32, #308): strona → stan perka RulerPerks.Perk. Obrońca dostaje perk z siatki zamku (BuildGrid.ruler_perk)
## w create_squads, atakujący przez set_ruler_perk. Perki ataku działają tylko u atakującego, a obrony
## tylko u obrońcy.
var ruler_perks: Dictionary[int, int] = {}
## Władcy z perkiem wrodzonym (#872, #1213, #1353, Rulers.has_innate): strona → identyfikator. Obrońca dostaje władcę z siatki
## zamku (BuildGrid.ruler) w create_squads, atakujący przez set_ruler. Starosta i Komes działają w obronie, Wódz w ataku,
## Jarl przyspiesza atak i osłabia własne mury, Mieszko wzmacnia piechotę obrony i obniża morale ataku, a Konung
## i Jan działają po obu stronach. Ieyasu w ataku obniża morale załogi (Rulers.garrison_morale).
var rulers: Dictionary[int, String] = {}
## Doktryny zamków (#107, CastleDoctrine.Doctrine): strona → doktryna. Obrońca dostaje ją z siatki zamku
## (BuildGrid.doctrine) w create_squads, atakujący przez set_doctrine. Rycerska działa tylko u atakującego,
## a Murów tylko u obrońcy.
var doctrines: Dictionary[int, int] = {}
var _spawn := Vector2i.ZERO
## Drugi start (#834, set_plan): kratka wejścia parzystych fal (ADR 0171) albo AttackSide.NONE.
var _spawn2 := AttackSide.NONE
## Fale ataku (#691, ADR 0070, set_waves): liczba oddziałów 1. fali (0: bez rezerw, stary przebieg).
## Oddziały za 1. falą to rezerwy w kolejności armii.
var front := 0
## Wielkości fal przy 3 i 4 falach (ADR 0172, AttackPlan.sizes_ok); puste: najwyżej dwie fale.
var _wave_sizes: Array[int] = []
## Jednostki rezerw, które jeszcze nie weszły (oddział → jednostki), także oddziały ponad pułap fal (nie wejdą).
var _waiting: Dictionary[int, Array] = {}
## Kolejka oddziałów rezerwy, które wejdą, gdy zwolni się miejsce.
var _queue: Array[int] = []
## Oddziały na polu, które jeszcze zajmują miejsce (każde zwalnia się raz).
var _field: Dictionary[int, bool] = {}
## Ticki wejścia następnej rezerwy, rosnąco (jedno na każde zwolnione miejsce).
var _entries: Array[int] = []
## Rozkazy rezerw, które weszły (oddział → rozkaz, _reserve_order): własne z planu albo wyprowadzone z 1. fali.
var _reserve_orders: Dictionary[int, AttackPlan.Order] = {}
## Tick wejścia oddziału rezerwy (ADR 0176); oddziałów, które stoją na polu od początku, tu nie ma.
var _entered: Dictionary[int, int] = {}
var _waves_ready := false
## Dobosze (#1091, ADR 0230): oddziały ataku w aurze bębna w tym kroku i te, które zaczęły uciekać. Uciekającym bęben już nie
## pomaga, więc nie wracają do bitwy i nie uciekają od nowa. Puste bez Doboszów w armii.
var _drummed: Dictionary[int, bool] = {}
var _drum_lost: Dictionary[int, bool] = {}
## Zdarzenie: [tick, Fx, jednostka albo FX_TOWER, x0, y0, x1, y1]. SHOT i HIT w podjednostkach
## (HIT: x1, y1 to punkt trafienia), COLLAPSE w kratkach (pozycja i rozmiar budynku).
var _fx: Array[PackedInt32Array] = []


## Bitwa na zamku z `grid`. `attackers` i `defenders`: {UnitTypes.Unit: liczba}; każdy rodzaj staje
## jako jeden oddział (w kolejności rodzajów). Atakujący stają przy kratce `spawn`, obrońcy wokół celu.
static func create(grid: BuildGrid, objective_id: int, attackers: Dictionary, defenders: Dictionary, spawn: Vector2i,
		seed_value: int) -> Battle:
	return create_squads(grid, objective_id, _dict_to_squads(attackers), _dict_to_squads(defenders), spawn, seed_value)


## {rodzaj: liczba} jako lista oddziałów [rodzaj, liczba] w kolejności rodzajów (niezależnie od
## kolejności kluczy słownika).
static func _dict_to_squads(army: Dictionary) -> Array:
	var units: Array[int] = []
	for unit: int in army:
		units.append(unit)
	units.sort()
	var out: Array = []
	for unit in units:
		if int(army[unit]) > 0:
			out.append([unit, int(army[unit])])
	return out


## Bitwa z oddziałami (#89, #15): `attackers` i `defenders` to listy oddziałów [rodzaj, liczba]
## (np. z Recruitment.battle_squads()), w kolejności ustawienia. `defender_orders` (#19, #20): zadanie
## każdego oddziału obrońcy w tej samej kolejności (DefensePlan.battle_orders); oddział staje na
## miejscu swojego zadania, a bez zadania (null, miejsce poza mapą albo poza listą) przy celu.
static func create_squads(grid: BuildGrid, objective_id: int, attackers: Array, defenders: Array, spawn: Vector2i,
		seed_value: int, defender_orders: Array[DefensePlan.Order] = []) -> Battle:
	var b := Battle.new()
	b._rng = BattleRng.new(seed_value)
	b._terrain = grid.terrain
	b._cells = grid.cells.duplicate()
	b.objective = objective_id
	b.courage_ticks = BattleConfig.tavern_courage_ticks(grid)
	if RulerPerks.is_known(grid.ruler_perk):
		b.ruler_perks[Side.DEFENDER] = grid.ruler_perk
	if Rulers.has_innate(grid.ruler):
		b.rulers[Side.DEFENDER] = grid.ruler
	var steward := RulerPerks.steward_hp_percent(b.ruler_perk(Side.DEFENDER))
	var fort := RulerPerks.fort_hp_percent(b.ruler_perk(Side.DEFENDER))
	if CastleDoctrine.is_known(grid.doctrine):
		b.doctrines[Side.DEFENDER] = grid.doctrine
	var walls := b.doctrine(Side.DEFENDER) == CastleDoctrine.Doctrine.WALLS
	for id: int in grid.buildings:
		if grid.levels[id] < 1:
			continue  # plac budowy nie broni się
		if BuildingTypes.is_decoration(grid.kinds[id]):
			# Trofeum sezonu (#822, ADR 0109): jak pusta kratka, przechodnie i nie jest celem
			for y in range(grid.buildings[id].position.y, grid.buildings[id].end.y):
				for x in range(grid.buildings[id].position.x, grid.buildings[id].end.x):
					b._cells[y * grid.terrain.size + x] = 0
			continue
		if BuildingTypes.is_passable(grid.kinds[id]):
			# fosa (#35, #446) to rów, Częstokół (#390) pale, Stok (#1085) nasyp, a Droga kryta (#1257) ścieżka: kratka jest wolna dla drogi i działa
			# na tego, kto na niej stoi
			var wet := grid.kinds[id] == BuildingTypes.Kind.WATER_MOAT
			var stake := grid.kinds[id] == BuildingTypes.Kind.STAKES
			var slope := grid.kinds[id] == BuildingTypes.Kind.GLACIS
			var covered := grid.kinds[id] == BuildingTypes.Kind.COVERED_WAY
			for y in range(grid.buildings[id].position.y, grid.buildings[id].end.y):
				for x in range(grid.buildings[id].position.x, grid.buildings[id].end.x):
					if wet:
						b.water_moat[Vector2i(x, y)] = grid.levels[id]
					elif stake:
						b.stakes[Vector2i(x, y)] = grid.levels[id]
					elif slope:
						b.glacis[Vector2i(x, y)] = grid.levels[id]
					elif covered:
						b.covered_way[Vector2i(x, y)] = grid.levels[id]
					else:
						b.moat[Vector2i(x, y)] = grid.levels[id]
					b._cells[y * grid.terrain.size + x] = 0
			continue
		if BuildingTypes.is_obstacle(grid.kinds[id]):
			# Targ (#408): ściana bez wytrzymałości, jak woda dla szukania drogi
			for y in range(grid.buildings[id].position.y, grid.buildings[id].end.y):
				for x in range(grid.buildings[id].position.x, grid.buildings[id].end.x):
					b.obstacles[Vector2i(x, y)] = true
					b._cells[y * grid.terrain.size + x] = 0
			continue
		var s := Structure.new()
		s.id = id
		s.kind = grid.kinds[id]
		s.rect = grid.buildings[id]
		s.level = grid.levels[id]
		s.max_hp = BattleConfig.building_hp(s.kind, grid.levels[id])
		if steward != 100:
			@warning_ignore("integer_division")
			s.max_hp = s.max_hp * steward / 100  # Gospodarz grodu (#32, #308): +10% albo +15%
		if fort != 100 and fortification(s.kind):
			@warning_ignore("integer_division")
			s.max_hp = s.max_hp * fort / 100  # Mistrz fortyfikacji (#47): umocnienia jeszcze +10%
		if walls and CastleDoctrine.walls_bonus(s.kind):
			@warning_ignore("integer_division")
			s.max_hp = s.max_hp * CastleDoctrine.WALLS_HP_PERCENT / 100  # doktryna Murów (#107): +15%
		s.max_hp = Rulers.wall_hp(s.max_hp, s.kind, b.ruler_of(Side.DEFENDER))  # mury i brama: Jarl (#1213) -10%, von Jungingen (#1430) +10%
		s.base_hp = s.max_hp
		s.hp = s.max_hp
		s.armed = shoots_arrows(s.kind) or s.kind == BuildingTypes.Kind.KEEP or artillery_tower(s.kind, s.level)
		b.structures[id] = s
		if s.kind == BuildingTypes.Kind.SLUICE:
			b.sluice = id
		if s.kind == BuildingTypes.Kind.MANOR:
			b.tower_gun_attack = int(BattleConfig.TOWER_GUN_ATTACK_BY_AGE.get(Ages.of_level(s.level), BattleConfig.TOWER_GUN_ATTACK))
	for id: int in b.structures:
		if b.structures[id].kind == BuildingTypes.Kind.BARBICAN:
			var gate := grid.barbican_gate(b.structures[id].rect)
			if b.structures.has(gate):
				b._barbican_gate[id] = gate
	b._link_ravelins()
	b._link_mounds()
	b._setup_astar()
	b._spawn = spawn
	b._spawn_squads(attackers, Side.ATTACKER, spawn)
	var center := grid.buildings[objective_id].get_center() if grid.buildings.has(objective_id) else Vector2i(spawn)
	var home := Vector2i(center) + Vector2i(0, 2)
	var anchors: Array[Vector2i] = []
	var legacy := 0
	for i in defenders.size():
		if UnitTypes.is_legacy(int((defenders[i] as Array)[0])):
			if legacy >= UnitTypes.MAX_LEGACY_SQUADS:
				b._idle_legacy[i + 1] = true  # w obronie walczy tylko pierwszy oddział dziedzictwa (#817)
			legacy += 1
		var o: DefensePlan.Order = defender_orders[i] if i < defender_orders.size() else null
		if o != null and o.task == DefensePlan.Task.GARRISON:
			b.garrison[i + 1] = true  # garnizon Dworu (#81): przy donżonie, z premią wytrzymałości
			anchors.append(home)
			continue
		if o != null and o.task == DefensePlan.Task.RESERVE:
			anchors.append(home)  # Rezerwa (#106): czeka przy donżonie, a jej miejsce wyznacza zagrożenie
			b.defence[i + 1] = o
			b._has_reserve = true
			continue
		if o == null or not b._terrain.in_bounds(o.post):
			anchors.append(home)
			continue
		if o.task == DefensePlan.Task.RETREAT:
			b._has_retreat = true
		anchors.append(o.post)
		b.defence[i + 1] = o
		var points: Array = []
		for p in o.patrol_points():
			points.append(b._walkable_near(p))
		b._patrol[i + 1] = points
		if o.task == DefensePlan.Task.SORTIE:
			b._sortie_gate[i + 1] = b._beside(o.post, BuildingTypes.Kind.GATE)
		if o.task == DefensePlan.Task.FIREFIGHT:
			b._fire_well[i + 1] = b._beside(o.post, BuildingTypes.Kind.WELL)
	b._spawn_squads(defenders, Side.DEFENDER, home, anchors)
	if b._has_retreat:
		b._ensure_inside()
	var beloved := RulerPerks.beloved_morale(b.ruler_perk(Side.DEFENDER))
	if beloved > 0:
		b.add_side_morale(Side.DEFENDER, beloved)  # Ukochany władca (#32, #308): +10 albo +15 morale załogi
	var innate := Rulers.defense_morale(b.ruler_of(Side.DEFENDER))
	if innate != 0:
		b.add_side_morale(Side.DEFENDER, innate)  # Starosta (#872): -10 morale załogi
	var feared := Rulers.enemy_morale(b.ruler_of(Side.DEFENDER))
	if feared != 0:
		b.add_side_morale(Side.ATTACKER, feared)  # Saladyn (#1408): -10 morale oddziałów ataku
	return b


## Bitwa o donżon zamku z `grid` (#120): cel to Wieża grodowa.
## `research` obrońcy i Kapliczka z `grid` dają premie morale załogi (U1, U3, #98, #391); każda bitwa z gry ma iść
## przez tę fabrykę, żeby premii nie zgubić.
static func for_castle(grid: BuildGrid, attackers: Dictionary, defenders: Dictionary, spawn: Vector2i,
		seed_value: int, research: Research = null) -> Battle:
	var b := create(grid, grid.keep_id(), attackers, defenders, spawn, seed_value)
	b.add_side_morale(Side.DEFENDER, BattleConfig.defender_morale_bonus(research, grid))
	return b


## for_castle z oddziałami [rodzaj, liczba] (fale PvE #16 i armia z rekrutacji).
## `defender_orders` i `tower_priority`: ustawienia obrony (#19, #20), jak w create_squads.
static func for_castle_squads(grid: BuildGrid, attackers: Array, defenders: Array, spawn: Vector2i,
		seed_value: int, research: Research = null, defender_orders: Array[DefensePlan.Order] = [],
		tower_priority: int = DefensePlan.TowerPriority.NEAREST) -> Battle:
	var b := create_squads(grid, grid.keep_id(), attackers, defenders, spawn, seed_value, defender_orders)
	b.tower_priority = tower_priority
	b.add_side_morale(Side.DEFENDER, BattleConfig.defender_morale_bonus(research, grid))
	return b


## Technologie strony `side` z badań gracza (#12). Wołać przed pierwszym krokiem bitwy: O2 Zaostrzone
## pale od razu wzmacnia palisady obrońcy. Bez wywołania strona walczy bez premii z badań.
func apply_research(side: int, research: Research) -> void:
	var known: Dictionary = {}
	var had_column := has_tech(side, "A19")
	var had_banners := has_tech(side, "U8")
	if research != null:
		for code: String in battle_tech_codes():
			if research.is_done(code):
				known[code] = research.level(code)
	var armor := tech_level(side, BattleConfig.ARMOR_TECH)
	techs[side] = known
	_ranges.clear()
	if tech_level(side, BattleConfig.ARMOR_TECH) != armor:
		# A68 (ADR 0244): żołnierze stoją już na polu, więc dostają nową pełną wytrzymałość
		for f in fighters:
			if f.side == side and f.alive() and BattleConfig.is_soldier(f.unit):
				f.hp = max_hp_of(f)
	if side == Side.DEFENDER:
		_fortify()
		return
	if has_tech(side, "A19") and not had_column:
		for squad in _assault_squads(side):
			add_squad_morale(side, squad, BattleConfig.MORALE_A19_ASSAULT)
	if has_tech(side, "U8") and not had_banners:
		add_side_morale(side, BattleConfig.MORALE_U8_ATTACKERS)  # Chorągwie (#609): +10 morale oddziałów ataku


## Oddziały strony `side` złożone tylko z piechoty lekkiej i ciężkiej (A19 Kolumna szturmowa, #1087).
func _assault_squads(side: int) -> Array[int]:
	var out: Array[int] = []
	var mixed: Dictionary[int, bool] = {}
	for f in fighters:
		if f.side != side:
			continue
		if not _infantry(f.unit):
			mixed[f.squad] = true
		elif not out.has(f.squad):
			out.append(f.squad)
	return out.filter(func(squad: int) -> bool: return not mixed.has(squad))


## Wytrzymałość umocnień obrońcy przed startem bitwy: palisada z O2 Zaostrzone pale (#12), a wał,
## palisada i Kopiec z komendantem Budowniczym kopców (#31), a baszta przy Kopcu i Kopiec ze Strażnikiem motte
## (#600), a wał, palisada, Pomost, brama i baszty z Kasztelanem (#789), a brama ze Strażnikiem bramy (#826), a budynki
## poza umocnieniami i Kopcem z perkiem Mocne domy (#1184), a Barbakan i brama ze Starostą barbakanu (#111), a Bastion
## i Rawelin z Obrońcą bastionu (#114). Zawsze od
## bazowej wytrzymałości, więc ponowne wywołanie nie mnoży premii drugi raz (review #187).
func _fortify() -> void:
	var mounds := general_is(Side.DEFENDER, Generals.Kind.MOUND_BUILDER)
	var motte := general_is(Side.DEFENDER, Generals.Kind.MOTTE_WARDEN)
	var castellan := general_is(Side.DEFENDER, Generals.Kind.CASTELLAN)
	var warden := general_is(Side.DEFENDER, Generals.Kind.GATE_WARDEN)
	var barbican_warden := general_is(Side.DEFENDER, Generals.Kind.BARBICAN_WARDEN)
	var bastion_defender := general_is(Side.DEFENDER, Generals.Kind.BASTION_DEFENDER)
	var houses := general_perk(Side.DEFENDER, Generals.Perk.STRONG_HOUSES)
	for id: int in structures:
		var st := structures[id]
		var motte_part := motte and is_motte(st)
		var castellan_part := castellan and fortification(st.kind)
		var gate_part := warden and st.kind == BuildingTypes.Kind.GATE
		var barbican_part := barbican_warden and (st.kind == BuildingTypes.Kind.GATE or st.kind == BuildingTypes.Kind.BARBICAN)
		var bastion_part := bastion_defender and (st.kind == BuildingTypes.Kind.BASTION or st.kind == BuildingTypes.Kind.RAVELIN)
		var house_part := houses and not fortification(st.kind) and st.kind != BuildingTypes.Kind.MOUND
		if not (BuildingTypes.is_wall_line(st.kind) or st.kind == BuildingTypes.Kind.MOUND or motte_part or castellan_part
				or gate_part or house_part or barbican_part or bastion_part):
			continue
		st.max_hp = st.base_hp
		if house_part:
			@warning_ignore("integer_division")
			st.max_hp = st.max_hp * Generals.STRONG_HOUSES_HP_PERCENT / 100
		if gate_part:
			@warning_ignore("integer_division")
			st.max_hp = st.max_hp * Generals.GATE_WARDEN_HP_PERCENT / 100
		if barbican_part:
			@warning_ignore("integer_division")
			st.max_hp = st.max_hp * Generals.BARBICAN_WARDEN_HP_PERCENT / 100
		if bastion_part:
			@warning_ignore("integer_division")
			st.max_hp = st.max_hp * Generals.BASTION_DEFENDER_HP_PERCENT / 100
		if castellan_part:
			@warning_ignore("integer_division")
			st.max_hp = st.max_hp * Generals.CASTELLAN_HP_PERCENT / 100
		if motte_part:
			@warning_ignore("integer_division")
			st.max_hp = st.max_hp * Generals.MOTTE_HP_PERCENT / 100
		if st.kind == BuildingTypes.Kind.PALISADE and has_tech(Side.DEFENDER, "O2"):
			@warning_ignore("integer_division")
			st.max_hp = st.max_hp * BattleConfig.O2_PALISADE_HP_PERCENT / 100
		if mounds:
			@warning_ignore("integer_division")
			st.max_hp = st.max_hp * Generals.MOUND_BUILDER_HP_PERCENT / 100
		st.hp = st.max_hp


# --- Generałowie (#31) ------------------------------------------------------------------------------

## Czy budynek `kind` to umocnienie dla generałów epoki III (#789): wał, palisada, Pomost, brama, baszta albo dzieło
## zewnętrzne (#1085: Reduta, Fort zewnętrzny; #1256: Rawelin).
static func fortification(kind: int) -> bool:
	return BuildingTypes.is_wall_line(kind) or kind == BuildingTypes.Kind.GATE or BuildingTypes.is_tower(kind) \
			or BuildingTypes.is_outwork(kind)


## Czy budowla `st` to część motte (#600): Kopiec albo baszta, która styka się bokiem z Kopcem (_link_mounds).
func is_motte(st: Structure) -> bool:
	return st != null and (st.kind == BuildingTypes.Kind.MOUND
			or (BuildingTypes.is_tower(st.kind) and _mounds_by.has(st.id)))


## Generał strony `side` (kopia `g`; null: bez generała). Wołać po create i przed pierwszym krokiem.
## Generał nie stoi na siatce, tylko dowodzi całą stroną: Wódz drużyny od razu daje oddziałom +10 morale,
## Wieszcz (#599) +15 morale i mniejszą utratę morale za poległych (loss_morale), Rycerz najemny (#600) ciężkiej
## piechocie +10% życia (max_hp_of), Komtur (#789) ciężkiej piechocie +10% życia i jej oddziałom +10 morale, a Budowniczy
## kopców, Strażnik motte i Kasztelan (#789) jako komendant wzmacniają umocnienia (_fortify). Resztę perków liczą
## obrażenia, morale (add_squad_morale) i ruch (unit_damage, step_of). Z perków dodatkowych (#1184) od razu działają Pieśń,
## Zaprawieni, Solidne machiny i Mocne domy, a Marszałek (#117) daje oddziałom ataku +10 morale.
## Bez wywołania bitwa jest taka jak bez generałów.
func set_general(side: int, g: Generals.General) -> void:
	if g == null or generals.has(side):
		return
	generals[side] = g.duplicate_general()
	_ranges.clear()
	add_side_morale(side, Generals.start_morale(generals[side]))
	if side == Side.ATTACKER and g.kind == Generals.Kind.MARSHAL:
		add_side_morale(side, Generals.MARSHAL_MORALE)
	if g.kind == Generals.Kind.MERCENARY_KNIGHT or g.kind == Generals.Kind.COMMANDER:
		# ciężka piechota stoi już na polu, więc dostaje nową pełną wytrzymałość (jak Oblegający)
		var heavy_squads: Array[int] = []
		for f in fighters:
			if f.side == side and f.alive() and UnitTypes.unit_class(f.unit) == RecruitmentConfig.UnitClass.HEAVY:
				f.hp = max_hp_of(f)
				if not heavy_squads.has(f.squad):
					heavy_squads.append(f.squad)
		if g.kind == Generals.Kind.COMMANDER:
			for squad in heavy_squads:
				add_squad_morale(side, squad, Generals.COMMANDER_MORALE)
	for f in fighters:
		if f.side == side and f.alive() and _perk_hp_percent(f) != 100:
			f.hp = max_hp_of(f)
	if side == Side.DEFENDER:
		_fortify()


## Perk władcy atakującego (#32, RulerPerks.Perk; z serwera przy ataku na gracza). Wołać po create
## i przed pierwszym krokiem; drugie wywołanie nic nie zmienia. Perk obrońcy bitwa bierze sama z siatki
## zamku (create_squads), więc tu liczy się tylko strona ataku.
func set_ruler_perk(side: int, perk: int) -> void:
	if side != Side.ATTACKER or not RulerPerks.is_known(perk) or ruler_perks.has(side):
		return
	ruler_perks[side] = perk
	# Oblegający (#39) i Pogromca murów (#644): machiny stoją już na polu, więc dostają nową pełną wytrzymałość
	for f in fighters:
		if f.side == side and f.alive() and RulerPerks.attacker_hp_percent(f.unit, perk) != 100:
			f.hp = max_hp_of(f)
	var morale_bonus := RulerPerks.attack_morale(perk)
	if morale_bonus != 0:
		add_side_morale(side, morale_bonus)  # Charyzma (#644): +10 morale oddziałów ataku


## Władca atakującego z perkiem wrodzonym (#872, #1213, #1353, #1408, Rulers.has_innate; z serwera przy ataku na gracza,
## z profilu przy ataku na bota).
## Wołać po create i przed pierwszym krokiem; drugie wywołanie nic nie zmienia. Wódz od razu daje oddziałom ataku
## +10 morale, a Mieszko -5; Ieyasu (#1454) zabiera załodze 10 morale. Władcę obrońcy bitwa bierze sama z siatki zamku (create_squads).
func set_ruler(side: int, id: String) -> void:
	if side != Side.ATTACKER or not Rulers.has_innate(id) or rulers.has(side):
		return
	rulers[side] = id
	var morale_bonus := Rulers.attack_morale(id)
	if morale_bonus != 0:
		add_side_morale(side, morale_bonus)
	var garrison := Rulers.garrison_morale(id)
	if garrison != 0:
		add_side_morale(Side.DEFENDER, garrison)


## Władca strony `side` z perkiem wrodzonym albo pusty napis.
func ruler_of(side: int) -> String:
	return str(rulers.get(side, ""))


## Doktryna zamku atakującego (#107, CastleDoctrine.Doctrine; z serwera przy ataku). Wołać po create
## i przed pierwszym krokiem; drugie wywołanie nic nie zmienia. Doktrynę obrońcy bitwa bierze sama z siatki
## zamku (create_squads), więc tu liczy się tylko strona ataku.
func set_doctrine(side: int, d: int) -> void:
	if side != Side.ATTACKER or not CastleDoctrine.is_known(d) or doctrines.has(side):
		return
	doctrines[side] = d


## Doktryna strony `side` (CastleDoctrine.Doctrine).
func doctrine(side: int) -> int:
	return int(doctrines.get(side, CastleDoctrine.Doctrine.NONE))


## Czy jednostka `f` to konnica atakującego z doktryną Rycerską (#107); pieszy Dragon (#1255) już nie.
func _knightly(f: Fighter) -> bool:
	return f.side == Side.ATTACKER and doctrine(Side.ATTACKER) == CastleDoctrine.Doctrine.KNIGHTLY and _mounted(f)


## Rycerska (#107): obrażenia konnicy atakującego +20%, w jednostki i w budynki.
func _knightly_damage(f: Fighter, dmg: int) -> int:
	if _knightly(f):
		@warning_ignore("integer_division")
		return dmg * CastleDoctrine.KNIGHTLY_DAMAGE_PERCENT / 100
	return dmg


## Czy władca strony `side` ma stan perka `perk`.
func ruler_perk_is(side: int, perk: int) -> bool:
	return ruler_perk(side) == perk


## Stan perka władcy strony `side` (RulerPerks.Perk).
func ruler_perk(side: int) -> int:
	return int(ruler_perks.get(side, RulerPerks.Perk.NONE))


## Wódz-uzdrowiciel (#39): każda żywa jednostka atakującego odzyskuje część wytrzymałości, do pełnej,
## w stałej kolejności jednostek.
func _heal_attackers() -> void:
	for f in fighters:
		if f.side == Side.ATTACKER and f.alive():
			var full := max_hp_of(f)
			f.hp = mini(full, f.hp + RulerPerks.heal_amount(full))


## Leczenie Cyrulików obu stron (#470, ADR 0190), w stałej kolejności jednostek. Cyrulik w odwrocie nie leczy.
func _healers_act() -> void:
	var treated: Dictionary[int, bool] = {}
	for f in fighters:
		if not BattleConfig.HEALERS.has(f.unit) or not f.alive() or f.aboard != 0 or routed(f):
			continue
		var patient := _patient_for(f, treated)
		if patient == null:
			continue
		treated[patient.id] = true
		patient.hp = mini(max_hp_of(patient), patient.hp + heal_of(f))
		_record(Fx.HEAL, f.unit, f.x, f.y, patient.x, patient.y)


## O ile leczy naraz Cyrulik `f`: sam przy oddziale w ataku (#1343) mocniej niż w oddziale Cyrulików.
func heal_of(f: Fighter) -> int:
	var alone := is_helper(f) and int(squad_size.get(_squad_key(f.side, f.squad), 1)) == 1
	return BattleConfig.HELPER_HEAL_HP if alone else BattleConfig.HEAL_HP


## Najciężej ranna (najniższy procent pełnej wytrzymałości) jednostka, którą `f` może teraz leczyć, spoza `treated`,
## albo null; przy remisie wcześniejsza w kolejności jednostek.
func _patient_for(f: Fighter, treated: Dictionary[int, bool]) -> Fighter:
	var best: Fighter = null
	var best_full := 1
	for o in fighters:
		if o.side != f.side or not _treatable(o) or treated.has(o.id) or not _in_range(f, o.x, o.y, range_of(f)):
			continue
		var full := max_hp_of(o)
		if o.hp < full and (best == null or o.hp * best_full < best.hp * full):
			best = o
			best_full = full
	return best


## Czy Cyrulik może leczyć `o`: żywy człowiek na polu, nie Cyrulik, nie machina i nie wóz.
static func _treatable(o: Fighter) -> bool:
	return o.alive() and o.aboard == 0 and not BattleConfig.HEALERS.has(o.unit) \
			and not RecruitmentConfig.PIECE_UNITS.has(o.unit)


## Zdobywca (#32, oba poziomy linii): +10% obrażeń wszystkich oddziałów atakującego, w jednostki i w budynki.
func _conqueror(f: Fighter, dmg: int) -> int:
	if f.side == Side.ATTACKER and RulerPerks.has_conqueror(ruler_perk(Side.ATTACKER)):
		@warning_ignore("integer_division")
		return dmg * RulerPerks.CONQUEROR_DAMAGE_PERCENT / 100
	return dmg


## Pogromca murów (#644): oddziały atakującego zadają budynkom +15% obrażeń, po Zdobywcy.
func _breaker(f: Fighter, dmg: int) -> int:
	if f.side == Side.ATTACKER:
		@warning_ignore("integer_division")
		return dmg * RulerPerks.building_damage_percent(ruler_perk(Side.ATTACKER)) / 100
	return dmg


## Czy strona `side` ma generała rodzaju `kind`.
func general_is(side: int, kind: int) -> bool:
	return generals.has(side) and generals[side].kind == kind


## Czy generał strony `side` ma perk dodatkowy `perk`.
func general_perk(side: int, perk: int) -> bool:
	return generals.has(side) and generals[side].has_perk(perk)


## Wytrzymałość jednostki `f` z perka dodatkowego (#1184): Zaprawieni (piechota) i Solidne machiny (inżynieria, artyleria).
func _perk_hp_percent(f: Fighter) -> int:
	if _infantry(f.unit) and general_perk(f.side, Generals.Perk.HARDENED):
		return Generals.HARDENED_HP_PERCENT
	if UnitTypes.unit_class(f.unit) == UnitTypes.ENGINEERING and general_perk(f.side, Generals.Perk.STURDY_ENGINES):
		return Generals.STURDY_ENGINES_HP_PERCENT
	return 100


static func _shooter(unit: int) -> bool:
	return UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.RANGED


## Obrażenia strzelca `f` z perkiem Celne oko (#1184) w procentach.
func _sharp_eye_percent(f: Fighter) -> int:
	return Generals.SHARP_EYE_PERCENT if _shooter(f.unit) and general_perk(f.side, Generals.Perk.SHARP_EYE) else 100


## Procent obrażeń `f` w jednostkę `enemy` z perka dodatkowego: Celne oko albo Pościg (#1184). Liczy go _roll razem
## z rozrzutem, bo przy małych obrażeniach (łucznik 7) kilka procent znikałoby w zaokrągleniu.
func perk_unit_percent(f: Fighter, enemy: Fighter) -> int:
	if _shooter(enemy.unit) and general_perk(f.side, Generals.Perk.PURSUIT):
		return Generals.PURSUIT_PERCENT
	return _sharp_eye_percent(f)


## Procent obrażeń `f` w budynek `s` z perka dodatkowego: Celne oko albo Wyłom (#1184), jak perk_unit_percent.
func perk_structure_percent(f: Fighter, s: Structure) -> int:
	if fortification(s.kind) and general_perk(f.side, Generals.Perk.BREACH):
		return Generals.BREACH_PERCENT
	return _sharp_eye_percent(f)


## Taktyk (#1265, ADR 0223): procent obrażeń atakującego `f` z oddziału, który w planie rusza po sekundach albo po innym
## oddziale, przez TACTICIAN_S sekund od pierwszego trafienia tego oddziału. Pierwsze wywołanie zaczyna odliczanie, więc
## woła je tylko _strike. „Po 0 s” to start od razu, bez premii.
func _tactician_percent(f: Fighter) -> int:
	if f.side != Side.ATTACKER or not general_perk(f.side, Generals.Perk.TACTICIAN):
		return 100
	var o := _order(f)
	var key := _squad_key(f.side, f.squad)
	if o == null or o.start == AttackPlan.Start.NOW or not _sq_started.has(key) \
			or (o.start == AttackPlan.Start.AFTER_SECONDS and o.start_value <= 0):
		return 100
	if not _sq_first_hit.has(key):
		_sq_first_hit[key] = tick
	return Generals.TACTICIAN_PERCENT if tick - _sq_first_hit[key] < Generals.TACTICIAN_S * BattleConfig.TICK_HZ else 100


static func _infantry(unit: int) -> bool:
	var c := UnitTypes.unit_class(unit)
	return c == RecruitmentConfig.UnitClass.LIGHT or c == RecruitmentConfig.UnitClass.HEAVY


## Kody technologii, które coś zmieniają w bitwie.
static func battle_tech_codes() -> Array[String]:
	return ["A1", "A2", "A7", "A67", "A68", "A14", "A17", "A19", "O2", "O3", "O5", "O6", "O7", "O9", "O11", "O13", "O15", "O17", "O34", "A20", "U4", "U5", "U8", "U9"] as Array[String]


func has_tech(side: int, code: String) -> bool:
	return techs[side].has(code)


## Poziom technologii strony w bitwie: 0 bez niej, 1 zbadana, wyżej poziom doktryny (TechTree).
func tech_level(side: int, code: String) -> int:
	return int(techs[side].get(code, 0))


## Procent premii doktryny strony: `base` na poziomie 1 i TechTree.DOCTRINE_LEVEL_PERCENT za każdy
## kolejny (np. A1 115 → 120 → 125).
func doctrine_percent(side: int, code: String, base: int) -> int:
	return base + TechTree.DOCTRINE_LEVEL_PERCENT * maxi(0, tech_level(side, code) - 1)


## Krok ruchu jednostki na tick w podjednostkach: z UnitTypes, a konnica strony z A7 Strzemię
## +25% (#12), w całych podjednostkach w dół. Spowolnienia (kolczatka, fosa) liczą się od tej wartości.
func step_of(f: Fighter) -> int:
	var step_len := _base_step(f)
	if f.side == Side.ATTACKER:
		_find_helpers()
		# Kot (#1343): oddział idzie jego tempem, póki Kot żyje, inaczej wyszedłby spod osłony
		if _mantlets.has(f.squad) and _mantlets[f.squad].alive() and not routed(_mantlets[f.squad]):
			step_len = mini(step_len, _base_step(_mantlets[f.squad]))
	if _covers.is_empty() or f.side != Side.ATTACKER:
		return step_len
	# Osłona (#106): osłona i osłaniany idą tempem wolniejszego, dopóki oba oddziały walczą
	var o := _order(f)
	if o != null and o.manoeuvre == AttackPlan.Manoeuvre.COVER and _covering(f.squad):
		var lead: Fighter = _sq_first.get(_squad_key(Side.ATTACKER, o.escort), null)
		if lead != null:
			step_len = mini(step_len, _base_step(lead))
	for c: int in _covers.get(f.squad, []):
		var g: Fighter = _sq_first.get(_squad_key(Side.ATTACKER, c), null)
		if g != null and _covering(c):
			step_len = mini(step_len, _base_step(g))
	return step_len


## Krok ruchu bez Osłony (#106): z UnitTypes, generała i technologii.
func _base_step(f: Fighter) -> int:
	var speed := BattleConfig.DISMOUNTED_SPEED if f.dismounted else UnitTypes.speed(f.unit)
	if general_perk(f.side, Generals.Perk.FAST_MARCH):
		speed += Generals.FAST_MARCH_SPEED  # Szybki marsz (#31): +1 szybkości
	if f.side == Side.ATTACKER and general_is(Side.ATTACKER, Generals.Kind.CONDOTTIERO):
		speed += Generals.CONDOTTIERO_SPEED  # Kondotier (#111): oddziały ataku +1 szybkości
	if f.side == Side.ATTACKER:
		speed += Rulers.attack_speed(f.unit, ruler_of(Side.ATTACKER))  # Jarl (#1213): lekka piechota +1
	var step_len := speed * BattleConfig.SPEED_SUB_PER_TICK
	if _mounted(f) and has_tech(f.side, "A7"):
		@warning_ignore("integer_division")
		step_len = step_len * BattleConfig.A7_CAVALRY_SPEED_PERCENT / 100
	if _knightly(f):
		# Rycerska (#107): konnica atakującego +20% szybkości, razem z A7 (125% × 120%)
		@warning_ignore("integer_division")
		step_len = step_len * CastleDoctrine.KNIGHTLY_SPEED_PERCENT / 100
	if f.side == Side.ATTACKER and general_is(Side.ATTACKER, Generals.Kind.HUNTSMAN):
		var o := _order(f)
		if o != null and o.manoeuvre == AttackPlan.Manoeuvre.FLANK:
			# Łowczy (#31): oddziały Oskrzydlenia 20% szybciej
			@warning_ignore("integer_division")
			step_len = step_len * Generals.HUNTSMAN_FLANK_SPEED_PERCENT / 100
	if f.side == Side.ATTACKER and _mounted(f) and Generals.LIGHT_CAVALRY.has(f.unit) \
			and general_is(Side.ATTACKER, Generals.Kind.MERCENARY_CAPTAIN):
		step_len = _paced(step_len, Generals.MERCENARY_CAPTAIN_SPEED_PERCENT)  # Rotmistrz najemny (#114): lekka jazda +20%
	if f.side == Side.DEFENDER and has_tech(Side.DEFENDER, "U4") and _answers_horn(f):
		step_len = _paced(step_len, BattleConfig.HORNS_SPEED_PERCENT)
	var pace := _work_percent(f.side)
	if pace != 100 and not routed(f):
		step_len = _paced(step_len, pace)
	return step_len


## `amount` na tick razy `percent`%. To kilka jednostek, więc ułamek przechodzi na następne ticki: średnio dokładnie procent.
func _paced(amount: int, percent: int) -> int:
	var pace := amount * percent
	@warning_ignore("integer_division")
	return pace * (tick + 1) / 100 - pace * tick / 100


## Tempo marszu i pracy oddziałów strony `side` w procentach: tylko atakujący, z Musztrą (U9, #1252, ADR 0219) i Marszałkiem
## (#117), które się mnożą.
func _work_percent(side: int) -> int:
	if side != Side.ATTACKER:
		return 100
	var percent := BattleConfig.DRILL_PERCENT if has_tech(side, "U9") else 100
	if general_is(side, Generals.Kind.MARSHAL):
		@warning_ignore("integer_division")
		percent = percent * Generals.MARSHAL_PACE_PERCENT / 100
	return percent


## Czy załoga wykonuje zadanie, które przyspieszają Rogi bojowe (U4, #1250): Rezerwa, Wypad konnicy i Na machiny zawsze,
## Odwrót do donżonu dopiero po sygnale do odwrotu, a Gaszenie pożarów, gdy przy Studni płonie budynek. Wycofany nie.
func _answers_horn(f: Fighter) -> bool:
	if not defence.has(f.squad) or routed(f):
		return false
	match defence[f.squad].task:
		DefensePlan.Task.RESERVE, DefensePlan.Task.SORTIE, DefensePlan.Task.HUNT:
			return true
		DefensePlan.Task.RETREAT:
			return _walls_fallen or _withdrawn.get(f.squad, false)
		DefensePlan.Task.FIREFIGHT:
			return _fire_near(structures.get(int(_fire_well.get(f.squad, 0)), null)) != null
	return false


## Zasięg ataku jednostki w kratkach: z UnitTypes, a łuki strony z A2 Łuk kompozytowy +20% (#12), a artyleria strony
## z Działomistrzem +15%, co najmniej +1 kratka (#111, Generals.gunner_range). Jednostka z salwą
## (BattleConfig.VOLLEY_UNITS, #961) po pierwszym uderzeniu walczy wręcz.
func range_of(f: Fighter) -> int:
	if f.wet > 0:
		return BattleConfig.WET_POWDER_RANGE  # mokry proch (#1273): tylko wręcz
	if f.charged and BattleConfig.VOLLEY_UNITS.has(f.unit):
		return BattleConfig.VOLLEY_MELEE_RANGE
	var i := f.side * UnitTypes.UNITS.size() + f.unit
	if _ranges.is_empty():
		_ranges.resize(2 * UnitTypes.UNITS.size())
		_ranges.fill(-1)
	if _ranges[i] < 0:
		_ranges[i] = _full_range(f)
	return _ranges[i]


## Zasięg rodzaju i strony jednostki `f` z badaniami i generałem, bez jej stanu (range_of).
func _full_range(f: Fighter) -> int:
	var r := UnitTypes.attack_range(f.unit)
	if (f.unit == UnitTypes.Unit.ARCHER or f.unit == UnitTypes.Unit.REFLEX_ARCHER) and has_tech(f.side, "A2"):
		@warning_ignore("integer_division")
		r = r * doctrine_percent(f.side, "A2", BattleConfig.A2_RANGE_PERCENT) / 100
	if BattleConfig.ARTILLERY.has(f.unit) and general_is(f.side, Generals.Kind.MASTER_GUNNER):
		r = Generals.gunner_range(r)
	return r


## Minimalny zasięg jednostki w kratkach (#751, ADR 0088): cel bliżej leży w martwej strefie. Artyleria ma go
## z UnitTypes.min_range, reszta 0.
func min_range_of(f: Fighter) -> int:
	return UnitTypes.min_range(f.unit)


## Puszcza bitwę do końca albo do `max_ticks`. Zwraca zwycięzcę (Winner).
func run(max_ticks: int = -1) -> int:
	var limit := BattleConfig.time_limit_ticks() if max_ticks < 0 else max_ticks
	while winner == Winner.NONE and tick < limit:
		step()
	return winner


## Jeden krok symulacji (1/30 s).
func step() -> void:
	if winner != Winner.NONE:
		return
	if tick == 0 and _has_inside_artillery():
		_ensure_inside()  # przed pierwszym wyłomem, także dla machin z rezerwy (#1089)
	tick += 1
	if front > 0:
		_waves_enter()
	_drum_beat()
	if _has_reserve:
		_refresh_threat(false)
	if _has_retreat and not _walls_fallen:
		_check_walls_fallen()
	_near_stale = true
	_stepping = true
	if _has_retreat and not covered_way.is_empty() and tick % BattleConfig.COVERED_WAY_CHECK_TICKS == 0:
		_check_covered_way()
	for f in fighters:
		if f.alive():
			_act(f)
			if BattleConfig.MOUNTED_SHOOTERS.has(f.unit):
				_shoot_on_the_move(f)
	if not _aiming.is_empty():
		_fire_volleys()
	if not traps.is_empty():
		_traps_act()
	else:
		_burn_units()  # O34 podpala machiny także w zamku bez pułapek
	if not moat.is_empty() and tick % BattleConfig.TICK_HZ == 0 and has_tech(Side.DEFENDER, "O3"):
		_moat_spikes()
	if not stakes.is_empty() and tick % BattleConfig.TICK_HZ == 0:
		_stakes_wound()
	if not neck.is_empty() and tick % BattleConfig.TICK_HZ == 0:
		_neck_wound()
	if tick % (BattleConfig.MACHICOLATION_EVERY_S * BattleConfig.TICK_HZ) == 0 and has_tech(Side.DEFENDER, "O9"):
		_machicolations()
	if tick % (RulerPerks.HEALER_EVERY_S * BattleConfig.TICK_HZ) == 0 and RulerPerks.heals(ruler_perk(Side.ATTACKER)):
		_heal_attackers()
	if tick % (BattleConfig.HEAL_EVERY_S * BattleConfig.TICK_HZ) == 0:
		_healers_act()
	for s: Structure in structures.values():
		if s.hp <= 0 or (s.burning == 0 and not s.armed):
			continue
		if s.hp > 0 and (shoots_arrows(s.kind) or (s.kind == BuildingTypes.Kind.KEEP and keep_manned(s))):
			_tower_act(s)
		if s.hp > 0 and artillery_tower(s.kind, s.level):
			_gun_act(s)
		if s.hp > 0 and s.burning > 0:
			_burn(s)
	_stepping = false
	if front > 0:
		_waves_free()
	_check_end()


## Zdarzenia efektów od ostatniego odczytu (#101); lista się czyści.
func take_fx() -> Array[PackedInt32Array]:
	var out := _fx
	_fx = []
	return out


func _record(kind: int, who: int, x0: int, y0: int, x1: int, y1: int) -> void:
	if record_fx:
		_fx.append(PackedInt32Array([tick, kind, who, x0, y0, x1, y1]))


## Jednostki strony, które jeszcze walczą: żywe i niewycofane. Wóz (#235), Kot i Wieża oblężnicza (#105) nie walczą,
## więc gdy z armii zostały same wozy, koty i wieże, atak się kończy, zamiast czekać na limit czasu.
func fighting_count(side: int) -> int:
	var n := 0
	for f in fighters:
		if f.side == side and f.alive() and not routed(f) and _fights(f):
			n += 1
	return n


## Czy jednostka walczy: Wóz, Kot, Cyrulik (#470), Dobosz (#1091) i wieże oblężnicze nie, więc same nie przedłużają bitwy (fighting_count).
static func is_combatant(unit: int) -> bool:
	return unit != UnitTypes.Unit.WAGON and unit != UnitTypes.Unit.MANTLET and not BattleConfig.SIEGE_TOWERS.has(unit) \
			and not BattleConfig.HEALERS.has(unit) and not AttackPlan.is_drummer(unit)


## Czy `f` walczy w tej bitwie: jak is_combatant, ale pomocnik przy oddziale (#1343) nie walczy, choćby jednostka umiała.
func _fights(f: Fighter) -> bool:
	return is_combatant(f.unit) and not is_helper(f)


## Czy `f` idzie w ataku jako pomocnik oddziału tuż przed swoim (#1343, ADR 0234).
func is_helper(f: Fighter) -> bool:
	if f.side != Side.ATTACKER or not AttackPlan.is_helper(f.unit):
		return false
	_find_helpers()
	return _helper_squads.has(f.squad)


func _find_helpers() -> void:
	if _helpers_ready:
		return
	_helpers_ready = true
	var units := _attacker_units()
	for squad in range(1, units.size() + 1):
		if AttackPlan.helper_at(units, squad):
			_helper_squads[squad] = true
			if units[squad - 1] == UnitTypes.Unit.MANTLET:
				_mantlets[squad - 1] = _sq_first[_squad_key(Side.ATTACKER, squad)]
			elif units[squad - 1] == UnitTypes.Unit.PONTONEER:
				_pontoneers[squad - 1] = _sq_first[_squad_key(Side.ATTACKER, squad)]


## Czy po stronie `side` żyje walcząca jednostka w odwrocie (is_combatant, routed).
func has_routed(side: int) -> bool:
	for f in fighters:
		if f.side == side and f.alive() and routed(f) and _fights(f):
			return true
	return false


# --- Morale (#98) ----------------------------------------------------------------------------------

static func _squad_key(side: int, squad: int) -> int:
	return side * 10000 + squad


## Morale oddziału, które widzi bitwa i gracz: prawdziwe (`morale`) albo próg Kodeksu rycerskiego (U5, #606), gdy
## jest wyższy i jeszcze trzyma. Oddział ataku w aurze bębna (#1091) ma DRUM_MORALE_PERCENT% morale.
func squad_morale(side: int, squad: int) -> int:
	var key := _squad_key(side, squad)
	var value := int(morale.get(key, BattleConfig.MORALE_START))
	if value < BattleConfig.MORALE_U5_MIN and _code_holds(side, key):
		return BattleConfig.MORALE_U5_MIN
	if _drummed.has(key):
		@warning_ignore("integer_division")
		return mini(BattleConfig.MORALE_MAX, value * BattleConfig.DRUM_MORALE_PERCENT / 100)
	return value


## Bęben (#1091, ADR 0230), na początku kroku: które oddziały ataku stoją w aurze żywego Dobosza, który nie ucieka.
## Oddział, który już ucieka, zostaje poza aurą do końca bitwy.
func _drum_beat() -> void:
	var drummers: Array[Fighter] = []
	for key: int in _sq_first:
		var f := _sq_first[key]
		if f.side == Side.ATTACKER and AttackPlan.is_drummer(f.unit):  # oddział Dobosza ma jedną sztukę
			drummers.append(f)
	if drummers.is_empty():
		return
	for f in fighters:
		if f.side == Side.ATTACKER and routed(f):
			_drum_lost[_squad_key(f.side, f.squad)] = true
	_drummed.clear()
	for d in drummers:
		if not d.alive() or _waiting.has(d.squad) or routed(d):
			continue
		for f in fighters:
			var key := _squad_key(f.side, f.squad)
			if f.side == Side.ATTACKER and f.alive() and not _drummed.has(key) and not _drum_lost.has(key) \
					and not AttackPlan.is_drummer(f.unit) and not RecruitmentConfig.PIECE_UNITS.has(f.unit) \
					and _in_range(d, f.x, f.y, BattleConfig.DRUM_RADIUS):
				_drummed[key] = true


## Ticki między uderzeniami jednostki `f` po bębnie (#1091): w aurze DRUM_SPEED_PERCENT% szybkości ataku.
func _drum_ticks(f: Fighter, ticks: int) -> int:
	@warning_ignore("integer_division")
	return ticks * 100 / BattleConfig.DRUM_SPEED_PERCENT if _drummed.has(_squad_key(f.side, f.squad)) else ticks


## Czy Kodeks rycerski (U5, ADR 0189) trzyma morale oddziału `key`: załoga zamku z U5, która nie straciła jeszcze
## MORALE_U5_LOSS_PERCENT składu.
func _code_holds(side: int, key: int) -> bool:
	return side == Side.DEFENDER and has_tech(side, "U5") \
			and int(_sq_dead.get(key, 0)) * 100 < BattleConfig.MORALE_U5_LOSS_PERCENT * int(squad_size.get(key, 1))


## Zmienia morale oddziału o `amount` (np. śmierć generała, MORALE_GENERAL_DEATH), w granicach morale_floor..100.
func add_squad_morale(side: int, squad: int, amount: int) -> void:
	var key := _squad_key(side, squad)
	if morale.has(key):
		morale[key] = clampi(int(morale[key]) + amount, morale_floor(side, squad), BattleConfig.MORALE_MAX)
		_embolden(side, squad)


## Zaczyna odwagę z Karczmy (#525), gdy morale oddziału załogi pierwszy raz spadło poniżej progu wycofania.
func _embolden(side: int, squad: int) -> void:
	var key := _squad_key(side, squad)
	if side == Side.DEFENDER and courage_ticks > 0 and not _courage.has(key) \
			and squad_morale(side, squad) < rout_morale(side):
		_courage[key] = tick + courage_ticks


## Czy oddział walczy teraz tylko dzięki odwadze z Karczmy (#525): morale poniżej progu, a czas jeszcze trwa.
func emboldened(side: int, squad: int) -> bool:
	return tick < int(_courage.get(_squad_key(side, squad), 0)) and squad_morale(side, squad) < rout_morale(side)


## Zmienia morale wszystkich oddziałów strony, np. premia załogi z badań przed startem bitwy
## (BattleConfig.defender_morale_bonus).
func add_side_morale(side: int, amount: int) -> void:
	for key: int in morale:
		@warning_ignore("integer_division")
		if key / 10000 == side:
			add_squad_morale(side, key % 10000, amount)


## Najniższe morale oddziału `squad` strony `side`: 0, obrońcy z komendantem Kasztelanem (#789) CASTELLAN_MORALE_MIN,
## a oddziału GUARD_UNITS ataku z Pułkownikiem gwardii (#117) GUARD_MORALE_MIN.
func morale_floor(side: int, squad: int) -> int:
	if side == Side.DEFENDER and general_is(side, Generals.Kind.CASTELLAN):
		return Generals.CASTELLAN_MORALE_MIN
	if side == Side.ATTACKER and general_is(side, Generals.Kind.GUARD_COLONEL):
		var first: Fighter = _sq_first.get(_squad_key(side, squad), null)
		if first != null and Generals.GUARD_UNITS.has(first.unit):
			return Generals.GUARD_MORALE_MIN
	return 0


## Morale, poniżej którego oddziały strony `side` się wycofują: MORALE_ROUT, a z Żelazną dyscypliną (#47) mniej.
func rout_morale(side: int) -> int:
	return RulerPerks.rout_morale(ruler_perk(side))


## Oddział poniżej rout_morale wycofuje się sam i już nie walczy, chyba że trwa odwaga z Karczmy (#525); tak samo oddział, który według
## planu ataku stracił swój próg strat (#18).
func routed(f: Fighter) -> bool:
	var key := _squad_key(f.side, f.squad)
	# skrót: morale od MORALE_ROUT w górę starcza każdej stronie (rout_morale), a bęben i Kodeks tylko je podnoszą
	if int(morale.get(key, BattleConfig.MORALE_START)) >= BattleConfig.MORALE_ROUT:
		return _sq_retreat.has(key)
	return (squad_morale(f.side, f.squad) < rout_morale(f.side) and not emboldened(f.side, f.squad)) \
			or _sq_retreat.has(key)


## Wycofana jednostka, która już stoi na swojej kratce wycofania i nie ma dokąd uciekać.
func cornered(f: Fighter) -> bool:
	return absi(f.cell().x - f.rally.x) <= 1 and absi(f.cell().y - f.rally.y) <= 1


## Obrażenia dla jednostki; śmierć zabiera morale jej oddziałowi (loss_morale).
func _hurt(f: Fighter, dmg: int) -> void:
	if not f.alive():
		return
	f.hp -= dmg
	if not f.alive():
		# Zimna krew (#1184): na początku bitwy polegli nie zabierają morale
		if tick >= Generals.COLD_BLOOD_S * BattleConfig.TICK_HZ or not general_perk(f.side, Generals.Perk.COLD_BLOOD):
			add_squad_morale(f.side, f.squad, -loss_morale(f.side, f.squad))
		_count_loss(f)
		_embolden(f.side, f.squad)  # Kodeks rycerski (U5) mógł właśnie puścić
		if f.side == Side.ATTACKER and BattleConfig.TOWER_GUN_PRIORITY.has(f.unit) \
				and general_perk(Side.DEFENDER, Generals.Perk.INSPIRED):
			add_side_morale(Side.DEFENDER, Generals.INSPIRED_MORALE)  # Natchniony (#790): zniszczona machina wroga


## Strata morale oddziału za jednego poległego: MORALE_SQUAD_LOSS rozłożone na początkowy skład. Z Wieszczem
## (#599) strona traci SEER_MORALE_LOSS_PERCENT tej straty (co najmniej 1).
func loss_morale(side: int, squad: int) -> int:
	@warning_ignore("integer_division")
	var loss := maxi(1, BattleConfig.MORALE_SQUAD_LOSS / maxi(1, int(squad_size.get(_squad_key(side, squad), 1))))
	if general_is(side, Generals.Kind.SEER):
		@warning_ignore("integer_division")
		loss = maxi(1, loss * Generals.SEER_MORALE_LOSS_PERCENT / 100)
	return loss


func alive_count(side: int) -> int:
	var n := 0
	for f in fighters:
		if f.side == side and f.alive():
			n += 1
	return n


## Oddziały jednej strony do rysowania (#15): dla każdego oddziału z żywymi jednostkami
## {squad, unit, alive, hp, max_hp, x, y, morale, rout, dismounted, courage}, gdzie x, y to średnia pozycja żywych w podjednostkach,
## a dismounted mówi, że któraś żywa jednostka zsiadła (Dragon, #1255): odznaka pokazuje wtedy pieszą ikonę.
func squads_view(side: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var members: Dictionary[int, Array] = {}
	for f in fighters:
		if f.side != side:
			continue
		if not members.has(f.squad):
			members[f.squad] = []
		(members[f.squad] as Array).append(f)
	for squad in members:
		var first: Fighter = members[squad][0]
		var unit_hp := max_hp_of(first)  # oddział to jeden rodzaj jednostki, więc każda ma tyle samo
		var alive := 0
		var hp := 0
		var x := 0
		var y := 0
		var dismounted := false
		for f: Fighter in members[squad]:
			if f.hp <= 0:
				continue
			alive += 1
			hp += f.hp
			dismounted = dismounted or f.dismounted
			x += f.x
			y += f.y
		if alive == 0:
			continue
		@warning_ignore("integer_division")
		var cx := x / alive
		@warning_ignore("integer_division")
		var cy := y / alive
		# pozycja odznaki to żywa jednostka oddziału najbliżej jego środka (przy remisie pierwsza): średnia
		# oddziału rozdzielonego murem wypadała na murze, choć nikt tam nie stał (po teście na telefonie)
		var best: Fighter = null
		var best_d := 0
		for f: Fighter in members[squad]:
			if f.hp <= 0:
				continue
			var d := _dist2(f.x, f.y, cx, cy)
			if best == null or d < best_d:
				best = f
				best_d = d
		out.append({"squad": squad, "unit": first.unit, "alive": alive, "hp": hp,
				"max_hp": unit_hp * (members[squad] as Array).size(), "x": best.x, "y": best.y,
				"morale": squad_morale(side, squad), "rout": rout_morale(side), "dismounted": dismounted,
				"courage": emboldened(side, squad), "key": _squad_key(side, squad)})
	return out


## Żywi po stronie `side` w każdym oddziale, w kolejności armii z create_squads (indeks 0 = oddział 1),
## także 0 dla wybitych. Wycofani (#98) przeżyli, więc się liczą.
func survivors(side: int) -> Array[int]:
	var out: Array[int] = []
	var all: Array = fighters
	if side == Side.ATTACKER and not _waiting.is_empty():
		all = fighters.duplicate()
		for sq: int in _waiting:
			all.append_array(_waiting[sq])  # rezerwa, która nie weszła, nie ma strat (#691)
	for f: Fighter in all:
		if f.side != side:
			continue
		while out.size() < f.squad:
			out.append(0)
		if f.alive():
			out[f.squad - 1] += 1
	return out


## Oddziały strony `side` do licznika obok generała, w kolejności armii: Vector3i(rodzaj jednostki, żywi, SquadState).
## Rezerwa, która jeszcze nie weszła, liczy cały oddział; oddział bez żywych jest rozbity. Tylko do wyświetlania.
func squad_tally(side: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var alive := survivors(side)
	for i in alive.size():
		var first: Fighter = _sq_first.get(_squad_key(side, i + 1), null)
		if first == null:
			continue
		var state := SquadState.FIELD
		if side == Side.ATTACKER and _waiting.has(i + 1):
			state = SquadState.RESERVE
		elif alive[i] == 0:
			state = SquadState.BROKEN
		out.append(Vector3i(first.unit, alive[i], state))
	return out


## Ocaleli po stronie `side`, którzy unoszą łup (BattleResult.carry_capacity): jak survivors, ale rezerwa, która nie
## weszła do bitwy (#691, ADR 0070), ma 0, więc nie dokłada capacity łupu. Strat dalej nie ma (survivors).
func carriers(side: int) -> Array[int]:
	var out := survivors(side)
	if side == Side.ATTACKER:
		for sq: int in _waiting:
			if sq <= out.size():
				out[sq - 1] = 0
	return out


## Ile oddziałów armii atakującego (`squads`, w kolejności armii) weszło na pole: rezerwy wchodzą po kolei, więc
## to te przed rezerwami, które czekają (#691). Ten sam licznik worker oddaje serwerowi (`fielded`), a serwer liczy
## capacity łupu tylko z nich (`private.attack_loot`).
func fielded(squads: int) -> int:
	return maxi(0, squads - _waiting.size())


## Suma kontrolna stanu bitwy (do testów determinizmu i późniejszej weryfikacji na serwerze).
func checksum() -> int:
	var h := tick * 31 + winner + 7 + end_reason * 131 + capture_ticks
	for f in fighters:
		h = _mix(h, f.id)
		h = _mix(h, f.x)
		h = _mix(h, f.y)
		h = _mix(h, f.hp)
		h = _mix(h, f.squad)
		h = _mix(h, 1 if f.charged else 0)
		if f.dismounted:
			h = _mix(h, 3)  # tylko u Dragona (#1255): stare sumy bez zmian
		h = _mix(h, f.wp * 2 + (1 if f.climbed else 0))
		h = _mix(h, f.climb)
		if f.aboard != 0 or f.bailed:
			h = _mix(h, f.aboard * 2 + (1 if f.bailed else 0))  # tylko przy Wieży (#458): stare sumy bez zmian
		# kratka wycofania (review #180): dwie bitwy z różnym rozstawieniem obrońców różnią się już na starcie
		h = _mix(h, f.rally.x * 256 + f.rally.y)
		h = _mix(h, f.wall)
		h = _mix(h, f.stun * 1024 + f.fire)
		if f.deploy != 0:
			h = _mix(h, f.deploy)  # tylko działa epoki VI (#1089): stare sumy bez zmian
		if f.edge != 0:
			h = _mix(h, f.edge + 244)  # tylko z A67 (ADR 0244): stare sumy bez zmian
		if f.wet != 0:
			h = _mix(h, f.wet + 1273)  # tylko przy Śluzie (#1273): stare sumy bez zmian
		if f.charge != 0:
			h = _mix(h, f.charge * 1024 + f.fuse + 1090)  # tylko Minier (#1090): stare sumy bez zmian
		h = _mix(h, f.post.x * 256 + f.post.y)
	for id: int in structures:
		h = _mix(h, id)
		h = _mix(h, structures[id].hp)
		h = _mix(h, structures[id].burning)
		if structures[id].portcullis:
			h = _mix(h, 7)  # tylko z O7 (#443): stare sumy bez zmian
		if structures[id].exploded:
			h = _mix(h, 616)  # tylko po wybuchu Prochowni (#616): stare sumy bez zmian
	for c: Vector2i in moat:
		h = _mix(h, c.x * 256 + c.y)
		h = _mix(h, moat[c])
	for c: Vector2i in water_moat:
		h = _mix(h, c.x * 256 + c.y)
		h = _mix(h, water_moat[c] + 64)
	for c: Vector2i in stakes:  # bez Częstokołu (#390) stare sumy bez zmian
		h = _mix(h, c.x * 256 + c.y)
		h = _mix(h, stakes[c] + 390)
	for c: Vector2i in glacis:  # bez Stoku (#1085) stare sumy bez zmian
		h = _mix(h, c.x * 256 + c.y)
		h = _mix(h, glacis[c] + 1085)
	for c: Vector2i in covered_way:  # bez Drogi krytej (#1257) stare sumy bez zmian
		h = _mix(h, c.x * 256 + c.y)
		h = _mix(h, covered_way[c] + 1257)
	for sq: int in _withdrawn:
		h = _mix(h, sq * 2 + (1 if _withdrawn[sq] else 0) + 1257)
	for c: Vector2i in neck:  # tylko po zburzeniu Barbakanu (#615): stare sumy bez zmian
		h = _mix(h, c.x * 256 + c.y + 615)
		h = _mix(h, neck[c])
	for c: Vector2i in bridges:
		h = _mix(h, c.x * 256 + c.y + 65536)
	for c: Vector2i in _bridge_work:
		h = _mix(h, c.x * 256 + c.y + 131072)
		h = _mix(h, _bridge_work[c])
	for c: Vector2i in filled:  # tylko z Kopaczem przy oddziale (#1343): stare sumy bez zmian
		h = _mix(h, c.x * 256 + c.y + 134300)
	for c: Vector2i in pontoons:  # tylko z Pontonierem (#1090): stare sumy bez zmian
		h = _mix(h, c.x * 256 + c.y + 196608)
	for c: Vector2i in _pontoon_work:
		h = _mix(h, c.x * 256 + c.y + 327680)
		h = _mix(h, _pontoon_work[c])
	for id: int in mine_work:
		h = _mix(h, id + 262144)  # tylko przy Podkopie (#460): stare sumy bez zmian
		h = _mix(h, mine_work[id])
	for id: int in countermine_work:
		h = _mix(h, id + 1263)  # tylko przy Kontrminach (#1263): stare sumy bez zmian
		h = _mix(h, countermine_work[id])
	for id: int in countermined:
		h = _mix(h, id + 126300)
	for key: int in morale:
		h = _mix(h, key)
		h = _mix(h, int(morale[key]))
	# stan rozkazów planu ataku (#18), żeby weryfikacja w trakcie bitwy (#29) widziała też je
	for t in traps:
		h = _mix(h, (1 if t.fired else 0) + t.until * 2)
	for key: int in squad_size:
		var flags := (1 if _sq_started.has(key) else 0) + (2 if _sq_done.has(key) else 0) \
				+ (4 if _sq_retreat.has(key) else 0) + (8 if _sortie_out.has(key) else 0)
		h = _mix(h, flags)
		h = _mix(h, int(_sq_dead.get(key, 0)))
	for key: int in _sq_first_hit:  # tylko z Taktykiem, więc stare sumy bez zmian
		h = _mix(h, key + 126500)
		h = _mix(h, _sq_first_hit[key])
	for key: int in _courage:  # tylko z Karczmą (#525): stare sumy bez zmian
		h = _mix(h, key + 52500)
		h = _mix(h, _courage[key])
	for key: int in _drummed:  # tylko z Doboszem (#1091): stare sumy bez zmian
		h = _mix(h, key + 109100)
	for key: int in _drum_lost:
		h = _mix(h, key + 1091000)
	if front > 0:
		# fale ataku (#691): tylko z rezerwami, więc stare sumy bez zmian
		for sq: int in _queue:
			h = _mix(h, sq + 524288)
		for t in _entries:
			h = _mix(h, t + 1048576)
		for sq: int in _field:
			h = _mix(h, sq + 2097152)
	return h


static func _mix(h: int, v: int) -> int:
	return PixelCanvas.hash2(h, v, 0x2545)


# --- Przygotowanie -------------------------------------------------------------------------------

func _setup_astar() -> void:
	_astar.region = Rect2i(0, 0, _terrain.size, _terrain.size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.update()
	for y in _terrain.size:
		for x in _terrain.size:
			var c := Vector2i(x, y)
			if _terrain.get_tile(c) == TerrainMap.Tile.WATER or obstacles.has(c):
				_astar.set_point_solid(c, true)
			elif _cells[y * _terrain.size + x] != 0:
				_astar.set_point_weight_scale(c, BattleConfig.BUILDING_PATH_WEIGHT)
	for g: AStarGrid2D in [_ram_astar, _rider_astar]:
		g.region = _astar.region
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		g.update()
	for y in _terrain.size:
		for x in _terrain.size:
			var c := Vector2i(x, y)
			var id := _cells[y * _terrain.size + x]
			if _terrain.get_tile(c) == TerrainMap.Tile.WATER or obstacles.has(c):
				_ram_astar.set_point_solid(c, true)
				_rider_astar.set_point_solid(c, true)
			elif id != 0 and structures.has(id) and structures[id].kind != BuildingTypes.Kind.GATE \
					and not _barbican_gate.has(id):
				_ram_astar.set_point_solid(c, true)
				_rider_astar.set_point_solid(c, true)
			elif water_moat.has(c):
				_ram_astar.set_point_solid(c, true)  # Taran nie przejedzie fosy wodnej (ADR 0037)
	_retreat_astar.region = _astar.region
	_retreat_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_retreat_astar.update()
	for y in _terrain.size:
		for x in _terrain.size:
			var c := Vector2i(x, y)
			var id := _cells[y * _terrain.size + x]
			if _terrain.get_tile(c) == TerrainMap.Tile.WATER or obstacles.has(c) or (id != 0 and structures.has(id)):
				_retreat_astar.set_point_solid(c, true)


## Stawia oddziały strony `side` na wolnych kratkach wokół `at`, a oddział `i` wokół `anchors[i]`,
## gdy lista go obejmuje (posterunki obrony, #19). Każdy punkt zaczepienia wypełnia się od środka
## w stałej kolejności, a kratka zajęta przez wcześniejszą jednostkę jest pomijana, więc dwa
## sąsiednie posterunki nie stawiają ludzi na sobie. Z jednym punktem wynik jest taki jak dawniej.
## Jednostka z posterunku dostaje kratkę wycofania przy `at` (pod donżonem), reszta wycofuje się tam,
## gdzie stanęła.
## Pełna wytrzymałość jednostki: z rodzaju, a w garnizonie Dworu (#81) z premią. Machiny atakującego
## z Oblegającym (#39) mają +15%.
func max_hp_of(f: Fighter) -> int:
	var hp := UnitTypes.hp(f.unit)
	if f.side == Side.DEFENDER and garrison.has(f.squad):
		@warning_ignore("integer_division")
		hp = hp * BattleConfig.GARRISON_HP_PERCENT / 100
	if f.side == Side.ATTACKER:
		@warning_ignore("integer_division")
		hp = hp * RulerPerks.attacker_hp_percent(f.unit, ruler_perk(Side.ATTACKER)) / 100
	if general_is(f.side, Generals.Kind.MERCENARY_KNIGHT) \
			and UnitTypes.unit_class(f.unit) == RecruitmentConfig.UnitClass.HEAVY:
		@warning_ignore("integer_division")
		hp = hp * Generals.KNIGHT_HP_PERCENT / 100  # Rycerz najemny (#600)
	if general_is(f.side, Generals.Kind.COMMANDER) and UnitTypes.unit_class(f.unit) == RecruitmentConfig.UnitClass.HEAVY:
		@warning_ignore("integer_division")
		hp = hp * Generals.COMMANDER_HP_PERCENT / 100  # Komtur (#789)
	@warning_ignore("integer_division")
	hp = hp * _perk_hp_percent(f) / 100
	if BattleConfig.is_soldier(f.unit):
		# do najbliższej liczby: przy obcinaniu poziom 1 nie dawałby nic żołnierzom poniżej 50 HP
		@warning_ignore("integer_division")
		hp = (hp * (100 + BattleConfig.ARMOR_PERCENT_PER_LEVEL * tech_level(f.side, BattleConfig.ARMOR_TECH)) + 50) / 100
	return hp


func _spawn_squads(squads: Array, side: int, at: Vector2i, anchors: Array[Vector2i] = []) -> void:
	var units: Array[int] = []
	var squad_of: Array[int] = []
	for i in squads.size():
		var sq: Array = squads[i]
		for n in int(sq[1]):
			units.append(int(sq[0]))
			squad_of.append(i + 1)
	# punkt zaczepienia → ile kratek wokół niego już sprawdzono
	var placed: Dictionary[Vector2i, int] = {}
	var taken: Dictionary[Vector2i, bool] = {}
	var rally_n := 0
	# stanowiska na murze (#20): kratki linii wału i palisady od miejsca oddziału, w stałej kolejności;
	# na wieży i donżonie (#232) kratki budynku; na kratce Pomostu strzeleckiego (#389) PLATFORM_SLOTS strzelców,
	# a na kratce Drogi krytej (#1257) COVERED_WAY_SLOTS (nie jest budynkiem bitwy, więc Fighter.wall zostaje 0)
	var wall_cells: Dictionary[Vector2i, Array] = {}
	var wall_used: Dictionary[Vector2i, int] = {}
	for k in units.size():
		var unit := units[k]
		var f := Fighter.new()
		f.squad = squad_of[k]
		f.id = _next_id
		_next_id += 1
		f.unit = unit
		f.side = side
		f.hp = max_hp_of(f)
		var anchor := anchors[f.squad - 1] if f.squad - 1 < anchors.size() else at
		var station := anchor
		if _keep_station(side, f.squad, f.unit, anchor, at):
			station = structures[objective].rect.position
		if _wall_station(side, f.squad, f.unit, station):
			if not wall_cells.has(station):
				wall_cells[station] = _wall_line(station)
			var ranged := UnitTypes.unit_class(f.unit) == RecruitmentConfig.UnitClass.RANGED
			var free_wall := Vector2i(-1, -1)
			for c: Vector2i in wall_cells[station]:
				var slots := _station_slots(c, ranged)
				if int(wall_used.get(c, 0)) < slots:
					free_wall = c
					break
			if free_wall.x >= 0:
				# na murze: kratka muru jest stanowiskiem, bez szukania wolnej trawy
				# na Pomoście dwaj strzelcy stoją w środku tej samej kratki (obok siebie rysuje ich BattleView)
				wall_used[free_wall] = int(wall_used.get(free_wall, 0)) + 1
				taken[free_wall] = true
				f.wall = _cells[free_wall.y * _terrain.size + free_wall.x]
				_place_fighter(f, free_wall, at, station, rally_n)
				rally_n += 1
				continue
		var cell := _free_cell_near(anchor, int(placed.get(anchor, 0)))
		placed[anchor] = int(placed.get(anchor, 0)) + 1
		# zajęte przez sąsiedni posterunek: kolejne kratki pierścieni (z limitem na pełną mapę)
		var tries := 0
		while taken.has(cell) and tries < BattleConfig.SPAWN_RETRIES:
			cell = _free_cell_near(anchor, int(placed[anchor]))
			placed[anchor] = int(placed[anchor]) + 1
			tries += 1
		taken[cell] = true
		_place_fighter(f, cell, at, anchor, rally_n)
		if anchor != at:
			rally_n += 1


## Stawia jednostkę `f` na kratce `cell`: posterunek, kratka wycofania (przy `at`, gdy oddział ma
## własne miejsce `anchor`), rozrzut gotowości do ataku i morale oddziału.
func _place_fighter(f: Fighter, cell: Vector2i, at: Vector2i, anchor: Vector2i, rally_n: int) -> void:
	_put(f, cell)
	f.post = cell
	f.rally = cell
	if anchor != at:
		# kratki wycofania mogą się powtarzać z miejscami innych jednostek: to tylko cel marszu
		f.rally = _free_cell_near(at, rally_n)
	f.cooldown = _rng.range_int(0, BattleConfig.ATTACK_COOLDOWN_TICKS - 1)
	fighters.append(f)
	_by_id[f.id] = f
	var key := _squad_key(f.side, f.squad)
	morale[key] = BattleConfig.MORALE_START
	squad_size[key] = int(squad_size.get(key, 0)) + 1
	if not _sq_first.has(key):
		_sq_first[key] = f


## Czy jednostka `unit` oddziału `squad` strony `side` staje na stanowisku: strzelec obrońcy z Obroną
## odcinka, którego miejsce to kratka żywego wału albo palisady (#20), wieży drewnianej (#232) albo Kopca (#35),
## a także strzelec przy donżonie (_keep_station). Inni stają pod murem.
## Obrona murów (#399, ADR 0017) stawia tak samo strzelców, a piechotę lekką i ciężką tylko na wale i palisadzie.
## Droga kryta (#1257) to stanowisko tylko strzelców, z tymi samymi zadaniami.
func _wall_station(side: int, squad: int, unit: int, anchor: Vector2i) -> bool:
	if side != Side.DEFENDER:
		return false
	var cls := UnitTypes.unit_class(unit)
	if covered_way.has(anchor):
		return cls == RecruitmentConfig.UnitClass.RANGED and defence.has(squad) and _station_task(defence[squad].task)
	var s := _structure_at(anchor)
	if s == null:
		return false
	if s.kind == BuildingTypes.Kind.KEEP:
		return cls == RecruitmentConfig.UnitClass.RANGED and s.id == objective
	if not defence.has(squad):
		return false
	var task: int = defence[squad].task
	if cls == RecruitmentConfig.UnitClass.RANGED:
		return _station_task(task) \
				and (BuildingTypes.is_wall_line(s.kind) or BuildingTypes.is_tower(s.kind) or s.kind == BuildingTypes.Kind.MOUND)
	return (task == DefensePlan.Task.WALL or task == DefensePlan.Task.RETREAT) and BuildingTypes.is_wall(s.kind) \
			and (cls == RecruitmentConfig.UnitClass.LIGHT or cls == RecruitmentConfig.UnitClass.HEAVY)


## Czy z zadaniem `task` strzelcy stają na stanowisku: Obrona odcinka, Obrona murów i Odwrót do donżonu.
static func _station_task(task: int) -> bool:
	return task == DefensePlan.Task.HOLD or task == DefensePlan.Task.WALL or task == DefensePlan.Task.RETREAT


## Ilu obrońców staje na kratce `c` linii muru: na Pomoście strzeleckim (#389, ADR 0043) PLATFORM_SLOTS
## strzelców i żadna piechota (`ranged` false), na Drodze krytej (#1257) COVERED_WAY_SLOTS, na innych stanowiskach jeden.
func _station_slots(c: Vector2i, ranged: bool) -> int:
	if covered_way.has(c):
		return BattleConfig.COVERED_WAY_SLOTS
	var s := _structure_at(c)
	if s == null or s.kind != BuildingTypes.Kind.PLATFORM:
		return 1
	return BattleConfig.PLATFORM_SLOTS if ranged else 0


## Czy strzelec obrońcy z oddziału przy donżonie (bez zadania albo z zadaniem Przy donżonie, miejsce
## `anchor` to `home`) staje na donżonie jako jego załoga (#232). Miejsc jest tyle, ile kratek donżonu;
## reszta staje pod nim.
func _keep_station(side: int, squad: int, unit: int, anchor: Vector2i, home: Vector2i) -> bool:
	if side != Side.DEFENDER or anchor != home or UnitTypes.unit_class(unit) != RecruitmentConfig.UnitClass.RANGED:
		return false
	if defence.has(squad) and defence[squad].task != DefensePlan.Task.KEEP:
		return false
	var s: Structure = structures.get(objective, null)
	return s != null and s.kind == BuildingTypes.Kind.KEEP and s.hp > 0


## Kratki stanowisk od `start`: na wieży, donżonie i Kopcu kratki budynku wierszami (#232, #35), na murze linia
## wału, palisady i Pomostów strzeleckich (#389) połączona z `start` (bokami), od `start` wszerz, sąsiedzi
## w stałej kolejności N, E, S, W. Od kratki Drogi krytej (#1257) tak samo połączone kratki Drogi krytej.
func _wall_line(start: Vector2i) -> Array:
	var trench := covered_way.has(start)
	var st := _structure_at(start)
	if st != null and (BuildingTypes.is_tower(st.kind) or st.kind == BuildingTypes.Kind.KEEP \
			or st.kind == BuildingTypes.Kind.MOUND):
		var cells: Array = []
		for y in range(st.rect.position.y, st.rect.end.y):
			for x in range(st.rect.position.x, st.rect.end.x):
				cells.append(Vector2i(x, y))
		return cells
	var out: Array = [start]
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var i := 0
	while i < out.size():
		var c: Vector2i = out[i]
		i += 1
		for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var n := c + d
			if seen.has(n) or not _terrain.in_bounds(n):
				continue
			seen[n] = true
			var s := _structure_at(n)
			if covered_way.has(n) if trench else s != null and BuildingTypes.is_wall_line(s.kind):
				out.append(n)
	return out


## `n`-ta wolna kratka w pierścieniach wokół `c` (kolejność stała).
func _free_cell_near(c: Vector2i, n: int) -> Vector2i:
	var seen := 0
	for r in _terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var p := c + Vector2i(dx, dy)
				if not _terrain.in_bounds(p) or _astar.is_point_solid(p) or _cells[p.y * _terrain.size + p.x] != 0:
					continue
				if seen == n:
					return p
				seen += 1
	return c


# --- Jednostki -------------------------------------------------------------------------------------

func _act(f: Fighter) -> void:
	if f.rest_ring > 0:
		if _resting(f):
			f.cooldown = maxi(0, f.cooldown - 1)
			return
		f.rest_ring = 0
	if f.cooldown > 0:
		f.cooldown -= 1
	if sluice != 0:
		_soak(f)
	if f.stun > 0:
		f.stun -= 1  # w wilczym dole (#100): ani kroku, ani ciosu
		return
	if f.side == Side.ATTACKER and BattleConfig.DEPLOY_UNITS.has(f.unit):
		_deploy(f)
	if f.aboard != 0:
		_ride(f)  # w Wieży oblężniczej (#458): jedzie z nią, także przy złamanym morale, aż wysiądzie
		return
	if f.side == Side.DEFENDER and _idle_legacy.has(f.squad):
		f.target = 0  # drugi oddział dziedzictwa w obronie nie walczy (#817)
		return
	if routed(f):
		# wycofanie (#98): bez walki na swoją kratkę wycofania, drogą omijającą żywe budynki
		f.target = 0
		f.tower = 0
		f.economy = 0
		f.fuse = 0  # Minier (#1090) porzuca minę
		if not f.retreating:
			f.retreating = true
			f.path.clear()
		if f.wall != 0:
			_step_down(f)
		if cornered(f):
			# osaczony na swojej kratce (obrońca przy donżonie): nie ściga, ale oddaje wrogom w zasięgu (#16)
			var near := _enemy_for(f)
			if near != null and _in_range(f, near.x, near.y, range_of(f)):
				f.target = near.id
				_strike_unit(f, near)
				return
		_walk(f, f.rally, f.rally.x * BattleConfig.SUB + BattleConfig.SUB / 2, f.rally.y * BattleConfig.SUB + BattleConfig.SUB / 2,
				false, _retreat_astar)
		return
	if f.side == Side.DEFENDER and (BattleConfig.ARTILLERY.has(f.unit) or BattleConfig.SIEGE_TOWERS.has(f.unit)):
		f.target = 0  # artyleria i Wieża oblężnicza w obronie nie walczą (#105, ADR 0046)
		return
	if BattleConfig.SKIRMISHERS.has(f.unit) and _skirmish_act(f):
		return
	if BattleConfig.CARACOLE_UNITS.has(f.unit) and _caracole_ride(f):
		return
	if is_helper(f):
		_helper_act(f)
		return
	if BattleConfig.HEALERS.has(f.unit) and _healer_act(f):
		return
	if f.unit == UnitTypes.Unit.CARPENTER and f.side == Side.DEFENDER and _repair_act(f):
		return  # Cieśla (#105, ADR 0046) w obronie naprawia bez zadania w planie
	var order := _order(f)
	if order != null:
		_act_order(f, order)
		return
	if f.side == Side.DEFENDER and defence.has(f.squad):
		_defend(f, defence[f.squad])
		return
	if f.side == Side.DEFENDER and f.wall != 0:
		# załoga donżonu bez zadania (#232): stoi na stanowisku jak strzelcy na murze (review #244)
		_wall_act(f)
		return
	_default_act(f)


## Obrońca `f`, który nie ma wroga w zasięgu wzroku `cells` kratek i stoi tam, gdzie ma stać, odpoczywa: następne kroki nic
## by nie zmieniły, więc _act je pomija, aż ktoś podejdzie (L38). Tylko zadania, w których cel zależy od samej odległości
## do wroga. `cells` liczy się od jednostki.
func _rest(f: Fighter, cells: int) -> void:
	if f.side != Side.DEFENDER or BattleConfig.SKIRMISHERS.has(f.unit) or BattleConfig.CARACOLE_UNITS.has(f.unit) \
			or BattleConfig.HEALERS.has(f.unit) or f.unit == UnitTypes.Unit.CARPENTER \
			or (defence.has(f.squad) and not REST_TASKS.has(defence[f.squad].task)):
		return
	# najmniejsze pole, od którego nikt nie jest bliżej niż `cells`, z krokiem w trakcie ticku (jak w _enemy_for)
	var field := NEAR_CELLS * BattleConfig.SUB
	@warning_ignore("integer_division")
	f.rest_ring = (cells * BattleConfig.SUB + NEAR_MARGIN) / field + 2


## Czy odpoczynek z _rest dalej trwa: nikt nie podszedł, nikt nie ogłuszył, mur pod nogami stoi, a oddział się nie wycofuje.
func _resting(f: Fighter) -> bool:
	if f.stun > 0 or f.target != 0 or (f.wall != 0 and structures[f.wall].hp <= 0):
		return false
	var key := _squad_key(f.side, f.squad)
	if int(morale.get(key, BattleConfig.MORALE_START)) < BattleConfig.MORALE_ROUT or _sq_retreat.has(key):
		return false
	_near_refresh()
	var field := NEAR_CELLS * BattleConfig.SUB
	@warning_ignore("integer_division")
	return _near_ring(Side.ATTACKER, Vector2i(f.x / field, f.y / field)) >= f.rest_ring


## Mokry proch (#1273, ADR 0196): atakujący z bronią na proch moczy go na kratce fosy wodnej, póki Śluza stoi, i suszy
## po wyjściu. Kładka Cieśli (#105) i most Pontoniera (#1090) trzymają go nad wodą, a zburzona Śluza kończy efekt od razu.
func _soak(f: Fighter) -> void:
	if f.side != Side.ATTACKER or not BattleConfig.WET_POWDER_UNITS.has(f.unit):
		return
	var s := structures[sluice]
	if s.hp <= 0:
		f.wet = 0
	elif f.aboard == 0 and _in_water(f.cell()):
		f.wet = BattleConfig.wet_powder_ticks(s.level)
	elif f.wet > 0:
		f.wet -= 1


## Obrażenia `dmg` jednostki z mokrym prochem (#1273): kolba WET_POWDER_MELEE_PERCENT%, szabla Hajduka bez zmian.
static func wet_melee(unit: int, dmg: int) -> int:
	if BattleConfig.VOLLEY_UNITS.has(unit):
		return dmg
	@warning_ignore("integer_division")
	return dmg * BattleConfig.WET_POWDER_MELEE_PERCENT / 100


## Rozstawianie działa epoki VI (#1089, ADR 0184): ruch od ostatniego ticku liczy je od nowa, postój odlicza. Póki trwa,
## działo nie strzela (_strike_unit, _strike_structure).
func _deploy(f: Fighter) -> void:
	var here := Vector2i(f.x, f.y)
	if f.stood != here:
		f.stood = here
		f.deploy = deploy_ticks(f.side)
	elif f.deploy > 0:
		f.deploy -= 1


## Ticki rozstawiania działa strony `side`: DEPLOY_S, a z A20 A20_DEPLOY_PERCENT% tego.
func deploy_ticks(side: int) -> int:
	var ticks := BattleConfig.DEPLOY_S * BattleConfig.TICK_HZ
	@warning_ignore("integer_division")
	return ticks * BattleConfig.A20_DEPLOY_PERCENT / 100 if has_tech(side, "A20") else ticks


## Cyrulik w obronie (#470, ADR 0190): trzyma się najbliższego własnego walczącego oddziału, a w nim najpierw rannych.
## Z zadaniem w planie obrony wykonuje je jak inni (false). Bez walczących stoi. W ataku idzie jako pomocnik (_helper_act).
func _healer_act(f: Fighter) -> bool:
	if f.side == Side.DEFENDER and defence.has(f.squad):
		return false
	f.target = 0
	var ally := _ally_to_follow(f)
	if ally == null or _in_range(f, ally.x, ally.y, BattleConfig.HEALER_FOLLOW_CELLS):
		return true
	_walk(f, ally.cell(), ally.x, ally.y, false, _retreat_astar)
	return true


## Pomocnik (#1343, ADR 0234): idzie za najbliższą walczącą jednostką swojego oddziału (stoi w armii zaraz przed nim),
## Cyrulik najpierw za ranną, a gdy oddział padł albo ucieka, za najbliższą własną walczącą, najpierw taką, której pomaga
## (AttackPlan.helper_fits). Cieśla, Kopacz i Pontonier idą przodem do fosy na drodze oddziału i wracają (_moat_act). Nie walczy i nie
## ma rozkazu; bez walczących stoi.
func _helper_act(f: Fighter) -> void:
	f.target = 0
	if _moat_act(f):
		return
	var ally: Fighter = null
	if BattleConfig.HEALERS.has(f.unit):
		ally = _nearest_ally(f, f.squad - 1, true)
	if ally == null:
		ally = _nearest_host(f, f.squad - 1, false)
	if ally == null:
		ally = _nearest_host(f, -1, true)
	if ally == null:
		ally = _nearest_host(f, -1, false)
	if ally != null and not _in_range(f, ally.x, ally.y, BattleConfig.HELPER_FOLLOW_CELLS):
		var machine := RecruitmentConfig.PIECE_UNITS.has(f.unit)
		_walk(f, ally.cell(), ally.x, ally.y, false, _ram_astar if machine else _retreat_astar)


## Najbliższa własna walcząca jednostka na polu, która nie ucieka, z oddziału `squad` (-1: z każdego; w swoim oddziale także
## Wieża oblężnicza, #1090), a z `fits` tylko taka, której `f` pomaga. Przy remisie wcześniejsza w kolejności jednostek; bez walczących null.
func _nearest_host(f: Fighter, squad: int, fits: bool) -> Fighter:
	var best: Fighter = null
	var best_d := 0
	_near_refresh()
	for o: Fighter in _live[f.side]:
		if (squad >= 0 and o.squad != squad) or not o.alive() or o.aboard != 0 or routed(o) \
				or not (_fights(o) or (squad >= 0 and BattleConfig.SIEGE_TOWERS.has(o.unit))) \
				or (fits and not AttackPlan.helper_fits(f.unit, o.unit)):
			continue
		var d := _dist2(f.x, f.y, o.x, o.y)
		if best == null or d < best_d:
			best = o
			best_d = d
	return best


## Za kim idzie Cyrulik `f`: najbliższy ranny z oddziału najbliższej własnej walczącej jednostki, a gdy oddział jest cały,
## ta jednostka. Przy remisie wcześniejsza w kolejności jednostek; bez walczących null.
func _ally_to_follow(f: Fighter) -> Fighter:
	var nearest := _nearest_ally(f, -1, false)
	if nearest == null:
		return null
	var wounded := _nearest_ally(f, nearest.squad, true)
	return wounded if wounded != null else nearest


## Najbliższa własna walcząca jednostka, którą można leczyć i która nie ucieka, z oddziału `squad` (-1: z każdego),
## a z `wounded` tylko ranna (także Dobosz, #1091, który sam nie walczy).
func _nearest_ally(f: Fighter, squad: int, wounded: bool) -> Fighter:
	var best: Fighter = null
	var best_d := 0
	_near_refresh()
	for o: Fighter in _live[f.side]:
		if (squad >= 0 and o.squad != squad) or not _treatable(o) or routed(o) \
				or (o.hp >= max_hp_of(o) if wounded else not _fights(o)):
			continue
		var d := _dist2(f.x, f.y, o.x, o.y)
		if best == null or d < best_d:
			best = o
			best_d = d
	return best


## Harcownik (#817, ADR 0113): odskok przed wrogiem do zwarcia (z rzutem w biegu), a w ataku cel jak u strzelca bez
## manewru z planu (plan daje tylko chwilę startu): najbliższa wroga jednostka, rzut z zasięgu, inaczej marsz do niej
## drogą omijającą budynki. Bez wrogich jednostek stoi w miejscu. Obrońca poza odskokiem wykonuje swoje zadanie
## jak konnica (false).
func _skirmish_act(f: Fighter) -> bool:
	if _skirmish_jump(f):
		return true
	if f.side == Side.DEFENDER:
		return false
	var o := _order(f)
	var key := _squad_key(f.side, f.squad)
	if o != null and not _sq_started.has(key):
		if not _start_ready(o):
			_hold(f)  # czeka na starcie, ale oddaje wrogom w zasięgu
			return true
		_sq_started[key] = true
	var enemy := _skirmish_target(f)
	if enemy == null:
		f.target = 0  # zostały same budynki: stoi
		return true
	f.target = enemy.id
	if _in_range(f, enemy.x, enemy.y, range_of(f)):
		_strike_unit(f, enemy)
		return true
	_walk(f, enemy.cell(), enemy.x, enemy.y, false, _retreat_astar)
	return true


## Najbliższa żywa wroga jednostka bez limitu wzroku (poza jadącymi w Wieży oblężniczej); przy remisie niższe id.
func _skirmish_target(f: Fighter) -> Fighter:
	var best: Fighter = null
	var best_d := 0
	for o: Fighter in _foes(f.side):
		if not o.alive() or o.aboard != 0:
			continue
		var d := _dist2(f.x, f.y, o.x, o.y)
		if best == null or d < best_d:
			best = o
			best_d = d
	return best


## Odskok Harcownika (#817): trwa, aż jednostka dojdzie na kratkę odskoku albo minie odnowienie, a w biegu rzuca
## w wroga w zasięgu. Nowy odskok zaczyna się, gdy wróg do zwarcia stoi najwyżej SKIRMISH_TRIGGER_CELLS kratki obok,
## odnowienie minęło i jest dokąd odskoczyć. Na stanowisku (mur, donżon) nie odskakuje. True: jednostka odskakuje.
func _skirmish_jump(f: Fighter) -> bool:
	if f.wall != 0:
		return false
	if _jump_to.has(f.id):
		var at := _jump_to[f.id]
		if f.cell() != at and tick < int(_jump_ready.get(f.id, 0)):
			_jump_step(f, at)
			return true
		_jump_to.erase(f.id)
		f.path.clear()
	if tick < int(_jump_ready.get(f.id, 0)):
		return false
	var melee := _melee_near(f)
	if melee == null:
		return false
	var to := _jump_cell(f, melee)
	if to.x < 0:
		return false
	_jump_to[f.id] = to
	_jump_ready[f.id] = tick + BattleConfig.SKIRMISH_COOLDOWN_TICKS
	f.path.clear()
	_jump_step(f, to)
	return true


## Krok odskoku na kratkę `to` drogą omijającą budynki, z rzutem w najbliższego wroga w zasięgu (rzut w biegu).
func _jump_step(f: Fighter, to: Vector2i) -> void:
	var near := _enemy_for(f)
	if near != null and _in_range(f, near.x, near.y, range_of(f)):
		f.target = near.id
		_strike_unit(f, near)
	_walk(f, to, to.x * BattleConfig.SUB + BattleConfig.SUB / 2, to.y * BattleConfig.SUB + BattleConfig.SUB / 2, false,
			_retreat_astar)


## Karakol Rajtara (#965, ADR 0205): po strzale jedzie na kratkę odjazdu i nie walczy, aż tam dojedzie albo minie
## CARACOLE_RIDE_TICKS; potem walczy jak konnica. True: jednostka odjeżdża.
func _caracole_ride(f: Fighter) -> bool:
	if not _jump_to.has(f.id):
		return false
	var at := _jump_to[f.id]
	if f.wall == 0 and f.cell() != at and tick < int(_jump_ready.get(f.id, 0)):
		f.target = 0
		_walk(f, at, at.x * BattleConfig.SUB + BattleConfig.SUB / 2, at.y * BattleConfig.SUB + BattleConfig.SUB / 2, false,
				_retreat_astar)
		return true
	_jump_to.erase(f.id)
	f.path.clear()
	return false


## Początek karakolu po strzale `f` w `enemy`: kratka odjazdu o SKIRMISH_JUMP_CELLS od celu (_jump_cell). Na stanowisku,
## w Wieży oblężniczej i bez wolnej kratki zostaje na miejscu.
func _caracole_turn(f: Fighter, enemy: Fighter) -> void:
	if f.wall != 0 or f.aboard != 0:
		return
	var to := _jump_cell(f, enemy)
	if to.x < 0:
		return
	_jump_to[f.id] = to
	_jump_ready[f.id] = tick + BattleConfig.CARACOLE_RIDE_TICKS
	f.path.clear()


## Najbliższy żywy wróg z bronią do zwarcia (zasięg poniżej RANGED_MIN_RANGE, z atakiem, nie na murze i nie w Wieży)
## najwyżej SKIRMISH_TRIGGER_CELLS kratki od `f`, albo null; przy remisie niższe id.
func _melee_near(f: Fighter) -> Fighter:
	var r := BattleConfig.SKIRMISH_TRIGGER_CELLS * BattleConfig.SUB
	var best: Fighter = null
	var best_d := 0
	for o: Fighter in _foes(f.side):
		if not o.alive() or o.aboard != 0 or o.wall != 0 or UnitTypes.attack(o.unit) <= 0 \
				or range_of(o) >= BattleConfig.RANGED_MIN_RANGE:
			continue
		var d := _dist2(f.x, f.y, o.x, o.y)
		if d <= r * r and (best == null or d < best_d):
			best = o
			best_d = d
	return best


## Kratka odskoku `f` od wroga `enemy`: SKIRMISH_JUMP_CELLS kratki dalej od niego (po skosie, a gdy się nie da,
## wzdłuż jednej osi), wolna i osiągalna drogą omijającą budynki w najwyżej 2 × SKIRMISH_JUMP_CELLS krokach.
## Na tej samej kratce co wróg kierunek bierze się z pozycji w podjednostkach, a potem z kratki wycofania.
## Bez takiej kratki (-1, -1).
func _jump_cell(f: Fighter, enemy: Fighter) -> Vector2i:
	var c := f.cell()
	var away := Vector2i(signi(c.x - enemy.cell().x), signi(c.y - enemy.cell().y))
	if away == Vector2i.ZERO:
		away = Vector2i(signi(f.x - enemy.x), signi(f.y - enemy.y))
	if away == Vector2i.ZERO:
		away = Vector2i(signi(f.rally.x - c.x), signi(f.rally.y - c.y))
	if away == Vector2i.ZERO:
		away = Vector2i(0, 1)
	var jump := BattleConfig.SKIRMISH_JUMP_CELLS
	for d: Vector2i in [away, Vector2i(away.x, 0), Vector2i(0, away.y)]:
		if d == Vector2i.ZERO:
			continue
		var to := c + d * jump
		if not _free_ground(to) or _retreat_astar.is_point_solid(to):
			continue
		var path := _retreat_astar.get_id_path(c, to)
		if path.size() >= 2 and path.size() - 1 <= 2 * jump:
			return to
	return Vector2i(-1, -1)


## Zachowanie bez rozkazu: obrońca broni posterunku, atakujący idzie na cel bitwy, Taran i Petardier na bramę, a Minier z miną
## pod Kazamatę, Bastion albo mur.
## Wóz bez zaplanowanej trasy stoi tam, gdzie jest (#235).
func _default_act(f: Fighter) -> void:
	if f.unit == UnitTypes.Unit.WAGON:
		f.target = 0
		return
	if f.unit == UnitTypes.Unit.RAM or BattleConfig.PETARDIERS.has(f.unit):
		_ram_act(f)
		return
	if BattleConfig.POWDER_MINERS.has(f.unit):
		_mine_act(f, null)
		return
	if f.side == Side.ATTACKER and _aims(f.unit):
		_artillery_act(f, null)
		return
	if f.side == Side.ATTACKER and BattleConfig.SIEGE_TOWERS.has(f.unit):
		_siege_tower_act(f, null)
		return
	_note_objective(f)
	# kolejność celów atakującego (#756, ADR 0094): wróg w zasięgu ciosu → baszta, która go ostrzeliwuje →
	# wróg w polu widzenia → Gospodarka i Wytwórcy w polu widzenia, póki nie widać donżonu i nie minęło KEEP_FIRST_S
	# (#1195, ADR 0197) → marsz na cel bitwy (umocnienie na ścieżce burzy po drodze). Od KEEP_FIRST_S zostaje tylko wróg
	# w zasięgu ciosu i marsz (_keep_first, ADR 0257)
	if _engaged(f):
		return
	var enemy := _enemy_for(f)
	if _strike_near(f, enemy) or _attack_tower(f):
		return
	if enemy != null and not _keep_first(f):
		f.target = enemy.id
		# pościg też idzie po ścieżce: atakujący przebija się przez umocnienia, obrońca czeka
		_walk(f, enemy.cell(), enemy.x, enemy.y, f.side == Side.ATTACKER)
		return
	if f.side == Side.DEFENDER:
		_walk(f, f.post, f.post.x * BattleConfig.SUB + BattleConfig.SUB / 2, f.post.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)
		if _at_post(f):
			_rest(f, range_of(f) + BattleConfig.DEFENDER_AGGRO_EXTRA)
		return
	if _attack_economy(f):
		return
	_advance(f)


## Stawia jednostkę na środku kratki `cell`. Każdy przeskok (nie krok z _move_toward) idzie tędy, bo unieważnia siatkę
## szukania wroga.
func _put(f: Fighter, cell: Vector2i) -> void:
	f.rest_ring = 0
	f.x = cell.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = cell.y * BattleConfig.SUB + BattleConfig.SUB / 2
	_near_stale = true


## Liczy siatkę szukania wroga od nowa, gdy jest nieaktualna.
func _near_refresh() -> void:
	if _stepping and not _near_stale:
		return
	_near_stale = false
	var field := NEAR_CELLS * BattleConfig.SUB
	@warning_ignore("integer_division")
	_near_width = _terrain.size / NEAR_CELLS + 1
	_near = []
	_near.resize(2 * _near_width * _near_width)
	_live = [[], []]
	_near_area = [Rect2i(), Rect2i()]
	_near_used = [[], []]
	_near_rings.resize(_near.size())
	_near_rings.fill(-1)
	for f in fighters:
		if f.hp <= 0:
			continue
		@warning_ignore("integer_division")
		var c := Vector2i(f.x / field, f.y / field)
		var i := (f.side * _near_width + c.y) * _near_width + c.x
		if _near[i] == null:
			_near[i] = []
			_near_used[f.side].append(c)
			var box := Rect2i(c, Vector2i.ONE)
			_near_area[f.side] = _near_area[f.side].merge(box) if _near_area[f.side].has_area() else box
		(_near[i] as Array).append(f)
		(_live[f.side] as Array).append(f)


## O ile pól od pola `at` (w osi z większą różnicą) leży najbliższe zajęte pole strony `side`; bez jednostek strony NO_RING.
## Siatka musi być aktualna (_near_refresh).
func _near_ring(side: int, at: Vector2i) -> int:
	var i := (side * _near_width + at.y) * _near_width + at.x
	if _near_rings[i] < 0:
		var ring := NO_RING
		for c: Vector2i in _near_used[side]:
			ring = mini(ring, maxi(absi(c.x - at.x), absi(c.y - at.y)))
		_near_rings[i] = ring
	return _near_rings[i]


## Czy na pewno nie ma jednostek strony `side` do `cells` kratek (w każdej osi) od kratki `c`, licząc z krokiem, o który
## mogły się przesunąć od policzenia siatki (NEAR_MARGIN).
func _none_near(side: int, c: Vector2i, cells: int) -> bool:
	_near_refresh()
	@warning_ignore("integer_division")
	var margin := NEAR_MARGIN / BattleConfig.SUB
	return (_near_ring(side, c / NEAR_CELLS) - 1) * NEAR_CELLS + 1 > cells + margin


## Jednostki wroga strony `side` do przejrzenia, w kolejności jednostek: żywe na początku kroku, więc w trakcie kroku
## mogą już nie żyć.
func _foes(side: int) -> Array:
	_near_refresh()
	return _live[1 - side]


## Najbliższy żywy wróg w zasięgu wzroku (zasięg + AGGRO_EXTRA); przy remisie niższe id.
## Jednostka bez ataku (Tropiciel) nie wdaje się w walkę. Strzelec wyborowy (BattleConfig.SNIPER_UNITS, #964) bierze
## najpierw machinę, potem strzelca w swoim zasięgu (_sniper_rank), a bez nich najbliższego wroga jak inni.
## Strzelec konny i Ułan (BattleConfig.SHOOTER_HUNTERS, #624, #1088) biorą najpierw strzelca w polu widzenia (_harrier_rank).
## Bez `prioritize` wszyscy biorą po prostu najbliższego (eskorta taranu szuka wroga przy taranie). `within` skraca wzrok
## do tylu kratek, dla kogoś, kto za dalszym wrogiem i tak nie pójdzie.
func _enemy_for(f: Fighter, prioritize: bool = true, within: int = NO_RING) -> Fighter:
	if UnitTypes.attack(f.unit) <= 0 or BattleConfig.WALL_ONLY.has(f.unit):
		return null  # Trebusz (#105) nie bije jednostek
	_near_refresh()
	var cells := range_of(f)
	var extra := BattleConfig.DEFENDER_AGGRO_EXTRA if f.side == Side.DEFENDER else BattleConfig.AGGRO_EXTRA
	var sight := mini(cells + extra, within) * BattleConfig.SUB
	# pola siatki pierścieniami od pola jednostki: `gap` to najmniejsza odległość do jednostek z pierścienia i dalszych
	var field := NEAR_CELLS * BattleConfig.SUB
	@warning_ignore("integer_division")
	var at := Vector2i(f.x / field, f.y / field)
	var ring := _near_ring(1 - f.side, at)
	if (ring - 1) * field - NEAR_MARGIN > sight:
		return null
	var area := _near_area[1 - f.side]
	var best: Fighter = null
	var best_d := 0
	var blind := min_range_of(f) * BattleConfig.SUB
	var rider := f.unit == UnitTypes.Unit.RIDER
	var reach_walls := f.climbed or cells >= BattleConfig.RANGED_MIN_RANGE
	var sniper := prioritize and BattleConfig.SNIPER_UNITS.has(f.unit)
	var harrier := prioritize and BattleConfig.SHOOTER_HUNTERS.has(f.unit)
	var ranked := sniper or harrier
	# Strzelec wyborowy wybiera spośród celów w zasięgu strzału, Strzelec konny i Ułan spośród celów w polu widzenia
	var reach := (maxi(1, cells) if sniper else cells + extra) * BattleConfig.SUB
	var aimed: Fighter = null
	var aimed_rank := 0
	var aimed_d := 0
	var ox := f.x - at.x * field
	var oy := f.y - at.y * field
	var edge := mini(mini(ox, field - ox), mini(oy, field - oy)) - NEAR_MARGIN
	var base := (1 - f.side) * _near_width * _near_width
	while true:
		var gap := (ring - 1) * field + edge
		if gap > sight or (best != null and not ranked and gap > 0 and gap * gap > best_d):
			break
		var x0 := at.x - ring
		var x1 := at.x + ring
		var y0 := at.y - ring
		var y1 := at.y + ring
		for y in range(maxi(y0, area.position.y), mini(y1 + 1, area.end.y)):
			var whole := y == y0 or y == y1
			var x := maxi(x0, area.position.x) if whole else x0
			while x <= x1 and x < area.end.x:
				var pool: Variant = _near[base + y * _near_width + x] if x >= area.position.x else null
				x += 1 if whole or ring == 0 else 2 * ring
				if pool == null:
					continue
				for o: Fighter in pool:
					if o.hp <= 0 or o.aboard != 0:
						continue
					var dx := o.x - f.x
					var dy := o.y - f.y
					var d := dx * dx + dy * dy
					if d > sight * sight or d < blind * blind:
						continue  # dalej niż wzrok albo w martwej strefie artylerii (#751)
					if best != null and not ranked and d > best_d:
						continue
					# obrońcę na murze i wieży (#20) wręcz dosięgnie tylko ten, kto wszedł po drabinie; załogę donżonu
					# bije też piechota spod donżonu, bo wchodzi się do niego bez drabiny (balans, #232)
					if o.wall != 0 and not reach_walls and not _on_keep(o):
						continue
					# Jeździec omija wolne cele, chyba że stoją tuż obok (#15)
					if rider and UnitTypes.speed(o.unit) <= BattleConfig.RIDER_IGNORES_SPEED \
							and d > BattleConfig.SUB * BattleConfig.SUB * 2:
						continue
					if ranked and d <= reach * reach:
						var rank := _sniper_rank(o.unit) if sniper else _harrier_rank(o.unit)
						if rank >= 0 and (aimed == null or rank < aimed_rank or (rank == aimed_rank \
								and (d < aimed_d or (d == aimed_d and o.id < aimed.id)))):
							aimed = o
							aimed_rank = rank
							aimed_d = d
					if best == null or d < best_d or (d == best_d and o.id < best.id):
						best = o
						best_d = d
		ring += 1
	return aimed if aimed != null else best


## Pierwszeństwo celu Strzelca wyborowego (#964, ADR 0136): 0 machina oblężnicza albo działo
## (BattleConfig.SNIPER_PRIORITY_MACHINES), 1 strzelec (klasa strzelecka), -1 reszta, także pomocnicy z klasy
## inżynieryjnej (Kopacz, Cieśla, Drabiniarz, Górnik, Saper, Petardier); wtedy zwykły najbliższy wróg.
static func _sniper_rank(unit: int) -> int:
	if BattleConfig.SNIPER_PRIORITY_MACHINES.has(unit):
		return 0
	if UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.RANGED:
		return 1
	return -1


## Pierwszeństwo celu Strzelca konnego (#624, ADR 0198): 0 strzelec (klasa strzelecka), -1 reszta; wtedy zwykły
## najbliższy wróg.
static func _harrier_rank(unit: int) -> int:
	return 0 if UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.RANGED else -1


## Strzał w ruchu Strzelca konnego (#624, ADR 0198), po jego zwykłym kroku: gdy kusza jest gotowa (ten krok nie był
## strzałem), bije najbliższego wroga w zasięgu, więc jedzie i strzela w tym samym kroku. Nie w wieży oblężniczej,
## nie przy złamanym morale i nie w wilczym dole.
func _shoot_on_the_move(f: Fighter) -> void:
	if f.cooldown > 0 or f.stun > 0 or f.aboard != 0 or routed(f) or not f.alive():
		return
	var near := _enemy_for(f, false)
	if near != null and _in_range(f, near.x, near.y, range_of(f)):
		_strike_unit(f, near)  # cel jazdy (f.target) zostaje


## Atakujący bez wroga w pobliżu idzie do celu, a budynek na drodze burzy.
func _advance(f: Fighter) -> void:
	var goal := _objective_cell()
	if goal.x < 0:
		return
	_walk(f, goal, goal.x * BattleConfig.SUB + BattleConfig.SUB / 2, goal.y * BattleConfig.SUB + BattleConfig.SUB / 2, true)


## Ruch po ścieżce z `_astar` do kratki `goal`, a na jej końcu prosto do punktu (`px`, `py`).
## Żaden ruch nie wchodzi na kratkę żywego budynku: z `breach` jednostka z atakiem go burzy,
## inaczej czeka. Ścieżka liczy się od nowa co REPATH_TICKS, po wyłomie albo gdy cel odszedł
## dalej niż o kratkę od końca ścieżki.
func _walk(f: Fighter, goal: Vector2i, px: int, py: int, breach: bool, grid: AStarGrid2D = null) -> void:
	f.repath_in -= 1
	var moved_goal := absi(goal.x - f.path_goal.x) > 1 or absi(goal.y - f.path_goal.y) > 1
	if f.path.is_empty() or f.path_index >= f.path.size() or f.repath_in <= 0 or moved_goal:
		if not breach and f.side == Side.DEFENDER and f.x == px and f.y == py:
			f.path.clear()
			return  # stoi już u celu: droga nie ma czego liczyć
		f.path = (grid if grid != null else _astar).get_id_path(f.cell(), goal)
		f.path_index = 1
		f.path_goal = goal
		f.repath_in = BattleConfig.REPATH_TICKS
	if breach and min_range_of(f) > 0 and UnitTypes.attack(f.unit) > 0 and _artillery_blocker(f):
		return
	var tx := px
	var ty := py
	var next := f.cell()
	if f.path_index < f.path.size():
		next = f.path[f.path_index]
		tx = next.x * BattleConfig.SUB + BattleConfig.SUB / 2
		ty = next.y * BattleConfig.SUB + BattleConfig.SUB / 2
	elif next != goal:
		return  # brak drogi
	if _waits_for_pontoon(f, next):
		return
	var blocker := _structure_at(next)
	if blocker != null and f.side == Side.DEFENDER and grid == _rider_astar \
			and (blocker.kind == BuildingTypes.Kind.GATE or _barbican_gate.has(blocker.id)):
		blocker = null  # wypad konnicy (#20): własna brama i Barbakan przed nią (#615) to przejście
	if blocker != null:
		# budynek na drodze: z sąsiedniej kratki burzy go atakujący z atakiem
		if breach and UnitTypes.attack(f.unit) > 0 \
				and _in_range(f, tx, ty, maxi(1, range_of(f))):
			_strike_structure(f, blocker)
		else:
			var here := f.cell()
			_move_toward(f, here.x * BattleConfig.SUB + BattleConfig.SUB / 2, here.y * BattleConfig.SUB + BattleConfig.SUB / 2)
		return
	if f.x == tx and f.y == ty:
		f.path_index += 1
		return
	_move_toward(f, tx, ty)


func _objective_cell() -> Vector2i:
	if not structures.has(objective):
		return Vector2i(-1, -1)
	return structures[objective].rect.position


## Żywy budynek na kratce `c` albo null.
func _structure_at(c: Vector2i) -> Structure:
	if not _terrain.in_bounds(c):
		return null
	var id := _cells[c.y * _terrain.size + c.x]
	if id == 0 or not structures.has(id):
		return null
	var s := structures[id]
	return s if s.hp > 0 else null


## Ruch w stronę punktu, najpierw w osi z większą różnicą (całe podjednostki).
func _move_toward(f: Fighter, tx: int, ty: int) -> void:
	var step_len := step_of(f)
	if f.side == Side.ATTACKER and _mounted(f) and _in_caltrops(f.cell()):
		@warning_ignore("integer_division")
		step_len = maxi(1, step_len * TrapConfig.CALTROPS_SLOW_PERCENT / 100)
	if f.side == Side.ATTACKER and (filled.has(f.cell()) or pontoons.has(f.cell()) \
			or (bridges.has(f.cell()) and not RecruitmentConfig.PIECE_UNITS.has(f.unit))):
		pass  # kładka Cieśli (#105) dla ludzi, a zasypana fosa (#1343) i most (#1090) także dla machin: bez spowolnienia
	elif f.side == Side.ATTACKER and water_moat.has(f.cell()):
		@warning_ignore("integer_division")
		step_len = maxi(1, step_len * BattleConfig.WATER_MOAT_SPEED_PERCENT / 100)
	elif f.side == Side.ATTACKER and moat.has(f.cell()):
		@warning_ignore("integer_division")
		step_len = maxi(1, step_len * BattleConfig.MOAT_SPEED_PERCENT / 100)
	elif f.side == Side.ATTACKER and _in_neck(f.cell()):
		@warning_ignore("integer_division")
		step_len = maxi(1, step_len * BattleConfig.NECK_SPEED_PERCENT / 100)  # szyja Barbakanu (#615)
	if _on_stakes(f):
		# Częstokół (#390): konnica atakującego wolniej, razem z kolczatkami (50% × 50%)
		@warning_ignore("integer_division")
		step_len = maxi(1, step_len * BattleConfig.STAKES_SPEED_PERCENT / 100)
	if step_len > NEAR_MARGIN:
		_near_stale = true
	var dx := clampi(tx - f.x, -step_len, step_len)
	var dy := clampi(ty - f.y, -step_len, step_len)
	# woda jest nieprzechodnia (#248): krok, który kończy się w wodzie, idzie drugą osią albo wcale
	if absi(tx - f.x) >= absi(ty - f.y):
		if _dry(f.x + dx, f.y):
			f.x += dx
		elif dy != 0 and _dry(f.x, f.y + dy):
			f.y += dy
	else:
		if _dry(f.x, f.y + dy):
			f.y += dy
		elif dx != 0 and _dry(f.x + dx, f.y):
			f.x += dx


## Artyleria w marszu przez umocnienia (#751, ADR 0088): budynku zagradzającego drogę nie bije z sąsiedniej kratki,
## bo ta leży w martwej strefie. Pierwszy żywy budynek na reszcie ścieżki ostrzeliwuje z miejsca, gdy jest w pierścieniu
## zasięgu, a gdy jest bliżej niż minimum, machina cofa się od niego o krok (_back_off). Dalszy niż zasięg: marsz
## (false).
func _artillery_blocker(f: Fighter) -> bool:
	for i in range(f.path_index, f.path.size()):
		var s := _structure_at(f.path[i])
		if s == null:
			continue
		if _rect_in_range(f, s.rect, range_of(f)):
			_strike_structure(f, s)  # donżonu Haubica i Rakiety nie biją: stoją w zasięgu (#1089)
			return true
		if _too_close(f, _rect_dist2(f, s.rect)):
			_back_off(f, s.rect)
			return true
		return false
	return false


## Krok jednostki `f` od prostokąta kratek `r` (#751): na kratkę po przeciwnej stronie niż najbliższa kratka `r`
## (po skosie, a gdy tam nie da się stanąć, wzdłuż jednej osi). Bez wolnej kratki stoi.
func _back_off(f: Fighter, r: Rect2i) -> void:
	var c := f.cell()
	var near := Vector2i(clampi(c.x, r.position.x, r.end.x - 1), clampi(c.y, r.position.y, r.end.y - 1))
	var away := Vector2i(signi(c.x - near.x), signi(c.y - near.y))
	for d: Vector2i in [away, Vector2i(away.x, 0), Vector2i(0, away.y)]:
		if d == Vector2i.ZERO or not _free_ground(c + d):
			continue
		var to := c + d
		_move_toward(f, to.x * BattleConfig.SUB + BattleConfig.SUB / 2, to.y * BattleConfig.SUB + BattleConfig.SUB / 2)
		return


## Czy punkt (`x`, `y`) w podjednostkach leży na lądzie (most to ląd), poza przeszkodą (#408).
func _dry(x: int, y: int) -> bool:
	if x < 0 or y < 0:
		return false
	@warning_ignore("integer_division")
	var c := Vector2i(x / BattleConfig.SUB, y / BattleConfig.SUB)
	return _terrain.is_walkable(c) and not obstacles.has(c)


## Czy punkt (`tx`, `ty`) leży w zasięgu `cells` kratek od jednostki i nie w jej martwej strefie (min_range_of, #751).
func _in_range(f: Fighter, tx: int, ty: int, cells: int) -> bool:
	var r := maxi(1, cells) * BattleConfig.SUB
	var d := _dist2(f.x, f.y, tx, ty)
	return d <= r * r and not _too_close(f, d)


## Czy kwadrat odległości `d2` (podjednostki) leży w martwej strefie jednostki `f` (#751, ADR 0088).
func _too_close(f: Fighter, d2: int) -> bool:
	var m := min_range_of(f) * BattleConfig.SUB
	return d2 < m * m


static func _dist2(ax: int, ay: int, bx: int, by: int) -> int:
	return (ax - bx) * (ax - bx) + (ay - by) * (ay - by)


## Uderzenie `f` w jednostkę `enemy`, gdy broń jest gotowa. Strzelec z salwą oddziału (#1001) tylko celuje, a strzał
## pada na końcu kroku (_fire_volleys).
func _strike_unit(f: Fighter, enemy: Fighter) -> void:
	if _stepping and BattleConfig.SQUAD_VOLLEY_UNITS.has(f.unit) and f.wet == 0 and not _with_bayonet(f, enemy):
		_aiming.get_or_add(_squad_key(f.side, f.squad), []).append([f, enemy])
		return
	_land_strike(f, enemy)


## Salwy oddziałów (#1001, ADR 0225): nabici strzelcy oddziału strzelają razem. Czekają tylko na tych, którzy nabiją,
## zanim najdłużej czekającemu minie SQUAD_VOLLEY_WAIT_TICKS, i tylko gdy razem będzie ich co najmniej SQUAD_VOLLEY_MIN.
func _fire_volleys() -> void:
	for key: int in _aiming:
		var ready: Array[Array] = []
		var waited := 0
		for pair: Array in _aiming[key]:
			var f: Fighter = pair[0]
			if f.cooldown > 0 or not f.alive():
				continue
			if f.aim_last != tick - 1:
				f.aim_from = tick
			f.aim_last = tick
			waited = maxi(waited, tick - f.aim_from)
			ready.append(pair)
		var late := 0
		for pair: Array in _aiming[key]:
			var f: Fighter = pair[0]
			if f.alive() and f.cooldown > 0 and f.cooldown <= BattleConfig.SQUAD_VOLLEY_WAIT_TICKS - waited:
				late += 1
		if late > 0 and ready.size() + late >= BattleConfig.SQUAD_VOLLEY_MIN:
			continue
		var percent := BattleConfig.SQUAD_VOLLEY_PERCENT if ready.size() >= BattleConfig.SQUAD_VOLLEY_MIN else 100
		for pair: Array in ready:
			var f: Fighter = pair[0]
			var enemy := _volley_target(f, pair[1] as Fighter)
			if enemy != null:
				_land_strike(f, enemy, percent)
	_aiming.clear()


## Cel strzelca `f` w salwie: `enemy`, a gdy padł od wcześniejszych kul, najbliższy wróg w zasięgu albo null.
func _volley_target(f: Fighter, enemy: Fighter) -> Fighter:
	if enemy.alive():
		return enemy
	var next := _enemy_for(f)
	var s: Structure = structures.get(f.wall, null)
	var reach := range_of(f) + (station_range_bonus(s.kind) if s != null else 0)
	return next if next != null and _in_range(f, next.x, next.y, reach) else null


## Wykonuje uderzenie `f` w `enemy`; `percent` to premia salwy oddziału (#1001), 100 bez niej.
func _land_strike(f: Fighter, enemy: Fighter, percent: int = 100) -> void:
	if f.cooldown > 0 or f.deploy > 0:
		return
	var bayonet := _with_bayonet(f, enemy)
	if f.side == Side.DEFENDER and _shields_up() and range_of(f) >= BattleConfig.RANGED_MIN_RANGE and not bayonet:
		# Osłona (#106): strzelec obrońcy bije osłonę stojącą przy celu, jeśli ją dosięgnie
		var shield := _shield_for(enemy)
		var st: Structure = structures.get(f.wall, null)
		var bonus := station_range_bonus(st.kind) if st != null else 0
		if shield != enemy and _in_range(f, shield.x, shield.y, range_of(f) + bonus):
			enemy = shield
			bayonet = _with_bayonet(f, enemy)  # osłona może stać o 1 kratkę, choć cel stał dalej
	f.cooldown = _drum_ticks(f, BattleConfig.ATTACK_COOLDOWN_TICKS) if bayonet else reload_of(f)
	if (BattleConfig.AREA_UNITS.has(f.unit) and f.wet == 0) or _with_canister(f, enemy):
		_area_hit(f, enemy.cell(), enemy)  # Perriera i Mangonela (#105), kartacze (#1089): obszar 3×3 wokół celu
		return
	@warning_ignore("integer_division")
	var dmg := unit_damage(f, enemy) * percent / 100
	var lit := shoots_fire_arrows(f)
	var hit_percent := perk_unit_percent(f, enemy)
	if f.side == Side.DEFENDER and range_of(f) >= BattleConfig.RANGED_MIN_RANGE and not bayonet \
			and _fire_arrows_near(f.cell()):
		@warning_ignore("integer_division")
		dmg = dmg * TrapConfig.FIRE_ARROWS_PERCENT / 100
		_ignite_arrow_target(enemy)
	elif lit:
		@warning_ignore("integer_division")
		hit_percent = hit_percent * BattleConfig.FIRE_ARROW_PERCENT / 100  # razem z rozrzutem, jak małe perki
	if lit and BattleConfig.FIRE_ARROW_BURNS.has(enemy.unit):
		_ignite(enemy)
	var shot := range_of(f) >= BattleConfig.RANGED_MIN_RANGE and not bayonet  # przed `charged`: salwa Hajduka (#961) to strzał
	var caracole := BattleConfig.CARACOLE_UNITS.has(f.unit)
	shot = shot or (caracole and f.wet == 0)  # pistolet Rajtara (#965) strzela z 2 kratek
	_hurt(enemy, _sharpened(f, _strike(f, dmg, hit_percent)))
	if caracole and shot:  # karakol tylko po strzale; z mokrym prochem bije kolbą i zostaje
		_caracole_turn(f, enemy)
	f.charged = f.charged or f.wet == 0  # z mokrym prochem (#1273) Hajduk zachowuje salwę
	if shot:
		_dismount(f)
		_record(Fx.SHOT, FX_FIRE_ARROW if lit else f.unit, f.x, f.y, enemy.x, enemy.y)


## Czy `f` bije `enemy` bagnetem (A17, #1087): wróg stoi o 1 kratkę i żaden z nich nie jest na stanowisku.
func _with_bayonet(f: Fighter, enemy: Fighter) -> bool:
	return BattleConfig.BAYONET_UNITS.has(f.unit) and has_tech(f.side, "A17") and f.wall == 0 and enemy.wall == 0 \
			and _in_range(f, enemy.x, enemy.y, 1)


## Czy `f` bije `enemy` kartaczami (#1089, ADR 0184): wróg najdalej o CANISTER_RANGE kratek, poza martwą strefą.
func _with_canister(f: Fighter, enemy: Fighter) -> bool:
	return BattleConfig.CANISTER_UNITS.has(f.unit) and _in_range(f, enemy.x, enemy.y, BattleConfig.CANISTER_RANGE)


## Obrażenia `dmg` od artylerii albo działa w baszcie w `t`: Woltyżer w szyku rozproszonym dostaje
## SKIRMISH_LINE_PERCENT% (#1087, ADR 0179).
static func artillery_damage(t: Fighter, dmg: int) -> int:
	if BattleConfig.SKIRMISH_LINE_UNITS.has(t.unit):
		@warning_ignore("integer_division")
		return dmg * BattleConfig.SKIRMISH_LINE_PERCENT / 100
	return dmg


## Amunicja obrońcy ze zbrojowni na starcie bitwy (#504): bez strzał wieże, donżon i łucznicy, a bez
## bełtów Kusznicy strzelają NO_ARROWS_FIRE_PERCENT% tempa. Null (zamek-bot) zostawia pełne tempo.
func set_ammo(goods: Goods) -> void:
	arrow_fire_percent = goods.fire_rate_percent() if goods != null else 100
	bolt_fire_percent = goods.bolt_fire_rate_percent() if goods != null else 100


## Ticki między uderzeniami wojownika `f`: reload_ticks(), a dla strzelca obrońcy bez amunicji w zbrojowni
## odpowiednio dłużej (arrow_fire_percent / bolt_fire_percent, #504). Atakujący płaci amunicję przy rekrutacji.
func reload_of(f: Fighter) -> int:
	var ticks := reload_ticks(f.unit)
	# perki (#1184): Zapas strzał i Artylerzysta
	if _shooter(f.unit) and general_perk(f.side, Generals.Perk.FULL_QUIVERS):
		@warning_ignore("integer_division")
		ticks = ticks * 100 / Generals.FULL_QUIVERS_RATE_PERCENT
	if BattleConfig.ARTILLERY.has(f.unit) and general_perk(f.side, Generals.Perk.GUNNER):
		@warning_ignore("integer_division")
		ticks = ticks * 100 / Generals.GUNNER_RATE_PERCENT
	if f.side != Side.DEFENDER:
		return _drum_ticks(f, ticks)
	var percent := 100
	if BattleConfig.ARROW_UNITS.has(f.unit):
		percent = arrow_fire_percent
	elif BattleConfig.BOLT_UNITS.has(f.unit):
		percent = bolt_fire_percent
	@warning_ignore("integer_division")
	return ticks * 100 / maxi(1, percent)


## Ticki między uderzeniami jednostki `unit`: ATTACK_COOLDOWN_TICKS, a dla wolno przeładowujących
## (SLOW_RELOAD_UNITS, Kusznik, #467) SLOW_RELOAD_PERCENT% tego, a artyleria (#105) RELOAD_S sekund.
func reload_ticks(unit: int) -> int:
	if BattleConfig.RELOAD_S.has(unit):
		return int(BattleConfig.RELOAD_S[unit]) * BattleConfig.TICK_HZ  # artyleria (#105)
	if BattleConfig.SLOW_RELOAD_UNITS.has(unit):
		@warning_ignore("integer_division")
		return BattleConfig.ATTACK_COOLDOWN_TICKS * BattleConfig.SLOW_RELOAD_PERCENT / 100
	return BattleConfig.ATTACK_COOLDOWN_TICKS


## Czy `f` jedzie konno: klasa szybka i nie zsiadł (Dragon, #1255). Pieszego Dragona nie spowalnia kolczatka ani
## Częstokół i nie przyspiesza A7.
func _mounted(f: Fighter) -> bool:
	return UnitTypes.unit_class(f.unit) == RecruitmentConfig.UnitClass.FAST and not f.dismounted


## Dragon (BattleConfig.DISMOUNT_UNITS, #1255, ADR 0206) zsiada na stałe przy pierwszym strzale.
func _dismount(f: Fighter) -> void:
	if BattleConfig.DISMOUNT_UNITS.has(f.unit):
		f.dismounted = true


## Obrażenia uderzenia `f` w `enemy` przed rozrzutem: przewagi klas (#87) i cechy jednostek (#15, #92).
func unit_damage(f: Fighter, enemy: Fighter) -> int:
	var dmg := UnitTypes.damage(f.unit, enemy.unit)
	if enemy.dismounted and UnitTypes.ANTI_CAVALRY.has(f.unit):
		@warning_ignore("integer_division")
		dmg = dmg * 100 / UnitTypes.ANTI_CAVALRY_PERCENT  # pieszy Dragon (#1255): drzewce bez ×2
	var bayonet := _with_bayonet(f, enemy)
	var ranged := range_of(f) >= BattleConfig.RANGED_MIN_RANGE and not bayonet
	if bayonet:
		@warning_ignore("integer_division")
		dmg = dmg * BattleConfig.BAYONET_PERCENT / 100
	elif f.wet > 0:
		dmg = wet_melee(f.unit, dmg)
	if BattleConfig.ARTILLERY.has(f.unit):
		dmg = artillery_damage(enemy, dmg)
	if BattleConfig.CHARGE_UNITS.has(f.unit) and not f.charged and (BattleConfig.CHARGE_UNBREAKABLE.has(f.unit)
			or not BattleConfig.CHARGE_STOPPERS.has(enemy.unit)):
		dmg = dmg * BattleConfig.CHARGE_PERCENT / 100
		if general_is(f.side, Generals.Kind.CAVALRY_MASTER):
			@warning_ignore("integer_division")
			dmg = dmg * Generals.CAVALRY_CHARGE_PERCENT / 100  # Mistrz konnicy (#600)
	if ranged and not BattleConfig.SHIELD_PIERCING.has(f.unit) and _behind_shields(enemy):
		dmg = dmg * BattleConfig.SHIELD_WALL_PERCENT / 100
	if ranged:
		dmg = mantlet_damage(enemy, dmg)  # Kot (#105, ADR 0046)
	if ranged and enemy.wall != 0:
		dmg = station_arrow_damage(dmg, enemy.side == Side.DEFENDER and has_tech(Side.DEFENDER, "O5"),
				enemy.side == Side.DEFENDER and has_tech(Side.DEFENDER, "O6"))
	elif ranged:
		dmg = covered_way_damage(enemy, dmg)
	if not ranged and enemy.unit == UnitTypes.Unit.GAMBESON_WARRIOR:
		dmg = dmg * BattleConfig.GAMBESON_MELEE_PERCENT / 100
	if _infantry(f.unit) and general_is(f.side, Generals.Kind.CHIEF):
		dmg = dmg * Generals.CHIEF_DAMAGE_PERCENT / 100  # Wódz drużyny (#31): piechota +10%
	if f.side == Side.ATTACKER and _infantry(f.unit) and general_is(f.side, Generals.Kind.CONDOTTIERO):
		@warning_ignore("integer_division")
		dmg = dmg * Generals.CONDOTTIERO_INFANTRY_PERCENT / 100  # Kondotier (#111): piechota ataku +5%
	if ranged and f.side == Side.DEFENDER and f.wall != 0 and general_is(f.side, Generals.Kind.MOTTE_WARDEN) \
			and is_motte(structures.get(f.wall) as Structure):
		@warning_ignore("integer_division")
		dmg = dmg * Generals.MOTTE_ARCHER_PERCENT / 100  # Strażnik motte (#600): strzelcy na baszcie i Kopcu
	if ranged and general_perk(enemy.side, Generals.Perk.CAREFUL):
		dmg = dmg * Generals.CAREFUL_ARROW_PERCENT / 100  # Ostrożny (#31): −15% od strzał
	if ranged and enemy.unit == UnitTypes.Unit.SHIELDBEARER and general_is(enemy.side, Generals.Kind.SHIELD_MASTER):
		@warning_ignore("integer_division")
		dmg = dmg * Generals.SHIELD_MASTER_ARROW_PERCENT / 100  # Mistrz tarcz (#826): Tarczownik od strzał
	if ranged:
		dmg = _ruler_arrow_damage(enemy, dmg)
	if ranged and not BattleConfig.GRENADE_UNITS.has(f.unit):
		dmg = exposed_damage(enemy, dmg)  # Stok (#1085) i fosa wodna (#1271): strzały i kule, nie granaty
	dmg = _innate_damage(f, _age_six_general(f, _cavalry_colonel(f, _wagon_hetman(f, _bow_master(f, _crossbow_master(f, dmg))))))
	return morale_damage(f, _conqueror(f, _knightly_damage(f, dmg)))


## Strzały i kule w strzelca obrońcy na Drodze krytej (#1257, ADR 0210): BattleConfig.covered_way_arrow_percent. O5 i O6 jej
## nie wzmacniają, a wręcz bije się go bez osłony. Atakujący i inne klasy obrońcy nie mają z niej nic.
func covered_way_damage(enemy: Fighter, dmg: int) -> int:
	if enemy.side != Side.DEFENDER or not covered_way.has(enemy.cell()) \
			or UnitTypes.unit_class(enemy.unit) != RecruitmentConfig.UnitClass.RANGED:
		return dmg
	@warning_ignore("integer_division")
	return dmg * BattleConfig.covered_way_arrow_percent(covered_way[enemy.cell()]) / 100


## Mistrz kuszników (#789): Kusznik i Strzelec konny (#624) strony, którą dowodzi, biją o CROSSBOW_MASTER_PERCENT%
## mocniej (jednostki i budynki).
func _crossbow_master(f: Fighter, dmg: int) -> int:
	if (f.unit == UnitTypes.Unit.CROSSBOWMAN or f.unit == UnitTypes.Unit.MOUNTED_CROSSBOWMAN) \
			and general_is(f.side, Generals.Kind.CROSSBOW_MASTER):
		@warning_ignore("integer_division")
		return dmg * Generals.CROSSBOW_MASTER_PERCENT / 100
	return dmg


## Mistrz łuku (#826): Łucznik, Łucznik refleksyjny i Oszczepnik strony, którą dowodzi, biją o BOW_MASTER_PERCENT%
## mocniej (jednostki i budynki).
func _bow_master(f: Fighter, dmg: int) -> int:
	if BattleConfig.BOW_MASTER_UNITS.has(f.unit) and general_is(f.side, Generals.Kind.BOW_MASTER):
		@warning_ignore("integer_division")
		return dmg * Generals.BOW_MASTER_PERCENT / 100
	return dmg


## Hetman taboru (#111): strzelec atakującego osłaniany przez Wóz wojenny (war_wagon_covers) bije o WAGON_HETMAN_PERCENT%
## mocniej (jednostki i budynki). Najpierw generał, bo szukanie wozu kosztuje.
func _wagon_hetman(f: Fighter, dmg: int) -> int:
	if f.side == Side.ATTACKER and general_is(f.side, Generals.Kind.WAGON_HETMAN) and war_wagon_covers(f):
		@warning_ignore("integer_division")
		return dmg * Generals.WAGON_HETMAN_PERCENT / 100
	return dmg


## Pułkownik jazdy (#114): Husarz, Rajtar, Dragon (także pieszy), Ułan i Kirasjer (#1088) atakującego biją o CAVALRY_COLONEL_PERCENT% mocniej
## (jednostki i budynki, nie tylko w szarży, bo Rajtar i Dragon nie szarżują).
func _cavalry_colonel(f: Fighter, dmg: int) -> int:
	if f.side == Side.ATTACKER and Generals.COLONEL_UNITS.has(f.unit) and general_is(f.side, Generals.Kind.CAVALRY_COLONEL):
		@warning_ignore("integer_division")
		return dmg * Generals.CAVALRY_COLONEL_PERCENT / 100
	return dmg


## Generał artylerii i Pułkownik gwardii (#117): FIELD_ARTILLERY albo GUARD_UNITS atakującego biją mocniej (jednostki
## i budynki, także w obszarze Haubicy, kartaczy i granatu).
func _age_six_general(f: Fighter, dmg: int) -> int:
	if f.side != Side.ATTACKER:
		return dmg
	if Generals.FIELD_ARTILLERY.has(f.unit) and general_is(f.side, Generals.Kind.ARTILLERY_GENERAL):
		@warning_ignore("integer_division")
		return dmg * Generals.ARTILLERY_GENERAL_PERCENT / 100
	if Generals.GUARD_UNITS.has(f.unit) and general_is(f.side, Generals.Kind.GUARD_COLONEL):
		@warning_ignore("integer_division")
		return dmg * Generals.GUARD_COLONEL_PERCENT / 100
	return dmg


## Perk wrodzony władcy strony `f` w zadawanych obrażeniach (Konung, #1213, i de Molay, #1430: klasa strzelecka -10%,
## Jan i Mieszko, #1353, Saladyn, #1408, von Jungingen, #1430, i Ieyasu, #1454: piechota, a u Al-Mansura i Nobunagi konnica), w jednostki i budynki.
func _innate_damage(f: Fighter, dmg: int) -> int:
	return Rulers.dealt_damage(dmg, f.unit, ruler_of(f.side), f.side == Side.DEFENDER, _mounted(f))


## Perk wrodzony władcy strony `target` w obrażeniach od strzały albo kuli, także z wieży (Konung, #1213: ciężka piechota,
## Jan, #1353: konnica w ataku).
func _ruler_arrow_damage(target: Fighter, dmg: int) -> int:
	return Rulers.arrow_damage(dmg, target.unit, ruler_of(target.side), target.side == Side.ATTACKER and _mounted(target))


## Mistrz oblężniczy (#789): artyleria strony, którą dowodzi, bije umocnienia (fortification) o SIEGE_MASTER_PERCENT%
## mocniej, także w obszarze Perriery i Mangoneli.
func _siege_master(f: Fighter, s: Structure, dmg: int) -> int:
	if BattleConfig.ARTILLERY.has(f.unit) and fortification(s.kind) and general_is(f.side, Generals.Kind.SIEGE_MASTER):
		@warning_ignore("integer_division")
		return dmg * Generals.SIEGE_MASTER_PERCENT / 100
	return dmg


## Obrażenia od strzał `dmg` w obrońcę na stanowisku (mur, wieża, Kopiec, donżon): WALL_ARROW_PERCENT, potem
## O5 Hurdycje i O6 Blanki i krenelaż (#442), po kolei w liczbach całkowitych (100 → 60, 54, 45 albo 40).
static func station_arrow_damage(dmg: int, o5: bool, o6: bool) -> int:
	@warning_ignore("integer_division")
	var out := dmg * BattleConfig.WALL_ARROW_PERCENT / 100
	if o5:
		@warning_ignore("integer_division")
		out = out * BattleConfig.O5_WALL_ARROW_PERCENT / 100
	if o6:
		@warning_ignore("integer_division")
		out = out * BattleConfig.O6_WALL_ARROW_PERCENT / 100
	return out


## Wysokie morale (powyżej MORALE_HIGH): +10% obrażeń (#98), co najmniej +1, żeby premia działała
## też przy słabych atakach (łucznik 7, tarczownik 5).
func morale_damage(f: Fighter, dmg: int) -> int:
	if dmg > 0 and squad_morale(f.side, f.squad) > BattleConfig.MORALE_HIGH:
		@warning_ignore("integer_division")
		return dmg + maxi(1, dmg * (BattleConfig.MORALE_HIGH_DAMAGE_PERCENT - 100) / 100)
	return dmg


## Czy jednostka stoi za ścianą tarcz: sama jest Tarczownikiem albo Pawężnikiem (SHIELD_WALL_UNITS)
## albo ma takiego żywego sojusznika swojej strony w promieniu 1 kratki.
func _behind_shields(target: Fighter) -> bool:
	if BattleConfig.SHIELD_WALL_UNITS.has(target.unit):
		return true
	var r := BattleConfig.SUB
	for o in fighters:
		if o.side == target.side and o.alive() and BattleConfig.SHIELD_WALL_UNITS.has(o.unit) \
				and absi(o.x - target.x) <= r and absi(o.y - target.y) <= r:
			return true
	return false


func _strike_structure(f: Fighter, s: Structure) -> void:
	if f.cooldown > 0 or f.deploy > 0 or BattleConfig.NO_BUILDING_UNITS.has(f.unit) or _spares(f.unit, s):
		return  # Harcownik (#817) budynków nie bije, a Haubica i Rakiety donżonu (#1089)
	f.cooldown = reload_of(f)
	if BattleConfig.AREA_UNITS.has(f.unit) and f.wet == 0:
		_area_hit(f, impact_cell(f, s.rect))  # Perriera i Mangonela (#105): obszar 3×3
		return
	var ranged := range_of(f) >= BattleConfig.RANGED_MIN_RANGE  # przed `charged`: salwa Hajduka (#961) to strzał
	s.hp -= _strike(f, structure_hit(f, s), perk_structure_percent(f, s))
	f.charged = f.charged or f.wet == 0  # szarża to pierwsze uderzenie w ogóle, także w umocnienie; mokry proch: jak w _strike_unit
	if ranged:
		_dismount(f)
	if record_fx:
		var hx := clampi(f.x, s.rect.position.x * BattleConfig.SUB, s.rect.end.x * BattleConfig.SUB - 1)
		var hy := clampi(f.y, s.rect.position.y * BattleConfig.SUB, s.rect.end.y * BattleConfig.SUB - 1)
		_record(Fx.SHOT if ranged else Fx.HIT, f.unit, f.x, f.y, hx, hy)
	if f.unit == UnitTypes.Unit.FIRE_RAISER:
		_set_alight(s)
	if s.hp <= 0:
		_destroy(s)


## Obrażenia uderzenia `f` w budynek `s` przed rozrzutem: tabela kul, A1 Topory przeciw drewnu, Mistrz taranów
## (#600: Taran w bramę), Mistrz oblężniczy i Mistrz kuszników (#789), morale, Zdobywca, Pogromca murów
## (#644) i rycerskość.
func structure_hit(f: Fighter, s: Structure) -> int:
	var dmg := ball_damage(f, s, structure_damage(f.unit, s.kind, s.level))
	if f.wet > 0:
		dmg = wet_melee(f.unit, UnitTypes.attack(f.unit))  # kolba (#1273), bez garnka z ogniem i granatu
	if BattleConfig.AXE_UNITS.has(f.unit) and BuildingTypes.is_wooden_at(s.kind, s.level) and has_tech(f.side, "A1"):
		@warning_ignore("integer_division")
		dmg = dmg * doctrine_percent(f.side, "A1", BattleConfig.A1_WOOD_PERCENT) / 100
	if f.unit == UnitTypes.Unit.RAM and s.kind == BuildingTypes.Kind.GATE and general_is(f.side, Generals.Kind.RAM_MASTER):
		@warning_ignore("integer_division")
		dmg = dmg * Generals.RAM_GATE_PERCENT / 100
	if f.unit == UnitTypes.Unit.FIRE_RAISER and general_is(f.side, Generals.Kind.FIRE_LORD):
		@warning_ignore("integer_division")
		dmg = dmg * Generals.FIRE_LORD_PERCENT / 100  # Mistrz ognia (#826): Podpalacz w budynki
	dmg = _innate_damage(f, _age_six_general(f, _cavalry_colonel(f, _wagon_hetman(f, _bow_master(f,
			_crossbow_master(f, _siege_master(f, s, dmg)))))))
	return morale_damage(f, _breaker(f, _conqueror(f, _knightly_damage(f, dmg))))


## Obrażenia jednostki `unit` w budynek `kind` na poziomie `level` przed rozrzutem (#15): topór ×1,5
## przeciw drewnu (od poziomu 11 mur, baszta i donżon są z kamienia, ADR 0026), Taran tylko w bramy i Barbakan (#615),
## Petardier (#1262) tylko w nie i za PETARD_DAMAGE, Minier (#1090) tylko pod to, co umie zaminować (minable). Garnek
## Ogniomistrza (#625, ADR 0077) bije drewno ×2 (FIRE_POT_VS_WOOD_PERCENT). Ogień stromy (STEEP_FIRE_UNITS) słabiej bije
## Kazamatę, a granat mocniej Kazamatę i Redutę (#1085, ADR 0180). Od epoki V dochodzi BattleConfig.siege_percent (ADR 0248),
## ale nie do petardy ani miny.
static func structure_damage(unit: int, kind: int, level: int = 0) -> int:
	if unit == UnitTypes.Unit.RAM and kind != BuildingTypes.Kind.GATE and kind != BuildingTypes.Kind.BARBICAN:
		return 0
	if BattleConfig.PETARDIERS.has(unit):
		return BattleConfig.PETARD_DAMAGE if _petard_kind(kind) else 0
	if BattleConfig.POWDER_MINERS.has(unit):
		return BattleConfig.POWDER_MINE_DAMAGE if minable(unit, kind) else 0
	if BattleConfig.WALL_ONLY.has(unit) and not _siege_kind(unit, kind):
		return 0  # Trebusz (#105), Bombarda (#626) i Kartauna (#1260) biją tylko umocnienia
	var dmg := UnitTypes.attack(unit)
	if BattleConfig.AXE_UNITS.has(unit) and BuildingTypes.is_wooden_at(kind, level):
		dmg = dmg * BattleConfig.AXE_VS_WOOD_PERCENT / 100
	if BattleConfig.FIRE_POT_UNITS.has(unit) and BuildingTypes.is_wooden_at(kind, level):
		@warning_ignore("integer_division")
		dmg = dmg * BattleConfig.FIRE_POT_VS_WOOD_PERCENT / 100
	if kind == BuildingTypes.Kind.CASEMATE and BattleConfig.STEEP_FIRE_UNITS.has(unit):
		@warning_ignore("integer_division")
		dmg = dmg * BattleConfig.CASEMATE_STEEP_PERCENT / 100
	if BattleConfig.GRENADE_UNITS.has(unit) and BattleConfig.GRENADE_WEAK_KINDS.has(kind):
		@warning_ignore("integer_division")
		dmg = dmg * BattleConfig.GRENADE_VS_WEAK_PERCENT / 100
	@warning_ignore("integer_division")
	return dmg * BattleConfig.siege_percent(unit, level) / 100


## Obrażenia `dmg` strzelca `f` w budynek `s` według tabeli kul (#612, ADR 0076): działa (BattleConfig.BALL_UNITS)
## dostają procent materiału celu, a strona z A14 Kule żeliwne więcej przeciw kamieniowi; kula znad Stoku (#1085, ricochet)
## zadaje GLACIS_BALL_PERCENT% tego, a w budynek pod osłoną stojącego Rawelinu (#1256, ravelin_cover) RAVELIN_BALL_PERCENT%.
## Inne jednostki bez zmian.
func ball_damage(f: Fighter, s: Structure, dmg: int) -> int:
	if not BattleConfig.BALL_UNITS.has(f.unit):
		return dmg
	@warning_ignore("integer_division")
	var out := dmg * ball_percent(f.side, s) / 100
	if ricochet(f.cell(), impact_cell(f, s.rect)):
		@warning_ignore("integer_division")
		out = out * BattleConfig.GLACIS_BALL_PERCENT / 100
	if ravelin_cover(s):
		@warning_ignore("integer_division")
		out = out * BattleConfig.RAVELIN_BALL_PERCENT / 100
	return out


## Czy budynek `kind` może stać pod osłoną Rawelinu (#1256, ADR 0207): Mur, Brama albo baszta w linii muru.
static func ravelin_covers(kind: int) -> bool:
	return kind == BuildingTypes.Kind.PALISADE or kind == BuildingTypes.Kind.GATE or BuildingTypes.is_tower(kind)


## Czy budynek `s` jest teraz pod osłoną Rawelinu (#1256, ADR 0207): stoi przy nim (_link_ravelins) co najmniej jeden
## Rawelin, który jeszcze nie padł. Kilka Rawelinów liczy się raz.
func ravelin_cover(s: Structure) -> bool:
	for id: int in _ravelin_cover.get(s.id, []):
		if structures[id].hp > 0:
			return true
	return false


## Osłona Rawelinów obrońcy (#1256): budynek z ravelin_covers, który ma kratkę najwyżej BattleConfig.RAVELIN_COVER_CELLS
## kratek od kratki Rawelinu, trafia do _ravelin_cover. Kolejność id jest stała (rosnąco).
func _link_ravelins() -> void:
	var ravelins: Array[int] = []
	for id: int in structures:
		if structures[id].kind == BuildingTypes.Kind.RAVELIN:
			ravelins.append(id)
	if ravelins.is_empty():
		return
	ravelins.sort()
	var ids: Array[int] = []
	ids.assign(structures.keys())
	ids.sort()
	for id: int in ids:
		var s: Structure = structures[id]
		if not ravelin_covers(s.kind):
			continue
		for r: int in ravelins:
			if structures[r].rect.grow(BattleConfig.RAVELIN_COVER_CELLS).intersects(s.rect):
				if not _ravelin_cover.has(id):
					_ravelin_cover[id] = []
				_ravelin_cover[id].append(r)


## Czy kula z kratki `from` w kratkę `hit` rykoszetuje na Stoku (#1085, ADR 0180): któraś z GLACIS_REACH ostatnich kratek
## jej toru przed celem to Stok. Tor idzie po kratkach dłuższej osi, w liczbach całkowitych, bez kratki strzelca i celu.
## Kilka kratek Stoku na torze liczy się raz.
func ricochet(from: Vector2i, hit: Vector2i) -> bool:
	if glacis.is_empty():
		return false
	var d := from - hit
	var n := maxi(absi(d.x), absi(d.y))
	for k in range(1, mini(BattleConfig.GLACIS_REACH, n - 1) + 1):
		@warning_ignore("integer_division")
		var c := hit + Vector2i((2 * d.x * k + signi(d.x) * n) / (2 * n), (2 * d.y * k + signi(d.y) * n) / (2 * n))
		if glacis.has(c):
			return true
	return false


## Obrażenia `dmg` od strzały albo kuli obrońcy w `t`: atakujący na Stoku (#1085) i w fosie wodnej (#1271, ADR 0195) jest
## odsłonięty i dostaje o BattleConfig.glacis_exposed_percent / water_moat_exposed_percent(poziom)% więcej. Kładka Cieśli
## (#105) i most Pontoniera (#1090) znoszą premię fosy.
func exposed_damage(t: Fighter, dmg: int) -> int:
	if t.side != Side.ATTACKER or t.aboard != 0:
		return dmg
	var c := t.cell()
	var percent := 0
	if glacis.has(c):
		percent = BattleConfig.glacis_exposed_percent(glacis[c])
	elif _in_water(c):
		percent = BattleConfig.water_moat_exposed_percent(water_moat[c])
	@warning_ignore("integer_division")
	return dmg * (100 + percent) / 100


## Procent obrażeń kuli strony `side` w budynek `s`: materiał z O13 i O15 obrońcy (mur obniżony, Kurtyna ziemna),
## A14 strony strzelającej.
func ball_percent(side: int, s: Structure) -> int:
	var lowered := has_tech(Side.DEFENDER, "O13")
	var curtain := has_tech(Side.DEFENDER, "O15")
	return BattleConfig.ball_percent(BattleConfig.material_of(s.kind, s.level, lowered, curtain), has_tech(side, "A14"))


## Podpala drewniany budynek, który jeszcze nie płonie. Płonącego nie podpala od nowa: częste trafienia odsuwałyby
## obrażenia i przejście ognia na sąsiadów bez końca (LEKCJE, L33).
func _set_alight(s: Structure) -> void:
	if s.burning == 0 and BuildingTypes.is_wooden_at(s.kind, s.level):
		s.burning = BattleConfig.FIRE_S * BattleConfig.TICK_HZ


## Płonący budynek traci FIRE_DAMAGE_PER_S punktów co sekundę, aż ogień zgaśnie albo budynek padnie.
## Po FIRE_SPREAD_S sekundach ogień przechodzi na sąsiednie drewno.
func _burn(s: Structure) -> void:
	s.burning -= 1
	if s.burning == (BattleConfig.FIRE_S - BattleConfig.FIRE_SPREAD_S) * BattleConfig.TICK_HZ:
		_spread_fire(s)
	if s.burning % BattleConfig.TICK_HZ == 0:
		s.hp -= BattleConfig.FIRE_DAMAGE_PER_S
		if s.hp <= 0:
			_destroy(s)


## Ogień z `s` zajmuje sąsiednie żywe drewniane budynki, które jeszcze nie płoną (#101).
## Kolejność budynków jest stała, więc rozprzestrzenianie też.
func _spread_fire(s: Structure) -> void:
	var near := s.rect.grow(1)
	for id: int in structures:
		var o := structures[id]
		if o != s and o.hp > 0 and near.intersects(o.rect):
			_set_alight(o)


## Taran (#15): nie walczy z jednostkami, jedzie do najbliższej żywej bramy i tylko ją bije.
## Inne budynki są dla niego nieprzechodnie; bez bram stoi. Petardier (#1262) robi to samo, tylko przejdzie fosę wodną jak
## konnica, a przy bramie zamiast bić podkłada petardę (_petard). Cel, którego petarda nie ruszy, zamienia na najbliższą bramę.
func _ram_act(f: Fighter, target_gate: Structure = null) -> void:
	var petard := BattleConfig.PETARDIERS.has(f.unit)
	if petard and target_gate != null and not _petard_kind(target_gate.kind):
		target_gate = null
	var gate := target_gate if target_gate != null and target_gate.hp > 0 else _nearest_gate(f)
	if gate == null:
		return
	gate = _barbican_before(gate)
	var gx := (gate.rect.position.x * 2 + gate.rect.size.x) * BattleConfig.SUB / 2
	var gy := (gate.rect.position.y * 2 + gate.rect.size.y) * BattleConfig.SUB / 2
	var reach := (maxi(gate.rect.size.x, gate.rect.size.y) + 2) * BattleConfig.SUB / 2
	if _dist2(f.x, f.y, gx, gy) <= reach * reach:
		if petard:
			_petard(f, gate)
		else:
			_strike_structure(f, gate)
		return
	f.repath_in -= 1
	if f.path.is_empty() or f.path_index >= f.path.size() or f.repath_in <= 0:
		f.path = (_rider_astar if petard else _machine_grid(f)).get_id_path(f.cell(), gate.rect.position)
		f.path_index = 1
		f.repath_in = BattleConfig.REPATH_TICKS
	if f.path_index >= f.path.size():
		return
	var next := f.path[f.path_index]
	if _waits_for_pontoon(f, next):
		return
	var tx := next.x * BattleConfig.SUB + BattleConfig.SUB / 2
	var ty := next.y * BattleConfig.SUB + BattleConfig.SUB / 2
	if f.x == tx and f.y == ty:
		f.path_index += 1
		return
	_move_toward(f, tx, ty)


## Czy petarda (#1262) działa na budynek `kind`: Brama i Barbakan.
static func _petard_kind(kind: int) -> bool:
	return kind == BuildingTypes.Kind.GATE or kind == BuildingTypes.Kind.BARBICAN


## Petarda (#1262, ADR 0217): Petardier `f` przy bramie `gate` wysadza ją raz i ginie w wybuchu. Liczy się jak zwykła strata
## (_count_loss), ale morale oddziału nie spada. Z mokrym prochem (#1273) czeka, aż wyschnie, a stojąc w fosie wychodzi
## najpierw na suchą kratkę przy bramie.
func _petard(f: Fighter, gate: Structure) -> void:
	f.target = 0
	if f.wet > 0:
		var dry := _dry_spot(f, gate)
		if dry.x >= 0:
			_walk(f, dry, dry.x * BattleConfig.SUB + BattleConfig.SUB / 2, dry.y * BattleConfig.SUB + BattleConfig.SUB / 2,
					false, _rider_astar)
		return
	if f.cooldown > 0:
		return
	_strike_structure(f, gate)
	f.hp = 0
	_count_loss(f)
	_blast_fx(gate.rect)


## Błysk wybuchu petardy albo miny na kratkach `rect` (tylko widok, record_fx).
func _blast_fx(rect: Rect2i) -> void:
	if record_fx:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				_trap_fx(Vector2i(x, y))


## Sucha kratka przy bramie `gate`, na którą Petardier `f` wychodzi z fosy: wolna, od zewnątrz murów, najbliższa jemu.
## (-1, -1), gdy stoi już na suchym albo takiej nie ma.
func _dry_spot(f: Fighter, gate: Structure) -> Vector2i:
	var best := Vector2i(-1, -1)
	var here := f.cell()
	if not _in_water(here):
		return best
	_ensure_inside()
	for c in _ring(gate.rect):
		if not _free_ground(c) or _in_water(c) or (not _inside.is_empty() and _inside[c.y * _terrain.size + c.x] == 1):
			continue
		if best.x < 0 or (c - here).length_squared() < (best - here).length_squared():
			best = c
	return best


## Czy kratka `c` to fosa wodna bez kładki Cieśli i mostu Pontoniera (#1273, #1090): tu proch moknie, a atakujący jest odsłonięty.
func _in_water(c: Vector2i) -> bool:
	return water_moat.has(c) and not bridges.has(c) and not pontoons.has(c)


## Żywy Barbakan przed Bramą `gate` (#615): Taran rozbija go najpierw; bez niego sama brama.
func _barbican_before(gate: Structure) -> Structure:
	for id: int in _barbican_gate:
		if _barbican_gate[id] == gate.id and structures[id].hp > 0:
			return structures[id]
	return gate


func _nearest_gate(f: Fighter) -> Structure:
	if _gates == null:
		_gates = TargetList.new()
		for id: int in structures:
			if structures[id].kind == BuildingTypes.Kind.GATE:
				_gates.add_point(structures[id], structures[id].rect.position * BattleConfig.SUB)
	return _gates.nearest(f.x, f.y, 0, _map_reach())


## Obrażenia z rozrzutem z RNG bitwy (90–110%) razy `percent` (perk dodatkowy, #1184), co najmniej 1 przy niezerowym
## ataku. Oba procenty w jednym dzieleniu, więc mała premia nie znika w zaokrągleniu.
func _roll(base: int, percent: int = 100) -> int:
	if base <= 0:
		return 0
	@warning_ignore("integer_division")
	return maxi(1, base * _rng.range_int(BattleConfig.DAMAGE_MIN_PERCENT, BattleConfig.DAMAGE_MAX_PERCENT) * percent / 10000)


## Strateg (#47, ADR 0224): procent obrażeń atakującego `f` z oddziału 2. albo dalszej fali.
func _strategist_percent(f: Fighter) -> int:
	if f.side != Side.ATTACKER or wave_of(f.squad) < RulerPerks.STRATEGIST_FROM_WAVE:
		return 100
	return RulerPerks.later_wave_percent(ruler_perk(Side.ATTACKER))


## Trafienie jednostki `f`: _roll z procentem perka `percent` i premiami Taktyka, Stratega, Sztabu (#117), Al-Mansura
## (#1408), de Molaya (#1430) i Nobunagi (#1454).
func _strike(f: Fighter, base: int, percent: int) -> int:
	@warning_ignore("integer_division")
	percent = percent * _tactician_percent(f) / 100 * _strategist_percent(f) / 100
	@warning_ignore("integer_division")
	percent = percent * Rulers.strike_percent(f.unit, ruler_of(f.side), f.side == Side.DEFENDER, _mounted(f)) / 100
	if general_perk(f.side, Generals.Perk.HEADQUARTERS):
		@warning_ignore("integer_division")
		percent = percent * Generals.HEADQUARTERS_PERCENT / 100
	return _roll(base, percent)


## A67 Ostrzenie broni (ADR 0244): obrażenia `dmg` żołnierza `f` w jednostkę z premią za poziom. Reszta z dzielenia czeka
## w `edge` na następne trafienie, bo przy słabych atakach (łucznik 7) kilka procent znikałoby w zaokrągleniu.
func _sharpened(f: Fighter, dmg: int) -> int:
	var level := tech_level(f.side, BattleConfig.WEAPONS_TECH)
	if level == 0 or not BattleConfig.is_soldier(f.unit):
		return dmg
	f.edge += dmg * BattleConfig.WEAPONS_PERCENT_PER_LEVEL * level
	@warning_ignore("integer_division")
	var extra := f.edge / 100
	f.edge %= 100
	return dmg + extra


func _destroy(s: Structure) -> void:
	if _drop_portcullis(s):
		return
	s.hp = 0
	if not BuildingTypes.is_wall_line(s.kind) and general_perk(Side.ATTACKER, Generals.Perk.INSPIRED):
		add_side_morale(Side.ATTACKER, Generals.INSPIRED_MORALE)  # Natchniony (#790): budynek bez odcinków muru
	s.burning = 0
	_record(Fx.COLLAPSE, s.kind, s.rect.position.x, s.rect.position.y, s.rect.size.x, s.rect.size.y)
	for y in range(s.rect.position.y, s.rect.end.y):
		for x in range(s.rect.position.x, s.rect.end.x):
			_cells[y * _terrain.size + x] = 0
			_astar.set_point_weight_scale(Vector2i(x, y), BattleConfig.FREE_PATH_WEIGHT)
			_ram_astar.set_point_solid(Vector2i(x, y), false)
			_rider_astar.set_point_solid(Vector2i(x, y), false)
			_retreat_astar.set_point_solid(Vector2i(x, y), false)
			if _pontoon_astar != null:
				_pontoon_astar.set_point_solid(Vector2i(x, y), false)
	for grid: AStarGrid2D in _areas:
		_areas[grid].open(s.rect)
	if _barbican_gate.has(s.id):
		for y in range(s.rect.position.y, s.rect.end.y):
			for x in range(s.rect.position.x, s.rect.end.x):
				neck[Vector2i(x, y)] = _barbican_gate[s.id]  # przedbramie staje się szyją (#615)
	for f in fighters:
		f.repath_in = 0  # wyłom zmienia najkrótszą drogę
		if f.fuse == 0:
			f.charge = 0  # i cel Miniera (#1090)
	if BattleConfig.POWDER_BLAST_KINDS.has(s.kind) and not s.exploded:
		_explode(s)


## Wybuch Prochowni (#616, ADR 0077), raz na budynek: POWDER_BLAST_DAMAGE (bez rozrzutu) każdemu innemu żywemu
## budynkowi, który zachodzi na jej prostokąt powiększony o POWDER_BLAST_RADIUS, i każdej żywej jednostce obu stron
## na nim (poza jadącymi w Wieży oblężniczej). Budynki w kolejności `structures`, jednostki w kolejności `fighters`.
## Sąsiednia Prochownia, która padnie od wybuchu, wybucha od razu (raz, `exploded`), więc łańcuch się kończy.
func _explode(s: Structure) -> void:
	s.exploded = true
	var blast := s.rect.grow(BattleConfig.POWDER_BLAST_RADIUS)
	for id: int in structures.keys():
		var o := structures[id]
		if o == s or o.hp <= 0 or not o.rect.intersects(blast):
			continue
		o.hp -= BattleConfig.POWDER_BLAST_DAMAGE
		if o.hp <= 0:
			_destroy(o)
	for f in fighters:
		if not f.alive() or f.aboard != 0 or not blast.has_point(f.cell()):
			continue
		_hurt(f, BattleConfig.POWDER_BLAST_DAMAGE)
	if record_fx:
		for y in range(blast.position.y, blast.end.y):
			for x in range(blast.position.x, blast.end.x):
				var px := x * BattleConfig.SUB + BattleConfig.SUB / 2
				var py := y * BattleConfig.SUB + BattleConfig.SUB / 2
				_record(Fx.HIT, s.kind, px, py, px, py)


## O7 Brona i most zwodzony (#443, ADR 0057): Brama z broną obrońcy (od O7_MIN_GATE_LEVEL) przy pierwszym upadku
## w bitwie opuszcza bronę zamiast paść: wraca z O7_PORTCULLIS_HP_PERCENT% max HP, ogień na niej gaśnie, a droga przez
## nią zostaje zamknięta. Zwraca true, gdy brona opadła (wtedy brama nie pada).
func _drop_portcullis(s: Structure) -> bool:
	if s.kind != BuildingTypes.Kind.GATE or s.portcullis or s.level < BattleConfig.O7_MIN_GATE_LEVEL \
			or not has_tech(Side.DEFENDER, "O7"):
		return false
	s.portcullis = true
	s.burning = 0
	@warning_ignore("integer_division")
	s.hp = maxi(1, s.max_hp * BattleConfig.O7_PORTCULLIS_HP_PERCENT / 100)
	return true


# --- Plan ataku (#18) --------------------------------------------------------------------------------

## Ustawia plan ataku przed bitwą: trasy oddziałów (Oskrzydlenie bez własnej trasy dostaje punkt
## obejścia z boku). Punkty trasy przesuwają się na najbliższą wolną kratkę. Null zdejmuje plan:
## wszyscy walczą jak bez rozkazu.
func set_plan(p: AttackPlan) -> void:
	plan = p
	_sq_route.clear()
	_covers.clear()
	if p == null:
		return
	for o in p.orders:
		if o.manoeuvre == AttackPlan.Manoeuvre.COVER and o.escort > 0 and o.escort != o.squad:
			if not _covers.has(o.escort):
				_covers[o.escort] = []
			_covers[o.escort].append(o.squad)
		_sq_route[_squad_key(Side.ATTACKER, o.squad)] = _route_of(o)
	_place_second_start(p)


## Drugi start (#834, ADR 0171): ustawia kratkę drugiej strony (AttackSide.second_cell) i przestawia na nią oddziały,
## które z niej wchodzą. Bez drugiego startu (albo gdy jego kratka to pierwszy start lub woda) nic się nie zmienia.
func _place_second_start(p: AttackPlan) -> void:
	_spawn2 = AttackSide.second_cell(_terrain, p.side2, _spawn)
	if _spawn2 == AttackSide.NONE:
		return
	_move_to_second(1)
	if _inside_ready:
		_mark_inside()


## Oddziały na polu od numeru `first`, które wchodzą z drugiego startu, stają na wolnych kratkach przy nim,
## w kolejności jednostek. Przestawienie nie losuje, więc losowanie bitwy się nie zmienia.
func _move_to_second(first: int) -> void:
	var n := 0
	for f in fighters:
		if f.side != Side.ATTACKER or f.squad < first or not _from_second(f.squad):
			continue
		var cell := _free_cell_near(_spawn2, n)
		n += 1
		_put(f, cell)
		f.post = cell
		f.rally = cell


## Kratka wejścia oddziału atakującego `squad`: pierwszy albo drugi start, zależnie od fali (ADR 0171).
func start_of(squad: int) -> Vector2i:
	return _spawn2 if _from_second(squad) else _spawn


func _from_second(squad: int) -> bool:
	return _spawn2 != AttackSide.NONE and plan != null and plan.enters_second(squad, wave_of(squad))


## Fala oddziału atakującego `squad` (od 1) w kolejności armii: 1. fala ma `front` oddziałów, następne według
## `_wave_sizes`, a bez nich cała reszta to 2. fala. Bez rezerw 1.
func wave_of(squad: int) -> int:
	if front <= 0 or squad <= front:
		return 1
	var last := front
	for i in range(1, _wave_sizes.size()):
		last += _wave_sizes[i]
		if squad <= last:
			return i + 1
	return 2


# --- Fale ataku i rezerwy (#691, ADR 0070) ---------------------------------------------------------------

## Dzieli armię atakującego na fale (wołać po create_squads, przed pierwszym krokiem): `front_count` oddziałów
## 1. fali, a reszta to rezerwa w kolejności armii. Naraz walczy najwyżej `limit` oddziałów (limit epoki,
## AttackPlan.max_squads); gdy 1. fala jest krótsza, rezerwa od razu zajmuje wolne miejsca. Oddział, który
## zginie w całości albo się wycofa, zwalnia swoje miejsce raz, a następna rezerwa wchodzi w starcie swojej fali
## po BattleConfig.RESERVE_ENTRY_S sekundach. Rezerwa ma swój rozkaz z planu albo wyprowadzony z 1. fali (_reserve_order).
## Bez wywołania (albo bez rezerw przy pełnej 1. fali) bitwa idzie jak dotąd. Pomocnik (#1343, ADR 0234) nie zajmuje miejsca:
## wchodzi razem z oddziałem, za którym stoi w armii.
## `sizes`: wielkości fal przy 3 i 4 falach (ADR 0172); bez nich fale są najwyżej dwie.
## False, gdy skład łamie limity fal (1. fala poza 1..limit, 2. fala ponad limit, `sizes` niezgodne z armią):
## bitwa przycina go wtedy sama do dwóch fal (oddziały ponad pułap nie wchodzą i nie mają strat), a wołający
## powinien taki atak odrzucić.
func set_waves(front_count: int, limit: int, sizes: Array[int] = []) -> bool:
	var squads := 0
	for f in fighters:
		if f.side == Side.ATTACKER:
			squads = maxi(squads, f.squad)
	var lim := maxi(1, limit)
	var units := _attacker_units()
	front = clampi(front_count, 1, maxi(1, _squads_within(units, 0, lim)))
	var cap := _squads_within(units, front, lim)
	var ok := limit >= 1 and front_count == front
	if sizes.is_empty():
		ok = ok and squads <= cap and AttackPlan.helpers_ok(units, AttackPlan.wave_list(squads, front))
	elif ok and AttackPlan.sizes_ok(sizes, front, lim, squads, units):
		_wave_sizes = sizes.duplicate()
		cap = squads
	else:
		ok = false
	if squads <= front:
		front = 0  # bez rezerw: dokładnie stary przebieg
		return ok
	var active := _squads_within(units, 0, lim)
	var keep: Array[Fighter] = []
	for f in fighters:
		if f.side == Side.ATTACKER and f.squad > active:
			if not _waiting.has(f.squad):
				_waiting[f.squad] = []
			_waiting[f.squad].append(f)
		else:
			keep.append(f)
	fighters = keep
	for sq in range(1, mini(squads, cap) + 1):
		if AttackPlan.helper_at(units, sq):
			continue
		if sq <= active:
			_field[sq] = true
		else:
			_queue.append(sq)
	_move_to_second(front + 1)  # rezerwy, które od razu stoją na polu
	return ok


## Ostatni oddział armii `units`, który mieści się w `limit` oddziałach za oddziałem `after`, razem z ich pomocnikami.
static func _squads_within(units: Array[int], after: int, limit: int) -> int:
	var last := after
	while last < units.size() and AttackPlan.slots_in(units, after + 1, last + 1) <= limit:
		last += 1
	return last


## Czy rezerwa jeszcze wejdzie: jest w kolejce, a miejsce już się zwolniło.
func _reserves_coming() -> bool:
	return not _queue.is_empty() and not _entries.is_empty()


## Początek kroku z falami: rozkazy rezerw, które stoją na polu od startu, i wejście rezerw, których czas minął.
func _waves_enter() -> void:
	if not _waves_ready:
		_waves_ready = true
		for sq: int in _field:
			if sq > front:
				_reserve_order(sq)
	while not _entries.is_empty() and _entries[0] <= tick:
		_entries.pop_front()
		if not _queue.is_empty():
			var squad: int = _queue.pop_front()
			_enter(squad)
			if _waiting.has(squad + 1) and is_helper(_waiting[squad + 1][0] as Fighter):
				_enter(squad + 1)  # pomocnik wchodzi ze swoim oddziałem (#1343)


## Koniec kroku z falami: oddział z pola wybity w całości albo wycofany (morale, odwrót z planu) zwalnia miejsce.
func _waves_free() -> void:
	var fighting: Dictionary[int, bool] = {}
	for f in fighters:
		if f.side == Side.ATTACKER and f.alive() and not routed(f):
			fighting[f.squad] = true
	var freed: Array[int] = []
	for sq: int in _field:
		if not fighting.has(sq):
			freed.append(sq)
	for sq in freed:
		_field.erase(sq)
		_entries.append(tick + BattleConfig.RESERVE_ENTRY_S * BattleConfig.TICK_HZ)


## Oddział `squad` z rezerwy wchodzi na pole: jego jednostki stają na wolnych kratkach przy starcie
## swojej fali (start_of).
func _enter(squad: int) -> void:
	var start := start_of(squad)
	var n := 0
	for f: Fighter in _waiting[squad]:
		var cell := _free_cell_near(start, n)
		n += 1
		var tries := 0
		while _occupied(cell, null) and tries < BattleConfig.SPAWN_RETRIES:
			cell = _free_cell_near(start, n)
			n += 1
			tries += 1
		_put(f, cell)
		f.post = cell
		f.rally = cell
		fighters.append(f)
	_waiting.erase(squad)
	_entered[squad] = tick
	if AttackPlan.helper_at(_attacker_units(), squad):
		return  # nie zajmuje miejsca i nie ma rozkazu (#1343)
	_field[squad] = true
	_reserve_order(squad)


## Rozkaz rezerwy `squad` w chwili wejścia na pole: własny z planu (ADR 0176), a bez niego wyprowadzony z 1. fali
## (AttackPlan.derived_order, ADR 0070); wtedy Osłona i Wieża oblężnicza idą przy oddziale z rozkazu tylko, jeśli on
## jeszcze walczy. Bez planu rezerwa walczy jak 1. fala bez planu.
func _reserve_order(squad: int) -> void:
	if plan == null:
		return
	var r := plan.order_for(squad)
	if r == null:
		r = plan.derived_order(squad, _attacker_units(), front, _from_second(squad))
		if r.escort != 0 and (r.escort == squad or not _squad_fighting(r.escort)):
			r.escort = 0
		if r.manoeuvre == AttackPlan.Manoeuvre.COVER and r.escort > 0:
			if not _covers.has(r.escort):
				_covers[r.escort] = []
			_covers[r.escort].append(squad)
	_reserve_orders[squad] = r
	_sq_route[_squad_key(Side.ATTACKER, squad)] = _route_of(r)


## Rodzaj jednostek każdego oddziału atakującego, od oddziału 1 (oddział bez jednostek: -1).
func _attacker_units() -> Array[int]:
	var out: Array[int] = []
	for key: int in _sq_first:
		var f := _sq_first[key]
		if f.side == Side.ATTACKER:
			while out.size() < f.squad:
				out.append(-1)
			out[f.squad - 1] = f.unit
	return out


## Trasa rozkazu na wolnych kratkach (Oskrzydlenie bez punktów dostaje punkt obejścia).
func _route_of(o: AttackPlan.Order) -> Array:
	var route: Array = []
	var points: Array[Vector2i] = o.waypoints.duplicate()
	if o.manoeuvre == AttackPlan.Manoeuvre.FLANK and points.is_empty():
		points.append(flank_point(o))
	for w in points:
		route.append(_walkable_near(w))
	return route


## Rozkaz oddziału jednostki albo null (obrońcy i oddziały bez rozkazu).
func _order(f: Fighter) -> AttackPlan.Order:
	if f.side != Side.ATTACKER:
		return null
	return order_of(f.squad)


## Rozkaz oddziału atakującego `squad` albo null: z planu dla 1. fali, a dla rezerwy własny albo wyprowadzony
## (_reserve_order), gdy oddział jest już na polu.
func order_of(squad: int) -> AttackPlan.Order:
	if plan == null:
		return null
	if front > 0 and squad > front:
		return _reserve_orders.get(squad, null) as AttackPlan.Order
	return plan.order_for(squad)


## Punkt obejścia dla Oskrzydlenia: w połowie drogi od miejsca startu do celu, przesunięty w bok
## (w lewo albo w prawo patrząc na cel) o połowę tej drogi, co najmniej FLANK_MIN_CELLS.
func flank_point(o: AttackPlan.Order) -> Vector2i:
	return flank_point_between(start_of(o.squad), _goal_cell_for(o), o.flank_left, _terrain.size)


## Punkt obejścia między wejściem `spawn` a celem `goal` na mapie `size`×`size` (wspólny dla bitwy
## i strzałki na ekranie planu, #17).
static func flank_point_between(spawn: Vector2i, goal: Vector2i, left: bool, size: int) -> Vector2i:
	var d := goal - spawn
	var side := Vector2i(d.y, -d.x) if left else Vector2i(-d.y, d.x)
	var m := maxi(1, maxi(absi(side.x), absi(side.y)))
	@warning_ignore("integer_division")
	var length := maxi(BattleConfig.FLANK_MIN_CELLS, maxi(absi(d.x), absi(d.y)) / 2)
	@warning_ignore("integer_division")
	var p := spawn + d / 2 + Vector2i(side.x * length / m, side.y * length / m)
	var last := size - 1
	return Vector2i(clampi(p.x, 0, last), clampi(p.y, 0, last))


## Kratka celu rozkazu do wyznaczania obejścia: wskazany cel albo cel bitwy.
func _goal_cell_for(o: AttackPlan.Order) -> Vector2i:
	if o.target != AttackPlan.NO_TARGET:
		return o.target
	if structures.has(objective):
		return structures[objective].rect.get_center()
	return _spawn


## Najbliższa kratka bez wody i bez budynku (pierścienie wokół `c`, kolejność stała).
func _walkable_near(c: Vector2i) -> Vector2i:
	return walkable_near(c, _terrain.size, _free_ground)


## Najbliższa kratka, na której `free` (Vector2i → bool) pozwala stanąć: pierścienie wokół `c`
## w stałej kolejności. Wspólne dla bitwy i planu ataku (#314).
static func walkable_near(c: Vector2i, size: int, free: Callable) -> Vector2i:
	var last := size - 1
	var at := Vector2i(clampi(c.x, 0, last), clampi(c.y, 0, last))
	for r in size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var p := at + Vector2i(dx, dy)
				if free.call(p):
					return p
	return at


## Czy na kratce da się stanąć: na mapie, bez wody i bez żywego budynku.
func _free_ground(c: Vector2i) -> bool:
	return _terrain.is_walkable(c) and not obstacles.has(c) and _structure_at(c) == null


func _act_order(f: Fighter, o: AttackPlan.Order) -> void:
	var key := _squad_key(f.side, f.squad)
	if not _sq_started.has(key):
		if not _start_ready(o) or (o.manoeuvre == AttackPlan.Manoeuvre.CONVOY and not _wagon_ready()):
			_hold(f)  # czeka na starcie, ale oddaje wrogom w zasięgu
			return
		_sq_started[key] = true
	if o.manoeuvre == AttackPlan.Manoeuvre.CONVOY:
		_order_convoy(f, key)
		return
	var route: Array = _sq_route.get(key, [])
	# Ostrzał (#314): trasa to linia marszu od punktu postoju, więc idzie po nim (_order_ranged).
	# Osłona (#106) idzie przy osłanianym, a Wieża oblężnicza (#458) przy Wieży, więc trasy z planu nie ma.
	if o.manoeuvre != AttackPlan.Manoeuvre.RANGED and not AttackPlan.uses_escort(o.manoeuvre) \
			and f.wp < route.size():
		var w: Vector2i = route[f.wp]
		var hunt := o.manoeuvre == AttackPlan.Manoeuvre.HUNT
		if absi(f.cell().x - w.x) <= 1 and absi(f.cell().y - w.y) <= 1:
			f.wp += 1
		elif not _hold(f):
			# Na machiny (#692): konnica nie burzy po drodze, objeżdża budynki, Minier (#1090) też; Petardier (#1262) idzie
			# drogami do bramy
			var around: AStarGrid2D = _retreat_astar if hunt or BattleConfig.POWDER_MINERS.has(f.unit) else (_rider_astar if BattleConfig.PETARDIERS.has(f.unit) else null)
			_walk(f, w, w.x * BattleConfig.SUB + BattleConfig.SUB / 2, w.y * BattleConfig.SUB + BattleConfig.SUB / 2,
					not hunt, around)
		return
	match o.manoeuvre:
		AttackPlan.Manoeuvre.RANGED:
			_order_ranged(f, o, key)
		AttackPlan.Manoeuvre.FIRE:
			_order_fire(f, o, key)
		AttackPlan.Manoeuvre.LADDERS:
			_order_ladders(f, o, key)
		AttackPlan.Manoeuvre.RAM_GATE:
			_order_ram(f, o, key)
		AttackPlan.Manoeuvre.COVER:
			_order_cover(f, o, key)
		AttackPlan.Manoeuvre.FEINT:
			_order_feint(f, o, key)
		AttackPlan.Manoeuvre.BREACH:
			_order_breach(f, o, key)
		AttackPlan.Manoeuvre.SIEGE:
			_order_siege(f, o, key)
		AttackPlan.Manoeuvre.MINE:
			_order_mine(f, o, key)
		AttackPlan.Manoeuvre.HUNT:
			_order_hunt(f, o, key)
		AttackPlan.Manoeuvre.BOMBARDMENT:
			_order_bombardment(f, o, key)
		_:
			_order_assault(f, o, key)  # Szturm frontalny i Oskrzydlenie (po obejściu)


## Wóz rusza najwcześniej po AttackPlan.WAGON_DELAY_S sekundach bitwy (#235).
func _wagon_ready() -> bool:
	return tick >= AttackPlan.WAGON_DELAY_S * BattleConfig.TICK_HZ


## Tabor (#235): Wóz jedzie po kolei przez punkty trasy drogą, która omija żywe budynki (nie burzy
## niczego, bo nie ma ataku), i staje na ostatnim. Dojazd na koniec trasy to wykonane zadanie
## (start „po oddziale” innych oddziałów). Wóz nie wdaje się w walkę.
func _order_convoy(f: Fighter, key: int) -> void:
	f.target = 0
	var route: Array = _sq_route.get(key, [])
	while f.wp < route.size():
		var w: Vector2i = route[f.wp]
		if absi(f.cell().x - w.x) > 1 or absi(f.cell().y - w.y) > 1:
			_walk(f, w, w.x * BattleConfig.SUB + BattleConfig.SUB / 2, w.y * BattleConfig.SUB + BattleConfig.SUB / 2,
					false, _retreat_astar)
			return
		f.wp += 1
	_sq_done[key] = true


func _start_ready(o: AttackPlan.Order) -> bool:
	match o.start:
		AttackPlan.Start.AFTER_SECONDS:
			# rezerwa (ADR 0176) liczy sekundy od swojego wejścia na pole, 1. fala od początku bitwy
			return tick - int(_entered.get(o.squad, 0)) >= o.start_value * BattleConfig.TICK_HZ
		AttackPlan.Start.AFTER_SQUAD:
			var other := _squad_key(Side.ATTACKER, o.start_value)
			if _sq_done.has(other):
				return true
			# oddział, na który czekamy, już nie walczy: nie ma na co czekać
			for g in fighters:
				if g.side == Side.ATTACKER and g.squad == o.start_value and g.alive() and not routed(g):
					return false
			return true
	return true


## Bije wroga w zasięgu ataku bez pościgu; true, gdy było z kim walczyć.
func _hold(f: Fighter) -> bool:
	return _engaged(f) or _strike_near(f, _enemy_for(f))


## Skrót na czas przeładowania: `f` nie może teraz uderzyć, a jego cel z poprzedniego kroku dalej jest w zasięgu, więc stoi
## i czeka, którykolwiek wróg jest najbliżej. Nie dla SQUAD_VOLLEY_UNITS (celują też nienabici, _fire_volleys) ani
## SHOOTER_HUNTERS (jadą za strzelcem, choć ktoś stoi w zasięgu). Warunki celu jak w _enemy_for.
func _engaged(f: Fighter) -> bool:
	if f.cooldown <= 0 or f.target == 0 or BattleConfig.SQUAD_VOLLEY_UNITS.has(f.unit) \
			or BattleConfig.SHOOTER_HUNTERS.has(f.unit):
		return false
	var o := _fighter_by_id(f.target)
	if o == null or o.hp <= 0 or o.aboard != 0 or o.side == f.side:
		return false
	var cells := range_of(f)
	if not _in_range(f, o.x, o.y, cells):
		return false
	if o.wall != 0 and not f.climbed and cells < BattleConfig.RANGED_MIN_RANGE and not _on_keep(o):
		return false
	return f.unit != UnitTypes.Unit.RIDER or UnitTypes.speed(o.unit) > BattleConfig.RIDER_IGNORES_SPEED \
			or _dist2(f.x, f.y, o.x, o.y) <= BattleConfig.SUB * BattleConfig.SUB * 2


## Bije wroga `enemy` (z _enemy_for), gdy jest w zasięgu ataku; true, gdy uderzył. Inaczej zeruje cel.
func _strike_near(f: Fighter, enemy: Fighter) -> bool:
	if enemy != null and _in_range(f, enemy.x, enemy.y, range_of(f)):
		f.target = enemy.id
		_strike_unit(f, enemy)
		return true
	f.target = 0
	return false


## Budynek-cel manewru oddziału: ustalony raz, przy pierwszym ruchu po trasie. Wskazana kratka
## daje budynek na niej, a bez wskazania `fallback` (np. najbliższa brama). Null, gdy cel padł. Gdy cel już jest
## (_sq_goal), `fallback` się nie liczy, więc wywołanie nie szuka go od nowa dla każdej jednostki co krok (L38).
func _goal(o: AttackPlan.Order, key: int, fallback: Structure) -> Structure:
	if not _sq_goal.has(key):
		var picked: Structure = null
		if o.target != AttackPlan.NO_TARGET:
			picked = _structure_at(o.target)
		if picked == null:
			picked = fallback
		_sq_goal[key] = picked.id if picked != null else 0
	var id := _sq_goal[key]
	if id == 0 or not structures.has(id) or structures[id].hp <= 0:
		_sq_done[key] = true
		return null
	return structures[id]


func _objective_structure() -> Structure:
	if structures.has(objective) and structures[objective].hp > 0:
		return structures[objective]
	return null


## Szturm frontalny: walczy po drodze jak bez rozkazu, ale idzie na swój cel i go burzy.
## Po zburzeniu celu oddział walczy dalej jak bez rozkazu.
func _order_assault(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	var t := _goal(o, key, _objective_structure())
	if t == null:
		_default_act(f)
		return
	if BattleConfig.PETARDIERS.has(f.unit):
		_ram_act(f)  # Petardier (#1262) także w szturmie idzie na bramę
		return
	if BattleConfig.POWDER_MINERS.has(f.unit):
		_mine_act(f, null)  # Minier (#1090) także w szturmie sam wybiera, co wysadzi
		return
	if _aims(f.unit):
		_artillery_act(f, t)
		return
	if BattleConfig.SIEGE_TOWERS.has(f.unit):
		_siege_tower_act(f, t if _breach_kind(t.kind) else null)
		return
	# kolejność celów jak bez rozkazu (#756, ADR 0094); baszty tylko, gdy celem jest donżon z automatu
	_note_objective(f)
	if _engaged(f):
		return
	var enemy := _enemy_for(f)
	if _strike_near(f, enemy):
		return
	if o.target == AttackPlan.NO_TARGET and (o.manoeuvre == AttackPlan.Manoeuvre.FRONTAL \
			or o.manoeuvre == AttackPlan.Manoeuvre.FLANK) and _attack_tower(f):
		return
	# oddział ze wskazanym budynkiem trzyma się planu także po KEEP_FIRST_S (ADR 0257)
	if enemy != null and not (t.id == objective and _keep_first(f)):
		f.target = enemy.id
		_walk(f, enemy.cell(), enemy.x, enemy.y, true)
		return
	if o.target == AttackPlan.NO_TARGET and (o.manoeuvre == AttackPlan.Manoeuvre.FRONTAL \
			or o.manoeuvre == AttackPlan.Manoeuvre.FLANK) and _attack_economy(f):
		return
	_walk_to(f, t, true)


## Baszta (BuildingTypes.is_tower) albo dzieło zewnętrzne (is_outwork, #1085), które atakujący piechur albo strzelec ma burzyć (#756, ADR 0094): trzymana
## w `Fighter.tower`, póki stoi, a bez niej najbliższa żywa baszta, w której zasięgu (tower_range) jednostka stoi;
## przy równej odległości niższe id. Null dla obrońcy, konnicy, jednostek specjalnych i machin, gdy żadna
## baszta jednostki nie sięga, i od KEEP_FIRST_S (trzymana baszta też przepada, ADR 0257).
func tower_target(f: Fighter) -> Structure:
	if f.side != Side.ATTACKER or not _tower_breaker(f.unit):
		return null
	if _keep_first(f):
		f.tower = 0
		return null
	if f.tower != 0:
		var held: Structure = structures.get(f.tower, null)
		if held != null and held.hp > 0:
			return held
		f.tower = 0
	var best: Structure = null
	var best_d := 0
	_list_towers()
	for i in _towers.size():
		var dx := _tower_at[i].x - f.x
		var dy := _tower_at[i].y - f.y
		var d := dx * dx + dy * dy
		if d > _towers_reach * _towers_reach or (best != null and d >= best_d):
			continue
		var s := _towers[i]
		var r := tower_range(s) * BattleConfig.SUB
		if s.hp > 0 and d <= r * r:
			best = s
			best_d = d
	if best != null:
		f.tower = best.id
	return best


## Czy atakujący piechur albo strzelec ma już iść prosto na donżon (ADR 0257): od KEEP_FIRST_S nie bierze baszt,
## Gospodarki ani Wytwórców i nie goni wroga, którego tylko widzi. Nie dla jednostek, które nie biją budynków
## (Harcownik): pod donżonem nie miałyby co robić.
func _keep_first(f: Fighter) -> bool:
	return tick >= BattleConfig.KEEP_FIRST_S * BattleConfig.TICK_HZ and f.side == Side.ATTACKER \
			and _tower_breaker(f.unit) and not BattleConfig.NO_BUILDING_UNITS.has(f.unit)


## Czy jednostka `unit` atakującego burzy baszty, które ją ostrzeliwują (#756): piechota lekka i ciężka oraz
## strzelcy z atakiem. Konnica, jednostki specjalne i machiny mają własne cele.
static func _tower_breaker(unit: int) -> bool:
	var cls := UnitTypes.unit_class(unit)
	return UnitTypes.attack(unit) > 0 and not BattleConfig.WALL_ONLY.has(unit) \
			and (cls == RecruitmentConfig.UnitClass.LIGHT or cls == RecruitmentConfig.UnitClass.HEAVY \
			or cls == RecruitmentConfig.UnitClass.RANGED)


## Spis baszt i dzieł zewnętrznych bitwy po id rosnąco (stała kolejność przeglądania, determinizm); raz, bo budynków nie przybywa,
## a zasięg baszt może tylko spaść (Kopce).
## Fałszywe stanowisko (#448) też: nie strzela, ale atakujący biorą je za basztę i ściąga ich na siebie.
func _list_towers() -> void:
	if _towers_listed:
		return
	_towers_listed = true
	var ids := structures.keys()
	ids.sort()
	for id: int in ids:
		var s := structures[id]
		if BuildingTypes.is_tower(s.kind) or BuildingTypes.is_outwork(s.kind) or s.kind == BuildingTypes.Kind.DECOY_TOWER:
			_towers.append(s)
			_tower_at.append(structure_origin(s.rect))
			_towers_reach = maxi(_towers_reach, tower_range(s) * BattleConfig.SUB)


## Burzy basztę z tower_target: strzelec z miejsca, gdy ma ją w zasięgu, inaczej idzie pod nią i burzy
## (umocnienie na drodze też). False, gdy celu nie ma.
func _attack_tower(f: Fighter) -> bool:
	var t := tower_target(f)
	if t == null:
		return false
	f.target = 0
	var r := range_of(f)
	if r >= BattleConfig.RANGED_MIN_RANGE and _rect_in_range(f, t.rect, r):
		_strike_structure(f, t)
		return true
	_walk_to(f, t, true)
	return true


## Budynek z zakładki Gospodarka albo Wytwórcy (_economy_kind), który atakujący piechur albo strzelec burzy, gdy nie ma
## już wroga w polu widzenia (#1195): trzymany w `Fighter.economy`, póki stoi, a bez niego najbliższy żywy w polu
## widzenia (zasięg + AGGRO_EXTRA, do najbliższej kratki budynku); przy równej odległości niższe id. Null dla obrońcy,
## konnicy, jednostek specjalnych, machin i jednostek, które nie biją budynków, albo gdy żadnego nie widać.
## Null (i koniec trzymanego celu) także dla jednostki, która zobaczyła już cel bitwy, i od KEEP_FIRST_S (ADR 0197).
func economy_target(f: Fighter) -> Structure:
	if f.side != Side.ATTACKER or not _tower_breaker(f.unit) or BattleConfig.NO_BUILDING_UNITS.has(f.unit):
		return null
	_note_objective(f)
	if f.saw_objective or _keep_first(f):
		f.economy = 0
		return null
	if f.economy != 0:
		var held: Structure = structures.get(f.economy, null)
		if held != null and held.hp > 0:
			return held
		f.economy = 0
	var best := _economy_list().nearest(f.x, f.y, 0, _sight(f))
	if best != null:
		f.economy = best.id
	return best


## Pole widzenia jednostki w podjednostkach SUB: zasięg + AGGRO_EXTRA (#1195).
func _sight(f: Fighter) -> int:
	return (maxi(1, range_of(f)) + BattleConfig.AGGRO_EXTRA) * BattleConfig.SUB


## Zapamiętuje, że atakujący piechur albo strzelec zobaczył cel bitwy (ADR 0197), w każdym ticku jego wyboru celu,
## także w pościgu za wrogiem, żeby po walce nie wracał do chat.
func _note_objective(f: Fighter) -> void:
	if f.saw_objective or f.side != Side.ATTACKER or not _tower_breaker(f.unit):
		return
	var goal := _objective_structure()
	var sight := _sight(f)
	f.saw_objective = goal != null and _rect_dist2(f, goal.rect) <= sight * sight


## Czy rodzaj budynku stoi w zakładce Gospodarka albo Wytwórcy panelu budowy (#1195). Dwór nie stoi w żadnej.
static func _economy_kind(kind: int) -> bool:
	var cat := BuildingTypes.category(kind)
	return cat == BuildingTypes.Category.ECONOMY or cat == BuildingTypes.Category.PRODUCERS


## Budynki Gospodarki i Wytwórców po id rosnąco (stała kolejność, determinizm); spisane raz, bo budynków nie przybywa.
func _economy_list() -> TargetList:
	if _economy == null:
		_economy = TargetList.new()
		var ids := structures.keys()
		ids.sort()
		for id: int in ids:
			if _economy_kind(structures[id].kind):
				_economy.add(structures[id])
	return _economy


## Burzy budynek z economy_target jak basztę (_attack_tower). False, gdy celu nie ma.
func _attack_economy(f: Fighter) -> bool:
	var t := economy_target(f)
	if t == null:
		return false
	f.target = 0
	var r := range_of(f)
	if r >= BattleConfig.RANGED_MIN_RANGE and _rect_in_range(f, t.rect, r):
		_strike_structure(f, t)
		return true
	_walk_to(f, t, true)
	return true


## Ostrzał z dystansu (#314): oddział idzie na swój punkt postoju (od strony wejścia, w zasięgu celu)
## i stamtąd strzela. Wróg albo cel w zasięgu: stój i strzelaj, bez podchodzenia. Gdy w zasięgu nie
## ma nic, oddział rusza z postoju naprzód: po swojej linii marszu (punkty trasy z planu), a potem
## na cel, aż znów coś wejdzie w zasięg. Cel padł i nie ma trasy: oddział stoi i strzela do tego,
## co podejdzie, a od KEEP_FIRST_S rusza na donżon (ADR 0257). Umocnienie na drodze na postój burzy, zamiast stać przed
## zamkniętą bramą. Jednostki bez dystansu: jak w szturmie.
## Ręczny postój z planu (`o.hold`, #730, ADR 0073): oddział najpierw dochodzi na tę kratkę (wroga w zasięgu bije
## po drodze), a cel w zasięgu ostrzeliwuje dopiero z postoju; dalej jak wyżej. Bez `hold` postój liczy automat.
## `Fighter.wp`: 0 = w drodze na postój, k ≥ 1 = minął postój i k − 1 punktów linii marszu.
func _order_ranged(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	var r := range_of(f)
	if r < BattleConfig.RANGED_MIN_RANGE:
		_order_assault(f, o, key)
		return
	var t := _goal(o, key, _objective_structure())
	# Wróg w zasięgu strzału: stój i bij; nie idź naprzód.
	if _hold(f):
		return
	if f.wp == 0 and o.hold != AttackPlan.NO_TARGET:
		var manual := _fire_hold_cell(key, t, r, o.hold, min_range_of(f))
		if f.cell() != manual:
			_walk(f, manual, manual.x * BattleConfig.SUB + BattleConfig.SUB / 2,
					manual.y * BattleConfig.SUB + BattleConfig.SUB / 2, true)
			return
		f.wp = 1
	if t != null and _spares(f.unit, t):
		_artillery_act(f, null)  # Haubica i Rakiety (#1089): zamiast donżonu budynki ze swojej listy
		return
	# Cel w zasięgu: ostrzał z miejsca, bez dalszego marszu pod mur.
	if t != null and _rect_in_range(f, t.rect, r):
		_strike_structure(f, t)
		return
	if f.wp == 0 and t != null:
		var hold := _fire_hold_cell(key, t, r, AttackPlan.NO_TARGET, min_range_of(f))
		if f.cell() != hold:
			_walk(f, hold, hold.x * BattleConfig.SUB + BattleConfig.SUB / 2,
					hold.y * BattleConfig.SUB + BattleConfig.SUB / 2, true)
			return
	f.wp = maxi(f.wp, 1)
	# W zasięgu nic: marsz naprzód po linii marszu, potem na cel.
	var route: Array = _sq_route.get(key, [])
	while f.wp - 1 < route.size():
		var w: Vector2i = route[f.wp - 1]
		if absi(f.cell().x - w.x) > 1 or absi(f.cell().y - w.y) > 1:
			_walk(f, w, w.x * BattleConfig.SUB + BattleConfig.SUB / 2, w.y * BattleConfig.SUB + BattleConfig.SUB / 2, true)
			return
		f.wp += 1
	if t != null:
		_walk_to(f, t, true)
	elif _keep_first(f):
		_default_act(f)


## Jedna kratka postoju oddziału na Ostrzał: od strony wejścia, w zasięgu `cells` od budynku-celu, albo
## ręczny postój `manual` z planu (#730) przesunięty na najbliższą wolną kratkę (manual_hold_cell). Postój z automatu
## nie wpada w martwą strefę `near` (#751).
## Ustalana raz na klucz oddziału; potem wszyscy idą na nią i strzelają stąd.
func _fire_hold_cell(key: int, t: Structure, cells: int, manual: Vector2i = AttackPlan.NO_TARGET,
		near: int = 0) -> Vector2i:
	if _sq_fire.has(key):
		return _sq_fire[key]
	var hold := manual_hold_cell(manual, _terrain.size, _free_ground) if manual != AttackPlan.NO_TARGET \
			else fire_hold_cell(start_of(key - _squad_key(Side.ATTACKER, 0)), t.rect, cells, _terrain.size, _free_ground,
					near)
	_sq_fire[key] = hold
	return hold


## Kratka postoju Ostrzału między wejściem `spawn` a celem `rect` dla zasięgu `cells` (#314): od
## pełnego zasięgu w dół do minimum `near` (martwa strefa artylerii, #751) pierwsza kratka, na której `free`
## pozwala stanąć i z której cel jest w pierścieniu zasięgu euklidesowego. Tę samą kratkę pokazuje plan ataku
## (AttackPlanner.fire_hold).
static func fire_hold_cell(spawn: Vector2i, rect: Rect2i, cells: int, size: int, free: Callable,
		near: int = 0) -> Vector2i:
	var reach := maxi(BattleConfig.RANGED_MIN_RANGE, cells)
	for dist in range(reach, maxi(0, near - 1), -1):
		var cand := walkable_near(fire_hold_point(spawn, rect, dist, size), size, free)
		if cell_rect_in_range(cand, rect, reach, near):
			return cand
	return walkable_near(fire_hold_point(spawn, rect, reach, size), size, free)


## Ręczny postój Ostrzału (#730, ADR 0073): kratka `cell` z planu, a gdy nie da się na niej stanąć (`free`),
## najbliższa wolna (walkable_near). Tę samą kratkę pokazuje plan ataku (AttackPlanner.fire_hold).
static func manual_hold_cell(cell: Vector2i, size: int, free: Callable) -> Vector2i:
	return walkable_near(cell, size, free)


## Punkt ostrzału między wejściem `spawn` a prostokątem celu `rect`: o `cells` kratek od krawędzi
## budynku w stronę wejścia (wspólny dla bitwy i testów).
static func fire_hold_point(spawn: Vector2i, rect: Rect2i, cells: int, size: int) -> Vector2i:
	var edge := Vector2i(
			clampi(spawn.x, rect.position.x, rect.end.x - 1),
			clampi(spawn.y, rect.position.y, rect.end.y - 1))
	var d := spawn - edge
	var m := maxi(1, maxi(absi(d.x), absi(d.y)))
	var reach := maxi(1, cells)
	@warning_ignore("integer_division")
	var p := edge + Vector2i(d.x * reach / m, d.y * reach / m)
	var last := size - 1
	return Vector2i(clampi(p.x, 0, last), clampi(p.y, 0, last))


## Czy środek kratki `c` sięga prostokąta `r` w zasięgu `cells`, a nie bliżej niż `near` (martwa strefa, #751),
## jak _rect_in_range dla jednostki.
static func cell_rect_in_range(c: Vector2i, r: Rect2i, cells: int, near: int = 0) -> bool:
	var fx := c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	var fy := c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	var nx := clampi(fx, r.position.x * BattleConfig.SUB, r.end.x * BattleConfig.SUB - 1)
	var ny := clampi(fy, r.position.y * BattleConfig.SUB, r.end.y * BattleConfig.SUB - 1)
	var reach := maxi(1, cells) * BattleConfig.SUB
	var m := near * BattleConfig.SUB
	var d := _dist2(fx, fy, nx, ny)
	return d <= reach * reach and d >= m * m


## Punkt jednostki stojącej na kratce `c` w podjednostkach SUB (środek kratki, jak _place_fighter).
static func cell_origin(c: Vector2i) -> Vector2i:
	return Vector2i(c.x * BattleConfig.SUB + BattleConfig.SUB / 2, c.y * BattleConfig.SUB + BattleConfig.SUB / 2)


## Punkt, z którego strzela budynek `rect` (wieża w _tower_act), w podjednostkach SUB.
static func structure_origin(rect: Rect2i) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i((rect.position.x * 2 + rect.size.x) * BattleConfig.SUB / 2,
			(rect.position.y * 2 + rect.size.y) * BattleConfig.SUB / 2)


## Kratki mapy `size`×`size`, których środek leży w zasięgu `cells` kratek od punktu `origin` (podjednostki
## SUB), tak jak liczy go bitwa (_in_range, _tower_act). Plan ataku i obrony (#730) rysuje z nich zasięg.
## Z `near` bez kratek bliżej niż `near` kratek (martwa strefa artylerii, #751): pierścień. Kolejność: wiersz po wierszu,
## od góry.
static func reach_cells(origin: Vector2i, cells: int, size: int, near: int = 0) -> Array[Vector2i]:
	var r := maxi(1, cells) * BattleConfig.SUB
	var m := near * BattleConfig.SUB
	var span := maxi(1, cells) + 1
	@warning_ignore("integer_division")
	var at := Vector2i(origin.x / BattleConfig.SUB, origin.y / BattleConfig.SUB)
	var out: Array[Vector2i] = []
	for y in range(maxi(0, at.y - span), mini(size, at.y + span + 1)):
		for x in range(maxi(0, at.x - span), mini(size, at.x + span + 1)):
			var o := cell_origin(Vector2i(x, y))
			var d := _dist2(origin.x, origin.y, o.x, o.y)
			if d <= r * r and d >= m * m:
				out.append(Vector2i(x, y))
	return out


## Zasięg wieży `id` z planu zamku `grid` przed bitwą (#730): TOWER_RANGE plus najwyższa premia
## zbudowanego Kopca, który styka się z nią bokiem. To samo co tower_range na starcie bitwy (_link_mounds).
static func planned_tower_range(grid: BuildGrid, id: int) -> int:
	var bonus := 0
	for mid: int in grid.kinds:
		if grid.kinds[mid] == BuildingTypes.Kind.MOUND and grid.levels[mid] >= 1 \
				and touches_side(grid.buildings[id], grid.buildings[mid]):
			bonus = maxi(bonus, BattleConfig.mound_range_bonus(grid.levels[mid]))
	return BattleConfig.TOWER_RANGE + bonus


## Premia zasięgu strzelca obrońcy `unit` z zadaniem `task` na posterunku `cell` (#730), jak przy rozstawieniu
## (_wall_station) i strzale z muru (_wall_act): posterunek na donżonie zamku daje premię donżonu przy każdym
## zadaniu, a Obrona odcinka, Obrona murów albo Odwrót na zbudowanym odcinku linii muru, wieży albo Kopcu daje
## station_range_bonus. Inaczej 0.
static func post_range_bonus(grid: BuildGrid, cell: Vector2i, unit: int, task: int) -> int:
	if UnitTypes.unit_class(unit) != RecruitmentConfig.UnitClass.RANGED or not grid.terrain.in_bounds(cell):
		return 0
	var id := grid.building_at(cell)
	if id == 0 or grid.levels[id] < 1:
		return 0
	var kind := grid.kinds[id]
	if kind == BuildingTypes.Kind.KEEP:
		return station_range_bonus(kind) if id == grid.keep_id() else 0
	if task != DefensePlan.Task.HOLD and task != DefensePlan.Task.WALL and task != DefensePlan.Task.RETREAT:
		return 0
	if not (BuildingTypes.is_wall_line(kind) or BuildingTypes.is_tower(kind) or kind == BuildingTypes.Kind.MOUND):
		return 0
	return station_range_bonus(kind)


## Podpalenie: oddział bierze na cel drewniane budynki, które jeszcze nie płoną (wskazany, potem
## najbliższy), i bije je z zasięgu. Zadanie jest wykonane, gdy pierwszy cel płonie albo padł.
func _order_fire(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	var t: Structure = null
	if o.target != AttackPlan.NO_TARGET:
		t = _structure_at(o.target)
	if t == null or t.burning > 0 or not BuildingTypes.is_wooden_at(t.kind, t.level):
		if o.target != AttackPlan.NO_TARGET:
			_sq_done[key] = true  # wskazany cel płonie albo padł
		t = _nearest_wood(f)
	if t == null:
		_sq_done[key] = true
		_default_act(f)
		return
	if _rect_in_range(f, t.rect, maxi(1, range_of(f))):
		_strike_structure(f, t)
		if t.burning > 0 or t.hp <= 0:
			_sq_done[key] = true
		return
	if not _hold(f):
		_walk_to(f, t, true)


## Najbliższy żywy drewniany budynek, który jeszcze nie płonie (przy remisie pierwszy w kolejności).
func _nearest_wood(f: Fighter) -> Structure:
	if _wood == null:
		_wood = TargetList.new()
		for id: int in structures:
			if BuildingTypes.is_wooden_at(structures[id].kind, structures[id].level):
				_wood.add_point(structures[id], _rect_center_sub(structures[id].rect))
	return _wood.nearest(f.x, f.y, 0, _map_reach(), true)


## Zasięg szukania, w którym mieści się cała mapa, w podjednostkach.
func _map_reach() -> int:
	return 2 * _terrain.size * BattleConfig.SUB


## Szturm z drabinami: oddział podchodzi pod wskazany odcinek muru (bez wskazania pod najbliższy),
## po LADDER_CLIMB_S sekundach schodzi po drugiej stronie i walczy dalej jak bez rozkazu. Brama
## i wyłom nie są potrzebne. Gdy po drugiej stronie nie ma miejsca, oddział rąbie mur.
func _order_ladders(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	if f.climbed:
		_default_act(f)
		return
	var wall := _goal(o, key, null if _sq_goal.has(key) else _nearest_wall(f))
	if wall == null:
		f.climbed = true
		_default_act(f)
		return
	if _hold(f):
		return
	if _touches(f.cell(), wall.rect):
		f.climb += 1
		if f.climb < climb_ticks(f):
			return
		var land := _landing(f, wall)
		if land.x < 0:
			_strike_structure(f, wall)
			return
		_put(f, land)
		f.climbed = true
		f.path.clear()
		_sq_done[key] = true
		return
	var approach := _approach(f, wall)
	_walk(f, approach, approach.x * BattleConfig.SUB + BattleConfig.SUB / 2,
			approach.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)


## Ile ticków wspina się po drabinie `f`: LADDER_CLIMB_S, a z żywym Drabiniarzem swojej strony najwyżej
## LADDERMAN_RADIUS kratek od niej LADDER_CLIMB_FAST_S (#105, ADR 0046). Drab wspina się w CLIMBER_PERCENT% tego
## czasu (#623, ADR 0075), a z Musztrą (U9) i Marszałkiem (#117) wspinaczka jest krótsza.
func climb_ticks(f: Fighter) -> int:
	var ticks := BattleConfig.LADDER_CLIMB_S * BattleConfig.TICK_HZ
	var r := BattleConfig.LADDERMAN_RADIUS * BattleConfig.SUB
	for g in fighters:
		if g.side == f.side and g.alive() and g.unit == UnitTypes.Unit.LADDERMAN \
				and absi(g.x - f.x) <= r and absi(g.y - f.y) <= r:
			ticks = BattleConfig.LADDER_CLIMB_FAST_S * BattleConfig.TICK_HZ
			break
	if BattleConfig.CLIMBER_UNITS.has(f.unit):
		@warning_ignore("integer_division")
		ticks = ticks * BattleConfig.CLIMBER_PERCENT / 100
	@warning_ignore("integer_division")
	return ticks * 100 / _work_percent(f.side)


func _nearest_wall(f: Fighter) -> Structure:
	if _walls == null:
		_walls = TargetList.new()
		for id: int in structures:
			if BuildingTypes.is_wall_line(structures[id].kind):
				_walls.add_point(structures[id], _rect_center_sub(structures[id].rect))
	return _walls.nearest(f.x, f.y, 0, _map_reach())


## Czy kratka `c` styka się z prostokątem `r` (także po skosie), ale w nim nie leży.
static func _touches(c: Vector2i, r: Rect2i) -> bool:
	return r.grow(1).has_point(c) and not r.has_point(c)


## Wolna kratka przy murze od strony jednostki (najbliższa jej), z której przystawia drabinę.
func _approach(f: Fighter, wall: Structure) -> Vector2i:
	var best := wall.rect.position
	var best_d := -1
	var here := f.cell()
	for c in _ring(wall.rect):
		if not _free_ground(c):
			continue
		var d := (c - here).length_squared()
		if best_d < 0 or d < best_d:
			best = c
			best_d = d
	return best


## Kratka zejścia za murem: wolna, przy murze, po przeciwnej stronie niż jednostka (najdalej od
## niej), albo (-1, -1), gdy takiej nie ma. Kratki, na których stoi już inna żywa jednostka, idą
## na koniec, żeby oddział nie lądował jeden na drugim (review PR 175); gdy wszystkie są zajęte,
## jednostka schodzi na najlepszą z nich.
func _landing(f: Fighter, wall: Structure) -> Vector2i:
	var here := f.cell()
	var wall_d := (wall.rect.get_center() - here).length_squared()
	var best := Vector2i(-1, -1)
	var best_d := -1
	var best_free := false
	for c in _ring(wall.rect):
		if not _free_ground(c):
			continue
		var d := (c - here).length_squared()
		if d <= wall_d:
			continue
		var free := not _occupied(c, f)
		if best_d < 0 or (free and not best_free) or (free == best_free and d > best_d):
			best = c
			best_d = d
			best_free = free
	return best


## Czy na kratce `c` stoi żywa jednostka inna niż `who`.
func _occupied(c: Vector2i, who: Fighter) -> bool:
	for g in fighters:
		if g != who and g.alive() and g.cell() == c:
			return true
	return false


## Kratki dookoła prostokąta, w stałej kolejności (wiersze od góry).
static func _ring(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var g := r.grow(1)
	for y in range(g.position.y, g.end.y):
		for x in range(g.position.x, g.end.x):
			var c := Vector2i(x, y)
			if not r.has_point(c):
				out.append(c)
	return out


## Taranowanie bramy: Taran oddziału jedzie na wskazaną bramę (bez wskazania na najbliższą),
## a reszta oddziału go osłania: walczy z wrogami przy taranie, inaczej idzie przy nim. Bez taranu
## piechota sama szturmuje bramę. Zadanie jest wykonane, gdy brama padnie. Petardier (#1262) idzie na bramę sam, bez osłony.
func _order_ram(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	var gate := _goal(o, key, null if _sq_goal.has(key) else _nearest_gate(f))
	if gate == null:
		_default_act(f)
		return
	if f.unit == UnitTypes.Unit.RAM or BattleConfig.PETARDIERS.has(f.unit):
		_ram_act(f, gate)
		return
	var ram := _nearest_ram(f)
	if ram == null:
		_order_assault(f, o, key)
		return
	var enemy := _enemy_for(f)
	var reach := BattleConfig.ESCORT_RADIUS * BattleConfig.SUB
	if enemy != null and BattleConfig.SNIPER_UNITS.has(f.unit) and _dist2(enemy.x, enemy.y, ram.x, ram.y) > reach * reach:
		# cel z pierwszeństwa Strzelca wyborowego (#964) bywa daleko od taranu: wtedy najbliższy wróg jak u reszty
		enemy = _enemy_for(f, false)
	if enemy != null and _dist2(enemy.x, enemy.y, ram.x, ram.y) <= reach * reach:
		f.target = enemy.id
		if _in_range(f, enemy.x, enemy.y, range_of(f)):
			_strike_unit(f, enemy)
		else:
			_walk(f, enemy.cell(), enemy.x, enemy.y, true)
		return
	f.target = 0
	if _dist2(f.x, f.y, ram.x, ram.y) > BattleConfig.SUB * BattleConfig.SUB:
		_walk(f, ram.cell(), ram.x, ram.y, false)


func _nearest_ram(f: Fighter) -> Fighter:
	var best: Fighter = null
	var best_d := 0
	_near_refresh()
	for g: Fighter in _live[f.side]:
		if not g.alive() or g.unit != UnitTypes.Unit.RAM:
			continue
		var d := _dist2(f.x, f.y, g.x, g.y)
		if best == null or d < best_d:
			best = g
			best_d = d
	return best


## Idzie do budynku `t`; z `breach` burzy go (i to, co stoi na drodze), gdy dojdzie.
func _walk_to(f: Fighter, t: Structure, breach: bool) -> void:
	var c := t.rect.position
	_walk(f, c, c.x * BattleConfig.SUB + BattleConfig.SUB / 2, c.y * BattleConfig.SUB + BattleConfig.SUB / 2, breach)


## Środek prostokąta kratek w podjednostkach.
static func _rect_center_sub(r: Rect2i) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i((r.position.x * 2 + r.size.x) * BattleConfig.SUB / 2, (r.position.y * 2 + r.size.y) * BattleConfig.SUB / 2)


## Czy najbliższy punkt prostokąta kratek `r` jest w zasięgu `cells` kratek od jednostki, a nie w jej martwej
## strefie (min_range_of, #751).
func _rect_in_range(f: Fighter, r: Rect2i, cells: int) -> bool:
	var d := _rect_dist2(f, r)
	var reach := maxi(1, cells) * BattleConfig.SUB
	return d <= reach * reach and not _too_close(f, d)


## Kwadrat odległości (podjednostki) od jednostki do najbliższego punktu prostokąta kratek `r`.
func _rect_dist2(f: Fighter, r: Rect2i) -> int:
	var nx := clampi(f.x, r.position.x * BattleConfig.SUB, r.end.x * BattleConfig.SUB - 1)
	var ny := clampi(f.y, r.position.y * BattleConfig.SUB, r.end.y * BattleConfig.SUB - 1)
	return _dist2(f.x, f.y, nx, ny)


## Odwrót z planu (#18): oddział, który stracił swój próg procentowy ludzi, wycofuje się jak przy
## złamanym morale.
func _count_loss(f: Fighter) -> void:
	var key := _squad_key(f.side, f.squad)
	_sq_dead[key] = int(_sq_dead.get(key, 0)) + 1
	var o := _order(f)
	if o == null or o.retreat_percent <= 0:
		return
	if _sq_dead[key] * 100 >= o.retreat_percent * int(squad_size.get(key, 1)):
		_sq_retreat[key] = true


# --- Osłona i Fałszywy atak (#106, ADR 0030) -----------------------------------------------------------

## Żywi w oddziale `squad` strony `side` (liczeni raz na tick).
func _alive_in(side: int, squad: int) -> int:
	if _sq_alive_tick != tick:
		_sq_alive.clear()
		for g in fighters:
			if g.alive():
				var k := _squad_key(g.side, g.squad)
				_sq_alive[k] = int(_sq_alive.get(k, 0)) + 1
		_sq_alive_tick = tick
	return int(_sq_alive.get(_squad_key(side, squad), 0))


## Czy oddział atakującego `squad` jeszcze walczy: ma żywych, nie złamał się i nie wycofał z rozkazu.
func _squad_fighting(squad: int) -> bool:
	var key := _squad_key(Side.ATTACKER, squad)
	return _alive_in(Side.ATTACKER, squad) > 0 and squad_morale(Side.ATTACKER, squad) >= rout_morale(Side.ATTACKER) \
			and not _sq_retreat.has(key)


## Czy oddział `squad` z Osłoną osłania: wystartował, walczy, a jego osłaniany oddział też walczy.
func _covering(squad: int) -> bool:
	var o := order_of(squad)
	return o != null and o.manoeuvre == AttackPlan.Manoeuvre.COVER and _sq_started.has(_squad_key(Side.ATTACKER, squad)) \
			and _squad_fighting(squad) and _squad_fighting(o.escort)


## Czy atak ma osłony, które przejmują strzały (_shield_for): oddział w Osłonie albo Kota przy oddziale (#1343).
func _shields_up() -> bool:
	_find_helpers()
	return not _covers.is_empty() or not _mantlets.is_empty()


## Kogo trafia strzał wymierzony w atakującego `t`: najbliższą `t` jednostkę osłaniającego oddziału
## (_covering) albo Kota, który idzie przy oddziale (#1343) i nie ucieka, w promieniu COVER_RADIUS kratek (przy remisie niższe id), a bez niej samego `t`.
func _shield_for(t: Fighter) -> Fighter:
	if t.side != Side.ATTACKER:
		return t
	var best := t
	var best_d := -1
	for g in fighters:
		if g == t or g.side != Side.ATTACKER or not g.alive() or g.retreating:
			continue
		var kot: bool = _mantlets.get(g.squad - 1) == g and not routed(g)
		var o := _order(g)
		if not kot and (o == null or o.manoeuvre != AttackPlan.Manoeuvre.COVER or g.unit == UnitTypes.Unit.WAR_WAGON):
			continue  # Wóz bojowy w Osłonie nie przejmuje strzałów, chroni aurą (#627, ADR 0080)
		var gc := g.cell()
		var tc := t.cell()
		if maxi(absi(gc.x - tc.x), absi(gc.y - tc.y)) > BattleConfig.COVER_RADIUS or not (kot or _covering(g.squad)):
			continue
		var d := _dist2(g.x, g.y, t.x, t.y)
		if best_d < 0 or d < best_d:
			best = g
			best_d = d
	return best


## Osłona (#106): idzie przy najbliższej jednostce osłanianego oddziału (najdalej COVER_FOLLOW kratek) i bije
## wroga w zasięgu bez pościgu. Gdy osłaniany padnie albo się wycofa, oddział działa jak Szturm frontalny.
## Taran w Osłonie (#105, ADR 0046) nie walczy z jednostkami i jedzie drogami Tarana, a bez osłanianego bije bramę.
func _order_cover(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	var ram := f.unit == UnitTypes.Unit.RAM
	if not _squad_fighting(o.escort):
		if ram:
			_ram_act(f)
		else:
			_order_assault(f, o, key)
		return
	if not ram and _hold(f):
		return
	var lead: Fighter = null
	var lead_d := 0
	for g in fighters:
		if g.side == Side.ATTACKER and g.squad == o.escort and g.alive():
			var d := _dist2(f.x, f.y, g.x, g.y)
			if lead == null or d < lead_d:
				lead = g
				lead_d = d
	var lc := lead.cell()
	var fc := f.cell()
	if maxi(absi(lc.x - fc.x), absi(lc.y - fc.y)) <= BattleConfig.COVER_FOLLOW:
		return
	if ram:
		_walk(f, lc, lead.x, lead.y, false, _ram_astar)
	else:
		_walk(f, lc, lead.x, lead.y, true)


## Fałszywy atak (#106): oddział idzie pod wskazany odcinek (bez wskazania najbliższy wał albo palisadę),
## stoi tam FEINT_S sekund i bije wroga w zasięgu, ale muru nie burzy. Potem wraca na start drogą, która
## omija żywe budynki; od tej chwili zadanie jest wykonane (start „po oddziale”), a oddział nie jest
## wycofany (#98): na starcie broni się dalej. Cel padł przed dojściem: oddział od razu wraca.
func _order_feint(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	if _sq_feint.has(key) and tick - _sq_feint[key] >= BattleConfig.FEINT_S * BattleConfig.TICK_HZ:
		_sq_done[key] = true
	if _sq_done.has(key):
		if absi(f.cell().x - f.rally.x) <= 1 and absi(f.cell().y - f.rally.y) <= 1:
			_hold(f)
			return
		f.target = 0
		_walk(f, f.rally, f.rally.x * BattleConfig.SUB + BattleConfig.SUB / 2,
				f.rally.y * BattleConfig.SUB + BattleConfig.SUB / 2, false, _retreat_astar)
		return
	if _hold(f):
		return
	if _sq_feint.has(key):
		return  # stoi pod murem i czeka na koniec pozoru
	var wall := _goal(o, key, null if _sq_goal.has(key) else _nearest_wall(f))
	if wall == null:
		return  # _goal oznaczył zadanie jako wykonane: od następnego ticku powrót
	if _touches(f.cell(), wall.rect):
		_sq_feint[key] = tick
		return
	var approach := _approach(f, wall)
	_walk(f, approach, approach.x * BattleConfig.SUB + BattleConfig.SUB / 2,
			approach.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)


## Wybicie wyłomu (#459, ADR 0049): Perriera, Mangonela, Trebusz, Kolubryna, Bombarda (#626) i Kartauna (#1260) idą na swoją kratkę
## postoju (jak w Ostrzale: od strony wejścia, na pełny zasięg od odcinka) i biją tylko wskazany odcinek wału, palisady, Pomostu albo bramę, także Mangonela,
## bez strzałów w jednostki (obszar 3×3 Perriery i Mangoneli zostaje). Upadek odcinka to wykonane zadanie, a potem machiny
## wybierają cele jak bez rozkazu. Bez odcinka muru na celu albo dla innej jednostki (np. zmieniony klient): Szturm
## frontalny.
func _order_breach(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	var seg := breach_segment(o, key)
	if seg == null or not _aims(f.unit):
		_order_assault(f, o, key)
		return
	if seg.hp <= 0:
		_sq_done[key] = true
		_artillery_act(f, null)
		return
	_shell(f, key, seg)


## Machina `f` ostrzeliwuje tylko budynek `s`: z miejsca, gdy ma go w zasięgu, inaczej idzie na postój oddziału na pełny
## zasięg (Wybicie wyłomu i Bombardowanie).
func _shell(f: Fighter, key: int, s: Structure) -> void:
	f.target = 0
	var r := maxi(1, range_of(f))
	if _rect_in_range(f, s.rect, r):
		_strike_structure(f, s)
		return
	var hold := _fire_hold_cell(key, s, r, AttackPlan.NO_TARGET, min_range_of(f))
	if f.cell() != hold:
		_walk(f, hold, hold.x * BattleConfig.SUB + BattleConfig.SUB / 2, hold.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)
		return
	var a := _approach(f, s)  # z postoju budynku nie widać: podchodzi bliżej
	_walk(f, a, a.x * BattleConfig.SUB + BattleConfig.SUB / 2, a.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)


## Odcinek Wybicia wyłomu oddziału (klucz `key`): budynek z umocnień (_breach_kind) na kratce celu, ustalony raz,
## także po upadku (hp 0). Null, gdy na celu nie ma odcinka muru ani bramy (wtedy cel ustala Szturm frontalny).
func breach_segment(o: AttackPlan.Order, key: int) -> Structure:
	if not _sq_goal.has(key):
		var s := _structure_at(o.target) if o.target != AttackPlan.NO_TARGET else null
		if s == null or not _breach_kind(s.kind):
			return null
		_sq_goal[key] = s.id
	var id := _sq_goal[key]
	if not structures.has(id) or not _breach_kind(structures[id].kind):
		return null
	return structures[id]


## Bombardowanie (#1089, ADR 0184): Haubice biją wskazany budynek za murami z pełnego zasięgu, aż padnie (zadanie wykonane),
## a potem tak samo następny, najbliższy od zburzonego (_next_bombard_target). Gdy za murami nic nie zostało, wybierają cele
## jak bez rozkazu. Bez takiego budynku na celu (mur, donżon, pusta kratka) albo dla innej jednostki (zmieniony klient):
## Szturm frontalny.
func _order_bombardment(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	var t := bombard_target(o, key) if AttackPlan.BOMBARDMENT_UNITS.has(f.unit) else null
	if t == null:
		_order_assault(f, o, key)
		return
	if t.hp <= 0:
		_sq_done[key] = true
		t = _next_bombard_target(key, t)
		if t == null:
			_artillery_act(f, null)
			return
	_shell(f, key, t)


## Następny cel Bombardowania oddziału po upadku `fallen`: najbliższy od niego stojący budynek za murami (przy remisie
## pierwszy w kolejności budynków), z nowym postojem. Null, gdy żadnego nie ma.
func _next_bombard_target(key: int, fallen: Structure) -> Structure:
	var best: Structure = null
	var best_d := 0
	for id: int in structures:
		var s := structures[id]
		if s.hp <= 0 or not _bombardable(s):
			continue
		var d := _rect_gap2(fallen.rect, s.rect)
		if best == null or d < best_d:
			best = s
			best_d = d
	if best != null:
		_sq_goal[key] = best.id
		_sq_fire.erase(key)
	return best


## Kwadrat odległości w kratkach między prostokątami `a` i `b` (0, gdy się stykają bokiem albo nachodzą).
static func _rect_gap2(a: Rect2i, b: Rect2i) -> int:
	var dx := maxi(0, maxi(b.position.x - a.end.x, a.position.x - b.end.x))
	var dy := maxi(0, maxi(b.position.y - a.end.y, a.position.y - b.end.y))
	return dx * dx + dy * dy


## Budynek Bombardowania oddziału (klucz `key`): stoi za murami na kratce celu i nie jest donżonem, ustalony raz (po upadku
## zmienia go _next_bombard_target). Null, gdy takiego nie ma.
func bombard_target(o: AttackPlan.Order, key: int) -> Structure:
	_ensure_inside()
	if not _sq_goal.has(key):
		var s := _structure_at(o.target) if o.target != AttackPlan.NO_TARGET else null
		if s == null or not _bombardable(s):
			return null
		_sq_goal[key] = s.id
	var id := _sq_goal[key]
	if not structures.has(id) or not _bombardable(structures[id]):
		return null
	return structures[id]


func _bombardable(s: Structure) -> bool:
	return s.kind != BuildingTypes.Kind.KEEP and _inside_structure(s)


# --- Podkop (#460, ADR 0049) ----------------------------------------------------------------------------

## Podkop: Górnicy idą pod wskazany odcinek wału, palisady albo Pomostu (bez bramy) i kopią, stojąc przy nim. Przy
## kopaniu nie walczą (są odsłonięci, chroni ich tylko Kot), a w drodze biją wroga w zasięgu bez pościgu. Każdy żywy
## Górnik przy odcinku dodaje tick kopania na tick; po MINE_S górniko-sekundach odcinek wali się w wyłom (_destroy,
## co uruchamia Rezerwę i Odwrót), a zadanie jest wykonane. Po upadku odcinka (także z innej przyczyny) Górnicy walczą
## jak bez rozkazu. Saper (#1261, ADR 0214) robi to samo SAPPER_MINE_RATE× szybciej i podkopie też Bastion. Bez takiego
## celu albo dla innej jednostki (np. zmieniony klient): Szturm frontalny. Po Kontrminach (#1263) pod odcinkiem nie da się
## już kopać: oddział walczy jak bez rozkazu. Minier (#1090) zakłada pod wskazanym budynkiem minę (_mine_act).
func _order_mine(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	var seg := mine_segment(o, key, f.unit) if AttackPlan.unit_can(AttackPlan.Manoeuvre.MINE, f.unit) else null
	if seg == null:
		_order_assault(f, o, key)
		return
	if seg.hp <= 0 or countermined.has(seg.id):
		_sq_done[key] = true
		_default_act(f)
		return
	if BattleConfig.POWDER_MINERS.has(f.unit):
		_mine_act(f, seg)
		return
	if _touches(f.cell(), seg.rect):
		f.target = 0
		mine_work[seg.id] = int(mine_work.get(seg.id, 0)) + _mine_step(f)
		if mine_work[seg.id] >= mine_ticks(seg.kind):
			_destroy(seg)
			_sq_done[key] = true
		return
	if _hold(f):
		return
	var a := _mine_spot(f, seg)
	_walk(f, a, a.x * BattleConfig.SUB + BattleConfig.SUB / 2, a.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)


## Ile górniko-ticków dodaje w tym ticku `f`, w Podkopie albo w Kontrminach: mine_rate, w ataku szybciej z Musztrą (#1252)
## i Marszałkiem (#117), a po obu stronach z Inżynierem fortyfikacji (#114) i perkiem Saper (#1265). Procenty mnożą się przed _paced, bo dwa razy zaokrąglony tick
## gubiłby część premii.
func _mine_step(f: Fighter) -> int:
	var percent := _work_percent(f.side)
	if general_is(f.side, Generals.Kind.FORT_ENGINEER):
		@warning_ignore("integer_division")
		percent = percent * (Generals.FORT_ENGINEER_MINE_PERCENT if f.side == Side.ATTACKER
				else Generals.FORT_ENGINEER_COUNTERMINE_PERCENT) / 100
	if general_perk(f.side, Generals.Perk.SAPPER):
		@warning_ignore("integer_division")
		percent = percent * Generals.SAPPER_WORK_PERCENT / 100
	return _paced(mine_rate(f.unit), percent)


## Ile górniko-ticków na tick kopie jednostka `unit`, w Podkopie i w Kontrminach: Saper SAPPER_MINE_RATE, Górnik 1.
static func mine_rate(unit: int) -> int:
	return BattleConfig.SAPPER_MINE_RATE if BattleConfig.SAPPERS.has(unit) else 1


## Ile górniko-ticków kopania wali budynek `kind`: odcinek muru MINE_S, Bastion BASTION_MINE_S sekund (#1261).
static func mine_ticks(kind: int) -> int:
	return (BattleConfig.BASTION_MINE_S if kind == BuildingTypes.Kind.BASTION else BattleConfig.MINE_S) * BattleConfig.TICK_HZ


## Czy jednostka `unit` podkopie budynek `kind`: odcinek muru każda z Podkopem, Bastion tylko Saper (#1261), a Minier (#1090)
## zaminuje mur, Bastion i Kazamatę (POWDER_MINE_KINDS).
static func minable(unit: int, kind: int) -> bool:
	return BuildingTypes.is_wall_line(kind) or (kind == BuildingTypes.Kind.BASTION and BattleConfig.SAPPERS.has(unit)) \
			or (BattleConfig.POWDER_MINE_KINDS.has(kind) and BattleConfig.POWDER_MINERS.has(unit))


## Kratka, z której Górnik `f` kopie pod odcinkiem `seg`: wolna, przy odcinku, od zewnątrz murów (poza _inside),
## najbliższa jemu; bez takiej jak przy drabinie (_approach). Bez tego Górnik szedł na kratkę za palisadą, bliższą
## w linii prostej, i stał przed murem.
func _mine_spot(f: Fighter, seg: Structure) -> Vector2i:
	_ensure_inside()
	var best := Vector2i(-1, -1)
	var best_d := -1
	var here := f.cell()
	for c in _ring(seg.rect):
		if not _free_ground(c) or (not _inside.is_empty() and _inside[c.y * _terrain.size + c.x] == 1):
			continue
		var d := (c - here).length_squared()
		if best_d < 0 or d < best_d:
			best = c
			best_d = d
	return best if best_d >= 0 else _approach(f, seg)


## Cel Podkopu oddziału jednostek `unit` (klucz `key`): wał, palisada albo Pomost, a dla Sapera i Miniera też inne (minable), na
## kratce celu, ustalony raz, także po upadku (hp 0). Null, gdy na celu nie ma takiego budynku (wtedy cel ustala Szturm
## frontalny).
func mine_segment(o: AttackPlan.Order, key: int, unit: int) -> Structure:
	if not _sq_goal.has(key):
		var s := _structure_at(o.target) if o.target != AttackPlan.NO_TARGET else null
		if s == null or not minable(unit, s.kind):
			return null
		_sq_goal[key] = s.id
	var id := _sq_goal[key]
	if not structures.has(id) or not minable(unit, structures[id].kind):
		return null
	return structures[id]


# --- Mina Miniera (#1090, ADR 0235) --------------------------------------------------------------------

## Minier idzie z miną pod budynek `aim` (Podkop), a bez niego, albo gdy nie ma do niego dojścia, pod najbliższą dostępną Kazamatę
## lub Bastion, a bez nich pod najbliższy dostępny mur (_nearest_mine_target). Przy budynku zakłada ją przez POWDER_MINE_S
## górniko-sekund (z premiami Podkopu, _mine_step) i ginie w wybuchu. Z mokrym prochem (#1273) czeka na suchym, aż wyschnie.
## Bez celu stoi.
func _mine_act(f: Fighter, aim: Structure) -> void:
	f.target = 0
	if f.charge > 0 and not _mine_open(structures[f.charge]):
		f.charge = 0
		f.fuse = 0
	if aim != null and f.fuse == 0 and f.charge != aim.id and _charge_spot(f, aim).x >= 0:
		f.charge = aim.id
	if f.charge == 0:
		f.charge = _nearest_mine_target(f)
	if f.charge < 0:
		return
	var s := structures[f.charge]
	var here := f.cell()
	var beside := _touches(here, s.rect)
	if beside and f.wet == 0:
		f.fuse += _mine_step(f)
		if f.fuse >= BattleConfig.POWDER_MINE_S * BattleConfig.TICK_HZ:
			_blow_mine(f, s)
		return
	if beside and not _in_water(here):
		return  # proch schnie
	var spot := _charge_spot(f, s)
	if spot.x >= 0 and spot != here:
		_walk(f, spot, spot.x * BattleConfig.SUB + BattleConfig.SUB / 2, spot.y * BattleConfig.SUB + BattleConfig.SUB / 2, false,
				_retreat_astar)


## Wybuch miny Miniera `f` pod budynkiem `s`. Minier ginie jak Petardier: zwykła strata (_count_loss), bez spadku morale oddziału.
func _blow_mine(f: Fighter, s: Structure) -> void:
	f.cooldown = 0
	_strike_structure(f, s)
	f.hp = 0
	_count_loss(f)
	_blast_fx(s.rect)


## Czy pod budynkiem `s` da się jeszcze założyć minę: stoi, a Kontrminy (#1263) nie zniszczyły pod nim podkopu.
func _mine_open(s: Structure) -> bool:
	return s.hp > 0 and not countermined.has(s.id)


## Id budynku, pod który Minier `f` idzie bez wskazania: najbliższy z POWDER_MINE_KINDS, do którego ma dojście, a bez takiego
## najbliższy odcinek muru; przy remisie pierwszy w kolejności budynków. -1, gdy nie ma żadnego.
func _nearest_mine_target(f: Fighter) -> int:
	for walls: bool in [false, true]:
		var best := -1
		var best_d := 0
		for id: int in structures:
			var s := structures[id]
			if not (BuildingTypes.is_wall_line(s.kind) if walls else BattleConfig.POWDER_MINE_KINDS.has(s.kind)) or not _mine_open(s):
				continue
			var d := _rect_dist2(f, s.rect)
			if (best < 0 or d < best_d) and _charge_spot(f, s).x >= 0:
				best = id
				best_d = d
		if best >= 0:
			return best
	return -1


## Kratka przy budynku `s`, na której Minier `f` zakłada minę: wolna, z dojściem, najpierw sucha, potem najbliższa jemu.
## (-1, -1), gdy takiej nie ma.
func _charge_spot(f: Fighter, s: Structure) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 0
	var best_dry := false
	var here := f.cell()
	var region := _region_at(here)
	if region == 0:
		return best
	for c in _ring(s.rect):
		if not _free_ground(c) or _region_at(c) != region:
			continue
		var dry := not _in_water(c)
		var d := (c - here).length_squared()
		if best.x < 0 or (dry and not best_dry) or (dry == best_dry and d < best_d):
			best = c
			best_d = d
			best_dry = dry
	return best


## Numer spójnego obszaru dróg omijających żywe budynki (_retreat_astar), w którym leży kratka `c`; 0 dla nieprzechodniej i poza
## mapą.
func _region_at(c: Vector2i) -> int:
	return _areas_of(_retreat_astar).area(c)


## Spójne obszary siatki dróg `grid` (_retreat_astar albo _rider_astar: innym siatkom kratki otwiera nie tylko _destroy).
func _areas_of(grid: AStarGrid2D) -> PathAreas:
	if not _areas.has(grid):
		_areas[grid] = PathAreas.new(grid, _terrain.size)
	return _areas[grid]


# --- Kontrminy (#1263, ADR 0220) -----------------------------------------------------------------------

## Kontrminy: Górnik albo Saper obrońcy stoi na swojej kratce i nie wychodzi. Wroga w zasięgu ciosu bije, a bez niego kopie
## pod najbliższy słyszany podkop (_heard_mine). Po COUNTERMINE_S górniko-sekundach (suma całej załogi) podkop jest zniszczony.
func _countermine_act(f: Fighter) -> void:
	if _hold(f):
		return
	if f.cell() != f.post:
		_walk(f, f.post, f.post.x * BattleConfig.SUB + BattleConfig.SUB / 2, f.post.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)
		return
	var seg := _heard_mine(defence[f.squad].post)
	if seg == null:
		return
	countermine_work[seg.id] = int(countermine_work.get(seg.id, 0)) + _mine_step(f)
	if countermine_work[seg.id] >= BattleConfig.COUNTERMINE_S * BattleConfig.TICK_HZ:
		_collapse_mine(seg)


## Zaczęty podkop albo zakładana mina (_mines) pod żywym budynkiem do COUNTERMINE_RADIUS kratek (w pionie i poziomie) od posterunku `post`, najbliższy,
## przy remisie o niższym id; null, gdy załoga nic nie słyszy.
func _heard_mine(post: Vector2i) -> Structure:
	var best: Structure = null
	var best_d := BattleConfig.COUNTERMINE_RADIUS + 1
	for id: int in _mines():
		var s := structures[id]
		if s.hp <= 0:
			continue
		var d := mine_distance(post, s.rect)
		if d < best_d or (best != null and d == best_d and id < best.id):
			best = s
			best_d = d
	return best


## Id budynków, pod którymi trwa podkop albo jakiś Minier (#1090) zakłada właśnie minę.
func _mines() -> Array:
	var out := mine_work.keys()
	for f in fighters:
		if f.fuse > 0 and f.alive() and not out.has(f.charge):
			out.append(f.charge)
	return out


## Odległość budynku `rect` od posterunku `post` w kratkach, większa z pionowej i poziomej; 0 na budynku. Tak samo liczy
## ją karta Kasztelanii (MineRisk, #711).
static func mine_distance(post: Vector2i, rect: Rect2i) -> int:
	var gap := (rect.position - post).max(post - rect.end + Vector2i.ONE).max(Vector2i.ZERO)
	return maxi(gap.x, gap.y)


## Zniszczony podkop pod `seg`: postęp przepada, odcinka nie da się już podkopać, a każdy, kto pod nim kopie albo
## zakłada minę (#1090), dostaje COUNTERMINE_DAMAGE obrażeń.
func _collapse_mine(seg: Structure) -> void:
	mine_work.erase(seg.id)
	countermine_work.erase(seg.id)
	countermined[seg.id] = true
	for f in fighters:
		if f.side != Side.ATTACKER or not f.alive() or routed(f) or not _touches(f.cell(), seg.rect):
			continue
		var o := _order(f)
		var digs := f.fuse > 0 and f.charge == seg.id if BattleConfig.POWDER_MINERS.has(f.unit) else (o != null
				and o.manoeuvre == AttackPlan.Manoeuvre.MINE and mine_segment(o, _squad_key(f.side, f.squad), f.unit) == seg)
		if digs:
			if record_fx:
				_trap_fx(f.cell())
			_hurt(f, BattleConfig.COUNTERMINE_DAMAGE)
			f.fuse = 0
			f.charge = 0


# --- Rezerwa i Odwrót do donżonu (#106, ADR 0030) -------------------------------------------------------

## Czy budynek `s` jest umocnieniem, którego upadek to wyłom: wał, palisada, Pomost strzelecki (#389) albo brama.
static func _breach_kind(kind: int) -> bool:
	return BuildingTypes.is_wall_line(kind) or kind == BuildingTypes.Kind.GATE


## Czy machina z BattleConfig.WALL_ONLY bije budynek rodzaju `kind`: mur i bramę (_breach_kind) każda, a Kartauna
## (TOWER_BREAKERS, #1260, ADR 0212) także baszty z Bastionem i dzieła zewnętrzne. Wyłomem dalej jest tylko _breach_kind.
static func _siege_kind(unit: int, kind: int) -> bool:
	return _breach_kind(kind) or (BattleConfig.TOWER_BREAKERS.has(unit)
			and (BuildingTypes.is_tower(kind) or BuildingTypes.is_outwork(kind)))


## Zagrożenie dla Rezerwy, szukane co THREAT_TICKS (z `force` od razu): najpierw wyłom (zawalony wał,
## palisada albo brama) najbliżej donżonu, a bez niego atakujący najbliżej donżonu, który wszedł po drabinie
## (jego kratka) albo stoi przy żywym wale, palisadzie lub bramie (kratka przy tym odcinku najbliżej donżonu).
## Wóz i wycofani nie zagrażają. Bez zagrożenia NO_THREAT. Kolejność przeglądania jest stała (id).
func _refresh_threat(force: bool) -> void:
	if not force and _threat_tick >= 0 and tick - _threat_tick < BattleConfig.THREAT_TICKS:
		return
	_threat_tick = tick
	_threat = NO_THREAT
	var center := _objective_cell()
	var best_d := -1
	var ids := structures.keys()
	ids.sort()
	for id: int in ids:
		var s := structures[id]
		if s.hp > 0 or not _breach_kind(s.kind):
			continue
		var d := (s.rect.position - center).length_squared()
		if best_d < 0 or d < best_d:
			_threat = s.rect.position
			best_d = d
	if _threat != NO_THREAT:
		return
	for f in fighters:
		if f.side != Side.ATTACKER or not f.alive() or routed(f) or f.unit == UnitTypes.Unit.WAGON:
			continue
		var c := f.cell()
		if not f.climbed:
			c = NO_THREAT
			for id: int in ids:
				var s := structures[id]
				if s.hp > 0 and _breach_kind(s.kind) and s.rect.grow(1).has_point(f.cell()):
					c = _inner_cell(s, center)
					break
		if c == NO_THREAT:
			continue
		var d := (c - center).length_squared()
		if best_d < 0 or d < best_d:
			_threat = c
			best_d = d


## Wolna kratka przy odcinku `s` najbliżej kratki `center` (od strony donżonu); bez wolnej sam odcinek.
func _inner_cell(s: Structure, center: Vector2i) -> Vector2i:
	var best := s.rect.position
	var best_d := -1
	for c in _ring(s.rect):
		if not _free_ground(c):
			continue
		var d := (c - center).length_squared()
		if best_d < 0 or d < best_d:
			best = c
			best_d = d
	return best


## Rezerwa: broni kratki zagrożenia jak Obrona odcinka, a bez zagrożenia wraca na swoje miejsce przy donżonie
## (kratka wycofania z ustawienia, Fighter.rally).
func _reserve_act(f: Fighter) -> void:
	f.post = _threat if _threat != NO_THREAT else f.rally
	_hold_section(f)


## Kratki wewnątrz murów: wszystko, czego wejście atakującego nie osiąga marszem po lądzie bez przejścia przez
## wał, palisadę, bramę albo wieżę (inne budynki i ruiny nie zatrzymują). Liczone raz, przed bitwą (drugi start
## #834 liczy od nowa, od obu wejść).
func _mark_inside() -> void:
	var size := _terrain.size
	var outside := PackedByteArray()
	outside.resize(size * size)
	_inside.resize(size * size)
	_inside.fill(0)
	var queue: Array[Vector2i] = []
	for start: Vector2i in [_spawn, _spawn2]:
		if _terrain.in_bounds(start) and not _fence(start) and outside[start.y * size + start.x] == 0:
			queue.append(start)
			outside[start.y * size + start.x] = 1
	if queue.is_empty():
		return  # bez wejścia na lądzie nie ma „wewnątrz”: Odwrót wyzwala tylko wyłom
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var n := c + d
			if not _terrain.in_bounds(n) or outside[n.y * size + n.x] == 1 or _fence(n):
				continue
			outside[n.y * size + n.x] = 1
			queue.append(n)
	for y in size:
		for x in size:
			var c := Vector2i(x, y)
			if outside[y * size + x] == 0 and not _fence(c):
				_inside[y * size + x] = 1


## Liczy wnętrze murów, gdy jeszcze nie jest policzone.
func _ensure_inside() -> void:
	if not _inside_ready:
		_mark_inside()
		_inside_ready = true


## Czy atakujący ma na polu albo w rezerwie machinę bijącą budynki wewnątrz murów (BattleConfig.INSIDE_ARTILLERY).
func _has_inside_artillery() -> bool:
	for f in fighters:
		if f.side == Side.ATTACKER and BattleConfig.INSIDE_ARTILLERY.has(f.unit):
			return true
	for squad: int in _waiting:
		for f: Fighter in _waiting[squad]:
			if BattleConfig.INSIDE_ARTILLERY.has(f.unit):
				return true
	return false


## Czy kratka zatrzymuje marsz przy liczeniu wnętrza murów: woda, przeszkoda albo umocnienie (wał, palisada,
## brama, wieża).
func _fence(c: Vector2i) -> bool:
	if not _terrain.is_walkable(c) or obstacles.has(c):
		return true
	var s := _structure_at(c)
	return s != null and (_breach_kind(s.kind) or BuildingTypes.is_tower(s.kind))


## Mury upadły (raz na bitwę): pierwszy wyłom albo atakujący (nie wycofany, nie Wóz) na kratce wewnątrz murów.
func _check_walls_fallen() -> void:
	for id: int in structures:
		var s := structures[id]
		if s.hp <= 0 and _breach_kind(s.kind):
			_walls_fallen = true
			return
	if _inside.is_empty():
		return
	for f in fighters:
		if f.side != Side.ATTACKER or not f.alive() or routed(f) or f.unit == UnitTypes.Unit.WAGON:
			continue
		var c := f.cell()
		if _terrain.in_bounds(c) and _inside[c.y * _terrain.size + c.x] == 1:
			_walls_fallen = true
			return


## Czy `f` to strzelec obrońcy ze stanowiskiem na Drodze krytej (#1257). Po odwrocie jego miejsce jest już przy donżonie.
func _on_covered_way(f: Fighter) -> bool:
	return covered_way.has(f.post) and UnitTypes.unit_class(f.unit) == RecruitmentConfig.UnitClass.RANGED


## Odwrót z Drogi krytej (#1257, ADR 0210): oddział z zadaniem Odwrót do donżonu schodzi z niej, zanim padną mury, gdy
## atakujący (nie wycofany, nie Wóz) stanie najwyżej COVERED_WAY_WITHDRAW_CELLS kratki od któregoś z jego strzelców. Bez
## drogi do donżonu (zamknięty pierścień bez bramy) oddział zostaje i walczy. Rozstrzyga się raz na oddział.
func _check_covered_way() -> void:
	var keep := _objective_structure()
	if keep == null:
		return
	for f in fighters:
		if f.side != Side.DEFENDER or not f.alive() or _withdrawn.has(f.squad) or not _on_covered_way(f) \
				or not defence.has(f.squad) or defence[f.squad].task != DefensePlan.Task.RETREAT or routed(f):
			continue
		for o: Fighter in _foes(Side.DEFENDER):
			if o.aboard != 0 or o.unit == UnitTypes.Unit.WAGON or routed(o):
				continue
			var d := (o.cell() - f.cell()).abs()
			if maxi(d.x, d.y) <= BattleConfig.COVERED_WAY_WITHDRAW_CELLS:
				_withdrawn[f.squad] = not _rider_astar.get_id_path(f.cell(), _inner_cell(keep, f.cell())).is_empty()
				break


## Marsz z Drogi krytej do donżonu (#1257): bez walki, przez własną bramę (siatka wypadu konnicy). True, póki trwa; przy
## donżonie (i gdy nie ma którędy iść) dalej liczy się zwykły odwrót (_fall_back_act), który ustawia Fighter.post.
func _withdraw_act(f: Fighter) -> bool:
	var keep := _objective_structure()
	if keep == null or f.wall != 0:
		return false
	if not _fallback.has(f.id):
		_fallback[f.id] = _inner_cell(keep, f.cell())
	var to := _fallback[f.id]
	if f.post == to or f.cell() == to:
		return false
	f.target = 0
	_walk(f, to, to.x * BattleConfig.SUB + BattleConfig.SUB / 2, to.y * BattleConfig.SUB + BattleConfig.SUB / 2, false,
			_rider_astar)
	return not f.path.is_empty()


## Odwrót do donżonu po upadku murów: obrońca schodzi z muru, strzelec wchodzi na donżon (wolna kratka donżonu,
## wierszami), a reszta i strzelcy bez miejsca bronią kratki tuż przy donżonie (najbliższej, ustalanej raz),
## jak Obrona odcinka; stojąc w pasie przy donżonie blokują zdobycie.
func _fall_back_act(f: Fighter) -> void:
	var keep := _objective_structure()
	if keep == null:
		_hold_section(f)
		return
	if f.wall == keep.id:
		_wall_act(f)
		return
	if f.wall != 0:
		_step_down(f)
	if range_of(f) >= BattleConfig.RANGED_MIN_RANGE and keep.kind == BuildingTypes.Kind.KEEP \
			and _touches(f.cell(), keep.rect):
		var slot := _keep_slot(keep)
		if slot.x >= 0:
			f.wall = keep.id
			_put(f, slot)
			f.path.clear()
			f.target = 0
			return
	if not _fallback.has(f.id):
		_fallback[f.id] = _inner_cell(keep, f.cell())
	f.post = _fallback[f.id]
	_hold_section(f)


## Pierwsza kratka donżonu (wierszami), na której nie stoi żywy obrońca jego załogi, albo (-1, -1).
func _keep_slot(keep: Structure) -> Vector2i:
	for y in range(keep.rect.position.y, keep.rect.end.y):
		for x in range(keep.rect.position.x, keep.rect.end.x):
			var c := Vector2i(x, y)
			var taken := false
			for g in fighters:
				if g.alive() and g.wall == keep.id and g.cell() == c:
					taken = true
					break
			if not taken:
				return c
	return Vector2i(-1, -1)


# --- Inżynieria (#105, ADR 0046) ----------------------------------------------------------------------

## Fosa na drodze oddziału (#1343, ADR 0234): Cieśla robi na niej kładkę (BRIDGE_BUILD_S, sucha i wodna), a Kopacz
## zasypuje suchą (MOAT_FILL_S). Pontonier (#1090, ADR 0235) stawia na wodnej most (PONTOON_BUILD_S). Wychodzi przed oddział, gdy fosa jest najwyżej MOAT_AHEAD_CELLS kratek ścieżki przed nim,
## stoi na niej, aż skończy, i wraca. Kilku na jednej kratce nie robi szybciej (praca liczy się raz na tick). True, gdy
## pomocnik w tym ticku szedł do fosy albo pracował.
func _moat_act(f: Fighter) -> bool:
	if f.unit != UnitTypes.Unit.CARPENTER and f.unit != UnitTypes.Unit.DIGGER and f.unit != UnitTypes.Unit.PONTONEER:
		return false
	if _moat_jobs.has(f.id) and not _moat_open(f.unit, _moat_jobs[f.id]):
		_moat_jobs.erase(f.id)
	if not _moat_jobs.has(f.id):
		var ahead := _moat_ahead(f)
		if ahead.x < 0:
			return false
		_moat_jobs[f.id] = ahead
	var c := _moat_jobs[f.id]
	if f.cell() != c:
		_walk(f, c, c.x * BattleConfig.SUB + BattleConfig.SUB / 2, c.y * BattleConfig.SUB + BattleConfig.SUB / 2, false,
				_retreat_astar)
		if f.path.is_empty():
			_moat_jobs.erase(f.id)  # nie ma dojścia
			return false
		return true
	if f.unit == UnitTypes.Unit.PONTONEER:
		_build_pontoon(c)
		return true
	if int(_bridge_tick.get(c, -1)) != tick:
		_bridge_tick[c] = tick
		_bridge_work[c] = int(_bridge_work.get(c, 0)) + 1
		var digs := f.unit == UnitTypes.Unit.DIGGER
		if _bridge_work[c] >= (BattleConfig.MOAT_FILL_S if digs else BattleConfig.BRIDGE_BUILD_S) * BattleConfig.TICK_HZ:
			(filled if digs else bridges)[c] = true
			_bridge_work.erase(c)
			_bridge_tick.erase(c)
	return true


## Tick budowy mostu (#1090) na kratce `c`. Gotowy most otwiera drogę Tarana wszystkim machinom, więc szukają jej od nowa.
func _build_pontoon(c: Vector2i) -> void:
	if int(_pontoon_tick.get(c, -1)) == tick:
		return
	_pontoon_tick[c] = tick
	_pontoon_work[c] = int(_pontoon_work.get(c, 0)) + 1
	if _pontoon_work[c] < BattleConfig.PONTOON_BUILD_S * BattleConfig.TICK_HZ:
		return
	pontoons[c] = true
	_pontoon_work.erase(c)
	_pontoon_tick.erase(c)
	_ram_astar.set_point_solid(c, false)
	if _pontoon_astar != null:
		_pontoon_astar.set_point_weight_scale(c, BattleConfig.FREE_PATH_WEIGHT)
	for f in fighters:
		if f.side == Side.ATTACKER and RecruitmentConfig.PIECE_UNITS.has(f.unit):
			f.repath_in = 0


## Ile procent mostu stoi już na budowanych kratkach (kratka → 0..99), dla widoku.
func pontoon_progress() -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for c in _pontoon_work:
		@warning_ignore("integer_division")
		out[c] = _pontoon_work[c] * 100 / (BattleConfig.PONTOON_BUILD_S * BattleConfig.TICK_HZ)
	return out


## Drogi Tarana albo Wieży oblężniczej `f`: _ram_astar, a z żywym Pontonierem przy oddziale (#1090) także przez fosę wodną, którą
## on zabuduje (_pontoon_astar).
func _machine_grid(f: Fighter) -> AStarGrid2D:
	if water_moat.is_empty() or not _has_pontoneer(f):
		return _ram_astar
	if _pontoon_astar == null:
		_pontoon_astar = AStarGrid2D.new()
		_pontoon_astar.region = _ram_astar.region
		_pontoon_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		_pontoon_astar.update()
		for y in _terrain.size:
			for x in _terrain.size:
				var c := Vector2i(x, y)
				if water_moat.has(c) and not pontoons.has(c):
					_pontoon_astar.set_point_weight_scale(c, BattleConfig.PONTOON_PATH_WEIGHT)
				elif _ram_astar.is_point_solid(c):
					_pontoon_astar.set_point_solid(c, true)
	return _pontoon_astar


## Czy przy oddziale atakującego `f` idzie Pontonier (#1090), który żyje i nie ucieka.
func _has_pontoneer(f: Fighter) -> bool:
	if f.side != Side.ATTACKER:
		return false
	_find_helpers()
	return _pontoneers.has(f.squad) and _pontoneers[f.squad].alive() and not routed(_pontoneers[f.squad])


## Czy machina `f` stoi na brzegu, bo następna kratka `next` to fosa wodna bez mostu (#1090): z Pontonierem przy oddziale czeka, aż
## go postawi, a Taran i Wieża oblężnicza nie wjadą do wody nigdy, także gdy Pontonier padł.
func _waits_for_pontoon(f: Fighter, next: Vector2i) -> bool:
	if water_moat.is_empty() or pontoons.has(next) or not water_moat.has(next) or f.side != Side.ATTACKER \
			or not RecruitmentConfig.PIECE_UNITS.has(f.unit) or routed(f):
		return false
	if water_moat.has(f.cell()) and not pontoons.has(f.cell()):
		return false  # już w wodzie: płynie dalej
	return _has_pontoneer(f) or (_pontoon_astar != null and (f.unit == UnitTypes.Unit.RAM or BattleConfig.SIEGE_TOWERS.has(f.unit)))


## Czy pomocnik `unit` ma co robić na kratce `c`: sucha fosa bez kładki i niezasypana, dla Cieśli także wodna bez kładki i mostu,
## a dla Pontoniera (#1090) tylko wodna bez mostu.
func _moat_open(unit: int, c: Vector2i) -> bool:
	if unit == UnitTypes.Unit.PONTONEER or pontoons.has(c):
		return water_moat.has(c) and not pontoons.has(c)
	return not bridges.has(c) and not filled.has(c) \
			and (moat.has(c) or (unit == UnitTypes.Unit.CARPENTER and water_moat.has(c)))


## Najbliższa kratka fosy do pracy (_moat_open) na ścieżkach jednostek oddziału pomocnika `f`, najwyżej MOAT_AHEAD_CELLS
## kratek przed jednostką; przy remisie wcześniejsza jednostka. (-1, -1), gdy fosy przed oddziałem nie ma.
func _moat_ahead(f: Fighter) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_n := BattleConfig.MOAT_AHEAD_CELLS + 1
	if moat.is_empty() and water_moat.is_empty():
		return best
	for o in fighters:
		if o.side != f.side or o.squad != f.squad - 1 or not o.alive() or o.aboard != 0 or routed(o):
			continue
		if _moat_open(f.unit, o.cell()):
			return o.cell()
		for i in range(o.path_index, mini(o.path.size(), o.path_index + best_n - 1)):
			if _moat_open(f.unit, o.path[i]):
				best = o.path[i]
				best_n = i - o.path_index + 1
				break
	return best


## Naprawy: Cieśla obrońcy bez wroga w zasięgu ciosu idzie do najbliższej uszkodzonej żywej palisady albo bramy
## (REPAIR_KINDS) najwyżej REPAIR_RADIUS kratek od siebie i co sekundę dodaje jej REPAIR_HP_PER_S, najwyżej do pełnej
## wytrzymałości. True, gdy naprawiał albo szedł naprawiać; inaczej walczy jak bez napraw.
func _repair_act(f: Fighter) -> bool:
	var enemy := _enemy_for(f)
	if enemy != null and _in_range(f, enemy.x, enemy.y, range_of(f)):
		return false
	var s := repair_target(f)
	if s == null:
		return false
	f.target = 0
	if _rect_in_range(f, s.rect, 1):
		if f.cooldown == 0:
			f.cooldown = BattleConfig.ATTACK_COOLDOWN_TICKS
			s.hp = mini(s.max_hp, s.hp + BattleConfig.REPAIR_HP_PER_S)
		return true
	var a := _approach(f, s)
	_walk(f, a, a.x * BattleConfig.SUB + BattleConfig.SUB / 2, a.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)
	return true


## Najbliższa (do najbliższego punktu budynku) żywa, uszkodzona palisada albo brama najwyżej REPAIR_RADIUS kratek
## od `f`; przy remisie pierwsza w kolejności budynków. Null, gdy nie ma czego naprawiać.
func repair_target(f: Fighter) -> Structure:
	var best: Structure = null
	var best_d := 0
	var reach := BattleConfig.REPAIR_RADIUS * BattleConfig.SUB
	for id: int in structures:
		var s := structures[id]
		if s.hp <= 0 or s.hp >= s.max_hp or not BattleConfig.REPAIR_KINDS.has(s.kind):
			continue
		var nx := clampi(f.x, s.rect.position.x * BattleConfig.SUB, s.rect.end.x * BattleConfig.SUB - 1)
		var ny := clampi(f.y, s.rect.position.y * BattleConfig.SUB, s.rect.end.y * BattleConfig.SUB - 1)
		var d := _dist2(f.x, f.y, nx, ny)
		if d > reach * reach:
			continue
		if best == null or d < best_d:
			best = s
			best_d = d
	return best


## Obrażenia `dmg` od strzał albo smoły w `t`: Taran, Kopacz i Cieśla (MANTLET_UNITS) atakującego najwyżej
## MANTLET_RADIUS kratek od żywego Kota swojej strony dostają MANTLET_PERCENT% (Kot, #105, ADR 0046), a strzelec
## osłonięty Wozem bojowym WAR_WAGON_PERCENT% (#627, ADR 0080, war_wagon_covers).
func mantlet_damage(t: Fighter, dmg: int) -> int:
	if war_wagon_covers(t):
		@warning_ignore("integer_division")
		return dmg * BattleConfig.WAR_WAGON_PERCENT / 100
	if t.side != Side.ATTACKER or not BattleConfig.MANTLET_UNITS.has(t.unit):
		return dmg
	var r := BattleConfig.MANTLET_RADIUS * BattleConfig.SUB
	for g in fighters:
		if g.side == t.side and g.alive() and g.unit == UnitTypes.Unit.MANTLET \
				and absi(g.x - t.x) <= r and absi(g.y - t.y) <= r:
			var percent := BattleConfig.MANTLET_PERCENT
			if general_is(t.side, Generals.Kind.RAM_MASTER):
				@warning_ignore("integer_division")
				percent = percent * Generals.RAM_MANTLET_PERCENT / 100  # Mistrz taranów (#600): Kot osłania lepiej
			@warning_ignore("integer_division")
			return dmg * percent / 100
	return dmg


## Czy strzelec atakującego `t` stoi za Wozem bojowym (#627, ADR 0080): jakiś żywy Wóz bojowy jego strony najdalej
## WAR_WAGON_RADIUS kratek od niego ma go wśród WAR_WAGON_SEATS najbliższych strzelców w tym promieniu (odległość,
## przy remisie niższe id). Bez losowania, więc powtórka liczy to samo.
func war_wagon_covers(t: Fighter) -> bool:
	if t.side != Side.ATTACKER or not t.alive() or UnitTypes.unit_class(t.unit) != RecruitmentConfig.UnitClass.RANGED:
		return false
	var r := BattleConfig.WAR_WAGON_RADIUS * BattleConfig.SUB
	for w in fighters:
		if w.side != t.side or not w.alive() or w.unit != UnitTypes.Unit.WAR_WAGON \
				or absi(w.x - t.x) > r or absi(w.y - t.y) > r:
			continue
		var d := _dist2(w.x, w.y, t.x, t.y)
		var closer := 0
		for g in fighters:
			if g == t or g.side != t.side or not g.alive() or g.aboard != 0 \
					or UnitTypes.unit_class(g.unit) != RecruitmentConfig.UnitClass.RANGED \
					or absi(w.x - g.x) > r or absi(w.y - g.y) > r:
				continue
			var gd := _dist2(w.x, w.y, g.x, g.y)
			if gd < d or (gd == d and g.id < t.id):
				closer += 1
		if closer < BattleConfig.WAR_WAGON_SEATS:
			return true
	return false


# --- Wieża oblężnicza (#105 PR (c), ADR 0046) --------------------------------------------------------

## Wieża oblężnicza atakującego nie walczy: jedzie pod odcinek muru `wall` (wskazany w rozkazie) albo pod najbliższy
## żywy wał, palisadę, Pomost lub bramę, staje przy nim i tam przyjmuje ostrzał. Bez muru stoi. Jedzie drogami Tarana
## (#458, ADR 0049): fosy wodnej nie przejedzie bez mostu Pontoniera (#1090), więc za nią stoi. Piechotę na mur wprowadza manewr Wieża oblężnicza.
func _siege_tower_act(f: Fighter, wall: Structure) -> void:
	f.target = 0
	var w := wall if wall != null and wall.hp > 0 else siege_tower_wall(f)
	if w == null or _touches(f.cell(), w.rect):
		return
	var a := _approach(f, w)
	_walk(f, a, a.x * BattleConfig.SUB + BattleConfig.SUB / 2, a.y * BattleConfig.SUB + BattleConfig.SUB / 2, false,
			_machine_grid(f))


## Najbliższy żywy odcinek muru albo brama (_breach_kind) dla Wieży `f` (przy remisie pierwszy w kolejności budynków).
func siege_tower_wall(f: Fighter) -> Structure:
	var best: Structure = null
	var best_d := 0
	for id: int in structures:
		var s := structures[id]
		if s.hp <= 0 or not _breach_kind(s.kind):
			continue
		var c := _rect_center_sub(s.rect)
		var d := _dist2(f.x, f.y, c.x, c.y)
		if best == null or d < best_d:
			best = s
			best_d = d
	return best


# --- Manewr Wieża oblężnicza (#458, ADR 0049) -------------------------------------------------------

## Wieża oblężnicza (manewr piechoty): oddział idzie przy Wieży z oddziału `escort` jak Osłona (bije wroga w zasięgu
## bez pościgu), a kto stanie przy Wieży, która jeszcze nie dotknęła muru, wsiada, póki są miejsca
## (SIEGE_TOWER_SEATS na Wieżę). Gdy Wieża dotknie muru, piechota z niej wysiada za mur (_unload), a ci, którzy szli
## obok, podchodzą do Wieży i wysiadają po nich, tym samym tempem. Bez żywej Wieży w oddziale `escort` (także od
## startu) i po wyjściu z rozbitej Wieży oddział idzie jak w Szturmie z drabinami; inna jednostka niż piechota (np.
## zmieniony klient) jak w Szturmie frontalnym. Po wejściu na mur walczy jak bez rozkazu.
func _order_siege(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	if not _infantry(f.unit):
		_order_assault(f, o, key)
		return
	if f.climbed:
		_default_act(f)
		return
	var tower := _nearest_tower(f, o.escort)
	if f.bailed or tower == null:
		_order_ladders(f, o, key)
		return
	var tc := tower.cell()
	var fc := f.cell()
	var near := maxi(absi(tc.x - fc.x), absi(tc.y - fc.y)) <= BattleConfig.COVER_FOLLOW
	var wall := tower_wall(tower)
	if near and wall == null and riders(tower) < BattleConfig.SIEGE_TOWER_SEATS:
		f.aboard = tower.id
		f.target = 0
		f.x = tower.x
		f.y = tower.y
		f.path.clear()
		return
	if near and wall != null and riders(tower) == 0 and _unload(f, tower, wall):
		return
	if _hold(f) or near:
		return
	_walk(f, tc, tower.x, tower.y, true)


## Piechur w Wieży oblężniczej: jedzie z nią (stoi na jej miejscu), a przy murze czeka na swoją kolej i wysiada.
## Gdy Wieża padnie, wysiada na jej kratce i dalej idzie jak w Szturmie z drabinami.
func _ride(f: Fighter) -> void:
	f.target = 0
	var tower: Fighter = null
	for g in fighters:
		if g.id == f.aboard:
			tower = g
			break
	if tower == null or not tower.alive():
		f.aboard = 0
		f.bailed = true
		f.path.clear()
		if tower != null:
			f.x = tower.x
			f.y = tower.y
			_near_stale = true
		return
	f.x = tower.x
	f.y = tower.y
	var wall := tower_wall(tower)
	if wall != null:
		_unload(f, tower, wall)


## Wysiadanie z Wieży `tower` przy murze `wall`: pierwszy raz unload_ticks() po dotknięciu muru, potem jeden
## piechur co tyle sekund (kto pierwszy w kolejności jednostek; ci z Wieży przed tymi, którzy szli obok). `f` schodzi
## za mur jak po drabinie (_landing od strony Wieży), a zadanie oddziału jest wykonane. True, gdy wysiadł. Bez wolnej
## kratki za murem nikt nie wysiada.
func _unload(f: Fighter, tower: Fighter, wall: Structure) -> bool:
	var wait := unload_ticks()
	if not _tower_next.has(tower.id):
		_tower_next[tower.id] = tick + wait
	if tick < _tower_next[tower.id]:
		return false
	var land := _landing(tower, wall)
	if land.x < 0:
		return false
	f.aboard = 0
	_put(f, land)
	f.climbed = true
	f.path.clear()
	_sq_done[_squad_key(f.side, f.squad)] = true
	_tower_next[tower.id] = tick + wait
	return true


## Co ile ticków wysiada piechur z Wieży oblężniczej: SIEGE_TOWER_UNLOAD_S, z Musztrą (U9) i Marszałkiem (#117) krócej.
func unload_ticks() -> int:
	var ticks := BattleConfig.SIEGE_TOWER_UNLOAD_S * BattleConfig.TICK_HZ
	@warning_ignore("integer_division")
	return ticks * 100 / _work_percent(Side.ATTACKER)


## Najbliższa `f` żywa Wieża oblężnicza z oddziału atakującego `squad` (przy remisie pierwsza) albo null.
func _nearest_tower(f: Fighter, squad: int) -> Fighter:
	var best: Fighter = null
	var best_d := 0
	for g in fighters:
		if g.side != Side.ATTACKER or g.squad != squad or not g.alive() or not BattleConfig.SIEGE_TOWERS.has(g.unit):
			continue
		var d := _dist2(f.x, f.y, g.x, g.y)
		if best == null or d < best_d:
			best = g
			best_d = d
	return best


## Żywy odcinek muru albo brama (_breach_kind), którego dotyka Wieża `tower` (także po skosie; kratki sąsiednie
## wierszami od góry), albo null.
func tower_wall(tower: Fighter) -> Structure:
	var c := tower.cell()
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var s := _structure_at(c + Vector2i(dx, dy))
			if s != null and _breach_kind(s.kind):
				return s
	return null


## Ilu żywych piechurów jedzie w Wieży `tower`.
func riders(tower: Fighter) -> int:
	var n := 0
	for g in fighters:
		if g.aboard == tower.id and g.alive():
			n += 1
	return n


# --- Artyleria (#105 PR (b), ADR 0046) ---------------------------------------------------------------

## Czy machina sama wybiera cele (Perriera, Mangonela, Trebusz, Kolubryna, Bombarda, Działo 12-funtowe, Haubica,
## Rakiety, Moździerz, Kartauna). Balista, Taraśnica i Artyleria konna strzelają jak zwykły strzelec (BattleConfig.FREE_FIRE_ARTILLERY).
static func _aims(unit: int) -> bool:
	return BattleConfig.ARTILLERY.has(unit) and not BattleConfig.FREE_FIRE_ARTILLERY.has(unit)


## Artyleria atakującego: strzela w budynek ze swojej listy celów w zasięgu (artillery_target), a bez niego
## w wroga w zasięgu (Trebusz nie bije jednostek). Bez celu w zasięgu idzie na `goal` (cel rozkazu) albo na cel
## bitwy i to, co stoi na drodze, bije z zasięgu. Działo 12-funtowe najpierw bije kartaczami wroga tuż przed sobą (#1089).
func _artillery_act(f: Fighter, goal: Structure) -> void:
	if BattleConfig.CANISTER_UNITS.has(f.unit):
		var near := _enemy_for(f)
		if near != null and _with_canister(f, near):
			f.target = near.id
			_strike_unit(f, near)
			return
	var s := artillery_target(f)
	if s != null:
		f.target = 0
		_strike_structure(f, s)
		return
	if BattleConfig.ANY_TARGET_ARTILLERY.has(f.unit):
		# Kolubryna (#626, ADR 0078) i Działo 12-funtowe: bez budynku w zasięgu bije wroga w zasięgu
		var enemy := _enemy_for(f)
		if enemy != null and _in_range(f, enemy.x, enemy.y, range_of(f)):
			f.target = enemy.id
			_strike_unit(f, enemy)
			return
	if _hold(f):
		return
	if goal != null:
		_walk_to(f, goal, true)
	else:
		_advance(f)


## Budynek, w który machina `f` strzela najpierw: najbliższy żywy w pierścieniu zasięgu (#751) z jej listy (przy remisie pierwszy
## w kolejności budynków). Perriera: palisady i drewno; Mangonela: budynki wewnątrz murów, Haubica, Rakiety i Moździerz też,
## ale bez donżonu (#1089, #1260); Trebusz i Bombarda: mury, palisady i bramy, Kartauna też baszty i dzieła zewnętrzne; Kolubryna i Działo 12-funtowe: każdy budynek. Null, gdy żadnego nie ma w zasięgu.
func artillery_target(f: Fighter) -> Structure:
	var reach := maxi(1, range_of(f)) * BattleConfig.SUB
	if f.aim_x == f.x and f.aim_y == f.y and f.aim_range == reach and (f.aim == null or f.aim.hp > 0):
		return f.aim
	if not _aim_lists.has(f.unit):
		if BattleConfig.INSIDE_ARTILLERY.has(f.unit):
			_ensure_inside()
		var list := TargetList.new()
		for id: int in structures:
			if _artillery_wants(f.unit, structures[id]):
				list.add(structures[id])
		_aim_lists[f.unit] = list
	f.aim = _aim_lists[f.unit].nearest(f.x, f.y, min_range_of(f) * BattleConfig.SUB, reach)
	f.aim_x = f.x
	f.aim_y = f.y
	f.aim_range = reach
	return f.aim


func _artillery_wants(unit: int, s: Structure) -> bool:
	match unit:
		UnitTypes.Unit.PERRIER:
			return s.kind == BuildingTypes.Kind.PALISADE or BuildingTypes.is_wooden_at(s.kind, s.level)
		UnitTypes.Unit.MANGONEL:
			return _inside_structure(s)
		UnitTypes.Unit.HOWITZER, UnitTypes.Unit.ROCKETS, UnitTypes.Unit.MORTAR:
			return _bombardable(s)
		UnitTypes.Unit.TREBUCHET, UnitTypes.Unit.BOMBARD, UnitTypes.Unit.CANNON_ROYAL:
			return _siege_kind(unit, s.kind)
		UnitTypes.Unit.CULVERIN, UnitTypes.Unit.TWELVE_POUNDER:
			return true
	return false


## Czy jednostka `unit` nigdy nie strzela w budynek `s` (#1089, ADR 0184): Haubica, Rakiety i Moździerz (#1260) w donżon.
static func _spares(unit: int, s: Structure) -> bool:
	return s.kind == BuildingTypes.Kind.KEEP and BattleConfig.KEEP_SPARING.has(unit)


## Czy budynek stoi wewnątrz murów (któraś jego kratka w _inside).
func _inside_structure(s: Structure) -> bool:
	if _inside.is_empty():
		return false
	for y in range(s.rect.position.y, s.rect.end.y):
		for x in range(s.rect.position.x, s.rect.end.x):
			if _terrain.in_bounds(Vector2i(x, y)) and _inside[y * _terrain.size + x] == 1:
				return true
	return false


## Kratka trafienia w budynek `r`: kratka budynku najbliżej strzelca.
func impact_cell(f: Fighter, r: Rect2i) -> Vector2i:
	var c := f.cell()
	return Vector2i(clampi(c.x, r.position.x, r.end.x - 1), clampi(c.y, r.position.y, r.end.y - 1))


## Pocisk z obszarem (Perriera, Mangonela, garnek Ogniomistrza, granat): budynki, które zachodzą na kwadrat 3×3 wokół kratki
## `c`, dostają pełne obrażenia, a wrogie jednostki na nim AREA_UNIT_PERCENT%. Garnek Ogniomistrza (#625, ADR 0077)
## podpala żywe drewniane budynki w obszarze, które jeszcze nie płoną. Kolejność budynków i jednostek jest stała.
## Granat (GRENADE_UNITS, #1087) rzucony w jednostkę `target` zadaje jej całe obrażenia, a osłony murów i tarcz działają
## na niego jak na strzał (unit_damage). Kartacze (CANISTER_UNITS, #1089) biją jednostki tak samo, a budynków nie. Rakieta
## (SCATTER_UNITS) spada obok `c` (_scattered), a drewno w obszarze podpala jak garnek (IGNITING_UNITS). Obrońca bije obszarem
## tylko jednostki, nie własne budynki.
func _area_hit(f: Fighter, c: Vector2i, target: Fighter = null) -> void:
	if BattleConfig.SCATTER_UNITS.has(f.unit):
		c = _scattered(c)
	var canister := BattleConfig.CANISTER_UNITS.has(f.unit)
	var r := BattleConfig.AREA_RADIUS
	var area := Rect2i(c - Vector2i(r, r), Vector2i(2 * r + 1, 2 * r + 1))
	for id: int in structures.keys():
		var s := structures[id]
		if f.side == Side.DEFENDER or canister or s.hp <= 0 or not s.rect.intersects(area):
			continue  # budynki są obrońcy, więc jego Grenadier ich nie bije (#1087)
		s.hp -= _strike(f, area_structure_hit(f, s), perk_structure_percent(f, s))
		if s.hp <= 0:
			_destroy(s)
		elif BattleConfig.IGNITING_UNITS.has(f.unit):
			_set_alight(s)
	for o in fighters:
		if o.side == f.side or not o.alive() or o.aboard != 0 or not area.has_point(o.cell()):
			continue
		if canister or BattleConfig.GRENADE_UNITS.has(f.unit):
			var hit := unit_damage(f, o)  # osłony murów i tarcz jak przy strzale
			@warning_ignore("integer_division")
			_hurt(o, _sharpened(f, _strike(f, hit if o == target else hit * BattleConfig.AREA_UNIT_PERCENT / 100,
					perk_unit_percent(f, o))))
			continue
		@warning_ignore("integer_division")
		var dmg := UnitTypes.damage(f.unit, o.unit) * BattleConfig.AREA_UNIT_PERCENT / 100
		if BattleConfig.ARTILLERY.has(f.unit):
			dmg = artillery_damage(o, dmg)
		_hurt(o, _sharpened(f, _strike(f, morale_damage(f, _conqueror(f, _age_six_general(f, dmg))), perk_unit_percent(f, o))))
	f.charged = true
	_record(Fx.SHOT, f.unit, f.x, f.y, c.x * BattleConfig.SUB + BattleConfig.SUB / 2, c.y * BattleConfig.SUB + BattleConfig.SUB / 2)


## Kratka, w którą spada rakieta wycelowana w `c` (#1089): najwyżej SCATTER_CELLS dalej w każdej osi, z RNG bitwy, na mapie.
func _scattered(c: Vector2i) -> Vector2i:
	var r := BattleConfig.SCATTER_CELLS
	var dx := _rng.range_int(-r, r)
	var dy := _rng.range_int(-r, r)
	var last := _terrain.size - 1
	return Vector2i(clampi(c.x + dx, 0, last), clampi(c.y + dy, 0, last))


## Obrażenia pocisku z obszarem `f` w budynek `s` przed rozrzutem: tabela kul, Mistrz oblężniczy (#789), morale,
## Zdobywca i Pogromca murów (#644).
func area_structure_hit(f: Fighter, s: Structure) -> int:
	return morale_damage(f, _breaker(f, _conqueror(f, _siege_master(f, s, ball_damage(f, s, structure_damage(f.unit, s.kind, s.level))))))


# --- Zadania obrony (#20) ----------------------------------------------------------------------------

func _defend(f: Fighter, o: DefensePlan.Order) -> void:
	if o.task == DefensePlan.Task.RESERVE:
		_reserve_act(f)
		return
	if o.task == DefensePlan.Task.RETREAT and _withdrawn.get(f.squad, false):
		if not _withdraw_act(f):
			_fall_back_act(f)
		return
	if o.task == DefensePlan.Task.RETREAT and _walls_fallen:
		_fall_back_act(f)
		return
	if f.wall != 0:
		_wall_act(f)
	elif o.task == DefensePlan.Task.PATROL:
		_patrol_act(f)
	elif o.task == DefensePlan.Task.SORTIE:
		_sortie_act(f)
	elif o.task == DefensePlan.Task.FIELD:
		_field_act(f)
	elif o.task == DefensePlan.Task.HUNT:
		_hunt_act(f)
	elif o.task == DefensePlan.Task.FIREFIGHT:
		_firefight_act(f)
	elif o.task == DefensePlan.Task.COUNTERMINE:
		_countermine_act(f)
	else:
		_hold_section(f)


## Stanowisko na murze: strzela do wroga w zasięgu (+WALL_RANGE_BONUS, z wieży i donżonu
## +TOWER_STATION_RANGE_BONUS, #232) i nie schodzi. Piechota na murze (Obrona murów, #399) nie ma
## premii zasięgu i bije wręcz tylko wroga, który wszedł po drabinie (_climber_for). Gdy odcinek
## padnie, jednostka zostaje na gruzie i broni się dalej jak Obrona odcinka z tego miejsca.
func _wall_act(f: Fighter) -> void:
	var s: Structure = structures.get(f.wall, null)
	if s == null or s.hp <= 0:
		f.wall = 0
		f.post = f.cell()
		f.path.clear()
		_hold_section(f)
		return
	if f.cooldown > 0 and not BattleConfig.SQUAD_VOLLEY_UNITS.has(f.unit):
		return  # przeładowuje i stoi, więc cel wybierze dopiero nabity (SQUAD_VOLLEY_UNITS celują też nienabici)
	var ranged := range_of(f) >= BattleConfig.RANGED_MIN_RANGE
	var reach := range_of(f) + (station_range_bonus(s.kind) if ranged else 0)
	var enemy := _enemy_for(f, true, reach) if ranged else _climber_for(f)
	if enemy != null and _in_range(f, enemy.x, enemy.y, reach):
		f.target = enemy.id
		_strike_unit(f, enemy)
		return
	f.target = 0
	if enemy == null:
		_rest(f, maxi(reach, range_of(f) + BattleConfig.DEFENDER_AGGRO_EXTRA))


## Najbliższy żywy wróg, który wszedł po drabinie (Fighter.climbed), w zasięgu wręcz `f`; przy remisie
## niższe id. Cel piechoty na murze (#399): wroga spod muru nie dosięga, tak jak on jej.
func _climber_for(f: Fighter) -> Fighter:
	if UnitTypes.attack(f.unit) <= 0:
		return null
	var best: Fighter = null
	var best_d := 0
	for o: Fighter in _foes(f.side):
		if not o.alive() or not o.climbed or not _in_range(f, o.x, o.y, range_of(f)):
			continue
		var d := _dist2(f.x, f.y, o.x, o.y)
		if best == null or d < best_d:
			best = o
			best_d = d
	return best


## Czy `f` stoi na donżonie jako jego załoga (#232).
func _on_keep(f: Fighter) -> bool:
	var s: Structure = structures.get(f.wall, null)
	return s != null and s.kind == BuildingTypes.Kind.KEEP


## Dodatkowy zasięg strzelca na stanowisku z budynku `kind`: z wieży i donżonu dalej niż z muru (#232).
## Kopiec (#35, decyzja właścicielki) daje tyle co mur: +1.
static func station_range_bonus(kind: int) -> int:
	if BuildingTypes.is_tower(kind) or kind == BuildingTypes.Kind.KEEP:
		return BattleConfig.TOWER_STATION_RANGE_BONUS
	return BattleConfig.WALL_RANGE_BONUS


## Zejście z muru (np. przy wycofaniu): na wolną kratkę przy murze najbliżej kratki wycofania.
func _step_down(f: Fighter) -> void:
	var s: Structure = structures.get(f.wall, null)
	f.wall = 0
	if s == null or s.hp <= 0:
		return
	var best := Vector2i(-1, -1)
	var best_d := -1
	for c in _ring(s.rect):
		if not _free_ground(c):
			continue
		var d := (c - f.rally).length_squared()
		if best_d < 0 or d < best_d:
			best = c
			best_d = d
	if best.x >= 0:
		_put(f, best)
	f.path.clear()


## Żywy budynek rodzaju `kind`, z którym kratka `c` styka się bokiem (przy kilku najniższe id), albo 0:
## brama Wypadu i Studnia Gaszenia (#379). Plan obrony dopuszcza tylko takie miejsca (DefensePlan.beside_id).
func _beside(c: Vector2i, kind: int) -> int:
	var best := 0
	for id: int in structures:
		var s := structures[id]
		if s.kind == kind and s.hp > 0 and DefensePlan.touches_side(s.rect, c) and (best == 0 or id < best):
			best = id
	return best


## Wypad konnicy: czeka za bramą (bije tylko w zasięgu). Gdy atakujący podejdzie pod bramę albo brama
## padnie, oddział wychodzi przez nią (własna brama jest dla niego przejściem), bije wrogów najwyżej
## SORTIE_REACH kratek od bramy, a bez nich wraca na swoje miejsce.
func _sortie_act(f: Fighter) -> void:
	var key := _squad_key(f.side, f.squad)
	var gate: Structure = structures.get(int(_sortie_gate.get(f.squad, 0)), null)
	if not _sortie_out.has(key) and _sortie_triggered(gate):
		_sortie_out[key] = true
	if not _sortie_out.has(key):
		_hold(f)
		return
	var base := gate.rect if gate != null else Rect2i(f.post, Vector2i.ONE)
	var area := base.grow(BattleConfig.SORTIE_REACH)
	var enemy: Fighter = null
	var best_d := 0
	for o: Fighter in _foes(f.side):
		if not o.alive() or o.aboard != 0 or not area.has_point(o.cell()):
			continue
		var d := _dist2(f.x, f.y, o.x, o.y)
		if enemy == null or d < best_d:
			enemy = o
			best_d = d
	if enemy != null:
		f.target = enemy.id
		if _in_range(f, enemy.x, enemy.y, range_of(f)):
			_strike_unit(f, enemy)
		else:
			_walk(f, enemy.cell(), enemy.x, enemy.y, false, _rider_astar)
		return
	f.target = 0
	_walk(f, f.post, f.post.x * BattleConfig.SUB + BattleConfig.SUB / 2, f.post.y * BattleConfig.SUB + BattleConfig.SUB / 2,
			false, _rider_astar)


## Konnica przed murami: stoi na swoim miejscu (także poza murami), bije wrogów najwyżej FIELD_RADIUS
## kratek od niego, a bez nich wraca. Jeździ drogami konnicy obrońcy (jak taranu, ale przez własną Fosę wodną),
## więc własne bramy są dla niej przejściem, a mury nie.
func _field_act(f: Fighter) -> void:
	var enemy := _field_enemy(f)
	if enemy != null:
		f.target = enemy.id
		if _in_range(f, enemy.x, enemy.y, range_of(f)):
			_strike_unit(f, enemy)
		else:
			_walk(f, enemy.cell(), enemy.x, enemy.y, false, _rider_astar)
		return
	f.target = 0
	_walk(f, f.post, f.post.x * BattleConfig.SUB + BattleConfig.SUB / 2, f.post.y * BattleConfig.SUB + BattleConfig.SUB / 2,
			false, _rider_astar)
	if _at_post(f):
		# do posterunku liczą się kratki, a pas wokół niego to kwadrat; zasięg broni doliczony dla strzału w ruchu
		_rest(f, maxi(BattleConfig.FIELD_RADIUS + 1, range_of(f) + BattleConfig.DEFENDER_AGGRO_EXTRA))


## Najbliższy żywy wróg najwyżej FIELD_RADIUS kratek od posterunku `f` (_field_act); przy remisie niższe id.
func _field_enemy(f: Fighter) -> Fighter:
	if _none_near(1 - f.side, f.post, BattleConfig.FIELD_RADIUS):
		return null
	var x0 := (f.post.x - BattleConfig.FIELD_RADIUS) * BattleConfig.SUB
	var y0 := (f.post.y - BattleConfig.FIELD_RADIUS) * BattleConfig.SUB
	var side := (2 * BattleConfig.FIELD_RADIUS + 1) * BattleConfig.SUB
	var enemy: Fighter = null
	var best_d := 0
	for o: Fighter in _foes(f.side):
		if o.x < x0 or o.y < y0 or o.x >= x0 + side or o.y >= y0 + side or o.hp <= 0 or o.aboard != 0:
			continue
		var d := _dist2(f.x, f.y, o.x, o.y)
		if enemy == null or d < best_d:
			enemy = o
			best_d = d
	return enemy


## Na machiny w obronie (#692, ADR 0087): konnica obrońcy poluje (_hunt) drogami konnicy, czyli przez własne bramy,
## a bez celu wraca na swoją kratkę.
func _hunt_act(f: Fighter) -> void:
	if _hunt(f, _rider_astar):
		return
	f.target = 0
	_walk(f, f.post, f.post.x * BattleConfig.SUB + BattleConfig.SUB / 2, f.post.y * BattleConfig.SUB + BattleConfig.SUB / 2,
			false, _rider_astar)


## Na machiny w ataku (#692, ADR 0087): konnica poluje (_hunt) drogą, która omija żywe budynki, więc niczego nie
## burzy. Gdy nie ma do kogo dojechać (ani machin, ani obrońców poza murami), walczy jak Szturm frontalny.
func _order_hunt(f: Fighter, o: AttackPlan.Order, key: int) -> void:
	if _hunt(f, _retreat_astar):
		return
	_order_assault(f, o, key)


## Polowanie oddziału `f` (#692): ścigany wróg z _hunt_target; w zasięgu bije, inaczej jedzie do niego siatką `grid`,
## nie zatrzymując się na innych wrogach. False, gdy nie ma do kogo dojechać.
func _hunt(f: Fighter, grid: AStarGrid2D) -> bool:
	var prey := _hunt_target(f, grid)
	if prey == null:
		return false
	f.target = prey.id
	if _in_range(f, prey.x, prey.y, range_of(f)):
		_strike_unit(f, prey)
	else:
		_walk(f, prey.cell(), prey.x, prey.y, false, grid)
	return true


## Cel polowania oddziału `f`, wspólny dla oddziału i wybierany od nowa co REPATH_TICKS albo po upadku celu: najbliższa
## (od `f`) żywa, niewycofana machina wroga (BattleConfig.HUNT_TARGETS), do której jest droga po `grid`, a bez takiej
## najbliższy taki wróg. Pomija jadących w Wieży oblężniczej i obrońców na murze (konnica ich nie dosięgnie, poza
## załogą donżonu), a drogę sprawdza do HUNT_PATH_CHECKS najbliższych z grupy. Przy remisie odległości niższe id.
func _hunt_target(f: Fighter, grid: AStarGrid2D) -> Fighter:
	var key := _squad_key(f.side, f.squad)
	var cached: Fighter = _fighter_by_id(int(_hunt_prey.get(key, 0)))
	if cached != null and _huntable(f, cached) and tick < int(_hunt_pick_at.get(key, 0)):
		return cached
	_hunt_pick_at[key] = tick + BattleConfig.REPATH_TICKS
	# klucz: kwadrat odległości, a przy remisie id
	var machines := PackedInt64Array()
	var others := PackedInt64Array()
	var areas := _areas_of(grid)
	var here := f.cell()
	var reachable := false
	for o: Fighter in _foes(f.side):
		reachable = reachable or o.cell() == here or areas.connected(here, o.cell())
	if reachable:
		for o: Fighter in _foes(f.side):
			if _huntable(f, o):
				(machines if BattleConfig.HUNT_TARGETS.has(o.unit) else others).append(_dist2(f.x, f.y, o.x, o.y) << 24 | o.id)
	for group: PackedInt64Array in [machines, others]:
		group.sort()
		for i in mini(group.size(), BattleConfig.HUNT_PATH_CHECKS):
			var t := _by_id[group[i] & 0xffffff]
			if t.cell() == here or areas.connected(here, t.cell()):
				_hunt_prey[key] = t.id
				return t
	_hunt_prey[key] = 0
	return null


## Czy `o` może być celem polowania oddziału `f` (#692): żywy, niewycofany wróg poza Wieżą oblężniczą, nie na murze
## (poza załogą donżonu).
func _huntable(f: Fighter, o: Fighter) -> bool:
	return o.side != f.side and o.alive() and not routed(o) and o.aboard == 0 \
			and not BattleConfig.SIEGE_TOWERS.has(o.unit) and (o.wall == 0 or _on_keep(o))


func _fighter_by_id(id: int) -> Fighter:
	return _by_id.get(id, null)


## Czy wypad ma ruszyć: brama padła albo żywy, niewycofany atakujący jest SORTIE_TRIGGER kratek od niej.
func _sortie_triggered(gate: Structure) -> bool:
	if gate == null or gate.hp <= 0:
		return true
	var near := gate.rect.grow(BattleConfig.SORTIE_TRIGGER)
	for o in fighters:
		if o.side == Side.ATTACKER and o.alive() and not routed(o) and near.has_point(o.cell()):
			return true
	return false


## Obrona odcinka: bije wroga w zasięgu, ściga tylko tych, którzy podeszli na HOLD_RADIUS kratek
## do jej miejsca, a potem wraca na miejsce.
func _hold_section(f: Fighter) -> void:
	if _engaged(f):
		return
	var enemy := _enemy_for(f)
	if enemy != null:
		var near := absi(enemy.cell().x - f.post.x) <= BattleConfig.HOLD_RADIUS \
				and absi(enemy.cell().y - f.post.y) <= BattleConfig.HOLD_RADIUS
		if _in_range(f, enemy.x, enemy.y, range_of(f)):
			f.target = enemy.id
			_strike_unit(f, enemy)
			return
		if near and not _on_covered_way(f):  # z Drogi krytej (#1257) strzelcy nie wychodzą
			f.target = enemy.id
			_walk(f, enemy.cell(), enemy.x, enemy.y, false)
			return
	f.target = 0
	_walk(f, f.post, f.post.x * BattleConfig.SUB + BattleConfig.SUB / 2, f.post.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)
	if enemy == null and _at_post(f):
		_rest(f, range_of(f) + BattleConfig.DEFENDER_AGGRO_EXTRA)


## Czy `f` stoi dokładnie na środku swojej kratki i nigdzie nie idzie.
func _at_post(f: Fighter) -> bool:
	return f.path.is_empty() and f.x == f.post.x * BattleConfig.SUB + BattleConfig.SUB / 2 \
			and f.y == f.post.y * BattleConfig.SUB + BattleConfig.SUB / 2


## Patrol: krąży po punktach trasy oddziału (od miejsca startu), a wroga w zasięgu wzroku bije
## i ściga jak bez zadania; potem wraca do punktu, do którego szedł. `wp` to numer tego punktu.
func _patrol_act(f: Fighter) -> void:
	var enemy := _enemy_for(f)
	if enemy != null:
		f.target = enemy.id
		if _in_range(f, enemy.x, enemy.y, range_of(f)):
			_strike_unit(f, enemy)
		else:
			_walk(f, enemy.cell(), enemy.x, enemy.y, false)
		return
	f.target = 0
	var points: Array = _patrol[f.squad]
	var p: Vector2i = points[f.wp % points.size()]
	if absi(f.cell().x - p.x) <= 1 and absi(f.cell().y - p.y) <= 1:
		f.wp = (f.wp + 1) % points.size()
		p = points[f.wp]
	_walk(f, p, p.x * BattleConfig.SUB + BattleConfig.SUB / 2, p.y * BattleConfig.SUB + BattleConfig.SUB / 2, false)


## Czy wieża woli tego atakującego według priorytetu celów (#20).
func _tower_prefers(f: Fighter) -> bool:
	match tower_priority:
		DefensePlan.TowerPriority.RAM:
			return f.unit == UnitTypes.Unit.RAM
		DefensePlan.TowerPriority.RANGED:
			return UnitTypes.unit_class(f.unit) == RecruitmentConfig.UnitClass.RANGED
		DefensePlan.TowerPriority.CAVALRY:
			return _mounted(f)  # pieszy Dragon (#1255) to dla wieży piechota
	return false


# --- Pułapki (#100) -----------------------------------------------------------------------------------

## Uzbraja pułapki z ustawień obrony przed bitwą (kopie: bitwa nie zmienia układu). Zrzucane kłody
## działają na 3 kratkach wzdłuż muru, przy którym stoją, a Wrząca smoła na kratkach wokół siebie.
func arm_traps(list: Array[DefensePlan.Trap]) -> void:
	traps.clear()
	for t in list:
		if not _terrain.in_bounds(t.cell):
			continue
		var st := TrapState.new()
		st.kind = t.kind
		st.cell = t.cell
		match t.kind:
			TrapConfig.Kind.LOGS:
				var along := Vector2i.RIGHT
				for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
					var s := _structure_at(t.cell + d)
					if s != null and BuildingTypes.is_wall(s.kind):
						along = Vector2i(absi(d.y), absi(d.x))
						break
				for k in range(-1, 2):
					st.area.append(t.cell + along * k)
			TrapConfig.Kind.PITCH:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						st.area.append(t.cell + Vector2i(dx, dy))
		traps.append(st)


## Pułapki w jednym kroku: wyzwalanie (atakujący na kratce albo w pobliżu) i działanie w czasie,
## a do tego płonące jednostki.
func _traps_act() -> void:
	_disarm_traps()
	# kratki pod atakującymi: pułapki, przy której nikt nie stoi, nic w tym kroku nie wyzwoli
	var trodden: Dictionary[Vector2i, bool] = {}
	for f in fighters:
		if f.side == Side.ATTACKER and f.hp > 0 and f.aboard == 0:
			trodden[f.cell()] = true
	for t in traps:
		if not t.fired and not _trodden_near(t, trodden):
			continue
		match t.kind:
			TrapConfig.Kind.PIT:
				if not t.fired:
					var v := _attacker_on([t.cell])
					if v != null:
						t.fired = true
						var ram := v.unit == UnitTypes.Unit.RAM
						v.stun = (TrapConfig.PIT_RAM_STUN_S if ram else TrapConfig.PIT_STUN_S) * BattleConfig.TICK_HZ
						if not ram:
							_hurt(v, trap_damage(TrapConfig.PIT_DAMAGE))
						_trap_fx(t.cell)
			TrapConfig.Kind.CALTROPS:
				if not t.fired and _attacker_on([t.cell]) != null:
					t.fired = true
					t.until = tick + TrapConfig.CALTROPS_S * BattleConfig.TICK_HZ
					_trap_fx(t.cell)
				if t.fired and tick <= t.until and tick % BattleConfig.TICK_HZ == 0:
					var r := Rect2i(t.cell, Vector2i.ONE).grow(1)
					for f in fighters:
						if f.side == Side.ATTACKER and f.alive() and f.aboard == 0 and r.has_point(f.cell()):
							_hurt(f, trap_damage(TrapConfig.CALTROPS_DAMAGE_PER_S))
			TrapConfig.Kind.LOGS:
				if not t.fired and _attacker_on(t.area) != null:
					t.fired = true
					for f in fighters:
						if f.side == Side.ATTACKER and f.alive() and f.aboard == 0 and t.area.has(f.cell()):
							_hurt(f, trap_damage(TrapConfig.LOGS_DAMAGE))
					_trap_fx(t.cell)
			TrapConfig.Kind.FIRE_ARROWS:
				if not t.fired:
					var near := Rect2i(t.cell, Vector2i.ONE).grow(TrapConfig.FIRE_ARROWS_TRIGGER)
					for f in fighters:
						if f.side == Side.ATTACKER and f.alive() and f.aboard == 0 and near.has_point(f.cell()):
							t.fired = true
							t.until = tick + TrapConfig.FIRE_ARROWS_S * BattleConfig.TICK_HZ
							_trap_fx(t.cell)  # rozpalony kosz (review #186)
							break
			TrapConfig.Kind.PITCH:
				if not t.fired and _attacker_on(t.area) != null:
					t.fired = true
					for f in fighters:
						if f.side == Side.ATTACKER and f.alive() and f.aboard == 0 and t.area.has(f.cell()):
							_hurt(f, trap_damage(mantlet_damage(f, TrapConfig.PITCH_DAMAGE)))
							_ignite(f)
							f.pitch_fire = true
					_trap_fx(t.cell)
	_burn_units()


## Czy na którejś kratce wyzwalającej pułapkę `t` stoi atakujący; `trodden` to kratki zajęte przez atakujących.
func _trodden_near(t: TrapState, trodden: Dictionary[Vector2i, bool]) -> bool:
	if not t.area.is_empty():
		for c in t.area:
			if trodden.has(c):
				return true
		return false
	if t.kind != TrapConfig.Kind.FIRE_ARROWS:
		return trodden.has(t.cell)
	var r := TrapConfig.FIRE_ARROWS_TRIGGER
	for y in range(t.cell.y - r, t.cell.y + r + 1):
		for x in range(t.cell.x - r, t.cell.x + r + 1):
			if trodden.has(Vector2i(x, y)):
				return true
	return false


## Płonące jednostki tracą HP co sekundę (pułapki i strzały zapalające O34).
func _burn_units() -> void:
	for f in fighters:
		if f.fire > 0 and f.alive():
			f.fire -= 1
			if f.fire % BattleConfig.TICK_HZ == 0:
				_hurt(f, trap_damage(TrapConfig.UNIT_FIRE_DAMAGE_PER_S) if f.pitch_fire else TrapConfig.UNIT_FIRE_DAMAGE_PER_S)
			if f.fire == 0:
				f.pitch_fire = false


## Rozbrajanie pułapek (#1261, ADR 0214): każdy żywy Saper atakującego (poza jadącym w Wieży oblężniczej) rozbraja pułapki
## do TRAP_DISARM_RADIUS kratek od siebie, zanim w tym kroku cokolwiek je wyzwoli. Rozbrojona liczy się jak zużyta,
## a działająca (Kolczatka, kosz Płonących strzał) przestaje działać.
func _disarm_traps() -> void:
	for f in fighters:
		if f.side != Side.ATTACKER or not BattleConfig.SAPPERS.has(f.unit) or not f.alive() or f.aboard != 0:
			continue
		var near := Rect2i(f.cell(), Vector2i.ONE).grow(BattleConfig.TRAP_DISARM_RADIUS)
		for t in traps:
			if near.has_point(t.cell):
				t.fired = true
				t.until = mini(t.until, tick - 1)


## Obrażenia pułapki obrońcy `dmg`: z komendantem obrony z perkiem Mistrz pułapek (#790) TRAP_MASTER_PERCENT%, a z władcą
## Komesem (#872) jeszcze razy Rulers.KOMES_TRAP_PERCENT%.
func trap_damage(dmg: int) -> int:
	var out := dmg
	if general_perk(Side.DEFENDER, Generals.Perk.TRAP_MASTER):
		@warning_ignore("integer_division")
		out = out * Generals.TRAP_MASTER_PERCENT / 100
	return Rulers.trap_damage(out, ruler_of(Side.DEFENDER))


## Pierwszy żywy atakujący (w kolejności jednostek, bez jadących w Wieży oblężniczej) na którejś z kratek `cells`
## albo null.
func _attacker_on(cells: Array[Vector2i]) -> Fighter:
	for f in fighters:
		if f.side == Side.ATTACKER and f.alive() and f.aboard == 0 and cells.has(f.cell()):
			return f
	return null


## Czy działająca Kolczatka obejmuje kratkę `c` (kratka pułapki i sąsiednie).
func _in_caltrops(c: Vector2i) -> bool:
	for t in traps:
		if t.kind == TrapConfig.Kind.CALTROPS and t.fired and tick <= t.until \
				and absi(c.x - t.cell.x) <= 1 and absi(c.y - t.cell.y) <= 1:
			return true
	return false


## Czy strzelec na kratce `c` jest w zasięgu działającego kosza Płonących strzał.
func _fire_arrows_near(c: Vector2i) -> bool:
	for t in traps:
		if t.kind == TrapConfig.Kind.FIRE_ARROWS and t.fired and tick <= t.until \
				and absi(c.x - t.cell.x) <= TrapConfig.FIRE_ARROWS_RADIUS \
				and absi(c.y - t.cell.y) <= TrapConfig.FIRE_ARROWS_RADIUS:
			return true
	return false


## O34 Strzały zapalające (ADR 0246): łucznik obrońcy na murze (także na Pomoście strzeleckim), wieży albo donżonie strzela
## ogniem. Kopiec i Droga kryta tego nie dają.
func shoots_fire_arrows(f: Fighter) -> bool:
	if f.side != Side.DEFENDER or not BattleConfig.BOW_UNITS.has(f.unit) or not has_tech(Side.DEFENDER, BattleConfig.FIRE_ARROW_TECH):
		return false
	var s: Structure = structures.get(f.wall, null)
	return s != null and (BuildingTypes.is_wall_line(s.kind) or BuildingTypes.is_tower(s.kind) or s.kind == BuildingTypes.Kind.KEEP)


## Podpala Taran albo Podpalacza (Płonące strzały), cel strzały zapalającej (O34) i każdego w Wrzącej smole: traci HP co sekundę.
## Kolejne trafienie odnawia ogień, ale zostawia rytm sekundy (LEKCJE, L33): inaczej strzały częstsze niż co sekundę
## odsuwałyby obrażenia bez końca.
func _ignite(f: Fighter) -> void:
	var phase := f.fire % BattleConfig.TICK_HZ
	f.fire = TrapConfig.UNIT_FIRE_S * BattleConfig.TICK_HZ - (BattleConfig.TICK_HZ - phase if phase > 0 else 0)


## Płonąca strzała podpala tylko Taran (drewno) i Podpalacza (smoła, którą niesie).
func _ignite_arrow_target(f: Fighter) -> void:
	if f.unit == UnitTypes.Unit.RAM or f.unit == UnitTypes.Unit.FIRE_RAISER:
		_ignite(f)


func _trap_fx(c: Vector2i) -> void:
	var x := c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	var y := c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	_record(Fx.HIT, FX_TOWER, x, y, x, y)


# --- Wieże i koniec ----------------------------------------------------------------------------------

## Czy donżon `s` ma załogę strzelców (#232, decyzja właścicielki): wtedy strzela jak wieża drewniana
## (ten sam zasięg, obrażenia, priorytet celów i tempo ze strzał zbrojowni). Załoga to żywi, niewycofani
## strzelcy obrońcy (klasa RANGED) na stanowisku na donżonie (`Fighter.wall`), jak strzelcy na murze.
func keep_manned(s: Structure) -> bool:
	for f in fighters:
		if f.wall == s.id and f.alive() and not f.retreating:
			return true
	return false


## Procent obrażeń strzał i kul z budynku `s` z perkiem Czujne wieże komendanta (#1184), a z COMMANDANT_KINDS także
## z Komendantem twierdzy (#117); liczy go _roll.
func _tower_percent(s: Structure) -> int:
	var percent := Generals.WATCHFUL_TOWERS_PERCENT if general_perk(Side.DEFENDER, Generals.Perk.WATCHFUL_TOWERS) else 100
	if Generals.COMMANDANT_KINDS.has(s.kind) and general_is(Side.DEFENDER, Generals.Kind.FORTRESS_COMMANDANT):
		@warning_ignore("integer_division")
		percent = percent * Generals.COMMANDANT_PERCENT / 100
	return percent


func _tower_act(s: Structure) -> void:
	if s.cooldown > 0:
		s.cooldown -= 1
		return
	var origin := structure_origin(s.rect)
	var cx := origin.x
	var cy := origin.y
	var cells := tower_range(s)
	@warning_ignore("integer_division")
	if _none_near(Side.ATTACKER, Vector2i(cx / BattleConfig.SUB, cy / BattleConfig.SUB), cells + 1):
		return
	var r := cells * BattleConfig.SUB
	# najbliższy w zasięgu, a z priorytetem (#20) najbliższy z wybranej grupy, jeśli jest; Baszta okrągła (#444)
	# i Bastion z O17 (#959) bez celu z priorytetu biorą najbliższego wroga pod murem (brak martwego pola)
	var flank := s.kind == BuildingTypes.Kind.ROUND_TOWER or crossfire(s)
	var best: Fighter = null
	var best_d := 0
	var pref: Fighter = null
	var pref_d := 0
	var foot: Fighter = null
	var foot_d := 0
	for f: Fighter in _foes(Side.DEFENDER):
		if not f.alive() or f.aboard != 0:
			continue
		var d := _dist2(cx, cy, f.x, f.y)
		if d > r * r:
			continue
		if best == null or d < best_d:
			best = f
			best_d = d
		if _tower_prefers(f) and (pref == null or d < pref_d):
			pref = f
			pref_d = d
		if flank and (foot == null or d < foot_d) and under_wall(f):
			foot = f
			foot_d = d
	if pref != null:
		best = pref
	elif foot != null:
		best = foot
	if best == null:
		return
	if _shields_up():
		var shield := _shield_for(best)  # Osłona (#106): wieża bije osłonę stojącą przy celu
		if _dist2(cx, cy, shield.x, shield.y) <= r * r:
			best = shield
	@warning_ignore("integer_division")
	s.cooldown = BattleConfig.ATTACK_COOLDOWN_TICKS * 100 / maxi(1, arrow_fire_percent)
	var dmg := BattleConfig.TOWER_ATTACK
	if _fire_arrows_near(s.rect.get_center()):
		@warning_ignore("integer_division")
		dmg = dmg * TrapConfig.FIRE_ARROWS_PERCENT / 100
		_ignite_arrow_target(best)
	if general_perk(best.side, Generals.Perk.CAREFUL):
		@warning_ignore("integer_division")
		dmg = dmg * Generals.CAREFUL_ARROW_PERCENT / 100  # Ostrożny (#31): wieże też strzelają strzałami
	dmg = _ruler_arrow_damage(best, dmg)  # jak Ostrożny bez dział
	dmg = crossfire_damage(s, dmg)  # O17 (#959): Bastion bije mocniej
	dmg = exposed_damage(best, mantlet_damage(best, dmg))  # Kot (#105): wieża strzela strzałami; Stok (#1085)
	_hurt(best, _roll(dmg, _tower_percent(s)))
	_record(Fx.SHOT, FX_TOWER, cx, cy, best.x, best.y)


## Czy budynek `s` to Bastion obrońcy z O17 Krzyżowy ogień (#959): +CROSSFIRE_PERCENT obrażeń i ogień pod mur.
func crossfire(s: Structure) -> bool:
	return s.kind == BuildingTypes.Kind.BASTION and has_tech(Side.DEFENDER, "O17")


## Obrażenia `dmg` strzały albo kuli z budynku `s` po O17 (#959): z Bastionu ×CROSSFIRE_PERCENT / 100, z innych bez zmian.
func crossfire_damage(s: Structure, dmg: int) -> int:
	if not crossfire(s):
		return dmg
	@warning_ignore("integer_division")
	return dmg * BattleConfig.CROSSFIRE_PERCENT / 100


## Czy budynek `kind` na poziomie `level` ma miejsca na działa (#614): Baszta okrągła od epoki III (poziom 16, Baszta
## artyleryjska), Bastion (#959), Kazamata i dzieła zewnętrzne (#1085). Wspólne dla bitwy (gun_slots) i planu obrony (DefensePanel.gun_reach, #784).
static func artillery_tower(kind: int, level: int) -> bool:
	if BattleConfig.GUN_SLOTS.has(kind):
		return level >= 1
	return kind == BuildingTypes.Kind.ROUND_TOWER and Ages.of_level(level) >= 3


## Miejsca na działa obrońcy w budynku `s` (#614): z O11 Otwory strzelnicze obrońcy Baszta artyleryjska
## (artillery_tower) ma BattleConfig.ARTILLERY_TOWER_GUN_SLOTS, rodzaje z BattleConfig.GUN_SLOTS swoją liczbę, reszta 0. Działa
## strzelają w _gun_act (#629).
func gun_slots(s: Structure) -> int:
	if not artillery_tower(s.kind, s.level) or not has_tech(Side.DEFENDER, "O11"):
		return 0
	return int(BattleConfig.GUN_SLOTS.get(s.kind, BattleConfig.ARTILLERY_TOWER_GUN_SLOTS))


## Czy budynek `kind` strzela strzałami sam, bez załogi: baszta w linii muru (is_tower), Fort zewnętrzny (#1085) albo Rawelin
## (#1256). Wspólne dla bitwy i planu obrony (DefensePanel.tower_reach).
static func shoots_arrows(kind: int) -> bool:
	return BuildingTypes.is_tower(kind) or kind == BuildingTypes.Kind.LUNETTE or kind == BuildingTypes.Kind.RAVELIN


## Czy obrońca ma czym nabijać działa (#629, ADR 0081): stoi żywy budynek z BattleConfig.TOWER_GUN_SUPPLY_KINDS
## (Prochownia). Prochu nie zużywa. Reduta (#1085, OWN_POWDER_KINDS) ma własny zapas i Prochowni nie potrzebuje.
func gun_supplied() -> bool:
	for id: int in structures:
		var s := structures[id]
		if s.hp > 0 and BattleConfig.TOWER_GUN_SUPPLY_KINDS.has(s.kind):
			return true
	return false


## Zasięg działa w budynku obrońcy `s` w kratkach (BattleConfig.tower_gun_range), z komendantem Działomistrzem +15%,
## co najmniej +1 kratka (#111, Generals.gunner_range).
func gun_range(s: Structure) -> int:
	var r := BattleConfig.tower_gun_range(s.kind)
	if general_is(Side.DEFENDER, Generals.Kind.MASTER_GUNNER):
		return Generals.gunner_range(r)
	return r


## Cel działa w baszcie `s` (#629, ADR 0081) albo null: bez miejsca na działo albo bez Prochowni (poza
## OWN_POWDER_KINDS) nikt; inaczej
## najbliższa machina atakującego (BattleConfig.TOWER_GUN_PRIORITY) w pierścieniu TOWER_GUN_MIN_RANGE–gun_range
## kratek od środka baszty (#751),
## a bez niej najbliższy atakujący (bez jadących w Wieży oblężniczej). Przy remisie wcześniejszy na liście jednostek.
## Osłona (#106) przejmuje kulę jak strzałę wieży.
func gun_target(s: Structure) -> Fighter:
	if gun_slots(s) <= 0 or not (BattleConfig.OWN_POWDER_KINDS.has(s.kind) or gun_supplied()):
		return null
	var origin := structure_origin(s.rect)
	var r := gun_range(s) * BattleConfig.SUB
	var m := BattleConfig.TOWER_GUN_MIN_RANGE * BattleConfig.SUB
	var best: Fighter = null
	var best_d := 0
	var machine: Fighter = null
	var machine_d := 0
	for f: Fighter in _foes(Side.DEFENDER):
		if not f.alive() or f.aboard != 0:
			continue
		var d := _dist2(origin.x, origin.y, f.x, f.y)
		if d > r * r or d < m * m:
			continue
		if best == null or d < best_d:
			best = f
			best_d = d
		if BattleConfig.TOWER_GUN_PRIORITY.has(f.unit) and (machine == null or d < machine_d):
			machine = f
			machine_d = d
	if machine != null:
		best = machine
	if best != null and _shields_up():
		var shield := _shield_for(best)
		var sd := _dist2(origin.x, origin.y, shield.x, shield.y)
		if sd <= r * r and sd >= m * m:
			best = shield
	return best


## Działa w baszcie `s` w jednym kroku (#629, ADR 0081): po przeładowaniu każde miejsce na działo (gun_slots) strzela
## kulą w gun_target. Cel dostaje tower_gun_attack, inni żywi atakujący na kwadracie 3×3 wokół jego kratki
## AREA_UNIT_PERCENT% tego, każdy z rozrzutem, po osłonie Kota albo Wozu bojowego (mantlet_damage) i Stoku (exposed_damage).
func _gun_act(s: Structure) -> void:
	if s.gun_cooldown > 0:
		s.gun_cooldown -= 1
		return
	var fired := false
	for i in gun_slots(s):
		var best := gun_target(s)
		if best == null:
			break
		fired = true
		var c := best.cell()
		var hit := crossfire_damage(s, tower_gun_attack)  # O17 (#959): kule Bastionu też mocniej
		_hurt(best, _roll(exposed_damage(best, artillery_damage(best, mantlet_damage(best, hit))), _tower_percent(s)))
		@warning_ignore("integer_division")
		var splash := hit * BattleConfig.AREA_UNIT_PERCENT / 100
		var ar := BattleConfig.AREA_RADIUS
		for o in fighters:
			if o == best or o.side != Side.ATTACKER or not o.alive() or o.aboard != 0:
				continue
			var oc := o.cell()
			if absi(oc.x - c.x) <= ar and absi(oc.y - c.y) <= ar:
				_hurt(o, _roll(exposed_damage(o, artillery_damage(o, mantlet_damage(o, splash))), _tower_percent(s)))
		var origin := structure_origin(s.rect)
		_record(Fx.SHOT, FX_GUN, origin.x, origin.y, best.x, best.y)
	if fired:
		s.gun_cooldown = BattleConfig.TOWER_GUN_RELOAD_S * BattleConfig.TICK_HZ
		if general_perk(Side.DEFENDER, Generals.Perk.GUNNER):
			@warning_ignore("integer_division")
			s.gun_cooldown = s.gun_cooldown * 100 / Generals.GUNNER_RATE_PERCENT  # Artylerzysta (#1184)


## Czy atakujący `f` stoi pod murem (#444): jego kratka styka się bokiem albo po skosie z żywym odcinkiem muru,
## bramą albo basztą. Tak stoją górnicy, piechota przy drabinie i Wieży oblężniczej oraz Taran przy bramie.
## Tych najpierw bije Baszta okrągła (ogień flankujący).
func under_wall(f: Fighter) -> bool:
	var c := f.cell()
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var st := _structure_at(c + Vector2i(dx, dy))
			if st != null and (_breach_kind(st.kind) or BuildingTypes.is_tower(st.kind)):
				return true
	return false


## O9 Machikuły (#445, ADR 0187): kamienie spadają na każdego atakującego pod umocnieniem z machikułami, raz niezależnie
## od liczby umocnień obok. Jadący w Wieży oblężniczej i ci, którzy weszli na mur, są bezpieczni; Kot i Wóz wojenny
## osłaniają jak przed Wrzącą smołą (mantlet_damage). To nie pułapka, więc trap_damage tu nie działa.
func _machicolations() -> void:
	for f in fighters:
		if f.side != Side.ATTACKER or not f.alive() or f.aboard != 0 or f.climbed:
			continue
		var s := _machicolated_fort(f.cell())
		if s == null:
			continue
		_hurt(f, mantlet_damage(f, BattleConfig.MACHICOLATION_DAMAGE))
		var origin := structure_origin(s.rect)
		_record(Fx.SHOT, FX_STONES, origin.x, origin.y, f.x, f.y)


## Stojące umocnienie z machikułami, które styka się z kratką `c` bokiem albo po skosie (pierwsze w stałej kolejności),
## albo null: Mur, baszta albo brama od MACHICOLATION_MIN_LEVEL.
func _machicolated_fort(c: Vector2i) -> Structure:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var s := _structure_at(c + Vector2i(dx, dy))
			if s != null and s.level >= BattleConfig.MACHICOLATION_MIN_LEVEL and BuildingTypes.has_machicolations(s.kind):
				return s
	return null


## Zasięg strzału baszty (shoots_arrows) albo obsadzonego donżonu w kratkach: TOWER_RANGE plus premia
## od żywego Kopca, który styka się z nią bokiem (#35). Z kilku Kopców liczy się najwyższa premia.
func tower_range(s: Structure) -> int:
	var bonus := 0
	for id: int in _mounds_by.get(s.id, []) as Array:
		var m: Structure = structures.get(id, null)
		if m != null and m.hp > 0:
			bonus = maxi(bonus, BattleConfig.mound_range_bonus(m.level))
	return BattleConfig.TOWER_RANGE + bonus


## Czy prostokąty kratek `a` i `b` stykają się bokiem (nie po skosie i bez nakładania).
static func touches_side(a: Rect2i, b: Rect2i) -> bool:
	if a.intersects(b):
		return false
	return a.grow_individual(1, 0, 1, 0).intersects(b) or a.grow_individual(0, 1, 0, 1).intersects(b)


## Spis Kopców przy wieżach i donżonie (#35), raz przy tworzeniu bitwy, w stałej kolejności budynków.
func _link_mounds() -> void:
	for id: int in structures:
		var s := structures[id]
		if not shoots_arrows(s.kind) and s.kind != BuildingTypes.Kind.KEEP:
			continue
		var near: Array = []
		for mid: int in structures:
			var m := structures[mid]
			if m.kind == BuildingTypes.Kind.MOUND and touches_side(s.rect, m.rect):
				near.append(mid)
		if not near.is_empty():
			_mounds_by[id] = near


## Kolce w fosie (#35, O3 Fosa z kolcami): co sekundę każdy żywy atakujący na kratce fosy traci
## BattleConfig.moat_spike_damage(poziom fosy) punktów, w stałej kolejności jednostek.
func _moat_spikes() -> void:
	for f in fighters:
		if f.side != Side.ATTACKER or not f.alive() or f.aboard != 0:
			continue
		var c := f.cell()
		if moat.has(c) and not bridges.has(c) and not filled.has(c):  # na kładce (#105) i w zasypanej (#1343) kolce nie ranią
			_hurt(f, spike_damage(moat[c]))


## Szyja Barbakanu (#615, ADR 0200): co sekundę każdy żywy atakujący na kratce szyi (poza pokładem machiny) traci
## BattleConfig.NECK_HP_PERCENT% pełnej wytrzymałości, co najmniej 1, w stałej kolejności jednostek. Strzałę widać od bramy.
func _neck_wound() -> void:
	for f in fighters:
		if f.side != Side.ATTACKER or not f.alive() or f.aboard != 0 or not _in_neck(f.cell()):
			continue
		@warning_ignore("integer_division")
		_hurt(f, maxi(1, max_hp_of(f) * BattleConfig.NECK_HP_PERCENT / 100))
		var origin := structure_origin(structures[neck[f.cell()]].rect)
		_record(Fx.SHOT, FX_TOWER, origin.x, origin.y, f.x, f.y)


## Czy kratka `c` to szyja zburzonego Barbakanu, którego Brama jeszcze stoi (#615).
func _in_neck(c: Vector2i) -> bool:
	return neck.has(c) and structures[neck[c]].hp > 0


## Częstokół (#390, ADR 0092): co sekundę każda żywa konnica atakującego na kratce Częstokołu traci
## BattleConfig.stakes_damage(poziom) punktów, w stałej kolejności jednostek. Piechoty nie rani.
func _stakes_wound() -> void:
	for f in fighters:
		if f.alive() and _on_stakes(f):
			_hurt(f, BattleConfig.stakes_damage(stakes[f.cell()]))


## Czy `f` to konnica atakującego (UnitClass.FAST) na kratce Częstokołu, poza pokładem machiny.
func _on_stakes(f: Fighter) -> bool:
	return f.side == Side.ATTACKER and f.aboard == 0 and stakes.has(f.cell()) and _mounted(f)


## Obrażenia kolców fosy poziomu `level` na sekundę; ze Strażnikiem motte (#600) o MOTTE_SPIKE_PERCENT% więcej.
func spike_damage(level: int) -> int:
	var dmg := BattleConfig.moat_spike_damage(level)
	if general_is(Side.DEFENDER, Generals.Kind.MOTTE_WARDEN):
		@warning_ignore("integer_division")
		dmg = dmg * Generals.MOTTE_SPIKE_PERCENT / 100
	return dmg


## Płonący żywy budynek najbliżej Studni `well` i najwyżej FIREFIGHT_RADIUS kratek od niej (środek do
## środka), przy remisie niższe id; null, gdy nic nie płonie albo Studnia padła.
func _fire_near(well: Structure) -> Structure:
	if well == null or well.hp <= 0:
		return null
	var wc := _rect_center_sub(well.rect)
	var reach := BattleConfig.FIREFIGHT_RADIUS * BattleConfig.SUB
	var best: Structure = null
	var best_d := 0
	for id: int in structures:
		var s := structures[id]
		if s.hp <= 0 or s.burning <= 0:
			continue
		var sc := _rect_center_sub(s.rect)
		var d := _dist2(wc.x, wc.y, sc.x, sc.y)
		if d > reach * reach:
			continue
		if best == null or d < best_d or (d == best_d and id < best.id):
			best = s
			best_d = d
	return best


## Gaszenie pożarów (#35, notatka Manewry i zadania): oddział czeka przy swojej Studni jak Obrona
## odcinka. Gdy w promieniu FIREFIGHT_RADIUS kratek od Studni płonie budynek, idzie do niego i każdy
## gaszący, który stoi tuż przy nim, co sekundę skraca ogień o FIREFIGHT_S sekund. Wtedy nie walczy.
## Bez żywej Studni (albo gdy padła) nie ma czym gasić i oddział tylko broni swojego miejsca.
func _firefight_act(f: Fighter) -> void:
	var well: Structure = structures.get(int(_fire_well.get(f.squad, 0)), null)
	var fire := _fire_near(well)
	if fire == null:
		_hold_section(f)
		return
	f.target = 0
	if _rect_in_range(f, fire.rect, 1):
		if f.cooldown == 0:
			f.cooldown = BattleConfig.ATTACK_COOLDOWN_TICKS
			fire.burning = maxi(0, fire.burning - BattleConfig.FIREFIGHT_S * BattleConfig.TICK_HZ)
		return
	_walk_to(f, fire, false)


func _check_end() -> void:
	_update_capture()
	if structures.has(objective) and structures[objective].hp <= 0:
		_finish(Winner.ATTACKER, EndReason.DESTROYED)
	elif capture_ticks >= BattleConfig.CAPTURE_S * BattleConfig.TICK_HZ:
		_finish(Winner.ATTACKER, EndReason.CAPTURED)
	elif _reserves_coming():
		pass  # rezerwa wejdzie na zwolnione miejsce (#691): bez końca bitwy przed limitem czasu
	elif fighting_count(Side.ATTACKER) == 0:
		_finish(Winner.DEFENDER, EndReason.ATTACKERS_DEAD if alive_count(Side.ATTACKER) == 0 else EndReason.ATTACKERS_ROUTED)
	if winner == Winner.NONE and tick >= BattleConfig.time_limit_ticks():
		_finish(Winner.DEFENDER, EndReason.TIME_LIMIT)


func _finish(side: int, reason: int) -> void:
	winner = side
	end_reason = reason


## Zdobywanie celu: piechota atakującego (klasa lekka albo ciężka) przy celu i żadnego obrońcy
## w tym samym pasie wokół niego. Przerwa w obsadzie zeruje licznik.
func _update_capture() -> void:
	if not structures.has(objective) or structures[objective].hp <= 0:
		return
	var zone := structures[objective].rect.grow(BattleConfig.CAPTURE_RANGE)
	var holders := 0
	for f in fighters:
		# wycofany atakujący nie zdobywa; wycofany obrońca broni celu tylko osaczony na swojej kratce (#16)
		if not f.alive() or f.aboard != 0 or not zone.has_point(f.cell()):
			continue  # jadący w Wieży oblężniczej (#458) celu nie trzymają
		if routed(f) and not (f.side == Side.DEFENDER and cornered(f)):
			continue
		if f.side == Side.DEFENDER:
			capture_ticks = 0
			return
		var unit_class := UnitTypes.unit_class(f.unit)
		if unit_class == RecruitmentConfig.UnitClass.LIGHT or unit_class == RecruitmentConfig.UnitClass.HEAVY:
			holders += 1
	capture_ticks = capture_ticks + 1 if holders > 0 else 0
