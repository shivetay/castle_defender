extends TestCase
## Wóz bojowy (#627, ADR 0080): inżynieria epoki IV z Kuźni po A25 Tabor wozowy (wymaga A12). Ruchoma osłona: każdy
## żywy Wóz bojowy atakującego osłania najwyżej 4 najbliższych strzelców swojej strony najdalej 1 kratkę od siebie
## (przy remisie niższe id), a osłonięty dostaje 50% obrażeń od strzał, kul i smoły, nie od walki wręcz. Osłony się
## nie sumują. Wóz sam strzela jak strzelec, w obronie nie walczy, a w manewrze Osłona (po A25) idzie przy oddziale,
## ale strzałów nie przejmuje. Serwer zna wóz, A25 i regułę Osłony (migracja `*_war_wagon.sql`).

## Utrzymanie sprzed skali armii (#862): ta migracja ma jeszcze starą tabelę.
const ArmyScale := preload("res://tests/test_army_scale.gd")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261205100000_war_wagon.sql"
const PGTAP := "res://supabase/tests/database/war_wagon_test.sql"
## Kratka, na której testy stawiają wóz (z dala od zamku).
const AT := Vector2i(20, 52)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _battle(attackers: Array, defenders: Array = [[U.ARCHER, 3]], seed_value: int = 627) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


func _squad(b: Battle, side: int, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


# --- Dane -----------------------------------------------------------------------------------------------

func test_stats_costs_and_tech() -> bool:
	assert_eq(U.WAR_WAGON, 36, "rodzaj 36, jak na serwerze")
	var u := U.WAR_WAGON
	assert_eq(UnitTypes.unit_name(u), "Wóz wojenny", "nazwa z notatki")
	assert_eq(UnitTypes.unit_class(u), UnitTypes.ENGINEERING, "inżynieria")
	assert_eq(UnitTypes.age(u), 3, "epoka IV")
	assert_eq(UnitTypes.building(u), K.SIEGE_WORKSHOP, "z Warsztatu machin (#662, ADR 0089)")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [350, 6, 4, 1],
			"statystyki z notatki")
	assert_eq(UnitTypes.required_tech(u), "A25", "po A25")
	assert_eq(UnitTypes.resource_cost(u), {R.WOOD: 120}, "120 drewna")
	assert_eq(UnitTypes.goods_cost(u), {G.IRON: 20, G.HORSE: 1, G.HARNESS: 1}, "żelazo, koń i uprząż")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [8, 0, 90],
			"utrzymanie 8 (ADR 0145), udźwig 0, szkolenie 90 s")
	assert_true(not UnitTypes.in_defense(u) and UnitTypes.in_attack(u), "tylko do ataku")
	assert_eq(Strength.defense_power(u), 0, "siła obrony 0")
	assert_eq(Strength.defense_power(u, BattleConfig.GARRISON_HP_PERCENT), 0, "w garnizonie też 0")
	assert_true(not BattleConfig.ARTILLERY.has(u), "to nie artyleria: strzela co sekundę")
	assert_true(UnitTypes.attack_range(u) >= BattleConfig.RANGED_MIN_RANGE, "strzela jak strzelec")
	assert_eq(BattleEffects.missile_for(u), BattleEffects.Missile.BOLT, "pocisk z hakownicy")
	return true


func test_tech_a25() -> bool:
	assert_eq(TechTree.age("A25"), 3, "A25 w epoce IV")
	assert_eq(TechTree.requires("A25"), ["A12"] as Array[String], "A25 po A12")
	assert_eq(TechTree.branch("A25"), TechTree.Branch.ATTACK, "gałąź ataku")
	assert_true(not TechTree.is_key("A25") and not TechTree.COST_FACTOR.has("A25"), "zwykła technologia epoki IV")
	assert_true(TechTree.effect("A25").contains("Wóz wojenny"), "opis A25")
	var codes := TechTree.codes()
	assert_eq(codes.find("A25"), codes.find("A14") + 1, "A25 za A14")
	return true


