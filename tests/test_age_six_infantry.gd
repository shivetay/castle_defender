extends TestCase
## Piechota epoki VI (#1087, ADR 0179): Fizylier (A17 Bagnet), Woltyżer (A29) i Grenadier (A19), karabin i granat. Bagnet
## bije z bliska +20% bez wolnego przeładowania, Woltyżer dostaje 30% mniej od artylerii, granat trafia obszar 3×3,
## a A19 daje +15 morale oddziałom ataku z samej lekkiej i ciężkiej piechoty. Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const HOUR := 3_600_000
const SPAWN := Vector2i(32, 60)
const NEW_UNITS: Array[int] = [U.FUSILIER, U.VOLTIGEUR, U.GRENADIER]
const MIGRATION := "res://supabase/migrations/20270304120000_age_six_infantry.sql"
const PGTAP := "res://supabase/tests/database/age_six_infantry_test.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _research(codes: Array) -> Research:
	var r := Research.new()
	for code: String in codes:
		r.done[code] = true
	return r


## Otwarte pole z samym donżonem: bitwa jednostek bez murów.
func _battle(attackers: Array, defenders: Array, seed_value: int = 1087) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


func _all(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.wall = 0
	f.path.clear()


## Bitwa 1 na 1: napastnik `unit` o `distance` kratek od obrońcy `enemy`; reszta oddziałów poza grą.
func _duel(unit: int, enemy: int, distance: int, codes: Array) -> Array:
	var b := _battle([[unit, 1]], [[enemy, 1]])
	b.apply_research(SIDE.ATTACKER, _research(codes))
	for f in b.fighters:
		_put(f, Vector2i(1, 1))
	var a := _all(b, SIDE.ATTACKER)[0]
	var d := _all(b, SIDE.DEFENDER)[0]
	_put(a, Vector2i(32, 50))
	_put(d, Vector2i(32 + distance, 50))
	return [b, a, d]


func _recipe(good: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		if (GoodsConfig.RECIPES[i][5] as Dictionary).has(good):
			return i
	return -1


func test_stats_costs_and_classes() -> bool:
	# [nazwa, klasa, budynek, technologia, [HP, atak, zasięg, szybkość], żywność, towary]
	var want := {
		U.FUSILIER: ["Fizylier", C.RANGED, K.ARCHERY_RANGE, "A17", [75, 30, 6, 3], 24, {G.CARBINE: 1, G.BULLET: 15, G.POWDER: 3}],
		U.VOLTIGEUR: ["Woltyżer", C.LIGHT, K.BARRACKS, "A29", [50, 26, 8, 4], 19, {G.CARBINE: 1, G.BULLET: 10, G.POWDER: 2}],
		U.GRENADIER: ["Grenadier", C.HEAVY, K.WARBAND_HOUSE, "A19", [110, 38, 3, 3], 20, {G.SWORD: 1, G.GRENADE: 3}],
	}
	assert_eq([U.FUSILIER, U.VOLTIGEUR, U.GRENADIER], [43, 44, 45], "nowe jednostki na końcu (indeks w zapisie)")
	for u: int in want:
		var w: Array = want[u]
		assert_eq([UnitTypes.unit_name(u), UnitTypes.unit_class(u), UnitTypes.building(u), UnitTypes.required_tech(u)], w.slice(0, 4),
				"%s: klasa, budynek i technologia" % w[0])
		assert_eq(UnitTypes.age(u), 5, "%s: epoka VI" % w[0])
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], w[4], "%s: statystyki z notatki" % w[0])
		assert_eq(UnitTypes.resource_cost(u), {R.FOOD: int(w[5])}, "%s: żywność" % w[0])
		assert_eq(UnitTypes.goods_cost(u, 5), w[6], "%s: towary" % w[0])
		assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [2, 5, 100],
				"%s: utrzymanie 2/h, udźwig 5, 100 s" % w[0])
		assert_true(UnitTypes.in_attack(u) and UnitTypes.in_defense(u), "%s atakuje i broni" % w[0])
	return true


