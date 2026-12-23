extends TestCase
## Dobosz i bęben (#1091, ADR 0230): jednostka specjalna epoki VI z Kwater po A59 Bębny wojskowe (wymaga U8), bęben robi
## Rymarz od poziomu 26. W ataku Dobosz stoi w armii zaraz za swoim oddziałem, idzie przy nim i daje oddziałom w aurze
## 3 kratek +20% szybkości ataku i bieżącego morale. Nie walczy, nie zajmuje miejsca w limicie fali i nie broni zamku.

const MIGRATION := "res://supabase/migrations/20270610100000_drummer.sql"
const PGTAP := "res://supabase/tests/database/drummer_test.sql"
const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const C := RecruitmentConfig.UnitClass
const SIDE := Battle.Side
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)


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


func _battle(army: Array, seed_value: int = 1091, defenders: Array = []) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, army, defenders, SPAWN, seed_value)


## Pierwsza jednostka oddziału `squad` atakującego.
func _of(b: Battle, squad: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == SIDE.ATTACKER and f.squad == squad:
			return f
	return null


func _put(f: Battle.Fighter, cx: int, cy: int) -> void:
	f.x = cx * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = cy * BattleConfig.SUB + BattleConfig.SUB / 2


func _on_field(b: Battle) -> Array[int]:
	var out: Array[int] = []
	for f in b.fighters:
		if f.side == SIDE.ATTACKER and f.alive() and not out.has(f.squad):
			out.append(f.squad)
	out.sort()
	return out


func _kill(b: Battle, squad: int) -> void:
	for f in b.fighters:
		if f.side == SIDE.ATTACKER and f.squad == squad:
			f.hp = 0


func test_stats_costs_and_barracks() -> bool:
	var u := U.DRUMMER
	assert_eq(u, 62, "jednostka 62, na końcu listy (serwer liczy po numerach)")
	assert_eq([UnitTypes.unit_name(u), UnitTypes.unit_class(u), UnitTypes.age(u)], ["Dobosz", C.SPECIAL, 5], "specjalna epoki VI")
	assert_eq([UnitTypes.required_tech(u), UnitTypes.building(u)], ["A59", K.BARRACKS], "po A59, szkolą Kwatery")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.speed(u)], [40, 0, 3], "liczby z ustaleń")
	assert_eq([UnitTypes.resource_cost(u), UnitTypes.goods_cost(u, 5)], [{R.FOOD: 15}, {G.DRUM: 1}], "15 żywności i bęben")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [2, 5, 100],
			"utrzymanie, udźwig i szkolenie")
	assert_true(UnitTypes.in_attack(u) and not UnitTypes.in_defense(u), "tylko w ataku")
	assert_true(not Battle.is_combatant(u), "sam nie przedłuża bitwy")
	return true


func test_tech_a59() -> bool:
	assert_eq([TechTree.tech_name("A59"), TechTree.branch("A59"), TechTree.age("A59")],
			["Bębny wojskowe", TechTree.Branch.ATTACK, 5], "Atak, epoka VI")
	assert_eq(TechTree.requires("A59"), ["U8"] as Array[String], "wymaga U8 Chorągwie")
	assert_eq(ResearchConfig.tech_cost("A59")[R.GOLD], 0, "bez złota (ADR 0175)")
	return true


## Bęben: 2 skóry i 2 drewna, Rymarz od poziomu 26.
func test_drum_recipe() -> bool:
	assert_eq(G.DRUM, 48, "towar 48, na końcu listy")
	assert_eq(GoodsConfig.NAMES[G.DRUM], "Bęben", "nazwa")
	var rows := GoodsConfig.RECIPES.filter(func(r: Array) -> bool: return (r[5] as Dictionary).has(G.DRUM))
	assert_eq(rows, [["saddler", 26, 2, {R.WOOD: 2}, {G.LEATHER: 2}, {G.DRUM: 1}, {}]], "jeden przepis u Rymarza")
	return true


