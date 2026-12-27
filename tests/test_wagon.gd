extends TestCase
## Wóz taborowy (#235): logistyczna jednostka epoki I z Masztalni. Od #1377 (ADR 0245) dołącza się go do wyprawy licznikiem
## na Składzie wyprawy: podnosi capacity łupu, po wygranej wraca, a po przegranej przepada. Serwer liczy to sam
## (test pgTAP expedition_wagons_test.sql). Bitwy z Taborem niżej pilnują powtórek ataków starszej gry.

const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const RES := Recruitment.Result
const SPAWN := Vector2i(32, 60)


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _rich() -> Array:
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 1000
	var goods := Goods.new(T0)
	for good in GoodsConfig.count():
		goods.amounts[good] = 50
	return [e, goods]


func test_wagon_stats() -> bool:
	assert_eq(UnitTypes.unit_name(U.WAGON), "Wóz taborowy", "nazwa")
	assert_eq(UnitTypes.age(U.WAGON), 0, "epoka I")
	assert_eq(UnitTypes.required_tech(U.WAGON), "", "bez badań")
	assert_eq(UnitTypes.building(U.WAGON), K.STABLE, "szkoli się w Masztalni")
	assert_eq(UnitTypes.attack(U.WAGON), 0, "nie walczy")
	assert_eq(UnitTypes.hp(U.WAGON), 120, "120 HP")
	assert_eq(UnitTypes.speed(U.WAGON), 2, "wolny")
	assert_eq(UnitTypes.resource_cost(U.WAGON), {R.WOOD: 40}, "40 drewna")
	assert_eq(UnitTypes.goods_cost(U.WAGON), {G.HORSE: 1, G.HARNESS: 1}, "koń i uprząż")
	assert_eq(UnitTypes.carry(U.WAGON), 50, "unosi 50")
	assert_eq(UnitTypes.upkeep(U.WAGON), 4, "je jak koń (4 od ADR 0145)")
	assert_true(UnitTypes.carry(U.WAGON) > UnitTypes.carry(U.RIDER), "unosi więcej niż konnica")
	return true


## Bez Stajni nie da się zrekrutować Wozu; w Stajni za konia i uprząż tak.
func test_wagon_needs_stable() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 3)
	var barracks := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	var rich := _rich()
	var e: Economy = rich[0]
	var goods: Goods = rich[1]
	var rec := Recruitment.new()
	var r := Research.new()
	assert_eq(rec.availability(U.WAGON, grid, r, 0), RES.NO_BUILDING, "bez Masztalni nie")
	assert_eq(rec.start(U.WAGON, barracks, Recruitment.NEW_SQUAD, grid, e, goods, r, 0, T0), RES.NO_BUILDING,
			"nie w Kwaterach")
	var stable := grid.place_kind(_free_cell(grid, K.STABLE), K.STABLE, 1)
	assert_eq(rec.availability(U.WAGON, grid, r, 0), RES.OK, "ze Stajnią w epoce I bez badań")
	goods.amounts[G.HARNESS] = 0
	assert_eq(rec.start(U.WAGON, stable, Recruitment.NEW_SQUAD, grid, e, goods, r, 0, T0), RES.NO_GOODS, "bez uprzęży nie")
	goods.amounts[G.HARNESS] = 1
	var wood := e.amounts[R.WOOD]
	assert_eq(rec.start(U.WAGON, stable, Recruitment.NEW_SQUAD, grid, e, goods, r, 0, T0), RES.OK, "z koniem i uprzężą")
	assert_eq(goods.amounts[G.HORSE], 49, "koń zszedł")
	assert_eq(goods.amounts[G.HARNESS], 0, "uprząż zeszła")
	assert_eq(e.amounts[R.WOOD], wood - 40, "drewno zeszło")
	assert_eq(rec.update(T0 + RecruitmentConfig.train_ms(U.WAGON, 1)), [U.WAGON] as Array[int], "wyszkolony")
	return true


## Capacity liczy się z liczby dołączonych wozów (#1377), a nie z oddziału w armii.
func test_wagons_raise_loot_capacity() -> bool:
	var army := [[U.AXE_WARRIOR, 10]]
	assert_eq(BattleResult.wagon_capacity(2), 100, "2 × 50")
	assert_eq(BattleResult.wagon_capacity(-1), 0, "bez ujemnych")
	assert_eq(BattleResult.capacity_text(army, 2), "Łup 150 (+100)", "wszyscy, w nawiasie wozy")
	assert_eq(BattleResult.capacity_text(army, 0), "Łup 50", "bez wozów bez dopisku")
	assert_true(PixelFont.text_width(BattleResult.capacity_text([[U.AXE_WARRIOR, 10], [U.RIDER, 10]], RecruitmentConfig.MAX_WAGONS))
			+ AttackPanel.CARD_ICON_W <= AttackPanel.card_text_w(Hud.CORNER_INSET), "tekst mieści się na karcie")
	return true


