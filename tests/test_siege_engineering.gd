extends TestCase
## Inżynieria epok I–II (#105 PR (a), ADR 0046): Cieśla, Drabiniarz i Kot. Cieśla w ataku stawia kładkę na fosie
## (bez spowolnienia i bez kolców O3), w obronie sam naprawia palisady i bramy. Drabiniarz skraca wspinanie po
## drabinie z 3 s do 2 s. Kot nie walczy, a Taran, Kopacz i Cieśla obok niego dostają −60% obrażeń od strzał
## i smoły. Osłonę mogą wykonać także Kot i Taran (#106) po A6, a Szturm z drabinami także Drabiniarz.
## Taran je 5 Ży/h (od ADR 0145 10). Ten sam seed daje tę samą bitwę, a serwer zna te same tabele (migracje `*_siege_engineering.sql`
## i `*_cover_engines.sql`). Wojsko ma w widoku wszystkich jednostek zakładki epok.

## Utrzymanie sprzed skali armii (#862): ta migracja ma jeszcze starą tabelę.
const ArmyScale := preload("res://tests/test_army_scale.gd")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const M := AttackPlan.Manoeuvre
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261201200000_siege_engineering.sql"
## Osłona Kota i Tarana po A6 na serwerze (`private.plan_techs_problem`).
const COVER_MIGRATION := "res://supabase/migrations/20261201210000_cover_engines.sql"
## Najnowsze `private.plan_techs_problem` z Osłoną machin (#1089: tabele manewrów 0..13).
const PLAN_MIGRATION := "res://supabase/migrations/20270501140000_age_six_artillery.sql"
## Bezpieczny czas ogłuszenia: jednostka stoi przez cały test.
const FROZEN := 1_000_000


## Zamek jak w test_attack_plan: donżon w pierścieniu palisady z bramą w dolnym boku.
## Zwraca [grid, keep, gate, ring, gx], gdzie gx to lewa kratka bramy.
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
	return [grid, keep, gate, ring, gx]


## Kratka fosy tuż przed środkiem bramy, z fosą rodzaju `kind` na poziomie `level`.
func _moat(c: Array, kind: int, level: int) -> Vector2i:
	var ring: Rect2i = c[3]
	var cell := Vector2i(int(c[4]) + 1, ring.end.y)
	var grid: BuildGrid = c[0]
	assert_true(grid.place(Rect2i(cell, Vector2i.ONE), kind, level) != 0, "fosa przed bramą")
	return cell


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _battle(c: Array, attackers: Array, defenders: Array, seed_value: int = 3) -> Battle:
	return Battle.create_squads(c[0], c[1], attackers, defenders, SPAWN, seed_value)


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _squad(b: Battle, side: int, squad: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side and f.squad == squad:
			out.append(f)
	return out


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


# --- Tabele jednostek ----------------------------------------------------------------------------------

func test_units_from_note() -> bool:
	assert_eq(UnitTypes.unit_name(U.MANTLET + 1), "Balista", "za Kotem artyleria (#105 PR (b))")
	assert_eq([U.CARPENTER, U.LADDERMAN, U.MANTLET], [20, 21, 22], "indeksy 20–22 (stare zapisy bez zmian)")
	var expected := {
		# utrzymanie (przedostatnia liczba) ×2 od ADR 0145 (#1025)
		U.CARPENTER: ["Cieśla", 0, 45, 3, 1, 3, "", {R.FOOD: 10}, {}, 2, 5],
		U.LADDERMAN: ["Drabiniarz", 1, 50, 4, 1, 3, "A5", {R.FOOD: 10, R.WOOD: 15}, {}, 2, 5],
		U.MANTLET: ["Kot", 1, 250, 0, 0, 1, "A6", {R.WOOD: 50}, {G.WET_HIDE: 2}, 8, 0],
	}
	for u: int in expected:
		var e: Array = expected[u]
		assert_eq(UnitTypes.unit_name(u), e[0], "nazwa")
		assert_eq(UnitTypes.unit_class(u), UnitTypes.ENGINEERING, "%s: inżynieria" % e[0])
		assert_eq(UnitTypes.age(u), e[1], "%s: epoka" % e[0])
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)],
				[e[2], e[3], e[4], e[5]], "%s: statystyki z notatki Jednostki" % e[0])
		assert_eq(UnitTypes.required_tech(u), e[6], "%s: technologia" % e[0])
		# Kot to machina: od #662 (ADR 0089) z Warsztatu oblężniczego, ludzie zostają w Koszarach
		var trained_in := K.SIEGE_WORKSHOP if u == U.MANTLET else K.BARRACKS
		assert_eq(UnitTypes.building(u), trained_in, "%s: %s" % [e[0], BuildingTypes.NAMES[trained_in]])
		assert_eq(UnitTypes.resource_cost(u), e[7], "%s: koszt w surowcach" % e[0])
		assert_eq(UnitTypes.goods_cost(u), e[8], "%s: koszt w towarach" % e[0])
		assert_eq(UnitTypes.upkeep(u), e[9], "%s: utrzymanie" % e[0])
		assert_eq(UnitTypes.carry(u), e[10], "%s: udźwig łupu" % e[0])
		assert_true(RecruitmentConfig.TRAIN_TIME_S[u] > 0, "%s: czas szkolenia" % e[0])
	assert_eq(UnitTypes.upkeep(U.RAM), 10, "Taran je 10 Ży/h (było 0, ×2 z ADR 0145)")
	assert_eq(Strength.unit_power(U.MANTLET), 0, "Kot bez siły (nie walczy)")
	assert_eq(Strength.unit_power(U.MANTLET, BattleConfig.GARRISON_HP_PERCENT), 0, "Kot w garnizonie bez siły")
	assert_true(Strength.unit_power(U.CARPENTER) > 0 and Strength.unit_power(U.LADDERMAN) > 0, "Cieśla i Drabiniarz walczą")
	assert_true(TechTree.effect("A5").contains("jednostka Drabiniarz"), "A5 odblokowuje Drabiniarza")
	assert_true(TechTree.effect("A6").contains("jednostka Kot"), "A6 odblokowuje Kota")
	return true


