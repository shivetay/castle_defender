extends TestCase
## Perki władcy epoki V (#47, ADR 0224): poziom 5 linii (A66 Strateg, O32 Mistrz fortyfikacji, G35 Szafarz, U18 Żelazna
## dyscyplina). Blokady, efekty w bitwie i magazynach, odczyt zapisu, determinizm i zgodność liczb z migracją serwera.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const P := RulerPerks.Perk
const RR := Research.Result
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20270602100000_ruler_perks_age_five.sql"
const LEVEL_FIVE: Array[String] = ["A66", "O32", "G35", "U18"]
const NEW_PERKS: Array[int] = [P.STRATEGIST, P.FORTIFIER, P.STOREKEEPER, P.DISCIPLINE]


func _done(codes: Array) -> Dictionary:
	var d := {}
	for c: String in codes:
		d[c] = true
	return d


## Zamek z Dworem, Magazynem oraz palisadą i bramą pod Dworem, z perkiem obrońcy `perk`.
func _grid(perk: int = P.NONE) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.ruler_perk = perk
	var manor := grid.manor_spot(64)
	assert_true(grid.place(manor, K.MANOR, 21) > 0, "Dwór stoi")
	assert_true(_place_near(grid, K.WAREHOUSE, manor), "Magazyn stoi")
	# brama pierwsza, bo postawiona na palisadzie zastępuje jej odcinek
	assert_true(_place_near(grid, K.GATE, manor), "brama stoi")
	assert_true(_place_near(grid, K.PALISADE, manor), "palisada stoi")
	return grid


## Stawia budynek na pierwszym dozwolonym miejscu wokół prostokąta `r`.
func _place_near(grid: BuildGrid, kind: int, r: Rect2i) -> bool:
	for y in range(r.position.y - 6, r.end.y + 6):
		for x in range(r.position.x - 6, r.end.x + 6):
			if grid.place(Rect2i(Vector2i(x, y), BuildingTypes.size_of(kind)), kind) > 0:
				return true
	return false


func _battle(attackers: Array, defenders: Array, seed_value: int = 1, defender_perk: int = P.NONE) -> Battle:
	var grid := _grid(defender_perk)
	return Battle.create_squads(grid, grid.manor_id(), attackers, defenders, SPAWN, seed_value)


func _first(b: Battle, side: int, squad: int = 1) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			return f
	return null


## Średnie trafienie jednostki `f` o bazie 1000 w wielu rzutach (rozrzut 90–110% się uśrednia).
func _mean_strike(b: Battle, f: Battle.Fighter) -> int:
	var sum := 0
	for i in 2000:
		sum += b._strike(f, 1000, 100)
	@warning_ignore("integer_division")
	return sum / 2000


## Poziom 5 każdej linii: epoka V, wymaga poziomu 4, stany działają od epoki V, a zamiana zastępuje także poziom 5.
func test_level_five_lines() -> bool:
	for line in RulerPerks.LINES.size():
		var codes: Array = RulerPerks.LINES[line]
		assert_eq(codes.size(), 5, "linia %d ma 5 poziomów" % line)
		var code: String = codes[4]
		assert_eq(code, LEVEL_FIVE[line], "kod poziomu 5")
		assert_eq(TechTree.age(code), 4, "%s w epoce V" % code)
		assert_eq(TechTree.requires(code), [codes[3]] as Array[String], "%s wymaga poziomu 4" % code)
		assert_eq(TechTree.branch(code), TechTree.branch(codes[0] as String), "%s w gałęzi linii" % code)
		assert_eq(ResearchConfig.tech_cost(code)[EconomyConfig.Res.GOLD], 0, "%s bez złota" % code)
		assert_eq(RulerPerks.from_done(_done(codes), 4), NEW_PERKS[line], "stan poziomu 5 linii %d" % line)
		assert_eq(RulerPerks.from_done(_done(codes), 3), int(RulerPerks.LINE_PERKS[line][3]), "w epoce IV działa poziom 4")
		assert_eq(RulerPerks.from_done(_done(codes.slice(0, 3) + [code]), 4), int(RulerPerks.LINE_PERKS[line][2]),
				"poziom 5 bez poziomu 4 nie działa")
		assert_eq(RulerPerks.from_done(_done(codes + ["A63"]), 4), P.HEALER, "zamiana zastępuje poziom 5")
		var r := Research.new()
		for c: String in codes.slice(0, 4):
			r.done[c] = true
		assert_eq(r.check(code, 4), RR.OK, "%s do zbadania w epoce V" % code)
		assert_eq(r.check(code, 3), RR.WRONG_AGE, "%s nie w epoce IV" % code)
		assert_eq(r.check(LEVEL_FIVE[(line + 1) % 4], 4), RR.RULER_PERK_LOCKED, "inna linia zablokowana")
	return true