func test_wagon_limit_grows_with_age() -> bool:
	var got: Array[int] = []
	for age in 6:
		got.append(RecruitmentConfig.wagon_limit(age))
	assert_eq(got, [5, 6, 7, 8, 9, 10] as Array[int], "5 w epoce I, 10 w VI")
	assert_eq(RecruitmentConfig.wagon_limit(9), RecruitmentConfig.MAX_WAGONS, "nie więcej niż 10")
	return true


## Wozy nie są oddziałem ataku ani manewrem w planie, ale dalej zajmują miejsca w armii.
func test_wagons_outside_squads() -> bool:
	assert_true(not UnitTypes.in_attack(U.WAGON) and not UnitTypes.in_defense(U.WAGON), "bez oddziału w ataku i obronie")
	assert_true(not UnitTypes.is_support(U.WAGON), "w limicie armii")
	assert_true(UnitTypes.in_attack(U.WAR_WAGON), "Wóz wojenny dalej walczy w oddziale")
	var rec := Recruitment.new()
	rec.add_squad(U.SPEARMAN, 4)
	rec.add_squad(U.WAGON, 3)
	assert_eq(rec.attack_squads(), [[U.SPEARMAN, 4]], "nie ma ich w ataku")
	assert_eq(rec.army_size(), 7, "zajmują miejsca")
	assert_true(not AttackPanel.pick_list(-1).has(M.CONVOY) and not AttackPanel.pick_list(U.SPEARMAN).has(M.CONVOY),
			"Taboru nie da się wybrać")
	assert_true(PixelFont.text_width(UnitTypes.ROLES[U.WAGON]) <= 296 * 2, "opis roli w 2 liniach")
	return true


## Przegrana zabiera tyle wozów, ile pojechało, z oddziałów po kolei; reszta zostaje w zamku.
func test_lose_wagons() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.WAGON, 3)
	rec.add_squad(U.SPEARMAN, 5)
	var b := rec.add_squad(U.WAGON, 4)
	rec.lose_wagons(5, false, "", T0)
	assert_eq([rec.army_of(U.WAGON), rec.army_of(U.SPEARMAN), rec.held.size()], [2, 5, 0], "bez serwera odejmuje telefon")
	rec = Recruitment.new()
	a = rec.add_squad(U.WAGON, 3)
	b = rec.add_squad(U.WAGON, 4)
	rec.lose_wagons(5, true, "atak", T0)
	assert_eq([rec.army_of(U.WAGON), rec.held_for(a), rec.held_for(b)], [2, 3, 2], "strata czeka na rozliczenie")
	rec.settle_losses([["atak", a, 3], ["atak", b, 2]])
	assert_eq([rec.army_of(U.WAGON), rec.held_for(a), rec.held_for(b)], [2, 0, 0], "rozliczenie nie odejmuje drugi raz")
	return true


func test_start_request_field() -> bool:
	var army := [[U.SPEARMAN, 3]]
	assert_eq(AttackStart.request_player("x", army, 0, "", [], false, 4).get("wagons"), 4, "gracz")
	assert_eq(AttackStart.request_bot(1, army, null, -1, 0, [], false, 4).get("wagons"), 4, "bot")
	assert_true(not AttackStart.request_player("x", army).has("wagons") and not AttackStart.request_bot(1, army).has("wagons"),
			"bez wozów bez pola (starszy serwer)")
	assert_true(AttackStart.stops_bot_battle(AttackStart.WAGONS_NOT_OWNED), "odmowa nie puszcza lokalnej bitwy")
	assert_true(PixelFont.text_width(AttackStart.error_message(AttackStart.WAGONS_NOT_OWNED)) <= Hud.MESSAGE_MAX_WIDTH,
			"komunikat mieści się w pasku")
	return true


