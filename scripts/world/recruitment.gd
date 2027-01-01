class_name Recruitment
extends RefCounted
## Rekrutacja (#89): armia w oddziałach i kolejki szkolenia w budynkach rekrutacji.
##
## Oddział ma jeden rodzaj jednostek i najwyżej RecruitmentConfig.squad_size jednostek. Gracz
## szkoli do istniejącego oddziału tego rodzaju (gdy ma wolne miejsce) albo do nowego. Cała armia
## ma globalny limit, czyli tyle, ile zamek może teraz utrzymać (Dwór i Koszary); limit i miejsca
## w oddziale liczą też jednostki w szkoleniu, więc nic nie wyjdzie ponad limit po wyszkoleniu.
##
## Niezależnie od liczby miejsc armia ma limit utrzymania (#214): każda jednostka zajmuje
## UnitTypes.upkeep() żywności na godzinę, a suma (wyszkoleni i szkoleni, także garnizon, bo to ta
## sama armia) nie może przekroczyć produkcji żywności zamku. Wyszkolona armia je: jej utrzymanie
## (army_upkeep) schodzi z produkcji żywności (Economy.net_rates). Gdy produkcja spadnie poniżej
## utrzymania (rozbiórka Rybaka), nikogo nowego nie da się szkolić, zapas żywności maleje, a gdy się
## skończy, co RecruitmentConfig.DESERT_MS głodu odchodzi jedna jednostka (starve), aż armia
## zmieści się w produkcji.
##
## Każdy budynek szkoli po kolei jednostki ze swojej kolejki; kolejka mieści tyle, ile
## RecruitmentConfig.training_slots() dla poziomu budynku, a poziom przyspiesza szkolenie.
## Koszt (surowce i towary) schodzi przy zleceniu; bez towaru szkolenie nie rusza. Szkolenie
## kończy się w czasie zegarowym, także offline.
##
## Szkolić można z ekranu budynku (konkretny budynek) albo z globalnego ekranu Wojsko:
## wtedy start_any() wybiera budynek danego rodzaju z najkrótszą kolejką.

enum Result { OK, NO_BUILDING, NEEDS_TECH, WRONG_AGE, QUEUE_FULL, ARMY_FULL, NO_RESOURCES, NO_GOODS,
		SQUAD_FULL, WRONG_SQUAD, ERA_PASSED, NO_UPKEEP, NOT_UNLOCKED, NOTHING_TO_MERGE, LOSSES_PENDING,
		TENTS_FULL, NOTHING_TO_SPLIT, NOTHING_TO_DISBAND }

const MESSAGES: Array[String] = ["", "Brak budynku do szkolenia", "Najpierw zbadaj technologię",
		"Wymaga późniejszej epoki", "Kolejka szkolenia pełna", "Limit armii pełny: dotknij „♞ … (?)”", "Brak surowców",
		"Brak towarów", "Oddział pełny", "W oddziale jest inny rodzaj jednostek", "Tylko w epoce I",
		"Za mało żywności na utrzymanie: dotknij „♞ … (?)”", "Jednostka dziedzictwa: zdobądź ją w sezonie",
		"Brak oddziałów do połączenia", "Najpierw serwer rozliczy straty ataku", "Najwyżej 3 namioty w zamku",
		"Brak oddziału do podziału", "Najpierw wybierz oddział do rozwiązania"]

## Id „nowego oddziału” przy zleceniu szkolenia.
const NEW_SQUAD := 0
## Najwyższy licznik rozwiązanych jednostek rodzaju (`disbanded`); ten sam limit ma `private.army_with_disbanded` na serwerze.
const DISBANDED_MAX := 1000000000


class Squad:
	extends RefCounted
	var id := 0
	var unit := 0
	## Wyszkolone jednostki w oddziale (bez tych w szkoleniu).
	var count := 0


class Order:
	extends RefCounted
	var unit := 0
	var building_id := 0
	## Oddział, do którego trafi jednostka po wyszkoleniu.
	var squad_id := 0
	var duration_ms := 0
	## Początek szkolenia albo -1, gdy czeka w kolejce budynku.
	var start_ms := -1

	func finish_ms() -> int:
		return start_ms + duration_ms


## Oddziały w kolejności założenia.
var squads: Array[Squad] = []
## Polegli z ataków, których straty odejmie serwer (#427, ADR 0019): {attack, squad, unit, n, at_ms}. Gra odjęła
## ich już z oddziałów, ale do serwera idą jeszcze w oddziale (server_data), dopóki zapis zamku ich nie rozliczy.
var held: Array[Dictionary] = []
## Zlecenia w kolejności złożenia; pierwsze zlecenie każdego budynku jest w szkoleniu.
var orders: Array[Order] = []
## Budynek i oddział z ostatniego udanego zlecenia.
var last_building := 0
var last_squad := 0
var _next_squad := 1
## Władca sezonowy gracza (#872, Rulers.innate_id): Wojewoda skraca szkolenie i podnosi utrzymanie armii, a dwaj
## władcy testerów szkolenie wydłużają. Ustawia go main z profilu; nie trafia do zapisu.
var ruler := ""
## Odblokowane jednostki dziedzictwa (#817): bez wpisu Donżon ich nie szkoli. Ustawia je main z serwera; nie trafia
## do zapisu.
var legacy := LegacyUnits.new()
## Machiny nieopłacone w ostatniej dobie utrzymania (#535, ADR 0146), {rodzaj: sztuki} z odpowiedzi serwera
## (SiegeUpkeep.parse_unpaid). Nie idą do ataku; liczą się najpierw jako machiny z garnizonu. Zostaje w zapisie
## lokalnym (bitwa z botem bez sieci), ale nie idzie do `castles.data` (server_data).
var siege_unpaid: Dictionary = {}
## Ile jednostek rodzaju gracz rozwiązał od początku zamku (disband, ADR 0253): {rodzaj: liczba}. Tylko rośnie.
var disbanded: Dictionary = {}
## Do kiedy trwa premia za zaopatrzenie armii (#1376, ArmySupply), w czasie telefonu; liczona z `castles.supply_left_ms`.
## Tylko w zapisie na telefonie, jak siege_unpaid.
var supplied_until_ms := 0


