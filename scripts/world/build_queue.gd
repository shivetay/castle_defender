class_name BuildQueue
extends RefCounted
## Kolejka budowy: trwa pierwsze zlecenie, a z U6 Drugi plac budowy (#1250, ADR 0216) dwa pierwsze (`builders`).
## Do MAX_WAITING czeka, plus miejsca dokupione za złoto (`extra_slots`, #447, ADR 0042).
## Koszt pobiera się przy zleceniu, a anulowanie oddaje go w całości. Nowy budynek od razu
## zajmuje kratki jako plac budowy (poziom 0). Zlecenia startują kolejno w czasie zegarowym,
## więc budowa idzie dalej, gdy gra jest w tle, a po powrocie nadrabia wszystko po kolei.
## Ekonomia liczy się odcinkami: ukończona chata produkuje więcej dopiero od chwili ukończenia.

## NO_GOLD (#371): materiały są, ale brakuje złota na dopłatę do odcinka 2 albo 3 kratek.
## SLOTS_MAX i NO_GOLD_SLOT: zakup miejsca kolejki (#447) po limicie albo bez złota.
## ONE_PER_CASTLE (#662): drugi Warsztat oblężniczy (BuildingTypes.one_per_castle).
## LIMIT (#959, #1025): rodzaj ma już tyle budynków, ile pozwala poziom Dworu (BuildConfig.count_limit: Bastion,
## budynki produkcji i Magazyn z kupionymi miejscami).
## LIMIT_SLOTS_MAX i NO_GOLD_LIMIT_SLOT (#1025): zakup miejsca ponad limit rodzaju po dwóch albo bez złota.
enum Result { OK, QUEUE_FULL, NO_RESOURCES, MAX_LEVEL, NEEDS_MANOR, ALREADY_QUEUED, NO_PLACE, NOT_FOUND, NEEDS_TECH, TRAP,
		NO_GOLD, SLOTS_MAX, NO_GOLD_SLOT, ONE_PER_CASTLE, LIMIT, LIMIT_SLOTS_MAX, NO_GOLD_LIMIT_SLOT,
		VIKING_WALL }

## Komunikaty dla gracza (indeks = Result).
const MESSAGES: Array[String] = ["", "Kolejka budowy pełna", "Brak surowców", "Najwyższy poziom",
		"Najpierw ulepsz Dwór", "Ten budynek już czeka w kolejce", "Tu nie można budować", "Brak budynku",
		"Najpierw zbadaj technologię", "Tu stoi pułapka", "Za mało złota na dłuższy odcinek",
		"Kolejka ma już wszystkie miejsca", "Za mało złota na miejsce w kolejce", "Ten budynek już stoi na zamku",
		"Limit tych budynków przy tym Dworze", "Ten budynek ma już wszystkie dokupione miejsca",
		"Za mało złota na miejsce ponad limit", "Wiking: mur od epoki III"]


class Order:
	extends RefCounted
	var building_id := 0
	## Pozostałe kratki odcinka wału albo palisady postawionego jednym zleceniem (#371); kończą się
	## i anulują razem z `building_id`. Pusta dla zwykłego zlecenia.
	var extra_ids: Array[int] = []
	var kind := 0
	## Poziom po ukończeniu (1 = postawienie nowego budynku; nowy budynek od wybranej epoki, #664, od razu np. 11).
	var level := 1
	## Postawienie nowego budynku (plac budowy, poziom 0 w siatce), a nie ulepszenie. Nie trafia do zapisu:
	## load_data odtwarza je z poziomu 0 w siatce, więc stare zapisy działają bez zmian.
	var new_building := false
	var cost: Array[int] = []
	var duration_ms := 0
	## Początek pracy (unix, ms) albo -1, gdy zlecenie czeka.
	var start_ms := -1

	func finish_ms() -> int:
		return start_ms + duration_ms

	## Czy zlecenie obejmuje budynek `id` (główny albo kratkę odcinka).
	func covers(id: int) -> bool:
		return building_id == id or extra_ids.has(id)


## Zlecenia w kolejności startu. Pierwszych `builders` jest w budowie.
var orders: Array[Order] = []
## Ile budów trwa naraz (BuildConfig.builders); zmienia je set_builders.
var builders := BuildConfig.BUILDERS
## Miejsca czekające dokupione za złoto (0..BuildConfig.MAX_EXTRA_SLOTS, #447). Zostają na stałe.
var extra_slots := 0
## Miejsca ponad limit rodzaju kupione za złoto (#1025, ADR 0145): rodzaj → 1..MAX_BUILDING_SLOTS, tylko rodzaje
## z BuildConfig.COUNT_LIMITS. W zapisie `queue.building_slots`; serwer przyjmuje zakup i odsyła stan, który zapisał.
var building_slots: Dictionary[int, int] = {}
## Id budynku postawionego przez ostatnie udane order_build().
var placed_id := 0
## Rodzaj pułapki (TrapConfig.Kind), przez którą ostatnie order_build() zwróciło TRAP (#341), inaczej -1.
var blocking_trap := -1


