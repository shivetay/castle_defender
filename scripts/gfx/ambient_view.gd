class_name AmbientView
extends Node2D
## Życie zamku (#150, #36): dym z kominów, błyski na wodzie, mieszkańcy przy budynkach, straż
## na murach, łopoczące proporce i pora dnia. Rysuje kilkadziesiąt prostokątów kilka razy na sekundę
## (TICK_HZ), a nie co klatkę, i nie dotyka tekstur terenu ani budynków. To czysta oprawa: czas
## nie wpływa na symulację, a trasy i wzory biorą się z siatki i hash2.
@warning_ignore_start("integer_division")

const TICK_HZ := 8
## Długość cyklu błysku na wodzie i życia kłębu dymu (w tyknięciach).
const GLINT_CYCLE := 32
const SMOKE_LIFE := 24
const PUFFS := 4
## Najwięcej mieszkańców i strażników naraz (koszt rysowania na słabym telefonie).
const MAX_VILLAGERS := 10
const MAX_PATROLS := 4
## Mieszkaniec chodzi pod budynkiem najdalej o tyle kratek w każdą stronę.
const VILLAGER_REACH := 4
## Najdłuższa trasa strażnika w odcinkach muru i najkrótsza, na której w ogóle stoi straż.
const MAX_PATROL_CELLS := 16
const MIN_PATROL_CELLS := 3
## Pora dnia (#36): co ile sekund odświeżyć tint z zegara telefonu.
const TINT_EVERY_S := 10.0
## Klatki kluczowe pory dnia: (minuta doby, indeks w Palette.DAYLIGHT). Noc do 5:00, świt do 8:00,
## dzień do 18:30, zmierzch do 21:30.
const DAY_KEYS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(300, 0), Vector2i(390, 1), Vector2i(480, 2),
		Vector2i(1110, 2), Vector2i(1200, 3), Vector2i(1290, 0), Vector2i(1440, 0)]
## Mieszkańcy siedzą w domach od tej minuty doby do NIGHT_END.
const NIGHT_START := 1290
const NIGHT_END := 300
## Kolory ubrań mieszkańców (z palety epoki I).
const TUNICS: Array[Color] = [Palette.WOOD[2], Palette.THATCH[0], Palette.WATER[1], Palette.EARTH[3]]
## Wóz kupca (#268): WAGON_SIZE px z kołami, kupiec stoi MERCHANT_GAP px na lewo od wozu. Cel dotyku obejmuje
## wóz i kupca z zapasem, co najmniej 12×12 px (CLAUDE.md).
const WAGON_SIZE := Vector2i(14, 9)
const MERCHANT_GAP := 4
const WAGON_HIT_PAD := 2

var grid: BuildGrid
var textures: BuildingTextures
## Mieszkańcy i straż chodzą tylko poza bitwą (main wyłącza je na czas bitwy na własnym zamku).
var life := true
## Stan zniszczeń budynków (id → BuildingTypes.State), żeby zburzony budynek nie łopotał flagą.
var states: Dictionary = {}
## Herold przy Tablicy (#707, ADR 0085): main włącza go, gdy jest wieść nowsza od obejrzanej (NewsBoard.has_news).
var herald := false
## Wóz kupca przy Targu (#268, ADR 0120): main stawia go na czas wizyty (SupabaseClient.is_merchant_here).
var wagon := false
## Pochodnie nocą (#850): main gasi je na mapie celu ataku (plan, powtórka), bo tam nie ma pory dnia.
var torches_shown := true
## Motyw zimy (#729, ADR 0143): woda skuta lodem (bez błysków; na pustyni nie zamarza, #1407) i chłodniejsza pora dnia.
var winter := false
## Padający śnieg nad widokiem zamku (#729): warstwa ekranu pod HUD-em; ustawia main.gd z motywu i zamku na ekranie.
var snowfall := false

## Kratki wody w kubełkach po fazie błysku (hash2 % GLINT_CYCLE): w danym tyknięciu błyszczą tylko
## 3 kubełki, więc rysowanie nie przechodzi po całej rzece (review #191).
var _glints: Array[Array] = []
var _tick := 0
var _time := 0.0
## Trasy liczone przy zmianie zabudowy (_layout_key), a nie w każdym tyknięciu.
var _layout := -1
var _villagers: Array[Vector4i] = []
var _patrols: Array[Array] = []
## Proporce w pikselach mapy: Vector4i(x, y, kierunek, kolor) jak w BuildingTextures.flags.
var _flags: Array[Vector4i] = []
var _tint: CanvasModulate
## Liga proporca na własnym Dworze (#60, ADR 0157); -1 bez proporca.
var pennant_league := -1:
	set(value):
		if value != pennant_league:
			pennant_league = value
			_place_pennant()
