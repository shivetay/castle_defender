class_name AttackPlan
extends RefCounted
## Plan ataku (#18, notatka Manewry i zadania): bitwą nikt nie steruje, więc każdy oddział
## atakującego dostaje przed bitwą rozkaz, czyli manewr z parametrami, i wykonuje go sam:
## - cel: kratka budynku (budynek, odcinek muru albo brama); (-1, -1) to cel bitwy (donżon) albo
##   cel dobierany przez manewr (Podpalenie, Drabiny, Taran);
## - trasa: 0–3 punkty pośrednie, przez które oddział idzie, zanim zacznie manewr;
## - start: od razu, po X sekundach albo gdy inny oddział wykona swoje zadanie (np. po wyłomie);
## - odwrót: oddział wycofuje się, gdy straci co najmniej tyle procent ludzi (0: nigdy).
##
## Plan to same liczby całkowite, więc ten sam plan daje ten sam przebieg (powtórka, weryfikacja PvP
## na serwerze). Oddział bez rozkazu walczy jak dotąd, czyli jak Szturm frontalny na donżon.
##
## Tabor (#235): jedyny manewr Wozu. Wóz nie walczy, jedzie trasą z planu i staje na jej ostatnim
## punkcie. Trasę trzeba zaplanować (bez punktu trasy plan jest niepoprawny), a start ma zawsze
## co najmniej WAGON_DELAY_S sekund opóźnienia, żeby wozy nie wjeżdżały przed wojskiem.
##
## Osłona i Fałszywy atak (#106, ADR 0030): Osłona idzie przy oddziale `escort` (tempem wolniejszego) i bierze
## na siebie ostrzał wież i strzelców; Fałszywy atak walczy BattleConfig.FEINT_S sekund pod wskazanym odcinkiem,
## a potem wraca na start, co liczy się jako wykonane zadanie. Nowe manewry są na końcu listy (zapis trzyma numer).
##
## Wybicie wyłomu (#459, ADR 0049): Perriera, Mangonela, Trebusz, Kolubryna i Bombarda (#626) podchodzą na pełny
## zasięg od wskazanego odcinka wału, palisady, Pomostu albo bramy i biją tylko go; upadek odcinka to wykonane
## zadanie. Cel jest obowiązkowy.
##
## Wieża oblężnicza (#458, ADR 0049): piechota lekka i ciężka jedzie w Wieży z oddziału `escort` (do
## BattleConfig.SIEGE_TOWER_SEATS na Wieżę, nie do trafienia), reszta idzie obok; przy murze wysiada za mur.
##
## Ręczny postój Ostrzału (#730, ADR 0073): `hold` to kratka, z której strzelcy strzelają, ustawiona na planie.
## Bez niej (NO_TARGET) postój liczy bitwa jak w #314. Pole ma tylko Ostrzał i idzie do serwera tylko, gdy jest.
##
## Podkop (#460, ADR 0049): Górnicy kopią pod wskazanym odcinkiem wału, palisady albo Pomostu (bez bramy); po
## BattleConfig.MINE_S górniko-sekundach odcinek wali się w wyłom. Saper (#1261) kopie szybciej, także pod Bastionem.
## Minier (#1090, ADR 0235) zakłada pod wskazanym budynkiem minę, także pod Bastionem i Kazamatą.
## Cel jest obowiązkowy.
##
## Strona startu (#601, ADR 0232): `side` to krawędź mapy, z której wchodzą nieparzyste fale (AttackSide.Side), a -1 to
## strona domyślna (droga wejścia u dołu mapy). Inną gracz wybiera tylko na zamku gracza, na stronie odsłoniętej
## zwiadem. Idzie w kluczu żądania `launch_attack` (put_sides); zapis gry jej nie ma, bo dotyczy jednego ataku.
##
## Drugi start (#834, ADR 0110, ADR 0171): `side2` to druga krawędź, z której wchodzą parzyste fale ataku (#691),
## tylko na stronie odsłoniętej zwiadem (na zamku-bocie go nie ma); -1: wszystkie fale z pierwszego startu. `side2`
## idzie w osobnym kluczu żądania `launch_attack` (put_sides). Rozkaz z `second` mają tylko stare ataki z serwera:
## wtedy o starcie decyduje oddział, a rezerwy wchodzą z pierwszego, żeby powtórka odtworzyła je jak dawniej.
##
## Na machiny (#692, ADR 0087): konnica bije najbliższy oddział machin obrońcy (BattleConfig.HUNT_TARGETS), a bez
## machin najbliższego obrońcę, do którego dojedzie; nie burzy murów ani budynków. Gdy nie ma ani machin, ani
## obrońców w zasięgu drogi, walczy jak Szturm frontalny. Tylko konnica (klasa szybka), od epoki II z A64.
##
## Bombardowanie (#1089, ADR 0184): Haubice podchodzą na pełny zasięg od wskazanego budynku za murami i biją go, aż
## padnie, a potem najbliższy następny. Cel jest obowiązkowy, a donżon nim nie będzie (Battle.bombard_target).

enum Manoeuvre { FRONTAL, RANGED, FIRE, FLANK, LADDERS, RAM_GATE, CONVOY, COVER, FEINT, BREACH, SIEGE, MINE, HUNT,
	BOMBARDMENT }
enum Start { NOW, AFTER_SECONDS, AFTER_SQUAD }

const MANOEUVRE_NAMES: Array[String] = ["Szturm frontalny", "Ostrzał z dystansu", "Podpalenie", "Oskrzydlenie",
		"Szturm z drabinami", "Taranowanie bramy", "Tabor", "Osłona", "Fałszywy atak",
		"Wybicie wyłomu", "Wieża oblężnicza", "Podkop", "Na machiny", "Bombardowanie"]
## Od której epoki manewr jest dostępny (0 = I), z notatki.
const MANOEUVRE_AGE: Array[int] = [0, 0, 0, 0, 1, 1, 0, 1, 2, 2, 2, 2, 1, 5]
## Technologia, która odblokowuje manewr (#12, notatka Drzewko technologiczne); pusty napis: bez badań.
## Osłona z A21 Ściana tarcz, Fałszywy atak z A11 Pozorowany odwrót (ADR 0030), Wybicie wyłomu z A9 Machiny
## przeciwwagowe, Wieża oblężnicza z A10 Wieże oblężnicze, Podkop z A30 Sztuka minierska (ADR 0049), Na machiny
## z A64 Łowcy machin (ADR 0087), Bombardowanie z A18 Haubica (ADR 0184).
const MANOEUVRE_TECH: Array[String] = ["", "", "A3", "A4", "A5", "A6", "", "A21", "A11", "A9", "A10", "A30", "A64",
		"A18"]
