extends SceneTree
## Pomiar odsetka wygranych atakującego (#1364, #723, ADR 0240): te same zamki, armie i seedy w dwóch wersjach gry,
## a potem porównanie bitwa po bitwie z progami z ADR 0240. Ręcznie, poza CI. Epoki puszcza się osobnymi procesami:
##   godot --headless --path . --script res://tools/win_rate.gd -- pomiar <epoka 1-6> <katalog> [bitew na zestaw]
##   godot --headless --path . --script res://tools/win_rate.gd -- raport <katalog>
##   godot --headless --path . --script res://tools/win_rate.gd -- porownaj <katalog przed> <katalog po>
## Pomiar zapisuje `epoka_<n>.csv`, wiersz na bitwę. „Przed” i „po” liczy się w dwóch checkoutach tym samym plikiem.
##
## Zamek mały to zamek-bot z początku epoki, duży to bot z końca epoki obudowany gospodarką i wytwórcami jak zamek
## gracza. Załoga jest z bota, w epokach V i VI przerzedzona (GARRISON). Armia to procent pełnej załogi (STRENGTHS): od przegranych do wygranych, bo przy samych
## przegranych albo wygranych różnicy między wersjami nie widać. Dlatego sam odsetek nie mówi, jak często wygrywa
## prawdziwy gracz; liczy się różnica między wersjami.
## Błąd zmiany zakłada niezależne bitwy, a w zestawie są tylko trzy zamki, więc prawdziwy jest trochę większy.
## Obie strony walczą bez generałów i perków, atakujący bez badań, z rozkazami domyślnymi i falami jak w grze.
@warning_ignore_start("integer_division")

const C := RecruitmentConfig.UnitClass
const U := UnitTypes.Unit
const HEADER := "epoka,zamek,armia,sila,nr,wygrana,sekundy,zniszczenia,koniec"
## Pierwsze pola wiersza, które wskazują tę samą bitwę w obu wersjach.
const KEY_FIELDS := 5
const CASTLES: Array[String] = ["maly", "duzy"]
## Rangi zamków-botów w epoce dla zamków z CASTLES; kolejne bitwy zestawu biorą kolejne rangi.
const RANKS := {"maly": [2, 4, 6], "duzy": [15, 17, 19]}
## Rodzaje budynków, którymi obrasta duży zamek (BuildingTypes.CATEGORIES), i ile sztuk każdego.
const EXTRA_CATEGORIES: Array[int] = [BuildingTypes.Category.ECONOMY, BuildingTypes.Category.PRODUCERS]
const EXTRA_COUNT := 4
const EXTRA_RING := 30
const INFANTRY := "piechota"
const ARTILLERY := "artyleria"
## Miejsca w armii jako procent pełnej załogi obrońcy.
const STRENGTHS: Array[int] = [60, 90, 120, 160, 220]
## Procent załogi bota, który zostaje w zamku, według epoki. W V i VI z pełną załogą atakujący nie wygrywa prawie nigdy.
const GARRISON: Array[int] = [100, 100, 100, 100, 50, 25]
## Machin w oddziale artylerii.
const GUNS := 4
const DEFAULT_BATTLES := 9
const REASONS: Array[String] = ["brak", "zniszczenie", "donzon", "polegli", "czas", "ucieczka"]

## Progi z ADR 0240, w punktach procentowych.
const MAX_MEAN_DROP := 3.0
const MAX_AGE_DROP := 6.0
const MAX_ARTILLERY_GAIN := 5.0
## Poniżej tylu procent wygranych „przed” spadku w epoce nie widać.
const MIN_WINS := 10.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var error := "Użycie: -- pomiar <epoka 1-6> <katalog> [bitew na zestaw] | raport <katalog> | porownaj <przed> <po>"
	if args.size() in [3, 4] and args[0] == "pomiar" and args[1].is_valid_int() \
			and int(args[1]) >= 1 and int(args[1]) <= Ages.COUNT \
			and (args.size() == 3 or (args[3].is_valid_int() and int(args[3]) > 0)):
		error = _measure(int(args[1]) - 1, args[2], int(args[3]) if args.size() == 4 else DEFAULT_BATTLES)
	elif args.size() == 2 and args[0] == "raport":
		var rows := read_dir(args[1])
		error = "Brak pomiarów w %s" % args[1] if rows.is_empty() else ""
		if error.is_empty():
			print(report(rows))
	elif args.size() == 3 and args[0] == "porownaj":
		var before := read_dir(args[1])
		var after := read_dir(args[2])
		error = mismatch(before, after)
		if error.is_empty():
			print(comparison(before, after))
	if not error.is_empty():
		printerr(error)
	quit(0 if error.is_empty() else 1)


