extends TestCase
## Cechy rzemieślnicze (G9, #1249) i Manufaktury (G14, #1251), ADR 0209: krótsza budowa. Serwer liczy to samo
## (`private.build_time_cut` w `*_guilds_manufactories.sql`, pgTAP `guilds_manufactories_test.sql`).

const MIGRATION := "res://supabase/migrations/20270520100000_guilds_manufactories.sql"
const K := BuildingTypes.Kind
const P := RulerPerks.Perk


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _grid() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(12345))
	grid.place(grid.manor_spot(64), K.MANOR, Ages.LEVELS_PER_AGE)
	return grid


func _economy() -> Economy:
	var e := Economy.new(0)
	e.capacities.fill(1000000)
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


func test_techs_in_tree() -> bool:
	assert_eq([TechTree.age("G9"), TechTree.age("G14")], [2, 4], "epoki III i V")
	assert_eq(TechTree.requires("G9"), ["G7"] as Array[String], "G9 wymaga G7")
	assert_eq(TechTree.requires("G14"), ["G9"] as Array[String], "G14 wymaga G9")
	for code: String in ["G9", "G14"]:
		assert_eq(TechTree.branch(code), TechTree.Branch.ECONOMY, "%s: Gospodarka" % code)
		assert_true(not TechTree.is_key(code) and not TechTree.is_leveled(code) and not TechTree.is_doctrine(code),
				"%s bez ★ i bez poziomów" % code)
		assert_true(TechTree.effect(code).contains("-%d%%" % BuildConfig.TECH_TIME_CUT[code]), "%s: efekt" % code)
	assert_true(TechTree.effect("G14").contains("-%d%%" % BuildConfig.time_cut(_research(["G9", "G14"]))), "G14: suma")
	assert_eq(_research(["G7"]).check("G9", 1), Research.Result.WRONG_AGE, "G9 w epoce II nie")
	assert_eq(_research(["G7"]).check("G9", 2), Research.Result.OK, "G9 w epoce III")
	assert_eq(_research(["G9"]).check("G14", 3), Research.Result.WRONG_AGE, "G14 w epoce IV nie")
	assert_eq(_research([]).check("G14", 4), Research.Result.MISSING_REQUIREMENTS, "G14 bez G9 nie")
	return true


## Technologie sumują się (13%), a wynik mnoży się z Budowniczym (0,90 × 0,87) i Komesem.
func test_time_cut() -> bool:
	assert_eq(BuildConfig.time_cut(null), 0, "bez badań")
	assert_eq(BuildConfig.time_cut(_research(["G7"])), 0, "bez Cechów")
	assert_eq(BuildConfig.time_cut(_research(["G9"])), 10, "Cechy")
	assert_eq(BuildConfig.time_cut(_research(["G9", "G14"])), 13, "Cechy i Manufaktury")
	assert_eq(BuildQueue.time_ms(1000000, K.TOWER, P.NONE, "", 10), 900000, "Cechy -10%")
	assert_eq(BuildQueue.time_ms(1000000, K.TOWER, P.NONE, "", 13), 870000, "razem -13%")
	assert_eq(BuildQueue.time_ms(1000000, K.TOWER, P.BUILDER, "", 13), 783000, "z Budowniczym")
	assert_eq(BuildQueue.time_ms(1000000, K.FARM, P.BUILDER, Rulers.KOMES, 13), 861300, "z Budowniczym i Komesem")
	return true


## Badanie skraca zlecenia złożone po nim, a te z kolejki zostają. Skrócenie wraca po wczytaniu zapisu.
func test_research_shortens_new_orders_only() -> bool:
	var grid := _grid()
	var tower := grid.place(grid.spot_near(grid.terrain.center(), K.TOWER, 64), K.TOWER, 2)
	var plain := BuildConfig.time_ms(K.TOWER, 3)
	var research := _research(["G7"])
	var q := BuildQueue.new()
	var e := _economy()
	assert_eq(q.order_upgrade(grid, e, tower, 0), BuildQueue.Result.OK, "zlecenie przed badaniem")
	assert_eq(research.start("G9", 2, e, 0), Research.Result.OK, "badanie G9")
	assert_eq(q.orders[0].duration_ms, plain, "zlecenie z kolejki bez zmian")
	q.update(research.finish_ms(), grid, e, research)
	assert_eq(grid.build_time_cut, 10, "Cechy działają od ukończenia")
	var other := grid.place(grid.spot_near(grid.terrain.center(), K.TOWER, 64), K.TOWER, 2)
	var later := BuildQueue.new()
	assert_eq(later.order_upgrade(grid, e, other, 0, research), BuildQueue.Result.OK, "zlecenie po badaniu")
	@warning_ignore("integer_division")
	assert_eq(later.orders[0].duration_ms, plain * 90 / 100, "ulepszenie -10%")
	var loaded := SaveGame.from_dict(SaveGame.to_dict(12345, grid, e, later, research), 0)
	assert_eq(loaded.grid.build_time_cut, 10, "skrócenie wraca po wczytaniu")
	assert_eq(loaded.queue.orders[0].duration_ms, later.orders[0].duration_ms, "zlecenie po wczytaniu bez zmian")
	return true


## Karta, podpowiedź i komunikat budowy pokazują ten sam czas co kolejka.
func test_ui_shows_cut_time() -> bool:
	var main: GDScript = load("res://scripts/main.gd")
	var time := BuildQueue.time_ms(BuildConfig.new_time_ms(K.TOWER, 1), K.TOWER, P.NONE, "", 13)
	assert_true(str(main.build_message(K.TOWER, P.NONE, 1, 1, "", 13)).ends_with(Hud.format_time(time)), "komunikat")
	var next := BuildQueue.time_ms(BuildConfig.time_ms(K.TOWER, 3), K.TOWER, P.NONE, "", 13)
	assert_true(str(main.upgrade_info(K.TOWER, 2, 5, false, P.NONE, 1, "", 13)).contains(Hud.time_text(next)), "karta")
	var grid := _grid()
	grid.ruler_perk = P.BUILDER
	grid.build_time_cut = 13
	var tower := grid.place(grid.spot_near(grid.terrain.center(), K.TOWER, 64), K.TOWER, 2)
	assert_true(BuildQueue.new().upgrade_hint(grid, tower).contains(
			Hud.format_time(BuildQueue.time_ms(BuildConfig.time_ms(K.TOWER, 3), K.TOWER, P.BUILDER, "", 13))), "podpowiedź")
	var text := ""
	for line: Array in BuildPanel.detail_lines(K.TOWER, _research(["G9", "G14"]), null, 300):
		text += str(line[0]) + "\n"
	assert_true(text.contains(Hud.time_text(BuildQueue.time_ms(BuildConfig.new_time_ms(K.TOWER, BuildConfig.start_level(K.TOWER)),
			K.TOWER, P.NONE, "", 13))), "panel budowy")
	return true


func test_server_counts_the_same() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	for code: String in BuildConfig.TECH_TIME_CUT:
		assert_true(sql.contains("when private.tech_done(p_castle, '%s') then %d else 0 end" % [code,
				BuildConfig.TECH_TIME_CUT[code]]), "`private.build_time_cut`: %s" % code)
	assert_true(sql.contains("* %d * (100 - private.build_time_cut(new.data)) / 10000" % RulerPerks.BUILDER_TIME_PERCENT),
			"limit czasu z Budowniczym i technologiami")
	return true
