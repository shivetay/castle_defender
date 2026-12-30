class_name PlanMarks
## Znaczniki planu na mapie (#673), wspólne dla Ataku i Obrony: trasy ataku z obrysem, grotem i numerem
## oddziału, pętle patroli przerywaną linią ze strzałkami kierunku i rombami w punktach, miejsca
## oddziałów z numerem, pułapki z ikoną w pomarańczowej ramce i strefy w przerywanej ramce. Wszystko
## w całych pikselach świata; funkcje nie trzymają stanu.

## Obrys linii i znaczków: 1 px cienia, żeby trasa była czytelna na trawie, murach i dachach.
const OUTLINE := Palette.SHADOW
## Kreska przerywana: DASH px rysowane, DASH px przerwy.
const DASH := 2
## Grot trasy: długość od czubka (w pikselach) i mała strzałka kierunku patrolu.
const HEAD := 4
const CHEVRON := 3
## Połowa przekątnej rombu punktu trasy ataku (romb 5×5).
const DIAMOND := 2
## Fałszywe pułapki i ślad (#448) w planie obrony.
const DECOY := Palette.DECOY


# --- Kreski -------------------------------------------------------------------------------------

## Piksele odcinka `a`–`b` (Bresenham, oba końce).
static func line_pixels(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	return AttackPlanner.line_pixels(a, b)


## Odcinek grubości `width` z obrysem 1 px (najpierw cały obrys, potem kolor, żeby obrys nie wchodził
## na kreskę). `closed`: łamana wraca do pierwszego punktu; `dashed`: co DASH px przerwa.
static func stroke(ci: CanvasItem, points: Array[Vector2i], col: Color, width: int, closed: bool = false,
		dashed: bool = false) -> void:
	var pixels := path_pixels(points, closed, dashed)
	for p in pixels:
		ci.draw_rect(Rect2(p.x - 1, p.y - 1, width + 2, width + 2), OUTLINE)
	for p in pixels:
		ci.draw_rect(Rect2(p.x, p.y, width, width), col)


## Piksele łamanej przez `points` (zamkniętej, gdy `closed`); przy `dashed` tylko co drugie DASH px
## wzdłuż całej łamanej, więc przerwy nie zaczynają się od nowa na każdym punkcie.
static func path_pixels(points: Array[Vector2i], closed: bool = false, dashed: bool = false) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if points.size() < 2:
		return out
	var n := points.size() if closed else points.size() - 1
	var k := 0
	for i in n:
		var seg := line_pixels(points[i], points[(i + 1) % points.size()])
		# wspólny punkt odcinków liczy się raz
		var from := 0 if i == 0 else 1
		for j in range(from, seg.size()):
			@warning_ignore("integer_division")
			if not dashed or (k / DASH) % 2 == 0:
				out.append(seg[j])
			k += 1
	return out


# --- Groty i znaczki ----------------------------------------------------------------------------

## Kierunek z `a` do `b` zaokrąglony do jednego z 8 (np. (1, 0), (1, 1)); (1, 0), gdy punkty się pokrywają.
static func direction8(a: Vector2i, b: Vector2i) -> Vector2i:
	var d := b - a
	if d == Vector2i.ZERO:
		return Vector2i.RIGHT
	var step := roundi(atan2(float(d.y), float(d.x)) / (PI / 4.0))
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0),
			Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
	return dirs[posmod(step, 8)]


## Piksele grotu o długości `size` z czubkiem w `tip`, skierowanego wzdłuż `dir` (jeden z 8 kierunków).
## Prosto: trójkąt rozszerzający się o 1 px na 2 px długości; po skosie: trójkąt prostokątny w rogu.
static func head_pixels(tip: Vector2i, dir: Vector2i, size: int = HEAD) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if dir.x != 0 and dir.y != 0:
		for i in size + 1:
			for j in size + 1 - i:
				out.append(tip - Vector2i(dir.x * i, dir.y * j))
		return out
	var side := Vector2i(-dir.y, dir.x)
	for t in size + 1:
		@warning_ignore("integer_division")
		var half := t / 2
		for s in range(-half, half + 1):
			out.append(tip - dir * t + side * s)
	return out