## A17 w epoce V po A15, A19 i A29 w epoce VI po A17.
func test_techs() -> bool:
	for row: Array in [["A17", 4, "A15", "Fizylier"], ["A19", 5, "A17", "Grenadier"], ["A29", 5, "A17", "Woltyżer"]]:
		var code: String = row[0]
		var age: int = row[1]
		assert_eq(TechTree.branch(code), TechTree.Branch.ATTACK, "%s: gałąź Atak" % code)
		assert_eq(TechTree.age(code), age, "%s: epoka" % code)
		assert_eq(TechTree.requires(code), [row[2]] as Array[String], "%s: wymaganie" % code)
		assert_true(not TechTree.is_key(code) and not TechTree.is_doctrine(code), "%s: zwykła technologia" % code)
		assert_true(TechTree.effect(code).contains(row[3] as String), "%s odblokowuje jednostkę" % code)
		assert_eq(ResearchConfig.tech_cost(code)[R.GOLD], 0, "%s bez złota (ADR 0175)" % code)
		var ready := _research([row[2]])
		assert_eq(ready.check(code, age - 1), Research.Result.WRONG_AGE, "%s: nie epokę wcześniej" % code)
		assert_eq(ready.check(code, age), Research.Result.OK, "%s: w swojej epoce" % code)
		assert_eq(_research([]).check(code, age), Research.Result.MISSING_REQUIREMENTS, "%s: bez wymagania nie" % code)
	return true


## Bez towarów nie ma rekrutacji; epoka V i brak technologii blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_six_with_goods() -> bool:
	for unit in NEW_UNITS:
		var tech := UnitTypes.required_tech(unit)
		var runs: Array = []
		for attempt in 2:
			var grid := BuildGrid.new(TerrainMap.generate(1337))
			grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
			var kind := UnitTypes.building(unit)
			var id := grid.place_kind(_free_cell(grid, kind), kind, 1)
			var e := Economy.new(T0)
			e.amounts[R.FOOD] = 1000
			var goods := Goods.new(T0)
			var rec := Recruitment.new()
			assert_eq(rec.availability(unit, grid, _research([tech]), 4), Recruitment.Result.WRONG_AGE, "w epoce V jeszcze nie")
			assert_eq(rec.availability(unit, grid, _research([]), 5), Recruitment.Result.NEEDS_TECH, "bez technologii nie")
			assert_eq(rec.start(unit, id, Recruitment.NEW_SQUAD, grid, e, goods, _research([tech]), 5, T0),
					Recruitment.Result.NO_GOODS, "bez towarów nie")
			var cost := UnitTypes.goods_cost(unit, 5)
			for good: int in cost:
				goods.amounts[good] = int(cost[good]) + 1
			assert_eq(rec.start(unit, id, Recruitment.NEW_SQUAD, grid, e, goods, _research([tech]), 5, T0),
					Recruitment.Result.OK, "z towarami")
			for good: int in cost:
				assert_eq(goods.amounts[good], 1, "zeszły towary")
			runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
		assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Ewolucje zostawiają starsze jednostki do szkolenia (ADR 0062).
func test_evolutions_keep_older_units() -> bool:
	for pair: Array in [[U.MUSKETEER, U.FUSILIER], [U.HAJDUK, U.VOLTIGEUR], [U.GUARDSMAN, U.GRENADIER]]:
		var old: int = pair[0]
		var new: int = pair[1]
		assert_eq(UnitTypes.successor(old), new, "%s → %s" % [UnitTypes.unit_name(old), UnitTypes.unit_name(new)])
		assert_eq(UnitTypes.successor(new), -1, "%s bez następcy" % UnitTypes.unit_name(new))
		assert_eq(UnitTypes.building(old), UnitTypes.building(new), "ten sam budynek")
		var list := RecruitPanel.units_for(UnitTypes.building(new))
		assert_eq(list.find(new), list.find(old) + 1, "następca zaraz za poprzednikiem")
	return true


# ---- bagnet (A17) ----

## Bagnet działa tylko z A17, tylko o 1 kratkę i tylko poza stanowiskami: +20% obrażeń i zwykłe odnowienie ciosu.
func test_bayonet_close_up() -> bool:
	for unit: int in [U.MUSKETEER, U.FUSILIER]:
		for row: Array in [[1, ["A17"], true], [1, [], false], [2, ["A17"], false]]:
			var duel := _duel(unit, U.AXE_WARRIOR, row[0] as int, row[1] as Array)
			var b: Battle = duel[0]
			var a: Battle.Fighter = duel[1]
			var d: Battle.Fighter = duel[2]
			var base := UnitTypes.damage(unit, U.AXE_WARRIOR)
			var want: int = base * BattleConfig.BAYONET_PERCENT / 100 if row[2] else base
			assert_eq(b.unit_damage(a, d), want, "obrażenia %d kratek, badania %s" % [row[0], str(row[1])])
			a.cooldown = 0
			var hp := d.hp
			b._strike_unit(a, d)
			assert_true(d.hp < hp, "cios trafia")
			assert_eq(a.cooldown, BattleConfig.ATTACK_COOLDOWN_TICKS if row[2] else b.reload_of(a),
					"przeładowanie %d kratek, badania %s" % [row[0], str(row[1])])
	var slow := _duel(U.FUSILIER, U.AXE_WARRIOR, 2, ["A17"])
	assert_eq((slow[0] as Battle).reload_of(slow[1] as Battle.Fighter), 2 * BattleConfig.ATTACK_COOLDOWN_TICKS, "strzał przeładowuje wolno")
	return true


