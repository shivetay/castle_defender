extends TestCase
## Perki władcy epoki IV (#644, ADR 0203): poziom 4 linii (A65 Pogromca murów, O31 Niezłomny, G34 Uczony, U17 Charyzma).
## Blokady, efekty w bitwie, badaniach i gospodarce, determinizm i zgodność liczb z migracją serwera.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const P := RulerPerks.Perk
const RR := Research.Result
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270513100000_ruler_perks_age_four.sql"
const LEVEL_FOUR: Array[String] = ["A65", "O31", "G34", "U17"]


func _done(codes: Array) -> Dictionary:
	var d := {}
	for c: String in codes:
		d[c] = true
	return d


func _battle(attackers: Array, defenders: Array, seed_value: int = 1, defender_perk: int = P.NONE) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate_core(1337))
	grid.ruler_perk = defender_perk
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create_squads(grid, objective, attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int, squad: int = 1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			return f
	return null


func _squads(b: Battle, side: int) -> Array[int]:
	var out: Array[int] = []
	for f in b.fighters:
		if f.side == side and not out.has(f.squad):
			out.append(f.squad)
	return out


func test_level_four_techs() -> bool:
	for line in RulerPerks.LINES.size():
		var codes: Array = RulerPerks.LINES[line]
		assert_true(codes.size() >= 4, "linia %d ma co najmniej 4 poziomy" % line)
		var top: String = codes[3]
		assert_eq(top, LEVEL_FOUR[line], "poziom 4 linii %d" % line)
		assert_eq(TechTree.age(top), 3, "%s w epoce IV" % top)
		assert_eq(TechTree.requires(top), [codes[2] as String] as Array[String], "%s wymaga poziomu 3" % top)
		assert_true(not TechTree.is_key(top), "%s bez ★" % top)
		assert_true(PixelFont.wrap(TechTree.effect(top), 288).size() <= 2, "opis %s w dwóch liniach" % top)
	assert_eq(TechTree.branch("A65"), TechTree.Branch.ATTACK, "Pogromca murów w Ataku")
	assert_eq(TechTree.branch("O31"), TechTree.Branch.DEFENSE, "Niezłomny w Obronie")
	assert_eq(TechTree.branch("G34"), TechTree.Branch.ECONOMY, "Uczony w Gospodarce")
	assert_eq(TechTree.branch("U17"), TechTree.Branch.UTILITY, "Charyzma w Użytecznych")
	return true


## Poziom 4 działa od epoki IV i wymaga niższych poziomów; poniżej epoki IV działa poziom 3.
func test_level_four_from_research() -> bool:
	assert_eq(RulerPerks.from_done(_done(["A60", "A61", "A62", "A65"]), 3), P.BREAKER, "Pogromca murów")
	assert_eq(RulerPerks.from_done(_done(["O23", "O24", "O28", "O31"]), 3), P.STALWART, "Niezłomny")
	assert_eq(RulerPerks.from_done(_done(["G25", "G26", "G27", "G34"]), 3), P.SCHOLAR, "Uczony")
	assert_eq(RulerPerks.from_done(_done(["U14", "U15", "U16", "U17"]), 3), P.CHARISMA, "Charyzma")
	assert_eq(RulerPerks.from_done(_done(["A60", "A61", "A62", "A65"]), 2), P.SIEGER, "poziom 4 w epoce III nie działa")
	assert_eq(RulerPerks.from_done(_done(["G25", "G26", "G34"]), 3), P.BUILDER, "poziom 4 bez poziomu 3")
	assert_eq(RulerPerks.from_done(_done(["U14", "U15", "U16", "U17", "A63"]), 3), P.HEALER, "zamiana zastępuje poziom 4")
	var r := Research.new()
	for code: String in ["G25", "G26", "G27"]:
		r.done[code] = true
	assert_eq(r.check("G34", 2), RR.WRONG_AGE, "G34 dopiero w epoce IV")
	assert_eq(r.check("G34", 3), RR.OK, "G34 w epoce IV po G27")
	assert_eq(r.check("A65", 3), RR.RULER_PERK_LOCKED, "poziom 4 innej linii zablokowany")
	return true


## Efekty poziomu 4 w liczbach (TYMCZASOWE, ADR 0203).
func test_effects() -> bool:
	assert_true(RulerPerks.has_conqueror(P.BREAKER), "Pogromca murów z Zdobywcą")
	assert_eq(RulerPerks.pvp_loot(100, P.BREAKER), 115, "Pogromca murów z Łupieżcą")
	assert_eq(RulerPerks.attacker_hp_percent(U.TREBUCHET, P.BREAKER), 115, "Pogromca murów: machina +15%")
	assert_eq(RulerPerks.building_damage_percent(P.BREAKER), 115, "Pogromca murów: budynki +15% obrażeń")
	for p: int in [P.NONE, P.CONQUEROR, P.LOOTER, P.SIEGER, P.HEALER]:
		assert_eq(RulerPerks.building_damage_percent(p), 100, "%d bez premii w budynki" % p)
	assert_eq(RulerPerks.steward_hp_percent(P.STALWART), 120, "Niezłomny: budynki +20%")
	assert_eq(RulerPerks.STALWART_SHIELD_HOURS, 12, "tarcza Niezłomnego 12 h")
	assert_eq(BattleResult.SHIELD_HOURS, 8, "zwykła tarcza 8 h")
	assert_eq(RulerPerks.production_bonus(P.SCHOLAR), RulerPerks.THRIFTY_PRODUCTION_BONUS, "Uczony z Gospodarnym")
	assert_eq(RulerPerks.build_time_ms(1000, P.SCHOLAR), 900, "Uczony z Budowniczym")
	assert_eq(RulerPerks.reward_gold(50, P.SCHOLAR), 55, "Uczony z Kupcem")
	assert_eq(RulerPerks.beloved_morale(P.CHARISMA), 20, "Charyzma: +20 morale załogi")
	assert_eq(RulerPerks.attack_morale(P.CHARISMA), 10, "Charyzma: +10 morale w ataku")
	for p: int in [P.NONE, P.BELOVED_3, P.LORD]:
		assert_eq(RulerPerks.attack_morale(p), 0, "%d bez morale w ataku" % p)
	return true


## Uczony: badania zaczęte z perkiem trwają 85% czasu, w dół do pełnych sekund; samo G34 trwa pełny czas.
func test_scholar_research_time() -> bool:
	assert_eq(RulerPerks.research_time_ms(93000, P.SCHOLAR), 79000, "93 s × 85% = 79,05 s → 79 s")
	assert_eq(RulerPerks.research_time_ms(60000, P.SCHOLAR), 51000, "60 s × 85% = 51 s")
	assert_eq(RulerPerks.research_time_ms(93000, P.MERCHANT), 93000, "Kupiec bez skrócenia")
	var r := Research.new()
	for code: String in ["G25", "G26", "G27"]:
		r.done[code] = true
	assert_eq(r.time_of("G34"), ResearchConfig.tech_time_ms("G34"), "G34 przed perkiem: pełny czas")
	assert_eq(r.time_of("A4"), ResearchConfig.tech_time_ms("A4"), "Kupiec: pełny czas")
	r.done["G34"] = true
	assert_eq(r.ruler_perk(), P.SCHOLAR, "perk z badań")
	for code: String in ["A1", "A4", "S14", "G10"]:
		var full := ResearchConfig.tech_time_ms(code)
		@warning_ignore("integer_division")
		assert_eq(r.time_of(code), full * 85 / 100 / 1000 * 1000, "%s: 85%% w pełnych sekundach" % code)
	var e := Economy.new(0)
	e.capacities.fill(10000000)
	for res in EconomyConfig.count():
		e.amounts[res] = 1000000
	assert_eq(r.start("A1", 3, e, 0), RR.OK, "badanie z Uczonym")
	assert_eq(r.jobs[0].duration_ms, RulerPerks.research_time_ms(ResearchConfig.tech_time_ms("A1"), P.SCHOLAR), "krótszy czas")
	return true


## Pogromca murów: każde uderzenie atakującego w budynek +15% po Zdobywcy; obrońca bez premii.
func test_breaker_hits_buildings_harder() -> bool:
	var siege := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var breaker := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	siege.set_ruler_perk(SIDE.ATTACKER, P.SIEGER)
	breaker.set_ruler_perk(SIDE.ATTACKER, P.BREAKER)
	var f := _first(siege, SIDE.ATTACKER)
	var g := _first(breaker, SIDE.ATTACKER)
	assert_true(siege.squad_morale(SIDE.ATTACKER, 1) <= BattleConfig.MORALE_HIGH, "bez premii wysokiego morale")
	var s: Battle.Structure = siege.structures[siege.objective]
	var t: Battle.Structure = breaker.structures[breaker.objective]
	@warning_ignore("integer_division")
	assert_eq(breaker.structure_hit(g, t), siege.structure_hit(f, s) * 115 / 100, "uderzenie w budynek +15%")
	var d := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]], 1, P.BREAKER)
	var plain := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	assert_eq(d.structure_hit(_first(d, SIDE.DEFENDER), d.structures[d.objective] as Battle.Structure),
			plain.structure_hit(_first(plain, SIDE.DEFENDER), plain.structures[plain.objective] as Battle.Structure),
			"perk obrońcy nie zmienia jego uderzeń")
	return true


