extends TestCase
## Generator terenu: determinizm, rzeka, ścieżki z mostem i renderowanie tylko z palety.

const SEEDS: Array[int] = [1, 2, 3, 7, 42, 1337, 9001, 123456]


func test_same_seed_same_terrain() -> bool:
	var a := TerrainMap.generate(1337)
	var b := TerrainMap.generate(1337)
	assert_eq(a.tiles, b.tiles, "kratki z seedem 1337")
	assert_eq(a.heights, b.heights, "wysokości z seedem 1337")
	var c := TerrainMap.generate(1338)
	assert_true(a.tiles != c.tiles or a.heights != c.heights, "inny seed daje inny teren")
	return true


func test_map_size() -> bool:
	var map := TerrainMap.generate(5)
	assert_eq(map.size, 72, "rozmiar mapy: teren zamku 64 i pas 4 kratek (#1364)")
	assert_eq(map.tiles.size(), 72 * 72, "liczba kratek")
	assert_eq(map.core_rect(), Rect2i(4, 4, 64, 64), "teren zamku")
	return true


func test_every_seed_has_river_paths_and_bridge() -> bool:
	for s in SEEDS:
		var map := TerrainMap.generate(s)
		var counts := {}
		for t in map.tiles:
			counts[t] = int(counts.get(t, 0)) + 1
		assert_true(int(counts.get(TerrainMap.Tile.WATER, 0)) >= 64, "seed %d: rzeka" % s)
		assert_true(int(counts.get(TerrainMap.Tile.PATH, 0)) >= 40, "seed %d: ścieżki" % s)
		assert_true(int(counts.get(TerrainMap.Tile.BRIDGE, 0)) >= 1, "seed %d: most" % s)
	return true


func test_hill_top_is_buildable_and_high() -> bool:
	for s in SEEDS:
		var map := TerrainMap.generate(s)
		assert_true(map.is_buildable(map.center()), "seed %d: środek wzgórza to trawa" % s)
		assert_true(map.get_height(map.center()) >= 2, "seed %d: środek jest wysoko" % s)
		var levels := {}
		for h in map.heights:
			levels[h] = true
		assert_true(levels.size() >= 3, "seed %d: co najmniej 3 odcienie trawy" % s)
	return true


func test_paths_connect_hill_with_map_edges() -> bool:
	for s in SEEDS:
		var map := TerrainMap.generate(s)
		var start := map.center() + Vector2i(0, 4)
		var seen := {start: true}
		var queue: Array[Vector2i] = [start]
		var edges := {}
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			if c.y == map.size - 1:
				edges["S"] = true
			if c.x == 0 or c.x == map.size - 1:
				edges["WE"] = true
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var n := c + d
				if map.in_bounds(n) and not seen.has(n) and _is_road(map, n):
					seen[n] = true
					queue.append(n)
				# odnoga do rzeki zaczyna się 4 kratki od środka; łączy je środek wzgórza
				elif map.in_bounds(n) and not seen.has(n) and n.distance_squared_to(map.center()) <= 16:
					seen[n] = true
					queue.append(n)
		assert_true(edges.has("S"), "seed %d: ścieżka do południowej krawędzi" % s)
		assert_true(edges.has("WE"), "seed %d: ścieżka przez most do bocznej krawędzi" % s)
	return true


## Podłoże (#667, ADR 0068): ten sam seed daje te same piksele, każdy piksel jest pełny (brzegi bez
## dziur) i pochodzi z ramp podłoża Palette.TERRAIN albo z kamienia i drewna budynków (kamyki, most).
func test_render_is_deterministic_and_uses_palette() -> bool:
	var map := TerrainMap.generate(42)
	var a := TerrainRenderer.render(map)
	var b := TerrainRenderer.render(TerrainMap.generate(42))
	assert_eq(a.get_size(), Vector2i(576, 576), "rozmiar obrazu")
	assert_eq(a.get_data(), b.get_data(), "ten sam seed, te same piksele")
	var allowed := {}
	var sources: Array[Color] = []
	sources.append_array(Palette.TERRAIN)
	sources.append_array(Palette.TIMBER)
	sources.append_array(Palette.MASONRY)
	sources.append(Palette.BUILDING_OUTLINE)
	for col: Color in sources:
		allowed[col.to_rgba32()] = true
	var outside := 0
	var holes := 0
	for y in a.get_height():
		for x in a.get_width():
			var col := a.get_pixel(x, y)
			if col.a < 1.0:
				holes += 1
			elif not allowed.has(col.to_rgba32()):
				outside += 1
	assert_eq(holes, 0, "przezroczyste piksele (dziury na brzegach)")
	assert_eq(outside, 0, "piksele spoza palety podłoża")
	assert_true(not TerrainRenderer.render(TerrainMap.generate(43)).get_data() == a.get_data(), "inny seed, inny obraz")
	return true