func test_recruit_in_barracks_by_age_and_tech() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 6)
	grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	var rec := Recruitment.new()
	var none := _research([])
	assert_eq(rec.availability(U.MANTLET, grid, _research(["A6"]), 1), Recruitment.Result.NO_BUILDING,
			"Kot bez Warsztatu machin nie (#662)")
	grid.place_kind(_free_cell(grid, K.SIEGE_WORKSHOP), K.SIEGE_WORKSHOP, 1)
	assert_eq(rec.availability(U.CARPENTER, grid, none, 0), Recruitment.Result.OK, "Cieśla od epoki I bez badań")
	assert_eq(rec.availability(U.LADDERMAN, grid, _research(["A5"]), 0), Recruitment.Result.WRONG_AGE, "Drabiniarz od epoki II")
	assert_eq(rec.availability(U.LADDERMAN, grid, none, 1), Recruitment.Result.NEEDS_TECH, "Drabiniarz bez A5 nie")
	assert_eq(rec.availability(U.LADDERMAN, grid, _research(["A5"]), 1), Recruitment.Result.OK, "Drabiniarz z A5")
	assert_eq(rec.availability(U.MANTLET, grid, none, 1), Recruitment.Result.NEEDS_TECH, "Kot bez A6 nie")
	assert_eq(rec.availability(U.MANTLET, grid, _research(["A6"]), 1), Recruitment.Result.OK, "Kot z A6")
	for u: int in [U.CARPENTER, U.LADDERMAN]:
		assert_true(RecruitPanel.units_for(K.BARRACKS).has(u), "%s na liście Kwater" % UnitTypes.unit_name(u))
	assert_true(RecruitPanel.units_for(K.SIEGE_WORKSHOP).has(U.MANTLET), "Kot na liście Warsztatu machin")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis roli dla każdej jednostki")
	assert_eq(UnitTypes.CARRY.size(), UnitTypes.count(), "udźwig dla każdej jednostki")
	assert_eq(UnitTypes.UPKEEP.size(), UnitTypes.count(), "utrzymanie dla każdej jednostki")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S.size(), UnitTypes.count(), "czas szkolenia dla każdej jednostki")
	var icons := {}
	for u: int in [U.CARPENTER, U.LADDERMAN, U.MANTLET]:
		assert_true(PixelIcons.unit_region(u).has_area(), "%s: ikona w atlasie" % UnitTypes.unit_name(u))
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[u]) <= PixelFont.text_width("Oszczepnik"),
				"%s: krótka nazwa mieści się na kafelku" % UnitTypes.unit_name(u))
		icons[str(PixelIcons.UNITS[u])] = true
		for row: String in PixelIcons.UNITS[u]:
			assert_eq(row.length(), PixelIcons.SIZE, "wiersz ikony 5 px")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor ikony z palety")
	assert_eq(icons.size(), 3, "trzy różne ikony")
	return true


# --- Cieśla: kładka ------------------------------------------------------------------------------------

