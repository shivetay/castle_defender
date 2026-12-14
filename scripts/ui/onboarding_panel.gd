class_name OnboardingPanel
extends Node2D
## Onboarding (#228): przy pierwszym uruchomieniu gracz najpierw wybiera władcę, a potem wpisuje imię
## i nazwę zamku. Ekran władcy ma Rulers.SLOTS miejsc: dostępnych władców (na razie tylko domyślny
## Kasztelan bez premii) i szare puste miejsca na postacie z #31 i #32. Dotknięcie portretu pokazuje
## jego premie, a Wybierz przechodzi do nazw. Dopóki tożsamości nie ma, panel przykrywa zamek
## i łapie każdy dotyk, a zamek nie idzie na serwer (main.gd). Tekst wpisuje się klawiaturą
## systemową: dotknięcie pola daje fokus ukrytej kontrolce LineEdit, która odbiera klawiaturę
## ekranową Androida, a tekst rysuje PixelFont. Zacznij sprawdza obie nazwy (PlayerProfile).
## Oba ekrany to okienko w ramce epoki (#673): wstęga z koroną, władcy na kafelkach z herbem (puste z kłódką),
## pola w wklęsłych ramkach, Wybierz i Zacznij w kolorze proporców, a Wróć (strzała w rogu) wraca do władcy.
## Wygląd (#60, ADR 0158): gdy gracz ma już zestaw portretu albo ozdobę (stan Skarbca z serwera albo z pliku),
## po wyborze władcy jest krok „Wygląd władcy” z tym samym wyborem co na ekranie wyglądu (RulerLook), a Dalej
## przechodzi do nazw. Bez kolekcji onboarding jest jak wcześniej.

signal finished(identity: PlayerProfile.Identity)
## Wybór wyglądu do wysłania (#60, treść z TreasuryNet.portrait_request albo ornament_request).
signal look_pick_requested(body: Dictionary)

enum Screen { RULER, NAMES, LOOK }
enum Field { NONE = -1, PLAYER, CASTLE }
## Miejsca władców to SLOT + numer miejsca, kafelki wyglądu LOOK + cel RulerLook.
enum Target { NONE = -1, PLAYER, CASTLE, START, CHOOSE, CHANGE_RULER, NEXT, SLOT = 10, LOOK = 1000 }

const TITLE := "Witaj, władco"
const SUBTITLE := "Nazwij siebie i swój gród"
const RULER_TITLE := "Wybierz władcę"
## Podpowiedź w miejscu opisu, zanim gracz dotknie portretu.
const RULER_HINT := "Dotknij portretu, by zobaczyć premie"
const CHOOSE_LABEL := "Wybierz"
## Zapis profilu się nie udał (np. brak miejsca): gracz zostaje na panelu i może spróbować znowu.
const SAVE_ERROR := "Nie udało się zapisać, spróbuj znowu"
const FIELD_LABELS := {Field.PLAYER: "Imię", Field.CASTLE: "Zamek"}
const PLACEHOLDER := "dotknij, by wpisać"
const START_LABEL := "Zacznij"

## Okienko na środku ekranu, ta sama wielkość na obu ekranach (Wybierz i Zacznij w tym samym miejscu).
const BOX_SIZE := Vector2(240, 102)
## Kafelek władcy: panel epoki z tarczą herbową i portretem (jak karty Wyprawy).
const SLOT_SIZE := Vector2(PortraitArt.SIZE + 12, 38)
const SLOT_GAP := 6
const SLOT_Y := 10
const CREST_INSET := Vector2(PixelUi.PANEL_BORDER, PixelUi.PANEL_BORDER)
const CREST_SIZE := SLOT_SIZE - 2 * CREST_INSET
const PORTRAIT_INSET := Vector2(3, 4)
## Listwa pod kafelkami i opis zaznaczonego władcy (imię, premie) pod nią.
const RULE_Y := 52
const INFO_Y := 56
## Wróć w lewym górnym rogu ekranu nazw (jak podekrany Ustawień).
const CORNER_SIZE := Vector2(16, 16)
const CORNER_INSET := 2
const SUBTITLE_Y := 9
## Ekran nazw: tarcza z wybranym władcą po lewej, obok etykiety i pola.
const LABEL_W := 32
const FIELD_SIZE := Vector2(120, 14)
const FIELD_Y: Array[int] = [24, 42]
const ROW_GAP := 8
const HINT_Y := 64
const BUTTON_SIZE := Vector2(96, 16)
const BUTTON_Y := 80
## Krok „Wygląd władcy”: większe okienko z RulerLook.AREA pod wstęgą i Dalej pod nim.
const LOOK_TOP := PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 3
const LOOK_BOX_SIZE := Vector2(RulerLook.AREA.x + 2 * (PixelUi.PANEL_BORDER + PixelUi.PANEL_PAD),
		LOOK_TOP + RulerLook.AREA.y + 3 + BUTTON_SIZE.y + PixelUi.PANEL_BORDER + 3)

