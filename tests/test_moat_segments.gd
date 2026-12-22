extends TestCase
## Odcinki Fosy suchej i Fosy wodnej 1/2/3 kratki (#665): te same zasady co odcinki wału i palisady (#371).
## N kratek 1×1 jednym zleceniem, materiały i czas ×N, dopłata w złocie za 2 i 3, ulepszenie całego odcinka,
## jeden rodzaj w odcinku. Każda kratka zostaje osobną fosą, więc bitwa się nie zmienia.

const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const MAIN := preload("res://scripts/main.gd")


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


## Siatka z Dworem 5, żeby odcinek dało się ulepszać.
func _grid_with_manor() -> BuildGrid:
	var grid := _grid()
	for y in grid.terrain.size:
		for x in grid.terrain.size:
			if grid.placement_for(Vector2i(x, y), K.MANOR) != Rect2i():
				grid.place_kind(Vector2i(x, y), K.MANOR, 5)
				return grid
	return grid


## Kratka startowa, od której mieści się odcinek `length` w danej orientacji (szukana spiralnie od środka).
func _free_start(grid: BuildGrid, kind: int, length: int, vertical: bool) -> Vector2i:
	var c := grid.terrain.center() + Vector2i(6, 6)
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if not grid.segment_cells(p, kind, length, vertical).is_empty():
					return p
	return Vector2i(-1, -1)


func test_moats_have_segments() -> bool:
	for kind: int in [K.RAMPART, K.PALISADE, K.DRY_MOAT, K.WATER_MOAT, K.STAKES]:
		assert_true(BuildingTypes.has_segments(kind), "%s ma odcinki" % BuildingTypes.name_of(kind))
	for kind: int in [K.GATE, K.TOWER, K.PLATFORM, K.MOUND, K.ROUND_TOWER]:
		assert_true(not BuildingTypes.has_segments(kind), "%s bez odcinków" % BuildingTypes.name_of(kind))
	return true


func test_moat_segment_cells() -> bool:
	var grid := _grid()
	for kind: int in [K.DRY_MOAT, K.WATER_MOAT]:
		var c := _free_start(grid, kind, 3, false)
		assert_true(c.x >= 0, "jest miejsce na odcinek")
		assert_eq(grid.segment_cells(c, kind, 3, false).size(), 3, "3 kratki poziomo")
		var v := _free_start(grid, kind, 2, true)
		assert_eq(grid.segment_cells(v, kind, 2, true),
				[Rect2i(v, Vector2i.ONE), Rect2i(v + Vector2i(0, 1), Vector2i.ONE)] as Array[Rect2i], "pionowo w dół")
	return true


func test_moat_segment_cost() -> bool:
	var lv := BuildConfig.start_level(K.WATER_MOAT)
	var one := BuildConfig.new_cost(K.WATER_MOAT, lv)
	var three := BuildConfig.new_cost(K.WATER_MOAT, lv, 3)
	for res in [R.WOOD, R.STONE, R.FOOD]:
		assert_eq(three[res], one[res] * 3, "fosa zalewowa: materiały ×3")
	assert_eq(three[R.GOLD], one[R.GOLD] * 3 + BuildConfig.SEGMENT_GOLD[2], "fosa zalewowa: dopłata 3 zł")
	assert_eq(BuildConfig.segment_cost(K.DRY_MOAT, 1, 2), [10, 0, 30, 1] as Array[int], "suchy rów: ×2 + 1 zł")
	return true


func test_order_dry_moat_segment() -> bool:
	var grid := _grid_with_manor()
	var economy := Economy.new(T0)
	var q := BuildQueue.new()
	var c := _free_start(grid, K.DRY_MOAT, 3, true)
	var before := economy.amounts.duplicate()
	assert_eq(q.order_build(grid, economy, c, K.DRY_MOAT, T0, null, 3, true), BuildQueue.Result.OK, "zlecone")
	assert_eq(q.orders.size(), 1, "jedno zlecenie")
	var o := q.orders[0]
	assert_eq(o.extra_ids.size(), 2, "dwie dodatkowe kratki")
	assert_eq(o.duration_ms, 3 * BuildConfig.time_ms(K.DRY_MOAT, 1), "czas ×3")
	assert_eq(economy.amounts[R.GOLD], int(before[R.GOLD]) - 3, "pobrane 3 zł")
	var ids: Array[int] = []
	for i in 3:
		var id := grid.building_at(c + Vector2i(0, i))
		assert_true(id != 0 and grid.kinds[id] == K.DRY_MOAT and grid.levels[id] == 0, "plac budowy %d" % i)
		ids.append(id)
	assert_eq(grid.segment_ids(ids[2]), ids, "kratki w jednym odcinku")
	q.update(T0 + o.duration_ms, grid, economy)
	for id in ids:
		assert_eq(grid.levels[id], 1, "ukończona kratka")
	var now := T0 + o.duration_ms
	assert_eq(q.order_upgrade(grid, economy, ids[1], now), BuildQueue.Result.OK, "ulepszenie całego odcinka")
	assert_eq(q.orders[0].extra_ids.size(), 2, "ulepszenie obejmuje 3 kratki")
	assert_eq(q.orders[0].cost, BuildConfig.segment_cost(K.DRY_MOAT, 2, 3), "koszt 3 kratek bez złota")
	return true