## Osłona machin (#105, ADR 0046): Taran osłania po A6 Taran okuty, bez A21 (manoeuvre_tech).
const COVER_ENGINE_TECH := "A6"
## Osłona Wozem bojowym (#627, ADR 0080): wóz idzie przy wskazanym oddziale po A25 Tabor wozowy, bez A21, i nie
## przejmuje strzałów (Battle._shield_for), tylko osłania strzelców obok (Battle.war_wagon_covers).
const COVER_WAGON := UnitTypes.Unit.WAR_WAGON
const COVER_WAGON_TECH := "A25"
## Wybicie wyłomu (#459, ADR 0049): machiny, które je wykonują, od #626 (ADR 0078) też Kolubryna i Bombarda, od #1089 Działo
## 12-funtowe, od #1260 Kartauna.
const BREACH_UNITS: Array[int] = [UnitTypes.Unit.PERRIER, UnitTypes.Unit.MANGONEL, UnitTypes.Unit.TREBUCHET,
		UnitTypes.Unit.CULVERIN, UnitTypes.Unit.BOMBARD, UnitTypes.Unit.TWELVE_POUNDER,
		UnitTypes.Unit.CANNON_ROYAL]
## Bombardowanie (#1089): tylko Haubica. Serwer sprawdza to samo (`private.plan_techs_problem`).
const BOMBARDMENT_UNITS: Array[int] = [UnitTypes.Unit.HOWITZER]
## Krótki opis manewru na liście wyboru (ekran planu).
const MANOEUVRE_DESC: Array[String] = ["Idzie na cel i burzy, co stoi na drodze",
		"Punkt ostrzału; marsz tylko bez wroga w zasięgu",
		"Podpala drewniane budynki", "Obchodzi obronę bokiem", "Wchodzi na mur po drabinach",
		"Taran bije bramę, piechota go osłania", "Wóz jedzie trasą i czeka na łup",
		"Idzie przy oddziale i bierze ostrzał", "Ściąga obronę i wraca po 15 s",
		"Machiny biją wskazany mur aż do wyłomu", "Piechota jedzie w Wieży i wchodzi na mur",
		"Górnicy kopią pod murem aż do wyłomu", "Bije machiny wroga, bez nich szturm",
		"Haubice biją budynek za murami"]
## Komunikat, gdy jednostka oddziału nie umie wykonać manewru (po teście na telefonie Chłopi mieli
## Ostrzał z dystansu).
const UNIT_HINTS: Array[String] = ["nie Wóz", "tylko strzelcy", "tylko Żagwiarze", "nie Taran, Wóz, Petardier ani Minier",
		"tylko piechota", "Taran, Petardier, piechota", "tylko Wóz", "piechota, Taran, Wóz wojenny",
		"nie machiny, Wóz, Petardier ani Minier", "tylko machiny bez Balisty", "tylko piechota",
		"tylko Górnik, Saper i Minier", "tylko konnica", "tylko Haubica"]
## Wóz rusza najwcześniej po tylu sekundach bitwy, także przy starcie „od razu” (decyzja właścicielki,
## TYMCZASOWE). Dłuższe opóźnienie albo czekanie na oddział ustawia się w planie jak zwykle.
const WAGON_DELAY_S := 20
const MAX_WAYPOINTS := 3
## Ile oddziałów mieści plan (i każda fala ataku) w epokach I–VI: 5 w epoce I, 8 od epoki IV (ADR 0168, decyzja
## właścicielki; serwer: `private.attack_squad_limit`). Ordre de bataille (U12, #794, ADR 0237) dodaje SQUADS_TECH_BONUS.
const MAX_SQUADS_BY_AGE: Array[int] = [5, 6, 7, 8, 8, 8]
const SQUADS_TECH := "U12"
const SQUADS_TECH_BONUS := 1
## Najwyższy limit oddziałów fali: ostatnia epoka z U12.
const MAX_SQUADS := 8 + SQUADS_TECH_BONUS
## Najwięcej wpisów armii w jednej fali: oddziały z limitu epoki i pomocnicy przy nich (#1343, ADR 0234).
const MAX_WAVE_ENTRIES := MAX_SQUADS + BattleConfig.MAX_WAVE_HELPERS
const NO_TARGET := Vector2i(-1, -1)
## Zakresy planu z serwera (#29), te same co w `private.check_plan` (migracja *_attack_replay.sql):
## START_VALUE_MAX = 600, RETREAT_MAX = 100, CELL_MAX = 71 (cała mapa z pasem, #1364; wersje symulacji przed nim: 63).
const START_VALUE_MAX := 600
const RETREAT_MAX := 100
const CELL_MAX := TerrainMap.SIZE - 1
## Klucze rozkazu w to_server(); innych serwer nie przyjmie.
## `escort` (#106) wysyła tylko Osłona: rozkaz bez niego przejdzie też przez starszy serwer. `hold` (#730)
## wysyła tylko Ostrzał z ręcznym postojem.
const ORDER_KEYS: Array[String] = ["squad", "manoeuvre", "target", "waypoints", "start", "start_value", "retreat",
		"flank_left", "escort", "hold"]
## Rozmiar mapy, na której powstał plan w zapisie gry (#1364). Plan bez niego jest sprzed pasa: jego kratki to 0..63.
const MAP_KEY := "map"
## Klucz drugiego startu w rozkazie (#834): poza ORDER_KEYS (kontrakt z `private.check_plan`), bo serwer sprawdza go
## osobno w `private.check_second_plan` i tylko przy ataku na gracza.
const SECOND_KEY := "second"


class Order:
	extends RefCounted
	## Oddział atakującego (od 1, w kolejności armii jak w Battle.create_squads).
	var squad := 1
	var manoeuvre := 0
	var target := Vector2i(-1, -1)
	var waypoints: Array[Vector2i] = []
	var start := 0
	## Sekundy (AFTER_SECONDS) albo numer oddziału (AFTER_SQUAD).
	var start_value := 0
	## Procent strat, przy którym oddział się wycofuje; 0: walczy do końca.
	var retreat_percent := 0
	## Oskrzydlenie: obejście z lewej (inaczej z prawej) patrząc od miejsca startu na cel.
	var flank_left := true
	## Osłona (#106): numer osłanianego oddziału; Wieża oblężnicza (#458): numer oddziału z Wieżą; 0 bez niego.
	var escort := 0
	## Ostrzał (#730): ręczny postój strzelców; NO_TARGET = postój liczy bitwa (#314).
	var hold := Vector2i(-1, -1)
	## Stary atak (#834, przed ADR 0171): oddział wchodzi ze strony `side2` planu. Gra już tego nie ustawia.
	var second := false

	## Czy rozkaz `other` niczym się nie różni.
	func same_as(other: Order) -> bool:
		return squad == other.squad and manoeuvre == other.manoeuvre and target == other.target \
				and waypoints == other.waypoints and start == other.start and start_value == other.start_value \
				and retreat_percent == other.retreat_percent and flank_left == other.flank_left \
				and escort == other.escort and hold == other.hold and second == other.second


