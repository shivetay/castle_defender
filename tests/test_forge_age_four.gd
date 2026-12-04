extends TestCase
## Kuźnia, Płatnerz i Strzałmistrz w epoce IV (#621): od poziomu 16 (IV.1) Kuźnia robi topory żelazne i piki,
## Płatnerz napierśniki, a Strzałmistrz kule. Towary leżą w zbrojowni; zużyją je Drab (#623), Pikinier i Hakownik
## (#622) oraz działa (#626). Serwer zna te same liczby (migracja `*_forge_age_four.sql`).

const R := EconomyConfig.Res
const G := GoodsConfig.Good
const HOUR := 3600 * 1000
const MIGRATION := "res://supabase/migrations/20261204120000_forge_age_four.sql"


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


## Indeks przepisu `producer`, który daje `good` (−1, gdy nie ma).
func _recipe(producer: String, good: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		var row: Array = GoodsConfig.RECIPES[i]
		if row[0] == producer and (row[5] as Dictionary).has(good):
			return i
	return -1


func test_goods() -> bool:
	assert_eq([G.IRON_AXE, G.PIKE, G.BREASTPLATE, G.BULLET], [31, 32, 33, 34], "nowe towary na końcu")
	assert_true(GoodsConfig.count() >= 35, "co najmniej 35 towarów (od #616 także proch)")
	assert_eq(GoodsConfig.NAMES[G.IRON_AXE], "Topór żelazny", "nazwa topora")
	assert_eq(GoodsConfig.NAMES[G.PIKE], "Pika", "nazwa piki")
	assert_eq(GoodsConfig.NAMES[G.BREASTPLATE], "Napierśnik", "nazwa napierśnika")
	assert_eq(GoodsConfig.NAMES[G.BULLET], "Kule", "nazwa kul")
	assert_eq(GoodsConfig.producer_name(G.IRON_AXE), "Kuźnia", "topór z Kuźni")
	assert_eq(GoodsConfig.producer_name(G.PIKE), "Kuźnia", "pika z Kuźni")
	assert_eq(GoodsConfig.producer_name(G.BREASTPLATE), "Płatnerz", "napierśnik od Płatnerza")
	assert_eq(GoodsConfig.producer_name(G.BULLET), "Strzałmistrz", "kule od Strzałmistrza")
	return true


## Nowe przepisy na końcu (ułamki cykli w zapisie są indeksowane pozycją), od poziomu 16, bez złota (ADR 0033).
func test_recipes() -> bool:
	var n := 34  # przepisy z #621 kończą się na 33; od #616 za nimi jest proch
	assert_eq(_recipe("forge", G.IRON_AXE), n - 4, "topór po hakownicy")
	assert_eq(_recipe("forge", G.PIKE), n - 3, "pika")
	assert_eq(_recipe("armorer", G.BREASTPLATE), n - 2, "napierśnik")
	assert_eq(_recipe("fletcher", G.BULLET), n - 1, "kule na końcu")
	assert_eq(GoodsConfig.RECIPES[n - 4], ["forge", 16, 1, {R.WOOD: 1}, {G.IRON: 1}, {G.IRON_AXE: 1}, {}], "topór")
	assert_eq(GoodsConfig.RECIPES[n - 3], ["forge", 16, 1, {R.WOOD: 4}, {G.IRON: 1}, {G.PIKE: 1}, {}], "pika")
	assert_eq(GoodsConfig.RECIPES[n - 2], ["armorer", 16, 1, {}, {G.IRON: 2, G.LEATHER: 1}, {G.BREASTPLATE: 1}, {}],
			"napierśnik")
	assert_eq(GoodsConfig.RECIPES[n - 1], ["fletcher", 16, 3, {R.WOOD: 1}, {G.IRON: 1}, {G.BULLET: 10}, {}], "kule")
	var axes: Array[int] = []
	var bullets: Array[int] = []
	for level in range(15, 21):
		axes.append(GoodsConfig.cycles_per_hour(n - 4, level))
		bullets.append(GoodsConfig.cycles_per_hour(n - 1, level))
	assert_eq(axes, [0, 13, 14, 15, 16, 17] as Array[int], "topory na godzinę: nic w III.5, 13–17 na IV.1–IV.5")
	assert_eq(bullets, [0, 40, 43, 46, 49, 52] as Array[int], "cykle kul na godzinę (po 10 kul)")
	return true


## Pikinier z piką i napierśnikiem wychodzi na 3 żelaza (vault: ciężkie IV 3–5).
func test_pikeman_iron() -> bool:
	var n := 34  # przepisy z #621 kończą się na 33; od #616 za nimi jest proch
	var iron := int((GoodsConfig.RECIPES[n - 3][4] as Dictionary)[G.IRON]) + int((GoodsConfig.RECIPES[n - 2][4] as Dictionary)[G.IRON])
	assert_eq(iron, 3, "pika + napierśnik = 3 żelaza")
	return true


## Budynek epoki III (poziom 15) nie robi nowych towarów, choć ma żelazo.
func test_age_three_makes_nothing_new() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 500
	g.amounts[G.LEATHER] = 500
	g.amounts[G.FEATHER] = 500
	g.amounts[G.BONE] = 500
	g.advance(HOUR, {"forge": [15] as Array[int], "armorer": [15] as Array[int], "fletcher": [15] as Array[int]}, _rich())
	for good: int in [G.IRON_AXE, G.PIKE, G.BREASTPLATE, G.BULLET]:
		assert_eq(g.amounts[good], 0, "%s nie w epoce III" % GoodsConfig.NAMES[good])
	assert_true(g.amounts[G.SWORD] > 0, "miecze dalej powstają")
	return true


func test_age_four_production() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 1000
	g.amounts[G.LEATHER] = 500
	var e := _rich()
	g.advance(HOUR, {"forge": [16] as Array[int], "armorer": [16] as Array[int], "fletcher": [16] as Array[int]}, e)
	assert_eq(g.amounts[G.IRON_AXE], 13, "13 toporów na IV.1")
	assert_eq(g.amounts[G.PIKE], 13, "13 pik na IV.1")
	assert_eq(g.amounts[G.BREASTPLATE], 13, "13 napierśników na IV.1")
	assert_eq(g.amounts[G.BULLET], 400, "40 cykli po 10 kul na IV.1")
	assert_eq(e.amounts[R.GOLD], 100000, "złoto nietknięte (ADR 0033)")
	return true


## Bez żelaza nowe przepisy stoją i nie biorą drewna ani skóry.
func test_no_iron_stops() -> bool:
	var g := Goods.new()
	g.amounts[G.LEATHER] = 50
	var e := _rich()
	g.advance(HOUR, {"forge": [20] as Array[int], "armorer": [20] as Array[int], "fletcher": [20] as Array[int]}, e)
	for good: int in [G.IRON_AXE, G.PIKE, G.BREASTPLATE, G.BULLET]:
		assert_eq(g.amounts[good], 0, "%s bez żelaza nie powstaje" % GoodsConfig.NAMES[good])
	assert_eq(g.amounts[G.LEATHER], 50, "skóra nietknięta")
	return true


## Przy braku żelaza nowe przepisy biorą je ostatnie (kolejność RECIPES, #508).
func test_new_recipes_take_iron_last() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 20
	var e := _rich()
	g.advance(HOUR, {"forge": [16] as Array[int]}, e)
	assert_eq(g.amounts[G.SWORD] + g.amounts[G.HALBERD], 20, "miecze i halabardy biorą żelazo pierwsze")
	assert_eq(g.amounts[G.IRON_AXE] + g.amounts[G.PIKE], 0, "na topory i piki nie zostaje")
	return true


func test_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		g.amounts[G.IRON] = 300
		g.amounts[G.LEATHER] = 80
		var e := _rich()
		var producers := {"forge": [16, 19] as Array[int], "armorer": [17] as Array[int], "fletcher": [20] as Array[int],
				"ore_mine": [16] as Array[int], "charcoal_burner": [16] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


func test_save_reads_old_saves() -> bool:
	var g := Goods.new()
	g.amounts[G.PIKE] = 4
	g.amounts[G.BULLET] = 70
	var back := Goods.new()
	back.load_data(g.save_data())
	assert_eq(back.amounts[G.PIKE], 4, "piki w zapisie")
	assert_eq(back.amounts[G.BULLET], 70, "kule w zapisie")
	var amounts: Array = []
	for i in 31:
		amounts.append(5)
	var old := Goods.new()
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.ARQUEBUS], 5, "zapis sprzed #621: hakownice bez zmian")
	assert_eq(old.amounts[G.BULLET], 0, "zapis sprzed #621: bez kul")
	return true


