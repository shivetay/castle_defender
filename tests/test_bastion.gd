extends TestCase
## Bastion (#959, O14, O17, ADR 0139): pięciokątny budynek 2×2 epoki V z grotem w jedną z 8 stron. Kurtyna łączy się
## z nim tylko od szyi, limit rośnie z poziomem Dworu (2 na V.1, 6 na V.5), grot idzie do zapisu. W bitwie strzela
## jak baszta, z O11 ma 2 działa, a z O17 Krzyżowy ogień bije o 25% mocniej i najpierw wrogów pod murem.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const F := BuildingTypes.Facing
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const V1 := 21
const MIGRATION := "res://supabase/migrations/20270116100000_bastion.sql"
const STATES: Array[int] = [BuildingTypes.State.INTACT, BuildingTypes.State.CRACKED, BuildingTypes.State.BREACHED,
		BuildingTypes.State.RUBBLE]


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100_000_000
		e.capacities[res] = 100_000_000
	return e


func _grid(manor: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, manor)
	return grid


## Wolny prostokąt 2×2 przesunięty od Dworu o `d` kratek (do szukania od tego miejsca).
func _spot(grid: BuildGrid, d: Vector2i) -> Rect2i:
	var m := grid.buildings[grid.manor_id()]
	return grid.spot_near(m.get_center() as Vector2i + d, K.BASTION, 20)


func _first(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


# --- Dane ----------------------------------------------------------------------------------------------

func test_building() -> bool:
	assert_eq(K.BASTION, 52, "rodzaj 52 na końcu, jak na serwerze")
	assert_eq(K.BASTION, K.FOUNDRY + 1, "za Odlewnią (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.NAMES[K.BASTION], "Bastion", "nazwa")
	assert_eq(BuildingTypes.SHORT_NAMES[K.BASTION], "Bastion", "napis na kafelku")
	assert_eq(BuildingTypes.size_of(K.BASTION), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.BASTION), BuildingTypes.Category.DEFENSE, "w Obronie")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.BASTION), BuildingTypes.BUILD_BAR.find(K.ROUND_TOWER) + 1,
			"na pasku budowy za Basztą okrągłą")
	assert_true(BuildingTypes.BUILD_BAR.has(K.ROUND_TOWER), "Baszta okrągła zostaje na pasku")
	assert_true(BuildingTypes.is_tower(K.BASTION), "baszta w linii muru")
	assert_true(BuildingTypes.has_facing(K.BASTION), "ma grot")
	assert_true(not BuildingTypes.can_rotate(K.BASTION), "nie obraca się jak 3×2")
	assert_true(not BuildingTypes.is_wooden(K.BASTION), "ziemia i cegła, nie drewno")
	assert_eq(BuildConfig.start_level(K.BASTION), Ages.total_level(4, 1), "od poziomu 1 epoki V")
	assert_eq(BuildConfig.required_tech(K.BASTION), "O14", "po O14 Szkoła włoska")
	assert_eq(BuildConfig.BASE_COST[K.BASTION], [150, 120, 80, 10], "Baszta okrągła ×2, drewno do 150 (Magazyn), 10 złota")
	assert_eq(BuildConfig.cost(K.BASTION, 21), [35700, 28560, 19040, 2380] as Array[int], "V.1 ze złotem")
	assert_eq(BuildConfig.BASE_TIME_S[K.BASTION], 60, "czas bazowy 60 s")
	assert_eq(int(BattleConfig.KIND_HP_PERCENT[K.BASTION]), 350, "wytrzymałość 350%")
	assert_true(BuildPanel.DESCRIPTIONS.has(K.BASTION), "opis w panelu budowy")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.BASTION]) <= 60, "napis mieści się na kafelku")
	for name in BuildingTypes.FACING_NAMES:
		assert_true(PixelFont.text_width(name) <= Hud.BUTTON_SIZE.x - 4, "„%s” mieści się na przycisku" % name)
	assert_true(PixelFont.text_width(Hud.FACING_AUTO_LABEL) <= Hud.BUTTON_SIZE.x - 4, "Od Dworu mieści się")
	return true


