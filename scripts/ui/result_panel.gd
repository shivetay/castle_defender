class_name ResultPanel
extends Node2D
## Okno wyniku ataku (#99) na środku ekranu, w ramce epoki (#673): wstęga z tytułem i mieczem, pod nią
## Zwycięstwo albo Porażka, pasek zniszczeń, 3 cele jako kafelki (spełniony jasny z ptaszkiem, brakujący
## ciemny), a pod listwą wiersze: zwiad (#576), łup (np. „50 Dr 50 Ka” z ikonami), polegli i ranni, którzy
## wrócili do oddziałów (#108), w jednym wierszu, zabici wrogowie i stracone jednostki z bitwy (#992) w jednym wierszu
## i odblokowany zamek. Puste wiersze znikają, okno się skraca.
## Dalej zamyka okno. Okno samo obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
## Raport obrony (#29, po powtórce): ten sam układ z perspektywy obrońcy, czyli tarcza na wstędze, cele
## atakującego z czerwonym znakiem, czerwony pasek, stracony łup z serwera, straty obu stron z powtórki i przycisk
## Do obrony, który od razu otwiera ustawienia obrony.
## Gdy po stronie gracza dowodził generał (#597), jego medalion (GeneralCard) stoi w lewym górnym rogu obok wyniku
## i paska zniszczeń, które przesuwają się w prawo. Medalion nie reaguje na dotyk.
@warning_ignore_start("integer_division")

signal closed

## Szerokość okna i wysokość przy najdłuższym raporcie (MAX_LINES wierszy); krótszy raport daje niższe okno (#673).
const SIZE := Vector2(256, 157)
const MAX_LINES := 5
## Margines treści od krawędzi okna.
const PAD := 8
## Linia Zwycięstwo/Porażka pod wstęgą.
const RESULT_Y := 8
## Pasek zniszczeń na całą szerokość treści.
const BAR_Y := 19
const BAR_H := 12
## Kafelki celów: 3 obok siebie, ikona miecza nad nazwą celu.
const GOALS_Y := 35
const GOAL_H := 24
const GOAL_GAP := 4
## Listwa nad wierszami, pierwszy wiersz i odstęp wierszy (ikona 12 px i 1 px przerwy).
const RULE_Y := 62
const LINES_Y := 66
const LINE_STEP := PixelIcons.HUD_MENU_SIZE + 1
## Tekst wiersza zaczyna się za kolumną ikon.
const TEXT_X := PixelIcons.HUD_MENU_SIZE + 2
## Najszerszy tekst wiersza.
const TEXT_W := int(SIZE.x) - 2 * PAD - TEXT_X
## Odstęp Poległych od Rannych w jednym wierszu.
const PART_GAP := 8
const BUTTON_GAP := 4
## Namiot medyka po ataku (#642): po wygranym wraca, po przegranym przepada.
const TENT_BACK := "Namiot medyka wrócił z armią"
const TENT_LOST := "Namiot medyka przepadł"
## Wozy wyprawy (#1377), z liczbą.
const WAGONS_BACK := "Wozy wróciły: %d"
const WAGONS_LOST := "Wozy przepadły: %d"
const BUTTON := Vector2(64, 16)
const BOTTOM_PAD := 6
## Medalion generała (#597): od lewego marginesu na wysokości wyniku, a za nim odstęp do wyniku i paska.
const PORTRAIT_GAP := 4
const PORTRAIT_W := int(GeneralCard.MEDAL.x) + PORTRAIT_GAP
const WIN_TITLE := "Zamek zdobyty!"
const LOSS_TITLE := "Atak odparty"
const CLOSE_LABEL := "Dalej"
const DEFENSE_WIN_TITLE := "Wróg zdobył zamek"
const DEFENSE_LOSS_TITLE := "Obrona udana"
const DEFENSE_LABEL := "Do obrony"
## Linia pod wstęgą: wynik z perspektywy gracza (atakującego albo obrońcy).
const GOOD_TEXT := "Zwycięstwo"
const BAD_TEXT := "Porażka"
## Przyczyna końca bitwy za wynikiem (#1155), po Battle.EndReason; „%s” to limit czasu bitwy (m:ss).
const REASON_SEPARATOR := " · "
const ATTACK_REASONS: Array[String] = ["", "donżon zburzony", "donżon zdobyty", "wszyscy polegli",
		"koniec czasu (%s)", "wojsko w odwrocie (morale)"]