func test_panels() -> bool:
	assert_true(BuildPanel.describe(BuildingTypes.Kind.FORGE).contains("Topór żelazny (poz. IV.1), Pika (poz. IV.1)"),
			"Kuźnia: nowe towary z poziomem")
	assert_true(BuildPanel.describe(BuildingTypes.Kind.ARMORER).contains("Napierśnik (poz. IV.1)"), "Płatnerz")
	assert_true(BuildPanel.describe(BuildingTypes.Kind.FLETCHER).contains("Kule (poz. IV.1)"), "Strzałmistrz")
	var g := Goods.new()
	g.amounts[G.IRON_AXE] = 2
	g.amounts[G.PIKE] = 3
	g.amounts[G.BREASTPLATE] = 1
	g.amounts[G.BULLET] = 40
	var texts := RecruitPanel.stock_texts(g)
	for text: String in ["2 Topór żelazny", "3 Pika", "1 Napierśnik", "40 Kule"]:
		assert_true(texts.has(text), "%s w zapasie zbrojowni" % text)
	return true


func test_icons() -> bool:
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona na każdy towar")
	var seen := {}
	for good in GoodsConfig.count():
		seen[str(PixelIcons.GOODS[good])] = true
	assert_eq(seen.size(), GoodsConfig.count(), "każda ikona towaru inna")
	return true


func test_server_knows_goods() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("IRON_AXE = %d, PIKE = %d, BREASTPLATE = %d, BULLET = %d" % [G.IRON_AXE, G.PIKE,
			G.BREASTPLATE, G.BULLET]), "towary")
	# 35 towarów w tej migracji; od #616 (proch) najnowsze tabele są w *_powder_house.sql
	assert_true(sql.contains("GOODS_COUNT = 35"), "liczba towarów na serwerze")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31"), "starsze klienty z 22–31 towarami przechodzą")
	assert_true(sql.contains("v_n constant integer := 35;"), "bilans liczy wszystkie towary")
	return true
