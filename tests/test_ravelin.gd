extends TestCase
## Rawelin (#1256, O16, ADR 0207): trójkątne dzieło 2×2 przed kurtyną epoki V. Póki stoi, kule w pobliski Mur, Bramę
## i baszty zadają 75%. Dane, limit, stawianie, osłona w bitwie, rysunek i zgodność z migracją.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const F := BuildingTypes.Facing
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const V1 := 21
const MIGRATION := "res://supabase/migrations/20270517100000_ravelin.sql"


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


func _spot(grid: BuildGrid, d: Vector2i) -> Rect2i:
	var m := grid.buildings[grid.manor_id()]
	return grid.spot_near(m.get_center() as Vector2i + d, K.RAVELIN, 20)


func _first(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _gunner(b: Battle) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == SIDE.ATTACKER:
			return f
	return null


## Donżon w szerokim pierścieniu kurtyny poziomu 21; Rawelin (gdy `ravelins` > 0) tuż przed środkiem zachodniej
## kurtyny, drugi (gdy 2) przed nim.
func _battle(ravelins: int, attackers: Array = [[U.CULVERIN, 2]], seed_value: int = 1256) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(8)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, V1)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, V1)
	# na zachód od kurtyny mapa 1337 jest cała budowlana (na wschodzie biegnie droga)
	var y := (ring.get_center().y as int) - 1
	for i in ravelins:
		assert_true(grid.place(Rect2i(ring.position.x - 3 - 3 * i, y, 2, 2), K.RAVELIN, V1) != 0, "Rawelin %d stoi" % i)
	var b := Battle.create_squads(grid, keep, attackers, [[U.ARCHER, 3]], SPAWN, seed_value)
	b.apply_research(SIDE.DEFENDER, _research(["O16"]))
	return b


## Odcinek kurtyny w kratce `c` (null, gdy go tam nie ma).
func _wall_at(b: Battle, c: Vector2i) -> Battle.Structure:
	var s := b._structure_at(c)
	return s if s != null and s.kind == K.PALISADE else null


## Zachodnia kurtyna na wysokości Rawelinu i ta sama kurtyna daleko od niego (narożnik).
func _walls(b: Battle) -> Array[Battle.Structure]:
	var r := _first(b, K.RAVELIN).rect
	var near := _wall_at(b, Vector2i(r.end.x + 1, r.position.y))
	var far: Battle.Structure = null
	for id: int in b.structures:
		var s := b.structures[id]
		if s.kind == K.PALISADE and s.rect.position.x == r.end.x + 1 and absi(s.rect.position.y - r.position.y) > 6:
			far = s
			break
	return [near, far]


# --- Dane ----------------------------------------------------------------------------------------------

func test_building() -> bool:
	assert_eq(K.RAVELIN, 66, "rodzaj 66, jak na serwerze")
	assert_eq(BuildingTypes.NAMES[K.RAVELIN], "Rawelin", "nazwa")
	assert_eq(BuildingTypes.size_of(K.RAVELIN), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.RAVELIN), BuildingTypes.Category.DEFENSE, "w Obronie")
	assert_true(BuildingTypes.BUILD_BAR.has(K.RAVELIN), "na pasku budowy")
	assert_true(BuildingTypes.BUILD_BAR.has(K.BARBICAN), "Barbakan zostaje")
	assert_true(BuildingTypes.is_outwork(K.RAVELIN) and not BuildingTypes.is_tower(K.RAVELIN), "dzieło poza linią muru")
	assert_true(not BuildingTypes.is_wooden(K.RAVELIN), "nie z drewna")
	assert_true(not BuildingTypes.has_facing(K.RAVELIN), "grot bez wyboru gracza")
	assert_eq(BuildConfig.start_level(K.RAVELIN), V1, "od V.1")
	assert_eq(BuildConfig.required_tech(K.RAVELIN), "O16", "wymaga O16")
	assert_eq(TechTree.age("O16"), 4, "O16 z epoki V")
	assert_true(not TechTree.effect("O16").contains("wkrótce"), "O16 działa")
	assert_eq(BuildConfig.BASE_COST[K.RAVELIN], [120, 100, 60, 6], "koszt bazowy")
	assert_eq(int(BuildConfig.BASE_TIME_S[K.RAVELIN]), 50, "czas bazowy")
	assert_true(BuildPanel.DESCRIPTIONS.has(K.RAVELIN), "opis w panelu")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.RAVELIN]) <= 60, "napis na kafelku")
	assert_eq(BuildConfig.cost(K.RAVELIN, V1), [28560, 23800, 14280, 1428] as Array[int], "koszt V.1 (ravelin_test.sql)")
	assert_eq(BuildConfig.time_ms(K.RAVELIN, V1), 210_000_000, "czas V.1 (ravelin_test.sql)")
	return true