func test_tech_texts() -> bool:
	assert_true(not TechTree.effect("O17").contains("wkrótce"), "O17 działa")
	assert_true(Battle.battle_tech_codes().has("O17"), "O17 idzie do bitwy")
	assert_true(BuildConfig.is_unlocked(K.BASTION, _research(["O14"])), "O14 odblokowuje")
	assert_true(not BuildConfig.is_unlocked(K.BASTION, _research([])), "bez O14 nie")
	return true


func test_count_limit() -> bool:
	assert_eq(BuildConfig.count_limit(K.BASTION, 20), 0, "epoka IV: żadnego")
	assert_eq(BuildConfig.count_limit(K.BASTION, 21), 2, "V.1: 2")
	assert_eq(BuildConfig.count_limit(K.BASTION, 22), 3, "V.2: 3")
	assert_eq(BuildConfig.count_limit(K.BASTION, 25), 6, "V.5: 6")
	assert_eq(BuildConfig.count_limit(K.ROUND_TOWER, 25), -1, "inne rodzaje bez limitu")
	return true


# --- Grot i szyja ----------------------------------------------------------------------------------------

func test_facing_toward() -> bool:
	var cases := {Vector2i(0, -5): F.N, Vector2i(5, -5): F.NE, Vector2i(5, 0): F.E, Vector2i(4, 3): F.SE,
			Vector2i(0, 9): F.S, Vector2i(-3, 3): F.SW, Vector2i(-7, 1): F.W, Vector2i(-2, -2): F.NW,
			Vector2i(12, 4): F.E, Vector2i(12, 5): F.SE, Vector2i.ZERO: F.S}
	for d: Vector2i in cases:
		assert_eq(BuildingTypes.facing_toward(Vector2i(10, 10), Vector2i(10, 10) + d), int(cases[d]), "kierunek %s" % d)
	for f in 8:
		assert_eq(BuildingTypes.next_facing(f), (f + 1) % 8, "obrót o 45° z %d" % f)
	return true


func test_gorge_joins() -> bool:
	# grot na Pd: górny rząd od Zach, Pn i Wsch; dolny rząd nigdy
	assert_true(BuildingTypes.gorge_joins(F.S, Vector2i(0, 0), Vector2i.LEFT), "Pd: lewa górna od Zach")
	assert_true(BuildingTypes.gorge_joins(F.S, Vector2i(0, 0), Vector2i.UP), "Pd: lewa górna od Pn")
	assert_true(BuildingTypes.gorge_joins(F.S, Vector2i(1, 0), Vector2i.RIGHT), "Pd: prawa górna od Wsch")
	assert_true(not BuildingTypes.gorge_joins(F.S, Vector2i(0, 1), Vector2i.LEFT), "Pd: lewa dolna to czoło")
	assert_true(not BuildingTypes.gorge_joins(F.S, Vector2i(1, 1), Vector2i.DOWN), "Pd: grot")
	# grot narożny na Pd-Wsch: tylko lewa górna od Pn i Zach
	assert_true(BuildingTypes.gorge_joins(F.SE, Vector2i(0, 0), Vector2i.UP), "Pd-Wsch: od Pn")
	assert_true(BuildingTypes.gorge_joins(F.SE, Vector2i(0, 0), Vector2i.LEFT), "Pd-Wsch: od Zach")
	assert_true(not BuildingTypes.gorge_joins(F.SE, Vector2i(1, 0), Vector2i.UP), "Pd-Wsch: prawa górna to bark")
	assert_true(not BuildingTypes.gorge_joins(F.SE, Vector2i(0, 1), Vector2i.LEFT), "Pd-Wsch: lewa dolna to bark")
	# obrót: grot na Pn łączy dolny rząd
	assert_true(BuildingTypes.gorge_joins(F.N, Vector2i(1, 1), Vector2i.DOWN), "Pn: od Pd")
	assert_true(not BuildingTypes.gorge_joins(F.N, Vector2i(1, 0), Vector2i.RIGHT), "Pn: górny rząd to czoło")
	return true