## Licznik na Składzie wyprawy: do limitu epoki, do liczby wozów w zamku i do wolnych miejsc; każde wejście od zera.
func test_picker_counter() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.SPEARMAN, 5)
	rec.add_squad(U.WAGON, 8)
	var got: Array = []
	var p := ArmyPicker.new()
	p.confirmed.connect(func(_w: Array, _t: bool, n: int) -> void: got.append(n))
	p.open(rec, rec.attack_ids(), [[a]], [2, 30, 100] as Array[int], -1, 0, 8, 5)
	assert_eq(p.wagons, 0, "na początku bez wozów")
	p._activate(ArmyPicker.Target.LESS_WAGONS)
	assert_eq(p.wagons, 0, "nie poniżej zera")
	for i in 7:
		p._activate(ArmyPicker.Target.MORE_WAGONS)
	assert_eq(p.wagons, 5, "limit epoki")
	assert_eq(ArmyPicker.totals(rec, p.waves, p.wagons)[1], 10, "wozy zajmują miejsca")
	assert_eq(p.loot_text(), "Łup 275 (+250)", "szacowany łup")
	p._activate(ArmyPicker.Target.LESS_WAGONS)
	p._activate(ArmyPicker.Target.NEXT)
	p.open(rec, rec.attack_ids(), [[a]], [2, 30, 100] as Array[int], -1, 0, 2, 5)
	for i in 4:
		p._activate(ArmyPicker.Target.MORE_WAGONS)
	assert_eq(p.wagons, 2, "nie więcej, niż stoi w zamku")
	p.open(rec, rec.attack_ids(), [[a]], [2, 6, 100] as Array[int], -1, 0, 8, 5)
	assert_eq([p.add_wagon(), p.wagons], ["", 1], "ostatnie wolne miejsce")
	assert_true(not p.add_wagon().is_empty() and p.wagons == 1, "ponad miejsca nie")
	p._activate(ArmyPicker.Target.NEXT)
	assert_eq(got, [4, 1], "liczba idzie z zatwierdzeniem")
	p.free()
	return true


## Wiersz wozów z namiotem i machinami mieści się w panelu, a przyciski mają co najmniej 12×12 px.
func test_picker_row_layout() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := 320.0 - Hud.CORNER_INSET
	var row := ArmyPicker.wagon_rect(view, left, right, 2)
	assert_true(ArmyPicker.panel_rect(view, left, right).grow(-PixelUi.PANEL_BORDER).encloses(row), "wiersz w panelu")
	assert_true(not row.intersects(ArmyPicker.tent_rect(view, left, right)), "nad namiotem")
	assert_true(not row.intersects(ArmyPicker.unpaid_rect(view, left, right, true)), "nad machinami")
	var fit := ArmyPicker.rows_fit(view, 3)
	assert_true(fit >= 2, "zostają co najmniej 2 rzędy oddziałów, jest %d" % fit)
	assert_true(not ArmyPicker.tile_rect(left, right, fit * ArmyPicker.COLS - 1).intersects(row), "kafelki nad wierszem")
	assert_true(not ArmyPicker.down_rect(view, right, 3).intersects(row), "strzałka nad wierszem")
	var less := ArmyPicker.less_rect(row)
	var more := ArmyPicker.more_rect(row)
	for r: Rect2 in [less, more]:
		assert_true(row.encloses(r) and r.size.x >= 12 and r.size.y >= 12, "cel dotyku w wierszu")
	assert_eq(ArmyPicker.target_at(less.get_center(), view, left, right, 1, 1, 2, true, 5, false, true),
			ArmyPicker.Target.LESS_WAGONS, "minus")
	assert_eq(ArmyPicker.target_at(more.get_center(), view, left, right, 1, 1, 2, true, 5, false, true),
			ArmyPicker.Target.MORE_WAGONS, "plus")
	assert_true(PixelFont.text_width("10/10") <= ArmyPicker.WAGON_COUNT_W, "licznik między przyciskami")
	assert_true(ArmyPicker.BADGE_X + PixelFont.text_width(ArmyPicker.WAGONS_LABEL) <= ArmyPicker.WAGON_LESS_X, "nazwa przed minusem")
	var texts := PixelFont.text_width("Łup 9999 (+500)") + PixelFont.text_width(ArmyPicker.WAGONS_RISK) + 14
	assert_true(more.end.x + texts <= row.end.x, "łup i ostrzeżenie obok siebie")
	for hint: String in [ArmyPicker.WAGONS_LIMIT_HINT % 10, ArmyPicker.WAGONS_ALL_HINT, ArmyPicker.WAGONS_RISK_HINT]:
		assert_true(PixelFont.text_width(hint) <= Hud.MESSAGE_MAX_WIDTH, hint)
	return true