## Charyzma: +10 morale oddziałów ataku na start; drugie ustawienie perka nic nie dodaje.
func test_charisma_attack_morale() -> bool:
	var plain := _battle([[U.AXE_WARRIOR, 2], [U.SPEARMAN, 2]], [[U.AXE_WARRIOR, 2]])
	var b := _battle([[U.AXE_WARRIOR, 2], [U.SPEARMAN, 2]], [[U.AXE_WARRIOR, 2]])
	b.set_ruler_perk(SIDE.ATTACKER, P.CHARISMA)
	b.set_ruler_perk(SIDE.ATTACKER, P.CHARISMA)
	for squad in _squads(plain, SIDE.ATTACKER):
		assert_eq(b.squad_morale(SIDE.ATTACKER, squad), plain.squad_morale(SIDE.ATTACKER, squad)
				+ RulerPerks.CHARISMA_ATTACK_MORALE, "oddział %d: +10 morale" % squad)
	for squad in _squads(plain, SIDE.DEFENDER):
		assert_eq(b.squad_morale(SIDE.DEFENDER, squad), plain.squad_morale(SIDE.DEFENDER, squad), "załoga bez zmian")
	var crew := _battle([[U.AXE_WARRIOR, 2]], [[U.AXE_WARRIOR, 2]], 1, P.CHARISMA)
	var beloved := _battle([[U.AXE_WARRIOR, 2]], [[U.AXE_WARRIOR, 2]], 1, P.BELOVED_3)
	for squad in _squads(crew, SIDE.DEFENDER):
		assert_eq(crew.squad_morale(SIDE.DEFENDER, squad), beloved.squad_morale(SIDE.DEFENDER, squad),
				"załoga z Charyzmą jak z Ukochanym władcą III")
	return true


