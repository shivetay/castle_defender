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
## Dobosz (#1091, ADR 0230) stoi na liście fali zaraz za oddziałem, do którego gracz go przydzielił. Nie zajmuje miejsca
## w limicie oddziałów, w fali jest ich najwyżej BattleConfig.MAX_WAVE_DRUMMERS, a sam do wyprawy nie dochodzi.

enum Limit { OK, AGE, ARMY, FOOD, LEGACY, UNPAID, DRUMMERS }

## Komunikaty, gdy zaznaczenie kolejnego oddziału przekroczyłoby limit (pasek HUD, font 8 px). O pełnej fali
## (Limit.AGE) mówi ArmyPicker.FULL_HINT z jej numerem.
const LIMIT_MESSAGES: Dictionary = {
	Limit.ARMY: "Limit armii: odznacz inny oddział",
	Limit.FOOD: "Brak żywności: odznacz inny oddział",
	Limit.LEGACY: "Najwyżej 1 oddział dziedzictwa",
	Limit.UNPAID: "Machina nieopłacona: najpierw Opłać",
	Limit.DRUMMERS: "Najwyżej 2 Doboszów w jednej fali",
}
## Zabezpieczenie zapisu: więcej id (w jednej liście) nie wczytujemy.
const MAX_IDS := 64

## Fale ataku (#691): ATTACK_WAVES list id oddziałów w kolejności dotknięć; wszystkie puste: gracz jeszcze nie wybierał.
var waves: Array = empty_waves()
## Id oddziałów, które gracz widział na ekranie przy wyborze.
var offered: Array[int] = []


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
	return [AttackPlan.max_squads(grid.age()), Recruitment.army_limit(grid),
			Recruitment.upkeep_limit(grid, research)] as Array[int]


## Pierwszy limit z `limits` (caps), który przekraczają oddziały `ids` (jedna fala), albo Limit.OK.
static func limit_of(recruitment: Recruitment, ids: Array[int], limits: Array[int]) -> int:
	return waves_limit(recruitment, [ids], limits)


## Pierwszy limit z `limits` (caps), który przekraczają fale `w` (listy id): fala ponad oddziały epoki, potem wszystkie
## fale razem ponad oddziały dziedzictwa (#817, UnitTypes.MAX_LEGACY_SQUADS), ponad opłacone machiny (#535,
## Recruitment.siege_attack_cap), miejsca albo utrzymanie; inaczej Limit.OK.
static func waves_limit(recruitment: Recruitment, w: Array, limits: Array[int]) -> int:
	var units := 0
	var upkeep := 0
	var legacy := 0
	var machines: Dictionary = {}
	for wave: Array in w:
		var drums := wave.reduce(func(n: int, id: int) -> int: return n + (1 if is_drummer(recruitment, id) else 0), 0) as int
		if wave.size() - drums > limits[0]:
			return Limit.AGE
		if drums > BattleConfig.MAX_WAVE_DRUMMERS:
			return Limit.DRUMMERS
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


## Czy oddział `id` to Dobosz (#1091).
static func is_drummer(recruitment: Recruitment, id: int) -> bool:
	var s := recruitment.squad(id)
	return s != null and AttackPlan.is_drummer(s.unit)


## Dobosz przydzielony do oddziału `id` w fali `wave` (stoi zaraz za nim) albo 0.
static func drummer_of(recruitment: Recruitment, wave: Array, id: int) -> int:
	var i := wave.find(id)
	return int(wave[i + 1]) if i >= 0 and i + 1 < wave.size() and is_drummer(recruitment, int(wave[i + 1])) else 0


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
	waves = []
	for i in BattleConfig.ATTACK_WAVES:
		waves.append(_ids(w[i] if i < w.size() else []))
	offered = shown.duplicate()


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
				# Dobosz tylko za swoim oddziałem: gdy oddział wypadł z wyprawy, Dobosz zostaje w zamku
				if is_drummer(recruitment, int(picked[k])) and (k == 0 or (w[i] as Array).is_empty() \
						or (w[i] as Array)[-1] != picked[k - 1] or is_drummer(recruitment, int(picked[k - 1]))):
					continue
				_try_add(recruitment, avail, w, i, int(picked[k]), limits)
		w = filled_waves(w.filter(func(ids: Array) -> bool: return not ids.is_empty()))
		if not (w[0] as Array).is_empty():
			for id in avail:
				if not offered.has(id) and not is_drummer(recruitment, id):
					_add_reserve(recruitment, avail, w, id, limits)
	if (w[0] as Array).is_empty():
		for id in avail:
			if not is_drummer(recruitment, id):
				_try_add(recruitment, avail, w, 0, id, limits)
	return w


## Dodaje oddział `id` do pierwszej fali od 2., w której się mieści.
static func _add_reserve(recruitment: Recruitment, avail: Array[int], w: Array, id: int, limits: Array[int]) -> void:
	for i in range(1, w.size()):
		if _try_add(recruitment, avail, w, i, id, limits):
			return


## Dodaje oddział `id` na koniec fali `wave` w `w`, jeśli jest w `avail`, nie ma go jeszcze w żadnej fali i fale
## dalej mieszczą się w limitach.
static func _try_add(recruitment: Recruitment, avail: Array[int], w: Array, wave: int, id: int,
		limits: Array[int]) -> bool:
	if not avail.has(id) or w.any(func(ids: Array) -> bool: return ids.has(id)):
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
	return {"waves": waves.duplicate(true), "chosen": (waves[0] as Array).duplicate(), "offered": offered.duplicate()}


## Wybór z zapisu: `waves`, a w starym zapisie `chosen` jako 1. fala. Oddział jest najwyżej w jednej fali.
static func from_dict(d: Dictionary) -> AttackPick:
	var p := AttackPick.new()
	var raw: Variant = d.get("waves")
	if raw is Array and not (raw as Array).is_empty() and (raw as Array).size() <= BattleConfig.ATTACK_WAVES:
		var seen: Array[int] = []
		for i in (raw as Array).size():
			for id in _ids((raw as Array)[i]):
				if not seen.has(id):
					seen.append(id)
					(p.waves[i] as Array).append(id)
	else:
		p.waves = filled_waves([_ids(d.get("chosen", []))])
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