var _pennant := LeaguePennant.new()
## Flaga na własnym Dworze (#1069, ADR 0241); -1 bez flagi.
var castle_flag := CastleFlags.NONE:
	set(value):
		if value != castle_flag:
			castle_flag = value
			_place_pennant()
var _castle_flag := CastleFlagView.new()
var _tint_wait := 0.0
## Pochodnie (#850) na osobnej warstwie nad CanvasModulate, żeby nocny tint ich nie przygasił.
var _torch_layer: CanvasLayer
var _torches: TorchLights
var _snow_layer: CanvasLayer
## Lampki świąteczne (#729) na warstwie w pikselach mapy nad nocnym tintem, jak pochodnie.
var _lights_layer: CanvasLayer
var _lights: FairyLights
var _snow: SnowfallView
## Minuta doby wymuszona w wersji debug: `godot --path . -- --hour=22` (test nocy bez czekania).
var _forced_minute := -1


## Kratki wody liczy się raz: teren się nie zmienia.
func setup(g: BuildGrid, t: BuildingTextures) -> void:
	grid = g
	textures = t
	_layout = -1
	_glints.clear()
	for i in GLINT_CYCLE:
		_glints.append([])
	var map := g.terrain
	for y in map.size:
		for x in map.size:
			if map.get_tile(Vector2i(x, y)) == TerrainMap.Tile.WATER:
				var h := PixelCanvas.hash2(x, y, 7)
				_glints[h % GLINT_CYCLE].append(Vector3i(x, y, h))
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--hour="):
				_forced_minute = clampi(arg.trim_prefix("--hour=").to_int(), 0, 23) * 60


## CanvasModulate barwi cały świat (warstwa 0), a HUD na CanvasLayer zostaje w swoich kolorach.
func _ready() -> void:
	_tint = CanvasModulate.new()
	add_child(_tint)
	_torch_layer = CanvasLayer.new()
	_torch_layer.follow_viewport_enabled = true
	add_child(_torch_layer)
	_torches = TorchLights.new()
	_torch_layer.add_child(_torches)
	_lights_layer = CanvasLayer.new()
	_lights_layer.follow_viewport_enabled = true
	add_child(_lights_layer)
	_lights = FairyLights.new()
	_lights_layer.add_child(_lights)
	add_child(_pennant)
	add_child(_castle_flag)
	# śnieg na warstwie 1 jak HUD: Godot rysuje równe warstwy w kolejności drzewa, a main.gd dodaje AmbientView
	# przed warstwą HUD-u, więc HUD (i wyższe: ładowanie, ekran startowy, aktualizacja) przykrywa płatki
	_snow_layer = CanvasLayer.new()
	add_child(_snow_layer)
	_snow = SnowfallView.new()
	_snow_layer.add_child(_snow)
	_update_tint()


func _process(delta: float) -> void:
	_time += delta
	_tint_wait -= delta
	if _tint_wait <= 0.0:
		_update_tint()
	_torch_layer.visible = torches_shown and visible and _torches.strength > 0.0
	_snow_layer.visible = snowfall and visible
	# lampki własnego zamku (jak pochodnie): plan ataku i powtórka rysują swoje w AttackPlanner; w bitwie (life
	# wyłączone) chowają się, bo warstwa leży nad jednostkami, a świeci także w dzień
	_lights_layer.visible = torches_shown and life and visible and not _lights.spots.is_empty()
	_lights.glow = _torches.strength
	var t := int(_time * TICK_HZ)
	if t != _tick:
		_tick = t
		queue_redraw()
		if _torch_layer.visible:
			_torches.tick = t
			_torches.queue_redraw()


func _draw() -> void:
	if grid == null or not torches_shown:  # mapa celu i tak zakrywa własny zamek
		return
	_refresh_layout()
	if not winter or Rulers.has_desert(grid.ruler):
		_draw_glints()
	if life:
		if villagers_out(_minute()):
			_draw_villagers()
		_draw_patrols()
		if herald:
			_draw_herald()
		if wagon:
			_draw_wagon()
	_draw_flags()
	_draw_smoke()


