extends TestCase
## Pomocnicy oddziałów (#1343, ADR 0234): Drabiniarz, Cyrulik, Cieśla, Kopacz i Kot idą w ataku pojedynczo zaraz za swoim
## oddziałem jak Dobosz: nie walczą, nie zajmują miejsca w fali i nie mają rozkazu.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270614100000_squad_helpers.sql"
## Najnowsze `private.helper_units` i `private.helper_fits` (#1090: Pontonier, ADR 0235).
const FITS_MIGRATION := "res://supabase/migrations/20270615100000_powder_miner_pontoneer.sql"
const PGTAP := "res://supabase/tests/database/squad_helpers_test.sql"


func _battle(army: Array, seed_value: int = 1343, defenders: Array = [], moat_row: int = -1) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var b := Battle.create_squads(grid, objective, army, defenders, SPAWN, seed_value)
	if moat_row >= 0:
		for x in 64:
			b.moat[Vector2i(x, moat_row)] = 1
	return b


func _of(b: Battle, squad: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == SIDE.ATTACKER and f.squad == squad:
			return f
	return null


func _put(f: Battle.Fighter, cx: int, cy: int) -> void:
	f.x = cx * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = cy * BattleConfig.SUB + BattleConfig.SUB / 2


func _run(b: Battle, seconds: int) -> void:
	for i in seconds * BattleConfig.TICK_HZ:
		b.step()


func _near(b: Battle, d: Battle.Fighter, squad: int, cells: int) -> bool:
	return b.fighters.any(func(f: Battle.Fighter) -> bool:
		return f.side == SIDE.ATTACKER and f.squad == squad and f.alive() and absi(f.cell().x - d.cell().x) <= cells \
				and absi(f.cell().y - d.cell().y) <= cells)


func test_who_helps_whom() -> bool:
	var fits := func(helper: int, hosts: Array) -> Array:
		return hosts.filter(func(h: int) -> bool: return AttackPlan.helper_fits(helper, h))
	var hosts := [U.AXE_WARRIOR, U.HALBERDIER, U.ARCHER, U.RIDER, U.RAM, U.BALLISTA, U.FIRE_RAISER]
	assert_eq(fits.call(U.LADDERMAN, hosts), [U.AXE_WARRIOR, U.HALBERDIER], "Drabiniarz: piechota lekka i ciężka")
	assert_true(AttackPlan.helper_fits(U.MANTLET, U.RAM) and not AttackPlan.helper_fits(U.MANTLET, U.AXE_WARRIOR), "Kot: Taran")
	for h: int in [U.BARBER_SURGEON, U.CARPENTER, U.DIGGER, U.DRUMMER]:
		assert_true(AttackPlan.helper_fits(h, U.FIRE_RAISER) and not AttackPlan.helper_fits(h, U.RAM), "ludzie tak, machiny nie")
	assert_true(not AttackPlan.is_helper(U.FIRE_RAISER), "Podpalacz walczy sam")
	assert_true(not AttackPlan.helper_fits(U.BARBER_SURGEON, U.CARPENTER), "pomocnik nie ma pomocnika")
	return true


func test_limits_per_wave() -> bool:
	var f := U.HALBERDIER
	var ok := func(units: Array[int], sizes: Array[int]) -> bool: return AttackPlan.helpers_ok(units, sizes)
	var four: Array[int] = [f, U.DRUMMER, f, U.DRUMMER, f, U.LADDERMAN, f, U.CARPENTER]
	assert_true(ok.call(four, [8] as Array[int]), "4 pomocników, w tym 2 Doboszów")
	four.append_array([f, U.DIGGER] as Array[int])
	assert_true(not ok.call(four, [10] as Array[int]), "piąty w fali nie")
	assert_true(ok.call(four, [8, 2] as Array[int]), "w drugiej fali tak")
	assert_eq(AttackPlan.slots_in(four, 1, 10), 5, "limit liczy same oddziały")
	return true


func test_follow_and_do_not_fight() -> bool:
	for unit: int in [U.LADDERMAN, U.BARBER_SURGEON, U.CARPENTER, U.DIGGER]:
		var b := _battle([[U.HALBERDIER, 3], [unit, 1]])
		_run(b, 8)
		var d := _of(b, 2)
		assert_true(_near(b, d, 1, 2), "%s przy oddziale" % UnitTypes.unit_name(unit))
		assert_eq(d.target, 0, "%s nie walczy" % UnitTypes.unit_name(unit))
		for x in b.fighters:
			if x.squad == 1 and x.side == SIDE.ATTACKER:
				x.hp = 0
		b.step()
		assert_true(b.winner != Battle.Winner.NONE, "sam %s nie przedłuża bitwy" % UnitTypes.unit_name(unit))
	return true


func test_mantlet_sets_the_pace() -> bool:
	var b := _battle([[U.RAM, 1], [U.MANTLET, 1]])
	var ram := _of(b, 1)
	assert_eq(b.step_of(ram), mini(b._base_step(ram), b._base_step(_of(b, 2))), "tempo wolniejszego")
	_run(b, 10)
	assert_true(_near(b, _of(b, 2), 1, BattleConfig.MANTLET_RADIUS), "Taran zostaje pod osłoną")
	return true


func test_carpenter_and_digger_open_the_moat() -> bool:
	var bridge := _battle([[U.HALBERDIER, 3], [U.CARPENTER, 1]], 1343, [], 50)
	_run(bridge, 40)
	assert_true(bridge.bridges.size() >= 1 and bridge.filled.is_empty(), "Cieśla: kładka")
	var fill := _battle([[U.HALBERDIER, 3], [U.DIGGER, 1]], 1343, [], 50)
	_run(fill, 40)
	assert_true(fill.filled.size() >= 1 and fill.bridges.is_empty(), "Kopacz: zasypana kratka")
	assert_true(fill._moat_jobs.is_empty() and _of(fill, 2).cell().y < 48, "Kopacz po pracy idzie za oddziałem")
	return true


## Kładka jest dla ludzi, a zasypana fosa także dla machin.
func test_machines_need_a_filled_moat() -> bool:
	var moved: Array[int] = []
	for way in 3:
		var b := _battle([[U.RAM, 1]], 1343, [], 50)
		var ram := _of(b, 1)
		_put(ram, 32, 50)
		if way > 0:
			(b.bridges if way == 1 else b.filled)[Vector2i(32, 50)] = true
		var y := ram.y
		b._move_toward(ram, ram.x, ram.y - 40 * BattleConfig.SUB)
		moved.append(y - ram.y)
	assert_eq(moved[0], moved[1], "kładka machinie nie pomaga")
	assert_true(moved[2] > moved[1], "zasypana fosa bez spowolnienia")
	return true


func test_deterministic() -> bool:
	var runs: Array = []
	for i in 2:
		var b := _battle([[U.HALBERDIER, 5], [U.CARPENTER, 1], [U.MUSKETEER, 5], [U.BARBER_SURGEON, 1], [U.RAM, 1], [U.MANTLET, 1],
				[U.AXE_WARRIOR, 5], [U.DIGGER, 1]], 77, [[U.PIKEMAN, 4], [U.ARCHER, 4]], 50)
		b.set_waves(8, 4)
		runs.append([b.run(), b.checksum()])
	assert_eq(runs[0], runs[1], "ten sam przebieg")
	return true


# --- Skład wyprawy ----------------------------------------------------------------------------------

## Jeden oddział Cieśli daje pomocników kilku oddziałom, a gdy zabraknie wolnych, nikt nie dochodzi.
func test_picker_takes_single_units_from_a_squad() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 5)
	var b := rec.add_squad(U.AXE_WARRIOR, 5)
	var c := rec.add_squad(U.AXE_WARRIOR, 5)
	var w := rec.add_squad(U.CARPENTER, 2)
	var p := ArmyPicker.new()
	p.open(rec, rec.attack_ids(), [[a, b, c]], [3, 60, 300] as Array[int])
	assert_true(not p.rows_order.has(w), "pomocnicy bez kafelka")
	assert_eq([p.set_helper(a, U.CARPENTER), p.set_helper(b, U.CARPENTER)], ["", ""], "dwóch z jednego oddziału")
	assert_eq(p.waves[0], [a, w, b, w, c], "za swoimi oddziałami")
	assert_eq(p.set_helper(c, U.CARPENTER), ArmyPicker.no_free_text(U.CARPENTER), "wolnych brak")
	assert_eq(ArmyPicker.totals(rec, p.waves)[1], 17, "liczy się tylko 2 Cieśli")
	assert_eq(AttackPick.squads_of(rec, p.waves[0] as Array[int]), [[U.AXE_WARRIOR, 5], [U.CARPENTER, 1], [U.AXE_WARRIOR, 5], [U.CARPENTER, 1],
			[U.AXE_WARRIOR, 5]], "armia na serwer")
	var pick := AttackPick.new()
	pick.choose(p.waves, rec.attack_ids())
	pick = AttackPick.from_dict(pick.to_dict())
	assert_eq(pick.resolve_waves(rec, [], [3, 60, 300] as Array[int])[0], [a, w, b, w, c], "wybór przetrwa zapis")
	p.free()
	return true


