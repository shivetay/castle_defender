class_name BattleView
extends Node2D
## Widok bitwy na mapie zamku (#15). Jednostki nie są ludzikami: jeden oddział to ikona klasy
## na ciemnym tle z ramką w kolorze strony, nad ikoną pasek morale (#98) i pod nią pasek zdrowia oddziału.
## Bez liczby jednostek przy odznace: miejsce w oddziale to grupa ludzi (#862, ADR 0121), więc „7” myliło. Pod odznakami efekty (#101): pociski, pył, ogień i dym.
## Symulacja liczy się w stałym kroku (BattleConfig.TICK_HZ) w wątku w tle (WorkerThreadPool, L38), a rysowanie tylko
## czyta jej stan, więc widok nie wpływa na przebieg. Kroki idą paczkami: _physics_process zleca paczkę, a po jej końcu
## pokazuje wynik, a następną zleca dopiero koniec rysowania (albo kolejna klatka obrazu). Dzięki temu nikt nie czyta bitwy,
## którą liczy wątek, a wolny krok dużej bitwy spowalnia ją samą, zamiast zamrażać ekran.
## Spoza widoku stan trwającej bitwy czyta się z `shown`, a `battle` wprost dopiero po jej końcu albo po pause().
## Po teście na telefonie (jednostki „przechodziły przez cały mur”):
## - mapa pod bitwą rysuje stan zniszczeń budynków (states_changed → CastleLayer);
## - odznaka oddziału stoi na jednej z jego jednostek (Battle.squads_view: najbliższej środka), a nie w średniej,
##   która przy oddziale rozdzielonym murem wypadała na murze;
## - każda jednostka ma kropkę w kolorze strony, więc widać, gdzie naprawdę stoją;
## - odznaka, która musiała zejść niżej, żeby nie zasłonić innej, trzyma swój wiersz, dopóki nie zwolni
##   się miejsce na dłużej (SETTLE_FRAMES), zamiast skakać co klatkę.

## Stan zniszczeń budynków zmienił się (id → BuildingTypes.State); mapa ma się przerysować.
signal states_changed(states: Dictionary)

## Ramka oddziału: ikona 5×5 z obwódką 1 px.
const BADGE := PixelIcons.SIZE + 2
const BAR_H := 1
## Wysokość wiersza przy rozsuwaniu odznak: odznaka, pasek i 1 px odstępu.
## Odznaka od góry: pasek morale, ikona, pasek zdrowia.
const ROW := BAR_H + BADGE + BAR_H + 1
## Ile rysowań z rzędu (jedno po kroku symulacji) miejsce bliżej jednostki musi być wolne, zanim odznaka wróci na nie.
const SETTLE_FRAMES := 10
## Kropka jednostki: 2×2 px w kolorze strony.
const DOT := 2
## Pomost strzelecki (#389) i Droga kryta (#1257): o tyle pikseli w bok rysuje się każdy z dwóch strzelców na kratce.
const PLATFORM_DOT_SHIFT := 1
## Podkop (#460): najwięcej tyle pikseli ziemi pod kopanym odcinkiem.
const MINE_HEAP_PX := 4
## Rzędy desek mostu Pontoniera (#1090) na kratce 8×8.
const PONTOON_PLANKS := 4
## Szerokość wieżyczki Bramy z broną (AgeIiiBuildingArt._draw_gate): brona zamyka przejazd między wieżyczkami.
const PORTCULLIS_INSET := 6
## Po tylu mikrosekundach paczka kroków w tle się kończy i widok ją pokazuje, choćby przy x4 należało się więcej kroków.
const STEP_BUDGET_US := 30000
## Tyle mikrosekund jednej klatki obrazu może zająć liczenie pominiętej bitwy (#1157); klatka przy 60 FPS ma 16 700.
const SKIP_BUDGET_US := 12000