## Zakłada oddział z `count` wyszkolonymi jednostkami i zwraca jego id.
func add_squad(unit: int, count: int = 0) -> int:
	var s := Squad.new()
	s.id = _next_squad
	_next_squad += 1
	s.unit = unit
	s.count = clampi(count, 0, RecruitmentConfig.squad_size(unit))
	squads.append(s)
	return s.id


func squad(id: int) -> Squad:
	for s in squads:
		if s.id == id:
			return s
	return null


## Oddziały jednego rodzaju w kolejności założenia.
func squads_of(unit: int) -> Array[Squad]:
	var out: Array[Squad] = []
	for s in squads:
		if s.unit == unit:
			out.append(s)
	return out


## Ile jednostek czeka albo szkoli się do oddziału `id`.
func pending_for(id: int) -> int:
	var n := 0
	for o in orders:
		if o.squad_id == id:
			n += 1
	return n


## Wolne miejsca w oddziale (z jednostkami w szkoleniu).
func free_in_squad(id: int) -> int:
	var s := squad(id)
	if s == null:
		return 0
	# polegli czekający na serwer (#427) wciąż zajmują miejsce w oddziale na serwerze
	return maxi(0, RecruitmentConfig.squad_size(s.unit) - s.count - pending_for(id) - held_for(id))


## Pierwszy oddział rodzaju `unit` z wolnym miejscem albo NEW_SQUAD.
func default_squad(unit: int) -> int:
	for s in squads_of(unit):
		if free_in_squad(s.id) > 0:
			return s.id
	return NEW_SQUAD


## Miejsca zajęte w oddziale: wyszkoleni i szkoleni. Poległych czekających na serwer (`held`) nie ma, bo wtedy
## nic się nie łączy (merge).
func _used_in_squad(s: Squad) -> int:
	return s.count + pending_for(s.id)


## Pary [oddział, do którego dołącza] łączenia oddziałów rodzaju `unit` (merge). Każdy oddział w kolejności założenia
## dołącza w całości do najwcześniejszego wcześniejszego oddziału, w którym się zmieści (razem najwyżej
## RecruitmentConfig.squad_size miejsc); oddziałów się nie dzieli. Oddziały z `apart` (garnizon Dworu, #81) łączą się
## tylko między sobą, a reszta tylko z resztą, więc garnizon nie rośnie ponad Dwór.
func _merge_pairs(unit: int, apart: Array[int]) -> Array:
	var pairs: Array = []
	var kept: Array[Squad] = []
	var used := {}
	for s in squads_of(unit):
		var into: Squad = null
		for k in kept:
			if apart.has(k.id) == apart.has(s.id) and int(used[k.id]) + _used_in_squad(s) <= RecruitmentConfig.squad_size(unit):
				into = k
				break
		if into == null:
			kept.append(s)
			used[s.id] = _used_in_squad(s)
		else:
			used[into.id] = int(used[into.id]) + _used_in_squad(s)
			pairs.append([s, into])
	return pairs


## Czy oddziały rodzaju `unit` mają co łączyć (bez kosztu); Połącz pokazuje się tylko wtedy.
func can_merge(unit: int, apart: Array[int] = []) -> bool:
	return held.is_empty() and not _merge_pairs(unit, apart).is_empty()


## Koszt łączenia oddziałów rodzaju `unit` w surowcach (Economy.spend): RecruitmentConfig.MERGE_FOOD żywności za
## każdy wchłonięty oddział.
func merge_cost(unit: int, apart: Array[int] = []) -> Array[int]:
	var cost: Array[int] = []
	cost.resize(EconomyConfig.count())
	cost[EconomyConfig.Res.FOOD] = RecruitmentConfig.MERGE_FOOD * _merge_pairs(unit, apart).size()
	return cost


## Łączy oddziały rodzaju `unit`, które razem mieszczą się w RecruitmentConfig.squad_size (_merge_pairs). Jednostki
## i zlecenia szkolenia przechodzą do oddziału, który zostaje, a żywność (merge_cost) schodzi z `economy`; liczba
## jednostek w armii się nie zmienia, więc serwer (liczy armię po rodzajach) widzi ten sam stan. Póki serwer nie odjął strat ataku (`held`), nic się nie łączy:
## odejmuje je po id oddziału, a wchłonięty oddział by zniknął i rozliczenie nie trafiłoby tam, gdzie gra trzyma poległych.
func merge(unit: int, economy: Economy, apart: Array[int] = []) -> Result:
	if not held.is_empty():
		return Result.LOSSES_PENDING
	var pairs := _merge_pairs(unit, apart)
	if pairs.is_empty():
		return Result.NOTHING_TO_MERGE
	if not economy.spend(merge_cost(unit, apart)):
		return Result.NO_RESOURCES
	for pair: Array in pairs:
		var from := pair[0] as Squad
		var into := pair[1] as Squad
		into.count += from.count
		for o in orders:
			if o.squad_id == from.id:
				o.squad_id = into.id
		if last_squad == from.id:
			last_squad = into.id
		squads.erase(from)
	return Result.OK


## Oddział rodzaju `unit` do podziału na pół (split, #1299): `preferred`, gdy to oddział tego rodzaju z co najmniej
## 2 wyszkolonymi jednostkami, a inaczej największy taki oddział (przy remisie najwcześniejszy); null, gdy nie ma.
func split_target(unit: int, preferred: int = NEW_SQUAD) -> Squad:
	var p := squad(preferred)
	if p != null and p.unit == unit and p.count >= 2:
		return p
	var best: Squad = null
	for s in squads_of(unit):
		if s.count >= 2 and (best == null or s.count > best.count):
			best = s
	return best


## Czy oddział rodzaju `unit` da się podzielić; Podziel pokazuje się tylko wtedy.
func can_split(unit: int, preferred: int = NEW_SQUAD) -> bool:
	return held.is_empty() and split_target(unit, preferred) != null


