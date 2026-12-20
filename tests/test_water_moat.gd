extends TestCase
## Fosa wodna (#446, O10, ADR 0037): odcinek 1×1 epoki III, stawiany od poziomu 11 po O10, stoi wszędzie.
## W bitwie Taran atakującego jej nie przejedzie, reszta atakujących idzie po niej wpław (25% szybkości),
## a obrońca (także konnica Wypadu i w polu) przechodzi ją bez spowolnienia. Atakujący w wodzie dostaje więcej od strzał i kul (#1271). Nie rani i nie da się jej zburzyć.
## Rysunek łączy się z sąsiednią fosą (maska N/E/S/W), 5 poziomów i 4 stany. Serwer zna te same liczby
## (migracja `*_water_moat.sql`).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := EconomyConfig.Res
const SIDE := Battle.Side
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261201130000_water_moat.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


func _castle() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 11)
	grid.place(grid.keep_spot(64), K.KEEP, 11)
	return grid


## Wolna kratka z wolnymi, suchymi sąsiadami z lewej i z prawej (do sprawdzenia drogi przez fosę).
func _crossing(grid: BuildGrid) -> Vector2i:
	var c := DefensePlan.keep_center(grid)
	for ring in range(4, 20):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var p := c + Vector2i(dx, dy)
				var ok := true
				for q: Vector2i in [p + Vector2i.LEFT, p, p + Vector2i.RIGHT]:
					ok = ok and grid.can_place(Rect2i(q, Vector2i.ONE), K.WATER_MOAT)
				if ok:
					return p
	return Vector2i(-1, -1)


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _side(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _battle(grid: BuildGrid, attackers: Array, defenders: Array, seed_value: int = 5) -> Battle:
	return Battle.for_castle_squads(grid, attackers, defenders, BotCastle.edge_road(grid.terrain), seed_value)


## Krok w prawo o 10 kratek z kratki `c`: o ile podjednostek przesunął się pierwszy wojownik strony `side`.
func _step_from(b: Battle, side: int, c: Vector2i) -> int:
	var f := _side(b, side)[0]
	_put(f, c)
	var x0 := f.x
	b._move_toward(f, f.x + 10 * BattleConfig.SUB, f.y)
	return f.x - x0


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.WATER_MOAT], "Fosa zalewowa", "nazwa")
	assert_eq(K.WATER_MOAT, K.CROSSBOW_WORKSHOP + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.size_of(K.WATER_MOAT), Vector2i(1, 1), "odcinek 1×1")
	assert_eq(BuildingTypes.category(K.WATER_MOAT), BuildingTypes.Category.DEFENSE, "w Umocnieniach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.WATER_MOAT), BuildingTypes.BUILD_BAR.find(K.DRY_MOAT) + 1,
			"na pasku budowy za Fosą suchą")
	assert_eq(BuildConfig.start_level(K.WATER_MOAT), Ages.total_level(2, 1), "od poziomu 1 epoki III")
	assert_true(BuildingTypes.has_levels(K.WATER_MOAT), "ulepsza się do III.5")
	assert_eq(BuildConfig.required_tech(K.WATER_MOAT), "O10", "po O10")
	assert_eq(BuildConfig.BASE_COST[K.WATER_MOAT], [10, 20, 15, 0], "koszt bazowy")
	assert_eq(BuildConfig.cost(K.WATER_MOAT, 11), [320, 640, 480, 0] as Array[int], "koszt III.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.WATER_MOAT], 10, "czas bazowy")
	assert_eq(BuildConfig.time_ms(K.WATER_MOAT, 11), 10 * 320 * 1000, "czas III.1 jak umocnienia")
	assert_true(BuildingTypes.is_passable(K.WATER_MOAT), "przechodnia")
	assert_true(not BuildingTypes.is_wooden_at(K.WATER_MOAT, 11), "nie płonie")
	assert_true(not BuildingTypes.needs_water(K.WATER_MOAT), "stoi wszędzie, nie tylko przy wodzie")
	assert_true(not BuildingTypes.is_wall(K.WATER_MOAT), "nie jest murem (nie liczy się do pierścienia)")
	assert_eq(Strength.fort_power(K.WATER_MOAT, 11), 0, "nie liczy się do Siły celu PvP")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.WATER_MOAT]) <= PixelFont.text_width("Wytwórca zbroi"),
			"napis na kafelku się mieści")
	return true


