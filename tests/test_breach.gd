extends TestCase
## Wybicie wyłomu (#459, część #106, ADR 0049): Perriera, Mangonela i Trebusz podchodzą na pełny zasięg od wskazanego
## odcinka muru albo bramy i biją tylko go, także gdy inny mur stoi bliżej. Upadek odcinka to wykonane zadanie (start
## „po oddziale”), a potem machiny wybierają cele jak bez rozkazu. Inna jednostka z tym manewrem i cel bez odcinka muru
## walczą jak w Szturmie frontalnym. Ten sam seed daje tę samą bitwę, a serwer zna te same zakresy i tabele
## (migracja `*_breach.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const M := AttackPlan.Manoeuvre
const ST := AttackPlan.Start
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
## Najnowsze `private.check_plan` i `private.plan_techs_problem` (#1089: manewry 0..13, Wybicie wyłomu z #459 zostaje).
const MIGRATION := "res://supabase/migrations/20270501140000_age_six_artillery.sql"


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


## Odcinek palisady w połowie lewego boku pierścienia: dalej od wejścia niż brama i dolny bok.
func _side_cell(c: Array) -> Vector2i:
	var ring: Rect2i = c[3]
	@warning_ignore("integer_division")
	return Vector2i(ring.position.x, ring.position.y + ring.size.y / 2)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _battle(c: Array, attackers: Array, p: AttackPlan, seed_value: int = 3) -> Battle:
	var b := Battle.create_squads(c[0], c[1], attackers, [], SPAWN, seed_value)
	b.set_plan(p)
	return b