func test_default_facing_away_from_manor() -> bool:
	var grid := _grid(V1)
	var east := grid.place(_spot(grid, Vector2i(10, 0)), K.BASTION, V1)
	var south := grid.place(_spot(grid, Vector2i(0, 10)), K.BASTION, V1)
	assert_true(east != 0 and south != 0, "bastiony stoją")
	assert_eq(grid.facing_of(east), F.E, "na wschód od Dworu grot na wschód")
	assert_eq(grid.facing_of(south), F.S, "na południe od Dworu grot na południe")
	var chosen := grid.place(_spot(grid, Vector2i(-10, 0)), K.BASTION, V1, F.NE)
	assert_eq(grid.facing_of(chosen), F.NE, "wybrany grot zostaje")
	assert_eq(grid.wall_mask(chosen), F.NE, "rysunek dostaje grot jako maskę")
	return true


func test_curtain_joins_only_at_gorge() -> bool:
	var grid := _grid(V1)
	var r := _spot(grid, Vector2i(12, 12))
	var bastion := grid.place(r, K.BASTION, V1, F.S)
	assert_true(bastion != 0, "bastion stoi")
	var gorge := grid.place(Rect2i(r.position + Vector2i(-1, 0), Vector2i.ONE), K.PALISADE, V1)
	var face := grid.place(Rect2i(r.position + Vector2i(-1, 1), Vector2i.ONE), K.PALISADE, V1)
	assert_true(gorge != 0 and face != 0, "odcinki stoją")
	assert_true(grid.wall_mask(gorge) & BuildingTypes.E != 0, "kurtyna przy szyi łączy się z bastionem")
	assert_true(grid.wall_mask(face) & BuildingTypes.E == 0, "kurtyna przy czole nie")
	var stubs := grid.wall_stubs(bastion)
	assert_true(stubs.has(Vector3i(r.position.x, r.position.y, BuildingTypes.W)), "wpust od szyi")
	assert_true(not stubs.has(Vector3i(r.position.x, r.position.y + 1, BuildingTypes.W)), "bez wpustu przy czole")
	return true


# --- Zapis -------------------------------------------------------------------------------------------------

func test_save_round_trip() -> bool:
	var grid := _grid(25)  # Dwór epoki V wczytuje się na jej ostatnim poziomie (ADR 0123)
	var id := grid.place(_spot(grid, Vector2i(10, 0)), K.BASTION, 23, F.SW)
	var data := grid.save_data()
	var entry: Array = []
	for e: Array in data["buildings"]:
		if int(e[0]) == id:
			entry = e
	assert_eq(entry.size(), 8, "wpis z grotem w ósmym polu")
	assert_eq(int(entry[7]), F.SW, "grot w zapisie")
	var json: Variant = JSON.parse_string(JSON.stringify(data))
	var copy := BuildGrid.new(grid.terrain)
	copy.load_data(json as Dictionary)
	assert_eq(copy.kinds.get(id, -1), K.BASTION, "bastion wraca z zapisu")
	assert_eq(copy.facing_of(id), F.SW, "z tym samym grotem")
	assert_eq(copy.save_data(), grid.save_data(), "zapis po wczytaniu bez zmian")
	return true


func test_load_rejects_bad_bastion() -> bool:
	var grid := _grid(V1)
	var id := grid.place(_spot(grid, Vector2i(10, 0)), K.BASTION, V1, F.E)
	var good := grid.save_data()
	for bad: Variant in [8, -1, 2.5, "2"]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(good))
		for e: Array in data["buildings"]:
			if int(e[0]) == id:
				e[7] = bad
		var copy := BuildGrid.new(grid.terrain)
		copy.load_data(data)
		assert_true(not copy.kinds.has(id), "grot %s odrzucony" % str(bad))
	var short: Dictionary = JSON.parse_string(JSON.stringify(good))
	for e: Array in short["buildings"]:
		if int(e[0]) == id:
			e.resize(7)
	var copy := BuildGrid.new(grid.terrain)
	copy.load_data(short)
	assert_true(not copy.kinds.has(id), "bastion bez grotu odrzucony")
	return true


