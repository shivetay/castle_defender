class_name SettingsPanel
extends Node2D
## Ustawienia (#177) pod ikoną zębatki w kolumnie HUD-u, na przyciemnionym zamku. Gra startuje od razu
## w zamku (ekran tytułowy #360 pokazuje się tylko przy uruchomieniu), a PvE jest w Strażnicy. Tu jest język (polski, angielski
## jako zapowiedź #64), dźwięk (#475: klik i powiadomienia wł./wył.), samouczek (#251: wyłączenie z potwierdzeniem, włączenie od razu),
## powiadomienia (#30: przełączniki Ataki i Koniec budowy na osobnym ekranie), konto Google (#292: logowanie
## i pytanie, gdy na koncie Google jest inny zamek; bez wylogowania; tam też przełącznik raportów błędów, #500,
## i „Zgłoś błąd”, #452: formularz z kategorią i opisem wpisywanym klawiaturą systemową jak w onboardingu),
## Zacznij od nowa z potwierdzeniem, link do Discorda (#360) i wersja gry. Gra działa offline z zapisem lokalnym. Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.

signal closed
signal new_game_requested
## Gracz włączył albo (po potwierdzeniu) wyłączył samouczek (#251).
signal tutorial_changed(on: bool)
## Gracz przełączył powiadomienia (#30): o atakach (serwer) albo o końcu budowy (telefon).
signal push_changed(attacks: bool, build: bool)
## Gracz włączył albo wyłączył dźwięk (#475).
signal sound_changed(on: bool)
## Gracz chce zalogować się kontem Google (#292).
signal google_requested
## Gracz włączył albo wyłączył raporty błędów (#500, ekran Konto).
signal error_reports_changed(on: bool)
## Gracz wysyła zgłoszenie błędu (#452): opis po BugReport.clean_description i kategoria (BugReport.CATEGORIES).
signal bug_report_submitted(description: String, category: String)
## Odpowiedź na pytanie „Na tym koncie Google jest inny zamek. Wczytać go?” (#292).
signal account_switch_answered(yes: bool)

enum Screen { SETTINGS, CONFIRM, CONFIRM_TUTORIAL, NOTIFY, ACCOUNT, CONFIRM_ACCOUNT, BUG_REPORT }
enum Target { NONE = -1, LANGUAGE, SOUND, NEW_GAME, CLOSE, CONFIRM_YES, CONFIRM_NO, TUTORIAL, DISCORD,
	NOTIFY, PUSH_ATTACKS, PUSH_BUILD, NOTIFY_BACK, ACCOUNT, GOOGLE_SIGN_IN, ACCOUNT_BACK, ERROR_REPORTS,
	BUG_REPORT, BUG_CATEGORY, BUG_FIELD, BUG_SEND, BUG_BACK }

