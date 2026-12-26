extends TestCase
## Obrona epoki VI (#1085, O20–O22, ADR 0180): Stok (rykoszet i odsłonięty wróg), Kazamata (trzy działa, odporna na ogień
## stromy), Reduta (własny proch) i Fort zewnętrzny (strzały i dalsze działo) przed murami. Dane, stawianie, rysunki,
## bitwa i zgodność z migracją.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const F := BuildingTypes.Facing
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const VI1 := 26
const VI5 := 30
const MIGRATION := "res://supabase/migrations/20270501120000_age_six_defense.sql"
const NEW_KINDS: Array[int] = [K.GLACIS, K.CASEMATE, K.REDOUBT, K.LUNETTE]
const BLOCKS: Array[int] = [K.CASEMATE, K.REDOUBT, K.LUNETTE]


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


func _spot(grid: BuildGrid, d: Vector2i, kind: int = K.CASEMATE) -> Rect2i:
	var m := grid.buildings[grid.manor_id()]
	return grid.spot_near(m.get_center() as Vector2i + d, kind, 20)


func _first(b: Battle, kind: int) -> Battle.Structure:
	for id: int in b.structures:
		if b.structures[id].kind == kind:
			return b.structures[id]
	return null


func _attackers(b: Battle) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == SIDE.ATTACKER:
			out.append(f)
	return out


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


# --- Dane ----------------------------------------------------------------------------------------------

func test_buildings() -> bool:
	assert_eq(NEW_KINDS, [58, 59, 60, 61] as Array[int], "rodzaje 58–61, jak na serwerze")
	assert_eq(BuildingTypes.count(), 71, "71 rodzajów (od #525 z Karczmą, od #1086 ze Sztabem i Magazynem kazamatowym, od #1257 z Drogą krytą, od #1256 z Rawelinem, od #615 z Barbakanem, od #1273 ze Śluzą, od #642 ze Szpitalem, od #643 z Saletrzarnią, od #448 z Fałszywym stanowiskiem, od #470 z Zielarnią)")
	var names: Array[String] = ["Stok", "Kazamata", "Reduta", "Fort zewnętrzny"]
	var techs: Array[String] = ["O20", "O21", "O22", "O22"]
	var costs: Array = [[10, 20, 5, 0], [150, 150, 100, 12], [130, 90, 60, 6], [140, 110, 70, 8]]
	var times: Array[int] = [10, 70, 50, 60]
	for i in NEW_KINDS.size():
		var kind := NEW_KINDS[i]
		assert_eq(BuildingTypes.NAMES[kind], names[i], "nazwa")
		assert_eq(BuildingTypes.size_of(kind), Vector2i.ONE if kind == K.GLACIS else Vector2i(2, 2), "%s: rozmiar" % names[i])
		assert_eq(BuildingTypes.category(kind), BuildingTypes.Category.DEFENSE, "%s: w Obronie" % names[i])
		assert_true(BuildingTypes.BUILD_BAR.has(kind), "%s: na pasku budowy" % names[i])
		assert_true(not BuildingTypes.is_wooden(kind), "%s: nie z drewna" % names[i])
		assert_true(not BuildingTypes.has_facing(kind), "%s: bez wyboru grotu" % names[i])
		assert_eq(BuildConfig.start_level(kind), VI1, "%s: od VI.1" % names[i])
		assert_eq(BuildConfig.required_tech(kind), techs[i], "%s: technologia" % names[i])
		assert_eq(TechTree.age(techs[i]), 5, "%s z epoki VI" % techs[i])
		assert_true(not TechTree.effect(techs[i]).contains("wkrótce"), "%s działa" % techs[i])
		assert_eq(BuildConfig.BASE_COST[kind], costs[i], "%s: koszt bazowy" % names[i])
		assert_eq(int(BuildConfig.BASE_TIME_S[kind]), times[i], "%s: czas bazowy" % names[i])
		assert_true(BuildPanel.DESCRIPTIONS.has(kind), "%s: opis w panelu" % names[i])
		assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[kind]) <= 60, "%s: napis na kafelku" % names[i])
	assert_eq(TechTree.requires("O20"), ["O19"] as Array[String], "O20 po O19")
	assert_eq(TechTree.requires("O21"), ["O17"] as Array[String], "O21 po O17")
	assert_eq(TechTree.requires("O22"), ["O19"] as Array[String], "O22 po O19")
	return true


