extends TestCase
## Harcownik (#817, ADR 0097, ADR 0113): jednostka dziedzictwa Sezonu 1, konny oszczepnik epoki I. Szkoli go Donżon
## bez badań, tylko po odblokowaniu (LegacyUnits). W bitwie wybiera cel jak strzelec, rzuca z 3 kratek także w biegu,
## odskakuje o 2 kratki od wroga do zwarcia (odnowienie 4 s), budynków nie bije, a bez wrogich jednostek stoi.
## W ataku najwyżej 1 oddział dziedzictwa, w obronie walczy tylko pierwszy. Serwer zna te same liczby
## (migracja `*_harcownik.sql`). Ten sam seed daje tę samą bitwę.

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
const MIGRATION := "res://supabase/migrations/20261222100000_harcownik.sql"
const PGTAP := "res://supabase/tests/database/harcownik_test.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek z Dworem i Donżonem; zwraca [siatka, id Donżonu].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	return [grid, keep]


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


## Kratka c, przy której 3 kratki w lewo i 1 w prawo to wolny ląd (miejsce na odskok).
func _open_row(b: Battle) -> Vector2i:
	for y in range(4, 60):
		for x in range(6, 58):
			var ok := true
			for dx in range(-3, 2):
				ok = ok and b._free_ground(Vector2i(x + dx, y))
			if ok:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func test_stats_costs_and_legacy() -> bool:
	var h := U.HARCOWNIK
	assert_eq(UnitTypes.unit_name(h), "Harcownik", "nazwa")
	assert_eq(UnitTypes.unit_class(h), C.FAST, "szybka")
	assert_eq(UnitTypes.age(h), 0, "epoka I")
	assert_eq(UnitTypes.building(h), K.KEEP, "Donżon (Kwatera weteranów)")
	assert_eq(UnitTypes.required_tech(h), "", "bez A7 i bez badań")
	assert_eq([UnitTypes.hp(h), UnitTypes.attack(h), UnitTypes.attack_range(h), UnitTypes.speed(h)], [60, 10, 3, 6],
			"60 HP, atak 10, zasięg 3, szybkość 6")
	assert_eq(UnitTypes.resource_cost(h), {R.FOOD: 15}, "15 żywności jak Jeździec, bez złota")
	assert_eq(UnitTypes.goods_cost(h), {G.HORSE: 1, G.SADDLE: 1, G.JAVELIN: 2}, "koń, siodło i 2 oszczepy")
	assert_eq([UnitTypes.upkeep(h), UnitTypes.carry(h), RecruitmentConfig.TRAIN_TIME_S[h]], [4, 10, 45],
			"utrzymanie 4/h (ADR 0145), udźwig 10, 45 s jak Jeździec")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S[h], RecruitmentConfig.TRAIN_TIME_S[U.RIDER], "szkolenie jak Jeździec")
	assert_eq([Strength.unit_power(h), Strength.unit_power(h, BattleConfig.GARRISON_HP_PERCENT)], [14, 15],
			"siła 14, w garnizonie 15")
	assert_true(UnitTypes.is_legacy(h), "jednostka dziedzictwa")
	assert_eq(UnitTypes.LEGACY, [U.HARCOWNIK] as Array[int], "jedyna jednostka dziedzictwa")
	assert_true(not UnitTypes.is_legacy(U.RIDER), "Jeździec nie")
	assert_eq(UnitTypes.MAX_LEGACY_SQUADS, 1, "najwyżej 1 oddział dziedzictwa")
	assert_true(UnitTypes.in_attack(h) and UnitTypes.in_defense(h), "atakuje i broni")
	assert_eq(UnitTypes.advantage_percent(U.SHIELDBEARER, h), UnitTypes.advantage_percent(U.SHIELDBEARER, U.RIDER),
			"przewagi klas bez zmian: ciężka bije go jak Jeźdźca")
	return true


func test_icon_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	var pixels := 0
	for row: String in PixelIcons.UNITS[U.HARCOWNIK]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
			pixels += 0 if ch == "." else 1
	assert_true(pixels >= 8, "ikona ma treść")
	for other: int in [U.RIDER, U.LANCER, U.SCOUT, U.KNIGHT, U.JAVELINEER]:
		assert_true(PixelIcons.UNITS[U.HARCOWNIK] != PixelIcons.UNITS[other], "inna niż %s" % UnitTypes.unit_name(other))
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.HARCOWNIK]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_eq(BattleEffects.missile_for(U.HARCOWNIK), BattleEffects.Missile.JAVELIN, "rzuca oszczepem")
	return true


