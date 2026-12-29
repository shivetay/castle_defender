class_name PveWaves
extends RefCounted
## Samouczek PvE (#16): 5 fal oblężenia o rosnącej trudności. Przycisk Oblężenie startuje kolejną
## falę na zamku gracza: fala atakuje donżon (#120), a bronią go oddziały z rekrutacji (#89).
## Wygrana fala daje surowce i odblokowuje następną, a polegli obrońcy znikają z armii (#164).
## Skład fal i nagrody są TYMCZASOWE (decyzja właściciela).
## Po samouczku (fala 6+) fale idą bez końca (#753, #491, ADR 0103): skład bazowy epoki rośnie o GROWTH_PERCENT
## na falę do MAX_ENEMIES wrogów, potem fala zaczyna od składu kolejnej epoki, a po ostatniej stoi na pułapie.
## Fale po samouczku dają zasoby i towary do produkcji, liczone przez serwer z jego licznika nagrodzonych fal
## (#843, ADR 0104), najwyżej ENDLESS_DAILY_REWARDS razy na dobę.

## Fale samouczka.
const COUNT := 5
## Najwyższy numer fali w zapisie (indeks od 0).
const MAX_WAVE := 9999
## Wzrost liczby każdej jednostki na falę, w procentach składu bazowego epoki.
const GROWTH_PERCENT := 20
## Najwięcej wrogów w fali (wydajność na telefonie).
const MAX_ENEMIES := 80
const U := UnitTypes.Unit
## Fale: lista oddziałów [rodzaj, liczba] jak w Battle.create_squads. Same jednostki epoki I.
## Każda jest wyraźnie słabsza niż EXPECTED_DEFENCE, bo atakujący ma przewagę zdobywania (10 s).
const WAVES: Array = [
	[[U.PEASANT, 3]],
	[[U.PEASANT, 5]],
	[[U.PEASANT, 3], [U.AXE_WARRIOR, 2]],
	[[U.AXE_WARRIOR, 4], [U.JAVELINEER, 3], [U.ARCHER, 2]],
	[[U.AXE_WARRIOR, 8], [U.JAVELINEER, 3], [U.ARCHER, 3], [U.RIDER, 1]],
]
## Nagroda za falę po samouczku: zasoby [drewno, kamień, żywność, złoto] za każdego wroga, razy numer epoki wroga.
const ENDLESS_RES_PER_ENEMY: Array[int] = [10, 6, 10, 0]
## Towary za falę po samouczku: po 1 sztuce na każdych GOODS_PER_ENEMIES wrogów z każdego towaru epoki wroga.
const GOODS_PER_ENEMIES := 5
const ENDLESS_GOODS: Array = [
	[GoodsConfig.Good.RAW_HIDE, GoodsConfig.Good.BONE, GoodsConfig.Good.SINEW, GoodsConfig.Good.FEATHER, GoodsConfig.Good.FLAX],
	[GoodsConfig.Good.RAW_HIDE, GoodsConfig.Good.BONE, GoodsConfig.Good.SINEW, GoodsConfig.Good.FEATHER, GoodsConfig.Good.FLAX],
	[GoodsConfig.Good.FLAX, GoodsConfig.Good.RAW_HIDE, GoodsConfig.Good.CHARCOAL, GoodsConfig.Good.IRON],
	[GoodsConfig.Good.FLAX, GoodsConfig.Good.RAW_HIDE, GoodsConfig.Good.CHARCOAL, GoodsConfig.Good.IRON],
	# epoka V (#966): surowce epok III–IV i proch
	[GoodsConfig.Good.FLAX, GoodsConfig.Good.RAW_HIDE, GoodsConfig.Good.CHARCOAL, GoodsConfig.Good.IRON,
			GoodsConfig.Good.POWDER],
	# epoka VI (#1092): jak V i saletra
	[GoodsConfig.Good.FLAX, GoodsConfig.Good.RAW_HIDE, GoodsConfig.Good.CHARCOAL, GoodsConfig.Good.IRON,
			GoodsConfig.Good.POWDER, GoodsConfig.Good.SALTPETRE],
]
## Nagrodzone fale po samouczku na dobę (serwer, zegar serwera).
const ENDLESS_DAILY_REWARDS := 5
## Najkrótsza wygrana fala po samouczku, którą przyjmuje serwer (WAVE_ENDLESS_MIN_S).
const ENDLESS_MIN_S := 30
## Składy bazowe fal po samouczku, po epokach (I–VI): 8 lekkiej piechoty, 3 strzelców, 3 ciężkiej piechoty, 1 konny;
## w epoce V (#1255) także 1 Dragon, a w epoce VI (#1092, ADR 0236) Ułan, Działo 12-funtowe i Haubica.
## Epoka I to fala 5 samouczka; fala 6 to ona +20%. Nowa epoka to nowy wiersz. Epoka V (#956, ADR 0126) przesuwa
## pułap wzrostu fal na siebie; od #966 ma własne jednostki, a konnym jest Rajtar (#965), obok niego Dragon (#1255).
## Fale idą tylko przez epoki otwarte dla gracza (`open_ages`, Ages.OPEN_COUNT): dopóki przebudowy Dworu na VI nie da się
## zlecić, pułap stoi w epoce V i nikt nie dostaje jednostek ani saletry epoki VI (ADR 0141, ADR 0236).
const AGE_BASES: Array = [
	[[U.AXE_WARRIOR, 8], [U.JAVELINEER, 3], [U.ARCHER, 3], [U.RIDER, 1]],
	[[U.SPEARMAN, 8], [U.REFLEX_ARCHER, 3], [U.GAMBESON_WARRIOR, 3], [U.LANCER, 1]],
	[[U.BUCKLER_SWORDSMAN, 8], [U.CROSSBOWMAN, 3], [U.HALBERDIER, 3], [U.KNIGHT, 1]],
	[[U.MERCENARY, 8], [U.ARQUEBUSIER, 3], [U.PIKEMAN, 3], [U.KNIGHT, 1]],
	[[U.HAJDUK, 8], [U.MUSKETEER, 3], [U.GUARDSMAN, 3], [U.REITER, 1], [U.DRAGOON, 1]],
	[[U.VOLTIGEUR, 8], [U.FUSILIER, 3], [U.GRENADIER, 3], [U.CUIRASSIER, 1], [U.UHLAN, 1], [U.TWELVE_POUNDER, 1],
			[U.HOWITZER, 1]],
]
## Obrona, którą gracz może mieć w danym momencie samouczka (wzorzec do testu balansu): na start
## Dwór 1 i Koszary 1 dają limit 12, a Chłop to jedyna jednostka bez badań; potem toporniki (A39),
## łucznicy (A44) i Dwór 2.
const EXPECTED_DEFENCE: Array = [
	[[U.PEASANT, 6]],
	[[U.PEASANT, 10]],
	[[U.PEASANT, 8], [U.AXE_WARRIOR, 4]],
	[[U.PEASANT, 4], [U.AXE_WARRIOR, 8], [U.ARCHER, 4]],
	[[U.AXE_WARRIOR, 10], [U.ARCHER, 6], [U.JAVELINEER, 6]],
]
## Nagroda za pierwszą wygraną falę: [drewno, kamień, żywność, złoto].
const REWARDS: Array = [
	[100, 50, 100, 10], [150, 100, 150, 15], [200, 150, 200, 20], [300, 200, 300, 30], [500, 300, 500, 50],
]