## Każda z 6 epok ma jednostkę w każdej z 5 klas (notatka Klasy jednostek i produkcja).
func test_every_age_has_every_class() -> bool:
	for age in Ages.NAMES.size():
		for c: int in [C.LIGHT, C.HEAVY, C.RANGED, C.FAST, C.SPECIAL]:
			var found := range(UnitTypes.count()).any(func(u: int) -> bool:
				return UnitTypes.age(u) == age and UnitTypes.unit_class(u) == c)
			assert_true(found, "epoka %d, klasa %d" % [age + 1, c])
	return true


## Oddział Dobosza ma jedną sztukę, więc drugi Dobosz zakłada nowy oddział, a łączenia nie ma.
func test_recruit_one_per_squad() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var barracks := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 30)
	var e := Economy.new(T0)
	e.amounts[R.FOOD] = 1000
	var goods := Goods.new(T0)
	var rec := Recruitment.new()
	var ok := _research(["U8", "A59"])
	assert_eq(rec.start(U.DRUMMER, barracks, Recruitment.NEW_SQUAD, grid, e, goods, ok, 5, T0), Recruitment.Result.NO_GOODS, "bez bębna")
	goods.amounts[G.DRUM] = 3
	assert_eq(rec.availability(U.DRUMMER, grid, ok, 4), Recruitment.Result.WRONG_AGE, "w epoce V nie")
	assert_eq(rec.availability(U.DRUMMER, grid, _research(["U8"]), 5), Recruitment.Result.NEEDS_TECH, "bez A59 nie")
	assert_eq(rec.start(U.DRUMMER, barracks, Recruitment.NEW_SQUAD, grid, e, goods, ok, 5, T0), Recruitment.Result.OK, "szkoli się")
	assert_eq(rec.check(U.DRUMMER, barracks, rec.last_squad, grid, e, goods, ok, 5), Recruitment.Result.SQUAD_FULL, "oddział pełny")
	assert_eq(rec.default_squad(U.DRUMMER), Recruitment.NEW_SQUAD, "następny idzie do nowego oddziału")
	var army := Recruitment.new()
	army.add_squad(U.DRUMMER, 5)
	army.add_squad(U.DRUMMER, 1)
	assert_eq(army.squads.map(func(s: Recruitment.Squad) -> int: return s.count), [1, 1], "po jednym w oddziale")
	assert_true(not army.can_merge(U.DRUMMER), "nie ma czego łączyć")
	return true


## W aurze: 30 ticków między ciosami → 25 (+20% szybkości), morale 70 → 84. Machiny i oddział dalej niż 3 kratki bez zmian.
func test_aura_speed_and_morale() -> bool:
	var b := _battle([[U.FUSILIER, 1], [U.DRUMMER, 1], [U.GRENADIER, 1], [U.TWELVE_POUNDER, 1]])
	_put(_of(b, 2), 20, 20)
	_put(_of(b, 1), 23, 20)
	_put(_of(b, 3), 24, 20)
	_put(_of(b, 4), 20, 21)
	var plain := b.reload_of(_of(b, 3))
	b._drum_beat()
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), 84, "3 kratki: morale 70 → 84")
	assert_eq(b.squad_morale(SIDE.ATTACKER, 3), 70, "4 kratki: bez bębna")
	assert_eq(b.squad_morale(SIDE.ATTACKER, 4), 70, "działo bez bębna")
	_put(_of(b, 3), 21, 20)
	b._drum_beat()
	assert_eq(plain, 30, "Grenadier bije co sekundę")
	assert_eq(b.reload_of(_of(b, 3)), 25, "w aurze +20% szybkości ataku")
	b.morale[1] = 95
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), 100, "najwyżej 100")
	_of(b, 2).hp = 0
	b._drum_beat()
	assert_eq([b.squad_morale(SIDE.ATTACKER, 3), b.reload_of(_of(b, 3))], [70, 30], "po śmierci Dobosza aura znika")
	return true


func test_two_drums_do_not_stack() -> bool:
	var b := _battle([[U.FUSILIER, 1], [U.DRUMMER, 1], [U.GRENADIER, 1], [U.DRUMMER, 1]])
	for sq in [1, 2, 3, 4]:
		_put(_of(b, sq), 20 + sq % 2, 20)
	b._drum_beat()
	assert_eq([b.squad_morale(SIDE.ATTACKER, 1), b.squad_morale(SIDE.ATTACKER, 3)], [84, 84], "dwa bębny jak jeden")
	assert_eq(b.reload_of(_of(b, 3)), 25, "szybkość też")
	return true


