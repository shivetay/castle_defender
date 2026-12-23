extends TestCase
## Wieża oblężnicza i Górnik (#105 PR (c), ADR 0046). Wieża (A10, Kuźnia) nie ma ataku: jedzie pod mur, staje przy
## nim i przyjmuje ostrzał, a w obronie stoi (siła 0). Wprowadzanie piechoty na mur to #458. Górnik (A30, Kuźnia) bije
## wręcz jak lekka piechota, broni zamku i jest osłaniany przez Kota (podkop to #460). Ten sam seed daje tę samą bitwę,
## a serwer zna te same tabele i technologie (migracja `*_siege_tower_miner.sql`).

## Utrzymanie sprzed skali armii (#862): ta migracja ma jeszcze starą tabelę.
const ArmyScale := preload("res://tests/test_army_scale.gd")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const M := AttackPlan.Manoeuvre
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261201230000_siege_tower_miner.sql"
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


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


# --- Tabele i rekrutacja ----------------------------------------------------------------------------------

func test_units_and_techs_from_note() -> bool:
	assert_eq([U.SIEGE_TOWER, U.MINER], [27, 28], "dwie nowe jednostki na końcu listy (od #622 za nimi Pikinier i Hakownik)")
	assert_eq([U.SIEGE_TOWER, U.MINER], [27, 28], "indeksy 27–28 (stare zapisy bez zmian)")
	# utrzymanie (trzecia liczba od końca) ×2 od ADR 0145 (#1025)
	var expected := {
		U.SIEGE_TOWER: ["Wieża oblężnicza", 400, 0, 0, 1, "A10", {R.WOOD: 150}, {G.WET_HIDE: 2}, 20, 0, 150],
		U.MINER: ["Górnik", 60, 6, 1, 2, "A30", {R.FOOD: 15}, {}, 2, 5, 30],
	}
	for u: int in expected:
		var e: Array = expected[u]
		assert_eq(UnitTypes.unit_name(u), e[0], "nazwa")
		assert_eq(UnitTypes.unit_class(u), UnitTypes.ENGINEERING, "%s: inżynieria" % e[0])
		assert_eq(UnitTypes.age(u), 2, "%s: epoka III" % e[0])
		assert_eq([UnitTypes.hp(u), UnitTypes.attack(u), UnitTypes.attack_range(u), UnitTypes.speed(u)], [e[1], e[2], e[3], e[4]],
				"%s: statystyki z notatki Jednostki" % e[0])
		assert_eq(UnitTypes.required_tech(u), e[5], "%s: technologia" % e[0])
		# Wieża oblężnicza to machina: od #662 (ADR 0089) z Warsztatu oblężniczego, Górnik zostaje w Kuźni
		var trained_in := K.SIEGE_WORKSHOP if u == U.SIEGE_TOWER else K.FORGE
		assert_eq(UnitTypes.building(u), trained_in, "%s: %s" % [e[0], BuildingTypes.NAMES[trained_in]])
		assert_eq(UnitTypes.resource_cost(u), e[6], "%s: surowce" % e[0])
		assert_eq(UnitTypes.goods_cost(u), e[7], "%s: towary" % e[0])
		assert_eq(UnitTypes.upkeep(u), e[8], "%s: utrzymanie" % e[0])
		assert_eq(UnitTypes.carry(u), e[9], "%s: udźwig" % e[0])
		assert_eq(RecruitmentConfig.TRAIN_TIME_S[u], e[10], "%s: czas szkolenia (TYMCZASOWY)" % e[0])
	assert_eq(Strength.unit_power(U.SIEGE_TOWER), 0, "Wieża bez siły (nie walczy)")
	assert_eq(Strength.defense_power(U.SIEGE_TOWER, BattleConfig.GARRISON_HP_PERCENT), 0, "Wieża w garnizonie: 0")
	assert_true(Strength.defense_power(U.MINER) > 0, "Górnik broni się (siła ze wzoru)")
	assert_eq([TechTree.age("A10"), TechTree.requires("A10")], [2, ["A5"] as Array[String]], "A10: III, wymaga A5")
	assert_eq([TechTree.age("A30"), TechTree.requires("A30")], [2, ["A6"] as Array[String]], "A30: III, wymaga A6")
	assert_eq(TechTree.tech_name("A10"), "Wieże oblężnicze", "nazwa A10")
	assert_eq(TechTree.tech_name("A30"), "Sztuka minierska", "nazwa A30")
	assert_eq(TechTree.effect("A10"), "jednostka Wieża oblężnicza, manewr Wieża oblężnicza", "opis A10 (#458)")
	assert_eq(TechTree.effect("A30"), "jednostka Górnik, manewr Podkop", "opis A30 (#460)")
	# podzakładki epok (#619): kafelki Ataku to technologie jednej epoki
	for a in Ages.COUNT:
		assert_true(ResearchPanel.codes_in(TechTree.Branch.ATTACK, a, Ages.COUNT - 1).size() <= 3 * ResearchPanel.TILE_COLS,
				"Atak epoki %d mieści się w 3 rzędach" % (a + 1))
	return true