func test_count_limits() -> bool:
	assert_eq(BuildConfig.count_limit(K.RAVELIN, 20), 0, "w epoce IV żadnego")
	var want: Array[int] = [1, 1, 2, 2, 3, 3, 3]
	for i in want.size():
		assert_eq(BuildConfig.count_limit(K.RAVELIN, V1 + i), want[i], "Dwór %d" % (V1 + i))
	return true


func test_battle_stats() -> bool:
	var b := _battle(1, [[U.AXE_WARRIOR, 1]])
	var s := _first(b, K.RAVELIN)
	assert_true(s != null, "Rawelin w bitwie")
	@warning_ignore("integer_division")
	assert_eq(s.max_hp, BattleConfig.BASE_HP * BattleConfig.LEVEL_HP_PERCENT[V1 - 1] / 100 * 300 / 100, "×300% wytrzymałości")
	assert_eq(BattleConfig.material_of(K.RAVELIN, V1, true, true), BattleConfig.HitMaterial.EARTH, "z ziemi")
	assert_true(Battle.shoots_arrows(K.RAVELIN), "strzela z łuków")
	assert_true(Battle.fortification(K.RAVELIN), "umocnienie dla generałów")
	var guns := _battle(1, [[U.AXE_WARRIOR, 1]])
	guns.apply_research(SIDE.DEFENDER, _research(["O16", "O11"]))
	assert_eq(guns.gun_slots(_first(guns, K.RAVELIN)), 1, "z O11 jedno działo")
	assert_eq(b.gun_slots(s), 0, "bez O11 bez działa")
	return true


# --- Stawianie -------------------------------------------------------------------------------------------

func test_place_and_save() -> bool:
	var grid := _grid(25)
	var east := grid.place(_spot(grid, Vector2i(10, 0)), K.RAVELIN, V1)
	var south := grid.place(_spot(grid, Vector2i(0, 10)), K.RAVELIN, V1, F.N)
	assert_true(east != 0 and south != 0, "stoją")
	assert_eq(grid.wall_mask(east), F.E, "na wschód od Dworu grot na wschód")
	assert_eq(grid.wall_mask(south), F.S, "grot liczy się sam, podany jest bez znaczenia")
	var at := grid.buildings[east].position
	var w := grid.place(Rect2i(at + Vector2i(-1, 0), Vector2i.ONE), K.PALISADE, V1)
	assert_eq(grid.wall_mask(w), 0, "kurtyna nie łączy się z Rawelinem")
	var data := grid.save_data()
	for e: Array in data["buildings"]:
		if int(e[1]) == K.RAVELIN:
			assert_eq(e.size(), 7, "wpis bez pola grotu")
	var copy := BuildGrid.new(grid.terrain)
	copy.load_data(JSON.parse_string(JSON.stringify(data)) as Dictionary)
	assert_eq(copy.save_data(), data, "zapis po wczytaniu bez zmian")
	return true


func test_orders() -> bool:
	var grid := _grid(V1)
	var e := _rich()
	var queue := BuildQueue.new()
	queue.extra_slots = BuildConfig.MAX_EXTRA_SLOTS
	var o16 := _research(["O16"])
	assert_true(queue.check_build(grid, e, _spot(grid, Vector2i(10, 0)).position, K.RAVELIN, _research([]))
			!= BuildQueue.Result.OK, "bez O16 nie")
	assert_eq(queue.order_build(grid, e, _spot(grid, Vector2i(10, 0)).position, K.RAVELIN, 0, o16), BuildQueue.Result.OK,
			"Rawelin")
	assert_eq(queue.check_build(grid, e, _spot(grid, Vector2i(-10, 0)).position, K.RAVELIN, o16), BuildQueue.Result.LIMIT,
			"drugi przy Dworze V.1 to limit")
	var old := _grid(20)
	assert_true(queue.check_build(old, e, _spot(old, Vector2i(10, 0)).position, K.RAVELIN, o16) != BuildQueue.Result.OK,
			"w epoce IV nie stanie")
	return true


# --- Osłona kurtyny --------------------------------------------------------------------------------------

func test_cover_reach() -> bool:
	assert_true(Battle.ravelin_covers(K.PALISADE) and Battle.ravelin_covers(K.GATE) and Battle.ravelin_covers(K.TOWER),
			"Mur, Brama i baszty")
	assert_true(not Battle.ravelin_covers(K.KEEP) and not Battle.ravelin_covers(K.RAVELIN)
			and not Battle.ravelin_covers(K.LUNETTE), "bez donżonu i dzieł zewnętrznych")
	var b := _battle(1)
	var walls := _walls(b)
	assert_true(walls[0] != null and walls[1] != null, "kurtyna przy Rawelinie i daleko od niego")
	assert_true(b.ravelin_cover(walls[0]), "kurtyna tuż za Rawelinem osłonięta")
	assert_true(not b.ravelin_cover(walls[1]), "kurtyna daleko nie")
	var r := _first(b, K.RAVELIN).rect
	for dy in range(-6, 8):
		var s := _wall_at(b, Vector2i(r.end.x + 1, r.position.y + dy))
		if s != null:
			assert_eq(b.ravelin_cover(s), dy >= -3 and dy <= 4, "kurtyna %d kratek od Rawelinu" % dy)
	assert_true(not b.ravelin_cover(_first(b, K.KEEP)), "donżon bez osłony")
	return true


