class_name SettingsPanel
extends Node2D
## Ustawienia (#177) pod ikoną zębatki w kolumnie HUD-u: okienko w ramce epoki z ikonami (#673) na przyciemnionym zamku. Gra startuje od razu
## w zamku (ekran tytułowy #360 pokazuje się tylko przy uruchomieniu), a PvE jest w Strażnicy. Tu jest język (polski, angielski
## jako zapowiedź #64), dźwięk (#475: klik i powiadomienia wł./wył.), podpowiedzi (#758: dymki z nazwą przycisków z ikoną),
## samouczek (#251: wyłączenie z potwierdzeniem, włączenie od razu),
## powiadomienia (#30: przełączniki Ataki i Koniec budowy na osobnym ekranie), konto Google (#292: logowanie
## i pytanie, gdy na koncie Google jest inny zamek; bez wylogowania; tam też przełącznik raportów błędów, #500,
## i „Zgłoś błąd”, #452: formularz z kategorią i opisem wpisywanym klawiaturą systemową jak w onboardingu),
## Zacznij od nowa z potwierdzeniem, link do Discorda (#360), Prywatność reklam (#33: formularz Google UMP, jak obiecuje
## polityka prywatności; ADR 0153: tylko tam, gdzie prawo go wymaga), Wiki (#803: ekran WikiPanel z hasłami o grze) i wersja gry. Gra działa offline z zapisem lokalnym. Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.

signal closed
signal new_game_requested
## Gracz włączył albo (po potwierdzeniu) wyłączył samouczek (#251).
signal tutorial_changed(on: bool)
## Gracz przełączył powiadomienia (#30, #1013): o atakach i o wozie kupca (serwer) albo o końcu budowy (telefon).
signal push_changed(attacks: bool, merchant: bool, build: bool)
## Gracz włączył albo wyłączył dźwięk (#475).
signal sound_changed(on: bool)
## Gracz włączył albo wyłączył dymki z nazwą przycisków z ikoną (#758).
signal tooltips_changed(on: bool)
## Gracz przełączył język (#64): indeks GameLanguage (PL, EN).
signal language_changed(index: int)
## Gracz chce zalogować się kontem Google (#292).
signal google_requested
## Gracz włączył albo wyłączył raporty błędów (#500, ekran Konto).
signal error_reports_changed(on: bool)
## Gracz wysyła zgłoszenie błędu (#452): opis po BugReport.clean_description i kategoria (BugReport.CATEGORIES).
signal bug_report_submitted(description: String, category: String)
## Odpowiedź na pytanie „Na tym koncie Google jest inny zamek. Wczytać go?” (#292).
signal account_switch_answered(yes: bool)
## Gracz chce zmienić zgody na reklamy (#33, ADR 0074): formularz Google UMP z wtyczki reklam; wynik wraca
## przez show_ad_privacy_result.
signal ad_privacy_requested
## Gracz otwiera Wiki (#803): main zamyka Ustawienia i pokazuje WikiPanel.
signal wiki_requested

enum Screen { SETTINGS, CONFIRM, CONFIRM_TUTORIAL, NOTIFY, ACCOUNT, CONFIRM_ACCOUNT, BUG_REPORT }
enum Target { NONE = -1, LANGUAGE, SOUND, NEW_GAME, CLOSE, CONFIRM_YES, CONFIRM_NO, TUTORIAL, DISCORD,
	NOTIFY, PUSH_ATTACKS, PUSH_BUILD, NOTIFY_BACK, ACCOUNT, GOOGLE_SIGN_IN, ACCOUNT_BACK, ERROR_REPORTS,
	BUG_REPORT, BUG_CATEGORY, BUG_FIELD, BUG_SEND, BUG_BACK, AD_PRIVACY, WIKI, PUSH_MERCHANT, TOOLTIPS }

