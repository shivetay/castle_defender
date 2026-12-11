extends TestCase
## Skala armii (#862, ADR 0121): jedno miejsce w oddziale to kilku ludzi według klasy, a koszty strzelców i lekkiej
## piechoty wzrosły z tej skali (lekki rebalans). Ludzie to tylko prezentacja: miejsca, limity i symulacja bez zmian.

const U := UnitTypes.Unit
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const MIGRATION := "res://supabase/migrations/20261229100000_army_scale.sql"

## Utrzymanie sprzed #862: starsze migracje mają tę tabelę (testy zgodności jednostek z wcześniejszych ticketów).
const UPKEEP_BEFORE_862: Array[int] = [1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 2, 1, 1, 1, 4, 3, 5, 6, 8, 10,
		1, 1, 2, 1, 1, 4, 6, 8, 4, 2, 2]
## Utrzymanie sprzed #1025 (ADR 0145 podwoił każdą liczbę): migracje sprzed `*_slower_ages_numbers.sql` mają tę tabelę.
const UPKEEP_BEFORE_1025: Array[int] = [1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 3, 1, 1, 1, 4, 3, 5, 6, 8, 10,
		1, 1, 3, 1, 1, 4, 6, 8, 4, 2, 2, 1, 1, 1, 1]


## Ludzie na miejsce według klasy, inżynierowie po 2, machiny i Wóz taborowy w sztukach.
func test_men_per_unit() -> bool:
	var want := {U.ARCHER: 20, U.CROSSBOWMAN: 20, U.ARQUEBUSIER: 20, U.AXE_WARRIOR: 15, U.PEASANT: 15, U.MERCENARY: 15,
			U.SHIELDBEARER: 10, U.PIKEMAN: 10, U.RIDER: 5, U.KNIGHT: 5, U.HARCOWNIK: 5, U.TRACKER: 2, U.FIRE_MASTER: 2,
			U.DIGGER: 2, U.CARPENTER: 2, U.LADDERMAN: 2, U.MINER: 2, U.RAM: 1, U.TREBUCHET: 1, U.BOMBARD: 1, U.WAGON: 1,
			U.WAR_WAGON: 1}
	for unit: int in want:
		assert_eq(RecruitmentConfig.men_per_unit(unit), int(want[unit]), UnitTypes.unit_name(unit))
	for unit in UnitTypes.count():
		assert_true(RecruitmentConfig.men_per_unit(unit) >= 1, "%s: co najmniej 1" % UnitTypes.unit_name(unit))
	assert_eq(RecruitmentConfig.men_per_unit(-1), 0, "zły rodzaj")
	assert_eq(RecruitmentConfig.men_per_unit(UnitTypes.count()), 0, "rodzaj spoza tabeli")
	return true


## Pełny oddział 10/10 to 10 × ludzie na miejsce, częściowy liniowo (kryteria #862).
func test_squad_scales_linearly() -> bool:
	var size := RecruitmentConfig.SQUAD_SIZE
	assert_eq(RecruitmentConfig.men(U.SHIELDBEARER, size), 100, "10/10 ciężkiej: 100 ludzi")
	assert_eq(RecruitmentConfig.men(U.SHIELDBEARER, 5), 50, "5/10: 50 ludzi")
	assert_eq(RecruitmentConfig.men(U.ARCHER, size), 200, "10/10 łuczników: 200")
	assert_eq(RecruitmentConfig.men(U.RAM, size), 10, "10/10 taranów: 10 sztuk")
	assert_eq(RecruitmentConfig.men(U.ARCHER, -3), 0, "ujemna liczba: 0")
	assert_eq(RecruitmentConfig.men_in([[U.ARCHER, 2], [U.RIDER, 3], "zły", [U.RAM]]), 55, "wiersze: 40 + 15, złe pomija")
	assert_eq(RecruitmentConfig.men_of_units([U.ARCHER, U.RAM] as Array[int]), 21, "dezerterzy: 20 + 1")
	assert_eq(RecruitmentConfig.men_text(1), "1 człowiek", "1")
	assert_eq(RecruitmentConfig.men_text(150), "150 ludzi", "150")
	assert_eq(RecruitmentConfig.count_text(U.RAM, 2), "2 szt.", "machiny w sztukach")
	assert_eq(RecruitmentConfig.count_text(U.AXE_WARRIOR, 2), "30 ludzi", "piechota w ludziach")
	return true