## Wybór z zapisu sprzed pomocników: dawny zwykły oddział Drabiniarzy wraca do zamku.
func test_old_save_drops_helper_squads() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 5)
	var l := rec.add_squad(U.LADDERMAN, 6)
	var pick := AttackPick.from_dict({"waves": [[a, l]], "chosen": [a, l], "offered": [a, l]})
	assert_eq(pick.resolve_waves(rec, [], [5, 60, 300] as Array[int])[0], [a], "Drabiniarze zostają")
	return true


## Straty: polegli pomocnicy z jednego oddziału sumują się, a ci, którzy zostali w zamku, żyją.
func test_losses_come_off_the_castle_squad() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 5)
	var b := rec.add_squad(U.AXE_WARRIOR, 5)
	var w := rec.add_squad(U.CARPENTER, 6)
	var ids: Array[int] = [a, w, b, w]
	var army := [[U.AXE_WARRIOR, 5], [U.CARPENTER, 1], [U.AXE_WARRIOR, 5], [U.CARPENTER, 1]]
	assert_true(rec.still_has(ids, army), "armia jest w zamku")
	assert_eq(Recruitment.distinct(ids), [a, w, b] as Array[int], "wiersz na oddział")
	assert_eq(rec.left_by_squad(ids, army, [3, 0, 5, 1] as Array[int]), [3, 5, 5] as Array[int], "padł jeden Cieśla z 6")
	return true


