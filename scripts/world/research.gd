class_name Research
extends RefCounted
## Stan badań: zbadane technologie, trwające badanie (z U10 Kwatermistrzostwo dwa naraz, #1253, ADR 0218) i wspólna
## kolejka czekających (#527, ADR 0102). Koszt
## pobiera się przy rozpoczęciu albo dodaniu do kolejki, a badanie kończy się w czasie zegarowym, więc trwa też,
## gdy gra jest w tle albo zamknięta; czekające startuje w chwili, gdy zwolni się miejsce. Do kolejki trafia tylko
## technologia, którą dałoby się zacząć przy wolnym badaczu (wymagania już zbadane), bez perków władcy.
## Technologię można badać, gdy gra jest w jej epoce (lub późniejszej) i zbadano wszystkie
## technologie, których wymaga, a na zamku stoi budynek badań jej gałęzi (#165, np. Atak w Koszarach,
## ResearchConfig.research_building). Doktryny z poziomami (TechTree.LEVELED_DOCTRINES) bada się
## ponownie na kolejne poziomy, do TechTree.max_level w epoce zamku, tak samo TechTree.AGE_LEVELED (ADR 0244). Efekty działają razem z budynkami,
## jednostkami i bitwą; premia do produkcji (G1, G2) rośnie z poziomem doktryny.

enum Result { OK, BUSY, ALREADY_DONE, WRONG_AGE, MISSING_REQUIREMENTS, NO_RESOURCES, UNKNOWN, NO_BUILDING, MAX_LEVEL,
		RULER_PERK_LOCKED, QUEUED, PERK_NOT_QUEUED, NOT_QUEUED, SLOTS_MAX, NO_GOLD_SLOT }

## Komunikaty dla gracza (indeks = Result).
const MESSAGES: Array[String] = ["", "Kolejka badań pełna", "Już zbadane", "Wymaga późniejszej epoki",
		"Najpierw zbadaj wymagane technologie", "Brak surowców", "Nieznana technologia",
		"Najpierw postaw budynek badań", "Najwyższy poziom w tej epoce", "Wybrano już umiejętność władcy",
		"Już w kolejce badań", "Umiejętność władcy bez kolejki", "Nie ma w kolejce", "Kupiono już wszystkie miejsca",
		"Za mało złota"]

## Trwające badanie: koszt i czas z chwili rozpoczęcia.
class Job extends RefCounted:
	var code := ""
	var start_ms := 0
	var duration_ms := 0
	var cost: Array[int] = []

	func _init(p_code: String, p_start_ms: int, p_duration_ms: int, p_cost: Array[int]) -> void:
		code = p_code
		start_ms = p_start_ms
		duration_ms = p_duration_ms
		cost = p_cost

	func finish_ms() -> int:
		return start_ms + duration_ms

	func remaining_ms(now_ms: int) -> int:
		return maxi(0, finish_ms() - now_ms)

	## Postęp w promilach.
	func progress_permille(now_ms: int) -> int:
		@warning_ignore("integer_division")
		return clampi((now_ms - start_ms) * 1000 / maxi(1, duration_ms), 0, 1000)

	func save_data() -> Dictionary:
		return {"code": code, "start_ms": start_ms, "duration_ms": duration_ms, "cost": cost.duplicate()}


## Zbadane kody (kod → true).
var done: Dictionary = {}
## Poziomy doktryn ponad pierwszy (kod → poziom od 2, TechTree.LEVELED_DOCTRINES). Zbadana technologia
## bez wpisu ma poziom 1.
var levels: Dictionary = {}
## Trwające badania w kolejności startu, najwyżej researchers().
var jobs: Array[Job] = []
## Kody czekające za trwającymi badaniami, w kolejności startu (#527). Koszt jest już pobrany.
var queue: Array[String] = []
## Złoto zapłacone za czekające technologie przejścia epoki (kod → zł, ADR 0255): zwrot oddaje tyle, także po zmianie ceny.
## Serwer liczy zwrot z tego samego pola zapisu (`private.gold_price_rows`).
var queue_gold: Dictionary[String, int] = {}
## Miejsca czekające dokupione za złoto (0..ResearchConfig.MAX_EXTRA_SLOTS, #527). Zostają na stałe.
var extra_slots := 0
## Władca gracza (#1390, Rulers.innate_id): Zegarmistrz skraca badania. Ustawia go main z profilu; nie trafia do zapisu.
var ruler := ""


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


## Ile badań może trwać naraz. Serwer liczy tak samo (`private.researchers`).
func researchers() -> int:
	return ResearchConfig.MAX_RESEARCHERS if is_done(ResearchConfig.SECOND_RESEARCH_TECH) else ResearchConfig.RESEARCHERS


func is_busy() -> bool:
	return not jobs.is_empty()


## Czy następne badanie musi czekać w kolejce.
func is_full() -> bool:
	return jobs.size() >= researchers()


