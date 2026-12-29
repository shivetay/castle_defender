class_name Scouting
extends RefCounted
## Zwiad (#28): misja z Chaty tropicieli (od S3 Domu zwiadowców) na zamek z ekranu wyboru celu.
## Zwiad to same informacje, bez animacji na mapie. Zwiadowcy (Tropiciele, Zwiadowcy) wychodzą
## z armii na czas misji, a po jej końcu wracają wszyscy, część albo nikt. Raport (wynik, procent
## odsłoniętego zamku) czeka w budynku i na karcie celu, a plan ataku odsłania według niego
## fragment zamku-celu (ScoutIntel).
##
## Naraz idzie jedna misja. Wynik wynika z seeda misji (PixelCanvas.hash2 i RandomNumberGenerator
## z jawnym seedem), więc ta sama misja zawsze kończy się tak samo, także po wczytaniu zapisu.
## Zwiad na zamek-bota liczy klient. Zwiad na gracza liczy serwer (`public.begin_scout`): misja ma
## wtedy `remote_id`, klient jej nie rozstrzyga, a wynik, ocalałych i odsłonięte dane bierze z raportu
## serwera po końcu misji (apply_reports, ScoutNet).
## Stan (misja i raporty) jest w zapisie gry (SaveGame, klucz "scout").

enum Result { OK, NO_BUILDING, NO_TECH, NO_SCOUTS, BUSY, NO_RESOURCES, BAD_TARGET }
## Stan zwiadu na jeden cel (#576): bez zwiadu, misja w drodze, raport z danymi, raport bez danych.
enum Mark { NONE, BUSY, INTEL, NO_INTEL }

const MESSAGES: Array[String] = ["", "Najpierw zbuduj Stanicę zwiadu", "Najpierw zbadaj S1 Tropiciele",
		"Brak zwiadowców: wyszkol Tropiciela", "Zwiadowcy są już w drodze", "Brak surowców na zwiad",
		"Tego celu nie da się zwiadować"]
## Technologia bazowa zwiadu i ta, która go poprawia.
const BASE_TECH := "S1"
const BETTER_TECH := "S3"
## Najwięcej raportów w pamięci (najstarsze wypadają).
const MAX_REPORTS := 10
## Misja na gracza, której raportu serwer nie zna tyle po jej końcu, przepada (zwiadowcy wracają).
const LOST_MISSION_MS := 24 * 3600 * 1000
## Tyle po końcu zwiadu serwer odsłania zamek gracza w planie ataku (`start_attack`); raport o bocie się nie starzeje.
const INTEL_MS := 24 * 3600 * 1000


class Mission:
	extends RefCounted
	var target_key := ""
	var target_name := ""
	## Wysłani zwiadowcy: rodzaj jednostki → liczba.
	var units: Dictionary[int, int] = {}
	var duration := 0
	var start_ms := 0
	var seed_value := 0
	## Czy przy wysłaniu było S3 i ile Wież sygnałowych ma cel.
	var s3 := false
	var towers := 0
	## Poziom budynku zwiadu przy wysłaniu (#392): ulepszenie w trakcie misji nie zmienia jej wyniku.
	var level := 1
	## Id misji na serwerze (zwiad na gracza); pusty: misję rozstrzyga klient (zamek-bot).
	var remote_id := ""
	## Zwiad z karty Odwetu (#41): id ataku, który mści; pusty przy zwykłym celu.
	var revenge_of := ""
	## Władca celu z jego karty (Target.ruler), dla wyglądu zamku w planie ataku.
	var ruler := Rulers.DEFAULT

	func is_remote() -> bool:
		return not remote_id.is_empty()

	func sent() -> int:
		var n := 0
		for u: int in units:
			n += units[u]
		return n

	func finish_ms() -> int:
		return start_ms + ScoutConfig.duration_ms(duration)


