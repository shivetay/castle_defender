class_name Goods
extends RefCounted
## Zbrojownia: zapasy towarów i ich produkcja w czasie (#88). Wytwórcy wykonują cykle przepisów
## z GoodsConfig: każdy cykl zużywa wejścia (surowce z Economy i towary) i daje wyjścia.
## Brak wejścia albo pełna zbrojownia zatrzymuje przepis; niewykonane cykle przepadają, a ułamek
## cyklu czeka (cykl × milisekunda), jak w Economy. Rachunek jest w liczbach całkowitych, więc
## jest deterministyczny. Pojedynczy przepis daje to samo co klatkę i jednym skokiem; w łańcuchu
## jeden skok liczy najpierw cały półprodukt, a potem jego zużycie, więc po długiej nieobecności
## dalszy wytwórca nie traci cykli, które co klatkę przepadłyby przez chwilowy brak wejścia (#508).

const MS_PER_HOUR := 3600 * 1000

var amounts: Array[int] = []
var last_update_ms := 0
## Wagi skupienia produkcji każdego przepisu (#981, ADR 0147), 0–GoodsConfig.FOCUS_MAX.
var focus: Array[int] = []
## Zaopatrzenie armii (#1376): czy wojsko może zużywać nadwyżki. Serwer czyta to z zapisu zamku; zapis starszej gry bez pola
## nic nie zużywa, a tu po wczytaniu jest włączone.
var supply := true
## Ułamki cykli każdego przepisu (cykl × milisekunda).
var _progress: Array[int] = []


func _init(now_ms: int = 0) -> void:
	for good in GoodsConfig.count():
		amounts.append(0)
	for recipe in GoodsConfig.RECIPES.size():
		_progress.append(0)
		focus.append(GoodsConfig.FOCUS_DEFAULT)
	last_update_ms = now_ms


## Wytwórcy w zamku: wytwórca → poziomy jego gotowych budynków (plac budowy nie produkuje). Gotowa Odlewnia dział
## (#960) wchodzi pod GoodsConfig.FOUNDRY_KEY: nie produkuje, ale mnoży wyjście Kopalni rudy (GoodsConfig.output_factor).
static func producers(grid: BuildGrid) -> Dictionary:
	var out := {}
	if grid == null:
		return out
	for id: int in grid.buildings:
		var producer: String = GoodsConfig.PRODUCER_KINDS.get(grid.kinds[id], "")
		if grid.kinds[id] == BuildingTypes.Kind.FOUNDRY:
			producer = GoodsConfig.FOUNDRY_KEY
		if producer.is_empty() or grid.levels[id] < 1:
			continue
		if not out.has(producer):
			out[producer] = [] as Array[int]
		(out[producer] as Array[int]).append(grid.levels[id])
	return out


## Cykle na godzinę przepisu `recipe` we wszystkich budynkach wytwórcy z `producers_by_kind` (jak z producers()),
## przy wagach skupienia zamku (#981).
func cycles_per_hour(recipe: int, producers_by_kind: Dictionary) -> int:
	var n := 0
	for level: int in producers_by_kind.get(GoodsConfig.RECIPES[recipe][0], []) as Array:
		n += GoodsConfig.focused_cycles_per_hour(recipe, level, focus)
	return n


## Ustawia wagę skupienia przepisu `recipe` (przycięta do 0–FOCUS_MAX). Przed zmianą naliczasz produkcję do teraz
## (update), żeby miniony czas liczył się według starych wag.
func set_focus(recipe: int, value: int) -> void:
	focus[recipe] = clampi(value, 0, GoodsConfig.FOCUS_MAX)


## Równe wagi wszystkich przepisów wytwórcy `producer` (przycisk „Równo” w statystykach, #981).
func reset_focus(producer: String) -> void:
	for recipe in GoodsConfig.recipes_of(producer):
		focus[recipe] = GoodsConfig.FOCUS_DEFAULT



func is_full(good: int) -> bool:
	return amounts[good] >= GoodsConfig.capacity(good)


## Odejmuje towary zużyte przez armię na serwerze (#1376). Zapas nie schodzi poniżej zera.
func consume(taken: Dictionary) -> void:
	for good: int in taken:
		amounts[good] = maxi(0, amounts[good] - int(taken[good]))


## Dodaje towar do pojemności zbrojowni. Zwraca, ile faktycznie weszło.
func add(good: int, amount: int) -> int:
	var before := amounts[good]
	amounts[good] = mini(before + maxi(0, amount), GoodsConfig.capacity(good))
	return amounts[good] - before


## Pobiera towary w całości albo nic (np. przy rekrutacji, #89). `cost`: {Good: ilość}.
func take(cost: Dictionary) -> bool:
	for good: int in cost:
		if amounts[good] < int(cost[good]):
			return false
	for good: int in cost:
		amounts[good] -= int(cost[good])
	return true


## Tempo strzelania wież i łuczników obrońcy w procentach: pusta zbrojownia strzał to −50% (#88, #504).
func fire_rate_percent() -> int:
	return 100 if amounts[GoodsConfig.Good.ARROW] > 0 else GoodsConfig.NO_ARROWS_FIRE_PERCENT


## Tempo strzelania Kuszników obrońcy w procentach: bez bełtów w zbrojowni −50% (#504).
func bolt_fire_rate_percent() -> int:
	return 100 if amounts[GoodsConfig.Good.BOLT] > 0 else GoodsConfig.NO_ARROWS_FIRE_PERCENT


