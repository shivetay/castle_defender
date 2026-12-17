class_name SiegePrompt
extends Node2D
## Okno przed falą Oblężenia (#753): kto atakuje (liczba i skład fali) i jaka jest nagroda, a fala rusza
## dopiero po „Zacznij”. Po samouczku tytuł mówi, z której epoki jest wróg (ADR 0103), a nagroda ma też towary
## do produkcji (#843, ADR 0104) i licznik „Nagrody fal: 3/5” z serwera (#1156). „Wróć” zamyka okno i niczego nie
## startuje, także na serwerze. W samouczku ramka podpowiedzi wskazuje „Zacznij”. Okno samo obsługuje dotyk.

signal confirmed

const SIZE := Vector2(232, 100)
const BUTTON := Vector2(64, 16)
const START_LABEL := "Zacznij"
const BACK_LABEL := "Wróć"
## Linie treści od górnej krawędzi panelu (pod wstęgą z tytułem).
const TEXT_TOP := 15
const MAX_ARMY_LINES := 2
const OFFLINE_REWARD := "Nagroda: tylko z gońcem"
const MAX_GOODS_LINES := 2
const START := 0
const BACK := 1

var title := ""
var lines: PackedStringArray = []
## Ramka podpowiedzi samouczka na „Zacznij”.
var hint := false
var _pressed := -1
## Pokazana fala, jej nagroda i licznik: czas do następnej nagrody odlicza się w otwartym oknie (#1156).
var _wave := 0
var _reward: Array[int] = []
var _goods := {}
var _rewards: WaveRewards = null
var _shown_wait_s := 0


func _init() -> void:
	visible = false


## Otwiera okno fali `wave` (od 0). `reward`: nagroda za wygraną albo pusta, gdy fala pójdzie bez serwera
## (wtedy nagrody nie ma); `goods`: towary z nagrody fali po samouczku {towar: liczba}; `rewards`: licznik nagród
## za fale z serwera albo null, gdy gra go nie zna.
func open(wave: int, reward: Array[int], goods: Dictionary = {}, rewards: WaveRewards = null) -> void:
	_pressed = -1
	visible = true
	show_wave(wave, reward, goods, rewards)


## Treść okna; także odświeżenie otwartego, gdy licznik przyszedł z serwera.
func show_wave(wave: int, reward: Array[int], goods: Dictionary, rewards: WaveRewards) -> void:
	_wave = wave
	_reward = reward
	_goods = goods
	_rewards = rewards
	title = title_text(wave)
	tick(Time.get_ticks_msec())


## Linie treści w chwili `ticks`: gdy czas oczekiwania minie, wraca nagroda.
func tick(ticks: int) -> void:
	_shown_wait_s = _rewards.wait_s(ticks) if _rewards != null else 0
	lines = content_lines(_wave, _reward, _goods, _rewards, ticks)
	queue_redraw()


func choose(t: int) -> void:
	if t != START and t != BACK:
		return
	visible = false
	if t == START:
		confirmed.emit()


## „Oblężenie: fala 3/5”, po samouczku „Oblężenie: fala 27 (wróg epoki II)”.
static func title_text(wave: int) -> String:
	var title := Lang.t("Oblężenie: fala") + " " + PveWaves.label(wave)
	if PveWaves.is_tutorial(wave):
		return title
	return Lang.t("%s (wróg epoki %s)") % [title, BotRoster.ROMAN[PveWaves.enemy_age(wave)]]


## „Wróg: 75 ludzi”: ludzie według klasy (#862, ADR 0121).
static func enemy_text(wave: int) -> String:
	return Lang.t("Wróg: %s") % RecruitmentConfig.men_text(RecruitmentConfig.men_in(PveWaves.squads(wave)))


## Skład fali w jednej linii w ludziach (#862), np. „45 Kmieć, 30 Topornik”.
static func army_text(wave: int) -> String:
	var parts: PackedStringArray = []
	for sq: Array in PveWaves.squads(wave):
		parts.append("%d %s" % [RecruitmentConfig.men(int(sq[0]), int(sq[1])), UnitTypes.unit_name(int(sq[0]))])
	return ", ".join(parts)


