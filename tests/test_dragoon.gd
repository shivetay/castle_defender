extends TestCase
## Dragon (#1255, ADR 0206): szybka jednostka epoki V ze Stajni po A27 Pistolet kołowy. Dojeżdża jak konnica, a przy
## pierwszym strzale zsiada na stałe (BattleConfig.DISMOUNT_UNITS): pieszo idzie z szybkością DISMOUNTED_SPEED, bez
## premii A7, drzewce nie biją go ×2, a odznaka oddziału pokazuje pieszego. Płaci muszkietem. Serwer zna te same liczby
## i bramkę wersji symulacji (migracja `*_dragoon.sql`). Ten sam seed daje tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270516100000_dragoon.sql"
const PGTAP := "res://supabase/tests/database/dragoon_test.sql"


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


func _battle(attackers: Array, defenders: Array, seed_value: int = 1) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _side(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Kratka c, od której `cells` kratek w prawo to wolny ląd.
func _open_row(b: Battle, cells: int) -> Vector2i:
	for y in range(4, 60):
		for x in range(2, 62 - cells):
			var ok := true
			for dx in range(0, cells + 1):
				ok = ok and b._free_ground(Vector2i(x + dx, y))
			if ok:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func test_stats_costs_and_stable() -> bool:
	var d := U.DRAGOON
	assert_eq(d, 55, "jednostka 55, na końcu listy (serwer liczy po numerach)")
	assert_eq(UnitTypes.unit_name(d), "Dragon", "nazwa")
	assert_eq(UnitTypes.unit_class(d), C.FAST, "klasa szybka w danych (ADR 0206)")
	assert_eq(UnitTypes.age(d), 4, "epoka V")
	assert_eq(UnitTypes.required_tech(d), "A27", "po A27 Pistolet kołowy")
	assert_eq(UnitTypes.building(d), K.STABLE, "szkoli go Stajnia")
	assert_eq([UnitTypes.hp(d), UnitTypes.attack(d), UnitTypes.attack_range(d), UnitTypes.speed(d)], [110, 22, 5, 5],
			"110 HP, atak 22, zasięg 5, szybkość 5 z notatki Jednostki")
	assert_true(UnitTypes.attack_range(d) >= BattleConfig.RANGED_MIN_RANGE, "muszkiet z 5 kratek to strzał")
	assert_eq(UnitTypes.resource_cost(d), {R.FOOD: 22}, "22 żywności")
	assert_eq(UnitTypes.goods_cost(d, 4), {G.HORSE: 1, G.SADDLE: 1, G.MUSKET: 1, G.BULLET: 10, G.POWDER: 2},
			"koń, siodło, muszkiet, kule i proch")
	assert_eq([UnitTypes.upkeep(d), UnitTypes.carry(d), RecruitmentConfig.TRAIN_TIME_S[d]], [4, 10, 100],
			"utrzymanie 4/h i udźwig 10 jak konnica, szkolenie 100 s")
	assert_true(UnitTypes.in_attack(d) and UnitTypes.in_defense(d), "atakuje i broni")
	assert_eq([UnitTypes.successor(d), UnitTypes.predecessor(d)], [-1, -1], "nie jest ewolucją")
	var list := RecruitPanel.units_for(K.STABLE)
	assert_eq(list.slice(-2), [U.DRAGOON, U.UHLAN] as Array[int], "na końcu listy Stajni, przed Ułanem (#1088)")
	assert_true(BattleConfig.WET_POWDER_UNITS.has(d), "proch moknie w zalanej fosie")
	assert_true(TechTree.effect("A27").contains("Dragon") and not TechTree.effect("A27").contains("wkrótce"),
			"A27 odblokowuje Dragona")
	return true


## Bez muszkietu nie ma rekrutacji; epoka IV i brak A27 blokują. Ten sam stan, ten sam wynik.
func test_recruit_only_in_age_five_with_goods() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
		var stable := grid.place_kind(_free_cell(grid, K.STABLE), K.STABLE, 1)
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		var rec := Recruitment.new()
		var research := _research(["A15", "A27"])
		goods.amounts[G.HORSE] = 2
		goods.amounts[G.SADDLE] = 2
		goods.amounts[G.BULLET] = 20
		goods.amounts[G.POWDER] = 4
		assert_eq(rec.start(U.DRAGOON, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "bez muszkietu nie")
		goods.amounts[G.MUSKET] = 1
		assert_eq(rec.availability(U.DRAGOON, grid, research, 3), Recruitment.Result.WRONG_AGE, "w epoce IV jeszcze nie")
		assert_eq(rec.availability(U.DRAGOON, grid, _research(["A15"]), 4), Recruitment.Result.NEEDS_TECH, "bez A27 nie")
		assert_eq(rec.start(U.DRAGOON, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.OK, "z kompletem towarów")
		assert_eq([goods.amounts[G.HORSE], goods.amounts[G.SADDLE], goods.amounts[G.MUSKET], goods.amounts[G.BULLET],
				goods.amounts[G.POWDER]], [1, 1, 0, 10, 2], "zeszły koń, siodło, muszkiet, 10 kul i 2 prochu")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Zsiadanie: konno szybkość 5, po pierwszym strzale na stałe pieszo, wolniej i bez ×2 od drzewców.
func test_dismounts_at_first_shot() -> bool:
	assert_eq(BattleConfig.DISMOUNT_UNITS, [U.DRAGOON] as Array[int], "zsiada tylko Dragon")
	assert_eq(BattleConfig.DISMOUNTED_SPEED, UnitTypes.speed(U.MUSKETEER), "pieszo jak Muszkieter")
	var b := _battle([[U.DRAGOON, 1]], [[U.PIKEMAN, 1]])
	var d := _side(b, SIDE.ATTACKER)[0]
	var pike := _side(b, SIDE.DEFENDER)[0]
	d.hp = 10000
	pike.hp = 10000
	var c := _open_row(b, 6)
	assert_true(c.x >= 0, "jest wolny teren")
	_put(d, c)
	_put(pike, c + Vector2i(4, 0))
	pike.stun = 100000  # stoi w miejscu
	var mounted_step := b._base_step(d)
	var mounted_hit := b.unit_damage(pike, d)
	assert_true(not d.dismounted and b._mounted(d), "na starcie konno")
	assert_eq(mounted_step, UnitTypes.speed(U.DRAGOON) * BattleConfig.SPEED_SUB_PER_TICK, "konno szybkość 5")
	d.cooldown = 0
	b.step()
	assert_true(pike.hp < 10000, "strzał z 4 kratek")
	assert_true(d.dismounted and not b._mounted(d), "po pierwszym strzale pieszo")
	assert_eq(b._base_step(d), BattleConfig.DISMOUNTED_SPEED * BattleConfig.SPEED_SUB_PER_TICK, "pieszo szybkość 2")
	assert_eq(b.unit_damage(pike, d) * UnitTypes.ANTI_CAVALRY_PERCENT / 100, mounted_hit,
			"drzewce bez ×2 przeciw pieszemu")
	for i in 3 * BattleConfig.TICK_HZ:
		b.step()
	assert_true(d.dismounted, "zostaje pieszo do końca bitwy")
	var view := b.squads_view(SIDE.ATTACKER)
	assert_true(bool(view[0]["dismounted"]), "odznaka oddziału pokazuje pieszego")
	assert_true(not bool(b.squads_view(SIDE.DEFENDER)[0]["dismounted"]), "inne oddziały konno albo pieszo jak zawsze")
	return true


## Zwykła konnica nie zsiada; A7 przyspiesza tylko konnego.
func test_other_cavalry_stays_mounted() -> bool:
	var b := _battle([[U.REITER, 1], [U.DRAGOON, 1]], [[U.AXE_WARRIOR, 1]])
	var r := _side(b, SIDE.ATTACKER)[0]
	var d := _side(b, SIDE.ATTACKER)[1]
	b._dismount(r)
	assert_true(not r.dismounted, "Rajtar nie zsiada")
	b._dismount(d)
	assert_true(d.dismounted, "Dragon zsiada")
	b.techs[SIDE.ATTACKER] = {"A7": true}
	assert_eq(b._base_step(d), BattleConfig.DISMOUNTED_SPEED * BattleConfig.SPEED_SUB_PER_TICK, "pieszy bez premii A7")
	return true


## Pieszy Dragon to dla pułapek, doktryny Rycerskiej i wieży piechota (review #1298); strzał w budynek też zsiada.
func test_on_foot_is_not_cavalry() -> bool:
	var b := _battle([[U.DRAGOON, 1], [U.REITER, 1]], [[U.AXE_WARRIOR, 1]])
	var d := _side(b, SIDE.ATTACKER)[0]
	var r := _side(b, SIDE.ATTACKER)[1]
	b.stakes[d.cell()] = 1
	b.doctrines[SIDE.ATTACKER] = CastleDoctrine.Doctrine.KNIGHTLY
	b.tower_priority = DefensePlan.TowerPriority.CAVALRY
	assert_true(b._on_stakes(d) and b._knightly(d) and b._tower_prefers(d), "konno: Częstokół, Rycerska i wieża jak konnica")
	var s: Battle.Structure = null
	for st: Battle.Structure in b.structures.values():
		if st.hp > 0:
			s = st
			break
	assert_true(s != null, "jest budynek")
	var hp := s.hp
	d.cooldown = 0
	b._strike_structure(d, s)
	assert_true(s.hp < hp and d.dismounted, "strzał w budynek: zsiada")
	assert_true(not b._on_stakes(d), "pieszy: Częstokół nie rani")
	assert_true(not b._knightly(d), "pieszy: bez premii Rycerskiej")
	assert_true(not b._tower_prefers(d), "pieszy: wieża z priorytetem konnicy go nie woli")
	assert_true(b._knightly(r) and b._tower_prefers(r), "Rajtar dalej konnica")
	assert_true(b._mounted(r) and not b._mounted(d), "kolczatka spowalnia tylko konnych (`_mounted` w `_move_toward`)")
	return true


## Fale PvE epok V i VI: obok Rajtara jeden Dragon; serwer zna nowe liczby (`pve_endless_wave` w `*_dragoon.sql`).
func test_in_pve_waves() -> bool:
	var five := [[U.HAJDUK, 8], [U.MUSKETEER, 3], [U.GUARDSMAN, 3], [U.REITER, 1], [U.DRAGOON, 1]]
	assert_eq(PveWaves.AGE_BASES[4], five, "skład epoki V")
	assert_eq(PveWaves.AGE_BASES[5], five, "epoka VI jak V do czasu #1092")
	assert_true(PveWaves.scaled(16, PveWaves._last_step(4)) <= PveWaves.MAX_ENEMIES, "fala mieści się w pułapie")
	return true


## Ta sama bitwa z Dragonami po obu stronach: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle([[U.DRAGOON, 6], [U.REITER, 3], [U.MUSKETEER, 3]],
				[[U.PIKEMAN, 3], [U.GUARDSMAN, 2], [U.DRAGOON, 2]], 1255)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icons_and_texts() -> bool:
	var d := U.DRAGOON
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	for icon: Array in [PixelIcons.UNITS[d], PixelIcons.DISMOUNTED_DRAGOON]:
		var pixels := 0
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
				pixels += 0 if ch == "." else 1
		assert_true(pixels >= 8, "ikona ma treść")
	assert_true(PixelIcons.UNITS[d] != PixelIcons.DISMOUNTED_DRAGOON, "pieszy inny niż konny")
	for other: int in [U.MOUNTED_CROSSBOWMAN, U.HUSSAR, U.REITER, U.MUSKETEER]:
		assert_true(PixelIcons.UNITS[d] != PixelIcons.UNITS[other], "inna niż %s" % UnitTypes.unit_name(other))
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[d]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(UnitTypes.ROLES[d].contains("zsiada"), "opis mówi o zsiadaniu")
	return true


## Serwer: tabele jednostek z jednostką 55 i bramka wersji symulacji; pgTAP sprawdza resztę.
func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.DRAGOON_SIM_VERSION, 2900, "wydanie 0.29.0, jak Rajtar")
	assert_true(BattleConfig.DRAGOON_SIM_VERSION >= BattleConfig.REITER_SIM_VERSION, "nie starsza niż Rajtar")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("UNIT_COUNT = %d" % (U.DRAGOON + 1)), "liczba jednostek")
	assert_true(sql.contains("DRAGOON_SIM_VERSION = %d" % BattleConfig.DRAGOON_SIM_VERSION)
			and sql.contains("sim_version < %d" % BattleConfig.DRAGOON_SIM_VERSION), "bramka wersji symulacji")
	assert_true(sql.contains("[4, \"A27\", %d], [4, \"A27\", %d]]" % [K.STABLE, K.STABLE]), "reguła: epoka V, A27, Stajnia")
	assert_true(sql.contains("between 0 and %d" % U.DRAGOON), "siła obrony zna Dragona")
	assert_true(sql.contains("= %d) then" % U.DRAGOON), "wyzwalacz sprawdza jednostkę 55")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	assert_true(test.contains("unsupported_version") and test.contains("unit_locked") and test.contains("unit_age")
			and test.contains("unit_no_goods"), "pgTAP: wersja, technologia, epoka i towary")
	return true