## Stan bitwy po ostatniej pokazanej paczce kroków, policzony w tym samym wątku co ona.
class Shown:
	extends RefCounted
	var tick := 0
	var winner: int = Battle.Winner.NONE
	## Odznaki do narysowania (Battle.squads_view): najpierw obrońcy, potem atakujący, i strona każdej.
	var squads: Array[Dictionary] = []
	var sides: Array[int] = []
	## Battle.squad_tally obu stron (indeks Battle.Side).
	var tallies: Array[Array] = [[], []]
	## Battle.ruler_of obu stron (indeks Battle.Side).
	var rulers: Array[String] = ["", ""]
	## Stan zniszczeń (states_of).
	var states: Dictionary = {}
	## Okrzyki generała (BattleShout): czy atak się wycofuje (attack_retreating) i czy właśnie zdobywa donżon.
	var retreating := false
	var capturing := false
	var fx: Array[PackedInt32Array] = []


var battle: Battle
var running := true
## Tempo bitwy (1, 2 albo 4): ile kroków symulacji na krok czasu; samouczek #16 pozwala tylko na to.
var speed := 1
var effects := BattleEffects.new()
## Czas efektów w tickach: w trakcie bitwy to battle.tick, po jej końcu liczy dalej, żeby pociski
## doleciały, a pył opadł, zamiast zastygnąć na ostatniej klatce.
var fx_tick := 0
var _acc_us := 0
## Pominięta bitwa (#260): reszta kroków liczy się bez efektów w kolejnych klatkach, pod zasłoną z pojedynkiem.
var _skipping := false
var shown := Shown.new()
var step_budget_us := STEP_BUDGET_US
var skip_budget_us := SKIP_BUDGET_US
## Zadanie WorkerThreadPool z paczką kroków (-1: bitwa stoi), ile kroków ma najwyżej policzyć i co z niej wyszło.
var _task := -1
var _batch := 0
var _next: Shown
## Klatka obrazu, w której widok pokazał ostatnią paczkę: następną zleca w niej dopiero koniec rysowania.
var _shown_frame := -1
## Ostatni wysłany stan zniszczeń (id → BuildingTypes.State).
var states: Dictionary = {}
## Wiersz odznaki (klucz oddziału → przesunięcie w wierszach) i ile klatek miejsce niżej jest wolne.
var _rows: Dictionary = {}
var _free: Dictionary = {}
## Namiot medyka (#642): lewy górny róg na mapie (px) i czy w ogóle stoi. Bitwa go nie zna.
var tent_at := Vector2i.ZERO
var tent_shown := false


func _ready() -> void:
	if battle != null:
		battle.record_fx = true
		shown = snapshot(battle)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)  # paczka liczy na polach tego widoku


## Stawia namiot medyka przy kratce startu `spawn` na mapie o boku `side` kratek.
func show_tent(spawn: Vector2i, side: int) -> void:
	tent_at = MedicTentArt.origin(spawn, side)
	tent_shown = true


func _physics_process(delta: float) -> void:
	if battle == null or not running or _skipping:
		return
	_acc_us += int(delta * 1000000.0) * speed
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			settle()
		return
	if _shown_frame != Engine.get_process_frames():
		_advance()


## Zleca paczkę należnych kroków, a po końcu bitwy przesuwa czas efektów.
func _advance() -> void:
	var tick_us := 1000000 / BattleConfig.TICK_HZ
	if _acc_us < tick_us:
		return
	@warning_ignore("integer_division")
	_batch = _acc_us / tick_us
	_acc_us %= tick_us
	if battle.winner == Battle.Winner.NONE:
		_task = WorkerThreadPool.add_task(_run_batch)
		return
	fx_tick += _batch
	effects.prune(fx_tick)
	queue_redraw()


## Paczka najwyżej `_batch` kroków (w wątku w tle), z pierwszym zawsze. Gdy telefon nie nadąża, reszta przepada: bitwa
## zwalnia, a kroki są te same, więc wynik też (#1157).
func _run_batch() -> void:
	var start := Time.get_ticks_usec()
	for i in _batch:
		battle.step()
		if battle.winner != Battle.Winner.NONE or Time.get_ticks_usec() - start >= step_budget_us:
			break
	_next = snapshot(battle)