## Grot z obrysem.
static func head(ci: CanvasItem, tip: Vector2i, dir: Vector2i, col: Color, size: int = HEAD) -> void:
	var pixels := head_pixels(tip, dir, size)
	for p in pixels:
		ci.draw_rect(Rect2(p.x - 1, p.y - 1, 3, 3), OUTLINE)
	for p in pixels:
		ci.draw_rect(Rect2(p.x, p.y, 1, 1), col)


## Romb 5×5 z obrysem (punkt trasy ataku) ze środkiem w `c`.
static func diamond(ci: CanvasItem, c: Vector2i, col: Color) -> void:
	for pass_i in 2:
		for dy in range(-DIAMOND, DIAMOND + 1):
			var half := DIAMOND - absi(dy)
			if pass_i == 0:
				ci.draw_rect(Rect2(c.x - half - 1, c.y + dy - 1, 2 * half + 3, 3), OUTLINE)
			else:
				ci.draw_rect(Rect2(c.x - half, c.y + dy, 2 * half + 1, 1), col)


## Plakietka z napisem (numer oddziału albo punktu): tło `col`, napis cieniem, obrys 1 px. Środek w `c`.
static func badge_rect(c: Vector2i, text: String) -> Rect2i:
	var size := Vector2i(PixelFont.text_width(text) + 1, PixelFont.CAP_H + 2) + Vector2i(2, 2)
	@warning_ignore("integer_division")
	return Rect2i(c - size / 2, size)


static func badge(ci: CanvasItem, c: Vector2i, text: String, col: Color) -> void:
	var r := badge_rect(c, text)
	ci.draw_rect(Rect2(r), OUTLINE)
	ci.draw_rect(Rect2(r.grow(-1)), col)
	PixelFont.draw_text(ci, Vector2(r.position + Vector2i(2, 2 - PixelFont.CAP_TOP)), text, OUTLINE)


## Prostokątna ramka przerywana (strefy, obszar zwiadu).
static func dashed_frame(ci: CanvasItem, r: Rect2i, col: Color) -> void:
	var corners: Array[Vector2i] = [r.position, Vector2i(r.end.x - 1, r.position.y), r.end - Vector2i.ONE,
			Vector2i(r.position.x, r.end.y - 1)]
	for p in path_pixels(corners, true, true):
		ci.draw_rect(Rect2(p.x, p.y, 1, 1), col)


## Strefa: lekkie wypełnienie i przerywana ramka.
static func zone(ci: CanvasItem, cells: Rect2i, col: Color, fill: float) -> void:
	var px := Rect2i(cells.position * TerrainMap.CELL, cells.size * TerrainMap.CELL)
	ci.draw_rect(Rect2(px), Color(col, fill))
	dashed_frame(ci, px, col)


## Wypełnienie obszaru zasięgu (#730): lekkie, żeby nie zasłaniać mapy na telefonie.
const REACH_FILL := 0.12


## Zasięg strzału (#730): kratki `cells` (Battle.reach_cells) z lekkim wypełnieniem w kolorze `col`
## i przerywanym obrysem 1 px po wewnętrznej stronie granicy obszaru. Kreska liczy się od pikseli świata,
## więc przerwy na sąsiednich krawędziach się zgadzają. `light_ground`: śnieg albo pustynia pod spodem.
static func reach(ci: CanvasItem, cells: Array[Vector2i], col: Color, light_ground: bool) -> void:
	if cells.is_empty():
		return
	col = reach_color(col, light_ground)
	var inside: Dictionary[Vector2i, bool] = {}
	for c in cells:
		inside[c] = true
	# wypełnienie ciągami kratek w wierszu: mniej prostokątów niż kratek
	var run_start := cells[0]
	var run_len := 0
	for k in cells.size() + 1:
		var c := cells[k] if k < cells.size() else Vector2i(-2, -2)
		if run_len > 0 and c == run_start + Vector2i(run_len, 0):
			run_len += 1
			continue
		if run_len > 0:
			var at := run_start * TerrainMap.CELL
			ci.draw_rect(Rect2(at.x, at.y, run_len * TerrainMap.CELL, TerrainMap.CELL), Color(col, REACH_FILL))
		run_start = c
		run_len = 1
	for p in reach_border(inside):
		ci.draw_rect(Rect2(p.x, p.y, 1, 1), col)


