extends TestCase
## Podgląd budowy (#509, ADR 0040): dotknięcie pokazuje ramkę bez kosztu, strzałki przesuwają ją
## o kratkę w granicach mapy, a sprawdzenie miejsca daje ten sam wynik co zlecenie, nic nie pobierając.

const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind
const R := BuildQueue.Result
const VIEW := Vector2(320, 180)


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(1337))


## Wolna kratka dla budynku `kind`, szukana spiralnie od środka mapy (stała dla seeda).
func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind, true) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek z Dworem: siatka i ekonomia z zapasem startowym.
func _castle() -> Array:
	var grid := _grid()
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR)
	return [grid, Economy.new(T0)]


func test_move_stays_on_map() -> bool:
	var grid := _grid()
	var p := BuildPreview.new(Vector2i.ZERO, K.LUMBER_HUT)
	assert_true(not p.move(Vector2i.LEFT, grid), "w lewo z lewej krawędzi: nie")
	assert_true(not p.move(Vector2i.UP, grid), "w górę z górnej krawędzi: nie")
	assert_eq(p.anchor, Vector2i.ZERO, "zostaje w rogu")
	assert_true(p.move(Vector2i.RIGHT, grid), "w prawo: tak")
	assert_true(p.move(Vector2i.DOWN, grid), "w dół: tak")
	assert_eq(p.anchor, Vector2i(1, 1), "o jedną kratkę w każdą stronę")
	var last := grid.terrain.size - 1
	var corner := BuildPreview.new(Vector2i(last, last), K.LUMBER_HUT)
	assert_true(not corner.move(Vector2i.RIGHT, grid), "w prawo z prawej krawędzi: nie")
	assert_true(not corner.move(Vector2i.DOWN, grid), "w dół z dolnej krawędzi: nie")
	assert_true(not corner.move(Vector2i(2, 0), grid), "tylko o jedną kratkę")
	return true


## Sprawdzenie podglądu nic nie pobiera, niczego nie stawia i nie dopisuje zlecenia.
func test_check_spends_nothing() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle[0]
	var economy: Economy = castle[1]
	var queue := BuildQueue.new()
	var amounts := economy.amounts.duplicate()
	var count := grid.buildings.size()
	var p := BuildPreview.new(_free_cell(grid, K.LUMBER_HUT), K.LUMBER_HUT)
	assert_eq(p.check(grid, economy, queue), R.OK, "wolne miejsce: OK")
	assert_eq(economy.amounts, amounts, "surowce bez zmian")
	assert_eq(grid.buildings.size(), count, "nic nie postawiono")
	assert_true(queue.orders.is_empty(), "bez zlecenia")
	return true


## Wynik podglądu jest taki sam jak wynik zlecenia w tym samym miejscu, także przy przeszkodach.
func test_check_matches_order() -> bool:
	var seen := {}
	for kind: int in [K.LUMBER_HUT, K.TOWER, K.GATE, K.RAMPART, K.PALISADE]:
		for offset: Vector2i in [Vector2i.ZERO, Vector2i(3, -2), Vector2i(-7, 5), Vector2i(20, 20), Vector2i(-30, -30)]:
			var castle := _castle()
			var grid: BuildGrid = castle[0]
			var economy: Economy = castle[1]
			var queue := BuildQueue.new()
			var c := grid.terrain.center() + offset
			var p := BuildPreview.new(c, kind)
			var expected := p.check(grid, economy, queue)
			var got := queue.order_build(grid, economy, c, kind, T0) if p.blocker(grid) == 0 else R.NO_PLACE
			assert_eq(expected, got, "%s w %s: podgląd = zlecenie" % [BuildingTypes.NAMES[kind], c])
			seen[got == R.OK] = true
	assert_true(seen.has(true) and seen.has(false), "są i udane, i nieudane próby")
	return true


## Ramka podglądu to dokładnie obrys, który dostanie zlecenie.
func test_frame_is_the_ordered_rect() -> bool:
	for kind: int in [K.LUMBER_HUT, K.TOWER, K.RAMPART]:
		var castle := _castle()
		var grid: BuildGrid = castle[0]
		var economy: Economy = castle[1]
		var queue := BuildQueue.new()
		var p := BuildPreview.new(_free_cell(grid, kind), kind)
		var frame := p.frame(grid)
		assert_eq(queue.order_build(grid, economy, p.anchor, kind, T0), R.OK, "%s staje" % BuildingTypes.NAMES[kind])
		assert_eq(grid.buildings[queue.placed_id], frame, "%s: ramka = obrys budynku" % BuildingTypes.NAMES[kind])
	return true