## Czeka na paczkę kroków liczoną w tle i pokazuje jej wynik. Bez paczki nic nie robi.
func settle() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_show(_next)


func _show(next: Shown) -> void:
	shown = next
	_shown_frame = Engine.get_process_frames()
	fx_tick = shown.tick
	effects.add_events(shown.fx)
	effects.prune(fx_tick)
	queue_redraw()
	if shown.states != states:
		states = shown.states
		states_changed.emit(states)


## Stan bitwy `b` do pokazania; zabiera z niej zdarzenia efektów.
static func snapshot(b: Battle) -> Shown:
	var out := Shown.new()
	out.tick = b.tick
	out.winner = b.winner
	for side: int in [Battle.Side.DEFENDER, Battle.Side.ATTACKER]:
		for sq in b.squads_view(side):
			out.squads.append(sq)
			out.sides.append(side)
		out.tallies[side] = b.squad_tally(side)
		out.rulers[side] = b.ruler_of(side)
	out.states = states_of(b)
	out.retreating = attack_retreating(b)
	out.capturing = b.capture_ticks > 0
	out.fx = b.take_fx()
	return out


## Czy wycofuje się większość oddziałów ataku, które są na polu, a żadna rezerwa już nie wejdzie.
static func attack_retreating(b: Battle) -> bool:
	for squad: Vector3i in b.squad_tally(Battle.Side.ATTACKER):
		if squad.z == Battle.SquadState.RESERVE:
			return false
	var routed: Dictionary[int, bool] = {}
	for f in b.fighters:
		if f.side == Battle.Side.ATTACKER and f.alive():
			routed[f.squad] = b.routed(f)
	return routed.values().count(true) * 2 > routed.size()


## Pominięta bitwa czeka na decyzję, kto liczy jej resztę (ADR 0251): symulacja stoi. Odwołuje to start_skip.
func pause() -> void:
	settle()
	running = false


## Szybka bitwa (#260): od następnej klatki liczy resztę bitwy bez efektów do pokazania. Wynik jest ten sam co po
## obejrzeniu, bo kroki symulacji są te same; zmienia się tylko czas oglądania.
func start_skip() -> void:
	settle()
	if battle == null or battle.winner != Battle.Winner.NONE:
		return
	battle.record_fx = false
	_skipping = true


func _process(_delta: float) -> void:
	if _skipping:
		skip_steps()


## Kroki pominiętej bitwy w jednej klatce obrazu: najwyżej `skip_budget_us`, żeby zasłona się ruszała, ale zawsze
## co najmniej jeden. Po ostatnim kroku pokazuje stan końcowy.
func skip_steps() -> void:
	var start := Time.get_ticks_usec()
	battle.step()
	while battle.winner == Battle.Winner.NONE and Time.get_ticks_usec() - start < skip_budget_us:
		battle.step()
	if battle.winner == Battle.Winner.NONE:
		return
	_skipping = false
	battle.take_fx()
	effects = BattleEffects.new()
	_acc_us = 0
	_show(snapshot(battle))


## Stan zniszczeń każdego budynku bitwy, który nie jest już cały (id → BuildingTypes.State).
static func states_of(b: Battle) -> Dictionary:
	var out := {}
	for id: int in b.structures:
		var s: Battle.Structure = b.structures[id]
		var st := BuildingTypes.state_for_hp(s.hp, s.max_hp)
		if st != BuildingTypes.State.INTACT:
			out[id] = st
	return out