func test_recruit_needs_tech_workshop_and_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 16)
		var rec := Recruitment.new()
		var a25 := _research(["A25"])
		var forge := grid.place_kind(_free_cell(grid, K.FORGE), K.FORGE, 16)
		assert_eq(rec.availability(U.WAR_WAGON, grid, a25, 3), Recruitment.Result.NO_BUILDING, "Kuźnia już nie szkoli")
		var workshop := grid.place_kind(_free_cell(grid, K.SIEGE_WORKSHOP), K.SIEGE_WORKSHOP, 16)
		assert_true(forge != 0 and workshop != 0, "Kuźnia i Warsztat stoją")
		assert_eq(rec.availability(U.WAR_WAGON, grid, a25, 2), Recruitment.Result.WRONG_AGE, "w epoce III nie")
		assert_eq(rec.availability(U.WAR_WAGON, grid, _research(["A12"]), 3), Recruitment.Result.NEEDS_TECH, "bez A25 nie")
		assert_eq(rec.availability(U.WAR_WAGON, grid, a25, 3), Recruitment.Result.OK, "po A25 w epoce IV")
		var e := Economy.new(T0)
		e.amounts[R.WOOD] = 1000
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 20
		goods.amounts[G.HORSE] = 1
		assert_eq(rec.start(U.WAR_WAGON, workshop, Recruitment.NEW_SQUAD, grid, e, goods, a25, 3, T0),
				Recruitment.Result.NO_GOODS, "bez uprzęży")
		goods.amounts[G.HARNESS] = 1
		assert_eq(rec.start(U.WAR_WAGON, workshop, Recruitment.NEW_SQUAD, grid, e, goods, a25, 3, T0),
				Recruitment.Result.OK, "z żelazem, koniem i uprzężą")
		assert_eq([goods.amounts[G.IRON], goods.amounts[G.HORSE], goods.amounts[G.HARNESS], e.amounts[R.WOOD]],
				[0, 0, 0, 880], "zeszło 20 żelaza, koń, uprząż i 120 drewna")
		assert_true(RecruitPanel.units_for(K.SIEGE_WORKSHOP).has(U.WAR_WAGON), "Warsztat szkoli Wóz wojenny")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


# --- Osłona strzelców -----------------------------------------------------------------------------------

## Pięciu strzelców o kratkę od wozu: osłonę dostają 4 najbliżsi (przy remisie niższe id), piąty nie, a strzelec
## dalej niż kratka i piechota obok wozu też nie.
func test_covers_four_nearest_shooters() -> bool:
	var b := _battle([[U.WAR_WAGON, 1], [U.ARCHER, 6], [U.AXE_WARRIOR, 1]])
	var wagon := _squad(b, SIDE.ATTACKER, 1)[0]
	var archers := _squad(b, SIDE.ATTACKER, 2)
	var axe := _squad(b, SIDE.ATTACKER, 3)[0]
	_put(wagon, AT)
	var cells: Array[Vector2i] = [AT + Vector2i(1, 0), AT + Vector2i(-1, 0), AT + Vector2i(0, 1), AT + Vector2i(0, -1),
			AT + Vector2i(1, 0), AT + Vector2i(3, 0)]
	for i in archers.size():
		_put(archers[i], cells[i])
	_put(axe, AT + Vector2i(1, 1))
	var covered: Array[bool] = []
	for a in archers:
		covered.append(b.war_wagon_covers(a))
	# archers[4] stoi na tej samej kratce co archers[0], ale ma wyższe id: piąte miejsce
	assert_true(archers[0].id < archers[4].id, "kolejność id jak w oddziale")
	assert_eq(covered, [true, true, true, true, false, false], "4 najbliżsi, piąty i daleki bez osłony")
	assert_true(not b.war_wagon_covers(axe), "piechota obok wozu bez osłony")
	assert_true(not b.war_wagon_covers(wagon), "wóz sam siebie nie osłania")
	# piąty wchodzi na miejsce poległego
	archers[1].hp = 0
	assert_true(b.war_wagon_covers(archers[4]), "po śmierci jednego z czterech osłonę dostaje piąty")
	# bez wozu nikt
	wagon.hp = 0
	for a in archers:
		assert_true(not b.war_wagon_covers(a), "martwy wóz nie osłania")
	return true