## Morale 26 z bębnem to 31: oddział trzyma. Gdy zacznie uciekać poza aurą, bęben już go nie zawróci.
func test_drum_does_not_bring_back_fleeing() -> bool:
	var b := _battle([[U.FUSILIER, 1], [U.DRUMMER, 1]])
	var host := _of(b, 1)
	_put(_of(b, 2), 20, 20)
	_put(host, 21, 20)
	b._drum_beat()
	b.morale[1] = 26
	b._drum_beat()
	assert_true(not b.routed(host), "przy bębnie trzyma")
	_put(host, 30, 20)
	b._drum_beat()
	assert_true(b.routed(host), "bez bębna ucieka")
	_put(host, 21, 20)
	b._drum_beat()
	assert_true(b.routed(host), "bęben nie zawraca uciekających")
	return true


## Idzie za swoim oddziałem, a po jego śmierci za innym walczącym. Nikogo nie bije.
func test_follows_host_then_nearest() -> bool:
	var b := _battle([[U.FUSILIER, 3], [U.DRUMMER, 1], [U.GRENADIER, 3]])
	var d := _of(b, 2)
	for i in 240:
		b.step()
	var near := func(squad: int) -> bool:
		return b.fighters.any(func(f: Battle.Fighter) -> bool:
			return f.squad == squad and f.alive() and absi(f.cell().x - d.cell().x) <= 2 and absi(f.cell().y - d.cell().y) <= 2)
	assert_true(near.call(1), "stoi przy swoim oddziale")
	assert_eq(d.target, 0, "nie walczy")
	assert_eq(b._nearest_ally(d, 1, false).squad, 1, "idzie za oddziałem 1")
	_kill(b, 1)
	for i in 240:
		b.step()
	assert_true(near.call(3), "po śmierci oddziału dołącza do następnego")
	_kill(b, 3)
	b.step()
	assert_true(b.winner != Battle.Winner.NONE, "sam Dobosz nie przedłuża bitwy")
	return true


## Limit 2: oddziały 1 i 3 na polu z Doboszem 2, rezerwa 4 wchodzi z Doboszem 5, gdy zginie oddział 1.
func test_drummer_takes_no_wave_slot() -> bool:
	var b := _battle([[U.FUSILIER, 3], [U.DRUMMER, 1], [U.GRENADIER, 3], [U.FUSILIER, 3], [U.DRUMMER, 1]])
	assert_true(b.set_waves(3, 2), "2 oddziały i Dobosz, potem oddział i Dobosz")
	assert_eq(_on_field(b), [1, 2, 3], "Dobosz stoi obok 2 oddziałów")
	assert_eq(b.fielded(5), 3, "na polu 3 wpisy armii")
	b.step()
	_of(b, 2).hp = 0
	for i in BattleConfig.RESERVE_ENTRY_S * BattleConfig.TICK_HZ + 5:
		b.step()
	assert_true(not _on_field(b).has(4), "śmierć Dobosza nie zwalnia miejsca")
	_kill(b, 1)
	for i in BattleConfig.RESERVE_ENTRY_S * BattleConfig.TICK_HZ + 5:
		b.step()
	assert_true(_on_field(b).has(4) and _on_field(b).has(5), "rezerwa wchodzi razem z Doboszem")
	assert_eq(b.fielded(5), 5, "cała armia weszła")
	assert_eq(b._entries.size(), 0, "Dobosz nie zajął miejsca")
	return true


