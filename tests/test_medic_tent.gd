extends TestCase
## Szpital i namiot medyka epoki III (#642, ADR 0194). Szpital (U7, od poziomu 11) szkoli namiot medyka: jednostkę spoza
## armii, najwyżej 3 na zamek razem ze szkolonymi, bez miejsc w limicie armii. Namiot nie idzie do oddziałów ataku ani
## obrony i nie odchodzi z głodu.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const T0 := 1_000_000


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek epoki III ze Szpitalem i produkcją żywności, zapasy na `tents` namiotów.
func _castle(tents: int) -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 11)
	var hospital := grid.place_kind(_free_cell(grid, K.HOSPITAL), K.HOSPITAL, 11)
	grid.place_kind(_free_cell(grid, K.FARM), K.FARM, 11)
	var economy := Economy.new(T0)
	economy.amounts[R.WOOD] = 60 * tents
	economy.amounts[R.GOLD] = 25 * tents
	var goods := Goods.new(T0)
	goods.amounts[G.DRESSING] = 6 * tents
	goods.amounts[G.HERBS] = 4 * tents
	var research := Research.new()
	research.done["U7"] = true
	return {"grid": grid, "hospital": hospital, "economy": economy, "goods": goods, "research": research,
			"rec": Recruitment.new()}


func _train(c: Dictionary) -> Recruitment.Result:
	var rec := c["rec"] as Recruitment
	return rec.start(U.MEDIC_TENT, int(c["hospital"]), rec.default_squad(U.MEDIC_TENT), c["grid"] as BuildGrid,
			c["economy"] as Economy, c["goods"] as Goods, c["research"] as Research, 2, T0)


func test_tent_stats_and_costs() -> bool:
	var u := U.MEDIC_TENT
	assert_eq(u, 51, "jednostka 51, jak na serwerze")
	assert_eq(UnitTypes.unit_name(u), "Namiot medyka", "nazwa")
	assert_eq([UnitTypes.age(u), UnitTypes.building(u), UnitTypes.required_tech(u)], [2, K.HOSPITAL, "U7"], "Szpital, U7")
	assert_eq(UnitTypes.resource_cost(u), {R.WOOD: 60, R.GOLD: 25}, "60 drewna i 25 złota")
	assert_eq(UnitTypes.goods_cost(u, 2), {G.DRESSING: 6, G.HERBS: 4}, "6 opatrunków i 4 zioła")
	assert_eq([UnitTypes.upkeep(u), UnitTypes.carry(u), RecruitmentConfig.TRAIN_TIME_S[u]], [2, 0, 600],
			"utrzymanie, udźwig, 10 minut")
	assert_true(UnitTypes.is_support(u), "poza armią")
	assert_true(not UnitTypes.in_attack(u) and not UnitTypes.in_defense(u), "nie atakuje i nie broni")
	assert_eq(Strength.unit_power(u), 0, "bez siły")
	assert_true(not UnitTypes.is_support(U.BARBER_SURGEON), "Cyrulik jest w armii")
	return true


func test_hospital_and_tech() -> bool:
	assert_eq(K.HOSPITAL, 63, "rodzaj 63, jak na serwerze")
	assert_eq(BuildingTypes.NAMES[K.HOSPITAL], "Szpital", "nazwa")
	assert_eq(BuildingTypes.size_of(K.HOSPITAL), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.HOSPITAL), BuildingTypes.Category.MILITARY, "w Wojsku")
	assert_true(BuildingTypes.one_per_castle(K.HOSPITAL), "jeden na zamek")
	assert_eq([BuildConfig.start_level(K.HOSPITAL), BuildConfig.required_tech(K.HOSPITAL)], [11, "U7"], "III.1 po U7")
	assert_eq([TechTree.age("U7"), TechTree.requires("U7")], [2, ["U2", "U13"]], "U7 w epoce III po U2 i U13")
	assert_true(not TechTree.WOUNDED_PERCENT.has("U7"), "sam Szpital nie leczy (30% w #617)")
	var drawn: Dictionary[PackedByteArray, bool] = {}
	for level in range(11, 16):
		drawn[BuildingArt.make_image(K.HOSPITAL, level, BuildingTypes.State.INTACT).get_data()] = true
	assert_eq(drawn.size(), 5, "każdy poziom Szpitala inny")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.HOSPITAL]) <= 60, "napis mieści się na kafelku")
	return true


