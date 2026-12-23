extends TestCase
## Utrzymanie machin w złocie (#535, ADR 0146): stawki jak w `private.siege_upkeep_rate`, koszt na dobę z oddziałów,
## nieopłacone machiny z serwera, które nie idą do ataku (limit składu wyprawy), zapis lokalny bez wysyłki na serwer,
## odpowiedź zapisu zamku i hasło Wiki.

const U := UnitTypes.Unit


func test_rates_match_server() -> bool:
	for unit in [U.RAM, U.MANTLET, U.BALLISTA, U.PERRIER, U.WAR_WAGON, U.ROCKETS]:
		assert_eq(SiegeUpkeep.rate(unit), 1, "mała machina %d płaci 1" % unit)
	for unit in [U.MANGONEL, U.TREBUCHET, U.SIEGE_TOWER, U.FIELD_GUN, U.CULVERIN, U.BOMBARD,
			U.TWELVE_POUNDER, U.HOWITZER, U.HORSE_ARTILLERY, U.MORTAR, U.CANNON_ROYAL]:
		assert_eq(SiegeUpkeep.rate(unit), 3, "duża machina %d płaci 3" % unit)
	assert_eq(SiegeUpkeep.rate(U.AXE_WARRIOR), 0, "piechota nie płaci")
	assert_eq(SiegeUpkeep.rate(U.WAGON), 0, "Wóz taborowy nie płaci")
	# numery jednostek z migracji `*_age_five_artillery.sql`
	var small: Array[int] = [11, 22, 23, 24, 36, 50]
	var big: Array[int] = [25, 26, 27, 33, 34, 35, 47, 48, 49, 56, 57]
	assert_eq(SiegeUpkeep.SMALL, small, "małe jak na serwerze")
	assert_eq(SiegeUpkeep.BIG, big, "duże jak na serwerze")
	return true


func test_engineers_do_not_pay() -> bool:
	for unit in UnitTypes.count():
		if UnitTypes.unit_class(unit) == UnitTypes.ENGINEERING and not SiegeUpkeep.SMALL.has(unit) \
				and not SiegeUpkeep.BIG.has(unit):
			assert_eq(SiegeUpkeep.rate(unit), 0, "człowiek-inżynier %s nie płaci" % UnitTypes.unit_name(unit))
	return true


func test_daily_gold_counts_all_squads() -> bool:
	var rec := Recruitment.new()
	rec.add_squad(U.RAM, 2)
	rec.add_squad(U.TREBUCHET, 1)
	rec.add_squad(U.AXE_WARRIOR, 10)
	assert_eq(SiegeUpkeep.daily_gold(rec), 5, "2 × 1 + 1 × 3, piechota za darmo")
	assert_eq(SiegeUpkeep.daily_gold(Recruitment.new()), 0, "bez machin nic")
	return true


func test_parse_unpaid() -> bool:
	assert_eq(SiegeUpkeep.parse_unpaid({"26": 1, "11": 2.0}), {26: 1, 11: 2}, "wpisy z serwera")
	assert_eq(SiegeUpkeep.parse_unpaid({"0": 3, "x": 1, "25": 0, "27": "1"}), {}, "piechota, zły klucz, zero, zły typ")
	assert_eq(SiegeUpkeep.parse_unpaid([1, 2]), {}, "zły typ")
	return true


## Nieopłacony Trebusz nie wchodzi do składu, tarany tak; nieopłacone liczą się najpierw jako garnizon.
func test_unpaid_machine_cannot_attack() -> bool:
	var rec := Recruitment.new()
	var rams := rec.add_squad(U.RAM, 2)
	var treb := rec.add_squad(U.TREBUCHET, 1)
	var caps: Array[int] = [3, 99, 999]
	assert_eq(AttackPick.limit_of(rec, [treb] as Array[int], caps), AttackPick.Limit.OK, "opłacony Trebusz idzie")
	rec.siege_unpaid = {U.TREBUCHET: 1}
	assert_eq(AttackPick.limit_of(rec, [treb] as Array[int], caps), AttackPick.Limit.UNPAID, "nieopłacony nie idzie")
	assert_eq(AttackPick.limit_of(rec, [rams] as Array[int], caps), AttackPick.Limit.OK, "tarany opłacone")
	assert_true(not AttackPick.limit_message(AttackPick.Limit.UNPAID).is_empty(), "komunikat odmowy")
	var pick := AttackPick.new()
	assert_eq(pick.resolve(rec, [] as Array[int], caps), [rams] as Array[int], "bez wyboru Trebusz nie wchodzi")
	# drugi Trebusz w garnizonie: nieopłacony liczy się jako ten, który i tak nie atakuje
	var guard := rec.add_squad(U.TREBUCHET, 1)
	assert_eq(AttackPick.limit_of(rec, [treb] as Array[int], caps), AttackPick.Limit.OK, "jeden z dwóch opłacony")
	assert_eq(AttackPick.limit_of(rec, [treb, guard] as Array[int], caps), AttackPick.Limit.UNPAID, "oba nie pójdą")
	return true


