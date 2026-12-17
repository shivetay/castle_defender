extends TestCase
## Kusznik epoki III (#467, ADR 0041): kusza z Warsztatu kuszniczego i bełty od Strzałmistrza, A8, Strzelnica.
## Bez towaru nie ma rekrutacji. Strzela wolniej (co 2 s), ale bełt bije ciężkich ×1,5 zamiast ×1,25.
## Strzelec z łukiem refleksyjnym (A47) to następca Łucznika (obaj do szkolenia, ADR 0062), a Kusznik to osobny kafelek.
## Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261201160000_crossbowman.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek z Dworem i Strzelnicą; zwraca [siatka, id Strzelnicy].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var range_id := grid.place_kind(_free_cell(grid, K.ARCHERY_RANGE), K.ARCHERY_RANGE, 1)
	return [grid, range_id]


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


func test_stats_costs_and_tech_from_note() -> bool:
	var u := U.CROSSBOWMAN
	assert_eq(UnitTypes.unit_name(u), "Kusznik", "nazwa")
	assert_eq(UnitTypes.unit_class(u), C.RANGED, "strzelecka")
	assert_eq(UnitTypes.age(u), 2, "epoka III")
	assert_eq(UnitTypes.building(u), K.ARCHERY_RANGE, "Strzelnica")
	assert_eq(UnitTypes.required_tech(u), "A8", "A8 Kusza z korbą")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [45, 16, 7, 2],
			"Kusznik z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(u), {R.FOOD: 23}, "23 żywności (strzelecka ×1,5, #862)")
	assert_eq(UnitTypes.goods_cost(u), {G.CROSSBOW: 1, G.BOLT: 15}, "kusza i 15 bełtów (#862)")
	assert_eq(UnitTypes.upkeep(u), 6, "utrzymanie 6/h (#862, ×2 z ADR 0145)")
	assert_eq(UnitTypes.carry(u), 5, "udźwig jak piechota")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S[u], 45, "45 s szkolenia")
	assert_true(TechTree.effect("A8").contains("Kusznik") and not TechTree.effect("A8").contains("wkrótce"),
			"A8 odblokowuje Kusznika")
	return true


## Kusza (1 żelazo) i 15 bełtów (1 żelazo, partia w dół) od Warsztatu i Strzałmistrza: 2 żelaza pośrednio.
func test_crossbowman_uses_two_iron() -> bool:
	var iron := {}
	var made := {}
	for row: Array in GoodsConfig.RECIPES:
		var outs := row[5] as Dictionary
		var ins := row[4] as Dictionary
		for good: int in outs:
			iron[good] = int(ins.get(G.IRON, 0))
			made[good] = int(outs[good])
	var cost := UnitTypes.goods_cost(U.CROSSBOWMAN)
	var total := 0
	for good: int in cost:
		@warning_ignore("integer_division")
		total += int(iron.get(good, 0)) * int(cost[good]) / maxi(1, int(made.get(good, 1)))
	assert_eq(total, 2, "2 żelaza na Kusznika")
	return true


