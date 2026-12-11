extends TestCase
## Hajduk epoki V (#961, ADR 0131): lekka piechota z Kwater (A56) z rusznicą (Hakownica od Puszkarza), szablą (Miecz
## z Kuźni), kulami i prochem. Pierwszy raz strzela z 4 kratek (salwa), potem walczy wręcz szablą jak lekka piechota.
## Ostrzału nie umie. Następca Puklerznika, który zostaje do szkolenia (ADR 0062). Bez towarów nie ma rekrutacji,
## epoka IV i brak A56 blokują. Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const ArmyScale := preload("res://tests/test_army_scale.gd")
const C := RecruitmentConfig.UnitClass
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270112100000_hajduk.sql"
const PGTAP := "res://supabase/tests/database/hajduk_test.sql"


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
func _battle(attackers: Array, defenders: Array, seed_value: int = 961) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return Battle.create_squads(grid, keep, attackers, defenders, SPAWN, seed_value)


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


func test_stats_costs_and_tech_from_note() -> bool:
	var h := U.HAJDUK
	assert_eq(UnitTypes.unit_name(h), "Hajduk", "nazwa")
	assert_eq(UnitTypes.unit_class(h), C.LIGHT, "lekka")
	assert_eq(UnitTypes.age(h), 4, "epoka V")
	assert_eq(UnitTypes.building(h), K.BARRACKS, "Kwatery")
	assert_eq(UnitTypes.required_tech(h), "A56", "A56 Hajducy")
	assert_eq([UnitTypes.hp(h), UnitTypes.attack(h), UnitTypes.attack_range(h), UnitTypes.speed(h)], [75, 20, 4, 4],
			"Hajduk z notatki Jednostki")
	assert_eq(UnitTypes.resource_cost(h), {R.FOOD: 19}, "19 żywności jak Puklerznik")
	assert_eq(UnitTypes.goods_cost(h, 4), {G.ARQUEBUS: 1, G.SWORD: 1, G.BULLET: 5, G.POWDER: 1},
			"rusznica, szabla, kule i proch")
	assert_eq([UnitTypes.upkeep(h), UnitTypes.carry(h), RecruitmentConfig.TRAIN_TIME_S[h]], [2, 5, 35],
			"utrzymanie 2/h (ADR 0145), udźwig 5, 35 s")
	assert_eq(RecruitmentConfig.men_per_unit(h), RecruitmentConfig.MEN_PER_CLASS[C.LIGHT], "15 ludzi jak lekka")
	assert_true(TechTree.effect("A56").contains("Hajduk") and not TechTree.effect("A56").contains("wkrótce"),
			"A56 odblokowuje Hajduka")
	assert_true(UnitTypes.in_attack(h) and UnitTypes.in_defense(h), "atakuje i broni")
	return true