## Środek kratki ma kolor ze swojej rampy: trawa z TERRAIN_GRASS (ozdoby mogą dodać kamień albo
## kwiatek), ścieżka z TERRAIN_PATH albo kamyk, woda z TERRAIN_WATER, most z TIMBER.
func test_cell_centres_use_their_ramp() -> bool:
	var map := TerrainMap.generate(1337)
	var img := TerrainRenderer.render(map)
	var ramps := {
		TerrainMap.Tile.GRASS: _colors([Palette.TERRAIN_GRASS, Palette.TERRAIN_PATH, Palette.TERRAIN_FLOWER,
				Palette.MASONRY, [Palette.BUILDING_OUTLINE]]),
		TerrainMap.Tile.PATH: _colors([Palette.TERRAIN_PATH, Palette.MASONRY]),
		TerrainMap.Tile.WATER: _colors([Palette.TERRAIN_WATER]),
		TerrainMap.Tile.BRIDGE: _colors([Palette.TIMBER]),
	}
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			var ramp: Array = ramps[map.get_tile(c)]
			var col := img.get_pixelv(c * TerrainMap.CELL + Vector2i(4, 4))
			assert_true(ramp.has(col), "kratka %s (%d): kolor %s spoza rampy" % [c, map.get_tile(c), col.to_html()])
	return true


## Siatka budowy (#667): krzyżyki tylko na rogach kratek (róg i po 1 px w bok), tylko na trawie,
## na każdym rogu kratki trawy, półprzezroczyste i z tego samego seeda te same.
func test_build_grid_only_on_grass_corners() -> bool:
	var map := TerrainMap.generate(42)
	var grid := TerrainRenderer.build_grid(map)
	assert_eq(grid.get_size(), Vector2i(576, 576), "siatka wielkości mapy")
	assert_eq(grid.get_data(), TerrainRenderer.build_grid(TerrainMap.generate(42)).get_data(), "deterministyczna")
	var cell := TerrainMap.CELL
	var marks := 0
	for y in grid.get_height():
		for x in grid.get_width():
			var col := grid.get_pixel(x, y)
			var c := Vector2i(x / cell, y / cell)
			var on_cross := TerrainRenderer.is_grid_pixel(x % cell, y % cell)
			if col.a == 1.0 and Rect2i(map.core_rect().position * cell, map.core_rect().size * cell).grow(1).has_point(Vector2i(x, y)):
				continue  # linia granicy zabudowy (#1364, test_map_strip)
			if not map.in_core(c):
				assert_eq(col.a, 0.0, "pas bez siatki: %d,%d" % [x, y])
				continue
			if col.a == 0.0:
				assert_true(not on_cross or map.get_tile(c) != TerrainMap.Tile.GRASS,
						"brak krzyżyka na trawie w %d,%d" % [x, y])
				continue
			marks += 1
			assert_true(on_cross, "piksel siatki poza rogiem kratki: %d,%d" % [x, y])
			assert_eq(map.get_tile(c), TerrainMap.Tile.GRASS, "piksel siatki poza trawą: %d,%d" % [x, y])
			assert_true(col.a < 1.0, "siatka półprzezroczysta")
	assert_true(marks > 0, "siatka ma krzyżyki")
	# krzyżyk: róg i po 1 px w każdą stronę, czyli 5 pikseli na róg kratki wewnątrz mapy
	assert_eq(TerrainRenderer.is_grid_pixel(0, 0), true, "róg")
	assert_eq(TerrainRenderer.is_grid_pixel(1, 0) and TerrainRenderer.is_grid_pixel(cell - 1, 0), true, "ramię poziome")
	assert_eq(TerrainRenderer.is_grid_pixel(0, 1) and TerrainRenderer.is_grid_pixel(0, cell - 1), true, "ramię pionowe")
	assert_eq(TerrainRenderer.is_grid_pixel(2, 0) or TerrainRenderer.is_grid_pixel(1, 1), false, "nic poza krzyżykiem")
	return true