const TITLE := "Ustawienia"
## Przyciski 96×12 z odstępem 1 px, żeby 8 przycisków (z Discordem, #360, Powiadomieniami, #30, i Kontem
## Google, #292) zmieściło się nad podpowiedzią i stopką na 180 px; to minimum 12×12 px z CLAUDE.md.
const BUTTON_SIZE := Vector2(96, 12)
const GAP := 1
const FIRST_Y := 33
## Nagłówek i kreska pod nim.
const HEAD_Y := 20
const RULE_Y := 31
## Stopka (stan sieci i wersja w jednej linii, #292) zaczyna się tyle pikseli nad dolną krawędzią.
const FOOTER_Y := 27
const CONFIRM_TEXT := "Zacząć od nowa? Obecny zapis zniknie."
## „Zacznij od nowa” (#560, ADR 0050): co przepada razem z zamkiem i odpowiedzi serwera na reset.
const RESET_WARNING := "Złoto, wojsko i postęp przepadną"
const RESET_WAIT := "Zaczynam od nowa..."
const RESET_OFFLINE := "Bez sieci nie zaczniesz od nowa"
const RESET_BUSY := "Trwa zapis zamku, spróbuj za chwilę"
const RESET_ATTACK := "Trwa atak, spróbuj za chwilę"
const RESET_LIMIT := "Od nowa najwyżej raz na 10 minut"
const RESET_UPDATE := "Zaktualizuj grę w sklepie"
const RESET_FAILED := "Serwer odmówił, spróbuj później"
const TUTORIAL_CONFIRM_TEXT := TutorialPrompt.QUESTION
const TUTORIAL_ON := "Samouczek: wł."
const TUTORIAL_OFF := "Samouczek: wył."
const TUTORIAL_YES := "Tak, wyłącz"
const SOUND_ON := "Dźwięk: wł."
const SOUND_OFF := "Dźwięk: wył."
const LABELS := {
	Target.NEW_GAME: "Zacznij od nowa",
	Target.DISCORD: CommunityLink.LABEL,
	Target.CLOSE: "Zamknij",
	Target.CONFIRM_YES: "Tak, od nowa",
	Target.CONFIRM_NO: "Nie",
	Target.NOTIFY: "Powiadomienia",
	Target.NOTIFY_BACK: "Wróć",
	Target.ACCOUNT: "Konto Google",
	Target.ACCOUNT_BACK: "Wróć",
	Target.BUG_REPORT: "Zgłoś błąd",
	Target.BUG_SEND: "Wyślij",
	Target.BUG_BACK: "Wróć",
}
const ACCOUNT_TITLE := "Konto Google"
const GOOGLE_SIGN_IN := "Zaloguj Google"
## Po połączeniu ten sam przycisk loguje innym kontem (wtedy działa pytanie o inny zamek).
const GOOGLE_CHANGE := "Zmień konto"
const ACCOUNT_GUEST := "Konto gościa: zamek tylko na tym telefonie"
const ACCOUNT_LINKED := "Zamek zapisany na koncie Google"
const GOOGLE_UNAVAILABLE := "Logowanie Google działa w grze na Androidzie"
const GOOGLE_WAIT := "Logowanie..."
const ACCOUNT_SWITCH_TEXT := "Na koncie Google jest inny zamek. Wczytać?"
const ACCOUNT_SWITCH_WARNING := "Zamek z tego telefonu przepadnie"
const ACCOUNT_SWITCH_YES := "Tak, wczytaj"
## Raporty błędów (#500, ADR 0048) na ekranie konta, bo to ustawienie danych gracza.
const ERROR_REPORTS_ON := "Raporty błędów: wł."
const ERROR_REPORTS_OFF := "Raporty błędów: wył."
const ERROR_REPORTS_NOTE := "Błędy gry bez danych osobowych"
## Zgłoszenie błędu (#452, ADR 0056). Na głównym ekranie dziewiąty przycisk nie mieści się nad podpowiedzią
## i stopką, więc wejście jest na ekranie Konto, obok raportów błędów.
const BUG_TITLE := "Zgłoś błąd"
const BUG_CATEGORY := "Rodzaj: %s"
const BUG_PLACEHOLDER := "Dotknij, by opisać błąd"
const BUG_PRIVACY := "Nie wpisuj danych osobowych"
const BUG_WAIT := "Wysyłanie..."
## Pole opisu: 240×40 px pod przyciskiem rodzaju, 4 linie fontu 8 px; widać ostatnie linie tekstu.
const BUG_FIELD_SIZE := Vector2(240, 40)
const BUG_FIELD_Y := 47
const BUG_FIELD_LINES := 4
const BUG_LINE_H := 9
const BUG_SEND_Y := 91
const NOTIFY_TITLE := "Powiadomienia"
const PUSH_ATTACKS_ON := "Ataki: wł."
const PUSH_ATTACKS_OFF := "Ataki: wył."
const PUSH_BUILD_ON := "Koniec budowy: wł."
const PUSH_BUILD_OFF := "Koniec budowy: wył."
## Podpowiedź, gdy na urządzeniu nie ma pusha (komputer, eksport bez Firebase).
const PUSH_UNAVAILABLE := "Powiadomienia działają w grze na Androidzie"
## Języki do wyboru (#64). Na razie gra mówi tylko po polsku, angielski to zapowiedź.
const LANGUAGES: Array[String] = ["polski", "English"]
const ENGLISH_LATER := "English: wkrótce, na razie po polsku"
const OFFLINE_NOTE := "Gra offline, zapis na telefonie"
## Stan połączenia z serwerem (#22) według SupabaseClient.State: DISABLED, CONNECTING, ONLINE, OFFLINE.
const NET_NOTES: Array[String] = [
	OFFLINE_NOTE,
	"Łączenie z serwerem...",
	"Połączono z serwerem",
	"Brak sieci, gra offline",
]