## Dzieli oddział split_target(unit, preferred) na pół, za darmo (#1299): połowa wyszkolonych (w dół) przechodzi do
## nowego oddziału na końcu listy, z nowym id i bez rozkazów obrony, jak świeżo wyszkolony. Oddział źródłowy zachowuje
## id, rozkazy i zlecenia szkolenia. Liczba jednostek każdego rodzaju się nie zmienia, więc serwer (liczy armię po
## rodzajach) widzi ten sam stan. Jak przy merge: póki serwer nie odjął strat ataku (`held`), nic się nie dzieli.
func split(unit: int, preferred: int = NEW_SQUAD) -> Result:
	if not held.is_empty():
		return Result.LOSSES_PENDING
	var from := split_target(unit, preferred)
	if from == null:
		return Result.NOTHING_TO_SPLIT
	var moved := from.count / 2
	from.count -= moved
	add_squad(unit, moved)
	return Result.OK


## Wyszkolone oddziały jako lista [rodzaj, liczba] dla Battle.create_squads (#15), w kolejności
## tworzenia; puste oddziały i jednostki spoza armii (UnitTypes.SUPPORT) pomija, a także oddziały o id z `skip`
## (garnizon Dworu nie idzie do ataku, #81).
func battle_squads(skip: Array[int] = []) -> Array:
	var out: Array = []
	for s in squads:
		if s.count > 0 and not skip.has(s.id) and not UnitTypes.is_support(s.unit):
			out.append([s.unit, s.count])
	return out


## Id oddziałów z battle_squads(skip), w tej samej kolejności (oddział bitwy i → battle_ids()[i]).
func battle_ids(skip: Array[int] = []) -> Array[int]:
	var out: Array[int] = []
	for s in squads:
		if s.count > 0 and not skip.has(s.id) and not UnitTypes.is_support(s.unit):
			out.append(s.id)
	return out


## Czy rodzaj `unit` ma oddział z wyszkolonymi jednostkami, który da się rozwiązać; Rozwiąż pokazuje się tylko wtedy.
func can_disband(unit: int) -> bool:
	return held.is_empty() and squads_of(unit).any(func(s: Squad) -> bool: return s.count > 0)


## Rozwiązuje oddział `id` (ADR 0253): wyszkolone jednostki odchodzą na zawsze, bez zwrotu kosztu. Jednostki w szkoleniu
## zostają w kolejce i trafią do tego oddziału; bez nich oddział znika. Ilu odeszło, zapamiętuje `disbanded`: serwer liczy
## koszt, czas i towary szkolenia ze wzrostu armii, więc bez tego szkolenie w miejsce rozwiązanych wyglądałoby na ukryty
## wydatek (L5). Jak przy merge: póki serwer nie odjął strat ataku (`held`), nic się nie rozwiązuje.
func disband(id: int) -> Result:
	if not held.is_empty():
		return Result.LOSSES_PENDING
	var s := squad(id)
	if s == null or s.count <= 0 or UnitTypes.is_support(s.unit):
		return Result.NOTHING_TO_DISBAND
	disbanded[s.unit] = mini(int(disbanded.get(s.unit, 0)) + s.count, DISBANDED_MAX)
	s.count = 0
	_drop_empty_squads()
	return Result.OK


## Oddziały ataku (#648): battle_squads(skip) bez jednostek spoza ataku (UnitTypes.in_attack, zwiad).
## `skip` to garnizon Dworu (#81). Kolejność i id jak w attack_ids(skip).
func attack_squads(skip: Array[int] = []) -> Array:
	var out: Array = []
	for s in _context_squads(skip, true):
		out.append([s.unit, s.count])
	return out


## Id oddziałów z attack_squads(skip), w tej samej kolejności.
func attack_ids(skip: Array[int] = []) -> Array[int]:
	var out: Array[int] = []
	for s in _context_squads(skip, true):
		out.append(s.id)
	return out


## Oddziały obrony (#648): battle_squads() bez jednostek, które nie bronią zamku (UnitTypes.in_defense).
## Tę listę dostaje ekran Obrona, fala PvE i obrona w ataku PvP, także na serwerze (weryfikator).
func defense_squads() -> Array:
	var out: Array = []
	for s in _context_squads([], false):
		out.append([s.unit, s.count])
	return out


## Id oddziałów z defense_squads(), w tej samej kolejności.
func defense_ids() -> Array[int]:
	var out: Array[int] = []
	for s in _context_squads([], false):
		out.append(s.id)
	return out


func _context_squads(skip: Array[int], attack: bool) -> Array[Squad]:
	var out: Array[Squad] = []
	for s in squads:
		if s.count <= 0 or skip.has(s.id):
			continue
		if UnitTypes.in_attack(s.unit) if attack else UnitTypes.in_defense(s.unit):
			out.append(s)
	return out


## Straty po bitwie (#164): oddział `ids[i]` zostaje z `alive[i]` jednostkami. Polegli znikają
## z armii razem ze swoim wyposażeniem (Jeździec z koniem), ocalali zostają w oddziale ze swoim.
## Pusty oddział bez nikogo w szkoleniu znika. Zwraca, ilu poległo.
func apply_losses(ids: Array[int], alive: Array[int]) -> int:
	var fallen := 0
	for i in mini(ids.size(), alive.size()):
		var s := squad(ids[i])
		if s == null:
			continue
		var left := clampi(alive[i], 0, s.count)
		fallen += s.count - left
		s.count = left
	_drop_empty_squads()
	return fallen