## Błysk: krótka jasna kreska, która przez 3 tyknięcia przesuwa się po kratce wody, w kolorach
## refleksów podłoża (Palette.TERRAIN_WATER, #667, a na pustyni DESERT_WATER).
func _draw_glints() -> void:
	var water := Palette.DESERT_WATER if Rulers.has_desert(grid.ruler) else Palette.TERRAIN_WATER
	var cell := TerrainMap.CELL
	for phase in 3:
		# faza (tick + h) % CYCLE == phase  ⇔  h % CYCLE == (phase - tick) mod CYCLE
		var bucket: Array = _glints[posmod(phase - _tick, GLINT_CYCLE)]
		for g: Vector3i in bucket:
			var h := g.z
			var at := Vector2i(g.x, g.y) * cell + Vector2i(1 + h % 3 + phase, 2 + (h / 3) % 4)
			draw_rect(Rect2(at.x, at.y, 3 - absi(phase - 1), 1), water[3])
			if phase == 1:
				draw_rect(Rect2(at.x + 1, at.y, 1, 1), water[4])


## Dym: kłęby z komina (prawa trzecia część dachu) unoszą się, dryfują na boki i bledną.
func _draw_smoke() -> void:
	for id in grid.draw_order():
		var kind := CastleView.display_kind(grid, id)
		if grid.levels[id] < 1 or not smokes(kind, grid.buildings[id].position):
			continue
		var top := chimney(id)
		var h := PixelCanvas.hash2(id, kind, 13)
		for k in PUFFS:
			var age := (_tick + h + k * SMOKE_LIFE / PUFFS) % SMOKE_LIFE
			var drift := (age / 6 + h) % 3 - 1 + age / 8
			var size := 3 - age * 3 / SMOKE_LIFE
			var alpha := 0.95 - 0.03 * float(age)
			var at := Vector2i(top.x + drift - size / 2, top.y - age / 2 - size)
			# szary dym z dwóch kolorów palety: jasna ziemia przykryta do połowy szaroniebieską wodą
			draw_rect(Rect2(at.x, at.y, size, size), Color(Palette.EARTH[3], alpha))
			draw_rect(Rect2(at.x, at.y, size, size), Color(Palette.WATER[2], alpha * 0.5))


## Czy budynek dymi: Dwór i smolarnia zawsze, chaty i warsztaty co drugi (z hasha pozycji).
static func smokes(kind: int, cell: Vector2i) -> bool:
	if kind == BuildingTypes.Kind.MANOR or kind == BuildingTypes.Kind.TAR_KILN:
		return true
	return BuildingArt.can_lean(kind) and PixelCanvas.hash2(cell.x, cell.y, 31) % 2 == 0


## Wylot komina w pikselach mapy: w prawej trzeciej części dachu, tuż za kalenicą (BuildingArt.chimney_at).
func chimney(id: int) -> Vector2i:
	var kind := grid.kinds[id]
	var lean := CastleView.lean_of(grid, id)
	var used := textures.styled(grid.ruler).used_rect(kind, grid.levels[id], BuildingTypes.State.INTACT, 0, false, lean, grid.cells_of(id))
	var origin := CastleView.draw_origin(grid, id)
	return origin + BuildingArt.chimney_at(used)


# --- Pora dnia (#36) ---------------------------------------------------------------------------

## Minuta doby z zegara telefonu (czas lokalny) albo wymuszona w wersji debug.
func _minute() -> int:
	if _forced_minute >= 0:
		return _forced_minute
	var now := Time.get_datetime_dict_from_system()
	return int(now["hour"]) * 60 + int(now["minute"])


func _update_tint() -> void:
	_tint_wait = TINT_EVERY_S
	if _tint != null:
		_tint.color = tint_at(_minute(), winter)
		_snow.modulate = _tint.color
		_torches.strength = TorchLights.strength_at(_minute())


## Tint świata o danej minucie doby: płynne przejście między klatkami DAY_KEYS; zimą razy Palette.WINTER_TINT.
static func tint_at(minute: int, cold: bool = false) -> Color:
	var m := posmod(minute, 1440)
	var c := Palette.NIGHT_TINT
	for i in range(1, DAY_KEYS.size()):
		var b := DAY_KEYS[i]
		if m <= b.x:
			var a := DAY_KEYS[i - 1]
			var t := float(m - a.x) / float(b.x - a.x)
			c = Palette.DAYLIGHT[a.y].lerp(Palette.DAYLIGHT[b.y], t)
			break
	return c * Palette.WINTER_TINT if cold else c


