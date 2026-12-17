extends TestCase
## Manewr Wieża oblężnicza (#458, część #106, ADR 0049): piechota lekka i ciężka wskazuje parametrem `escort` oddział
## z Wieżą. Do SIEGE_TOWER_SEATS piechurów jedzie w Wieży i nikt ich nie trafi, reszta idzie obok. Gdy Wieża dotknie
## muru, wysiada z niej jeden piechur co SIEGE_TOWER_UNLOAD_S za mur, jak po drabinie, i zadanie jest wykonane. Gdy
## Wieża padnie, jadący wysiadają na jej kratce i idą jak w Szturmie z drabinami. Fosa wodna zatrzymuje Wieżę jak
## Taran. Inna jednostka z tym manewrem walczy jak w Szturmie frontalnym. Ten sam seed daje tę samą bitwę, a serwer
## zna te same zakresy i tabele (migracja `*_siege_tower_manoeuvre.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const M := AttackPlan.Manoeuvre
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
## Najnowsze `private.check_plan` i `private.plan_techs_problem` (#1089: manewry 0..13, Wieża oblężnicza z #458 zostaje).
const MIGRATION := "res://supabase/migrations/20270501140000_age_six_artillery.sql"
const FROZEN := 1_000_000


## Zamek: donżon w pierścieniu palisady z bramą w dolnym boku. Zwraca [grid, keep, gate, ring].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(2)
	@warning_ignore("integer_division")
	var gx := ring.position.x + ring.size.x / 2 - 1
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			if y == ring.end.y - 1 and x >= gx and x < gx + 3:
				continue
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 1)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 1)
	var gate := grid.place(Rect2i(gx, ring.end.y - 1, 3, 1), K.GATE, 1)
	return [grid, keep, gate, ring]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Oddział 1: Wieża, oddział 2: `infantry` Toporników z manewrem Wieża oblężnicza (escort 1).
func _battle(c: Array, infantry: int, defenders: Array = [], seed_value: int = 3, spawn: Vector2i = SPAWN) -> Battle:
	var b := Battle.create_squads(c[0], c[1], [[U.SIEGE_TOWER, 1], [U.AXE_WARRIOR, infantry]], defenders, spawn,
			seed_value)
	var p := AttackPlan.new()
	p.add(2, M.SIEGE).escort = 1
	b.set_plan(p)
	return b