class Report:
	extends RefCounted
	var target_key := ""
	var target_name := ""
	var outcome := 0
	## Ile procent zamku odsłania raport (0: bez danych).
	var percent := 0
	var sent := 0
	var returned := 0
	var finished_ms := 0
	## Seed obszaru odsłonięcia (ScoutIntel.region).
	var region_seed := 0
	## Odsłonięte dane z serwera (zwiad na gracza, ScoutIntel.from_server); przy bocie puste.
	var intel: Dictionary = {}
	## Id ataku do Odwetu z misji (Mission.revenge_of), żeby Atakuj z okna raportu było Odwetem.
	var revenge_of := ""
	## Władca celu z misji (Mission.ruler); w starych raportach domyślny.
	var ruler := Rulers.DEFAULT
	## Raport czeka na decyzję gracza (ikona oka przy portrecie, ScoutNotice): Atakuj albo Odrzuć.
	var unseen := false

	func has_intel() -> bool:
		return percent > 0

	## Dane o graczu starsze niż INTEL_MS: plan ataku pokaże już tylko mgłę.
	func is_stale(now_ms: int) -> bool:
		return not target().is_bot and now_ms >= finished_ms + INTEL_MS

	## Cel ataku z raportu: tyle, ile trzeba do startu ataku (bot po numerze, gracz po id, nazwa, Odwet i władca).
	func target() -> TargetSearch.Target:
		var t := TargetSearch.Target.new()
		t.castle_name = target_name
		t.revenge_of = revenge_of
		t.ruler = ruler
		t.is_bot = target_key.begins_with("bot:")
		if t.is_bot:
			t.bot_idx = int(target_key.trim_prefix("bot:"))
		else:
			t.player_id = target_key.trim_prefix("gracz:")
		return t


var mission: Mission = null
## Raporty od najstarszego; na jeden cel jeden raport (nowszy zastępuje starszy).
var reports: Array[Report] = []
## Licznik misji do seeda (każda misja ma inny seed).
var missions_sent := 0


func is_busy() -> bool:
	return mission != null


func remaining_ms(now_ms: int) -> int:
	return maxi(0, mission.finish_ms() - now_ms) if mission != null else 0


func report_for(target_key: String) -> Report:
	for r in reports:
		if r.target_key == target_key:
			return r
	return null


## Raport na cel, z którego plan ataku coś jeszcze pokaże: bez raportu o graczu starszego niż INTEL_MS.
func current_report(target_key: String, now_ms: int) -> Report:
	var rep := report_for(target_key)
	return null if rep == null or rep.is_stale(now_ms) else rep


## Atak na cel `target_key` ruszył: raport jest zużyty, a następny atak wymaga nowego zwiadu. Misja w drodze zostaje.
func use_report(target_key: String) -> void:
	var rep := report_for(target_key)
	if rep != null:
		reports.erase(rep)


## Najnowszy raport bez decyzji gracza (ikona oka przy portrecie) albo null.
func unseen_report() -> Report:
	for i in range(reports.size() - 1, -1, -1):
		if reports[i].unseen:
			return reports[i]
	return null


## Stan zwiadu na cel `target_key` (#576). Misja w drodze ma pierwszeństwo przed starszym raportem,
## a raport o graczu po INTEL_MS się nie liczy.
func mark_for(target_key: String, now_ms: int) -> int:
	if mission != null and mission.target_key == target_key:
		return Mark.BUSY
	var rep := current_report(target_key, now_ms)
	if rep == null:
		return Mark.NONE
	return Mark.INTEL if rep.has_intel() else Mark.NO_INTEL


## Krótki napis stanu zwiadu na karcie celu (#576), `percent` tylko przy raporcie z danymi.
static func card_text(mark: int, percent: int) -> String:
	match mark:
		Mark.BUSY:
			return Lang.t("Zwiad w drodze")
		Mark.INTEL:
			return Lang.t("Zwiad: %d%% zamku") % percent
		Mark.NO_INTEL:
			return Lang.t("Zwiad: bez danych")
	return Lang.t("Bez zwiadu")