## Najwyżej 1 na oddział i 2 na falę, nigdy na początku fali. Do limitu epoki się nie liczy.
func test_army_order_rules() -> bool:
	var f := U.FUSILIER
	var d := U.DRUMMER
	var ok := func(units: Array[int], sizes: Array[int]) -> bool: return AttackPlan.drummers_ok(units, sizes)
	assert_true(ok.call([f, d, f, d] as Array[int], [4] as Array[int]), "dwóch przy dwóch oddziałach")
	assert_true(not ok.call([d, f] as Array[int], [2] as Array[int]), "na początku fali nie")
	assert_true(not ok.call([f, d, d] as Array[int], [3] as Array[int]), "dwóch przy jednym oddziale nie")
	assert_true(not ok.call([f, d, f, d, f, d] as Array[int], [6] as Array[int]), "trzech w fali nie")
	assert_true(ok.call([f, d, f, d, f, d] as Array[int], [4, 2] as Array[int]), "trzeci w drugiej fali")
	assert_true(not ok.call([U.RAM, d] as Array[int], [2] as Array[int]), "przy taranie nie")
	assert_true(not ok.call([f, f, d] as Array[int], [2, 1] as Array[int]), "przy oddziale innej fali nie")
	var ten: Array[int] = [f, d, f, d, f, f, f, f, f, f]
	assert_eq(AttackPlan.waves_from(10, 8, 10, null, ten), Vector2i(10, 8), "8 oddziałów i 2 Doboszów")
	assert_eq(AttackPlan.waves_from(10, 8, 10, null), Vector2i(-1, -1), "10 oddziałów to za dużo")
	assert_eq(AttackPlan.waves_from(null, null, 2, null, [d, f] as Array[int]), Vector2i(-1, -1), "zły skład bez fal")
	var plan := AttackPlan.new()
	plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	assert_eq(plan.problem(10, 5, null, ten), "", "plan z 8 oddziałami i 2 Doboszami jest poprawny")
	assert_true(not plan.problem(9, 5, null, [f, f, f, f, f, f, f, f, f] as Array[int]).is_empty(), "9 oddziałów dalej nie")
	return true


## Ten sam seed daje ten sam przebieg bitwy z Doboszami i rezerwą; bez Dobosza przebieg jest inny.
func test_battle_is_deterministic() -> bool:
	var runs: Array = []
	for with_drum: bool in [true, true, false]:
		var army := [[U.FUSILIER, 5], [U.DRUMMER, 1], [U.GRENADIER, 5], [U.VOLTIGEUR, 5]]
		if not with_drum:
			army.remove_at(1)
		var b := _battle(army, 1091, [[U.MUSKETEER, 4], [U.PIKEMAN, 4]])
		b.set_waves(3 if with_drum else 2, 2)
		runs.append([b.run(), b.checksum()])
	assert_eq(runs[0], runs[1], "ten sam zwycięzca i suma kontrolna")
	assert_true(runs[0] != runs[2], "bęben zmienia bitwę")
	return true


func test_icons_and_texts() -> bool:
	assert_eq([PixelIcons.UNITS.size(), UnitTypes.SHORT_NAMES.size(), UnitTypes.ROLES.size(), PixelIcons.GOODS.size()],
			[UnitTypes.count(), UnitTypes.count(), UnitTypes.count(), GoodsConfig.NAMES.size()], "ikony, krótkie nazwy i opisy")
	for icon: Array in [PixelIcons.UNITS[U.DRUMMER], PixelIcons.GOODS[G.DRUM]]:
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
	assert_true(PixelIcons.UNITS.count(PixelIcons.UNITS[U.DRUMMER]) == 1 and PixelIcons.GOODS.count(PixelIcons.GOODS[G.DRUM]) == 1,
			"ikony są niepowtarzalne")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.DRUMMER]) <= 60, "krótka nazwa mieści się na kafelku")
	return true


# --- Skład wyprawy i plan ataku --------------------------------------------------------------------

func _picker(rec: Recruitment, selected: Array, caps: Array[int]) -> ArmyPicker:
	var p := ArmyPicker.new()
	p.open(rec, rec.attack_ids(), selected, caps)
	return p