## Oddziały fali `wave` (od 0), w samouczku z WAVES, a po nim ze składu bazowego epoki wroga.
static func squads(wave: int) -> Array:
	if is_tutorial(wave):
		return (WAVES[maxi(wave, 0)] as Array).duplicate(true)
	var step := endless_step(wave)
	return _grown(step.x, step.y)


static func is_tutorial(wave: int) -> bool:
	return wave < COUNT


## Epoka jednostek wroga w fali (0 = I).
static func enemy_age(wave: int) -> int:
	return 0 if is_tutorial(wave) else endless_step(wave).x


## Numer fali na ekranie: „3/5” w samouczku, „27” po nim.
static func label(wave: int) -> String:
	if is_tutorial(wave):
		return "%d/%d" % [wave + 1, COUNT]
	return "%d" % (wave + 1)


## Liczba jednostek po `k` krokach wzrostu: ceil(n × (100 + GROWTH_PERCENT·k) / 100), w liczbach całkowitych.
@warning_ignore("integer_division")
static func scaled(n: int, k: int) -> int:
	return (n * (100 + GROWTH_PERCENT * k) + 99) / 100


## Epoki fal po samouczku: składy z AGE_BASES, ale tylko epoki otwarte dla gracza (Ages.OPEN_COUNT). Serwer ma tę samą
## granicę (`private.open_ages` w `private.pve_endless_wave`).
static func open_ages() -> int:
	return mini(AGE_BASES.size(), Ages.OPEN_COUNT)