## Id oddziałów zamku z `ids` bez powtórzeń: pomocnicy (#1343) z jednego oddziału to w bitwie osobne wpisy armii.
static func distinct(ids: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for id in ids:
		if not out.has(id):
			out.append(id)
	return out


## Ocalali każdego oddziału z distinct(ids) po ataku (#1343): `alive` jego wpisów armii razem i ci, którzy zostali w zamku
## albo doszli w trakcie bitwy (jak with_trained). `army` to skład [rodzaj, liczba] ze startu, wpis po wpisie jak `ids`.
func left_by_squad(ids: Array[int], army: Array, alive: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for id in distinct(ids):
		var sent := 0
		var back := 0
		for i in mini(ids.size(), mini(army.size(), alive.size())):
			if ids[i] == id:
				sent += int((army[i] as Array)[1])
				back += alive[i]
		var s := squad(id)
		out.append(back + (maxi(0, s.count - sent) if s != null else 0))
	return out


## Ocalali `alive` powiększeni o jednostki, które doszły do oddziałów `ids` po starcie bitwy (szkolenie skończone
## w jej trakcie). `army` to skład [rodzaj, liczba] ze startu: kto nie walczył, nie liczy się do poległych.
func with_trained(ids: Array[int], army: Array, alive: Array[int]) -> Array[int]:
	var out: Array[int] = alive.duplicate()
	for i in mini(ids.size(), mini(army.size(), alive.size())):
		var s := squad(ids[i])
		if s != null:
			out[i] += maxi(0, s.count - int((army[i] as Array)[1]))
	return out


## Czy oddziały `ids` dalej mają skład `army` ([rodzaj, liczba]); dochodzące po szkoleniu jednostki nie przeszkadzają.
func still_has(ids: Array[int], army: Array) -> bool:
	if ids.size() != army.size():
		return false
	var used := {}
	for i in ids.size():
		var e := army[i] as Array
		var s := squad(ids[i])
		used[ids[i]] = int(used.get(ids[i], 0)) + int(e[1])
		if s == null or s.unit != int(e[0]) or s.count < int(used[ids[i]]):
			return false
	return true


## Ranni po bitwie (#108, ADR 0058): ocalali `alive` (jak dla apply_losses) powiększeni w każdym oddziale
## o rannych, którzy wracają, czyli wounded_back(polegli oddziału, `percent`). Liczy się przed stratami, bo
## potrzebuje liczebności oddziałów z chwili bitwy. Nieznany oddział zostaje bez zmian. Zwiad tego nie woła.
func with_wounded(ids: Array[int], alive: Array[int], percent: int) -> Array[int]:
	var out: Array[int] = alive.duplicate()
	for i in mini(ids.size(), alive.size()):
		var s := squad(ids[i])
		if s == null:
			continue
		var left := clampi(alive[i], 0, s.count)
		out[i] = left + wounded_back(s.count - left, percent)
	return out


## Ilu ludzi (#862) zginie, gdy oddział `ids[i]` zostanie z `alive[i]` jednostkami, jak w apply_losses. Liczy się
## przed stratami, bo potrzebuje rodzajów oddziałów; nieznany oddział nic nie daje.
func men_lost(ids: Array[int], alive: Array[int]) -> int:
	var n := 0
	for i in mini(ids.size(), alive.size()):
		var s := squad(ids[i])
		if s != null:
			n += RecruitmentConfig.men(s.unit, s.count - clampi(alive[i], 0, s.count))
	return n


## Polegli i ranni w ludziach (x, y) z samego składu ataku: `ids[i]` to oddział, `army[i]` jego wpis [rodzaj, liczba],
## a `alive[i]` ocaleli z serwera (ADR 0251). Bez stanu armii, bo serwer mógł już odjąć poległych. Ranni liczą się
## osobno w każdym oddziale, jak na serwerze.
static func losses_of(ids: Array[int], army: Array, alive: Array[int], percent: int) -> Vector2i:
	var out := Vector2i.ZERO
	for id in distinct(ids):
		var lost := 0
		var unit := 0
		for i in mini(ids.size(), army.size()):
			if ids[i] == id:
				unit = int((army[i] as Array)[0])
				var sent := int((army[i] as Array)[1])
				lost += sent - clampi(alive[i] if i < alive.size() else 0, 0, sent)
		var back := wounded_back(lost, percent)
		out += Vector2i(RecruitmentConfig.men(unit, lost - back), RecruitmentConfig.men(unit, back))
	return out


## Ilu ludzi z rannych wraca (#862): różnica między ocalałymi po leczeniu (`healed`) a z bitwy (`alive`)
## w oddziałach `ids`, według rodzaju oddziału (jak returned, ale w ludziach).
func men_returned(ids: Array[int], alive: Array[int], healed: Array[int]) -> int:
	var n := 0
	for i in mini(ids.size(), mini(alive.size(), healed.size())):
		var s := squad(ids[i])
		if s != null:
			n += RecruitmentConfig.men(s.unit, healed[i] - alive[i])
	return n


## Ilu z `fallen` poległych w jednym oddziale wraca po bitwie przy `percent` (zaokrąglone w dół, jak serwer).
static func wounded_back(fallen: int, percent: int) -> int:
	@warning_ignore("integer_division")
	return maxi(0, fallen) * clampi(percent, 0, 100) / 100


## Straty po bitwie, które odejmie serwer (#427, ADR 0019): jak apply_losses, a polegli czekają w `held`
## na rozliczenie z odpowiedzi na zapis zamku (settle_losses). Zwraca, ilu poległo.
func apply_losses_held(attack_id: String, ids: Array[int], alive: Array[int], now_ms: int) -> int:
	for i in mini(ids.size(), alive.size()):
		var s := squad(ids[i])
		if s == null:
			continue
		var n := s.count - clampi(alive[i], 0, s.count)
		if n > 0:
			held.append({"attack": attack_id, "squad": s.id, "unit": s.unit, "n": n, "at_ms": now_ms})
	return apply_losses(ids, alive)


## Rozliczenie strat z serwera (`castles.army_applied`): [[id ataku, oddział, odjęci], ...]. Polegli, których
## gra trzyma w `held`, już zniknęli z oddziału; resztę (np. po przywróceniu zamku z serwera albo po bitwie
## przerwanej zamknięciem gry) gra odejmuje teraz.
func settle_losses(applied: Array) -> void:
	for entry: Variant in applied:
		var e := entry as Array
		if e == null or e.size() < 3:
			continue
		var id := int(e[1])
		var n := maxi(0, int(e[2]))
		var k := _held_index(str(e[0]), id)
		if k >= 0:
			n -= int(held[k]["n"])
			held.remove_at(k)
		var s := squad(id)
		if n > 0 and s != null:
			s.count = maxi(0, s.count - n)
	_drop_empty_squads()


## Polegli czekający na serwer w oddziale `id`.
func held_for(id: int) -> int:
	var n := 0
	for h in held:
		if int(h["squad"]) == id:
			n += int(h["n"])
	return n


## Zapomina poległych czekających dłużej niż HELD_TTL_MS (serwer ich nie rozliczył, np. bez skutków ataku) i zwraca,
## czy coś zapomniał. Woła to tylko odpowiedź na udany zapis zamku (main._on_army_applied), po jej rozliczeniu: wtedy
## serwer odjął już wszystko, co czekało w `castle_army_pending`. Zapomniani przy wczytaniu gry, przed zapisem, nie
## wróciliby do oddziału w server_data, a serwer odjąłby ich drugi raz (ADR 0161).
func expire_held(now_ms: int) -> bool:
	var before := held.size()
	for h in held.duplicate():
		if int(h["at_ms"]) < now_ms - RecruitmentConfig.HELD_TTL_MS:
			held.erase(h)
	return held.size() != before


## Zapis armii do `castles.data` (#427): polegli czekający na serwer wracają do swoich oddziałów (także
## oddziałów, które gra już usunęła), bo odejmuje ich dopiero serwer; listy `held` serwer nie dostaje.
static func server_data(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true)
	var raw: Variant = out.get("held", [])
	out.erase("held")
	# nieopłacone machiny (#535) pisze tylko serwer, w osobnej kolumnie
	out.erase("siege_unpaid")
	# koniec premii za zaopatrzenie (#1376) też zna serwer
	out.erase("supplied_until_ms")
	if not raw is Array or (raw as Array).is_empty() or not out.get("squads") is Array:
		return out
	var squad_list := out["squads"] as Array
	for entry: Variant in raw as Array:
		var e := entry as Array
		if e == null or e.size() < 4:
			continue
		var id := int(e[1])
		var found := false
		for s: Variant in squad_list:
			var row := s as Array
			if row != null and row.size() >= 3 and int(row[0]) == id:
				row[2] = mini(int(row[2]) + int(e[3]), RecruitmentConfig.squad_size(int(row[1])))
				found = true
				break
		if not found:
			squad_list.append([id, int(e[2]), mini(int(e[3]), RecruitmentConfig.squad_size(int(e[2])))])
	return out


func _held_index(attack_id: String, id: int) -> int:
	for k in held.size():
		if str(held[k]["attack"]) == attack_id and int(held[k]["squad"]) == id:
			return k
	return -1


## Ile machin rodzaju `unit` może iść do ataku po utrzymaniu w złocie (#535): wszystkie wyszkolone minus nieopłacone
## (serwer liczy tak samo w `private.attacks_siege_unpaid`). Bez opłaty z garnizonu, który i tak nie atakuje.
func siege_attack_cap(unit: int) -> int:
	return maxi(0, army_of(unit) - int(siege_unpaid.get(unit, 0)))


## Wyszkolone jednostki rodzaju `unit` we wszystkich oddziałach.
func army_of(unit: int) -> int:
	var n := 0
	for s in squads_of(unit):
		n += s.count
	return n


## Miejsca zajęte przez wyszkoloną armię, bez jednostek spoza armii (UnitTypes.SUPPORT, #642).
func army_size() -> int:
	var n := 0
	for s in squads:
		if not UnitTypes.is_support(s.unit):
			n += s.count
	return n


## Miejsca zajęte przez żołnierzy w szkoleniu, też bez jednostek spoza armii.
func training_size() -> int:
	var n := 0
	for o in orders:
		if not UnitTypes.is_support(o.unit):
			n += 1
	return n


## Oddział namiotów medyka (#642) z co najmniej jednym wyszkolonym albo 0.
func tent_squad() -> int:
	for s in squads_of(UnitTypes.Unit.MEDIC_TENT):
		if s.count > 0:
			return s.id
	return 0


## Przegrany atak zabiera namiot, który z nim pojechał (#642). Z `server` (atak `attack_id` na serwerze) strata czeka
## w `held` na rozliczenie, jak polegli.
func lose_tent(server: bool, attack_id: String, now_ms: int) -> void:
	var id := tent_squad()
	if id == 0:
		return
	var ids: Array[int] = [id]
	var left: Array[int] = [squad(id).count - 1]
	if server and not attack_id.is_empty():
		apply_losses_held(attack_id, ids, left, now_ms)
	else:
		apply_losses(ids, left)


## Przegrany atak zabiera wszystkie wozy, które z nim pojechały (#1377): po kolei z oddziałów wozów w kolejności zamku,
## tak samo jak serwer (`private.castle_army_losses`). Z `server` strata czeka w `held`, jak w lose_tent.
func lose_wagons(n: int, server: bool, attack_id: String, now_ms: int) -> void:
	var ids: Array[int] = []
	var left: Array[int] = []
	var rest := n
	for s in squads_of(UnitTypes.Unit.WAGON):
		var gone := clampi(rest, 0, s.count)
		if gone > 0:
			ids.append(s.id)
			left.append(s.count - gone)
			rest -= gone
	if server and not attack_id.is_empty():
		apply_losses_held(attack_id, ids, left, now_ms)
	else:
		apply_losses(ids, left)


## Namioty medyka w zamku (#642): wyszkolone, szkolone i stracone, których serwer jeszcze nie odjął (`held`).
func tents_total() -> int:
	var n := army_of(UnitTypes.Unit.MEDIC_TENT) + in_training(UnitTypes.Unit.MEDIC_TENT)
	for h in held:
		if int(h["unit"]) == UnitTypes.Unit.MEDIC_TENT:
			n += int(h["n"])
	return n


## Ilu ludzi jednostki `unit` jest w armii (#862, RecruitmentConfig.men_per_unit).
func men_of(unit: int) -> int:
	return RecruitmentConfig.men(unit, army_of(unit))


## Ilu ludzi jest w wyszkolonej armii (#862).
func army_men() -> int:
	var n := 0
	for s in squads:
		if not UnitTypes.is_support(s.unit):
			n += RecruitmentConfig.men(s.unit, s.count)
	return n


## Ilu ludzi jest w szkoleniu (#862).
func training_men() -> int:
	var n := 0
	for o in orders:
		if not UnitTypes.is_support(o.unit):
			n += RecruitmentConfig.men_per_unit(o.unit)
	return n


## Globalny limit armii, czyli ile zamek może teraz utrzymać: Dwór i budynki klas (#81, #89, ADR 0168).
## Poziomy epoki II dokładają miejsca (RecruitmentConfig.manor_army, #262), tak jak liczy serwer.
static func army_limit(grid: BuildGrid) -> int:
	var limit := RecruitmentConfig.manor_army(grid.manor_level())
	for id: int in grid.buildings:
		var per_level := int(RecruitmentConfig.ARMY_PER_LEVEL.get(grid.kinds[id], 0))
		limit += per_level * Ages.bonus_level(grid.levels[id])
	return limit


## Miejsca w armii zajęte przez poległych, których serwer jeszcze nie odjął (`held`), też bez jednostek spoza armii.
func held_size() -> int:
	var n := 0
	for h in held:
		if not UnitTypes.is_support(int(h["unit"])):
			n += int(h["n"])
	return n


## Wolne miejsca w armii (z jednostkami w szkoleniu). Polegli czekający na serwer (#427) zajmują miejsca do
## rozliczenia: zapis zamku wysyła ich jeszcze w oddziałach (server_data), a serwer liczy z nimi limit armii.
func free_army(grid: BuildGrid) -> int:
	return maxi(0, army_limit(grid) - army_size() - training_size() - held_size())


## Utrzymanie armii w żywności na godzinę: wyszkoleni i szkoleni (#214).
func upkeep_used() -> int:
	var n := 0
	for s in squads:
		n += s.count * UnitTypes.upkeep(s.unit)
	for o in orders:
		n += UnitTypes.upkeep(o.unit)
	return Rulers.upkeep(n, ruler)


## Ile żywności na godzinę zjada wyszkolona armia (#214). Szkoleni jeszcze nie jedzą, ale liczą
## się do limitu (upkeep_used), żeby po wyszkoleniu armia wciąż mieściła się w produkcji.
func army_upkeep() -> int:
	var n := 0
	for s in squads:
		n += s.count * UnitTypes.upkeep(s.unit)
	return Rulers.upkeep(n, ruler)


## Dezercja z głodu (#214): za każde pełne RecruitmentConfig.DESERT_MS na zerze żywności
## (Economy.starved_ms) odchodzi jedna jedząca jednostka z najmłodszego oddziału, dopóki utrzymanie
## przekracza produkcję. Gdy armia mieści się już w produkcji, głód się zeruje. Wynik zależy tylko
## od czasu głodu, więc ten sam przy naliczaniu co klatkę i jednym skokiem po powrocie do gry.
## Jednostki spoza armii (UnitTypes.SUPPORT) jedzą, ale nie odchodzą. Zwraca rodzaje jednostek, które odeszły.
func starve(economy: Economy, grid: BuildGrid, research: Research) -> Array[int]:
	var gone: Array[int] = []
	var limit := upkeep_limit(grid, research)
	while economy.starved_ms >= RecruitmentConfig.DESERT_MS and army_upkeep() > limit:
		var s := _newest_eater()
		if s == null:
			break
		s.count -= 1
		gone.append(s.unit)
		economy.starved_ms -= RecruitmentConfig.DESERT_MS
	if army_upkeep() <= limit:
		economy.starved_ms = 0
	if not gone.is_empty():
		_drop_empty_squads()
	return gone


## Najmłodszy oddział z jedzącymi jednostkami albo null.
func _newest_eater() -> Squad:
	for i in range(squads.size() - 1, -1, -1):
		var s := squads[i]
		if s.count > 0 and UnitTypes.upkeep(s.unit) > 0 and not UnitTypes.is_support(s.unit):
			return s
	return null


## Limit utrzymania, czyli produkcja żywności na godzinę z premiami badań (#214).
static func upkeep_limit(grid: BuildGrid, research: Research) -> int:
	return Economy.rates(grid, research)[EconomyConfig.Res.FOOD]


## Armia ataku (oddziały [rodzaj, liczba]) w limicie miejsc i utrzymania zamku (#249): najdłuższy
## początek listy, którego jednostki mieszczą się w army_limit, a ich utrzymanie w upkeep_limit.
## Obcina całe oddziały od końca, bo oddział bitwy i to battle_ids()[i]. Te same limity sprawdza
## serwer przy starcie ataku (`public.begin_attack`, migracja `*_army_limits.sql`).
static func fit_attack(army: Array, grid: BuildGrid, research: Research) -> Array:
	var slots := army_limit(grid)
	var food := upkeep_limit(grid, research)
	var out: Array = []
	var units := 0
	var upkeep := 0
	for entry: Variant in army:
		var e := entry as Array
		units += int(e[1])
		upkeep += int(e[1]) * UnitTypes.upkeep(int(e[0]))
		if units > slots or Rulers.upkeep(upkeep, grid.ruler) > food:
			break
		out.append(e)
	return out


## Ile żywności na godzinę zostaje na nowe jednostki (0, gdy utrzymanie przekracza produkcję).
func free_upkeep(grid: BuildGrid, research: Research) -> int:
	return maxi(0, upkeep_limit(grid, research) - upkeep_used())


## Czy armia przekracza produkcję żywności (np. po rozbiórce Rybaka).
func over_upkeep(grid: BuildGrid, research: Research) -> bool:
	return upkeep_used() > upkeep_limit(grid, research)


## Zlecenia jednego budynku w kolejności szkolenia.
func queue_of(building_id: int) -> Array[Order]:
	var out: Array[Order] = []
	for o in orders:
		if o.building_id == building_id:
			out.append(o)
	return out


## Ile jednostek rodzaju `unit` jest w szkoleniu albo czeka.
func in_training(unit: int) -> int:
	var n := 0
	for o in orders:
		if o.unit == unit:
			n += 1
	return n


## Gotowe budynki, w których szkoli się jednostka `unit` (rosnąco po id), od poziomu UnitTypes.min_building_level.
static func buildings_for(unit: int, grid: BuildGrid) -> Array[int]:
	var out: Array[int] = []
	var kind := UnitTypes.building(unit)
	for id: int in grid.buildings:
		if grid.kinds[id] == kind and grid.levels[id] >= UnitTypes.min_building_level(unit):
			out.append(id)
	out.sort()
	return out


## Czy jednostkę można w ogóle szkolić (technologia, epoka, budynek), bez kosztu i limitów.
func availability(unit: int, grid: BuildGrid, research: Research, age: int) -> Result:
	if UnitTypes.is_legacy(unit) and not legacy.has(unit):
		return Result.NOT_UNLOCKED  # jednostka dziedzictwa tylko po odblokowaniu za sezon (#817)
	if UnitTypes.age(unit) > age:
		return Result.WRONG_AGE
	if UnitTypes.ERA_I_ONLY.has(unit) and age > 0:
		return Result.ERA_PASSED
	var tech := UnitTypes.required_tech(unit)
	if not tech.is_empty() and (research == null or not research.is_done(tech)):
		return Result.NEEDS_TECH
	if buildings_for(unit, grid).is_empty():
		return Result.NO_BUILDING
	# starsza jednostka z następcą (UnitTypes.EVOLUTIONS) zostaje do szkolenia (#663, ADR 0062)
	return Result.OK


## Brakujące towary dla jednej jednostki w zamku epoki `age`: towar → ile brakuje.
static func missing_goods(unit: int, goods: Goods, age: int = 0) -> Dictionary:
	var out := {}
	var cost := UnitTypes.goods_cost(unit, age)
	for good: int in cost:
		var lack := int(cost[good]) - goods.amounts[good]
		if lack > 0:
			out[good] = lack
	return out


## Szkoli jednostkę `unit` w budynku `building_id` do oddziału `squad_id` (NEW_SQUAD = nowy).
## Koszt schodzi od razu; nowy oddział powstaje przy zleceniu, żeby kolejne jednostki mogły
## do niego trafić jeszcze w trakcie szkolenia.
func start(unit: int, building_id: int, squad_id: int, grid: BuildGrid, economy: Economy, goods: Goods,
		research: Research, age: int, now_ms: int) -> Result:
	var checked := check(unit, building_id, squad_id, grid, economy, goods, research, age)
	if checked != Result.OK:
		return checked
	var res_cost := _resource_array(unit)
	var goods_cost := UnitTypes.goods_cost(unit, age)
	# koszt pobierany razem albo wcale: najpierw towary, a gdy surowce jednak nie wystarczą, towary wracają
	if not goods.take(goods_cost):
		return Result.NO_GOODS
	if not economy.spend(res_cost):
		for good: int in goods_cost:
			goods.amounts[good] += int(goods_cost[good])
		return Result.NO_RESOURCES
	if squad_id == NEW_SQUAD and UnitTypes.is_support(unit):
		squad_id = default_squad(unit)  # namioty stoją w jednym oddziale
	if squad_id == NEW_SQUAD:
		squad_id = add_squad(unit)
	var level := grid.levels[building_id]
	var o := Order.new()
	o.unit = unit
	o.building_id = building_id
	o.squad_id = squad_id
	o.duration_ms = ArmySupply.train_ms(Rulers.train_ms(
			RecruitmentConfig.supplied_ms(RecruitmentConfig.train_ms(unit, level), research), ruler),
			ArmySupply.active(goods, self, now_ms))
	o.start_ms = now_ms if queue_of(building_id).is_empty() else -1
	orders.append(o)
	last_building = building_id
	last_squad = squad_id
	return Result.OK


## Czy szkolenie przejdzie, bez zmiany stanu: te same warunki co start() (przycisk Szkol, #147).
func check(unit: int, building_id: int, squad_id: int, grid: BuildGrid, economy: Economy, goods: Goods,
		research: Research, age: int) -> Result:
	var available := availability(unit, grid, research, age)
	if available != Result.OK:
		return available
	if not buildings_for(unit, grid).has(building_id):
		return Result.NO_BUILDING
	if squad_id != NEW_SQUAD:
		var s := squad(squad_id)
		if s == null or s.unit != unit:
			return Result.WRONG_SQUAD
		if free_in_squad(squad_id) <= 0:
			return Result.SQUAD_FULL
	var level := grid.levels[building_id]
	if queue_of(building_id).size() >= RecruitmentConfig.training_slots(level):
		return Result.QUEUE_FULL
	if UnitTypes.is_support(unit):
		if tents_total() >= RecruitmentConfig.MAX_TENTS:
			return Result.TENTS_FULL
	elif free_army(grid) <= 0:
		# miejsca zwolnią się po rozliczeniu strat, więc to nie jest pełny limit
		return Result.LOSSES_PENDING if army_size() + training_size() < army_limit(grid) else Result.ARMY_FULL
	if UnitTypes.upkeep(unit) > free_upkeep(grid, research):
		return Result.NO_UPKEEP
	var res_cost := _resource_array(unit)
	if not economy.can_afford(res_cost):
		return Result.NO_RESOURCES
	if not missing_goods(unit, goods, age).is_empty():
		return Result.NO_GOODS
	return Result.OK


## Szkolenie z globalnego ekranu: budynek danego rodzaju z najkrótszą kolejką (przy remisie
## najniższe id, więc wybór jest powtarzalny).
func start_any(unit: int, squad_id: int, grid: BuildGrid, economy: Economy, goods: Goods, research: Research,
		age: int, now_ms: int) -> Result:
	var available := availability(unit, grid, research, age)
	if available != Result.OK:
		return available
	var best := free_building(unit, grid)
	if best == 0:
		return Result.QUEUE_FULL
	return start(unit, best, squad_id, grid, economy, goods, research, age, now_ms)


## check() dla globalnego ekranu: budynek wybiera się jak w start_any().
func check_any(unit: int, squad_id: int, grid: BuildGrid, economy: Economy, goods: Goods, research: Research,
		age: int) -> Result:
	var available := availability(unit, grid, research, age)
	if available != Result.OK:
		return available
	var best := free_building(unit, grid)
	if best == 0:
		return Result.QUEUE_FULL
	return check(unit, best, squad_id, grid, economy, goods, research, age)


## Budynek dla `unit` z wolnym miejscem i najkrótszą kolejką (przy remisie najniższe id) albo 0.
func free_building(unit: int, grid: BuildGrid) -> int:
	var best := 0
	var best_len := 1 << 30
	for id in buildings_for(unit, grid):
		var n := queue_of(id).size()
		if n < RecruitmentConfig.training_slots(grid.levels[id]) and n < best_len:
			best = id
			best_len = n
	return best


## Kończy szkolenia, których czas minął; w każdym budynku następne zaczyna się w chwili końca
## poprzedniego. Jednostka trafia do swojego oddziału. Zwraca rodzaje wyszkolonych jednostek.
func update(now_ms: int) -> Array[int]:
	var done: Array[int] = []
	while true:
		var earliest: Order = null
		for o in orders:
			if o.start_ms >= 0 and o.finish_ms() <= now_ms and (earliest == null or o.finish_ms() < earliest.finish_ms()):
				earliest = o
		if earliest == null:
			break
		orders.erase(earliest)
		var s := squad(earliest.squad_id)
		if s == null:
			s = squad(add_squad(earliest.unit))
		s.count += 1
		done.append(earliest.unit)
		var rest := queue_of(earliest.building_id)
		if not rest.is_empty():
			rest[0].start_ms = earliest.finish_ms()
	return done


## Usuwa zlecenia budynku, którego już nie ma (rozbiórka). Koszt nie wraca, jak przy rozbiórce
## budynku; puste oddziały bez szkolonych jednostek znikają.
func drop_building(building_id: int) -> void:
	for o in queue_of(building_id):
		orders.erase(o)
	_drop_empty_squads()


func _drop_empty_squads() -> void:
	for s in squads.duplicate():
		if s.count == 0 and pending_for(s.id) == 0:
			squads.erase(s)


func remaining_ms(building_id: int, now_ms: int) -> int:
	var q := queue_of(building_id)
	if q.is_empty():
		return -1
	var t := maxi(q[0].finish_ms(), now_ms)
	for i in range(1, q.size()):
		t += q[i].duration_ms
	return t - now_ms


func save_data() -> Dictionary:
	var list: Array = []
	for o in orders:
		list.append({"unit": o.unit, "building_id": o.building_id, "squad_id": o.squad_id,
				"duration_ms": o.duration_ms, "start_ms": o.start_ms})
	var squad_list: Array = []
	for s in squads:
		squad_list.append([s.id, s.unit, s.count])
	var held_list: Array = []
	for h in held:
		held_list.append([h["attack"], h["squad"], h["unit"], h["n"], h["at_ms"]])
	var unpaid: Dictionary = {}
	for unit: int in siege_unpaid:
		unpaid[str(unit)] = int(siege_unpaid[unit])
	var gone: Dictionary = {}
	for unit: int in disbanded:
		gone[str(unit)] = int(disbanded[unit])
	return {"squads": squad_list, "next_squad": _next_squad, "orders": list, "held": held_list,
			"siege_unpaid": unpaid, "disbanded": gone, "supplied_until_ms": supplied_until_ms}


## Wczytuje stan z save_data(). Złe oddziały i zlecenia budynków, których nie ma w siatce,
## są pomijane; zwraca liczbę pominiętych wpisów. Pomija też zlecenie w budynku, który tej jednostki już nie
## szkoli (UnitTypes.building): machiny z Koszar i Kuźni po przeniesieniu do Warsztatu oblężniczego (#662,
## ADR 0089) znikają bez zwrotu kosztu, jak przy rozbiórce, bo serwer nie przyjmie machiny bez jej budynku.
func load_data(d: Dictionary, grid: BuildGrid, now_ms: int) -> int:
	var skipped := 0
	squads.clear()
	orders.clear()
	held.clear()
	siege_unpaid = SiegeUpkeep.parse_unpaid(d.get("siege_unpaid", {}))
	disbanded.clear()
	var raw_gone: Variant = d.get("disbanded")
	if raw_gone is Dictionary:
		var gone := raw_gone as Dictionary
		for key: Variant in gone:
			var unit := int(str(key)) if str(key).is_valid_int() else -1
			var n := clampi(int(gone[key]), 0, DISBANDED_MAX) if gone[key] is float or gone[key] is int else 0
			if unit >= 0 and unit < UnitTypes.count() and not UnitTypes.is_support(unit) and n > 0:
				disbanded[unit] = n
	supplied_until_ms = clampi(int(d.get("supplied_until_ms", 0)), 0, now_ms + ArmySupply.DAY_MS)
	_next_squad = 1
	for entry: Variant in d.get("squads", []) as Array:
		var e := entry as Array
		if e == null or e.size() < 3 or int(e[1]) < 0 or int(e[1]) >= UnitTypes.count() or squad(int(e[0])) != null \
				or int(e[0]) <= 0:
			skipped += 1
			continue
		var s := Squad.new()
		s.id = int(e[0])
		s.unit = int(e[1])
		s.count = clampi(int(e[2]), 0, RecruitmentConfig.squad_size(s.unit))
		squads.append(s)
		_next_squad = maxi(_next_squad, s.id + 1)
	_next_squad = maxi(_next_squad, int(d.get("next_squad", 1)))
	for entry: Variant in d.get("orders", []) as Array:
		var e := entry as Dictionary
		var unit := int(e.get("unit", -1)) if e != null else -1
		var id := int(e.get("building_id", 0)) if e != null else 0
		var target := squad(int(e.get("squad_id", 0))) if e != null else null
		if unit < 0 or unit >= UnitTypes.count() or not grid.buildings.has(id) or target == null or target.unit != unit \
				or grid.kinds[id] != UnitTypes.building(unit):
			skipped += 1
			continue
		var o := Order.new()
		o.unit = unit
		o.building_id = id
		o.squad_id = target.id
		o.duration_ms = maxi(0, int(e.get("duration_ms", 0)))
		var first := queue_of(id).is_empty()
		o.start_ms = int(e.get("start_ms", now_ms)) if first else -1
		if first and o.start_ms < 0:
			o.start_ms = now_ms
		orders.append(o)
	for entry: Variant in d.get("held", []) as Array:
		var e := entry as Array
		if e == null or e.size() < 5 or not e[0] is String or int(e[1]) <= 0 or int(e[2]) < 0 \
				or int(e[2]) >= UnitTypes.count() or int(e[3]) <= 0:
			skipped += 1
			continue
		held.append({"attack": str(e[0]), "squad": int(e[1]), "unit": int(e[2]),
				"n": mini(int(e[3]), RecruitmentConfig.squad_size(int(e[2]))), "at_ms": int(e[4])})
	_drop_empty_squads()
	return skipped


func _resource_array(unit: int) -> Array[int]:
	var out: Array[int] = []
	for res in EconomyConfig.count():
		out.append(int(UnitTypes.resource_cost(unit).get(res, 0)))
	return out
