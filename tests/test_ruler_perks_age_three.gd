extends TestCase
## Perki władcy epoki III (#39, ADR 0054): poziom 3 linii (Oblegający, Gospodarz grodu III, Kupiec, Ukochany
## władca III), S14 Kancelaria władcy (koszt i czas ×3) i silniejsze perki zamiany (A63 Wódz-uzdrowiciel,
## O29 Pan na zamku) za 500 zł przy perku z linii. Blokady, efekty w bitwie i gospodarce, determinizm
## i zgodność liczb z migracją serwera.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const P := RulerPerks.Perk
const RR := Research.Result
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261202150000_ruler_perks_age_three.sql"


func _done(codes: Array) -> Dictionary:
	var d := {}
	for c: String in codes:
		d[c] = true
	return d


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


func _rich() -> Economy:
	var e := Economy.new(0)
	e.capacities.fill(10000000)
	for res in EconomyConfig.count():
		e.amounts[res] = 1000000
	return e


func _battle(attackers: Array, defenders: Array, seed_value: int = 1, defender_perk: int = P.NONE) -> Battle:
	var grid := _grid()
	grid.ruler_perk = defender_perk
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int, squad: int = 1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			return f
	return null


## Badania do S14 włącznie (S1, S3, S5) i wybrana linia `line_codes`.
func _research(line_codes: Array) -> Research:
	var r := Research.new()
	for code: String in ["S1", "S3", "S5", "S14"]:
		r.done[code] = true
	for code: String in line_codes:
		r.done[code] = true
	return r


func test_level_three_and_swap_techs() -> bool:
	for line in RulerPerks.LINES.size():
		var top: String = RulerPerks.LINES[line][2]
		assert_eq(TechTree.age(top), 2, "%s w epoce III" % top)
	for code: String in RulerPerks.SWAP_CODES:
		assert_eq(TechTree.age(code), 2, "%s w epoce III" % code)
		assert_eq(TechTree.requires(code), [RulerPerks.SWAP_TECH] as Array[String], "%s wymaga S14" % code)
		assert_eq(RulerPerks.line_of(code), -1, "%s poza liniami" % code)
		assert_true(RulerPerks.is_swap(code), "%s to perk zamiany" % code)
	assert_eq(TechTree.requires("S14"), ["S5"] as Array[String], "S14 wymaga S5 Doktryna")
	assert_eq(TechTree.branch("S14"), TechTree.Branch.SPECIAL, "S14 w gałęzi Specjalne")
	assert_eq(TechTree.branch("A63"), TechTree.Branch.ATTACK, "Wódz-uzdrowiciel w Ataku")
	assert_eq(TechTree.branch("O29"), TechTree.Branch.DEFENSE, "Pan na zamku w Obronie")
	assert_true(not TechTree.is_key("S14"), "S14 bez ★")
	for code: String in ["A62", "O28", "G27", "U16", "S14", "A63", "O29"]:
		assert_true(PixelFont.wrap(TechTree.effect(code), 288).size() <= 2, "opis %s w dwóch liniach" % code)
	return true


## Poziom 3 działa od epoki III i wymaga niższych poziomów.
func test_level_three_from_research() -> bool:
	assert_eq(RulerPerks.from_done(_done(["A60", "A61", "A62"]), 2), P.SIEGER, "Oblegający")
	assert_eq(RulerPerks.from_done(_done(["O23", "O24", "O28"]), 2), P.STEWARD_3, "Gospodarz grodu III")
	assert_eq(RulerPerks.from_done(_done(["G25", "G26", "G27"]), 2), P.MERCHANT, "Kupiec")
	assert_eq(RulerPerks.from_done(_done(["U14", "U15", "U16"]), 2), P.BELOVED_3, "Ukochany władca III")
	assert_eq(RulerPerks.from_done(_done(["A60", "A61", "A62"]), 1), P.LOOTER, "poziom 3 w epoce II nie działa")
	assert_eq(RulerPerks.from_done(_done(["A60", "A62"]), 2), P.CONQUEROR, "poziom 3 bez poziomu 2")
	var r := Research.new()
	r.done["G25"] = true
	r.done["G26"] = true
	assert_eq(r.check("G27", 1), RR.WRONG_AGE, "G27 dopiero w epoce III")
	assert_eq(r.check("G27", 2), RR.OK, "G27 w epoce III po G26")
	assert_eq(r.check("A62", 2), RR.RULER_PERK_LOCKED, "poziom 3 innej linii zablokowany")
	return true


