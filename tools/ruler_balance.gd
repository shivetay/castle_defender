extends SceneTree
## Symulacje balansu władców (#1213, ADR 0192; #1353, ADR 0238; #1430, ADR 0252): te same armie, zamki i seedy z każdym władcą,
## odsetek wygranych w ataku i w obronie według epok, kombinacje z generałami, fale Oblężenia oraz wał kontra ostrokół
## w epokach I i II.
## Uruchom po zmianie liczb w `Rulers`. Jedna bitwa trwa 5–30 s, więc epoki i strony puszcza się osobnymi procesami
## (epoka od 0):
##   godot --headless --path . --script res://tools/ruler_balance.gd -- 0 atak wikingowie
##   godot --headless --path . --script res://tools/ruler_balance.gd -- 0 obrona slowianie
## Próg właścicielki: władca na jeden zamek najwyżej 5 punktów procentowych wygranych ponad najlepszego władcę sezonowego.
## Wojewody nie ma, bo w bitwie nic nie zmienia, a Komesa, bo działa tylko na pułapki, których te zamki nie mają:
## obaj wypadają jak „bez perka”.
@warning_ignore_start("integer_division")

const K := BuildingTypes.Kind
const C := RecruitmentConfig.UnitClass
const U := UnitTypes.Unit
const SIDE := Battle.Side
const SEEDS: Array[int] = [1213, 4242, 9001]
## Rangi układów zamków-botów w epoce. Epoka VI bierze układ epoki V na poziomach epoki VI.
const RANKS: Array[int] = [7, 15]
## Na epokę: obrońcy, ludzie atakującego bez machin (od przegranych do wygranych, inaczej różnic między władcami nie
## widać) i oddziały oblężnicze, bez których od epoki III kończy się czas bitwy.
const SETUPS: Array = [
	[20, [20, 30, 40, 50], []],
	[30, [12, 18, 26, 36], [[U.RAM, 4]]],
	[12, [35, 50, 65, 80], [[U.TREBUCHET, 8]]],
	[18, [14, 22, 30, 40], [[U.CULVERIN, 4]]],
	[12, [35, 50, 65, 80], [[U.CULVERIN, 8]]],
	[12, [60, 80, 100, 120], [[U.TWELVE_POUNDER, 8], [U.BOMBARD, 8]]],
]
## Składy: klasy oddziałów po kolei, w kółko. „tarcze” to same jednostki ściany tarcz.
const MIXES: Dictionary = {
	"lekka": [C.LIGHT, C.LIGHT, C.LIGHT, C.RANGED],
	"ciężka": [C.HEAVY, C.HEAVY, C.HEAVY, C.RANGED],
	"strzelcy": [C.RANGED, C.RANGED, C.HEAVY, C.LIGHT],
	"konnica": [C.FAST, C.FAST, C.FAST, C.RANGED],
	"mieszana": [C.LIGHT, C.HEAVY, C.RANGED, C.FAST],
}
## Epoka, od której jest Charyzma (U17, TechTree).
const CHARISMA_AGE := 3
## Załogi zamku w falach Oblężenia: od przegranych do wygranych.
const SIEGE_GARRISONS: Array[int] = [4, 10, 20]
## Składy strony badanej i przeciwnika.
const MINE: Array[String] = ["lekka", "ciężka", "strzelcy"]
const THEIRS: Array[String] = ["mieszana", "strzelcy"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or not args[0].is_valid_int() or not args[1] in ["atak", "obrona"] \
			or not args[2] in ["wikingowie", "slowianie", "krzyzowcy"]:
		printerr("Użycie: -- <epoka od 0> atak|obrona wikingowie|slowianie|krzyzowcy")
		quit(1)
		return
	var age := clampi(int(args[0]), 0, Ages.COUNT - 1)
	var attacks := args[1] == "atak"
	match args[2]:
		"wikingowie":
			(_attack if attacks else _defense).call(age)
		"slowianie":
			(_polish_attack if attacks else _polish_defense).call(age)
		"krzyzowcy":
			(_crusader_attack if attacks else _crusader_defense).call(age)
	quit(0)


func _attack(age: int) -> void:
	for ruler: String in ["", Rulers.WODZ, Rulers.JARL, Rulers.KONUNG]:
		_row(age, "atak", ruler, _wins(age, MINE, {"attacker": ruler}))
	var march := _general(Generals.Kind.CHIEF, Generals.Perk.FAST_MARCH)
	for ruler: String in [Rulers.WODZ, Rulers.JARL]:
		_row(age, "atak, Szybki marsz, lekka", ruler, _wins(age, ["lekka"], {"attacker": ruler, "attack_general": march}))
	var shields := _general(Generals.Kind.SHIELD_MASTER, Generals.Perk.NONE)
	for ruler: String in [Rulers.WODZ, Rulers.KONUNG]:
		_row(age, "atak, Mistrz tarcz, ściana tarcz", ruler,
				_wins(age, ["tarcze"], {"attacker": ruler, "attack_general": shields}))


func _defense(age: int) -> void:
	for ruler: String in ["", Rulers.STAROSTA, Rulers.JARL, Rulers.KONUNG]:
		_row(age, "obrona", ruler, _wins(age, MINE, {"defender": ruler}))
	var shields := _general(Generals.Kind.SHIELD_MASTER, Generals.Perk.NONE)
	for ruler: String in ["", Rulers.KONUNG]:
		_row(age, "obrona, Mistrz tarcz, ściana tarcz", ruler,
				_wins(age, ["tarcze"], {"defender": ruler, "defense_general": shields}))
	if age < Rulers.VIKING_WALL_AGE:
		for wall: int in [K.PALISADE, K.RAMPART]:
			_row(age, "obrona, pierścień: %s" % BuildingTypes.NAMES[wall], "", _wins(age, MINE, {"wall": wall}))


## Mieszko I i Jan III w ataku (#1353): wszystkie składy razem, sama konnica, Jan z generałami konnicy i Mieszko
## z Charyzmą. Wódz to najlepszy władca sezonowy w ataku, więc jest w każdym zestawie.
func _polish_attack(age: int) -> void:
	var all: Array[String] = MINE + (["konnica"] as Array[String])
	for ruler: String in ["", Rulers.WODZ, Rulers.MIESZKO, Rulers.JAN]:
		_row(age, "atak", ruler, _wins(age, all, {"attacker": ruler}))
	for ruler: String in ["", Rulers.WODZ, Rulers.JAN]:
		_row(age, "atak, konnica", ruler, _wins(age, ["konnica"], {"attacker": ruler}))
	_cavalry_generals(age, Rulers.JAN)
	if age >= CHARISMA_AGE:
		for ruler: String in ["", Rulers.WODZ, Rulers.MIESZKO]:
			_row(age, "atak, Charyzma", ruler, _wins(age, all, {"attacker": ruler, "attack_perk": RulerPerks.Perk.CHARISMA}))


## Mieszko I i Jan III w obronie (#1353). Najlepszy władca sezonowy w obronie to „bez perka” (Wojewoda, Komes, Wódz).
func _polish_defense(age: int) -> void:
	for ruler: String in ["", Rulers.STAROSTA, Rulers.MIESZKO, Rulers.JAN]:
		_row(age, "obrona", ruler, _wins(age, MINE, {"defender": ruler}))


## Sama konnica w ataku z generałami, którzy ją wzmacniają: bez perka, z Wodzem i z `ruler`.
func _cavalry_generals(age: int, ruler: String) -> void:
	for kind: int in [Generals.Kind.CAVALRY_MASTER, Generals.Kind.CAVALRY_COLONEL]:
		if Generals.KIND_AGE[kind] > age:
			continue
		for id: String in ["", Rulers.WODZ, ruler]:
			_row(age, "atak, konnica, %s" % Generals.GIVEN_NAMES[kind], id,
					_wins(age, ["konnica"], {"attacker": id, "attack_general": _general(kind, Generals.Perk.NONE)}))


## De Molay i von Jungingen w ataku (#1430): wszystkie składy razem, sama konnica i de Molay z generałami konnicy.
func _crusader_attack(age: int) -> void:
	var all: Array[String] = MINE + (["konnica"] as Array[String])
	for ruler: String in ["", Rulers.WODZ, Rulers.MOLAY, Rulers.JUNGINGEN]:
		_row(age, "atak", ruler, _wins(age, all, {"attacker": ruler}))
	for ruler: String in ["", Rulers.WODZ, Rulers.MOLAY]:
		_row(age, "atak, konnica", ruler, _wins(age, ["konnica"], {"attacker": ruler}))
	_cavalry_generals(age, Rulers.MOLAY)


## De Molay i von Jungingen w obronie (#1430) i fale Oblężenia z von Jungingenem.
func _crusader_defense(age: int) -> void:
	for ruler: String in ["", Rulers.STAROSTA, Rulers.MOLAY, Rulers.JUNGINGEN]:
		_row(age, "obrona", ruler, _wins(age, MINE, {"defender": ruler}))
	for ruler: String in ["", Rulers.STAROSTA, Rulers.JUNGINGEN]:
		_row(age, "obrona, Oblężenie", ruler, _siege_wins(age, ruler))


## Wygrane atakującego i liczba bitew w falach Oblężenia epoki `age` (PveWaves, także epoki VI, jeszcze zamkniętej):
## najmniejsza, średnia i największa fala na zamek z załogą SIEGE_GARRISONS i składami MINE.
func _siege_wins(age: int, ruler: String) -> Vector2i:
	var out := Vector2i.ZERO
	var first := PveWaves._first_step(age)
	var last := PveWaves._last_step(age)
	for rank in RANKS:
		for mix in MINE:
			for step: int in [first, (first + last) / 2, last]:
				for i in SIEGE_GARRISONS.size():
					var b := _battle(age, rank, PveWaves._grown(age, step), _army(age, mix, SIEGE_GARRISONS[i]),
							SEEDS[(rank + i + step) % SEEDS.size()], {"defender": ruler})
					b.run()
					out += Vector2i(1 if b.winner == Battle.Winner.ATTACKER else 0, 1)
	return out


## Wiersz tabeli Markdown: wygrane strony władcy na liczbę bitew.
func _row(age: int, what: String, ruler: String, r: Vector2i) -> void:
	var wins := r.x if what.begins_with("atak") else r.y - r.x
	print("| %d | %s | %s | %d | %d | %.1f%% |" % [age + 1, what, "bez perka" if ruler.is_empty() else Rulers.ruler_name(ruler),
			wins, r.y, 100.0 * wins / r.y])


## Wygrane atakującego i liczba bitew. `o`: władcy, generałowie i rodzaj pierścienia murów. Skład z `mixes` ma strona
## badana, druga przechodzi składy THEIRS.
func _wins(age: int, mixes: Array, o: Dictionary) -> Vector2i:
	var out := Vector2i.ZERO
	var defends := o.has("defender") or o.has("wall")
	var garrison: int = SETUPS[age][0]
	var sizes: Array = SETUPS[age][1]
	for rank in RANKS:
		for mix: String in mixes:
			for other in THEIRS:
				for i in sizes.size():
					var attackers := _army(age, other if defends else mix, int(sizes[i])) + (SETUPS[age][2] as Array)
					var defenders := _army(age, mix if defends else other, garrison)
					var b := _battle(age, rank, attackers, defenders, SEEDS[(rank + i) % SEEDS.size()], o)
					b.run()
					out += Vector2i(1 if b.winner == Battle.Winner.ATTACKER else 0, 1)
	return out


func _battle(age: int, rank: int, attackers: Array, defenders: Array, seed_value: int, o: Dictionary) -> Battle:
	var bot := BotRoster.generate(BotRoster.first_of_age(mini(age, BotRoster.AGES - 1)) + rank)
	var grid := bot.grid
	for id: int in grid.kinds:
		if age >= BotRoster.AGES and BuildingTypes.has_levels(grid.kinds[id]):
			grid.levels[id] = Ages.total_level(age, 1 + (grid.levels[id] - 1) % Ages.LEVELS_PER_AGE)
		if o.has("wall") and BuildingTypes.is_wall(grid.kinds[id]):
			grid.kinds[id] = int(o["wall"])
	grid.ruler = o.get("defender", "") as String
	var b := Battle.create_squads(grid, bot.objective, attackers, defenders, bot.spawn, seed_value)
	b.set_ruler(SIDE.ATTACKER, o.get("attacker", "") as String)
	if o.has("attack_perk"):
		b.set_ruler_perk(SIDE.ATTACKER, int(o["attack_perk"]))
	if o.has("attack_general"):
		b.set_general(SIDE.ATTACKER, o["attack_general"] as Generals.General)
	if o.has("defense_general"):
		b.set_general(SIDE.DEFENDER, o["defense_general"] as Generals.General)
	return b


## Armia `total` ludzi w pełnych oddziałach; oddział klasy bierze najnowszą jednostkę epoki `age` albo starszą.
func _army(age: int, mix: String, total: int) -> Array:
	var units: Array[int] = []
	if mix == "tarcze":
		units = [U.PAVISIER if age >= 2 else U.SHIELDBEARER]
	else:
		for c: int in MIXES[mix]:
			units.append(_unit(age, c))
	var out: Array = []
	var left := total
	while left > 0:
		var n := mini(left, RecruitmentConfig.SQUAD_SIZE)
		out.append([units[out.size() % units.size()], n])
		left -= n
	return out


func _unit(age: int, unit_class: int) -> int:
	var best := -1
	for u in UnitTypes.UNITS.size():
		if UnitTypes.unit_class(u) == unit_class and UnitTypes.age(u) <= age \
				and not UnitTypes.NOT_IN_DEFENSE.has(u) and (best < 0 or UnitTypes.age(u) > UnitTypes.age(best)):
			best = u
	return best


func _general(kind: int, perk: int) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	g.level = Generals.PERK_LEVEL
	g.perk = perk
	return g