var screen := Screen.RULER
## Dotknięte miejsce władcy (-1, gdy jeszcze żadne) i wybrany władca.
var selected_slot := -1
var ruler := Rulers.DEFAULT
var player_name := ""
var castle_name := ""
## Pole, do którego idzie klawiatura (Field.NONE, gdy żadne).
var focused: int = Field.NONE
## Błąd walidacji albo podpowiedź pod władcą.
var hint := ""
## Wybór wyglądu (#60): stan Skarbca, władca w podglądzie, połączenie.
var look := RulerLook.new()

var _input_box: LineEdit
var _pressed: int = Target.NONE


func _ready() -> void:
	# ukryta kontrolka tylko odbiera tekst; widać ją przez PixelFont, nie przez jej własny font
	_input_box = LineEdit.new()
	_input_box.modulate.a = 0.0
	_input_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_input_box.context_menu_enabled = false
	_input_box.text_changed.connect(_on_text_changed)
	_input_box.text_submitted.connect(_on_text_submitted)
	add_child(_input_box)


## Otwiera panel od początku: wybór władcy, puste pola. Powrót po błędzie zapisu idzie przez
## show_error(), które zachowuje wpisane nazwy.
func open() -> void:
	visible = true
	screen = Screen.RULER
	selected_slot = -1
	ruler = Rulers.DEFAULT
	player_name = ""
	castle_name = ""
	focused = Field.NONE
	hint = ""
	_pressed = Target.NONE
	queue_redraw()


## Panel wraca na ekran nazw z komunikatem `text`, z tym samym władcą i nazwami (np. po błędzie
## zapisu profilu).
func show_error(text: String) -> void:
	visible = true
	screen = Screen.NAMES
	focused = Field.NONE
	hint = text
	_pressed = Target.NONE
	queue_redraw()


## Okienko obu ekranów, na środku widoku.
static func box_rect(view: Vector2) -> Rect2:
	return Rect2(((view - BOX_SIZE) / 2.0).floor(), BOX_SIZE)


## Okienko kroku „Wygląd władcy”, na środku widoku.
static func look_box_rect(view: Vector2) -> Rect2:
	return Rect2(((view - LOOK_BOX_SIZE) / 2.0).floor(), LOOK_BOX_SIZE)


## Treść wyboru wyglądu (RulerLook) pod wstęgą.
static func look_area(view: Vector2) -> Rect2:
	var box := look_box_rect(view)
	return Rect2(box.position + Vector2(PixelUi.PANEL_BORDER + PixelUi.PANEL_PAD, LOOK_TOP), RulerLook.AREA)


## Dalej pod wyborem wyglądu.
static func next_rect(view: Vector2) -> Rect2:
	var box := look_box_rect(view)
	return Rect2(Vector2(floorf(box.get_center().x - BUTTON_SIZE.x / 2.0), look_area(view).end.y + 3), BUTTON_SIZE)


## Lewy brzeg rzędu tarcza + etykieta + pole na ekranie nazw (rząd wyśrodkowany w okienku).
static func _row_x(view: Vector2) -> float:
	var w := CREST_SIZE.x + ROW_GAP + LABEL_W + FIELD_SIZE.x
	return floorf(box_rect(view).get_center().x - w / 2.0)


## Ramka pola `f` na ekranie o rozmiarze `view`.
static func field_rect(view: Vector2, f: int) -> Rect2:
	var x := _row_x(view) + CREST_SIZE.x + ROW_GAP + LABEL_W
	return Rect2(Vector2(x, box_rect(view).position.y + FIELD_Y[f]), FIELD_SIZE)


## Tarcza z wybranym władcą na ekranie nazw, na wysokości obu pól.
static func names_crest_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(_row_x(view), box_rect(view).position.y + FIELD_Y[0]), CREST_SIZE)


static func button_rect(view: Vector2) -> Rect2:
	var box := box_rect(view)
	return Rect2(Vector2(floorf(box.get_center().x - BUTTON_SIZE.x / 2.0), box.position.y + BUTTON_Y), BUTTON_SIZE)