var screen := Screen.SETTINGS
var language := 0
## Czy samouczek jest włączony (ustawia go main.gd z profilu).
var tutorial_on := true
## Czy dźwięk jest włączony (#475); ustawia go main.gd z profilu.
var sound_on := true
## Przełączniki powiadomień (#30); ustawia je main.gd z profilu.
var push_attacks := true
var push_build := true
## Czy na urządzeniu działa push (PushNotifications.is_available); ustawia go main.gd.
var push_available := false
## Konto powiązane z Google (#292); ustawia go main.gd z sesji.
var account_linked := false
## Czy na urządzeniu działa logowanie Google (GoogleSignIn.is_available); ustawia go main.gd.
var google_available := false
## Czy gra wysyła raporty błędów (#500); ustawia go main.gd z profilu.
var error_reports := true
## Logowanie Google trwa (od dotknięcia do odpowiedzi): drugi raz nie pytamy.
var google_busy := false
## Zgłoszenie błędu (#452): wpisany opis, kategoria i czy zgłoszenie jest w drodze.
var bug_text := ""
var bug_category: String = BugReport.CATEGORIES[0]
var bug_busy := false
## Klawiatura idzie do pola opisu.
var bug_focused := false
## Reset zamku na serwerze trwa (#560): drugi raz nie wysyłamy, a okno nie znika.
var reset_busy := false
## Krótka podpowiedź pod przyciskami (np. o języku angielskim).
var hint := ""
## Stan połączenia z serwerem (SupabaseClient.State); ustawia go main.gd.
var net_state := 0:
	set(v):
		net_state = v
		queue_redraw()

var _pressed: int = Target.NONE
var _input_box: LineEdit


func _ready() -> void:
	# ukryta kontrolka tylko odbiera tekst z klawiatury systemowej; tekst rysuje PixelFont (jak OnboardingPanel)
	_input_box = LineEdit.new()
	_input_box.modulate.a = 0.0
	_input_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_input_box.context_menu_enabled = false
	_input_box.max_length = BugReport.DESCRIPTION_MAX
	_input_box.text_changed.connect(_on_bug_text_changed)
	_input_box.text_submitted.connect(func(_t: String) -> void: focus_bug_field(false))
	add_child(_input_box)


func open() -> void:
	visible = true
	screen = Screen.SETTINGS
	hint = ""
	_pressed = Target.NONE
	queue_redraw()


## Ustawienia od razu na ekranie Konto Google (ikona Google na ekranie tytułowym, #657).
func open_account() -> void:
	open()
	screen = Screen.ACCOUNT
	hint = GOOGLE_WAIT if google_busy else _account_note()
	queue_redraw()


func close() -> void:
	if reset_busy:
		return  # reset zamku czeka na odpowiedź serwera (#560); po niej gra się przeładuje albo pokaże błąd
	if screen == Screen.CONFIRM_ACCOUNT:
		_answer_switch(false)  # zamknięcie przy pytaniu o inny zamek to „Nie”
	focus_bug_field(false)
	visible = false
	closed.emit()


## Wynik logowania Google (#292): komunikat na ekranie konta (z kodem błędu z wtyczki) i stan konta.
func show_google_result(result: int, linked: bool, detail: String = "") -> void:
	google_busy = false
	account_linked = linked
	hint = GoogleAuth.message_with_detail(result, detail)
	queue_redraw()


## Konto Google ma inny zamek: pytanie, czy go wczytać.
func ask_account_switch() -> void:
	screen = Screen.CONFIRM_ACCOUNT
	hint = ACCOUNT_SWITCH_WARNING
	_pressed = Target.NONE
	queue_redraw()


func _answer_switch(yes: bool) -> void:
	screen = Screen.ACCOUNT
	google_busy = yes
	hint = GOOGLE_WAIT if yes else _account_note()
	account_switch_answered.emit(yes)


## Reset zamku poszedł na serwer (#560): okno potwierdzenia czeka na odpowiedź.
func show_reset_wait() -> void:
	reset_busy = true
	hint = RESET_WAIT
	queue_redraw()


## Reset się nie udał albo nie mógł ruszyć (#560): komunikat pod przyciskami, zapis gry zostaje.
func show_reset_error(message: String) -> void:
	reset_busy = false
	hint = message
	queue_redraw()


## Komunikat dla kodu błędu z `castle_reset` (SupabaseClient.edge_error).
static func reset_message(error: String) -> String:
	match error:
		SupabaseClient.NETWORK_ERROR:
			return RESET_OFFLINE
		"attack_in_progress":
			return RESET_ATTACK
		"reset_rate_limited":
			return RESET_LIMIT
		"update_required":
			return RESET_UPDATE
	return RESET_FAILED


