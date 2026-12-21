extends TestCase
## Rajtar (#965, ADR 0205): szybka jednostka epoki V ze Stajni po A27 Pistolet kołowy (wymaga A15). Pistolet z 2 kratek
## to walka wręcz, ale po każdym strzale w jednostkę Rajtar odjeżdża o 2 kratki od celu i nie walczy, aż dojedzie albo
## minie CARACOLE_RIDE_TICKS (karakol). Następca Strzelca konnego. Płaci pistoletami, nowym towarem Puszkarza od poziomu
## 21. Serwer zna te same liczby, A27, pistolet i bramkę wersji symulacji (migracja `*_reiter.sql`). Ten sam seed daje
## tę samą bitwę.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270515100000_reiter.sql"
const PGTAP := "res://supabase/tests/database/reiter_test.sql"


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


## Kratka c, od której `cells` kratek w prawo to wolny ląd (miejsce na karakol i cel).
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
	var r := U.REITER
	assert_eq(r, 54, "jednostka 54, na końcu listy (serwer liczy po numerach)")
	assert_eq(UnitTypes.unit_name(r), "Rajtar", "nazwa")
	assert_eq(UnitTypes.unit_class(r), C.FAST, "klasa szybka")
	assert_eq(UnitTypes.age(r), 4, "epoka V")
	assert_eq(UnitTypes.required_tech(r), "A27", "po A27 Pistolet kołowy")
	assert_eq(UnitTypes.building(r), K.STABLE, "szkoli go Stajnia")
	assert_eq([UnitTypes.hp(r), UnitTypes.attack(r), UnitTypes.attack_range(r), UnitTypes.speed(r)], [130, 20, 2, 5],
			"130 HP, atak 20, zasięg 2, szybkość 5 z notatki Jednostki")
	assert_true(UnitTypes.attack_range(r) < BattleConfig.RANGED_MIN_RANGE, "pistolet z 2 kratek to walka wręcz")
	assert_eq(UnitTypes.resource_cost(r), {R.FOOD: 22}, "22 żywności")
	assert_eq(UnitTypes.goods_cost(r, 4), {G.HORSE: 1, G.SADDLE: 1, G.PISTOL: 2, G.BULLET: 10, G.POWDER: 2},
			"koń, siodło, 2 pistolety, kule i proch")
	assert_eq([UnitTypes.upkeep(r), UnitTypes.carry(r), RecruitmentConfig.TRAIN_TIME_S[r]], [4, 10, 100],
			"utrzymanie 4/h i udźwig 10 jak konnica, szkolenie 100 s")
	assert_true(UnitTypes.in_attack(r) and UnitTypes.in_defense(r), "atakuje i broni")
	assert_true(not UnitTypes.is_legacy(r), "zwykła jednostka, nie dziedzictwo")
	assert_true(BattleConfig.WET_POWDER_UNITS.has(r), "proch moknie w zalanej fosie")
	assert_true(not BattleConfig.SLOW_RELOAD_UNITS.has(r), "dwa pistolety: zwykłe przeładowanie")
	return true


func test_tech_a27() -> bool:
	assert_true(TechTree.has("A27"), "A27 w drzewku")
	assert_eq(TechTree.tech_name("A27"), "Pistolet kołowy", "nazwa")
	assert_eq(TechTree.branch("A27"), TechTree.Branch.ATTACK, "gałąź Atak")
	assert_eq(TechTree.age("A27"), 4, "epoka V")
	assert_eq(TechTree.requires("A27"), ["A15"] as Array[String], "wymaga A15 Muszkiet")
	assert_true(not TechTree.is_key("A27") and not TechTree.is_doctrine("A27"), "zwykła technologia")
	assert_true(TechTree.effect("A27").contains("Rajtar") and TechTree.effect("A27").contains("Dragon"),
			"A27 odblokowuje Rajtara (od #1255 też Dragona)")
	assert_eq(ResearchConfig.tech_cost("A27")[R.GOLD], 0, "bez złota (ADR 0175)")
	return true


## Pistolet: nowy towar Puszkarza od poziomu 21, z 2 żelaza i drewna, przepis na końcu listy.
func test_pistol_from_gunsmith() -> bool:
	assert_eq(G.PISTOL, 47, "towar 47, na końcu listy (serwer liczy po numerach)")
	assert_eq(GoodsConfig.count(), 48, "48 towarów")
	assert_eq(GoodsConfig.NAMES[G.PISTOL], "Pistolet", "nazwa")
	var last: Array = GoodsConfig.RECIPES[GoodsConfig.RECIPES.size() - 1]
	assert_eq(last, ["gunsmith", 21, 1, {R.WOOD: 1}, {G.IRON: 2}, {G.PISTOL: 1}, {}],
			"Puszkarz od V.1: pistolet z 2 żelaza i drewna, na końcu (ułamki cykli po pozycji)")
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona dla każdego towaru")
	for other: int in [G.MUSKET, G.RIFLE, G.CARBINE, G.ARQUEBUS]:
		assert_true(PixelIcons.GOODS[G.PISTOL] != PixelIcons.GOODS[other], "ikona inna niż towar %d" % other)
	return true


