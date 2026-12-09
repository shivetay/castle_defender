extends TestCase
## Budynek przyklejany do murów (#149): stawiany przez gracza przy wale albo palisadzie dosuwa się do
## linii umocnień bokiem i rysuje się jako przybudówka z dachem jednospadowym (wyżej przy murze).
## Rysunek leży na swoich kratkach, bez dosuwania do muru (#511).

const K := BuildingTypes.Kind
const L := BuildingArt.Lean


## Lewy górny róg wolnego pola trawy 14×14 na mapie z seeda (w stałej kolejności) i siatka z linią
## 10 odcinków palisady (albo `wall`) przez środek pola: poziomą (wiersz o.y + 7) albo pionową (kolumna o.x + 7).
var o := Vector2i.ZERO


func _grid(horizontal: bool, wall: int = K.PALISADE) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	o = _free_field(grid)
	for k in range(2, 12):
		var c := o + (Vector2i(k, 7) if horizontal else Vector2i(7, k))
		grid.place(Rect2i(c, Vector2i.ONE), wall, 1)
	return grid


func _free_field(grid: BuildGrid) -> Vector2i:
	for y in range(2, grid.terrain.size - 16):
		for x in range(2, grid.terrain.size - 16):
			if grid.can_place(Rect2i(x, y, 14, 14)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func test_sticks_to_horizontal_wall_on_both_sides() -> bool:
	var grid := _grid(true)
	# palec kratkę pod linią, ale z odstępem: budynek dosuwa się w górę, do muru
	assert_true(o.x >= 0, "wolne pole na mapie")
	var below := grid.placement_for(o + Vector2i(4, 9), K.TANNERY, true)
	assert_eq(below.position.y, o.y + 8, "pod murem: górny bok przy linii")
	assert_eq(grid.wall_contact(below), 2, "cały bok przylega")
	var above := grid.placement_for(o + Vector2i(4, 4), K.TANNERY, true)
	assert_eq(above.end.y, o.y + 7, "nad murem: dolny bok przy linii")
	assert_eq(grid.wall_contact(above), 2, "cały bok przylega")
	assert_eq(grid.placement_for(o + Vector2i(4, 9), K.TANNERY), Rect2i(o + Vector2i(4, 9), Vector2i(2, 2)),
			"bez stick (generator) jak dotąd")
	assert_eq(grid.placement_for(o + Vector2i(4, 9), K.TANNERY, true), below, "deterministycznie")
	var far := grid.placement_for(o + Vector2i(4, 11), K.TANNERY, true)
	assert_eq(far, Rect2i(o + Vector2i(4, 11), Vector2i(2, 2)), "daleko od muru: bez przyklejania")
	return true


func test_sticks_to_vertical_wall_and_not_onto_it() -> bool:
	var grid := _grid(false)
	assert_true(o.x >= 0, "wolne pole na mapie")
	var right := grid.placement_for(o + Vector2i(9, 4), K.TANNERY, true)
	assert_eq(right.position.x, o.x + 8, "z prawej: lewy bok przy linii")
	var left := grid.placement_for(o + Vector2i(4, 4), K.TANNERY, true)
	assert_eq(left.end.x, o.x + 7, "z lewej: prawy bok przy linii")
	for r: Rect2i in [right, left]:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				assert_true(grid.building_at(Vector2i(x, y)) == 0, "nie wchodzi na mur")
	# wieża łączy się z linią umocnień, więc się nie przykleja
	var tower := grid.placement_for(o + Vector2i(9, 2), K.TOWER, true)
	assert_eq(tower, Rect2i(o + Vector2i(9, 2), Vector2i(2, 2)), "wieża stoi tam, gdzie dotknięto")
	return true


func test_wall_side_and_lean() -> bool:
	var grid := _grid(true)
	var below := grid.place(grid.placement_for(o + Vector2i(4, 9), K.BARRACKS, true), K.BARRACKS, 1)
	var above := grid.place(grid.placement_for(o + Vector2i(7, 4), K.LUMBER_HUT, true), K.LUMBER_HUT, 1)
	assert_eq(grid.wall_side(below)[0], Vector2i.UP, "mur nad budynkiem")
	assert_eq(grid.wall_side(above)[0], Vector2i.DOWN, "mur pod budynkiem")
	assert_eq(CastleView.lean_of(grid, below), L.NORTH, "przybudówka od północy")
	assert_eq(CastleView.lean_of(grid, above), L.SOUTH, "przybudówka od południa")
	var lone := grid.place(Rect2i(o + Vector2i(11, 11), Vector2i(2, 2)), K.BARRACKS, 1)
	assert_eq(CastleView.lean_of(grid, lone), L.NONE, "bez muru zwykły budynek")
	for kind: int in [K.MANOR, K.KEEP, K.TOWER, K.GATE, K.PALISADE, K.RAMPART, K.FLAX_FIELD]:
		assert_true(not BuildingArt.can_lean(kind), "%s ma własny kształt" % BuildingTypes.NAMES[kind])
	assert_true(BuildingArt.can_lean(K.LUMBER_HUT) and BuildingArt.can_lean(K.BARRACKS), "chata i warsztaty")
	return true


## Przybudówka ma inny dach niż zwykły budynek, sylwetka przy murze z prawej to lustro wariantu z lewej
## (światło pada zawsze z lewej góry, więc kolory się różnią),
## a u wytwórcy z góry korpus dochodzi do muru z kalenicą tuż przy nim (dach jednospadowy).
## Wojsko sprawdza samą zmianę obrysu (dach to pomost, nie strzecha).
func test_lean_to_art() -> bool:
	for level in range(1, BuildingTypes.MAX_LEVEL + 1):
		var plain := BuildingArt.make_image(K.BARRACKS, level, 0)
		var west := BuildingArt.make_image(K.BARRACKS, level, 0, 0, false, L.WEST)
		var east := BuildingArt.make_image(K.BARRACKS, level, 0, 0, false, L.EAST)
		assert_true(plain.get_data() != west.get_data(), "poziom %d: przybudówka inna niż zwykły" % level)
		west.flip_x()
		assert_eq(_alpha(west), _alpha(east), "poziom %d: z prawej sylwetka to lustro z lewej" % level)
		var north := BuildingArt.make_image(K.BARRACKS, level, 0, 0, false, L.NORTH)
		assert_true(plain.get_data() != north.get_data(), "poziom %d: połać od muru z tyłu" % level)
	# wytwórca przy murze: gont jednospadowy (kalenica z belki TIMBER, połać ROOF_SHINGLE, #667)
	var img := BuildingArt.make_image(K.TANNERY, 3, 0, 0, false, L.WEST)
	var plain3 := BuildingArt.make_image(K.TANNERY, 3, 0)
	assert_true(not Palette.TIMBER.has(plain3.get_pixel(0, 6)), "zwykły budynek z odstępem od krawędzi")
	assert_true(Palette.TIMBER.has(img.get_pixel(0, 6)), "kalenica przy murze z lewej")
	assert_true(Palette.ROOF_SHINGLE.has(img.get_pixel(5, 6)), "połać opada od muru")
	var t := BuildingTextures.new()
	assert_true(BuildingTextures.key(K.BARRACKS, 3, 0, 0, false, L.WEST) != BuildingTextures.key(K.BARRACKS, 3, 0, 0, false, L.EAST),
			"osobne klucze cache")
	assert_true(t.draw_building(K.MANOR, 2, 0, 0, false, L.WEST) == t.draw_building(K.MANOR, 2), "Dwór bez przybudówki")
	return true


## Budynek nie przesuwa się do muru (#511): rysuje się dokładnie na swoich kratkach, także gdy obok
## niego stanie później palisada. Wcześniej rysunek dosuwał się do muru o kilka pikseli (#149), więc
## palisada postawiona przy istniejącym budynku wyglądała, jakby go przyciągała.
func test_building_stays_on_its_cells_next_to_wall() -> bool:
	for horizontal: bool in [true, false]:
		var grid := _grid(horizontal)
		var taps: Array[Vector2i] = []
		if horizontal:
			taps.assign([o + Vector2i(4, 9), o + Vector2i(4, 4)])
		else:
			taps.assign([o + Vector2i(9, 4), o + Vector2i(4, 4)])
		for tap in taps:
			var id := grid.place(grid.placement_for(tap, K.BARRACKS, true), K.BARRACKS, 1)
			assert_true(grid.wall_side(id)[0] != Vector2i.ZERO, "przyklejony")
			assert_eq(CastleView.draw_origin(grid, id), grid.buildings[id].position * TerrainMap.CELL,
					"przy murze: rysunek na swoich kratkach")
			grid.remove(id)
	# palisada postawiona później przy stojącym budynku go nie przesuwa
	var g := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	var f := _free_field(g)
	var b := g.place(Rect2i(f + Vector2i(4, 4), BuildingTypes.size_of(K.BARRACKS)), K.BARRACKS, 1)
	assert_true(b != 0, "budynek postawiony")
	var before := CastleView.draw_origin(g, b)
	var r := g.buildings[b]
	for x in range(r.position.x - 1, r.end.x + 1):
		assert_true(g.place(Rect2i(Vector2i(x, r.position.y - 1), Vector2i.ONE), K.PALISADE, 1) != 0, "palisada nad budynkiem")
	assert_true(g.wall_side(b)[0] == Vector2i.UP, "budynek przylega do palisady")
	assert_eq(CastleView.draw_origin(g, b), before, "palisada obok nie przesuwa budynku")
	return true


## Przyklejanie tylko o jedną kratkę prosto do muru (#940): budynek nie zjeżdża wzdłuż linii, a stojący już przy
## murze zostaje w dotkniętym miejscu, nawet gdy styka się z nim tylko jedną kratką.
func test_stick_moves_one_cell_toward_wall_only() -> bool:
	var grid := _grid(true)
	assert_true(o.x >= 0, "wolne pole na mapie")
	# koniec linii (k = 11): budynek pod końcem muru, wystający za niego, styka się jedną kratką
	var touching := grid.placement_for(o + Vector2i(11, 8), K.TANNERY, true)
	assert_eq(touching, Rect2i(o + Vector2i(11, 8), Vector2i(2, 2)), "już przy murze: bez przesuwania wzdłuż linii")
	var gap := grid.placement_for(o + Vector2i(11, 9), K.TANNERY, true)
	assert_eq(gap, Rect2i(o + Vector2i(11, 8), Vector2i(2, 2)), "kratka odstępu: tylko o jedną kratkę w górę")
	# za końcem linii (k = 12..13): mur tylko po skosie, więc budynek zostaje tam, gdzie dotknięto
	var past := grid.placement_for(o + Vector2i(12, 9), K.TANNERY, true)
	assert_eq(past, Rect2i(o + Vector2i(12, 9), Vector2i(2, 2)), "mur po skosie: bez przyklejania")
	return true


## Plac budowy przy murze (#940): nie ma odstępu od strony muru i dostaje okap, więc koniec palisady dochodzi
## do placu bez pasa trawy, jak do gotowego budynku.
func test_site_meets_wall_without_gap() -> bool:
	var grid := _grid(true)
	var site := grid.place(Rect2i(o + Vector2i(12, 7), Vector2i(2, 2)), K.TANNERY, 0)
	assert_true(site != 0, "plac budowy za końcem palisady")
	assert_eq(CastleView.lean_of(grid, site), L.WEST, "mur od zachodu")
	var plain := BuildingArt.make_image(K.TANNERY, 0, 0)
	var west := BuildingArt.make_image(K.TANNERY, 0, 0, 0, false, L.WEST)
	assert_true(plain.get_pixel(0, 4).a < 0.5, "zwykły plac z odstępem od krawędzi")
	assert_true(west.get_pixel(0, 4).a >= 0.5, "plac przy murze dochodzi do krawędzi")
	var t := BuildingTextures.new()
	var wall := grid.building_at(o + Vector2i(11, 7))
	var eave := t.eave(K.TANNERY, 0, 0, L.WEST, grid.cells_of(site), K.PALISADE, 1, 0, grid.wall_mask(wall), 0)
	assert_true(eave != null, "okap placu zakrywa szparę do końca muru")
	return true


static func _alpha(img: Image) -> PackedByteArray:
	var out := PackedByteArray()
	for y in img.get_height():
		for x in img.get_width():
			out.append(int(img.get_pixel(x, y).a * 255.0))
	return out


## Dwór i donżon nie przyklejają się do muru (review #190): stoją tam, gdzie dotknięto.
func test_unique_buildings_do_not_stick() -> bool:
	var grid := _grid(true)
	for kind: int in [K.MANOR, K.KEEP]:
		var tap := o + Vector2i(4, 9)
		assert_eq(grid.placement_candidates(tap, kind, true), [Rect2i(tap, BuildingTypes.size_of(kind))] as Array[Rect2i],
				"%s bez przyklejania" % BuildingTypes.NAMES[kind])
	return true


## Fosa (#404) nie przykleja się do muru: kratka fosy przy wale albo palisadzie leży dokładnie na swojej
## kratce. Wcześniej przesuwała się o 3 px w stronę muru, więc po drugiej stronie zostawał pasek trawy,
## a rów łamał się w rogach (kratki bez muru obok się nie przesuwały).
func test_moat_does_not_stick_to_walls() -> bool:
	var t := BuildingTextures.new()
	for wall: int in [K.PALISADE, K.RAMPART]:
		for horizontal: bool in [true, false]:
			var grid := _grid(horizontal, wall)
			assert_true(o.x >= 0, "wolne pole na mapie")
			# rząd fosy po obu stronach linii, wzdłuż niej, z rogami poza linią (k = 1 i 12)
			var ids: Array[int] = []
			for side: int in [6, 8]:
				for k in range(1, 13):
					var c := o + (Vector2i(k, side) if horizontal else Vector2i(side, k))
					ids.append(grid.place(Rect2i(c, Vector2i.ONE), K.DRY_MOAT, 3))
			for id in ids:
				assert_true(id != 0, "fosa postawiona")
				assert_eq(grid.wall_side(id)[0], Vector2i.ZERO, "%s: fosa bez strony muru" % BuildingTypes.NAMES[wall])
				assert_eq(CastleView.draw_origin(grid, id), grid.buildings[id].position * TerrainMap.CELL,
						"fosa bez przesunięcia")
				assert_eq(CastleView.lean_of(grid, id), L.NONE, "fosa nie jest przybudówką")
				# rysunek pokrywa całą kratkę, więc sąsiednie kratki tworzą rów bez przerw
				var used := t.used_rect(K.DRY_MOAT, 3, 0, 0, false, L.NONE, grid.cells_of(id))
				assert_eq(used, Rect2i(0, 0, BuildingArt.CELL, BuildingArt.CELL), "pełna kratka")
	return true


## Okap przybudówki (#830): dach przy murze dochodzi do lica muru w każdej epoce, po każdej stronie muru,
## przy palisadzie i wale, więc między budynkiem a murem nie zostaje pas trawy. Okap nie wchodzi na mur.
func test_eave_reaches_wall_face() -> bool:
	var t := BuildingTextures.new()
	var filled := 0
	for age in Ages.COUNT:
		for wall: int in [K.PALISADE, K.RAMPART]:
			for local: int in [1, 5]:
				for lean: int in [L.NORTH, L.EAST, L.SOUTH, L.WEST]:
					var dir := BuildingArt.lean_dir(lean)
					var mask := BuildingTypes.E | BuildingTypes.W if dir.y != 0 else BuildingTypes.N | BuildingTypes.S
					var level := Ages.total_level(age, 3)
					var b := t.draw_building(K.LUMBER_HUT, level, 0, 0, false, lean, Vector2i(2, 2)).get_image()
					var w := t.draw_building(wall, Ages.total_level(age, local), 0, mask).get_image()
					var eave := t.eave(K.LUMBER_HUT, level, 0, lean, Vector2i(2, 2), wall, Ages.total_level(age, local), 0, mask, 0)
					assert_true(eave == t.eave(K.LUMBER_HUT, level, 0, lean, Vector2i(2, 2), wall, Ages.total_level(age, local), 0, mask, 0),
							"okap z cache")
					var before := _canvas(b, w, dir, null, lean)
					var after := _canvas(b, w, dir, eave, lean)
					for along in BuildingArt.CELL:
						if before.get_pixelv(_edge_px(b, dir, along, 0)).a < 0.5 or before.get_pixelv(_edge_px(b, dir, along, -1)).a < 0.5:
							continue
						var face := 1
						while face <= BuildingArt.CELL and before.get_pixelv(_edge_px(b, dir, along, face)).a < 0.5:
							face += 1
						if face - 1 > BuildingArt.EAVE_MAX:
							continue
						for j in range(1, face):
							assert_true(after.get_pixelv(_edge_px(b, dir, along, j)).a >= 0.5,
									"ep. %d %s poz. %d, strona %d: bez trawy między dachem a murem" % [age + 1, BuildingTypes.NAMES[wall], local, lean])
							filled += 1
						if face <= BuildingArt.CELL:
							assert_eq(after.get_pixelv(_edge_px(b, dir, along, face)), before.get_pixelv(_edge_px(b, dir, along, face)),
									"okap nie wchodzi na mur")
	assert_true(filled > 0, "w epoce I szpara jest i okap ją zakrywa")
	# bez muru obok (pusta kratka) okapu nie ma
	var empty := Image.create(BuildingArt.CELL, BuildingArt.CELL, false, Image.FORMAT_RGBA8)
	var hut := t.draw_building(K.LUMBER_HUT, 3, 0, 0, false, L.SOUTH, Vector2i(2, 2)).get_image()
	assert_true(BuildingArt.eave_image(hut, empty, L.SOUTH, 0) == null, "bez muru bez okapu")
	assert_true(t.eave(K.MANOR, 2, 0, L.SOUTH, Vector2i.ZERO, K.PALISADE, 1, 0, BuildingTypes.E | BuildingTypes.W, 0) == null,
			"Dwór nie jest przybudówką")
	return true


## Kratka budynku `b` (z odstępem 8 px dookoła), kratka muru `w` przy jego pierwszej kratce boku od strony `dir`
## i okap `eave`, złożone jak w CastleView.
func _canvas(b: Image, w: Image, dir: Vector2i, eave: ImageTexture, lean: int) -> Image:
	var pad := Vector2i(BuildingArt.CELL, BuildingArt.CELL)
	var size := b.get_size()
	var img := Image.create(size.x + 2 * pad.x, size.y + 2 * pad.y, false, Image.FORMAT_RGBA8)
	img.blend_rect(b, Rect2i(Vector2i.ZERO, size), pad)
	var cell := Vector2i(0, size.y) if dir == Vector2i.DOWN else Vector2i(0, -BuildingArt.CELL) if dir == Vector2i.UP \
			else Vector2i(size.x, 0) if dir == Vector2i.RIGHT else Vector2i(-BuildingArt.CELL, 0)
	img.blend_rect(w, Rect2i(Vector2i.ZERO, w.get_size()), pad + cell)
	if eave != null:
		var e := eave.get_image()
		img.blend_rect(e, Rect2i(Vector2i.ZERO, e.get_size()), pad + BuildingArt.eave_origin(size, lean, 0))
	return img


## Piksel złożonego obrazu: `along`-ty wzdłuż pierwszej kratki boku, `j` pikseli od krawędzi budynku w stronę muru
## (0 to krawędź budynku, ujemne w głąb budynku).
func _edge_px(b: Image, dir: Vector2i, along: int, j: int) -> Vector2i:
	var pad := Vector2i(BuildingArt.CELL, BuildingArt.CELL)
	var size := b.get_size()
	match dir:
		Vector2i.DOWN:
			return pad + Vector2i(along, size.y - 1 + j)
		Vector2i.UP:
			return pad + Vector2i(along, -j)
		Vector2i.RIGHT:
			return pad + Vector2i(size.x - 1 + j, along)
	return pad + Vector2i(-j, along)
