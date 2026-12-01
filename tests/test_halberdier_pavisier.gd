extends TestCase
## Ciężkie jednostki epoki III na żelazie (#466, ADR 0038): Pawężnik (tarcza i kolczuga, A8) i Halabardnik
## (halabarda i kolczuga, A23) szkolą się w Domu drużyny tylko z towarami. Jako ewolucje zastępują
## w rekrutacji Tarczownika i Drużynnika, gdy da się je szkolić. Pawężnik ma ścianę tarcz Tarczownika,
## Halabardnik drzewce Włócznika. Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261201140000_halberdier_pavisier.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek z Dworem i Domem drużyny; zwraca [siatka, id Domu drużyny].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var house := grid.place_kind(_free_cell(grid, K.WARBAND_HOUSE), K.WARBAND_HOUSE, 1)
	return [grid, house]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _fighter(unit: int, side: int, cx: int, cy: int) -> Battle.Fighter:
	var f := Battle.Fighter.new()
	f.unit = unit
	f.side = side
	f.hp = UnitTypes.hp(unit)
	f.x = cx * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = cy * BattleConfig.SUB + BattleConfig.SUB / 2
	return f


func test_stats_costs_and_techs_from_note() -> bool:
	assert_eq(UnitTypes.unit_name(U.PAVISIER), "Pawężnik", "nazwa")
	assert_eq(UnitTypes.unit_name(U.HALBERDIER), "Halabardnik", "nazwa")
	for unit: int in [U.PAVISIER, U.HALBERDIER]:
		assert_eq(UnitTypes.unit_class(unit), C.HEAVY, "%s: ciężka" % UnitTypes.unit_name(unit))
		assert_eq(UnitTypes.age(unit), 2, "%s: epoka III" % UnitTypes.unit_name(unit))
		assert_eq(UnitTypes.building(unit), K.WARBAND_HOUSE, "%s: Dom drużyny" % UnitTypes.unit_name(unit))
		assert_eq(UnitTypes.resource_cost(unit), {R.FOOD: 20}, "%s: 20 żywności" % UnitTypes.unit_name(unit))
		assert_eq(UnitTypes.upkeep(unit), 1, "utrzymanie jak piechota")
		assert_eq(UnitTypes.carry(unit), 5, "udźwig jak piechota")
		assert_true(TechTree.has(UnitTypes.required_tech(unit)), "technologia jest w drzewku")
	assert_eq([UnitTypes.hp(U.PAVISIER), UnitTypes.attack(U.PAVISIER), UnitTypes.attack_range(U.PAVISIER),
			UnitTypes.speed(U.PAVISIER)], [110, 4, 1, 2], "Pawężnik z notatki Jednostki")
	assert_eq([UnitTypes.hp(U.HALBERDIER), UnitTypes.attack(U.HALBERDIER), UnitTypes.attack_range(U.HALBERDIER),
			UnitTypes.speed(U.HALBERDIER)], [85, 15, 2, 3], "Halabardnik z notatki Jednostki")
	assert_eq(UnitTypes.goods_cost(U.PAVISIER), {G.SHIELD: 1, G.CHAIN_MAIL: 1}, "pawęż i kolczuga (ADR 0033)")
	assert_eq(UnitTypes.goods_cost(U.HALBERDIER), {G.HALBERD: 1, G.CHAIN_MAIL: 1}, "halabarda i kolczuga")
	assert_eq(UnitTypes.required_tech(U.PAVISIER), "A8", "Pawężnik wymaga A8")
	assert_eq(UnitTypes.required_tech(U.HALBERDIER), "A23", "Halabardnik wymaga A23")
	assert_eq(TechTree.age("A23"), 2, "A23 w epoce III")
	assert_eq(TechTree.requires("A23"), ["A8"] as Array[String], "A23 wymaga A8")
	assert_eq(TechTree.branch("A23"), TechTree.Branch.ATTACK, "A23 w gałęzi Atak")
	return true