## Trzy namioty razem ze szkolonymi; czwarty odpada bez kosztu. Koszt schodzi także w złocie.
func test_at_most_three_tents() -> bool:
	var c := _castle(4)
	var rec := c["rec"] as Recruitment
	for i in 3:
		assert_eq(_train(c), Recruitment.Result.OK, "namiot %d" % (i + 1))
	var economy := c["economy"] as Economy
	assert_eq([economy.amounts[R.WOOD], economy.amounts[R.GOLD]], [60, 25], "zeszły trzy koszty")
	assert_eq(rec.squads_of(U.MEDIC_TENT).size(), 1, "jeden oddział namiotów")
	assert_eq(_train(c), Recruitment.Result.TENTS_FULL, "czwarty w szkoleniu odpada")
	rec.update(T0 + 24 * 3_600_000)
	assert_eq(rec.army_of(U.MEDIC_TENT), 3, "trzy wyszkolone")
	assert_eq(_train(c), Recruitment.Result.TENTS_FULL, "czwarty odpada")
	assert_eq([economy.amounts[R.WOOD], economy.amounts[R.GOLD]], [60, 25], "bez kosztu")
	assert_eq(Recruitment.MESSAGES.size(), Recruitment.Result.size(), "każdy wynik ma komunikat")
	return true


## Namiot stracony w ataku, którego serwer jeszcze nie odjął, dalej zajmuje miejsce w limicie (na serwerze wciąż stoi).
func test_lost_tent_counts_until_settled() -> bool:
	var c := _castle(1)
	var rec := c["rec"] as Recruitment
	var id := rec.add_squad(U.MEDIC_TENT, 3)
	assert_eq(rec.apply_losses_held("atak", [id] as Array[int], [2] as Array[int], T0), 1, "jeden przepadł")
	assert_eq(_train(c), Recruitment.Result.TENTS_FULL, "serwer ma jeszcze trzy")
	rec.settle_losses([["atak", id, 1]])
	assert_eq(rec.army_of(U.MEDIC_TENT), 2, "rozliczenie nie odejmuje drugi raz")
	assert_eq(_train(c), Recruitment.Result.OK, "teraz jest miejsce")
	return true


## Namiot nie zajmuje miejsc w armii, nie liczy się w ludziach, ale je.
func test_outside_the_army() -> bool:
	var c := _castle(1)
	var rec := c["rec"] as Recruitment
	var grid := c["grid"] as BuildGrid
	rec.add_squad(U.SPEARMAN, 4)
	var free := rec.free_army(grid)
	var men := rec.army_men()
	rec.add_squad(U.MEDIC_TENT, 2)
	assert_eq(_train(c), Recruitment.Result.OK, "trzeci w szkoleniu")
	assert_eq([rec.army_size(), rec.training_size(), rec.free_army(grid)], [4, 0, free], "miejsca w armii bez zmian")
	assert_eq([rec.army_men(), rec.training_men()], [men, 0], "ludzie bez zmian")
	assert_eq([rec.army_upkeep(), rec.upkeep_used()], [12, 14], "namioty jedzą, szkolony liczy się do limitu")
	assert_eq(rec.attack_squads(), [[U.SPEARMAN, 4]], "nie ma ich w ataku")
	assert_eq(rec.defense_squads(), [[U.SPEARMAN, 4]], "ani w obronie")
	return true


## Pełny limit armii nie blokuje namiotu.
func test_trains_with_full_army() -> bool:
	var c := _castle(1)
	var rec := c["rec"] as Recruitment
	var grid := c["grid"] as BuildGrid
	while rec.free_army(grid) > 0:
		rec.add_squad(U.TRACKER, 10)
	(c["grid"] as BuildGrid).place_kind(_free_cell(grid, K.FARM), K.FARM, 15)
	assert_eq(rec.check(U.MEDIC_TENT, int(c["hospital"]), Recruitment.NEW_SQUAD, grid, c["economy"] as Economy,
			c["goods"] as Goods, c["research"] as Research, 2), Recruitment.Result.OK, "namiot poza limitem armii")
	return true


## Głód zabiera żołnierzy, a nie namioty, nawet gdy namiot jest najmłodszym oddziałem.
func test_hunger_spares_tents() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var rec := Recruitment.new()
	while rec.army_upkeep() <= Recruitment.upkeep_limit(grid, Research.new()):
		rec.add_squad(U.SPEARMAN, 10)
	rec.add_squad(U.MEDIC_TENT, 1)
	var economy := Economy.new(T0)
	economy.starved_ms = 10 * RecruitmentConfig.DESERT_MS
	var gone := rec.starve(economy, grid, Research.new())
	assert_true(not gone.is_empty() and gone.count(U.SPEARMAN) == gone.size(), "odchodzą żołnierze")
	assert_eq(rec.army_of(U.MEDIC_TENT), 1, "namiot zostaje")
	return true