const DEFENSE_REASONS: Array[String] = ["", "donżon zburzony", "donżon zdobyty", "wróg wybity",
		"wróg nie zdążył (%s)", "wróg w odwrocie"]
## Początek linii odblokowania (BotPicker.unlock_text) i koniec kampanii: wiersz z ikoną mapy kampanii.
const UNLOCK_PREFIXES: Array[String] = ["Odblokowany", "Wszystkie zamki"]

var result: BattleResult
## Łup, który faktycznie wszedł do magazynu (po limicie).
var got: Array[int] = []
var fallen := 0
## Ranni, którzy po bitwie wrócili do oddziałów (#108, U2 Zielarstwo); 0: bez linii.
var healed := 0
## Z atakiem pojechał namiot medyka (#642): osobny wiersz, czy wrócił.
var tent := false
## Ile wozów pojechało z atakiem (#1377): po wygranej wróciły, po przegranej przepadły.
var wagons := 0
## Generał strony gracza (Generals.Kind) z portretem w rogu okna (#597) albo -1.
var general := -1
## Np. „Odblokowany: 2. Bobrowa Wola”; pusty, gdy nic się nie odblokowało.
var unlock_text := ""
## Raport obrony (#29): tytuł i łup z perspektywy obrońcy, przycisk Do obrony.
var defender := false
## Np. „Atak ze zwiadem (35%)” (#576, Scouting.result_note); pusty: bez linii (raport obrony, poprawka wyniku).
var scout_text := ""
## Straty z bitwy w jednostkach (#992), z perspektywy gracza: zabici wrogowie i jego stracone jednostki. 0 i 0: bez
## wiersza (wynik bez bitwy na telefonie, np. poprawka z serwera).
var killed := 0
var lost := 0
## Przyczyna końca bitwy (Battle.EndReason, #1155); NONE: sam wynik (np. wynik z serwera).
var reason: int = Battle.EndReason.NONE
## Atak na gracza, którego wynik pokazuje okno (pusty: bot albo raport obrony), i jeńcy z niego (#1424) z serwera;
## -1: nic o nich nie wiadomo, bez napisu.
var attack_id := ""
var captives := -1

var _pressed := false


func show_result(r: BattleResult, gained: Array[int], fallen_count: int, unlock: String, scout: String = "",
		healed_count: int = 0, general_kind: int = -1, with_tent: bool = false,
		wagon_count: int = 0) -> void:
	result = r
	general = general_kind
	got = gained
	fallen = fallen_count
	healed = healed_count
	tent = with_tent
	wagons = wagon_count
	unlock_text = unlock
	scout_text = scout
	killed = r.defenders_killed
	lost = r.attackers_killed
	reason = r.end_reason
	attack_id = ""
	captives = -1
	defender = false
	visible = true
	_pressed = false
	queue_redraw()


## Raport obrony po powtórce (#29): wynik i łup z serwera, `note` np. o niezgodnej powtórce, `general_kind`:
## komendant gracza (#597), `replay`: wynik powtórki na telefonie, z którego są straty obu stron (#992; null: bez nich).
## Przyczyna końca (#1155) też jest z powtórki, ale tylko bez `note`: notka mówi, że powtórka różni się od serwera.
func show_defense(r: BattleResult, lost_loot: Array[int], note: String = "", general_kind: int = -1,
		replay: BattleResult = null) -> void:
	show_result(r, lost_loot, 0, note, "", 0, general_kind)
	defender = true
	killed = replay.attackers_killed if replay != null else 0
	lost = replay.defenders_killed if replay != null else 0
	reason = replay.end_reason if replay != null and note.is_empty() else Battle.EndReason.NONE


