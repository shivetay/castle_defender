class_name AttackSide
extends RefCounted
## Strona startu ataku (#601, ADR 0084): krawędź mapy, z której wchodzi armia atakującego.
##
## Strona domyślna to krawędź z drogą wejścia (BotCastle.edge_road); bez wyboru atak startuje dokładnie z tej
## kratki, więc stare ataki i powtórki się nie zmieniają. Pierwszy start gracz wybiera na dowolnej stronie z lądem,
## także bez zwiadu (#834, ADR 0110). Zwiad daje drugi start (AttackPlan.side2) na stronie odsłoniętej: prostokąt
## zabudowy dzielą jego przekątne na 4 trójkąty (N, E, S, W), a strona jest odsłonięta, gdy obszar zwiadu zachodzi
## na jej trójkąt (polem większym od zera). Serwer liczy to samo w liczbach całkowitych (`private.side_revealed`,
## migracja `*_attack_side.sql`). Na zamkach-botach jest tylko pierwszy start.
##
## Kratka startu na stronie innej niż domyślna: pierwsza kratka drogi (PATH) na tej krawędzi, a bez drogi
## kratka lądu (nie woda) najbliżej środka krawędzi, szukana od środka naprzemiennie w obie strony. Strona,
## której cała krawędź to woda, jest niedostępna; gdyby mimo to przyszła z serwera, atak idzie z drogi.

enum Side { NORTH, EAST, SOUTH, WEST }

## Nazwy stron w interfejsie („Start: Północ”).
const NAMES: Array[String] = ["Północ", "Wschód", "Południe", "Zachód"]
## Brak kratki startu (cała krawędź w wodzie).
const NONE := Vector2i(-1, -1)
## Pierwsza wersja symulacji ze stroną startu (kod wersji gry, ADR 0008): wydanie po 0.10.0. Starsza wersja
## gry nie zna pola `side`, więc serwer odrzuca stronę ze starszą wersją (`unsupported_version`).
const SIM_VERSION := 1001
## Pierwsza wersja symulacji z drugim startem (#834): wydanie po 0.11.0. Starszy pack nie zna pola `side2`, więc
## serwer odrzuca drugi start ze starszą wersją (`unsupported_version`).
const SECOND_SIM_VERSION := 1101
## Przypadki odsłonięcia wspólne z testem pgTAP `attack_side_test.sql` (private.side_revealed):
## [zabudowa, obszar zwiadu, strona, czy odsłonięta].
const SERVER_CASES: Array = [
	[Rect2i(0, 0, 5, 5), Rect2i(0, 0, 1, 1), Side.NORTH, true],
	[Rect2i(0, 0, 5, 5), Rect2i(0, 0, 1, 1), Side.WEST, true],
	[Rect2i(0, 0, 5, 5), Rect2i(0, 0, 1, 1), Side.SOUTH, false],
	[Rect2i(0, 0, 5, 5), Rect2i(0, 0, 1, 1), Side.EAST, false],
	[Rect2i(0, 0, 5, 5), Rect2i(2, 4, 1, 1), Side.SOUTH, true],
	[Rect2i(0, 0, 5, 5), Rect2i(2, 4, 1, 1), Side.EAST, false],
	[Rect2i(10, 10, 20, 6), Rect2i(10, 12, 2, 2), Side.WEST, true],
	[Rect2i(10, 10, 20, 6), Rect2i(10, 12, 2, 2), Side.NORTH, false],
	[Rect2i(10, 10, 20, 6), Rect2i(28, 15, 2, 1), Side.EAST, true],
	[Rect2i(10, 10, 8, 8), Rect2i(0, 0, 10, 10), Side.NORTH, false],
	[Rect2i(10, 10, 8, 8), Rect2i(16, 0, 4, 11), Side.EAST, true],
	[Rect2i(10, 10, 8, 8), Rect2i(16, 0, 4, 11), Side.SOUTH, false],
]


## Strony odsłonięte obszarem zwiadu `region` na zabudowie `box` (rosnąco: N, E, S, W). Liczy w podwojonych
## współrzędnych względem środka zabudowy, żeby środek nieparzystego boku był liczbą całkowitą. Dla każdej
## strony bierze punkt obszaru (przyciętego do zabudowy) najgłębiej w jej trójkącie: brzeg obszaru od strony
## krawędzi i współrzędną najbliższą środka wzdłuż krawędzi.
static func revealed(box: Rect2i, region: Rect2i) -> Array[int]:
	var out: Array[int] = []
	if not box.has_area() or not region.has_area():
		return out
	var x0 := maxi(region.position.x, box.position.x)
	var x1 := mini(region.end.x, box.end.x)
	var y0 := maxi(region.position.y, box.position.y)
	var y1 := mini(region.end.y, box.end.y)
	if x0 >= x1 or y0 >= y1:
		return out
	var w := box.size.x
	var h := box.size.y
	var cx := 2 * box.position.x + w
	var cy := 2 * box.position.y + h
	var near_x := clampi(cx, 2 * x0, 2 * x1) - cx
	var near_y := clampi(cy, 2 * y0, 2 * y1) - cy
	if -(2 * y0 - cy) * w - absi(near_x) * h > 0:
		out.append(Side.NORTH)
	if (2 * x1 - cx) * h - absi(near_y) * w > 0:
		out.append(Side.EAST)
	if (2 * y1 - cy) * w - absi(near_x) * h > 0:
		out.append(Side.SOUTH)
	if -(2 * x0 - cx) * h - absi(near_y) * w > 0:
		out.append(Side.WEST)
	return out