# --- Bitwy -----------------------------------------------------------------------------------------------

func _measure(age: int, dir: String, battles: int) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("epoka_%d.csv" % (age + 1))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "Nie mogę zapisać %s" % path
	file.store_line(HEADER)
	for castle in CASTLES:
		for army in armies_of(age):
			for strength in STRENGTHS:
				for nr in battles:
					file.store_line(row_of(age, castle, army, strength, nr))
					file.flush()
	return ""


## Składy mierzone w epoce: artyleria dopiero, gdy epoka ją ma.
static func armies_of(age: int) -> Array[String]:
	var out: Array[String] = [INFANTRY]
	if not guns_of(age).is_empty():
		out.append(ARTILLERY)
	return out


static func row_of(age: int, castle: String, army: String, strength: int, nr: int) -> String:
	var b := battle_of(age, castle, army, strength, nr)
	b.run(BattleConfig.time_limit_ticks())
	var r := BattleResult.of(b)
	return "%d,%s,%s,%d,%d,%d,%d,%d,%s" % [age + 1, castle, army, strength, nr, 1 if r.won else 0,
			b.tick / BattleConfig.TICK_HZ, r.percent, REASONS[b.end_reason]]


## Bitwa zestawu numer `nr`. Seed zależy tylko od zestawu, więc obie wersje gry liczą tę samą bitwę.
static func battle_of(age: int, castle: String, army: String, strength: int, nr: int) -> Battle:
	var ranks: Array = RANKS[castle]
	var bot := castle_of(BotRoster.first_of_age(age) + int(ranks[nr % ranks.size()]), castle == "duzy")
	var limit := AttackPlan.max_squads(age)
	var people := 0
	for d: Array in bot.defenders:
		people += int(d[1])
		d[1] = maxi(1, int(d[1]) * GARRISON[age] / 100)
	var squads := army_of(age, army, mini(people * strength / 100,
			limit * BattleConfig.ATTACK_WAVES * RecruitmentConfig.SQUAD_SIZE))
	var sizes := waves_of(squads.size(), limit)
	var late: Array[int] = []
	if sizes.size() > 2:
		late = sizes
	var plan := AttackPlan.new()
	for i in squads.size():
		plan.add(i + 1, AttackPlan.default_manoeuvre(int(squads[i][0])))
	var seed_value := PixelCanvas.hash2(age * 1000 + strength, nr, (castle + army).hash()) & 0x7fffffff
	return BotBattle.create(bot, squads, seed_value, plan, Research.new(), null, RulerPerks.Perk.NONE,
			CastleDoctrine.Doctrine.NONE, Vector2i(sizes[0], limit), "", late)


## Zamek-bot `index`; `big` obudowuje go gospodarką i wytwórcami jego epoki.
static func castle_of(index: int, big: bool) -> BotCastle:
	var bot := BotRoster.generate(index)
	if not big:
		return bot
	var core := box_of(bot.grid)
	var level := BotRoster.building_level(index)
	for n in EXTRA_COUNT:
		for category in EXTRA_CATEGORIES:
			for kind in BuildingTypes.in_category(category):
				if BuildConfig.start_level(kind) > level:
					continue
				var limit := BuildConfig.count_limit(kind, level)
				if limit < 0 or bot.grid.kinds.values().count(kind) < limit:
					bot.grid.place(bot.grid.spot_around(core, kind, EXTRA_RING), kind,
							level if BuildingTypes.has_levels(kind) else 1)
	return bot


## Prostokąt całej zabudowy.
static func box_of(grid: BuildGrid) -> Rect2i:
	var box := Rect2i()
	for id: int in grid.buildings:
		box = grid.buildings[id] if not box.has_area() else box.merge(grid.buildings[id])
	return box


## Wielkości fal: kolejne pełne limity oddziałów epoki.
static func waves_of(squads: int, limit: int) -> Array[int]:
	var out: Array[int] = []
	while squads > 0:
		out.append(mini(squads, limit))
		squads -= limit
	return out