## „Nagroda: 200 Dr 150 Ka 200 Ży 20 Zł” albo OFFLINE_REWARD, gdy fala samouczka pójdzie bez serwera.
static func reward_text(reward: Array[int]) -> String:
	if reward.is_empty():
		return Lang.t(OFFLINE_REWARD)
	return Lang.t("Nagroda:") + " " + Hud.cost_text(reward)


## „Towary: po 16 Surowe skóry, Kość, Ścięgna, Pióra, Len” (ta sama liczba każdego) albo pusty tekst.
static func goods_text(goods: Dictionary) -> String:
	if goods.is_empty():
		return ""
	var names: PackedStringArray = []
	var n := 0
	for good: int in goods:
		names.append(Lang.t(GoodsConfig.NAMES[good]))
		n = maxi(n, int(goods[good]))
	return Lang.t("Towary: po %d %s") % [n, ", ".join(names)]


## Linie treści zawinięte do szerokości panelu: wróg, skład (najwyżej MAX_ARMY_LINES linie), nagroda i towary
## (najwyżej MAX_GOODS_LINES linie, tylko z nagrodą). Po samouczku na końcu licznik nagród `rewards` (#1156), a po
## wyczerpaniu limitu w chwili `ticks` czas do następnej nagrody zamiast nagrody i towarów.
static func content_lines(wave: int, reward: Array[int], goods: Dictionary = {}, rewards: WaveRewards = null,
		ticks: int = 0) -> PackedStringArray:
	var w := int(SIZE.x) - 2 * PixelUi.PANEL_PAD
	var out: PackedStringArray = [enemy_text(wave)]
	out.append_array(PixelFont.wrap(army_text(wave), w, MAX_ARMY_LINES))
	var counted := rewards != null and not reward.is_empty() and not PveWaves.is_tutorial(wave)
	if counted and rewards.is_exhausted(ticks):
		out.append(rewards.limited_text(ticks))
	else:
		out.append(reward_text(reward))
		if not reward.is_empty() and not goods.is_empty():
			out.append_array(PixelFont.wrap(goods_text(goods), w, MAX_GOODS_LINES))
	if counted and not rewards.count_text(ticks).is_empty():
		out.append(rewards.count_text(ticks))
	return out


static func panel_rect(view: Vector2) -> Rect2:
	return Rect2(((view - SIZE) / 2.0).floor(), SIZE)


static func start_rect(view: Vector2) -> Rect2:
	var p := panel_rect(view)
	return Rect2(Vector2(floorf(p.get_center().x) - BUTTON.x - 4, p.end.y - BUTTON.y - 6), BUTTON)


static func back_rect(view: Vector2) -> Rect2:
	var p := panel_rect(view)
	return Rect2(Vector2(floorf(p.get_center().x) + 4, p.end.y - BUTTON.y - 6), BUTTON)


## Cel pod punktem: START, BACK albo -1.
static func target_at(p: Vector2, view: Vector2) -> int:
	if start_rect(view).has_point(p):
		return START
	if back_rect(view).has_point(p):
		return BACK
	return -1


func _process(_delta: float) -> void:
	if visible and _rewards != null and _rewards.wait_s(Time.get_ticks_msec()) != _shown_wait_s:
		tick(Time.get_ticks_msec())
	if visible and hint:
		queue_redraw()  # ramka podpowiedzi pulsuje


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
	var on := target_at(touch.position, get_viewport_rect().size)
	if touch.pressed:
		_pressed = on
		queue_redraw()
		return
	var was := _pressed
	_pressed = -1
	queue_redraw()
	if was == on and was != -1:
		SoundFx.click()
		choose(was)


func _draw() -> void:
	var view := get_viewport_rect().size
	var p := panel_rect(view)
	PixelUi.popup(self, view, p, title)
	for i in lines.size():
		PixelFont.draw_centered(self, Rect2(p.position.x, p.position.y + TEXT_TOP + i * PixelFont.LINE, p.size.x, 10),
				lines[i], Palette.INK)
	Hud.paint_button(self, start_rect(view), Lang.t(START_LABEL), _pressed == START, false)
	Hud.paint_button(self, back_rect(view), Lang.t(BACK_LABEL), _pressed == BACK, false)
	if hint:
		TutorialHints.draw_frame(self, start_rect(view), Time.get_ticks_msec())