## Kafelek miejsca `slot` (Rulers.SLOTS w rzędzie, wyśrodkowane w okienku).
static func slot_rect(view: Vector2, slot: int) -> Rect2:
	var box := box_rect(view)
	var span := Rulers.SLOTS * SLOT_SIZE.x + (Rulers.SLOTS - 1) * SLOT_GAP
	var x := floorf(box.get_center().x - span / 2.0) + slot * (SLOT_SIZE.x + SLOT_GAP)
	return Rect2(Vector2(x, box.position.y + SLOT_Y), SLOT_SIZE)


## Wróć w lewym górnym rogu okienka (ekran nazw): wraca do wyboru władcy.
static func back_rect(view: Vector2) -> Rect2:
	var inner := box_rect(view).grow(-PixelUi.PANEL_BORDER - CORNER_INSET)
	return Rect2(inner.position, CORNER_SIZE)


static func target_at(p: Vector2, view: Vector2, s: int = Screen.NAMES) -> int:
	if s == Screen.LOOK:
		return Target.NEXT if next_rect(view).has_point(p) else Target.NONE
	if s == Screen.RULER:
		for slot in Rulers.SLOTS:
			if slot_rect(view, slot).has_point(p):
				return Target.SLOT + slot
		if button_rect(view).has_point(p):
			return Target.CHOOSE
		return Target.NONE
	if back_rect(view).has_point(p):
		return Target.CHANGE_RULER
	if field_rect(view, Field.PLAYER).has_point(p):
		return Target.PLAYER
	if field_rect(view, Field.CASTLE).has_point(p):
		return Target.CASTLE
	if button_rect(view).has_point(p):
		return Target.START
	return Target.NONE


static func max_length(f: int) -> int:
	return PlayerProfile.NAME_MAX if f == Field.PLAYER else PlayerProfile.CASTLE_MAX


## Tekst z klawiatury bez niedozwolonych znaków, przycięty do limitu pola (spacje na brzegach
## zostają, żeby dało się wpisać dwa słowa; przycina je dopiero zapis).
static func filter_text(text: String, f: int) -> String:
	var out := ""
	for ch in text:
		if PlayerProfile.is_allowed_char(ch):
			out += ch
	return out.substr(0, max_length(f))


func field_text(f: int) -> String:
	return player_name if f == Field.PLAYER else castle_name


func set_field(f: int, text: String) -> void:
	var clean := filter_text(text, f)
	if f == Field.PLAYER:
		player_name = clean
	else:
		castle_name = clean
	hint = ""
	queue_redraw()


## Tożsamość z wpisanych pól i domyślnego władcy.
func identity() -> PlayerProfile.Identity:
	var id := PlayerProfile.Identity.new()
	id.player_name = PlayerProfile.clean_name(player_name)
	id.castle_name = PlayerProfile.clean_name(castle_name)
	id.ruler = ruler
	return id


## Dotknięcie miejsca władcy: zaznacza je i pokazuje premie (puste miejsce też, z zapowiedzią).
func select_slot(slot: int) -> void:
	selected_slot = clampi(slot, 0, Rulers.SLOTS - 1)
	queue_redraw()


## Czy Wybierz działa: zaznaczone miejsce ma władcę.
func can_choose() -> bool:
	return not Rulers.at_slot(selected_slot).is_empty()


## Wybierz: zaznaczony władca przechodzi do wyglądu (gdy gracz ma zestaw albo ozdobę) albo do ekranu nazw.
func choose() -> bool:
	if not can_choose():
		return false
	ruler = Rulers.at_slot(selected_slot)
	look.ruler = ruler
	look.reset_focus()
	screen = Screen.LOOK if wants_look() else Screen.NAMES
	hint = ""
	queue_redraw()
	return true


## Czy jest krok „Wygląd władcy”: gracz ma już zestaw portretu albo ozdobę.
func wants_look() -> bool:
	return look.has_items()


## Cel pod punktem `p` na obecnym ekranie, z kafelkami wyglądu.
func target_for(p: Vector2, view: Vector2) -> int:
	if screen == Screen.LOOK:
		var t := look.target_at(p, look_area(view))
		if t != RulerLook.Target.NONE:
			return Target.LOOK + t
	return target_at(p, view, screen)


