class_name TitleScreen
extends Node2D
## Ekran tytułowy Dunholm (#360): pokazuje się raz przy uruchomieniu gry, nad zamkiem, który
## w tym czasie wczytuje się i łączy z serwerem pod spodem. „Graj” go zamyka. Pod nim dwie ikony (#657):
## Google zamyka ekran i otwiera Konto Google w Ustawieniach, Discord otwiera link do społeczności.
## Przeładowanie sceny (nowa gra, zamek z serwera) go nie pokazuje ponownie.
## Dopóki stoi, łapie każdy dotyk. Warstwy grafiki TitleArt powstają raz dla rozmiaru ekranu,
## a scena jest ruchoma (chmury, pioruny, ogień, pociski): co ANIM_STEP_MS rysuje się nowa klatka.
## Motyw sezonowy (#729, ADR 0142) przychodzi z main.gd; zmiana motywu przebudowuje warstwy.

signal play_pressed
## Gracz dotknął ikony Google: ekran się zamknął, main.gd otwiera ekran konta w Ustawieniach (#657).
signal account_pressed

enum Target { NONE = -1, PLAY, GOOGLE, DISCORD }

const PLAY_LABEL := "Graj"
const BUTTON_SIZE := Vector2(80, 14)
## Ikony Google i Discord pod „Graj” (#657): własny rozmiar, niezależny od kolumny HUD-u (#673).
const ICON_SIZE := Vector2(18, 16)
const GAP := 8
const ROW_GAP := 4
## Górna krawędź „Graj” tyle pikseli nad dolną krawędzią; rząd ikon kończy się 14 px nad nią
## (z dala od gestów systemowych i od wersji gry w prawym dolnym rogu).
const BUTTONS_FROM_BOTTOM := 48
## Krok animacji: nowa klatka co tyle ms (30 kl./s wystarcza na ogień i chmury, oszczędza baterię).
const ANIM_STEP_MS := 33

## Czy ekran tytułowy był już w tym uruchomieniu gry (statyczne, przeżywa przeładowanie sceny).
static var shown_this_run := false

var hint := ""
## Zamek jest na koncie Google: ikona Google dostaje zielony znacznik; ustawia go main.gd.
var account_linked := false

var _pressed: int = Target.NONE
## Motyw ekranu: na starcie motyw uruchomienia, potem ewentualnie świeży z serwera (set_theme).
var theme: GameTheme = GameTheme.current
var _textures := {}
var _texture_size := Vector2i.ZERO
var _elapsed := 0.0
var _frame := -1


static func targets() -> Array[int]:
	return [Target.PLAY, Target.GOOGLE, Target.DISCORD] as Array[int]


## „Graj” wyśrodkowany nad dolną krawędzią, pod nim wyśrodkowany rząd ikon Google i Discord
## (całe piksele), w kolejności targets().
static func button_rects(view: Vector2) -> Array[Rect2]:
	var play := Rect2(Vector2(floorf((view.x - BUTTON_SIZE.x) / 2.0), view.y - BUTTONS_FROM_BOTTOM), BUTTON_SIZE)
	var icons_x := floorf((view.x - (2.0 * ICON_SIZE.x + GAP)) / 2.0)
	var icons_y := play.end.y + ROW_GAP
	return [play, Rect2(Vector2(icons_x, icons_y), ICON_SIZE),
			Rect2(Vector2(icons_x + ICON_SIZE.x + GAP, icons_y), ICON_SIZE)] as Array[Rect2]


static func target_at(p: Vector2, view: Vector2) -> int:
	var rects := button_rects(view)
	for i in rects.size():
		if rects[i].has_point(p):
			return targets()[i]
	return Target.NONE


## Napis przycisku; ikony go nie pokazują.
static func label(t: int) -> String:
	match t:
		Target.PLAY:
			return Lang.t(PLAY_LABEL)
		Target.GOOGLE:
			return Lang.t(SettingsPanel.ACCOUNT_TITLE)
	return Lang.t(CommunityLink.LABEL)


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	var frame := int(_elapsed * 1000.0) / ANIM_STEP_MS
	if frame != _frame:
		_frame = frame
		queue_redraw()


