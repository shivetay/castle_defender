extends TestCase
## Strzelec wyborowy epoki V (#964, ADR 0136): jednostka specjalna z Puszkarza (A58 Gwintówka) z gwintówką, kulami
## i prochem. Przeładowuje wolno jak Muszkieter. Wśród wrogów w swoim zasięgu celuje najpierw w machiny oblężnicze
## i działa (bez pomocników inżynierii), potem w strzelców, a bez nich w najbliższego; w ataku i w obronie, bez
## jednostek w wieży oblężniczej. Eskortując taran, bije wroga przy taranie. Bez towarów nie ma
## rekrutacji, epoka IV i brak A58 blokują. Gwintówka powstaje od poziomu 21 z żelaza i drewna. Ten sam seed daje tę
## samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const ArmyScale := preload("res://tests/test_army_scale.gd")
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const HOUR := 3_600_000
const SPAWN := Vector2i(32, 60)
const M := AttackPlan.Manoeuvre
const MIGRATION := "res://supabase/migrations/20270115100000_sharpshooter.sql"
const PGTAP := "res://supabase/tests/database/sharpshooter_test.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Otwarte pole z samym donżonem: bitwa jednostek bez murów.
func _battle(attackers: Array, defenders: Array, seed_value: int = 964) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


func _recipe(good: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		if (GoodsConfig.RECIPES[i][5] as Dictionary).has(good):
			return i
	return -1


## Wojownicy strony `side` rodzaju `unit` w kolejności listy bitwy.
func _all(b: Battle, side: int, unit: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.unit == unit:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.wall = 0
	f.path.clear()


## Wszyscy poza grą: daleko od strzelca, poza wzrokiem.
func _park(b: Battle) -> void:
	for f in b.fighters:
		_put(f, Vector2i(1, 1))


func test_stats_costs_and_tech() -> bool:
	var u := U.SHARPSHOOTER
	assert_eq(u, 42, "nowa jednostka na końcu")
	assert_eq(UnitTypes.unit_name(u), "Strzelec wyborowy", "nazwa")
	assert_eq(UnitTypes.unit_class(u), C.SPECIAL, "specjalna")
	assert_eq(UnitTypes.age(u), 4, "epoka V")
	assert_eq(UnitTypes.building(u), K.GUNSMITH, "Puszkarz")
	assert_eq(UnitTypes.required_tech(u), "A58", "A58 Gwintówka")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [45, 45, 10, 2],
			"Strzelec wyborowy z ustaleń #964")
	assert_eq(UnitTypes.resource_cost(u), {R.FOOD: 20}, "20 żywności")
	assert_eq(UnitTypes.goods_cost(u, 4), {G.RIFLE: 1, G.BULLET: 10, G.POWDER: 2}, "gwintówka, 10 kul i 2 prochu")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [2, 5, 80],
			"utrzymanie 2/h (ADR 0145), udźwig 5 jak Muszkieter, 80 s")
	assert_eq(RecruitmentConfig.men_per_unit(u), RecruitmentConfig.MEN_PER_CLASS[C.SPECIAL], "ludzie jak specjalni")
	assert_true(UnitTypes.in_attack(u) and UnitTypes.in_defense(u), "atakuje i broni")
	assert_eq(UnitTypes.successor(u), -1, "bez następcy")
	assert_eq(UnitTypes.predecessor(u), -1, "nie jest ewolucją")
	assert_eq(Strength.unit_powers()[u], 27, "siła 27")
	assert_eq(Strength.unit_powers(BattleConfig.GARRISON_HP_PERCENT)[u], 27, "siła w garnizonie 27")
	return true