## Żelazo: kolczuga to 2 żelaza, halabarda 1 (przepisy Płatnerza i Kuźni), więc ciężkie III zużywają żelazo.
func test_heavy_units_use_iron() -> bool:
	var iron := {}
	for row: Array in GoodsConfig.RECIPES:
		var outs := row[5] as Dictionary
		var ins := row[4] as Dictionary
		for good: int in outs:
			iron[good] = int(ins.get(G.IRON, 0))
	assert_eq(int(iron[G.CHAIN_MAIL]), 2, "kolczuga z 2 żelaza")
	assert_eq(int(iron[G.HALBERD]), 1, "halabarda z 1 żelaza")
	for unit: int in [U.PAVISIER, U.HALBERDIER]:
		var total := 0
		var cost := UnitTypes.goods_cost(unit)
		for good: int in cost:
			total += int(iron.get(good, 0)) * int(cost[good])
		assert_true(total >= 2 and total <= 3, "%s: 2–3 żelaza (notatka Klasy)" % UnitTypes.unit_name(unit))
	return true


## Bez towaru nie ma rekrutacji; z towarami koszt schodzi od razu. Ten sam stan daje ten sam wynik.
func test_recruit_only_with_goods() -> bool:
	for unit: int in [U.PAVISIER, U.HALBERDIER]:
		var runs: Array = []
		for attempt in 2:
			var c := _castle()
			var grid: BuildGrid = c[0]
			var house: int = c[1]
			var research := _research(["A8", "A23"])
			var e := Economy.new(T0)
			e.amounts[R.FOOD] = 1000
			var goods := Goods.new(T0)
			var rec := Recruitment.new()
			var cost := UnitTypes.goods_cost(unit)
			# każdy towar osobno: brak jednego blokuje szkolenie
			for missing: int in cost:
				for good: int in cost:
					goods.amounts[good] = 0 if good == missing else int(cost[good])
				assert_eq(rec.start(unit, house, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
						Recruitment.Result.NO_GOODS, "%s bez %s" % [UnitTypes.unit_name(unit), GoodsConfig.NAMES[missing]])
			assert_eq(rec.orders.size(), 0, "nic nie weszło do kolejki")
			for good: int in cost:
				goods.amounts[good] = int(cost[good]) + 1
			assert_eq(rec.availability(unit, grid, research, 1), Recruitment.Result.WRONG_AGE, "w epoce II jeszcze nie")
			assert_eq(rec.availability(unit, grid, _research([]), 2), Recruitment.Result.NEEDS_TECH, "bez technologii nie")
			assert_eq(rec.start(unit, house, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
					Recruitment.Result.OK, "%s z towarami" % UnitTypes.unit_name(unit))
			for good: int in cost:
				assert_eq(goods.amounts[good], 1, "%s: zeszło" % GoodsConfig.NAMES[good])
			assert_eq(e.amounts[R.FOOD], 980, "zeszło 20 żywności")
			runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
		assert_eq(runs[0], runs[1], "%s: ten sam stan, ten sam wynik" % UnitTypes.unit_name(unit))
	return true


## Ewolucja (ADR 0038): następca zastępuje starą jednostkę dopiero, gdy sam da się szkolić.
func test_evolution_replaces_old_unit_in_recruitment() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var rec := Recruitment.new()
	var base: Array[String] = ["A21", "A46"]
	assert_eq(UnitTypes.successor(U.SHIELDBEARER), U.PAVISIER, "Tarczownik → Pawężnik")
	assert_eq(UnitTypes.successor(U.GAMBESON_WARRIOR), U.HALBERDIER, "Drużynnik → Halabardnik")
	assert_eq(UnitTypes.predecessor(U.HALBERDIER), U.GAMBESON_WARRIOR, "poprzednik Halabardnika")
	assert_eq(UnitTypes.successor(U.PAVISIER), -1, "Pawężnik bez następcy")
	# epoka III bez A8 i A23: dalej stare jednostki
	var r := _research(base)
	assert_eq(rec.availability(U.SHIELDBEARER, grid, r, 2), Recruitment.Result.OK, "bez A8 dalej Tarczownik")
	assert_eq(rec.availability(U.GAMBESON_WARRIOR, grid, r, 2), Recruitment.Result.OK, "bez A23 dalej Drużynnik")
	# A8 w epoce II nie zastępuje (Pawężnik jest z epoki III)
	r = _research(["A21", "A46", "A8"])
	assert_eq(rec.availability(U.SHIELDBEARER, grid, r, 1), Recruitment.Result.OK, "epoka II: Tarczownik")
	# epoka III z A8: Pawężnik zamiast Tarczownika, Drużynnik do A23
	assert_eq(rec.availability(U.SHIELDBEARER, grid, r, 2), Recruitment.Result.EVOLVED, "A8: Tarczownik zastąpiony")
	assert_eq(rec.availability(U.PAVISIER, grid, r, 2), Recruitment.Result.OK, "A8: Pawężnik")
	assert_eq(rec.availability(U.GAMBESON_WARRIOR, grid, r, 2), Recruitment.Result.OK, "bez A23 dalej Drużynnik")
	assert_eq(RecruitPanel.trainable_units(K.WARBAND_HOUSE, rec, grid, r, 2), [U.PAVISIER, U.GAMBESON_WARRIOR] as Array[int],
			"dwa kafelki szkolenia: Pawężnik na miejscu Tarczownika")
	# #503: Halabardnik bez A23 (widocznej po A8) podpowiedziany na końcu listy
	assert_eq(RecruitPanel.visible_units(K.WARBAND_HOUSE, rec, grid, r, 2),
			[U.PAVISIER, U.GAMBESON_WARRIOR, U.HALBERDIER] as Array[int], "Halabardnik jako podpowiedź na końcu")
	r.done["A23"] = true
	assert_eq(rec.availability(U.GAMBESON_WARRIOR, grid, r, 2), Recruitment.Result.EVOLVED, "A23: Drużynnik zastąpiony")
	assert_eq(RecruitPanel.trainable_units(K.WARBAND_HOUSE, rec, grid, r, 2), [U.PAVISIER, U.HALBERDIER] as Array[int],
			"Dom drużyny w epoce III ma 2 kafelki szkolenia")
	assert_eq(RecruitPanel.visible_units(K.WARBAND_HOUSE, rec, grid, r, 2), [U.PAVISIER, U.HALBERDIER] as Array[int],
			"po A23 bez podpowiedzi: zastąpieni nie wracają")
	# wyszkoleni starzy zostają w armii i na liście, ale nie da się ich szkolić
	rec.add_squad(U.SHIELDBEARER, 4)
	assert_eq(rec.army_of(U.SHIELDBEARER), 4, "Tarczownicy zostają w armii")
	assert_eq(RecruitPanel.visible_units(K.WARBAND_HOUSE, rec, grid, r, 2),
			[U.SHIELDBEARER, U.PAVISIER, U.HALBERDIER] as Array[int], "Tarczownik widoczny, bo jest w armii")
	var e := Economy.new(T0)
	e.amounts[R.FOOD] = 1000
	var goods := Goods.new(T0)
	for good: int in UnitTypes.goods_cost(U.SHIELDBEARER):
		goods.amounts[good] = 10
	assert_eq(rec.start(U.SHIELDBEARER, c[1], Recruitment.NEW_SQUAD, grid, e, goods, r, 2, T0),
			Recruitment.Result.EVOLVED, "start zastąpionej odmawia")
	assert_eq(RecruitPanel.state_text(rec, U.SHIELDBEARER, grid, r, 2), "→ Pawężnik", "stan wskazuje następcę")
	assert_eq(Recruitment.MESSAGES.size(), Recruitment.Result.size(), "komunikat dla każdego wyniku")
	# następca stoi zaraz za poprzednikiem na liście budynku
	var order := RecruitPanel.units_for(K.WARBAND_HOUSE)
	assert_eq(order, [U.SHIELDBEARER, U.PAVISIER, U.GAMBESON_WARRIOR, U.HALBERDIER] as Array[int], "kolejność w Domu drużyny")
	assert_eq(RecruitPanel.units_for(-1).size(), UnitTypes.count(), "lista globalna ma każdą jednostkę raz")
	return true


func test_pavisier_has_shield_wall() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var b := Battle.create(grid, objective, {}, {}, SPAWN, 1)
	var archer := _fighter(U.ARCHER, Battle.Side.ATTACKER, 10, 10)
	var pavise := _fighter(U.PAVISIER, Battle.Side.DEFENDER, 15, 10)
	var near := _fighter(U.AXE_WARRIOR, Battle.Side.DEFENDER, 16, 10)
	var far := _fighter(U.AXE_WARRIOR, Battle.Side.DEFENDER, 18, 10)
	b.fighters.append_array([archer, pavise, near, far])
	var base := UnitTypes.damage(U.ARCHER, U.AXE_WARRIOR)
	assert_eq(b.unit_damage(archer, far), base, "daleko od pawęży: pełne obrażenia")
	@warning_ignore("integer_division")
	var shielded := base * BattleConfig.SHIELD_WALL_PERCENT / 100
	assert_eq(b.unit_damage(archer, near), shielded, "obok Pawężnika: −40%")
	@warning_ignore("integer_division")
	var self_hit := UnitTypes.damage(U.ARCHER, U.PAVISIER) * BattleConfig.SHIELD_WALL_PERCENT / 100
	assert_eq(b.unit_damage(archer, pavise), self_hit, "sam Pawężnik: −40%")
	return true


func test_halberdier_is_strong_against_cavalry() -> bool:
	assert_true(UnitTypes.ANTI_CAVALRY.has(U.HALBERDIER), "drzewce")
	assert_eq(UnitTypes.advantage_percent(U.HALBERDIER, U.RIDER), 300, "ciężka ×1,5 i drzewce ×2 przeciw konnicy")
	assert_eq(UnitTypes.advantage_percent(U.HALBERDIER, U.AXE_WARRIOR), 150, "ciężka przeciw lekkiej")
	assert_eq(UnitTypes.duel(U.HALBERDIER, U.LANCER)[0], 0, "Halabardnik wygrywa z Kopijnikiem")
	return true


## Ta sama bitwa z nowymi jednostkami po obu stronach: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
		var b := Battle.create_squads(grid, objective, [[U.HALBERDIER, 6], [U.LANCER, 3], [U.ARCHER, 4]],
				[[U.PAVISIER, 5], [U.ARCHER, 5], [U.HALBERDIER, 3]], SPAWN, 466)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S.size(), UnitTypes.count(), "czas szkolenia dla każdej jednostki")
	for unit: int in [U.PAVISIER, U.HALBERDIER]:
		for row: String in PixelIcons.UNITS[unit]:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
	return true


## Serwer zna nowe jednostki i A23 (migracja *_halberdier_pavisier.sql): liczba, reguły, A23 w drzewku.
func test_server_migration_knows_new_units() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 18 rodzajów w tej migracji; od #467 (Kusznik) najnowsza liczba jest w *_crossbowman.sql
	assert_true(sql.contains("UNIT_COUNT = 18"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 18 $$"), "liczba w private.unit_count")
	assert_true(sql.contains("\"A23\": [2, [\"A8\"]]"), "A23 w drzewku serwera")
	assert_true(sql.contains("[2, \"A8\", %d], [2, \"A23\", %d]" % [K.WARBAND_HOUSE, K.WARBAND_HOUSE]), "reguły nowych jednostek")
	assert_true(not sql.contains("service_role') to anon") and not sql.contains("to authenticated;"),
			"bez uprawnień dla klienta")
	return true