func test_training_panel() -> bool:
	assert_eq(RecruitPanel.units_for(K.HOSPITAL), [U.MEDIC_TENT] as Array[int], "Szpital szkoli namiot")
	var rec := Recruitment.new()
	rec.add_squad(U.MEDIC_TENT, 1)
	var text := RecruitPanel.support_text(rec, U.MEDIC_TENT)
	assert_eq(text, "Masz 1 z 3. Jeden jedzie z atakiem, poza limitem armii.", "tekst zamiast oddziałów")
	assert_true(PixelFont.text_width(text) <= 290, "mieści się w wierszu")
	assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[U.MEDIC_TENT]) <= 60, "krótka nazwa mieści się na kafelku")
	return true


## Procent rannych: namiot dodaje 15 punktów tylko po wygranym ataku. 10 poległych: z U2 wraca 1, z namiotem 2.
func test_healing_needs_a_win() -> bool:
	var bare := Research.new()
	var herbs := Research.new()
	herbs.done["U2"] = true
	assert_eq(herbs.attack_wounded_percent(true, true, null), 25, "U2 i namiot: 25%")
	assert_eq(herbs.attack_wounded_percent(true, false, null), 10, "przegrana: samo U2")
	assert_eq(herbs.attack_wounded_percent(false, true, null), 10, "bez namiotu: samo U2")
	assert_eq(bare.attack_wounded_percent(true, true, null), 15, "sam namiot")
	assert_eq(Recruitment.wounded_back(10, 25), 2, "10 poległych: 2 wraca")
	return true


func test_lose_tent() -> bool:
	var rec := Recruitment.new()
	rec.lose_tent(false, "", T0)
	assert_eq(rec.squads.size(), 0, "bez namiotu nic się nie dzieje")
	var id := rec.add_squad(U.MEDIC_TENT, 2)
	assert_eq(rec.battle_squads().size() + rec.battle_ids().size(), 0, "sam namiot to nie wojsko")
	rec.lose_tent(false, "", T0)
	assert_eq([rec.army_of(U.MEDIC_TENT), rec.held.size()], [1, 0], "bez serwera odejmuje telefon")
	rec.lose_tent(true, "atak", T0)
	assert_eq([rec.army_of(U.MEDIC_TENT), rec.held_for(id)], [0, 1], "z serwerem strata czeka na rozliczenie")
	assert_eq(rec.tent_squad(), 0, "nie ma już czego wysłać")
	var sent := Recruitment.server_data({"squads": [], "held": [["atak", id, U.MEDIC_TENT, 1, T0]]})
	assert_eq(sent["squads"], [[id, U.MEDIC_TENT, 1]], "serwer dostaje zamek z namiotem, który sam odejmie")
	rec.settle_losses([["atak", id, 1]])
	assert_eq(rec.held_for(id), 0, "rozliczone")
	return true


func test_start_request_field() -> bool:
	var army := [[U.SPEARMAN, 3]]
	assert_eq(AttackStart.request_player("x", army, 0, "", [], true).get("tent"), true, "gracz: samo tak")
	assert_eq(AttackStart.request_bot(1, army, null, -1, 0, [], true).get("tent"), true, "bot: samo tak")
	assert_true(not AttackStart.request_player("x", army).has("tent") and not AttackStart.request_bot(1, army).has("tent"),
			"bez namiotu bez pola (starszy serwer)")
	assert_true(AttackStart.stops_bot_battle(AttackStart.TENT_NOT_OWNED), "odmowa namiotu nie puszcza lokalnej bitwy")
	assert_true(PixelFont.text_width(AttackStart.error_message(AttackStart.TENT_NOT_OWNED)) <= Hud.MESSAGE_MAX_WIDTH,
			"komunikat mieści się w pasku")
	return true