func test_shape_rules() -> bool:
	assert_true(BuildingTypes.is_passable(K.GLACIS) and BuildingTypes.has_segments(K.GLACIS), "Stok: przechodni, odcinkami")
	assert_true(not BuildingTypes.is_moat(K.GLACIS), "Stok to nie fosa")
	assert_true(BuildingTypes.is_tower(K.CASEMATE) and not BuildingTypes.is_outwork(K.CASEMATE), "Kazamata w linii muru")
	for kind: int in [K.REDOUBT, K.LUNETTE]:
		assert_true(BuildingTypes.is_outwork(kind) and not BuildingTypes.is_tower(kind), "dzieło zewnętrzne poza linią muru")
		assert_true(not BuildingTypes.connects(K.PALISADE, kind), "kurtyna się z nim nie łączy")
		assert_true(not BuildGrid.replaces_walls(kind), "nie zastępuje odcinków muru")
	assert_true(BuildingTypes.connects(K.PALISADE, K.CASEMATE), "kurtyna łączy się z Kazamatą")
	return true


func test_count_limits() -> bool:
	var want := {K.CASEMATE: [2, 3, 4, 5, 6], K.REDOUBT: [1, 1, 2, 2, 3], K.LUNETTE: [1, 1, 2, 2, 3]}
	for kind: int in want:
		assert_eq(BuildConfig.count_limit(kind, 25), 0, "%s: w epoce V żadnej" % BuildingTypes.NAMES[kind])
		for i in 5:
			assert_eq(BuildConfig.count_limit(kind, VI1 + i), int(want[kind][i]), "%s: VI.%d" % [BuildingTypes.NAMES[kind], i + 1])
	assert_eq(BuildConfig.count_limit(K.GLACIS, VI1), -1, "Stok bez limitu")
	assert_eq(BuildConfig.count_limit(K.BASTION, VI5), 6, "Bastion w epoce VI dalej 6")
	return true


# --- Stawianie -------------------------------------------------------------------------------------------

func test_walls_and_masks() -> bool:
	var grid := _grid(VI1)
	var r := _spot(grid, Vector2i(-12, 12))
	var id := grid.place(r, K.CASEMATE, VI1)
	assert_true(id != 0, "Kazamata stoi")
	var sides: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, -1)]
	var bits: Array[int] = [BuildingTypes.E, BuildingTypes.W, BuildingTypes.N, BuildingTypes.S]
	for i in sides.size():
		var w := grid.place(Rect2i(r.position + sides[i], Vector2i.ONE), K.PALISADE, VI1)
		assert_true(w != 0 and grid.wall_mask(w) & bits[i] != 0, "kurtyna łączy się z Kazamatą ze strony %d" % i)
	assert_eq(grid.wall_stubs(id).size(), 4, "cztery wpusty")
	var other := _grid(VI1)
	for kind: int in [K.REDOUBT, K.LUNETTE]:
		var at := _spot(other, Vector2i(12, 12) if kind == K.REDOUBT else Vector2i(-12, 12), kind)
		var out := other.place(at, kind, VI1)
		var w := other.place(Rect2i(at.position + Vector2i(-1, 0), Vector2i.ONE), K.PALISADE, VI1)
		assert_true(out != 0 and w != 0, "stoją obok siebie")
		assert_eq(other.wall_mask(w), 0, "kurtyna nie łączy się z dziełem zewnętrznym")
		assert_true(other.wall_stubs(out).is_empty(), "bez wpustów")
	return true


func test_glacis_segment_and_mask() -> bool:
	var grid := _grid(VI1)
	var at := _spot(grid, Vector2i(10, 10), K.CASEMATE).position
	var ids: Array[int] = []
	for r in grid.segment_cells(at, K.GLACIS, 2, false):
		ids.append(grid.place(r, K.GLACIS, VI1))
	assert_eq(ids.size(), 2, "odcinek z dwóch kratek")
	var wall := grid.place(Rect2i(at + Vector2i(0, 1), Vector2i.ONE), K.PALISADE, VI1)
	assert_eq(grid.wall_mask(ids[0]), BuildingTypes.E, "Stok łączy się tylko ze Stokiem")
	assert_eq(grid.wall_mask(ids[1]), BuildingTypes.W, "z obu stron")
	assert_eq(grid.wall_mask(wall), 0, "mur nie łączy się ze Stokiem")
	return true