## Jeńcy z ataku `id` (#1424): serwer dopisuje ich po rozstrzygnięciu, więc odpowiedź przychodzi już przy otwartym oknie.
## False: okno pokazuje inny atak albo jest zamknięte.
func show_captives(id: String, gain: int) -> bool:
	if not visible or id.is_empty() or attack_id != id:
		return false
	captives = gain
	queue_redraw()
	return true


func close() -> void:
	visible = false
	closed.emit()


## Okno dopasowane do `count` wierszy raportu: przycisk tuż pod ostatnim wierszem, bez pustego pasa.
static func panel_rect(view: Vector2, count: int = MAX_LINES) -> Rect2:
	var size := Vector2(SIZE.x, LINES_Y + clampi(count, 1, MAX_LINES) * LINE_STEP + BUTTON_GAP + BUTTON.y + BOTTOM_PAD)
	return Rect2(((view - size) / 2.0).floor(), size)


static func close_rect(view: Vector2, count: int = MAX_LINES) -> Rect2:
	var p := panel_rect(view, count)
	return Rect2(Vector2(floorf(p.get_center().x - BUTTON.x / 2.0), p.end.y - BUTTON.y - BOTTOM_PAD), BUTTON)


## Tytuł okna: wynik dla atakującego albo (`as_defender`) dla obrońcy.
static func title(r: BattleResult, as_defender: bool) -> String:
	if as_defender:
		return Lang.t(DEFENSE_WIN_TITLE) if r.won else Lang.t(DEFENSE_LOSS_TITLE)
	return Lang.t(WIN_TITLE) if r.won else Lang.t(LOSS_TITLE)


## Linia pod wstęgą: Zwycięstwo albo Porażka z perspektywy gracza, a za nią przyczyna końca bitwy `end_reason`
## (#1155), np. „Porażka · koniec czasu (3:08)”. Bez przyczyny (NONE) sam wynik.
static func result_text(r: BattleResult, end_reason: int, as_defender: bool) -> String:
	var text := Lang.t(GOOD_TEXT) if good_for(r, as_defender) else Lang.t(BAD_TEXT)
	var reasons := DEFENSE_REASONS if as_defender else ATTACK_REASONS
	if end_reason <= Battle.EndReason.NONE or end_reason >= reasons.size():
		return text
	var why := Lang.t(reasons[end_reason])
	if end_reason == Battle.EndReason.TIME_LIMIT:
		why = why % Hud.format_time(BattleConfig.TIME_LIMIT_S * 1000)
	return text + REASON_SEPARATOR + why


## Czy bitwa poszła dobrze dla gracza: atakujący wygrał albo obrońca się obronił.
static func good_for(r: BattleResult, as_defender: bool) -> bool:
	return r.won != as_defender


## Pasek zniszczeń w oknie `p`, na całą szerokość treści; z portretem generała (`with_general`) za portretem.
static func bar_rect(p: Rect2, with_general: bool = false) -> Rect2:
	var shift := PORTRAIT_W if with_general else 0
	return Rect2(p.position.x + PAD + shift, p.position.y + BAR_Y, p.size.x - 2 * PAD - shift, BAR_H)


## Linia Zwycięstwo/Porażka: nad paskiem i tej samej szerokości.
static func result_rect(p: Rect2, with_general: bool = false) -> Rect2:
	var bar := bar_rect(p, with_general)
	return Rect2(bar.position.x, p.position.y + RESULT_Y, bar.size.x, PixelFont.LINE)


## Medalion generała strony gracza (#597): lewy górny róg treści, od linii wyniku.
static func portrait_rect(p: Rect2) -> Rect2:
	return Rect2(p.position + Vector2(PAD, RESULT_Y), GeneralCard.MEDAL)