## Ustawia liczbę budów naraz; na nowym placu od `now_ms` rusza czekające zlecenie.
func set_builders(count: int, now_ms: int) -> void:
	builders = count
	_start_waiting(now_ms)


## Zlecenia w budowie, w kolejności startu.
func active() -> Array[Order]:
	return orders.slice(0, builders)


## Zlecenie w budowie, które skończy się najwcześniej (przy remisie wcześniejsze w kolejce), albo null.
func next_done() -> Order:
	var best: Order = null
	for o in active():
		if best == null or o.finish_ms() < best.finish_ms():
			best = o
	return best


## Zlecenie w budowie, któremu zostało najwięcej czasu, albo null.
func longest() -> Order:
	var best: Order = null
	for o in active():
		if best == null or o.finish_ms() > best.finish_ms():
			best = o
	return best


## Zlecenia na wolnych placach zaczynają się w `at_ms`.
func _start_waiting(at_ms: int) -> void:
	for o in active():
		if o.start_ms < 0:
			o.start_ms = at_ms


## Ile zleceń mieści kolejka: place budowy, czekające i dokupione miejsca.
func capacity() -> int:
	return builders + BuildConfig.MAX_WAITING + extra_slots


func is_full() -> bool:
	return orders.size() >= capacity()


## Cena następnego miejsca kolejki albo -1, gdy kupiono już wszystkie.
func next_slot_price() -> int:
	return BuildConfig.slot_price(extra_slots)


## Kupuje jedno miejsce czekające za złoto (#447, ADR 0042): całą cenę albo nic.
func buy_slot(economy: Economy) -> Result:
	var price := next_slot_price()
	if price < 0:
		return Result.SLOTS_MAX
	var cost: Array[int] = [0, 0, 0, 0]
	cost[EconomyConfig.Res.GOLD] = price
	if not economy.spend(cost):
		return Result.NO_GOLD_SLOT
	extra_slots += 1
	return Result.OK


## Ile budynków rodzaju `kind` może stać na zamku `grid` z kupionymi miejscami, albo -1 bez limitu (#1025).
func count_limit(grid: BuildGrid, kind: int) -> int:
	return BuildConfig.count_limit(kind, grid.manor_level(), int(building_slots.get(kind, 0)))


## Cena następnego miejsca ponad limit rodzaju `kind` albo -1: rodzaj bez limitu albo kupione już wszystkie (#1025).
func next_building_slot_price(kind: int) -> int:
	if not BuildConfig.has_building_slots(kind):
		return -1
	return BuildConfig.building_slot_price(int(building_slots.get(kind, 0)))


## Kupuje jedno miejsce ponad limit rodzaju `kind` za złoto (#1025, ADR 0145): całą cenę albo nic. Miejsce zostaje
## do końca sezonu; serwer liczy cenę jako wydatek złota i zapisuje zakup przy zamku.
func buy_building_slot(kind: int, economy: Economy) -> Result:
	var price := next_building_slot_price(kind)
	if price < 0:
		return Result.LIMIT_SLOTS_MAX
	var cost: Array[int] = [0, 0, 0, 0]
	cost[EconomyConfig.Res.GOLD] = price
	if not economy.spend(cost):
		return Result.NO_GOLD_LIMIT_SLOT
	building_slots[kind] = int(building_slots.get(kind, 0)) + 1
	return Result.OK


func order_for(building_id: int) -> Order:
	for o in orders:
		if o.covers(building_id):
			return o
	return null


func has_order(building_id: int) -> bool:
	return order_for(building_id) != null


