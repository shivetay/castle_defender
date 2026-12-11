extends TestCase
## Drab epoki IV (#623, ADR 0075): tani najemnik z Koszar (A52) z toporem żelaznym z Kuźni. Wspina się po drabinie
## w 70% czasu (także obok Drabiniarza) i bije drewno toporem jak Wojownik z toporem (×1,5 i premia A1). Następca
## Wojownika z toporem, który zostaje do szkolenia (ADR 0062). Bez topora nie ma rekrutacji. Ten sam seed daje
## tę samą bitwę.

## Utrzymanie sprzed skali armii (#862): ta migracja ma jeszcze starą tabelę.
const ArmyScale := preload("res://tests/test_army_scale.gd")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const FROZEN := 1_000_000
const MIGRATION := "res://supabase/migrations/20261204180000_mercenary.sql"


## Donżon w pierścieniu palisady z bramą w dolnym boku (jak w test_siege_engineering).
## Zwraca [grid, keep, gate, ring].
func _castle() -> Array:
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
	var gate := grid.place(Rect2i(gx, ring.end.y - 1, 3, 1), K.GATE, 1)
	return [grid, keep, gate, ring]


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


func _battle(c: Array, attackers: Array, defenders: Array, seed_value: int = 3) -> Battle:
	return Battle.create_squads(c[0], c[1], attackers, defenders, SPAWN, seed_value)


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _squad(b: Battle, side: int, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			out.append(f)
	return out


func test_stats_costs_and_tech_from_note() -> bool:
	var d := U.MERCENARY
	assert_eq(UnitTypes.unit_name(d), "Drab", "nazwa")
	assert_eq(UnitTypes.unit_class(d), C.LIGHT, "lekka")
	assert_eq(UnitTypes.age(d), 3, "epoka IV")
	assert_eq(UnitTypes.building(d), K.BARRACKS, "Kwatery")
	assert_eq(UnitTypes.required_tech(d), "A52", "A52 Zaciąg drabów")
	assert_eq([UnitTypes.hp(d), UnitTypes.attack(d), UnitTypes.attack_range(d), UnitTypes.speed(d)], [70, 14, 1, 4],
			"Drab z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(d), {R.FOOD: 13}, "13 żywności (lekka ×1,25, #862)")
	assert_eq(UnitTypes.goods_cost(d), {G.IRON_AXE: 1}, "topór żelazny")
	assert_eq([UnitTypes.upkeep(d), UnitTypes.carry(d), RecruitmentConfig.TRAIN_TIME_S[d]], [2, 5, 25],
			"utrzymanie 2/h (ADR 0145), udźwig 5, 25 s")
	assert_true(TechTree.effect("A52").contains("Drab") and not TechTree.effect("A52").contains("wkrótce"),
			"A52 odblokowuje Draba")
	assert_true(AttackPlan.unit_can(M.LADDERS, d), "idzie w Szturm z drabinami")
	return true


## Bez topora nie ma rekrutacji; epoka III i brak A52 blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_four_with_axe() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
		var barracks := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["A52"])
		assert_eq(rec.start(U.MERCENARY, barracks, Recruitment.NEW_SQUAD, grid, e, goods, research, 3, T0),
				Recruitment.Result.NO_GOODS, "bez topora")
		goods.amounts[G.IRON_AXE] = 2
		assert_eq(rec.availability(U.MERCENARY, grid, research, 2), Recruitment.Result.WRONG_AGE, "w epoce III jeszcze nie")
		assert_eq(rec.availability(U.MERCENARY, grid, _research([]), 3), Recruitment.Result.NEEDS_TECH, "bez A52 nie")
		assert_eq(rec.start(U.MERCENARY, barracks, Recruitment.NEW_SQUAD, grid, e, goods, research, 3, T0),
				Recruitment.Result.OK, "z toporem")
		assert_eq(goods.amounts[G.IRON_AXE], 1, "zeszedł jeden topór")
		assert_eq(e.amounts[R.FOOD], 987, "zeszło 13 żywności (lekka ×1,25, #862)")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Ewolucja (ADR 0075, ADR 0062): Wojownik z toporem → Drab; Topornik dalej do szkolenia, Drab zaraz za nim.
func test_evolution_keeps_axe_warrior() -> bool:
	assert_eq(UnitTypes.successor(U.AXE_WARRIOR), U.MERCENARY, "Topornik → Drab")
	assert_eq(UnitTypes.predecessor(U.MERCENARY), U.AXE_WARRIOR, "Drab po Toporniku")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	var rec := Recruitment.new()
	var r := _research(["A52"])
	assert_eq(rec.availability(U.AXE_WARRIOR, grid, r, 3), Recruitment.Result.OK, "Topornik dalej do szkolenia")
	var list := RecruitPanel.units_for(K.BARRACKS)
	assert_eq(list.find(U.MERCENARY), list.find(U.AXE_WARRIOR) + 1, "Drab zaraz za Topornikiem")
	assert_true(RecruitPanel.trainable_units(K.BARRACKS, rec, grid, r, 3).has(U.MERCENARY), "Drab w epoce IV")
	assert_true(not RecruitPanel.trainable_units(K.BARRACKS, rec, grid, r, 2).has(U.MERCENARY), "Drab nie w epoce III")
	return true


## Wspinanie w 70% czasu: 3 s → 2,1 s, a obok Drabiniarza 2 s → 1,4 s. Topornik bez zmian.
func test_climbs_faster() -> bool:
	assert_eq([BattleConfig.CLIMBER_UNITS, BattleConfig.CLIMBER_PERCENT], [[U.MERCENARY] as Array[int], 70], "Drab 70%")
	var c := _castle()
	var b := _battle(c, [[U.MERCENARY, 1], [U.AXE_WARRIOR, 1], [U.LADDERMAN, 1]], [])
	var drab := _squad(b, SIDE.ATTACKER, 1)[0]
	var axe := _squad(b, SIDE.ATTACKER, 2)[0]
	var lad := _squad(b, SIDE.ATTACKER, 3)[0]
	var at := Vector2i(10, 10)
	_put(drab, at)
	_put(axe, at)
	_put(lad, at + Vector2i(30, 30))
	assert_eq(b.climb_ticks(drab), 63, "bez Drabiniarza 2,1 s")
	assert_eq(b.climb_ticks(axe), 90, "Topornik 3 s")
	_put(lad, at + Vector2i(1, 1))
	assert_eq(b.climb_ticks(drab), 42, "z Drabiniarzem 1,4 s")
	assert_eq(b.climb_ticks(axe), 60, "Topornik z Drabiniarzem 2 s")
	return true


## Szturm z drabinami w bitwie: Drab schodzi za mur po 63 tickach, Topornik po 90.
func test_ladders_in_battle() -> bool:
	var ticks: Array[int] = []
	for unit: int in [U.MERCENARY, U.AXE_WARRIOR]:
		var c := _castle()
		var ring: Rect2i = c[3]
		var wall_cell := Vector2i(ring.position.x + 1, ring.end.y - 1)
		var p := AttackPlan.new()
		p.add(1, M.LADDERS, wall_cell)
		var b := _battle(c, [[unit, 1]], [])
		b.set_plan(p)
		var f := _squad(b, SIDE.ATTACKER, 1)[0]
		_put(f, wall_cell + Vector2i.DOWN)
		var climbed_at := -1
		for i in BattleConfig.TICK_HZ * 5:
			b.step()
			if f.climbed:
				climbed_at = b.tick
				break
		ticks.append(climbed_at)
	assert_eq(ticks, [63, 90] as Array[int], "Drab 2,1 s, Topornik 3 s")
	return true


## Topór: ×1,5 przeciw drewnu jak u Topornika, a A1 Hartowane topory dodaje premię także Drabowi.
func test_axe_against_wood() -> bool:
	assert_true(BattleConfig.AXE_UNITS.has(U.MERCENARY) and BattleConfig.AXE_UNITS.has(U.AXE_WARRIOR), "jednostki z toporem")
	@warning_ignore("integer_division")
	assert_eq(Battle.structure_damage(U.MERCENARY, K.PALISADE, 1), 14 * BattleConfig.AXE_VS_WOOD_PERCENT / 100,
			"palisada ×1,5")
	assert_eq(Battle.structure_damage(U.SPEARMAN, K.PALISADE, 1), UnitTypes.attack(U.SPEARMAN), "Włócznik bez premii")
	var lost: Array[int] = []
	for with_a1: bool in [false, true]:
		var c := _castle()
		var b := _battle(c, [[U.MERCENARY, 1]], [])
		if with_a1:
			b.apply_research(SIDE.ATTACKER, _research(["A1"]))
		var drab := _squad(b, SIDE.ATTACKER, 1)[0]
		var ring: Rect2i = c[3]
		var pal := b._structure_at(ring.position)
		var before := pal.hp
		drab.cooldown = 0
		b._strike_structure(drab, pal)
		lost.append(before - pal.hp)
	assert_true(lost[1] > lost[0], "A1 podnosi obrażenia Draba w palisadę (%d → %d)" % [lost[0], lost[1]])
	return true


## Ta sama bitwa z Drabami w Szturmie z drabinami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var c := _castle()
		var ring: Rect2i = c[3]
		var p := AttackPlan.new()
		p.add(1, M.LADDERS, Vector2i(ring.position.x + 1, ring.end.y - 1))
		var b := _battle(c, [[U.MERCENARY, 6], [U.LADDERMAN, 2], [U.AXE_WARRIOR, 4]],
				[[U.SPEARMAN, 4], [U.CROSSBOWMAN, 3]], 623)
		b.set_plan(p)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icon_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	var pixels := 0
	for row: String in PixelIcons.UNITS[U.MERCENARY]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
			pixels += 0 if ch == "." else 1
	assert_true(pixels >= 8, "ikona ma treść")
	assert_true(PixelIcons.UNITS[U.MERCENARY] != PixelIcons.UNITS[U.AXE_WARRIOR], "inna niż Topornika")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.MERCENARY]) <= 60, "krótka nazwa mieści się na kafelku")
	return true


## Serwer zna Draba (migracja *_mercenary.sql): liczba, reguły, koszty, bez uprawnień dla klienta.
func test_server_migration_knows_mercenary() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 32 rodzaje w tej migracji; od #625 (Ogniomistrz) najnowsze tabele są w *_fire_master.sql
	assert_true(sql.contains("UNIT_COUNT = 32"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 32 $$"), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_862],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S]]:
		var first: Array = (pair[1] as Array).slice(0, 32)
		assert_true(sql.contains("%s = %s" % [pair[0], str(first)]) and sql.contains("array%s" % str(first)),
				pair[0] as String)
	assert_true(sql.contains("[3, \"A52\", %d]]" % K.BARRACKS), "reguła Draba")
	assert_true(sql.contains("{\"%d\": 1}]" % G.IRON_AXE), "topór w koszcie")
	assert_true(sql.contains("[0, 0, 10, 0]]"), "10 żywności")
	assert_true(sql.contains("between 0 and 31"), "siła obrony zna Draba")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	return true