## Wypełnienie paska przy `percent` zniszczeń, wewnątrz ramki.
static func bar_fill(bar: Rect2, percent: int) -> Rect2:
	var inner := bar.grow(-2)
	return Rect2(inner.position, Vector2(floorf(inner.size.x * clampi(percent, 0, 100) / 100.0), inner.size.y))


static func destruction_text(r: BattleResult) -> String:
	return Lang.t("Zniszczenia: %d%%") % r.percent


## Kafelek celu `i` (0..2) w oknie `p`; trzy kafelki stoją na środku.
static func goal_rect(p: Rect2, i: int) -> Rect2:
	var w := floorf((p.size.x - 2 * PAD - 2 * GOAL_GAP) / 3.0)
	var x0 := floorf(p.get_center().x - (3 * w + 2 * GOAL_GAP) / 2.0)
	return Rect2(x0 + i * (w + GOAL_GAP), p.position.y + GOALS_Y, w, GOAL_H)


## Wiersze pod listwą: [ikona (PixelIcons.ACTION albo -1), [[tekst, kolor], ...]]. U obrońcy (`as_defender`)
## łup to to, co stracił; polegli, ranni i jeńcy (`captive_count`, #1424; -1: bez napisu) stoją w jednym wierszu, zabici wrogowie (`killed_count`) i stracone
## jednostki (`lost_count`, #992) w kolejnym; puste wiersze znikają.
static func lines(r: BattleResult, gained: Array[int], fallen_count: int, unlock: String,
		as_defender: bool = false, scout: String = "", healed_count: int = 0, killed_count: int = 0,
		lost_count: int = 0, with_tent: bool = false, wagon_count: int = 0, captive_count: int = -1) -> Array:
	var out: Array = []
	if not scout.is_empty():
		out.append([PixelIcons.ACTION_SCOUT, [[scout, Palette.THATCH[2]]]])
	var loot := Hud.cost_text(gained)
	out.append([-1, [[(Lang.t("Stracony łup:") + " " if as_defender else Lang.t("Łup:") + " ") + (loot if not loot.is_empty() else Lang.t("brak")),
			Palette.THATCH[2]]]])
	var losses: Array = []
	if fallen_count > 0:
		losses.append([Lang.t("Polegli: %d") % fallen_count, Palette.ACCENT])
	if healed_count > 0:
		losses.append([Lang.t("Ranni wrócili: %d") % healed_count, Palette.VALID])
	if captive_count >= 0:
		losses.append([CaptivesNet.gain_text(captive_count), Palette.GOLD[1]])
	if not losses.is_empty():
		out.append([-1, losses])
	var fate: Color = Palette.VALID if r.won else Palette.ACCENT
	var train: Array = []
	if with_tent:
		train.append([Lang.t(TENT_BACK) if r.won else Lang.t(TENT_LOST), fate])
	if wagon_count > 0:
		train.append([Lang.t(WAGONS_BACK if r.won else WAGONS_LOST) % wagon_count, fate])
	if not train.is_empty():
		out.append([-1, train])
	if killed_count > 0 or lost_count > 0:
		out.append([-1, [[Lang.t("Zabici wrogowie: %d") % killed_count, Palette.VALID],
				[Lang.t("Stracone jednostki: %d") % lost_count, Palette.ACCENT]]])
	if not unlock.is_empty():
		out.append([PixelIcons.ACTION_MAP if not as_defender and is_unlock(unlock) else -1, [[unlock, Palette.INK]]])
	if out.size() > MAX_LINES:
		out.remove_at(0)  # komplet z namiotem nie mieści się nad paskiem: odpada wiersz zwiadu, gracz widział go w planie
	return out


## Czy linia to odblokowany zamek albo koniec kampanii (a nie np. notka kronikarza).
static func is_unlock(text: String) -> bool:
	for prefix in UNLOCK_PREFIXES:
		if text.begins_with(Lang.t(prefix)):
			return true
	return false