func test_moat_segment_blocked_by_other_kind() -> bool:
	var grid := _grid()
	var economy := Economy.new(T0)
	var q := BuildQueue.new()
	var c := _free_start(grid, K.DRY_MOAT, 3, false)
	grid.place(Rect2i(c + Vector2i(2, 0), Vector2i.ONE), K.RAMPART, 1)
	var before := economy.amounts.duplicate()
	assert_eq(q.order_build(grid, economy, c, K.DRY_MOAT, T0, null, 3, false), BuildQueue.Result.NO_PLACE,
			"wał na trzeciej kratce blokuje cały odcinek")
	assert_eq(economy.amounts, before, "nic nie pobrane")
	return true


func test_moat_segment_save_load() -> bool:
	var grid := _grid()
	var economy := Economy.new(T0)
	var q := BuildQueue.new()
	var c := _free_start(grid, K.DRY_MOAT, 2, false)
	assert_eq(q.order_build(grid, economy, c, K.DRY_MOAT, T0, null, 2, false), BuildQueue.Result.OK, "zlecone")
	var ids := grid.segment_ids(grid.building_at(c))
	assert_eq(ids.size(), 2, "odcinek 2 kratek")
	var grid2 := BuildGrid.new(grid.terrain)
	grid2.load_data(grid.save_data())
	assert_eq(grid2.segment_ids(ids[1]), ids, "odcinek fosy z zapisu")
	# fosa sucha i wodna nie łączą się w jeden odcinek nawet w spreparowanym zapisie
	var other := grid.place(Rect2i(c + Vector2i(2, 0), Vector2i.ONE), K.WATER_MOAT, 0)
	var d := grid.save_data()
	d["segments"] = [[ids[0], ids[1], other]]
	var grid3 := BuildGrid.new(grid.terrain)
	grid3.load_data(d)
	assert_eq(grid3.segment_ids(ids[0]), [ids[0]] as Array[int], "mieszany odcinek pominięty")
	return true


func test_preview_and_hud_for_moat() -> bool:
	var grid := _grid()
	var c := _free_start(grid, K.WATER_MOAT, 3, false)
	var p := BuildPreview.new(c, K.WATER_MOAT, 3, false)
	assert_true(p.is_segment(), "podgląd fosy zalewowej z 3 kratek")
	assert_eq(p.frame(grid), Rect2i(c, Vector2i(3, 1)), "ramka 3×1")
	p.reshape(2, true)
	assert_eq(p.frame(grid), Rect2i(c, Vector2i(1, 2)), "ramka 1×2 po zmianie")
	var hud := Hud.new()
	hud.selected_kind = K.DRY_MOAT
	hud.set_building(true)
	assert_true(hud.shows_segment(), "przyciski odcinka przy fosie")
	hud.segment_length = 3
	assert_eq(hud.build_length(), 3, "wybrane 3 kratki")
	hud.free()
	var msg := MAIN.build_message(K.DRY_MOAT, RulerPerks.Perk.NONE, 3)
	assert_true(msg.contains(Hud.cost_text(BuildConfig.new_cost(K.DRY_MOAT, 1, 3))), "koszt odcinka w komunikacie")
	assert_true(PixelFont.text_width(msg) <= Hud.MESSAGE_MAX_WIDTH, "komunikat mieści się w pasku")
	return true


## Tekst najnowszej migracji z funkcją `private.<name>` albo "".
func _latest_sql(name: String) -> String:
	var files: Array[String] = []
	files.assign(DirAccess.get_files_at("res://supabase/migrations"))
	files.sort()
	files.reverse()
	for f in files:
		if f.ends_with(".sql"):
			var sql := FileAccess.get_file_as_string("res://supabase/migrations/" + f)
			if sql.contains("create or replace function private.%s(" % name):
				return sql
	return ""


## Serwer płaci dodatkowe kratki nowego odcinka od startu rodzaju, jak gra (docs/LEKCJE.md, L22): każdy rodzaj z odcinkami,
## który stoi od wyższego poziomu niż 1, ma go w ostatnim członie `private.build_paid`.
func test_server_pays_extra_cells_from_start_level() -> bool:
	var sql := _latest_sql("build_paid")
	var at := sql.find("cross join lateral unnest(s.extra_ids)")
	assert_true(at >= 0, "człon dodatkowych kratek jest")
	var part := sql.substr(at, sql.find("$$;", at) - at)
	for kind in BuildingTypes.count():
		if BuildingTypes.has_segments(kind) and BuildConfig.start_level(kind) > 1:
			assert_true(part.contains("when %d then %d" % [kind, BuildConfig.start_level(kind)]),
					"%s od poziomu %d" % [BuildingTypes.name_of(kind), BuildConfig.start_level(kind)])
	return true


## Serwer przyjmuje odcinki obu fos (od `*_moat_segments.sql`), Zasieków (od `*_stakes_segments.sql`) i Drogi krytej
## (od `*_covered_way.sql`): najnowsza wersja `private.segment_orders`.
func test_server_knows_moat_segments() -> bool:
	var sql := _latest_sql("segment_orders")
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("b.kind in (%d, %d, %d, %d, %d, %d, %d)" % [K.RAMPART, K.PALISADE, K.DRY_MOAT, K.WATER_MOAT, K.STAKES, K.GLACIS,
			K.COVERED_WAY]),
			"wał, palisada, obie fosy, Zasieki, Stok i Droga kryta")
	var arr := "(array[%s])" % ", ".join(BuildConfig.SEGMENT_GOLD.map(func(g: int) -> String: return str(g)))
	assert_true(sql.contains(arr + "[cardinality(s.extra_ids) + 1]"), "te same dopłaty")
	assert_true(sql.contains("limit %d" % (BuildConfig.SEGMENT_MAX - 1)), "najwyżej 2 dodatkowe kratki")
	return true