## Bez odblokowania Donżon nie szkoli Harcownika i lista go nie pokazuje; po odblokowaniu tak, tylko w Donżonie.
func test_recruit_only_in_keep_when_unlocked() -> bool:
	var runs: Array = []
	for attempt in 2:
		var c := _castle()
		var grid: BuildGrid = c[0]
		var keep: int = c[1]
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		for g: int in [G.HORSE, G.SADDLE, G.JAVELIN]:
			goods.amounts[g] = 4
		var rec := Recruitment.new()
		assert_eq(Recruitment.buildings_for(U.HARCOWNIK, grid), [keep] as Array[int], "szkoli go Donżon")
		assert_eq(rec.availability(U.HARCOWNIK, grid, null, 0), Recruitment.Result.NOT_UNLOCKED, "bez odblokowania nie")
		assert_eq(rec.start(U.HARCOWNIK, keep, Recruitment.NEW_SQUAD, grid, e, goods, null, 0, T0),
				Recruitment.Result.NOT_UNLOCKED, "szkolenie odmówione")
		assert_true(not Recruitment.MESSAGES[Recruitment.Result.NOT_UNLOCKED].is_empty(), "komunikat odmowy")
		assert_true(not RecruitPanel.visible_units(-1, rec, grid, null, 0).has(U.HARCOWNIK), "bez odblokowania ukryty")
		assert_true(not RecruitPanel.trainable_units(K.KEEP, rec, grid, null, 0).has(U.HARCOWNIK), "Donżon bez listy")
		rec.legacy.unlock(U.HARCOWNIK, 3)
		assert_eq(rec.availability(U.HARCOWNIK, grid, null, 0), Recruitment.Result.OK, "po odblokowaniu w epoce I")
		assert_true(RecruitPanel.trainable_units(K.KEEP, rec, grid, null, 0).has(U.HARCOWNIK), "Donżon go szkoli")
		assert_eq(rec.start(U.HARCOWNIK, keep, Recruitment.NEW_SQUAD, grid, e, goods, null, 0, T0),
				Recruitment.Result.OK, "z kompletem towarów")
		assert_eq([goods.amounts[G.HORSE], goods.amounts[G.SADDLE], goods.amounts[G.JAVELIN]], [3, 3, 2],
				"zeszły koń, siodło i 2 oszczepy")
		assert_eq(e.amounts[R.FOOD], 985, "zeszło 15 żywności")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Gracz zachowuje najlepszy wariant ligi; zwykła jednostka się nie odblokowuje.
func test_legacy_units_keep_best_league() -> bool:
	var l := LegacyUnits.new()
	assert_true(not l.has(U.HARCOWNIK) and l.league(U.HARCOWNIK) == -1, "na start nic")
	l.unlock(U.HARCOWNIK, 3)
	l.unlock(U.HARCOWNIK, 5)
	l.unlock(U.HARCOWNIK, 4)
	assert_eq(l.league(U.HARCOWNIK), 5, "najlepsza liga zostaje")
	l.unlock(U.RIDER, 5)
	l.unlock(U.HARCOWNIK, -1)
	assert_eq(l.unlocked, {U.HARCOWNIK: 5}, "zwykła jednostka i zła liga nic nie zmieniają")
	return true


## Ta sama bitwa z Harcownikami po obu stronach: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle([[U.HARCOWNIK, 6], [U.AXE_WARRIOR, 4], [U.ARCHER, 3]],
				[[U.SPEARMAN, 3], [U.ARCHER, 3], [U.HARCOWNIK, 2]], 817)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


## Wróg do zwarcia na 1 kratce: odskok o 2 kratki od niego, z rzutem w biegu. Kolejny dopiero po 4 s.
func test_jump_back_and_cooldown() -> bool:
	var b := _battle([[U.HARCOWNIK, 1]], [[U.AXE_WARRIOR, 1]])
	var h := _side(b, SIDE.ATTACKER)[0]
	var axe := _side(b, SIDE.DEFENDER)[0]
	h.hp = 10000
	axe.hp = 10000
	var c := _open_row(b)
	assert_true(c.x >= 0, "jest wolny teren")
	_put(h, c)
	_put(axe, c + Vector2i(1, 0))
	b.step()
	var t0 := b.tick
	assert_true(b._jump_to.has(h.id), "odskok ruszył")
	assert_eq(b._jump_to.get(h.id), c + Vector2i(-2, 0), "2 kratki od wroga")
	assert_eq(b._jump_ready[h.id], t0 + BattleConfig.SKIRMISH_COOLDOWN_TICKS, "odnowienie 4 s w krokach symulacji")
	assert_eq(BattleConfig.SKIRMISH_COOLDOWN_TICKS, 4 * BattleConfig.TICK_HZ, "4 s")
	var hits_before := axe.hp
	while b._jump_to.has(h.id) and b.tick < t0 + BattleConfig.SKIRMISH_COOLDOWN_TICKS:
		_put(axe, Vector2i(c.x + 1, c.y))  # wróg stoi, Harcownik biegnie
		b.step()
	assert_true(h.cell().x <= c.x - 1, "odskoczył w lewo")
	assert_true(axe.hp < hits_before, "rzucał w biegu")
	# wróg znowu przy nim przed końcem odnowienia: bez nowego odskoku, walczy w miejscu
	var at := h.cell()
	_put(axe, at + Vector2i(1, 0))
	b.step()
	assert_true(not b._jump_to.has(h.id), "w odnowieniu nie odskakuje")
	while b.tick < t0 + BattleConfig.SKIRMISH_COOLDOWN_TICKS - 1:
		_put(axe, at + Vector2i(1, 0))
		_put(h, at)
		b.step()
		assert_true(not b._jump_to.has(h.id), "dalej w odnowieniu")
	_put(axe, at + Vector2i(1, 0))
	_put(h, at)
	b.step()
	assert_true(b._jump_to.has(h.id), "po 4 s odskakuje znowu")
	return true