## Poziom 5 zachowuje wszystkie efekty poziomu 4.
func test_level_four_effects_stay() -> bool:
	assert_true(RulerPerks.has_conqueror(P.STRATEGIST) and RulerPerks.has_looter(P.STRATEGIST), "Strateg: Zdobywca i Łupieżca")
	assert_eq(RulerPerks.attacker_hp_percent(U.TREBUCHET, P.STRATEGIST), 115, "Strateg: machiny +15%")
	assert_eq(RulerPerks.building_damage_percent(P.STRATEGIST), 115, "Strateg: budynki +15% obrażeń")
	assert_eq(RulerPerks.steward_hp_percent(P.FORTIFIER), 120, "Mistrz fortyfikacji: budynki +20%")
	assert_eq(RulerPerks.production_bonus(P.STOREKEEPER), 10, "Szafarz: produkcja")
	assert_eq(RulerPerks.build_time_ms(1000, P.STOREKEEPER), 900, "Szafarz: budowa")
	assert_eq(RulerPerks.reward_gold(50, P.STOREKEEPER), 55, "Szafarz: złoto")
	assert_eq(RulerPerks.research_time_ms(93000, P.STOREKEEPER), 79000, "Szafarz: badania")
	assert_eq(RulerPerks.beloved_morale(P.DISCIPLINE), 20, "Dyscyplina: morale załogi")
	assert_eq(RulerPerks.attack_morale(P.DISCIPLINE), 10, "Dyscyplina: morale ataku")
	for p in RulerPerks.count():
		if not NEW_PERKS.has(p):
			assert_eq([RulerPerks.later_wave_percent(p), RulerPerks.fort_hp_percent(p), RulerPerks.capacity_percent(p),
					RulerPerks.rout_morale(p)], [100, 100, 100, BattleConfig.MORALE_ROUT], "%d bez efektów epoki V" % p)
	return true


## Strateg: +10% obrażeń oddziałów z fal 2–4; 1. fala i obrońca bez premii.
func test_strategist_later_waves() -> bool:
	var army := [[U.AXE_WARRIOR, 1], [U.AXE_WARRIOR, 1], [U.AXE_WARRIOR, 1]]
	var b := _battle(army, [[U.AXE_WARRIOR, 1]])
	b.set_ruler_perk(SIDE.ATTACKER, P.STRATEGIST)
	assert_true(b.set_waves(1, 5, [1, 1, 1] as Array[int]), "trzy fale po oddziale")
	var plain := _battle(army, [[U.AXE_WARRIOR, 1]])
	plain.set_ruler_perk(SIDE.ATTACKER, P.BREAKER)
	assert_true(plain.set_waves(1, 5, [1, 1, 1] as Array[int]), "te same fale bez Stratega")
	# rezerwy 2. i 3. fali stoją już na polu, bo limit to 5 oddziałów
	for squad: int in [1, 2, 3]:
		var want := 1000 if squad == 1 else 1100
		assert_true(absi(_mean_strike(b, _first(b, SIDE.ATTACKER, squad)) - want) <= 5, "Strateg, fala %d" % squad)
		assert_true(absi(_mean_strike(plain, _first(plain, SIDE.ATTACKER, squad)) - 1000) <= 5, "Pogromca murów, fala %d" % squad)
	assert_true(absi(_mean_strike(b, _first(b, SIDE.DEFENDER)) - 1000) <= 5, "obrońca bez premii")
	return true