## Ewolucja: Strzelec konny → Rajtar; Strzelec konny dalej do szkolenia, Rajtar zaraz za nim w Stajni.
func test_evolution_of_mounted_crossbowman() -> bool:
	assert_eq(UnitTypes.successor(U.MOUNTED_CROSSBOWMAN), U.REITER, "Strzelec konny → Rajtar")
	assert_eq(UnitTypes.predecessor(U.REITER), U.MOUNTED_CROSSBOWMAN, "Rajtar po Strzelcu konnym")
	assert_eq(UnitTypes.successor(U.REITER), -1, "Rajtar nie ma następcy")
	var list := RecruitPanel.units_for(K.STABLE)
	assert_eq(list.find(U.REITER), list.find(U.MOUNTED_CROSSBOWMAN) + 1, "Rajtar zaraz za Strzelcem konnym")
	return true


## Bez pistoletów nie ma rekrutacji; epoka IV i brak A27 blokują. Ten sam stan, ten sam wynik.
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
		var research := _research(["A53", "A15", "A27"])
		goods.amounts[G.HORSE] = 2
		goods.amounts[G.SADDLE] = 2
		goods.amounts[G.BULLET] = 20
		goods.amounts[G.POWDER] = 4
		goods.amounts[G.PISTOL] = 1
		assert_eq(rec.start(U.REITER, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.NO_GOODS, "z jednym pistoletem nie")
		goods.amounts[G.PISTOL] = 3
		assert_eq(rec.availability(U.REITER, grid, research, 3), Recruitment.Result.WRONG_AGE, "w epoce IV jeszcze nie")
		assert_eq(rec.availability(U.REITER, grid, _research(["A53", "A15"]), 4), Recruitment.Result.NEEDS_TECH,
				"bez A27 nie")
		assert_eq(rec.start(U.REITER, stable, Recruitment.NEW_SQUAD, grid, e, goods, research, 4, T0),
				Recruitment.Result.OK, "z kompletem towarów")
		assert_eq([goods.amounts[G.HORSE], goods.amounts[G.SADDLE], goods.amounts[G.PISTOL], goods.amounts[G.BULLET],
				goods.amounts[G.POWDER]], [1, 1, 1, 10, 2], "zeszły koń, siodło, 2 pistolety, 10 kul i 2 prochu")
		runs.append([rec.save_data(), goods.amounts.duplicate(), e.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	return true


## Karakol: strzał z 2 kratek, odjazd o 2 kratki od celu bez walki, potem powrót i kolejny strzał.
func test_caracole_rides_off_after_shot() -> bool:
	assert_true(BattleConfig.CARACOLE_UNITS.has(U.REITER), "Rajtar jeździ karakolem")
	assert_eq(BattleConfig.CARACOLE_RIDE_TICKS, 2 * BattleConfig.TICK_HZ, "odjazd najwyżej 2 s")
	var b := _battle([[U.REITER, 1]], [[U.AXE_WARRIOR, 1]])
	var r := _side(b, SIDE.ATTACKER)[0]
	var axe := _side(b, SIDE.DEFENDER)[0]
	r.hp = 10000
	axe.hp = 10000
	var c := _open_row(b, 6)
	assert_true(c.x >= 0, "jest wolny teren")
	_put(r, c + Vector2i(3, 0))
	_put(axe, c + Vector2i(5, 0))
	axe.stun = 100000  # stoi w miejscu
	r.cooldown = 0
	b.step()
	assert_true(axe.hp < 10000, "strzał z 2 kratek")
	assert_eq(b._jump_to.get(r.id), c + Vector2i(1, 0), "odjazd 2 kratki od celu")
	assert_eq(b._jump_ready[r.id], b.tick + BattleConfig.CARACOLE_RIDE_TICKS, "najwyżej 2 s w krokach symulacji")
	var hp := axe.hp
	var guard := 0
	while b._jump_to.has(r.id) and guard < 3 * BattleConfig.TICK_HZ:
		b.step()
		guard += 1
	assert_eq(axe.hp, hp, "w odjeździe nie strzela")
	assert_true(r.cell().x <= c.x + 2, "odjechał od celu")
	for i in 3 * BattleConfig.TICK_HZ:
		b.step()
	assert_true(axe.hp < hp, "wrócił i strzelił znowu")
	return true


## Na murze nie jeździ karakolem; zwykła konnica (Husarz) po ciosie zostaje przy celu.
func test_no_caracole_on_wall_or_for_other_cavalry() -> bool:
	var b := _battle([[U.HUSSAR, 1]], [[U.REITER, 1]])
	var h := _side(b, SIDE.ATTACKER)[0]
	var r := _side(b, SIDE.DEFENDER)[0]
	r.wall = 1  # obrońca na stanowisku
	b._caracole_turn(r, h)
	assert_true(not b._jump_to.has(r.id), "ze stanowiska nie odjeżdża")
	r.wall = 0
	b._caracole_turn(r, h)
	assert_true(b._jump_to.has(r.id) or b._jump_cell(r, h).x < 0, "poza murem odjeżdża, gdy ma dokąd")
	assert_true(not BattleConfig.CARACOLE_UNITS.has(U.HUSSAR) and not BattleConfig.CARACOLE_UNITS.has(U.MOUNTED_CROSSBOWMAN),
			"inna konnica bez karakolu")
	return true


## Z mokrym prochem (#1273) Rajtar bije kolbą i nie odjeżdża: karakol tylko po strzale (review #1297).
func test_no_caracole_with_wet_powder() -> bool:
	var b := _battle([[U.REITER, 1]], [[U.AXE_WARRIOR, 1]])
	var r := _side(b, SIDE.ATTACKER)[0]
	var axe := _side(b, SIDE.DEFENDER)[0]
	r.hp = 10000
	axe.hp = 10000
	var c := _open_row(b, 6)
	_put(r, c + Vector2i(3, 0))
	_put(axe, c + Vector2i(5, 0))
	r.wet = 100
	r.cooldown = 0
	b._strike_unit(r, axe)
	assert_true(axe.hp < 10000, "cios kolbą trafia")
	assert_true(not b._jump_to.has(r.id), "z mokrym prochem nie odjeżdża")
	r.wet = 0
	r.cooldown = 0
	b._strike_unit(r, axe)
	assert_true(b._jump_to.has(r.id) or b._jump_cell(r, axe).x < 0, "po strzale suchym prochem odjeżdża")
	return true


## Drzewce biją Rajtara ×2 jak każdą konnicę.
func test_polearms_counter() -> bool:
	assert_eq(UnitTypes.advantage_percent(U.PIKEMAN, U.REITER), UnitTypes.advantage_percent(U.PIKEMAN, U.KNIGHT),
			"Pikinier bije Rajtara jak Rycerza")
	return true


## Ta sama bitwa z Rajtarami po obu stronach, Pikinierami i Muszkieterami: ten sam seed daje ten sam przebieg.
func test_battle_is_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for attempt in 2:
		var b := _battle([[U.REITER, 6], [U.HAJDUK, 4], [U.MUSKETEER, 3]],
				[[U.PIKEMAN, 3], [U.GUARDSMAN, 2], [U.REITER, 2]], 965)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ta sama suma kontrolna")
	return true


func test_icon_and_texts() -> bool:
	var r := U.REITER
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	var pixels := 0
	for row: String in PixelIcons.UNITS[r]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
			pixels += 0 if ch == "." else 1
	assert_true(pixels >= 8, "ikona ma treść")
	for other: int in [U.RIDER, U.KNIGHT, U.MOUNTED_CROSSBOWMAN, U.HUSSAR, U.HARCOWNIK]:
		assert_true(PixelIcons.UNITS[r] != PixelIcons.UNITS[other], "inna niż %s" % UnitTypes.unit_name(other))
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[r]) <= 60, "krótka nazwa mieści się na kafelku")
	assert_true(UnitTypes.ROLES[r].contains("karakol"), "opis mówi o karakolu")
	return true


## Serwer: tabele jednostek z jednostką 54, towar 47 z przepisem, A27 w drzewku i bramka wersji symulacji; pgTAP
## sprawdza resztę.
func test_server_tables_and_version_gate() -> bool:
	assert_eq(BattleConfig.REITER_SIM_VERSION, 2900, "wydanie 0.29.0")
	assert_true(BattleConfig.REITER_SIM_VERSION >= BattleConfig.HUSSAR_SIM_VERSION, "nie starsza niż Husarz")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("UNIT_COUNT = 55"), "55 jednostek z Rajtarem (od #1255 najnowsze tabele w `*_dragoon.sql`)")
	assert_true(sql.contains("GOODS_COUNT = %d" % GoodsConfig.count()), "liczba towarów")
	assert_true(sql.contains("REITER_SIM_VERSION = %d" % BattleConfig.REITER_SIM_VERSION)
			and sql.contains("sim_version < %d" % BattleConfig.REITER_SIM_VERSION), "bramka wersji symulacji")
	assert_true(sql.contains("[4, \"A27\", %d]" % K.STABLE), "reguła: epoka V, A27, Stajnia")
	assert_true(sql.contains("\"A27\": [4, [\"A15\"]]"), "A27 w drzewku serwera")
	assert_true(sql.contains("between 0 and %d" % U.REITER), "siła obrony zna Rajtara")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	assert_true(test.contains("unsupported_version") and test.contains("unit_locked") and test.contains("research_age")
			and test.contains("goods_no_inputs"), "pgTAP: wersja, technologia, epoka i pistolet bez żelaza")
	return true