## Nalicza produkcję za `ms` milisekund dla wytwórców `producers` (jak z producers()).
## Przepisy liczą się w kolejności GoodsConfig.RECIPES: wejście przepisu robią tylko wcześniejsze
## przepisy, więc jeden przebieg liczy cały łańcuch (#508). Ta kolejność decyduje też, kto pierwszy
## bierze brakujący surowiec (np. żelazne strzały Strzałmistrza po Kuźni). Zwraca przyrost każdego towaru.
func advance(ms: int, producers_by_kind: Dictionary, economy: Economy) -> Array[int]:
	var before: Array[int] = []
	before.assign(amounts)
	ms = clampi(ms, 0, EconomyConfig.MAX_CATCH_UP_MS)
	for recipe in GoodsConfig.RECIPES.size():
		if not producers_by_kind.has(GoodsConfig.RECIPES[recipe][0]):
			continue
		_run(recipe, ms, cycles_per_hour(recipe, producers_by_kind), economy,
				GoodsConfig.output_factor(recipe, producers_by_kind))
	var gained: Array[int] = []
	for good in amounts.size():
		gained.append(amounts[good] - before[good])
	return gained


## Nalicza produkcję od ostatniego naliczenia do `now_ms`. Zegar cofnięty nic nie odbiera.
func update(now_ms: int, producers_by_kind: Dictionary, economy: Economy) -> Array[int]:
	var elapsed := maxi(0, now_ms - last_update_ms)
	last_update_ms = now_ms
	return advance(elapsed, producers_by_kind, economy)


## Wykonuje tyle cykli przepisu, ile przypada na `ms` przy `per_hour`, ale nie więcej, niż
## pozwalają wejścia i miejsce w zbrojowni. Każdy cykl daje `factor` razy wyjście przepisu (Odlewnia dział, #960).
func _run(recipe: int, ms: int, per_hour: int, economy: Economy, factor: int) -> void:
	if per_hour <= 0:
		_progress[recipe] = 0
		return
	var row: Array = GoodsConfig.RECIPES[recipe]
	var res_in: Dictionary = row[3]
	var goods_in: Dictionary = row[4]
	var goods_out: Dictionary = row[5]
	var res_out: Dictionary = row[6]
	var total := _progress[recipe] + per_hour * ms
	@warning_ignore("integer_division")
	var cycles := total / MS_PER_HOUR
	_progress[recipe] = total % MS_PER_HOUR
	if cycles <= 0:
		return
	var n := cycles
	for res: int in res_in:
		@warning_ignore("integer_division")
		n = mini(n, economy.amounts[res] / int(res_in[res]))
	for good: int in goods_in:
		@warning_ignore("integer_division")
		n = mini(n, amounts[good] / int(goods_in[good]))
	if not goods_out.is_empty():
		# cykl rusza, dopóki choć jeden z jego towarów mieści się w zbrojowni
		var room := 0
		for good: int in goods_out:
			@warning_ignore("integer_division")
			var per_cycle := int(goods_out[good]) * factor
			room = maxi(room, (GoodsConfig.capacity(good) - amounts[good] + per_cycle - 1) / per_cycle)
		n = mini(n, room)
	if n < cycles:
		_progress[recipe] = 0  # zatrzymana produkcja nie gromadzi ułamków
	if n <= 0:
		return
	for res: int in res_in:
		economy.amounts[res] -= int(res_in[res]) * n
	for good: int in goods_in:
		amounts[good] -= int(goods_in[good]) * n
	for good: int in goods_out:
		add(good, int(goods_out[good]) * factor * n)
	for res: int in res_out:
		economy.add(res, int(res_out[res]) * n)


## Stan do zapisu: zapasy, ułamki cykli, wagi skupienia i czas ostatniego naliczenia (liczby całkowite).
func save_data() -> Dictionary:
	return {"amounts": amounts.duplicate(), "progress": _progress.duplicate(), "focus": focus.duplicate(),
		"supply": supply, "recipe_order": GoodsConfig.RECIPE_ORDER, "last_update_ms": last_update_ms}


## Wczytuje stan z save_data(). Zapasy są przycięte do pojemności zbrojowni. Ułamki i wagi zapisu ze starszą kolejnością
## przepisów (#643) trafiają na nowe pozycje.
func load_data(d: Dictionary) -> void:
	var saved_amounts: Array = d.get("amounts", []) as Array
	var saved_progress: Array = d.get("progress", []) as Array
	supply = d.get("supply", true) != false
	var saved_focus: Array = d.get("focus", []) as Array
	for good in amounts.size():
		if good < saved_amounts.size():
			amounts[good] = clampi(int(saved_amounts[good]), 0, GoodsConfig.capacity(good))
	var moved: Dictionary = GoodsConfig.OLD_RECIPE_SLOTS if int(d.get("recipe_order", 0)) < GoodsConfig.RECIPE_ORDER else {}
	for recipe in _progress.size():
		var slot: int = moved.get(recipe, recipe)
		if slot < saved_progress.size():
			_progress[recipe] = clampi(int(saved_progress[slot]), 0, MS_PER_HOUR - 1)
		# zapis sprzed #981 nie ma wag: zostają równe
		if slot < saved_focus.size():
			focus[recipe] = clampi(int(saved_focus[slot]), 0, GoodsConfig.FOCUS_MAX)
	last_update_ms = int(d.get("last_update_ms", last_update_ms))