var orders: Array[Order] = []
## Wielkości fal, dla których ułożono rozkazy (ADR 0176): po zmianie składu refit zostawia rozkaz przy jego fali.
## Puste w starym zapisie: plan dotyczył wtedy samej 1. fali.
var waves: Array[int] = []
## Numery pomocników (#1343) w armii, dla której ułożono rozkazy (refit).
var helpers: Array[int] = []
## Strona startu (AttackSide.Side) albo -1: domyślna (stare ataki z serwera mogą mieć inną).
var side := -1
## Drugi start (#834, AttackSide.Side) albo -1: bez drugiego startu.
var side2 := -1


## Limit oddziałów fali w epoce `age` z badaniami atakującego `research` (bez nich sam limit epoki).
static func max_squads(age: int, research: Research = null) -> int:
	var bonus := SQUADS_TECH_BONUS if research != null and research.is_done(SQUADS_TECH) else 0
	return MAX_SQUADS_BY_AGE[clampi(age, 0, MAX_SQUADS_BY_AGE.size() - 1)] + bonus


## Fale ataku z odpowiedzi serwera albo joba workera (#691, ADR 0070): Vector2i(front, limit), czyli liczba
## oddziałów 1. fali i limit oddziałów epoki atakującego, dla armii z `squads` oddziałów. Bez obu pól (stary serwer
## albo atak sprzed fal) Vector2i.ZERO: bitwa bez rezerw, jak dotąd. Vector2i(-1, -1), gdy pola są złe albo armia
## łamie limity fal (1. fala 1..limit i nie większa niż armia, 2. fala do limitu), jak Battle.set_waves. Atak z 3
## albo 4 falami ma też wielkości fal `sizes_raw` (ADR 0172, sizes_ok); bez nich fale są najwyżej dwie. Z `units`
## (rodzaj jednostek każdego oddziału) pomocnicy nie liczą się do limitu, ale muszą stać przy oddziałach (helpers_ok).
static func waves_from(front_raw: Variant, limit_raw: Variant, squads: int, sizes_raw: Variant = null,
		units: Array[int] = []) -> Vector2i:
	var bad := Vector2i(-1, -1)
	if front_raw == null and limit_raw == null:
		return Vector2i.ZERO if sizes_raw == null and helpers_ok(units, [squads] as Array[int]) else bad
	var lim := _int_in(limit_raw, 1, MAX_SQUADS)
	if lim < 1:
		return bad
	var front := _int_in(front_raw, 1, MAX_WAVE_ENTRIES)
	if front < 1 or squads < front:
		return bad
	if sizes_raw != null:
		return Vector2i(front, lim) if sizes_ok(sizes_from(sizes_raw), front, lim, squads, units) else bad
	return Vector2i(front, lim) if _waves_fit(wave_list(squads, front), lim, units) else bad


## Czy każda fala `sizes` mieści się w limicie oddziałów epoki `limit` bez pomocników, a pomocnicy stoją dobrze (helpers_ok).
static func _waves_fit(sizes: Array[int], limit: int, units: Array[int]) -> bool:
	for i in sizes.size():
		var span := wave_span(sizes, i + 1)
		if sizes[i] < 1 or slots_in(units, span.x, span.y) > limit:
			return false
	return helpers_ok(units, sizes)


## Rodzaj jednostek każdego oddziału armii `army` ([[rodzaj, liczba], ...]), od oddziału 1.
static func units_of(army: Array) -> Array[int]:
	var out: Array[int] = []
	for e: Array in army:
		out.append(int(e[0]))
	return out


## Czy `unit` to Dobosz (#1091, ADR 0230).
static func is_drummer(unit: int) -> bool:
	return BattleConfig.DRUMMERS.has(unit)


## Czy `unit` w ataku pomaga oddziałowi, zamiast walczyć w swoim (#1343, ADR 0234).
static func is_helper(unit: int) -> bool:
	return BattleConfig.HELPERS.has(unit)


## Czy pomocnik `helper` może iść przy oddziale z jednostkami `host` (-1: nieznany oddział, pasuje każdy): Drabiniarz przy
## piechocie lekkiej i ciężkiej, Kot przy tych, których osłania (MANTLET_UNITS), Pontonier (#1090) przy każdym poza Wozem,
## a reszta przy ludziach, nie przy RecruitmentConfig.PIECE_UNITS. Pomocnik nie ma własnego pomocnika. To samo sprawdza `begin_attack`.
static func helper_fits(helper: int, host: int) -> bool:
	if not is_helper(helper) or is_helper(host):
		return false
	if host < 0:
		return true
	if helper == UnitTypes.Unit.LADDERMAN:
		var cls := UnitTypes.unit_class(host)
		return cls == RecruitmentConfig.UnitClass.LIGHT or cls == RecruitmentConfig.UnitClass.HEAVY
	if helper == UnitTypes.Unit.MANTLET:
		return BattleConfig.MANTLET_UNITS.has(host)
	if helper == UnitTypes.Unit.PONTONEER:
		return host != UnitTypes.Unit.WAGON
	return not RecruitmentConfig.PIECE_UNITS.has(host)


## Czy oddział `squad` (od 1) armii `units` to pomocnik oddziału tuż przed nim. Dobosz zawsze; inny rodzaj z HELPERS bez
## pasującego oddziału przed sobą jest zwykłym oddziałem. Takie armie mają tylko powtórki ataków sprzed ADR 0234: nowy
## atak serwer przyjmuje z pomocnikami wyłącznie przy oddziałach.
static func helper_at(units: Array[int], squad: int) -> bool:
	if squad < 1 or squad > units.size():
		return false
	return is_drummer(units[squad - 1]) or (squad > 1 and helper_fits(units[squad - 1], units[squad - 2]))


## Ile miejsc w limicie epoki zajmują oddziały `first`..`last` armii `units`: pomocnik idzie przy swoim oddziale i miejsca
## nie zajmuje. Ta sama liczba to numer oddziału `last` na kafelkach planu, gdy `first` zaczyna falę. Bez `units`
## wszystkie oddziały się liczą.
static func slots_in(units: Array[int], first: int, last: int) -> int:
	var n := 0
	for squad in range(first, last + 1):
		n += 0 if helper_at(units, squad) else 1
	return n