func _squad(b: Battle, side: int, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			out.append(f)
	return out


## Puszcza bitwę, aż budynek `s` straci punkty (najwyżej `seconds` s); true, gdy stracił.
func _until_hit(b: Battle, s: Battle.Structure, seconds: int) -> bool:
	for i in BattleConfig.TICK_HZ * seconds:
		b.step()
		if s.hp < s.max_hp:
			return true
	return false


# --- Reguły planu ---------------------------------------------------------------------------------------

func test_rules() -> bool:
	assert_eq(M.BREACH, 9, "numer manewru w zapisie i na serwerze")
	assert_eq(AttackPlan.MANOEUVRE_NAMES.size(), M.size(), "nazwa dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_AGE.size(), M.size(), "epoka dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_TECH.size(), M.size(), "technologia dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_DESC.size(), M.size(), "opis dla każdego manewru")
	assert_eq(AttackPlan.UNIT_HINTS.size(), M.size(), "podpowiedź dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_NAMES[M.BREACH], "Wybicie wyłomu", "nazwa")
	assert_eq(AttackPlan.MANOEUVRE_AGE[M.BREACH], 2, "epoka III")
	assert_eq(AttackPlan.MANOEUVRE_TECH[M.BREACH], "A9", "A9 Machiny przeciwwagowe")
	for u in UnitTypes.count():
		var can := u == U.PERRIER or u == U.MANGONEL or u == U.TREBUCHET or u == U.CULVERIN or u == U.BOMBARD \
				or u == U.TWELVE_POUNDER or u == U.CANNON_ROYAL  # działa od #626, #1089 i #1260
		assert_eq(AttackPlan.unit_can(M.BREACH, u), can, "%s: Wybicie wyłomu" % UnitTypes.unit_name(u))
	assert_true(AttackPanel.pick_list(U.TREBUCHET).has(M.BREACH), "Trebusz ma manewr na liście")
	assert_true(AttackPanel.pick_list(U.PERRIER).has(M.BREACH), "Perriera ma manewr na liście")
	assert_true(not AttackPanel.pick_list(U.BALLISTA).has(M.BREACH), "Balista bez manewru")
	assert_eq(TechTree.effect("A9"), "jednostki Mangonela i Trebusz, manewr Wybicie wyłomu", "A9 bez „wkrótce”")
	var c := _castle()
	var units: Array[int] = [U.TREBUCHET]
	var p := AttackPlan.new()
	var o := p.add(1, M.BREACH)
	assert_true(p.problem(1, 2, _research(["A9"]), units).contains("wskaż odcinek"), "cel obowiązkowy")
	o.target = _side_cell(c)
	assert_eq(p.problem(1, 2, _research(["A9"]), units), "", "epoka III, A9, cel: dobrze")
	assert_true(not p.problem(1, 1, _research(["A9"]), units).is_empty(), "nie w epoce II")
	assert_true(p.problem(1, 2, _research([]), units).contains("A9"), "bez A9 komunikat technologii")
	assert_true(p.problem(1, 2, _research(["A9"]), [U.BALLISTA] as Array[int]).contains(AttackPlan.UNIT_HINTS[M.BREACH]),
			"Balista nie wybija wyłomu")
	assert_eq(AttackPlan.missing(M.BREACH, U.MANGONEL, 2, _research(["A9"])), "", "Mangonela w epoce III z A9")
	var back := AttackPlan.from_server(JSON.parse_string(JSON.stringify(p.to_server())), 1)
	assert_true(back != null and back.order_for(1).manoeuvre == M.BREACH, "plan z serwera z manewrem 9")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

## Trebusz bije tylko wskazany odcinek z pełnego zasięgu, choć brama i dolny bok stoją bliżej wejścia.
func test_trebuchet_hits_only_chosen_segment() -> bool:
	var c := _castle()
	var p := AttackPlan.new()
	p.add(1, M.BREACH, _side_cell(c))
	var b := _battle(c, [[U.TREBUCHET, 1]], p)
	var seg := b._structure_at(_side_cell(c))
	seg.max_hp = 1_000_000  # odcinek stoi przez cały test
	seg.hp = seg.max_hp
	var hp := {}
	for id: int in b.structures:
		hp[id] = b.structures[id].hp
	assert_true(_until_hit(b, seg, 240), "odcinek dostał z Trebusza")
	var tre := _squad(b, SIDE.ATTACKER, 1)[0]
	var r := b.range_of(tre)
	assert_true(not Battle.cell_rect_in_range(tre.cell(), seg.rect, r - 2), "strzela z pełnego zasięgu, nie spod muru")
	for i in BattleConfig.TICK_HZ * 20:
		b.step()
	for id: int in b.structures:
		if id != seg.id:
			assert_eq(b.structures[id].hp, int(hp[id]), "budynek %d cały" % id)
	assert_true(seg.hp < seg.max_hp, "tylko odcinek z rozkazu traci")
	return true


## Mangonela z Wybiciem wyłomu bije odcinek muru, a nie donżon, który zwykle bierze na cel.
func test_mangonel_hits_segment_not_keep() -> bool:
	var c := _castle()
	var p := AttackPlan.new()
	p.add(1, M.BREACH, _side_cell(c))
	var b := _battle(c, [[U.MANGONEL, 1]], p)
	var seg := b._structure_at(_side_cell(c))
	seg.max_hp = 1_000_000
	seg.hp = seg.max_hp
	var keep: Battle.Structure = b.structures[c[1]]
	assert_true(_until_hit(b, seg, 240), "odcinek dostał z Mangoneli")
	for i in BattleConfig.TICK_HZ * 10:
		b.step()
	assert_eq(keep.hp, keep.max_hp, "donżon cały")
	return true


## Upadek odcinka to wykonane zadanie: rusza oddział „po oddziale 1”, a Trebusz bije dalej inne mury sam.
func test_segment_down_starts_next_squad() -> bool:
	var c := _castle()
	var p := AttackPlan.new()
	p.add(1, M.BREACH, _side_cell(c))
	var wait := p.add(2, M.FRONTAL)
	wait.start = ST.AFTER_SQUAD
	wait.start_value = 1
	var b := _battle(c, [[U.TREBUCHET, 1], [U.AXE_WARRIOR, 3]], p)
	var seg := b._structure_at(_side_cell(c))
	seg.hp = 1  # pierwszy kamień robi wyłom
	var k1 := Battle._squad_key(SIDE.ATTACKER, 1)
	var k2 := Battle._squad_key(SIDE.ATTACKER, 2)
	for i in BattleConfig.TICK_HZ * 5:
		b.step()
	assert_true(not b._sq_started.has(k2), "oddział 2 czeka, póki odcinek stoi")
	for i in BattleConfig.TICK_HZ * 240:
		b.step()
		if seg.hp <= 0:
			break
	assert_eq(seg.hp, 0, "odcinek padł: wyłom")
	var hp := {}
	for id: int in b.structures:
		hp[id] = b.structures[id].hp
	for i in BattleConfig.TICK_HZ * 3:
		b.step()
	assert_true(b._sq_done.has(k1), "zadanie wykonane")
	assert_true(b._sq_started.has(k2), "oddział 2 rusza")
	var other := false
	for i in BattleConfig.TICK_HZ * 60:
		b.step()
		for id: int in b.structures:
			if id != seg.id and Battle._breach_kind(b.structures[id].kind) and b.structures[id].hp < int(hp[id]):
				other = true
		if other:
			break
	assert_true(other, "po wyłomie Trebusz sam bierze kolejny mur")
	return true


## Balista z Wybiciem wyłomu (np. zmieniony klient) i cel bez odcinka muru: bitwa jak w Szturmie frontalnym.
func test_fallback_is_frontal_assault() -> bool:
	var cases := [[U.BALLISTA, true], [U.AXE_WARRIOR, true], [U.TREBUCHET, false]]
	for cs: Array in cases:
		var unit := int(cs[0])
		var c := _castle()
		var target: Vector2i = _side_cell(c) if bool(cs[1]) else (c[0] as BuildGrid).buildings[c[1]].position
		var sums: Array[int] = []
		for m: int in [M.BREACH, M.FRONTAL]:
			var p := AttackPlan.new()
			p.add(1, m, target)
			var b := _battle(_castle(), [[unit, 2]], p, 5)
			b.run(BattleConfig.TICK_HZ * 40)
			sums.append(b.checksum())
		assert_eq(sums[0], sums[1], "%s: jak Szturm frontalny" % UnitTypes.unit_name(unit))
	return true


func _siege(seed_value: int) -> Battle:
	var c := _castle()
	var p := AttackPlan.new()
	p.add(1, M.BREACH, _side_cell(c))
	p.add(2, M.BREACH, (c[0] as BuildGrid).buildings[c[2]].position)
	var axe := p.add(3, M.FRONTAL)
	axe.start = ST.AFTER_SQUAD
	axe.start_value = 1
	var b := Battle.create_squads(c[0], c[1], [[U.TREBUCHET, 1], [U.PERRIER, 1], [U.AXE_WARRIOR, 6]],
			[[U.ARCHER, 3], [U.SHIELDBEARER, 2]], SPAWN, seed_value)
	b.set_plan(p)
	return b


func test_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for run in 2:
		var b := _siege(41)
		winners.append(b.run(BattleConfig.TICK_HZ * 150))
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	var other := _siege(42)
	other.run(BattleConfig.TICK_HZ * 150)
	assert_true(other.checksum() != sums[0], "inny seed, inny przebieg")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

func test_server_migration_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var last := AttackPlan.MANOEUVRE_NAMES.size() - 1
	assert_true(last >= M.BREACH and M.BREACH == 9, "Wybicie wyłomu ma numer 9 w zakresie serwera")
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
