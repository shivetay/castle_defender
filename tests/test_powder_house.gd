extends TestCase
## Prochownia (#616, ADR 0077): wytwórca epoki IV po G10 Saletra. Robi proch z 1 węgla drzewnego i 2 saletr (#643,
## ADR 0183); bez węgla albo saletry stoi. Proch leży w zbrojowni, a zużywają go Hakownik (2 na żołnierza) i Ogniomistrz (#625). Budynek
## stawia się od razu na poziomie 1 epoki IV (narastająco 16) i ma własny rysunek na każdym poziomie IV.1–IV.5.
## Zburzona w bitwie wybucha raz: 60 obrażeń budynkom i jednostkom obu stron obok siebie. Serwer zna te same liczby
## (migracja `*_powder_house.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const U := UnitTypes.Unit
const SIDE := Battle.Side
const HOUR := 3600 * 1000
const T0 := 1_000_000
const SPAWN := Vector2i(32, 60)
const MIGRATION := "res://supabase/migrations/20261204190000_powder_house.sql"
## Technologie do przejścia na epokę IV i G10 (wymaga A12 Proch strzelniczy).
const TECHS: Array[String] = ["O1", "G1", "A7", "G6", "A12", "A2", "A43", "G18", "G19", "G4", "A1", "A6", "A9",
		"G22", "G23", "A48", "G10"]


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


func _grid(manor: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, manor)
	return grid


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Indeks jedynego przepisu Prochowni (−1, gdy nie ma).
func _recipe() -> int:
	for i in GoodsConfig.RECIPES.size():
		if GoodsConfig.RECIPES[i][0] == "powder_house":
			return i
	return -1


## Pierwsze miejsce od środka mapy, gdzie mieszczą się wszystkie prostokąty `rects` (przesunięte o to miejsce)
## z rodzajami `kinds`. Vector2i(-1, -1), gdy nie ma.
func _spot(grid: BuildGrid, rects: Array[Rect2i], kinds: Array[int]) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				var ok := true
				for i in rects.size():
					var rect := Rect2i(rects[i].position + p, rects[i].size)
					if not grid.can_place(rect, kinds[i]):
						ok = false
						break
				if ok:
					return p
	return Vector2i(-1, -1)


## Zamek z donżonem i Prochownią (IV.1) w `at`, palisadą tuż obok (w zasięgu wybuchu) i drugą o kratkę dalej
## (poza nim). Zwraca [grid, keep, powder, near, far].
func _castle() -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var rects: Array[Rect2i] = [Rect2i(0, 0, 2, 2), Rect2i(2, 0, 1, 1), Rect2i(3, 1, 1, 1)]
	var kinds: Array[int] = [K.POWDER_HOUSE, K.PALISADE, K.PALISADE]
	var p := _spot(grid, rects, kinds)
	assert_true(p.x >= 0, "jest miejsce na Prochownię z palisadami")
	var powder := grid.place(Rect2i(p, Vector2i(2, 2)), K.POWDER_HOUSE, 16)
	var near := grid.place(Rect2i(p + Vector2i(2, 0), Vector2i.ONE), K.PALISADE, 5)
	var far := grid.place(Rect2i(p + Vector2i(3, 1), Vector2i.ONE), K.PALISADE, 5)
	assert_true(keep != 0 and powder != 0 and near != 0 and far != 0, "zamek stoi")
	return [grid, keep, powder, near, far]


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.POWDER_HOUSE], "Prochownia", "nazwa")
	assert_eq(BuildingTypes.SHORT_NAMES[K.POWDER_HOUSE], "Prochownia", "napis na kafelku")
	assert_eq(K.POWDER_HOUSE, K.GUNSMITH + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(K.POWDER_HOUSE, 44, "rodzaj 44, jak na serwerze")
	assert_eq(BuildingTypes.size_of(K.POWDER_HOUSE), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.POWDER_HOUSE), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.POWDER_HOUSE), BuildingTypes.BUILD_BAR.find(K.SALTPETRE_WORKS) + 1,
			"na pasku budowy za Saletrzarnią")
	assert_eq(BuildConfig.start_level(K.POWDER_HOUSE), Ages.total_level(3, 1), "od poziomu 1 epoki IV")
	assert_true(BuildingTypes.has_levels(K.POWDER_HOUSE), "ulepsza się")
	assert_eq(BuildConfig.required_tech(K.POWDER_HOUSE), "G10", "Prochownia po G10")
	assert_eq(BuildConfig.BASE_COST[K.POWDER_HOUSE], [120, 80, 30, 0], "koszt bazowy")
	assert_eq(BuildConfig.cost(K.POWDER_HOUSE, 16), [11160, 7440, 2790, 0] as Array[int], "koszt IV.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.POWDER_HOUSE], 65, "czas poziomu bazowego")
	assert_true(not BuildingTypes.is_wooden_at(K.POWDER_HOUSE, 16), "z kamienia")
	assert_true(not BuildingTypes.needs_water(K.POWDER_HOUSE), "bez wymagań terenu")
	assert_eq(BuildPanel.DESCRIPTIONS[K.POWDER_HOUSE], "Od epoki IV; proch z węgla i saletry, wybucha",
			"opis w panelu budowy")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.POWDER_HOUSE]) <= 60, "napis mieści się na kafelku")
	return true


