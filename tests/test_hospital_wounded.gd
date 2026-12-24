extends TestCase
## Szpital od poziomu 16 (#617, ADR 0199): gotowy Szpital na poziomie budynku co najmniej 16 zwraca 30% poległych.
## Liczy się najwyższy procent (U2 10%, Szpital 30%), bez sumowania; namiot medyka po wygranej dodaje swoje 15 punktów.
## Od epoki IV Szpital jest też budynkiem badań gałęzi Użyteczne. Serwer liczy to samo w `private.wounded_percent`.

const K := BuildingTypes.Kind
const MIGRATION := "res://supabase/migrations/20270617100000_age_six_army.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek z Dworem 16 i Szpitalem na poziomie `level` (0: plac budowy); -1: bez Szpitala.
func _grid(level: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 16)
	if level >= 0:
		grid.place_kind(_free_cell(grid, K.HOSPITAL), K.HOSPITAL, level)
	return grid


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func test_hospital_level_sixteen() -> bool:
	assert_eq(RecruitmentConfig.HOSPITAL_WOUNDED_LEVEL, 16, "od poziomu 16, czyli od epoki IV")
	assert_eq(Ages.of_level(RecruitmentConfig.HOSPITAL_WOUNDED_LEVEL), 3, "poziom 16 to epoka IV")
	assert_eq(RecruitmentConfig.HOSPITAL_WOUNDED_PERCENT, 30, "30% rannych")
	var herbs := _research(["U2"] as Array[String])
	assert_eq(herbs.wounded_percent(_grid(16)), 30, "Szpital 16: 30%")
	assert_eq(herbs.wounded_percent(_grid(20)), 30, "wyżej też 30%")
	assert_eq(herbs.wounded_percent(_grid(15)), 10, "Szpital 15: samo U2")
	assert_eq(herbs.wounded_percent(_grid(0)), 10, "plac budowy nie leczy")
	assert_eq(herbs.wounded_percent(_grid(-1)), 10, "bez Szpitala samo U2")
	assert_eq(herbs.wounded_percent(null), 10, "bez siatki samo U2")
	assert_eq(_research([]).wounded_percent(_grid(16)), 30, "Szpital nie potrzebuje U2")
	assert_eq(_research(["U2", "U11"] as Array[String]).wounded_percent(_grid(16)), 50, "U11 i Szpital: 50%, bez sumowania")
	assert_eq(_research([]).wounded_percent(_grid(15)), 0, "bez U2 i bez Szpitala 16 nikt nie wraca")
	return true


## Namiot dodaje 15 punktów do najwyższego procentu: ze Szpitalem 16 po wygranej wraca 45%.
func test_tent_on_top() -> bool:
	var herbs := _research(["U2"] as Array[String])
	assert_eq(herbs.attack_wounded_percent(true, true, _grid(16)), 45, "Szpital 16 i namiot: 45%")
	assert_eq(herbs.attack_wounded_percent(true, false, _grid(16)), 30, "przegrana: sam Szpital")
	assert_eq(herbs.attack_wounded_percent(false, true, _grid(16)), 30, "bez namiotu: sam Szpital")
	assert_eq(herbs.attack_wounded_percent(true, true, _grid(15)), 25, "Szpital 15 i namiot: jak dotąd 25%")
	assert_eq(Recruitment.wounded_back(10, 45), 4, "10 poległych: 4 wraca, w dół")
	return true


## Ten sam zamek daje zawsze ten sam procent.
func test_deterministic() -> bool:
	var a := _research(["U2"] as Array[String]).attack_wounded_percent(true, true, _grid(16))
	var b := _research(["U2"] as Array[String]).attack_wounded_percent(true, true, _grid(16))
	assert_eq(a, b, "ten sam zamek, ten sam procent")
	return true


## Od epoki IV technologie Użytecznych bada Szpital; wcześniejsze dalej Dwór. U7 nie bada budynek, który odblokowuje.
func test_research_building() -> bool:
	var list: Array = ResearchConfig.BRANCH_BUILDINGS[TechTree.Branch.UTILITY]
	assert_true(list.has([3, K.HOSPITAL]), "Szpital od epoki IV")
	assert_eq(ResearchConfig.research_building("U7"), K.MANOR, "U7 bada Dwór")
	assert_eq(ResearchConfig.research_building("U2"), K.MANOR, "U2 bada Dwór")
	for code: String in TechTree.codes():
		if TechTree.branch(code) == TechTree.Branch.UTILITY and TechTree.age(code) >= 3:
			assert_eq(ResearchConfig.research_building(code), K.HOSPITAL, "%s bada Szpital" % code)
	return true


## Serwer zna ten sam próg, procent i rodzaj budynku.
func test_matches_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("b.kind = %d" % K.HOSPITAL), "Szpital to rodzaj %d" % K.HOSPITAL)
	assert_true(sql.contains("b.level >= %d" % RecruitmentConfig.HOSPITAL_WOUNDED_LEVEL), "próg poziomu")
	assert_true(sql.contains("then %d" % RecruitmentConfig.HOSPITAL_WOUNDED_PERCENT), "procent Szpitala")
	for code: String in TechTree.WOUNDED_PERCENT:
		assert_true(sql.contains("('%s', %d)" % [code, int(TechTree.WOUNDED_PERCENT[code])]), "%s w migracji" % code)
	return true