## Dwóch Cieśli na kratce fosy suchej: stoją i po 10 s (raz na tick, nie szybciej we dwóch) jest kładka. Do tego
## czasu kolce O3 ranią, potem już nie, a atakujący na kładce idzie bez spowolnienia.
func test_bridge_on_dry_moat() -> bool:
	var c := _castle()
	var cell := _moat(c, K.DRY_MOAT, 3)
	var b := _battle(c, [[U.CARPENTER, 2], [U.AXE_WARRIOR, 1]], [])
	b.apply_research(SIDE.DEFENDER, _research(["O2", "O3"]))
	var carps := _squad(b, SIDE.ATTACKER, 1)
	var axe := _squad(b, SIDE.ATTACKER, 2)[0]
	axe.stun = FROZEN
	for f in carps:
		_put(f, cell)
	var hp0 := carps[0].hp
	var work := BattleConfig.BRIDGE_BUILD_S * BattleConfig.TICK_HZ
	for i in work - 1:
		b.step()
	assert_true(not b.bridges.has(cell), "przed 10 s kładki nie ma")
	assert_eq(carps[0].cell(), cell, "Cieśla stoi na fosie i buduje")
	assert_true(carps[0].hp < hp0, "bez kładki kolce O3 ranią")
	b.step()
	assert_true(b.bridges.has(cell), "po 10 s jest kładka")
	var hp1 := carps[0].hp
	for i in BattleConfig.TICK_HZ * 3:
		_put(carps[0], cell)
		b.step()
	assert_eq(carps[0].hp, hp1, "na kładce kolce nie ranią")
	_put(axe, cell)
	var x0 := axe.x
	b._move_toward(axe, axe.x + 10 * BattleConfig.SUB, axe.y)
	assert_eq(axe.x - x0, b.step_of(axe), "na kładce bez spowolnienia")
	# bez kładki ta sama kratka spowalnia
	var plain := _battle(_castle_with_moat(K.DRY_MOAT, 3), [[U.AXE_WARRIOR, 1]], [])
	var a2 := _squad(plain, SIDE.ATTACKER, 1)[0]
	_put(a2, cell)
	x0 = a2.x
	plain._move_toward(a2, a2.x + 10 * BattleConfig.SUB, a2.y)
	@warning_ignore("integer_division")
	assert_eq(a2.x - x0, plain.step_of(a2) * BattleConfig.MOAT_SPEED_PERCENT / 100, "fosa bez kładki spowalnia")
	return true


func _castle_with_moat(kind: int, level: int) -> Array:
	var c := _castle()
	_moat(c, kind, level)
	return c


## Fosa wodna: kładka zdejmuje spowolnienie wpław, ale Taran dalej jej nie przejedzie (ADR 0037).
func test_bridge_on_water_moat_keeps_ram_out() -> bool:
	var c := _castle()
	var cell := _moat(c, K.WATER_MOAT, 11)
	var b := _battle(c, [[U.CARPENTER, 1], [U.AXE_WARRIOR, 1]], [])
	var carp := _squad(b, SIDE.ATTACKER, 1)[0]
	var axe := _squad(b, SIDE.ATTACKER, 2)[0]
	axe.stun = FROZEN
	_put(carp, cell)
	for i in BattleConfig.BRIDGE_BUILD_S * BattleConfig.TICK_HZ:
		b.step()
	assert_true(b.bridges.has(cell), "kładka na fosie zalewowej")
	_put(axe, cell)
	var x0 := axe.x
	b._move_toward(axe, axe.x + 10 * BattleConfig.SUB, axe.y)
	assert_eq(axe.x - x0, b.step_of(axe), "po kładce bez pływania")
	assert_true(b._ram_astar.is_point_solid(cell), "Taran dalej nie przejedzie fosy zalewowej")
	return true


## Obrońca-Cieśla na fosie nie buduje kładki, a Cieśla atakujący poza fosą walczy jak zwykle.
func test_only_attacker_builds_on_moat() -> bool:
	var c := _castle()
	var cell := _moat(c, K.DRY_MOAT, 1)
	var b := _battle(c, [[U.TRACKER, 1]], [[U.CARPENTER, 1]])
	_squad(b, SIDE.ATTACKER, 1)[0].stun = FROZEN
	var def := _squad(b, SIDE.DEFENDER, 1)[0]
	for i in BattleConfig.BRIDGE_BUILD_S * BattleConfig.TICK_HZ + 5:
		_put(def, cell)
		b.step()
	assert_true(b.bridges.is_empty(), "obrońca nie stawia kładek")
	return true


# --- Cieśla: naprawy -----------------------------------------------------------------------------------

## Cieśla obrońcy przy uszkodzonej palisadzie: 2 HP/s, najwyżej do pełnej wytrzymałości; zburzonej nie podnosi.
func test_carpenter_repairs_palisade() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var b := _battle(c, [[U.TRACKER, 1]], [[U.CARPENTER, 1]])
	_squad(b, SIDE.ATTACKER, 1)[0].stun = FROZEN
	var carp := _squad(b, SIDE.DEFENDER, 1)[0]
	var pal := b._structure_at(ring.position + Vector2i(2, 0))
	var ruin := b._structure_at(ring.position + Vector2i(0, 2))
	assert_true(pal != null and pal.kind == K.PALISADE and ruin != null, "palisady stoją")
	pal.hp = pal.max_hp - 10
	ruin.hp = 0
	_put(carp, ring.position + Vector2i(1, 1))
	carp.cooldown = 0
	for i in BattleConfig.TICK_HZ * 3:
		b.step()
	assert_eq(pal.hp, pal.max_hp - 10 + 3 * BattleConfig.REPAIR_HP_PER_S, "3 s: +6 HP")
	for i in BattleConfig.TICK_HZ * 5:
		b.step()
	assert_eq(pal.hp, pal.max_hp, "najwyżej do pełnej wytrzymałości")
	assert_eq(ruin.hp, 0, "zburzonej palisady nie podnosi")
	return true


