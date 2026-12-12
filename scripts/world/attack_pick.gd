class_name AttackPick
extends RefCounted
## Skład wyprawy (#653, #659, ADR 0063) w dwóch falach (#691, ADR 0070): które oddziały gracz wysyła do ataku
## i w której fali. Wybiera je przed bitwą na ekranie Skład wyprawy (ArmyPicker), w limitach zamku: każda fala
## najwyżej oddziałów epoki (AttackPlan.max_squads), a obie fale razem w miejscach armii (Recruitment.army_limit)
## i utrzymaniu (Recruitment.upkeep_limit), te same co sprawdza serwer w `begin_attack`. Kolejność w fali to
## kolejność dotknięć. Armia do bitwy i na serwer idzie w kolejności wejścia (1. fala, potem 2.), a `front` to
## liczba oddziałów 1. fali; z oddziałów tego samego rodzaju i liczby idą najwcześniejsze (canonical), bo serwer
## przypisuje wpis armii pierwszemu wolnemu takiemu oddziałowi (straty po bitwie).
## Wybór zostaje w zapisie gry (`waves`; stary `chosen` to 1. fala). Oddział z wyboru, którego już nie ma albo
## stoi w garnizonie, wypada; oddział, którego gracz na ekranie jeszcze nie widział (np. świeżo wyszkolona
## balista), dochodzi na koniec 2. fali, jeśli się mieści. Bez wyboru fale wypełniają się w kolejności zamku.

enum Limit { OK, AGE, ARMY, FOOD, LEGACY, UNPAID }

## Komunikaty, gdy zaznaczenie kolejnego oddziału przekroczyłoby limit (pasek HUD, font 8 px).
const LIMIT_MESSAGES: Dictionary = {
	Limit.AGE: "Fala pełna: limit oddziałów epoki",
	Limit.ARMY: "Limit armii: odznacz inny oddział",
	Limit.FOOD: "Brak żywności: odznacz inny oddział",
	Limit.LEGACY: "Najwyżej 1 oddział dziedzictwa",
	Limit.UNPAID: "Machina nieopłacona: brak złota",
}
## Zabezpieczenie zapisu: więcej id (w jednej liście) nie wczytujemy.
const MAX_IDS := 64

## Fale ataku (#691): ATTACK_WAVES list id oddziałów w kolejności dotknięć; obie puste: gracz jeszcze nie wybierał.
var waves: Array = [[] as Array[int], [] as Array[int]]
## Id oddziałów, które gracz widział na ekranie przy wyborze.
var offered: Array[int] = []


## Limity ataku zamku `grid`: [oddziały epoki, miejsca w armii, żywność na godzinę].
static func caps(grid: BuildGrid, research: Research) -> Array[int]:
	return [AttackPlan.max_squads(grid.age()), Recruitment.army_limit(grid),
			Recruitment.upkeep_limit(grid, research)] as Array[int]


## Pierwszy limit z `limits` (caps), który przekraczają oddziały `ids` (jedna fala), albo Limit.OK.
static func limit_of(recruitment: Recruitment, ids: Array[int], limits: Array[int]) -> int:
	return waves_limit(recruitment, [ids, [] as Array[int]], limits)


## Pierwszy limit z `limits` (caps), który przekraczają fale `w` (listy id): fala ponad oddziały epoki, potem obie
## fale razem ponad oddziały dziedzictwa (#817, UnitTypes.MAX_LEGACY_SQUADS), ponad opłacone machiny (#535,
## Recruitment.siege_attack_cap), miejsca albo utrzymanie; inaczej Limit.OK.
static func waves_limit(recruitment: Recruitment, w: Array, limits: Array[int]) -> int:
	var units := 0
	var upkeep := 0
	var legacy := 0
	var machines: Dictionary = {}
	for wave: Array in w:
		if wave.size() > limits[0]:
			return Limit.AGE
		for id: int in wave:
			var s := recruitment.squad(id)
			if s == null:
				continue
			units += s.count
			upkeep += s.count * UnitTypes.upkeep(s.unit)
			legacy += 1 if UnitTypes.is_legacy(s.unit) else 0
			if SiegeUpkeep.rate(s.unit) > 0:
				machines[s.unit] = int(machines.get(s.unit, 0)) + s.count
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


static func limit_message(limit: int) -> String:
	return Lang.t(str(LIMIT_MESSAGES.get(limit, ""))) as String


## Armia [rodzaj, liczba] oddziałów `ids` w tej samej kolejności (dla bitwy i `start_attack`).
static func squads_of(recruitment: Recruitment, ids: Array[int]) -> Array:
	var out: Array = []
	for id in ids:
		var s := recruitment.squad(id)
		if s != null:
			out.append([s.unit, s.count])
	return out


## Zapamiętuje wybór gracza: fale `w` (listy id w kolejności dotknięć) z `shown` pokazanych na ekranie.
func choose(w: Array, shown: Array[int]) -> void:
	waves = [_ids(w[0] if w.size() > 0 else []), _ids(w[1] if w.size() > 1 else [])]
	offered = shown.duplicate()


## Czy gracz już wybierał skład.
func has_choice() -> bool:
	return not (waves[0] as Array).is_empty() or not (waves[1] as Array).is_empty()


