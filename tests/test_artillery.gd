extends TestCase
## Artyleria epok I–III (#105 PR (b), ADR 0046): Balista, Perriera, Mangonela i Trebusz. Balista bije jednostki
## i przebija ścianę tarcz (co 2 s). Perriera bije najpierw palisady i drewno, obszar 3×3 z jednostkami na 50%
## (co 3 s). Mangonela bije budynki wewnątrz murów, obszar 3×3 (co 4 s). Trebusz bije tylko mury, palisady i bramy
## (co 6 s), nigdy jednostek. W obronie artyleria nie walczy i ma siłę 0. Ten sam seed daje tę samą bitwę, a serwer
## zna te same tabele i technologie (migracja `*_artillery.sql`).

## Utrzymanie sprzed skali armii (#862): ta migracja ma jeszcze starą tabelę.
const ArmyScale := preload("res://tests/test_army_scale.gd")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const M := AttackPlan.Manoeuvre
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261201220000_artillery.sql"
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


# --- Tabele ---------------------------------------------------------------------------------------------

func test_units_and_techs_from_note() -> bool:
	assert_eq(UnitTypes.unit_name(U.TREBUCHET + 1), "Wieża oblężnicza", "za artylerią Wieża i Górnik (#105 PR (c))")
	assert_eq([U.BALLISTA, U.PERRIER, U.MANGONEL, U.TREBUCHET], [23, 24, 25, 26], "indeksy 23–26 (stare zapisy bez zmian)")
	# utrzymanie (przedostatnia liczba) ×2 od ADR 0145 (#1025)
	var expected := {
		U.BALLISTA: ["Balista", 0, 60, 18, 8, "A35", K.SIEGE_WORKSHOP, {R.WOOD: 40}, {G.BOWSTRING: 1}, 6, 60],
		# od #819 (ADR 0101) Perriera płaci też 2 liny od Powroźnika
		U.PERRIER: ["Perriera", 1, 80, 22, 8, "A36", K.SIEGE_WORKSHOP, {R.WOOD: 60}, {G.ROPE: 2}, 10, 80],
		U.MANGONEL: ["Mangonela", 2, 100, 30, 9, "A9", K.SIEGE_WORKSHOP, {R.WOOD: 80}, {G.IRON: 10}, 12, 100],
		U.TREBUCHET: ["Trebusz", 2, 150, 80, 12, "A9", K.SIEGE_WORKSHOP, {R.WOOD: 120}, {G.IRON: 20}, 16, 120],
	}
	for u: int in expected:
		var e: Array = expected[u]
		assert_eq(UnitTypes.unit_name(u), e[0], "nazwa")
		assert_eq(UnitTypes.unit_class(u), UnitTypes.ENGINEERING, "%s: bez przewag klas" % e[0])
		assert_eq(UnitTypes.age(u), e[1], "%s: epoka" % e[0])
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [e[2], e[3], e[4], 1],
				"%s: statystyki z notatki Jednostki" % e[0])
		assert_eq(UnitTypes.required_tech(u), e[5], "%s: technologia" % e[0])
		assert_eq(UnitTypes.building(u), e[6], "%s: budynek" % e[0])
		assert_eq(UnitTypes.resource_cost(u), e[7], "%s: surowce" % e[0])
		assert_eq(UnitTypes.goods_cost(u), e[8], "%s: towary" % e[0])
		assert_eq(UnitTypes.upkeep(u), e[9], "%s: utrzymanie" % e[0])
		assert_eq(UnitTypes.carry(u), 0, "%s: machina bez łupu" % e[0])
		assert_eq(RecruitmentConfig.TRAIN_TIME_S[u], e[10], "%s: czas szkolenia (TYMCZASOWY)" % e[0])
		assert_true(Strength.unit_power(u) > 0, "%s: siła w ataku ze wzoru" % e[0])
		assert_eq(Strength.defense_power(u), 0, "%s: siła obrony 0" % e[0])
		assert_eq(Strength.defense_power(u, BattleConfig.GARRISON_HP_PERCENT), 0, "%s: w garnizonie też 0" % e[0])
	assert_eq([TechTree.age("A35"), TechTree.requires("A35")], [0, ["A2"] as Array[String]], "A35 Balista: I, wymaga A2")
	assert_eq([TechTree.age("A36"), TechTree.requires("A36")], [1, ["A35"] as Array[String]], "A36: II, wymaga A35")
	assert_eq([TechTree.age("A9"), TechTree.requires("A9")], [2, ["A6"] as Array[String]], "A9: III, wymaga A6")
	assert_eq(TechTree.tech_name("A36"), "Machina naciągowa", "nazwa A36")
	assert_eq(TechTree.effect("A9"), "jednostki Mangonela i Trebusz, manewr Wybicie wyłomu", "opis A9")
	# podzakładki epok (#619): kafelki Ataku to technologie jednej epoki
	for a in Ages.COUNT:
		assert_true(ResearchPanel.codes_in(TechTree.Branch.ATTACK, a, Ages.COUNT - 1).size() <= 3 * ResearchPanel.TILE_COLS,
				"Atak epoki %d mieści się w 3 rzędach" % (a + 1))
	assert_true(not BattleConfig.MANTLET_UNITS.has(U.BALLISTA) and not BattleConfig.MANTLET_UNITS.has(U.TREBUCHET), "Kot nie chroni machin")
	return true