## Armia: ludzie wyszkoleni i w szkoleniu, a miejsca i limit bez zmian.
func test_recruitment_counts_men() -> bool:
	var rec := Recruitment.new()
	rec.add_squad(U.AXE_WARRIOR, 10)
	rec.add_squad(U.ARCHER, 7)
	rec.add_squad(U.RAM, 2)
	assert_eq(rec.army_size(), 19, "miejsca bez zmian")
	assert_eq(rec.army_men(), 150 + 140 + 2, "ludzie według klasy")
	assert_eq(rec.men_of(U.ARCHER), 140, "łucznicy")
	assert_eq(rec.training_men(), 0, "nikt się nie szkoli")
	return true


## Straty w ludziach liczą się według rodzaju oddziału, przed odjęciem; samo odjęcie zostaje w miejscach.
func test_losses_in_men() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 10)
	var b := rec.add_squad(U.ARCHER, 5)
	var ids: Array[int] = [a, b, 99]
	var alive: Array[int] = [7, 4, 0]
	assert_eq(rec.men_lost(ids, alive), 3 * 15 + 20, "3 toporników i łucznik, nieznany oddział pomija")
	assert_eq(rec.men_lost(ids, alive), rec.men_lost(ids, alive), "determinizm")
	var healed: Array[int] = [8, 4, 0]
	assert_eq(rec.men_returned(ids, alive, healed), 15, "wrócił jeden topornik")
	assert_eq(rec.apply_losses(ids, alive), 4, "odjęte miejsca")
	assert_eq(rec.army_men(), 7 * 15 + 4 * 20, "po stratach")
	return true


## Lekki rebalans: koszt × (1 + (ludzi / 10 − 1) / 2), najmniej ×1. Strzelcy ×1,5, lekka ×1,25, reszta bez zmian.
func test_light_rebalance() -> bool:
	assert_eq(UnitTypes.resource_cost(U.ARCHER), {R.FOOD: 15}, "Łucznik 15 Ży")
	assert_eq(UnitTypes.goods_cost(U.ARCHER), {G.BOW: 1, G.ARROW: 30}, "łuk (1,5 w dół) i 30 strzał")
	assert_eq(UnitTypes.resource_cost(U.CROSSBOWMAN), {R.FOOD: 23}, "Kusznik 23 Ży")
	assert_eq(UPKEEP_BEFORE_1025[U.CROSSBOWMAN], 3, "Kusznik 3 Ży/h")
	assert_eq(UnitTypes.goods_cost(U.ARQUEBUSIER), {G.ARQUEBUS: 1, G.BULLET: 15, G.POWDER: 3}, "Hakownik")
	assert_eq(UnitTypes.resource_cost(U.AXE_WARRIOR), {R.FOOD: 13}, "Topornik 13 Ży")
	assert_eq(UnitTypes.resource_cost(U.PEASANT), {R.FOOD: 6}, "Kmieć 6 Ży")
	assert_eq(UnitTypes.goods_cost(U.JAVELINEER), {G.JAVELIN: 2}, "2,5 oszczepu w połowie w dół")
	assert_eq(UnitTypes.resource_cost(U.SHIELDBEARER), {R.FOOD: 10}, "ciężka bez zmian")
	assert_eq(UnitTypes.resource_cost(U.RIDER), {R.FOOD: 15}, "konnica nie tanieje")
	assert_eq(UPKEEP_BEFORE_1025[U.RIDER], 2, "utrzymanie konnicy bez zmian")
	assert_eq(UnitTypes.resource_cost(U.RAM), {R.WOOD: 60}, "machina bez zmian")
	# jednostki sprzed #862 (nowsze, od Hajduka #961, nie mają utrzymania „sprzed”); liczby sprzed ×2 z #1025
	for unit in UPKEEP_BEFORE_862.size():
		if RecruitmentConfig.men_per_unit(unit) <= 10:
			assert_eq(UPKEEP_BEFORE_1025[unit], UPKEEP_BEFORE_862[unit], "%s: utrzymanie bez zmian" % UnitTypes.unit_name(unit))
	return true


## Serwer ma te same koszty i utrzymanie (znaczniki w migracji), a gracz nie woła tych funkcji.
func test_server_migration_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 39 rodzajów w tej migracji; od #961 (Hajduk) najnowsze tabele są w *_hajduk.sql, utrzymanie sprzed #1025
	var upkeep := UPKEEP_BEFORE_1025.slice(0, 39)
	assert_true(sql.contains("UPKEEP = %s" % str(upkeep)) and sql.contains("array%s" % str(upkeep)), "utrzymanie")
	for f in ["unit_upkeep", "unit_res_cost", "unit_goods_cost"]:
		assert_true(sql.contains("revoke all on function private.%s(integer) from public, anon, authenticated" % f), f)
	assert_true(not sql.contains("to authenticated") and not sql.contains("to anon"), "bez uprawnień dla klienta")
	return true
