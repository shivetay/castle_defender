extends TestCase
## Saletrzarnia (#643, ADR 0183): wytwórca epoki IV po G10 Saletra. Robi saletrę z 2 żywności i 1 drewna, od razu od
## poziomu 16, z własnym rysunkiem na IV.1–IV.5. Saletra to towar zbrojowni, z którego Prochownia robi proch
## (krok 2). Serwer zna te same liczby (migracje `*_saltpetre_works.sql` i `*_powder_from_saltpetre.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20270501130000_saltpetre_works.sql"
const PGTAP := "res://supabase/tests/database/saltpetre_works_test.sql"


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


func _grid(manor: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, manor)
	return grid


func _free_cell(grid: BuildGrid) -> Vector2i:
	return grid.spot_near(grid.terrain.center(), K.SALTPETRE_WORKS, 30).position


func _recipe(producer: String) -> int:
	for i in GoodsConfig.RECIPES.size():
		if GoodsConfig.RECIPES[i][0] == producer:
			return i
	return -1


func test_building() -> bool:
	assert_eq(K.SALTPETRE_WORKS, 62, "rodzaj 62 na końcu (stare zapisy bez zmian), jak na serwerze")
	assert_eq(BuildingTypes.NAMES[K.SALTPETRE_WORKS], "Saletrzarnia", "nazwa")
	assert_eq(BuildingTypes.size_of(K.SALTPETRE_WORKS), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.SALTPETRE_WORKS), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_eq(BuildConfig.start_level(K.SALTPETRE_WORKS), Ages.total_level(3, 1), "od poziomu 1 epoki IV")
	assert_eq(BuildConfig.required_tech(K.SALTPETRE_WORKS), "G10", "po G10, jak Prochownia")
	assert_eq(BuildConfig.cost(K.SALTPETRE_WORKS, 16), [9300, 5580, 2790, 0] as Array[int], "koszt IV.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.SALTPETRE_WORKS], 45, "czas poziomu bazowego")
	assert_eq(BuildConfig.COUNT_LIMITS[K.SALTPETRE_WORKS], BuildConfig.CRAFT_LIMIT, "limit jak inni wytwórcy")
	assert_true(not BuildingTypes.is_wooden_at(K.SALTPETRE_WORKS, 16), "z kamienia")
	assert_true(not BattleConfig.POWDER_BLAST_KINDS.has(K.SALTPETRE_WORKS), "nie wybucha")
	for level in range(16, Ages.MAX_TOTAL_LEVEL + 1):
		var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
		for amount: int in BuildConfig.cost(K.SALTPETRE_WORKS, level):
			assert_true(amount <= room, "poziom %d mieści się w jednym Magazynie" % level)
	return true


func test_order_needs_tech_and_age_four() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var done := Research.new()
	done.done["G10"] = true
	var grid := _grid(16)
	var cell := _free_cell(grid)
	assert_eq(q.order_build(grid, e, cell, K.SALTPETRE_WORKS, T0, Research.new()), BuildQueue.Result.NEEDS_TECH, "bez G10 nie")
	var older := _grid(15)
	assert_eq(q.order_build(older, e, _free_cell(older), K.SALTPETRE_WORKS, T0, done), BuildQueue.Result.NEEDS_MANOR,
			"Dwór w epoce III: nie")
	assert_eq(q.order_build(grid, e, cell, K.SALTPETRE_WORKS, T0, done), BuildQueue.Result.OK, "Dwór w epoce IV i G10: tak")
	assert_eq(q.orders[0].level, 16, "zlecenie od razu na IV.1")
	assert_eq([100000 - e.amounts[R.WOOD], 100000 - e.amounts[R.STONE], 100000 - e.amounts[R.FOOD]], [9300, 5580, 2790], "koszt IV.1")
	return true


func test_good_and_recipe() -> bool:
	assert_eq([G.SALTPETRE, GoodsConfig.count()], [46, 49], "saletra za granatem, przed pistoletem (#965) i bębnem (#1091)")
	assert_eq(GoodsConfig.NAMES[G.SALTPETRE], "Saletra", "nazwa")
	assert_eq(GoodsConfig.capacity(G.SALTPETRE), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.SALTPETRE), "Saletrzarnia", "z Saletrzarni")
	var i := _recipe("saltpetre_works")
	assert_eq([i, GoodsConfig.RECIPES.size()], [34, 48], "przepis przed prochem (44) i granatem (45); od #1091 48 przepisów z bębnem")
	assert_eq(GoodsConfig.RECIPES[i], ["saltpetre_works", 1, 2, {R.FOOD: 2, R.WOOD: 1}, {}, {G.SALTPETRE: 1}, {}], "saletra")
	var rates: Array[int] = []
	for level in range(16, 21):
		rates.append(GoodsConfig.cycles_per_hour(i, level))
	assert_eq(rates, [27, 29, 31, 33, 35] as Array[int], "saletra na godzinę na IV.1–IV.5")
	return true


