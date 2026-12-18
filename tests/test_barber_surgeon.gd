extends TestCase
## Cyrulik i Zielarnia epoki III (#470, ADR 0190). Zielarnia (U13, od poziomu 11) robi zioła z żywności i opatrunki z lnu,
## a Kaplica (poziom 6+) szkoli Cyrulika. W bitwie Cyrulik nie atakuje: idzie za swoimi i co sekundę leczy najciężej
## rannego w promieniu 2 kratek o 3 HP; jednego rannego leczy naraz jeden Cyrulik. Nie leczy Cyrulików, machin ani wozów,
## nie podnosi z martwych i sam nie przedłuża bitwy. Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const M := AttackPlan.Manoeuvre
const T0 := 1_000_000
const HOUR := 3_600_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270310100000_barber_surgeon.sql"
const PGTAP := "res://supabase/tests/database/barber_surgeon_test.sql"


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
func _battle(attackers: Array, defenders: Array, seed_value: int = 470) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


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


## Wszyscy w rogu mapy, poza promieniem leczenia.
func _park(b: Battle) -> void:
	for i in b.fighters.size():
		_put(b.fighters[i], Vector2i(1 + (i % 4) * 5, 1 + (i / 4) * 5))


func _recipe(good: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		if (GoodsConfig.RECIPES[i][5] as Dictionary).has(good):
			return i
	return -1


func test_unit_stats_and_costs() -> bool:
	var u := U.BARBER_SURGEON
	assert_eq(u, 43, "jednostka 43, jak na serwerze")
	assert_eq(UnitTypes.unit_name(u), "Cyrulik", "nazwa")
	assert_eq([UnitTypes.unit_class(u), UnitTypes.age(u)], [C.SPECIAL, 2], "specjalna epoki III")
	assert_eq([UnitTypes.building(u), UnitTypes.min_building_level(u)], [K.CHAPEL, 6], "Kaplica, nie Kapliczka")
	assert_eq(UnitTypes.min_building_level(U.SPEARMAN), 1, "inne jednostki od poziomu 1")
	assert_eq(UnitTypes.required_tech(u), "U13", "U13 Zielarnia")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [40, 0, 2, 3],
			"statystyki z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(u), {R.FOOD: 15}, "15 żywności")
	assert_eq(UnitTypes.goods_cost(u, 2), {G.HERBS: 2, G.DRESSING: 1}, "2 zioła i opatrunek")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [2, 5, 60],
			"utrzymanie, udźwig, szkolenie")
	assert_true(UnitTypes.in_attack(u) and UnitTypes.in_defense(u), "w ataku i w obronie")
	assert_eq(Strength.unit_power(u), 0, "bez ataku nie ma siły")
	assert_true(not Battle.is_combatant(u), "sam nie przedłuża bitwy")
	for m in M.size():
		assert_eq(AttackPlan.unit_can(m, u), m == M.FRONTAL, "tylko Szturm frontalny (manewr %d)" % m)
	return true


func test_building() -> bool:
	assert_eq(K.HERBALIST, 57, "rodzaj 57, jak na serwerze")
	assert_eq(BuildingTypes.NAMES[K.HERBALIST], "Zielarnia", "nazwa")
	assert_eq(BuildingTypes.size_of(K.HERBALIST), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.HERBALIST), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_true(BuildingTypes.BUILD_BAR.has(K.HERBALIST), "na pasku budowy")
	assert_eq(BuildConfig.start_level(K.HERBALIST), 11, "od poziomu 1 epoki III")
	assert_eq(BuildConfig.required_tech(K.HERBALIST), "U13", "po U13")
	assert_eq(BuildConfig.cost(K.HERBALIST, 11), [2560, 1280, 640, 0] as Array[int], "koszt III.1")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.HERBALIST]) <= 60, "napis mieści się na kafelku")
	return true