## Zajęte pole: podgląd tam stoi z ramką (czerwoną), a obok, na wolnym miejscu, znów jest OK.
func test_preview_can_stand_on_a_building() -> bool:
	var castle := _castle()
	var grid: BuildGrid = castle[0]
	var economy: Economy = castle[1]
	var queue := BuildQueue.new()
	var manor := grid.manor_id()
	var on := grid.buildings[manor].position
	var p := BuildPreview.new(on, K.LUMBER_HUT)
	assert_eq(p.blocker(grid), manor, "pod podglądem stoi Dwór")
	assert_eq(p.check(grid, economy, queue), R.NO_PLACE, "na Dworze nie można budować")
	assert_true(p.frame(grid).has_area(), "ramka i tak jest")
	var free := BuildPreview.new(_free_cell(grid, K.LUMBER_HUT), K.LUMBER_HUT)
	assert_eq(free.blocker(grid), 0, "wolne miejsce bez przeszkody")
	return true


## Brama i wieża na wale zastępują odcinki: wał pod podglądem nie jest przeszkodą.
func test_wall_under_gate_is_not_a_blocker() -> bool:
	var grid := _grid()
	var c := _free_cell(grid, K.RAMPART)
	var wall := grid.place(Rect2i(c, Vector2i.ONE), K.RAMPART)
	assert_true(wall != 0, "wał postawiony")
	assert_eq(BuildPreview.new(c, K.GATE).blocker(grid), 0, "brama: wał nie blokuje")
	assert_eq(BuildPreview.new(c, K.LUMBER_HUT).blocker(grid), wall, "chata: wał blokuje")
	return true


## Odcinek wału albo palisady (#371): ramka na wszystkie kratki od punktu zaczepienia.
func test_segment_frame() -> bool:
	var grid := _grid()
	var c := grid.terrain.center()
	assert_eq(BuildPreview.new(c, K.RAMPART, 3).frame(grid), Rect2i(c, Vector2i(3, 1)), "poziomo w prawo")
	assert_eq(BuildPreview.new(c, K.PALISADE, 2, true).frame(grid), Rect2i(c, Vector2i(1, 2)), "pionowo w dół")
	return true


## Zmiana długości albo orientacji odcinka (#575) przebudowuje otwarty podgląd w tym samym miejscu,
## bez ponownego dotknięcia mapy: ramka od razu ma nowy kształt.
func test_reshape_keeps_anchor() -> bool:
	var grid := _grid()
	var c := grid.terrain.center()
	var p := BuildPreview.new(c, K.RAMPART)
	assert_eq(p.frame(grid), Rect2i(c, Vector2i.ONE), "1 kratka")
	for n in [2, 3]:
		p.reshape(n, false)
		assert_eq(p.frame(grid), Rect2i(c, Vector2i(n, 1)), "%d kratki poziomo" % n)
		p.reshape(n, true)
		assert_eq(p.frame(grid), Rect2i(c, Vector2i(1, n)), "%d kratki pionowo" % n)
	p.reshape(1, true)
	assert_eq(p.frame(grid), Rect2i(c, Vector2i.ONE), "z powrotem 1 kratka")
	assert_eq(p.anchor, c, "punkt zaczepienia bez zmian")
	return true


## Budynek, który nie jest wałem ani palisadą, zostaje przy jednej kratce.
func test_reshape_ignored_for_other_kinds() -> bool:
	var p := BuildPreview.new(Vector2i(10, 12), K.TOWER)
	p.reshape(3, true)
	assert_eq(p.length, 1, "wieża nie ma odcinków")
	assert_true(not p.vertical, "ani orientacji odcinka")
	return true


func test_same_input_same_preview() -> bool:
	var a := BuildPreview.new(Vector2i(10, 12), K.TOWER)
	var b := BuildPreview.new(Vector2i(10, 12), K.TOWER)
	var ga := _grid()
	var gb := _grid()
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.DOWN, Vector2i.LEFT]:
		a.move(d, ga)
		b.move(d, gb)
	assert_eq(a.anchor, b.anchor, "ten sam ruch, ta sama pozycja")
	assert_eq(a.frame(ga), b.frame(gb), "ta sama ramka")
	return true


# --- HUD: strzałki i przyciski podglądu ----------------------------------------------------------