func test_lunette_faces_away_and_save() -> bool:
	var grid := _grid(VI5)
	var east := grid.place(_spot(grid, Vector2i(10, 0), K.LUNETTE), K.LUNETTE, VI1)
	var south := grid.place(_spot(grid, Vector2i(0, 10), K.LUNETTE), K.LUNETTE, VI1, F.N)
	assert_eq(grid.wall_mask(east), F.E, "na wschód od Dworu grot na wschód")
	assert_eq(grid.wall_mask(south), F.S, "grot liczy się sam, podany jest bez znaczenia")
	for kind: int in [K.CASEMATE, K.REDOUBT, K.GLACIS]:
		assert_true(grid.place(_spot(grid, Vector2i(-10, 4 * (kind - K.CASEMATE)), kind), kind, VI1) != 0, "stoi")
	var data := grid.save_data()
	for e: Array in data["buildings"]:
		if NEW_KINDS.has(int(e[1])):
			assert_eq(e.size(), 7, "wpis bez pola grotu")
	var copy := BuildGrid.new(grid.terrain)
	copy.load_data(JSON.parse_string(JSON.stringify(data)) as Dictionary)
	assert_eq(copy.save_data(), data, "zapis po wczytaniu bez zmian")
	assert_eq(copy.wall_mask(east), F.E, "grot ten sam po wczytaniu")
	return true


func test_orders() -> bool:
	var grid := _grid(VI1)
	var e := _rich()
	var queue := BuildQueue.new()
	queue.extra_slots = BuildConfig.MAX_EXTRA_SLOTS
	var all := _research(["O20", "O21", "O22"])
	assert_true(queue.check_build(grid, e, _spot(grid, Vector2i(10, 0)).position, K.REDOUBT, _research([]))
			!= BuildQueue.Result.OK, "bez O22 nie")
	assert_eq(queue.order_build(grid, e, _spot(grid, Vector2i(10, 0)).position, K.REDOUBT, 0, all), BuildQueue.Result.OK, "Reduta")
	assert_eq(queue.check_build(grid, e, _spot(grid, Vector2i(-10, 0)).position, K.REDOUBT, all),
			BuildQueue.Result.LIMIT, "druga przy Dworze VI.1 to limit")
	assert_eq(queue.check_build(grid, e, _spot(grid, Vector2i(-10, 0)).position, K.LUNETTE, all), BuildQueue.Result.OK,
			"Fort ma osobny limit")
	var old := _grid(25)
	assert_true(queue.check_build(old, e, _spot(old, Vector2i(10, 0)).position, K.CASEMATE, all) != BuildQueue.Result.OK,
			"przed epoką VI nie stanie")
	return true


# --- Rysunek ---------------------------------------------------------------------------------------------