## Zioła z 2 żywności i opatrunek z 2 lnu, po 8 na godzinę na III.1; bez wejść Zielarnia stoi.
func test_production() -> bool:
	assert_eq([G.HERBS, G.DRESSING], [42, 43], "towary 42 i 43, jak na serwerze")
	var herbs: Array = GoodsConfig.RECIPES[_recipe(G.HERBS)]
	var dressing: Array = GoodsConfig.RECIPES[_recipe(G.DRESSING)]
	assert_eq([herbs[0], herbs[3], herbs[4]], ["herbalist", {R.FOOD: 2}, {}], "zioła z 2 żywności")
	assert_eq([dressing[0], dressing[3], dressing[4]], ["herbalist", {}, {G.FLAX: 2}], "opatrunek z 2 lnu")
	var results: Array = []
	for attempt in 2:
		var goods := Goods.new(T0)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		goods.amounts[G.FLAX] = 10
		goods.advance(HOUR, {"herbalist": [11] as Array[int]}, e)
		assert_eq(goods.amounts[G.HERBS], 8, "8 ziół na godzinę")
		assert_eq(goods.amounts[G.DRESSING], 5, "opatrunków tyle, na ile starcza lnu")
		assert_eq(goods.amounts[G.FLAX], 0, "len zużyty")
		assert_eq(e.amounts[R.FOOD], 984, "żywność na 8 ziół")
		results.append([goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(results[0], results[1], "ten sam stan, ten sam wynik")
	return true


## Szkoli Kaplica od poziomu 6, po U13, z ziołami i opatrunkiem; Kapliczka nie.
func test_recruit_in_chapel_with_goods() -> bool:
	for level: int in [5, 6]:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 11)
		var chapel := grid.place_kind(_free_cell(grid, K.CHAPEL), K.CHAPEL, level)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 100
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["U13"])
		if level == 5:
			goods.amounts[G.HERBS] = 2
			goods.amounts[G.DRESSING] = 1
			assert_eq(rec.start(U.BARBER_SURGEON, chapel, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
					Recruitment.Result.NO_BUILDING, "Kapliczka nie szkoli")
			continue
		assert_eq(rec.start(U.BARBER_SURGEON, chapel, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
				Recruitment.Result.NO_GOODS, "bez ziół i opatrunku nie")
		goods.amounts[G.HERBS] = 2
		goods.amounts[G.DRESSING] = 1
		assert_eq(rec.availability(U.BARBER_SURGEON, grid, _research([]), 2), Recruitment.Result.NEEDS_TECH, "bez U13 nie")
		assert_eq(rec.availability(U.BARBER_SURGEON, grid, research, 1), Recruitment.Result.WRONG_AGE, "w epoce II nie")
		assert_eq(rec.start(U.BARBER_SURGEON, chapel, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
				Recruitment.Result.OK, "Kaplica szkoli")
		assert_eq([goods.amounts[G.HERBS], goods.amounts[G.DRESSING], e.amounts[R.FOOD]], [0, 0, 85], "zeszły koszty")
	assert_true(RecruitPanel.units_for(K.CHAPEL).has(U.BARBER_SURGEON), "na liście Kaplicy")
	return true


## Jedno leczenie: najciężej ranny w promieniu, +3 HP, najwyżej do pełna; reszta bez zmian. W ataku i w obronie.
func test_heals_worst_wounded_in_radius() -> bool:
	for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		var mine: Array = [[U.BARBER_SURGEON, 1], [U.SPEARMAN, 3]]
		var b := _battle(mine, [[U.SPEARMAN, 1]]) if side == SIDE.ATTACKER else _battle([[U.SPEARMAN, 1]], mine)
		_park(b)
		var healer := _all(b, side, U.BARBER_SURGEON)[0]
		var men := _all(b, side, U.SPEARMAN)
		_put(healer, Vector2i(32, 50))
		_put(men[0], Vector2i(33, 50))
		_put(men[1], Vector2i(32, 52))
		_put(men[2], Vector2i(32, 54))
		var full := b.max_hp_of(men[0])
		men[0].hp = full - 5
		men[1].hp = full - 10
		men[2].hp = 1
		b._healers_act()
		assert_eq([men[0].hp, men[1].hp, men[2].hp], [full - 5, full - 7, 1], "leczy najciężej rannego w promieniu 2")
		men[1].hp = full
		b._healers_act()
		b._healers_act()
		b._healers_act()
		assert_eq(men[0].hp, full, "leczy do pełna, nie ponad")
	return true


## Dwóch Cyrulików: jednego rannego leczy jeden na sekundę, drugi bierze następnego.
func test_one_healer_per_patient() -> bool:
	var b := _battle([[U.BARBER_SURGEON, 2], [U.SPEARMAN, 2]], [[U.SPEARMAN, 1]])
	_park(b)
	var healers := _all(b, SIDE.ATTACKER, U.BARBER_SURGEON)
	var men := _all(b, SIDE.ATTACKER, U.SPEARMAN)
	_put(healers[0], Vector2i(32, 50))
	_put(healers[1], Vector2i(32, 51))
	_put(men[0], Vector2i(33, 50))
	men[0].hp = 10
	b._healers_act()
	assert_eq(men[0].hp, 13, "najwyżej 3 HP na sekundę")
	_put(men[1], Vector2i(33, 51))
	men[1].hp = 20
	b._healers_act()
	assert_eq([men[0].hp, men[1].hp], [16, 23], "drugi Cyrulik leczy drugiego rannego")
	return true


## Cyrulików, machin, wozów, wrogów i poległych nie leczy; w odwrocie nie leczy nikogo.
func test_whom_it_does_not_heal() -> bool:
	var b := _battle([[U.BARBER_SURGEON, 2], [U.RAM, 1], [U.WAGON, 1], [U.SPEARMAN, 1]], [[U.SPEARMAN, 1]])
	_park(b)
	var cells: Array[Vector2i] = [Vector2i(32, 50), Vector2i(32, 51), Vector2i(33, 50), Vector2i(31, 50),
			Vector2i(32, 49), Vector2i(33, 51)]
	for i in b.fighters.size():
		_put(b.fighters[i], cells[i])
		b.fighters[i].hp = 5
	var mate := _all(b, SIDE.ATTACKER, U.SPEARMAN)[0]
	mate.hp = 0
	b._healers_act()
	for f in b.fighters:
		assert_eq(f.hp, 0 if f == mate else 5, "bez leczenia: %s" % UnitTypes.unit_name(f.unit))
	return true


## W pełnej bitwie leczy co sekundę, a nie co tick, i idzie za oddziałem, który naciera.
func test_heals_every_second_and_follows() -> bool:
	var b := _battle([[U.SPEARMAN, 4], [U.BARBER_SURGEON, 2]], [[U.SPEARMAN, 1]])
	var man := _all(b, SIDE.ATTACKER, U.SPEARMAN)[0]
	man.hp = 10
	var gains := 0
	for i in 5 * BattleConfig.TICK_HZ:
		var before := man.hp
		b.step()
		if man.hp > before:
			gains += 1
			assert_eq(man.hp - before, BattleConfig.HEAL_HP, "jedno leczenie to 3 HP")
			assert_eq(b.tick % BattleConfig.TICK_HZ, 0, "w pełnej sekundzie")
	assert_true(gains >= 3, "leczy w marszu (%d razy)" % gains)
	for h in _all(b, SIDE.ATTACKER, U.BARBER_SURGEON):
		var near := false
		for s in _all(b, SIDE.ATTACKER, U.SPEARMAN):
			near = near or Battle._dist2(h.x, h.y, s.x, s.y) <= 9 * BattleConfig.SUB * BattleConfig.SUB
		assert_true(near, "Cyrulik trzyma się oddziału")
	return true


## Sami Cyrulicy nie toczą bitwy: atak bez walczących przegrywa, a obrona bez nich nie przedłuża starcia.
func test_healers_alone_do_not_fight() -> bool:
	var b := _battle([[U.SPEARMAN, 1], [U.BARBER_SURGEON, 2]], [[U.SPEARMAN, 4]])
	_all(b, SIDE.ATTACKER, U.SPEARMAN)[0].hp = 0
	b.step()
	assert_true(b.end_reason != Battle.EndReason.NONE, "bitwa się kończy")
	assert_eq(b.end_reason, Battle.EndReason.ATTACKERS_ROUTED, "atakujący nie mają kim walczyć")
	return true


## Ten sam seed daje tę samą bitwę z Cyrulikami po obu stronach.
func test_determinism() -> bool:
	var sums: Array = []
	for attempt in 2:
		var b := _battle([[U.SPEARMAN, 8], [U.ARCHER, 5], [U.BARBER_SURGEON, 3]],
				[[U.SPEARMAN, 6], [U.BARBER_SURGEON, 2]], 4701)
		while b.end_reason == Battle.EndReason.NONE and b.tick < 120 * BattleConfig.TICK_HZ:
			b.step()
		var state: Array = [b.tick, b.end_reason]
		for f in b.fighters:
			state.append([f.x, f.y, f.hp])
		sums.append(state)
	assert_eq(sums[0], sums[1], "ten sam przebieg")
	return true


## Starszy zapis z 42 towarami wczytuje się: nowe towary mają 0.
func test_old_save_loads() -> bool:
	var goods := Goods.new(T0)
	var saved := goods.save_data()
	var amounts: Array = (saved["amounts"] as Array).slice(0, 42)
	amounts[G.FLAX] = 7
	saved["amounts"] = amounts
	goods.load_data(saved)
	assert_eq([goods.amounts.size(), goods.amounts[G.FLAX], goods.amounts[G.HERBS], goods.amounts[G.DRESSING]], [GoodsConfig.count(), 7, 0, 0],
			"nowe towary od zera")
	return true


## Kapliczka nie ma na karcie Szkol, a podpowiedź mówi o Kaplicy.
func test_chapel_card() -> bool:
	for level: int in [5, 6]:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 11)
		grid.place_kind(_free_cell(grid, K.CHAPEL), K.CHAPEL, level)
		var rec := Recruitment.new()
		assert_eq(RecruitPanel.recruits_now(K.CHAPEL, rec, grid, _research(["U13"]), 2), level == 6, "Szkol przy poziomie %d" % level)
		if level == 5:
			assert_eq(RecruitPanel.state_text(rec, U.BARBER_SURGEON, grid, _research(["U13"]), 2), "brak: Kaplica", "czego brakuje")
	return true


## Obrona: Cyrulik bez zadania trzyma się załogi i leczy ją.
func test_defender_heals_crew() -> bool:
	var b := _battle([[U.SPEARMAN, 1]], [[U.SPEARMAN, 3], [U.BARBER_SURGEON, 1]])
	var man := _all(b, SIDE.DEFENDER, U.SPEARMAN)[0]
	man.hp = 10
	for i in 4 * BattleConfig.TICK_HZ:
		b.step()
	assert_true(man.hp > 10, "ranny obrońca odzyskuje wytrzymałość")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona każdej jednostki")
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona każdego towaru")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.BARBER_SURGEON]) <= 60, "krótka nazwa mieści się na kafelku")
	var drawn: Dictionary[PackedByteArray, bool] = {}
	for level in range(1, 6):
		var img := BuildingArt.make_image(K.HERBALIST, BuildConfig.start_level(K.HERBALIST) + level - 1, BuildingTypes.State.INTACT)
		drawn[img.get_data()] = true
	assert_eq(drawn.size(), 5, "każdy poziom Zielarni inny")
	return true


## Serwer zna te same liczby (migracja *_barber_surgeon.sql), bez uprawnień klienta. Tabele jednostek, towarów i budynków
## porównują testy zgodności (test_army_research_goods_sanity, test_economy_growth, test_goods_consumption i inne).
func test_server_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("as $$ select %d $$" % (U.BARBER_SURGEON + 1)), "liczba jednostek w tej migracji")
	assert_true(sql.contains("[2, \"U13\", %d]]" % K.CHAPEL), "reguła Cyrulika")
	assert_true(sql.contains("case when k = %d then %d else 1 end" % [K.CHAPEL, UnitTypes.min_building_level(U.BARBER_SURGEON)]),
			"Kaplica od poziomu z gry")
	assert_eq(UnitTypes.MIN_BUILDING_LEVEL.size(), 1, "nowy najniższy poziom budynku dopisz też w private.train_plan")
	assert_true(sql.contains("[%d, 1, 1, {\"%d\": 1}], [%d, 1, 1, {\"%d\": 1}]]" % [K.HERBALIST, G.HERBS, K.HERBALIST, G.DRESSING]),
			"przepisy na końcu")
	assert_true(sql.contains("GOODS_COUNT = %d" % (G.DRESSING + 1)), "liczba towarów w tej migracji")
	assert_eq(sql.count("generate_series(0, %d)" % G.DRESSING), 2, "zapas i plan wszystkich towarów")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