## Zleca postawienie budynku `kind` na kratce `c`: pobiera koszt i stawia plac budowy.
## Budynek z wymaganą technologią (BuildConfig.REQUIRED_TECH) wymaga jej zbadania w `research`.
## Wał i palisada z `length` 2 albo 3 (#371) to odcinek tylu kratek od `c` w prawo (albo w dół przy
## `vertical`) jednym zleceniem: materiały i czas ×długość plus złoto (BuildConfig.new_cost). Budynek 3×2
## z `vertical` staje jako 2×3 (#368, BuildingTypes.can_rotate).
## `age` (#664, ADR 0064): epoka, od której staje budynek, czyli od razu na pierwszym poziomie tej epoki
## (BuildConfig.age_start_level), za sumę kosztów i czasów poziomów od startu rodzaju; -1 to start rodzaju.
## `facing` (#959): kierunek grotu Bastionu (BuildingTypes.Facing), -1 to grot od Dworu (BuildGrid.default_facing).
func order_build(grid: BuildGrid, economy: Economy, c: Vector2i, kind: int, now_ms: int,
		research: Research = null, length: int = 1, vertical: bool = false, age: int = -1, facing: int = -1) -> Result:
	var check := check_build(grid, economy, c, kind, research, length, vertical, age)
	if check != Result.OK:
		return check
	var level := new_level(kind, age)
	if BuildingTypes.has_segments(kind) and length > 1:
		return _order_segment(grid, economy, c, kind, level, now_ms, length, vertical)
	var cost := BuildConfig.new_cost(kind, level)
	if not economy.spend(cost):
		return Result.NO_RESOURCES
	placed_id = grid.place_kind(c, kind, 0, true, vertical, facing)
	if placed_id == 0:
		# bezpiecznik: placement_for i place_kind powinny się zgadzać, ale koszt nie może przepaść
		for res in cost.size():
			economy.add(res, cost[res])
		return Result.NO_PLACE
	_append(placed_id, kind, level, cost, now_ms, grid, true)
	return Result.OK


## Poziom, na który staje nowy budynek `kind` od epoki `age` (-1: start rodzaju, BuildConfig.start_level).
static func new_level(kind: int, age: int = -1) -> int:
	return BuildConfig.start_level(kind) if age < 0 else BuildConfig.age_start_level(kind, age)


## Sprawdza zlecenie order_build() z tymi samymi argumentami, nic nie pobierając i niczego nie stawiając
## (podgląd budowy, #509, ADR 0040). Ustawia blocking_trap jak order_build().
func check_build(grid: BuildGrid, economy: Economy, c: Vector2i, kind: int,
		research: Research = null, length: int = 1, vertical: bool = false, age: int = -1) -> Result:
	placed_id = 0
	blocking_trap = -1
	if not BuildConfig.is_unlocked(kind, research):
		return Result.NEEDS_TECH
	# plac budowy i ruina też się liczą: serwer przyjmie najwyżej jeden taki budynek (`bad_building`,
	# a przy budynkach zwiadu i Kasztelanii `building_limit`)
	if BuildingTypes.one_per_castle(kind) and grid.kinds.values().has(kind):
		return Result.ONE_PER_CASTLE
	# Bastion (#959), budynki produkcji z Magazynem (#1025) i wytwórcy (ADR 0150): limit z poziomu Dworu, też z placami budowy i ruinami
	# (serwer: `bad_building` i `building_limit`); limit 0 przed epoką V to NEEDS_MANOR niżej
	var limit := count_limit(grid, kind)
	var added := length if BuildingTypes.has_segments(kind) else 1  # Droga kryta (#1257): limit w kratkach
	if limit > 0 and grid.kinds.values().count(kind) + added > limit:
		return Result.LIMIT
	# budynek epoki II (ADR 0011) albo od wybranej epoki (ADR 0064) stoi od razu na jej pierwszym poziomie,
	# więc wymaga Dworu w tej epoce i technologii wszystkich poziomów po drodze (Kaplica: U3)
	var level := new_level(kind, age)
	if Rulers.forbids(grid.ruler, kind, level):
		return Result.VIKING_WALL  # #1213: przed epoką III wiking ma tylko wał
	if level > BuildConfig.max_level(kind, grid.manor_level()):
		return Result.NEEDS_MANOR
	if not BuildConfig.new_techs_done(kind, level, research):
		return Result.NEEDS_TECH
	if is_full():
		return Result.QUEUE_FULL
	if BuildingTypes.has_segments(kind) and length > 1:
		if grid.segment_cells(c, kind, length, vertical).is_empty():
			blocking_trap = grid.segment_trap(c, length, vertical)
			return Result.TRAP if blocking_trap >= 0 else Result.NO_PLACE
		var segment := BuildConfig.new_cost(kind, level, length)
		if not economy.can_afford(segment):
			var materials := segment.duplicate()
			materials[EconomyConfig.Res.GOLD] = 0
			return Result.NO_GOLD if economy.can_afford(materials) else Result.NO_RESOURCES
		return Result.OK
	# gracz stawia: budynek przykleja się do pobliskiej linii umocnień (#149)
	var rect := grid.placement_for(c, kind, true, vertical)
	if rect == Rect2i():
		# miejsce zajmuje tylko pułapka obrony (#341): gracz dostaje jej nazwę
		blocking_trap = grid.trap_blocking(c, kind, true, vertical)
		return Result.TRAP if blocking_trap >= 0 else Result.NO_PLACE
	# brama w linii umocnień: odcinki w budowie zostają (najpierw trzeba je skończyć albo anulować)
	for wall in grid.walls_under(rect):
		if has_order(wall):
			return Result.NO_PLACE
	if not economy.can_afford(BuildConfig.new_cost(kind, level)):
		return Result.NO_RESOURCES
	return Result.OK


