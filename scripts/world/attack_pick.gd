class_name AttackPick
extends RefCounted
## Skład wyprawy (#653, #659, ADR 0063) w najwyżej 4 falach (#691, ADR 0070, ADR 0172): które oddziały gracz wysyła do ataku
## i w której fali. Wybiera je przed bitwą na ekranie Skład wyprawy (ArmyPicker), w limitach zamku: każda fala
## najwyżej oddziałów epoki (AttackPlan.max_squads), a wszystkie fale razem w miejscach armii (Recruitment.army_limit)
## i utrzymaniu (Recruitment.upkeep_limit), te same co sprawdza serwer w `begin_attack`. Kolejność w fali to
## kolejność dotknięć. Armia do bitwy i na serwer idzie w kolejności wejścia (fala po fali), a `front` to
## liczba oddziałów 1. fali; z oddziałów tego samego rodzaju i liczby idą najwcześniejsze (canonical), bo serwer
## przypisuje wpis armii pierwszemu wolnemu takiemu oddziałowi (straty po bitwie).
## Wybór zostaje w zapisie gry (`waves`; stary `chosen` to 1. fala). Oddział z wyboru, którego już nie ma albo
## stoi w garnizonie, wypada; oddział, którego gracz na ekranie jeszcze nie widział (np. świeżo wyszkolona
## balista), dochodzi na koniec pierwszej fali od 2., w której się mieści. Pusta fala w środku znika. Bez wyboru
## oddziały w kolejności zamku wypełniają tylko 1. falę, a resztę gracz przydziela sam.
##
## Pomocnik (#1343, ADR 0234) stoi na liście fali zaraz za oddziałem, do którego gracz go przydzielił. Idzie jedna jednostka
## ze swojego oddziału w zamku, więc id oddziału pomocników może być w falach tyle razy, ilu ich w nim jest. Nie zajmuje
## miejsca w limicie oddziałów, w fali jest ich najwyżej BattleConfig.MAX_WAVE_HELPERS, a sam do wyprawy nie dochodzi.

enum Limit { OK, AGE, ARMY, FOOD, LEGACY, UNPAID, DRUMMERS, HELPERS }

## Komunikaty, gdy zaznaczenie kolejnego oddziału przekroczyłoby limit (pasek HUD, font 8 px). O pełnej fali
## (Limit.AGE) mówi ArmyPicker.FULL_HINT z jej numerem.
const LIMIT_MESSAGES: Dictionary = {
	Limit.ARMY: "Limit armii: odznacz inny oddział",
	Limit.FOOD: "Brak żywności: odznacz inny oddział",
	Limit.LEGACY: "Najwyżej 1 oddział dziedzictwa",
	Limit.UNPAID: "Machina nieopłacona: najpierw Opłać",
	Limit.DRUMMERS: "Najwyżej 2 Doboszów w jednej fali",
	Limit.HELPERS: "Najwyżej 4 pomocników w jednej fali",
}
## Zabezpieczenie zapisu: więcej id (w jednej liście) nie wczytujemy.
const MAX_IDS := 64

## Fale ataku (#691): ATTACK_WAVES list id oddziałów w kolejności dotknięć; wszystkie puste: gracz jeszcze nie wybierał.
var waves: Array = empty_waves()
## Id oddziałów, które gracz widział na ekranie przy wyborze.
var offered: Array[int] = []
## Wybór z zapisu sprzed pomocników (#1343): Drabiniarz, Cyrulik, Cieśla, Kopacz i Kot szli jako zwykłe oddziały, więc
## wracają do zamku, a gracz przydziela ich od nowa.
var before_helpers := false


## ATTACK_WAVES pustych fal.
static func empty_waves() -> Array:
	return filled_waves([])


## Fale `w` uzupełnione pustymi do ATTACK_WAVES (kopie list).
static func filled_waves(w: Array) -> Array:
	var out: Array = []
	for i in BattleConfig.ATTACK_WAVES:
		var ids: Array[int] = []
		if i < w.size():
			ids.assign(w[i] as Array)
		out.append(ids)
	return out


## Limity ataku zamku `grid`: [oddziały epoki, miejsca w armii, żywność na godzinę].
static func caps(grid: BuildGrid, research: Research) -> Array[int]:
	return [AttackPlan.max_squads(grid.age(), research), Recruitment.army_limit(grid),
			Recruitment.upkeep_limit(grid, research)] as Array[int]