## Trwające badanie technologii `code` albo null.
func job_of(code: String) -> Job:
	for job in jobs:
		if job.code == code:
			return job
	return null


## Trwające badanie, które skończy się najwcześniej (przy remisie wcześniej rozpoczęte), albo null.
func next_done() -> Job:
	var best: Job = null
	for job in jobs:
		if best == null or job.finish_ms() < best.finish_ms():
			best = job
	return best


## Kod trwającego perku władcy albo pusty napis; naraz trwa najwyżej jeden (check).
func active_perk() -> String:
	for job in jobs:
		if RulerPerks.tech_codes().has(job.code):
			return job.code
	return ""


## Ile badań może czekać w kolejce: darmowe miejsca i dokupione za złoto.
func waiting_capacity() -> int:
	return ResearchConfig.FREE_WAITING + extra_slots


## Czy `code` trwa albo czeka w kolejce.
func is_planned(code: String) -> bool:
	return job_of(code) != null or queue.has(code)


## Ile badań trwa i czeka razem (plakietka zakładki Badania w Kolejce, #1243).
func planned_count() -> int:
	return jobs.size() + queue.size()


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


## Chwila najbliższego końca badania (unix, ms); -1, gdy nic się nie bada.
func finish_ms() -> int:
	return next_done().finish_ms() if is_busy() else -1


## Ile poziomów doktryn (TechTree.DOCTRINES) epoki `tech_age` zbadano, właśnie się bada albo czeka w kolejce
## (#527). Od tego rośnie koszt kolejnej doktryny i kolejnego poziomu.
func doctrine_step(tech_age: int) -> int:
	var n := 0
	for code: String in done:
		if TechTree.is_doctrine(code) and TechTree.age(code) == tech_age:
			n += level(code)
	for code in TechTree.DOCTRINES:
		if is_planned(code) and TechTree.age(code) == tech_age:
			n += 1
	return n


## Koszt rozpoczęcia technologii `code` przy obecnym stanie badań: z miejsca w drzewku (ResearchConfig.tech_cost,
## ADR 0125), a dla doktryny koszt epoki rosnący z każdą wcześniejszą doktryną tej epoki. Silniejsza umiejętność
## władcy przy zamianie dokłada opłatę w złocie (RulerPerks.swap_gold).
func cost_of(code: String) -> Array[int]:
	var a := TechTree.age(code)
	var out := ResearchConfig.doctrine_cost(a, doctrine_step(a)) if TechTree.is_doctrine(code) \
			else _own_cost(code)
	out[EconomyConfig.Res.GOLD] += RulerPerks.swap_gold(code, done)
	return out


## Czas badania technologii `code` z miejsca w drzewku (ResearchConfig.tech_time_ms, ADR 0125), z Uczonym (#644)
## krótszy (RulerPerks.research_time_ms), a potem z G36 Organizacja pracy (ResearchConfig.work_cut, ADR 0244)
## i z Zegarmistrzem (Rulers.research_ms). Liczy się przy starcie badania, więc trwające badanie się nie zmienia,
## a czekające startuje z perkiem z chwili końca poprzedniego (update).
func time_of(code: String) -> int:
	var base := ResearchConfig.step_time_ms(level(code) + 1) if TechTree.AGE_LEVELED.has(code) else ResearchConfig.tech_time_ms(code)
	@warning_ignore("integer_division")
	var ms := RulerPerks.research_time_ms(base, ruler_perk()) * (100 - ResearchConfig.work_cut(self)) / 100
	return Rulers.research_ms(ms, ruler)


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
	if RulerPerks.is_locked(code, done, active_perk()):
		return Result.RULER_PERK_LOCKED
	if is_planned(code):
		return Result.QUEUED
	if RulerPerks.tech_codes().has(code) and (is_full() or not active_perk().is_empty()):
		return Result.PERK_NOT_QUEUED
	if is_full() and queue.size() >= waiting_capacity():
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


## Rozpoczyna badanie: pobiera koszt i zapamiętuje czas zakończenia. Gdy nie ma wolnego miejsca,
## dodaje technologię na koniec kolejki (#527); zacznie się w chwili końca któregoś z trwających badań.
func start(code: String, current_age: int, economy: Economy, now_ms: int, grid: BuildGrid = null) -> Result:
	var result := check(code, current_age, grid)
	if result != Result.OK:
		return result
	var price := cost_of(code)
	var duration := time_of(code)
	if not economy.spend(price):
		return Result.NO_RESOURCES
	if is_full():
		queue.append(code)
		if ResearchConfig.gate_gold(code) > 0:
			queue_gold[code] = price[EconomyConfig.Res.GOLD]
	else:
		jobs.append(Job.new(code, now_ms, duration, price))
	return Result.OK


