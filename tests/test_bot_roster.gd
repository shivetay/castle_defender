extends TestCase
## Zamki-boty (#26, #230, #433, #608, #966, #1092): 20 na epokę I–VI, lista wspólna dla graczy, rosnąca trudność w epoce,
## każdy zamek kompletny i deterministyczny, odblokowywanie po kolei, ekran wyboru celu i zapis celu.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)


func _kinds(bot: BotCastle) -> Dictionary:
	var out := {}
	for id: int in bot.grid.kinds:
		out[bot.grid.kinds[id]] = int(out.get(bot.grid.kinds[id], 0)) + 1
	return out


## Każdy zamek ma donżon jako cel, Dwór, bramę w pierścieniu, wejście na drodze i załogę.
func test_every_castle_is_complete() -> bool:
	assert_eq(BotRoster.COUNT_PER_AGE, 20, "20 zamków na epokę")
	assert_eq(BotRoster.COUNT, 120, "epoki I–VI: 120 zamków")
	for age in BotRoster.AGES:
		var n := 0
		for i in BotRoster.COUNT:
			if BotRoster.age_of(i) == age:
				n += 1
		assert_eq(n, 20, "epoka %d: 20 zamków" % age)
	assert_eq(BotRoster.NAMES.size(), BotRoster.COUNT, "nazwa dla każdego")
	var seeds := {}
	for i in BotRoster.COUNT:
		var bot := BotRoster.generate(i)
		var kinds := _kinds(bot)
		assert_eq(bot.index, i, "numer zamku")
		assert_true(bot.objective != 0 and bot.grid.kinds[bot.objective] == K.KEEP, "%d: donżon jako cel" % i)
		assert_eq(int(kinds.get(K.MANOR, 0)), 1, "%d: Dwór" % i)
		assert_true(int(kinds.get(K.GATE, 0)) >= 1, "%d: brama" % i)
		var inner := BotRoster.inner_wall_of(BotRoster.structure_of(i))
		# Bastiony epoki V (#966) zastępują odcinki pierścienia
		assert_true(int(kinds.get(inner, 0)) + 2 * int(kinds.get(K.BASTION, 0)) > 8,
				"%d: pierścień %s" % [i, BuildingTypes.NAMES[inner]])
		assert_true(bot.grid.terrain.get_tile(bot.spawn) == TerrainMap.Tile.PATH, "%d: wejście na drodze" % i)
		assert_true(BotRoster.defender_count(i) > 0, "%d: załoga" % i)
		seeds[BotRoster.seed_of(i)] = true
	assert_eq(seeds.size(), BotRoster.COUNT, "każdy zamek ma inny seed")
	return true


## Ten sam numer zamku daje zawsze ten sam zamek i załogę (u każdego gracza, bez seeda świata).
func test_castles_are_deterministic_and_shared() -> bool:
	for i: int in [0, 7, 19, 20, 39, 40, 59, 60, 79, 80, 99, 100, 119]:
		var a := BotRoster.generate(i)
		var b := BotRoster.generate(i)
		assert_eq(a.grid.save_data(), b.grid.save_data(), "%d: ten sam zamek" % i)
		assert_eq(a.defenders, b.defenders, "%d: ta sama załoga" % i)
		assert_eq(a.spawn, b.spawn, "%d: to samo wejście" % i)
	return true


func _power(i: int) -> int:
	var power := 0
	for d: Array in BotRoster.defenders(i):
		var row: Array = UnitTypes.UNITS[int(d[0])]
		power += int(d[1]) * int(row[3]) * int(row[4])
	return power


## Trudność w epoce nie maleje z rangą: poziom budynków, wieże, liczba obrońców i ich łączna siła
## (HP × atak). Epoka II zaczyna od połowy krzywej konstrukcji epoki I (#230).
func test_difficulty_grows() -> bool:
	for i in BotRoster.COUNT:
		if BotRoster.rank_of(i) == 0:
			continue
		var s := BotRoster.structure_of(i)
		var p := BotRoster.structure_of(i - 1)
		assert_true(s >= p, "%d: konstrukcja nie słabnie" % i)
		assert_true(BotRoster.building_level(i) >= BotRoster.building_level(i - 1), "%d: poziom nie maleje" % i)
		assert_true(BotRoster.towers_of(s) >= BotRoster.towers_of(p), "%d: wieże nie maleją" % i)
		assert_true(BotRoster.defender_count(i) > BotRoster.defender_count(i - 1), "%d: więcej obrońców" % i)
		assert_true(_power(i) > _power(i - 1), "%d: silniejsza załoga" % i)
	assert_eq(BotRoster.level_of(BotRoster.structure_of(0)), 1, "pierwszy zamek na poziomie 1")
	assert_eq(BotRoster.level_of(BotRoster.structure_of(19)), BuildingTypes.MAX_LEVEL, "ostatni epoki I na poziomie 5")
	assert_eq(BotRoster.building_level(BotRoster.first_of_age(2) - 1), BuildingTypes.MAX_LEVEL,
			"ostatni epoki II na poziomie 5")
	assert_eq(BotRoster.defenders(0), [[U.PEASANT, 4]], "pierwszy zamek: 4 Chłopów")
	var first_ii := BotRoster.first_of_age(1)
	assert_eq(BotRoster.structure_of(first_ii), BotRoster.AGE_II_STRUCTURE_FROM, "epoka II od połowy krzywej")
	assert_eq(BotRoster.level_of(BotRoster.structure_of(first_ii)), 3, "pierwszy zamek epoki II na poziomie 3")
	assert_true(_power(first_ii) > _power(BotRoster.AGE_II_BASE_RANK), "epoka II mocniejsza od samego tła")
	return true


