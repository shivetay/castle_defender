class_name ResultPanel
extends Node2D
## Okno wyniku ataku (#99) na środku ekranu: tytuł, 3 cele jako skrzyżowane miecze (#580; zdobyte złote,
## brakujące ciemne), procent zniszczeń, czy atak szedł ze zwiadem (#576), które cele spełniono, łup (np. „50 Dr 50 Ka”), polegli,
## ranni, którzy wrócili do oddziałów (#108), i odblokowany zamek. Dalej zamyka okno. Okno samo obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
## Raport obrony (#29, po powtórce): ten sam układ z perspektywy obrońcy, czyli miecze atakującego,
## stracony łup z serwera i przycisk Do obrony, który od razu otwiera ustawienia obrony.
@warning_ignore_start("integer_division")

signal closed

## Szerokość okna i wysokość przy najdłuższym raporcie (MAX_LINES linii); krótszy raport daje niższe okno (#673).
const SIZE := Vector2(240, 150)
const MAX_LINES := 9
## Pierwsza linia raportu, odstęp między liniami i odstęp ostatniej linii od przycisku.
const LINES_Y := 34
const LINE_STEP := PixelFont.LINE + 2
const BUTTON_GAP := 4
const BUTTON := Vector2(64, 16)
const WIN_TITLE := "Zamek zdobyty!"
const LOSS_TITLE := "Atak odparty"
const CLOSE_LABEL := "Dalej"
const DEFENSE_WIN_TITLE := "Wróg zdobył zamek"
const DEFENSE_LOSS_TITLE := "Obrona udana"
const DEFENSE_LABEL := "Do obrony"
## Skrzyżowane miecze 9×9 za każdy cel (#580): ostrza od górnych rogów krzyżują się na środku, niżej
## jelce, rękojeści i głowice w dolnych rogach. '#' to piksel miecza.
const SWORDS: Array[String] = ["#.......#", ".#.....#.", "..#...#..", "...#.#...", "....#....", ".#.#.#.#.",
		"..#...#..", ".#.#.#.#.", "#.......#"]
const SWORDS_W := 9
const SWORDS_H := 9
const SWORDS_GAP := 6
## Odstęp tytułu od górnej krawędzi okna (pod ramką, #673).
const TITLE_Y := 9
## Odstęp mieczy od górnej krawędzi okna (pod tytułem, nad liniami od LINES_Y).
const ICON_Y := 22

var result: BattleResult
## Łup, który faktycznie wszedł do magazynu (po limicie).
var got: Array[int] = []
var fallen := 0
## Ranni, którzy po bitwie wrócili do oddziałów (#108, U2 Zielarstwo); 0: bez linii.
var healed := 0
## Np. „Odblokowany: 2. Bobrowa Wola”; pusty, gdy nic się nie odblokowało.
var unlock_text := ""
## Raport obrony (#29): tytuł i łup z perspektywy obrońcy, przycisk Do obrony.
var defender := false
## Np. „Atak ze zwiadem (35%)” (#576, Scouting.result_note); pusty: bez linii (raport obrony, poprawka wyniku).
var scout_text := ""

var _pressed := false


func show_result(r: BattleResult, gained: Array[int], fallen_count: int, unlock: String, scout: String = "",
		healed_count: int = 0) -> void:
	result = r
	got = gained
	fallen = fallen_count
	healed = healed_count
	unlock_text = unlock
	scout_text = scout
	defender = false
	visible = true
	_pressed = false
	queue_redraw()


## Raport obrony po powtórce (#29): wynik i łup z serwera, `note` np. o niezgodnej powtórce.
func show_defense(r: BattleResult, lost: Array[int], note: String = "") -> void:
	show_result(r, lost, 0, note)
	defender = true


func close() -> void:
	visible = false
	closed.emit()


## Okno dopasowane do `count` linii raportu: przycisk tuż pod ostatnią linią, bez pustego pasa.
static func panel_rect(view: Vector2, count: int = MAX_LINES) -> Rect2:
	var size := Vector2(SIZE.x, LINES_Y + clampi(count, 1, MAX_LINES) * LINE_STEP + BUTTON_GAP + BUTTON.y + 6)
	return Rect2(((view - size) / 2.0).floor(), size)