func test_art() -> bool:
	var allowed: Array[Color] = []
	for list: Array[Color] in [Palette.TURF_DARK, Palette.TURF_FRESH, Palette.WARM_LIMESTONE_DARK, Palette.BRICK_CURTAIN,
			Palette.ROOF_SLATE, Palette.EARTH, Palette.TIMBER, Palette.MASONRY, Palette.WOOD]:
		allowed.append_array(list)
	allowed.append(Palette.BUILDING_OUTLINE)
	allowed.append(BuildingArt.age_flag(5))
	for kind in NEW_KINDS:
		var seen: Dictionary[PackedByteArray, bool] = {}
		var side := 8 if kind == K.GLACIS else 16
		for lv in range(VI1, VI5 + 1):
			var img := BuildingArt.make_image(kind, lv, BuildingTypes.State.INTACT, 0)
			assert_eq(img.get_size(), Vector2i(side, side), "%s: rozmiar" % BuildingTypes.NAMES[kind])
			for y in side:
				for x in side:
					var c := img.get_pixel(x, y)
					assert_true(c.a < 1.0 or allowed.has(c), "%s %d: kolor %s z palety" % [BuildingTypes.NAMES[kind], lv, c.to_html()])
			assert_eq(img.get_data(), BuildingArt.make_image(kind, lv, BuildingTypes.State.INTACT, 0).get_data(), "deterministyczny")
			seen[img.get_data()] = true
		assert_eq(seen.size(), 5, "%s: każdy poziom wygląda inaczej" % BuildingTypes.NAMES[kind])
	for kind in BLOCKS:
		var looks: Dictionary[PackedByteArray, bool] = {}
		for state: int in [BuildingTypes.State.INTACT, BuildingTypes.State.CRACKED, BuildingTypes.State.BREACHED, BuildingTypes.State.RUBBLE]:
			looks[BuildingArt.make_image(kind, 28, state, 0).get_data()] = true
		assert_eq(looks.size(), 4, "%s: cztery stany" % BuildingTypes.NAMES[kind])
	var facings: Dictionary[PackedByteArray, bool] = {}
	for f in 8:
		facings[BuildingArt.make_image(K.LUNETTE, VI5, 0, f).get_data()] = true
	assert_eq(facings.size(), 8, "Fort: osiem grotów")
	assert_eq(BuildingArt.shadow_offset(K.GLACIS), Vector2i.ZERO, "Stok bez cienia")
	return true


# --- Bitwa ------------------------------------------------------------------------------------------------

## Donżon w pierścieniu kurtyny poziomu 26, w której narożniku stoi Kazamata; Reduta i Fort przed murem.
func _battle(techs: Array[String], attackers: Array = [[U.AXE_WARRIOR, 6]], powder: bool = true, glacis: bool = false,
		seed_value: int = 1085) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, VI1)
	for y in range(ring.position.y + 1, ring.end.y - 1):
		for x: int in [ring.position.x, ring.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, VI1)
	grid.place(Rect2i(ring.position + Vector2i(1, 1), Vector2i(2, 2)), K.CASEMATE, VI1)
	grid.place(grid.spot_near(Vector2i(ring.position.x - 4, ring.get_center().y), K.REDOUBT, 20), K.REDOUBT, VI1)
	grid.place(grid.spot_near(Vector2i(ring.end.x + 3, ring.get_center().y), K.LUNETTE, 20), K.LUNETTE, VI1)
	if powder:
		grid.place(grid.spot_near(grid.buildings[keep].end + Vector2i(1, 1), K.POWDER_HOUSE, 20), K.POWDER_HOUSE, 16)
	if glacis:
		for x in range(ring.position.x, ring.end.x):
			grid.place(Rect2i(x, ring.end.y + 1, 1, 1), K.GLACIS, VI1)
	var b := Battle.create_squads(grid, keep, attackers, [[U.ARCHER, 3]], SPAWN, seed_value)
	b.apply_research(SIDE.DEFENDER, _research(techs))
	return b


func test_guns_and_hp() -> bool:
	var b := _battle(["O11"])
	var plain := _battle([])
	var dry := _battle(["O11"], [[U.AXE_WARRIOR, 6]], false)
	var slots := {K.CASEMATE: 3, K.REDOUBT: 1, K.LUNETTE: 1}
	var hp := {K.CASEMATE: 400, K.REDOUBT: 300, K.LUNETTE: 350}
	for kind: int in slots:
		var s := _first(b, kind)
		var label: String = BuildingTypes.NAMES[kind]
		assert_true(s != null, "%s w bitwie" % label)
		assert_eq(b.gun_slots(s), int(slots[kind]), "%s: miejsca na działa" % label)
		assert_eq(plain.gun_slots(_first(plain, kind)), 0, "%s: bez O11 bez dział" % label)
		@warning_ignore("integer_division")
		assert_eq(s.max_hp, BattleConfig.BASE_HP * BattleConfig.LEVEL_HP_PERCENT[VI1 - 1] / 100 * int(hp[kind]) / 100,
				"%s: wytrzymałość" % label)
		var f := _attackers(dry)[0]
		_put(f, _first(dry, kind).rect.position + Vector2i(0, 5))
		for other in _attackers(dry).slice(1):
			_put(other, Vector2i(1, 1))
		assert_eq(dry.gun_target(_first(dry, kind)) != null, kind == K.REDOUBT, "%s: bez Prochowni" % label)
	assert_true(not b.crossfire(_first(b, K.CASEMATE)), "Krzyżowy ogień dalej tylko dla Bastionu")
	assert_true(Battle.shoots_arrows(K.CASEMATE) and Battle.shoots_arrows(K.LUNETTE) and not Battle.shoots_arrows(K.REDOUBT),
			"strzały: Kazamata i Fort, Reduta nie")
	return true