## Odcinek wału albo palisady z `length` kratek (#371): cały albo nic. Przy zajętej kratce nic nie
## jest pobrane; brak samego złota daje NO_GOLD.
func _order_segment(grid: BuildGrid, economy: Economy, c: Vector2i, kind: int, level: int, now_ms: int,
		length: int, vertical: bool) -> Result:
	var cells := grid.segment_cells(c, kind, length, vertical)
	if cells.is_empty():
		blocking_trap = grid.segment_trap(c, length, vertical)
		return Result.TRAP if blocking_trap >= 0 else Result.NO_PLACE
	var cost := BuildConfig.new_cost(kind, level, length)
	if not economy.can_afford(cost):
		var materials := cost.duplicate()
		materials[EconomyConfig.Res.GOLD] = 0
		return Result.NO_GOLD if economy.can_afford(materials) else Result.NO_RESOURCES
	economy.spend(cost)
	var ids: Array[int] = []
	for r in cells:
		var id := grid.place(r, kind, 0)
		if id == 0:
			# bezpiecznik: segment_cells i place powinny się zgadzać, ale koszt nie może przepaść
			for placed in ids:
				grid.remove(placed)
			for res in cost.size():
				economy.add(res, cost[res])
			return Result.NO_PLACE
		ids.append(id)
	grid.link_segment(ids)
	placed_id = ids[0]
	_append(placed_id, kind, level, cost, now_ms, grid, true)
	var o: Order = orders.back()
	o.extra_ids.assign(ids.slice(1))
	o.duration_ms *= ids.size()
	return Result.OK


## Komunikat dla gracza po zleceniu z wynikiem `result`; przy TRAP z nazwą pułapki z ostatniego order_build().
func message(result: Result) -> String:
	if result == Result.TRAP and blocking_trap >= 0:
		return "%s: %s" % [Lang.t(MESSAGES[result]), Lang.t(TrapConfig.NAMES[blocking_trap])]
	return Lang.t(MESSAGES[result])


## Zleca ulepszenie budynku o 1 poziom, a Dworu od razu na następną epokę (BuildConfig.next_level, ADR 0123).
## Budynek nie może przerosnąć Dworu. Przebudowa Dworu na nową epokę (#34) wymaga technologii kluczowych
## zbadanych w `research`. Kratka odcinka wału albo
## palisady (#371) ulepsza cały odcinek jednym zleceniem: materiały i czas ×długość, bez złota.
func order_upgrade(grid: BuildGrid, economy: Economy, building_id: int, now_ms: int,
		research: Research = null) -> Result:
	if not grid.buildings.has(building_id):
		return Result.NOT_FOUND
	var ids := grid.segment_ids(building_id)
	for id in ids:
		if has_order(id):
			return Result.ALREADY_QUEUED
	building_id = ids[0]
	var kind := grid.kinds[building_id]
	var level := BuildConfig.next_level(kind, grid.levels[building_id])
	if level > BuildConfig.max_level(kind, Ages.MAX_TOTAL_LEVEL):
		return Result.MAX_LEVEL
	if level > BuildConfig.max_level(kind, grid.manor_level()):
		return Result.NEEDS_MANOR
	if not missing_techs(kind, level, research).is_empty():
		return Result.NEEDS_TECH
	if is_full():
		return Result.QUEUE_FULL
	var cost := BuildConfig.segment_cost(kind, level, ids.size())
	if not economy.spend(cost):
		return Result.NO_RESOURCES
	_append(building_id, kind, level, cost, now_ms, grid)
	if ids.size() > 1:
		var o: Order = orders.back()
		o.extra_ids.assign(ids.slice(1))
		o.duration_ms *= ids.size()
	return Result.OK


## Technologie z BuildConfig.level_techs, których brakuje do poziomu `level`.
static func missing_techs(kind: int, level: int, research: Research) -> Array[String]:
	var out: Array[String] = []
	for code in BuildConfig.level_techs(kind, level):
		if research == null or not research.is_done(code):
			out.append(code)
	return out