## Czy pomocnicy w armii `units` podzielonej na fale `sizes` stoją dobrze (ADR 0234): najwyżej jeden na oddział,
## BattleConfig.MAX_WAVE_HELPERS na falę, a wśród nich MAX_WAVE_DRUMMERS Doboszów, każdy zaraz za swoim oddziałem z tej samej
## fali (helper_fits). To samo sprawdza `begin_attack`.
static func helpers_ok(units: Array[int], sizes: Array[int]) -> bool:
	for i in sizes.size():
		var span := wave_span(sizes, i + 1)
		var n := 0
		var drums := 0
		for squad in range(span.x, span.y + 1):
			if not helper_at(units, squad):
				continue
			n += 1
			if is_drummer(units[squad - 1]):
				drums += 1
				if squad == span.x or not helper_fits(units[squad - 1], units[squad - 2]):
					return false
			if n > BattleConfig.MAX_WAVE_HELPERS or drums > BattleConfig.MAX_WAVE_DRUMMERS:
				return false
	return true


## Wielkości fal z serwera (ADR 0172): liczby oddziałów w kolejnych falach, pusta lista bez nich albo gdy są złe.
static func sizes_from(raw: Variant) -> Array[int]:
	var out: Array[int] = []
	if not raw is Array or (raw as Array).size() > BattleConfig.ATTACK_WAVES:
		return out
	for v: Variant in raw as Array:
		var n := _int_in(v, 1, MAX_WAVE_ENTRIES)
		if n < 1:
			return [] as Array[int]
		out.append(n)
	return out


## Czy wielkości fal `sizes` (ADR 0172) pasują do armii z `squads` oddziałów: 3..ATTACK_WAVES fal po 1..`limit`
## oddziałów (bez pomocników, _waves_fit), pierwsza ma `front`, a razem dają całą armię. Dwie fale opisuje sam `front`.
static func sizes_ok(sizes: Array[int], front: int, limit: int, squads: int, units: Array[int] = []) -> bool:
	if sizes.size() < 3 or sizes.size() > BattleConfig.ATTACK_WAVES or sizes[0] != front:
		return false
	var sum := 0
	for n in sizes:
		sum += n
	return sum == squads and _waves_fit(sizes, limit, units)


## Wielkości wszystkich fal armii z `squads` oddziałów (ADR 0176): `sizes` przy 3 i 4 falach, inaczej 1. fala `front`
## i reszta, a bez rezerw (`front` 0 albo cała armia) jedna fala.
static func wave_list(squads: int, front: int, sizes: Array[int] = []) -> Array[int]:
	if not sizes.is_empty():
		return sizes
	if front <= 0 or front >= squads:
		return [squads] as Array[int]
	return [front, squads - front] as Array[int]


## Fala (od 1) oddziału `squad` przy wielkościach fal `waves` (wave_list); poza armią 0.
static func wave_at(waves: Array[int], squad: int) -> int:
	var last := 0
	for i in waves.size():
		last += waves[i]
		if squad >= 1 and squad <= last:
			return i + 1
	return 0


## Pierwszy i ostatni oddział fali `wave` (od 1) przy wielkościach fal `waves`.
static func wave_span(waves: Array[int], wave: int) -> Vector2i:
	var first := 1
	for i in wave - 1:
		first += waves[i]
	return Vector2i(first, first + waves[wave - 1] - 1)


## Numer oddziału `squad` w jego fali (od 1), taki jak na kafelku planu (ADR 0176); z `units` bez pomocników (slots_in).
static func local_number(waves: Array[int], squad: int, units: Array[int] = []) -> int:
	var wave := wave_at(waves, squad)
	return slots_in(units, wave_span(waves, wave).x if wave > 0 else 1, squad)


## Dodaje (albo zastępuje) rozkaz oddziału `squad` i go zwraca, żeby ustawić resztę parametrów.
func add(squad: int, manoeuvre: int, target: Vector2i = NO_TARGET) -> Order:
	var o := order_for(squad)
	if o == null:
		o = Order.new()
		o.squad = squad
		orders.append(o)
	o.manoeuvre = manoeuvre
	o.target = target
	if manoeuvre != Manoeuvre.RANGED:
		o.hold = NO_TARGET  # ręczny postój ma tylko Ostrzał (#730)
	return o


## Oddział 1. fali (numery 1..`front`), po którym rezerwa `squad` bez własnego rozkazu bierze rozkaz (ADR 0070): pierwszy
## z tym samym rodzajem jednostek, inaczej pierwszy tej samej klasy, którego manewr umie wykonać (unit_can); 0 bez
## takiego. `units`: rodzaj jednostek każdego oddziału armii, od oddziału 1.
func source_for(squad: int, units: Array[int], front: int) -> int:
	var unit := units[squad - 1]
	for sq in range(1, front + 1):
		if order_for(sq) != null and units[sq - 1] == unit:
			return sq
	for sq in range(1, front + 1):
		var o := order_for(sq)
		if o != null and UnitTypes.unit_class(units[sq - 1]) == UnitTypes.unit_class(unit) and unit_can(o.manoeuvre, unit):
			return sq
	return 0


## Rozkaz rezerwy `squad` bez własnego rozkazu (ADR 0070): kopia rozkazu oddziału z source_for, a bez niego
## default_manoeuvre. Start zawsze od razu. Rezerwa z drugiego startu (`second`, ADR 0171) nie bierze trasy, postoju
## ani partnera z pierwszego obozu, bo prowadziłyby ją dookoła zamku; Wóz zachowuje ostatni punkt trasy, na którym staje.
func derived_order(squad: int, units: Array[int], front: int, second: bool) -> Order:
	var r := Order.new()
	r.squad = squad
	var from := source_for(squad, units, front)
	if from == 0:
		r.manoeuvre = default_manoeuvre(units[squad - 1])
		return r
	var src := order_for(from)
	r.manoeuvre = src.manoeuvre
	r.target = src.target
	r.waypoints = src.waypoints.duplicate()
	r.retreat_percent = src.retreat_percent
	r.flank_left = src.flank_left
	r.escort = src.escort if uses_escort(src.manoeuvre) else 0
	r.hold = src.hold  # ręczny postój Ostrzału (#730)
	if second:
		r.escort = 0
		r.hold = NO_TARGET
		r.waypoints = r.waypoints.slice(-1) if r.manoeuvre == Manoeuvre.CONVOY else ([] as Array[Vector2i])
	return r


