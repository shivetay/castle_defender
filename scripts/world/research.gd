class_name Research
extends RefCounted
## Stan badań: zbadane technologie, jedno trwające badanie i kolejka czekających (#527, ADR 0102). Koszt
## pobiera się przy rozpoczęciu albo dodaniu do kolejki, a badanie kończy się w czasie zegarowym, więc trwa też,
## gdy gra jest w tle albo zamknięta; czekające startuje w chwili końca poprzedniego. Do kolejki trafia tylko
## technologia, którą dałoby się zacząć przy wolnym badaczu (wymagania już zbadane), bez perków władcy.
## Technologię można badać, gdy gra jest w jej epoce (lub późniejszej) i zbadano wszystkie
## technologie, których wymaga, a na zamku stoi budynek badań jej gałęzi (#165, np. Atak w Koszarach,
## ResearchConfig.research_building). Doktryny z poziomami (TechTree.LEVELED_DOCTRINES) bada się
## ponownie na kolejne poziomy, do TechTree.max_level w epoce zamku. Efekty działają razem z budynkami,
## jednostkami i bitwą; premia do produkcji (G1, G2) rośnie z poziomem doktryny.

enum Result { OK, BUSY, ALREADY_DONE, WRONG_AGE, MISSING_REQUIREMENTS, NO_RESOURCES, UNKNOWN, NO_BUILDING, MAX_LEVEL,
		RULER_PERK_LOCKED, QUEUED, PERK_NOT_QUEUED, NOT_QUEUED, SLOTS_MAX, NO_GOLD_SLOT }

## Komunikaty dla gracza (indeks = Result).
const MESSAGES: Array[String] = ["", "Kolejka badań pełna", "Już zbadane", "Wymaga późniejszej epoki",
		"Najpierw zbadaj wymagane technologie", "Brak surowców", "Nieznana technologia",
		"Najpierw postaw budynek badań", "Najwyższy poziom w tej epoce", "Wybrano już umiejętność władcy",
		"Już w kolejce badań", "Umiejętność władcy bez kolejki", "Nie ma w kolejce", "Kupiono już wszystkie miejsca",
		"Za mało złota"]

## Zbadane kody (kod → true).
var done: Dictionary = {}
## Poziomy doktryn ponad pierwszy (kod → poziom od 2, TechTree.LEVELED_DOCTRINES). Zbadana technologia
## bez wpisu ma poziom 1.
var levels: Dictionary = {}
## Kod trwającego badania albo pusty napis.
var active := ""
var start_ms := 0
var duration_ms := 0
var cost: Array[int] = []
## Kody czekające za trwającym badaniem, w kolejności startu (#527). Koszt jest już pobrany.
var queue: Array[String] = []
## Miejsca czekające dokupione za złoto (0..ResearchConfig.MAX_EXTRA_SLOTS, #527). Zostają na stałe.
var extra_slots := 0


func is_done(code: String) -> bool:
	return done.has(code)


## Poziom technologii: 0 niezbadana, 1 zbadana, wyżej kolejne poziomy doktryny.
func level(code: String) -> int:
	if not is_done(code):
		return 0
	return maxi(1, int(levels.get(code, 1)))


## Czy trwające albo możliwe badanie `code` to kolejny poziom już zbadanej doktryny.
func is_level_up(code: String) -> bool:
	return is_done(code) and TechTree.is_leveled(code)


## Premia doktryny `code` w procentach: `base` na poziomie 1 i DOCTRINE_LEVEL_PERCENT za każdy kolejny;
## 0, gdy niezbadana.
func doctrine_percent(code: String, base: int) -> int:
	var lv := level(code)
	if lv == 0:
		return 0
	return base + TechTree.DOCTRINE_LEVEL_PERCENT * (lv - 1)


func is_busy() -> bool:
	return not active.is_empty()


## Ile badań może czekać w kolejce: darmowe miejsca i dokupione za złoto.
func waiting_capacity() -> int:
	return ResearchConfig.FREE_WAITING + extra_slots


## Czy `code` trwa albo czeka w kolejce.
func is_planned(code: String) -> bool:
	return active == code or queue.has(code)


## Ile badań trwa i czeka razem (plakietka zakładki Badania w Kolejce, #1243).
func planned_count() -> int:
	return queue.size() + (1 if is_busy() else 0)


## Cena następnego miejsca kolejki badań albo -1, gdy kupiono już wszystkie.
func next_slot_price() -> int:
	return ResearchConfig.slot_price(extra_slots)