## Dwa oddziały Cieśli: pomocnik schodzi najpierw z jednoosobowego, potem z pierwszego z wolnymi. Tak samo liczy serwer
## (`private.attacks_attacker_squads`), więc polegli odejdą z tych samych oddziałów.
func test_canonical_squads_like_server() -> bool:
	var rec := Recruitment.new()
	var a := rec.add_squad(U.AXE_WARRIOR, 5)
	var big := rec.add_squad(U.CARPENTER, 2)
	var one := rec.add_squad(U.CARPENTER, 1)
	var ids: Array[int] = [a, big, a, one, a, big]
	assert_eq(AttackPick.canonical(rec, rec.attack_ids(), [big, big, one] as Array[int]), [one, big, big] as Array[int], "po kolei")
	assert_eq(AttackPick.canonical(rec, rec.attack_ids(), ids).count(big), 2, "nie więcej, niż ich jest")
	return true


## Serwer: te same rodzaje, pary i limity co w grze, nowy układ od symulacji 3000 i nic dla klienta.
func test_server_rules_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	var fits := FileAccess.get_file_as_string(FITS_MIGRATION)
	for list: Array[int] in [BattleConfig.HELPERS, BattleConfig.MANTLET_UNITS, RecruitmentConfig.PIECE_UNITS]:
		var ids := list.duplicate()
		ids.sort()
		assert_true(fits.contains("array%s" % str(ids)), "lista %s" % str(ids))
	assert_true(fits.contains("when %d then private.unit_class(p_host) in (0, 1)" % U.LADDERMAN), "Drabiniarz przy piechocie")
	assert_true(fits.contains("when %d then p_host = any" % U.MANTLET), "Kot przy osłanianych")
	assert_true(fits.contains("when %d then p_host <> %d" % [U.PONTONEER, U.WAGON]), "Pontonier nie przy Wozie")
	assert_true(sql.contains("v_helpers > %d or v_drums > %d" % [BattleConfig.MAX_WAVE_HELPERS, BattleConfig.MAX_WAVE_DRUMMERS]), "limity fali")
	assert_eq(BattleConfig.HELPERS_SIM_VERSION, 3000, "wydanie 0.30.0")
	assert_true(sql.contains("HELPERS_SIM_VERSION = %d" % BattleConfig.HELPERS_SIM_VERSION), "bramka wersji symulacji")
	assert_true(FileAccess.get_file_as_string("res://supabase/migrations/20270617100000_age_six_army.sql").contains("attacker_front between 1 and %d)" % AttackPlan.MAX_WAVE_ENTRIES), "1. fala z pomocnikami")
	assert_eq(AttackPlan.MAX_WAVE_ENTRIES, AttackPlan.MAX_SQUADS + BattleConfig.MAX_WAVE_HELPERS, "wpisy fali")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains(" to public;"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.get_file_as_string(PGTAP).contains("castle_army_pending"), "pgTAP: straty w oddziale zamku")
	return true