## Krótka linia zwiadu na karcie generała (#673), z tych samych danych co plan_short, np. „Zwiad 35%”.
static func plan_short(intel: ScoutIntel, rep: Report) -> String:
	if intel == null or intel.is_empty():
		return Lang.t("Zwiad nieudany") if rep != null else Lang.t("Bez zwiadu")
	if rep != null and rep.has_intel():
		return Lang.t("Zwiad %d%%") % rep.percent
	return Lang.t("Zwiad: część")


## Linia okna wyniku (#576): czy atak szedł ze zwiadem, z tych samych danych co plan_short.
static func result_note(intel: ScoutIntel, rep: Report) -> String:
	if intel == null or intel.is_empty():
		return Lang.t("Atak bez zwiadu")
	if rep != null and rep.has_intel():
		return Lang.t("Atak ze zwiadem (%d%%)") % rep.percent
	return Lang.t("Atak ze zwiadem")


## Najwyższy poziom Stanicy zwiadu (Domu zwiadowców) na zamku; 0: nie ma jej albo dopiero powstaje.
static func building_level(grid: BuildGrid) -> int:
	var level := 0
	for id: int in grid.buildings:
		if grid.kinds[id] == BuildingTypes.Kind.SCOUT_HOUSE:
			level = maxi(level, grid.levels[id])
	return level


## Zwiadowcy gotowi do misji (rodzaj → liczba), najwyżej ScoutConfig.MAX_SCOUTS, najpierw Tropiciele.
static func available(recruitment: Recruitment) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	var left := ScoutConfig.MAX_SCOUTS
	for u in ScoutConfig.SCOUT_UNITS:
		var n := mini(recruitment.army_of(u), left)
		if n > 0:
			out[u] = n
			left -= n
	return out


static func count_of(units: Dictionary[int, int]) -> int:
	var n := 0
	for u: int in units:
		n += units[u]
	return n


## Czemu nie da się teraz wysłać zwiadu (Result.OK: da się). Bez sprawdzania celu.
func check(grid: BuildGrid, research: Research, recruitment: Recruitment, economy: Economy) -> Result:
	if building_level(grid) < 1:
		return Result.NO_BUILDING
	if research == null or not research.is_done(BASE_TECH):
		return Result.NO_TECH
	if is_busy():
		return Result.BUSY
	var units := available(recruitment)
	if units.is_empty():
		return Result.NO_SCOUTS
	if economy != null and not economy.can_afford(ScoutConfig.cost(count_of(units))):
		return Result.NO_RESOURCES
	return Result.OK


## Wysyła zwiad na cel `target_key` (np. „bot:3”) na `duration` (indeks ScoutConfig.DURATION_S).
## Zwiadowcy wychodzą z armii, koszt schodzi z magazynu. `towers`: Wieże sygnałowe celu.
func send(target_key: String, target_name: String, duration: int, world_seed: int, now_ms: int,
		grid: BuildGrid, research: Research, recruitment: Recruitment, economy: Economy, towers: int = 0) -> Result:
	if target_key.is_empty():
		return Result.BAD_TARGET
	var r := check(grid, research, recruitment, economy)
	if r != Result.OK:
		return r
	var units := available(recruitment)
	if economy != null and not economy.spend(ScoutConfig.cost(count_of(units))):
		return Result.NO_RESOURCES
	for u: int in units:
		_take(recruitment, u, units[u])
	var m := Mission.new()
	m.target_key = target_key
	m.target_name = target_name
	m.units = units
	m.duration = clampi(duration, 0, ScoutConfig.duration_count() - 1)
	m.start_ms = now_ms
	m.s3 = research.is_done(BETTER_TECH)
	m.towers = maxi(0, towers)
	m.level = building_level(grid)
	missions_sent += 1
	m.seed_value = mission_seed(world_seed, missions_sent, target_key)
	mission = m
	return Result.OK