func test_cover_damage() -> bool:
	var b := _battle(1)
	var walls := _walls(b)
	var gun := _gunner(b)
	var near := b.ball_damage(gun, walls[0], 1000)
	var far := b.ball_damage(gun, walls[1], 1000)
	@warning_ignore("integer_division")
	assert_eq(near, far * BattleConfig.RAVELIN_BALL_PERCENT / 100, "osłonięta kurtyna dostaje 75% kuli")
	var bare := _battle(0)
	assert_eq(bare.ball_damage(_gunner(bare), _wall_at(bare, walls[0].rect.position), 1000), far, "bez Rawelinu pełna kula")
	_first(b, K.RAVELIN).hp = 0
	assert_eq(b.ball_damage(gun, walls[0], 1000), far, "Rawelin padł: osłona znika")
	return true


func test_two_ravelins_count_once() -> bool:
	var one := _battle(1)
	var two := _battle(2)
	var wall := _walls(one)[0]
	var wall2 := _wall_at(two, wall.rect.position)
	assert_eq(two.ball_damage(_gunner(two), wall2, 1000), one.ball_damage(_gunner(one), wall, 1000), "drugi nie wzmacnia")
	_first(two, K.RAVELIN).hp = 0
	assert_true(not two.ravelin_cover(wall2), "drugi stoi za daleko: po upadku pierwszego osłona znika")
	return true


func test_no_cover_for_other_shots() -> bool:
	var b := _battle(1, [[U.MANGONEL, 1]])
	var walls := _walls(b)
	var stone := _gunner(b)
	assert_eq(b.ball_damage(stone, walls[0], 1000), b.ball_damage(stone, walls[1], 1000), "kamień z machiny bez osłony")
	return true


func test_same_seed_same_battle() -> bool:
	var sums: Array[int] = []
	for ravelins: int in [1, 1, 0]:
		var b := _battle(ravelins, [[U.CULVERIN, 3], [U.AXE_WARRIOR, 6]])
		b.run(BattleConfig.TICK_HZ * 60)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam zamek i seed: ta sama bitwa")
	assert_true(sums[0] != sums[2], "Rawelin zmienia bitwę")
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
		for lv in range(V1, V1 + 5):
			var img := BuildingArt.make_image(K.RAVELIN, lv, BuildingTypes.State.INTACT, f)
			assert_eq(img.get_size(), Vector2i(16, 16), "grot %d, poziom %d: 16×16" % [f, lv])
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if c.a < 1.0:
						continue
					assert_true(allowed.has(c), "grot %d, poziom %d: kolor %s z palety" % [f, lv, c.to_html()])
			seen[img.get_data()] = true
	assert_eq(seen.size(), 40, "każdy grot i poziom wygląda inaczej")
	assert_eq(BuildingArt.make_image(K.RAVELIN, 30, 0, F.S).get_data(), BuildingArt.make_image(K.RAVELIN, 25, 0, F.S).get_data(),
			"w epoce VI rysunek V.5")
	return true


func test_art_states() -> bool:
	var seen: Dictionary[PackedByteArray, bool] = {}
	for state in BuildingTypes.State.size():
		var img := BuildingArt.make_image(K.RAVELIN, 23, state, F.S)
		assert_eq(img.get_size(), Vector2i(16, 16), "stan %d" % state)
		seen[img.get_data()] = true
	assert_eq(seen.size(), BuildingTypes.State.size(), "stany zniszczeń różne")
	assert_eq(BuildingArt.make_image(K.RAVELIN, 23, 0, F.E).get_data(),
			BuildingArt.make_image(K.RAVELIN, 23, 0, F.E).get_data(), "rysunek deterministyczny")
	return true


# --- Serwer ------------------------------------------------------------------------------------------------

func test_strength() -> bool:
	assert_true(Strength.FORTS.has(K.RAVELIN), "Rawelin w sile obrony")
	assert_eq(Strength.fort_power(K.RAVELIN, V1), 222, "siła V.1 (ravelin_test.sql)")
	return true


func test_server_knows_the_ravelin() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("\"66\": [120, 100, 60, 6]"), "koszt")
	assert_true(sql.contains("\"66\": \"O16\""), "technologia")
	assert_true(sql.contains("when p_kind in (51, 52, 66) then 21"), "od poziomu 21")
	assert_true(sql.contains("b.kind in (51, 52, 66) and b.level between 1 and 20"), "niższe poziomy odrzucone")
	assert_true(sql.contains("when b.kind = 66 then (case when v_manor >= 21 then 1 + (least(v_manor, 25) - 21) / 2 else 0 end)"),
			"limit z Dworu")
	assert_true(sql.contains("when b.kind = 66 then 10"), "siła jak Fort zewnętrzny")
	return true
