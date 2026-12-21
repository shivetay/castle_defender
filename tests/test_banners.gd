extends TestCase
## U8 Chorągwie (#609, epoka IV, wymaga U5): +10 morale wszystkich oddziałów atakującego na start bitwy, załoga nic
## nie dostaje. Serwer (`*_banners.sql`) zna drzewko i koszt, test pgTAP `banners_test.sql`; drzewko serwera pilnuje
## też tests/test_army_research_goods_sanity.gd, a tabelę kosztów tests/test_research_tree_cost.gd.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270507100000_banners.sql"
const PGTAP := "res://supabase/tests/database/banners_test.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Bitwa: dwa oddziały toporników na łuczników; `attack` i `defense` to badania stron.
func _battle(attack: Array[String], defense: Array[String] = []) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var b := Battle.create_squads(grid, objective, [[U.AXE_WARRIOR, 10], [U.AXE_WARRIOR, 10]], [[U.ARCHER, 10]], SPAWN, 7)
	b.apply_research(SIDE.ATTACKER, _research(attack))
	b.apply_research(SIDE.DEFENDER, _research(defense))
	return b


func _squads(b: Battle, side: int) -> Array[int]:
	var out: Array[int] = []
	for f in b.fighters:
		if f.side == side and not out.has(f.squad):
			out.append(f.squad)
	return out


func test_tech() -> bool:
	assert_eq(TechTree.tech_name("U8"), "Chorągwie", "nazwa")
	assert_eq(TechTree.branch("U8"), TechTree.Branch.UTILITY, "gałąź Użyteczne")
	assert_eq(TechTree.age("U8"), 3, "epoka IV")
	assert_eq(TechTree.requires("U8"), ["U5"] as Array[String], "wymaga U5")
	assert_true(not TechTree.is_key("U8") and not TechTree.is_doctrine("U8") and not TechTree.is_leveled("U8"),
			"bez ★ i bez poziomów")
	assert_eq(_research(["U5"]).check("U8", 3), Research.Result.OK, "do zbadania w epoce IV")
	assert_eq(_research(["U5"]).check("U8", 2), Research.Result.WRONG_AGE, "nie w epoce III")
	assert_eq(_research([]).check("U8", 3), Research.Result.MISSING_REQUIREMENTS, "bez U5 nie")
	assert_eq(ResearchConfig.tech_cost("U8"), [4605, 3455, 14975, 0] as Array[int], "koszt U8 ze wzoru ADR 0125, bez złota")
	assert_eq(ResearchConfig.tech_time_ms("U8"), 26640 * 1000, "U8 7,4 h")
	assert_true(TechTree.effect("U8").contains("+%d morale" % BattleConfig.MORALE_U8_ATTACKERS), "liczba w opisie U8")
	assert_true(Battle.battle_tech_codes().has("U8"), "U8 zmienia bitwę")
	return true


func test_attackers_get_morale() -> bool:
	var plain := _battle([])
	var banners := _battle(["U8"])
	for squad in _squads(plain, SIDE.ATTACKER):
		assert_eq(banners.squad_morale(SIDE.ATTACKER, squad),
				plain.squad_morale(SIDE.ATTACKER, squad) + BattleConfig.MORALE_U8_ATTACKERS, "oddział %d: +10 morale" % squad)
	return true


func test_defenders_get_nothing() -> bool:
	var plain := _battle([])
	var banners := _battle([], ["U1", "U3", "U5", "U8"])
	var no_banners := _battle([], ["U1", "U3", "U5"])
	for squad in _squads(plain, SIDE.DEFENDER):
		assert_eq(banners.squad_morale(SIDE.DEFENDER, squad), no_banners.squad_morale(SIDE.DEFENDER, squad),
				"załoga z U8 bez premii")
	for squad in _squads(plain, SIDE.ATTACKER):
		assert_eq(banners.squad_morale(SIDE.ATTACKER, squad), plain.squad_morale(SIDE.ATTACKER, squad),
				"U8 obrońcy nie zmienia atakującego")
	return true


func test_applied_once() -> bool:
	var b := _battle(["U8"])
	var squad := _squads(b, SIDE.ATTACKER)[0]
	var before := b.squad_morale(SIDE.ATTACKER, squad)
	b.apply_research(SIDE.ATTACKER, _research(["U8"]))
	assert_eq(b.squad_morale(SIDE.ATTACKER, squad), before, "drugie wywołanie nie dodaje morale")
	return true


func test_deterministic_and_changes_battle() -> bool:
	var a := _battle(["U8"])
	var b := _battle(["U8"])
	var plain := _battle([])
	a.run()
	b.run()
	plain.run()
	assert_eq(a.checksum(), b.checksum(), "ten sam seed i badania: ta sama bitwa")
	assert_true(a.checksum() != plain.checksum(), "U8 zmienia przebieg, więc wydanie potrzebuje nowego sim_version")
	return true


func test_server_knows_u8() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains('"U8": [3, ["U5"]]'), "drzewko serwera: U8 w epoce IV po U5")
	var cost := ResearchConfig.tech_cost("U8")
	assert_true(sql.contains('"U8": [%d, %d, %d, %d, %d]' % [cost[0], cost[1], cost[2], cost[3], ResearchConfig.tech_time_ms("U8")]),
			"koszt i czas U8 na serwerze")
	assert_true(FileAccess.get_file_as_string(PGTAP).contains("'[3, [\"U5\"]]'"), "pgTAP sprawdza U8")
	return true