## Strona z drogą wejścia (BotCastle.edge_road); droga w rogu należy do krawędzi w kolejności edge_road
## (dolna, górna, lewa, prawa), a bez drogi to południe.
static func default_side(terrain: TerrainMap) -> int:
	var road := BotCastle.edge_road(terrain)
	var last := terrain.size - 1
	if road.y == last:
		return Side.SOUTH
	if road.y == 0:
		return Side.NORTH
	if road.x == 0:
		return Side.WEST
	if road.x == last:
		return Side.EAST
	return Side.SOUTH


## Kratka `i` (0..size-1) krawędzi strony `side`.
static func _edge(size: int, side: int, i: int) -> Vector2i:
	var last := size - 1
	match side:
		Side.NORTH:
			return Vector2i(i, 0)
		Side.EAST:
			return Vector2i(last, i)
		Side.SOUTH:
			return Vector2i(i, last)
	return Vector2i(0, i)


## Czy kratka `c` leży na krawędzi strony `side` mapy `size`×`size`.
static func on_edge(size: int, c: Vector2i, side: int) -> bool:
	match side:
		Side.NORTH:
			return c.y == 0
		Side.EAST:
			return c.x == size - 1
		Side.SOUTH:
			return c.y == size - 1
		Side.WEST:
			return c.x == 0
	return false


## Kratka startu na krawędzi strony `side` albo NONE, gdy cała krawędź to woda. Strona domyślna: dokładnie
## BotCastle.edge_road.
static func edge_cell(terrain: TerrainMap, side: int) -> Vector2i:
	if side < Side.NORTH or side > Side.WEST:
		return NONE
	if side == default_side(terrain):
		return BotCastle.edge_road(terrain)
	var n := terrain.size
	for i in n:
		var c := _edge(n, side, i)
		if terrain.get_tile(c) == TerrainMap.Tile.PATH:
			return c
	@warning_ignore("integer_division")
	var mid := n / 2
	if terrain.is_walkable(_edge(n, side, mid)):
		return _edge(n, side, mid)
	for d in range(1, n):
		for i: int in [mid - d, mid + d]:
			if i >= 0 and i < n and terrain.is_walkable(_edge(n, side, i)):
				return _edge(n, side, i)
	return NONE


## Wejście armii w bitwie przy stronie planu `side` (-1: domyślna): kratka strony, a strona bez lądu albo spoza
## zakresu daje drogę wejścia, jak bez wyboru.
static func start_cell(terrain: TerrainMap, side: int) -> Vector2i:
	var c := edge_cell(terrain, side) if side >= 0 else NONE
	return c if c != NONE else BotCastle.edge_road(terrain)


## Strony pierwszego startu (rosnąco, #834): każda z kratką startu, bez względu na zwiad.
static func available(terrain: TerrainMap) -> Array[int]:
	var out: Array[int] = []
	for side in NAMES.size():
		if edge_cell(terrain, side) != NONE:
			out.append(side)
	return out


## Strony drugiego startu (rosnąco, #834): z listy `open` (odsłonięte zwiadem), z kratką startu, inne niż pierwszy
## start `first` (AttackSide.current).
static func second_options(terrain: TerrainMap, open: Array[int], first: int) -> Array[int]:
	var out: Array[int] = []
	for side in NAMES.size():
		if side != first and open.has(side) and edge_cell(terrain, side) != NONE:
			out.append(side)
	return out


## Następny drugi start (#834) po `current`: brak (-1), potem strony z `options` po kolei i znów brak.
static func next_second(options: Array[int], current: int) -> int:
	var i := options.find(current)
	if current < 0 or i < 0:
		return options[0] if not options.is_empty() else -1
	return options[i + 1] if i + 1 < options.size() else -1


## Kratka drugiego startu (#834) albo NONE: bez drugiego startu, strona bez lądu albo ta sama kratka co pierwszy
## start `first_cell` (wtedy wszyscy wchodzą z pierwszego).
static func second_cell(terrain: TerrainMap, side2: int, first_cell: Vector2i) -> Vector2i:
	var c := edge_cell(terrain, side2) if side2 >= 0 else NONE
	return NONE if c == first_cell else c


## Strona po `current` na liście `sides` (po ostatniej pierwsza; spoza listy: pierwsza).
static func next(sides: Array[int], current: int) -> int:
	if sides.is_empty():
		return current
	var i := sides.find(current)
	return sides[(i + 1) % sides.size()] if i >= 0 else sides[0]


## Bieżąca strona planu `plan` na terenie `terrain` (bez wyboru: domyślna).
static func current(plan: AttackPlan, terrain: TerrainMap) -> int:
	return plan.side if plan.side >= 0 else default_side(terrain)


## Ustawia stronę planu; strona domyślna to brak pola (-1), więc plan bez zmiany strony wygląda jak dotąd.
static func choose(plan: AttackPlan, terrain: TerrainMap, side: int) -> void:
	plan.side = -1 if side == default_side(terrain) or side < 0 or side > Side.WEST else side
