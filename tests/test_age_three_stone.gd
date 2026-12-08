extends TestCase
## Kamienne budowle epoki III (#103, PR 1, ADR 0026): od poziomu 11 Palisada to Mur kurtynowy, Wieża to
## Baszta czworoboczna, Brama to Brama z broną, a Wieża grodowa to Donżon. Wał i Fosa sucha mają tylko kamienny
## rysunek. Kamień (wał, mur, baszta, donżon, fosa) nie jest drewniany: topór i ogień nie mają przeciw niemu premii.
## Brama z broną zostaje drewniana (wrota). Rysunki z palet, 5 poziomów i 4 stany, powtarzalne.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const ST := BuildingTypes.State
const SPAWN := Vector2i(32, 60)
## Rodzaje z kamiennym rysunkiem epoki III.
const STONE_ART: Array[int] = [K.RAMPART, K.PALISADE, K.GATE, K.TOWER, K.KEEP, K.DRY_MOAT]


func _allowed_colors() -> Dictionary:
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN:
		allowed[col.to_rgba32()] = true
	return allowed


func _has_color(img: Image, ramp: Array[Color]) -> bool:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a == 1.0 and ramp.has(c):
				return true
	return false


func test_names_from_level_11() -> bool:
	assert_eq(BuildingTypes.name_of(K.PALISADE, null, 10), "Ostrokół", "II.5: Palisada")
	assert_eq(BuildingTypes.name_of(K.PALISADE, null, 11), "Mur kurtynowy", "III.1: Mur kurtynowy")
	assert_eq(BuildingTypes.name_of(K.TOWER, null, 15), "Baszta czworoboczna", "III.5: Baszta czworoboczna")
	assert_eq(BuildingTypes.name_of(K.GATE, null, 11), "Brama z broną", "III.1: Brama z broną")
	assert_eq(BuildingTypes.name_of(K.KEEP, null, 12), "Donżon", "III.2: Donżon")
	assert_eq(BuildingTypes.name_of(K.RAMPART, null, 13), "Wał grodowy", "wał bez zmiany nazwy")
	assert_eq(BuildingTypes.name_of(K.DRY_MOAT, null, 13), "Suchy rów", "fosa bez zmiany nazwy")
	assert_eq(BuildingTypes.name_of(K.BARRACKS, null, 14), "Kwatery żołdaków", "inne budynki bez zmiany nazwy")
	assert_eq(BuildingTypes.name_of(K.PALISADE), "Ostrokół", "bez poziomu: nazwa z epoki I")
	assert_eq(BuildingTypes.short_name_of(K.PALISADE, 11), "Mur", "skrót Muru kurtynowego")
	assert_eq(BuildingTypes.short_name_of(K.TOWER, 11), "Baszta", "skrót Baszty")
	assert_eq(BuildingTypes.short_name_of(K.TOWER, 10), "Stołp", "skrót epoki II bez zmian")
	var longest := 0
	for name: String in BuildingTypes.NAMES:
		longest = maxi(longest, PixelFont.text_width(name))
	for kind: int in [K.PALISADE, K.TOWER, K.GATE, K.KEEP]:
		assert_true(PixelFont.text_width(BuildingTypes.name_of(kind, null, 15)) <= longest,
				"%s nie dłuższa niż najdłuższa nazwa" % BuildingTypes.name_of(kind, null, 15))
		assert_true(PixelFont.text_width(QueuePanel.row_title(kind, 15)) <= QueuePanel.TITLE_W,
				"%s mieści się w kolejce" % BuildingTypes.name_of(kind, null, 15))
	return true


func test_stone_is_not_wooden() -> bool:
	for kind: int in [K.PALISADE, K.TOWER, K.KEEP]:
		assert_true(BuildingTypes.is_wooden_at(kind, 10), "rodzaj %d na II.5 z drewna" % kind)
		assert_true(not BuildingTypes.is_wooden_at(kind, 11), "rodzaj %d na III.1 z kamienia" % kind)
		assert_true(not BuildingTypes.is_wooden_at(kind, 15), "rodzaj %d na III.5 z kamienia" % kind)
	assert_true(BuildingTypes.is_wooden_at(K.GATE, 15), "Brama z broną: drewniane wrota")
	assert_true(not BuildingTypes.is_wooden_at(K.RAMPART, 3), "wał nigdy z drewna")
	assert_true(BuildingTypes.is_wooden_at(K.BARRACKS, 15), "inne budynki bez zmian")
	assert_true(BuildingTypes.is_wooden_at(K.PALISADE, 0), "bez poziomu jak dotąd")
	return true