## Cieśla sam podchodzi do uszkodzonej bramy w promieniu 6 kratek; dalej nie szuka.
func test_carpenter_walks_to_gate_within_radius() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var b := _battle(c, [[U.TRACKER, 1]], [[U.CARPENTER, 1]])
	_squad(b, SIDE.ATTACKER, 1)[0].stun = FROZEN
	var carp := _squad(b, SIDE.DEFENDER, 1)[0]
	var gate: Battle.Structure = b.structures[c[2]]
	gate.hp = gate.max_hp - 20
	_put(carp, ring.position + Vector2i(1, 1))
	assert_true(b.repair_target(carp) == gate, "brama w zasięgu napraw")
	for i in BattleConfig.TICK_HZ * 30:
		b.step()
	assert_eq(gate.hp, gate.max_hp, "Cieśla doszedł i naprawił bramę")
	# poza promieniem nie szuka
	var pal := b._structure_at(ring.position)
	pal.hp = pal.max_hp - 5
	_put(carp, ring.position + Vector2i(-BattleConfig.REPAIR_RADIUS - 1, 0))
	assert_true(b.repair_target(carp) == null, "palisada dalej niż 6 kratek: bez napraw")
	_put(carp, ring.position + Vector2i(-BattleConfig.REPAIR_RADIUS, 0))
	assert_true(b.repair_target(carp) == pal, "6 kratek: naprawia")
	return true


# --- Drabiniarz ----------------------------------------------------------------------------------------

func test_ladderman_speeds_up_climb() -> bool:
	var c := _castle()
	var b := _battle(c, [[U.AXE_WARRIOR, 1], [U.LADDERMAN, 1]], [])
	var axe := _squad(b, SIDE.ATTACKER, 1)[0]
	var lad := _squad(b, SIDE.ATTACKER, 2)[0]
	var at := Vector2i(10, 10)
	_put(axe, at)
	_put(lad, at + Vector2i(30, 30))
	assert_eq(b.climb_ticks(axe), BattleConfig.LADDER_CLIMB_S * BattleConfig.TICK_HZ, "bez Drabiniarza 3 s")
	_put(lad, at + Vector2i(2, 2))
	assert_eq(b.climb_ticks(axe), BattleConfig.LADDER_CLIMB_FAST_S * BattleConfig.TICK_HZ, "Drabiniarz 2 kratki obok: 2 s")
	_put(lad, at + Vector2i(3, 0))
	assert_eq(b.climb_ticks(axe), BattleConfig.LADDER_CLIMB_S * BattleConfig.TICK_HZ, "3 kratki: za daleko")
	_put(lad, at + Vector2i(1, 0))
	lad.hp = 0
	assert_eq(b.climb_ticks(axe), BattleConfig.LADDER_CLIMB_S * BattleConfig.TICK_HZ, "martwy Drabiniarz nie pomaga")
	lad.hp = UnitTypes.hp(U.LADDERMAN)
	lad.side = SIDE.DEFENDER
	assert_eq(b.climb_ticks(axe), BattleConfig.LADDER_CLIMB_S * BattleConfig.TICK_HZ, "Drabiniarz wroga nie pomaga")
	assert_eq([BattleConfig.LADDER_CLIMB_S, BattleConfig.LADDER_CLIMB_FAST_S], [3, 2], "3 s, z Drabiniarzem 2 s")
	return true


## Szturm z drabinami: z Drabiniarzem obok topornik schodzi za mur po 2 s, bez niego po 3 s.
func test_ladders_with_ladderman_in_battle() -> bool:
	var ticks: Array[int] = []
	for near: bool in [true, false]:
		var c := _castle()
		var ring: Rect2i = c[3]
		var wall_cell := Vector2i(ring.position.x + 1, ring.end.y - 1)
		var p := AttackPlan.new()
		p.add(1, M.LADDERS, wall_cell)
		var b := _battle(c, [[U.AXE_WARRIOR, 1], [U.LADDERMAN, 1]], [])
		b.set_plan(p)
		var axe := _squad(b, SIDE.ATTACKER, 1)[0]
		var lad := _squad(b, SIDE.ATTACKER, 2)[0]
		lad.stun = FROZEN
		_put(axe, wall_cell + Vector2i.DOWN)
		_put(lad, wall_cell + (Vector2i(1, 2) if near else Vector2i(12, 2)))
		var climbed_at := -1
		for i in BattleConfig.TICK_HZ * 5:
			b.step()
			if axe.climbed:
				climbed_at = b.tick
				break
		ticks.append(climbed_at)
	assert_eq(ticks[0], BattleConfig.LADDER_CLIMB_FAST_S * BattleConfig.TICK_HZ, "z Drabiniarzem po 2 s")
	assert_eq(ticks[1], BattleConfig.LADDER_CLIMB_S * BattleConfig.TICK_HZ, "bez niego po 3 s")
	return true


# --- Kot -----------------------------------------------------------------------------------------------