## Przenosi rozkazy na fale `sizes` (wave_list): oddział N fali W zostaje oddziałem N fali W, razem z partnerem i
## startem po oddziale, a rozkaz oddziału, którego już nie ma, wypada. Partner spoza fali dostaje 0. Pomocnicy
## (#1343) w `units` numeru nie mają, więc dodanie pomocnika nie przesuwa rozkazów na inny oddział.
func refit(sizes: Array[int], units: Array[int] = []) -> void:
	var aides: Array[int] = []
	for squad in range(1, units.size() + 1):
		if helper_at(units, squad):
			aides.append(squad)
	var keep: Array[Order] = []
	for o in orders:
		var wave := wave_at(waves, o.squad) if not waves.is_empty() else 1
		if wave == 0 or wave > sizes.size():
			continue
		var from := wave_span(waves, wave).x if not waves.is_empty() else 1
		var to := wave_span(sizes, wave)
		var squad := _moved(o.squad, from, to, aides)
		if squad == 0:
			continue
		o.squad = squad
		o.escort = _moved(o.escort, from, to, aides)
		if o.start == Start.AFTER_SQUAD:
			o.start_value = _moved(o.start_value, from, to, aides)
			if o.start_value == 0:
				o.start = Start.NOW
		keep.append(o)
	orders = keep
	waves = sizes.duplicate()
	helpers = aides


## Nowy numer oddziału `squad` fali zaczętej od `from`: ten sam z kolei oddział fali `to`, bez pomocników starego składu
## (`helpers`) i nowego (`aides`); 0, gdy go nie ma.
func _moved(squad: int, from: int, to: Vector2i, aides: Array[int]) -> int:
	if squad < from or helpers.has(squad):
		return 0
	var left := 0
	for i in range(from, squad + 1):
		left += 0 if helpers.has(i) else 1
	for i in range(to.x, to.y + 1):
		left -= 0 if aides.has(i) else 1
		if left == 0:
			return i
	return 0


func order_for(squad: int) -> Order:
	for o in orders:
		if o.squad == squad:
			return o
	return null


## Czy jednostka `unit` umie wykonać manewr `m`: Ostrzał tylko z zasięgiem co najmniej
## BattleConfig.RANGED_MIN_RANGE i bez salwy (Hajduk po salwie walczy wręcz, #961), Podpalenie tylko Podpalacz
## (tylko on rozpala ogień), Drabiny piechota
## lekka i ciężka, Fałszywy atak bez
## artylerii i Wieży oblężniczej (#105: machiny nie wracają po 15 s), Taranowanie Taran, Petardier (#1262)
## i piechota w osłonie, Oskrzydlenie każdy poza Taranem, Petardierem i Minierem (ci dwaj nie robią też Fałszywego ataku),
## Osłona piechota lekka i ciężka (#106), a od #105 (ADR 0046) także Taran, Wybicie wyłomu Perriera, Mangonela
## i Trebusz (#459, ADR 0049; Balista strzela jak zwykły strzelec), Wieża oblężnicza piechota lekka i ciężka (#458),
## Podkop tylko Górnik (#460), Saper (#1261) i Minier (#1090), Na machiny tylko konnica (#692).
## Wóz umie tylko Tabor i tylko on go umie. Pomocnik (#1343) idzie za swoim oddziałem i manewru nie ma.
static func unit_can(m: int, unit: int) -> bool:
	if unit == UnitTypes.Unit.WAGON or m == Manoeuvre.CONVOY:
		return unit == UnitTypes.Unit.WAGON and m == Manoeuvre.CONVOY
	if is_helper(unit):
		return m == Manoeuvre.FRONTAL
	var cls := UnitTypes.unit_class(unit)
	var infantry := cls == RecruitmentConfig.UnitClass.LIGHT or cls == RecruitmentConfig.UnitClass.HEAVY
	match m:
		Manoeuvre.RANGED:
			return UnitTypes.attack_range(unit) >= BattleConfig.RANGED_MIN_RANGE and not BattleConfig.VOLLEY_UNITS.has(unit)
		Manoeuvre.FIRE:
			return unit == UnitTypes.Unit.FIRE_RAISER
		Manoeuvre.FLANK:
			return unit != UnitTypes.Unit.RAM and not BattleConfig.PETARDIERS.has(unit) \
					and not BattleConfig.POWDER_MINERS.has(unit)
		Manoeuvre.LADDERS:
			return infantry
		Manoeuvre.RAM_GATE:
			return infantry or unit == UnitTypes.Unit.RAM or BattleConfig.PETARDIERS.has(unit)
		Manoeuvre.COVER:
			return infantry or unit == UnitTypes.Unit.RAM or unit == COVER_WAGON
		Manoeuvre.FEINT:
			return unit != UnitTypes.Unit.RAM and not BattleConfig.ARTILLERY.has(unit) \
					and not BattleConfig.SIEGE_TOWERS.has(unit) and not BattleConfig.PETARDIERS.has(unit) \
					and not BattleConfig.POWDER_MINERS.has(unit)
		Manoeuvre.BREACH:
			return BREACH_UNITS.has(unit)
		Manoeuvre.SIEGE:
			return infantry
		Manoeuvre.MINE:
			return unit == UnitTypes.Unit.MINER or BattleConfig.SAPPERS.has(unit) or BattleConfig.POWDER_MINERS.has(unit)
		Manoeuvre.HUNT:
			return cls == RecruitmentConfig.UnitClass.FAST
		Manoeuvre.BOMBARDMENT:
			return BOMBARDMENT_UNITS.has(unit)
	return true


## Czy manewr `m` wskazuje inny oddział parametrem `escort`: Osłona (#106) i Wieża oblężnicza (#458).
static func uses_escort(m: int) -> bool:
	return m == Manoeuvre.COVER or m == Manoeuvre.SIEGE


## Czy oddział z jednostkami `unit` (-1: nieznana) może być oddziałem `escort` manewru `m`: Wieża oblężnicza
## wskazuje tylko oddział z Wieżą, Osłona każdy poza pomocnikiem (#1343), który idzie przy innym oddziale.
static func escort_fits(m: int, unit: int) -> bool:
	return not is_helper(unit) and (m != Manoeuvre.SIEGE or unit < 0 or BattleConfig.SIEGE_TOWERS.has(unit))


## Manewr nowego rozkazu dla jednostki `unit`: Tabor dla Wozu, inaczej Szturm frontalny.
static func default_manoeuvre(unit: int) -> int:
	return Manoeuvre.CONVOY if unit == UnitTypes.Unit.WAGON else Manoeuvre.FRONTAL