## Armia na `total` miejsc, w oddziałach po SQUAD_SIZE. W „artylerii” co trzeci oddział to działa (GUNS sztuk).
static func army_of(age: int, army: String, total: int) -> Array:
	var units: Array[int] = [unit_of(age, C.HEAVY), unit_of(age, C.LIGHT), unit_of(age, C.RANGED), unit_of(age, C.FAST)]
	var guns: Array[int] = []
	if army == ARTILLERY:
		guns = guns_of(age)
	var out: Array = []
	var men := 0
	var left := total
	while left > 0:
		if not guns.is_empty() and out.size() % 3 == 1:
			out.append([guns[(out.size() / 3) % guns.size()], GUNS])
		else:
			out.append([units[men % units.size()], mini(left, RecruitmentConfig.SQUAD_SIZE)])
			men += 1
		left -= RecruitmentConfig.SQUAD_SIZE
	return out


## Najnowsza jednostka klasy w epoce `age`, która sama walczy.
static func unit_of(age: int, unit_class: int) -> int:
	var best := -1
	for u in UnitTypes.UNITS.size():
		if UnitTypes.unit_class(u) == unit_class and UnitTypes.age(u) <= age and not UnitTypes.NOT_IN_DEFENSE.has(u) \
				and not AttackPlan.is_helper(u) and (best < 0 or UnitTypes.age(u) > UnitTypes.age(best)):
			best = u
	return best


## Artyleria najnowszej epoki do `age` włącznie; pusta, gdy epoka jeszcze jej nie ma.
static func guns_of(age: int) -> Array[int]:
	var out: Array[int] = []
	for u in BattleConfig.ARTILLERY:
		if UnitTypes.age(u) > age:
			continue
		if not out.is_empty() and UnitTypes.age(u) > UnitTypes.age(out[0]):
			out.clear()
		if out.is_empty() or UnitTypes.age(u) == UnitTypes.age(out[0]):
			out.append(u)
	return out


# --- Raport ----------------------------------------------------------------------------------------------

## Wiersze ze wszystkich plików `epoka_*.csv` katalogu: klucz bitwy → pola wiersza.
static func read_dir(dir: String) -> Dictionary:
	var rows := {}
	for age in Ages.COUNT:
		var path := dir.path_join("epoka_%d.csv" % (age + 1))
		if FileAccess.file_exists(path):
			rows.merge(parse(FileAccess.get_file_as_string(path)))
	return rows


static func parse(text: String) -> Dictionary:
	var rows := {}
	for line in text.split("\n", false):
		var f := line.strip_edges().split(",")
		if f.size() == HEADER.split(",").size() and f[0].is_valid_int():
			rows[",".join(f.slice(0, KEY_FIELDS))] = f
	return rows


## Pusty napis, gdy oba pomiary mają dokładnie te same bitwy.
static func mismatch(before: Dictionary, after: Dictionary) -> String:
	if before.is_empty() or after.is_empty():
		return "Brak pomiarów do porównania"
	if before.size() != after.size() or not before.has_all(after.keys()):
		return "Pomiary mają różne bitwy: %d i %d" % [before.size(), after.size()]
	return ""


## Klucze bitew epoki `age` (od 1), opcjonalnie tylko zamku `castle` i armii `army`.
static func pick(rows: Dictionary, age: int, castle: String = "", army: String = "") -> Array[String]:
	var out: Array[String] = []
	for key: String in rows:
		var f: PackedStringArray = rows[key]
		if int(f[0]) == age and (castle.is_empty() or f[1] == castle) and (army.is_empty() or f[2] == army):
			out.append(key)
	return out


## Średnia pola `field` w bitwach `keys`; wygrana (pole 5) wychodzi w procentach.
static func mean(rows: Dictionary, keys: Array[String], field: int) -> float:
	var sum := 0.0
	for key in keys:
		sum += float((rows[key] as PackedStringArray)[field])
	return sum / maxi(1, keys.size()) * (100.0 if field == 5 else 1.0)