func test_mantlet_cuts_arrows_for_engines_only() -> bool:
	var c := _castle()
	var b := _battle(c, [[U.RAM, 1], [U.MANTLET, 1], [U.AXE_WARRIOR, 1], [U.DIGGER, 1], [U.CARPENTER, 1]],
			[[U.ARCHER, 1], [U.AXE_WARRIOR, 1]])
	var ram := _squad(b, SIDE.ATTACKER, 1)[0]
	var kot := _squad(b, SIDE.ATTACKER, 2)[0]
	var axe := _squad(b, SIDE.ATTACKER, 3)[0]
	var digger := _squad(b, SIDE.ATTACKER, 4)[0]
	var carp := _squad(b, SIDE.ATTACKER, 5)[0]
	var archer := _squad(b, SIDE.DEFENDER, 1)[0]
	var def_axe := _squad(b, SIDE.DEFENDER, 2)[0]
	var at := Vector2i(20, 20)
	_put(ram, at)
	_put(kot, at + Vector2i(20, 20))
	_put(archer, at + Vector2i(0, 4))
	var bare := b.unit_damage(archer, ram)
	var melee := b.unit_damage(def_axe, ram)
	assert_eq(b.mantlet_damage(ram, 100), 100, "bez Kota pełne obrażenia")
	_put(kot, at + Vector2i(1, 1))
	assert_eq(b.mantlet_damage(ram, 100), BattleConfig.MANTLET_PERCENT, "Kot obok: −60%")
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(archer, ram), bare * BattleConfig.MANTLET_PERCENT / 100, "strzała w Taran przy Kocie")
	assert_eq(b.unit_damage(def_axe, ram), melee, "wręcz bez osłony Kota")
	for f: Battle.Fighter in [digger, carp]:
		_put(f, at + Vector2i(0, 1))
		assert_eq(b.mantlet_damage(f, 100), BattleConfig.MANTLET_PERCENT, "%s chroniony" % UnitTypes.unit_name(f.unit))
	_put(axe, at + Vector2i(0, 1))
	assert_eq(b.mantlet_damage(axe, 100), 100, "piechota nie jest chroniona")
	assert_eq(b.mantlet_damage(kot, 100), 100, "sam Kot nie jest chroniony")
	_put(kot, at + Vector2i(2, 0))
	assert_eq(b.mantlet_damage(ram, 100), 100, "Kot 2 kratki dalej nie chroni")
	_put(kot, at + Vector2i(1, 0))
	kot.hp = 0
	assert_eq(b.mantlet_damage(ram, 100), 100, "martwy Kot nie chroni")
	assert_eq(BattleConfig.MANTLET_UNITS, [U.RAM, U.DIGGER, U.CARPENTER, U.MINER, U.SAPPER, U.PETARDIER] as Array[int], "lista chronionych (z Górnikiem od #105 PR (c), Saperem od #1261 i Petardierem od #1262)")
	return true


func test_mantlet_cuts_tower_and_pitch() -> bool:
	var losses: Array[int] = []
	for with_kot: bool in [true, false]:
		var c := _castle()
		var grid: BuildGrid = c[0]
		var ring: Rect2i = c[3]
		var tower := grid.place(Rect2i(ring.end.x + 2, ring.end.y - 2, 1, 1), K.TOWER, 1)
		assert_true(tower != 0, "wieża stoi")
		var b := _battle(c, [[U.RAM, 1], [U.MANTLET, 1]], [])
		var ram := _squad(b, SIDE.ATTACKER, 1)[0]
		var kot := _squad(b, SIDE.ATTACKER, 2)[0]
		var tc := grid.buildings[tower].position
		_put(ram, tc + Vector2i(2, 2))
		_put(kot, tc + (Vector2i(3, 2) if with_kot else Vector2i(14, 14)))
		var s: Battle.Structure = b.structures[tower]
		s.cooldown = 0
		var hp := ram.hp
		b._tower_act(s)
		losses.append(hp - ram.hp)
	assert_true(losses[0] >= 1 and losses[0] <= 2, "wieża w Taran przy Kocie: 40% z 6")
	assert_true(losses[1] >= 5, "bez Kota pełne 6 (z rozrzutem)")
	# Wrząca smoła: Taran przy Kocie 40% z PITCH_DAMAGE, sam Kot pełne
	var c2 := _castle()
	var b2 := _battle(c2, [[U.RAM, 1], [U.MANTLET, 1]], [])
	var ram2 := _squad(b2, SIDE.ATTACKER, 1)[0]
	var kot2 := _squad(b2, SIDE.ATTACKER, 2)[0]
	var cell := Vector2i(20, 50)
	_put(ram2, cell)
	_put(kot2, cell + Vector2i.RIGHT)
	var trap := DefensePlan.Trap.new()
	trap.kind = TrapConfig.Kind.PITCH
	trap.cell = cell
	var list: Array[DefensePlan.Trap] = [trap]
	b2.arm_traps(list)
	var r0 := ram2.hp
	var k0 := kot2.hp
	b2.step()
	@warning_ignore("integer_division")
	assert_eq(r0 - ram2.hp, TrapConfig.PITCH_DAMAGE * BattleConfig.MANTLET_PERCENT / 100, "smoła w Taran przy Kocie")
	assert_eq(k0 - kot2.hp, TrapConfig.PITCH_DAMAGE, "sam Kot dostaje pełną smołę")
	return true