## S14 kosztuje i trwa 3 razy więcej niż zwykła technologia epoki III.
func test_chancery_costs_triple() -> bool:
	var r := Research.new()
	var plain := ResearchConfig.cost(2, 0)
	var cost := r.cost_of("S14")
	for res in plain.size():
		assert_eq(cost[res], plain[res] * 3, "surowiec %d ×3" % res)
	assert_eq(cost, [4800, 3600, 2400, 0] as Array[int], "4800/3600/2400")
	assert_eq(r.time_of("S14"), ResearchConfig.time_ms(2) * 3, "6 h")
	assert_eq(r.time_of("S14"), 6 * 3600 * 1000, "6 h w ms")
	assert_eq(r.cost_of("S5"), plain, "S5 bez zmian")
	assert_eq(r.cost_of("A63"), plain, "perk zamiany bez perka z linii: zwykły koszt")
	return true


## Zamiana perka z linii na perk zamiany kosztuje 500 zł; bez perka z linii jest bez opłaty.
func test_swap_costs_gold_only_with_line() -> bool:
	var r := _research(["A60", "A61"])
	var price := r.cost_of("O29")
	assert_eq(price[EconomyConfig.Res.GOLD], RulerPerks.SWAP_GOLD, "500 zł za zamianę")
	assert_eq(RulerPerks.SWAP_GOLD, 500, "liczba z ustaleń")
	var e := _rich()
	var gold := e.amounts[EconomyConfig.Res.GOLD]
	assert_eq(r.start("O29", 2, e, 0), RR.OK, "zamiana na Pana na zamku")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], gold - 500, "pobrane 500 zł")
	r.update(r.finish_ms())
	assert_eq(RulerPerks.from_research(r, 2), P.LORD, "działa perk zamiany, nie Łupieżca")
	var poor := _research(["A60"])
	var empty := _rich()
	empty.amounts[EconomyConfig.Res.GOLD] = 499
	assert_eq(poor.start("A63", 2, empty, 0), RR.NO_RESOURCES, "bez 500 zł nie ma zamiany")
	var fresh := _research([])
	assert_eq(fresh.cost_of("A63")[EconomyConfig.Res.GOLD], 0, "zamek bez perka: bez opłaty")
	return true


## Perk zamiany blokuje wszystkie linie i drugi perk zamiany; perk z linii zostawia perki zamiany otwarte.
func test_swap_locks() -> bool:
	var r := _research(["U14"])
	assert_eq(r.check("A63", 2), RR.OK, "perk z linii: zamiana dostępna")
	assert_eq(r.check("O29", 2), RR.OK, "oba perki zamiany do wyboru")
	var e := _rich()
	assert_eq(r.start("A63", 2, e, 0), RR.OK, "badanie A63")
	assert_eq(r.check("O29", 2), RR.RULER_PERK_LOCKED, "w toku: drugi perk zamiany zablokowany")
	r.update(r.finish_ms())
	for code: String in ["U15", "U16", "A60", "O23", "G25", "O29"]:
		assert_eq(r.check(code, 2), RR.RULER_PERK_LOCKED, "%s zablokowana po zamianie" % code)
	assert_eq(ResearchPanel.state_text(r, "U15", 2, 0), "inny perk władcy", "stan na kafelku")
	assert_eq(RulerPerks.from_done(_done(["A63", "O29"]), 2), P.NONE, "oba perki zamiany (zapis spoza gry): brak")
	assert_eq(RulerPerks.from_done(_done(["U14", "U15", "U16", "A63"]), 2), P.HEALER, "zamiana zastępuje linię")
	assert_eq(RulerPerks.from_done(_done(["O29"]), 1), P.NONE, "perk zamiany poniżej epoki III nie działa")
	var no_s14 := Research.new()
	no_s14.done["S5"] = true
	assert_eq(no_s14.check("A63", 2), RR.MISSING_REQUIREMENTS, "bez S14 nie ma zamiany")
	return true