static func close_rect(view: Vector2, count: int = MAX_LINES) -> Rect2:
	var p := panel_rect(view, count)
	return Rect2(Vector2(floorf(p.get_center().x - BUTTON.x / 2.0), p.end.y - BUTTON.y - 6), BUTTON)


## Tytuł okna: wynik dla atakującego albo (`as_defender`) dla obrońcy.
static func title(r: BattleResult, as_defender: bool) -> String:
	if as_defender:
		return DEFENSE_WIN_TITLE if r.won else DEFENSE_LOSS_TITLE
	return WIN_TITLE if r.won else LOSS_TITLE


## Linie pod mieczami: [tekst, kolor]. U obrońcy (`as_defender`) cele atakującego są złe (akcent),
## a łup to to, co stracił.
static func lines(r: BattleResult, gained: Array[int], fallen_count: int, unlock: String,
		as_defender: bool = false, scout: String = "", healed_count: int = 0) -> Array:
	var out: Array = [["Zniszczenia: %d%%" % r.percent, Palette.INK]]
	if not scout.is_empty():
		out.append([scout, Palette.THATCH[2]])
	for i in BattleResult.STAR_NAMES.size():
		var ok: bool = r.stars[i]
		var good := Palette.ACCENT if as_defender else Palette.VALID
		out.append([("+ " if ok else "- ") + BattleResult.STAR_NAMES[i], good if ok else Palette.WOOD[3]])
	var loot := Hud.cost_text(gained)
	out.append([("Stracony łup: " if as_defender else "Łup: ") + (loot if not loot.is_empty() else "brak"),
			Palette.THATCH[2]])
	if fallen_count > 0:
		out.append(["Polegli: %d" % fallen_count, Palette.ACCENT])
	if healed_count > 0:
		out.append(["Ranni wrócili: %d" % healed_count, Palette.VALID])
	if not unlock.is_empty():
		out.append([unlock, Palette.INK])
	return out


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	get_viewport().set_input_as_handled()
	var on := close_rect(get_viewport_rect().size, _line_count()).has_point(touch.position)
	if touch.pressed:
		_pressed = on
		queue_redraw()
		return
	var was := _pressed
	_pressed = false
	queue_redraw()
	if was and on:
		SoundFx.click()
		close()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	if result == null:
		return
	var view := get_viewport_rect().size
	var report := lines(result, got, fallen, unlock_text, defender, scout_text, healed)
	var p := panel_rect(view, report.size())
	PixelUi.popup(self, view, p)
	var good := result.won != defender
	# miecz po stronie atakującego, tarcza po stronie obrońcy (#673)
	PixelUi.title_with_icons(self, Rect2(p.position.x, p.position.y + TITLE_Y, p.size.x, 10), title(result, defender),
			Palette.THATCH[2] if good else Palette.ACCENT, PixelIcons.BATTLE_SHIELD if defender else PixelIcons.BATTLE_SWORD)
	var icons_w := 3 * SWORDS_W + 2 * SWORDS_GAP
	var x0 := int(p.get_center().x) - icons_w / 2
	for i in 3:
		_draw_swords(Vector2i(x0 + i * (SWORDS_W + SWORDS_GAP), int(p.position.y) + ICON_Y), result.stars[i])
	var y := p.position.y + LINES_Y
	for line: Array in report:
		PixelFont.draw_centered(self, Rect2(p.position.x, y, p.size.x, PixelFont.LINE), line[0] as String, line[1] as Color)
		y += LINE_STEP
	Hud.paint_button(self, close_rect(view, report.size()), DEFENSE_LABEL if defender else CLOSE_LABEL, _pressed, false)


func _line_count() -> int:
	return MAX_LINES if result == null else lines(result, got, fallen, unlock_text, defender, scout_text, healed).size()


func _draw_swords(at: Vector2i, on: bool) -> void:
	var col: Color = Palette.THATCH[2] if on else Palette.WOOD[0]
	for y in SWORDS_H:
		for x in SWORDS_W:
			if SWORDS[y][x] == "#":
				draw_rect(Rect2(at.x + x, at.y + y, 1, 1), col)