func test_axe_has_no_bonus_against_stone() -> bool:
	var axe := UnitTypes.attack(U.AXE_WARRIOR)
	assert_eq(Battle.structure_damage(U.AXE_WARRIOR, K.PALISADE, 10), axe * 3 / 2, "palisada II.5: ×1,5")
	assert_eq(Battle.structure_damage(U.AXE_WARRIOR, K.PALISADE, 11), axe, "Mur kurtynowy: bez premii")
	assert_eq(Battle.structure_damage(U.AXE_WARRIOR, K.GATE, 11), axe * 3 / 2, "Brama z broną: ×1,5")
	assert_eq(Battle.structure_damage(U.AXE_WARRIOR, K.PALISADE), axe * 3 / 2, "bez poziomu jak dotąd")
	return true


## Zamek z Dworem i dwoma przylegającymi odcinkami palisady: drewnianym (II.5) i kamiennym (III.1).
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var manor := grid.place(grid.manor_spot(64), K.MANOR, 11)
	var r := grid.buildings[manor]
	var wood := grid.place(Rect2i(r.position + Vector2i(0, -3), Vector2i.ONE), K.PALISADE, 10)
	var stone := grid.place(Rect2i(r.position + Vector2i(1, -3), Vector2i.ONE), K.PALISADE, 11)
	return [grid, manor, wood, stone]


func _raiser() -> Battle.Fighter:
	var f := Battle.Fighter.new()
	f.unit = U.FIRE_RAISER
	f.side = Battle.Side.ATTACKER
	f.hp = UnitTypes.hp(U.FIRE_RAISER)
	return f


func test_fire_does_not_take_stone() -> bool:
	var c := _castle()
	assert_true(int(c[2]) != 0 and int(c[3]) != 0, "odcinki stoją")
	var b := Battle.create(c[0], c[1], {}, {}, SPAWN, 1)
	var wood: Battle.Structure = b.structures[c[2]]
	var stone: Battle.Structure = b.structures[c[3]]
	assert_eq(stone.level, 11, "poziom w bitwie")
	b._strike_structure(_raiser(), stone)
	assert_eq(stone.burning, 0, "Mur kurtynowy nie płonie")
	b._strike_structure(_raiser(), wood)
	assert_eq(wood.burning, BattleConfig.FIRE_S * BattleConfig.TICK_HZ, "palisada II.5 płonie")
	b._spread_fire(wood)
	assert_eq(stone.burning, 0, "ogień nie przechodzi na kamień")
	var f := _raiser()
	f.x = stone.rect.position.x * BattleConfig.SUB
	f.y = stone.rect.position.y * BattleConfig.SUB
	wood.burning = 0
	var target := b._nearest_wood(f)
	assert_true(target != stone, "Podpalenie nie wybiera kamienia")
	return true


func test_stone_battle_is_deterministic() -> bool:
	var c := _castle()
	var att := [[U.AXE_WARRIOR, 6], [U.FIRE_RAISER, 4], [U.ARCHER, 4]]
	var dfn := [[U.ARCHER, 3], [U.SHIELDBEARER, 3]]
	var first := Battle.create_squads(c[0], c[1], att, dfn, SPAWN, 103)
	first.run()
	for i in 10:
		var b := Battle.create_squads(c[0], c[1], att, dfn, SPAWN, 103)
		b.run()
		if b.checksum() != first.checksum() or b.tick != first.tick:
			assert_true(false, "uruchomienie %d różni się" % (i + 2))
			break
	return true