## Epoka i krok wzrostu fali po samouczku: Vector2i(epoka, k). W epoce I k zaczyna od 1 (fala 6 to fala 5 +20%),
## w kolejnych od 0. Po ostatniej otwartej epoce (open_ages) fale zostają na jej najwyższym kroku w limicie MAX_ENEMIES.
static func endless_step(wave: int) -> Vector2i:
	var left := wave - COUNT
	var last := open_ages() - 1
	for age in open_ages():
		var first := _first_step(age)
		var steps := _last_step(age) - first + 1
		if left < steps or age == last:
			return Vector2i(age, first + mini(left, steps - 1))
		left -= steps
	return Vector2i(last, _last_step(last))


static func _first_step(age: int) -> int:
	return 1 if age == 0 else 0


## Najwyższy krok epoki, przy którym fala mieści się w MAX_ENEMIES.
static func _last_step(age: int) -> int:
	var k := _first_step(age)
	while _total(age, k + 1) <= MAX_ENEMIES:
		k += 1
	return k


static func _total(age: int, k: int) -> int:
	var n := 0
	for sq: Array in AGE_BASES[age] as Array:
		n += scaled(int(sq[1]), k)
	return n


static func _grown(age: int, k: int) -> Array:
	var out: Array = []
	for sq: Array in AGE_BASES[age] as Array:
		out.append([int(sq[0]), scaled(int(sq[1]), k)])
	return out


## Nagroda za falę `wave`. W samouczku z REWARDS; po nim ENDLESS_RES_PER_ENEMY × wrogowie × numer epoki, bez złota,
## więc doktryna i perk jej nie zmieniają (ADR 0104).
## `doctrine`: doktryna zamku (#107); Kupiecka daje +10% złota (CastleDoctrine.reward_gold, jak `end_wave`).
## `ruler_perk`: perk władcy; Kupiec (#39) daje +10% złota przed doktryną (RulerPerks.reward_gold).
static func reward(wave: int, doctrine: int = CastleDoctrine.Doctrine.NONE,
		ruler_perk: int = RulerPerks.Perk.NONE) -> Array[int]:
	var out: Array[int] = []
	if not is_tutorial(wave):
		var scale := size(wave) * (enemy_age(wave) + 1)
		for v: int in ENDLESS_RES_PER_ENEMY:
			out.append(v * scale)
		return out
	out.assign(REWARDS[maxi(wave, 0)] as Array)
	var gold := EconomyConfig.Res.GOLD
	out[gold] = CastleDoctrine.reward_gold(RulerPerks.reward_gold(out[gold], ruler_perk), doctrine)
	return out


## Towary za falę po samouczku: {towar: liczba}; w samouczku pusto.
@warning_ignore("integer_division")
static func goods_reward(wave: int) -> Dictionary:
	var out := {}
	if is_tutorial(wave):
		return out
	for good: int in ENDLESS_GOODS[enemy_age(wave)] as Array:
		out[good] = size(wave) / GOODS_PER_ENEMIES
	return out


## Liczba jednostek w fali.
static func size(wave: int) -> int:
	var n := 0
	for sq: Array in squads(wave):
		n += int(sq[1])
	return n


## Seed bitwy fali: z seeda zamku i numeru fali, więc powtórka tej samej fali przebiega tak samo.
static func battle_seed(world_seed: int, wave: int) -> int:
	return PixelCanvas.hash2(world_seed, wave, 0x5ec6e) & 0x7fffffff