## Epoka III (#433): pełna konstrukcja (siła 19), budynki na poziomach 11–15 (11 + ranga/4, kamień
## z ADR 0026), tło z garnizonu epoki II rangi 10 i jednostki epoki III dokładane z rangą.
func test_age_three_castles() -> bool:
	var first := BotRoster.first_of_age(2)
	assert_eq(first, 40, "epoka III od zamku 41")
	for k in BotRoster.COUNT_PER_AGE:
		var i := first + k
		assert_eq(BotRoster.age_of(i), 2, "%d: epoka III" % i)
		assert_eq(BotRoster.structure_of(i), BotRoster.MAX_STRUCTURE, "%d: pełna konstrukcja" % i)
		assert_eq(BotRoster.building_level(i), 11 + k / 4, "%d: poziom 11 + ranga/4" % i)
		var bot := BotRoster.generate(i)
		for id: int in bot.grid.kinds:
			assert_eq(bot.grid.levels[id], BotRoster.building_level(i), "%d: każdy budynek na poziomie zamku" % i)
		var kinds := _kinds(bot)
		assert_eq(kinds.has(K.WATER_MOAT), k >= BotRoster.WATER_MOAT_FROM_RANK, "%d: fosa zalewowa od rangi 10" % i)
	assert_eq(BotRoster.building_level(first + BotRoster.COUNT_PER_AGE - 1), 15,
			"ostatni zamek epoki III na poziomie III.5")
	var keep := BotRoster.generate(first)
	assert_eq(BuildingTypes.name_of(K.KEEP, null, keep.grid.levels[keep.objective]), "Donżon", "cel to Donżon")
	assert_true(not BuildingTypes.is_wooden_at(K.PALISADE, BotRoster.building_level(first)), "Mur kurtynowy z kamienia")
	# tło: garnizon epoki II rangi 10, potem Puklerznik, Kusznik, Halabardnik i Pawężnik
	var base := BotRoster.defenders(BotRoster.first_of_age(1) + BotRoster.AGE_III_BASE_RANK)
	assert_eq(BotRoster.defenders(first), base + [[U.BUCKLER_SWORDSMAN, 4]], "zamek 41: tło i 4 Puklerzników")
	assert_eq(BotRoster.defenders(first + BotRoster.COUNT_PER_AGE - 1), base + [[U.BUCKLER_SWORDSMAN, 14],
			[U.CROSSBOWMAN, 14], [U.HALBERDIER, 14], [U.PAVISIER, 11]], "zamek 60")
	assert_true(_power(first) > _power(BotRoster.first_of_age(2) - 1) / 2, "epoka III nie zaczyna od zera")
	return true


## Epoka IV (#608): pełna konstrukcja (siła 19), budynki na poziomach 16–20 (16 + ranga/4), Fosa wodna przed bramą
## w każdym zamku, bez Baszt artyleryjskich, tło z garnizonu epoki III rangi 10 i Drab, Hakownik i Pikinier
## dokładani z rangą.
func test_age_four_castles() -> bool:
	var first := BotRoster.first_of_age(3)
	assert_eq(first, 60, "epoka IV od zamku 61")
	assert_eq(BotRoster.title(first), "1. Ceglany Zamek", "pierwszy zamek epoki IV")
	var last := BotRoster.first_of_age(4) - 1
	assert_eq(BotRoster.title(last), "20. Twierdza Koronna", "ostatni zamek epoki IV")
	for k in BotRoster.COUNT_PER_AGE:
		var i := first + k
		assert_eq(BotRoster.age_of(i), 3, "%d: epoka IV" % i)
		assert_eq(BotRoster.structure_of(i), BotRoster.MAX_STRUCTURE, "%d: pełna konstrukcja" % i)
		assert_eq(BotRoster.building_level(i), 16 + k / 4, "%d: poziom 16 + ranga/4" % i)
		assert_true(BotRoster.has_water_moat(i), "%d: fosa zalewowa od rangi 0" % i)
		var bot := BotRoster.generate(i)
		for id: int in bot.grid.kinds:
			assert_eq(bot.grid.levels[id], BotRoster.building_level(i), "%d: każdy budynek na poziomie zamku" % i)
		var kinds := _kinds(bot)
		assert_true(kinds.has(K.WATER_MOAT), "%d: fosa zalewowa przed bramą" % i)
		assert_true(not kinds.has(K.ROUND_TOWER), "%d: bez Baszt artyleryjskich" % i)
		assert_true(not kinds.has(K.BASTION), "%d: bez Bastionów" % i)
		for d: Array in BotRoster.defenders(i):
			assert_true(not UnitTypes.NOT_IN_DEFENSE.has(int(d[0])), "%d: tylko jednostki obrony" % i)
	assert_eq(BotRoster.building_level(last), 20, "ostatni zamek na poziomie IV.5")
	var bot := BotRoster.generate(first)
	assert_eq(BuildingTypes.name_of(K.PALISADE, null, BotRoster.building_level(first)), "Mur obniżony i pogrubiony",
			"mur epoki IV")
	assert_eq(bot.grid.kinds[bot.objective], K.KEEP, "cel to donżon")
	# tło: garnizon epoki III rangi 10, potem Drab, Hakownik i Pikinier
	var base := BotRoster.defenders(BotRoster.first_of_age(2) + BotRoster.AGE_IV_BASE_RANK)
	assert_eq(BotRoster.defenders(first), base + [[U.MERCENARY, 4]], "zamek 61: tło i 4 Drabów")
	assert_eq(BotRoster.defenders(last), base + [[U.MERCENARY, 14], [U.ARQUEBUSIER, 14],
			[U.PIKEMAN, 16]], "zamek 80")
	assert_true(_power(first) > _power(first - 1) / 2, "epoka IV nie zaczyna od zera")
	return true