## Zwiad na gracza przyjęty przez serwer (#28): zwiadowcy `units` z odpowiedzi wychodzą z armii,
## koszt schodzi z magazynu, a misja kończy się za `remaining_ms` i czeka na raport serwera.
func start_remote(remote_id: String, target_key: String, target_name: String, duration: int, units: Dictionary[int, int],
		remaining_ms: int, now_ms: int, recruitment: Recruitment, economy: Economy) -> void:
	var taken: Dictionary[int, int] = {}
	for u: int in units:
		var n := mini(units[u], recruitment.army_of(u))
		if n > 0:
			_take(recruitment, u, n)
			taken[u] = n
	if economy != null:
		var cost := ScoutConfig.cost(count_of(taken))
		for res in cost.size():
			economy.amounts[res] = maxi(0, economy.amounts[res] - cost[res])
	var m := Mission.new()
	m.remote_id = remote_id
	m.target_key = target_key
	m.target_name = target_name
	m.units = taken
	m.duration = clampi(duration, 0, ScoutConfig.duration_count() - 1)
	m.start_ms = now_ms + maxi(0, remaining_ms) - ScoutConfig.duration_ms(m.duration)
	missions_sent += 1
	mission = m


## Czy misja na gracza już się skończyła i czeka na raport serwera.
func remote_due(now_ms: int) -> bool:
	return mission != null and mission.is_remote() and now_ms >= mission.finish_ms()


## Raporty z serwera (ScoutNet.parse_reports): kończy misję na gracza, gdy jej raport jest gotowy.
## Ocaleli według serwera wracają do armii. Zwraca raport właśnie skończonej misji albo null.
func apply_reports(rows: Array[Dictionary], recruitment: Recruitment, now_ms: int) -> Report:
	if mission == null or not mission.is_remote():
		return null
	for row in rows:
		if str(row.get("id", "")) != mission.remote_id:
			continue
		if not bool(row.get("finished", false)):
			return null
		var rep := Report.new()
		rep.target_key = mission.target_key
		rep.target_name = mission.target_name
		rep.outcome = int(row["outcome"])
		rep.sent = mission.sent()
		rep.returned = mini(int(row["returned"]), rep.sent)
		rep.percent = int(row["percent"])
		rep.finished_ms = mini(mission.finish_ms(), now_ms)
		rep.intel = row.get("intel", {}) as Dictionary
		if ScoutIntel.from_server(rep.intel).is_empty():
			rep.percent = 0
			rep.intel = {}
		rep.revenge_of = mission.revenge_of
		rep.ruler = mission.ruler
		rep.unseen = true
		_return_units(recruitment, mission.units, rep.returned)
		mission = null
		_store(rep)
		return rep
	if now_ms > mission.finish_ms() + LOST_MISSION_MS:
		# serwer nie zna już tej misji (np. po dobie): zwiadowcy wracają bez raportu
		_return_units(recruitment, mission.units, mission.sent())
		mission = null
	return null


## Seed misji: świat gracza, numer misji i cel.
static func mission_seed(world_seed: int, number: int, target_key: String) -> int:
	return PixelCanvas.hash2(world_seed, number, target_key.hash() & 0xffff) & 0x7fffffff


## Wynik misji `m` (bez zmiany stanu): raport z wynikiem, procentem i ocalałymi.
static func resolve(m: Mission) -> Report:
	var rng := RandomNumberGenerator.new()
	rng.seed = m.seed_value
	var roll := rng.randi_range(0, 99)
	var outcome := ScoutConfig.outcome_for_roll(roll, ScoutConfig.chances(m.s3, m.towers))
	var rep := Report.new()
	rep.target_key = m.target_key
	rep.target_name = m.target_name
	rep.outcome = outcome
	rep.sent = m.sent()
	rep.returned = ScoutConfig.survivors(outcome, rep.sent)
	rep.percent = ScoutConfig.report_percent(outcome, ScoutConfig.reveal_percent(m.duration, rep.sent, m.s3, m.level))
	rep.finished_ms = m.finish_ms()
	rep.region_seed = rng.randi() & 0x7fffffff
	return rep


