extends TestCase
## Ranni po bitwie (#108, ADR 0058): U2 Zielarstwo zwraca do oddziału 10% poległych, zaokrąglone w dół osobno
## w każdym oddziale. Działa po ataku (bot, PvP) i po obronie przed falą, przy stratach od serwera (#427) `held`
## to polegli po leczeniu; zwiad nie leczy. Liczby z tabeli w grze i w migracji serwera muszą się zgadzać.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const MIGRATION := "res://supabase/migrations/20261202170000_wounded_return.sql"
const ATTACK := "00000000-0000-0000-0000-0000000108a1"
const T0 := 1_700_000_000_000
const VIEW := Vector2(320, 180)
const MAIN := preload("res://scripts/main.gd")


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


## Trzy oddziały toporników po 10.
func _army() -> Recruitment:
	var r := Recruitment.new()
	r.add_squad(U.AXE_WARRIOR, 10)
	r.add_squad(U.AXE_WARRIOR, 10)
	r.add_squad(U.AXE_WARRIOR, 10)
	return r


func test_tech_table_and_effect() -> bool:
	assert_eq(TechTree.WOUNDED_PERCENT, {"U2": 10, "U11": 50}, "U2: 10%, U11: 50% (#794)")
	assert_true(not TechTree.effect("U2").contains("wkrótce"), "U2 ma już efekt")
	assert_eq(_research([]).wounded_percent(null), 0, "bez U2 nikt nie wraca")
	assert_eq(_research(["U1", "G1"] as Array[String]).wounded_percent(null), 0, "inne technologie nie leczą")
	assert_eq(_research(["U2"] as Array[String]).wounded_percent(null), 10, "U2: 10%")
	return true


## Zaokrąglenie w dół: 4 polegli → 0, 10 → 1, 25 → 2.
func test_rounding_down() -> bool:
	assert_eq(Recruitment.wounded_back(4, 10), 0, "4 polegli: nikt")
	assert_eq(Recruitment.wounded_back(9, 10), 0, "9 polegli: nikt")
	assert_eq(Recruitment.wounded_back(10, 10), 1, "10 polegli: 1")
	assert_eq(Recruitment.wounded_back(25, 10), 2, "25 polegli: 2")
	assert_eq(Recruitment.wounded_back(0, 10), 0, "bez poległych")
	assert_eq(Recruitment.wounded_back(10, 0), 0, "bez technologii")
	return true


## Każdy oddział liczy się osobno: 9 + 9 poległych to 0 rannych, choć razem 18 dałoby 1.
func test_per_squad() -> bool:
	var r := _army()
	var ids: Array[int] = [1, 2, 3]
	var alive: Array[int] = [1, 1, 0]
	var back := r.with_wounded(ids, alive, 10)
	assert_eq(back, [1, 1, 1] as Array[int], "9 i 9 bez zwrotu, 10 poległych w trzecim: 1 wraca")
	assert_eq(r.men_returned(ids, alive, back), RecruitmentConfig.men_per_unit(U.AXE_WARRIOR), "wrócił jeden ranny: ludzie jednego miejsca")
	assert_eq(r.men_lost(ids, back), 27 * RecruitmentConfig.men_per_unit(U.AXE_WARRIOR), "polegli w ludziach (#862)")
	assert_eq(r.with_wounded(ids, alive, 0), alive, "bez technologii bez zmian")
	assert_eq(r.with_wounded(ids, alive, 10), back, "determinizm: te same dane, ten sam wynik")
	var unknown: Array[int] = [9]
	assert_eq(r.with_wounded(unknown, [0] as Array[int], 10), [0] as Array[int], "nieznany oddział bez zmian")
	var fallen := r.apply_losses(ids, back)
	assert_eq(fallen, 27, "polegli po leczeniu")
	assert_eq(r.army_of(U.AXE_WARRIOR), 3, "ocalali i ranny zostają w armii")
	return true