func test_picker_row() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := 320.0 - Hud.CORNER_INSET
	var rec := Recruitment.new()
	var a := rec.add_squad(U.SPEARMAN, 5)
	var caps: Array[int] = [2, 30, 60]
	var got: Array = []
	var p := ArmyPicker.new()
	p.confirmed.connect(func(_w: Array, tent: bool, _wagons: int) -> void: got.append(tent))
	p.open(rec, rec.attack_ids(), [[a]], caps, 2, 25)
	assert_true(not p.tent, "na początku niezaznaczony")
	p._activate(ArmyPicker.Target.TENT)
	p._activate(ArmyPicker.Target.NEXT)
	p.open(rec, rec.attack_ids(), [[a]], caps, 2, 25)
	p._activate(ArmyPicker.Target.NEXT)
	p.open(rec, rec.attack_ids(), [[a]], caps, 0, 25)
	p._activate(ArmyPicker.Target.TENT)
	p._activate(ArmyPicker.Target.NEXT)
	assert_eq(got, [true, false, false], "zaznaczony, od nowa niezaznaczony, bez namiotu nie da się zaznaczyć")
	p.free()
	var row := ArmyPicker.tent_rect(view, left, right)
	assert_true(ArmyPicker.panel_rect(view, left, right).grow(-PixelUi.PANEL_BORDER).encloses(row), "wiersz w panelu")
	var fit := ArmyPicker.rows_fit(view, 1)
	assert_true(fit >= 3, "zostają co najmniej 3 rzędy oddziałów")
	assert_true(not ArmyPicker.tile_rect(left, right, fit * ArmyPicker.COLS - 1).intersects(row), "kafelki nad wierszem")
	assert_true(not ArmyPicker.down_rect(view, right, 1).intersects(row), "strzałka nad wierszem")
	assert_eq(ArmyPicker.target_at(row.get_center(), view, left, right, 1, 1, 2, true), ArmyPicker.Target.TENT, "cel dotyku")
	assert_true(ArmyPicker.target_at(row.get_center(), view, left, right, 1, 1, 2) != ArmyPicker.Target.TENT,
			"bez wiersza bez celu")
	var used := ArmyPicker.NAME_X + PixelFont.text_width(UnitTypes.unit_name(U.MEDIC_TENT)) + 8 \
			+ PixelFont.text_width(ArmyPicker.TENT_MISSING) + 8
	assert_true(used <= row.size.x, "nazwa i napis mieszczą się w wierszu")
	return true


func test_result_row() -> bool:
	var r := BattleResult.new()
	r.won = true
	var none: Array[int] = [0, 0, 0, 0]
	var all := ResultPanel.lines(r, none, 10, "Odblokowany", false, "Zwiad", 3, 5, 10, true)
	assert_eq(all.size(), ResultPanel.MAX_LINES, "komplet wierszy bez zwiadu, żeby okno się zmieściło")
	assert_eq(ResultPanel.line_text(all[2] as Array), ResultPanel.TENT_BACK, "po wygranej wrócił")
	r.won = false
	assert_eq(ResultPanel.line_text(ResultPanel.lines(r, none, 10, "", false, "", 0, 0, 0, true)[2] as Array),
			ResultPanel.TENT_LOST, "po przegranej przepadł")
	assert_true(Rect2(0, 0, 320, 180).encloses(ResultPanel.panel_rect(Vector2(320, 180))), "pełne okno mieści się na ekranie")
	return true


## Zaległy wynik i wynik w weryfikacji pamiętają namiot; stary plik bez pola to wyprawa bez niego.
func test_files_keep_the_tent() -> bool:
	var r := BattleResult.new()
	var p := PendingFinish.new()
	p.body = AttackFinish.request("11111111-1111-4111-8111-111111111111", r, 1, [2] as Array[int])
	p.tent = true
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	assert_true(PendingFinish.from_dict(d).tent, "zaległy wynik")
	d.erase("tent")
	assert_true(not PendingFinish.from_dict(d).is_empty() and not PendingFinish.from_dict(d).tent, "stary plik")
	var w := VerifyWait.new()
	w.add(p.body, false, -1, 3, 100, 1, true)
	w.add_interrupted("22222222-2222-4222-8222-222222222222", true, 2, 100, true)
	var back := VerifyWait.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())) as Dictionary)
	assert_eq(back.entries.map(func(e: VerifyWait.Entry) -> bool: return e.tent), [true, true], "oba wpisy")
	return true


## Namiot na polu bitwy to sam rysunek: cały na mapie przy każdym rogu i poza kratką startu.
func test_tent_art() -> bool:
	var side := 64
	var map := Rect2i(0, 0, side * TerrainMap.CELL, side * TerrainMap.CELL)
	for spawn: Vector2i in [Vector2i(0, 0), Vector2i(63, 0), Vector2i(0, 63), Vector2i(63, 63), Vector2i(32, 63), Vector2i(0, 30)]:
		var r := Rect2i(MedicTentArt.origin(spawn, side), MedicTentArt.SIZE)
		assert_true(map.encloses(r), "na mapie przy %s" % spawn)
	assert_eq(MedicTentArt.make_image().get_data(), MedicTentArt.make_image().get_data(), "ten sam obraz za każdym razem")
	return true