## G10 Saletra: Gospodarka, epoka IV, wymaga A12, zwykły koszt; bez A12 nie da się jej badać.
func test_tech_g10() -> bool:
	assert_true(TechTree.has("G10"), "G10 w drzewku")
	assert_eq(TechTree.tech_name("G10"), "Saletra", "nazwa")
	assert_eq(TechTree.branch("G10"), TechTree.Branch.ECONOMY, "Gospodarka")
	assert_eq(TechTree.age("G10"), 3, "epoka IV")
	assert_eq(TechTree.requires("G10"), ["A12"] as Array[String], "wymaga A12")
	assert_true(not TechTree.is_key("G10") and not TechTree.is_doctrine("G10"), "zwykła technologia")
	assert_eq(TechTree.effect("G10"), "budynki Prochownia i Saletrzarnia: proch i saletra", "efekt")
	var no_a12: Array[String] = TECHS.duplicate()
	no_a12.erase("A12")
	no_a12.erase("G10")
	assert_eq(_research(no_a12).check("G10", 3), Research.Result.MISSING_REQUIREMENTS, "bez A12 nie")
	assert_eq(_research(["A12"] as Array[String]).check("G10", 2), Research.Result.WRONG_AGE, "w epoce III nie")
	assert_eq(_research(["A12"] as Array[String]).check("G10", 3), Research.Result.OK, "w epoce IV z A12")
	return true


## Koszt każdego poziomu mieści się w zamku z jednym Magazynem tego poziomu (ADR 0022).
func test_cost_fits_warehouse() -> bool:
	for level in range(BuildConfig.start_level(K.POWDER_HOUSE), Ages.MAX_TOTAL_LEVEL + 1):
		var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
		for amount: int in BuildConfig.cost(K.POWDER_HOUSE, level):
			assert_true(amount <= room, "poziom %d mieści się" % level)
	return true


func test_goods() -> bool:
	assert_eq(G.POWDER, 35, "proch na końcu towarów")
	assert_true(GoodsConfig.count() >= 36, "co najmniej 36 towarów (od #534 także puklerz żelazny)")
	assert_eq(GoodsConfig.NAMES[G.POWDER], "Proch", "nazwa")
	assert_eq(GoodsConfig.capacity(G.POWDER), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.POWDER), "Prochownia", "proch z Prochowni")
	assert_eq(GoodsConfig.PRODUCER_KINDS[K.POWDER_HOUSE], "powder_house", "Prochownia to wytwórca")
	assert_true(GoodsConfig.PRODUCERS.find("charcoal_burner") < GoodsConfig.PRODUCERS.find("powder_house"),
			"Mielerz przed Prochownią")
	return true