# --- Kolejka budowy ---------------------------------------------------------------------------------------

func test_order_with_facing_and_limit() -> bool:
	var grid := _grid(V1)
	var e := _rich()
	var research := _research(["O14"])
	var queue := BuildQueue.new()
	queue.extra_slots = BuildConfig.MAX_EXTRA_SLOTS
	var at := _spot(grid, Vector2i(10, 0)).position
	assert_eq(queue.order_build(grid, e, at, K.BASTION, 0, research, 1, false, -1, F.NW), BuildQueue.Result.OK, "pierwszy")
	assert_eq(grid.facing_of(queue.placed_id), F.NW, "plac budowy z wybranym grotem")
	assert_eq(queue.order_build(grid, e, _spot(grid, Vector2i(-10, 0)).position, K.BASTION, 0, research),
			BuildQueue.Result.OK, "drugi")
	assert_eq(queue.check_build(grid, e, _spot(grid, Vector2i(0, 10)).position, K.BASTION, research),
			BuildQueue.Result.LIMIT, "trzeci przy Dworze V.1 to limit")
	grid.levels[grid.manor_id()] = 22
	assert_eq(queue.check_build(grid, e, _spot(grid, Vector2i(0, 10)).position, K.BASTION, research),
			BuildQueue.Result.OK, "Dwór V.2: trzeci wolno")
	assert_true(not queue.message(BuildQueue.Result.LIMIT).is_empty(), "komunikat limitu")
	var old := _grid(20)
	assert_true(queue.check_build(old, e, _spot(old, Vector2i(10, 0)).position, K.BASTION, research)
			!= BuildQueue.Result.OK, "przed epoką V nie stanie")
	return true


func test_preview_facing() -> bool:
	var grid := _grid(V1)
	var at := _spot(grid, Vector2i(0, 10)).position
	var auto := BuildPreview.new(at, K.BASTION)
	assert_eq(auto.facing_on(grid), F.S, "bez wyboru: od Dworu")
	var chosen := BuildPreview.new(at, K.BASTION, 1, false, -1, F.W)
	assert_eq(chosen.facing_on(grid), F.W, "wybrany grot")
	assert_eq(BuildPreview.new(at, K.TOWER, 1, false, -1, F.W).facing_on(grid), -1, "inne rodzaje bez grotu")
	return true


# --- Rysunek ---------------------------------------------------------------------------------------------

func test_art_all_facings_and_levels() -> bool:
	var allowed: Array[Color] = []
	for list: Array[Color] in [Palette.TURF, Palette.BRICK_RED, Palette.SANDSTONE, Palette.EARTH, Palette.TIMBER,
			Palette.MASONRY, Palette.SLATE, Palette.WOOD]:
		allowed.append_array(list)
	allowed.append(Palette.BUILDING_OUTLINE)
	allowed.append(BuildingArt.age_flag(4))
	var seen: Dictionary[PackedByteArray, bool] = {}
	for f in 8:
		for lv in range(21, 26):
			var img := BuildingArt.make_image(K.BASTION, lv, BuildingTypes.State.INTACT, f)
			assert_eq(img.get_size(), Vector2i(16, 16), "grot %d, poziom %d: 16×16" % [f, lv])
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if c.a < 1.0:
						continue
					assert_true(allowed.has(c), "grot %d, poziom %d: kolor %s z palety" % [f, lv, c.to_html()])
			seen[img.get_data()] = true
	assert_eq(seen.size(), 40, "każdy grot i poziom wygląda inaczej")
	return true


func test_art_states() -> bool:
	var intact := BuildingArt.make_image(K.BASTION, 23, BuildingTypes.State.INTACT, F.S)
	for state: int in STATES:
		var img := BuildingArt.make_image(K.BASTION, 23, state, F.S)
		assert_eq(img.get_size(), Vector2i(16, 16), "stan %d" % state)
		if state != BuildingTypes.State.INTACT:
			assert_true(img.get_data() != intact.get_data(), "stan %d inny niż cały" % state)
	var breached := BuildingArt.make_image(K.BASTION, 23, BuildingTypes.State.BREACHED, F.S)
	assert_true(breached.get_pixel(8, 13).a == 0.0 or breached.get_pixel(7, 13).a == 0.0, "wyłom w grocie")
	assert_eq(BuildingArt.make_image(K.BASTION, 23, 0, F.E).get_data(),
			BuildingArt.make_image(K.BASTION, 23, 0, F.E).get_data(), "rysunek deterministyczny")
	return true