## Strzelec (zasięg od 3) nie wywołuje odskoku.
func test_no_jump_from_ranged() -> bool:
	var b := _battle([[U.HARCOWNIK, 1]], [[U.ARCHER, 1]])
	var h := _side(b, SIDE.ATTACKER)[0]
	var archer := _side(b, SIDE.DEFENDER)[0]
	var c := _open_row(b)
	_put(h, c)
	_put(archer, c + Vector2i(1, 0))
	b.step()
	assert_true(not b._jump_to.has(h.id), "od łucznika nie odskakuje")
	return true


## Harcownik nie bije budynków, a gdy wrogich jednostek już nie ma, stoi w miejscu.
func test_no_buildings_and_stands_when_only_buildings_remain() -> bool:
	var b := _battle([[U.HARCOWNIK, 4]], [[U.AXE_WARRIOR, 1]])
	for f in _side(b, SIDE.DEFENDER):
		f.hp = 0
	var hp_before: Dictionary = {}
	for id: int in b.structures:
		hp_before[id] = b.structures[id].hp
	var start: Array = []
	for f in _side(b, SIDE.ATTACKER):
		start.append(Vector2i(f.x, f.y))
	for i in 300:
		b.step()
	var now: Array = []
	for f in _side(b, SIDE.ATTACKER):
		now.append(Vector2i(f.x, f.y))
		assert_eq(f.target, 0, "bez celu")
	assert_eq(now, start, "stoją w miejscu")
	for id: int in b.structures:
		assert_eq(b.structures[id].hp, hp_before[id], "budynek %d cały" % id)
	var h := _side(b, SIDE.ATTACKER)[0]
	var s: Battle.Structure = b.structures[b.objective]
	h.cooldown = 0
	b._strike_structure(h, s)
	assert_eq(s.hp, hp_before[b.objective], "uderzenie w budynek nic nie robi")
	assert_true(BattleConfig.NO_BUILDING_UNITS.has(U.HARCOWNIK), "na liście bez budynków")
	return true


## W ataku najwyżej 1 oddział dziedzictwa: plan i skład wyprawy nie dopuszczą drugiego.
func test_one_legacy_squad_in_attack() -> bool:
	var plan := AttackPlan.new()
	assert_true(plan.problem(2, 0, null, [U.HARCOWNIK, U.HARCOWNIK] as Array[int]).contains("dziedzictwa"),
			"dwa oddziały Harcowników: plan odrzucony")
	assert_eq(plan.problem(2, 0, null, [U.HARCOWNIK, U.AXE_WARRIOR] as Array[int]), "", "jeden przechodzi")
	var rec := Recruitment.new()
	var h1 := rec.add_squad(U.HARCOWNIK, 2)
	var h2 := rec.add_squad(U.HARCOWNIK, 2)
	var axe := rec.add_squad(U.AXE_WARRIOR, 2)
	var limits: Array[int] = [3, 100, 1000]
	assert_eq(AttackPick.waves_limit(rec, [[h1, h2] as Array[int], [] as Array[int]], limits), AttackPick.Limit.LEGACY,
			"skład wyprawy: dwa oddziały dziedzictwa")
	assert_eq(AttackPick.waves_limit(rec, [[h1] as Array[int], [h2] as Array[int]], limits), AttackPick.Limit.LEGACY,
			"także w dwóch falach")
	assert_true(not AttackPick.limit_message(AttackPick.Limit.LEGACY).is_empty(), "komunikat")
	var pick := AttackPick.new()
	var w := pick.resolve_waves(rec, [] as Array[int], limits)
	assert_eq(w[0], [h1, axe] as Array[int], "bez wyboru idzie tylko pierwszy oddział dziedzictwa")
	assert_eq(w[1], [] as Array[int], "drugi zostaje w zamku")
	return true