## Siatkę widać tylko w trybie budowy; bitwa i nakładka (plan, badania) ją chowają.
func test_build_grid_only_in_build_mode() -> bool:
	assert_true(Hud.build_grid_visible(true, false, false), "tryb budowy")
	assert_true(not Hud.build_grid_visible(false, false, false), "zwykły widok zamku")
	assert_true(not Hud.build_grid_visible(true, true, false), "bitwa")
	assert_true(not Hud.build_grid_visible(true, false, true), "nakładka")
	return true


func _rgba(cols: Array) -> Dictionary:
	var out := {}
	for c: Color in cols:
		out[c.to_rgba32()] = true
	return out


func _colors(parts: Array) -> Array:
	var out := []
	for part: Array in parts:
		out.append_array(part)
	return out


func _is_road(map: TerrainMap, c: Vector2i) -> bool:
	var t := map.get_tile(c)
	return t == TerrainMap.Tile.PATH or t == TerrainMap.Tile.BRIDGE


## Ozdoby (#150) zależą tylko od seeda, stoją wyłącznie na trawie otoczonej trawą i jest ich
## rozsądnie dużo: kilka do kilkunastu procent kratek.
func test_decor_is_seeded_and_only_on_open_grass() -> bool:
	var map := TerrainMap.generate(42)
	var again := TerrainMap.generate(42)
	var count := 0
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			var d := TerrainRenderer.decor_at(map, c)
			assert_eq(d, TerrainRenderer.decor_at(again, c), "ten sam seed, ta sama ozdoba")
			if d == TerrainRenderer.Decor.NONE:
				continue
			count += 1 if map.in_core(c) else 0  # pas jest gęściej porośnięty (#1364)
			assert_eq(map.get_tile(c), TerrainMap.Tile.GRASS, "ozdoba na trawie")
			for n: Vector2i in [c + Vector2i.UP, c + Vector2i.DOWN, c + Vector2i.LEFT, c + Vector2i.RIGHT]:
				if map.in_bounds(n):
					assert_eq(map.get_tile(n), TerrainMap.Tile.GRASS, "nie przy ścieżce ani wodzie")
	var cells := TerrainMap.CORE_SIZE * TerrainMap.CORE_SIZE
	assert_true(count > cells / 20 and count < cells / 4, "ozdób: %d z %d kratek" % [count, cells])
	return true


## Obrys i cień budynków (#150): obrys w kolorze cienia z palety, cień to sylwetka przesunięta
## w prawo w dół, półprzezroczysta, a umocnienia i brama nie mają obrysu (łączą się z murem).
func test_outline_and_shadow() -> bool:
	var K := BuildingTypes.Kind
	var img := BuildingArt.make_image(K.BARRACKS, 2, 0)
	var top := BuildingArt._column_top(img, img.get_width() / 2)
	# budynki epoki I mają chłodny obrys budynków (#667, ADR 0067)
	assert_eq(img.get_pixel(img.get_width() / 2, top), Palette.BUILDING_OUTLINE, "górny piksel sylwetki to obrys")
	assert_true(not BuildingArt.has_outline(K.PALISADE) and not BuildingArt.has_outline(K.GATE), "mury bez obrysu")
	var off := BuildingArt.shadow_offset(K.BARRACKS)
	var sh := BuildingArt.shadow_image(img, off)
	assert_eq(sh.get_size(), img.get_size() + off, "cień większy o przesunięcie")
	# najniższy pełny piksel sylwetki, licząc od prawego dolnego rogu
	var y := img.get_height() - 1
	var x := -1
	while x < 0:
		x = img.get_width() - 1
		while x >= 0 and img.get_pixel(x, y).a < 1.0:
			x -= 1
		if x < 0:
			y -= 1
	var p := sh.get_pixel(x + off.x, y + off.y)
	assert_true(p.a > 0.0 and p.a < 1.0, "cień półprzezroczysty")
	assert_eq(Color(p, 1.0), Color(Palette.SHADOW, 1.0), "cień w kolorze cienia z palety")
	return true


## Błyski na wodzie (#150, review #191): kratki wody w kubełkach po fazie, każda dokładnie raz,
## więc w tyknięciu rysują się tylko 3 kubełki zamiast całej rzeki.
func test_glint_buckets_cover_water_once() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(42))
	var view := AmbientView.new()
	view.setup(grid, BuildingTextures.new())
	var water := 0
	for y in grid.terrain.size:
		for x in grid.terrain.size:
			if grid.terrain.get_tile(Vector2i(x, y)) == TerrainMap.Tile.WATER:
				water += 1
	var seen := 0
	for i in AmbientView.GLINT_CYCLE:
		for g: Vector3i in view._glints[i]:
			assert_eq(g.z % AmbientView.GLINT_CYCLE, i, "kratka w swoim kubełku")
			seen += 1
	assert_eq(seen, water, "każda kratka wody raz")
	view.free()
	return true