## Bęben na kafelku przydziela Dobosza zaraz za oddziałem; Dobosz nie ma kafelka ani miejsca w limicie fali.
func test_picker_assigns_drummer_to_squad() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 5)
	var b := rec.add_squad(U.AXE_WARRIOR, 5)
	var gun := rec.add_squad(U.BALLISTA, 1)
	var d := rec.add_squad(U.DRUMMER, 1)
	var p := _picker(rec, [[a, b]], [2, 60, 200] as Array[int])
	assert_true(p.has_drums() and not p.rows_order.has(d), "Dobosz bez kafelka")
	assert_true(p.can_drum(a) and not p.can_drum(gun), "machina i wolny oddział bez bębna")
	assert_eq(p.toggle_drum(a), "", "mieści się mimo pełnej fali")
	assert_eq(p.waves[0], [a, d, b], "zaraz za oddziałem")
	assert_eq([p.order_of(b), p.squads_in(p.waves[0] as Array)], [2, 2], "numer i licznik bez Dobosza")
	assert_eq(p.toggle_drum(b), Lang.t(ArmyPicker.NO_DRUMMER), "Dobosz jest jeden")
	assert_eq(p.toggle_drum(a), "", "drugie dotknięcie zabiera")
	assert_eq(p.waves[0], [a, b], "bez Dobosza")
	p.free()
	return true


## Dobosz idzie z oddziałem do innej fali i wypada razem z nim.
func test_picker_moves_drummer_with_squad() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 5)
	var b := rec.add_squad(U.AXE_WARRIOR, 5)
	var d := rec.add_squad(U.DRUMMER, 1)
	var p := _picker(rec, [[a, d, b]], [3, 60, 200] as Array[int])
	p.active = 1
	assert_eq(p.toggle(a), "", "do 2. fali")
	assert_eq([p.waves[0], p.waves[1]], [[b], [a, d]], "razem z Doboszem")
	p.toggle(a)
	assert_eq([p.waves[1], p.wave_of(d)], [[], -1], "oba wolne")
	p.free()
	return true


## Najwyżej 2 Doboszów w fali; w drugiej fali mogą iść następni.
func test_two_drummers_per_wave() -> bool:
	var rec := Recruitment.new()
	var men: Array[int] = []
	for i in 4:
		men.append(rec.add_squad(U.AXE_WARRIOR, 5))
	for i in 3:
		rec.add_squad(U.DRUMMER, 1)
	var p := _picker(rec, [[men[0], men[1], men[2]], [men[3]]], [3, 90, 300] as Array[int])
	assert_eq([p.toggle_drum(men[0]), p.toggle_drum(men[1])], ["", ""], "dwóch wchodzi")
	assert_eq(p.toggle_drum(men[2]), AttackPick.limit_message(AttackPick.Limit.DRUMMERS), "trzeci nie")
	p.active = 1
	assert_eq(p.toggle_drum(men[3]), "", "w 2. fali tak")
	p.free()
	return true


## Zapisany wybór: Dobosz sam nie dochodzi, a bez swojego oddziału zostaje w zamku i nie przechodzi na sąsiada.
func test_pick_keeps_drummer_with_its_squad() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 5)
	var b := rec.add_squad(U.AXE_WARRIOR, 4)
	var d := rec.add_squad(U.DRUMMER, 1)
	var limits: Array[int] = [5, 60, 200]
	var pick := AttackPick.new()
	assert_eq(pick.resolve_waves(rec, [], limits)[0], [a, b], "domyślny skład bez Dobosza")
	pick.choose([[a, b, d]], rec.attack_ids())
	pick = AttackPick.from_dict(pick.to_dict())
	assert_eq(pick.resolve_waves(rec, [], limits)[0], [a, b, d], "po zapisie dalej przy oddziale")
	assert_eq(pick.resolve_waves(rec, [b] as Array[int], limits)[0], [a], "oddział w garnizonie: Dobosz zostaje")
	pick.choose([[a, b]], [a, b] as Array[int])
	assert_true(not pick.resolve_waves(rec, [], limits).any(func(w: Array) -> bool: return w.has(d)), "nowy Dobosz nie jest rezerwą")
	return true


