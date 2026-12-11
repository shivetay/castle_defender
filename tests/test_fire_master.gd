extends TestCase
## Ogniomistrz epoki IV (#625, ADR 0077): jednostka specjalna z Prochowni (A54), tylko do ataku. Rzuca garnki
## z prochem i smołą: obszar 3×3 jak machiny (jednostki dostają połowę), ×2 przeciw drewnu i podpala drewniane
## budynki w obszarze, które jeszcze nie płoną. Kamienia nie podpala. Bez prochu i smoły nie ma rekrutacji.
## Ten sam seed daje tę samą bitwę.

## Utrzymanie sprzed skali armii (#862): ta migracja ma jeszcze starą tabelę.
const ArmyScale := preload("res://tests/test_army_scale.gd")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261204200000_fire_master.sql"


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


## Pierwsze miejsce od środka mapy, gdzie mieszczą się wszystkie prostokąty `rects` (przesunięte o to miejsce).
func _spot(grid: BuildGrid, rects: Array[Rect2i], kinds: Array[int]) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				var ok := true
				for i in rects.size():
					if not grid.can_place(Rect2i(rects[i].position + p, rects[i].size), kinds[i]):
						ok = false
						break
				if ok:
					return p
	return Vector2i(-1, -1)


## Donżon, kamienna Rusznikarnia (IV.1) w `p`, drewniana palisada tuż za nią i druga o dwie kratki dalej.
## Zwraca [grid, keep, stone, wood, far, p].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var rects: Array[Rect2i] = [Rect2i(0, 0, 2, 2), Rect2i(2, 0, 1, 1), Rect2i(4, 0, 1, 1)]
	var kinds: Array[int] = [K.GUNSMITH, K.PALISADE, K.PALISADE]
	var p := _spot(grid, rects, kinds)
	assert_true(p.x >= 0, "jest miejsce")
	var stone := grid.place(Rect2i(p, Vector2i(2, 2)), K.GUNSMITH, 16)
	var wood := grid.place(Rect2i(p + Vector2i(2, 0), Vector2i.ONE), K.PALISADE, 5)
	var far := grid.place(Rect2i(p + Vector2i(4, 0), Vector2i.ONE), K.PALISADE, 5)
	assert_true(keep != 0 and stone != 0 and wood != 0 and far != 0, "zamek stoi")
	return [grid, keep, stone, wood, far, p]


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func test_stats_costs_and_tech() -> bool:
	var m := U.FIRE_MASTER
	assert_eq(m, 32, "rodzaj 32, jak na serwerze")
	assert_eq(UnitTypes.unit_name(m), "Ogniomistrz", "nazwa")
	assert_eq(UnitTypes.unit_class(m), C.SPECIAL, "specjalna")
	assert_eq(UnitTypes.age(m), 3, "epoka IV")
	assert_eq(UnitTypes.building(m), K.POWDER_HOUSE, "z Prochowni")
	assert_eq(UnitTypes.required_tech(m), "A54", "A54 Ogniomistrzostwo")
	assert_eq([UnitTypes.hp(m), UnitTypes.attack(m), UnitTypes.attack_range(m), UnitTypes.speed(m)], [50, 20, 4, 3],
			"statystyki")
	assert_eq(UnitTypes.resource_cost(m), {R.FOOD: 15}, "15 żywności")
	assert_eq(UnitTypes.goods_cost(m), {G.POWDER: 2, G.PITCH: 2}, "2 prochu i 2 smoły")
	assert_eq([UnitTypes.upkeep(m), UnitTypes.carry(m), RecruitmentConfig.TRAIN_TIME_S[m]], [2, 5, 60],
			"utrzymanie 2/h (ADR 0145), udźwig 5, 60 s")
	assert_eq(TechTree.effect("A54"), "jednostka Ogniomistrz: garnki z prochem i smołą", "A54 odblokowuje Ogniomistrza")
	assert_true(not UnitTypes.in_defense(m), "tylko do ataku")
	assert_true(UnitTypes.NOT_IN_DEFENSE.has(m), "na liście NOT_IN_DEFENSE")
	return true


## Bez prochu i smoły nie ma rekrutacji; epoka III, brak A54 i brak Prochowni blokują. Ten sam stan, ten sam wynik.
func test_recruit_needs_tech_building_and_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 16)
		var research := _research(["A54"])
		var rec := Recruitment.new()
		assert_eq(rec.availability(U.FIRE_MASTER, grid, research, 3), Recruitment.Result.NO_BUILDING, "bez Prochowni")
		var house := grid.place_kind(_free_cell(grid, K.POWDER_HOUSE), K.POWDER_HOUSE, 16)
		assert_true(house != 0, "Prochownia stoi")
		assert_eq(rec.availability(U.FIRE_MASTER, grid, research, 2), Recruitment.Result.WRONG_AGE, "w epoce III nie")
		assert_eq(rec.availability(U.FIRE_MASTER, grid, _research([]), 3), Recruitment.Result.NEEDS_TECH, "bez A54 nie")
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		goods.amounts[G.POWDER] = 2
		assert_eq(rec.start(U.FIRE_MASTER, house, Recruitment.NEW_SQUAD, grid, e, goods, research, 3, T0),
				Recruitment.Result.NO_GOODS, "bez smoły")
		goods.amounts[G.PITCH] = 3
		assert_eq(rec.start(U.FIRE_MASTER, house, Recruitment.NEW_SQUAD, grid, e, goods, research, 3, T0),
				Recruitment.Result.OK, "z prochem i smołą")
		assert_eq([goods.amounts[G.POWDER], goods.amounts[G.PITCH]], [0, 1], "zeszły 2 prochu i 2 smoły")
		assert_eq(e.amounts[R.FOOD], 985, "zeszło 15 żywności")
		assert_eq(RecruitPanel.units_for(K.POWDER_HOUSE)[0], U.FIRE_MASTER, "Prochownia szkoli Ogniomistrza (i działa, #626)")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