## Droga z epoką zamku (#667): nawierzchnia ścieżki zależy od epoki, a trawa (poza kratkami przy drodze,
## gdzie wklęsły narożnik bierze wypełnienie drogi) i woda są w każdej epoce identyczne.
func test_road_surface_follows_age() -> bool:
	var map := TerrainMap.generate(1337)
	var imgs: Array[Image] = []
	for age in Ages.COUNT:
		imgs.append(TerrainRenderer.render(map, age))
	assert_eq(imgs[0].get_data(), TerrainRenderer.render(map).get_data(), "bez epoki rysuje epokę I")
	for age in range(1, Ages.COUNT):
		var path_diff := 0
		var same_diff := 0
		for y in map.size:
			for x in map.size:
				var c := Vector2i(x, y)
				var t := map.get_tile(c)
				var rect := Rect2i(c * TerrainMap.CELL, Vector2i.ONE * TerrainMap.CELL)
				var a := imgs[0].get_region(rect).get_data()
				var b := imgs[age].get_region(rect).get_data()
				if t == TerrainMap.Tile.PATH and a != b:
					path_diff += 1
				elif (t == TerrainMap.Tile.WATER or (t == TerrainMap.Tile.GRASS and not _next_to_road(map, c))) and a != b:
					same_diff += 1
		assert_true(path_diff > 40, "epoka %d: kratki drogi inne niż w epoce I (%d)" % [age + 1, path_diff])
		assert_eq(same_diff, 0, "epoka %d: trawa i woda bez zmian" % [age + 1])
	assert_true(imgs[2].get_data() != imgs[3].get_data(), "bruk i płyty to różne nawierzchnie")
	return true


## Ta sama mapa i epoka dają te same piksele, każdy pełny i z palety: podłoże Palette.TERRAIN (z nawierzchniami
## dróg), kamień i drewno budynków. Środek kratki drogi ma kolor z rampy swojej epoki.
func test_road_render_per_age_is_deterministic_and_from_palette() -> bool:
	var map := TerrainMap.generate(42)
	var allowed := {}
	var sources: Array[Color] = []
	sources.append_array(Palette.TERRAIN)
	sources.append_array(Palette.TIMBER)
	sources.append_array(Palette.MASONRY)
	sources.append(Palette.BUILDING_OUTLINE)
	for col: Color in sources:
		allowed[col.to_rgba32()] = true
	var ramps: Array = [_colors([Palette.TERRAIN_PATH, Palette.MASONRY]),
			_colors([Palette.TERRAIN_GRAVEL]),
			_colors([Palette.TERRAIN_COBBLE, Palette.TERRAIN_PATH]),
			_colors([Palette.TERRAIN_SLAB, Palette.TERRAIN_PATH])]
	for age in range(1, Ages.COUNT):
		var a := TerrainRenderer.render(map, age)
		assert_eq(a.get_data(), TerrainRenderer.render(TerrainMap.generate(42), age).get_data(), "epoka %d: ten sam obraz" % [age + 1])
		var outside := 0
		for y in a.get_height():
			for x in a.get_width():
				var col := a.get_pixel(x, y)
				if col.a < 1.0 or not allowed.has(col.to_rgba32()):
					outside += 1
		assert_eq(outside, 0, "epoka %d: piksele spoza palety albo dziury" % [age + 1])
		# epoka V (#956) ma płyty jak epoka IV, dopóki nie dostanie własnej drogi
		var ramp: Array = ramps[mini(age, ramps.size() - 1)]
		for y in map.size:
			for x in map.size:
				var c := Vector2i(x, y)
				if map.get_tile(c) != TerrainMap.Tile.PATH:
					continue
				var col := a.get_pixelv(c * TerrainMap.CELL + Vector2i(4, 4))
				assert_true(ramp.has(col), "epoka %d, kratka %s: kolor %s spoza rampy" % [age + 1, c, col.to_html()])
	return true