## Stan z serwera zostaje w zapisie lokalnym (bitwa z botem bez sieci), ale nie idzie do `castles.data`.
func test_unpaid_saved_locally_only() -> bool:
	var rec := Recruitment.new()
	rec.add_squad(U.TREBUCHET, 1)
	rec.siege_unpaid = {U.TREBUCHET: 1}
	var data := rec.save_data()
	assert_eq(data.get("siege_unpaid"), {"26": 1}, "w zapisie lokalnym")
	var back := Recruitment.new()
	back.load_data(data, BuildGrid.new(TerrainMap.generate(1337)), 0)
	assert_eq(back.siege_unpaid, {U.TREBUCHET: 1}, "wczytane z zapisu")
	assert_true(not Recruitment.server_data(data).has("siege_unpaid"), "na serwer nie idzie")
	var old := Recruitment.new()
	old.load_data({"squads": [[1, U.RAM, 1]]}, BuildGrid.new(TerrainMap.generate(1337)), 0)
	assert_eq(old.siege_unpaid, {}, "stary zapis bez pola")
	return true


## Zamek z serwera (przywrócenie) niesie nieopłacone machiny z kolumny do zapisu wojska.
func test_castle_row_carries_unpaid() -> bool:
	var row := {"map_seed": 12345, "save_version": 1, "siege_unpaid": {"26": 1},
		"data": {"recruitment": {"squads": [[1, U.TREBUCHET, 1]]}}}
	var save := CastleSync.save_from_row(row)
	assert_eq((save["recruitment"] as Dictionary).get("siege_unpaid"), {"26": 1}, "kolumna w zapisie wojska")
	assert_true(CastleSync.SELECT_OWN.contains("siege_unpaid"), "odczyt zamku pyta o kolumnę")
	assert_true(CastleSync.SELECT_PUSH.contains("siege_unpaid") and CastleSync.SELECT_PUSH.contains("siege_upkeep_charged"),
			"odpowiedź zapisu niesie stan utrzymania")
	assert_eq(CastleSync.siege_charged_from_rows([{"siege_upkeep_charged": 10}]), 10, "opłata z zapisu")
	assert_eq(CastleSync.siege_charged_from_rows([{"siege_upkeep_charged": "x"}]), 0, "zły typ")
	assert_eq(CastleSync.siege_charged_from_rows([]), 0, "bez wiersza")
	return true


## Koszt przycisku Opłać (#1327) jak w `private.siege_unpaid_cost`: doba za nieopłacone sztuki, które zamek jeszcze ma.
func test_unpaid_cost() -> bool:
	var rec := Recruitment.new()
	rec.add_squad(U.RAM, 3)
	rec.add_squad(U.TREBUCHET, 1)
	assert_eq(SiegeUpkeep.unpaid_cost(rec), 0, "wszystko opłacone")
	rec.siege_unpaid = {U.RAM: 2, U.TREBUCHET: 1}
	assert_eq(SiegeUpkeep.unpaid_cost(rec), 5, "2 × 1 + 1 × 3")
	assert_eq(SiegeUpkeep.unpaid_count(rec), 3, "3 sztuki stoją")
	rec.siege_unpaid = {U.TREBUCHET: 2, U.MANGONEL: 1}
	assert_eq(SiegeUpkeep.unpaid_cost(rec), 3, "straconych machin się nie opłaca")
	return true


func test_info_line_for_gold() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var amounts: Array[int] = [0, 0, 0, 40]
	var lines := InfoText.resource(EconomyConfig.Res.GOLD, grid, null, amounts, 0, 5)
	assert_true("\n".join(lines).contains("utrzymanie machin: -5 na dobę"), "koszt na dobę w okienku złota")
	lines = InfoText.resource(EconomyConfig.Res.GOLD, grid, null, amounts, 0, 0)
	assert_true(not "\n".join(lines).contains("utrzymanie machin"), "bez machin bez linii")
	return true


## Panel Wojsko pokazuje przy machinie złoto na dobę obok żywności na godzinę, w jednej linii szczegółów.
func test_recruit_panel_shows_gold() -> bool:
	assert_true(RecruitPanel.time_upkeep_text(U.BALLISTA).ends_with("Ży/h, 1 Zł/24 h"), "Balista: 1 złota na dobę")
	assert_true(RecruitPanel.time_upkeep_text(U.TREBUCHET).ends_with("Ży/h, 3 Zł/24 h"), "Trebusz: 3 złota na dobę")
	assert_true(not RecruitPanel.time_upkeep_text(U.AXE_WARRIOR).contains("Zł"), "piechota bez złota")
	for unit in SiegeUpkeep.SMALL + SiegeUpkeep.BIG:
		assert_true(PixelFont.text_width(RecruitPanel.time_upkeep_text(unit)) <= 200, "%s: koszt w linii" % UnitTypes.unit_name(unit))
	return true


## Suma za machiny w Statystykach; bez machin nie ma wiersza.
func test_stats_show_daily_gold() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var rec := Recruitment.new()
	var label := "Utrzymanie machin"
	assert_true(not str(_army_rows(grid, rec)).contains(label), "statystyki bez machin")
	rec.add_squad(U.BALLISTA, 2)
	rec.add_squad(U.TREBUCHET, 1)
	var found := _army_rows(grid, rec).filter(func(r: Array) -> bool: return r.has(label))
	assert_eq(found.size(), 1, "jeden wiersz z sumą")
	assert_true((found[0] as Array).has("5") and (found[0] as Array).has(StatsPanel.SIEGE_NOTE), "2 × 1 + 1 × 3 na 24 h")
	return true


func _army_rows(grid: BuildGrid, rec: Recruitment) -> Array:
	return StatsPanel.army_rows(grid, Research.new(), rec, DefensePlan.new(), Generals.new(), BuildQueue.new())


func test_attack_error_message() -> bool:
	assert_true(AttackStart.error_message("army_siege_unpaid").contains("bez opłaty"), "odmowa serwera po polsku")
	return true