## Nowe perki zmieniają przebieg bitwy, a ten sam seed i perk dają ten sam przebieg.
func test_new_perks_are_deterministic() -> bool:
	var army := [[U.AXE_WARRIOR, 6], [U.SPEARMAN, 4], [U.RAM, 1]]
	var crew := [[U.AXE_WARRIOR, 6], [U.SHIELDBEARER, 4]]
	for perk: int in [P.BREAKER, P.CHARISMA]:
		var base := _battle(army, crew, 7)
		base.set_ruler_perk(SIDE.ATTACKER, P.SIEGER if perk == P.BREAKER else P.BELOVED_3)
		base.run()
		var a := _battle(army, crew, 7)
		a.set_ruler_perk(SIDE.ATTACKER, perk)
		a.run()
		var again := _battle(army, crew, 7)
		again.set_ruler_perk(SIDE.ATTACKER, perk)
		again.run()
		assert_true(a.checksum() != base.checksum(), "%s zmienia przebieg" % RulerPerks.NAMES[perk])
		assert_eq(again.checksum(), a.checksum(), "%s: ten sam seed, ten sam przebieg" % RulerPerks.NAMES[perk])
	for perk: int in [P.STALWART, P.CHARISMA]:
		var d := _battle(army, crew, 7, perk)
		d.run()
		var d2 := _battle(army, crew, 7, perk)
		d2.run()
		var plain := _battle(army, crew, 7)
		plain.run()
		assert_true(d.checksum() != plain.checksum(), "%s zmienia obronę" % RulerPerks.NAMES[perk])
		assert_eq(d2.checksum(), d.checksum(), "%s deterministycznie" % RulerPerks.NAMES[perk])
	return true


## Panel władcy (#658): poziom 4 pokazuje nazwę i opis jak niższe poziomy.
func test_panel_level_four() -> bool:
	var r := Research.new()
	for code: String in ["U14", "U15", "U16", "U17"]:
		r.done[code] = true
	assert_eq(RulerPanel.tech_name(r, 3), "Charyzma", "nazwa perka poziomu 4")
	assert_eq(RulerPanel.effect_line(r, 3), "+20 morale załogi, +10 w ataku", "efekt perka poziomu 4")
	assert_eq(RulerPanel.tech_name(r, 2), "Ukochany władca III", "w epoce III działa poziom 3")
	return true