## Epoka V (#966): pełna konstrukcja (siła 19), budynki na poziomach 21–25 (21 + ranga/4), mur to Kurtyna ziemna,
## Fosa wodna przed bramą, bez Baszt artyleryjskich, tło z garnizonu epoki IV rangi 10 i Hajduk, Muszkieter,
## Gwardzista i Strzelec wyborowy dokładani z rangą.
func test_age_five_castles() -> bool:
	var first := BotRoster.first_of_age(4)
	assert_eq(first, 80, "epoka V od zamku 81")
	var last := BotRoster.first_of_age(5) - 1
	assert_eq(last, 99, "ostatni zamek to 100.")
	assert_eq(BotRoster.title(first), "1. Ziemny Szaniec", "pierwszy zamek epoki V")
	assert_eq(BotRoster.title(last), "20. Cytadela Koronna", "ostatni zamek epoki V")
	for k in BotRoster.COUNT_PER_AGE:
		var i := first + k
		assert_eq(BotRoster.age_of(i), 4, "%d: epoka V" % i)
		assert_eq(BotRoster.structure_of(i), BotRoster.MAX_STRUCTURE, "%d: pełna konstrukcja" % i)
		assert_eq(BotRoster.building_level(i), 21 + k / 4, "%d: poziom 21 + ranga/4" % i)
		assert_true(BotRoster.has_water_moat(i), "%d: fosa zalewowa" % i)
		var bot := BotRoster.generate(i)
		for id: int in bot.grid.kinds:
			assert_eq(bot.grid.levels[id], BotRoster.building_level(i), "%d: każdy budynek na poziomie zamku" % i)
		var kinds := _kinds(bot)
		assert_true(kinds.has(K.WATER_MOAT), "%d: fosa zalewowa przed bramą" % i)
		assert_true(not kinds.has(K.ROUND_TOWER), "%d: bez Baszt artyleryjskich" % i)
		for d: Array in BotRoster.defenders(i):
			assert_true(not UnitTypes.NOT_IN_DEFENSE.has(int(d[0])), "%d: tylko jednostki obrony" % i)
	assert_eq(BotRoster.building_level(last), 25, "ostatni zamek na poziomie V.5")
	assert_eq(BuildingTypes.name_of(K.PALISADE, null, BotRoster.building_level(first)), "Kurtyna ziemna z okładziną",
			"mur epoki V")
	# tło: garnizon epoki IV rangi 10, potem Hajduk, Muszkieter, Gwardzista i Strzelec wyborowy
	var base := BotRoster.defenders(BotRoster.first_of_age(3) + BotRoster.AGE_V_BASE_RANK)
	assert_eq(BotRoster.defenders(first), base + [[U.HAJDUK, 4]], "zamek 81: tło i 4 Hajduków")
	assert_eq(BotRoster.defenders(last), base + [[U.HAJDUK, 14], [U.MUSKETEER, 14],
			[U.GUARDSMAN, 14], [U.SHARPSHOOTER, 11]], "zamek 100")
	assert_true(_power(first) > _power(first - 1) / 2, "epoka V nie zaczyna od zera")
	return true


## Bastiony zamków epoki V (#966): tyle, ile limit gracza przy poziomie zamku (2 na V.1, 6 na V.5). Najpierw narożniki
## wewnętrznego pierścienia z grotem po skosie na zewnątrz (od strony bramy najpierw), potem środki boków bez bramy
## z grotem prosto na zewnątrz. Każdy stoi w linii pierścienia: z obu stron szyi łączy się z nim odcinek kurtyny,
## baszta albo brama, a pierścień zostaje szczelny (test_inner_ring_is_sealed).
func test_age_five_bastions() -> bool:
	assert_eq(BotRoster.bastions_of(BotRoster.first_of_age(4) - 1), 0, "epoka IV: bez Bastionów")
	var bits: Array[int] = [BuildingTypes.N, BuildingTypes.E, BuildingTypes.S, BuildingTypes.W]
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for k in BotRoster.COUNT_PER_AGE:
		var i := BotRoster.first_of_age(4) + k
		var n := BotRoster.bastions_of(i)
		assert_eq(n, 2 + k / 4, "%d: limit gracza przy poziomie zamku" % i)
		assert_eq(n, BuildConfig.count_limit(K.BASTION, BotRoster.building_level(i)), "%d: jak BuildConfig" % i)
		var bot := BotRoster.generate(i)
		var g := bot.grid
		var ids: Array[int] = []
		for id: int in g.kinds:
			if g.kinds[id] == K.BASTION:
				ids.append(id)
		ids.sort()
		assert_eq(ids.size(), n, "%d: %d Bastionów" % [i, n])
		var gate_up := false
		for id: int in g.kinds:
			if g.kinds[id] == K.GATE:
				gate_up = g.buildings[id].position.y < g.buildings[bot.objective].position.y
		for j in ids.size():
			var id := ids[j]
			var tip := BuildingTypes.FACING_DIRS[g.facing_of(id)]
			assert_eq(g.buildings[id].size, Vector2i(2, 2), "%d: Bastion 2×2" % i)
			if j < 4:
				assert_true(tip.x != 0 and tip.y != 0, "%d: narożny grot po skosie" % i)
			else:
				assert_true(tip.x == 0 or tip.y == 0, "%d: grot na boku prosto na zewnątrz" % i)
				assert_true(tip.y == 0 or (tip.y < 0) != gate_up, "%d: nie na boku z bramą" % i)
			if j < 2:
				assert_eq(tip.y < 0, gate_up, "%d: pierwsze dwa od strony bramy" % i)
			var walls := 0
			for c: Vector2i in _neighbours(g.buildings[id]):
				var other := g.building_at(c)
				if other == 0:
					continue
				var kind := g.kinds[other]
				if kind == K.PALISADE and g.wall_mask(other) & bits[dirs.find(_toward(c, g.buildings[id]))] != 0:
					walls += 1
				elif BuildingTypes.is_tower(kind) or kind == K.GATE:
					walls += 1
			assert_true(walls >= 2, "%d: Bastion %d w linii pierścienia" % [i, j])
	return true