func test_recruit_by_age_and_tech() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 11)
	grid.place_kind(_free_cell(grid, K.FORGE), K.FORGE, 11)
	grid.place_kind(_free_cell(grid, K.SIEGE_WORKSHOP), K.SIEGE_WORKSHOP, 11)
	var rec := Recruitment.new()
	var key: Array[String] = ["O1", "G1", "A7", "G6"]
	var base := _research(key)
	var with_a30: Array[String] = ["O1", "G1", "A7", "G6", "A30"]
	var with_a10: Array[String] = ["O1", "G1", "A7", "G6", "A10"]
	assert_eq(rec.availability(U.MINER, grid, base, 2), Recruitment.Result.NEEDS_TECH, "Górnik bez A30 nie")
	assert_eq(rec.availability(U.MINER, grid, _research(with_a30), 2), Recruitment.Result.OK, "Górnik z A30")
	assert_eq(rec.availability(U.MINER, grid, _research(with_a30), 1), Recruitment.Result.WRONG_AGE,
			"Górnik w epoce II nie")
	assert_eq(rec.availability(U.SIEGE_TOWER, grid, base, 2), Recruitment.Result.NEEDS_TECH, "Wieża bez A10 nie")
	assert_eq(rec.availability(U.SIEGE_TOWER, grid, _research(with_a10), 2), Recruitment.Result.OK,
			"Wieża z A10")
	assert_true(RecruitPanel.units_for(K.FORGE).has(U.MINER), "Górnik na liście Kuźni")
	assert_true(RecruitPanel.units_for(K.SIEGE_WORKSHOP).has(U.SIEGE_TOWER), "Wieża oblężnicza na liście Warsztatu (#662)")
	return true


func test_icons_texts_and_manoeuvres() -> bool:
	assert_eq(PixelIcons.UNITS.size(), UnitTypes.count(), "ikona dla każdej jednostki")
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótka nazwa dla każdej jednostki")
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "opis dla każdej jednostki")
	for u: int in [U.SIEGE_TOWER, U.MINER]:
		assert_true(PixelIcons.unit_region(u).has_area(), "%s: ikona w atlasie" % UnitTypes.unit_name(u))
		assert_true(PixelFont.text_width(UnitTypes.SHORT_NAMES[u]) <= PixelFont.text_width("Oszczepnik"),
				"%s: krótka nazwa mieści się na kafelku" % UnitTypes.unit_name(u))
		for row: String in PixelIcons.UNITS[u]:
			assert_eq(row.length(), PixelIcons.SIZE, "wiersz ikony 5 px")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor ikony z palety")
	assert_true(str(PixelIcons.UNITS[U.SIEGE_TOWER]) != str(PixelIcons.UNITS[U.MINER]), "dwie różne ikony")
	# Wieża: tylko Szturm frontalny i Oskrzydlenie (manewr Wieża oblężnicza #458 to rozkaz piechoty)
	for m in AttackPlan.MANOEUVRE_NAMES.size():
		assert_eq(AttackPlan.unit_can(m, U.SIEGE_TOWER), m == M.FRONTAL or m == M.FLANK,
				"Wieża: %s" % AttackPlan.MANOEUVRE_NAMES[m])
	# Górnik jak Saper (lekka inżynieria wręcz), z Podkopem (#460); Kopacz jest pomocnikiem i rozkazów nie ma (#1343)
	for m in AttackPlan.MANOEUVRE_NAMES.size():
		assert_eq(AttackPlan.unit_can(m, U.MINER), AttackPlan.unit_can(m, U.SAPPER) or m == M.MINE,
				"Górnik jak Saper: %s" % AttackPlan.MANOEUVRE_NAMES[m])
	assert_true(not AttackPlan.unit_can(M.MINE, U.DIGGER), "Kopacz bez Podkopu")
	return true