func test_bayonet_not_on_walls_nor_for_others() -> bool:
	var duel := _duel(U.FUSILIER, U.AXE_WARRIOR, 1, ["A17"])
	var b: Battle = duel[0]
	var a: Battle.Fighter = duel[1]
	var d: Battle.Fighter = duel[2]
	assert_true(b._with_bayonet(a, d), "z bliska bagnet")
	a.wall = 5
	assert_true(not b._with_bayonet(a, d), "nie ze stanowiska")
	a.wall = 0
	d.wall = 5
	assert_true(not b._with_bayonet(a, d), "nie w cel na stanowisku")
	for unit: int in [U.VOLTIGEUR, U.ARQUEBUSIER, U.SHARPSHOOTER]:
		var other := _duel(unit, U.AXE_WARRIOR, 1, ["A17"])
		assert_true(not (other[0] as Battle)._with_bayonet(other[1] as Battle.Fighter, other[2] as Battle.Fighter),
				"%s bez bagnetu" % UnitTypes.unit_name(unit))
	return true


## Gdy strzał przejmuje osłona stojąca o 1 kratkę, obrońca kłuje ją bagnetem: +20% i zwykłe przeładowanie.
func test_bayonet_on_covering_unit() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1], [U.SHIELDBEARER, 1]], [[U.FUSILIER, 1]])
	b.apply_research(SIDE.DEFENDER, _research(["A17"]))
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	plan.add(2, AttackPlan.Manoeuvre.COVER).escort = 1
	b.set_plan(plan)
	b.step()
	var foes := _all(b, SIDE.ATTACKER)
	var own := _all(b, SIDE.DEFENDER)[0]
	_put(own, Vector2i(32, 50))
	_put(foes[1], Vector2i(32, 51))
	_put(foes[0], Vector2i(32, 52))
	var hp := [foes[0].hp, foes[1].hp]
	own.cooldown = 0
	b._strike_unit(own, foes[0])
	assert_eq(foes[0].hp, hp[0], "osłaniany cały")
	assert_true(foes[1].hp < int(hp[1]), "cios bierze osłona")
	assert_eq(own.cooldown, BattleConfig.ATTACK_COOLDOWN_TICKS, "bagnet bez wolnego przeładowania")
	return true


# ---- Woltyżer ----

## Woltyżer dostaje 70% obrażeń od artylerii i dział w basztach; od innych jednostek tyle co każdy.
func test_voltigeur_takes_less_from_artillery() -> bool:
	for unit: int in BattleConfig.ARTILLERY:
		var duel := _duel(unit, U.VOLTIGEUR, 4, [])
		var base := UnitTypes.damage(unit, U.VOLTIGEUR)
		assert_eq((duel[0] as Battle).unit_damage(duel[1] as Battle.Fighter, duel[2] as Battle.Fighter), base * 70 / 100,
				"%s w Woltyżera" % UnitTypes.unit_name(unit))
		var plain := _duel(unit, U.HAJDUK, 4, [])
		assert_eq((plain[0] as Battle).unit_damage(plain[1] as Battle.Fighter, plain[2] as Battle.Fighter),
				UnitTypes.damage(unit, U.HAJDUK), "Hajduk bez osłony szyku")
	var archer := _duel(U.ARCHER, U.VOLTIGEUR, 4, [])
	assert_eq((archer[0] as Battle).unit_damage(archer[1] as Battle.Fighter, archer[2] as Battle.Fighter),
			UnitTypes.damage(U.ARCHER, U.VOLTIGEUR), "strzała bez zmian")
	var shot := _duel(U.AXE_WARRIOR, U.VOLTIGEUR, 4, [])
	assert_eq(Battle.artillery_damage(shot[2] as Battle.Fighter, 40), 28, "kula z baszty: 40 → 28")
	assert_eq(Battle.artillery_damage(shot[1] as Battle.Fighter, 40), 40, "inni całe 40")
	return true