## Panel wyboru z najdłuższą listą mieści się między paskami, cele mają co najmniej 12×12, a napisy się nie nakładają.
func test_choice_panel_layout() -> bool:
	var view := Vector2(320, 180)
	var longest := 0
	for host in UnitTypes.count():
		longest = maxi(longest, 1 + BattleConfig.HELPERS.filter(func(h: int) -> bool: return AttackPlan.helper_fits(h, host)).size())
	var box := ArmyPicker.choice_rect(view, longest)
	assert_true(box.position.y - PixelUi.RIBBON_RISE >= Hud.BAR_H and box.end.y <= view.y - Hud.BAR_H, "%d wierszy na ekranie: %s" % [longest, box])
	for i in longest:
		var r := ArmyPicker.option_rect(view, longest, i)
		assert_true(r.size.y >= 12 and box.grow(-PixelUi.PANEL_BORDER).encloses(r), "wiersz %d w panelu" % i)
		assert_true(i == 0 or r.position.y >= ArmyPicker.option_rect(view, longest, i - 1).end.y, "wiersze bez nakładania")
	var w := ArmyPicker.option_rect(view, longest, 0).size.x
	for lang: String in ["pl", "en"]:
		TranslationServer.set_locale(lang)
		var right := maxi(PixelFont.text_width(ArmyPicker.free_text(true, 0)), PixelFont.text_width(ArmyPicker.free_text(false, 99)))
		for unit: int in BattleConfig.HELPERS:
			assert_true(ArmyPicker.CHOICE_NAME_X + PixelFont.text_width(UnitTypes.unit_name(unit)) < ArmyPicker.CHOICE_TEXT_X,
					"%s: nazwa %s" % [lang, UnitTypes.unit_name(unit)])
			assert_true(ArmyPicker.CHOICE_TEXT_X + PixelFont.text_width(Lang.t(str(ArmyPicker.HELPER_TEXTS[unit]))) + 2 + right <= w - 4,
					"%s: opis %s" % [lang, Lang.t(str(ArmyPicker.HELPER_TEXTS[unit]))])
			assert_true(PixelFont.text_width(ArmyPicker.no_free_text(unit)) <= 312, "komunikat: %s" % ArmyPicker.no_free_text(unit))
	TranslationServer.set_locale("pl")
	return true


## Cyrulik sam przy oddziale leczy o HELPER_HEAL_HP na sekundę, a obrońca dalej o HEAL_HP.
func test_barber_heals_more_as_helper() -> bool:
	assert_eq(BattleConfig.HELPER_HEAL_HP, 10, "decyzja właścicielki z symulacji")
	var b := _battle([[U.HALBERDIER, 1], [U.BARBER_SURGEON, 1]], 1343, [[U.BARBER_SURGEON, 1]])
	var man := _of(b, 1)
	var healer := _of(b, 2)
	_put(man, 32, 50)
	_put(healer, 33, 50)
	man.hp = 5
	b._healers_act()
	assert_eq(man.hp, 15, "pomocnik leczy o 10")
	for f in b.fighters:
		if f.side == SIDE.DEFENDER:
			assert_eq(b.heal_of(f), BattleConfig.HEAL_HP, "w obronie bez zmian")
	return true