## Koszt pobrany za czekające badanie `code` (#527): zwykła technologia kosztuje cost_of jak przy wolnym badaczu,
## a doktryna najwyższy opłacony krok swojej epoki, bo koszt doktryn zależy tylko od ich liczby. Serwer zwraca
## tyle samo (`private.research_refund`).
func queued_cost(code: String) -> Array[int]:
	var a := TechTree.age(code)
	if TechTree.is_doctrine(code):
		return ResearchConfig.doctrine_cost(a, doctrine_step(a) - 1)
	var out := _own_cost(code)
	if queue_gold.has(code):
		out[EconomyConfig.Res.GOLD] = queue_gold[code]
	return out


## Koszt technologii spoza puli doktryn: następny poziom TechTree.AGE_LEVELED (ADR 0244) albo miejsce w drzewku.
func _own_cost(code: String) -> Array[int]:
	if TechTree.AGE_LEVELED.has(code):
		return ResearchConfig.step_cost(code, level(code) + 1)
	return ResearchConfig.tech_cost(code)


## Anuluje czekające badanie i zwraca jego koszt (queued_cost). Trwającego badania nie da się anulować.
func cancel(code: String, economy: Economy) -> Result:
	if not queue.has(code):
		return Result.NOT_QUEUED
	var refund := queued_cost(code)
	queue.erase(code)
	queue_gold.erase(code)
	for res in refund.size():
		economy.add(res, refund[res])
	return Result.OK


## Kończy najwcześniejsze badanie, którego czas minął, i w chwili jego końca startuje czekające na wolnych miejscach
## (po zbadaniu U10 dwa). Zwraca kod ukończonej technologii albo pusty napis; przy dwóch gotowych woła się ją ponownie.
func update(now_ms: int) -> String:
	var job := next_done()
	if job == null or job.finish_ms() > now_ms:
		return ""
	if is_done(job.code):
		levels[job.code] = level(job.code) + 1
	else:
		done[job.code] = true
	jobs.erase(job)
	while not queue.is_empty() and not is_full():
		var next := queue[0]
		var price := queued_cost(next)
		queue.remove_at(0)
		queue_gold.erase(next)
		jobs.append(Job.new(next, job.finish_ms(), time_of(next), price))
	return job.code


## Pola trwających badań w zapisie, w kolejności startu; drugie jest tylko z U10.
const ACTIVE_KEYS: Array[String] = ["active", "active2"]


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
	for i in jobs.size():
		d[ACTIVE_KEYS[i]] = jobs[i].save_data()
	if not queue.is_empty():
		d["queue"] = queue.duplicate()
	if not queue_gold.is_empty():
		d["queue_gold"] = queue_gold.duplicate()
	if extra_slots > 0:
		d["extra_slots"] = extra_slots
	return d


## Wczytuje stan z save_data(). Nieznane kody są pomijane; zwraca liczbę pominiętych wpisów.
func load_data(d: Dictionary, now_ms: int) -> int:
	done.clear()
	levels.clear()
	jobs.clear()
	queue.clear()
	queue_gold.clear()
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
	for key in ACTIVE_KEYS:
		var a := d.get(key, {}) as Dictionary
		if a == null or a.is_empty():
			continue
		var code := str(a.get("code", ""))
		# trwające badanie wraca tylko wtedy, gdy spełnia wymagania jak przy check()
		if is_full() or not _can_plan(code) or (RulerPerks.tech_codes().has(code) and not active_perk().is_empty()):
			skipped += 1
			continue
		var price: Array[int] = []
		for amount: Variant in a.get("cost", []) as Array:
			price.append(maxi(0, int(amount)))
		jobs.append(Job.new(code, int(a.get("start_ms", now_ms)), maxi(0, int(a.get("duration_ms", 0))), price))
	# kolejka (#527): tylko technologie, które da się dodać przy trwającym badaniu, najwyżej waiting_capacity
	var raw_gold: Variant = d.get("queue_gold", {})
	var saved_gold := raw_gold as Dictionary if raw_gold is Dictionary else {}
	for entry: Variant in d.get("queue", []) as Array:
		var code := str(entry)
		if is_busy() and _can_plan(code) and not RulerPerks.tech_codes().has(code) and queue.size() < waiting_capacity():
			queue.append(code)
			var price := ResearchConfig.gate_gold(code)
			if price > 0:
				var was := ResearchConfig.gate_gold(code, ResearchConfig.OLD_GATE_GOLD)
				var paid: Variant = saved_gold.get(code)
				queue_gold[code] = clampi(int(paid), was, price) if paid is int or paid is float else was
		else:
			skipped += 1
	return skipped


## Czy zapisana technologia `code` może trwać albo czekać: istnieje, ma zbadane wymagania, nie jest już zaplanowana
## ani zbadana do końca.
func _can_plan(code: String) -> bool:
	var next_ok := not is_done(code) or (TechTree.is_leveled(code) and level(code) < TechTree.max_level_any(code))
	return TechTree.has(code) and next_ok and missing(code).is_empty() and not is_planned(code)