func test_tech_a58() -> bool:
	assert_true(TechTree.has("A58"), "A58 w drzewku")
	assert_eq(TechTree.tech_name("A58"), "Gwintówka", "nazwa")
	assert_eq(TechTree.branch("A58"), TechTree.Branch.ATTACK, "gałąź Atak")
	assert_eq(TechTree.age("A58"), 4, "epoka V")
	assert_eq(TechTree.requires("A58"), ["A15"] as Array[String], "wymaga A15")
	assert_true(not TechTree.is_key("A58") and not TechTree.is_doctrine("A58"), "zwykła technologia")
	assert_true(TechTree.effect("A58").contains("jednostka Strzelec wyborowy"), "A58 odblokowuje Strzelca wyborowego")
	assert_eq(ResearchConfig.tech_cost("A58"), [57020, 19005, 50685, 0] as Array[int], "koszt z drzewka (d = 2, n = 6)")
	assert_eq(ResearchConfig.tech_time_ms("A58"), 48_600_000, "13 h 30 min")
	var r := _research(["A1", "A6", "A9", "A12", "A13", "A15"])
	assert_eq(r.check("A58", 3), Research.Result.WRONG_AGE, "nie w epoce IV")
	assert_eq(r.check("A58", 4), Research.Result.OK, "w epoce V z A15")
	assert_eq(_research(["A1", "A6", "A9", "A12", "A13"]).check("A58", 4), Research.Result.MISSING_REQUIREMENTS,
			"bez A15 nie")
	return true