const TITLE := "Ustawienia"
## Okienko w ramce epoki (#673) jak InfoPopup: tytuł ekranu na wstędze, przyciski 120×16 z ikoną 12×12 w dwóch
## kolumnach (główny ekran) albo w jednej, Zamknij (X) i Wróć (strzała) w górnych rogach okienka.
const WIDTH := InfoPopup.WIDTH
const BUTTON_SIZE := Vector2(120, 16)
const COL_GAP := 6
const GAP := 3
## Przyciski w rogach: 16×16 (ikona 12×12 w ramce), CORNER_INSET px od wewnętrznej krawędzi ramki.
const CORNER_SIZE := Vector2(16, 16)
const CORNER_INSET := 2
## Pierwszy rząd przycisków pod wstęgą i przyciskami w rogach (od górnej krawędzi okienka).
const ROWS_TOP := PixelUi.PANEL_BORDER + CORNER_INSET + 16 + 3
## Podpowiedź pod przyciskami i dolny margines okienka.
const HINT_GAP := 4
const BOTTOM_PAD := PixelUi.PANEL_BORDER + 4
## Ikona i nazwa w przycisku, lampka przełącznika przy prawym brzegu (zielona: wł.).
const ICON_X := 3
const NAME_X := ICON_X + 12 + 4
const LAMP := 4
## Okienko potwierdzenia nad Ustawieniami (#673): pytanie, ostrzeżenie i dwa przyciski obok siebie.
const CONFIRM_WIDTH := 210
const CONFIRM_BUTTON := Vector2(80, 16)
## Przyciski w rogach okienka; reszta stoi w rzędach.
const CORNER_TARGETS: Array[int] = [Target.CLOSE, Target.NOTIFY_BACK, Target.ACCOUNT_BACK, Target.BUG_BACK]
## Stopka (stan sieci i wersja w jednej linii, #292) zaczyna się tyle pikseli nad dolną krawędzią.
const FOOTER_Y := 27
const CONFIRM_TEXT := "Zacząć od nowa? Obecny zapis zniknie."
## „Zacznij od nowa” (#560, ADR 0050): co przepada razem z zamkiem i odpowiedzi serwera na reset.
const RESET_WARNING := "Złoto, wojsko i postęp przepadną"
const RESET_WAIT := "Zaczynam od nowa..."
const RESET_OFFLINE := "Bez gońca nie zaczniesz od nowa"
const RESET_BUSY := "Trwa zapis zamku, spróbuj za chwilę"
const RESET_ATTACK := "Trwa atak, spróbuj za chwilę"
const RESET_LIMIT := "Od nowa najwyżej raz na 10 minut"
const RESET_UPDATE := "Zaktualizuj grę w sklepie"
const RESET_FAILED := "Kancelaria odmówiła, spróbuj później"
const TUTORIAL_CONFIRM_TEXT := TutorialPrompt.QUESTION
const TUTORIAL_WARNING := "Stracisz 24 h ochrony przed atakami"
## Bez odpowiedzi serwera gra nie wie, czy ochrona jeszcze trwa.
const TUTORIAL_WARNING_UNKNOWN := "Możesz stracić 24 h ochrony"
const TUTORIAL_ON := "Samouczek: wł."
const TUTORIAL_OFF := "Samouczek: wył."
const TUTORIAL_YES := "Tak, wyłącz"
const SOUND_ON := "Dźwięk: wł."
const SOUND_OFF := "Dźwięk: wył."
const TOOLTIPS_ON := "Podpowiedzi: wł."
const TOOLTIPS_OFF := "Podpowiedzi: wył."
## Prywatność reklam (#33, ADR 0153): przycisk tylko, gdy UMP go wymaga (`ad_privacy_shown`). Komunikaty idą do
## podpowiedzi pod przyciskami, bo pasek HUD-u jest pod okienkiem. Bez obietnicy, że reklam nie będzie: Google może
## dalej pokazywać reklamy ograniczone.
const AD_PRIVACY := "Prywatność reklam"
const AD_PRIVACY_WAIT := "Otwieram formularz..."
const AD_PRIVACY_SAVED := "Wybór zapisany"
const AD_PRIVACY_AD_RUNNING := "Poczekaj na koniec reklamy"
const LABELS := {
	Target.NEW_GAME: "Zacznij od nowa",
	Target.DISCORD: CommunityLink.LABEL,
	Target.AD_PRIVACY: AD_PRIVACY,
	Target.WIKI: "Wiki",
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
## Pod polem licznik znaków, niżej Wyślij (pozycje od górnej krawędzi okienka).
const BUG_FIELD_SIZE := Vector2(240, 40)
const BUG_FIELD_Y := ROWS_TOP + 16 + GAP
const BUG_FIELD_LINES := 4
const BUG_LINE_H := 9
const BUG_SEND_Y := BUG_FIELD_Y + 40 + PixelFont.LINE + 3
const NOTIFY_TITLE := "Powiadomienia"
const PUSH_ATTACKS_ON := "Ataki: wł."
const PUSH_ATTACKS_OFF := "Ataki: wył."
const PUSH_MERCHANT_ON := "Wóz kupca: wł."
const PUSH_MERCHANT_OFF := "Wóz kupca: wył."
const PUSH_BUILD_ON := "Koniec budowy: wł."
const PUSH_BUILD_OFF := "Koniec budowy: wył."
## Podpowiedź, gdy na urządzeniu nie ma pusha (komputer, eksport bez Firebase).
const PUSH_UNAVAILABLE := "Powiadomienia działają w grze na Androidzie"
## Języki do wyboru (#64). Na razie gra mówi tylko po polsku, angielski to zapowiedź.
const LANGUAGES: Array[String] = ["polski", "English"]
## Podpowiedź po przełączeniu języka, w wybranym języku (indeks GameLanguage): zmiana działa po restarcie (#64).
const RESTART_HINTS: Array[String] = ["Uruchom grę ponownie, by zmienić język", "Restart the game to apply"]
const OFFLINE_NOTE := "Bez gońców, zapis na telefonie"
## Stan połączenia z serwerem (#22) według SupabaseClient.State: DISABLED, CONNECTING, ONLINE, OFFLINE.
const NET_NOTES: Array[String] = [
	OFFLINE_NOTE,
	"Wysyłam gońca do kancelarii...",
	"Gońcy kursują do kancelarii",
	"Brak gońców, gra na własną rękę",
]

var screen := Screen.SETTINGS
var language := 0
## Czy samouczek jest włączony (ustawia go main.gd z profilu).
var tutorial_on := true
## Sekundy ochrony nowego gracza (#1124), którą kończy wyłączenie samouczka; od nich zależy ostrzeżenie przy pytaniu.
var protection_left := NewcomerNet.UNKNOWN
## Czy dźwięk jest włączony (#475); ustawia go main.gd z profilu.
var sound_on := true
## Czy przyciski z ikoną pokazują dymek z nazwą (#758); ustawia go main.gd z profilu.
var tooltips_on := true
## Przełączniki powiadomień (#30); ustawia je main.gd z profilu.
var push_attacks := true
var push_merchant := true
var push_build := true
## Czy na urządzeniu działa push (PushNotifications.is_available); ustawia go main.gd.
var push_available := false
## Konto powiązane z Google (#292); ustawia go main.gd z sesji.
var account_linked := false
## Czy na urządzeniu działa logowanie Google (GoogleSignIn.is_available); ustawia go main.gd.
var google_available := false
## Czy pokazać przycisk Prywatność reklam (RewardedAds.privacy_required); ustawia go main.gd po każdym odświeżeniu
## stanu zgód UMP.
var ad_privacy_shown := false:
	set(v):
		ad_privacy_shown = v
		queue_redraw()
## Formularz zgód w drodze (od dotknięcia do wyniku): kolejne dotknięcia nic nie wysyłają.
var ad_privacy_busy := false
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
	hint = Lang.t(GOOGLE_WAIT) if google_busy else _account_note()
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
	hint = Lang.t(ACCOUNT_SWITCH_WARNING)
	_pressed = Target.NONE
	queue_redraw()


func _answer_switch(yes: bool) -> void:
	screen = Screen.ACCOUNT
	google_busy = yes
	hint = Lang.t(GOOGLE_WAIT) if yes else _account_note()
	account_switch_answered.emit(yes)


## Reset zamku poszedł na serwer (#560): okno potwierdzenia czeka na odpowiedź.
func show_reset_wait() -> void:
	reset_busy = true
	hint = Lang.t(RESET_WAIT)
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
			return Lang.t(RESET_OFFLINE)
		"attack_in_progress":
			return Lang.t(RESET_ATTACK)
		"reset_rate_limited":
			return Lang.t(RESET_LIMIT)
		"update_required":
			return Lang.t(RESET_UPDATE)
	return Lang.t(RESET_FAILED)


## Wynik formularza Prywatność reklam (zapis, błąd, trwająca reklama) w podpowiedzi pod przyciskami.
func show_ad_privacy_result(message: String) -> void:
	ad_privacy_busy = false
	hint = message
	queue_redraw()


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
	var box := box_rect(view, Screen.BUG_REPORT)
	return Rect2(Vector2(floorf(box.get_center().x - BUG_FIELD_SIZE.x / 2.0), box.position.y + BUG_FIELD_Y), BUG_FIELD_SIZE)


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
		hint = Lang.t(BUG_WAIT)
	elif not BugReport.is_valid(bug_text):
		hint = BugReport.message(BugReport.Result.TOO_SHORT)
	else:
		focus_bug_field(false)
		bug_busy = true
		hint = Lang.t(BUG_WAIT)
		bug_report_submitted.emit(BugReport.clean_description(bug_text), bug_category)


func _tutorial_warning() -> String:
	if not NewcomerNet.warns(protection_left):
		return ""
	return Lang.t(TUTORIAL_WARNING_UNKNOWN if protection_left == NewcomerNet.UNKNOWN else TUTORIAL_WARNING)


func _account_note() -> String:
	return Lang.t(ACCOUNT_LINKED) if account_linked else Lang.t(ACCOUNT_GUEST)


## Przyciski ekranu od góry; `ad_privacy`: główny ekran z przyciskiem Prywatność reklam (ADR 0153).
static func targets(s: int, ad_privacy: bool = false) -> Array[int]:
	if s == Screen.CONFIRM or s == Screen.CONFIRM_TUTORIAL or s == Screen.CONFIRM_ACCOUNT:
		return [Target.CONFIRM_YES, Target.CONFIRM_NO] as Array[int]
	if s == Screen.NOTIFY:
		return [Target.PUSH_ATTACKS, Target.PUSH_MERCHANT, Target.PUSH_BUILD, Target.NOTIFY_BACK] as Array[int]
	if s == Screen.ACCOUNT:
		return [Target.GOOGLE_SIGN_IN, Target.ERROR_REPORTS, Target.BUG_REPORT, Target.ACCOUNT_BACK] as Array[int]
	if s == Screen.BUG_REPORT:
		return [Target.BUG_CATEGORY, Target.BUG_FIELD, Target.BUG_SEND, Target.BUG_BACK] as Array[int]
	var out: Array[int] = [Target.WIKI, Target.LANGUAGE, Target.SOUND, Target.TUTORIAL, Target.NOTIFY, Target.ACCOUNT,
			Target.DISCORD, Target.AD_PRIVACY, Target.TOOLTIPS, Target.NEW_GAME, Target.CLOSE]
	if not ad_privacy:
		out.erase(Target.AD_PRIVACY)
	return out


static func is_confirm(s: int) -> bool:
	return s == Screen.CONFIRM or s == Screen.CONFIRM_TUTORIAL or s == Screen.CONFIRM_ACCOUNT


## Ekran pod okienkiem potwierdzenia: Ustawienia albo Konto (pytanie o inny zamek).
static func parent_screen(s: int) -> int:
	return Screen.ACCOUNT if s == Screen.CONFIRM_ACCOUNT else Screen.SETTINGS


## Miejsce przycisku `t` w siatce ekranu `s`: (kolumna, rząd). Główny ekran ma dwie kolumny: Wiki (#803) na górze
## pierwszej, w drugiej pod Discordem Prywatność reklam (gdy `ad_privacy`), Podpowiedzi (#758) i Zacznij od nowa;
## bez Prywatności reklam dwa ostatnie idą rząd w górę. Pozostałe ekrany mają jedną kolumnę.
static func slot(s: int, t: int, ad_privacy: bool = false) -> Vector2i:
	if s == Screen.SETTINGS:
		var up := 0 if ad_privacy else 1
		match t:
			Target.WIKI: return Vector2i(0, 0)
			Target.LANGUAGE: return Vector2i(0, 1)
			Target.SOUND: return Vector2i(0, 2)
			Target.TUTORIAL: return Vector2i(0, 3)
			Target.NOTIFY: return Vector2i(0, 4)
			Target.ACCOUNT: return Vector2i(1, 0)
			Target.DISCORD: return Vector2i(1, 1)
			Target.AD_PRIVACY: return Vector2i(1, 2)
			Target.TOOLTIPS: return Vector2i(1, 3 - up)
			Target.NEW_GAME: return Vector2i(1, 4 - up)
	var rows := targets(s).filter(func(x: int) -> bool: return not CORNER_TARGETS.has(x))
	return Vector2i(0, rows.find(t))


static func columns(s: int) -> int:
	return 2 if s == Screen.SETTINGS else 1


static func row_count(s: int) -> int:
	if s == Screen.SETTINGS:
		return 5
	return targets(s).filter(func(x: int) -> bool: return not CORNER_TARGETS.has(x)).size()


## Okienko ekranu `s` (dla potwierdzeń: okienko pod nim), wyśrodkowane nad stopką.
static func box_rect(view: Vector2, s: int) -> Rect2:
	if is_confirm(s):
		s = parent_screen(s)
	var h: float
	if s == Screen.BUG_REPORT:
		h = BUG_SEND_Y + BUTTON_SIZE.y + HINT_GAP + PixelFont.LINE + BOTTOM_PAD
	else:
		var n := row_count(s)
		h = ROWS_TOP + n * BUTTON_SIZE.y + (n - 1) * GAP + HINT_GAP + PixelFont.LINE + BOTTOM_PAD
	var area := view.y - FOOTER_Y - 2
	return Rect2(floorf((view.x - WIDTH) / 2.0), floorf((area - h) / 2.0), WIDTH, h)


## Okienko potwierdzenia: pytanie, ostrzeżenie, przyciski Tak i Nie.
static func confirm_rect(view: Vector2) -> Rect2:
	var h := ROWS_TOP - 16 + 2 * (PixelFont.LINE + 2) + 4 + CONFIRM_BUTTON.y + BOTTOM_PAD
	var area := view.y - FOOTER_Y - 2
	return Rect2(floorf((view.x - CONFIRM_WIDTH) / 2.0), floorf((area - h) / 2.0), CONFIRM_WIDTH, h)


static func question_y(view: Vector2) -> float:
	return confirm_rect(view).position.y + ROWS_TOP - 16


static func corner_rect(box: Rect2, right: bool) -> Rect2:
	var inner := box.grow(-PixelUi.PANEL_BORDER - CORNER_INSET)
	return Rect2(Vector2(inner.end.x - CORNER_SIZE.x if right else inner.position.x, inner.position.y), CORNER_SIZE)


## Prostokąt przycisku `t` na ekranie `s` (całe piksele); `ad_privacy` jak w targets.
static func target_rect(view: Vector2, s: int, t: int, ad_privacy: bool = false) -> Rect2:
	if is_confirm(s):
		var c := confirm_rect(view)
		var y := c.end.y - BOTTOM_PAD - CONFIRM_BUTTON.y
		var gap := 8.0
		var x0 := floorf(c.get_center().x - CONFIRM_BUTTON.x - gap / 2.0)
		var x := x0 if t == Target.CONFIRM_YES else x0 + CONFIRM_BUTTON.x + gap
		return Rect2(Vector2(x, y), CONFIRM_BUTTON)
	var box := box_rect(view, s)
	if CORNER_TARGETS.has(t):
		return corner_rect(box, t == Target.CLOSE)
	if t == Target.BUG_FIELD:
		return bug_field_rect(view)
	var cols := columns(s)
	var x_left := floorf(box.get_center().x - (cols * BUTTON_SIZE.x + (cols - 1) * COL_GAP) / 2.0)
	var at := slot(s, t, ad_privacy)
	var y := box.position.y + ROWS_TOP + at.y * (BUTTON_SIZE.y + GAP)
	if t == Target.BUG_SEND:
		y = box.position.y + BUG_SEND_Y
	return Rect2(Vector2(x_left + at.x * (BUTTON_SIZE.x + COL_GAP), y), BUTTON_SIZE)


## Prostokąty przycisków w kolejności targets(s).
static func button_rects(view: Vector2, s: int, ad_privacy: bool = false) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for t in targets(s, ad_privacy):
		out.append(target_rect(view, s, t, ad_privacy))
	return out


## Wiersz podpowiedzi: pod ostatnim rzędem okienka (albo pod ostrzeżeniem w potwierdzeniu).
static func hint_rect(view: Vector2, s: int) -> Rect2:
	if is_confirm(s):
		var c := confirm_rect(view)
		var inner_c := c.grow(-PixelUi.PANEL_BORDER)
		return Rect2(inner_c.position.x, question_y(view) + PixelFont.LINE + 2, inner_c.size.x, PixelFont.LINE)
	var inner := box_rect(view, s).grow(-PixelUi.PANEL_BORDER)
	return Rect2(inner.position.x, inner.end.y - (BOTTOM_PAD - PixelUi.PANEL_BORDER) - PixelFont.LINE, inner.size.x, PixelFont.LINE)


static func target_at(p: Vector2, view: Vector2, s: int, ad_privacy: bool = false) -> int:
	var rects := button_rects(view, s, ad_privacy)
	for i in rects.size():
		if rects[i].has_point(p):
			return targets(s, ad_privacy)[i]
	return Target.NONE


## Ikona przycisku (PixelIcons.SETTINGS albo inna rodzina przez icon_draw) i nazwa bez stanu „wł./wył.”.
func icon_of(t: int) -> int:
	match t:
		Target.SOUND: return PixelIcons.SETTINGS_SOUND_ON if sound_on else PixelIcons.SETTINGS_SOUND_OFF
		Target.TUTORIAL: return PixelIcons.SETTINGS_TUTORIAL
		Target.TOOLTIPS: return PixelIcons.SETTINGS_TOOLTIPS
		Target.NOTIFY: return PixelIcons.SETTINGS_NOTIFY
		Target.ACCOUNT, Target.GOOGLE_SIGN_IN: return PixelIcons.SETTINGS_GOOGLE
		Target.DISCORD: return PixelIcons.SETTINGS_DISCORD
		Target.NEW_GAME: return PixelIcons.SETTINGS_RESET
		Target.BUG_REPORT: return PixelIcons.SETTINGS_BUG
		Target.ERROR_REPORTS: return PixelIcons.SETTINGS_REPORTS
		Target.WIKI: return PixelIcons.SETTINGS_WIKI
		Target.AD_PRIVACY: return PixelIcons.SETTINGS_PRIVACY
	return -1


## Stan przełącznika na lampce: 1 wł., 0 wył., -1 bez lampki.
func toggle_state(t: int) -> int:
	match t:
		Target.SOUND: return int(sound_on)
		Target.TOOLTIPS: return int(tooltips_on)
		Target.TUTORIAL: return int(tutorial_on)
		Target.PUSH_ATTACKS: return int(push_attacks)
		Target.PUSH_MERCHANT: return int(push_merchant)
		Target.PUSH_BUILD: return int(push_build)
		Target.ERROR_REPORTS: return int(error_reports)
	return -1


## Napis na przycisku z ikoną: nazwa bez „: wł./wył.” (stan pokazuje lampka), język bez nazwy (flagi).
func button_name(t: int) -> String:
	match t:
		Target.LANGUAGE: return Lang.t("Język")
		Target.SOUND: return Lang.t("Dźwięk")
		Target.TOOLTIPS: return Lang.t("Podpowiedzi")
		Target.TUTORIAL: return Lang.t("Samouczek")
		Target.PUSH_ATTACKS: return Lang.t("Ataki")
		Target.PUSH_MERCHANT: return Lang.t("Wóz kupca")
		Target.PUSH_BUILD: return Lang.t("Koniec budowy")
		Target.ERROR_REPORTS: return Lang.t("Raporty błędów")
	return label(t)


func label(t: int) -> String:
	if t == Target.LANGUAGE:
		return Lang.t("Język: %s") % LANGUAGES[language]
	if t == Target.TUTORIAL:
		return Lang.t(TUTORIAL_ON) if tutorial_on else Lang.t(TUTORIAL_OFF)
	if t == Target.SOUND:
		return Lang.t(SOUND_ON) if sound_on else Lang.t(SOUND_OFF)
	if t == Target.TOOLTIPS:
		return Lang.t(TOOLTIPS_ON) if tooltips_on else Lang.t(TOOLTIPS_OFF)
	if t == Target.PUSH_ATTACKS:
		return Lang.t(PUSH_ATTACKS_ON) if push_attacks else Lang.t(PUSH_ATTACKS_OFF)
	if t == Target.PUSH_MERCHANT:
		return Lang.t(PUSH_MERCHANT_ON) if push_merchant else Lang.t(PUSH_MERCHANT_OFF)
	if t == Target.PUSH_BUILD:
		return Lang.t(PUSH_BUILD_ON) if push_build else Lang.t(PUSH_BUILD_OFF)
	if t == Target.ERROR_REPORTS:
		return Lang.t(ERROR_REPORTS_ON) if error_reports else Lang.t(ERROR_REPORTS_OFF)
	if t == Target.GOOGLE_SIGN_IN:
		return Lang.t(GOOGLE_CHANGE) if account_linked else Lang.t(GOOGLE_SIGN_IN)
	if t == Target.BUG_CATEGORY:
		return Lang.t(BUG_CATEGORY) % BugReport.category_label(bug_category)
	if t == Target.CONFIRM_YES and screen == Screen.CONFIRM_TUTORIAL:
		return Lang.t(TUTORIAL_YES)
	if t == Target.CONFIRM_YES and screen == Screen.CONFIRM_ACCOUNT:
		return Lang.t(ACCOUNT_SWITCH_YES)
	return Lang.t(str(LABELS.get(t, "")))


## Nagłówek ekranu: tytuł ustawień albo pytanie potwierdzenia.
func head() -> String:
	match screen:
		Screen.CONFIRM:
			return Lang.t(CONFIRM_TEXT)
		Screen.CONFIRM_TUTORIAL:
			return Lang.t(TUTORIAL_CONFIRM_TEXT)
		Screen.CONFIRM_ACCOUNT:
			return Lang.t(ACCOUNT_SWITCH_TEXT)
	return title_of(screen)


## Tytuł na wstędze okienka ekranu `s` (potwierdzenie: nazwa sprawy, pytanie stoi w okienku).
static func title_of(s: int) -> String:
	match s:
		Screen.CONFIRM:
			return Lang.t(LABELS[Target.NEW_GAME])
		Screen.CONFIRM_TUTORIAL:
			return Lang.t("Samouczek")
		Screen.NOTIFY:
			return Lang.t(NOTIFY_TITLE)
		Screen.ACCOUNT, Screen.CONFIRM_ACCOUNT:
			return Lang.t(ACCOUNT_TITLE)
		Screen.BUG_REPORT:
			return Lang.t(BUG_TITLE)
	return Lang.t(TITLE)


static func net_note(s: int) -> String:
	return Lang.t(NET_NOTES[clampi(s, 0, NET_NOTES.size() - 1)])


## Stopka w jednej linii: stan połączenia i wersja gry.
static func footer_text(s: int) -> String:
	return "%s · %s" % [net_note(s), version_text()]


## Wersja gry z project.godot, np. „Wersja 0.3.0”.
static func version_text() -> String:
	return Lang.t("Wersja %s") % str(ProjectSettings.get_setting("application/config/version", "?"))


## Wynik dotknięcia przycisku `t`: przełącza ekrany albo wysyła sygnał do gry.
func activate(t: int) -> void:
	hint = ""
	if t != Target.BUG_FIELD:
		focus_bug_field(false)
	match t:
		Target.LANGUAGE:
			language = (language + 1) % LANGUAGES.size()
			hint = RESTART_HINTS[language]
			language_changed.emit(language)
		Target.SOUND:
			sound_on = not sound_on
			sound_changed.emit(sound_on)
		Target.TOOLTIPS:
			tooltips_on = not tooltips_on
			tooltips_changed.emit(tooltips_on)
		Target.DISCORD:
			hint = CommunityLink.open_discord()
		Target.WIKI:
			wiki_requested.emit()
		Target.AD_PRIVACY:
			hint = Lang.t(AD_PRIVACY_WAIT)
			if not ad_privacy_busy:
				ad_privacy_busy = true
				ad_privacy_requested.emit()
		Target.NEW_GAME:
			screen = Screen.CONFIRM
			hint = Lang.t(RESET_WARNING)
		Target.TUTORIAL:
			if tutorial_on:
				screen = Screen.CONFIRM_TUTORIAL
				hint = _tutorial_warning()
			else:
				tutorial_on = true
				tutorial_changed.emit(true)
		Target.ACCOUNT:
			screen = Screen.ACCOUNT
			hint = Lang.t(GOOGLE_WAIT) if google_busy else _account_note()
		Target.GOOGLE_SIGN_IN:
			if google_busy:
				hint = Lang.t(GOOGLE_WAIT)
			elif not google_available:
				hint = Lang.t(GOOGLE_UNAVAILABLE)
			else:
				google_busy = true
				hint = Lang.t(GOOGLE_WAIT)
				google_requested.emit()
		Target.ERROR_REPORTS:
			error_reports = not error_reports
			hint = Lang.t(ERROR_REPORTS_NOTE)
			error_reports_changed.emit(error_reports)
		Target.ACCOUNT_BACK:
			screen = Screen.SETTINGS
		Target.BUG_REPORT:
			screen = Screen.BUG_REPORT
			hint = Lang.t(BUG_WAIT) if bug_busy else Lang.t(BUG_PRIVACY)
		Target.BUG_CATEGORY:
			bug_category = BugReport.next_category(bug_category)
			hint = Lang.t(BUG_PRIVACY)
		Target.BUG_FIELD:
			hint = Lang.t(BUG_PRIVACY)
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
				hint = Lang.t(RESET_WAIT)
			else:
				hint = Lang.t(RESET_WARNING)
				new_game_requested.emit()
		Target.CONFIRM_NO, Target.NOTIFY_BACK:
			if screen == Screen.CONFIRM and reset_busy:
				hint = Lang.t(RESET_WAIT)  # odpowiedź serwera i tak przyjdzie; okno zostaje do niej
			elif screen == Screen.CONFIRM_ACCOUNT:
				_answer_switch(false)
			else:
				screen = Screen.SETTINGS
		Target.NOTIFY:
			screen = Screen.NOTIFY
			if not push_available:
				hint = Lang.t(PUSH_UNAVAILABLE)
		Target.PUSH_ATTACKS:
			push_attacks = not push_attacks
			push_changed.emit(push_attacks, push_merchant, push_build)
		Target.PUSH_MERCHANT:
			push_merchant = not push_merchant
			push_changed.emit(push_attacks, push_merchant, push_build)
		Target.PUSH_BUILD:
			push_build = not push_build
			push_changed.emit(push_attacks, push_merchant, push_build)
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
	var t := target_at(touch.position, get_viewport_rect().size, screen, ad_privacy_shown)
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
	var age := PixelUi.theme_age
	var under := parent_screen(screen) if is_confirm(screen) else screen
	PixelUi.screen_backdrop(self, Hud.backdrop_rect(view))
	var box := box_rect(view, under)
	PixelUi.panel(self, box, age)
	PixelUi.ribbon(self, box, title_of(under), age, true)
	for t in targets(under, ad_privacy_shown):
		_draw_target(view, under, t, not is_confirm(screen))
	if not is_confirm(screen) and not hint.is_empty():
		PixelFont.draw_centered(self, hint_rect(view, screen), hint, Palette.THATCH[2])
	# stopka nad dolnym paskiem HUD-u, który prześwituje przez przyciemnienie
	PixelFont.draw_centered(self, Rect2(0, view.y - FOOTER_Y, view.x, 10), footer_text(net_state), Palette.WOOD[3])
	if is_confirm(screen):
		_draw_confirm(view)


## Przycisk `t` ekranu `s`; `live`: wciśnięcie widać (pod okienkiem potwierdzenia nie).
func _draw_target(view: Vector2, s: int, t: int, live: bool) -> void:
	var r := target_rect(view, s, t, ad_privacy_shown)
	var age := PixelUi.theme_age
	var pressed := live and _pressed == t
	if t == Target.BUG_FIELD:
		_draw_bug_field(r)
		return
	if t == Target.CLOSE:
		Hud.paint_button(self, r, "", pressed, false)
		PixelUi.close_cross(self, r)
		return
	if CORNER_TARGETS.has(t):
		PixelUi.frame(self, r, age, pressed)
		PixelIcons.draw_action(self, PixelUi.icon_pos(r, PixelIcons.HUD_MENU_SIZE), PixelIcons.ACTION_BACK)
		return
	PixelUi.frame(self, r, age, pressed)
	var dy := floorf((r.size.y - PixelIcons.HUD_MENU_SIZE) / 2.0)
	var icon := icon_of(t)
	if icon >= 0:
		PixelIcons.draw_settings(self, r.position + Vector2(ICON_X, dy), icon)
	elif t == Target.PUSH_ATTACKS:
		PixelIcons.draw_battle(self, r.position + Vector2(ICON_X, dy), PixelIcons.BATTLE_SWORD)
	elif t == Target.PUSH_BUILD:
		PixelIcons.draw_hud_menu(self, r.position + Vector2(ICON_X, dy), 0)
	var name_x := NAME_X if icon >= 0 or t == Target.PUSH_ATTACKS or t == Target.PUSH_BUILD else 0
	if t == Target.LANGUAGE:
		name_x = ICON_X + 3
	var text := button_name(t)
	var col: Color = Palette.ACCENT if t == Target.NEW_GAME else Palette.INK
	var ty := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	if name_x == 0:
		PixelFont.draw_centered(self, r, text, col)
	else:
		PixelFont.draw_text(self, Vector2(r.position.x + name_x, ty), text, col)
	if t == Target.LANGUAGE:
		_draw_flags(r)
	var state := toggle_state(t)
	if state >= 0:
		var lamp := lamp_rect(r)
		draw_rect(lamp.grow(1), Palette.SHADOW)
		draw_rect(lamp, Palette.VALID if state == 1 else PixelUi.frame_ramp(age)[0])


## Lampka przełącznika przy prawym brzegu przycisku `r`.
static func lamp_rect(r: Rect2) -> Rect2:
	return Rect2(r.end.x - 4 - LAMP, r.position.y + floorf((r.size.y - LAMP) / 2.0), LAMP, LAMP)


## Flagi języków przy prawym brzegu przycisku `r` (od lewej w kolejności LANGUAGES).
static func flag_pos(r: Rect2, i: int) -> Vector2:
	var n := LANGUAGES.size()
	var x := r.end.x - 4 - n * PixelIcons.FLAG_W - (n - 1) * 3 + i * (PixelIcons.FLAG_W + 3)
	return Vector2(x, r.position.y + floorf((r.size.y - PixelIcons.FLAG_H) / 2.0))


## Flagi PL i EN: wybrana w obrysie INK, druga przygaszona.
func _draw_flags(r: Rect2) -> void:
	for i in LANGUAGES.size():
		var at := flag_pos(r, i)
		if i == language:
			CastleView.draw_frame(self, Rect2i(Rect2(at - Vector2.ONE, Vector2(PixelIcons.FLAG_W + 2, PixelIcons.FLAG_H + 2))), Palette.INK)
		PixelIcons.draw_flag(self, at, i, Color.WHITE if i == language else Color(1, 1, 1, PixelUi.ICON_DISABLED_ALPHA))


## Okienko potwierdzenia nad Ustawieniami (#673): pytanie, ostrzeżenie (podpowiedź) i Tak/Nie.
func _draw_confirm(view: Vector2) -> void:
	var c := confirm_rect(view)
	PixelUi.popup(self, view, c, title_of(screen))
	PixelFont.draw_centered(self, Rect2(c.position.x, question_y(view), c.size.x, PixelFont.LINE), head(), Palette.INK)
	if not hint.is_empty():
		PixelFont.draw_centered(self, hint_rect(view, screen), hint, Palette.ACCENT if screen == Screen.CONFIRM else Palette.THATCH[2])
	var yes := target_rect(view, screen, Target.CONFIRM_YES)
	PixelUi.framed_button(self, yes, "", PixelUi.theme_age, _pressed == Target.CONFIRM_YES, false)
	PixelFont.draw_centered(self, yes, label(Target.CONFIRM_YES), Palette.ACCENT if screen == Screen.CONFIRM else Palette.INK)
	Hud.paint_button(self, target_rect(view, screen, Target.CONFIRM_NO), label(Target.CONFIRM_NO),
			_pressed == Target.CONFIRM_NO, false)


## Pole opisu zgłoszenia: ramka, ostatnie linie tekstu (albo podpowiedź) i licznik znaków pod spodem.
func _draw_bug_field(r: Rect2) -> void:
	# ramka epoki (#673): wciśnięta (ciemne pole) przy pisaniu, z obrysem INK
	PixelUi.frame(self, r, PixelUi.theme_age, true)
	if bug_focused:
		CastleView.draw_frame(self, Rect2i(r), Palette.INK)
	if bug_text.strip_edges().is_empty() and not bug_focused:
		PixelFont.draw_text(self, r.position + Vector2(3, 3), Lang.t(BUG_PLACEHOLDER), Palette.WOOD[2])
	else:
		var lines := bug_lines(bug_text)
		for i in lines.size():
			PixelFont.draw_text(self, r.position + Vector2(3, 3 + i * BUG_LINE_H), lines[i], Palette.INK)
	PixelFont.draw_right(self, r.end.x, r.end.y + 1, bug_counter(bug_text), Palette.WOOD[3])