## Przepis między saletrą a granatem (#643): 1 węgiel drzewny i 2 saletry, bez surowców i złota.
func test_recipe() -> bool:
	var i := _recipe()
	assert_eq(i, 44, "przepis za saletrą (34), przed granatem (45)")
	assert_eq(GoodsConfig.RECIPES[i], ["powder_house", 1, 1, {}, {G.CHARCOAL: 1, G.SALTPETRE: 2}, {G.POWDER: 1}, {}], "proch")
	var rates: Array[int] = []
	for level in range(16, 21):
		rates.append(GoodsConfig.cycles_per_hour(i, level))
	assert_eq(rates, [13, 14, 15, 16, 17] as Array[int], "proch na godzinę na IV.1–IV.5")
	return true


func test_missing_input_stops_powder_house() -> bool:
	var g := Goods.new()
	var e := _rich()
	g.advance(HOUR, {"powder_house": [16] as Array[int]}, e)
	assert_eq(g.amounts[G.POWDER], 0, "bez wejść nie ma prochu")
	g.amounts[G.CHARCOAL] = 9
	g.advance(HOUR, {"powder_house": [16] as Array[int]}, e)
	assert_eq([g.amounts[G.POWDER], g.amounts[G.CHARCOAL]], [0, 9], "bez saletry stoi i nie bierze węgla")
	g.amounts[G.SALTPETRE] = 9
	g.advance(HOUR, {"powder_house": [16] as Array[int]}, e)
	assert_eq(g.amounts[G.POWDER], 4, "9 saletry starczy na 4 prochu")
	assert_eq([g.amounts[G.CHARCOAL], g.amounts[G.SALTPETRE]], [5, 1], "1 węgiel i 2 saletry na proch")
	assert_eq(e.amounts[R.STONE], 100000, "kamień nietknięty (#643)")
	assert_eq(e.amounts[R.GOLD], 100000, "złoto nietknięte (ADR 0033)")
	return true


func test_deterministic_production() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		var e := _rich()
		var producers := {"powder_house": [16, 19] as Array[int], "charcoal_burner": [16, 18] as Array[int],
				"saltpetre_works": [16, 18] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		assert_true(g.amounts[G.POWDER] > 0, "cały łańcuch robi proch")
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


func test_save_keeps_goods_and_reads_old_saves() -> bool:
	var g := Goods.new()
	g.amounts[G.POWDER] = 7
	var back := Goods.new()
	back.load_data(g.save_data())
	assert_eq(back.amounts[G.POWDER], 7, "proch w zapisie")
	var old := Goods.new()
	var amounts: Array = []
	for i in 35:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.CHARCOAL], 5, "zapis sprzed #616: towary bez zmian")
	assert_eq(old.amounts[G.POWDER], 0, "zapis sprzed #616: bez prochu")
	return true


func test_panels_and_hakownik_powder() -> bool:
	assert_true(BuildPanel.describe(K.POWDER_HOUSE, 3).contains("Robi: Proch"), "opis: co robi")
	var g := Goods.new()
	g.amounts[G.POWDER] = 6
	assert_true(RecruitPanel.stock_texts(g).has("6 Proch"), "proch w zapasie zbrojowni")
	assert_eq(UnitTypes.goods_cost(U.ARQUEBUSIER), {G.ARQUEBUS: 1, G.BULLET: 15, G.POWDER: 3},
			"Hakownik zużywa 3 prochu (#862)")
	return true


func test_order_needs_tech_and_age_four() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var no_g10: Array[String] = TECHS.duplicate()
	no_g10.erase("G10")
	var grid := _grid(16)
	var cell := _free_cell(grid, K.POWDER_HOUSE)
	assert_eq(q.order_build(grid, e, cell, K.POWDER_HOUSE, T0, _research(no_g10)), BuildQueue.Result.NEEDS_TECH,
			"bez G10 nie")
	var grid3 := _grid(15)
	assert_eq(q.order_build(grid3, e, _free_cell(grid3, K.POWDER_HOUSE), K.POWDER_HOUSE, T0, _research(TECHS)),
			BuildQueue.Result.NEEDS_MANOR, "Dwór w epoce III: nie")
	var before := e.amounts[R.STONE]
	assert_eq(q.order_build(grid, e, cell, K.POWDER_HOUSE, T0, _research(TECHS)), BuildQueue.Result.OK,
			"Dwór w epoce IV i G10: tak")
	assert_eq(q.orders[0].level, 16, "zlecenie od razu na IV.1")
	assert_eq(before - e.amounts[R.STONE], 7440, "koszt IV.1")
	return true