## Czas zlecenia z BuildConfig.time_ms, a dla nowego budynku (`fresh`) czas poziomu wejścia ×2
## (BuildConfig.new_time_ms, #664, #950); perk władcy Budowniczy (#32) skraca cały czas o 10% w chwili zlecenia,
## więc zmiana perka nie przelicza budów, które już czekają w kolejce.
## Czas budowy `base_ms` rodzaju `kind` z perkiem władcy `perk` (Budowniczy -10%, #32) i władcą `ruler` (Komes: Gospodarka
## +10%, #872), w dół do pełnych ms. `cut`: skrócenie z technologii w procentach (BuildConfig.time_cut, #1249, #1251),
## mnoży się z perkiem i władcą. Ten sam czas pokazują karty i panel budowy.
static func time_ms(base_ms: int, kind: int, perk: int = RulerPerks.Perk.NONE, ruler: String = "", cut: int = 0) -> int:
	@warning_ignore("integer_division")
	var ms := RulerPerks.build_time_ms(base_ms, perk) * (100 - cut) / 100
	return Rulers.build_ms(ms, kind, ruler)


func _append(building_id: int, kind: int, level: int, cost: Array[int], now_ms: int, grid: BuildGrid,
		fresh: bool = false) -> void:
	var o := Order.new()
	o.building_id = building_id
	o.kind = kind
	o.level = level
	o.cost = cost
	o.new_building = fresh
	var base := BuildConfig.new_time_ms(kind, level) if fresh else BuildConfig.time_ms(kind, level)
	o.duration_ms = time_ms(base, kind, grid.ruler_perk, grid.ruler, grid.build_time_cut)
	orders.append(o)
	_start_waiting(now_ms)


## Anuluje zlecenie budynku i oddaje cały koszt (do pojemności magazynu, której nic nie
## przekracza). Plac budowy nowego budynku (poziom 0, także postawionego od wyższej epoki, #664) znika.
## Gdy anulowano zlecenie w budowie, na jego placu od razu rusza następne.
func cancel(grid: BuildGrid, economy: Economy, building_id: int, now_ms: int) -> bool:
	var o := order_for(building_id)
	if o == null:
		return false
	orders.erase(o)
	for res in o.cost.size():
		economy.add(res, o.cost[res])
	for id: int in [o.building_id] + o.extra_ids:
		if grid.levels.get(id, -1) == 0:
			grid.remove(id)
	_start_waiting(now_ms)
	return true


## Skrócenie budowy ze sklepu (#577, ADR 0053): koniec zlecenia w toku wcześniej o `ms`, ale najwcześniej
## w `now_ms`, więc nadmiar nie przechodzi na następne zlecenie. Z dwóch budów skraca tę, której zostało więcej
## czasu (ADR 0216). False: nic się nie buduje.
func speed_up(ms: int, now_ms: int) -> bool:
	var o := longest()
	if o == null or ms <= 0:
		return false
	o.start_ms -= clampi(o.finish_ms() - now_ms, 0, ms)
	return true


## Ile zostało najdłuższej trwającej budowie (ms), czyli ile najwyżej zabierze speed_up. 0: nic się nie buduje.
func longest_left_ms(now_ms: int) -> int:
	var o := longest()
	return 0 if o == null else maxi(0, o.finish_ms() - now_ms)