## Droga kryta i Rawelin (#1306, ADR 0211): zamki 85–100 mają Drogę krytą na każdej kratce przed fosą poza wodą, a na niej
## Muszkieterów wydzielonych z załogi z Odwrotem do donżonu; zamki 89–100 mają też jeden Rawelin, który osłania kurtynę.
func test_age_five_covered_way_and_ravelin() -> bool:
	for k in BotRoster.COUNT_PER_AGE:
		var i := BotRoster.first_of_age(4) + k
		var bot := BotRoster.generate(i)
		var g := bot.grid
		var kinds := _kinds(bot)
		assert_eq(int(kinds.get(K.COVERED_WAY, 0)), bot.covered_way.size(), "%d: kratki na liście" % i)
		assert_eq(int(kinds.get(K.RAVELIN, 0)), 1 if k >= 8 else 0, "%d: Rawelin od V.3" % i)
		var n := 0
		for d: Array in bot.defenders:
			n += int(d[1])
		assert_eq(n, BotRoster.defender_count(i), "%d: tyle samo załogi" % i)
		assert_eq(bot.orders.size(), bot.defenders.size(), "%d: zadanie na oddział" % i)
		if k < 4:
			assert_true(bot.covered_way.is_empty(), "%d: bez Drogi krytej" % i)
			assert_eq(bot.defenders, BotRoster.defenders(i), "%d: załoga bez podziału" % i)
			continue
		var gate_up := false
		for id: int in g.kinds:
			if g.kinds[id] == K.GATE:
				gate_up = g.buildings[id].position.y < g.buildings[bot.objective].position.y
		var want := 0
		for id: int in g.kinds:
			if g.kinds[id] != K.WATER_MOAT:
				continue
			var c := g.buildings[id].position + (Vector2i.UP if gate_up else Vector2i.DOWN)
			if g.terrain.in_bounds(c) and g.terrain.get_tile(c) != TerrainMap.Tile.WATER:
				want += 1
				assert_true(bot.covered_way.has(c), "%d: kratka przed fosą to Droga kryta" % i)
		assert_true(want > 0, "%d: jest miejsce przed fosą" % i)
		assert_eq(bot.covered_way.size(), want, "%d: tylko przed fosą" % i)
		var b := BotBattle.create(bot, [[U.AXE_WARRIOR, 1]], 1306, AttackPlan.new(), Research.new(), null, -1)
		var on_way := 0
		for f in b.fighters:
			if f.side == Battle.Side.DEFENDER and b.covered_way.has(f.cell()):
				assert_eq(f.unit, U.MUSKETEER, "%d: stoi Muszkieter" % i)
				assert_eq(b.defence[f.squad].task, DefensePlan.Task.RETREAT, "%d: z Odwrotem" % i)
				assert_true(not b._rider_astar.get_id_path(f.cell(), b._inner_cell(b.structures[b.objective], f.cell())).is_empty(),
						"%d: ma drogę do donżonu" % i)
				on_way += 1
		assert_eq(on_way, mini(2 * want, mini(k + 1, 14)), "%d: po dwóch na kratce" % i)
		if k >= 8:
			var walls := 0
			for id: int in b._ravelin_cover:
				walls += 1 if b.structures[id].kind == K.PALISADE else 0
			assert_true(walls > 0, "%d: Rawelin osłania kurtynę" % i)
	return true


## Zamki 81–100 zostają bit w bit takie same po dodaniu epoki VI (#1092) i pasa dookoła mapy (#1364): start liczy się tu
## z kratki drogi na krawędzi terenu zamku, bo obóz stoi teraz 4 kratki dalej.
func test_age_five_castles_unchanged() -> bool:
	var md5: Array[String] = ["bfda5fd0", "6ddfb500", "ace42870", "54e4daa9", "9bffae7f", "9d54f2af", "803983c5", "63409ac3",
			"f8984c3e", "70d6334d", "8d9fd4b5", "b8cc2c3f", "c1816380", "31b30594", "f76ef1b2", "002b6598",
			"a1c36773", "b07c25e3", "207372bb", "de64646f"]
	for k in md5.size():
		var b := BotRoster.generate(BotRoster.first_of_age(4) + k)
		var core := b.grid.terrain.core_rect()
		var road := TerrainMap.to_save(b.spawn.clamp(core.position, core.end - Vector2i.ONE))
		var text := JSON.stringify([b.grid.save_data(), b.defenders, road, b.objective])
		assert_eq(text.md5_text().substr(0, 8), md5[k], "zamek %d bez zmian" % (BotRoster.first_of_age(4) + k + 1))
	return true


## Epoka VI (#1092, ADR 0236): poziomy 26–30 (26 + ranga/4), od pierwszego zamku 6 Bastionów, Fosa wodna, Droga kryta
## z Muszkieterami, Rawelin i 3 kratki Stoku przed nią, a Kazamaty, Forty zewnętrzne i Reduty do limitu gracza. Tło załogi
## z epoki V rangi 10, a z rangą Woltyżer, Fizylier, Grenadier i Kirasjer, bez artylerii.
func test_age_six_castles() -> bool:
	var first := BotRoster.first_of_age(5)
	var last := BotRoster.COUNT - 1
	assert_eq(first, 100, "epoka VI od zamku 101")
	assert_eq(BotRoster.title(first), "1. Zielony Stok", "pierwszy zamek epoki VI")
	assert_eq(BotRoster.title(last), "20. Wielka Cytadela", "ostatni zamek epoki VI")
	for i in range(first, BotRoster.COUNT):
		var k := BotRoster.rank_of(i)
		var level := BotRoster.building_level(i)
		assert_eq(BotRoster.structure_of(i), BotRoster.MAX_STRUCTURE, "%d: pełna konstrukcja" % i)
		assert_eq(level, 26 + k / 4, "%d: poziom 26 + ranga/4" % i)
		var bot := BotRoster.generate(i)
		for id: int in bot.grid.kinds:
			assert_eq(bot.grid.levels[id], level, "%d: każdy budynek na poziomie zamku" % i)
		var kinds := _kinds(bot)
		assert_eq(int(kinds.get(K.BASTION, 0)), 6, "%d: 6 Bastionów" % i)
		assert_eq(int(kinds.get(K.RAVELIN, 0)), 1, "%d: Rawelin" % i)
		assert_eq(int(kinds.get(K.GLACIS, 0)), 3, "%d: 3 kratki Stoku" % i)
		assert_true(kinds.has(K.WATER_MOAT) and not bot.covered_way.is_empty(), "%d: Fosa wodna i Droga kryta" % i)
		for kind: int in [K.CASEMATE, K.LUNETTE, K.REDOUBT]:
			# Kazamat gracz może mieć więcej, ale zewnętrzny wał ma cztery narożniki
			var limit := BuildConfig.count_limit(kind, level)
			assert_eq(int(kinds.get(kind, 0)), mini(limit, 4) if kind == K.CASEMATE else limit,
					"%d: %s do limitu gracza" % [i, BuildingTypes.NAMES[kind]])
		assert_true(not kinds.has(K.ROUND_TOWER) and not kinds.has(K.POWDER_HOUSE), "%d: bez Baszt i Prochowni" % i)
		for d: Array in bot.defenders:
			assert_true(not UnitTypes.NOT_IN_DEFENSE.has(int(d[0])), "%d: tylko jednostki obrony" % i)
	var base := BotRoster.defenders(BotRoster.first_of_age(4) + BotRoster.AGE_VI_BASE_RANK)
	assert_eq(BotRoster.defenders(first), base + [[U.VOLTIGEUR, 4]], "zamek 101: tło i 4 Woltyżerów")
	assert_eq(BotRoster.defenders(last), base + [[U.VOLTIGEUR, 14], [U.FUSILIER, 14], [U.GRENADIER, 14],
			[U.CUIRASSIER, 11]], "zamek 120")
	assert_true(_power(first) > _power(first - 1) / 2, "epoka VI nie zaczyna od zera")
	return true