## Czego brakuje, żeby oddział z jednostkami `unit` wykonał manewr `m` w epoce `age` przy badaniach
## `research` (bez badań technologii nie sprawdza), a pusty napis, gdy manewr jest dostępny. Jednostka,
## która manewru nie umie, daje sam ten powód (np. „tylko piechota”), bo epoka ani badanie nic nie
## zmienią; inaczej epoka i badanie po przecinku, np. „epoka II, A5 Drabiny oblężnicze”. Jednostka -1:
## bez sprawdzania jednostki.
static func missing(m: int, unit: int, age: int, research: Research = null) -> String:
	if m == Manoeuvre.CONVOY and unit != UnitTypes.Unit.WAGON:
		return Lang.t(UNIT_HINTS[m])  # Tabor tylko dla Wozu, także bez znanej jednostki
	if unit >= 0 and not unit_can(m, unit):
		return Lang.t(UNIT_HINTS[m])  # epoka ani badanie tego nie zmienią
	var parts: PackedStringArray = []
	if MANOEUVRE_AGE[m] > age:
		parts.append(Lang.t("epoka %s") % ["I", "II", "III", "IV", "V", "VI"][clampi(MANOEUVRE_AGE[m], 0, 5)])
	if research != null and not manoeuvre_unlocked(m, research, unit):
		var tech := manoeuvre_tech(m, unit)
		parts.append("%s %s" % [tech, TechTree.tech_name(tech)])
	return ", ".join(parts)


## Pusty napis, gdy plan jest poprawny dla armii z `squad_count` oddziałów w epoce `age`; inaczej powód po polsku
## (dla ekranu planu, #17), od 2. fali z numerem fali. `waves` to wielkości fal (wave_list, ADR 0176), bez nich cała
## armia to jedna fala: limit oddziałów epoki liczy się na falę, a osłona i start po oddziale działają tylko w tej
## samej fali. Oddział rezerwy bez rozkazu jest poprawny (derived_order).
## Z `research` (badania atakującego) sprawdza też technologie manewrów (#12); bez badań je pomija.
## Z `units` (rodzaj jednostek każdego oddziału, od oddziału 1) sprawdza też, czy oddział umie
## wykonać swój manewr, i limit oddziałów dziedzictwa (#817, UnitTypes.MAX_LEGACY_SQUADS).
func problem(squad_count: int, age: int, research: Research = null, units: Array[int] = [], waves: Array[int] = []) -> String:
	var sizes := waves if not waves.is_empty() else ([squad_count] as Array[int])
	for i in sizes.size():
		var all := wave_span(sizes, i + 1)
		if slots_in(units, all.x, all.y) > max_squads(age, research):
			return Lang.t("Za dużo oddziałów: najwyżej %d") % max_squads(age, research)
	var legacy := 0
	for unit in units:
		legacy += 1 if UnitTypes.is_legacy(unit) else 0
	if legacy > UnitTypes.MAX_LEGACY_SQUADS:
		return Lang.t("Najwyżej %d oddział dziedzictwa") % UnitTypes.MAX_LEGACY_SQUADS
	for o in orders:
		var wave := wave_at(sizes, o.squad)
		if wave == 0:
			return Lang.t("Rozkaz dla nieistniejącego oddziału")
		var why := _order_problem(o, wave_span(sizes, wave), age, research, units)
		if not why.is_empty():
			return why if wave == 1 else Lang.t("Fala %d: %s") % [wave, why]
	for i in mini(units.size(), sizes[0]):
		if units[i] == UnitTypes.Unit.WAGON and order_for(i + 1) == null:
			return Lang.t("Oddział %d: wyznacz trasę Wozu") % (i + 1)
	return ""


## Powód, dla którego rozkaz `o` jest zły (problem), albo pusty napis. `span`: pierwszy i ostatni oddział jego fali
## (wave_span); numery oddziałów w tekście są liczone w fali, jak na kafelkach planu.
func _order_problem(o: Order, span: Vector2i, age: int, research: Research, units: Array[int]) -> String:
	var n := slots_in(units, span.x, o.squad)
	if o.manoeuvre < 0 or o.manoeuvre >= MANOEUVRE_NAMES.size():
		return Lang.t("Nieznany manewr")
	if MANOEUVRE_AGE[o.manoeuvre] > age:
		return Lang.t("%s: wymaga późniejszej epoki") % Lang.t(MANOEUVRE_NAMES[o.manoeuvre])
	var unit := units[o.squad - 1] if o.squad <= units.size() else -1
	if research != null and not manoeuvre_unlocked(o.manoeuvre, research, unit):
		return tech_hint(o.manoeuvre, unit)
	if o.squad <= units.size() and not unit_can(o.manoeuvre, unit):
		return Lang.t("Oddział %d, %s: %s") % [n, Lang.t(MANOEUVRE_NAMES[o.manoeuvre]), Lang.t(UNIT_HINTS[o.manoeuvre])]
	if o.manoeuvre == Manoeuvre.COVER and not _other_in(o.escort, o.squad, span):
		return Lang.t("Oddział %d: wskaż oddział do osłony") % n
	if o.manoeuvre == Manoeuvre.SIEGE and (not _other_in(o.escort, o.squad, span) \
			or (o.escort <= units.size() and not escort_fits(o.manoeuvre, units[o.escort - 1]))):
		return Lang.t("Oddział %d: wskaż oddział z Wieżą oblężniczą") % n
	# Wybicie wyłomu (#459): rodzaju budynku na kratce plan nie sprawdza, bo poza zwiadem gracz go nie zna
	# (#28); bitwa bez odcinka muru na celu prowadzi oddział jak Szturm frontalny.
	if o.manoeuvre == Manoeuvre.BREACH and o.target == NO_TARGET:
		return Lang.t("Oddział %d: wskaż odcinek muru lub bramę") % n
	if o.manoeuvre == Manoeuvre.MINE and o.target == NO_TARGET:
		return Lang.t("Oddział %d: wskaż odcinek muru") % n  # Podkop (#460): rodzaj sprawdza bitwa, jak wyżej
	if o.manoeuvre == Manoeuvre.BOMBARDMENT and o.target == NO_TARGET:
		return Lang.t("Oddział %d: wskaż budynek za murami") % n  # rodzaj sprawdza bitwa, jak wyżej
	if o.manoeuvre == Manoeuvre.CONVOY and o.waypoints.is_empty():
		return Lang.t("Oddział %d: wyznacz trasę Wozu") % n
	if o.waypoints.size() > MAX_WAYPOINTS:
		return Lang.t("Najwyżej %d punkty trasy") % MAX_WAYPOINTS
	if o.retreat_percent < 0 or o.retreat_percent > 100:
		return Lang.t("Odwrót: od 0 do 100% strat")
	if o.start == Start.AFTER_SECONDS and o.start_value < 0:
		return Lang.t("Start: czas nie może być ujemny")
	if o.start == Start.AFTER_SQUAD:
		if not _other_in(o.start_value, o.squad, span):
			return Lang.t("Start: wskaż inny oddział")
		if _waits_in_cycle(o.squad):
			return Lang.t("Start: oddziały czekają na siebie nawzajem")
	return ""


