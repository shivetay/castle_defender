extends TestCase
## Puklerznik epoki III (#468, ADR 0044): lekka piechota z mieczem z Kuźni i drewnianą Tarczą od Wytwórcy zbroi
## skórzanych, A50 Szermierka z puklerzem, Koszary. Bez towaru nie ma rekrutacji. Nikogo nie zastępuje i nie ma własnej
## mechaniki: przewagę nad strzelcami daje mu klasa lekka. Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261201190000_buckler_swordsman.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek z Dworem i Koszarami; zwraca [siatka, id Koszar].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var barracks_id := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	return [grid, barracks_id]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func test_stats_costs_and_tech_from_note() -> bool:
	var u := U.BUCKLER_SWORDSMAN
	assert_eq(UnitTypes.unit_name(u), "Puklerznik", "nazwa")
	assert_eq(UnitTypes.unit_class(u), C.LIGHT, "lekka")
	assert_eq(UnitTypes.age(u), 2, "epoka III")
	assert_eq(UnitTypes.building(u), K.BARRACKS, "Kwatery")
	assert_eq(UnitTypes.required_tech(u), "A50", "A50 Szermierka z puklerzem")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [60, 13, 1, 4],
			"Puklerznik z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(u), {R.FOOD: 19}, "19 żywności (lekka ×1,25, #862)")
	assert_eq(UnitTypes.goods_cost(u), {G.SWORD: 1, G.SHIELD: 1}, "miecz i drewniana tarcza")
	assert_eq(UnitTypes.upkeep(u), 2, "utrzymanie 2/h jak piechota (ADR 0145)")
	assert_eq(UnitTypes.carry(u), 5, "udźwig jak piechota")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S[u], 30, "30 s szkolenia")
	assert_eq(TechTree.effect("A50"), "jednostka Puklerznik", "A50 odblokowuje Puklerznika")
	assert_eq(TechTree.requires("A50"), ["A48"] as Array[String], "A50 po Kowalstwie")
	return true


## Najszybsza piechota: szybkość 4 przy 3 u Topornika, Oszczepnika i Włócznika.
func test_fastest_infantry() -> bool:
	for other: int in [U.AXE_WARRIOR, U.JAVELINEER, U.SPEARMAN, U.PAVISIER, U.HALBERDIER]:
		assert_true(UnitTypes.speed(U.BUCKLER_SWORDSMAN) > UnitTypes.speed(other), "szybszy niż %s" % UnitTypes.unit_name(other))
	return true


## Miecz robi Kuźnia z żelaza, a tarczę Wytwórca zbroi skórzanych ze skóry i drewna (bez żelaza): 1 żelazo pośrednio.
func test_sword_from_forge_shield_from_leatherworker() -> bool:
	var iron := {}
	var maker := {}
	for row: Array in GoodsConfig.RECIPES:
		for good: int in row[5] as Dictionary:
			iron[good] = int((row[4] as Dictionary).get(G.IRON, 0))
			maker[good] = String(row[0])
	assert_eq(maker[G.SWORD], "forge", "miecz z Kuźni")
	assert_eq(maker[G.SHIELD], "leatherworker", "tarcza od Skórnika")
	assert_eq(int(iron[G.SWORD]) + int(iron[G.SHIELD]), 1, "1 żelazo na Puklerznika")
	return true