## Osłonięty strzelec dostaje 50% od strzał (strzelec obrońcy), wież i smoły; wręcz pełne obrażenia. Dwa wozy się
## nie sumują.
func test_halves_ranged_damage_only() -> bool:
	var b := _battle([[U.WAR_WAGON, 2], [U.ARCHER, 1]], [[U.ARCHER, 1], [U.AXE_WARRIOR, 1]])
	var wagons := _squad(b, SIDE.ATTACKER, 1)
	var archer := _squad(b, SIDE.ATTACKER, 2)[0]
	var shooter := _squad(b, SIDE.DEFENDER, 1)[0]
	var axe := _squad(b, SIDE.DEFENDER, 2)[0]
	_put(archer, AT)
	_put(wagons[0], AT + Vector2i(10, 10))
	_put(wagons[1], AT + Vector2i(12, 10))
	var bare_arrow := b.unit_damage(shooter, archer)
	var bare_melee := b.unit_damage(axe, archer)
	assert_eq(b.mantlet_damage(archer, 100), 100, "bez wozu pełne")
	_put(wagons[0], AT + Vector2i(1, 0))
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(shooter, archer), bare_arrow * BattleConfig.WAR_WAGON_PERCENT / 100, "strzała: −50%")
	assert_eq(b.mantlet_damage(archer, 100), BattleConfig.WAR_WAGON_PERCENT, "wieża i smoła: −50%")
	assert_eq(b.unit_damage(axe, archer), bare_melee, "wręcz bez zmian")
	_put(wagons[1], AT + Vector2i(-1, 0))
	assert_eq(b.mantlet_damage(archer, 100), BattleConfig.WAR_WAGON_PERCENT, "dwa wozy się nie sumują")
	assert_eq([BattleConfig.WAR_WAGON_RADIUS, BattleConfig.WAR_WAGON_SEATS, BattleConfig.WAR_WAGON_PERCENT], [1, 4, 50],
			"liczby z ustaleń (TYMCZASOWE)")
	return true


## Wóz obrońcy (gdyby trafił na pole) nikogo nie osłania: osłona jest tylko w ataku.
func test_no_cover_for_defender() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1]], [[U.WAR_WAGON, 1], [U.ARCHER, 1]])
	var wagon := _squad(b, SIDE.DEFENDER, 1)
	var archer := _squad(b, SIDE.DEFENDER, 2)[0]
	_put(archer, AT)
	if not wagon.is_empty():
		_put(wagon[0], AT + Vector2i(1, 0))
	assert_true(not b.war_wagon_covers(archer), "strzelec obrońcy bez osłony")
	return true


# --- Plan ataku -----------------------------------------------------------------------------------------

func test_cover_manoeuvre_after_a25() -> bool:
	assert_true(AttackPlan.unit_can(M.COVER, U.WAR_WAGON), "wóz umie Osłonę")
	assert_true(AttackPlan.unit_can(M.RANGED, U.WAR_WAGON), "i Ostrzał z dystansu")
	assert_true(not AttackPlan.unit_can(M.BREACH, U.WAR_WAGON), "Wybicia wyłomu nie")
	assert_eq(AttackPlan.manoeuvre_tech(M.COVER, U.WAR_WAGON), "A25", "Osłona wozem po A25")
	assert_eq(AttackPlan.manoeuvre_tech(M.COVER, U.ARCHER), "A21", "reszta dalej po A21")
	assert_true(AttackPanel.pick_list(U.WAR_WAGON).has(M.COVER), "Osłona na liście manewrów wozu")
	var p := AttackPlan.new()
	p.add(2, M.COVER).escort = 1
	var units: Array[int] = [U.ARCHER, U.WAR_WAGON]
	assert_eq(p.problem(2, 3, _research(["A25"]), units), "", "z A25 bez A21 plan przechodzi")
	assert_eq(p.problem(2, 3, _research(["A21"]), units), AttackPlan.tech_hint(M.COVER, U.WAR_WAGON), "bez A25 nie")
	assert_true(AttackPlan.tech_hint(M.COVER, U.WAR_WAGON).contains("A25"), "podpowiedź: zbadaj A25")
	return true