# --- Bitwa ------------------------------------------------------------------------------------------------

## Donżon w pierścieniu kurtyny poziomu 21; w rogu Bastion z grotem na Pd-Zach, Prochownia przy donżonie.
func _battle(techs: Array[String], attackers: Array = [[U.AXE_WARRIOR, 6]], seed_value: int = 959) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, V1)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, V1)
	grid.place(Rect2i(ring.position + Vector2i(1, 1), Vector2i(2, 2)), K.BASTION, V1, F.NW)
	var house := grid.spot_near(grid.buildings[keep].end + Vector2i(1, 1), K.POWDER_HOUSE, 20)
	grid.place(house, K.POWDER_HOUSE, 16)
	var b := Battle.create_squads(grid, keep, attackers, [[U.ARCHER, 3]], SPAWN, seed_value)
	b.apply_research(SIDE.DEFENDER, _research(techs))
	return b


func test_bastion_guns_and_hp() -> bool:
	var b := _battle(["O11"])
	var s := _first(b, K.BASTION)
	assert_true(s != null, "bastion w bitwie")
	assert_eq(b.gun_slots(s), int(BattleConfig.GUN_SLOTS[K.BASTION]), "z O11 dwa działa")
	assert_eq(int(BattleConfig.GUN_SLOTS[K.BASTION]), 2, "2 miejsca")
	assert_eq(_battle([]).gun_slots(_first(_battle([]), K.BASTION)), 0, "bez O11 bez dział")
	var tower_hp: int = BattleConfig.BASE_HP * BattleConfig.LEVEL_HP_PERCENT[V1 - 1] / 100
	assert_eq(s.max_hp, tower_hp * 350 / 100, "wytrzymałość 350%")
	assert_true(Battle.artillery_tower(K.BASTION, V1), "plan obrony pokazuje zasięg dział")
	return true


func test_crossfire_damage() -> bool:
	var plain := _battle(["O11"])
	var cross := _battle(["O11", "O17"])
	var s := _first(plain, K.BASTION)
	var c := _first(cross, K.BASTION)
	assert_eq(plain.crossfire_damage(s, 100), 100, "bez O17 bez zmian")
	assert_eq(cross.crossfire_damage(c, 100), 125, "z O17 +25%")
	assert_eq(cross.crossfire_damage(c, BattleConfig.TOWER_ATTACK),
			BattleConfig.TOWER_ATTACK * BattleConfig.CROSSFIRE_PERCENT / 100, "strzała +25%")
	assert_true(not plain.crossfire(s) and cross.crossfire(c), "Krzyżowy ogień tylko z O17")
	var keep := _first(cross, K.KEEP)
	assert_true(not cross.crossfire(keep), "inne budynki bez premii")
	return true