## Nazwa i linie informacji o zaznaczonym miejscu; przed dotknięciem sama podpowiedź RULER_HINT.
func slot_info() -> PackedStringArray:
	if selected_slot < 0:
		return PackedStringArray([Lang.t(RULER_HINT)])
	var id := Rulers.at_slot(selected_slot)
	if id.is_empty():
		return PackedStringArray([Lang.t(Rulers.LOCKED_NAME), Lang.t(Rulers.LOCKED_INFO)])
	return PackedStringArray([Rulers.ruler_name(id), Rulers.perk_text(id)])


## Pierwszy błąd walidacji (imię przed zamkiem) albo pusty tekst, gdy obie nazwy są dobre.
func validation_error() -> String:
	var err := PlayerProfile.check_name(player_name, PlayerProfile.NAME_MIN, PlayerProfile.NAME_MAX)
	if err != PlayerProfile.NameError.OK:
		return PlayerProfile.error_text(Lang.t(FIELD_LABELS[Field.PLAYER]), err, PlayerProfile.NAME_MIN, PlayerProfile.NAME_MAX)
	err = PlayerProfile.check_name(castle_name, PlayerProfile.CASTLE_MIN, PlayerProfile.CASTLE_MAX)
	if err != PlayerProfile.NameError.OK:
		return PlayerProfile.error_text(Lang.t(FIELD_LABELS[Field.CASTLE]), err, PlayerProfile.CASTLE_MIN,
				PlayerProfile.CASTLE_MAX)
	return ""


## Zacznij: przy błędzie pokazuje go i zostaje, przy dobrych nazwach zamyka się z tożsamością.
func submit() -> bool:
	hint = validation_error()
	queue_redraw()
	if not hint.is_empty():
		return false
	focus(Field.NONE)
	visible = false
	finished.emit(identity())
	return true


## Przenosi klawiaturę do pola `f` (Field.NONE chowa klawiaturę).
func focus(f: int) -> void:
	focused = f
	queue_redraw()
	if _input_box == null or not is_inside_tree():
		return
	if f == Field.NONE:
		_input_box.release_focus()
		DisplayServer.virtual_keyboard_hide()
		return
	_input_box.max_length = max_length(f)
	_input_box.text = field_text(f)
	_input_box.caret_column = _input_box.text.length()
	var r := field_rect(get_viewport_rect().size, f)
	_input_box.position = r.position
	_input_box.size = r.size
	_input_box.grab_focus()
	_input_box.edit()


func activate(t: int) -> void:
	if t >= Target.LOOK:
		var body := look.tap(t - Target.LOOK)
		if not body.is_empty():
			look_pick_requested.emit(body)
		queue_redraw()
		return
	if t >= Target.SLOT:
		select_slot(t - Target.SLOT)
		return
	match t:
		Target.CHOOSE:
			choose()
		Target.NEXT:
			screen = Screen.NAMES
			hint = ""
			queue_redraw()
		Target.CHANGE_RULER:
			focus(Field.NONE)
			screen = Screen.RULER
			hint = ""
			queue_redraw()
		Target.PLAYER:
			focus(Field.PLAYER)
		Target.CASTLE:
			focus(Field.CASTLE)
		Target.START:
			submit()
		_:
			focus(Field.NONE)


func _on_text_changed(text: String) -> void:
	if focused == Field.NONE:
		return
	set_field(focused, text)
	var clean := field_text(focused)
	if clean != text:
		_input_box.text = clean
		_input_box.caret_column = clean.length()