## Wóz w Osłonie idzie przy strzelcach, ale strzały obrońcy dalej lecą w strzelców (Kot by je przejął), a osłonięty
## strzelec dostaje −50%.
func test_wagon_in_cover_does_not_take_shots() -> bool:
	var takers: Array[int] = []
	for unit: int in [U.WAR_WAGON, U.MANTLET]:
		var b := _battle([[U.ARCHER, 2], [unit, 1]])
		var plan := AttackPlan.new()
		plan.add(2, M.COVER).escort = 1
		b.set_plan(plan)
		b.step()
		var archer := _squad(b, SIDE.ATTACKER, 1)[0]
		var guard := _squad(b, SIDE.ATTACKER, 2)[0]
		_put(archer, AT)
		_put(guard, AT + Vector2i(1, 0))
		assert_true(b._covering(2), "%s osłania" % UnitTypes.unit_name(unit))
		takers.append(b._shield_for(archer).unit)
	assert_eq(takers, [U.ARCHER, U.MANTLET] as Array[int], "wóz nie przejmuje strzałów, Kot tak")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

## Ta sama bitwa z wozem w Osłonie strzelców: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle([[U.ARQUEBUSIER, 4], [U.WAR_WAGON, 1], [U.ARCHER, 6]], [[U.ARCHER, 6], [U.CROSSBOWMAN, 4]])
		var plan := AttackPlan.new()
		plan.add(2, M.COVER).escort = 1
		b.set_plan(plan)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


# --- Widok ----------------------------------------------------------------------------------------------

func test_icon_and_texts() -> bool:
	var u := U.WAR_WAGON
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	for other in UnitTypes.count():
		if other != u:
			assert_true(PixelIcons.UNITS[u] != PixelIcons.UNITS[other], "własna ikona")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[u]) <= 60, "krótka nazwa mieści się na kafelku")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

## Serwer zna wóz (migracja *_war_wagon.sql): liczba, reguły, koszty, drzewko, Osłona po A25, bez uprawnień dla klienta.
func test_server_migration_knows_war_wagon() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 37 rodzajów w tej migracji; od #469 (Rycerz konny) najnowsze tabele są w *_knight.sql
	assert_true(sql.contains("UNIT_COUNT = 37"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 37 $$"), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_862],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S]]:
		var first: Array = (pair[1] as Array).slice(0, 37)
		assert_true(sql.contains("%s = %s" % [pair[0], str(first)]) and sql.contains("array%s" % str(first)),
				pair[0] as String)
	assert_true(sql.contains("[3, \"A25\", %d]]" % K.FORGE), "reguła wozu")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 1, \"%d\": 20}]" % [G.HARNESS, G.HORSE, G.IRON]),
			"uprząż, koń i żelazo wozu")
	assert_true(sql.contains("[120, 0, 0, 0]]"), "120 drewna wozu")
	assert_true(sql.contains("between 0 and 36"), "siła obrony zna wóz")
	assert_true(sql.contains("\"A14\": [3, [\"A13\"]], \"A25\": [3, [\"A12\"]]"), "A25 w drzewku za A14")
	assert_true(sql.contains("COVER_WAGON = %d" % AttackPlan.COVER_WAGON)
			and sql.contains("elsif v_unit = %d then" % AttackPlan.COVER_WAGON), "Osłona wozem w plan_techs_problem")
	assert_true(sql.contains("COVER_WAGON_TECH = \"%s\"" % AttackPlan.COVER_WAGON_TECH)
			and sql.contains("v_tech := '%s'" % AttackPlan.COVER_WAGON_TECH), "Osłona wozem po A25")
	assert_true(sql.contains("COVER_ENGINES = %s" % str(AttackPlan.COVER_ENGINES))
			and sql.contains("v_unit in (%d, %d)" % [AttackPlan.COVER_ENGINES[0], AttackPlan.COVER_ENGINES[1]]),
			"Osłona Kota i Tarana zostaje")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