## Wynik zgłoszenia błędu (#452, BugReport.Result). Po wysłaniu formularz się czyści i wraca na ekran Konto.
func show_bug_result(result: int) -> void:
	bug_busy = false
	hint = BugReport.message(result)
	if result == BugReport.Result.OK:
		bug_text = ""
		bug_category = BugReport.CATEGORIES[0]
		focus_bug_field(false)
		screen = Screen.ACCOUNT
	queue_redraw()


## Pole opisu zgłoszenia na ekranie o rozmiarze `view`.
static func bug_field_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(floorf((view.x - BUG_FIELD_SIZE.x) / 2.0), BUG_FIELD_Y), BUG_FIELD_SIZE)


## Linie opisu widoczne w polu: ostatnie BUG_FIELD_LINES po zawinięciu.
static func bug_lines(text: String) -> PackedStringArray:
	var lines := PixelFont.wrap(text, int(BUG_FIELD_SIZE.x) - 6)
	return lines.slice(maxi(lines.size() - BUG_FIELD_LINES, 0))


## Licznik znaków pod polem, np. „12/500”.
static func bug_counter(text: String) -> String:
	return "%d/%d" % [BugReport.clean_description(text).length(), BugReport.DESCRIPTION_MAX]


## Przenosi klawiaturę do pola opisu albo ją chowa.
func focus_bug_field(on: bool) -> void:
	bug_focused = on
	queue_redraw()
	if _input_box == null or not is_inside_tree():
		return
	if not on:
		if _input_box.has_focus():
			_input_box.release_focus()
			DisplayServer.virtual_keyboard_hide()
		return
	_input_box.text = bug_text
	_input_box.caret_column = bug_text.length()
	var r := bug_field_rect(get_viewport_rect().size)
	_input_box.position = r.position
	_input_box.size = r.size
	_input_box.grab_focus()
	_input_box.edit()


func _on_bug_text_changed(text: String) -> void:
	if not bug_focused:
		return
	bug_text = text.left(BugReport.DESCRIPTION_MAX)
	queue_redraw()


func _send_bug_report() -> void:
	if bug_busy:
		hint = BUG_WAIT
	elif not BugReport.is_valid(bug_text):
		hint = BugReport.message(BugReport.Result.TOO_SHORT)
	else:
		focus_bug_field(false)
		bug_busy = true
		hint = BUG_WAIT
		bug_report_submitted.emit(BugReport.clean_description(bug_text), bug_category)


func _account_note() -> String:
	return ACCOUNT_LINKED if account_linked else ACCOUNT_GUEST


## Przyciski ekranu od góry.
static func targets(s: int) -> Array[int]:
	if s == Screen.CONFIRM or s == Screen.CONFIRM_TUTORIAL or s == Screen.CONFIRM_ACCOUNT:
		return [Target.CONFIRM_YES, Target.CONFIRM_NO] as Array[int]
	if s == Screen.NOTIFY:
		return [Target.PUSH_ATTACKS, Target.PUSH_BUILD, Target.NOTIFY_BACK] as Array[int]
	if s == Screen.ACCOUNT:
		return [Target.GOOGLE_SIGN_IN, Target.ERROR_REPORTS, Target.BUG_REPORT, Target.ACCOUNT_BACK] as Array[int]
	if s == Screen.BUG_REPORT:
		return [Target.BUG_CATEGORY, Target.BUG_FIELD, Target.BUG_SEND, Target.BUG_BACK] as Array[int]
	return [Target.LANGUAGE, Target.SOUND, Target.TUTORIAL, Target.NOTIFY, Target.ACCOUNT, Target.DISCORD,
			Target.NEW_GAME, Target.CLOSE] as Array[int]