## Godzina na IV.1 to 27 saletry; bez żywności budynek stoi. Ten sam stan daje ten sam wynik.
func test_production() -> bool:
	var runs: Array = []
	for attempt in 2:
		var g := Goods.new()
		var e := _rich()
		g.advance(HOUR, {"saltpetre_works": [16] as Array[int]}, e)
		assert_eq(g.amounts[G.SALTPETRE], 27, "27 saletry")
		assert_eq([100000 - e.amounts[R.FOOD], 100000 - e.amounts[R.WOOD]], [54, 27], "2 żywności i 1 drewna na saletrę")
		assert_eq([e.amounts[R.STONE], e.amounts[R.GOLD]], [100000, 100000], "kamień i złoto nietknięte")
		runs.append(g.save_data())
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	var hungry := _rich()
	hungry.amounts[R.FOOD] = 1
	var empty := Goods.new()
	empty.advance(HOUR, {"saltpetre_works": [16] as Array[int]}, hungry)
	assert_eq([empty.amounts[G.SALTPETRE], hungry.amounts[R.WOOD]], [0, 100000], "bez żywności stoi i nie bierze drewna")
	return true


## Zapis sprzed #643 (46 towarów) wczytuje się z zerem saletry.
func test_old_save_without_saltpetre() -> bool:
	var old := Goods.new()
	var amounts: Array = []
	for i in 46:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq([old.amounts[G.GRENADE], old.amounts[G.SALTPETRE]], [5, 0], "stare towary bez zmian, saletra 0")
	return true


func test_art_each_level_and_state() -> bool:
	var seen := {}
	for level in range(16, 21):
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.SALTPETRE_WORKS, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		seen[BuildingArt.make_image(K.SALTPETRE_WORKS, level, BuildingTypes.State.INTACT).get_data()] = true
		assert_eq(BuildingTextures.art_level(level, K.SALTPETRE_WORKS), level, "poziom %d ma własny rysunek w cache" % level)
	assert_eq(seen.size(), 5, "każdy poziom inny i deterministyczny")
	for other: int in [K.GUNSMITH, K.POWDER_HOUSE, K.CHARCOAL_BURNER]:
		assert_true(not seen.has(BuildingArt.make_image(other, 16, BuildingTypes.State.INTACT).get_data()),
				"nie wygląda jak %s" % BuildingTypes.NAMES[other])
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona na każdy towar")
	assert_eq(PixelIcons.GOODS.count(PixelIcons.GOODS[G.SALTPETRE]), 1, "saletra ma własną ikonę")
	for row: String in PixelIcons.GOODS[G.SALTPETRE]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
	return true