func _squad(b: Battle, side: int, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			out.append(f)
	return out


## Puszcza bitwę, aż w Wieży `tower` pojadą wszystkie miejsca (najwyżej `seconds` s); true, gdy pojechały.
func _until_full(b: Battle, tower: Battle.Fighter, seconds: int) -> bool:
	for i in BattleConfig.TICK_HZ * seconds:
		b.step()
		if b.riders(tower) == BattleConfig.SIEGE_TOWER_SEATS:
			return true
	return false


func _climbed(list: Array[Battle.Fighter]) -> int:
	var n := 0
	for f in list:
		if f.climbed:
			n += 1
	return n


# --- Reguły planu ---------------------------------------------------------------------------------------

func test_rules() -> bool:
	assert_eq(M.SIEGE, 10, "numer manewru w zapisie i na serwerze")
	for list: Array in [AttackPlan.MANOEUVRE_NAMES, AttackPlan.MANOEUVRE_AGE, AttackPlan.MANOEUVRE_TECH,
			AttackPlan.MANOEUVRE_DESC, AttackPlan.UNIT_HINTS]:
		assert_eq(list.size(), M.size(), "wpis dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_NAMES[M.SIEGE], "Wieża oblężnicza", "nazwa")
	assert_eq(AttackPlan.MANOEUVRE_AGE[M.SIEGE], 2, "epoka III")
	assert_eq(AttackPlan.MANOEUVRE_TECH[M.SIEGE], "A10", "A10 Wieże oblężnicze")
	assert_true(PixelFont.text_width(AttackPlan.MANOEUVRE_DESC[M.SIEGE])
			<= PixelFont.text_width(AttackPlan.MANOEUVRE_DESC[M.BREACH]) + PixelFont.text_width("ab"), "opis krótki")
	for u in UnitTypes.count():
		var cls := UnitTypes.unit_class(u)
		var infantry := cls == RecruitmentConfig.UnitClass.LIGHT or cls == RecruitmentConfig.UnitClass.HEAVY
		assert_eq(AttackPlan.unit_can(M.SIEGE, u), infantry, "%s: Wieża oblężnicza" % UnitTypes.unit_name(u))
	assert_true(AttackPanel.pick_list(U.AXE_WARRIOR).has(M.SIEGE), "Topornik ma manewr na liście")
	assert_true(not AttackPanel.pick_list(U.SIEGE_TOWER).has(M.SIEGE), "sama Wieża jedzie Szturmem albo Oskrzydleniem")
	assert_eq(TechTree.effect("A10"), "jednostka Wieża oblężnicza, manewr Wieża oblężnicza", "A10 bez „wkrótce”")
	var units: Array[int] = [U.SIEGE_TOWER, U.AXE_WARRIOR, U.ARCHER]
	var a10 := _research(["A10"])
	var p := AttackPlan.new()
	var o := p.add(2, M.SIEGE)
	assert_true(p.problem(3, 2, a10, units).contains("z Wieżą"), "bez oddziału z Wieżą")
	o.escort = 3
	assert_true(p.problem(3, 2, a10, units).contains("z Wieżą"), "oddział bez Wieży")
	o.escort = 2
	assert_true(p.problem(3, 2, a10, units).contains("z Wieżą"), "nie siebie")
	o.escort = 1
	assert_eq(p.problem(3, 2, a10, units), "", "epoka III, A10, oddział z Wieżą: dobrze")
	assert_true(not p.problem(3, 1, a10, units).is_empty(), "nie w epoce II")
	assert_true(p.problem(3, 2, _research([]), units).contains("A10"), "bez A10 komunikat technologii")
	assert_true(p.problem(3, 2, a10, [U.SIEGE_TOWER, U.ARCHER, U.AXE_WARRIOR] as Array[int])
			.contains(AttackPlan.UNIT_HINTS[M.SIEGE]), "strzelcy nie jadą w Wieży")
	var back := AttackPlan.from_server(JSON.parse_string(JSON.stringify(p.to_server())), 3)
	assert_true(back != null and back.order_for(2).manoeuvre == M.SIEGE and back.order_for(2).escort == 1,
			"plan z serwera z manewrem 10 i oddziałem Wieży")
	return true


## Ekran planu: wybór manewru wskazuje oddział z Wieżą, a ponowny wybór przełącza na kolejny; bez Wieży w armii
## rozkaz zostaje bez zmian, a plan bez Wieży wraca do Szturmu.
func test_planner_picks_tower_squad() -> bool:
	var planner := AttackPlanner.new()
	planner.plan = AttackPlan.new()
	planner.squads = [[U.SIEGE_TOWER, 1], [U.AXE_WARRIOR, 3], [U.ARCHER, 3], [U.SIEGE_TOWER, 1]]
	planner.age = 2
	planner.research = _research(["A10", "A21"])
	var units := AttackPlanner.unit_list(planner.squads)
	AttackPlanner.fit_plan(planner.plan, 4, units)
	planner.selected = 2
	var panel := AttackPanel.new()
	panel.planner = planner
	panel.choose(M.SIEGE)
	var o := planner.plan.order_for(2)
	assert_eq(o.manoeuvre, M.SIEGE, "manewr wybrany")
	assert_eq(o.escort, 1, "pierwszy oddział z Wieżą")
	panel.choose(M.SIEGE)
	assert_eq(o.escort, 4, "ponowny wybór: kolejna Wieża, bez strzelców")
	assert_eq(AttackPlanner.describe(o)[0], "Wieża oddziału 4", "opis rozkazu")
	assert_eq(planner.plan.problem(4, 2, planner.research, units), "", "plan poprawny")
	panel.choose(M.COVER)
	assert_eq(o.escort, 4, "Osłona zostaje przy wskazanym oddziale")
	panel.choose(M.COVER)
	assert_eq(o.escort, 1, "Osłona wskazuje każdy oddział, bez siebie")
	var no_tower: Array[int] = [U.AXE_WARRIOR, U.AXE_WARRIOR, U.ARCHER]
	planner.squads = [[U.AXE_WARRIOR, 3], [U.AXE_WARRIOR, 3], [U.ARCHER, 3]]
	o.manoeuvre = M.FRONTAL
	o.escort = 0
	panel.choose(M.SIEGE)
	assert_eq(o.manoeuvre, M.FRONTAL, "bez Wieży w armii rozkaz bez zmian")
	o.manoeuvre = M.SIEGE
	o.escort = 1
	AttackPlanner.fit_plan(planner.plan, 3, no_tower)
	assert_eq(o.manoeuvre, M.FRONTAL, "Wieża zniknęła z armii: Szturm frontalny")
	assert_eq(o.escort, 0, "bez oddziału Wieży")
	panel.free()
	planner.free()
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

## W Wieży jedzie SIEGE_TOWER_SEATS piechurów, reszta idzie obok; jadących nie trafia wieża drewniana, strzelcy ani
## obszar Perriery, a Wieża i idący obok dostają.
func test_riders_untargetable() -> bool:
	var c := _castle()
	var b := _battle(c, BattleConfig.SIEGE_TOWER_SEATS + 2, [[U.ARCHER, 2], [U.PERRIER, 1]])
	var tower := _squad(b, SIDE.ATTACKER, 1)[0]
	var axes := _squad(b, SIDE.ATTACKER, 2)
	var archer := _squad(b, SIDE.DEFENDER, 1)[0]
	var perrier := _squad(b, SIDE.DEFENDER, 2)[0]
	for d in _squad(b, SIDE.DEFENDER, 1) + _squad(b, SIDE.DEFENDER, 2):
		d.stun = FROZEN
	assert_true(_until_full(b, tower, 60), "Wieża pełna")
	var riders: Array[Battle.Fighter] = []
	var walkers: Array[Battle.Fighter] = []
	for f in axes:
		if f.aboard == tower.id:
			riders.append(f)
		else:
			walkers.append(f)
	assert_eq(riders.size(), BattleConfig.SIEGE_TOWER_SEATS, "do 6 w środku")
	assert_eq(walkers.size(), 2, "reszta idzie obok")
	for f in riders:
		assert_eq(f.cell(), tower.cell(), "jedzie na miejscu Wieży")
	# wieża drewniana: bije Wieżę oblężniczą, nie jadących w niej
	var c2 := _castle()
	var r2: Rect2i = c2[3]
	var tw := (c2[0] as BuildGrid).place(Rect2i(r2.end.x + 2, r2.end.y - 2, 1, 1), K.TOWER, 1)
	var v := Battle.create_squads(c2[0], c2[1], [[U.SIEGE_TOWER, 1], [U.AXE_WARRIOR, 2]], [], SPAWN, 3)
	var t2 := _squad(v, SIDE.ATTACKER, 1)[0]
	t2.x = (r2.end.x + 4) * BattleConfig.SUB + BattleConfig.SUB / 2
	t2.y = r2.end.y * BattleConfig.SUB + BattleConfig.SUB / 2
	for f in _squad(v, SIDE.ATTACKER, 2):
		f.aboard = t2.id
		f.x = t2.x
		f.y = t2.y
	var s: Battle.Structure = v.structures[tw]
	for i in 5:
		s.cooldown = 0
		v._tower_act(s)
	assert_true(t2.hp < UnitTypes.hp(U.SIEGE_TOWER), "Wieża dostaje")
	for f in _squad(v, SIDE.ATTACKER, 2):
		assert_eq(f.hp, UnitTypes.hp(U.AXE_WARRIOR), "jadący cały po strzałach wieży")
	# strzelec i Perriera: jadących nie wybierają, a obszar ich omija
	archer.x = tower.x
	archer.y = tower.y - 2 * BattleConfig.SUB
	for f in riders:
		assert_true(b._enemy_for(archer) != f, "strzelec nie widzi jadącego")
	b._area_hit(perrier, tower.cell())
	for f in riders:
		assert_eq(f.hp, UnitTypes.hp(U.AXE_WARRIOR), "obszar Perriery omija jadących")
	assert_true(tower.hp < UnitTypes.hp(U.SIEGE_TOWER), "Wieża w obszarze dostaje")
	assert_true(b._attacker_on([tower.cell()]) != riders[0] and b._attacker_on([tower.cell()]) == tower,
			"pułapka widzi Wieżę, nie jadących")
	return true


## Wieża dotyka muru: jadący, a po nich idący obok, schodzą za mur jeden na sekundę; zadanie wykonane.
func test_unload_behind_wall() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var b := _battle(c, BattleConfig.SIEGE_TOWER_SEATS + 2)
	var tower := _squad(b, SIDE.ATTACKER, 1)[0]
	var axes := _squad(b, SIDE.ATTACKER, 2)
	var key := Battle._squad_key(SIDE.ATTACKER, 2)
	var first := -1
	var last := -1
	var count := 0
	var gaps_ok := true
	for i in BattleConfig.TICK_HZ * 200:
		b.step()
		var n := _climbed(axes)
		if n > count:
			assert_eq(n - count, 1, "jeden naraz")
			if first < 0:
				first = b.tick
				assert_true(b.tower_wall(tower) != null, "Wieża stoi przy murze")
				assert_eq(b.riders(tower), BattleConfig.SIEGE_TOWER_SEATS - 1, "najpierw jadący")
			elif b.tick - last < BattleConfig.SIEGE_TOWER_UNLOAD_S * BattleConfig.TICK_HZ:
				gaps_ok = false
			last = b.tick
			count = n
		if count == axes.size():
			break
	assert_true(first >= 0, "ktoś wszedł na mur")
	assert_true(b._sq_done.has(key), "zadanie wykonane")
	assert_true(gaps_ok, "najwyżej jeden na sekundę")
	assert_eq(count, axes.size(), "idący obok też wysiadają przez Wieżę")
	assert_eq(b.riders(tower), 0, "Wieża pusta")
	for f in axes:
		assert_true(ring.grow(-1).has_point(f.cell()), "za murem: %s" % f.cell())
	return true


## Wieża pada po drodze: jadący wysiadają na jej kratce i idą jak w Szturmie z drabinami na najbliższy mur.
func test_tower_killed_riders_take_ladders() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var b := _battle(c, BattleConfig.SIEGE_TOWER_SEATS)
	var tower := _squad(b, SIDE.ATTACKER, 1)[0]
	var axes := _squad(b, SIDE.ATTACKER, 2)
	assert_true(_until_full(b, tower, 60), "Wieża pełna")
	assert_true(b.tower_wall(tower) == null, "jeszcze w drodze")
	var at := tower.cell()
	b._hurt(tower, FROZEN)
	b.step()
	for f in axes:
		assert_eq(f.aboard, 0, "wysiadł")
		assert_true(f.bailed, "z rozbitej Wieży")
		assert_true(absi(f.cell().x - at.x) <= 1 and absi(f.cell().y - at.y) <= 1, "na kratce Wieży")
	var key := Battle._squad_key(SIDE.ATTACKER, 2)
	for i in BattleConfig.TICK_HZ * 120:
		b.step()
		if _climbed(axes) == axes.size():
			break
	assert_eq(_climbed(axes), axes.size(), "weszli po drabinach")
	assert_true(b._sq_done.has(key), "zadanie wykonane")
	var inside := 0
	for f in axes:
		inside += 1 if ring.grow(-1).has_point(f.cell()) else 0
	assert_true(inside > 0, "za murem")
	return true


## Fosa wodna przed lewym bokiem pierścienia: Wieża jadąca na ten bok jej nie przejedzie (jak Taran, ADR 0037), więc
## stoi i nikt z niej nie wysiada; bez fosy dojeżdża i piechota wchodzi na mur.
func test_water_moat_blocks_tower() -> bool:
	var runs: Array[int] = []
	for moat: bool in [true, false]:
		var c := _castle()
		var ring: Rect2i = c[3]
		var grid: BuildGrid = c[0]
		if moat:
			for y in range(ring.position.y - 1, ring.end.y + 1):
				assert_true(grid.place(Rect2i(ring.position.x - 1, y, 1, 1), K.WATER_MOAT, 11) != 0, "fosa przy boku")
		@warning_ignore("integer_division")
		var side := Vector2i(ring.position.x, ring.position.y + ring.size.y / 2)
		var b := _battle(c, BattleConfig.SIEGE_TOWER_SEATS, [], 3, Vector2i(side.x - 20, side.y))  # wejście z lewej
		b.plan.add(1, M.FRONTAL, side)
		var tower := _squad(b, SIDE.ATTACKER, 1)[0]
		var start := tower.cell()
		var touched := false
		for i in BattleConfig.TICK_HZ * 170:
			b.step()
			touched = touched or b.tower_wall(tower) != null
		if moat:
			assert_true(not b.water_moat.is_empty(), "fosa zalewowa w bitwie")
			assert_true(b._ram_astar.is_point_solid(Vector2i(ring.position.x - 1, ring.position.y + 2)), "fosa nieprzejezdna")
			assert_eq(tower.cell(), start, "Wieża stoi za fosą")
			assert_true(not touched, "Wieża nie dotknęła muru")
		else:
			assert_true(touched, "bez fosy Wieża dojeżdża")
		runs.append(_climbed(_squad(b, SIDE.ATTACKER, 2)))
	assert_eq(runs[0], 0, "z fosą nikt nie wszedł na mur")
	assert_true(runs[1] > 0, "bez fosy piechota wchodzi na mur")
	return true


## Strzelec z tym manewrem (np. zmieniony klient) walczy jak w Szturmie frontalnym, a piechota bez żywej Wieży
## w oddziale `escort` (brak, nie Wieża, padła) idzie jak w Szturmie z drabinami.
func test_fallbacks() -> bool:
	var cases := [
		[[[U.ARCHER, 3], [U.SIEGE_TOWER, 1]], 2, M.FRONTAL],
		[[[U.AXE_WARRIOR, 4], [U.ARCHER, 2]], 2, M.LADDERS],
		[[[U.AXE_WARRIOR, 4]], 0, M.LADDERS],
		[[[U.AXE_WARRIOR, 4], [U.SIEGE_TOWER, 1]], 2, M.LADDERS],
	]
	for i in cases.size():
		var cs: Array = cases[i]
		var sums: Array[int] = []
		for m: int in [M.SIEGE, int(cs[2])]:
			var c := _castle()
			var b := Battle.create_squads(c[0], c[1], cs[0], [[U.ARCHER, 2]], SPAWN, 5)
			var p := AttackPlan.new()
			p.add(1, m).escort = int(cs[1]) if m == M.SIEGE else 0
			b.set_plan(p)
			if i == 3:
				b._hurt(_squad(b, SIDE.ATTACKER, 2)[0], FROZEN)  # Wieża padła przed startem
			b.run(BattleConfig.TICK_HZ * 60)
			sums.append(b.checksum())
		assert_eq(sums[0], sums[1], "przypadek %d: jak %s" % [i, AttackPlan.MANOEUVRE_NAMES[int(cs[2])]])
	return true


func _siege(seed_value: int) -> Battle:
	var c := _castle()
	var b := Battle.create_squads(c[0], c[1], [[U.SIEGE_TOWER, 2], [U.AXE_WARRIOR, 8], [U.SHIELDBEARER, 6]],
			[[U.ARCHER, 3], [U.SHIELDBEARER, 3]], SPAWN, seed_value)
	var p := AttackPlan.new()
	p.add(1, M.FLANK)
	p.add(2, M.SIEGE).escort = 1
	p.add(3, M.SIEGE).escort = 1
	b.set_plan(p)
	return b


func test_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for run in 2:
		var b := _siege(41)
		winners.append(b.run())
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	var other := _siege(42)
	other.run()
	assert_true(other.checksum() != sums[0], "inny seed, inny przebieg")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

func test_server_migration_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var last := AttackPlan.MANOEUVRE_NAMES.size() - 1
	assert_true(last >= M.SIEGE and M.SIEGE == 10, "Wieża oblężnicza ma numer 10 w zakresie serwera")
	assert_true(sql.contains("private.json_int(e -> 'manoeuvre', 0, %d) is not null" % last), "zakres w check_plan")
	assert_true(sql.contains("m := private.json_int(e -> 'manoeuvre', 0, %d);" % last), "zakres w plan_techs_problem")
	assert_true(sql.contains("MANOEUVRE_AGE = %s" % str(AttackPlan.MANOEUVRE_AGE)), "epoki w komentarzu")
	assert_true(sql.contains("(array%s)[m + 1] > coalesce(p_age, 0)" % str(AttackPlan.MANOEUVRE_AGE)), "epoki w funkcji")
	assert_true(sql.contains("MANOEUVRE_TECH = %s" % JSON.stringify(AttackPlan.MANOEUVRE_TECH).replace(",", ", ")),
			"technologie w komentarzu")
	assert_true(sql.contains("v_tech := (array%s)[m + 1]" % str(AttackPlan.MANOEUVRE_TECH).replace("\"", "'")),
			"technologie w funkcji")
	assert_true(sql.contains("v_unit in (%d, %d)" % [AttackPlan.COVER_ENGINES[0], AttackPlan.COVER_ENGINES[1]])
			and sql.contains("v_tech := '%s'" % AttackPlan.COVER_ENGINE_TECH), "Osłona machin zostaje")
	assert_true(sql.contains("private.json_int(e -> 'escort', 1, p_squads)"), "escort w zakresie armii")
	assert_true(sql.contains("private.plan_techs_problem(p_plan, p_done, p_age, null::jsonb)"), "wersja bez armii")
	for key in AttackPlan.ORDER_KEYS:
		if key == "hold":
			continue  # ręczny postój Ostrzału jest w `*_fire_hold.sql` (#730, test_fire_hold)
		assert_true(sql.contains("'%s'" % key), "klucz %s" % key)
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(sql.contains("revoke all on function private.check_plan(jsonb, integer) from public, anon, authenticated"),
			"revoke check_plan")
	return true