## Kupuje jedno miejsce czekające za złoto (#527, ADR 0102): całą cenę albo nic.
func buy_slot(economy: Economy) -> Result:
	var price := next_slot_price()
	if price < 0:
		return Result.SLOTS_MAX
	var price_cost: Array[int] = [0, 0, 0, 0]
	price_cost[EconomyConfig.Res.GOLD] = price
	if not economy.spend(price_cost):
		return Result.NO_GOLD_SLOT
	extra_slots += 1
	return Result.OK


## Wymagane technologie, których jeszcze nie zbadano.
func missing(code: String) -> Array[String]:
	var out: Array[String] = []
	for req in TechTree.requires(code):
		if not is_done(req):
			out.append(req)
	return out


## Czy technologię widać na ekranie drzewka w epoce `current_age`: tylko z bieżącej i wcześniejszych
## epok, a z późniejszej dopiero po przejściu, także gdy zbadano jej wymagania (#562, ADR 0052;
## wcześniej #12). Zbadana technologia zostaje widoczna.
func is_visible(code: String, current_age: int) -> bool:
	return TechTree.has(code) and (TechTree.age(code) <= current_age or is_done(code))


## Widoczne kody z listy `codes` (is_visible), w tej samej kolejności.
func visible_of(codes: Array[String], current_age: int) -> Array[String]:
	var out: Array[String] = []
	for code in codes:
		if is_visible(code, current_age):
			out.append(code)
	return out


## Premia do produkcji surowca `res` w procentach (100 = bez premii) ze zbadanych technologii.
func production_percent(res: int) -> int:
	var percent := 100
	for code: String in TechTree.PRODUCTION_BONUS:
		var bonus: Array = TechTree.PRODUCTION_BONUS[code]
		if int(bonus[0]) == res:
			percent += doctrine_percent(code, int(bonus[1]))
	return percent


## Procent poległych, którzy po bitwie wracają do oddziału (#108, TechTree.WOUNDED_PERCENT): najwyższy
## ze zbadanych technologii i gotowego Szpitala od poziomu RecruitmentConfig.HOSPITAL_WOUNDED_LEVEL na zamku `grid`
## (#617, ADR 0199), bez sumowania; 0 bez żadnego. Bez siatki (`null`) liczą się same technologie.
func wounded_percent(grid: BuildGrid) -> int:
	var best := 0
	for code: String in TechTree.WOUNDED_PERCENT:
		if is_done(code):
			best = maxi(best, int(TechTree.WOUNDED_PERCENT[code]))
	if grid != null and grid.top_level(BuildingTypes.Kind.HOSPITAL) >= RecruitmentConfig.HOSPITAL_WOUNDED_LEVEL:
		best = maxi(best, RecruitmentConfig.HOSPITAL_WOUNDED_PERCENT)
	return best


## To samo po ataku (#642, ADR 0194): namiot medyka, który pojechał z wyprawą (`tent`), dodaje swoje punkty tylko
## po wygranym (`won`). Serwer liczy tak samo (`private.attacks_army_losses`).
func attack_wounded_percent(tent: bool, won: bool, grid: BuildGrid) -> int:
	return mini(100, wounded_percent(grid) + (RecruitmentConfig.TENT_WOUNDED_PERCENT if tent and won else 0))


## Chwila końca trwającego badania (unix, ms); -1, gdy nic się nie bada.
func finish_ms() -> int:
	return start_ms + duration_ms if is_busy() else -1


## Ile poziomów doktryn (TechTree.DOCTRINES) epoki `tech_age` zbadano, właśnie się bada albo czeka w kolejce
## (#527). Od tego rośnie koszt kolejnej doktryny i kolejnego poziomu.
func doctrine_step(tech_age: int) -> int:
	var n := 0
	for code: String in done:
		if TechTree.is_doctrine(code) and TechTree.age(code) == tech_age:
			n += level(code)
	for code: String in [active] + queue:
		if not code.is_empty() and TechTree.is_doctrine(code) and TechTree.age(code) == tech_age:
			n += 1
	return n


## Koszt rozpoczęcia technologii `code` przy obecnym stanie badań: z miejsca w drzewku (ResearchConfig.tech_cost,
## ADR 0125), a dla doktryny koszt epoki rosnący z każdą wcześniejszą doktryną tej epoki. Silniejsza umiejętność
## władcy przy zamianie dokłada opłatę w złocie (RulerPerks.swap_gold).
func cost_of(code: String) -> Array[int]:
	var a := TechTree.age(code)
	var out := ResearchConfig.doctrine_cost(a, doctrine_step(a)) if TechTree.is_doctrine(code) \
			else ResearchConfig.tech_cost(code)
	out[EconomyConfig.Res.GOLD] += RulerPerks.swap_gold(code, done)
	return out