# ---- granaty ----

## Cel granatu dostaje całe obrażenia, sąsiad na obszarze 3×3 połowę, dalszy i swój nic.
func test_grenade_area() -> bool:
	var b := _battle([[U.GRENADIER, 2]], [[U.AXE_WARRIOR, 3]])
	b.apply_research(SIDE.ATTACKER, _research([]))
	var foes := _all(b, SIDE.DEFENDER)
	var own := _all(b, SIDE.ATTACKER)
	for f in b.fighters:
		_put(f, Vector2i(1, 1))
		f.hp = 10_000
	_put(own[0], Vector2i(32, 50))
	_put(own[1], Vector2i(34, 50))
	_put(foes[0], Vector2i(34, 50))
	_put(foes[1], Vector2i(35, 51))
	_put(foes[2], Vector2i(36, 50))
	own[0].cooldown = 0
	b._strike_unit(own[0], foes[0])
	var full := UnitTypes.damage(U.GRENADIER, U.AXE_WARRIOR)
	var half := full * BattleConfig.AREA_UNIT_PERCENT / 100
	for row: Array in [[foes[0], full, "cel"], [foes[1], half, "sąsiad"]]:
		var lost := 10_000 - (row[0] as Battle.Fighter).hp
		var base: int = row[1]
		assert_true(lost >= base * BattleConfig.DAMAGE_MIN_PERCENT / 100 and lost <= base * BattleConfig.DAMAGE_MAX_PERCENT / 100,
				"%s: %d obrażeń z %d" % [row[2], lost, base])
	assert_eq(foes[2].hp, 10_000, "dwie kratki dalej nic")
	assert_eq(own[1].hp, 10_000, "swoi bez obrażeń")
	assert_eq(BattleEffects.missile_for(U.GRENADIER), BattleEffects.Missile.POT, "leci granat")
	return true


## Granat nie podpala drewna i nie bije go mocniej (to garnki Ogniomistrza).
func test_grenade_does_not_burn_wood() -> bool:
	assert_true(not BattleConfig.FIRE_POT_UNITS.has(U.GRENADIER), "bez garnka z ogniem")
	assert_eq(BattleConfig.GRENADE_UNITS, [U.GRENADIER] as Array[int], "granaty ma Grenadier")
	assert_true(BattleConfig.AREA_UNITS.has(U.GRENADIER) and not BattleConfig.ARTILLERY.has(U.GRENADIER), "obszar, ale nie artyleria")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var cell := _free_cell(grid, K.PALISADE)
	var id := grid.place_kind(cell, K.PALISADE, 1)
	var b := Battle.create_squads(grid, keep, [[U.GRENADIER, 1]], [], SPAWN, 1087)
	var s: Battle.Structure = b.structures[id]
	var hp := s.hp
	b._area_hit(_all(b, SIDE.ATTACKER)[0], cell)
	assert_true(s.hp < hp, "palisada obrywa")
	assert_eq(s.burning, 0, "palisada się nie pali")
	return true


## Grenadier w obronie bije wroga pod murem, ale nie własną palisadę.
func test_defender_grenade_spares_own_walls() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var cell := _free_cell(grid, K.PALISADE)
	var id := grid.place_kind(cell, K.PALISADE, 1)
	var b := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 1]], [[U.GRENADIER, 1]], SPAWN, 1087)
	var foe := _all(b, SIDE.ATTACKER)[0]
	var own := _all(b, SIDE.DEFENDER)[0]
	_put(foe, cell + Vector2i(0, 1))
	_put(own, cell + Vector2i(0, 3))
	own.cooldown = 0
	var s: Battle.Structure = b.structures[id]
	var before := [s.hp, foe.hp]
	b._strike_unit(own, foe)
	assert_eq(s.hp, before[0], "własna palisada cała")
	assert_true(foe.hp < int(before[1]), "wróg pod murem obrywa")
	return true