## Cały tekst wiersza (części z odstępem PART_GAP liczonym jako spacje przy pomiarze).
static func line_text(line: Array) -> String:
	var parts: PackedStringArray = []
	for part: Array in line[1] as Array:
		parts.append(part[0] as String)
	return "  ".join(parts)


## Szerokość wiersza w pikselach (bez kolumny ikon).
static func line_width(line: Array) -> int:
	var w := 0
	for part: Array in line[1] as Array:
		w += (PART_GAP if w > 0 else 0) + PixelFont.text_width(part[0] as String)
	return w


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
	var age := PixelUi.theme_age
	var report := _report()
	var p := panel_rect(view, report.size())
	# miecz po stronie atakującego, tarcza po stronie obrońcy (#673)
	PixelUi.popup(self, view, p, title(result, defender),
			PixelIcons.BATTLE_SHIELD if defender else PixelIcons.BATTLE_SWORD)
	var good := good_for(result, defender)
	var with_general := general >= 0
	if with_general:
		GeneralCard.draw_medal(self, portrait_rect(p), general)
	PixelFont.draw_centered(self, result_rect(p, with_general),
			result_text(result, reason, defender), Palette.THATCH[2] if good else Palette.ACCENT, true)
	_draw_bar(p, age)
	for i in 3:
		_draw_goal(goal_rect(p, i), i, result.stars[i], age)
	PixelUi.divider_line(self, p.position.x + PAD, p.end.x - PAD, p.position.y + RULE_Y)
	var y := p.position.y + LINES_Y
	for line: Array in report:
		var icon := int(line[0])
		if icon >= 0:
			PixelIcons.draw_action(self, Vector2(p.position.x + PAD, y), icon)
		var x := p.position.x + PAD + TEXT_X
		for part: Array in line[1] as Array:
			PixelFont.draw_text(self, Vector2(x, y + 2), part[0] as String, part[1] as Color)
			x += PixelFont.text_width(part[0] as String) + PART_GAP
		y += LINE_STEP
	PixelUi.accent_button(self, close_rect(view, report.size()), Lang.t(DEFENSE_LABEL) if defender else Lang.t(CLOSE_LABEL), age, _pressed)


func _line_count() -> int:
	return MAX_LINES if result == null else _report().size()


func _report() -> Array:
	return lines(result, got, fallen, unlock_text, defender, scout_text, healed, killed, lost, tent, wagons, captives)


## Pasek zniszczeń: wklęsła ramka, wypełnienie w kolorze proporca (u obrońcy czerwone) i procent na środku.
func _draw_bar(p: Rect2, age: int) -> void:
	var bar := bar_rect(p, general >= 0)
	PixelUi.frame(self, bar, age, true)
	var fill: Color = Palette.ACCENT if defender else Palette.FLAG_ACCENTS[clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1)]
	draw_rect(bar_fill(bar, result.percent), fill)
	PixelFont.draw_centered(self, bar, destruction_text(result), Palette.INK, true)


## Kafelek celu: spełniony jasny z ptaszkiem w rogu (u obrońcy czerwony znak, bo to cel wroga), brakujący
## ciemny z przygaszonym mieczem.
func _draw_goal(r: Rect2, i: int, met: bool, age: int) -> void:
	PixelUi.frame(self, r, age, false, not met)
	var at := Vector2(floorf(r.get_center().x - PixelIcons.HUD_MENU_SIZE / 2.0), r.position.y + 2)
	PixelIcons.draw_battle(self, at, PixelIcons.BATTLE_SWORD,
			Color.WHITE if met else Color(1, 1, 1, PixelUi.ICON_DISABLED_ALPHA))
	PixelFont.draw_centered(self, Rect2(r.position.x, r.position.y + 14, r.size.x, PixelFont.LINE),
			Lang.t(BattleResult.STAR_NAMES[i]), Palette.INK if met else Palette.WOOD[2])
	if met:
		PixelUi.mark(self, Vector2(r.end.x - 6, r.position.y + 2), ResearchPanel.CHECK_MARK,
				Palette.ACCENT if defender else Palette.VALID)