## Efekty poziomu 3 i perków zamiany w liczbach.
func test_effects() -> bool:
	assert_eq(RulerPerks.steward_hp_percent(P.STEWARD_3), 120, "Gospodarz grodu III +20%")
	assert_eq(RulerPerks.steward_hp_percent(P.LORD), 115, "Pan na zamku +15%")
	assert_eq(RulerPerks.beloved_morale(P.BELOVED_3), 20, "Ukochany władca III +20")
	assert_eq(RulerPerks.beloved_morale(P.LORD), 15, "Pan na zamku +15 morale")
	assert_true(RulerPerks.has_conqueror(P.SIEGER) and RulerPerks.has_conqueror(P.HEALER), "+10% obrażeń")
	assert_true(not RulerPerks.has_conqueror(P.LORD), "Pan na zamku bez premii ataku")
	assert_eq(RulerPerks.pvp_loot(100, P.SIEGER), 115, "Oblegający z Łupieżcą")
	assert_eq(RulerPerks.pvp_loot(100, P.HEALER), 100, "Wódz-uzdrowiciel bez łupu")
	assert_eq(RulerPerks.production_bonus(P.MERCHANT), RulerPerks.THRIFTY_PRODUCTION_BONUS, "Kupiec z Gospodarnym")
	assert_eq(RulerPerks.build_time_ms(1000, P.MERCHANT), 900, "Kupiec z Budowniczym")
	assert_eq(RulerPerks.reward_gold(50, P.MERCHANT), 55, "Kupiec +10% złota")
	assert_eq(RulerPerks.reward_gold(15, P.MERCHANT), 16, "w dół: 16,5 → 16")
	assert_eq(RulerPerks.reward_gold(50, P.BUILDER), 50, "Budowniczy bez złota")
	assert_eq(RulerPerks.attacker_hp_percent(U.TREBUCHET, P.SIEGER), 115, "machina +15%")
	assert_eq(RulerPerks.attacker_hp_percent(U.AXE_WARRIOR, P.SIEGER), 100, "piechota bez premii")
	assert_eq(RulerPerks.heal_amount(60), 1, "1% z 60 to co najmniej 1")
	assert_eq(RulerPerks.heal_amount(300), 3, "1% z 300")
	return true


## Kupiec: +10% złota z łupu z zamku-bota i z nagrody za falę PvE, przed doktryną Kupiecką.
func test_merchant_gold_rewards() -> bool:
	var gold := EconomyConfig.Res.GOLD
	assert_eq(PveWaves.reward(4, CastleDoctrine.Doctrine.NONE, P.MERCHANT)[gold], 55, "fala 50 → 55")
	assert_eq(PveWaves.reward(4, CastleDoctrine.Doctrine.MERCHANT, P.MERCHANT)[gold], 60, "z Kupiecką 55 → 60")
	assert_eq(PveWaves.reward(4, CastleDoctrine.Doctrine.NONE, P.THRIFTY), PveWaves.REWARDS[4] as Array, "inny perk")
	var plain := BattleResult.new()
	plain.won = true
	plain.percent = 100
	plain.compute_loot(39, false)
	var merchant := BattleResult.new()
	merchant.won = true
	merchant.percent = 100
	merchant.compute_loot(39, false, CastleDoctrine.Doctrine.NONE, P.MERCHANT)
	assert_eq(merchant.loot[gold], plain.loot[gold] * 110 / 100, "złoto bota +10%")
	for res in gold:
		assert_eq(merchant.loot[res], plain.loot[res], "inne surowce bez zmian")
	return true