## Pierwszy limit z `limits` (caps), który przekraczają oddziały `ids` (jedna fala), albo Limit.OK.
static func limit_of(recruitment: Recruitment, ids: Array[int], limits: Array[int]) -> int:
	return waves_limit(recruitment, [ids], limits)


## Pierwszy limit z `limits` (caps), który przekraczają fale `w` (listy id): fala ponad oddziały epoki, potem wszystkie
## fale razem ponad oddziały dziedzictwa (#817, UnitTypes.MAX_LEGACY_SQUADS), ponad opłacone machiny (#535,
## Recruitment.siege_attack_cap), miejsca albo utrzymanie; inaczej Limit.OK. `wagons` wozów wyprawy (#1377) zajmuje miejsca
## i je jak oddziały.
static func waves_limit(recruitment: Recruitment, w: Array, limits: Array[int], wagons: int = 0) -> int:
	var units := wagons
	var upkeep := wagons * UnitTypes.upkeep(UnitTypes.Unit.WAGON)
	var legacy := 0
	var machines: Dictionary = {}
	for wave: Array in w:
		var aides := wave.filter(func(id: int) -> bool: return is_helper(recruitment, id))
		if wave.size() - aides.size() > limits[0]:
			return Limit.AGE
		if aides.filter(func(id: int) -> bool: return AttackPlan.is_drummer(recruitment.squad(id).unit)).size() \
				> BattleConfig.MAX_WAVE_DRUMMERS:
			return Limit.DRUMMERS
		if aides.size() > BattleConfig.MAX_WAVE_HELPERS:
			return Limit.HELPERS
		for id: int in wave:
			var s := recruitment.squad(id)
			if s == null:
				continue
			var n := sent_of(s)
			units += n
			upkeep += n * UnitTypes.upkeep(s.unit)
			legacy += 1 if UnitTypes.is_legacy(s.unit) else 0
			if SiegeUpkeep.rate(s.unit) > 0:
				machines[s.unit] = int(machines.get(s.unit, 0)) + n
	if legacy > UnitTypes.MAX_LEGACY_SQUADS:
		return Limit.LEGACY
	for unit: int in machines:
		if int(machines[unit]) > recruitment.siege_attack_cap(unit):
			return Limit.UNPAID
	if units > limits[1]:
		return Limit.ARMY
	if Rulers.upkeep(upkeep, recruitment.ruler) > limits[2]:
		return Limit.FOOD
	return Limit.OK


## Czy oddział `id` to pomocnicy (#1343).
static func is_helper(recruitment: Recruitment, id: int) -> bool:
	var s := recruitment.squad(id)
	return s != null and AttackPlan.is_helper(s.unit)


## Ile jednostek oddziału `s` idzie w jednym wpisie armii: pomocnik sam, inaczej cały oddział.
static func sent_of(s: Recruitment.Squad) -> int:
	return 1 if AttackPlan.is_helper(s.unit) else s.count


## Oddział, z którego pochodzi pomocnik przydzielony do oddziału `id` w fali `wave` (stoi zaraz za nim), albo 0.
static func helper_of(recruitment: Recruitment, wave: Array, id: int) -> int:
	var i := wave.find(id)
	return int(wave[i + 1]) if i >= 0 and i + 1 < wave.size() and is_helper(recruitment, int(wave[i + 1])) else 0


## Ile razy oddział `id` jest w falach `w` (pomocnicy z jednego oddziału idą osobno).
static func times_in(w: Array, id: int) -> int:
	return w.reduce(func(n: int, ids: Array) -> int: return n + ids.count(id), 0) as int


## Ilu pomocników `unit` z oddziałów `ids` jest jeszcze wolnych przy falach `w`.
static func free_helpers(recruitment: Recruitment, ids: Array[int], w: Array, unit: int) -> int:
	var n := 0
	for id in ids:
		var s := recruitment.squad(id)
		if s != null and s.unit == unit:
			n += maxi(0, s.count - times_in(w, id))
	return n