func test_order_needs_o10_and_age_three() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, 10)
	var cell := _crossing(grid)
	assert_eq(q.order_build(grid, e, cell, K.WATER_MOAT, T0, _research(["O1", "O2", "O3", "O6"])),
			BuildQueue.Result.NEEDS_TECH, "bez O10 nie")
	assert_eq(q.order_build(grid, e, cell, K.WATER_MOAT, T0, _research(["O10"])), BuildQueue.Result.NEEDS_MANOR,
			"Dwór w epoce II: nie")
	var grid3 := BuildGrid.new(TerrainMap.generate(1337))
	grid3.place(grid3.manor_spot(grid3.terrain.size), K.MANOR, 11)
	var before := e.amounts[R.STONE]
	assert_eq(q.order_build(grid3, e, _crossing(grid3), K.WATER_MOAT, T0, _research(["O10"])), BuildQueue.Result.OK,
			"Dwór w epoce III i O10: tak")
	assert_eq(q.orders[0].level, 11, "zlecenie od razu na III.1")
	assert_eq(before - e.amounts[R.STONE], 640, "koszt III.1")
	return true


## Taran atakującego nie przejedzie fosy wodnej. Piechota przechodzi (jej droga jest wolna), a obrońca jeździ
## własną siatką konnicy, na której fosa jest przejściem.
func test_ram_cannot_cross() -> bool:
	var grid := _castle()
	var c := _crossing(grid)
	assert_true(c.x >= 0, "jest miejsce na fosę")
	var id := grid.place(Rect2i(c, Vector2i.ONE), K.WATER_MOAT, 11)
	var b := _battle(grid, [[U.RAM, 1], [U.AXE_WARRIOR, 1]], [[U.RIDER, 1]])
	assert_true(not b.structures.has(id), "fosa nie jest budynkiem bitwy")
	assert_eq(b.water_moat.get(c, 0), 11, "kratka fosy zalewowej z poziomem")
	assert_true(not b.moat.has(c), "to nie suchy rów (bez kolców O3)")
	assert_true(b._structure_at(c) == null, "nie blokuje drogi pieszym")
	assert_true(b._ram_astar.is_point_solid(c), "Taran nie przejedzie")
	assert_true(not b._astar.is_point_solid(c), "piechota przejdzie")
	assert_true(not b._rider_astar.is_point_solid(c), "konnica obrońcy przejedzie")
	var ram_path := b._ram_astar.get_id_path(c + Vector2i.LEFT, c + Vector2i.RIGHT)
	assert_true(not ram_path.has(c), "droga Taranu omija fosę")
	assert_true(b._astar.get_id_path(c + Vector2i.LEFT, c + Vector2i.RIGHT).has(c), "piechota idzie prosto przez fosę")
	# sucha fosa Taranu nie zatrzymuje
	var dry := _castle()
	dry.place(Rect2i(c, Vector2i.ONE), K.DRY_MOAT, 11)
	var bd := _battle(dry, [[U.RAM, 1]], [])
	assert_true(not bd._ram_astar.is_point_solid(c), "Suchy rów: Taran przejedzie")
	return true


## Atakujący idzie po fosie wodnej z 25% szybkości (sucha: 50%), obrońca bez spowolnienia, na każdym poziomie tak samo.
func test_slows_attackers_only() -> bool:
	var plain := _castle()
	var c := _crossing(plain)
	var free := _step_from(_battle(plain, [[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]]), SIDE.ATTACKER, c)
	assert_true(free >= 4, "zwykły krok da się podzielić na 4")
	for level in [11, 15]:
		var grid := _castle()
		grid.place(Rect2i(c, Vector2i.ONE), K.WATER_MOAT, level)
		var b := _battle(grid, [[U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR, 1]])
		assert_eq(_step_from(b, SIDE.ATTACKER, c), maxi(1, free * BattleConfig.WATER_MOAT_SPEED_PERCENT / 100),
				"poziom %d: atakujący 4× wolniej" % level)
		assert_eq(_step_from(b, SIDE.DEFENDER, c), free, "poziom %d: obrońca bez spowolnienia" % level)
	assert_eq(BattleConfig.WATER_MOAT_SPEED_PERCENT, 25, "25% szybkości")
	var dry := _castle()
	dry.place(Rect2i(c, Vector2i.ONE), K.DRY_MOAT, 11)
	assert_eq(_step_from(_battle(dry, [[U.AXE_WARRIOR, 1]], []), SIDE.ATTACKER, c),
			free * BattleConfig.MOAT_SPEED_PERCENT / 100, "Suchy rów dalej 2× wolniej")
	return true