func test_art_each_level_and_state() -> bool:
	var seen := {}
	for level in range(16, 21):
		var img := BuildingArt.make_image(K.POWDER_HOUSE, level, BuildingTypes.State.INTACT)
		assert_true(img.get_used_rect().has_area(), "poziom %d coś rysuje" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.POWDER_HOUSE, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		assert_eq(BuildingTextures.art_level(level, K.POWDER_HOUSE), level, "poziom %d ma własny rysunek w cache" % level)
	assert_eq(seen.size(), 5, "każdy poziom inny")
	for other: int in [K.GUNSMITH, K.CHARCOAL_BURNER, K.ARMORER]:
		assert_true(BuildingArt.make_image(other, 16, BuildingTypes.State.INTACT).get_data()
				!= BuildingArt.make_image(K.POWDER_HOUSE, 16, BuildingTypes.State.INTACT).get_data(),
				"Prochownia nie wygląda jak %s" % BuildingTypes.NAMES[other])
	var again := BuildingArt.make_image(K.POWDER_HOUSE, 18, BuildingTypes.State.CRACKED)
	assert_eq(again.get_data(), BuildingArt.make_image(K.POWDER_HOUSE, 18, BuildingTypes.State.CRACKED).get_data(),
			"rysunek deterministyczny")
	return true


func test_icon_and_tech_links() -> bool:
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona na każdy towar")
	for row: String in PixelIcons.GOODS[G.POWDER]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
	for other: int in [G.CHARCOAL, G.BULLET, G.PITCH, G.IRON]:
		assert_true(PixelIcons.GOODS[G.POWDER] != PixelIcons.GOODS[other], "proch inny niż %s" % GoodsConfig.NAMES[other])
	assert_true(TechLinks.outputs("G10").has(G.POWDER), "G10: Prochownia robi proch")
	assert_true(TechLinks.inputs("G10").has(G.CHARCOAL) and TechLinks.inputs("G10").has(G.SALTPETRE), "G10: Prochownia bierze węgiel i saletrę")
	return true


## Wybuch: palisada tuż obok i jednostki obu stron w kratce wokół Prochowni dostają po 60, a to, co dalej, nic.
func test_explosion_hits_both_sides_once() -> bool:
	assert_eq([BattleConfig.POWDER_BLAST_DAMAGE, BattleConfig.POWDER_BLAST_RADIUS], [60, 1], "60 obrażeń o kratkę")
	var c := _castle()
	var b := Battle.create_squads(c[0], c[1], [[U.MERCENARY, 2]], [[U.MERCENARY, 1]], SPAWN, 616)
	var powder: Battle.Structure = b.structures[c[2]]
	var near: Battle.Structure = b.structures[c[3]]
	var far: Battle.Structure = b.structures[c[4]]
	assert_true(near.max_hp > 60 and far.max_hp > 60, "palisady przeżyją wybuch")
	var att: Array[Battle.Fighter] = []
	var dfd: Battle.Fighter = null
	for f in b.fighters:
		if f.side == SIDE.ATTACKER:
			att.append(f)
		else:
			dfd = f
	assert_eq(att.size(), 2, "dwóch atakujących")
	_put(att[0], powder.rect.position + Vector2i(-1, 0))
	_put(att[1], powder.rect.position + Vector2i(-2, 0))
	_put(dfd, powder.rect.end)
	var hp := UnitTypes.hp(U.MERCENARY)
	powder.hp = 0
	b._destroy(powder)
	assert_true(powder.exploded, "Prochownia wybuchła")
	assert_eq(near.hp, near.max_hp - 60, "palisada obok: 60")
	assert_eq(far.hp, far.max_hp, "palisada o kratkę dalej: nic")
	assert_eq(att[0].hp, hp - 60, "atakujący obok: 60")
	assert_eq(dfd.hp, hp - 60, "obrońca na rogu: 60")
	assert_eq(att[1].hp, hp, "atakujący dalej: nic")
	b._destroy(powder)
	assert_eq(near.hp, near.max_hp - 60, "drugi raz nie wybucha")
	return true


## Łańcuch: druga Prochownia, która padnie od wybuchu, wybucha raz, a pierwsza (już zburzona) nie dostaje nic.
func test_chain_explosion_ends() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var rects: Array[Rect2i] = [Rect2i(0, 0, 2, 2), Rect2i(2, 0, 2, 2), Rect2i(4, 0, 1, 1)]
	var kinds: Array[int] = [K.POWDER_HOUSE, K.POWDER_HOUSE, K.PALISADE]
	var p := _spot(grid, rects, kinds)
	var a := grid.place(Rect2i(p, Vector2i(2, 2)), K.POWDER_HOUSE, 16)
	var bb := grid.place(Rect2i(p + Vector2i(2, 0), Vector2i(2, 2)), K.POWDER_HOUSE, 16)
	var wall := grid.place(Rect2i(p + Vector2i(4, 0), Vector2i.ONE), K.PALISADE, 5)
	assert_true(a != 0 and bb != 0 and wall != 0, "zamek stoi")
	var b := Battle.create_squads(grid, keep, [], [], SPAWN, 1)
	var first: Battle.Structure = b.structures[a]
	var second: Battle.Structure = b.structures[bb]
	var pal: Battle.Structure = b.structures[wall]
	second.hp = 60
	first.hp = 0
	b._destroy(first)
	assert_true(second.hp <= 0 and second.exploded, "druga Prochownia padła i wybuchła")
	assert_eq(pal.hp, pal.max_hp - 60, "palisada tylko przy drugiej dostaje 60")
	assert_eq(first.hp, 0, "pierwsza nie dostaje drugi raz")
	return true


## Ten sam zamek i ten sam wybuch dają tę samą sumę kontrolną; bitwa z Prochownią też.
func test_explosion_deterministic() -> bool:
	var sums: Array[int] = []
	var runs: Array[int] = []
	for attempt in 2:
		var c := _castle()
		var b := Battle.create_squads(c[0], c[1], [[U.MERCENARY, 3]], [[U.SPEARMAN, 2]], SPAWN, 616)
		var powder: Battle.Structure = b.structures[c[2]]
		for f in b.fighters:
			_put(f, powder.rect.position + Vector2i(-1, f.squad))
		powder.hp = 0
		b._destroy(powder)
		sums.append(b.checksum())
		var full := Battle.create_squads(c[0], c[1], [[U.MERCENARY, 6], [U.ARQUEBUSIER, 3]], [[U.SPEARMAN, 3]],
				SPAWN, 616)
		full.run()
		runs.append(full.checksum())
	assert_eq(sums[0], sums[1], "ten sam wybuch, ta sama suma")
	assert_eq(runs[0], runs[1], "ta sama bitwa, ta sama suma")
	return true


func test_server_knows_powder_house_and_goods() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("b.kind in (%d, %d) and b.level between 1 and 15" % [K.GUNSMITH, K.POWDER_HOUSE]),
			"bez poziomów 1–15")
	assert_true(sql.contains("when b.kind in (%d, %d) then 16" % [K.GUNSMITH, K.POWDER_HOUSE]), "bilans i kolejka od 16")
	assert_true(sql.contains("when n.kind in (%d, %d) then 16" % [K.GUNSMITH, K.POWDER_HOUSE]), "czas budowy od 16")
	assert_true(sql.contains("\"%d\": \"G10\"" % K.POWDER_HOUSE), "Prochownia wymaga G10 na serwerze")
	assert_true(sql.contains("\"%d\": [120, 80, 30, 0]" % K.POWDER_HOUSE), "koszt bazowy na serwerze")
	assert_true(sql.contains("\"G10\": [3, [\"A12\"]]"), "G10 w drzewku serwera: epoka IV, wymaga A12")
	assert_true(sql.contains("GOODS_COUNT = 36"), "liczba towarów na serwerze")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35"), "starsze klienty z 22–35 towarami")
	assert_true(sql.contains("v_n constant integer := 36;"), "bilans liczy wszystkie towary")
	assert_true(sql.contains("{\"30\": 1, \"34\": 10, \"35\": 2}"), "Hakownik z prochem na serwerze")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	return true