## Gracz widzi zapas saletry i wie, że proch jej potrzebuje.
func test_panels_and_wiki() -> bool:
	var g := Goods.new()
	g.amounts[G.SALTPETRE] = 6
	assert_true(RecruitPanel.stock_texts(g).has("6 Saletra"), "saletra w zapasie zbrojowni")
	assert_true(BuildPanel.describe(K.SALTPETRE_WORKS, 3).contains("Robi: Saletra"), "opis: co robi")
	assert_true(BuildPanel.DESCRIPTIONS[K.SALTPETRE_WORKS].contains("na proch"), "opis mówi, do czego jest")
	assert_true(WikiText.building_body(K.SALTPETRE_WORKS).has(WikiText.SALTPETRE_TEXT), "Wiki: hasło budynku")
	assert_true(WikiText.building_body(K.POWDER_HOUSE).has(WikiText.SALTPETRE_TEXT), "Wiki: hasło Prochowni")
	for good: int in [G.SALTPETRE, G.POWDER]:
		assert_true(WikiText.good_entries()[good].body.has(WikiText.SALTPETRE_TEXT), "Wiki: hasło towaru %d" % good)
	assert_true(TechLinks.outputs("G10").has(G.SALTPETRE) and TechLinks.outputs("G10").has(G.POWDER), "G10: proch i saletra")
	return true


## Zapis z dawną kolejnością przepisów (proch 34, granat 44, saletra 45): ułamki i wagi idą za swoim przepisem, reszta zostaje.
## Nowy zapis wczytuje się bez przenoszenia.
func test_old_recipe_order_moves_progress_and_focus() -> bool:
	var progress: Array = []
	var focus: Array = []
	for i in 46:
		progress.append(1000 + i)
		focus.append(2)
	focus[34] = 4
	focus[44] = 1
	focus[45] = 3
	var g := Goods.new()
	g.load_data({"amounts": [], "progress": progress, "focus": focus, "last_update_ms": 0})
	var saved := g.save_data()
	assert_eq([saved["progress"][34], saved["progress"][44], saved["progress"][45]], [1045, 1034, 1044], "ułamki: saletra, proch, granat")
	assert_eq([g.focus[34], g.focus[44], g.focus[45]], [3, 4, 1], "wagi: saletra, proch, granat")
	for i in 46:
		if not GoodsConfig.OLD_RECIPE_SLOTS.has(i):
			assert_eq(saved["progress"][i], 1000 + i, "przepis %d bez zmian" % i)
	var again := Goods.new()
	again.load_data(saved)
	assert_eq(again.save_data(), saved, "nowy zapis bez przenoszenia")
	# zapis sprzed #643 (36 przepisów): proch na swoje miejsce, saletra i granat od zera
	var short := Goods.new()
	short.load_data({"amounts": [], "progress": progress.slice(0, 36), "focus": focus.slice(0, 36), "last_update_ms": 0})
	var moved := short.save_data()
	assert_eq([moved["progress"][34], moved["progress"][44], moved["progress"][45]], [0, 1034, 0], "krótszy zapis: ułamki")
	assert_eq([short.focus[34], short.focus[44], short.focus[45]], [2, 4, 2], "krótszy zapis: wagi")
	return true


## Tabele porównują testy zgodności (sanity, economy_growth, goods_consumption, building_limit); tu zostają starty
## poziomów, starszy klient i brak uprawnień klienta.
func test_server_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var kinds := "(%d, %d, %d)" % [K.GUNSMITH, K.POWDER_HOUSE, K.SALTPETRE_WORKS]
	assert_true(sql.contains("b.kind in %s and b.level between 1 and 15" % kinds), "bez poziomów 1–15")
	assert_eq(sql.count("kind in %s then 16" % kinds), 5, "czas, bilans i kolejka od 16")
	assert_true(not sql.contains("kind in (43, 44) "), "żadne miejsce bez Saletrzarni")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42, 44, 46"), "starsze klienty")
	assert_eq(sql.count("create or replace function"), sql.count("revoke all on function"), "każda funkcja bez dostępu klienta")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP są")
	return true