## Fale do ataku [1. fala, 2. fala] (listy id) bez garnizonu `skip` i zwiadu, w limitach `limits`. Najpierw wybór
## gracza (po kolei, póki się mieści), potem na koniec 2. fali oddziały, których jeszcze nie widział. Bez wyboru
## (albo gdy z wyboru nic nie zostało) kolejne oddziały zamku idą do 1. fali do limitu epoki, a potem do 2. fali.
func resolve_waves(recruitment: Recruitment, skip: Array[int], limits: Array[int]) -> Array:
	var avail := recruitment.attack_ids(skip)
	var w: Array = [[] as Array[int], [] as Array[int]]
	if has_choice():
		for i in 2:
			for id: int in waves[i] as Array:
				_try_add(recruitment, avail, w, i, id, limits)
		if (w[0] as Array).is_empty():
			w = [w[1], [] as Array[int]]  # sama 2. fala staje się 1. (mieści się w limicie epoki)
		if not (w[0] as Array).is_empty():
			for id in avail:
				if not offered.has(id):
					_try_add(recruitment, avail, w, 1, id, limits)
	if (w[0] as Array).is_empty():
		w = [[] as Array[int], [] as Array[int]]
		for id in avail:
			if not _try_add(recruitment, avail, w, 0, id, limits):
				_try_add(recruitment, avail, w, 1, id, limits)
	return w


## Dodaje oddział `id` na koniec fali `wave` w `w`, jeśli jest w `avail`, nie ma go jeszcze w żadnej fali i fale
## dalej mieszczą się w limitach.
static func _try_add(recruitment: Recruitment, avail: Array[int], w: Array, wave: int, id: int,
		limits: Array[int]) -> bool:
	if not avail.has(id) or (w[0] as Array).has(id) or (w[1] as Array).has(id):
		return false
	var trial: Array = [(w[0] as Array).duplicate(), (w[1] as Array).duplicate()]
	(trial[wave] as Array).append(id)
	if waves_limit(recruitment, trial, limits) != Limit.OK:
		return false
	(w[wave] as Array).append(id)
	return true


## Id oddziałów ataku w kolejności wejścia (1. fala, potem 2.): oddział bitwy i to i-te id z listy (straty,
## serwer). Z oddziałów tego samego rodzaju i liczby idą najwcześniejsze (canonical).
func resolve(recruitment: Recruitment, skip: Array[int], limits: Array[int]) -> Array[int]:
	var w := resolve_waves(recruitment, skip, limits)
	var ids: Array[int] = []
	ids.append_array(w[0] as Array)
	ids.append_array(w[1] as Array)
	return canonical(recruitment, recruitment.attack_ids(skip), ids)


## Liczba oddziałów 1. fali składu z resolve (reszta to rezerwy, #691).
func front(recruitment: Recruitment, skip: Array[int], limits: Array[int]) -> int:
	return (resolve_waves(recruitment, skip, limits)[0] as Array).size()


## Z oddziałów tego samego rodzaju i tej samej liczby bierze najwcześniejsze w kolejności zamku `avail`, zachowując
## kolejność wejścia `ids`: i-ty wpis dostaje pierwszy jeszcze wolny oddział swojego rodzaju i liczby. Gracz tego nie
## widzi (oddziały są takie same), a serwer (`private.attacks_attacker_squads`) przypisuje tak samo wpisy armii po
## kolei, więc straty trafiają do tych samych oddziałów co w grze (inaczej polegli z „held” zostaliby odjęci drugi
## raz z innego oddziału).
static func canonical(recruitment: Recruitment, avail: Array[int], ids: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for id in ids:
		var s := recruitment.squad(id)
		if s == null:
			continue
		for other in avail:
			var o := recruitment.squad(other)
			if o != null and o.unit == s.unit and o.count == s.count and not out.has(other):
				out.append(other)
				break
	return out


## Zapis (#691): `waves` i dla starszej wersji gry `chosen` (1. fala).
func to_dict() -> Dictionary:
	return {"waves": [(waves[0] as Array).duplicate(), (waves[1] as Array).duplicate()],
			"chosen": (waves[0] as Array).duplicate(), "offered": offered.duplicate()}


## Wybór z zapisu: `waves`, a w starym zapisie `chosen` jako 1. fala. Oddział jest najwyżej w jednej fali.
static func from_dict(d: Dictionary) -> AttackPick:
	var p := AttackPick.new()
	var raw: Variant = d.get("waves")
	if raw is Array and (raw as Array).size() == 2:
		var first := _ids((raw as Array)[0])
		var second: Array[int] = []
		for id in _ids((raw as Array)[1]):
			if not first.has(id):
				second.append(id)
		p.waves = [first, second]
	else:
		p.waves = [_ids(d.get("chosen", [])), [] as Array[int]]
	p.offered = _ids(d.get("offered", []))
	return p


## Dodatnie, niepowtarzalne id z listy zapisu (najwyżej MAX_IDS); zły typ daje pustą listę.
static func _ids(v: Variant) -> Array[int]:
	var out: Array[int] = []
	if not v is Array:
		return out
	for e: Variant in v as Array:
		if out.size() >= MAX_IDS:
			break
		if (e is int or e is float) and int(e) > 0 and not out.has(int(e)):
			out.append(int(e))
	return out
