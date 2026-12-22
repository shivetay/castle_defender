extends TestCase
## Podkop (#460, ostatnia część #106, ADR 0049): tylko Górnik i Saper (#1261), cel obowiązkowy. Górnicy idą pod wskazany odcinek wału,
## palisady albo Pomostu (bez bramy) i kopią, stojąc przy nim; każdy żywy Górnik dodaje sekundę kopania na sekundę, a po
## BattleConfig.MINE_S górniko-sekundach odcinek wali się w wyłom, co jest wykonanym zadaniem i budzi Rezerwę oraz
## Odwrót. Martwy Górnik nie kopie. Inna jednostka i brama jako cel walczą jak w Szturmie frontalnym. Ten sam seed daje
## tę samą bitwę, a serwer zna te same zakresy i tabele (migracja `*_mining.sql`).

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const M := AttackPlan.Manoeuvre
const T := DefensePlan.Task
const ST := AttackPlan.Start
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
## Najnowsze `private.check_plan` i `private.plan_techs_problem` (#1089: manewry 0..13).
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


## Odcinek palisady w połowie lewego boku pierścienia.
func _side_cell(c: Array) -> Vector2i:
	var ring: Rect2i = c[3]
	@warning_ignore("integer_division")
	return Vector2i(ring.position.x, ring.position.y + ring.size.y / 2)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _order(task: int, post: Vector2i) -> DefensePlan.Order:
	var o := DefensePlan.Order.new()
	o.task = task
	o.post = post
	return o