## Czy mieszkańcy są na dworze (nocą siedzą w domach, straż chodzi dalej).
static func villagers_out(minute: int) -> bool:
	var m := posmod(minute, 1440)
	return m >= NIGHT_END and m < NIGHT_START


# --- Trasy mieszkańców i straży (#36) ----------------------------------------------------------

## Klucz zabudowy: zmienia się, gdy budynek przybywa, znika, zmienia rodzaj albo poziom (proporzec
## pojawia się na poziomie 5 i zmienia z epoką, review #286). Do tego władca (kolor proporców wikinga, #1215) i stan zniszczeń (flagi znikają
## ze zburzonych budynków).
func _layout_key() -> int:
	var k := grid.levels.size()
	for id in grid.levels:
		k = (k * 31 + id * 7 + grid.levels[id] * 3 + grid.kinds[id] * 101) & 0x7fffffff
	return (k * 131 + states.hash() + grid.ruler.hash()) & 0x7fffffff


func _refresh_layout() -> void:
	var k := _layout_key()
	if k == _layout:
		return
	_layout = k
	_villagers = villager_routes(grid)
	_patrols = patrol_paths(grid)
	_flags = _flag_spots()
	_place_pennant()
	if _torches != null:
		_torches.spots = TorchLights.spots_of(grid, textures, states)
		_lights.spots = FairyLights.spots_of(grid, textures, states)
		_lights.queue_redraw()


func _place_pennant() -> void:
	if grid != null:
		_pennant.show_at(LeaguePennant.spot_of(grid, states), pennant_league)
		_castle_flag.show_at(CastleFlagView.spot_of(grid, states), castle_flag)


## Trasy mieszkańców: Vector4i(pierwsza kratka x, ostatnia kratka x, wiersz y, hash). Dwa na trzy gotowe
## domy i warsztaty (z hasha pozycji) mają mieszkańca, który chodzi tam i z powrotem po wolnych kratkach
## pod budynkiem (albo nad nim, gdy pod spodem nie ma miejsca), nigdy przez budynek ani wodę.
static func villager_routes(g: BuildGrid) -> Array[Vector4i]:
	var routes: Array[Vector4i] = []
	for id in g.draw_order():
		if routes.size() >= MAX_VILLAGERS:
			break
		var kind := CastleView.display_kind(g, id)
		if g.levels[id] < 1 or not _has_folk(kind):
			continue
		var r := g.buildings[id]
		var h := PixelCanvas.hash2(r.position.x, r.position.y, 41)
		if h % 3 == 0:
			continue
		var cx := r.position.x + r.size.x / 2
		for y: int in [r.end.y, r.position.y - 1]:
			var span := _free_span(g, Vector2i(cx, y))
			if span.y - span.x >= 1:
				routes.append(Vector4i(span.x, span.y, y, h))
				break
	return routes


## Domy i warsztaty: tam, gdzie ktoś mieszka albo pracuje (bez umocnień, wież i pól).
static func _has_folk(kind: int) -> bool:
	return kind == BuildingTypes.Kind.MANOR or BuildingArt.can_lean(kind) or kind in [
			BuildingTypes.Kind.FARM, BuildingTypes.Kind.WELL, BuildingTypes.Kind.QUARRY]


## Wolne kratki w wierszu wokół `c` (najdalej VILLAGER_REACH): Vector2i(pierwsza x, ostatnia x),
## albo (1, 0), gdy samo `c` nie jest wolne.
static func _free_span(g: BuildGrid, c: Vector2i) -> Vector2i:
	if not _walkable(g, c):
		return Vector2i(1, 0)
	var x0 := c.x
	var x1 := c.x
	while c.x - x0 < VILLAGER_REACH and _walkable(g, Vector2i(x0 - 1, c.y)):
		x0 -= 1
	while x1 - c.x < VILLAGER_REACH and _walkable(g, Vector2i(x1 + 1, c.y)):
		x1 += 1
	return Vector2i(x0, x1)


static func _walkable(g: BuildGrid, c: Vector2i) -> bool:
	var n := g.terrain.size
	if c.x < 0 or c.y < 0 or c.x >= n or c.y >= n:
		return false
	return g.building_at(c) == 0 and g.terrain.get_tile(c) != TerrainMap.Tile.WATER