## Szkoli go Puszkarz; bez towarów nie ma rekrutacji, epoka IV i brak A58 blokują. Ten sam stan, ten sam wynik.
func test_recruit_in_gunsmith_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
		var smith := grid.place_kind(_free_cell(grid, K.GUNSMITH), K.GUNSMITH, 21)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["A58"])
		goods.amounts[G.BULLET] = 20
		goods.amounts[G.POWDER] = 4
		assert_eq(rec.start(U.SHARPSHOOTER, smith, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "bez gwintówki")
		goods.amounts[G.RIFLE] = 2
		goods.amounts[G.BULLET] = 9
		assert_eq(rec.start(U.SHARPSHOOTER, smith, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "brak kul blokuje rekrutację")
		goods.amounts[G.BULLET] = 20
		assert_eq(rec.availability(U.SHARPSHOOTER, grid, research, 3), Recruitment.Result.WRONG_AGE, "w epoce IV jeszcze nie")
		assert_eq(rec.availability(U.SHARPSHOOTER, grid, _research([]), 4), Recruitment.Result.NEEDS_TECH, "bez A58 nie")
		assert_eq(rec.start(U.SHARPSHOOTER, smith, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.OK, "z towarami")
		assert_eq([goods.amounts[G.RIFLE], goods.amounts[G.BULLET], goods.amounts[G.POWDER]], [1, 10, 2],
				"zeszła gwintówka, 10 kul i 2 prochu")
		assert_eq(e.amounts[R.FOOD], 980, "zeszło 20 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	assert_true(RecruitPanel.units_for(K.GUNSMITH).has(U.SHARPSHOOTER), "na liście Puszkarza")
	assert_true(not RecruitPanel.units_for(K.ARCHERY_RANGE).has(U.SHARPSHOOTER), "nie na Placu łuczniczym")
	return true


## Przeładowanie jak Muszkieter, pocisk prosty jak bełt; bez salwy, w obronie nie zużywa strzał ani bełtów.
func test_reload_like_musketeer() -> bool:
	assert_true(BattleConfig.SLOW_RELOAD_UNITS.has(U.SHARPSHOOTER), "wolne przeładowanie")
	assert_true(not BattleConfig.VOLLEY_UNITS.has(U.SHARPSHOOTER), "bez salwy")
	assert_true(BattleConfig.SNIPER_UNITS.has(U.SHARPSHOOTER), "wyborowy strzał")
	var b := _battle([[U.SHARPSHOOTER, 1]], [[U.HAJDUK, 1]])
	assert_eq(b.reload_ticks(U.SHARPSHOOTER), b.reload_ticks(U.MUSKETEER), "przeładowanie jak Muszkieter")
	assert_eq(BattleEffects.missile_for(U.SHARPSHOOTER), BattleEffects.Missile.BOLT, "pocisk prosty jak bełt")
	assert_true(not BattleConfig.BOLT_UNITS.has(U.SHARPSHOOTER) and not BattleConfig.ARROW_UNITS.has(U.SHARPSHOOTER),
			"w obronie nie zużywa strzał ani bełtów")
	assert_true(UnitTypes.attack_range(U.SHARPSHOOTER) >= BattleConfig.RANGED_MIN_RANGE, "strzela z dystansu")
	return true


## Strzelec wyborowy strony `side` przeciw włócznikowi, dwóm łucznikom i taranowi drugiej strony. Wszyscy poza grą,
## strzelec na (32, 50), a reszta tam, gdzie ustawi test.
func _duel(side: int) -> Dictionary:
	var mine: Array = [[U.SHARPSHOOTER, 1]]
	var theirs: Array = [[U.SPEARMAN, 1], [U.ARCHER, 2], [U.RAM, 1]]
	var b := _battle(mine, theirs) if side == SIDE.ATTACKER else _battle(theirs, mine)
	var other := SIDE.DEFENDER if side == SIDE.ATTACKER else SIDE.ATTACKER
	_park(b)
	var sniper: Battle.Fighter = _all(b, side, U.SHARPSHOOTER)[0]
	_put(sniper, Vector2i(32, 50))
	var archers := _all(b, other, U.ARCHER)
	return {"b": b, "sniper": sniper, "spear": _all(b, other, U.SPEARMAN)[0], "archer": archers[0],
		"archer2": archers[1], "ram": _all(b, other, U.RAM)[0]}


## Pierwszeństwo: machina przed strzelcem, strzelec przed najbliższym, remis do bliższego, a potem do wcześniejszego
## na liście; wróg poza zasięgiem i w wieży oblężniczej się nie liczy. Tak samo w ataku i w obronie.
func test_targets_engines_then_ranged() -> bool:
	for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		var tag := "atak" if side == SIDE.ATTACKER else "obrona"
		var d := _duel(side)
		var b: Battle = d["b"]
		var sniper: Battle.Fighter = d["sniper"]
		var spear: Battle.Fighter = d["spear"]
		var archer: Battle.Fighter = d["archer"]
		var archer2: Battle.Fighter = d["archer2"]
		var ram: Battle.Fighter = d["ram"]
		_put(spear, Vector2i(33, 50))
		_put(archer, Vector2i(32, 45))
		_put(ram, Vector2i(32, 42))
		assert_eq(b._enemy_for(sniper), ram, "%s: machina przed strzelcem i najbliższym" % tag)
		_put(ram, Vector2i(1, 1))
		assert_eq(b._enemy_for(sniper), archer, "%s: strzelec przed najbliższym" % tag)
		_put(archer2, Vector2i(32, 47))
		assert_eq(b._enemy_for(sniper), archer2, "%s: z dwóch strzelców bliższy" % tag)
		_put(archer2, Vector2i(37, 50))
		assert_eq(b._enemy_for(sniper), archer, "%s: remis odległości do wcześniejszego na liście" % tag)
		_put(archer, Vector2i(1, 1))
		_put(archer2, Vector2i(32, 38))
		assert_eq(b._enemy_for(sniper), spear, "%s: strzelec poza zasięgiem nie liczy się, bije najbliższego" % tag)
		_put(archer2, Vector2i(32, 45))
		archer2.aboard = ram.id
		assert_eq(b._enemy_for(sniper), spear, "%s: strzelec w wieży oblężniczej nie liczy się" % tag)
		archer2.aboard = 0
		_put(archer2, Vector2i(1, 1))
		assert_eq(b._enemy_for(sniper), spear, "%s: bez machin i strzelców najbliższy wróg" % tag)
	return true


## Zwykły strzelec dalej bije najbliższego: pierwszeństwo ma tylko Strzelec wyborowy.
func test_other_ranged_keep_nearest() -> bool:
	var b := _battle([[U.MUSKETEER, 1]], [[U.SPEARMAN, 1], [U.RAM, 1]])
	_park(b)
	var musketeer: Battle.Fighter = _all(b, SIDE.ATTACKER, U.MUSKETEER)[0]
	var spear: Battle.Fighter = _all(b, SIDE.DEFENDER, U.SPEARMAN)[0]
	_put(musketeer, Vector2i(32, 50))
	_put(spear, Vector2i(33, 50))
	_put(_all(b, SIDE.DEFENDER, U.RAM)[0], Vector2i(32, 46))
	assert_eq(b._enemy_for(musketeer), spear, "Muszkieter bije najbliższego")
	assert_eq(Battle._sniper_rank(U.RAM), 0, "taran to machina")
	assert_eq(Battle._sniper_rank(U.ARCHER), 1, "łucznik to strzelec")
	assert_eq(Battle._sniper_rank(U.SPEARMAN), -1, "włócznik bez pierwszeństwa")
	return true


## Machiny to cała artyleria oraz Taran, Kot, Wieża oblężnicza i Wóz wojenny; pomocnicy z klasy inżynieryjnej
## (Kopacz, Cieśla, Drabiniarz, Górnik) to ludzie bez pierwszeństwa (decyzja właścicielki, #964).
func test_machines_without_engineering_helpers() -> bool:
	for unit: int in BattleConfig.ARTILLERY:
		assert_eq(Battle._sniper_rank(unit), 0, "%s: działo albo machina miotająca" % UnitTypes.unit_name(unit))
	for unit: int in [U.RAM, U.MANTLET, U.SIEGE_TOWER, U.WAR_WAGON]:
		assert_eq(Battle._sniper_rank(unit), 0, "%s: machina oblężnicza" % UnitTypes.unit_name(unit))
	for unit: int in [U.DIGGER, U.CARPENTER, U.LADDERMAN, U.MINER]:
		assert_eq(UnitTypes.unit_class(unit), UnitTypes.ENGINEERING, "%s z klasy inżynieryjnej" % UnitTypes.unit_name(unit))
		assert_eq(Battle._sniper_rank(unit), -1, "%s: pomocnik bez pierwszeństwa" % UnitTypes.unit_name(unit))
	for unit: int in BattleConfig.SNIPER_PRIORITY_MACHINES:
		assert_eq(UnitTypes.unit_class(unit), UnitTypes.ENGINEERING, "%s: machina z klasy inżynieryjnej" % UnitTypes.unit_name(unit))
	return true


## Cieśla i Górnik bliżej niż łucznik nie odciągają strzału: Strzelec wyborowy bierze łucznika, a bez niego
## najbliższego pomocnika jak zwykły wróg. W ataku i w obronie.
func test_helpers_not_preferred_over_ranged() -> bool:
	for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		var tag := "atak" if side == SIDE.ATTACKER else "obrona"
		var mine: Array = [[U.SHARPSHOOTER, 1]]
		var theirs: Array = [[U.CARPENTER, 1], [U.MINER, 1], [U.ARCHER, 1]]
		var b := _battle(mine, theirs) if side == SIDE.ATTACKER else _battle(theirs, mine)
		var other := SIDE.DEFENDER if side == SIDE.ATTACKER else SIDE.ATTACKER
		_park(b)
		var sniper: Battle.Fighter = _all(b, side, U.SHARPSHOOTER)[0]
		var carpenter: Battle.Fighter = _all(b, other, U.CARPENTER)[0]
		var miner: Battle.Fighter = _all(b, other, U.MINER)[0]
		var archer: Battle.Fighter = _all(b, other, U.ARCHER)[0]
		_put(sniper, Vector2i(32, 50))
		_put(carpenter, Vector2i(33, 50))
		_put(miner, Vector2i(32, 48))
		_put(archer, Vector2i(32, 44))
		assert_eq(b._enemy_for(sniper), archer, "%s: łucznik przed Cieślą i Górnikiem" % tag)
		_put(archer, Vector2i(1, 1))
		assert_eq(b._enemy_for(sniper), carpenter, "%s: bez strzelca najbliższy, choćby pomocnik" % tag)
	return true


## Kot i włócznik obok obrońcy: Strzelec wyborowy w krokach bitwy trafia Kota, a bliższego włócznika nie rusza.
## Ten sam seed daje ten sam przebieg.
func _shoot_machine() -> Array:
	var b := _battle([[U.SPEARMAN, 1], [U.MANTLET, 1]], [[U.SHARPSHOOTER, 1]])
	_park(b)
	var sniper: Battle.Fighter = _all(b, SIDE.DEFENDER, U.SHARPSHOOTER)[0]
	var spear: Battle.Fighter = _all(b, SIDE.ATTACKER, U.SPEARMAN)[0]
	var kot: Battle.Fighter = _all(b, SIDE.ATTACKER, U.MANTLET)[0]
	_put(sniper, Vector2i(32, 50))
	_put(spear, Vector2i(33, 50))
	_put(kot, Vector2i(32, 44))
	sniper.cooldown = 0  # odnowienie na starcie bitwy jest losowe (do ATTACK_COOLDOWN_TICKS - 1)
	var spear_hp := spear.hp
	var kot_hp := kot.hp
	for i in 10:
		b.step()
	assert_true(kot.hp < kot_hp, "Kot trafiony")
	assert_eq(spear.hp, spear_hp, "bliższy włócznik nietknięty")
	return [kot.hp, spear.hp, sniper.hp, b.checksum()]


func test_battle_steps_hit_the_machine() -> bool:
	assert_eq(_shoot_machine(), _shoot_machine(), "ten sam seed, ten sam przebieg")
	return true


## Taranowanie bramy: Strzelec wyborowy w osłonie taranu bije włócznika przy taranie, choć łucznik z pierwszeństwem
## stoi w jego zasięgu, ale daleko od taranu (review #1004).
func test_ram_escort_shoots_enemy_at_the_ram() -> bool:
	# donżon w pierścieniu palisady z bramą w dolnym boku, jak w test_attack_plan.gd
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	@warning_ignore("integer_division")
	var gx := ring.position.x + ring.size.x / 2 - 1
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			if y == ring.end.y - 1 and x >= gx and x < gx + 3:
				continue
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 1)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 1)
	assert_true(grid.place(Rect2i(gx, ring.end.y - 1, 3, 1), K.GATE, 1) != 0, "brama stoi")
	var b := Battle.create_squads(grid, keep, [[U.RAM, 1], [U.SHARPSHOOTER, 1]], [[U.SPEARMAN, 1], [U.ARCHER, 1]],
			SPAWN, 964)
	var p := AttackPlan.new()
	p.add(1, M.RAM_GATE)
	var o := p.add(2, M.RAM_GATE)
	b.set_plan(p)
	_park(b)
	var sniper: Battle.Fighter = _all(b, SIDE.ATTACKER, U.SHARPSHOOTER)[0]
	var ram: Battle.Fighter = _all(b, SIDE.ATTACKER, U.RAM)[0]
	var spear: Battle.Fighter = _all(b, SIDE.DEFENDER, U.SPEARMAN)[0]
	var archer: Battle.Fighter = _all(b, SIDE.DEFENDER, U.ARCHER)[0]
	_put(sniper, Vector2i(32, 56))
	_put(ram, Vector2i(32, 50))
	_put(spear, Vector2i(33, 50))
	_put(archer, Vector2i(41, 56))
	assert_eq(b._enemy_for(sniper), archer, "z pierwszeństwa łucznik, daleko od taranu")
	var spear_hp := spear.hp
	sniper.cooldown = 0  # odnowienie na starcie bitwy jest losowe, a tu sprawdzamy jeden strzał
	b._order_ram(sniper, o, Battle._squad_key(SIDE.ATTACKER, 2))
	assert_eq(sniper.target, spear.id, "osłona celuje we włócznika przy taranie")
	assert_true(spear.hp < spear_hp, "włócznik przy taranie trafiony")
	return true


## Ta sama bitwa ze Strzelcami wyborowymi w ataku i w obronie: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle([[U.SHARPSHOOTER, 4], [U.GUARDSMAN, 3], [U.RAM, 1]],
				[[U.SHARPSHOOTER, 2], [U.MUSKETEER, 3], [U.KNIGHT, 2]])
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


## Gwintówka (Puszkarz): nowy towar na końcu, przepis na końcu, od poziomu 21, bez złota.
func test_good_and_recipe() -> bool:
	assert_eq(G.RIFLE, 41, "towar 41, jak na serwerze")
	assert_eq(GoodsConfig.count(), 49, "49 towarów (od #643 z saletrą, od #965 z pistoletem, od #1091 z bębnem)")
	assert_eq(GoodsConfig.NAMES[G.RIFLE], "Gwintówka", "nazwa gwintówki")
	assert_eq(GoodsConfig.producer_name(G.RIFLE), "Puszkarz", "gwintówka od Puszkarza")
	assert_eq(GoodsConfig.capacity(G.RIFLE), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_true(RecruitPanel.stock_goods().has(G.RIFLE), "w zapasie zbrojowni")
	assert_true(RecruitPanel.unit_goods().has(G.RIFLE), "towar jednostkowy")
	var i := _recipe(G.RIFLE)
	assert_eq(i, 40, "przepis za muszkietem (ułamki cykli w zapisie są indeksowane pozycją)")
	assert_eq(GoodsConfig.RECIPES[i], ["gunsmith", 21, 1, {R.WOOD: 1}, {G.IRON: 4}, {G.RIFLE: 1}, {}],
			"Puszkarz od 21: 4 żelaza i drewno")
	assert_eq(GoodsConfig.cycles_per_hour(i, 20), 0, "IV.5: jeszcze nie")
	var rates: Array[int] = []
	for level in range(21, 26):
		rates.append(GoodsConfig.cycles_per_hour(i, level))
	assert_eq(rates, [18, 19, 20, 21, 22] as Array[int], "18–22 na godzinę na V.1–V.5 jak muszkiet")
	return true


## Puszkarz V.1 w godzinę robi 18 gwintówek z 4 żelaza każda; bez żelaza nic. Ten sam stan, ten sam wynik.
func test_gunsmith_makes_rifles() -> bool:
	var runs: Array = []
	for attempt in 2:
		var e := Economy.new(T0)
		e.amounts[R.WOOD] = 10000
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 10000
		goods.update(T0 + HOUR, {"gunsmith": [21] as Array[int]}, e)
		assert_eq(goods.amounts[G.RIFLE], 18, "18 gwintówek w godzinę")
		assert_eq(goods.amounts[G.IRON], 10000 - 18 * 2 - 18 * 3 - 18 * 4 - 18 * 2, "4 żelaza na gwintówkę (od #965 też pistolet)")
		runs.append(goods.amounts.duplicate())
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	var empty := Goods.new(T0)
	var e2 := Economy.new(T0)
	e2.amounts[R.WOOD] = 10000
	empty.update(T0 + HOUR, {"gunsmith": [21] as Array[int]}, e2)
	assert_eq(empty.amounts[G.RIFLE], 0, "bez żelaza bez gwintówek")
	return true


## Zapis sprzed #964 (41 towarów) wczytuje się bez gwintówek.
func test_old_save_without_rifle() -> bool:
	var old := Goods.new()
	var amounts: Array = []
	for i in 41:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.MUSKET], 5, "zapis sprzed #964: towary bez zmian")
	assert_eq(old.amounts[G.RIFLE], 0, "zapis sprzed #964: bez gwintówek")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona dla każdego towaru")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	for icon: Array in [PixelIcons.UNITS[U.SHARPSHOOTER], PixelIcons.GOODS[G.RIFLE]]:
		var pixels := 0
		var purple := false
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
				pixels += 0 if ch == "." else 1
				purple = purple or (ch != "." and PixelIcons.LEGEND[ch] == Palette.AGE_V_ACCENT)
		assert_true(pixels >= 8, "ikona ma treść")
		assert_true(purple, "fiolet epoki V")
	for other in UnitTypes.count():
		if other != U.SHARPSHOOTER:
			assert_true(PixelIcons.UNITS[U.SHARPSHOOTER] != PixelIcons.UNITS[other], "własna ikona jednostki")
	for other in GoodsConfig.count():
		if other != G.RIFLE:
			assert_true(PixelIcons.GOODS[G.RIFLE] != PixelIcons.GOODS[other], "własna ikona gwintówki")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.SHARPSHOOTER]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(UnitTypes.ROLES[U.SHARPSHOOTER].contains("machiny"), "opis mówi o celowaniu")
	return true