## Oblegający: machiny atakującego mają +15% pełnej wytrzymałości, także gdy perk przychodzi po create.
func test_sieger_strengthens_engines() -> bool:
	var b := _battle([[U.TREBUCHET, 1], [U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var engine := _first(b, SIDE.ATTACKER, 1)
	var axe := _first(b, SIDE.ATTACKER, 2)
	assert_eq(engine.hp, UnitTypes.hp(U.TREBUCHET), "bez perka zwykła wytrzymałość")
	b.set_ruler_perk(SIDE.ATTACKER, P.SIEGER)
	assert_eq(engine.hp, UnitTypes.hp(U.TREBUCHET) * 115 / 100, "Trebusz +15%")
	assert_eq(b.max_hp_of(engine), engine.hp, "pełna wytrzymałość")
	assert_eq(axe.hp, UnitTypes.hp(U.AXE_WARRIOR), "piechota bez premii")
	var d := _battle([[U.AXE_WARRIOR, 1]], [[U.TREBUCHET, 1]], 1, P.SIEGER)
	assert_eq(_first(d, SIDE.DEFENDER).hp, UnitTypes.hp(U.TREBUCHET), "obrońca bez premii")
	return true


## Wódz-uzdrowiciel: co 2 s każda żywa jednostka atakującego odzyskuje 1% pełnej wytrzymałości, do pełnej.
func test_healer_heals_attackers() -> bool:
	var every := RulerPerks.HEALER_EVERY_S * BattleConfig.TICK_HZ
	var plain := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var b := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	b.set_ruler_perk(SIDE.ATTACKER, P.HEALER)
	for battle: Battle in [plain, b]:
		_first(battle, SIDE.ATTACKER).hp = 10
		_first(battle, SIDE.DEFENDER).hp = 10
	for i in every - 1:
		plain.step()
		b.step()
	assert_eq(_first(b, SIDE.ATTACKER).hp, _first(plain, SIDE.ATTACKER).hp, "przed 2 s bez leczenia")
	plain.step()
	b.step()
	var heal := RulerPerks.heal_amount(UnitTypes.hp(U.AXE_WARRIOR))
	assert_eq(_first(b, SIDE.ATTACKER).hp, _first(plain, SIDE.ATTACKER).hp + heal, "po 2 s +1% wytrzymałości")
	assert_eq(_first(b, SIDE.DEFENDER).hp, _first(plain, SIDE.DEFENDER).hp, "obrońca się nie leczy")
	var full := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	full.set_ruler_perk(SIDE.ATTACKER, P.HEALER)
	var whole := _first(full, SIDE.ATTACKER)
	for i in every:
		full.step()
	assert_eq(whole.hp, full.max_hp_of(whole), "pełna wytrzymałość nie rośnie")
	return true


## Nowe perki zmieniają przebieg bitwy, a ten sam seed i perk dają ten sam przebieg.
func test_new_perks_are_deterministic() -> bool:
	var army := [[U.AXE_WARRIOR, 6], [U.SPEARMAN, 4], [U.RAM, 1]]
	var crew := [[U.AXE_WARRIOR, 6], [U.SHIELDBEARER, 4]]
	var plain := _battle(army, crew, 7)
	plain.run()
	for perk: int in [P.HEALER, P.SIEGER]:
		var a := _battle(army, crew, 7)
		a.set_ruler_perk(SIDE.ATTACKER, perk)
		a.run()
		var again := _battle(army, crew, 7)
		again.set_ruler_perk(SIDE.ATTACKER, perk)
		again.run()
		assert_true(a.checksum() != plain.checksum(), "%s zmienia przebieg" % RulerPerks.NAMES[perk])
		assert_eq(again.checksum(), a.checksum(), "%s: ten sam seed, ten sam przebieg" % RulerPerks.NAMES[perk])
	for perk: int in [P.LORD, P.STEWARD_3, P.BELOVED_3]:
		var d := _battle(army, crew, 7, perk)
		d.run()
		var d2 := _battle(army, crew, 7, perk)
		d2.run()
		assert_true(d.checksum() != plain.checksum(), "%s zmienia obronę" % RulerPerks.NAMES[perk])
		assert_eq(d2.checksum(), d.checksum(), "%s deterministycznie" % RulerPerks.NAMES[perk])
	return true


## Panel władcy: wiersz zamiany pokazuje cenę przy perku z linii i wybrany perk po zamianie.
func test_panel_swap_row() -> bool:
	var view := Vector2(320, 180)
	var swap_row := RulerPerks.LINES.size()
	assert_eq(RulerPanel.row_count(), 5, "4 linie i zamiana")
	assert_eq(RulerPanel.row_label(Research.new(), swap_row), "Zamiana S14 > A63 / O29", "przed wyborem")
	var line := _research(["A60"])
	assert_eq(RulerPanel.row_label(line, swap_row), "Zamiana S14 > A63 / O29: 500 zł", "cena zamiany")
	line.done["A63"] = true
	assert_eq(RulerPanel.row_label(line, swap_row), "Zamiana S14 > A63 / O29: A63", "po zamianie")
	assert_eq(RulerPanel.row_label(line, 0), "Zdobywca A60 > A61 > A62: zamieniona", "linia zamieniona")
	assert_eq(RulerPanel.row_label(line, 1), "Gospodarz grodu O23 > O24 > O28: zablokowana", "inna linia")
	assert_true(RulerPanel.row_chosen(line, swap_row) and not RulerPanel.row_chosen(line, 0), "podświetlona zamiana")
	assert_true(RulerPanel.row_locked(line, 0), "zamieniona linia przyciemniona")
	assert_eq(RulerPanel.tech_line(line, 2), RulerPanel.TECH_LINE % "Wódz-uzdrowiciel", "działa perk zamiany")
	var close := RulerPanel.close_rect(view)
	assert_true(close.end.y <= view.y - 12, "Zamknij z dala od dolnej krawędzi")
	for i in RulerPanel.row_count():
		var rect := RulerPanel.line_rect(view, i)
		assert_true(rect.end.y < close.position.y, "wiersz %d nad Zamknij" % i)
	return true


## Serwer (migracja *_ruler_perks_age_three.sql) liczy perk, koszt S14 i opłatę tymi samymi liczbami co gra.
func test_server_constants_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("LINES = %s" % JSON.stringify(RulerPerks.LINES).replace(",", ", ")), "linie w komentarzu")
	assert_true(sql.contains("LINE_PERKS = %s" % str(RulerPerks.LINE_PERKS)), "stany linii w komentarzu")
	assert_true(sql.contains("SWAP_CODES = %s" % JSON.stringify(RulerPerks.SWAP_CODES).replace(",", ", ")), "perki zamiany")
	assert_true(sql.contains("SWAP_PERKS = %s" % str(RulerPerks.SWAP_PERKS)), "stany zamiany")
	assert_true(sql.contains("SWAP_GOLD = %d" % RulerPerks.SWAP_GOLD), "opłata w komentarzu")
	assert_true(sql.contains("COST_FACTOR = %s" % JSON.stringify(TechTree.COST_FACTOR).replace(":", ": ")), "mnożnik S14")
	var values: Array[String] = []
	for line in RulerPerks.LINES.size():
		var row: Array = RulerPerks.LINES[line]
		var perks: Array = RulerPerks.LINE_PERKS[line]
		values.append("('%s', '%s', '%s', %d, %d, %d)" % [row[0], row[1], row[2], perks[0], perks[1], perks[2]])
	assert_true(sql.contains("(values %s)" % ", ".join(values)), "linie w funkcji")
	assert_true(sql.contains("check (attacker_ruler_perk between -1 and %d)" % (RulerPerks.count() - 1)), "zakres stanów")
	assert_eq(sql.count("in (%d, %d, %d)" % [P.THRIFTY, P.BUILDER, P.MERCHANT]), 3, "Gospodarny w produkcji i żywności")
	assert_true(sql.contains("a.attacker_ruler_perk in (%d, %d)" % [P.LOOTER, P.SIEGER]), "Łupieżca z Oblegającym")
	assert_true(sql.contains("MERCHANT = %d, MERCHANT_GOLD_PERCENT = %d" % [P.MERCHANT, RulerPerks.MERCHANT_GOLD_PERCENT]),
			"Kupiec w komentarzu")
	return true