## Kończy wszystkie zlecenia, których czas minął do `now_ms`, po kolei: czekające zaczyna się
## w chwili, gdy zwolni się plac. Badanie (`research`) kończy się w tym samym porządku czasu.
## Przed każdym ukończeniem ekonomia nalicza produkcję po starych stawkach, więc nowy budynek
## albo premia z technologii liczą się dokładnie od chwili ukończenia. Zwraca ukończone zlecenia.
## Towary (`goods`) liczą się w tych samych punktach czasu co surowce: wytwórca ukończony w trakcie
## nieobecności produkuje dopiero od chwili ukończenia (review PR 140). `upkeep` to utrzymanie armii
## w Ży/h (#214, Recruitment.army_upkeep), odejmowane od produkcji żywności. `ruins`: budynki
## w odbudowie po ataku PvP (#99); produkcja liczy się osobno przed i po każdym początku i końcu
## odbudowy, więc ruina odbudowana podczas nieobecności produkuje pełną stawką od tej chwili.
func update(now_ms: int, grid: BuildGrid, economy: Economy, research: Research = null,
		goods: Goods = null, upkeep: int = 0, ruins: Ruins = null) -> Array[Order]:
	var done: Array[Order] = []
	# pojemność z Magazynów (także po rozbiórce albo odczycie), zanim cokolwiek się naliczy
	economy.refresh_capacity(grid)
	while true:
		var o := next_done()
		var build_at := o.finish_ms() if o != null else -1
		var research_at := research.finish_ms() if research != null else -1
		var build_due := build_at >= 0 and build_at <= now_ms
		var research_due := research_at >= 0 and research_at <= now_ms
		if not build_due and not research_due:
			break
		# przy równym czasie najpierw budowa, w następnym obrocie badanie
		var take_research := research_due and (not build_due or research_at < build_at)
		var at := research_at if take_research else build_at
		if at > economy.last_update_ms:
			_economy_to(at, grid, economy, research, upkeep, ruins)
		if goods != null and at > goods.last_update_ms:
			goods.update(at, Goods.producers(grid), economy)
		if take_research:
			research.update(at)
			# technologia perka władcy (#308) działa od chwili ukończenia
			grid.ruler_perk = RulerPerks.from_research(research, grid.age())
			# Szafarz (#47) powiększa magazyny, a perk zamiany zabiera jego premię
			economy.refresh_capacity(grid)
			# O33 Sztuka pułapek (ADR 0244) podnosi limit pułapek od chwili ukończenia
			grid.trap_bonus = TrapConfig.tech_bonus(research)
			# Cechy i Manufaktury (#1249, #1251) oraz G36 (ADR 0244) skracają zlecenia złożone po ukończeniu badania
			grid.build_time_cut = BuildConfig.time_cut(research)
			# Drugi plac budowy (U6, #1250) otwiera się w chwili ukończenia badania
			set_builders(BuildConfig.builders(research), at)
			# O25 Wysunięte straże (#342) poszerza strefę obrony od chwili ukończenia
			grid.reach_level = DefensePlan.reach_level(research)
			continue
		orders.erase(o)
		# odcinek wału albo palisady (#371): wszystkie kratki kończą się naraz
		for id: int in [o.building_id] + o.extra_ids:
			if not grid.buildings.has(id):
				continue
			grid.levels[id] = o.level
			# Dwór w nowej epoce: donżon rośnie razem z nią (#103, ADR 0027)
			if grid.kinds.get(id, -1) == BuildingTypes.Kind.MANOR:
				grid.sync_keep_level()
			# ukończony Magazyn mieści więcej od chwili ukończenia
			economy.refresh_capacity(grid)
		_start_waiting(at)
		done.append(o)
	_economy_to(now_ms, grid, economy, research, upkeep, ruins)
	if goods != null:
		goods.update(now_ms, Goods.producers(grid), economy)
	return done


## Nalicza produkcję do `at_ms`, dzieląc czas w chwilach, w których zmienia się zbiór ruin (#99). Okna ×2 za reklamę
## (#33) dzieli już sama ekonomia (`Economy.update` z produkcją bez utrzymania).
static func _economy_to(at_ms: int, grid: BuildGrid, economy: Economy, research: Research, upkeep: int,
		ruins: Ruins) -> void:
	if ruins == null:
		grid.ruined = {}
		_economy_step(at_ms, grid, economy, research, upkeep)
		return
	while true:
		var change := ruins.next_change_after(economy.last_update_ms)
		grid.ruined = ruins.active_at(economy.last_update_ms)
		if change < 0 or change >= at_ms:
			break
		_economy_step(change, grid, economy, research, upkeep)
	_economy_step(at_ms, grid, economy, research, upkeep)
	grid.ruined = ruins.active_at(at_ms)


## Jedno naliczenie do `at_ms` przy obecnych stawkach: bilans z utrzymaniem armii (Economy.net_rates) i sama
## produkcja dla okien ×2.
static func _economy_step(at_ms: int, grid: BuildGrid, economy: Economy, research: Research, upkeep: int) -> void:
	var production := Economy.rates(grid, research)
	var net: Array[int] = production.duplicate()
	net[EconomyConfig.Res.FOOD] -= maxi(0, upkeep)
	economy.update(at_ms, net, production)


## Ile zostało do końca zlecenia budynku (ms). Czekające zlecenie zajmuje plac, który zwolni się najwcześniej,
## więc liczy się cały jego czas plus czas do zwolnienia. -1, gdy budynek nie ma zlecenia.
func remaining_ms(building_id: int, now_ms: int) -> int:
	var free: Array[int] = []  # kiedy zwalnia się każdy plac
	for i in orders.size():
		var o := orders[i]
		var end := maxi(o.finish_ms(), now_ms)
		if i >= builders:
			free.sort()
			end = free.pop_front() + o.duration_ms
		if o.covers(building_id):
			return end - now_ms
		free.append(end)
	return -1