## Plan: Dobosz nie ma kafelka, numeru ani rozkazu, a przydzielenie go nie przesuwa rozkazów na inne oddziały.
func test_planner_skips_drummers() -> bool:
	var plan := AttackPlan.new()
	var planner := AttackPlanner.new()
	planner.textures = BuildingTextures.new()
	var bot := BotRoster.generate(0)
	planner.open(bot, plan, [[U.AXE_WARRIOR, 5], [U.SPEARMAN, 5]], [2] as Array[int], 5)
	plan.order_for(2).retreat_percent = 50
	plan.order_for(2).start = AttackPlan.Start.AFTER_SQUAD
	plan.order_for(2).start_value = 1
	plan = AttackPlan.from_dict(plan.to_dict())
	planner.selected = 2
	planner.open(bot, plan, [[U.AXE_WARRIOR, 5], [U.DRUMMER, 1], [U.SPEARMAN, 5]], [3] as Array[int], 5)
	var units := AttackPlan.units_of(planner.squads)
	assert_eq(planner.tile_squads(1), [1, 3] as Array[int], "kafelki bez Dobosza")
	assert_eq(planner.selected, 1, "wybrany jest oddział, nie Dobosz")
	assert_true(plan.order_for(2) == null, "Dobosz bez rozkazu")
	assert_eq([plan.order_for(3).retreat_percent, plan.order_for(3).start_value], [50, 1], "rozkaz został przy oddziale")
	assert_eq(AttackPlan.local_number(planner.waves, 3, units), 2, "numer bez Dobosza")
	assert_eq(plan.problem(3, 5, planner.research, units, planner.waves), "", "plan można wysłać")
	for i in 6:
		AttackPlanner.next_start(plan.order_for(1), 3, 1, units)
		assert_true(plan.order_for(1).start != AttackPlan.Start.AFTER_SQUAD or plan.order_for(1).start_value == 3, "nie czeka na Dobosza")
	plan = AttackPlan.from_dict(plan.to_dict())
	planner.open(bot, plan, [[U.AXE_WARRIOR, 5], [U.SPEARMAN, 5]], [2] as Array[int], 5)
	assert_eq(plan.order_for(2).retreat_percent, 50, "po zabraniu Dobosza rozkaz wraca na swoje miejsce")
	planner.free()
	return true


## Serwer: tabele z Doboszem i bębnem, A59 w drzewku, limity przydziału jak w grze i bramka wersji symulacji.
func test_server_tables_and_version_gate() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("UNIT_COUNT = 63") and sql.contains("as $$ select 63 $$"), "liczba jednostek")
	assert_true(sql.contains("[5, \"A59\", %d]]" % K.BARRACKS), "reguła: epoka VI, A59, Kwatery")
	assert_true(sql.contains("\"A59\": [5, [\"U8\"]]"), "A59 w drzewku serwera")
	assert_true(sql.contains("GOODS_COUNT = %d" % (G.DRUM + 1)), "liczba towarów")
	assert_true(sql.contains("[%d, 26, 2, {\"%d\": 1}]]" % [K.SADDLER, G.DRUM]), "przepis bębna na końcu")
	assert_eq(BattleConfig.DRUMMER_SIM_VERSION, 3000, "wydanie 0.30.0")
	assert_true(sql.contains("sim_version < %d" % BattleConfig.DRUMMER_SIM_VERSION), "bramka wersji symulacji")
	assert_true(sql.contains("v_drums > %d" % BattleConfig.MAX_WAVE_DRUMMERS), "najwyżej 2 na falę")
	assert_true(sql.contains("is not distinct from %d then" % U.DRUMMER), "serwer zna numer Dobosza w falach")
	var pieces := RecruitmentConfig.PIECE_UNITS.duplicate()
	pieces.sort()
	assert_true(sql.contains("array%s" % [str(pieces)]), "machiny, działa i wozy jak w grze")
	assert_true(sql.contains("attacker_front between 1 and %d)" % AttackPlan.MAX_WAVE_ENTRIES), "1. fala z Doboszami")
	assert_eq(AttackPlan.MAX_WAVE_ENTRIES, AttackPlan.MAX_SQUADS_BY_AGE[-1] + BattleConfig.MAX_WAVE_DRUMMERS, "wpisy fali")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains(" to public;"),
			"bez uprawnień dla klienta")
	var test := FileAccess.get_file_as_string(PGTAP)
	for word: String in ["unsupported_version", "unit_locked", "research_age", "goods_no_inputs", "army_not_owned"]:
		assert_true(test.contains(word), "pgTAP: %s" % word)
	return true