## Okno wyniku: los wozów w jednym wierszu z namiotem, więc okno nie rośnie.
func test_result_row() -> bool:
	var r := BattleResult.new()
	r.won = true
	var none: Array[int] = [0, 0, 0, 0]
	assert_true(ResultPanel.lines(r, none, 10, "Odblokowany", false, "Zwiad", 3, 5, 10, true, 10).size() <= ResultPanel.MAX_LINES,
			"komplet wierszy się mieści")
	assert_true(_has_line(ResultPanel.lines(r, none, 0, "", false, "", 0, 0, 0, false, 4), ResultPanel.WAGONS_BACK % 4), "wróciły")
	r.won = false
	assert_true(_has_line(ResultPanel.lines(r, none, 0, "", false, "", 0, 0, 0, false, 4), ResultPanel.WAGONS_LOST % 4), "przepadły")
	return true


func _has_line(rows: Array, text: String) -> bool:
	return rows.any(func(row: Array) -> bool: return ResultPanel.line_text(row).contains(text))


## Zaległy wynik i wynik w weryfikacji pamiętają wozy; stary plik bez pola to wyprawa bez nich.
func test_files_keep_the_wagons() -> bool:
	var p := PendingFinish.new()
	p.body = AttackFinish.request("11111111-1111-4111-8111-111111111111", BattleResult.new(), 1, [2] as Array[int])
	p.wagons = 6
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	assert_eq(PendingFinish.from_dict(d).wagons, 6, "zaległy wynik")
	d["wagons"] = "zły"
	assert_eq(PendingFinish.from_dict(d).wagons, 0, "zły typ")
	d.erase("wagons")
	assert_true(not PendingFinish.from_dict(d).is_empty() and PendingFinish.from_dict(d).wagons == 0, "stary plik")
	var w := VerifyWait.new()
	w.add(p.body, false, -1, 3, 100, 1, false, 6)
	w.add_interrupted("22222222-2222-4222-8222-222222222222", true, 2, 100, false, 3)
	var back := VerifyWait.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())) as Dictionary)
	assert_eq(back.entries.map(func(e: VerifyWait.Entry) -> int: return e.wagons), [6, 3], "oba wpisy")
	return true


func _wagons(b: Battle) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.unit == U.WAGON:
			out.append(f)
	return out


func _battle(plan: AttackPlan, attackers: Array) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	var keep := grid.place(grid.manor_spot(64), K.KEEP, 1)
	var b := Battle.create_squads(grid, keep, attackers, [[U.PEASANT, 2]], SPAWN, 5)
	if plan != null:
		b.set_plan(plan)
	return b


## Bitwa: Wóz czeka WAGON_DELAY_S sekund, potem jedzie trasą i staje na jej końcu; nie walczy.
func test_wagon_in_battle() -> bool:
	var p := AttackPlan.new()
	p.add(1, M.FRONTAL)
	var o := p.add(2, M.CONVOY)
	var stop := SPAWN + Vector2i(-6, -2)
	o.waypoints.append(stop)
	var b := _battle(p, [[U.TRACKER, 1], [U.WAGON, 2]])
	var start: Array[Vector2i] = []
	for f in _wagons(b):
		start.append(f.cell())
	b.run(AttackPlan.WAGON_DELAY_S * BattleConfig.TICK_HZ - 1)
	var moved := false
	for i in _wagons(b).size():
		moved = moved or _wagons(b)[i].cell() != start[i]
	assert_true(not moved, "przed opóźnieniem Wóz stoi")
	b.run(AttackPlan.WAGON_DELAY_S * BattleConfig.TICK_HZ + 40 * BattleConfig.TICK_HZ)
	var route: Array = b._sq_route[Battle._squad_key(Battle.Side.ATTACKER, 2)]
	var goal: Vector2i = route[-1]
	for f in _wagons(b):
		assert_true(f.alive(), "Wóz cały")
		assert_true(absi(f.cell().x - goal.x) <= 2 and absi(f.cell().y - goal.y) <= 2, "Wóz na postoju")
		assert_eq(f.target, 0, "Wóz nie walczy")
	var again := _battle(p, [[U.TRACKER, 1], [U.WAGON, 2]])
	again.run(b.tick)
	assert_eq(again.checksum(), b.checksum(), "deterministycznie")
	return true


## Same wozy nie przedłużają bitwy: bez walczących atakujących atak się kończy od razu.
func test_only_wagons_end_the_battle() -> bool:
	var b := _battle(null, [[U.WAGON, 2]])
	b.run()
	assert_eq(b.winner, Battle.Winner.DEFENDER, "przegrana")
	assert_eq(b.end_reason, Battle.EndReason.ATTACKERS_ROUTED, "bez walczących")
	assert_true(b.tick < 5, "od razu, nie po limicie czasu")
	return true