## Z O17 Bastion bez celu z priorytetu bierze wroga pod murem przed bliższym w polu (jak Baszta okrągła).
func test_crossfire_prefers_under_wall() -> bool:
	for techs: Array[String] in [["O11"] as Array[String], ["O11", "O17"] as Array[String]]:
		var b := _battle(techs, [[U.AXE_WARRIOR, 2]])
		b.record_fx = true
		var s := _first(b, K.BASTION)
		var ring := _first(b, K.KEEP).rect.grow(4)
		var attackers: Array[Battle.Fighter] = []
		for f in b.fighters:
			if f.side == SIDE.ATTACKER:
				attackers.append(f)
		# pod kurtyną od zewnątrz (dalej) i w środku pierścienia z dala od murów (bliżej)
		_put(attackers[0], ring.position + Vector2i(-1, 4))
		_put(attackers[1], ring.position + Vector2i(2, 4))
		var o := Battle.structure_origin(s.rect)
		assert_true(Battle._dist2(o.x, o.y, attackers[1].x, attackers[1].y)
				< Battle._dist2(o.x, o.y, attackers[0].x, attackers[0].y), "wróg w polu bliżej")
		assert_true(b.under_wall(attackers[0]) and not b.under_wall(attackers[1]), "jeden pod murem, drugi nie")
		s.cooldown = 0
		b.take_fx()
		b._tower_act(s)
		var target := Vector2i(-1, -1)
		for e in b.take_fx():
			if e[1] == Battle.Fx.SHOT and e[2] == Battle.FX_TOWER:
				target = Vector2i(e[5], e[6])
		var expect := attackers[0] if techs.has("O17") else attackers[1]
		assert_eq(target, Vector2i(expect.x, expect.y), "%s: %s" % [techs, "pod murem" if techs.has("O17") else "najbliższy"])
	return true


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func test_same_seed_same_battle() -> bool:
	var a := _battle(["O11", "O17"], [[U.AXE_WARRIOR, 6], [U.RAM, 1]])
	a.run()
	var again := _battle(["O11", "O17"], [[U.AXE_WARRIOR, 6], [U.RAM, 1]])
	again.run()
	assert_eq(again.checksum(), a.checksum(), "ten sam zamek i seed: ta sama bitwa")
	var plain := _battle(["O11"], [[U.AXE_WARRIOR, 6], [U.RAM, 1]])
	plain.run()
	assert_true(plain.checksum() != a.checksum(), "O17 zmienia bitwę")
	return true


# --- Serwer ------------------------------------------------------------------------------------------------

## Migracja serwera ma te same liczby co klient (koszt, czas, technologia, limit).
## Zwiad (#959): raport serwera niesie grot Bastionu jako siódme pole; zarys w planie ataku patrzy tam samo. Grot spoza
## 0..7 albo przy innym rodzaju odpada do -1 (grot od Dworu), a wpis z 7 polami innego rodzaju nadal przechodzi.
func test_scout_intel_carries_facing() -> bool:
	var intel := ScoutIntel.from_server({"region": [10, 10, 8, 8], "buildings": [
			[10, 10, 2, 2, K.BASTION, 21, F.SW], [13, 10, 2, 2, K.BASTION, 21, 9], [16, 10, 1, 1, K.TOWER, 5, 3],
			[10, 13, 2, 2, K.BASTION, 21]]})
	assert_eq(intel.buildings.size(), 4, "wszystkie wpisy w obszarze")
	assert_eq(int(intel.buildings[0][3]), F.SW, "grot z raportu")
	assert_eq(int(intel.buildings[1][3]), -1, "grot 9 odrzucony")
	assert_eq(int(intel.buildings[2][3]), -1, "wieża bez grotu")
	assert_eq(int(intel.buildings[3][3]), -1, "stary raport bez grotu")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var id := grid.place_outline(intel.buildings[0][0] as Rect2i, K.BASTION, 21, int(intel.buildings[0][3]))
	assert_true(id != 0, "zarys stoi")
	assert_eq(grid.facing_of(id), F.SW, "zarys z grotem z raportu")
	return true


func test_migration_mirrors_client() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("in (51, 52) then 21"), "start z poziomu 21")
	assert_true(sql.contains("\"52\": %s" % str(BuildConfig.BASE_COST[K.BASTION])), "koszt bazowy")
	assert_true(sql.contains("\"52\": \"O14\""), "technologia O14")
	assert_true(sql.contains("private.json_int(x.e -> 7, 0, 7)"), "grot 0..7")
	assert_true(sql.contains("BASTION_LIMIT_FIRST = %d" % BuildConfig.BASTION_LIMIT_FIRST), "limit jak w kliencie")
	assert_true(sql.contains("create or replace function private.scout_intel("), "zwiad z grotem")
	assert_true(sql.contains("o.x0 < b.x0 + 2 and o.x0 + o.w > b.x0"), "Bastion nie zachodzi na inne budynki")
	return true