## Kot nie walczy: w obronie i w ataku nie bierze celu, a same koty i wozy kończą atak.
func test_mantlet_does_not_fight() -> bool:
	var c := _castle()
	var b := _battle(c, [[U.MANTLET, 1], [U.AXE_WARRIOR, 1]], [[U.MANTLET, 1]])
	var kot := _squad(b, SIDE.ATTACKER, 1)[0]
	var def_kot := _squad(b, SIDE.DEFENDER, 1)[0]
	assert_true(b._enemy_for(kot) == null and b._enemy_for(def_kot) == null, "Kot nie szuka wroga")
	assert_eq(b.fighting_count(SIDE.ATTACKER), 1, "walczy tylko topornik")
	for f in _squad(b, SIDE.ATTACKER, 2):
		f.hp = 0
	b.step()
	assert_eq(b.winner, Battle.Winner.DEFENDER, "same koty nie zdobędą zamku")
	assert_eq(b.end_reason, Battle.EndReason.ATTACKERS_ROUTED, "atak kończy się od razu")
	return true


# --- Osłona dla Kota i Tarana (#106) -------------------------------------------------------------------

func test_cover_allowed_for_mantlet_and_ram() -> bool:
	assert_true(AttackPlan.unit_can(M.COVER, U.MANTLET), "Kot osłania")
	assert_true(AttackPlan.unit_can(M.COVER, U.RAM), "Taran osłania")
	assert_true(AttackPlan.unit_can(M.COVER, U.AXE_WARRIOR), "piechota dalej osłania")
	assert_true(not AttackPlan.unit_can(M.COVER, U.CARPENTER) and not AttackPlan.unit_can(M.COVER, U.LADDERMAN),
			"Cieśla i Drabiniarz nie")
	assert_true(not AttackPlan.unit_can(M.COVER, U.ARCHER) and not AttackPlan.unit_can(M.COVER, U.WAGON), "strzelcy i Wóz nie")
	assert_true(AttackPanel.pick_list(U.MANTLET).has(M.COVER), "Kot ma Osłonę na liście manewrów")
	var p := AttackPlan.new()
	p.add(1, M.RAM_GATE)
	var o := p.add(2, M.COVER)
	o.escort = 1
	var research := _research(["A1", "A6", "A21"])
	assert_eq(p.problem(2, 1, research, [U.RAM, U.MANTLET] as Array[int]), "", "Kot osłania Taran")
	assert_true(p.problem(2, 1, research, [U.RAM, U.CARPENTER] as Array[int]).contains(AttackPlan.UNIT_HINTS[M.COVER]),
			"Cieśla nie osłania")
	# decyzja właścicielki: Osłona Kota i Tarana wymaga tylko A6, inne oddziały dalej A21
	var no_a21 := _research(["A1", "A6"])
	assert_eq(p.problem(2, 1, no_a21, [U.RAM, U.MANTLET] as Array[int]), "", "Kot osłania Taran po A6, bez A21")
	var q := AttackPlan.new()  # sama Osłona, bez Taranowania (to też wymaga A6 i epoki II)
	q.add(2, M.COVER).escort = 1
	assert_eq(q.problem(2, 1, _research(["A1"]), [U.RAM, U.MANTLET] as Array[int]), AttackPlan.tech_hint(M.COVER, U.MANTLET),
			"Kot bez A6 nie")
	assert_true(AttackPlan.tech_hint(M.COVER, U.MANTLET).contains("A6"), "podpowiedź: zbadaj A6")
	assert_eq(p.problem(2, 1, no_a21, [U.RAM, U.AXE_WARRIOR] as Array[int]), AttackPlan.tech_hint(M.COVER),
			"piechota w Osłonie dalej wymaga A21")
	assert_eq(q.problem(2, 0, research, [U.RAM, U.MANTLET] as Array[int]),
			"%s: wymaga późniejszej epoki" % AttackPlan.MANOEUVRE_NAMES[M.COVER], "Osłona dalej od epoki II")
	assert_eq(AttackPlan.manoeuvre_tech(M.COVER, U.RAM), "A6", "Taran: A6")
	assert_eq(AttackPlan.manoeuvre_tech(M.COVER), "A21", "bez znanej jednostki A21")
	assert_eq(AttackPlan.missing(M.COVER, U.MANTLET, 1, no_a21), "", "lista manewrów Kota: Osłona dostępna")
	assert_true(AttackPlan.missing(M.COVER, U.MANTLET, 1, _research([])).contains("A6"), "Kot bez A6: brak A6")
	return true