## Prostokąty przycisków: wyśrodkowane w poziomie, jeden pod drugim (całe piksele).
static func button_rects(view: Vector2, s: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var x := floorf((view.x - BUTTON_SIZE.x) / 2.0)
	if s == Screen.BUG_REPORT:
		# rodzaj, pole opisu, Wyślij i Wróć
		out.append(Rect2(Vector2(x, FIRST_Y), BUTTON_SIZE))
		out.append(bug_field_rect(view))
		out.append(Rect2(Vector2(x, BUG_SEND_Y), BUTTON_SIZE))
		out.append(Rect2(Vector2(x, BUG_SEND_Y + BUTTON_SIZE.y + GAP), BUTTON_SIZE))
		return out
	for i in targets(s).size():
		out.append(Rect2(Vector2(x, FIRST_Y + i * (BUTTON_SIZE.y + GAP)), BUTTON_SIZE))
	return out


static func target_at(p: Vector2, view: Vector2, s: int) -> int:
	var rects := button_rects(view, s)
	for i in rects.size():
		if rects[i].has_point(p):
			return targets(s)[i]
	return Target.NONE


func label(t: int) -> String:
	if t == Target.LANGUAGE:
		return "Język: %s" % LANGUAGES[language]
	if t == Target.TUTORIAL:
		return TUTORIAL_ON if tutorial_on else TUTORIAL_OFF
	if t == Target.SOUND:
		return SOUND_ON if sound_on else SOUND_OFF
	if t == Target.PUSH_ATTACKS:
		return PUSH_ATTACKS_ON if push_attacks else PUSH_ATTACKS_OFF
	if t == Target.PUSH_BUILD:
		return PUSH_BUILD_ON if push_build else PUSH_BUILD_OFF
	if t == Target.ERROR_REPORTS:
		return ERROR_REPORTS_ON if error_reports else ERROR_REPORTS_OFF
	if t == Target.GOOGLE_SIGN_IN:
		return GOOGLE_CHANGE if account_linked else GOOGLE_SIGN_IN
	if t == Target.BUG_CATEGORY:
		return BUG_CATEGORY % BugReport.category_label(bug_category)
	if t == Target.CONFIRM_YES and screen == Screen.CONFIRM_TUTORIAL:
		return TUTORIAL_YES
	if t == Target.CONFIRM_YES and screen == Screen.CONFIRM_ACCOUNT:
		return ACCOUNT_SWITCH_YES
	return LABELS.get(t, "")


## Nagłówek ekranu: tytuł ustawień albo pytanie potwierdzenia.
func head() -> String:
	match screen:
		Screen.CONFIRM:
			return CONFIRM_TEXT
		Screen.CONFIRM_TUTORIAL:
			return TUTORIAL_CONFIRM_TEXT
		Screen.NOTIFY:
			return NOTIFY_TITLE.to_upper()
		Screen.ACCOUNT:
			return ACCOUNT_TITLE.to_upper()
		Screen.CONFIRM_ACCOUNT:
			return ACCOUNT_SWITCH_TEXT
		Screen.BUG_REPORT:
			return BUG_TITLE.to_upper()
	return TITLE.to_upper()


static func net_note(s: int) -> String:
	return NET_NOTES[clampi(s, 0, NET_NOTES.size() - 1)]


## Stopka w jednej linii: stan połączenia i wersja gry.
static func footer_text(s: int) -> String:
	return "%s · %s" % [net_note(s), version_text()]


## Wersja gry z project.godot, np. „Wersja 0.3.0”.
static func version_text() -> String:
	return "Wersja %s" % str(ProjectSettings.get_setting("application/config/version", "?"))


## Wynik dotknięcia przycisku `t`: przełącza ekrany albo wysyła sygnał do gry.
func activate(t: int) -> void:
	hint = ""
	if t != Target.BUG_FIELD:
		focus_bug_field(false)
	match t:
		Target.LANGUAGE:
			language = (language + 1) % LANGUAGES.size()
			if language != 0:
				hint = ENGLISH_LATER
		Target.SOUND:
			sound_on = not sound_on
			sound_changed.emit(sound_on)
		Target.DISCORD:
			hint = CommunityLink.open_discord()
		Target.NEW_GAME:
			screen = Screen.CONFIRM
			hint = RESET_WARNING
		Target.TUTORIAL:
			if tutorial_on:
				screen = Screen.CONFIRM_TUTORIAL
			else:
				tutorial_on = true
				tutorial_changed.emit(true)
		Target.ACCOUNT:
			screen = Screen.ACCOUNT
			hint = GOOGLE_WAIT if google_busy else _account_note()
		Target.GOOGLE_SIGN_IN:
			if google_busy:
				hint = GOOGLE_WAIT
			elif not google_available:
				hint = GOOGLE_UNAVAILABLE
			else:
				google_busy = true
				hint = GOOGLE_WAIT
				google_requested.emit()
		Target.ERROR_REPORTS:
			error_reports = not error_reports
			hint = ERROR_REPORTS_NOTE
			error_reports_changed.emit(error_reports)
		Target.ACCOUNT_BACK:
			screen = Screen.SETTINGS
		Target.BUG_REPORT:
			screen = Screen.BUG_REPORT
			hint = BUG_WAIT if bug_busy else BUG_PRIVACY
		Target.BUG_CATEGORY:
			bug_category = BugReport.next_category(bug_category)
			hint = BUG_PRIVACY
		Target.BUG_FIELD:
			hint = BUG_PRIVACY
			focus_bug_field(true)
		Target.BUG_SEND:
			_send_bug_report()
		Target.BUG_BACK:
			screen = Screen.ACCOUNT
			hint = _account_note()
		Target.CONFIRM_YES:
			if screen == Screen.CONFIRM_ACCOUNT:
				_answer_switch(true)
			elif screen == Screen.CONFIRM_TUTORIAL:
				tutorial_on = false
				screen = Screen.SETTINGS
				tutorial_changed.emit(false)
			elif reset_busy:
				hint = RESET_WAIT
			else:
				hint = RESET_WARNING
				new_game_requested.emit()
		Target.CONFIRM_NO, Target.NOTIFY_BACK:
			if screen == Screen.CONFIRM and reset_busy:
				hint = RESET_WAIT  # odpowiedź serwera i tak przyjdzie; okno zostaje do niej
			elif screen == Screen.CONFIRM_ACCOUNT:
				_answer_switch(false)
			else:
				screen = Screen.SETTINGS
		Target.NOTIFY:
			screen = Screen.NOTIFY
			if not push_available:
				hint = PUSH_UNAVAILABLE
		Target.PUSH_ATTACKS:
			push_attacks = not push_attacks
			push_changed.emit(push_attacks, push_build)
		Target.PUSH_BUILD:
			push_build = not push_build
			push_changed.emit(push_attacks, push_build)
		Target.CLOSE:
			close()
	queue_redraw()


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
	var t := target_at(touch.position, get_viewport_rect().size, screen)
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


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	draw_rect(Hud.backdrop_rect(view), Color(Palette.SHADOW, 0.8))
	PixelFont.draw_centered(self, Rect2(0, HEAD_Y, view.x, 10), head(), Palette.THATCH[2])
	draw_rect(Rect2(floorf(view.x / 2.0) - 30, RULE_Y, 60, 1), Palette.WOOD[2])
	var rects := button_rects(view, screen)
	var ts := targets(screen)
	for i in rects.size():
		if ts[i] == Target.BUG_FIELD:
			_draw_bug_field(rects[i])
		else:
			Hud.paint_button(self, rects[i], label(ts[i]), _pressed == ts[i], false)
	if not hint.is_empty():
		PixelFont.draw_centered(self, Rect2(0, rects[-1].end.y + 6, view.x, 10), hint, Palette.THATCH[2])
	# stopka nad dolnym paskiem HUD-u, który prześwituje przez przyciemnienie
	PixelFont.draw_centered(self, Rect2(0, view.y - FOOTER_Y, view.x, 10), footer_text(net_state), Palette.WOOD[3])


## Pole opisu zgłoszenia: ramka, ostatnie linie tekstu (albo podpowiedź) i licznik znaków pod spodem.
func _draw_bug_field(r: Rect2) -> void:
	draw_rect(r, Palette.WOOD[0])
	# obwódka 1 px z pełnych prostokątów (jak pola w OnboardingPanel)
	var edge: Color = Palette.THATCH[2] if bug_focused else Palette.WOOD[2]
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), edge)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), edge)
	draw_rect(Rect2(r.position, Vector2(1, r.size.y)), edge)
	draw_rect(Rect2(r.position + Vector2(r.size.x - 1, 0), Vector2(1, r.size.y)), edge)
	if bug_text.strip_edges().is_empty() and not bug_focused:
		PixelFont.draw_text(self, r.position + Vector2(3, 3), BUG_PLACEHOLDER, Palette.WOOD[2])
	else:
		var lines := bug_lines(bug_text)
		for i in lines.size():
			PixelFont.draw_text(self, r.position + Vector2(3, 3 + i * BUG_LINE_H), lines[i], Palette.INK)
	PixelFont.draw_right(self, r.end.x, r.end.y + 1, bug_counter(bug_text), Palette.WOOD[3])