## Trasy straży: po jednej na każdy ciąg gotowych odcinków wału i palisady z co najmniej
## MIN_PATROL_CELLS odcinkami. Strażnik zaczyna na końcu linii (na pierścieniu w kratce o najmniejszym
## hashu) i idzie po sąsiednich odcinkach, najdalej MAX_PATROL_CELLS. Kratki w kolejności marszu.
static func patrol_paths(g: BuildGrid) -> Array[Array]:
	var walls: Dictionary[Vector2i, bool] = {}
	var order: Array[Vector2i] = []
	for id in g.draw_order():
		if BuildingTypes.is_wall_line(g.kinds[id]) and g.levels[id] >= 1:
			walls[g.buildings[id].position] = true
			order.append(g.buildings[id].position)
	var seen: Dictionary[Vector2i, bool] = {}
	var paths: Array[Array] = []
	for first in order:
		if paths.size() >= MAX_PATROLS:
			break
		if seen.has(first):
			continue
		var part := _component(first, walls, seen)
		if part.size() < MIN_PATROL_CELLS:
			continue
		var path := _walk(_patrol_start(part, walls), walls)
		if path.size() >= MIN_PATROL_CELLS:
			paths.append(path)
	return paths


const _DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


static func _component(first: Vector2i, walls: Dictionary[Vector2i, bool], seen: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var part: Array[Vector2i] = [first]
	seen[first] = true
	var i := 0
	while i < part.size():
		for d in _DIRS:
			var n := part[i] + d
			if walls.has(n) and not seen.has(n):
				seen[n] = true
				part.append(n)
		i += 1
	return part


static func _degree(c: Vector2i, walls: Dictionary[Vector2i, bool]) -> int:
	var n := 0
	for d in _DIRS:
		if walls.has(c + d):
			n += 1
	return n


## Początek trasy: koniec linii (odcinek z jednym sąsiadem) o najmniejszym hashu, a bez końców
## (pierścień) dowolna kratka o najmniejszym hashu.
static func _patrol_start(part: Array[Vector2i], walls: Dictionary[Vector2i, bool]) -> Vector2i:
	var best := part[0]
	var best_score := -1
	for c in part:
		var score := PixelCanvas.hash2(c.x, c.y, 43) + (0 if _degree(c, walls) == 1 else 0x40000000)
		if best_score < 0 or score < best_score:
			best = c
			best_score = score
	return best


## Marsz po linii: zawsze do pierwszego nieodwiedzonego sąsiada (N, E, S, W), aż do końca albo limitu.
static func _walk(start: Vector2i, walls: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var path: Array[Vector2i] = [start]
	var visited: Dictionary[Vector2i, bool] = {start: true}
	while path.size() < MAX_PATROL_CELLS:
		var next := Vector2i(-1, -1)
		for d in _DIRS:
			var n := path[-1] + d
			if walls.has(n) and not visited.has(n):
				next = n
				break
		if next.x < 0:
			break
		visited[next] = true
		path.append(next)
	return path


## Proporce wszystkich budynków w pikselach mapy, z tekstur w obecnym stanie zniszczeń.
func _flag_spots() -> Array[Vector4i]:
	var spots: Array[Vector4i] = []
	for id in grid.draw_order():
		var kind := CastleView.display_kind(grid, id)
		if grid.levels[id] < 1:
			continue
		var lean := CastleView.lean_of(grid, id)
		var fl := textures.styled(grid.ruler).flags(kind, CastleView.display_level(grid, id), int(states.get(id, BuildingTypes.State.INTACT)),
				grid.wall_mask(id), grid.is_vertical(id), lean, grid.cells_of(id))
		if fl.is_empty():
			continue
		var origin := CastleView.draw_origin(grid, id)
		for f: Vector4i in fl:
			spots.append(Vector4i(origin.x + f.x, origin.y + f.y, f.z, f.w))
	return spots


# --- Rysowanie życia (#36) ---------------------------------------------------------------------

## Mieszkaniec: głowa 1 px, tunika 2×2 i krok co drugie tyknięcie. Chodzi 8 px/s tam i z powrotem.
func _draw_villagers() -> void:
	var cell := TerrainMap.CELL
	for v in _villagers:
		var x0 := v.x * cell + 1
		var span := (v.y - v.x + 1) * cell - 4
		var p := (_tick + v.w) % (2 * span)
		var right := p < span
		var x := x0 + (p if right else 2 * span - p)
		var y := v.z * cell + 2 + v.w % 3
		_draw_person(Vector2i(x, y), right, TUNICS[v.w % TUNICS.size()])


## Strażnik: jak mieszkaniec, w ciemnej tunice i z włócznią. Maszeruje 4 px/s po koronie muru.
func _draw_patrols() -> void:
	var cell := TerrainMap.CELL
	for i in _patrols.size():
		var path: Array = _patrols[i]
		var length := (path.size() - 1) * cell
		var h := PixelCanvas.hash2(i, path.size(), 47)
		var p := (_tick / 2 + h) % (2 * length)
		var dist := p if p < length else 2 * length - p
		var seg := mini(dist / cell, path.size() - 2)
		var a: Vector2i = path[seg]
		var b: Vector2i = path[seg + 1]
		var at := a * cell + Vector2i(3, 2) + (b - a) * (dist - seg * cell)
		var forward := p < length
		_draw_person(at, (b.x > a.x) == forward if b.x != a.x else forward, Palette.WATER[0])
		draw_rect(Rect2(at.x + 2, at.y - 1, 1, 3), Palette.WOOD[1])  # drzewce włóczni
		draw_rect(Rect2(at.x + 2, at.y - 2, 1, 1), Palette.THATCH[2])  # grot


## Miejsce herolda w pikselach mapy: przed deską Tablicy (od południa, przy lewym słupku), albo (-1, -1) bez Tablicy.
static func herald_spot(g: BuildGrid) -> Vector2i:
	var id := g.notice_board_id()
	if id == 0:
		return Vector2i(-1, -1)
	var r := g.buildings[id]
	return Vector2i(r.position.x * TerrainMap.CELL + 5, r.end.y * TerrainMap.CELL - 1)


## Herold (#707): stoi przed Tablicą w czerwonym kaftanie i czyta z rozwiniętego zwoju; co pół sekundy unosi
## i opuszcza zwój (dwie klatki). Nie chodzi, więc stopy stoją w miejscu.
func _draw_herald() -> void:
	var at := herald_spot(grid)
	if at.x < 0:
		return
	var up := (_tick / 4) % 2 == 0
	draw_rect(Rect2(at.x, at.y + 4, 4, 1), Color(Palette.SHADOW, 0.35))
	draw_rect(Rect2(at.x + 1, at.y + 1, 2, 3), Palette.ACCENT)  # kaftan
	draw_rect(Rect2(at.x + 1, at.y + 2, 2, 1), Palette.THATCH[2])  # pas
	draw_rect(Rect2(at.x + 1, at.y, 2, 1), Palette.SKIN)  # głowa
	draw_rect(Rect2(at.x + 1, at.y - 1, 2, 1), Palette.WOOD[0])  # czapka
	draw_rect(Rect2(at.x + 1, at.y + 4, 1, 1), Palette.WOOD[0])
	draw_rect(Rect2(at.x + 2, at.y + 4, 1, 1), Palette.WOOD[0])
	# zwój w obu dłoniach: wyżej rozwinięty na 3 px, niżej przy pasie
	var sy := at.y + (0 if up else 1)
	draw_rect(Rect2(at.x + 3, sy, 2, 3 if up else 2), Palette.PLASTER[1])
	draw_rect(Rect2(at.x + 3, sy, 2, 1), Palette.PLASTER[0])


## Miejsce wozu kupca w pikselach mapy (lewy górny róg budy): w prawym dolnym rogu Targu, kołami na jego dolnej
## krawędzi, albo (-1, -1) bez Targu.
static func wagon_spot(g: BuildGrid) -> Vector2i:
	var id := g.market_id()
	if id == 0:
		return Vector2i(-1, -1)
	var r := g.buildings[id]
	return Vector2i(r.end.x * TerrainMap.CELL - WAGON_SIZE.x - 1, r.end.y * TerrainMap.CELL - WAGON_SIZE.y)


## Cel dotyku wozu z kupcem w pikselach mapy; pusty bez Targu.
static func wagon_rect(g: BuildGrid) -> Rect2:
	var at := wagon_spot(g)
	if at.x < 0:
		return Rect2()
	var r := Rect2(Vector2(at.x - MERCHANT_GAP, at.y), Vector2(WAGON_SIZE.x + MERCHANT_GAP, WAGON_SIZE.y))
	return r.grow(WAGON_HIT_PAD)


## Wóz kupca (#268): buda z płótna z czerwonym pasem, skrzynia z desek, dwa koła i dyszel, a obok kupiec w żółtym
## kaftanie, który co pół sekundy macha ręką (dwie klatki). Wóz stoi, więc koła się nie kręcą.
func _draw_wagon() -> void:
	var at := wagon_spot(grid)
	if at.x < 0:
		return
	draw_rect(Rect2(at.x + 1, at.y + 8, 12, 1), Color(Palette.SHADOW, 0.35))
	# buda: łuk płótna, jaśniejszy wierzch, czerwony pas kupca
	draw_rect(Rect2(at.x + 3, at.y, 7, 1), Palette.PLASTER[0])
	draw_rect(Rect2(at.x + 2, at.y + 1, 9, 3), Palette.PLASTER[1])
	draw_rect(Rect2(at.x + 3, at.y + 1, 7, 1), Palette.PLASTER[0])
	draw_rect(Rect2(at.x + 6, at.y, 1, 4), Palette.ACCENT)
	# skrzynia z desek i dyszel
	draw_rect(Rect2(at.x + 1, at.y + 4, 11, 3), Palette.WOOD[2])
	draw_rect(Rect2(at.x + 1, at.y + 4, 11, 1), Palette.WOOD[3])
	draw_rect(Rect2(at.x + 1, at.y + 6, 11, 1), Palette.WOOD[1])
	draw_rect(Rect2(at.x + 12, at.y + 6, 2, 1), Palette.WOOD[1])
	# koła z piastą
	for wx: int in [2, 8]:
		draw_rect(Rect2(at.x + wx, at.y + 6, 3, 2), Palette.WOOD[0])
		draw_rect(Rect2(at.x + wx + 1, at.y + 6, 1, 1), Palette.THATCH[0])
	# kupiec
	var m := Vector2i(at.x - MERCHANT_GAP, at.y + 4)
	draw_rect(Rect2(m.x, m.y + 4, 3, 1), Color(Palette.SHADOW, 0.35))
	draw_rect(Rect2(m.x, m.y + 1, 2, 2), Palette.THATCH[2])  # kaftan
	draw_rect(Rect2(m.x, m.y, 2, 1), Palette.SKIN)  # głowa
	draw_rect(Rect2(m.x, m.y - 1, 2, 1), Palette.ACCENT)  # czapka
	draw_rect(Rect2(m.x, m.y + 3, 1, 1), Palette.WOOD[0])
	draw_rect(Rect2(m.x + 1, m.y + 3, 1, 1), Palette.WOOD[0])
	var wave := (_tick / 4) % 2 == 0
	draw_rect(Rect2(m.x + 2, m.y - 1 if wave else m.y + 1, 1, 2), Palette.SKIN)  # ręka: macha albo opuszczona


func _draw_person(at: Vector2i, right: bool, tunic: Color) -> void:
	draw_rect(Rect2(at.x + 1, at.y + 3, 2, 1), Color(Palette.SHADOW, 0.35))
	draw_rect(Rect2(at.x, at.y + 1, 2, 2), tunic)
	draw_rect(Rect2(at.x + (1 if right else 0), at.y, 1, 1), Palette.SKIN)
	draw_rect(Rect2(at.x + _tick % 2, at.y + 3, 1, 1), Palette.WOOD[0])


## Łopotanie proporca w 4 klatkach: spokojny (jak tekstura), fala w środku płachty, płachta
## wyprostowana (wcięcie wypełnione, koniec dłuższy o piksel) i opadający koniec.
func _draw_flags() -> void:
	for f in _flags:
		var col := BuildingTextures.flag_color(f.w)
		var d := f.z
		match (_tick / 2 + PixelCanvas.hash2(f.x, f.y, 17)) % 4:
			1:
				draw_rect(Rect2(f.x + d, f.y, 1, 1), Color(Palette.SHADOW, 0.35))
			2:
				draw_rect(Rect2(f.x + 2 * d, f.y + 1, 1, 1), BuildingTextures.flag_low(f.w))
				draw_rect(Rect2(f.x + 3 * d, f.y, 1, 1), col)
			3:
				draw_rect(Rect2(f.x + 2 * d, f.y, 1, 1), Color(Palette.SHADOW, 0.35))
				draw_rect(Rect2(f.x + 2 * d, f.y + 1, 1, 1), BuildingTextures.flag_low(f.w))