## Serwer zna Strzelca wyborowego, gwintówkę i A58 (migracja *_sharpshooter.sql): tabele, Puszkarz, epoka V z A58,
## siła, przepis, liczba towarów i drzewko, bez uprawnień klienta.
func test_server_migration_knows_sharpshooter() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 43 rodzaje i 42 towary w tej migracji; nowsze tabele mają *_barber_surgeon.sql (#470) i migracje epoki VI (#1087)
	const N := 43
	const GOODS_N := 42
	assert_true(sql.contains("UNIT_COUNT = %d" % N), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select %d $$" % N), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_1025],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S]]:
		var first: Array = (pair[1] as Array).slice(0, N)
		assert_true(sql.contains("%s = %s" % [pair[0], str(first)]) and sql.contains("array%s" % str(first)),
				pair[0] as String)
	var classes: Array[int] = []
	for unit in N:
		classes.append(UnitTypes.unit_class(unit))
	assert_true(sql.contains("UNIT_CLASS = %s" % str(classes)) and sql.contains("array%s" % str(classes)), "klasy")
	assert_true(sql.contains("[4, \"A58\", %d]]" % K.GUNSMITH), "reguła Strzelca wyborowego: epoka V, A58, Puszkarz")
	assert_true(sql.contains("{\"%d\": 10, \"%d\": 2, \"%d\": 1}]" % [G.BULLET, G.POWDER, G.RIFLE]),
			"towary Strzelca wyborowego")
	assert_true(sql.contains("[0, 0, 20, 0]]"), "20 żywności")
	assert_true(sql.contains("between 0 and %d" % (N - 1)), "siła obrony zna Strzelca wyborowego")
	var power := str(Strength.unit_powers().slice(0, N))
	var garrison := str(Strength.unit_powers(BattleConfig.GARRISON_HP_PERCENT).slice(0, N))
	assert_true(sql.contains("UNIT_POWER = " + power) and sql.contains("array" + power), "siła jednostek")
	assert_true(sql.contains("GARRISON_UNIT_POWER = " + garrison) and sql.contains("array" + garrison), "siła w garnizonie")
	assert_true(sql.contains("[%d, 21, 1, {\"%d\": 1}]]" % [K.GUNSMITH, G.RIFLE]), "przepis gwintówki na końcu")
	assert_true(sql.contains("{\"%d\": 3}, {\"%d\": 4}]" % [G.IRON, G.IRON]), "wejście gwintówki: 4 żelaza")
	assert_true(sql.contains("[%d, 21, 1, {\"%d\": 1}], [%d, 21, 1, {\"%d\": 1}]]" % [K.GUNSMITH, R.WOOD, K.GUNSMITH, R.WOOD]),
			"drewno gwintówki w zużyciu surowców")
	assert_true(sql.contains("GOODS_COUNT = %d" % GOODS_N), "liczba towarów")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41"),
			"starsze klienty z 22–41 towarami")
	assert_true(sql.contains("v_n constant integer := %d;" % GOODS_N), "bilans liczy wszystkie towary")
	assert_eq(sql.count("generate_series(0, %d)" % (GOODS_N - 1)), 2, "zapas i plan wszystkich towarów")
	assert_true(sql.contains("\"A58\": [4, [\"A15\"]]"), "A58 w private.tech_tree")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