func test_lunette_reaches_farther() -> bool:
	for kind: int in [K.LUNETTE, K.REDOUBT]:
		var b := _battle(["O11"], [[U.AXE_WARRIOR, 1]])
		var s := _first(b, kind)
		_put(_attackers(b)[0], s.rect.position + Vector2i(1, 12))
		assert_eq(b.gun_target(s) != null, kind == K.LUNETTE, "%s: wróg 11 kratek dalej" % BuildingTypes.NAMES[kind])
	return true


func test_infantry_attacks_outworks() -> bool:
	for kind: int in [K.REDOUBT, K.LUNETTE]:
		var b := _battle(["O11"], [[U.AXE_WARRIOR, 1]])
		var s := _first(b, kind)
		_put(_attackers(b)[0], s.rect.position + Vector2i(0, 3))
		assert_eq(b.tower_target(_attackers(b)[0]), s, "piechota burzy: %s" % BuildingTypes.NAMES[kind])
	return true


func test_steep_fire_and_grenades() -> bool:
	var plain := Battle.structure_damage(U.MANGONEL, K.BASTION, VI1)
	@warning_ignore("integer_division")
	assert_eq(Battle.structure_damage(U.MANGONEL, K.CASEMATE, VI1), plain * 40 / 100, "Mangonela w Kazamatę 40%")
	assert_eq(Battle.structure_damage(U.CULVERIN, K.CASEMATE, VI1), Battle.structure_damage(U.CULVERIN, K.BASTION, VI1),
			"ogień płaski bez zmian")
	var grenade := Battle.structure_damage(U.GRENADIER, K.BASTION, VI1)
	for kind: int in [K.CASEMATE, K.REDOUBT]:
		@warning_ignore("integer_division")
		assert_eq(Battle.structure_damage(U.GRENADIER, kind, VI1), grenade * 150 / 100, "granat 150%")
	assert_eq(Battle.structure_damage(U.GRENADIER, K.LUNETTE, VI1), grenade, "Fort: granat bez premii")
	assert_eq(BattleConfig.material_of(K.REDOUBT, VI1, true, true), BattleConfig.HitMaterial.EARTH, "Reduta z ziemi")
	assert_eq(BattleConfig.material_of(K.LUNETTE, VI1, true, true), BattleConfig.HitMaterial.EARTH, "Fort z ziemi")
	assert_eq(BattleConfig.material_of(K.CASEMATE, VI1, true, true), BattleConfig.HitMaterial.STONE, "Kazamata z kamienia")
	return true


func test_ricochet_path() -> bool:
	var b := _battle([])
	var hit := Vector2i(30, 30)
	b.glacis = {Vector2i(30, 33): VI1}
	assert_true(b.ricochet(Vector2i(30, 38), hit), "Stok 3 kratki przed celem")
	b.glacis = {Vector2i(30, 34): VI1}
	assert_true(not b.ricochet(Vector2i(30, 38), hit), "4 kratki to za daleko")
	b.glacis = {Vector2i(30, 32): VI1}
	assert_true(not b.ricochet(Vector2i(30, 32), hit), "strzelec na Stoku nie strzela nad nim")
	assert_true(not b.ricochet(Vector2i(38, 30), hit), "strzał z innej strony")
	assert_true(not b.ricochet(hit, hit), "strzał z bliska")
	b.glacis = {Vector2i(32, 31): VI1}
	assert_true(b.ricochet(Vector2i(38, 34), hit), "na ukos")
	assert_true(not b.ricochet(Vector2i(22, 26), hit), "nie po drugiej stronie")
	b.glacis = {Vector2i(28, 29): VI1}
	assert_true(b.ricochet(Vector2i(22, 26), hit), "na ukos z drugiej strony tak samo")
	return true