## Ustawia motyw ekranu; true, gdy się zmienił (warstwy powstaną od nowa przy następnym rysowaniu).
func set_theme(t: GameTheme) -> bool:
	if t.key() == theme.key():
		return false
	theme = t
	_textures.clear()
	queue_redraw()
	return true


## Świeże flagi, gdy ekran startowy jeszcze stoi (#729, ADR 0142): tylko on dostaje nowy motyw od razu,
## reszta gry zmienia motyw przy następnym uruchomieniu. Podpięte do SupabaseClient.flags_loaded.
func apply_flags(ok: bool, client: SupabaseClient) -> bool:
	if not ok or not visible:
		return false
	var flags := client.flags
	return set_theme(GameTheme.from_flags(flags, flags.server_now_ms(
			int(Time.get_unix_time_from_system() * 1000.0), Time.get_ticks_msec())))


func open() -> void:
	shown_this_run = true
	visible = true
	hint = ""
	queue_redraw()


func activate(t: int) -> void:
	match t:
		Target.PLAY:
			visible = false
			play_pressed.emit()
		Target.GOOGLE:
			visible = false
			account_pressed.emit()
		Target.DISCORD:
			hint = CommunityLink.open_discord()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var t := target_at(touch.position, get_viewport_rect().size)
	if touch.pressed:
		_pressed = t
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	queue_redraw()
	if was != Target.NONE and t == was:
		SoundFx.click()
		activate(was)


func _draw() -> void:
	var view := get_viewport_rect().size
	var size := Vector2i(int(view.x), int(view.y))
	if _textures.is_empty() or size != _texture_size:
		_texture_size = size
		_textures.clear()
		var layers := TitleArt.make_layers(size, theme)
		for key: String in layers:
			_textures[key] = ImageTexture.create_from_image(layers[key] as Image)
	TitleArt.paint(CanvasSink.new(self, _textures), size, maxi(_frame, 0) * ANIM_STEP_MS, theme)
	var rects := button_rects(view)
	var ts := targets()
	Hud.paint_button(self, rects[0], label(ts[0]), _pressed == ts[0], false)
	for i in range(1, rects.size()):
		_draw_icon(rects[i], BrandIcons.Icon.GOOGLE if ts[i] == Target.GOOGLE else BrandIcons.Icon.DISCORD,
				_pressed == ts[i])
	if account_linked:
		var g := rects[1]
		var mark := Rect2(g.end.x - 6, g.position.y - 1, 7, 7)
		draw_rect(mark, Color(Palette.SHADOW, PixelUi.DIM_CARD))
		BrandIcons.draw(self, mark.position + Vector2(1, 1), BrandIcons.Icon.CHECK)
	if not hint.is_empty():
		PixelFont.draw_centered(self, Rect2(0, rects[0].position.y - 11, view.x, 10), hint, Palette.INK, true)
	PixelFont.draw_right(self, view.x - Hud.CORNER_INSET, view.y - 10, SettingsPanel.version_text(), Palette.WOOD[3], true)


## Deska jak przycisk, ikona marki pośrodku (całe piksele).
func _draw_icon(r: Rect2, icon: int, active: bool) -> void:
	Hud.paint_button(self, r, "", active, false)
	var at := r.position + ((r.size - Vector2(BrandIcons.SIZE, BrandIcons.SIZE)) / 2.0).floor()
	BrandIcons.draw(self, at, icon)


## Rysowanie klatki TitleArt na tym węźle: warstwy jako tekstury, prostokąty przez draw_rect.
class CanvasSink extends TitleArt.Sink:
	var canvas: CanvasItem
	var textures: Dictionary

	func _init(ci: CanvasItem, by_key: Dictionary) -> void:
		canvas = ci
		textures = by_key

	func blit(key: String, at: Vector2i) -> void:
		canvas.draw_texture(textures[key] as Texture2D, Vector2(at))

	func fill(r: Rect2i, col: Color) -> void:
		canvas.draw_rect(Rect2(r), col)