## Mistrz fortyfikacji: umocnienia +20% i jeszcze +10%, reszta budynków tylko +20%. Działa tylko u obrońcy.
func test_fortifier_walls() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]], 1, P.FORTIFIER)
	var plain := _battle([[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var walls := 0
	for id: int in plain.structures:
		var base := plain.structures[id].max_hp
		@warning_ignore("integer_division")
		var want := base * 120 / 100
		if Battle.fortification(plain.structures[id].kind):
			walls += 1
			@warning_ignore("integer_division")
			want = want * 110 / 100
		assert_eq(b.structures[id].max_hp, want, "budynek rodzaju %d" % plain.structures[id].kind)
		assert_eq(b.structures[id].hp, want, "pełna wytrzymałość na start")
	assert_eq(walls, 2, "palisada i brama")
	return true


## Żelazna dyscyplina: oddział łamie się dopiero poniżej 20 morale, w ataku i w obronie; druga strona dalej od 30.
func test_discipline_rout_threshold() -> bool:
	var army := [[U.AXE_WARRIOR, 2]]
	var attack := _battle(army, army)
	attack.set_ruler_perk(SIDE.ATTACKER, P.DISCIPLINE)
	var defense := _battle(army, army, 1, P.DISCIPLINE)
	for case: Array in [[attack, SIDE.ATTACKER, SIDE.DEFENDER], [defense, SIDE.DEFENDER, SIDE.ATTACKER]]:
		var b: Battle = case[0]
		for side: int in [case[1], case[2]]:
			var low := 20 if side == int(case[1]) else 30
			assert_eq(b.rout_morale(side), low, "próg strony %d" % side)
			var f := _first(b, side)
			b.morale[Battle._squad_key(side, 1)] = low
			assert_true(not b.routed(f), "przy %d jeszcze walczy" % low)
			b.morale[Battle._squad_key(side, 1)] = low - 1
			assert_true(b.routed(f), "przy %d się wycofuje" % (low - 1))
	attack.morale[Battle._squad_key(SIDE.ATTACKER, 1)] = 25
	assert_true(attack._squad_fighting(1), "oddział z Osłony też walczy przy 25")
	var sq: Dictionary = attack.squads_view(SIDE.ATTACKER)[0]
	assert_true(BattleView.morale_color(sq) != Palette.ACCENT, "pasek morale zna niższy próg")
	return true


## Szafarz: pojemność Dworu i Magazynów +20% (w dół); złoto dalej bez limitu, okienko surowca tłumaczy premię.
func test_storekeeper_capacity() -> bool:
	var plain := Economy.capacities_for(_grid())
	var more := Economy.capacities_for(_grid(P.STOREKEEPER))
	for res in EconomyConfig.count():
		@warning_ignore("integer_division")
		assert_eq(more[res], plain[res] * 120 / 100, "surowiec %d" % res)
	assert_eq(more[EconomyConfig.Res.GOLD], 0, "złoto bez limitu")
	var lines := "\n".join(InfoText.resource(EconomyConfig.Res.WOOD, _grid(P.STOREKEEPER), null, [0, 0, 0, 0] as Array[int]))
	assert_true(lines.contains("Magazyn ×1: +%d" % EconomyConfig.WAREHOUSE_CAPACITY[0]), "Magazyn bez premii w swojej liczbie")
	assert_true(lines.contains("- władca Szafarz: +%d" % (more[0] - plain[0])), "premia Szafarza osobno")
	return true


## Zbadany Szafarz od razu powiększa magazyny, a zapis pełnego magazynu wczytuje się bez ucięcia zapasów.
func test_storekeeper_after_research_and_load() -> bool:
	var grid := _grid()
	var research := Research.new()
	for code: String in ["G25", "G26", "G27", "G34"]:
		research.done[code] = true
	grid.ruler_perk = RulerPerks.from_research(research, grid.age())
	var e := Economy.new(0)
	e.capacities.fill(100_000_000)
	for res in EconomyConfig.count():
		e.amounts[res] = 10_000_000
	assert_eq(research.start("G35", grid.age(), e, 0), RR.OK, "badanie Szafarza")
	e.amounts.fill(0)
	var queue := BuildQueue.new()
	var before := Economy.capacities_for(grid)[EconomyConfig.Res.WOOD]
	queue.update(research.jobs[0].finish_ms(), grid, e, research)
	assert_eq(grid.ruler_perk, P.STOREKEEPER, "perk po badaniu")
	@warning_ignore("integer_division")
	assert_eq(e.capacity(EconomyConfig.Res.WOOD), before * 120 / 100, "większy magazyn od chwili ukończenia")
	e.amounts[EconomyConfig.Res.WOOD] = e.capacity(EconomyConfig.Res.WOOD)
	var full := e.amounts[EconomyConfig.Res.WOOD]
	var data := SaveGame.to_dict(1337, grid, e, queue, research)
	var s := SaveGame.from_dict(data, e.last_update_ms)
	assert_true(s != null, "zapis się wczytuje")
	assert_eq(s.grid.ruler_perk, P.STOREKEEPER, "perk po odczycie")
	assert_eq(s.economy.capacity(EconomyConfig.Res.WOOD), full, "pojemność po odczycie")
	assert_eq(s.economy.amounts[EconomyConfig.Res.WOOD], full, "pełny magazyn bez ucięcia")
	return true


## Morale każdego oddziału strony między progiem Żelaznej dyscypliny a zwykłym (20–30).
func _shake(b: Battle, side: int) -> void:
	for f in b.fighters:
		if f.side == side:
			b.morale[Battle._squad_key(side, f.squad)] = 25


## Nowe perki zmieniają przebieg bitwy, a ten sam seed i perk dają ten sam przebieg.
func test_new_perks_are_deterministic() -> bool:
	var army := [[U.AXE_WARRIOR, 6], [U.SPEARMAN, 4], [U.AXE_WARRIOR, 6]]
	var crew := [[U.AXE_WARRIOR, 8], [U.SHIELDBEARER, 6]]
	for pair: Array in [[P.STRATEGIST, P.BREAKER], [P.DISCIPLINE, P.CHARISMA]]:
		var sums: Array[String] = []
		for perk: int in [pair[0], pair[0], pair[1]]:
			var b := _battle(army, crew, 7)
			b.set_ruler_perk(SIDE.ATTACKER, perk)
			b.set_waves(2, 5)
			if pair[0] == P.DISCIPLINE:
				_shake(b, SIDE.ATTACKER)
			b.run()
			sums.append(str(b.checksum()))
		assert_eq(sums[0], sums[1], "%s w ataku deterministycznie" % RulerPerks.NAMES[pair[0]])
		assert_true(sums[0] != sums[2], "%s zmienia atak" % RulerPerks.NAMES[pair[0]])
	for pair: Array in [[P.FORTIFIER, P.STALWART], [P.DISCIPLINE, P.CHARISMA]]:
		var sums: Array[String] = []
		for perk: int in [pair[0], pair[0], pair[1]]:
			var b := _battle(army, crew, 7, perk)
			if pair[0] == P.DISCIPLINE:
				_shake(b, SIDE.DEFENDER)
			b.run()
			sums.append(str(b.checksum()))
		assert_eq(sums[0], sums[1], "%s w obronie deterministycznie" % RulerPerks.NAMES[pair[0]])
		assert_true(sums[0] != sums[2], "%s zmienia obronę" % RulerPerks.NAMES[pair[0]])
	return true


## Serwer (migracja *_ruler_perks_age_five.sql) liczy perk, łup, złoto, produkcję, czas badań, tarczę i pojemność
## tymi samymi liczbami co gra.
func test_server_constants_match_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("LINES = %s" % JSON.stringify(RulerPerks.LINES).replace(",", ", ")), "linie w komentarzu")
	assert_true(sql.contains("LINE_PERKS = %s" % str(RulerPerks.LINE_PERKS)), "stany linii w komentarzu")
	var values: Array[String] = []
	for line in RulerPerks.LINES.size():
		var row: Array[String] = []
		for code: String in RulerPerks.LINES[line]:
			row.append("'%s'" % code)
		for p: int in RulerPerks.LINE_PERKS[line]:
			row.append(str(p))
		values.append("(%s)" % ", ".join(row))
	assert_true(sql.contains("(values %s)" % ", ".join(values)), "linie w funkcji")
	assert_true(sql.contains("private.castle_age(p_data) >= %d then l.perk5" % TechTree.age("A66")), "poziom 5 od epoki V")
	assert_true(sql.contains("check (attacker_ruler_perk between -1 and %d)" % (RulerPerks.count() - 1)), "zakres stanów")
	assert_eq(sql.count("a.attacker_ruler_perk in (%d, %d, %d, %d)" % [P.LOOTER, P.SIEGER, P.BREAKER, P.STRATEGIST]), 2,
			"łup: end_attack i attack_loot")
	assert_eq(sql.count("in (%d, %d, %d)" % [P.MERCHANT, P.SCHOLAR, P.STOREKEEPER]), 3, "złoto: end_attack, attack_loot, fala")
	assert_eq(sql.count("in (%d, %d, %d, %d, %d)" % [P.THRIFTY, P.BUILDER, P.MERCHANT, P.SCHOLAR, P.STOREKEEPER]), 3,
			"Gospodarny w produkcji i żywności")
	assert_eq(sql.count("in (%d, %d)" % [P.SCHOLAR, P.STOREKEEPER]), 3, "czas badań: ulga (dwa zapisy) i badanie w toku")
	assert_true(sql.contains(") in (%d, %d)\n    then %d else %d end" % [P.STALWART, P.FORTIFIER,
			RulerPerks.STALWART_SHIELD_HOURS, BattleResult.SHIELD_HOURS]), "tarcza Niezłomnego")
	assert_true(sql.contains("case when private.castle_ruler_perk(p_castle) = %d then %d else 100 end / 100" % [P.STOREKEEPER,
			RulerPerks.STOREKEEPER_CAPACITY_PERCENT]), "pojemność Szafarza")
	var levels := str(EconomyConfig.WAREHOUSE_CAPACITY).trim_prefix("[").trim_suffix("]")
	assert_true(sql.contains("(array[%s])[b.level]" % levels), "pojemność Magazynu na poziom")
	var queue_codes: Array[String] = []
	for code in RulerPerks.tech_codes():
		queue_codes.append("'%s'" % code)
	assert_true(sql.contains("if v_queue && array[%s] then" % ", ".join(queue_codes)), "perki władcy poza kolejką badań")
	for code in LEVEL_FIVE:
		assert_true(sql.contains("\"%s\": [%d, [\"%s\"]]" % [code, TechTree.age(code), TechTree.requires(code)[0]]),
				"%s w drzewku serwera" % code)
	return true