## Bez kuszy albo bez bełtów nie ma rekrutacji; z towarami koszt schodzi od razu. Ten sam stan, ten sam wynik.
func test_recruit_only_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var c := _castle()
		var grid: BuildGrid = c[0]
		var range_id: int = c[1]
		var research := _research(["A8"])
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var cost := UnitTypes.goods_cost(U.CROSSBOWMAN)
		for missing: int in cost:
			for good: int in cost:
				goods.amounts[good] = int(cost[good]) - 1 if good == missing else int(cost[good])
			assert_eq(rec.start(U.CROSSBOWMAN, range_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
					Recruitment.Result.NO_GOODS, "bez %s" % GoodsConfig.NAMES[missing])
		assert_eq(rec.orders.size(), 0, "nic nie weszło do kolejki")
		for good: int in cost:
			goods.amounts[good] = int(cost[good]) + 1
		assert_eq(rec.availability(U.CROSSBOWMAN, grid, research, 1), Recruitment.Result.WRONG_AGE, "w epoce II jeszcze nie")
		assert_eq(rec.availability(U.CROSSBOWMAN, grid, _research([]), 2), Recruitment.Result.NEEDS_TECH, "bez A8 nie")
		assert_eq(rec.start(U.CROSSBOWMAN, range_id, Recruitment.NEW_SQUAD, grid, e, goods, research, 2, T0),
				Recruitment.Result.OK, "z kuszą i bełtami")
		for good: int in cost:
			assert_eq(goods.amounts[good], 1, "%s: zeszło" % GoodsConfig.NAMES[good])
		assert_eq(e.amounts[R.FOOD], 977, "zeszło 23 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Ewolucja (ADR 0041, ADR 0062): Strzelec z łukiem refleksyjnym od A47 obok Łucznika; Kusznik to osobny kafelek.
func test_archer_evolves_and_crossbowman_is_new() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var rec := Recruitment.new()
	assert_eq(UnitTypes.successor(U.ARCHER), U.REFLEX_ARCHER, "Łucznik → Strz. refl.")
	assert_eq(UnitTypes.successor(U.REFLEX_ARCHER), -1, "Strz. refl. bez następcy")
	assert_eq(UnitTypes.predecessor(U.CROSSBOWMAN), -1, "Kusznik nikogo nie zastępuje")
	var r := _research([])
	assert_eq(rec.availability(U.ARCHER, grid, r, 1), Recruitment.Result.OK, "bez A47 dalej Łucznik")
	r = _research(["A47"])
	assert_eq(rec.availability(U.ARCHER, grid, r, 0), Recruitment.Result.OK, "epoka I: Strz. refl. jeszcze nie")
	assert_eq(rec.availability(U.ARCHER, grid, r, 1), Recruitment.Result.OK, "A47 w epoce II: Łucznik dalej do szkolenia")
	assert_eq(RecruitPanel.trainable_units(K.ARCHERY_RANGE, rec, grid, r, 1), [U.ARCHER, U.REFLEX_ARCHER] as Array[int],
			"epoka II z A47: Łucznik i Strz. refl.")
	r = _research(["A47", "A8"])
	assert_eq(RecruitPanel.trainable_units(K.ARCHERY_RANGE, rec, grid, r, 2),
			[U.ARCHER, U.REFLEX_ARCHER, U.CROSSBOWMAN] as Array[int], "epoka III: Łucznik, Strz. refl. i Kusznik")
	# od #622 za Kusznikiem stoi jego następca Hakownik (epoka IV), a od #963 za Hakownikiem Muszkieter (epoka V)
	assert_eq(RecruitPanel.units_for(K.ARCHERY_RANGE),
			[U.ARCHER, U.REFLEX_ARCHER, U.CROSSBOWMAN, U.ARQUEBUSIER, U.MUSKETEER, U.FUSILIER] as Array[int],
			"kolejność w Strzelnicy")
	assert_eq(RecruitPanel.state_text(rec, U.ARCHER, grid, r, 2), "1 → 20 ludzi", "zwykły stan: ludzie z jednego szkolenia (#862)")
	rec.add_squad(U.ARCHER, 3)
	assert_eq(rec.army_of(U.ARCHER), 3, "wyszkoleni Łucznicy zostają w armii")
	assert_eq(RecruitPanel.units_for(-1).size(), UnitTypes.count(), "lista globalna ma każdą jednostkę raz")
	return true


## Przebija pancerz: przeciw ciężkiej ×1,5 (strzelcy ×1,25); przeciw innym klasom jak strzelcy.
func test_bolt_pierces_armor() -> bool:
	assert_true(UnitTypes.ARMOR_PIERCING.has(U.CROSSBOWMAN), "Kusznik przebija pancerz")
	assert_eq(UnitTypes.advantage_percent(U.ARCHER, U.PAVISIER), 125, "łuk przeciw ciężkiej")
	assert_eq(UnitTypes.advantage_percent(U.CROSSBOWMAN, U.PAVISIER), 150, "bełt przeciw ciężkiej")
	assert_eq(UnitTypes.advantage_percent(U.CROSSBOWMAN, U.AXE_WARRIOR), 150, "przeciw lekkiej jak strzelcy")
	assert_eq(UnitTypes.advantage_percent(U.CROSSBOWMAN, U.RIDER), 75, "słaby przeciw szybkiej")
	assert_eq(UnitTypes.damage(U.CROSSBOWMAN, U.HALBERDIER), 24, "16 × 1,5")
	# ściana tarcz działa na bełty normalnie
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var b := Battle.create(grid, objective, {}, {}, SPAWN, 1)
	var xbow := _fighter(U.CROSSBOWMAN, Battle.Side.ATTACKER, 10, 10)
	var pavise := _fighter(U.PAVISIER, Battle.Side.DEFENDER, 15, 10)
	b.fighters.append_array([xbow, pavise])
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(xbow, pavise), 24 * BattleConfig.SHIELD_WALL_PERCENT / 100, "pawęż: −40% od bełtu")
	return true


## Wolne przeładowanie: po strzale Kusznik czeka 2 × ATTACK_COOLDOWN_TICKS, Łucznik 1 ×.
func test_slow_reload() -> bool:
	assert_true(BattleConfig.SLOW_RELOAD_UNITS.has(U.CROSSBOWMAN), "Kusznik wolno przeładowuje")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var b := Battle.create(grid, objective, {}, {}, SPAWN, 1)
	assert_eq(b.reload_ticks(U.CROSSBOWMAN), 2 * BattleConfig.ATTACK_COOLDOWN_TICKS, "Kusznik co 2 s")
	assert_eq(b.reload_ticks(U.ARCHER), BattleConfig.ATTACK_COOLDOWN_TICKS, "Łucznik co 1 s")
	return true


## Ta sama bitwa z Kusznikami po obu stronach: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
		var b := Battle.create_squads(grid, objective, [[U.CROSSBOWMAN, 5], [U.PAVISIER, 4], [U.HALBERDIER, 4]],
				[[U.CROSSBOWMAN, 5], [U.REFLEX_ARCHER, 4], [U.PAVISIER, 3]], SPAWN, 467)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icon_texts_and_bolt_missile() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	assert_eq(UnitTypes.CARRY.size(), UnitTypes.count(), "udźwig dla każdej jednostki")
	assert_eq(UnitTypes.UPKEEP.size(), UnitTypes.count(), "utrzymanie dla każdej jednostki")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S.size(), UnitTypes.count(), "czas szkolenia dla każdej jednostki")
	for row: String in PixelIcons.UNITS[U.CROSSBOWMAN]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.CROSSBOWMAN]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_eq(BattleEffects.missile_for(U.CROSSBOWMAN), BattleEffects.Missile.BOLT, "Kusznik strzela bełtem")
	assert_eq(BattleEffects.missile_for(U.ARCHER), BattleEffects.Missile.ARROW, "Łucznik dalej strzałą")
	assert_true(BattleEffects.BOLT_LEN < BattleEffects.ARROW_LEN, "bełt krótszy od strzały")
	return true


## Serwer zna Kusznika (migracja *_crossbowman.sql): liczba, reguły, koszt, utrzymanie, bez uprawnień dla klienta.
func test_server_migration_knows_crossbowman() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 19 rodzajów w tej migracji; od #468 (Puklerznik) i #105 (inżynieria) najnowsza liczba jest w *_siege_engineering.sql
	assert_true(sql.contains("UNIT_COUNT = 19"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 19 $$"), "liczba w private.unit_count")
	assert_true(sql.contains("[2, \"A8\", %d]]" % K.ARCHERY_RANGE), "reguła Kusznika")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 10}]" % [G.CROSSBOW, G.BOLT]), "kusza i bełty w koszcie")
	assert_true(not sql.contains("service_role') to anon") and not sql.contains("to authenticated;"),
			"bez uprawnień dla klienta")
	return true
