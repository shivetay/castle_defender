extends TestCase
## Jednostki specjalne tylko we właściwym kontekście (#648): zwiadowcy nie idą do ataku ani do obrony,
## a Wóz, Kopacz, Podpalacz, Taran, Kot, artyleria i Wieża oblężnicza nie bronią zamku. Cieśla,
## Drabiniarz i Górnik bronią się jak lekka piechota (ADR 0046), więc zostają w obronie.

const U := UnitTypes.Unit
const T := DefensePlan.Task


func test_attack_skips_scouts_and_support() -> bool:
	for unit in UnitTypes.UNITS.size():
		var outside := unit == U.TRACKER or unit == U.SCOUT or unit == U.MEDIC_TENT or unit == U.WAGON
		assert_eq(UnitTypes.in_attack(unit), not outside, "%s w ataku" % UnitTypes.unit_name(unit))
	return true


func test_defense_matrix() -> bool:
	var hidden: Array[int] = [U.TRACKER, U.SCOUT, U.WAGON, U.DIGGER, U.FIRE_RAISER, U.RAM, U.MANTLET,
			U.BALLISTA, U.PERRIER, U.MANGONEL, U.TREBUCHET, U.SIEGE_TOWER, U.FIRE_MASTER,
			U.FIELD_GUN, U.CULVERIN, U.BOMBARD, U.WAR_WAGON,
			U.TWELVE_POUNDER, U.HOWITZER, U.HORSE_ARTILLERY, U.ROCKETS, U.MEDIC_TENT,
			U.MORTAR, U.CANNON_ROYAL, U.PETARDIER, U.DRUMMER, U.POWDER_MINER, U.PONTONEER]
	for unit in UnitTypes.UNITS.size():
		assert_eq(UnitTypes.in_defense(unit), not hidden.has(unit), "%s w obronie" % UnitTypes.unit_name(unit))
	for unit: int in [U.CARPENTER, U.LADDERMAN, U.MINER, U.SAPPER, U.AXE_WARRIOR, U.PEASANT]:
		assert_true(UnitTypes.in_defense(unit), "%s broni zamku" % UnitTypes.unit_name(unit))
	return true


func test_unknown_unit_is_nowhere() -> bool:
	assert_true(not UnitTypes.in_attack(-1), "zły rodzaj nie idzie do ataku")
	assert_true(not UnitTypes.in_defense(UnitTypes.UNITS.size()), "zły rodzaj nie broni")
	return true


## Repro #653: 2 Tropicieli nie zajmuje miejsca w ataku, więc oddział 5 toporników jest trzeci.
func test_attack_squads_skip_scouts_and_garrison() -> bool:
	var rec := Recruitment.new()
	var peasants := rec.add_squad(U.PEASANT, 5)
	var axes := rec.add_squad(U.AXE_WARRIOR, 10)
	var javelins := rec.add_squad(U.JAVELINEER, 10)
	rec.add_squad(U.TRACKER, 2)
	var more_axes := rec.add_squad(U.AXE_WARRIOR, 5)
	var plan := DefensePlan.new()
	plan.set_task(peasants, T.GARRISON)
	assert_eq(rec.attack_squads(plan.garrison_ids()),
			[[U.AXE_WARRIOR, 10], [U.JAVELINEER, 10], [U.AXE_WARRIOR, 5]], "bez garnizonu i Tropicieli")
	assert_eq(rec.attack_ids(plan.garrison_ids()), [axes, javelins, more_axes] as Array[int], "te same id")
	return true


func test_defense_squads_skip_siege_and_scouts() -> bool:
	var rec := Recruitment.new()
	var axes := rec.add_squad(U.AXE_WARRIOR, 4)
	rec.add_squad(U.WAGON, 1)
	rec.add_squad(U.TRACKER, 2)
	var carpenters := rec.add_squad(U.CARPENTER, 3)
	rec.add_squad(U.RAM, 1)
	rec.add_squad(U.DIGGER, 3)
	rec.add_squad(U.ARCHER, 0)  # pusty oddział też nie
	assert_eq(rec.defense_squads(), [[U.AXE_WARRIOR, 4], [U.CARPENTER, 3]], "w obronie tylko walczący")
	assert_eq(rec.defense_ids(), [axes, carpenters] as Array[int], "te same id")
	return true


## Zadanie z zapisu (np. dawny Garnizon Dworu Tarana) znika, bo ekranu Obrona dla tej jednostki już nie ma,
## a zostawione zatrzymywałoby oddział w domu przy ataku.
func test_prune_drops_orders_of_hidden_squads() -> bool:
	var rec := Recruitment.new()
	var axes := rec.add_squad(U.AXE_WARRIOR, 4)
	var ram := rec.add_squad(U.RAM, 1)
	var plan := DefensePlan.new()
	plan.set_task(axes, T.GARRISON)
	plan.set_task(ram, T.GARRISON)
	plan.prune(rec)
	assert_eq(plan.garrison_ids(), [axes] as Array[int], "Taran nie stoi w garnizonie")
	assert_eq(rec.attack_squads(plan.garrison_ids()), [[U.RAM, 1]], "Taran idzie do ataku")
	return true


## Ten sam zamek daje ten sam skład obrony i tę samą bitwę (PvP liczy obronę z kopii zamku).
func test_defense_battle_deterministic_without_hidden_units() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), BuildingTypes.Kind.MANOR, 1)
	grid.place(grid.keep_spot(64), BuildingTypes.Kind.KEEP, 1)
	var rec := Recruitment.new()
	rec.add_squad(U.AXE_WARRIOR, 4)
	rec.add_squad(U.TRACKER, 2)
	rec.add_squad(U.WAGON, 1)
	var attackers := [[U.AXE_WARRIOR, 6]]
	var spawn := BotCastle.edge_road(grid.terrain)
	var sums: Array[int] = []
	for i in 2:
		var b := Battle.for_castle_squads(grid, attackers, rec.defense_squads(), spawn, 7, null,
				DefensePlan.new().battle_orders(rec.defense_ids(), rec.defense_squads(), grid, 0))
		var defenders := 0
		for f in b.fighters:
			if f.side == Battle.Side.DEFENDER:
				defenders += 1
				assert_eq(f.unit, U.AXE_WARRIOR, "bronią tylko topornicy")
		assert_eq(defenders, 4, "4 obrońców")
		b.run(600)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "powtórka identyczna")
	return true


## Serwer (`*_scouts_not_in_attack.sql`) odrzuca te same jednostki zwiadu, a zwiad to ScoutConfig.SCOUT_UNITS.
func test_server_and_scouting_match_game() -> bool:
	assert_eq(UnitTypes.SCOUT_ONLY, ScoutConfig.SCOUT_UNITS, "zwiad z ScoutConfig")
	var sql := FileAccess.get_file_as_string("res://supabase/migrations/20261202200000_scouts_not_in_attack.sql")
	assert_true(sql.contains("SCOUT_ONLY = %s" % str(UnitTypes.SCOUT_ONLY)), "stała w komentarzu")
	assert_true(sql.contains("= any (array%s)" % str(UnitTypes.SCOUT_ONLY)), "stała w funkcji")
	return true