## Komunikat po dotknięciu budynku bez poziomów (Strażnica, #177).
const NO_LEVELS_HINT := "Wybierz Oblężenie albo Wyprawę"
## Komunikat po dotknięciu donżonu (#232): bez ulepszeń i rozbiórki.
const KEEP_HINT := "Donżonu nie ulepszysz ani nie rozbierzesz"


## Co pokazać o ulepszeniu budynku: stan zlecenia, najwyższy poziom, brak poziomu Dworu,
## brak technologii przejścia epoki albo koszt i czas następnego poziomu (z perkiem, władcą i technologiami, jak w zleceniu).
func upgrade_hint(grid: BuildGrid, building_id: int, research: Research = null) -> String:
	var kind := grid.kinds[building_id]
	var next := BuildConfig.next_level(kind, grid.levels[building_id])
	if has_order(building_id):
		return Lang.t("W kolejce: poziom %s") % BuildConfig.short_level(kind, order_for(building_id).level)
	if kind == BuildingTypes.Kind.KEEP:
		return Lang.t(KEEP_HINT)
	if not BuildingTypes.has_levels(kind):
		return Lang.t(NO_LEVELS_HINT)
	# następna epoka jeszcze zamknięta (Ages.OPEN_COUNT): ani Dwór, ani budynki przy nim do niej nie wchodzą
	if next <= Ages.MAX_TOTAL_LEVEL and BuildConfig.level_age(kind, next) >= Ages.OPEN_COUNT \
			and next > BuildConfig.max_level(kind, grid.manor_level()):
		return Ages.locked_text(BuildConfig.level_age(kind, next))
	if next > BuildConfig.max_level(kind, Ages.MAX_TOTAL_LEVEL):
		return Lang.t(MESSAGES[Result.MAX_LEVEL])
	# Dwór stoi na ostatnim poziomie epoki (ADR 0123), więc ponad nim jest już tylko następna epoka
	if next > BuildConfig.max_level(kind, grid.manor_level()):
		return Lang.t("%s: najpierw przebuduj Dwór") % Ages.age_name(BuildConfig.level_age(kind, next))
	var techs := missing_techs(kind, next, research)
	if not techs.is_empty():
		return Lang.t("%s wymaga technologii %s") % [Ages.age_name(BuildConfig.level_age(kind, next)), ", ".join(techs)]
	var new_age := BuildConfig.level_age(kind, next) > BuildConfig.level_age(kind, grid.levels[building_id])
	var title := Ages.age_name(BuildConfig.level_age(kind, next)) if new_age else Lang.t("Ulepszenie")
	var n := grid.segment_ids(building_id).size()
	var ms := time_ms(BuildConfig.time_ms(kind, next), kind, grid.ruler_perk, grid.ruler, grid.build_time_cut)
	return "%s: %s, %s%s" % [title, Hud.cost_text(BuildConfig.segment_cost(kind, next, n)),
			Hud.format_time(ms * n), capacity_gain_text(kind, next)]


## Dopisek do ulepszenia Magazynu: ile więcej zmieści poziom `level` (np. „, +250 miejsca”).
## Dla innych budynków pusty, żeby gracz widział, po co ulepszać Magazyn (review PR 238).
static func capacity_gain_text(kind: int, level: int) -> String:
	var gain := EconomyConfig.warehouse_gain(level)
	# poziomy epoki II (#34) nie dokładają jeszcze miejsca (balans w #262), więc bez „+0 miejsca”
	if kind != BuildingTypes.Kind.WAREHOUSE or gain <= 0:
		return ""
	return Lang.t(", +%d miejsca") % gain


## Postęp zlecenia w budowie, 0..1000 (‰). 0 dla czekających i budynków bez zlecenia.
func progress_permille(building_id: int, now_ms: int) -> int:
	var o := order_for(building_id)
	if o == null or not active().has(o):
		return 0
	if o.duration_ms <= 0:
		return 1000
	@warning_ignore("integer_division")
	return clampi((now_ms - o.start_ms) * 1000 / o.duration_ms, 0, 1000)