## Mur z O5 i O6 osłania przed granatem jak przed strzałem, także sąsiada celu.
func test_walls_cover_from_grenade() -> bool:
	var b := _battle([[U.GRENADIER, 1]], [[U.ARCHER, 2]])
	b.apply_research(SIDE.DEFENDER, _research(["O5", "O6"]))
	var a := _all(b, SIDE.ATTACKER)[0]
	var foes := _all(b, SIDE.DEFENDER)
	_put(a, Vector2i(32, 50))
	for i in 2:
		_put(foes[i], Vector2i(34 + i, 50))
		foes[i].wall = 5
		foes[i].hp = 10_000
	var covered := Battle.station_arrow_damage(UnitTypes.damage(U.GRENADIER, U.ARCHER), true, true)
	assert_eq(b.unit_damage(a, foes[0]), covered, "osłona muru przed granatem")
	a.cooldown = 0
	b._strike_unit(a, foes[0])
	for row: Array in [[foes[0], covered], [foes[1], covered * BattleConfig.AREA_UNIT_PERCENT / 100]]:
		var lost := 10_000 - (row[0] as Battle.Fighter).hp
		assert_true(lost > 0 and lost <= int(row[1]) * BattleConfig.DAMAGE_MAX_PERCENT / 100, "%d obrażeń z %d" % [lost, row[1]])
	return true


# ---- morale z A19 ----

## +15 morale tylko w ataku, tylko oddziały z samej lekkiej i ciężkiej piechoty i tylko raz.
func test_assault_column_morale() -> bool:
	var army := [[U.GRENADIER, 5], [U.VOLTIGEUR, 5], [U.FUSILIER, 5], [U.KNIGHT, 2]]
	var b := _battle(army, army)
	var r := _research(["A19"])
	var start := {}
	for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		for f in _all(b, side):
			start[[side, f.squad]] = b.squad_morale(side, f.squad)
	b.apply_research(SIDE.ATTACKER, r)
	b.apply_research(SIDE.ATTACKER, r)
	b.apply_research(SIDE.DEFENDER, r)
	for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		for f in _all(b, side):
			var bonus := BattleConfig.MORALE_A19_ASSAULT if side == SIDE.ATTACKER and f.unit in [U.GRENADIER, U.VOLTIGEUR] else 0
			assert_eq(b.squad_morale(side, f.squad), int(start[[side, f.squad]]) + bonus,
					"%s, strona %d" % [UnitTypes.unit_name(f.unit), side])
	return true


func test_mixed_squad_gets_no_column_morale() -> bool:
	var b := _battle([[U.GRENADIER, 2], [U.FUSILIER, 2]], [])
	var squad := _all(b, SIDE.ATTACKER)[0].squad
	for f in b.fighters:
		f.squad = squad
	var before := b.squad_morale(SIDE.ATTACKER, squad)
	b.apply_research(SIDE.ATTACKER, _research(["A19"]))
	assert_eq(b.squad_morale(SIDE.ATTACKER, squad), before, "oddział ze strzelcem bez premii")
	return true


## Ten sam seed, ta sama bitwa, z bagnetem, granatami i morale.
func test_battle_is_deterministic() -> bool:
	var runs: Array = []
	for attempt in 2:
		var b := _battle([[U.FUSILIER, 10], [U.VOLTIGEUR, 10], [U.GRENADIER, 10]], [[U.MUSKETEER, 10], [U.GUARDSMAN, 10], [U.CULVERIN, 1]])
		b.apply_research(SIDE.ATTACKER, _research(["A17", "A19", "A29"]))
		b.apply_research(SIDE.DEFENDER, _research(["A17"]))
		runs.append([b.run(), b.tick, b.checksum()])
	assert_eq(runs[0], runs[1], "ten sam seed, ten sam przebieg")
	return true


# ---- karabin i granat ----

func test_goods_and_recipes() -> bool:
	assert_eq([G.CARBINE, G.GRENADE, GoodsConfig.count()], [42, 43, 44], "nowe towary na końcu")
	assert_eq([GoodsConfig.NAMES[G.CARBINE], GoodsConfig.NAMES[G.GRENADE]], ["Karabin", "Granat"], "nazwy")
	assert_eq(GoodsConfig.RECIPES[41], ["gunsmith", 26, 1, {R.WOOD: 1}, {G.IRON: 4}, {G.CARBINE: 1}, {}], "karabin: 4 żelaza i drewno")
	assert_eq(GoodsConfig.RECIPES[42], ["powder_house", 26, 1, {}, {G.IRON: 1, G.POWDER: 1}, {G.GRENADE: 1}, {}], "granat: żelazo i proch")
	assert_eq(GoodsConfig.RECIPES.size(), 43, "przepisy na końcu (ułamki cykli w zapisie są indeksowane pozycją)")
	for good: int in [G.CARBINE, G.GRENADE]:
		var i := _recipe(good)
		assert_eq(GoodsConfig.cycles_per_hour(i, 25), 0, "V.5: jeszcze nie")
		var rates: Array[int] = []
		for level in range(26, 31):
			rates.append(GoodsConfig.cycles_per_hour(i, level))
		assert_eq(rates, [23, 24, 25, 26, 27] as Array[int], "23–27 na godzinę na VI.1–VI.5")
		assert_true(RecruitPanel.unit_goods().has(good) and RecruitPanel.stock_goods().has(good), "towar jednostki w zbrojowni")
	return true