## O11 mają tylko boty epoki VI (#1092): bez Prochowni strzela wyłącznie Reduta, która ma własny proch.
func test_age_six_only_redoubts_fire_guns() -> bool:
	assert_true(BotRoster.generate(BotRoster.first_of_age(5) - 1).techs.is_empty(), "epoka V bez badań")
	var bot := BotRoster.generate(BotRoster.COUNT - 1)
	var b := BotBattle.create(bot, [[U.AXE_WARRIOR, 1]], 1092, AttackPlan.new(), Research.new(), null, -1)
	assert_true(b.has_tech(Battle.Side.DEFENDER, "O11"), "załoga ma O11")
	assert_true(not b.has_tech(Battle.Side.ATTACKER, "O11"), "napastnik nie dostaje badań zamku")
	var redoubts := 0
	for id: int in b.structures:
		var kind := b.structures[id].kind
		if kind == K.REDOUBT:
			redoubts += 1
			assert_true(b.gun_slots(b.structures[id]) > 0, "Reduta ma działo")
			assert_true(BattleConfig.OWN_POWDER_KINDS.has(kind), "Reduta ma własny proch")
		else:
			assert_true(not BattleConfig.OWN_POWDER_KINDS.has(kind), "%s czeka na proch" % BuildingTypes.NAMES[kind])
	assert_true(not b.gun_supplied(), "bez Prochowni reszta dział milczy")
	assert_eq(redoubts, 3, "trzy Reduty")
	return true


