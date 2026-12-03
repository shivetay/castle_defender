class_name AttackPick
extends RefCounted
## Skład wyprawy (#653, #659, ADR 0063): które oddziały gracz wysyła do ataku. Wybiera je przed bitwą
## na ekranie Skład wyprawy (ArmyPicker), w limitach zamku: oddziały epoki (AttackPlan.max_squads),
## miejsca w armii (Recruitment.army_limit) i utrzymanie (Recruitment.upkeep_limit), te same co sprawdza
## serwer w `begin_attack`. Skład jest zawsze w kolejności zamku (Recruitment.attack_ids), bo oddział
## bitwy i to i-te id z listy (straty po bitwie, przypisanie oddziałów na serwerze).
## Wybór zostaje w zapisie gry. Oddział z wyboru, którego już nie ma albo stoi w garnizonie, wypada;
## oddział, którego gracz na ekranie jeszcze nie widział (np. świeżo wyszkolona balista), dochodzi sam.

enum Limit { OK, AGE, ARMY, FOOD }

## Komunikaty, gdy zaznaczenie kolejnego oddziału przekroczyłoby limit (pasek HUD, font 8 px).
const LIMIT_MESSAGES: Dictionary = {
	Limit.AGE: "Limit epoki: odznacz inny oddział",
	Limit.ARMY: "Limit armii: odznacz inny oddział",
	Limit.FOOD: "Brak żywności: odznacz inny oddział",
}
## Zabezpieczenie zapisu: więcej id nie wczytujemy.
const MAX_IDS := 64

## Id oddziałów wybranych przez gracza; pusta lista: gracz jeszcze nie wybierał.
var chosen: Array[int] = []
## Id oddziałów, które gracz widział na ekranie przy wyborze.
var offered: Array[int] = []


## Limity ataku zamku `grid`: [oddziały epoki, miejsca w armii, żywność na godzinę].
static func caps(grid: BuildGrid, research: Research) -> Array[int]:
	return [AttackPlan.max_squads(grid.age()), Recruitment.army_limit(grid),
			Recruitment.upkeep_limit(grid, research)] as Array[int]


## Pierwszy limit z `limits` (caps), który przekraczają oddziały `ids`, albo Limit.OK.
static func limit_of(recruitment: Recruitment, ids: Array[int], limits: Array[int]) -> int:
	if ids.size() > limits[0]:
		return Limit.AGE
	var units := 0
	var upkeep := 0
	for id in ids:
		var s := recruitment.squad(id)
		if s == null:
			continue
		units += s.count
		upkeep += s.count * UnitTypes.upkeep(s.unit)
	if units > limits[1]:
		return Limit.ARMY
	if upkeep > limits[2]:
		return Limit.FOOD
	return Limit.OK


static func limit_message(limit: int) -> String:
	return LIMIT_MESSAGES.get(limit, "") as String


## Armia [rodzaj, liczba] oddziałów `ids` w tej samej kolejności (dla bitwy i `start_attack`).
static func squads_of(recruitment: Recruitment, ids: Array[int]) -> Array:
	var out: Array = []
	for id in ids:
		var s := recruitment.squad(id)
		if s != null:
			out.append([s.unit, s.count])
	return out


## Zapamiętuje wybór gracza: `ids` zaznaczone z `shown` pokazanych na ekranie.
func choose(ids: Array[int], shown: Array[int]) -> void:
	chosen = ids.duplicate()
	offered = shown.duplicate()


## Skład do ataku: id oddziałów w kolejności zamku, bez garnizonu `skip` i zwiadu, w limitach `limits`.
## Najpierw wybrane przez gracza, potem oddziały, których jeszcze nie widział. Bez wyboru (albo gdy
## z wyboru nic nie zostało) bierze kolejne oddziały, póki mieszczą się w limitach.
func resolve(recruitment: Recruitment, skip: Array[int], limits: Array[int]) -> Array[int]:
	var avail := recruitment.attack_ids(skip)
	var out: Array[int] = []
	if not chosen.is_empty():
		_fill(recruitment, avail, chosen, out, limits)
		var fresh: Array[int] = []
		for id in avail:
			if not offered.has(id) and not chosen.has(id):
				fresh.append(id)
		if not out.is_empty():
			_fill(recruitment, avail, fresh, out, limits)
	if out.is_empty():
		_fill(recruitment, avail, avail, out, limits)
	return canonical(recruitment, avail, out)


## Z oddziałów tego samego rodzaju i tej samej liczby bierze najwcześniejsze w kolejności zamku. Gracz
## tego nie widzi (oddziały są takie same), a serwer (`private.attacks_attacker_squads`) przypisuje wpis armii
## pierwszemu wolnemu oddziałowi o tym rodzaju i liczbie, więc straty trafiają do tych samych oddziałów co
## w grze (inaczej polegli z „held” zostaliby odjęci drugi raz z innego oddziału).
static func canonical(recruitment: Recruitment, avail: Array[int], ids: Array[int]) -> Array[int]:
	var wanted: Dictionary = {}  # Vector2i(rodzaj, liczba) → ile oddziałów tej grupy w składzie
	for id in ids:
		var s := recruitment.squad(id)
		if s != null:
			var key := Vector2i(s.unit, s.count)
			wanted[key] = int(wanted.get(key, 0)) + 1
	var out: Array[int] = []
	for id in avail:
		var s := recruitment.squad(id)
		var key := Vector2i(s.unit, s.count)
		if int(wanted.get(key, 0)) > 0:
			wanted[key] = int(wanted[key]) - 1
			out.append(id)
	return out


## Dokłada do `out` kolejne oddziały z `wanted`, które są w `avail` i mieszczą się w limitach, i układa
## `out` w kolejności `avail`.
static func _fill(recruitment: Recruitment, avail: Array[int], wanted: Array[int], out: Array[int],
		limits: Array[int]) -> void:
	for id in avail:
		if not wanted.has(id) or out.has(id):
			continue
		var trial := out.duplicate()
		trial.append(id)
		if limit_of(recruitment, trial, limits) == Limit.OK:
			out.append(id)
	var ordered: Array[int] = []
	for id in avail:
		if out.has(id):
			ordered.append(id)
	out.assign(ordered)


func to_dict() -> Dictionary:
	return {"chosen": chosen.duplicate(), "offered": offered.duplicate()}


static func from_dict(d: Dictionary) -> AttackPick:
	var p := AttackPick.new()
	p.chosen = _ids(d.get("chosen", []))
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