## Most: epoki I–II z desek (TIMBER), III–IV kamienny z balustradą (kamień budynków i płyty).
func test_bridge_turns_to_stone_in_age_iii() -> bool:
	var map := TerrainMap.generate(7)
	var bridge := Vector2i(-1, -1)
	for i in map.tiles.size():
		if map.tiles[i] == TerrainMap.Tile.BRIDGE:
			bridge = Vector2i(i % map.size, i / map.size)
			break
	var rect := Rect2i(bridge * TerrainMap.CELL, Vector2i.ONE * TerrainMap.CELL)
	var wood := TerrainRenderer.render(map, 0).get_region(rect)
	assert_eq(TerrainRenderer.render(map, 1).get_region(rect).get_data(), wood.get_data(), "epoka II: ten sam drewniany most")
	var stone_cols := _colors([Palette.MASONRY, Palette.TERRAIN_SLAB, Palette.TERRAIN_PATH])
	for age in [2, 3]:
		var stone := TerrainRenderer.render(map, age).get_region(rect)
		assert_true(stone.get_data() != wood.get_data(), "epoka %d: most inny niż drewniany" % [age + 1])
		for y in TerrainMap.CELL:
			for x in TerrainMap.CELL:
				assert_true(stone_cols.has(stone.get_pixel(x, y)), "epoka %d: most z kamienia" % [age + 1])
	return true


## Mapa celu ataku rysuje drogę w epoce obrońcy: epoka Dworu celu, nie gracza.
func test_attack_target_terrain_uses_defender_age() -> bool:
	assert_eq(AttackPlanner.terrain_age(BotCastle.generate(5, 0, 1)), 0, "Dwór poziomu 1: epoka I")
	assert_eq(AttackPlanner.terrain_age(BotCastle.generate(5, 0, 12)), 2, "Dwór poziomu 12: epoka III")
	return true


static func _next_to_road(map: TerrainMap, c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var n := c + d
		if map.in_bounds(n) and (map.get_tile(n) == TerrainMap.Tile.PATH or map.get_tile(n) == TerrainMap.Tile.BRIDGE):
			return true
	return false


## Zima (#729, ADR 0143): trawa pod śniegiem, ścieżki z ubitego śniegu, woda skuta lodem. Kolory tylko
## z palety, bez trawy i wody z lata, deterministycznie; kratki zachowują swój rodzaj (śnieg na trawie, lód na wodzie).
func test_winter_render_snow_and_ice() -> bool:
	var map := TerrainMap.generate(42)
	var a := TerrainRenderer.render(map, 0, true)
	assert_eq(a.get_data(), TerrainRenderer.render(TerrainMap.generate(42), 0, true).get_data(), "deterministycznie")
	assert_true(a.get_data() != TerrainRenderer.render(map).get_data(), "zima wygląda inaczej")
	var allowed := _rgba(_colors([Palette.WINTER_TERRAIN, Palette.TERRAIN_COBBLE, Palette.TERRAIN_SLAB,
			Palette.TIMBER, Palette.MASONRY, [Palette.BUILDING_OUTLINE]]))
	allowed.erase(Palette.TERRAIN_COBBLE[3].to_rgba32())
	allowed.erase(Palette.TERRAIN_SLAB[3].to_rgba32())
	var summer := _rgba(_colors([Palette.TERRAIN_GRASS, Palette.TERRAIN_WATER, Palette.TERRAIN_PATH,
			Palette.TERRAIN_FLOWER, Palette.TERRAIN_GRAVEL, [Palette.TERRAIN_COBBLE[3], Palette.TERRAIN_SLAB[3]]]))
	# drogi zmieniają się z epoką (żwir, bruk, płyty): każda epoka bez kolorów lata i spoza palety
	for age in Ages.COUNT:
		var img := TerrainRenderer.render(map, age, true)
		var outside := 0
		var left := 0
		for y in img.get_height():
			for x in img.get_width():
				var col := img.get_pixel(x, y).to_rgba32()
				if not allowed.has(col):
					outside += 1
				if summer.has(col):
					left += 1
		assert_eq(outside, 0, "epoka %d: piksele spoza palety" % age)
		assert_eq(left, 0, "epoka %d: bez trawy, dróg i wody z lata" % age)
	var ice := _colors([Palette.ICE])
	var snow := _colors([Palette.SNOW_GROUND, Palette.TRODDEN_SNOW, Palette.MASONRY, [Palette.BUILDING_OUTLINE]])
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			var col := a.get_pixelv(c * TerrainMap.CELL + Vector2i(4, 4))
			match map.get_tile(c):
				TerrainMap.Tile.WATER:
					assert_true(ice.has(col), "kratka wody %s: lód" % c)
				TerrainMap.Tile.GRASS:
					assert_true(snow.has(col), "kratka trawy %s: śnieg" % c)
	return true