## Atakujący w wodzie dostaje od strzał i kul obrońcy więcej, z każdym poziomem (#1271, ADR 0195). Kładka znosi premię,
## a obrońca i atakujący obok fosy są bez zmian.
func test_exposed_in_water() -> bool:
	assert_eq(BattleConfig.water_moat_exposed_percent(11), 10, "III.1: +10%")
	for level in range(12, Ages.MAX_TOTAL_LEVEL + 1):
		assert_eq(BattleConfig.water_moat_exposed_percent(level), BattleConfig.water_moat_exposed_percent(level - 1) + 1,
				"poziom %d: o 1 punkt więcej" % level)
	assert_eq(BattleConfig.water_moat_exposed_percent(Ages.MAX_TOTAL_LEVEL), 29, "VI.5: +29%")
	var grid := _castle()
	var c := _crossing(grid)
	grid.place(Rect2i(c, Vector2i.ONE), K.WATER_MOAT, 15)
	var b := _battle(grid, [[U.AXE_WARRIOR, 1]], [[U.ARCHER, 1]])
	var foe := _side(b, SIDE.ATTACKER)[0]
	var archer := _side(b, SIDE.DEFENDER)[0]
	_put(foe, c + Vector2i.LEFT)
	assert_eq(b.exposed_damage(foe, 100), 100, "obok fosy bez zmian")
	_put(foe, c)
	assert_eq(b.exposed_damage(foe, 100), 114, "III.5: +14%")
	_put(archer, c)
	assert_eq(b.exposed_damage(archer, 100), 100, "obrońca w wodzie nie jest odsłonięty")
	b.bridges[c] = true
	assert_eq(b.exposed_damage(foe, 100), 100, "na kładce bez premii")
	return true


## Fosa wodna nie rani, także po O3 (kolce są tylko w suchej).
func test_no_spikes() -> bool:
	var grid := _castle()
	var c := _crossing(grid)
	grid.place(Rect2i(c, Vector2i.ONE), K.WATER_MOAT, 15)
	var b := _battle(grid, [[U.TRACKER, 1]], [])
	b.apply_research(SIDE.DEFENDER, _research(["O3"] as Array[String]))
	var a := _side(b, SIDE.ATTACKER)[0]
	var hp := a.hp
	for i in BattleConfig.TICK_HZ * 3:
		_put(a, c)
		b.step()
	assert_eq(a.hp, hp, "3 s w fosie zalewowej z O3: bez ran")
	return true


## Ten sam zamek z fosą wodną, ta sama armia i seed: ten sam przebieg. Fosa wodna zmienia sumę kontrolną.
func test_deterministic() -> bool:
	var grid := _castle()
	var c := _crossing(grid)
	for dx in range(-1, 2):
		grid.place(Rect2i(c + Vector2i(dx, 0), Vector2i.ONE), K.WATER_MOAT, 12)
	var sums: Array[int] = []
	for run in 2:
		var b := _battle(grid, [[U.RAM, 1], [U.AXE_WARRIOR, 6]], [[U.ARCHER, 3], [U.RIDER, 2]], 91)
		b.run(BattleConfig.TICK_HZ * 60)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	var other := _castle()
	for dx in range(-1, 2):
		other.place(Rect2i(c + Vector2i(dx, 0), Vector2i.ONE), K.DRY_MOAT, 12)
	var bd := _battle(other, [[U.RAM, 1], [U.AXE_WARRIOR, 6]], [[U.ARCHER, 3], [U.RIDER, 2]], 91)
	var bw := _battle(grid, [[U.RAM, 1], [U.AXE_WARRIOR, 6]], [[U.ARCHER, 3], [U.RIDER, 2]], 91)
	assert_true(bd.checksum() != bw.checksum(), "fosa zalewowa i sucha dają inny stan bitwy")
	return true


## Maska sąsiadów: fosa wodna łączy się z fosą wodną i suchą, nie z murem.
func test_mask_joins_moats() -> bool:
	var grid := _castle()
	var c := _crossing(grid)
	var mid := grid.place(Rect2i(c, Vector2i.ONE), K.WATER_MOAT, 11)
	grid.place(Rect2i(c + Vector2i.LEFT, Vector2i.ONE), K.DRY_MOAT, 11)
	grid.place(Rect2i(c + Vector2i.RIGHT, Vector2i.ONE), K.WATER_MOAT, 11)
	assert_eq(grid.wall_mask(mid), BuildingTypes.E | BuildingTypes.W, "łączy się z fosą z obu stron")
	if grid.can_place(Rect2i(c + Vector2i.UP, Vector2i.ONE), K.PALISADE):
		grid.place(Rect2i(c + Vector2i.UP, Vector2i.ONE), K.PALISADE, 11)
		assert_eq(grid.wall_mask(mid), BuildingTypes.E | BuildingTypes.W, "palisada nie jest sąsiednią fosą")
	assert_eq(grid.wall_mask(grid.building_at(c + Vector2i.LEFT)) & BuildingTypes.E, BuildingTypes.E, "sucha łączy się z wodną")
	assert_eq(grid.wall_side(mid), [Vector2i.ZERO, Vector2i(-1, -1)], "fosa nie przykleja się do muru")
	return true