## W obronie walczy tylko pierwszy oddział dziedzictwa; drugi stoi i nie walczy.
func test_only_first_legacy_squad_defends() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 3]], [[U.HARCOWNIK, 2], [U.ARCHER, 1], [U.HARCOWNIK, 2]])
	assert_eq(b._idle_legacy, {3: true} as Dictionary[int, bool], "trzeci oddział (drugi Harcowników) stoi")
	var start: Array = []
	for f in _side(b, SIDE.DEFENDER):
		if f.squad == 3:
			start.append(Vector2i(f.x, f.y))
	for i in 600:
		b.step()
	var now: Array = []
	for f in _side(b, SIDE.DEFENDER):
		if f.squad == 3:
			now.append(Vector2i(f.x, f.y))
			assert_eq(f.target, 0, "bez celu")
	assert_eq(now, start, "drugi oddział dziedzictwa się nie rusza")
	var b2 := _battle([[U.AXE_WARRIOR, 3]], [[U.ARCHER, 1], [U.HARCOWNIK, 2]])
	assert_true(b2._idle_legacy.is_empty(), "jeden oddział dziedzictwa broni się normalnie")
	return true


func test_sim_version() -> bool:
	assert_eq(BattleConfig.HARCOWNIK_SIM_VERSION, 1200, "wydanie 0.12.0")
	assert_true(BattleConfig.HARCOWNIK_SIM_VERSION > AttackSide.SECOND_SIM_VERSION, "nowsza niż drugi start")
	return true


## Serwer zna Harcownika (migracja *_harcownik.sql): tabele, Donżon, siła, reguły dziedzictwa, bez uprawnień klienta.
func test_server_migration_knows_harcownik() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 39 rodzajów w tej migracji; od #961 (Hajduk) najnowsze tabele są w *_hajduk.sql
	const N := 39
	assert_true(sql.contains("UNIT_COUNT = %d" % N), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select %d $$" % N), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_862],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S]]:
		var first: Array = (pair[1] as Array).slice(0, N)
		assert_true(sql.contains("%s = %s" % [pair[0], str(first)]) and sql.contains("array%s" % str(first)),
				pair[0] as String)
	var classes: Array[int] = []
	for unit in N:
		classes.append(UnitTypes.unit_class(unit))
	assert_true(sql.contains("UNIT_CLASS = %s" % str(classes)) and sql.contains("array%s" % str(classes)), "klasy")
	assert_true(sql.contains("[0, \"\", %d]]" % K.KEEP), "reguła Harcownika: epoka I, bez badań, Donżon")
	assert_true(sql.contains("{\"%d\": 2, \"%d\": 1, \"%d\": 1}]" % [G.JAVELIN, G.SADDLE, G.HORSE]), "towary Harcownika")
	assert_true(sql.contains("[0, 0, 15, 0]]"), "15 żywności")
	assert_true(sql.contains("between 0 and %d" % (N - 1)), "siła obrony zna Harcownika")
	var power := str(Strength.unit_powers().slice(0, N))
	var garrison := str(Strength.unit_powers(BattleConfig.GARRISON_HP_PERCENT).slice(0, N))
	assert_true(sql.contains("UNIT_POWER = " + power) and sql.contains("array" + power), "siła jednostek")
	assert_true(sql.contains("GARRISON_UNIT_POWER = " + garrison) and sql.contains("array" + garrison), "siła w garnizonie")
	assert_true(sql.contains("LEGACY = %s" % str(UnitTypes.LEGACY)) and sql.contains("select array%s" % str(UnitTypes.LEGACY)),
			"jednostki dziedzictwa")
	assert_true(sql.contains("MAX_LEGACY_SQUADS = %d" % UnitTypes.MAX_LEGACY_SQUADS)
			and sql.contains("cardinality(v_units) > %d" % UnitTypes.MAX_LEGACY_SQUADS), "1 oddział dziedzictwa w ataku")
	assert_true(sql.contains("HARCOWNIK_SIM_VERSION = %d" % BattleConfig.HARCOWNIK_SIM_VERSION)
			and sql.contains("sim_version < %d" % BattleConfig.HARCOWNIK_SIM_VERSION), "bramka wersji symulacji")
	assert_true(sql.contains("'bad_army'") and sql.contains("'unsupported_version'") and sql.contains("'legacy_not_owned'"),
			"kody odmów")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