func test_ricochet_damage() -> bool:
	var b := _battle([], [[U.CULVERIN, 1], [U.MANGONEL, 1]])
	var s := _first(b, K.REDOUBT)
	var gun := _attackers(b)[0]
	_put(gun, s.rect.position + Vector2i(0, 8))
	var before := b.ball_damage(gun, s, 1000)
	assert_eq(before, 600, "ziemia 60%")
	b.glacis = {s.rect.position + Vector2i(0, 3): VI1}
	assert_eq(b.ball_damage(gun, s, 1000), 450, "przez Stok ×75% materiału")
	b.glacis[s.rect.position + Vector2i(0, 2)] = VI5
	assert_eq(b.ball_damage(gun, s, 1000), 450, "dwa Stoki liczą się raz, bez względu na poziom")
	var mangonel := _attackers(b)[1]
	_put(mangonel, gun.cell())
	assert_eq(b.ball_damage(mangonel, s, 1000), 1000, "kamień z machiny nie rykoszetuje")
	return true


func test_exposed_on_glacis() -> bool:
	for i in 5:
		assert_eq(BattleConfig.glacis_exposed_percent(VI1 + i), 15 + 5 * i, "premia na VI.%d" % (i + 1))
	var b := _battle([], [[U.AXE_WARRIOR, 2]])
	var f := _attackers(b)[0]
	var archer: Battle.Fighter = null
	for o in b.fighters:
		if o.side == SIDE.DEFENDER:
			archer = o
	_put(f, archer.cell() + Vector2i(0, 6))
	assert_eq(b.exposed_damage(f, 100), 100, "bez Stoku bez zmian")
	var plain := b.unit_damage(archer, f)
	b.glacis = {f.cell(): VI5}
	assert_eq(b.exposed_damage(f, 100), 135, "VI.5: +35%")
	@warning_ignore("integer_division")
	assert_eq(b.unit_damage(archer, f), plain * 135 / 100, "strzała łucznika też")
	b.glacis = {archer.cell(): VI5}
	assert_eq(b.exposed_damage(archer, 100), 100, "obrońca na Stoku nie jest odsłonięty")
	var boosted := b.unit_damage(f, archer)
	b.glacis.clear()
	assert_eq(b.unit_damage(f, archer), boosted, "wręcz bez premii")
	return true


func test_glacis_in_battle() -> bool:
	var b := _battle([], [[U.AXE_WARRIOR, 6]], true, true)
	assert_true(not b.glacis.is_empty(), "Stok w bitwie")
	assert_true(_first(b, K.GLACIS) == null, "Stok nie jest budynkiem do zburzenia")
	for c: Vector2i in b.glacis:
		assert_true(b._structure_at(c) == null, "kratka Stoku jest przechodnia")
	var bare := _battle([])
	assert_true(b.checksum() != bare.checksum(), "Stok wchodzi do skrótu stanu")
	return true


func test_same_seed_same_battle() -> bool:
	var army: Array = [[U.GRENADIER, 6], [U.CULVERIN, 2], [U.MANGONEL, 1]]
	var a := _battle(["O11", "O15"], army, true, true)
	a.run()
	var again := _battle(["O11", "O15"], army, true, true)
	again.run()
	assert_eq(again.checksum(), a.checksum(), "ten sam zamek i seed: ta sama bitwa")
	return true


func test_defense_panel_reach() -> bool:
	var grid := _grid(VI1)
	var id := grid.place(_spot(grid, Vector2i(10, 0), K.REDOUBT), K.REDOUBT, VI1)
	assert_true(id != 0, "Reduta stoi")
	assert_true(DefensePanel.tower_reach(grid).is_empty(), "Reduta nie strzela strzałami")
	assert_true(not DefensePanel.gun_reach(grid, _research(["O11"])).is_empty(), "jej działo bez Prochowni")
	assert_true(DefensePanel.gun_reach(grid, _research([])).is_empty(), "bez O11 nie")
	var fort := _grid(VI1)
	fort.place(_spot(fort, Vector2i(10, 0), K.LUNETTE), K.LUNETTE, VI1)
	assert_true(not DefensePanel.tower_reach(fort).is_empty(), "strzały Fortu")
	assert_true(DefensePanel.gun_reach(fort, _research(["O11"])).is_empty(), "działo Fortu bez Prochowni nie")
	return true