## Bez miecza albo bez tarczy nie ma rekrutacji; z towarami koszt schodzi od razu. Ten sam stan, ten sam wynik.
func test_recruit_only_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var c := _castle()
		var grid: BuildGrid = c[0]
		var barracks_id: int = c[1]
		var research := _research(["A50"])
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var cost := UnitTypes.goods_cost(U.BUCKLER_SWORDSMAN)
		for missing: int in cost:
			for good: int in cost:
				goods.amounts[good] = int(cost[good]) - 1 if good == missing else int(cost[good])
			assert_eq(rec.start(U.BUCKLER_SWORDSMAN, barracks_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
					Recruitment.Result.NO_GOODS, "bez %s" % GoodsConfig.NAMES[missing])
		assert_eq(rec.orders.size(), 0, "nic nie weszło do kolejki")
		for good: int in cost:
			goods.amounts[good] = int(cost[good]) + 1
		assert_eq(rec.availability(U.BUCKLER_SWORDSMAN, grid, research, 1), Recruitment.Result.WRONG_AGE, "w epoce II jeszcze nie")
		assert_eq(rec.availability(U.BUCKLER_SWORDSMAN, grid, _research([]), 2), Recruitment.Result.NEEDS_TECH, "bez A50 nie")
		assert_eq(rec.start(U.BUCKLER_SWORDSMAN, barracks_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
				Recruitment.Result.OK, "z mieczem i tarczą")
		for good: int in cost:
			assert_eq(goods.amounts[good], 1, "%s: zeszło" % GoodsConfig.NAMES[good])
		assert_eq(e.amounts[R.FOOD], 981, "zeszło 19 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Nowy kafelek w Koszarach (Puklerznik nikogo nie zastępuje, od #961 ma następcę Hajduka): epoka III ma jednostkę lekką obok Topornika, Oszczepnika i Włócznika.
func test_new_tile_in_barracks() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var rec := Recruitment.new()
	assert_eq(UnitTypes.predecessor(U.BUCKLER_SWORDSMAN), -1, "Puklerznik nikogo nie zastępuje")
	assert_eq(UnitTypes.successor(U.BUCKLER_SWORDSMAN), U.HAJDUK, "od #961 jego następcą jest Hajduk")
	var r := _research(["A50", "A6"])
	var units := RecruitPanel.trainable_units(K.BARRACKS, rec, grid, r, 2)
	for u: int in [U.AXE_WARRIOR, U.JAVELINEER, U.SPEARMAN, U.BUCKLER_SWORDSMAN]:
		assert_true(units.has(u), "%s w Kwaterach w epoce III" % UnitTypes.unit_name(u))
	assert_true(not RecruitPanel.trainable_units(K.BARRACKS, rec, grid, r, 1).has(U.BUCKLER_SWORDSMAN), "w epoce II nie")
	var light_age_three := false
	for u in UnitTypes.count():
		if UnitTypes.unit_class(u) == C.LIGHT and UnitTypes.age(u) == 2:
			light_age_three = true
	assert_true(light_age_three, "epoka III ma jednostkę lekką")
	assert_eq(RecruitPanel.units_for(-1).size(), UnitTypes.count(), "lista globalna ma każdą jednostkę raz")
	return true


## Bez własnej mechaniki: przeciw strzelcom ×1,5 z przewag klasy lekkiej, reszta bez przewag.
func test_class_advantage_only() -> bool:
	assert_eq(UnitTypes.advantage_percent(U.BUCKLER_SWORDSMAN, U.CROSSBOWMAN), 150, "×1,5 przeciw strzelcom")
	assert_eq(UnitTypes.advantage_percent(U.BUCKLER_SWORDSMAN, U.AXE_WARRIOR), 100, "lekka przeciw lekkiej")
	assert_eq(UnitTypes.advantage_percent(U.BUCKLER_SWORDSMAN, U.PAVISIER), 100, "lekka przeciw ciężkiej")
	assert_eq(UnitTypes.damage(U.BUCKLER_SWORDSMAN, U.ARCHER), 19, "13 × 1,5")
	assert_true(not UnitTypes.ANTI_CAVALRY.has(U.BUCKLER_SWORDSMAN) and not UnitTypes.ARMOR_PIERCING.has(U.BUCKLER_SWORDSMAN)
			and not BattleConfig.SLOW_RELOAD_UNITS.has(U.BUCKLER_SWORDSMAN), "bez wyjątków w bitwie")
	return true


## Ta sama bitwa z Puklerznikami po obu stronach: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
		var b := Battle.create_squads(grid, objective, [[U.BUCKLER_SWORDSMAN, 6], [U.CROSSBOWMAN, 4], [U.PAVISIER, 3]],
				[[U.BUCKLER_SWORDSMAN, 4], [U.CROSSBOWMAN, 5], [U.HALBERDIER, 3]], SPAWN, 468)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icon_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	assert_eq(UnitTypes.CARRY.size(), UnitTypes.count(), "udźwig dla każdej jednostki")
	assert_eq(UnitTypes.UPKEEP.size(), UnitTypes.count(), "utrzymanie dla każdej jednostki")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S.size(), UnitTypes.count(), "czas szkolenia dla każdej jednostki")
	for row: String in PixelIcons.UNITS[U.BUCKLER_SWORDSMAN]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.BUCKLER_SWORDSMAN]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_eq(BattleEffects.missile_for(U.BUCKLER_SWORDSMAN), BattleEffects.Missile.ARROW, "wręcz: bez własnego pocisku")
	return true


## Serwer zna Puklerznika (migracja *_buckler_swordsman.sql): liczba, reguła, koszt, bez uprawnień dla klienta.
func test_server_migration_knows_buckler_swordsman() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 20 rodzajów w tej migracji; od #105 (inżynieria) najnowsza liczba jest w *_siege_engineering.sql
	assert_true(sql.contains("UNIT_COUNT = 20"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 20 $$"), "liczba w private.unit_count")
	assert_true(sql.contains("[2, \"A50\", %d]]" % K.BARRACKS), "reguła Puklerznika")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 1}]" % [G.SHIELD, G.SWORD]), "miecz i tarcza w koszcie")
	assert_true(sql.contains("between 0 and 19"), "rodzaje jednostek w sile obrony (od #105 w *_siege_engineering.sql)")
	assert_true(not sql.contains("service_role') to anon") and not sql.contains("to authenticated;"),
			"bez uprawnień dla klienta")
	return true