## Pierwszy oddział z `ids` z wolnym pomocnikiem `unit` albo 0.
static func free_helper(recruitment: Recruitment, ids: Array[int], w: Array, unit: int) -> int:
	for id in ids:
		if free_helpers(recruitment, [id] as Array[int], w, unit) > 0:
			return id
	return 0


static func limit_message(limit: int) -> String:
	return Lang.t(str(LIMIT_MESSAGES.get(limit, ""))) as String


## Armia [rodzaj, liczba] oddziałów `ids` w tej samej kolejności (dla bitwy i `start_attack`).
static func squads_of(recruitment: Recruitment, ids: Array[int]) -> Array:
	var out: Array = []
	for id in ids:
		var s := recruitment.squad(id)
		if s != null:
			out.append([s.unit, sent_of(s)])
	return out


## Zapamiętuje wybór gracza: fale `w` (listy id w kolejności dotknięć) z `shown` pokazanych na ekranie.
func choose(w: Array, shown: Array[int]) -> void:
	waves = []
	for i in BattleConfig.ATTACK_WAVES:
		waves.append(_ids(w[i] if i < w.size() else [], true))
	offered = shown.duplicate()
	before_helpers = false


## Czy gracz już wybierał skład.
func has_choice() -> bool:
	return waves.any(func(w: Array) -> bool: return not w.is_empty())


## Fale do ataku (ATTACK_WAVES list id, puste na końcu) bez garnizonu `skip` i zwiadu, w limitach `limits`. Najpierw
## wybór gracza (po kolei, póki się mieści; pusta fala znika, a następne się przesuwają), potem oddziały, których
## jeszcze nie widział, do pierwszej fali od 2., w której się mieszczą. Bez wyboru (albo gdy z wyboru nic nie
## zostało) kolejne oddziały zamku wypełniają tylko 1. falę: fale 2–4 układa gracz (ADR 0172).
func resolve_waves(recruitment: Recruitment, skip: Array[int], limits: Array[int]) -> Array:
	var avail := recruitment.attack_ids(skip)
	var w := empty_waves()
	if has_choice():
		for i in waves.size():
			var picked := waves[i] as Array
			for k in picked.size():
				# pomocnik tylko za swoim oddziałem: gdy oddział wypadł z wyprawy, pomocnik zostaje w zamku
				if is_helper(recruitment, int(picked[k])) and (before_helpers or k == 0 or (w[i] as Array).is_empty() \
						or (w[i] as Array)[-1] != picked[k - 1] or not AttackPlan.helper_fits(
						recruitment.squad(int(picked[k])).unit, recruitment.squad(int(picked[k - 1])).unit)):
					continue
				_try_add(recruitment, avail, w, i, int(picked[k]), limits)
		w = filled_waves(w.filter(func(ids: Array) -> bool: return not ids.is_empty()))
		if not (w[0] as Array).is_empty():
			for id in avail:
				if not offered.has(id) and not is_helper(recruitment, id):
					_add_reserve(recruitment, avail, w, id, limits)
	if (w[0] as Array).is_empty():
		for id in avail:
			if not is_helper(recruitment, id):
				_try_add(recruitment, avail, w, 0, id, limits)
	return w


## Dodaje oddział `id` do pierwszej fali od 2., w której się mieści.
static func _add_reserve(recruitment: Recruitment, avail: Array[int], w: Array, id: int, limits: Array[int]) -> void:
	for i in range(1, w.size()):
		if _try_add(recruitment, avail, w, i, id, limits):
			return


## Dodaje oddział `id` na koniec fali `wave` w `w`, jeśli jest w `avail`, nie ma go jeszcze w żadnej fali (pomocnik: ma
## jeszcze wolnych) i fale dalej mieszczą się w limitach.
static func _try_add(recruitment: Recruitment, avail: Array[int], w: Array, wave: int, id: int,
		limits: Array[int]) -> bool:
	if not avail.has(id) or times_in(w, id) >= (recruitment.squad(id).count if is_helper(recruitment, id) else 1):
		return false
	var trial := w.duplicate(true)
	(trial[wave] as Array).append(id)
	if waves_limit(recruitment, trial, limits) != Limit.OK:
		return false
	(w[wave] as Array).append(id)
	return true