## Serwer (migracja *_ruler_perks_age_four.sql) liczy perk, łup, złoto, produkcję, czas badań i tarczę tymi samymi
## liczbami co gra.
func test_server_constants_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# epoka V (#47) dopisała poziom 5 w nowej migracji; tu porównujemy cztery pierwsze poziomy
	var lines: Array = []
	var line_perks: Array = []
	for line in RulerPerks.LINES.size():
		lines.append((RulerPerks.LINES[line] as Array).slice(0, 4))
		line_perks.append((RulerPerks.LINE_PERKS[line] as Array).slice(0, 4))
	assert_true(sql.contains("LINES = %s" % JSON.stringify(lines).replace(",", ", ")), "linie w komentarzu")
	assert_true(sql.contains("LINE_PERKS = %s" % str(line_perks)), "stany linii w komentarzu")
	var values: Array[String] = []
	for line in RulerPerks.LINES.size():
		var row: Array = RulerPerks.LINES[line]
		var perks: Array = RulerPerks.LINE_PERKS[line]
		values.append("('%s', '%s', '%s', '%s', %d, %d, %d, %d)" % [row[0], row[1], row[2], row[3], perks[0], perks[1],
				perks[2], perks[3]])
	assert_true(sql.contains("(values %s)" % ", ".join(values)), "linie w funkcji")
	assert_true(sql.contains("private.castle_age(p_data) >= %d then l.perk4" % TechTree.age("A65")), "poziom 4 od epoki IV")
	assert_true(sql.contains("check (attacker_ruler_perk between -1 and %d)" % P.CHARISMA), "zakres stanów")
	assert_true(sql.contains("BREAKER = %d, BREAKER_BUILDING_PERCENT = %d" % [P.BREAKER, RulerPerks.BREAKER_BUILDING_PERCENT]),
			"Pogromca murów w komentarzu")
	assert_true(sql.contains("STALWART = %d, STALWART_SHIELD_HOURS = %d" % [P.STALWART, RulerPerks.STALWART_SHIELD_HOURS]),
			"Niezłomny w komentarzu")
	assert_true(sql.contains("SCHOLAR = %d, SCHOLAR_RESEARCH_PERCENT = %d" % [P.SCHOLAR, RulerPerks.SCHOLAR_RESEARCH_PERCENT]),
			"Uczony w komentarzu")
	assert_true(sql.contains("CHARISMA = %d" % P.CHARISMA), "Charyzma w komentarzu")
	assert_eq(sql.count("a.attacker_ruler_perk in (%d, %d, %d)" % [P.LOOTER, P.SIEGER, P.BREAKER]), 2,
			"Łupieżca z Oblegającym i Pogromcą murów w end_attack i attack_loot")
	assert_eq(sql.count("in (%d, %d)" % [P.MERCHANT, P.SCHOLAR]), 3, "Kupiec z Uczonym: bot w end_attack, attack_loot, fala")
	assert_eq(sql.count("in (%d, %d, %d, %d)" % [P.THRIFTY, P.BUILDER, P.MERCHANT, P.SCHOLAR]), 3,
			"Gospodarny w produkcji i żywności")
	assert_true(sql.contains("select p_ms * %d / 100 / 1000 * 1000" % RulerPerks.SCHOLAR_RESEARCH_PERCENT), "czas Uczonego")
	assert_eq(sql.count("castle_ruler_perk(p_castle) = %d and v_code <> '%s'" % [P.SCHOLAR, LEVEL_FOUR[2]]), 1,
			"kredyt badania w toku z Uczonym")
	assert_true(sql.contains("= %d or private.castle_ruler_perk(p_new) = %d" % [P.SCHOLAR, P.SCHOLAR]), "ulga Uczonego")
	assert_true(sql.contains(") = %d\n    then %d else %d end" % [P.STALWART, RulerPerks.STALWART_SHIELD_HOURS,
			BattleResult.SHIELD_HOURS]), "tarcza Niezłomnego")
	assert_eq(sql.count("make_interval(hours => private.defense_shield_hours(a.defender_id))"), 2,
			"tarcza w end_attack i apply_attack_outcome")
	assert_true(sql.contains("v_percent >= %d" % BattleResult.SHIELD_PERCENT), "próg tarczy")
	return true