func test_damage_rules() -> bool:
	assert_true(BattleConfig.AREA_UNITS.has(U.FIRE_MASTER), "garnek bije obszar 3×3")
	assert_eq(BattleConfig.FIRE_POT_UNITS, [U.FIRE_MASTER] as Array[int], "garnki ma tylko Ogniomistrz")
	assert_eq(BattleConfig.FIRE_POT_VS_WOOD_PERCENT, 200, "×2 przeciw drewnu")
	assert_true(BuildingTypes.is_wooden_at(K.PALISADE, 5) and not BuildingTypes.is_wooden_at(K.GUNSMITH, 16),
			"palisada z drewna, Puszkarz z kamienia")
	assert_eq(Battle.structure_damage(U.FIRE_MASTER, K.PALISADE, 5), 40, "palisada ×2")
	assert_eq(Battle.structure_damage(U.FIRE_MASTER, K.GUNSMITH, 16), 20, "kamień bez premii")
	assert_eq(BattleEffects.missile_for(U.FIRE_MASTER), BattleEffects.missile_for(U.FIRE_RAISER), "leci garnek")
	return true


## Garnek: drewno w obszarze dostaje więcej i płonie, kamień nie płonie, a to, co poza 3×3, nic. Wróg w obszarze
## dostaje obrażenia, a swój nie.
func test_pot_ignites_wood_not_stone() -> bool:
	var c := _castle()
	var b := Battle.create_squads(c[0], c[1], [[U.FIRE_MASTER, 1], [U.MERCENARY, 1]], [[U.MERCENARY, 1]], SPAWN, 625)
	var stone: Battle.Structure = b.structures[c[2]]
	var wood: Battle.Structure = b.structures[c[3]]
	var far: Battle.Structure = b.structures[c[4]]
	assert_true(wood.max_hp > 50, "palisada przeżyje garnek")
	var p: Vector2i = c[5]
	var master: Battle.Fighter = null
	var friend: Battle.Fighter = null
	var enemy: Battle.Fighter = null
	for f in b.fighters:
		if f.side == SIDE.DEFENDER:
			enemy = f
		elif f.unit == U.FIRE_MASTER:
			master = f
		else:
			friend = f
	var hit := p + Vector2i(1, 1)
	_put(master, hit + Vector2i(0, 4))
	_put(friend, hit + Vector2i(1, 1))
	_put(enemy, hit + Vector2i(-1, 1))
	b._area_hit(master, hit)
	var stone_lost := stone.max_hp - stone.hp
	var wood_lost := wood.max_hp - wood.hp
	assert_true(stone_lost > 0 and wood_lost > stone_lost, "drewno dostaje więcej (%d > %d)" % [wood_lost, stone_lost])
	assert_true(wood.burning > 0, "palisada płonie")
	assert_eq(stone.burning, 0, "kamień nie płonie")
	assert_eq([far.hp, far.burning], [far.max_hp, 0], "poza obszarem nic")
	assert_true(enemy.hp < UnitTypes.hp(U.MERCENARY), "wróg w obszarze dostaje")
	assert_eq(friend.hp, UnitTypes.hp(U.MERCENARY), "swój nie dostaje")
	var burning := wood.burning
	b._area_hit(master, hit)
	assert_eq(wood.burning, burning, "płonącej palisady nie podpala od nowa")
	return true


## Ta sama bitwa z Ogniomistrzami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var c := _castle()
		var b := Battle.create_squads(c[0], c[1], [[U.FIRE_MASTER, 4], [U.MERCENARY, 6]],
				[[U.SPEARMAN, 4], [U.CROSSBOWMAN, 3]], SPAWN, 625)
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
	for row: String in PixelIcons.UNITS[U.FIRE_MASTER]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
			pixels += 0 if ch == "." else 1
	assert_true(pixels >= 8, "ikona ma treść")
	assert_true(PixelIcons.UNITS[U.FIRE_MASTER] != PixelIcons.UNITS[U.FIRE_RAISER], "inna niż Żagwiarza")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.FIRE_MASTER]) <= 60, "krótka nazwa mieści się na kafelku")
	return true


## Serwer zna Ogniomistrza (migracja *_fire_master.sql): liczba, reguły, koszty, bez uprawnień dla klienta.
func test_server_migration_knows_fire_master() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 33 rodzaje w tej migracji; od #626 (działa) najnowsze tabele są w *_artillery_age_four.sql
	assert_true(sql.contains("UNIT_COUNT = 33"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 33 $$"), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_862],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S]]:
		var first: Array = (pair[1] as Array).slice(0, 33)
		assert_true(sql.contains("%s = %s" % [pair[0], str(first)]) and sql.contains("array%s" % str(first)),
				pair[0] as String)
	assert_true(sql.contains("[3, \"A54\", %d]]" % K.POWDER_HOUSE), "reguła Ogniomistrza")
	assert_true(sql.contains("{\"%d\": 2, \"%d\": 2}]" % [G.PITCH, G.POWDER]), "smoła i proch w koszcie")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 10, \"%d\": 2}" % [G.ARQUEBUS, G.BULLET, G.POWDER]),
			"Hakownik z prochem")
	assert_true(sql.contains("[0, 0, 15, 0]]"), "15 żywności")
	assert_true(sql.contains("between 0 and 32"), "siła obrony zna Ogniomistrza")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	return true