## Enter na klawiaturze: z imienia przechodzi do zamku, z zamku próbuje zacząć.
func _on_text_submitted(_text: String) -> void:
	if focused == Field.PLAYER:
		focus(Field.CASTLE)
	else:
		submit()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return  # klawiatura idzie dalej, do ukrytego LineEdit
	get_viewport().set_input_as_handled()
	var t := target_for(touch.position, get_viewport_rect().size)
	if touch.pressed:
		_pressed = t
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	queue_redraw()
	if t == was:
		if was != Target.NONE:
			SoundFx.click()
		activate(was)


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var age := PixelUi.theme_age
	if screen == Screen.LOOK:
		PixelUi.popup(self, view, look_box_rect(view), Lang.t(RulerLookPanel.TITLE), PixelIcons.BATTLE_CROWN)
		look.draw(self, look_area(view), _pressed - Target.LOOK if _pressed >= Target.LOOK else RulerLook.Target.NONE)
		PixelUi.accent_button(self, next_rect(view), Lang.t(NewSeasonPanel.NEXT), age, _pressed == Target.NEXT)
		return
	var box := box_rect(view)
	PixelUi.popup(self, view, box, Lang.t(RULER_TITLE) if screen == Screen.RULER else Lang.t(TITLE), PixelIcons.BATTLE_CROWN)
	if screen == Screen.RULER:
		_draw_rulers(view, box, age)
		return
	var back := back_rect(view)
	PixelUi.frame(self, back, age, _pressed == Target.CHANGE_RULER)
	PixelIcons.draw_action(self, PixelUi.icon_pos(back, PixelIcons.HUD_MENU_SIZE), PixelIcons.ACTION_BACK)
	PixelFont.draw_centered(self, Rect2(box.position.x, box.position.y + SUBTITLE_Y, box.size.x, PixelFont.LINE),
			Lang.t(SUBTITLE), Palette.WOOD[3])
	var crest := names_crest_rect(view)
	PixelUi.crest(self, crest, age)
	draw_texture(PortraitArt.ruler_texture(ruler), crest.position + PORTRAIT_INSET)
	for f: int in [Field.PLAYER, Field.CASTLE]:
		_draw_field(view, f, age)
	if not hint.is_empty():
		PixelFont.draw_centered(self, Rect2(box.position.x, box.position.y + HINT_Y, box.size.x, PixelFont.LINE),
				hint, Palette.ACCENT)
	PixelUi.accent_button(self, button_rect(view), Lang.t(START_LABEL), age, _pressed == Target.START)


## Pole w wklęsłej ramce epoki (jak Zgłoś błąd w Ustawieniach); pole z klawiaturą ma złotą obwódkę i kursor.
func _draw_field(view: Vector2, f: int, age: int) -> void:
	var r := field_rect(view, f)
	PixelFont.draw_text(self, Vector2(r.position.x - LABEL_W, r.position.y + 3), Lang.t(FIELD_LABELS[f]), Palette.INK)
	var active := focused == f
	PixelUi.frame(self, r, age, true)
	if active:
		CastleView.draw_frame(self, Rect2i(r), Palette.THATCH[2])
	var text := field_text(f)
	var at := Vector2(r.position.x + 3, r.position.y + 3)
	if text.is_empty() and not active:
		PixelFont.draw_text(self, at, Lang.t(PLACEHOLDER), Palette.WOOD[2])
		return
	PixelFont.draw_text(self, at, text, Palette.INK)
	if active:
		var caret_x := at.x + PixelFont.text_width(text) + (1.0 if text.is_empty() else 2.0)
		draw_rect(Rect2(caret_x, at.y + PixelFont.CAP_TOP, 1, PixelFont.CAP_H), Palette.THATCH[2])


## Ekran wyboru władcy: kafelki z herbem i portretem (puste ciemne z kłódką), zaznaczony kafelek jasny,
## pod listwą imię i premie (albo podpowiedź) i Wybierz (nieaktywne bez władcy).
func _draw_rulers(view: Vector2, box: Rect2, age: int) -> void:
	for slot in Rulers.SLOTS:
		var r := slot_rect(view, slot)
		var id := Rulers.at_slot(slot)
		var chosen := slot == selected_slot or _pressed == Target.SLOT + slot
		if id.is_empty():
			if chosen:
				PixelUi.panel(self, r, age, true)
			else:
				PixelUi.frame(self, r, age, false, true)
			PixelIcons.draw_lock(self, PixelUi.icon_pos(r, PixelIcons.RES_SIZE))
			continue
		PixelUi.panel(self, r, age, chosen)
		PixelUi.crest(self, Rect2(r.position + CREST_INSET, CREST_SIZE), age)
		draw_texture(PortraitArt.ruler_texture(id), r.position + CREST_INSET + PORTRAIT_INSET)
	PixelUi.divider_line(self, box.position.x + 8, box.end.x - 8, box.position.y + RULE_Y)
	var info := slot_info()
	var locked := selected_slot >= 0 and Rulers.at_slot(selected_slot).is_empty()
	for i in info.size():
		var col: Color = Palette.WOOD[3] if selected_slot < 0 else (Palette.THATCH[2] if i == 0 else Palette.INK)
		if locked:
			col = Palette.WOOD[3] if i == 0 else Palette.WOOD[2]
		PixelFont.draw_centered(self, Rect2(box.position.x, box.position.y + INFO_Y + i * 10, box.size.x,
				PixelFont.LINE), info[i], col)
	var button := button_rect(view)
	if can_choose():
		PixelUi.accent_button(self, button, Lang.t(CHOOSE_LABEL), age, _pressed == Target.CHOOSE)
	else:
		PixelUi.framed_button(self, button, Lang.t(CHOOSE_LABEL), age, false, true)