func _draw() -> void:
	if battle == null:
		return
	settle()  # rysowanie spoza _show (np. po pokazaniu ukrytego widoku) nie może czytać bitwy w trakcie kroku
	if tent_shown:
		draw_texture(MedicTentArt.texture(), Vector2(tent_at))
	draw_pontoons(self, battle)
	effects.draw(self, battle, fx_tick)
	draw_mines(self, battle)
	draw_portcullis(self, battle)
	var on_platform: Dictionary[int, int] = {}
	for f in battle.fighters:
		if f.alive() and f.aboard == 0:  # jadących w Wieży oblężniczej (#458) nie widać
			var p := dot_origin(f.x, f.y) + platform_offset(battle, f, on_platform)
			draw_rect(Rect2(p.x, p.y, DOT, DOT), side_color(f.side))
	var origins := layout(shown.squads, _rows, _free)
	for i in origins.size():
		draw_squad(self, shown.squads[i], shown.sides[i], origins[i], shown.rulers[shown.sides[i]])
	if running and not _skipping and battle.winner == Battle.Winner.NONE:
		_advance()  # bitwa już narysowana, więc następne kroki nie muszą czekać na kolejną klatkę


## O7 Brona (#443, ADR 0057): na bramie, której brona opadła, w przejeździe między wieżyczkami rysuje się opuszczona
## żelazna krata (pręty co 2 px i poprzeczka), w każdym stanie zniszczeń. Tylko wygląd z Battle.Structure.portcullis.
static func draw_portcullis(ci: CanvasItem, b: Battle) -> void:
	for id: int in b.structures:
		var s: Battle.Structure = b.structures[id]
		if not s.portcullis or s.hp <= 0:
			continue
		var vertical := s.rect.size.y > s.rect.size.x
		var at := s.rect.position * TerrainMap.CELL
		var length := maxi(s.rect.size.x, s.rect.size.y) * TerrainMap.CELL
		for a in range(PORTCULLIS_INSET, length - PORTCULLIS_INSET):
			for across in range(2, 6):
				var col: Color = Palette.SHADOW if a % 2 == 0 or across == 4 else Palette.LIMESTONE[3]
				var p := at + (Vector2i(across, a) if vertical else Vector2i(a, across))
				ci.draw_rect(Rect2(p.x, p.y, 1, 1), col)


## Podkop (#460): pod odcinkiem, pod którym kopią Górnicy, rośnie kupka ziemi, od 1 do MINE_HEAP_PX pikseli w dolnym
## wierszu pierwszej kratki odcinka, w miarę postępu kopania. Nad kropką Miniera (#1090), który zakłada minę, tli się lont.
## Tylko wygląd z Battle.mine_work i Fighter.fuse.
static func draw_mines(ci: CanvasItem, b: Battle) -> void:
	for id: int in b.mine_work:
		var s: Battle.Structure = b.structures.get(id, null)
		if s == null or s.hp <= 0:
			continue
		var limit := Battle.mine_ticks(s.kind)
		@warning_ignore("integer_division")
		var n := 1 + mini(b.mine_work[id], limit - 1) * MINE_HEAP_PX / limit
		var at := s.rect.position * TerrainMap.CELL + Vector2i(1, TerrainMap.CELL - 1)
		for i in n:
			ci.draw_rect(Rect2(at.x + i * 2, at.y, 1, 1), Palette.EARTH[3])
	for f in b.fighters:
		if f.fuse > 0 and f.alive():
			var p := dot_origin(f.x, f.y)
			ci.draw_rect(Rect2(p.x + DOT, p.y - 1, 1, 1), Palette.TRAP)


## Mosty Pontoniera (#1090): deski na kratkach Fosy zalewowej, a na budowanej tyle rzędów, ile już położył. Tylko wygląd
## z Battle.pontoons i Battle.pontoon_progress.
static func draw_pontoons(ci: CanvasItem, b: Battle) -> void:
	for c in b.pontoons:
		_draw_planks(ci, c, PONTOON_PLANKS)
	var work := b.pontoon_progress()
	for c in work:
		@warning_ignore("integer_division")
		_draw_planks(ci, c, work[c] * PONTOON_PLANKS / 100)