## Straty od serwera (#427): w `held` czekają polegli po leczeniu, tak jak policzy serwer.
func test_held_after_healing() -> bool:
	var r := _army()
	var ids: Array[int] = [1, 2]
	var back := r.with_wounded(ids, [0, 6] as Array[int], 10)
	r.apply_losses_held(ATTACK, ids, back, T0)
	assert_eq(r.held_for(1), 9, "10 poległych, 1 wraca: 9 czeka na serwer")
	assert_eq(r.held_for(2), 4, "4 polegli: nikt nie wraca")
	assert_eq(r.squad(1).count, 1, "ranny w oddziale")
	r.settle_losses([[ATTACK, 1, 9], [ATTACK, 2, 4]])
	assert_eq(r.squad(1).count, 1, "rozliczenie serwera zgodne: bez dodatkowej straty")
	return true


## Zwiad nie leczy: ocaleli wracają według raportu także z U2.
func test_scouting_without_healing() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 1)
	grid.place_kind(_free_cell(grid, K.SCOUT_HOUSE), K.SCOUT_HOUSE, 1)
	var rec := Recruitment.new()
	rec.add_squad(U.TRACKER, 10)
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 5000
	var s := Scouting.new()
	var sent := s.send("bot:2", "Gród", 1, 4242, T0, grid, _research(["S1", "U2"] as Array[String]), rec, e)
	assert_eq(sent, Scouting.Result.OK, "zwiad wysłany")
	var home := rec.army_of(U.TRACKER)
	var rep := s.update(T0 + ScoutConfig.duration_ms(1), rec)
	assert_true(rep != null, "raport")
	assert_eq(rec.army_of(U.TRACKER), home + rep.returned, "wracają tylko ocaleli z raportu")
	return true


## Okno wyniku: ranni tylko, gdy ktoś wrócił, w wierszu poległych (#673); najdłuższy zestaw linii mieści się nad przyciskiem.
func test_result_panel_line() -> bool:
	var r := BattleResult.new()
	r.percent = 100
	r.stars = [true, true, true]
	r.won = true
	var got: Array[int] = [9999, 9999, 9999, 999]
	var plain := ResultPanel.lines(r, got, 9, "")
	var with := ResultPanel.lines(r, got, 9, "", false, "", 1)
	assert_eq(with.size(), plain.size(), "ranni w wierszu poległych")
	assert_eq(ResultPanel.line_text(with[with.size() - 1]), "Polegli: 9  Ranni wrócili: 1", "ranni za poległymi")
	assert_eq(ResultPanel.lines(r, got, 0, "", false, "", 1).size(), ResultPanel.lines(r, got, 0, "").size() + 1,
			"sami ranni: własny wiersz")
	assert_eq(ResultPanel.lines(r, got, 9, "", false, "", 0).size(), plain.size(), "bez rannych bez linii")
	var full := ResultPanel.lines(r, got, 99, "Odblokowany: 20. %s" % BotRoster.NAMES[19], false,
			"Atak ze zwiadem (100%)", 99)
	var p := ResultPanel.panel_rect(VIEW)
	var bottom := p.position.y + ResultPanel.LINES_Y + full.size() * ResultPanel.LINE_STEP
	assert_true(bottom <= ResultPanel.close_rect(VIEW).position.y, "linie nad przyciskiem (%d)" % int(bottom))
	for line: Array in full:
		assert_true(ResultPanel.line_width(line) <= ResultPanel.TEXT_W, "„%s” mieści się" % ResultPanel.line_text(line))
	return true


## Serwer liczy to samo: tabela technologii i zaokrąglenie w dół w migracji.
func test_matches_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var percents := FileAccess.get_file_as_string("res://supabase/migrations/20270617100000_age_six_army.sql")
	for code: String in TechTree.WOUNDED_PERCENT:
		assert_true(percents.contains("('%s', %d)" % [code, int(TechTree.WOUNDED_PERCENT[code])]), "%s w migracji" % code)
	assert_true(sql.contains("v_fallen - (v_fallen * new.attacker_wounded_pct) / 100"), "w dół, osobno w oddziale")
	return true