## Drabiniarz umie Szturm z drabinami (decyzja właścicielki): idzie ze wspinającymi się, sam też wchodzi po 2 s.
func test_ladderman_can_climb_with_ladders() -> bool:
	assert_true(AttackPlan.unit_can(M.LADDERS, U.LADDERMAN), "Drabiniarz: Szturm z drabinami")
	assert_true(not AttackPlan.unit_can(M.LADDERS, U.CARPENTER) and not AttackPlan.unit_can(M.LADDERS, U.MANTLET),
			"Cieśla i Kot nie")
	assert_true(AttackPanel.pick_list(U.LADDERMAN).has(M.LADDERS), "na liście manewrów Drabiniarza")
	var c := _castle()
	var ring: Rect2i = c[3]
	var wall_cell := Vector2i(ring.position.x + 1, ring.end.y - 1)
	var p := AttackPlan.new()
	p.add(1, M.LADDERS, wall_cell)
	p.add(2, M.LADDERS, wall_cell)
	var b := _battle(c, [[U.AXE_WARRIOR, 1], [U.LADDERMAN, 1]], [])
	b.set_plan(p)
	var axe := _squad(b, SIDE.ATTACKER, 1)[0]
	var lad := _squad(b, SIDE.ATTACKER, 2)[0]
	_put(axe, wall_cell + Vector2i.DOWN)
	_put(lad, wall_cell + Vector2i(1, 1))
	var axe_at := -1
	var lad_at := -1
	for i in BattleConfig.TICK_HZ * 5:
		b.step()
		if axe.climbed and axe_at < 0:
			axe_at = b.tick
		if lad.climbed and lad_at < 0:
			lad_at = b.tick
	assert_eq(axe_at, BattleConfig.LADDER_CLIMB_FAST_S * BattleConfig.TICK_HZ, "topornik przy Drabiniarzu po 2 s")
	assert_eq(lad_at, BattleConfig.LADDER_CLIMB_FAST_S * BattleConfig.TICK_HZ, "Drabiniarz też wchodzi po 2 s")
	return true


## Wojsko, widok wszystkich jednostek: zakładki osiągniętych epok, domyślnie bieżąca, każda z jednostkami swojej epoki.
func test_army_screen_era_tabs() -> bool:
	var panel := RecruitPanel.new()
	panel.grid = BuildGrid.new(TerrainMap.generate(1337))
	panel.grid.place_kind(_free_cell(panel.grid, K.MANOR), K.MANOR, 6)
	panel.grid.place_kind(_free_cell(panel.grid, K.BARRACKS), K.BARRACKS, 1)
	panel.grid.place_kind(_free_cell(panel.grid, K.SIEGE_WORKSHOP), K.SIEGE_WORKSHOP, 1)
	panel.recruitment = Recruitment.new()
	panel.research = _research(["A5", "A6"])
	panel.economy = Economy.new(0)
	panel.goods = Goods.new(0)
	panel.age = 1
	panel.open()
	assert_eq(panel.era_tab, 1, "domyślnie zakładka bieżącej epoki")
	var era_two := panel.units()
	assert_true(era_two.has(U.LADDERMAN) and era_two.has(U.MANTLET), "epoka II: Drabiniarz i Kot")
	for u in era_two:
		assert_eq(UnitTypes.age(u), 1, "%s z epoki II" % UnitTypes.unit_name(u))
	assert_true(era_two.has(panel.selected), "wybrana jednostka z zakładki")
	panel._activate(RecruitPanel.Target.ERA)
	assert_eq(panel.era_tab, 0, "zakładka I")
	var era_one := panel.units()
	assert_true(era_one.has(U.CARPENTER) and not era_one.has(U.LADDERMAN), "epoka I: Cieśla, bez Drabiniarza")
	assert_true(era_one.has(panel.selected), "wybór przechodzi na zakładkę I")
	panel.open()
	assert_eq(panel.era_tab, 1, "ponowne otwarcie wraca do bieżącej epoki")
	panel.free()
	return true


## Kot w Osłonie przy Taranie bierze strzał wieży; Taran w Osłonie nie bije jednostek.
func test_mantlet_covers_ram_and_ram_does_not_fight() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var ring: Rect2i = c[3]
	var tower := grid.place(Rect2i(ring.end.x + 2, ring.end.y - 2, 1, 1), K.TOWER, 1)
	var p := AttackPlan.new()
	p.add(1, M.RAM_GATE)
	var o := p.add(2, M.COVER)
	o.escort = 1
	var b := _battle(c, [[U.RAM, 1], [U.MANTLET, 1]], [])
	b.set_plan(p)
	b.step()
	var ram := _squad(b, SIDE.ATTACKER, 1)[0]
	var kot := _squad(b, SIDE.ATTACKER, 2)[0]
	var tc := grid.buildings[tower].position
	_put(ram, tc + Vector2i(2, 2))
	_put(kot, tc + Vector2i(3, 3))
	var s: Battle.Structure = b.structures[tower]
	s.cooldown = 0
	var r0 := ram.hp
	var k0 := kot.hp
	b._tower_act(s)
	assert_eq(ram.hp, r0, "Taran nie dostaje strzału")
	assert_true(kot.hp < k0, "strzał bierze Kot")
	# Taran w Osłonie przy toporniku: nie bije obrońcy obok
	var p2 := AttackPlan.new()
	p2.add(1, M.FRONTAL)
	var o2 := p2.add(2, M.COVER)
	o2.escort = 1
	var b2 := _battle(_castle(), [[U.AXE_WARRIOR, 1], [U.RAM, 1]], [[U.SHIELDBEARER, 1]])
	b2.set_plan(p2)
	b2.step()
	var axe := _squad(b2, SIDE.ATTACKER, 1)[0]
	var ram2 := _squad(b2, SIDE.ATTACKER, 2)[0]
	var def := _squad(b2, SIDE.DEFENDER, 1)[0]
	axe.stun = FROZEN
	def.stun = FROZEN
	_put(axe, Vector2i(20, 50))
	_put(ram2, Vector2i(20, 51))
	_put(def, Vector2i(21, 51))
	var d0 := def.hp
	for i in BattleConfig.TICK_HZ * 2:
		b2.step()
	assert_eq(def.hp, d0, "Taran w Osłonie nie walczy z jednostkami")
	return true