func test_icons_and_texts() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	var icons := {}
	for u: int in BattleConfig.ARTILLERY:
		assert_true(PixelIcons.unit_region(u).has_area(), "%s: ikona w atlasie" % UnitTypes.unit_name(u))
		icons[str(PixelIcons.UNITS[u])] = true
		for row: String in PixelIcons.UNITS[u]:
			assert_eq(row.length(), PixelIcons.SIZE, "wiersz ikony 5 px")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor ikony z palety")
	assert_eq(icons.size(), BattleConfig.ARTILLERY.size(), "każda artyleria (od #626 z działami) ma inną ikonę")
	assert_eq(BattleEffects.missile_for(U.BALLISTA), BattleEffects.Missile.BOLT, "Balista: bełt")
	for u: int in [U.PERRIER, U.MANGONEL, U.TREBUCHET]:
		assert_eq(BattleEffects.missile_for(u), BattleEffects.Missile.STONE, "%s: kamień" % UnitTypes.unit_name(u))
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

func test_reload_intervals() -> bool:
	var b := _battle(_castle(), [[U.AXE_WARRIOR, 1]], [])
	assert_eq(b.reload_ticks(U.BALLISTA), 2 * BattleConfig.TICK_HZ, "Balista co 2 s")
	assert_eq(b.reload_ticks(U.PERRIER), 3 * BattleConfig.TICK_HZ, "Perriera co 3 s")
	assert_eq(b.reload_ticks(U.MANGONEL), 4 * BattleConfig.TICK_HZ, "Mangonela co 4 s")
	assert_eq(b.reload_ticks(U.TREBUCHET), 6 * BattleConfig.TICK_HZ, "Trebusz co 6 s")
	assert_eq(b.reload_ticks(U.ARCHER), BattleConfig.ATTACK_COOLDOWN_TICKS, "reszta bez zmian")
	return true


## Balista przebija ścianę tarcz: obrażenia jak bez Tarczownika obok, a łucznik przy tarczach traci 40%.
func test_ballista_ignores_shield_wall() -> bool:
	var b := _battle(_castle(), [[U.BALLISTA, 1], [U.ARCHER, 1]], [[U.AXE_WARRIOR, 1], [U.SHIELDBEARER, 1]])
	var bal := _squad(b, SIDE.ATTACKER, 1)[0]
	var arc := _squad(b, SIDE.ATTACKER, 2)[0]
	var axe := _squad(b, SIDE.DEFENDER, 1)[0]
	var shield := _squad(b, SIDE.DEFENDER, 2)[0]
	_put(axe, Vector2i(20, 50))
	_put(shield, Vector2i(40, 10))
	var bal_bare := b.unit_damage(bal, axe)
	var arc_bare := b.unit_damage(arc, axe)
	_put(shield, Vector2i(21, 50))
	assert_eq(b.unit_damage(bal, axe), bal_bare, "Balista: ściana tarcz nie chroni")
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(arc, axe), arc_bare * BattleConfig.SHIELD_WALL_PERCENT / 100, "łucznik: −40% przy tarczach")
	return true