## Czas badania technologii `code` z miejsca w drzewku (ResearchConfig.tech_time_ms, ADR 0125), z Uczonym (#644)
## krótszy (RulerPerks.research_time_ms). Liczy się przy starcie badania, więc trwające badanie się nie zmienia,
## a czekające startuje z perkiem z chwili końca poprzedniego (update).
func time_of(code: String) -> int:
	return RulerPerks.research_time_ms(ResearchConfig.tech_time_ms(code), ruler_perk())


## Perk władcy z badań (RulerPerks.from_done) do czasu badań. Badanie nie zna epoki zamku, więc liczy perk w epoce
## ostatniego poziomu linii: technologii z epoki IV nie da się zbadać w zamku poniżej epoki IV, a epoka zamku
## nie maleje, więc wynik jest ten sam co BuildGrid.ruler_perk i perk na serwerze (`private.castle_ruler_perk`).
func ruler_perk() -> int:
	return RulerPerks.from_done(done, TechTree.age(RulerPerks.LINES[0][-1] as String))


## Czy technologię można teraz zacząć badać w epoce `current_age` (bez sprawdzania surowców).
## Z `grid` sprawdza też budynek badań gałęzi (#165); bez siatki (testy samego drzewka) go pomija.
func check(code: String, current_age: int, grid: BuildGrid = null) -> Result:
	if not TechTree.has(code):
		return Result.UNKNOWN
	if is_done(code):
		if not TechTree.is_leveled(code):
			return Result.ALREADY_DONE
		if level(code) >= TechTree.max_level(code, current_age):
			return Result.MAX_LEVEL
	if RulerPerks.is_locked(code, done, active):
		return Result.RULER_PERK_LOCKED
	if is_planned(code):
		return Result.QUEUED
	if is_busy():
		if RulerPerks.tech_codes().has(code):
			return Result.PERK_NOT_QUEUED
		if queue.size() >= waiting_capacity():
			return Result.BUSY
	if TechTree.age(code) > current_age:
		return Result.WRONG_AGE
	if not missing(code).is_empty():
		return Result.MISSING_REQUIREMENTS
	if grid != null and not has_building(code, grid):
		return Result.NO_BUILDING
	return Result.OK


## Czy na zamku stoi gotowy budynek badań technologii `code` (#165).
static func has_building(code: String, grid: BuildGrid) -> bool:
	return grid.has_built(ResearchConfig.research_building(code))


## Komunikat o brakującym budynku badań, np. „Najpierw postaw: Koszary”.
static func building_hint(code: String) -> String:
	return Lang.t("Najpierw postaw: %s") % Lang.t(BuildingTypes.NAMES[ResearchConfig.research_building(code)])


## Rozpoczyna badanie: pobiera koszt i zapamiętuje czas zakończenia. Gdy coś już się bada, dodaje
## technologię na koniec kolejki (#527); zacznie się w chwili końca poprzedniego badania.
func start(code: String, current_age: int, economy: Economy, now_ms: int, grid: BuildGrid = null) -> Result:
	var result := check(code, current_age, grid)
	if result != Result.OK:
		return result
	var price := cost_of(code)
	var duration := time_of(code)
	if not economy.spend(price):
		return Result.NO_RESOURCES
	if is_busy():
		queue.append(code)
		return Result.OK
	active = code
	cost = price
	duration_ms = duration
	start_ms = now_ms
	return Result.OK


## Koszt pobrany za czekające badanie `code` (#527): zwykła technologia kosztuje cost_of jak przy wolnym badaczu,
## a doktryna najwyższy opłacony krok swojej epoki, bo koszt doktryn zależy tylko od ich liczby. Serwer zwraca
## tyle samo (`private.research_refund`).
func queued_cost(code: String) -> Array[int]:
	var a := TechTree.age(code)
	if TechTree.is_doctrine(code):
		return ResearchConfig.doctrine_cost(a, doctrine_step(a) - 1)
	return ResearchConfig.tech_cost(code)


## Anuluje czekające badanie i zwraca jego koszt (queued_cost). Trwającego badania nie da się anulować.
func cancel(code: String, economy: Economy) -> Result:
	if not queue.has(code):
		return Result.NOT_QUEUED
	var refund := queued_cost(code)
	queue.erase(code)
	for res in refund.size():
		economy.add(res, refund[res])
	return Result.OK