## `rows` desek mostu na kratce `c`: deska jasna u góry, ciemna spodem.
static func _draw_planks(ci: CanvasItem, c: Vector2i, rows: int) -> void:
	var at := c * TerrainMap.CELL
	for i in rows:
		ci.draw_rect(Rect2(at.x, at.y + i * 2, TerrainMap.CELL, 1), Palette.WOOD[3])
		ci.draw_rect(Rect2(at.x, at.y + i * 2 + 1, TerrainMap.CELL, 1), Palette.WOOD[1])


## Przesunięcie kropki strzelca na Pomoście strzeleckim (#389): dwaj strzelcy stoją w tej samej kratce, więc
## pierwszy (w kolejności bitwy) rysuje się o PLATFORM_DOT_SHIFT px w lewo, drugi w prawo. `seen` liczy już
## narysowanych na danym Pomoście albo kratce Drogi krytej (#1257, klucz ujemny). Tylko wygląd: symulacja trzyma obu
## w środku kratki.
static func platform_offset(b: Battle, f: Battle.Fighter, seen: Dictionary[int, int]) -> Vector2i:
	var key := f.wall
	var c := f.cell()
	if key == 0 and f.side == Battle.Side.DEFENDER and c == f.post and b.covered_way.has(c):
		key = -1 - c.y * 4096 - c.x
	else:
		var s: Battle.Structure = b.structures.get(f.wall, null)
		if s == null or s.kind != BuildingTypes.Kind.PLATFORM:
			return Vector2i.ZERO
	var n := int(seen.get(key, 0))
	seen[key] = n + 1
	return Vector2i(PLATFORM_DOT_SHIFT if n % 2 == 1 else -PLATFORM_DOT_SHIFT, 0)