func test_art_each_level_mask_and_state() -> bool:
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN:
		allowed[col.to_rgba32()] = true
	var seen := {}
	for level in range(11, 16):
		var img := BuildingArt.make_image(K.WATER_MOAT, level, BuildingTypes.State.INTACT)
		assert_eq(img.get_used_rect(), Rect2i(0, 0, 8, 8), "poziom %d wypełnia kratkę" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.WATER_MOAT, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		for y in 8:
			for x in 8:
				var px := img.get_pixel(x, y)
				assert_true(px.a < 1.0 or allowed.has(px.to_rgba32()), "kolor z palety")
	assert_eq(seen.size(), 5, "każdy poziom inny")
	var masks := {}
	for mask in 16:
		masks[BuildingArt.make_image(K.WATER_MOAT, 12, BuildingTypes.State.INTACT, mask).get_data()] = true
	assert_eq(masks.size(), 16, "16 wariantów łączenia")
	var open := BuildingArt.make_image(K.WATER_MOAT, 12, BuildingTypes.State.INTACT, 15)
	var water := Palette.WATER + Palette.TERRAIN_WATER
	assert_true(water.has(open.get_pixel(0, 0)) or water.has(open.get_pixel(1, 0)),
			"z sąsiadami ze wszystkich stron sama woda przy krawędzi")
	assert_true(BuildingArt.make_image(K.WATER_MOAT, 11, BuildingTypes.State.INTACT).get_data()
			!= BuildingArt.make_image(K.DRY_MOAT, 11, BuildingTypes.State.INTACT).get_data(), "nie wygląda jak sucha")
	assert_eq(BuildingArt.shadow_offset(K.WATER_MOAT), Vector2i.ZERO, "rów bez cienia")
	assert_true(not BuildingArt.has_outline(K.WATER_MOAT), "bez obrysu (jeden rów z sąsiadami)")
	var tex := BuildingTextures.new()
	assert_true(tex.draw_building(K.WATER_MOAT, 11, 0, 3) != tex.draw_building(K.WATER_MOAT, 11, 0, 5),
			"cache rozróżnia maski")
	return true


func test_server_knows_water_moat() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("WATER_MOAT = %d" % K.WATER_MOAT), "rodzaj")
	var kinds := [K.CHARCOAL_BURNER, K.ORE_MINE, K.FORGE, K.ARMORER, K.CROSSBOW_WORKSHOP, K.WATER_MOAT]
	assert_true(sql.contains("b.kind in (%d, %d, %d, %d, %d, %d) and b.level between 1 and 10" % kinds),
			"bez poziomów 1–10")
	assert_true(sql.contains("when b.kind in (%d, %d, %d, %d, %d, %d) then 11" % kinds), "bilans kosztu od 11")
	assert_true(sql.contains("when n.kind in (%d, %d, %d, %d, %d, %d) then 11" % kinds), "czas budowy od 11")
	assert_true(sql.contains("\"%d\": \"O10\"" % K.WATER_MOAT), "fosa wymaga O10 na serwerze")
	# lista umocnień z tej migracji: bez rodzajów dopisanych później (Pomost strzelecki #389 ma własną migrację)
	var forts: Array[String] = []
	for kind: int in BuildConfig.FORT_KINDS:
		if kind <= K.WATER_MOAT:
			forts.append(str(kind))
	assert_true(sql.contains("p_kind in (%s) and p_level > 10" % ", ".join(forts)), "czas jak umocnienia")
	return true


## Mgła w planie ataku (#28): brzeg fosy nie zdradza, że w ukrytej kratce obok jest dalszy ciąg fosy.
func test_mask_does_not_reveal_hidden_moat() -> bool:
	for kind: int in [K.DRY_MOAT, K.WATER_MOAT]:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		var left := grid.place_outline(Rect2i(20, 20, 1, 1), kind, 11)
		var mid := grid.place_outline(Rect2i(21, 20, 1, 1), kind, 11)
		var right := grid.place_outline(Rect2i(22, 20, 1, 1), kind, 11)
		assert_eq(grid.wall_mask(mid), BuildingTypes.E | BuildingTypes.W, "bez mgły fosa łączy się z obu stron")
		assert_eq(grid.wall_mask(mid, {right: true}), BuildingTypes.W, "ukryta kratka wygląda jak brak fosy")
		assert_eq(grid.wall_mask(mid, {left: true, right: true}), 0, "obie ukryte")
	return true