## Kończy misję, gdy minął jej czas: ocaleli wracają do armii, raport trafia do listy.
## Zwraca raport właśnie skończonej misji albo null.
func update(now_ms: int, recruitment: Recruitment) -> Report:
	if mission == null or mission.is_remote() or now_ms < mission.finish_ms():
		return null
	var rep := resolve(mission)
	rep.unseen = true
	_return_units(recruitment, mission.units, rep.returned)
	mission = null
	_store(rep)
	return rep


func _store(rep: Report) -> void:
	var old := report_for(rep.target_key)
	if old != null:
		reports.erase(old)
	reports.append(rep)
	while reports.size() > MAX_REPORTS:
		reports.remove_at(0)


## Zabiera `count` jednostek `unit` z oddziałów armii, od ostatnich oddziałów.
static func _take(recruitment: Recruitment, unit: int, count: int) -> void:
	var left := count
	var list := recruitment.squads_of(unit)
	for i in range(list.size() - 1, -1, -1):
		var s := list[i]
		var n := mini(s.count, left)
		s.count -= n
		left -= n
		if left <= 0:
			break
	var ids: Array[int] = []
	var alive: Array[int] = []
	for s in recruitment.squads:
		ids.append(s.id)
		alive.append(s.count)
	# usuwa puste oddziały bez szkolenia (ta sama zasada co po bitwie)
	recruitment.apply_losses(ids, alive)


## Ocaleli (`returned` z wysłanych) wracają do oddziałów swojego rodzaju; najpierw Tropiciele.
static func _return_units(recruitment: Recruitment, units: Dictionary[int, int], returned: int) -> void:
	var left := returned
	for u in ScoutConfig.SCOUT_UNITS:
		if left <= 0 or not units.has(u):
			continue
		var n := mini(units[u], left)
		left -= n
		while n > 0:
			var id := recruitment.default_squad(u)
			if id == Recruitment.NEW_SQUAD:
				id = recruitment.add_squad(u, 0)
			var s := recruitment.squad(id)
			var put := mini(n, recruitment.free_in_squad(id))
			if put <= 0:
				# pełny oddział z miejscami zajętymi przez szkolenie: nowy oddział
				id = recruitment.add_squad(u, 0)
				s = recruitment.squad(id)
				put = mini(n, RecruitmentConfig.SQUAD_SIZE)
			s.count += put
			n -= put


## Tekst wyniku raportu (karta budynku i karta celu).
static func report_text(rep: Report) -> String:
	match rep.outcome:
		ScoutConfig.Outcome.SUCCESS:
			return Lang.t("Zwiad: %d%% zamku, wrócili %d/%d") % [rep.percent, rep.returned, rep.sent]
		ScoutConfig.Outcome.PARTIAL:
			return Lang.t("Zwiad częściowy: %d%%, wrócili %d/%d") % [rep.percent, rep.returned, rep.sent]
		ScoutConfig.Outcome.ESCAPED:
			return Lang.t("Zwiad wykryty: bez danych, wrócili %d/%d") % [rep.returned, rep.sent]
	return Lang.t("Zwiad nieudany: zginęli %d/%d") % [rep.sent - rep.returned, rep.sent]


# --- Zapis ------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	var reps: Array = []
	for r in reports:
		reps.append({"key": r.target_key, "name": r.target_name, "outcome": r.outcome, "percent": r.percent,
				"sent": r.sent, "returned": r.returned, "at": r.finished_ms, "region": r.region_seed,
				"intel": r.intel, "revenge": r.revenge_of, "ruler": r.ruler, "unseen": r.unseen})
	var d := {"sent": missions_sent, "reports": reps}
	if mission != null:
		var units: Array = []
		for u: int in mission.units:
			units.append([u, mission.units[u]])
		d["mission"] = {"key": mission.target_key, "name": mission.target_name, "units": units,
				"duration": mission.duration, "start_ms": mission.start_ms, "seed": mission.seed_value,
				"s3": mission.s3, "towers": mission.towers, "level": mission.level, "remote": mission.remote_id,
				"revenge": mission.revenge_of, "ruler": mission.ruler}
	return d