## Po fali okna wyniku nie ma: ranni stoją przy poległych w pasku komunikatu jako „(+N)”
## (grillowanie #108, runda 2), a najdłuższy komunikat dalej się mieści.
func test_wave_message_healed() -> bool:
	var reward := PveWaves.reward(4)
	var none: Array[int] = []
	assert_eq(Hud.fallen_text(30, 3), "polegli: 30 (+3)", "ranni przy poległych")
	assert_eq(Hud.fallen_text(30, 0), "polegli: 30", "bez rannych bez dopisku")
	assert_true(MAIN.wave_end_message(4, true, reward, 30, 3).contains("polegli: 30 (+3). +"), "wygrana z nagrodą")
	assert_true(MAIN.wave_end_message(4, false, none, 30, 3).contains("polegli: 30 (+3)."), "przegrana")
	assert_true(MAIN.wave_end_message(4, true, none, 30, 3).contains("polegli: 30 (+3)."), "bez nagrody")
	assert_true(TutorialGoals.done_message(reward, 30, 3).contains("polegli: 30 (+3). +"), "koniec samouczka")
	for t: String in [MAIN.wave_end_message(4, true, reward, 30, 3), MAIN.wave_end_message(4, false, none, 30, 3),
			MAIN.wave_end_message(4, true, none, 30, 3), TutorialGoals.done_message(reward, 30, 3),
			TutorialGoals.done_message(none, 30, 3)]:
		assert_true(PixelFont.text_width(t) <= Hud.MESSAGE_MAX_WIDTH, "„%s” mieści się w pasku" % t)
	return true


## Wynik ataku czekający w pliku (#99) pamięta rannych do okna wyniku; plik sprzed #108 bez pola daje 0.
func test_pending_finish_keeps_healed() -> bool:
	var path := "user://test_wounded_attack_result.json"
	PendingFinish.clear(path)
	var r := BattleResult.new()
	r.won = true
	r.percent = 60
	r.stars = [true, false, false] as Array[bool]
	r.loot = [10, 0, 0, 0] as Array[int]
	var p := PendingFinish.new()
	p.body = AttackFinish.request(ATTACK, r, 3, [5] as Array[int])
	p.fallen = 9
	p.healed = 1
	assert_eq(p.write(path), OK, "zapis")
	var back := PendingFinish.read(path)
	assert_eq(back.healed, 1, "ranni po ponownym starcie")
	assert_eq(back.fallen, 9, "polegli po leczeniu")
	var old := p.to_dict()
	old.erase("healed")
	assert_eq(PendingFinish.from_dict(old).healed, 0, "stary plik bez pola")
	old["healed"] = -4
	assert_eq(PendingFinish.from_dict(old).healed, 0, "ujemna liczba z pliku")
	PendingFinish.clear(path)
	return true


## Wpis w weryfikacji (#417) pamięta rannych do okna poprawionego wyniku; plik sprzed #108 bez pola daje 0.
func test_verify_wait_keeps_healed() -> bool:
	var path := "user://test_wounded_verify.json"
	VerifyWait.clear(path)
	var r := BattleResult.new()
	r.won = true
	r.percent = 60
	r.stars = [true, false, false] as Array[bool]
	r.loot = [10, 0, 0, 0] as Array[int]
	var w := VerifyWait.new()
	w.add(AttackFinish.request(ATTACK, r, 3, [5] as Array[int]), false, -1, 9, 1_800_000_000, 1)
	assert_eq(w.write(path), OK, "zapis")
	var back := VerifyWait.read(path)
	assert_eq(back.find(ATTACK).healed, 1, "ranni po ponownym starcie")
	var old := w.to_dict()
	((old["entries"] as Array)[0] as Dictionary).erase("healed")
	assert_eq(VerifyWait.from_dict(old).find(ATTACK).healed, 0, "stary plik bez pola")
	VerifyWait.clear(path)
	return true

func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)