## Czy zamek `grid` stoi na jasnym podłożu: śnieg (motyw zimowy) albo pustynia (#1407).
static func is_light(grid: BuildGrid) -> bool:
	return Rulers.has_desert(grid.ruler) or GameTheme.current.has(GameTheme.Part.TERRAIN)


## Kolor zasięgu `col`; na jasnym podłożu z Palette.LIGHT_GROUND_REACH.
static func reach_color(col: Color, light_ground: bool) -> Color:
	return Palette.LIGHT_GROUND_REACH.get(col, col) as Color if light_ground else col


## Piksele przerywanego obrysu obszaru `inside` (kratki → true): krawędzie kratek bez sąsiada w obszarze,
## co drugie DASH px wzdłuż osi krawędzi. Bez powtórzeń, w stałej kolejności.
static func reach_border(inside: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {}
	var out: Array[Vector2i] = []
	var last := TerrainMap.CELL - 1
	for c: Vector2i in inside:
		var at := c * TerrainMap.CELL
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if inside.has(c + side):
				continue
			for i in TerrainMap.CELL:
				var p := at
				match side:
					Vector2i.UP: p += Vector2i(i, 0)
					Vector2i.DOWN: p += Vector2i(i, last)
					Vector2i.LEFT: p += Vector2i(0, i)
					_: p += Vector2i(last, i)
				var along := p.x if side.y != 0 else p.y
				@warning_ignore("integer_division")
				if (along / DASH) % 2 == 1 or seen.has(p):
					continue
				seen[p] = true
				out.append(p)
	return out


# --- Trasy i patrole ----------------------------------------------------------------------------

## Trasa ataku przez środki kratek `cells` (od startu do celu): kreska 1 px z obrysem, romby punktów
## trasy `waypoints`, grot przy celu i plakietka z numerem oddziału `squad` przy starcie.
static func route(ci: CanvasItem, cells: Array[Vector2i], waypoints: Array[Vector2i], squad: int, col: Color) -> void:
	if cells.size() < 2:
		return
	var pts: Array[Vector2i] = []
	for c in cells:
		pts.append(AttackPlanner.cell_center_px(c))
	stroke(ci, pts, col, 1)
	for w in waypoints:
		diamond(ci, AttackPlanner.cell_center_px(w), col)
	# czubek grotu na środku celu, kierunek z ostatniego odcinka
	var tip := pts[-1]
	head(ci, tip, direction8(pts[-2], tip), col)
	badge(ci, pts[0], str(squad), col)


## Patrol: pętla przez środki kratek `points` przerywaną kreską z obrysem, w połowie każdego odcinka
## strzałka kierunku obchodu, a w punktach romby.
static func patrol(ci: CanvasItem, points: Array[Vector2i], col: Color) -> void:
	var pts: Array[Vector2i] = []
	for c in points:
		pts.append(AttackPlanner.cell_center_px(c))
	if pts.size() > 1:
		stroke(ci, pts, col, 1, true, true)
		for k in pts.size():
			var a := pts[k]
			var b := pts[(k + 1) % pts.size()]
			@warning_ignore("integer_division")
			var mid := a + (b - a) / 2
			head(ci, mid, direction8(a, b), col, CHEVRON)
	# punkty jako romby: numery w plakietkach myliłyby się z numerami oddziałów; start zaznacza znacznik
	# miejsca oddziału z numerem, a kolejność obchodu strzałki kierunku
	for p in pts:
		diamond(ci, p, col)


# --- Znaczniki kratek ---------------------------------------------------------------------------

## Miejsce oddziału na kratce `cell`: ikona jednostki na ciemnym polu w ramce `frame` i numer oddziału
## `squad` w plakietce w lewym górnym rogu.
static func post(ci: CanvasItem, cell: Vector2i, unit: int, squad: int, frame: Color, number_col: Color) -> void:
	var at := cell * TerrainMap.CELL
	ci.draw_rect(Rect2(at.x, at.y, TerrainMap.CELL, TerrainMap.CELL), Color(OUTLINE, 0.7))
	CastleView.draw_frame(ci, Rect2i(at, Vector2i.ONE * TerrainMap.CELL), frame)
	PixelIcons.draw_unit(ci, Vector2(at + Vector2i(2, 2)), unit, UnitLook.own_ruler)
	badge(ci, at, str(squad), number_col)


## Bramy do wyboru przy Wypadzie (#1205): `chosen` w pełnej ramce, pozostałe z `gates` w przerywanej.
static func sortie_gates(ci: CanvasItem, grid: BuildGrid, gates: Array[int], chosen: int) -> void:
	for id in gates:
		var cells := grid.buildings[id]
		var r := Rect2i(cells.position * TerrainMap.CELL, cells.size * TerrainMap.CELL)
		CastleView.draw_frame(ci, r.grow(1), OUTLINE)
		CastleView.draw_frame(ci, r.grow(-1), OUTLINE)
		if id == chosen:
			CastleView.draw_frame(ci, r, Palette.INK)
		else:
			dashed_frame(ci, r, Palette.INK)


## Pułapka `kind` na kratce `cell`: ikona 6×6 na ciemnym polu w pomarańczowej ramce.
static func trap(ci: CanvasItem, cell: Vector2i, kind: int) -> void:
	var at := cell * TerrainMap.CELL
	ci.draw_rect(Rect2(at.x, at.y, TerrainMap.CELL, TerrainMap.CELL), Color(OUTLINE, 0.7))
	CastleView.draw_frame(ci, Rect2i(at, Vector2i.ONE * TerrainMap.CELL), Palette.TRAP)
	PixelIcons.draw_trap(ci, Vector2(at + Vector2i.ONE), kind)


## Fałszywa pułapka (#448): ikona pułapki w przerywanej ramce w kolorze fałszywych znaczników.
static func decoy_trap(ci: CanvasItem, cell: Vector2i, kind: int) -> void:
	var at := cell * TerrainMap.CELL
	ci.draw_rect(Rect2(at.x, at.y, TerrainMap.CELL, TerrainMap.CELL), Color(OUTLINE, 0.7))
	dashed_frame(ci, Rect2i(at, Vector2i.ONE * TerrainMap.CELL), DECOY)
	PixelIcons.draw_trap(ci, Vector2(at + Vector2i.ONE), kind)


## Fałszywy ślad (#448) oddziału `squad` na kratce `cell`: znacznik miejsca oddziału w przerywanej ramce, a od
## prawdziwego miejsca `from` (NO_POST: bez linii) przerywana kreska.
static func trace(ci: CanvasItem, from: Vector2i, cell: Vector2i, unit: int, squad: int) -> void:
	if from != DefensePlan.NO_POST and from != cell:
		stroke(ci, [AttackPlanner.cell_center_px(from), AttackPlanner.cell_center_px(cell)] as Array[Vector2i], DECOY, 1, false, true)
	var at := cell * TerrainMap.CELL
	ci.draw_rect(Rect2(at.x, at.y, TerrainMap.CELL, TerrainMap.CELL), Color(OUTLINE, 0.7))
	dashed_frame(ci, Rect2i(at, Vector2i.ONE * TerrainMap.CELL), DECOY)
	PixelIcons.draw_unit(ci, Vector2(at + Vector2i(2, 2)), unit, UnitLook.own_ruler)
	badge(ci, at, str(squad), DECOY)


# --- Ekran Obrona -------------------------------------------------------------------------------

## Tryb edycji obrony: strefa wokół donżonu, pętle patroli, miejsca oddziałów z numerem (wybrany na
## wierzchu w ramce tuszu, bez zadania w przygaszonej ramce, zastawione budynkiem na czerwono) i pułapki.
## `squads` to [rodzaj, liczba] oddziałów, `ids` ich id w planie, `selected` indeks wybranego.
## Zasięg (#730): wybranego oddziału strzelców z jego posterunku (badania obrońcy `research`) i, przy
## `tower_reach`, wszystkich wież oraz pierścień dział w Basztach artyleryjskich (#784); pod znacznikami.
## Przy Wypadzie wybranego oddziału (ustawionym albo domyślnym) bramy do wyboru (#1205).
static func defence(ci: CanvasItem, grid: BuildGrid, plan: DefensePlan, squads: Array, ids: Array[int],
		selected: int, research: Research = null, tower_reach: bool = false) -> void:
	zone(ci, DefensePlan.zone(grid), Palette.VALID, 0.1)
	if tower_reach:
		reach(ci, DefensePanel.tower_reach(grid), Palette.SIDE_DEFENDER, is_light(grid))
		reach(ci, DefensePanel.gun_reach(grid, research), Palette.FIRE[2], is_light(grid))
	if selected >= 0 and selected < ids.size():
		reach(ci, DefensePanel.squad_reach(grid, plan, int((squads[selected] as Array)[0]), ids[selected], research),
				Palette.INK, is_light(grid))
	for i in ids.size():
		var o := plan.order_for(ids[i])
		if o != null and o.task == DefensePlan.Task.PATROL and o.post != DefensePlan.NO_POST and i != selected:
			patrol(ci, o.patrol_points(), Palette.THATCH[1])
	if selected >= 0 and selected < ids.size():
		var so := plan.order_for(ids[selected])
		if so != null and so.task == DefensePlan.Task.PATROL and so.post != DefensePlan.NO_POST:
			patrol(ci, so.patrol_points(), Palette.INK)
		if so == null:
			so = DefensePlan.default_order(grid, UnitTypes.unit_class(int((squads[selected] as Array)[0])), grid.age())
		if so != null and so.task == DefensePlan.Task.SORTIE:
			sortie_gates(ci, grid, DefensePlan.sortie_gates(grid), DefensePlan.sortie_gate(grid, so))
	# wybrany oddział na końcu, żeby jego znacznik był na wierzchu (domyślne miejsca bywają wspólne)
	var order: Array[int] = []
	for i in ids.size():
		if i != selected:
			order.append(i)
	if selected >= 0 and selected < ids.size():
		order.append(selected)
	for i in order:
		var o := plan.order_for(ids[i])
		var unit := int((squads[i] as Array)[0])
		var post_cell := plan.post_for(ids[i])
		# oddział bez zadania: miejsce zadania domyślnego jego klasy, w przygaszonej ramce (#20)
		var fallback := o == null
		if fallback:
			var d := DefensePlan.default_order(grid, UnitTypes.unit_class(unit), grid.age())
			post_cell = d.post if d != null else DefensePlan.NO_POST
		if post_cell == DefensePlan.NO_POST:
			continue
		var blocked := not DefensePlan.post_problem(grid, post_cell).is_empty() and not DefensePlan.station_post(grid, post_cell)
		var col: Color = Palette.INK if i == selected else Palette.THATCH[1]
		if fallback and i != selected:
			col = Palette.WOOD[0]
		post(ci, post_cell, unit, i + 1, Palette.ACCENT if blocked else col, Palette.INK if i == selected else Palette.THATCH[1])
	for t in plan.traps:
		trap(ci, t.cell, t.kind)
	for t in plan.decoy_traps:
		decoy_trap(ci, t.cell, t.kind)
	var traced := ids.find(plan.trace_squad) if plan.trace_squad != 0 else -1
	if traced >= 0:
		trace(ci, plan.post_for(plan.trace_squad), plan.trace_cell, int((squads[traced] as Array)[0]), traced + 1)