## Id oddziałów ataku w kolejności wejścia (fala po fali): oddział bitwy i to i-te id z listy (straty,
## serwer). Z oddziałów tego samego rodzaju i liczby idą najwcześniejsze (canonical).
func resolve(recruitment: Recruitment, skip: Array[int], limits: Array[int]) -> Array[int]:
	var ids: Array[int] = []
	for wave: Array in resolve_waves(recruitment, skip, limits):
		ids.append_array(wave)
	return canonical(recruitment, recruitment.attack_ids(skip), ids)


## Liczba oddziałów 1. fali składu z resolve (reszta to rezerwy, #691).
func front(recruitment: Recruitment, skip: Array[int], limits: Array[int]) -> int:
	return (resolve_waves(recruitment, skip, limits)[0] as Array).size()


## Wielkości fal składu z resolve przy 3 i 4 falach (ADR 0172). Najwyżej dwie fale opisuje sam `front`, więc lista
## jest wtedy pusta.
func sizes(recruitment: Recruitment, skip: Array[int], limits: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for wave: Array in resolve_waves(recruitment, skip, limits):
		if not wave.is_empty():
			out.append(wave.size())
	return out if out.size() > 2 else ([] as Array[int])


## Z oddziałów tego samego rodzaju i tej samej liczby bierze najwcześniejsze w kolejności zamku `avail`, zachowując
## kolejność wejścia `ids`: i-ty wpis dostaje pierwszy jeszcze wolny oddział swojego rodzaju i liczby. Gracz tego nie
## widzi (oddziały są takie same), a serwer (`private.attacks_attacker_squads`) przypisuje tak samo wpisy armii po
## kolei, więc straty trafiają do tych samych oddziałów co w grze (inaczej polegli z „held” zostaliby odjęci drugi
## raz z innego oddziału). Pomocnik (#1343) schodzi najpierw z oddziału o 1 jednostce, a potem z pierwszego oddziału swojego
## rodzaju, w którym ktoś jeszcze został.
static func canonical(recruitment: Recruitment, avail: Array[int], ids: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for id in ids:
		var s := recruitment.squad(id)
		if s == null:
			continue
		var sent := sent_of(s)
		var same := func(other: int) -> bool:
			var o := recruitment.squad(other)
			return o != null and o.unit == s.unit and o.count == sent and not out.has(other)
		var left := func(other: int) -> bool:
			var o := recruitment.squad(other)
			return o != null and o.unit == s.unit and out.count(other) < o.count
		var at := avail.find_custom(same)
		if at < 0 and AttackPlan.is_helper(s.unit):
			at = avail.find_custom(left)
		if at >= 0:
			out.append(avail[at])
	return out


## Zapis (#691): `waves` i dla starszej wersji gry `chosen` (1. fala). `helpers`: w falach są pomocnicy (#1343).
func to_dict() -> Dictionary:
	return {"waves": waves.duplicate(true), "chosen": (waves[0] as Array).duplicate(), "offered": offered.duplicate(),
			"helpers": not before_helpers}


## Wybór z zapisu: `waves`, a w starym zapisie `chosen` jako 1. fala. Powtórzone id odrzuca dopiero resolve_waves, bo
## powtarzać mogą się tylko pomocnicy (#1343).
static func from_dict(d: Dictionary) -> AttackPick:
	var p := AttackPick.new()
	p.before_helpers = d.get("helpers") != true
	var raw: Variant = d.get("waves")
	if raw is Array and not (raw as Array).is_empty() and (raw as Array).size() <= BattleConfig.ATTACK_WAVES:
		for i in (raw as Array).size():
			(p.waves[i] as Array).assign(_ids((raw as Array)[i], true))
	else:
		p.waves = filled_waves([_ids(d.get("chosen", []))])
	p.offered = _ids(d.get("offered", []))
	return p


## Dodatnie id z listy zapisu (najwyżej MAX_IDS), bez powtórzeń albo z nimi (`repeats`); zły typ daje pustą listę.
static func _ids(v: Variant, repeats: bool = false) -> Array[int]:
	var out: Array[int] = []
	if not v is Array:
		return out
	for e: Variant in v as Array:
		if out.size() >= MAX_IDS:
			break
		if (e is int or e is float) and int(e) > 0 and (repeats or not out.has(int(e))):
			out.append(int(e))
	return out
