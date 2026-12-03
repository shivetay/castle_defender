extends TestCase
## Znaczniki planu na mapie (#673): łamane i przerywane kreski, grot w 8 kierunkach, plakietki z numerem,
## ikony pułapek 6×6 i kolor pułapek z palety. Rysowanie jest deterministyczne: te same dane, te same piksele.



func test_path_pixels_join_and_dash() -> bool:
	var pts: Array[Vector2i] = [Vector2i(0, 0), Vector2i(4, 0), Vector2i(4, 3)]
	var solid := PlanMarks.path_pixels(pts)
	assert_eq(solid.size(), 8, "4 + 1 + 3 piksele, wspólny punkt raz")
	assert_eq(solid[0], Vector2i(0, 0), "od startu")
	assert_eq(solid[-1], Vector2i(4, 3), "do końca")
	var dashed := PlanMarks.path_pixels(pts, false, true)
	assert_eq(dashed, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(4, 0), Vector2i(4, 1)] as Array[Vector2i],
			"przerwy co DASH px wzdłuż całej łamanej, nie od nowa na każdym punkcie")
	var loop := PlanMarks.path_pixels(pts, true)
	assert_eq(loop[-1], Vector2i(0, 0), "zamknięta pętla wraca do startu")
	assert_eq(PlanMarks.path_pixels([Vector2i(1, 1)] as Array[Vector2i]).size(), 0, "jeden punkt: bez kreski")
	return true


func test_direction8() -> bool:
	assert_eq(PlanMarks.direction8(Vector2i(0, 0), Vector2i(10, 1)), Vector2i(1, 0), "prawie w prawo")
	assert_eq(PlanMarks.direction8(Vector2i(0, 0), Vector2i(5, 5)), Vector2i(1, 1), "skos")
	assert_eq(PlanMarks.direction8(Vector2i(0, 0), Vector2i(0, -7)), Vector2i(0, -1), "w górę")
	assert_eq(PlanMarks.direction8(Vector2i(3, 3), Vector2i(-4, 4)), Vector2i(-1, 0), "w lewo")
	assert_eq(PlanMarks.direction8(Vector2i(2, 2), Vector2i(2, 2)), Vector2i(1, 0), "ten sam punkt: w prawo")
	return true


## Grot: czubek w `tip`, nic przed czubkiem, symetryczny względem osi kierunku.
func test_head_shape() -> bool:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]
	var tip := Vector2i(20, 20)
	for d in dirs:
		var px := PlanMarks.head_pixels(tip, d)
		assert_true(px.has(tip), "%s: czubek" % d)
		for p in px:
			var rel := p - tip
			assert_true(rel.x * d.x + rel.y * d.y <= 0, "%s: nic przed czubkiem" % d)
			# odbicie względem osi kierunku też należy do grotu
			var mirror := Vector2i(rel.y * d.x * d.y, rel.x * d.x * d.y) if d.x != 0 and d.y != 0 \
					else (Vector2i(rel.x, -rel.y) if d.y == 0 else Vector2i(-rel.x, rel.y))
			assert_true(px.has(tip + mirror), "%s: symetria" % d)
	assert_eq(PlanMarks.head_pixels(tip, Vector2i(1, 0)).size(), PlanMarks.head_pixels(tip, Vector2i(0, -1)).size(), "proste groty równe")
	assert_true(PlanMarks.head_pixels(tip, Vector2i(1, 0), PlanMarks.CHEVRON).size() < PlanMarks.head_pixels(tip, Vector2i(1, 0)).size(),
			"strzałka patrolu mniejsza niż grot trasy")
	return true


func test_badge_fits_number() -> bool:
	for n in [1, 9, 12]:
		var text := str(n)
		var r := PlanMarks.badge_rect(Vector2i(40, 40), text)
		assert_true(r.size.x >= PixelFont.text_width(text) + 2, "%s: napis w plakietce" % text)
		assert_eq(r.size.y, PixelFont.CAP_H + 4, "%s: wysokość litery i ramki" % text)
		assert_true(r.has_point(Vector2i(40, 40)), "%s: środek w plakietce" % text)
	return true


func test_trap_icons_and_color() -> bool:
	assert_eq(PixelIcons.TRAPS.size(), TrapConfig.count(), "ikona dla każdej pułapki")
	for rows: Array in PixelIcons.TRAPS:
		assert_eq(rows.size(), PixelIcons.TRAP_SIZE, "6 wierszy")
		for row: String in rows:
			assert_eq(row.length(), PixelIcons.TRAP_SIZE, "6 kolumn")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w legendzie" % ch)
	assert_true(PixelIcons.TRAP_SIZE + 2 <= TerrainMap.CELL, "ikona w kratce z ramką 1 px")
	assert_true(Palette.UI.has(Palette.TRAP), "kolor pułapek z palety")
	assert_true(Palette.TRAP != Palette.ACCENT, "pułapka nie wygląda jak zablokowane miejsce")
	return true


## Te same dane: te same piksele (cała geometria znaczników idzie przez czyste funkcje).
func test_marks_are_deterministic() -> bool:
	var pts: Array[Vector2i] = [Vector2i(3, 7), Vector2i(40, 12), Vector2i(22, 30)]
	assert_eq(PlanMarks.path_pixels(pts, true, true), PlanMarks.path_pixels(pts, true, true), "kreska")
	assert_eq(PlanMarks.head_pixels(Vector2i(5, 5), Vector2i(1, -1)), PlanMarks.head_pixels(Vector2i(5, 5), Vector2i(1, -1)), "grot")
	return true