# --- Serwer ------------------------------------------------------------------------------------------------

## Migracja serwera ma te same liczby co klient (koszt, czas, technologia, poziom startowy, limit).
## Premie generałów epoki III (#789) i doktryny Murów na dziełach zewnętrznych, nie na Stoku.
func test_fortification_bonuses() -> bool:
	for kind: int in [K.CASEMATE, K.REDOUBT, K.LUNETTE]:
		assert_true(Battle.fortification(kind) and CastleDoctrine.walls_bonus(kind),
				"%s: umocnienie dla generałów i doktryny" % BuildingTypes.NAMES[kind])
	assert_true(not Battle.fortification(K.GLACIS) and not CastleDoctrine.walls_bonus(K.GLACIS), "Stok to nie umocnienie")
	return true


## Siła zamku liczy nowe umocnienia; te same liczby sprawdza na serwerze age_six_defense_test.sql.
func test_strength_counts_new_defense() -> bool:
	var want: Array[int] = []
	for kind: int in [K.BASTION, K.CASEMATE, K.REDOUBT, K.LUNETTE]:
		want.append(Strength.fort_power(kind, VI1))
	assert_eq(want, [358, 406, 291, 358] as Array[int], "siła na VI.1")
	assert_eq(Strength.fort_power(K.TOWER, VI1) + Strength.fort_power(K.ROUND_TOWER, VI1), 570, "baszty bez zmian")
	assert_eq(Strength.fort_power(K.GLACIS, VI1), 0, "Stok jak fosy: 0")
	return true


## Podgląd budowy pokazuje grot Fortu, zanim stanie; gracz go nie obraca.
func test_preview_shows_lunette_tip() -> bool:
	var grid := _grid(VI5)
	var at := _spot(grid, Vector2i(10, 0), K.LUNETTE).position
	assert_eq(BuildPreview.new(at, K.LUNETTE, 1, false, -1, F.N).facing_on(grid), F.E, "Fort: od Dworu, wybór bez znaczenia")
	assert_eq(BuildPreview.new(at, K.REDOUBT).facing_on(grid), -1, "Reduta bez grotu")
	return true


## Zarys ze zwiadu bez Dworu: grot Fortu od donżonu, który gracz zna z celu ataku.
func test_scouted_lunette_faces_away_from_keep() -> bool:
	var castle := _grid(VI1)
	var free := _spot(castle, Vector2i(10, 0), K.LUNETTE)
	var grid := BuildGrid.new(castle.terrain)
	var alone := grid.place_outline(free, K.LUNETTE, VI1)
	assert_eq(grid.wall_mask(alone), F.S, "bez Dworu i donżonu na południe")
	assert_true(grid.place_outline(Rect2i(free.position - Vector2i(10, 0), Vector2i(2, 2)), K.KEEP) != 0, "donżon stoi")
	assert_eq(grid.wall_mask(alone), F.E, "na wschód od donżonu grot na wschód")
	return true


func test_migration_mirrors_client() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	for kind in NEW_KINDS:
		assert_true(sql.contains("\"%d\": %s" % [kind, str(BuildConfig.BASE_COST[kind])]), "koszt %d" % kind)
		assert_true(sql.contains("\"%d\": \"%s\"" % [kind, BuildConfig.required_tech(kind)]), "technologia %d" % kind)
	assert_true(sql.contains("in (58, 59, 60, 61) then 26"), "start z poziomu 26")
	for code: String in ["O20", "O21", "O22"]:
		assert_true(sql.contains("\"%s\": [5, [\"%s\"]]" % [code, TechTree.requires(code)[0]]), "%s w drzewku" % code)
	for kind: int in [K.CASEMATE, K.REDOUBT, K.LUNETTE]:
		assert_true(sql.contains("DEFENSE_LIMITS %d = %s" % [kind, str(BuildConfig.DEFENSE_LIMITS[kind])]), "limit %d" % kind)
	return true