## Kończy badanie, gdy minął jego czas, i startuje pierwsze czekające w chwili jego końca. Zwraca kod
## ukończonej technologii albo pusty napis.
func update(now_ms: int) -> String:
	if not is_busy() or start_ms + duration_ms > now_ms:
		return ""
	var code := active
	var end_ms := start_ms + duration_ms
	if is_done(code):
		levels[code] = level(code) + 1
	else:
		done[code] = true
	active = ""
	cost = []
	duration_ms = 0
	if not queue.is_empty():
		var next := queue[0]
		cost = queued_cost(next)
		queue.remove_at(0)
		active = next
		start_ms = end_ms
		duration_ms = time_of(next)
	return code


## Ile zostało do końca trwającego badania (ms); -1, gdy nic się nie bada.
func remaining_ms(now_ms: int) -> int:
	if not is_busy():
		return -1
	return maxi(0, start_ms + duration_ms - now_ms)


## Postęp trwającego badania w promilach; -1, gdy nic się nie bada.
func progress_permille(now_ms: int) -> int:
	if not is_busy():
		return -1
	@warning_ignore("integer_division")
	return clampi((now_ms - start_ms) * 1000 / maxi(1, duration_ms), 0, 1000)


## Stan do zapisu. Trwające badanie zapisuje się z kosztem i czasem z chwili rozpoczęcia.
func save_data() -> Dictionary:
	var list: Array[String] = []
	for code in TechTree.codes():
		if is_done(code):
			list.append(code)
	var d := {"done": list}
	var lv := {}
	for code in TechTree.codes():
		if level(code) > 1:
			lv[code] = level(code)
	if not lv.is_empty():
		d["levels"] = lv
	if is_busy():
		d["active"] = {"code": active, "start_ms": start_ms, "duration_ms": duration_ms, "cost": cost.duplicate()}
	if not queue.is_empty():
		d["queue"] = queue.duplicate()
	if extra_slots > 0:
		d["extra_slots"] = extra_slots
	return d


## Wczytuje stan z save_data(). Nieznane kody są pomijane; zwraca liczbę pominiętych wpisów.
func load_data(d: Dictionary, now_ms: int) -> int:
	done.clear()
	levels.clear()
	active = ""
	cost = []
	duration_ms = 0
	queue.clear()
	extra_slots = clampi(int(d.get("extra_slots", 0)), 0, ResearchConfig.MAX_EXTRA_SLOTS)
	var skipped := 0
	for entry: Variant in d.get("done", []) as Array:
		var code := str(entry)
		if TechTree.has(code):
			done[code] = true
		else:
			skipped += 1
	var lv := d.get("levels", {}) as Dictionary
	if lv != null:
		for key: Variant in lv:
			var code := str(key)
			var n := int(lv[key]) if (lv[key] is int or lv[key] is float) else 0
			# poziom tylko dla zbadanej doktryny z poziomami, w granicach ostatniej epoki
			if is_done(code) and TechTree.is_leveled(code) and n >= 2 and n <= TechTree.max_level_any(code):
				levels[code] = n
			else:
				skipped += 1
	var a := d.get("active", {}) as Dictionary
	if a != null and not a.is_empty():
		var code := str(a.get("code", ""))
		# trwające badanie wraca tylko wtedy, gdy spełnia wymagania jak przy check()
		var next_ok := not is_done(code) or (TechTree.is_leveled(code) and level(code) < TechTree.max_level_any(code))
		if TechTree.has(code) and next_ok and missing(code).is_empty():
			active = code
			start_ms = int(a.get("start_ms", now_ms))
			duration_ms = maxi(0, int(a.get("duration_ms", 0)))
			for amount: Variant in a.get("cost", []) as Array:
				cost.append(maxi(0, int(amount)))
		else:
			skipped += 1
	# kolejka (#527): tylko technologie, które da się dodać przy trwającym badaniu, najwyżej waiting_capacity
	for entry: Variant in d.get("queue", []) as Array:
		var code := str(entry)
		var next_ok := not is_done(code) or (TechTree.is_leveled(code) and level(code) < TechTree.max_level_any(code))
		if is_busy() and TechTree.has(code) and next_ok and missing(code).is_empty() and not is_planned(code) \
				and not RulerPerks.tech_codes().has(code) and queue.size() < waiting_capacity():
			queue.append(code)
		else:
			skipped += 1
	return skipped