## Perriera: najpierw palisada; obszar 3×3 rani sąsiednie odcinki w pełni, a wrogów w nim na 50%.
func test_perrier_area_and_targets() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var b := _battle(c, [[U.PERRIER, 1]], [[U.AXE_WARRIOR, 2]])
	var per := _squad(b, SIDE.ATTACKER, 1)[0]
	var defs := _squad(b, SIDE.DEFENDER, 1)
	var hit := Vector2i(ring.position.x + 2, ring.position.y)
	_put(per, hit + Vector2i(0, -5))
	var t := b.artillery_target(per)
	assert_true(t != null and t.kind == K.PALISADE, "Perriera bierze palisadę")
	assert_eq(b.impact_cell(per, t.rect), hit, "trafia w kratkę palisady najbliżej siebie")
	var near := b._structure_at(hit + Vector2i.RIGHT)
	var far := b._structure_at(hit + Vector2i(3, 0))
	_put(defs[0], hit + Vector2i(1, 1))
	_put(defs[1], hit + Vector2i(3, 1))
	var hp := [t.hp, near.hp, far.hp, defs[0].hp, defs[1].hp]
	per.cooldown = 0
	b._strike_structure(per, t)
	assert_true(t.hp < hp[0] and near.hp < hp[1], "trafiona palisada i sąsiednia w obszarze tracą")
	assert_eq(far.hp, hp[2], "palisada 3 kratki dalej cała")
	var lost: int = hp[3] - defs[0].hp
	@warning_ignore("integer_division")
	var half := UnitTypes.attack(U.PERRIER) * BattleConfig.AREA_UNIT_PERCENT / 100
	assert_true(lost >= half * 90 / 100 and lost <= half * 110 / 100 + 1, "wróg w obszarze: 50%% (%d)" % lost)
	assert_eq(defs[1].hp, hp[4], "wróg poza obszarem cały")
	assert_eq(per.cooldown, 3 * BattleConfig.TICK_HZ, "przeładowanie 3 s")
	return true


## Mangonela bierze budynek wewnątrz murów (donżon), nie palisadę przed sobą.
func test_mangonel_targets_inside_walls() -> bool:
	var c := _castle()
	var ring: Rect2i = c[3]
	var b := _battle(c, [[U.MANGONEL, 1]], [])
	var man := _squad(b, SIDE.ATTACKER, 1)[0]
	@warning_ignore("integer_division")
	_put(man, Vector2i(ring.position.x + ring.size.x / 2, ring.end.y + 3))
	var t := b.artillery_target(man)
	assert_true(t != null and t.id == int(c[1]), "cel: donżon wewnątrz pierścienia")
	return true


## Trebusz bije tylko mury, palisady i bramy, a jednostek nigdy.
func test_trebuchet_hits_only_walls() -> bool:
	assert_eq(Battle.structure_damage(U.TREBUCHET, K.PALISADE), 80, "palisada: 80")
	assert_eq(Battle.structure_damage(U.TREBUCHET, K.GATE), 80, "brama: 80")
	assert_eq(Battle.structure_damage(U.TREBUCHET, K.RAMPART), 80, "wał: 80")
	assert_eq(Battle.structure_damage(U.TREBUCHET, K.KEEP), 0, "donżon: nic")
	assert_eq(Battle.structure_damage(U.TREBUCHET, K.LUMBER_HUT), 0, "inne budynki: nic")
	var c := _castle()
	var ring: Rect2i = c[3]
	var b := _battle(c, [[U.TREBUCHET, 1]], [[U.AXE_WARRIOR, 1]])
	var tre := _squad(b, SIDE.ATTACKER, 1)[0]
	var def := _squad(b, SIDE.DEFENDER, 1)[0]
	def.stun = FROZEN
	var spot := Vector2i(ring.position.x - 3, ring.position.y + 1)
	_put(tre, spot)
	_put(def, spot + Vector2i.RIGHT)
	assert_true(b._enemy_for(tre) == null, "Trebusz nie bierze wroga na cel")
	var t := b.artillery_target(tre)
	assert_true(t != null and Battle._breach_kind(t.kind), "cel: odcinek muru")
	var d0 := def.hp
	for i in BattleConfig.TICK_HZ * 7:
		_put(tre, spot)
		b.step()
	assert_eq(def.hp, d0, "wróg obok Trebusza cały")
	var keep: Battle.Structure = b.structures[c[1]]
	assert_eq(keep.hp, keep.max_hp, "donżon cały")
	assert_true(t.hp < t.max_hp, "mur dostał kamień")
	return true


## Artyleria w obronie stoi i nie walczy, nawet z wrogiem obok.
func test_garrison_artillery_is_idle() -> bool:
	var b := _battle(_castle(), [[U.AXE_WARRIOR, 1]], [[U.BALLISTA, 1], [U.PERRIER, 1]])
	var axe := _squad(b, SIDE.ATTACKER, 1)[0]
	axe.stun = FROZEN
	var spot := Vector2i(20, 50)
	_put(axe, spot)
	var defs := _squad(b, SIDE.DEFENDER, 1) + _squad(b, SIDE.DEFENDER, 2)
	for f in defs:
		_put(f, spot + Vector2i.RIGHT)
	var hp := axe.hp
	for i in BattleConfig.TICK_HZ * 4:
		b.step()
	assert_eq(axe.hp, hp, "obrońcy-machiny nie strzelają")
	for f in defs:
		assert_eq(f.cell(), spot + Vector2i.RIGHT, "%s stoi" % UnitTypes.unit_name(f.unit))
	var rec := Recruitment.new()
	rec.add_squad(U.TREBUCHET, 3)
	assert_eq(Strength.crew(rec, null), 0, "siła załogi z artylerii: 0")
	assert_true(Strength.army(rec) > 0, "siła armii (atak) ze wzoru")
	return true