## Czy `other` to inny niż `squad` oddział z zakresu `span` (jednej fali).
static func _other_in(other: int, squad: int, span: Vector2i) -> bool:
	return other >= span.x and other <= span.y and other != squad


## Czy łańcuch „czeka na oddział” zaczęty od `squad` wraca do niego.
func _waits_in_cycle(squad: int) -> bool:
	var seen := {}
	var cur := squad
	while true:
		var o := order_for(cur)
		if o == null or o.start != Start.AFTER_SQUAD:
			return false
		cur = o.start_value
		if cur == squad:
			return true
		if seen.has(cur):
			return false
		seen[cur] = true
	return false


## Technologia manewru `m` dla oddziału z jednostkami `unit` (-1: nieznana jednostka): MANOEUVRE_TECH, a Osłona
## Tarana wymaga tylko A6 Taran okuty zamiast A21 (#105, ADR 0046), a Osłona Wozem bojowym A25 Tabor wozowy
## (#627, ADR 0080). Tę samą regułę ma serwer (`private.plan_techs_problem`, migracja `*_war_wagon.sql`).
static func manoeuvre_tech(m: int, unit: int = -1) -> String:
	if m == Manoeuvre.COVER and unit == UnitTypes.Unit.RAM:
		return COVER_ENGINE_TECH
	if m == Manoeuvre.COVER and unit == COVER_WAGON:
		return COVER_WAGON_TECH
	return MANOEUVRE_TECH[m]


## Czy manewr `m` jest odblokowany badaniami `research` (manewr bez technologii zawsze) dla jednostek `unit`.
static func manoeuvre_unlocked(m: int, research: Research, unit: int = -1) -> bool:
	var tech := manoeuvre_tech(m, unit)
	return tech.is_empty() or (research != null and research.is_done(tech))


## Komunikat o brakującej technologii manewru, np. „Oskrzydlenie: zbadaj A4 Taktyka oskrzydlenia”.
static func tech_hint(m: int, unit: int = -1) -> String:
	var tech := manoeuvre_tech(m, unit)
	return Lang.t("%s: zbadaj %s %s") % [Lang.t(MANOEUVRE_NAMES[m]), tech, TechTree.tech_name(tech)]


func to_dict() -> Dictionary:
	var list: Array = []
	for o in orders:
		var wps: Array = []
		for w in o.waypoints:
			wps.append([w.x, w.y])
		var d := {"squad": o.squad, "manoeuvre": o.manoeuvre, "target": [o.target.x, o.target.y],
				"waypoints": wps, "start": o.start, "start_value": o.start_value,
				"retreat": o.retreat_percent, "flank_left": o.flank_left}
		if o.escort != 0:
			d["escort"] = o.escort  # tylko Osłona (#106): bez klucza plan przejdzie też przez starszy serwer
		if o.manoeuvre == Manoeuvre.RANGED and o.hold != NO_TARGET:
			d["hold"] = [o.hold.x, o.hold.y]  # tylko Ostrzał z ręcznym postojem (#730)
		if o.second and side2 >= 0:
			d[SECOND_KEY] = true  # tylko stary atak (#834), i tylko gdy plan ma drugi start
		list.append(d)
	var out := {"orders": list, MAP_KEY: TerrainMap.SIZE}
	if not waves.is_empty():
		out["waves"] = waves.duplicate()  # tylko w zapisie gry: serwer dostaje same rozkazy (to_server)
	if not helpers.is_empty():
		out["helpers"] = helpers.duplicate()  # jak waves (#1343)
	if side2 >= 0:
		out["side2"] = side2  # drugi start (#834) tylko po wyborze
	return out


## Rozkazy planu do serwera (#29, `launch_attack`): tablica z to_dict()["orders"].
func to_server() -> Array:
	return to_dict()["orders"] as Array


## Dopisuje strony startu (#834, ADR 0232) do żądania `launch_attack` `d`, tylko gdy gracz je wybrał. Na zamek-bota
## (start_attack) nie idą: tam jest jeden start z drogi.
func put_sides(d: Dictionary) -> void:
	if side >= 0:
		d["side"] = side
	if side2 >= 0:
		d["side2"] = side2


## Czy oddział `squad` z fali `wave` (od 1) wchodzi z drugiego startu (ADR 0171): fale 1 i 3 z pierwszego, 2 i 4
## z drugiego. W starym ataku (rozkazy z `second`) decyduje rozkaz oddziału.
func enters_second(squad: int, wave: int) -> bool:
	if side2 < 0:
		return false
	if orders.any(func(o: Order) -> bool: return o.second):
		var own := order_for(squad)
		return own != null and own.second
	return wave % 2 == 0


## Zdejmuje przydział oddziałów do obozów ze starego zapisu planu, żeby o obozie decydowała fala (ADR 0171).
func clear_squad_camps() -> void:
	for o in orders:
		o.second = false


## Strona startu z serwera (#601): brak pola (null) to -1 (domyślna), liczba 0..3 to strona, a coś innego -2.
static func side_from(raw: Variant) -> int:
	if raw == null:
		return -1
	var n := _int_in(raw, 0, AttackSide.NAMES.size() - 1) if not raw is bool else -1
	return n if n >= 0 else -2