static func ages_in(rows: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for age in range(1, Ages.COUNT + 1):
		if not pick(rows, age).is_empty():
			out.append(age)
	return out


## Tabela Markdown jednego pomiaru.
static func report(rows: Dictionary) -> String:
	var out: PackedStringArray = ["| Epoka | Zamek | Armia | Bitwy | Wygrane | Czas | Zniszczenia | Koniec czasu |",
			"|---|---|---|---|---|---|---|---|"]
	for age in ages_in(rows):
		for castle in CASTLES:
			for army: String in [INFANTRY, ARTILLERY]:
				var keys := pick(rows, age, castle, army)
				if keys.is_empty():
					continue
				var late := 0
				for key in keys:
					late += 1 if (rows[key] as PackedStringArray)[8] == REASONS[Battle.EndReason.TIME_LIMIT] else 0
				out.append("| %d | %s | %s | %d | %.0f%% | %.0f s | %.0f%% | %.0f%% |" % [age, castle, army, keys.size(),
						mean(rows, keys, 5), mean(rows, keys, 6), mean(rows, keys, 7), 100.0 * late / keys.size()])
	return "\n".join(out)


## Różnica wygranych (po − przed) w bitwach `keys` i jej błąd standardowy, w punktach. Bitwy są te same, więc błąd
## liczy się z par.
static func change(before: Dictionary, after: Dictionary, keys: Array[String]) -> Vector2:
	var sum := 0.0
	var squares := 0.0
	for key in keys:
		var d := float((after[key] as PackedStringArray)[5]) - float((before[key] as PackedStringArray)[5])
		sum += d
		squares += d * d
	var n := float(maxi(1, keys.size()))
	var avg := sum / n
	return Vector2(avg, sqrt(maxf(0.0, squares / n - avg * avg) / n)) * 100.0


## Średnia zmiana po epokach `ages` (każda waży tyle samo) i jej błąd.
static func mean_change(before: Dictionary, after: Dictionary, ages: Array[int], army: String = "") -> Vector2:
	var sum := 0.0
	var variance := 0.0
	var n := 0
	for age in ages:
		var keys := pick(before, age, "", army)
		if keys.is_empty():
			continue
		var c := change(before, after, keys)
		sum += c.x
		variance += c.y * c.y
		n += 1
	return Vector2(sum, sqrt(variance)) / maxi(1, n)


## Czy limit bitwy rośnie do 188 s, a próg gospodarki do 98 s (ADR 0240).
static func needs_longer_battle(before: Dictionary, after: Dictionary) -> bool:
	var ages := ages_in(before)
	if mean_change(before, after, ages).x < -MAX_MEAN_DROP:
		return true
	for age in ages:
		if change(before, after, pick(before, age)).x < -MAX_AGE_DROP:
			return true
	return false


## Czy działa muszą zejść z pasa, zanim zaczną strzelać (ADR 0240).
static func needs_gun_rule(before: Dictionary, after: Dictionary) -> bool:
	return mean_change(before, after, ages_in(before), ARTILLERY).x > MAX_ARTILLERY_GAIN


## Epoki, w których atakujący wygrywa za rzadko, żeby zobaczyć spadek.
static func blind_ages(before: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for age in ages_in(before):
		if mean(before, pick(before, age), 5) < MIN_WINS:
			out.append(age)
	return out


## Tabela zmian i decyzje według progów z ADR 0240.
static func comparison(before: Dictionary, after: Dictionary) -> String:
	var out: PackedStringArray = ["| Epoka | Bitwy | Przed | Po | Zmiana | Artyleria |", "|---|---|---|---|---|---|"]
	var ages := ages_in(before)
	for age in ages:
		var keys := pick(before, age)
		var guns := pick(before, age, "", ARTILLERY)
		out.append("| %d | %d | %.0f%% | %.0f%% | %s | %s |" % [age, keys.size(), mean(before, keys, 5), mean(after, keys, 5),
				_points(change(before, after, keys)), "brak" if guns.is_empty() else _points(change(before, after, guns))])
	out.append("| Średnia | %d | | | %s | %s |" % [before.size(), _points(mean_change(before, after, ages)),
			_points(mean_change(before, after, ages, ARTILLERY))])
	out.append("")
	if ages.size() < Ages.COUNT:
		out.append("Uwaga: pomiar nie obejmuje wszystkich epok, więc decyzje są wstępne.")
	var blind := blind_ages(before)
	if not blind.is_empty():
		out.append("Uwaga: za mało wygranych, żeby zobaczyć spadek, w epokach: %s." % ", ".join(blind.map(str)))
	out.append("Limit bitwy: %s" % ("188 s i próg gospodarki 98 s" if needs_longer_battle(before, after) else "bez zmian, 180 s i 90 s"))
	out.append("Działa na pasie: %s" % ("najpierw schodzą z pasa" if needs_gun_rule(before, after) else "strzelają bez osobnej reguły"))
	return "\n".join(out)


static func _points(c: Vector2) -> String:
	return "%+.1f ± %.1f pkt" % [c.x, c.y]