## Cztery strzałki 12×12 px wokół ramki, bez nakładania na nią.
func test_arrows_around_frame() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var frame := Rect2(140, 70, 16, 16)
	var arrows := [Hud.Target.ARROW_UP, Hud.Target.ARROW_DOWN, Hud.Target.ARROW_LEFT, Hud.Target.ARROW_RIGHT]
	for t: int in arrows:
		var r := Hud.preview_rect(t, VIEW, b.x, b.y, frame)
		assert_true(r.size.x >= 12 and r.size.y >= 12, "strzałka %d ≥ 12×12" % t)
		assert_true(not r.intersects(frame), "strzałka %d obok ramki" % t)
		assert_eq(Hud.preview_target_at(r.get_center(), VIEW, b.x, b.y, frame), t, "dotknięcie strzałki %d" % t)
	assert_true(Hud.preview_rect(Hud.Target.ARROW_UP, VIEW, b.x, b.y, frame).end.y <= frame.position.y, "góra nad ramką")
	assert_true(Hud.preview_rect(Hud.Target.ARROW_DOWN, VIEW, b.x, b.y, frame).position.y >= frame.end.y, "dół pod ramką")
	assert_true(Hud.preview_rect(Hud.Target.ARROW_LEFT, VIEW, b.x, b.y, frame).end.x <= frame.position.x, "lewa z lewej")
	assert_true(Hud.preview_rect(Hud.Target.ARROW_RIGHT, VIEW, b.x, b.y, frame).position.x >= frame.end.x, "prawa z prawej")
	assert_eq(Hud.preview_target_at(frame.get_center(), VIEW, b.x, b.y, frame), Hud.Target.NONE, "środek ramki to nie strzałka")
	return true


## Przy krawędzi ekranu strzałki przesuwają się do środka, między górny pasek a rząd przycisków,
## i nie wchodzą na Buduj i Anuluj przy lewej krawędzi (#661).
func test_arrows_stay_on_screen() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var ok := Hud.preview_rect(Hud.Target.CONFIRM, VIEW, b.x, b.y, Rect2())
	var no := Hud.preview_rect(Hud.Target.DISCARD, VIEW, b.x, b.y, Rect2())
	for frame: Rect2 in [Rect2(-40, -40, 16, 16), Rect2(310, 170, 16, 16), Rect2(0, 0, 8, 8), Rect2(300, 150, 24, 24),
			Rect2(-10, 170, 16, 16), Rect2(20, 130, 16, 16), Rect2(30, 110, 24, 24)]:
		for t: int in [Hud.Target.ARROW_UP, Hud.Target.ARROW_DOWN, Hud.Target.ARROW_LEFT, Hud.Target.ARROW_RIGHT]:
			var r := Hud.preview_rect(t, VIEW, b.x, b.y, frame)
			assert_true(r.position.x >= b.x and r.end.x <= b.y, "strzałka %d w poziomie na ekranie (%s)" % [t, frame])
			assert_true(r.position.y >= Hud.BAR_H and r.end.y <= Hud.row_y(VIEW), "strzałka %d nad rzędem przycisków (%s)" % [t, frame])
			assert_true(not r.intersects(ok) and not r.intersects(no), "strzałka %d obok Buduj i Anuluj (%s)" % [t, frame])
			assert_eq(r.position, r.position.floor(), "całe piksele")
	return true


## #661: Buduj i Anuluj podglądu pionowo przy lewej granicy treści (lewy kciuk), Anuluj w rzędzie nad
## paskiem komunikatu, Buduj nad nim.
func test_confirm_buttons() -> bool:
	for view: Vector2 in [VIEW, Vector2(400, 180)]:
		var b := Hud.content_bounds(view, Rect2())
		var frame := Rect2(140, 70, 16, 16)
		var ok := Hud.preview_rect(Hud.Target.CONFIRM, view, b.x, b.y, frame)
		var no := Hud.preview_rect(Hud.Target.DISCARD, view, b.x, b.y, frame)
		for r: Rect2 in [ok, no]:
			assert_eq(r.size, Hud.BUTTON_SIZE, "zwykły przycisk")
			assert_eq(r.position.x, b.x, "przy lewej granicy treści")
			assert_true(r.position.y > view.y / 2.0, "w dolnej połowie ekranu")
		assert_eq(no.position.y, Hud.row_y(view), "Anuluj w rzędzie nad paskiem komunikatu")
		assert_eq(ok.end.y + Hud.BUTTON_GAP, no.position.y, "Buduj tuż nad Anuluj")
		assert_true(not ok.intersects(no), "bez nakładania")
		for has_goal: bool in [false, true]:
			assert_true(not ok.intersects(Hud.portrait_rect(b.x, has_goal)), "pod portretem władcy")
		assert_eq(Hud.preview_target_at(ok.get_center(), view, b.x, b.y, frame), Hud.Target.CONFIRM, "Buduj")
		assert_eq(Hud.preview_target_at(no.get_center(), view, b.x, b.y, frame), Hud.Target.DISCARD, "Anuluj")
		for i in Hud.column_targets(true, false, true).size():
			assert_true(not ok.intersects(Hud.mode_column_rect(b.y, i)), "z dala od kolumny trybu budowy")
	assert_true(PixelFont.text_width(Hud.CONFIRM_LABEL) <= Hud.BUTTON_SIZE.x - 2, "napis Buduj mieści się")
	return true