## Kratki przylegające bokiem do prostokąta `r`.
func _neighbours(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(r.position.x, r.end.x):
		out.append(Vector2i(x, r.position.y - 1))
		out.append(Vector2i(x, r.end.y))
	for y in range(r.position.y, r.end.y):
		out.append(Vector2i(r.position.x - 1, y))
		out.append(Vector2i(r.end.x, y))
	return out


## Kierunek od kratki `c` (przy boku `r`) do prostokąta `r`.
func _toward(c: Vector2i, r: Rect2i) -> Vector2i:
	if c.y < r.position.y:
		return Vector2i.DOWN
	if c.y >= r.end.y:
		return Vector2i.UP
	return Vector2i.RIGHT if c.x < r.position.x else Vector2i.LEFT


## Zamki epoki IV zostają bit w bit takie same po dodaniu epoki V (#966): powtórka starego ataku
## na serwerze musi dać ten sam wynik.
func test_age_four_castles_unchanged() -> bool:
	var md5: Array[String] = [
		"3f1df775", "bdac764a", "968d3d6b", "bc053ae3", "7b2d47ff", "997b8b85", "b9865838", "7d6f9682", "4ad54069",
		"350bfe68", "fed5c03e", "6fd57673", "47929e0d", "b2cf9eb6", "0269143d", "ca342f80", "fd77901b", "84556c7a",
		"32476659", "3c2e0ecc",
	]
	var first := BotRoster.first_of_age(3)
	for k in md5.size():
		var b := BotRoster.generate(first + k)
		var core := b.grid.terrain.core_rect()
		var road := TerrainMap.to_save(b.spawn.clamp(core.position, core.end - Vector2i.ONE))
		var text := JSON.stringify([b.grid.save_data(), b.defenders, road, b.objective])
		assert_eq(text.md5_text().substr(0, 8), md5[k], "zamek %d bez zmian" % (first + k + 1))
	return true


## Zamki epoki III zostają bit w bit takie same po dodaniu epoki IV (#608): powtórka starego ataku
## na serwerze musi dać ten sam wynik.
func test_age_three_castles_unchanged() -> bool:
	var md5: Array[String] = [
		"ed40e73b", "b746c237", "38a3fb7d", "d0034eaa", "970b75eb", "ca1c1ad2", "1558db83", "c6ef3eec", "ce146aaa",
		"2dea872e", "65912a11", "1de21f4c", "802cd554", "4fdf05d1", "3f35547b", "2b7f705b", "680ac81f", "ef141074",
		"afc021ad", "9fd8d468",
	]
	var first := BotRoster.first_of_age(2)
	for k in md5.size():
		var b := BotRoster.generate(first + k)
		var core := b.grid.terrain.core_rect()
		var road := TerrainMap.to_save(b.spawn.clamp(core.position, core.end - Vector2i.ONE))
		var text := JSON.stringify([b.grid.save_data(), b.defenders, road, b.objective])
		assert_eq(text.md5_text().substr(0, 8), md5[k], "zamek %d bez zmian" % (first + k + 1))
	return true


## Zamki epok I–II zostają bit w bit takie same po dodaniu epoki III (#433): układ, załoga, wejście
## i cel. Inaczej powtórka starego ataku na serwerze (pack weryfikacji) dałaby inny wynik.
func test_age_one_two_castles_unchanged() -> bool:
	var md5: Array[String] = [
		"208b7c68", "6cf26a07", "ca8194b4", "03a2df5b", "d7b3d3bc", "31d75778", "a09e8707", "e1d14ddb", "b9eb0c3c",
		"a4adda6a", "d8eb92e9", "dd7174bf", "65103ac6", "7bf35d62", "474f7054", "2b45398d", "bd7ef419", "e80cd150",
		"926c8498", "b9002a50", "4106d00d", "851cb948", "b41aae19", "1b7da36a", "c3f8681e", "4e3bcfa8", "9da026e6",
		"c427254b", "2ec8ae61", "0183e326", "f29aa08c", "3979221a", "4f0b6116", "33d1143e", "f5880a4e", "ce9a04f9",
		"f6c2860f", "e291aeaf", "183a7a74", "a74cb2d9",
	]
	for i in md5.size():
		var b := BotRoster.generate(i)
		var core := b.grid.terrain.core_rect()
		var road := TerrainMap.to_save(b.spawn.clamp(core.position, core.end - Vector2i.ONE))
		var text := JSON.stringify([b.grid.save_data(), b.defenders, road, b.objective])
		assert_eq(text.md5_text().substr(0, 8), md5[i], "zamek %d bez zmian" % (i + 1))
	return true


## Zamki 1–15 epoki I mają tę samą załogę co przed #230 (stare wiersze bez jednostek epoki II).
func test_age_one_garrisons_unchanged() -> bool:
	assert_eq(BotRoster.defenders(14), [[U.PEASANT, 12], [U.AXE_WARRIOR, 12], [U.ARCHER, 12],
			[U.JAVELINEER, 10], [U.SHIELDBEARER, 9], [U.RIDER, 6], [U.FIRE_RAISER, 3]], "zamek 15")
	assert_eq(BotRoster.defenders(7), [[U.PEASANT, 11], [U.AXE_WARRIOR, 9], [U.ARCHER, 8],
			[U.JAVELINEER, 5], [U.SHIELDBEARER, 2]], "zamek 8")
	for i in 15:
		assert_eq(BotRoster.structure_of(i), i, "%d: konstrukcja = numer" % i)
	return true


## Epoki: zamki epoki I bronią tylko jednostki epoki I, epoki II mają też jednostki epoki II.
## Od siły 3 budynki rekrutacji, siły 1, 3, …, 9 na wale zamiast palisady, od siły 10 zewnętrzny wał.
func test_ages_recruit_buildings_and_outer_wall() -> bool:
	for i in BotRoster.COUNT:
		var max_age := 0
		for d: Array in BotRoster.defenders(i):
			max_age = maxi(max_age, int((UnitTypes.UNITS[int(d[0])] as Array)[2]))
		assert_eq(max_age, BotRoster.age_of(i), "%d: epoka jednostek = epoka zamku" % i)
		var bot := BotRoster.generate(i)
		var kinds := _kinds(bot)
		var s := BotRoster.structure_of(i)
		for kind in BotRoster.recruit_buildings(s):
			assert_true(kinds.has(kind), "%d: stoi %s" % [i, BuildingTypes.NAMES[kind]])
		assert_eq(kinds.has(K.RAMPART), s >= BotRoster.OUTER_WALL_FROM or BotRoster.inner_wall_of(s) == K.RAMPART,
				"%d: wał (pierścień albo zewnętrzny)" % i)
		assert_eq(kinds.has(K.PALISADE), BotRoster.inner_wall_of(s) == K.PALISADE, "%d: palisada" % i)
	assert_eq(BotRoster.inner_wall_of(0), K.PALISADE, "zamek 1: palisada")
	assert_eq(BotRoster.inner_wall_of(1), K.RAMPART, "zamek 2: wał")
	assert_eq(BotRoster.inner_wall_of(BotRoster.OUTER_WALL_FROM + 1), K.PALISADE, "z zewnętrznym wałem: palisada")
	assert_true(BotRoster.recruit_buildings(2).is_empty() and BotRoster.recruit_buildings(3).has(K.BARRACKS),
			"Kwatery od zamku 4")
	return true


## Najtrudniejszy zamek da się zaatakować (z O11 załogi, więc Reduty strzelają): bitwa kończy się w limicie czasu i daje ten sam wynik.
func test_hardest_castle_battle_runs() -> bool:
	var bot := BotRoster.generate(BotRoster.COUNT - 1)
	assert_eq(BotRoster.age_of(bot.index), 5, "ostatni zamek z epoki VI")
	var army := [[U.AXE_WARRIOR, 10], [U.ARCHER, 10], [U.RIDER, 6]]
	var seed_value := PixelCanvas.hash2(bot.seed_value, bot.index, 0xa77) & 0x7fffffff
	var a := BotBattle.create(bot, army, seed_value, AttackPlan.new(), Research.new(), null, -1)
	assert_true(a.has_tech(Battle.Side.DEFENDER, "O11"), "załoga ma O11")
	a.run()
	var b := BotBattle.create(BotRoster.generate(bot.index), army, seed_value, AttackPlan.new(), Research.new(), null, -1)
	b.run()
	assert_true(a.winner != Battle.Winner.NONE, "bitwa się kończy")
	assert_eq(a.checksum(), b.checksum(), "deterministycznie")
	return true


## Odblokowanie po kolei: dostępne są zdobyte i następny; epoka II po 20 zamkach epoki I; po
## wszystkich ostatni dalej.
func test_unlocking() -> bool:
	assert_true(BotRoster.is_unlocked(0, 0) and not BotRoster.is_unlocked(1, 0), "nowy gracz: tylko pierwszy")
	assert_true(BotRoster.is_unlocked(3, 3) and not BotRoster.is_unlocked(4, 3), "po 3 zdobytych: czwarty")
	assert_true(BotRoster.is_beaten(2, 3) and not BotRoster.is_beaten(3, 3), "zdobyte to te przed celem")
	assert_true(not BotRoster.is_unlocked(20, 19) and BotRoster.is_unlocked(20, 20), "epoka II po 20 zamkach")
	assert_eq(BotRoster.last_unlocked(150), BotRoster.COUNT - 1, "więcej zdobyć niż zamków: ostatni")
	assert_true(BotRoster.is_unlocked(BotRoster.COUNT - 1, BotRoster.COUNT), "po wszystkich dalej można atakować")
	return true


## #489: na ekranie szerszym niż 320 px wybór Wyprawy od razu bierze pełną szerokość. Zmiana granic
## przerysowuje panel (wcześniej pierwsze rysowanie szło z 320 px aż do dotknięcia „Planuj”).
func test_picker_fits_wide_view_at_once() -> bool:
	var picker := BotPicker.new()
	var wide := Vector2(400, 180)
	var b := Hud.content_bounds(wide, Rect2())
	assert_true(picker.content_right < b.y, "domyślne granice węższe niż szeroki widok")
	assert_true(picker.fit_bounds(wide, Rect2()), "zmiana granic zgłasza przerysowanie")
	assert_eq(picker.content_left, b.x, "lewa granica z widoku")
	assert_eq(picker.content_right, b.y, "prawa granica z widoku")
	assert_true(not picker.fit_bounds(wide, Rect2()), "te same granice: bez przerysowania")
	picker.free()
	return true


## Ekran wyboru: siatka 5×4 mieści się między paskami, dotknięcia trafiają w kafelki i przyciski,
## a opis każdego zamku mieści się na 320 px (#312: od razu pełna lista, bez zwartego panelu).
func test_picker_layout() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var tiles := BotPicker.tile_rects(b.x, b.y)
	assert_eq(tiles.size(), BotRoster.COUNT_PER_AGE, "kafelek na zamek epoki")
	var tabs := BotPicker.tab_rects(b.y)
	assert_eq(tabs.size(), BotRoster.AGES, "zakładka na epokę")
	for age in tabs.size():
		var t := tabs[age]
		assert_true(t.size.x >= 12 and t.size.y >= 12, "zakładka ≥ 12×12")
		assert_true(t.end.x <= b.y and t.end.y <= BotPicker.GRID_Y, "zakładka nad siatką")
		var box := BotPicker.panel_rect(VIEW, b.x, b.y)
		assert_true(not t.intersects(PixelUi.ribbon_rect(box, BotPicker.TITLE, true)), "zakładka obok wstęgi")
		assert_eq(t.end.y, box.position.y, "zakładka stoi na panelu")
		assert_true(t.end.x <= box.end.x - PixelUi.PANEL_BORDER, "zakładka przed rogiem panelu")
		assert_eq(BotPicker.target_at(t.get_center(), VIEW, b.x, b.y), BotPicker.Target.TAB + age, "zakładka %d" % age)
	for age in tabs.size() - 1:
		assert_true(tabs[age].end.x < tabs[age + 1].position.x, "zakładki osobno")
	assert_true(BotPicker.target_at(tabs[-1].get_center(), VIEW, b.x, b.y) < BotPicker.Target.TILE, "zakładki przed kafelkami")
	var inner := BotPicker.panel_rect(VIEW, b.x, b.y).grow(-PixelUi.PANEL_BORDER)
	var title := PixelUi.ribbon_rect(BotPicker.panel_rect(VIEW, b.x, b.y), BotPicker.TITLE, true)
	for r in tiles:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel ≥ 12×12")
		assert_true(inner.encloses(r), "kafelek w ramce panelu")
		assert_true(r.position.y >= title.end.y, "kafelek pod wstęgą")
	assert_true(tiles[-1].end.y < BotPicker.RULE_Y and BotPicker.RULE_Y + 2 <= BotPicker.DETAIL_Y, "siatka, listwa, opis")
	assert_eq(BotPicker.target_at(tiles[7].get_center(), VIEW, b.x, b.y),
			BotPicker.Target.TILE + 7, "kafelek 8")
	assert_eq(BotPicker.target_at(BotPicker.plan_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y),
			BotPicker.Target.PLAN, "Planuj")
	assert_eq(BotPicker.target_at(BotPicker.close_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y),
			BotPicker.Target.CLOSE, "Wróć")
	var width := BotPicker.detail_width(b.x, b.y)
	for i in BotRoster.COUNT:
		var lines := BotPicker.detail_lines(i, 3, width)
		assert_true(lines.size() <= 4, "%d: najwyżej 4 linie" % i)
		var bottom := BotPicker.DETAIL_Y + lines.size() * (PixelFont.LINE + 1) - 1
		assert_true(bottom <= inner.end.y, "%d: opis w ramce panelu" % i)
		for line: Array in lines:
			assert_true(PixelFont.text_width(line[0] as String) <= width, "„%s” mieści się" % line[0])
	assert_eq((BotPicker.detail_lines(9, 3, width)[-1] as Array)[0], BotPicker.LOCKED_TEXT, "zablokowany ma podpowiedź")
	assert_eq((BotPicker.detail_lines(24, 24, width)[0] as Array)[0], "5. " + BotRoster.NAMES[24], "numer w epoce")
	assert_eq((BotPicker.detail_lines(24, 24, width)[1] as Array)[0], "Trudność 5/20, epoka II, cel", "trudność w epoce")
	return true


## Zakładki epok: siatka otwiera się na epoce celu, zakładka przełącza epokę i zaznaczenie, kafelek
## wybiera zamek tej epoki, a komunikat po zdobyciu podaje numer w epoce.
func test_picker_age_tabs() -> bool:
	var picker := BotPicker.new()
	picker.open(22, 21)
	assert_eq(picker.age_tab, 1, "cel z epoki II: zakładka II")
	picker._activate(BotPicker.Target.TAB)
	assert_eq(picker.age_tab, 0, "zakładka I")
	assert_eq(picker.selected, 19, "w epoce I najwyższy odblokowany")
	picker._activate(BotPicker.Target.TILE + 3)
	assert_eq(picker.selected, 3, "kafelek 4 epoki I")
	picker._activate(BotPicker.Target.TAB + 1)
	assert_eq(picker.selected, 22, "w epoce II najwyższy odblokowany")
	picker._activate(BotPicker.Target.TILE + 3)
	assert_eq(picker.selected, 23, "kafelek 4 epoki II")
	picker.open(4, 4)
	picker._activate(BotPicker.Target.TAB + 1)
	assert_eq(picker.selected, 20, "zablokowana epoka: jej pierwszy zamek")
	picker._activate(BotPicker.Target.PLAN)
	assert_eq(BotPicker.unlock_text(1), "Odblokowany: 2. Bobrowa Wola", "komunikat")
	assert_eq(BotPicker.unlock_text(20), "Odblokowany: 1. %s (epoka II)" % BotRoster.NAMES[20], "nowa epoka")
	assert_eq(BotPicker.unlock_text(40), "Odblokowany: 1. Kamienny Gród (epoka III)", "epoka III")
	picker.open(44, 45)
	assert_eq(picker.age_tab, 2, "cel z epoki III: zakładka III")
	picker._activate(BotPicker.Target.TILE + 2)
	assert_eq(picker.selected, 42, "kafelek 3 epoki III")
	picker.free()
	return true


## Planuj od razu emituje cel (bez rozwijania panelu, #312).
func test_picker_plan_emits() -> bool:
	var picker := BotPicker.new()
	var chosen := [-1]
	picker.target_chosen.connect(func(i: int) -> void: chosen[0] = i)
	picker.open(2, 1)
	assert_eq(picker.selected, 1, "wybrany cel z zapisu")
	picker._activate(BotPicker.Target.PLAN)
	assert_eq(chosen[0], 1, "Planuj: start wyprawy")
	picker.open(0, 5)
	assert_eq(picker.selected, 0, "zablokowany cel wraca na ostatni dostępny")
	chosen[0] = -1
	picker._activate(BotPicker.Target.PLAN)
	assert_eq(chosen[0], 0, "Planuj na odblokowanym")
	picker.selected = 5
	chosen[0] = -1
	picker._activate(BotPicker.Target.PLAN)
	assert_eq(chosen[0], -1, "Planuj na zablokowanym nic nie robi")
	picker.free()
	return true


## Cel Wyprawy w zapisie; cel spoza odblokowanych (np. ręcznie zmieniony zapis) wraca na ostatni dostępny.
func test_target_survives_save() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var d := SaveGame.to_dict(1337, grid, Economy.new(0), BuildQueue.new(), null, null, null, 0, null, 5, null, 3)
	var s := SaveGame.from_dict(JSON.parse_string(JSON.stringify(d)) as Dictionary, 0)
	assert_eq(s.bots_beaten, 5, "zdobyte")
	assert_eq(s.attack_target, 3, "cel")
	d["attack"]["target"] = 12
	s = SaveGame.from_dict(JSON.parse_string(JSON.stringify(d)) as Dictionary, 0)
	assert_eq(s.attack_target, 5, "zablokowany cel wraca na ostatni dostępny")
	(d["attack"] as Dictionary).erase("target")
	s = SaveGame.from_dict(JSON.parse_string(JSON.stringify(d)) as Dictionary, 0)
	assert_eq(s.attack_target, 5, "stary zapis: najwyższy dostępny zamek")
	return true


## Pierścień wokół donżonu jest szczelny: od wejścia nie da się dojść do donżonu bez burzenia
## budynku (w zamku 1 droga przecinała palisadę i zostawała luka, przez którą wchodzili Chłopi).
func test_inner_ring_is_sealed() -> bool:
	for i in BotRoster.COUNT:
		var bot := BotRoster.generate(i)
		assert_true(not _reaches_keep(bot), "%d: do donżonu bez wyłomu" % i)
	return true


## Czy pieszy dojdzie od wejścia do kratki przy donżonie po trawie i drodze (bez budynków i wody).
func _reaches_keep(bot: BotCastle) -> bool:
	var g := bot.grid
	var near := g.buildings[bot.objective].grow(1)
	var seen := {bot.spawn: true}
	var todo: Array[Vector2i] = [bot.spawn]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if near.has_point(c) and g.building_at(c) == 0:
			return true
		for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var n := c + d
			if seen.has(n) or not g.terrain.in_bounds(n) or g.building_at(n) != 0 \
					or g.terrain.get_tile(n) == TerrainMap.Tile.WATER:
				continue
			seen[n] = true
			todo.append(n)
	return false


## Odcinek mimo drogi stawia tylko generator i tylko umocnienie: na drodze tak, na wodzie i dla innych
## rodzajów nie. Zewnętrzny wał zostawia przejście na wprost bramy.
func test_wall_on_road_and_outer_gap() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var road := Vector2i(-1, -1)
	var water := Vector2i(-1, -1)
	for y in grid.terrain.size:
		for x in grid.terrain.size:
			var c := Vector2i(x, y)
			if road.x < 0 and grid.terrain.get_tile(c) == TerrainMap.Tile.PATH:
				road = c
			if water.x < 0 and grid.terrain.get_tile(c) == TerrainMap.Tile.WATER:
				water = c
	assert_true(road.x >= 0 and water.x >= 0, "mapa ma drogę i wodę")
	assert_eq(grid.place_on_any_ground(Rect2i(road, Vector2i.ONE), K.LUMBER_HUT), 0, "chata na drodze: nie")
	assert_eq(grid.place_on_any_ground(Rect2i(water, Vector2i.ONE), K.PALISADE), 0, "na wodzie: nie")
	assert_true(grid.place_on_any_ground(Rect2i(road, Vector2i.ONE), K.PALISADE) != 0, "palisada na drodze: tak")
	assert_eq(grid.place_on_any_ground(Rect2i(road, Vector2i.ONE), K.PALISADE), 0, "na zajętej kratce: nie")
	var bot := BotRoster.generate(BotRoster.OUTER_WALL_FROM)
	var gates := 0
	var gate := Rect2i()
	for id: int in bot.grid.kinds:
		if bot.grid.kinds[id] == K.GATE:
			gates += 1
			gate = bot.grid.buildings[id]
	assert_eq(gates, 1, "jedna brama")
	# kratki zewnętrznego wału na wprost bramy (2 kratki dalej od pierścienia) są wolne
	var dy := -2 if bot.spawn.y < gate.position.y else 2
	for i in 3:
		var c := gate.position + Vector2i(i, dy)
		assert_true(bot.grid.building_at(c) == 0 or bot.grid.kinds[bot.grid.building_at(c)] != K.RAMPART,
				"przejście w zewnętrznym wale %d" % i)
	return true


## #562 (ADR 0052): wybór zamku ma zakładki tylko do epoki gracza i nie zaznacza bota z wyższej epoki;
## gdy kampania czeka na epokę, opis to mówi.
func test_picker_hides_higher_ages() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	for age in BotRoster.AGES:
		var tabs := BotPicker.tab_rects(b.y, age)
		assert_eq(tabs.size(), age + 1, "epoka %d: zakładki I…%s" % [age, BotRoster.age_name(age)])
		assert_eq(tabs[-1].end.x, BotPicker.tab_rects(b.y)[-1].end.x, "wyrównane do prawej")
		assert_eq(BotPicker.target_at(tabs[-1].get_center(), VIEW, b.x, b.y, age), BotPicker.Target.TAB + age,
				"dotyk w ostatnią zakładkę")
	var per := BotRoster.COUNT_PER_AGE
	var picker := BotPicker.new()
	picker.open(per, per, 0)
	assert_eq(picker.selected, per - 1, "epoka I: cel z epoki II zamieniony na ostatni zamek epoki I")
	assert_eq(picker.age_tab, 0, "zakładka epoki I")
	picker.open(per, per, 1)
	assert_eq(picker.selected, per, "epoka II: cel z epoki II")
	picker.open(3, 2, 0)
	assert_eq(picker.selected, 2, "w trakcie epoki I bez zmian")
	picker.free()
	var width := int(b.y - b.x)
	var lines := BotPicker.detail_lines(per - 1, per, width, 0)
	assert_eq(lines[-1][0], "Kolejne zamki od epoki II", "opis: kampania czeka na epokę II")
	assert_true(PixelFont.text_width(lines[-1][0] as String) <= width, "komunikat mieści się")
	assert_true(BotPicker.detail_lines(per - 1, per, width, 1)[-1][0] != "Kolejne zamki od epoki II",
			"w epoce II bez komunikatu")
	return true