## Plan z serwera (#29): rozkazy zapisane przy zatwierdzeniu, które przyszły z klienta atakującego, więc
## sprawdzone jak w `private.check_plan`: tablica 1..`squads` rozkazów, oddziały 1..`squads` bez powtórek,
## osłona i start po oddziale tylko w tej samej fali (`waves` z wave_list, ADR 0176; bez nich cała armia to jedna fala),
## liczby całkowite w zakresach gry, bez obcych kluczy. Null, gdy coś się nie zgadza (bez wyjątków
## i bez częściowego planu: powtórka z innego planu wyglądałaby inaczej niż bitwa atakującego).
## `side_raw`: strona startu zapisana na serwerze (#601, side_from), osobno od rozkazów; `side2_raw` to drugi
## start (#834, tak samo). Rozkaz z `second` bez drugiego startu albo drugi start równy pierwszemu to zły plan.
static func from_server(raw: Variant, squads: int, side_raw: Variant = null, side2_raw: Variant = null,
		waves: Array[int] = []) -> AttackPlan:
	if not raw is Array or (raw as Array).is_empty() or (raw as Array).size() > squads:
		return null
	var p := AttackPlan.new()
	p.side = side_from(side_raw)
	p.side2 = side_from(side2_raw)
	if p.side < -1 or p.side2 < -1 or (p.side2 >= 0 and p.side2 == p.side):
		return null
	for e: Variant in raw as Array:
		if not e is Dictionary:
			return null
		var d := e as Dictionary
		for k: Variant in d.keys():
			if not ORDER_KEYS.has(str(k)) and str(k) != SECOND_KEY:
				return null
		var squad := _int_in(d.get("squad"), 1, squads)
		var m := _int_in(d.get("manoeuvre"), 0, MANOEUVRE_NAMES.size() - 1)
		var start_kind := _int_in(d.get("start"), 0, Start.size() - 1)
		var start_value := _int_in(d.get("start_value"), 0, START_VALUE_MAX)
		var retreat := _int_in(d.get("retreat"), 0, RETREAT_MAX)
		var target := _cell(d.get("target"), true)
		var flank: Variant = d.get("flank_left")
		var wps: Variant = d.get("waypoints")
		var wave := wave_at(waves, squad) if not waves.is_empty() else 1
		if squad < 0 or wave == 0:
			return null
		var span := wave_span(waves, wave) if not waves.is_empty() else Vector2i(1, squads)
		var escort := _int_in(d.get("escort"), span.x, span.y) if d.has("escort") else 0
		# ręczny postój (#730): kratka na mapie i tylko przy Ostrzale
		var hold := _cell(d.get("hold"), false) if d.has("hold") else NO_TARGET
		if d.has("hold") and (hold.x < 0 or m != Manoeuvre.RANGED):
			return null
		# drugi start (#834): tylko `true` i tylko w planie z drugim startem
		if d.has(SECOND_KEY) and (not d.get(SECOND_KEY) is bool or not d.get(SECOND_KEY) or p.side2 < 0):
			return null
		var waits := start_kind == Start.AFTER_SQUAD and (start_value < span.x or start_value > span.y)
		if m < 0 or start_kind < 0 or start_value < 0 or retreat < 0 or escort < 0 or target.x < -1 \
				or waits or not flank is bool or not wps is Array or (wps as Array).size() > MAX_WAYPOINTS \
				or p.order_for(squad) != null:
			return null
		var o := p.add(squad, m, target)
		for w: Variant in wps as Array:
			var c := _cell(w, false)
			if c.x < 0:
				return null
			o.waypoints.append(c)
		o.start = start_kind
		o.start_value = start_value
		o.retreat_percent = retreat
		o.flank_left = flank as bool
		o.escort = escort
		o.hold = hold
		o.second = d.has(SECOND_KEY)
	return p


## Liczba całkowita z JSON (int albo float bez części ułamkowej) w [lo, hi] (lo ≥ 0), inaczej -1.
static func _int_in(v: Variant, lo: int, hi: int) -> int:
	if not _is_int(v):
		return -1
	var n := int(v)
	return n if n >= lo and n <= hi else -1


static func _is_int(v: Variant) -> bool:
	return v is int or (v is float and float(v) == floorf(float(v)))


## Kratka [x, y] na mapie; z `allow_none` także NO_TARGET (obie współrzędne -1). Zła kratka: (-2, -2).
static func _cell(v: Variant, allow_none: bool) -> Vector2i:
	var bad := Vector2i(-2, -2)
	if not v is Array or (v as Array).size() != 2:
		return bad
	var a := v as Array
	if not _is_int(a[0]) or not _is_int(a[1]):
		return bad
	var c := Vector2i(int(a[0]), int(a[1]))
	if allow_none and c == NO_TARGET:
		return c
	if c.x < 0 or c.y < 0 or c.x > CELL_MAX or c.y > CELL_MAX:
		return bad
	return c


## Plan z danych zapisu (JSON daje liczby jako float, więc wszystko idzie przez int()).
static func _saved_waves(raw: Variant) -> Array[int]:
	var out: Array[int] = []
	if raw is Array:
		for v: Variant in raw as Array:
			var n := _int_in(v, 1, MAX_SQUADS * BattleConfig.ATTACK_WAVES)
			if n < 1:
				return [] as Array[int]
			out.append(n)
	return out


## Plan sprzed pasa dookoła zamku (#1364, bez MAP_KEY) przesuwa się razem z terenem, więc cele i trasa zostają na miejscu.
static func from_dict(d: Dictionary) -> AttackPlan:
	var p := AttackPlan.new()
	var old_map := not d.has(MAP_KEY)
	p.side2 = maxi(-1, side_from(d.get("side2")))
	p.waves = _saved_waves(d.get("waves"))
	var aides: Variant = d.get("helpers")
	for v: Variant in aides as Array if aides is Array else []:
		var squad := _int_in(v, 1, BattleConfig.ATTACK_WAVES * MAX_WAVE_ENTRIES)
		if squad > 0 and not p.helpers.has(squad):
			p.helpers.append(squad)
	for e: Variant in d.get("orders", []) as Array:
		if not e is Dictionary:
			continue
		var od := e as Dictionary
		var t: Array = od.get("target", [-1, -1])
		var o := p.add(int(od.get("squad", 1)), int(od.get("manoeuvre", 0)), _saved_cell(t, old_map))
		for w: Variant in od.get("waypoints", []) as Array:
			o.waypoints.append(_saved_cell(w as Array, old_map))
		o.start = int(od.get("start", 0))
		o.start_value = int(od.get("start_value", 0))
		o.retreat_percent = int(od.get("retreat", 0))
		o.flank_left = bool(od.get("flank_left", true))
		o.escort = int(od.get("escort", 0))
		o.second = od.get(SECOND_KEY) is bool and od.get(SECOND_KEY)
		var h: Variant = od.get("hold")
		if o.manoeuvre == Manoeuvre.RANGED and h is Array and (h as Array).size() == 2:
			o.hold = _saved_cell(h as Array, old_map)
	return p


static func _saved_cell(a: Array, old_map: bool) -> Vector2i:
	var c := Vector2i(int(a[0]), int(a[1]))
	return TerrainMap.from_save(c) if old_map else c