# --- Bitwa ----------------------------------------------------------------------------------------------

## Wieża jedzie pod najbliższy odcinek muru i tam stoi; nikogo i niczego nie rani.
func test_siege_tower_stops_at_wall_and_deals_no_damage() -> bool:
	var c := _castle()
	var b := _battle(c, [[U.SIEGE_TOWER, 1], [U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
	var tower := _squad(b, SIDE.ATTACKER, 1)[0]
	var axe := _squad(b, SIDE.ATTACKER, 2)[0]
	var def := _squad(b, SIDE.DEFENDER, 1)[0]
	axe.stun = FROZEN
	def.stun = FROZEN
	var hp := {}
	for id: int in b.structures:
		hp[id] = b.structures[id].hp
	var wall := b.siege_tower_wall(tower)
	assert_true(wall != null and Battle._breach_kind(wall.kind), "cel: odcinek muru")
	var arrived := -1
	for i in BattleConfig.TICK_HZ * 150:
		b.step()
		if arrived < 0 and Battle._touches(tower.cell(), b.siege_tower_wall(tower).rect):
			arrived = b.tick
		if arrived >= 0 and b.tick > arrived + BattleConfig.TICK_HZ * 5:
			break
	assert_true(arrived >= 0, "Wieża dojechała pod mur")
	var at := tower.cell()
	for i in BattleConfig.TICK_HZ * 3:
		b.step()
	assert_eq(tower.cell(), at, "stoi przy murze")
	for id: int in b.structures:
		assert_eq(b.structures[id].hp, hp[id], "budynek %d cały" % id)
	assert_eq(def.hp, UnitTypes.hp(U.AXE_WARRIOR), "obrońca cały")
	assert_true(b._enemy_for(tower) == null, "Wieża nie szuka wroga")
	return true


## Wieża przyjmuje ostrzał wieży drewnianej jak każda jednostka; same wieże kończą atak.
func test_siege_tower_takes_fire_and_alone_ends_attack() -> bool:
	var c := _castle()
	var grid: BuildGrid = c[0]
	var ring: Rect2i = c[3]
	var tw := grid.place(Rect2i(ring.end.x + 2, ring.end.y - 2, 1, 1), K.TOWER, 1)
	var b := _battle(c, [[U.SIEGE_TOWER, 1]], [])
	var tower := _squad(b, SIDE.ATTACKER, 1)[0]
	_put(tower, grid.buildings[tw].position + Vector2i(2, 2))
	var s: Battle.Structure = b.structures[tw]
	s.cooldown = 0
	var hp := tower.hp
	b._tower_act(s)
	assert_true(tower.hp < hp, "Wieża oblężnicza dostaje strzał")
	assert_eq(b.fighting_count(SIDE.ATTACKER), 0, "Wieża nie walczy")
	b.step()
	assert_eq(b.end_reason, Battle.EndReason.ATTACKERS_ROUTED, "atak samymi wieżami kończy się od razu")
	return true


## Wieża w obronie stoi; Górnik w obronie bije wroga wręcz.
func test_garrison_tower_idle_and_miner_defends() -> bool:
	var b := _battle(_castle(), [[U.AXE_WARRIOR, 1]], [[U.SIEGE_TOWER, 1], [U.MINER, 1]])
	var axe := _squad(b, SIDE.ATTACKER, 1)[0]
	var tower := _squad(b, SIDE.DEFENDER, 1)[0]
	var miner := _squad(b, SIDE.DEFENDER, 2)[0]
	axe.stun = FROZEN
	var spot := Vector2i(20, 50)
	_put(axe, spot)
	_put(tower, spot + Vector2i(3, 0))
	_put(miner, spot + Vector2i.RIGHT)
	var hp := axe.hp
	for i in BattleConfig.TICK_HZ * 3:
		b.step()
	assert_eq(tower.cell(), spot + Vector2i(3, 0), "Wieża w obronie stoi")
	assert_true(axe.hp < hp, "Górnik broni się wręcz")
	var rec := Recruitment.new()
	rec.add_squad(U.SIEGE_TOWER, 2)
	assert_eq(Strength.crew(rec, null), 0, "siła załogi z Wież: 0")
	return true


## Kot osłania Górnika przed strzałami (−60%).
func test_mantlet_protects_miner() -> bool:
	var b := _battle(_castle(), [[U.MINER, 1], [U.MANTLET, 1]], [[U.ARCHER, 1]])
	var miner := _squad(b, SIDE.ATTACKER, 1)[0]
	var kot := _squad(b, SIDE.ATTACKER, 2)[0]
	var archer := _squad(b, SIDE.DEFENDER, 1)[0]
	_put(miner, Vector2i(20, 50))
	_put(archer, Vector2i(20, 45))
	_put(kot, Vector2i(40, 20))
	var bare := b.unit_damage(archer, miner)
	_put(kot, Vector2i(21, 50))
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(archer, miner), bare * BattleConfig.MANTLET_PERCENT / 100, "Górnik przy Kocie: −60%")
	assert_true(BattleConfig.MANTLET_UNITS.has(U.MINER), "Górnik na liście osłony Kota")
	return true


func _siege(seed_value: int) -> Battle:
	var b := _battle(_castle(), [[U.SIEGE_TOWER, 1], [U.MINER, 5], [U.MANTLET, 1], [U.AXE_WARRIOR, 4]],
			[[U.ARCHER, 3], [U.MINER, 2], [U.SIEGE_TOWER, 1]], seed_value)
	var p := AttackPlan.new()
	p.add(1, M.FLANK)
	b.set_plan(p)
	return b


func test_deterministic() -> bool:
	var sums: Array[int] = []
	var winners: Array[int] = []
	for run in 2:
		var b := _siege(28)
		winners.append(b.run(BattleConfig.TICK_HZ * 120))
		sums.append(b.checksum())
	assert_eq(winners[0], winners[1], "ten sam zwycięzca")
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	var other := _siege(29)
	other.run(BattleConfig.TICK_HZ * 120)
	assert_true(other.checksum() != sums[0], "inny seed, inny przebieg")
	return true


# --- Serwer ---------------------------------------------------------------------------------------------

func test_server_migration_knows_new_units() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	# 29 rodzajów w tej migracji; od #622 (Pikinier i Hakownik) najnowsze tabele są w *_pikeman_arquebusier.sql
	assert_true(sql.contains("UNIT_COUNT = 29"), "liczba jednostek w komentarzu")
	assert_true(sql.contains("as $$ select 29 $$"), "liczba w private.unit_count")
	for pair: Array in [["CARRY", UnitTypes.CARRY.slice(0, 29)], ["UPKEEP", ArmyScale.UPKEEP_BEFORE_862.slice(0, 29)],
			["TRAIN_TIME_S", RecruitmentConfig.TRAIN_TIME_S.slice(0, 29)]]:
		assert_true(sql.contains("%s = %s" % [pair[0], str(pair[1])]) and sql.contains("array%s" % str(pair[1])), pair[0] as String)
	assert_true(sql.contains("[2, \"A10\", %d], [2, \"A30\", %d]]" % [K.FORGE, K.FORGE]), "reguły Wieży i Górnika")
	assert_true(sql.contains("{\"%d\": 2}, {}]" % G.WET_HIDE), "mokre skóry Wieży")
	assert_true(sql.contains("\"A10\": [2, [\"A5\"]]") and sql.contains("\"A30\": [2, [\"A6\"]]"), "technologie w drzewku serwera")
	assert_true(sql.contains("between 0 and 28"), "siła obrony zna nowe rodzaje")
	assert_true(sql.contains("array%s" % str(Strength.unit_powers().slice(0, 29))), "siła obrony: Wieża 0, Górnik ze wzoru")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	return true