## Każdy poziom 11–15 ma własny rysunek, inny niż II.5, z palet, z wapieniem i powtarzalny.
func test_stone_art_per_level() -> bool:
	var allowed := _allowed_colors()
	for kind in STONE_ART:
		var mask := 0b1010 if BuildingTypes.is_wall(kind) else 0
		var seen := {}
		for level in range(10, 16):
			var a := BuildingArt.make_image(kind, level, ST.INTACT, mask)
			var again := BuildingArt.make_image(kind, level, ST.INTACT, mask)
			assert_eq(a.get_data(), again.get_data(), "rodzaj %d poziom %d powtarzalny" % [kind, level])
			seen[a.get_data()] = true
			var bad := 0
			for y in a.get_height():
				for x in a.get_width():
					var col := a.get_pixel(x, y)
					if col.a > 0.0 and not allowed.has(Color(col, 1.0).to_rgba32()):
						bad += 1
			assert_eq(bad, 0, "rodzaj %d poziom %d z palet" % [kind, level])
			if level >= 11:
				assert_true(_has_color(a, Palette.LIMESTONE_DARK), "rodzaj %d poziom %d z wapienia" % [kind, level])
				assert_eq(BuildingTextures.art_level(level, kind), level, "rodzaj %d: tekstura na każdy poziom" % kind)
		assert_eq(seen.size(), 6, "rodzaj %d: każdy poziom III inny i inny niż II.5" % kind)
	var gate := BuildingArt.make_image(K.GATE, 13, ST.INTACT, 0, true)
	assert_eq(gate.get_size(), Vector2i(8, 24), "pionowa Brama z broną")
	assert_true(_has_color(gate, Palette.LIMESTONE_DARK), "pionowa brama z wapienia")
	return true


## Cztery stany zniszczeń różnią się od siebie, a gruz kamienia jest z wapienia.
func test_stone_art_states() -> bool:
	for kind in STONE_ART:
		var mask := 0b0101 if BuildingTypes.is_wall(kind) else 0
		var seen := {}
		for state in [ST.INTACT, ST.CRACKED, ST.BREACHED, ST.RUBBLE]:
			seen[BuildingArt.make_image(kind, 12, state, mask).get_data()] = true
		assert_eq(seen.size(), 4, "rodzaj %d: 4 różne stany" % kind)
	for kind: int in [K.PALISADE, K.TOWER, K.KEEP]:
		var mask := 0b0101 if BuildingTypes.is_wall(kind) else 0
		assert_true(_has_color(BuildingArt.make_image(kind, 12, ST.RUBBLE, mask), Palette.LIMESTONE_DARK),
				"rodzaj %d: gruz z wapienia" % kind)
	return true


## Mur kurtynowy jest grubszy od palisady (jak wał) i łączy się z sąsiednimi odcinkami bez dziur.
func test_curtain_wall_joins_neighbours() -> bool:
	assert_eq(BuildingArt.wall_thickness(K.PALISADE, 10), 2, "palisada 2 px")
	assert_eq(BuildingArt.wall_thickness(K.PALISADE, 11), 4, "Mur kurtynowy 4 px")
	for kind: int in [K.RAMPART, K.PALISADE]:
		var img := BuildingArt.make_image(kind, 12, ST.INTACT, BuildingTypes.E | BuildingTypes.W)
		var t := BuildingArt.wall_thickness(kind, 12)
		var lo := (BuildingArt.CELL - t) / 2
		for y in range(lo, lo + t):
			assert_true(img.get_pixel(0, y).a == 1.0 and img.get_pixel(BuildingArt.CELL - 1, y).a == 1.0,
					"rodzaj %d: ramię W i E dochodzi do krawędzi (y=%d)" % [kind, y])
	return true


func test_stone_textures_cached() -> bool:
	var textures := BuildingTextures.new()
	var a := textures.draw_building(K.PALISADE, 12, ST.INTACT, 0b0110)
	assert_true(textures.draw_building(K.PALISADE, 12, ST.INTACT, 0b0110) == a, "z cache")
	assert_true(textures.draw_building(K.PALISADE, 13, ST.INTACT, 0b0110) != a, "inny poziom: inna tekstura")
	assert_true(textures.flags(K.TOWER, 15).size() >= 1, "proporzec na Baszcie III.5 łopocze")
	return true