## Bez towarów nie ma rekrutacji; epoka IV i brak A56 blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_five_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
		var barracks := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["A56"])
		assert_eq(rec.start(U.HAJDUK, barracks, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "bez rusznicy i szabli")
		for good: int in [G.ARQUEBUS, G.SWORD, G.POWDER]:
			goods.amounts[good] = 2
		goods.amounts[G.BULLET] = 10
		assert_eq(rec.availability(U.HAJDUK, grid, research, 3), Recruitment.Result.WRONG_AGE, "w epoce IV jeszcze nie")
		assert_eq(rec.availability(U.HAJDUK, grid, _research([]), 4), Recruitment.Result.NEEDS_TECH, "bez A56 nie")
		assert_eq(rec.start(U.HAJDUK, barracks, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.OK, "z towarami")
		assert_eq([goods.amounts[G.ARQUEBUS], goods.amounts[G.SWORD], goods.amounts[G.BULLET], goods.amounts[G.POWDER]],
				[1, 1, 5, 1], "zeszły rusznica, szabla, 5 kul i proch")
		assert_eq(e.amounts[R.FOOD], 981, "zeszło 19 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Ewolucja (ADR 0131, ADR 0062): Puklerznik → Hajduk; Puklerznik dalej do szkolenia, Hajduk zaraz za nim.
func test_evolution_keeps_buckler_swordsman() -> bool:
	assert_eq(UnitTypes.successor(U.BUCKLER_SWORDSMAN), U.HAJDUK, "Puklerznik → Hajduk")
	assert_eq(UnitTypes.predecessor(U.HAJDUK), U.BUCKLER_SWORDSMAN, "Hajduk po Puklerzniku")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	var rec := Recruitment.new()
	var r := _research(["A50", "A56"])
	assert_eq(rec.availability(U.BUCKLER_SWORDSMAN, grid, r, 4), Recruitment.Result.OK, "Puklerznik dalej do szkolenia")
	var list := RecruitPanel.units_for(K.BARRACKS)
	assert_eq(list.find(U.HAJDUK), list.find(U.BUCKLER_SWORDSMAN) + 1, "Hajduk zaraz za Puklerznikiem")
	assert_true(RecruitPanel.trainable_units(K.BARRACKS, rec, grid, r, 4).has(U.HAJDUK), "Hajduk w epoce V")
	assert_true(not RecruitPanel.trainable_units(K.BARRACKS, rec, grid, r, 3).has(U.HAJDUK), "Hajduk nie w epoce IV")
	return true


## Salwa: pierwszy cios z 4 kratek to strzał, potem zasięg 1 i szabla wręcz. Hakownik strzela dalej z dystansu.
func test_volley_then_sabre() -> bool:
	assert_eq(BattleConfig.VOLLEY_UNITS, [U.HAJDUK] as Array[int], "salwa tylko u Hajduka")
	var b := _battle([[U.HAJDUK, 1], [U.ARQUEBUSIER, 1]], [[U.ARCHER, 1]])
	b.record_fx = true
	var h := _first(b, SIDE.ATTACKER)
	var gun: Battle.Fighter = null
	for f in b.fighters:
		if f.unit == U.ARQUEBUSIER:
			gun = f
	var enemy := _first(b, SIDE.DEFENDER)
	_put(h, Vector2i(20, 20))
	_put(enemy, Vector2i(23, 20))
	assert_eq(b.range_of(h), 4, "przed salwą rusznica z 4 kratek")
	var hp := enemy.hp
	b.take_fx()
	h.cooldown = 0
	b._strike_unit(h, enemy)
	assert_true(enemy.hp < hp, "salwa trafia")
	assert_true(h.charged, "salwa zużyta")
	var fx := b.take_fx()
	assert_true(fx.size() == 1 and fx[0][1] == Battle.Fx.SHOT, "salwa to strzał (pocisk)")
	h.cooldown = 0
	b._strike_unit(h, enemy)
	assert_true(b.take_fx().is_empty(), "szabla to nie strzał")
	assert_eq(b.range_of(h), BattleConfig.VOLLEY_MELEE_RANGE, "potem szabla z 1 kratki")
	gun.cooldown = 0
	b._strike_unit(gun, enemy)
	assert_eq(b.range_of(gun), UnitTypes.attack_range(U.ARQUEBUSIER), "Hakownik dalej strzela")
	return true


## Szabla po salwie: lekka piechota wręcz ma ×1,5 przeciw strzelcom, a cios nie jest już strzałem.
func test_sabre_hits_like_light_infantry() -> bool:
	var b := _battle([[U.HAJDUK, 1]], [[U.ARCHER, 1]])
	var h := _first(b, SIDE.ATTACKER)
	var enemy := _first(b, SIDE.DEFENDER)
	h.charged = true
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(h, enemy), 20 * 150 / 100, "szabla ×1,5 przeciw strzelcom")
	assert_eq(UnitTypes.advantage_percent(U.HAJDUK, U.ARCHER), 150, "przewaga klasy lekkiej")
	return true


## Ostrzał to stały ogień z dystansu: Hajduk po salwie nie ma czym strzelać, więc go nie umie.
func test_no_ranged_manoeuvre() -> bool:
	assert_true(not AttackPlan.unit_can(M.RANGED, U.HAJDUK), "Hajduk bez Ostrzału")
	assert_true(AttackPlan.unit_can(M.RANGED, U.ARQUEBUSIER), "Hakownik z Ostrzałem")
	assert_true(AttackPlan.unit_can(M.LADDERS, U.HAJDUK), "piechota idzie po drabinach")
	assert_eq(BattleEffects.missile_for(U.HAJDUK), BattleEffects.missile_for(U.ARQUEBUSIER), "kula jak z hakownicy")
	return true


## Ta sama bitwa z Hajdukami: ten sam seed daje ten sam przebieg, a Hajducy dochodzą do zwarcia.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	var melee: Array[bool] = []
	for attempt in 2:
		var b := _battle([[U.HAJDUK, 6], [U.PIKEMAN, 3]], [[U.ARCHER, 4], [U.SPEARMAN, 3]])
		winners.append(b.run())
		sums.append(b.checksum())
		var all_charged := true
		for f in b.fighters:
			if f.unit == U.HAJDUK and f.hp < UnitTypes.hp(U.HAJDUK) and not f.charged:
				all_charged = false
		melee.append(all_charged)
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	assert_true(melee[0], "Hajducy w walce zużyli salwę")
	return true


func test_icon_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	var pixels := 0
	var purple := false
	for row: String in PixelIcons.UNITS[U.HAJDUK]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
			pixels += 0 if ch == "." else 1
			purple = purple or (ch != "." and PixelIcons.LEGEND[ch] == Palette.AGE_V_ACCENT)
	assert_true(pixels >= 8, "ikona ma treść")
	assert_true(purple, "fiolet epoki V")
	for other in UnitTypes.count():
		if other != U.HAJDUK:
			assert_true(PixelIcons.UNITS[U.HAJDUK] != PixelIcons.UNITS[other], "własna ikona")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.HAJDUK]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(UnitTypes.ROLES[U.HAJDUK].contains("Puklerznika"), "opis mówi o ewolucji")
	return true


## Serwer zna Hajduka (migracja *_hajduk.sql): tabele, Kwatery, epoka V z A56, siła, bez uprawnień klienta.
func test_server_migration_knows_hajduk() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 40 rodzajów w tej migracji; od #962 (Gwardzista) najnowsze tabele są w *_guardsman.sql
	const N := 40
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
	assert_true(sql.contains("[4, \"A56\", %d]]" % K.BARRACKS), "reguła Hajduka: epoka V, A56, Kwatery")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 1, \"%d\": 5, \"%d\": 1}]" % [G.SWORD, G.ARQUEBUS, G.BULLET, G.POWDER]),
			"towary Hajduka")
	assert_true(sql.contains("[0, 0, 19, 0]]"), "19 żywności")
	assert_true(sql.contains("between 0 and %d" % (N - 1)), "siła obrony zna Hajduka")
	var power := str(Strength.unit_powers().slice(0, N))
	var garrison := str(Strength.unit_powers(BattleConfig.GARRISON_HP_PERCENT).slice(0, N))
	assert_true(sql.contains("UNIT_POWER = " + power) and sql.contains("array" + power), "siła jednostek")
	assert_true(sql.contains("GARRISON_UNIT_POWER = " + garrison) and sql.contains("array" + garrison), "siła w garnizonie")
	var speed := str(RecruitmentConfig.TRAINING_SPEED_PERCENT)
	assert_true(sql.contains("(array%s)[least(greatest(p_level, 1), %d)]" % [speed, Ages.MAX_TOTAL_LEVEL]),
			"tempo szkolenia do poziomu 25")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