## Stan do zapisu: zlecenia w kolejności, każde z kosztem, czasem i początkiem pracy, tak jak
## zostały zlecone (późniejsza zmiana BuildConfig nie zmienia obiecanych zleceń), i dokupione miejsca.
func save_data() -> Dictionary:
	var list: Array = []
	for o in orders:
		var entry := {"building_id": o.building_id, "kind": o.kind, "level": o.level, "cost": o.cost.duplicate(),
				"duration_ms": o.duration_ms, "start_ms": o.start_ms}
		if not o.extra_ids.is_empty():
			entry["extra_ids"] = o.extra_ids.duplicate()
		list.append(entry)
	var out := {"orders": list, "extra_slots": extra_slots}
	# miejsca ponad limit (#1025): klucz to rodzaj jako tekst (JSON), bez pola, gdy nic nie kupiono
	if not building_slots.is_empty():
		var slots := {}
		for kind: int in building_slots:
			slots[str(kind)] = building_slots[kind]
		out["building_slots"] = slots
	return out


## Miejsca ponad limit z zapisu (#1025): tylko rodzaje z limitem, 1..MAX_BUILDING_SLOTS; reszta odpada.
static func parse_building_slots(raw: Variant) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	if not raw is Dictionary:
		return out
	var d: Dictionary = raw
	for key: Variant in d:
		var kind := int(str(key))
		var n := clampi(int(d[key]), 0, BuildConfig.MAX_BUILDING_SLOTS)
		if str(kind) == str(key) and BuildConfig.has_building_slots(kind) and n > 0:
			out[kind] = n
	return out


## Wczytuje zlecenia z save_data(). Zlecenie budynku, którego nie ma w siatce, jest pomijane.
## Zlecenia na placach (`builders`, ustawione przed wczytaniem) zawsze mają początek pracy, a kolejne czekają. Przebudowa Dworu krótsza niż
## dzisiejszy czas (zlecona przed ADR 0145) wydłuża się do niego (#1028). Zwraca liczbę pominiętych.
func load_data(d: Dictionary, grid: BuildGrid, now_ms: int) -> int:
	orders.clear()
	# miejsca przed zleceniami: od nich zależy, ile zleceń się zmieści
	extra_slots = clampi(int(d.get("extra_slots", 0)), 0, BuildConfig.MAX_EXTRA_SLOTS)
	building_slots = parse_building_slots(d.get("building_slots", {}))
	var skipped := 0
	for entry: Variant in d.get("orders", []) as Array:
		var e := entry as Dictionary
		if e == null or not grid.buildings.has(int(e.get("building_id", 0))) or is_full():
			skipped += 1
			continue
		var o := Order.new()
		o.building_id = int(e["building_id"])
		o.kind = grid.kinds[o.building_id]
		o.level = clampi(int(e.get("level", 1)), 1, Ages.MAX_TOTAL_LEVEL)
		# zlecenie Dworu ze starszego zapisu, w którym Dwór rósł co poziom (ADR 0123): siatka podniosła już Dwór
		# na koniec epoki, więc zlecenie przepada (bez zwrotu: serwer liczy te poziomy jako darmowe)
		if o.kind == BuildingTypes.Kind.MANOR \
				and o.level != BuildConfig.next_level(o.kind, int(grid.levels[o.building_id])):
			continue
		o.new_building = int(grid.levels.get(o.building_id, -1)) == 0
		# kratki odcinka (#371): tylko kratki tego samego odcinka wału albo palisady (BuildGrid.segments),
		# bez powtórzeń i bez głównej; serwer liczy je według tych samych zasad (private.segment_orders)
		var members := grid.segment_ids(o.building_id)
		for extra: Variant in e.get("extra_ids", []) as Array:
			var id := int(extra)
			if id != o.building_id and members.has(id) and not o.extra_ids.has(id) \
					and o.extra_ids.size() < BuildConfig.SEGMENT_MAX - 1:
				o.extra_ids.append(id)
		for amount: Variant in e.get("cost", []) as Array:
			o.cost.append(maxi(0, int(amount)))
		o.duration_ms = maxi(0, int(e.get("duration_ms", 0)))
		# zlecenie Dworu sprzed wolniejszych epok (ADR 0145, #1028) ma krótszy czas, niż dziś wymaga serwer
		# (private.build_time_ms): wydłuża się do obecnego czasu z perkiem i władcą, ale nigdy się nie skraca
		if o.kind == BuildingTypes.Kind.MANOR:
			o.duration_ms = maxi(o.duration_ms,
					time_ms(BuildConfig.time_ms(o.kind, o.level), o.kind, grid.ruler_perk, grid.ruler, grid.build_time_cut))
		o.start_ms = int(e.get("start_ms", -1)) if orders.size() < builders else -1
		orders.append(o)
	_start_waiting(now_ms)
	return skipped