## Manewry: Szturm frontalny, Ostrzał i Oskrzydlenie tak; Osłona, Drabiny, Podpalenie, Tabor i Fałszywy atak nie.
## Sama artyleria walczy (bije), więc atak bez innych jednostek trwa.
func test_manoeuvres_and_lone_artillery() -> bool:
	for u: int in BattleConfig.ARTILLERY:
		var n := UnitTypes.unit_name(u)
		for m: int in [M.FRONTAL, M.RANGED, M.FLANK]:
			assert_true(AttackPlan.unit_can(m, u), "%s: %s" % [n, AttackPlan.MANOEUVRE_NAMES[m]])
		for m: int in [M.COVER, M.LADDERS, M.FIRE, M.CONVOY, M.FEINT, M.RAM_GATE]:
			assert_true(not AttackPlan.unit_can(m, u), "%s: bez %s" % [n, AttackPlan.MANOEUVRE_NAMES[m]])
	var b := _battle(_castle(), [[U.BALLISTA, 1], [U.TREBUCHET, 1]], [])
	assert_eq(b.fighting_count(SIDE.ATTACKER), 2, "artyleria walczy")
	b.step()
	assert_eq(b.winner, Battle.Winner.NONE, "atak samą artylerią trwa")
	return true


## Ostrzał z dystansu Trebuszem: staje w zasięgu bramy i ją bije z daleka.
func test_trebuchet_ranged_order() -> bool:
	var c := _castle()
	var p := AttackPlan.new()
	p.add(1, M.RANGED, (c[0] as BuildGrid).buildings[c[2]].position)
	var b := _battle(c, [[U.TREBUCHET, 1]], [])
	b.set_plan(p)
	var gate: Battle.Structure = b.structures[c[2]]
	for i in BattleConfig.TICK_HZ * 150:
		b.step()
		if gate.hp < gate.max_hp:
			break
	assert_true(gate.hp < gate.max_hp, "brama dostała z Trebusza")
	return true


func _siege(seed_value: int) -> Battle:
	var b := _battle(_castle(), [[U.BALLISTA, 2], [U.PERRIER, 1], [U.MANGONEL, 1], [U.TREBUCHET, 1], [U.AXE_WARRIOR, 6]],
			[[U.ARCHER, 3], [U.SHIELDBEARER, 2], [U.BALLISTA, 1]], seed_value)
	var p := AttackPlan.new()
	p.add(4, M.RANGED)
	b.set_plan(p)
	return b


func test_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for run in 2:
		var b := _siege(26)
		winners.append(b.run(BattleConfig.TICK_HZ * 120))
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	var other := _siege(27)
	other.run(BattleConfig.TICK_HZ * 120)
	assert_true(other.checksum() != sums[0], "inny seed, inny przebieg")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

func test_server_migration_knows_artillery() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 27 rodzajów w tej migracji; od #105 (c) najnowsze tabele są w *_siege_tower_miner.sql
	assert_true(sql.contains("UNIT_COUNT = 27"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 27 $$"), "liczba w private.unit_count")
	for key: String in ["CARRY", "UPKEEP", "TRAIN_TIME_S"]:
		var arr: Array = UnitTypes.CARRY if key == "CARRY" else (ArmyScale.UPKEEP_BEFORE_862 if key == "UPKEEP" else RecruitmentConfig.TRAIN_TIME_S)
		arr = arr.slice(0, 27)
		assert_true(sql.contains("%s = %s" % [key, str(arr)]) and sql.contains("array%s" % str(arr)), key)
	assert_true(sql.contains("[0, \"A35\", %d], [1, \"A36\", %d], [2, \"A9\", %d], [2, \"A9\", %d]]" % [
			K.BARRACKS, K.BARRACKS, K.FORGE, K.FORGE]), "reguły artylerii")
	assert_true(sql.contains("{\"%d\": 1}, {}, {\"%d\": 10}, {\"%d\": 20}]" % [G.BOWSTRING, G.IRON, G.IRON]),
			"cięciwa i żelazo w koszcie")
	assert_true(sql.contains("\"A35\": [0, [\"A2\"]]") and sql.contains("\"A36\": [1, [\"A35\"]]")
			and sql.contains("\"A9\": [2, [\"A6\"]]"), "technologie w drzewku serwera")
	assert_true(sql.contains("between 0 and 26"), "siła obrony zna nowe rodzaje")
	assert_true(sql.contains("array%s" % str(Strength.unit_powers().slice(0, 27))), "siła obrony artylerii 0")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	return true