## Lewy górny róg kropki jednostki w pozycji (`x`, `y`) w podjednostkach (całe piksele).
static func dot_origin(x: int, y: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(x * TerrainMap.CELL / BattleConfig.SUB - DOT / 2, y * TerrainMap.CELL / BattleConfig.SUB - DOT / 2)


## Miejsca odznak bez nakładania: odznaka, która zachodzi na wcześniejszą, schodzi niżej o jeden
## wiersz (kolejność stała, więc układ też). Tylko wygląd, symulacja tego nie widzi.
## Z pamięcią `rows`/`free` (słowniki widoku, klucz oddziału z Battle.squads_view) odznaka trzyma wiersz
## z poprzedniej klatki, póki jest wolny, a wraca wyżej dopiero, gdy miejsce bliżej jednostki jest
## wolne przez SETTLE_FRAMES rysowań z rzędu. Bez tego dwie mijające się odznaki przeskakiwały nad
## sobą co klatkę (po teście na telefonie).
static func layout(squads: Array[Dictionary], rows: Dictionary = {}, free: Dictionary = {}) -> Array[Vector2i]:
	var placed: Array[Rect2i] = []
	var out: Array[Vector2i] = []
	for sq in squads:
		var key: int = int(sq.get("key", -1))
		var base := Rect2i(badge_origin(sq), badge_size())
		var prev: int = int(rows.get(key, 0))
		var order: Array[int] = [prev]
		for k in squads.size() + 1:
			if k != prev:
				order.append(k)
		var row := order[-1]
		for k in order:
			if _row_free(base, k, placed):
				row = k
				break
		if row == prev and prev > 0:
			var lowest := -1
			for k in prev:
				if _row_free(base, k, placed):
					lowest = k
					break
			if lowest >= 0:
				free[key] = int(free.get(key, 0)) + 1
				if int(free[key]) >= SETTLE_FRAMES:
					row = lowest
					free[key] = 0
			else:
				free[key] = 0
		rows[key] = row
		var r := Rect2i(base.position + Vector2i(0, row * ROW), base.size)
		placed.append(r)
		out.append(r.position)
	return out


static func _row_free(base: Rect2i, row: int, placed: Array[Rect2i]) -> bool:
	var r := Rect2i(base.position + Vector2i(0, row * ROW), base.size)
	for p in placed:
		if p.intersects(r):
			return false
	return true


## Odznaka z paskami morale i zdrowia, w pikselach.
static func badge_size() -> Vector2i:
	return Vector2i(BADGE, ROW - 1)


## Szerokość wypełnienia paska morale (0..BADGE).
static func morale_fill(sq: Dictionary) -> int:
	@warning_ignore("integer_division")
	return clampi(BADGE * int(sq.get("morale", 0)) / BattleConfig.MORALE_MAX, 0, BADGE)


## Kolor paska morale: złoty, a poniżej progu wycofania (`rout`, Battle.rout_morale) w kolorze akcentu.
static func morale_color(sq: Dictionary) -> Color:
	return Palette.ACCENT if int(sq.get("morale", 0)) < int(sq.get("rout", BattleConfig.MORALE_ROUT)) else Palette.THATCH[2]


## Lewy górny róg odznaki oddziału w pikselach mapy (całe piksele, środek na pozycji oddziału).
static func badge_origin(sq: Dictionary) -> Vector2i:
	@warning_ignore("integer_division")
	var px := int(sq["x"]) * TerrainMap.CELL / BattleConfig.SUB
	@warning_ignore("integer_division")
	var py := int(sq["y"]) * TerrainMap.CELL / BattleConfig.SUB
	@warning_ignore("integer_division")
	return Vector2i(px - BADGE / 2, py - BADGE / 2)


## Szerokość wypełnienia paska zdrowia (0..BADGE); żywy oddział ma co najmniej 1 px.
static func hp_fill(sq: Dictionary) -> int:
	var max_hp := maxi(1, int(sq["max_hp"]))
	@warning_ignore("integer_division")
	return clampi(maxi(1, BADGE * int(sq["hp"]) / max_hp), 1, BADGE)


static func side_color(side: int) -> Color:
	return Palette.SIDE_ATTACKER if side == Battle.Side.ATTACKER else Palette.SIDE_DEFENDER


## Kufel 4×4 nad odznaką oddziału, który walczy tylko dzięki odwadze z Karczmy (#525).
static func _draw_mug(ci: CanvasItem, at: Vector2i) -> void:
	ci.draw_rect(Rect2(at.x, at.y, 3, 1), Palette.INK)
	ci.draw_rect(Rect2(at.x, at.y + 1, 3, 3), Palette.THATCH[2])
	ci.draw_rect(Rect2(at.x + 3, at.y + 1, 1, 2), Palette.THATCH[2])


static func draw_squad(ci: CanvasItem, sq: Dictionary, side: int, top: Vector2i, ruler: String) -> void:
	ci.draw_rect(Rect2(top.x, top.y, BADGE, BAR_H), Palette.SHADOW)
	ci.draw_rect(Rect2(top.x, top.y, morale_fill(sq), BAR_H), morale_color(sq))
	if bool(sq.get("courage", false)):
		_draw_mug(ci, top + Vector2i(BADGE / 2 - 2, -5))
	var at := top + Vector2i(0, BAR_H)
	var col := side_color(side)
	ci.draw_rect(Rect2(at.x, at.y, BADGE, BADGE), col)
	ci.draw_rect(Rect2(at.x + 1, at.y + 1, BADGE - 2, BADGE - 2), Palette.SHADOW)
	var unit := int(sq["unit"])
	if bool(sq.get("dismounted", false)):
		PixelIcons.draw_dismounted(ci, Vector2(at + Vector2i.ONE))  # pieszy Dragon (#1255)
	elif PixelIcons.unit_region(unit).has_area():
		PixelIcons.draw_unit(ci, Vector2(at + Vector2i.ONE), unit, ruler)
	else:
		# jednostka bez ikony: pierwsza litera nazwy
		PixelFont.draw_centered(ci, Rect2(at.x, at.y, BADGE, BADGE), Lang.short(UnitTypes.SHORT_NAMES[unit]).left(1), Palette.INK)
	ci.draw_rect(Rect2(at.x, at.y + BADGE, BADGE, BAR_H), Palette.SHADOW)
	ci.draw_rect(Rect2(at.x, at.y + BADGE, hp_fill(sq), BAR_H), Palette.VALID)