## Prochownia VI.1 robi proch i granaty z jego części; bez żelaza tylko proch. Ten sam stan, ten sam wynik.
func test_powder_house_makes_grenades() -> bool:
	var runs: Array = []
	for attempt in 2:
		var e := Economy.new(T0)
		e.amounts[R.STONE] = 10000
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 100
		goods.amounts[G.CHARCOAL] = 1000
		goods.update(T0 + HOUR, {"powder_house": [26] as Array[int]}, e)
		var made := goods.amounts[G.GRENADE]
		assert_true(made >= 22 and made <= 23, "około 23 granatów w godzinę, a jest %d" % made)
		assert_eq(goods.amounts[G.IRON], 100 - made, "po żelazie na granat")
		assert_eq(goods.amounts[G.POWDER], 23 - made, "proch poszedł w granaty")
		runs.append(goods.amounts.duplicate())
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	var e2 := Economy.new(T0)
	e2.amounts[R.STONE] = 10000
	var empty := Goods.new(T0)
	empty.amounts[G.CHARCOAL] = 1000
	empty.update(T0 + HOUR, {"powder_house": [26] as Array[int]}, e2)
	assert_eq([empty.amounts[G.GRENADE], empty.amounts[G.POWDER]], [0, 23], "bez żelaza zostaje proch")
	return true


## Zapis sprzed #1087 (42 towary) wczytuje się bez karabinów i granatów.
func test_old_save_without_new_goods() -> bool:
	var old := Goods.new()
	var amounts: Array = []
	for i in 42:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq([old.amounts[G.RIFLE], old.amounts[G.CARBINE], old.amounts[G.GRENADE]], [5, 0, 0], "stare towary bez zmian, nowe 0")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	for unit in NEW_UNITS:
		assert_eq(PixelIcons.UNITS.count(PixelIcons.UNITS[unit]), 1, "%s: własna ikona" % UnitTypes.unit_name(unit))
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[unit]) <= 60, "krótka nazwa mieści się na kafelku")
		assert_true(UnitTypes.ROLES[unit].contains("Następca"), "opis mówi o ewolucji")
	for good: int in [G.CARBINE, G.GRENADE]:
		assert_eq(PixelIcons.GOODS.count(PixelIcons.GOODS[good]), 1, "%s: własna ikona" % GoodsConfig.NAMES[good])
	return true


## Serwer zna piechotę epoki VI. Same tabele porównują testy zgodności (sanity, economy_growth, goods_consumption,
## strength, scout_server); tu zostają reguły i brak uprawnień klienta.
func test_server_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("[5, \"A17\", %d], [5, \"A29\", %d], [5, \"A19\", %d]]" % [K.ARCHERY_RANGE, K.BARRACKS, K.WARBAND_HOUSE]),
			"reguły jednostek")
	assert_true(sql.contains("[%d, 26, 1, {\"%d\": 1}], [%d, 26, 1, {\"%d\": 1}]]" % [K.GUNSMITH, G.CARBINE, K.POWDER_HOUSE, G.GRENADE]),
			"przepisy na końcu")
	assert_true(sql.contains("{\"%d\": 4}, {\"%d\": 1, \"%d\": 1}]" % [G.IRON, G.IRON, G.POWDER]), "wejścia karabinu i granatu")
	assert_true(sql.contains("v_n constant integer := %d;" % GoodsConfig.count()), "bilans liczy wszystkie towary")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42"), "starsze klienty")
	assert_true(sql.contains("\"A17\": [4, [\"A15\"]], \"A19\": [5, [\"A17\"]], \"A29\": [5, [\"A17\"]]"), "technologie")
	assert_eq(sql.count("create or replace function"), sql.count("revoke all on function"), "każda funkcja bez dostępu klienta")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