# --- Determinizm i serwer ------------------------------------------------------------------------------

func _siege_battle(seed_value: int) -> Battle:
	var c := _castle()
	_moat(c, K.DRY_MOAT, 2)
	var ring: Rect2i = c[3]
	var p := AttackPlan.new()
	p.add(3, M.LADDERS, Vector2i(ring.position.x + 1, ring.end.y - 1))
	p.add(4, M.RAM_GATE)
	var o := p.add(5, M.COVER)
	o.escort = 4
	var b := _battle(c, [[U.CARPENTER, 3], [U.LADDERMAN, 2], [U.AXE_WARRIOR, 4], [U.RAM, 1], [U.MANTLET, 1]],
			[[U.CARPENTER, 2], [U.ARCHER, 3]], seed_value)
	b.apply_research(SIDE.DEFENDER, _research(["O2", "O3"]))
	b.set_plan(p)
	return b


func test_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for run in 2:
		var b := _siege_battle(105)
		winners.append(b.run(BattleConfig.TICK_HZ * 90))
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	var a := _siege_battle(105)
	var before := a.checksum()
	a.bridges[Vector2i(1, 1)] = true
	assert_true(a.checksum() != before, "kładka jest w skrócie stanu")
	var w := _siege_battle(105)
	w._bridge_work[Vector2i(1, 1)] = 5
	assert_true(w.checksum() != before, "postęp budowy kładki jest w skrócie stanu")
	return true


func test_server_migration_knows_new_units() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 23 rodzaje w tej migracji; od #105 (b) (artyleria) najnowsze tabele są w *_artillery.sql
	assert_true(sql.contains("UNIT_COUNT = 23"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 23 $$"), "liczba w private.unit_count")
	assert_true(sql.contains("CARRY = %s" % str(UnitTypes.CARRY.slice(0, 23))) and sql.contains("array%s" % str(UnitTypes.CARRY.slice(0, 23))),
			"udźwig")
	assert_true(sql.contains("UPKEEP = %s" % str(ArmyScale.UPKEEP_BEFORE_862.slice(0, 23))) and sql.contains("array%s" % str(ArmyScale.UPKEEP_BEFORE_862.slice(0, 23))),
			"utrzymanie (Taran 5)")
	assert_true(sql.contains("TRAIN_TIME_S = %s" % str(RecruitmentConfig.TRAIN_TIME_S.slice(0, 23)))
			and sql.contains("array%s" % str(RecruitmentConfig.TRAIN_TIME_S.slice(0, 23))), "czasy szkolenia")
	assert_true(sql.contains("[0, \"\", %d], [1, \"A5\", %d], [1, \"A6\", %d]]" % [K.BARRACKS, K.BARRACKS, K.BARRACKS]),
			"reguły nowych jednostek")
	assert_true(sql.contains("[15, 0, 10, 0], [50, 0, 0, 0]]"), "koszt Drabiniarza i Kota w surowcach")
	assert_true(sql.contains("{\"%d\": 1, \"%d\": 1}, {}, {}, {\"%d\": 2}]" % [G.SHIELD, G.SWORD, G.WET_HIDE]), "mokre skóry Kota")
	assert_true(sql.contains("between 0 and 22"), "siła obrony zna nowe rodzaje")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	var cover := FileAccess.get_file_as_string(PLAN_MIGRATION)
	var trigger := FileAccess.get_file_as_string(COVER_MIGRATION)
	assert_true(cover.contains("MANOEUVRE_AGE = %s" % str(AttackPlan.MANOEUVRE_AGE))
			and cover.contains("array%s" % str(AttackPlan.MANOEUVRE_AGE)), "epoki manewrów")
	assert_true(cover.contains("MANOEUVRE_TECH = %s" % JSON.stringify(AttackPlan.MANOEUVRE_TECH).replace(",", ", ")),
			"technologie manewrów")
	assert_true(cover.contains("COVER_ENGINES = %s" % str(AttackPlan.COVER_ENGINES))
			and cover.contains("v_unit in (%d, %d)" % [AttackPlan.COVER_ENGINES[0], AttackPlan.COVER_ENGINES[1]]),
			"Osłona machin: Taran i Kot")
	assert_true(cover.contains("COVER_ENGINE_TECH = \"%s\"" % AttackPlan.COVER_ENGINE_TECH)
			and cover.contains("v_tech := '%s'" % AttackPlan.COVER_ENGINE_TECH), "Osłona machin po A6")
	assert_true(cover.contains("(array[%d" % AttackPlan.MANOEUVRE_AGE[0]) and trigger.contains("new.attacker_army"),
			"wyzwalacz bierze armię ataku")
	assert_true(not cover.contains("to anon") and not cover.contains("to authenticated;"), "bez uprawnień dla klienta")
	return true