func _squad(b: Battle, side: int, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


## Stawia Górników oddziału 1 na wolnych kratkach przy odcinku `seg`, od zewnątrz pierścienia (po lewej).
func _dig_in(b: Battle, seg: Battle.Structure) -> void:
	var cells: Array[Vector2i] = []
	for c in b._ring(seg.rect):
		if c.x < seg.rect.position.x and b._free_ground(c):
			cells.append(c)
	var miners := _squad(b, SIDE.ATTACKER, 1)
	assert_true(cells.size() >= miners.size(), "miejsce przy odcinku dla każdego Górnika")
	for i in miners.size():
		_put(miners[i], cells[i])


func _mining_battle(c: Array, miners: int, defenders: Array = [], tasks: Array[DefensePlan.Order] = []) -> Battle:
	var p := AttackPlan.new()
	p.add(1, M.MINE, _side_cell(c))
	var b := Battle.create_squads(c[0], c[1], [[U.MINER, miners]], defenders, SPAWN, 3, tasks)
	b.set_plan(p)
	return b


# --- Reguły planu ---------------------------------------------------------------------------------------

func test_rules() -> bool:
	assert_eq(M.MINE, 11, "numer manewru w zapisie i na serwerze")
	assert_eq(AttackPlan.MANOEUVRE_NAMES.size(), M.size(), "nazwa dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_AGE.size(), M.size(), "epoka dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_TECH.size(), M.size(), "technologia dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_DESC.size(), M.size(), "opis dla każdego manewru")
	assert_eq(AttackPlan.UNIT_HINTS.size(), M.size(), "podpowiedź dla każdego manewru")
	assert_eq(AttackPlan.MANOEUVRE_NAMES[M.MINE], "Podkop", "nazwa")
	assert_eq(AttackPlan.MANOEUVRE_AGE[M.MINE], 2, "epoka III")
	assert_eq(AttackPlan.MANOEUVRE_TECH[M.MINE], "A30", "A30 Sztuka minierska")
	assert_true(PixelFont.text_width(AttackPlan.MANOEUVRE_DESC[M.MINE])
			<= PixelFont.text_width(AttackPlan.MANOEUVRE_DESC[M.BREACH]), "opis mieści się jak opis Wybicia wyłomu")
	for u in UnitTypes.count():
		assert_eq(AttackPlan.unit_can(M.MINE, u), u == U.MINER or u == U.SAPPER, "%s: Podkop" % UnitTypes.unit_name(u))
	assert_true(AttackPanel.pick_list(U.MINER).has(M.MINE), "Górnik ma manewr na liście")
	assert_true(not AttackPanel.pick_list(U.DIGGER).has(M.MINE), "Kopacz bez Podkopu")
	assert_eq(TechTree.effect("A30"), "jednostka Górnik, manewr Podkop", "A30 bez „wkrótce”")
	var c := _castle()
	var units: Array[int] = [U.MINER]
	var p := AttackPlan.new()
	var o := p.add(1, M.MINE)
	assert_true(p.problem(1, 2, _research(["A30"]), units).contains("wskaż odcinek"), "cel obowiązkowy")
	o.target = _side_cell(c)
	assert_eq(p.problem(1, 2, _research(["A30"]), units), "", "epoka III, A30, cel: dobrze")
	o.target = (c[0] as BuildGrid).buildings[c[2]].position
	assert_eq(p.problem(1, 2, _research(["A30"]), units), "", "rodzaju celu plan nie sprawdza (#28)")
	assert_true(not p.problem(1, 1, _research(["A30"]), units).is_empty(), "nie w epoce II")
	assert_true(p.problem(1, 2, _research([]), units).contains("A30"), "bez A30 komunikat technologii")
	assert_true(p.problem(1, 2, _research(["A30"]), [U.DIGGER] as Array[int]).contains(AttackPlan.UNIT_HINTS[M.MINE]),
			"Kopacz nie kopie podkopu")
	var back := AttackPlan.from_server(JSON.parse_string(JSON.stringify(p.to_server())), 1)
	assert_true(back != null and back.order_for(1).manoeuvre == M.MINE, "plan z serwera z manewrem 11")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

## Kopie tyle ticków, ile trzeba, żeby `miners` Górników zebrało MINE_S górniko-sekund (w górę).
static func _ticks_for(miners: int) -> int:
	var need := BattleConfig.MINE_S * BattleConfig.TICK_HZ
	@warning_ignore("integer_division")
	return (need + miners - 1) / miners


## 3 Górnicy przy odcinku walą go po 20 s, 1 Górnik po 60 s, dokładnie co do ticku; inne budynki stoją.
func test_miners_collapse_segment_on_time() -> bool:
	for miners: int in [3, 1]:
		var c := _castle()
		var b := _mining_battle(c, miners)
		var seg := b._structure_at(_side_cell(c))
		_dig_in(b, seg)
		var hp := {}
		for id: int in b.structures:
			hp[id] = b.structures[id].hp
		var ticks := _ticks_for(miners)
		for i in ticks - 1:
			b.step()
		assert_eq(seg.hp, seg.max_hp, "%d: kopanie nie rani odcinka, tylko go podkopuje" % miners)
		assert_eq(int(b.mine_work[seg.id]), (ticks - 1) * miners, "%d: górniko-ticki" % miners)
		b.step()
		assert_eq(seg.hp, 0, "%d Górników: odcinek padł po %d tickach" % [miners, ticks])
		assert_true(b._sq_done.has(Battle._squad_key(SIDE.ATTACKER, 1)), "zadanie wykonane")
		for id: int in b.structures:
			if id != seg.id:
				assert_eq(b.structures[id].hp, int(hp[id]), "budynek %d cały" % id)
	assert_eq(_ticks_for(3), 20 * BattleConfig.TICK_HZ, "3 Górników: 20 s")
	assert_eq(_ticks_for(1), 60 * BattleConfig.TICK_HZ, "1 Górnik: 60 s")
	return true


## Górnicy sami dochodzą ze startu pod wskazany odcinek i go walą, a inny mur stoi.
func test_miners_walk_to_segment_and_dig() -> bool:
	var c := _castle()
	var b := _mining_battle(c, 3)
	var seg := b._structure_at(_side_cell(c))
	for i in BattleConfig.TICK_HZ * 120:
		b.step()
		if seg.hp <= 0:
			break
	assert_eq(seg.hp, 0, "odcinek padł")
	for f in _squad(b, SIDE.ATTACKER, 1):
		assert_true(Battle._touches(f.cell(), seg.rect), "Górnik kopał przy odcinku")
	for id: int in b.structures:
		var s: Battle.Structure = b.structures[id]
		if id != seg.id and Battle._breach_kind(s.kind):
			assert_eq(s.hp, s.max_hp, "inny mur %d cały" % id)
	return true


## Martwy Górnik nie kopie: postęp stoi, a odcinek zostaje.
func test_dead_miner_stops_progress() -> bool:
	var c := _castle()
	var b := _mining_battle(c, 1)
	var seg := b._structure_at(_side_cell(c))
	_dig_in(b, seg)
	for i in BattleConfig.TICK_HZ * 10:
		b.step()
	var miner := _squad(b, SIDE.ATTACKER, 1)[0]
	var done := int(b.mine_work[seg.id])
	assert_eq(done, BattleConfig.TICK_HZ * 10, "10 s kopania")
	miner.hp = 0
	for i in BattleConfig.TICK_HZ * 5:
		b.step()
	assert_eq(int(b.mine_work[seg.id]), done, "po śmierci Górnika postęp stoi")
	assert_eq(seg.hp, seg.max_hp, "odcinek stoi")
	return true


## Naprawa odcinka nie cofa podkopu (Cieśla obrońcy naprawia punkty, a nie podkop).
func test_repair_does_not_undo_mining() -> bool:
	var c := _castle()
	var b := _mining_battle(c, 1)
	var seg := b._structure_at(_side_cell(c))
	_dig_in(b, seg)
	for i in BattleConfig.TICK_HZ * 30:
		b.step()
	var work := int(b.mine_work[seg.id])
	@warning_ignore("integer_division")
	seg.hp = seg.max_hp / 2
	seg.hp = seg.max_hp  # uszkodzony i naprawiony
	assert_eq(int(b.mine_work[seg.id]), work, "naprawa nie zmienia postępu")
	for i in _ticks_for(1) - BattleConfig.TICK_HZ * 30:
		b.step()
	assert_eq(seg.hp, 0, "odcinek pada w tym samym ticku mimo naprawy")
	return true


## Wyłom z podkopu: zadanie wykonane, rusza oddział „po oddziale 1”, Rezerwa idzie pod wyłom, Odwrót się zaczyna,
## a Górnicy walczą dalej jak bez rozkazu.
func test_collapse_wakes_reserve_retreat_and_next_squad() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var p := AttackPlan.new()
	p.add(1, M.MINE, _side_cell(c))
	var wait := p.add(2, M.FRONTAL)
	wait.start = ST.AFTER_SQUAD
	wait.start_value = 1
	var b := Battle.create_squads(c[0], c[1], [[U.MINER, 3], [U.AXE_WARRIOR, 2]],
			[[U.AXE_WARRIOR, 2], [U.ARCHER, 2]], SPAWN, 3,
			[_order(T.RESERVE, DefensePlan.NO_POST), _order(T.RETREAT, Vector2i(ring.position.x + 2, ring.position.y + 2))]
			as Array[DefensePlan.Order])
	b.set_plan(p)
	var seg := b._structure_at(_side_cell(c))
	_dig_in(b, seg)
	b.mine_work[seg.id] = BattleConfig.MINE_S * BattleConfig.TICK_HZ - 1  # następny tick kopania wali odcinek
	var k2 := Battle._squad_key(SIDE.ATTACKER, 2)
	assert_true(not b._sq_started.has(k2), "oddział 2 czeka")
	b.step()
	assert_eq(seg.hp, 0, "wyłom")
	assert_true(b._sq_done.has(Battle._squad_key(SIDE.ATTACKER, 1)), "zadanie wykonane")
	b._refresh_threat(true)
	assert_eq(b._threat, seg.rect.position, "Rezerwa ma wyłom za zagrożenie")
	for i in 3:
		b.step()
	assert_true(b._walls_fallen, "Odwrót do donżonu: mury upadły")
	assert_true(b._sq_started.has(k2), "oddział 2 rusza po wyłomie")
	var miner := _squad(b, SIDE.ATTACKER, 1)[0]
	var before := miner.cell()
	for i in BattleConfig.TICK_HZ * 5:
		b.step()
	assert_true(miner.cell() != before or miner.target != 0 or not miner.alive(), "Górnik po wyłomie walczy dalej")
	return true


## Brama jako cel, inna jednostka z Podkopem (np. zmieniony klient) i cel bez muru: bitwa jak w Szturmie frontalnym.
func test_fallback_is_frontal_assault() -> bool:
	var c := _castle()
	var gate: Vector2i = (c[0] as BuildGrid).buildings[c[2]].position
	var keep: Vector2i = (c[0] as BuildGrid).buildings[c[1]].position
	var cases := [[U.MINER, gate], [U.MINER, keep], [U.DIGGER, _side_cell(c)], [U.AXE_WARRIOR, _side_cell(c)]]
	for cs: Array in cases:
		var unit := int(cs[0])
		var target: Vector2i = cs[1]
		var sums: Array[int] = []
		for m: int in [M.MINE, M.FRONTAL]:
			var p := AttackPlan.new()
			p.add(1, m, target)
			var b := Battle.create_squads(_castle()[0], c[1], [[unit, 2]], [], SPAWN, 5)
			b.set_plan(p)
			b.run(BattleConfig.TICK_HZ * 40)
			assert_true(b.mine_work.is_empty(), "%s: bez kopania" % UnitTypes.unit_name(unit))
			sums.append(b.checksum())
		assert_eq(sums[0], sums[1], "%s na %s: jak Szturm frontalny" % [UnitTypes.unit_name(unit), str(target)])
	return true


## Kot osłania Górników przy kopaniu jak dotąd (−60% obrażeń z MANTLET_UNITS).
func test_mantlet_still_covers_miners() -> bool:
	assert_true(BattleConfig.MANTLET_UNITS.has(U.MINER), "Górnik pod osłoną Kota")
	return true


func _siege(seed_value: int) -> Battle:
	var c := _castle()
	var ring: Rect2i = c[3]
	var p := AttackPlan.new()
	p.add(1, M.MINE, _side_cell(c))
	var axe := p.add(2, M.FRONTAL)
	axe.start = ST.AFTER_SQUAD
	axe.start_value = 1
	var b := Battle.create_squads(c[0], c[1], [[U.MINER, 4], [U.AXE_WARRIOR, 6]],
			[[U.ARCHER, 3], [U.SHIELDBEARER, 2]], SPAWN, seed_value,
			[_order(T.RESERVE, DefensePlan.NO_POST), _order(T.RETREAT, Vector2i(ring.position.x + 2, ring.position.y + 2))]
			as Array[DefensePlan.Order])
	b.set_plan(p)
	return b


func test_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	var work: Array[String] = []
	for run in 2:
		var b := _siege(41)
		winners.append(b.run(BattleConfig.TICK_HZ * 150))
		sums.append(b.checksum())
		work.append(str(b.mine_work))
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	assert_eq(work[0], work[1], "ten sam postęp podkopu")
	assert_true(work[0] != "{}", "Górnicy kopali")
	var other := _siege(42)
	other.run(BattleConfig.TICK_HZ * 150)
	assert_true(other.checksum() != sums[0], "inny seed, inny przebieg")
	return true


## Suma kontrolna bitwy bez Podkopu się nie zmienia (stare powtórki), a postęp podkopu do niej wchodzi.
func test_checksum_counts_mining_only_when_set() -> bool:
	var c := _castle()
	var b := _mining_battle(c, 1)
	var before := b.checksum()
	b.mine_work[b._structure_at(_side_cell(c)).id] = 1
	assert_true(b.checksum() != before, "postęp podkopu w sumie kontrolnej")
	b.mine_work.clear()
	assert_eq(b.checksum(), before, "bez podkopu suma jak dotąd")
	return true


# --- Widok ----------------------------------------------------------------------------------------------

## Kupka ziemi pod kopanym odcinkiem rośnie od 1 do MINE_HEAP_PX pikseli.
func test_heap_grows() -> bool:
	var limit := BattleConfig.MINE_S * BattleConfig.TICK_HZ
	@warning_ignore("integer_division")
	assert_eq(1 + 1 * BattleView.MINE_HEAP_PX / limit, 1, "na początku 1 piksel")
	@warning_ignore("integer_division")
	assert_eq(1 + (limit - 1) * BattleView.MINE_HEAP_PX / limit, BattleView.MINE_HEAP_PX, "przed wyłomem pełna kupka")
	assert_true(1 + (BattleView.MINE_HEAP_PX - 1) * 2 < TerrainMap.CELL, "kupka mieści się w kratce")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

func test_server_migration_matches_game() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var last := AttackPlan.MANOEUVRE_NAMES.size() - 1
	assert_true(last >= M.MINE and M.MINE == 11, "Podkop ma numer 11 w zakresie serwera")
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