## Wczytuje stan z zapisu; złe wpisy pomija. Start misji z przyszłości (przestawiony zegar)
## przesuwa na `now_ms`. Zwraca liczbę pominiętych wpisów.
func load_data(d: Dictionary, now_ms: int) -> int:
	mission = null
	reports.clear()
	missions_sent = maxi(0, int(d.get("sent", 0)))
	var skipped := 0
	var raw_reps: Variant = d.get("reports", [])
	if raw_reps is Array:
		for e: Variant in raw_reps as Array:
			var rep := _report_from(e)
			if rep == null:
				skipped += 1
				continue
			_store(rep)
	var raw: Variant = d.get("mission")
	if raw is Dictionary:
		var m := _mission_from(raw as Dictionary, now_ms)
		if m == null:
			skipped += 1
		else:
			mission = m
	return skipped


## Władca celu z zapisu; nieznany albo z zapisu bez tego pola: domyślny.
static func _ruler_from(d: Dictionary) -> String:
	var id := str(d.get("ruler", ""))
	return id if Rulers.is_known(id) else Rulers.DEFAULT


static func _report_from(e: Variant) -> Report:
	if not e is Dictionary:
		return null
	var d := e as Dictionary
	var key := str(d.get("key", ""))
	var outcome := int(d.get("outcome", -1))
	if key.is_empty() or outcome < 0 or outcome >= ScoutConfig.OUTCOME_NAMES.size():
		return null
	var rep := Report.new()
	rep.target_key = key
	rep.target_name = str(d.get("name", ""))
	rep.outcome = outcome
	rep.percent = clampi(int(d.get("percent", 0)), 0, ScoutConfig.MAX_PERCENT)
	rep.sent = clampi(int(d.get("sent", 0)), 0, ScoutConfig.MAX_SCOUTS)
	rep.returned = clampi(int(d.get("returned", 0)), 0, rep.sent)
	rep.finished_ms = int(d.get("at", 0))
	rep.region_seed = int(d.get("region", 0)) & 0x7fffffff
	var intel: Variant = d.get("intel", {})
	rep.intel = intel as Dictionary if intel is Dictionary else {}
	rep.revenge_of = str(d.get("revenge", ""))
	rep.ruler = _ruler_from(d)
	rep.unseen = bool(d.get("unseen", false))
	return rep


static func _mission_from(d: Dictionary, now_ms: int) -> Mission:
	var key := str(d.get("key", ""))
	var raw_units: Variant = d.get("units", [])
	if key.is_empty() or not raw_units is Array:
		return null
	var m := Mission.new()
	for e: Variant in raw_units as Array:
		if not e is Array or (e as Array).size() < 2:
			return null
		var u := int((e as Array)[0])
		var n := int((e as Array)[1])
		if not ScoutConfig.is_scout(u) or n < 1 or m.units.has(u):
			return null
		m.units[u] = n
	if m.units.is_empty() or count_of(m.units) > ScoutConfig.MAX_SCOUTS:
		return null
	m.target_key = key
	m.target_name = str(d.get("name", ""))
	m.duration = clampi(int(d.get("duration", 0)), 0, ScoutConfig.duration_count() - 1)
	m.start_ms = mini(int(d.get("start_ms", 0)), now_ms)
	m.seed_value = int(d.get("seed", 0)) & 0x7fffffff
	m.s3 = bool(d.get("s3", false))
	m.towers = maxi(0, int(d.get("towers", 0)))
	m.level = clampi(int(d.get("level", 1)), 1, Ages.MAX_TOTAL_LEVEL)
	m.remote_id = str(d.get("remote", ""))
	m.revenge_of = str(d.get("revenge", ""))
	m.ruler = _ruler_from(d)
	return m
