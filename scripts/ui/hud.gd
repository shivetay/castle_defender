class_name Hud
extends Node2D
## Interfejs nad mapą (nie przesuwa się z kamerą), w poziomie, pod dwa kciuki: przyciski trybów z prawej,
## a Buduj i Anuluj podglądu budowy z lewej (#661).
## U góry: surowce z ikonami, a z prawej czas budowy (gdy kolejka pracuje) oraz epoka i rok.
## U dołu pasek komunikatu z FPS. Przyciski trybów stoją w kolumnie przy prawej krawędzi, od góry
## (po teście na telefonie: mniejsze i nie zasłaniają środka mapy):
## - oglądanie: Buduj, Badania, Wojsko, Obrona, Kolejka (z liczbą zleceń, #163), a Ustawienia (#177)
##   stoją osobno w prawym dolnym rogu, nad paskiem komunikatu (#661);
##   Oblężenie i Wyprawa (PvE) są na karcie Strażnicy,
##   dotknięcie budynku otwiera kartę, a dotknięcie czasu budowy na górnym pasku otwiera Kolejkę,
## - budowa: Gotowe, Zmień (wraca do panelu budowy) i Anuluj (kończy stawianie bez zmiany
##   wyboru); dotknięcie mapy pokazuje podgląd budynku (#509, ADR 0040): cztery strzałki wokół
##   ramki przesuwają go o kratkę, a przy lewej krawędzi nad paskiem komunikatu Buduj zleca budowę
##   i Anuluj pod nim zamyka podgląd (#661); przy wale i palisadzie w kolumnie długość odcinka (1–3 kratki) i orientacja
##   (Poziomo/Pionowo, #371),
## - karta budynku: stan, koszt ulepszenia oraz Ulepsz, Rozbierz (Anuluj dla zlecenia), przy budynku
##   rekrutacji Szkol, przy Strażnicy Oblężenie i Wyprawa, przy Komendzie umocnień Sprawdź i Domknij
##   (#199), i Zamknij, wyśrodkowane nad paskiem komunikatu.
## Dotknięcia przycisków nie trafiają do kamery. Gdy otwarty jest ekran
## na całą mapę (np. drzewko badań, `overlay`), HUD rysuje tylko górny i dolny pasek.

signal build_pressed
signal change_pressed
signal build_mode_changed(building: bool)
## Zmiana długości albo orientacji odcinka wału/palisady w trybie budowy (#371).
signal segment_changed
## Zmiana epoki, od której staje nowy budynek w trybie budowy (#664, ADR 0064).
signal build_age_changed
## Podgląd budowy (#509): strzałka o kratkę w kierunku `dir`, Buduj i Anuluj podglądu.
signal preview_moved(dir: Vector2i)
signal preview_confirmed
signal preview_discarded
signal siege_pressed
signal speed_pressed
signal upgrade_pressed
signal demolish_pressed
## Pierwsze dotknięcie Rozbierz (#573): gra pokazuje pytanie, rozbiórka czeka na drugie dotknięcie.
signal demolish_armed
signal card_closed
signal research_pressed
signal army_pressed
signal recruit_pressed
signal attack_pressed
## Rankingi z karty Strażnicy: PvP (#27) i PvE (#242).
signal ranking_pressed
signal defence_pressed
signal queue_pressed
signal settings_pressed
## Komenda umocnień (#199): Sprawdź szczelność / uszczelnij lukę.
signal check_pressed
signal seal_pressed
## Dotknięto surowca na górnym pasku (okienko z produkcją, InfoText.resource).
signal resource_pressed(res: int)
## Dotknięto portretu władcy (#228) w lewym górnym rogu.
signal portrait_pressed
## Dotknięto Sklep na karcie Targu (#408).
signal shop_pressed

enum CardButton { UPGRADE, DEMOLISH, RECRUIT, CLOSE, SIEGE, ATTACK, CHECK, SEAL, RANKING, SHOP }
## Cele dotyku: przyciski kolumny i przyciski karty.
enum Target { NONE = -1, SIEGE = 1, BUILD = 2, DONE = 3, RESEARCH = 4, ARMY = 5, CHANGE = 6, SPEED = 7, ATTACK = 8, DEFENCE = 9, QUEUE = 10, SETTINGS = 11, CANCEL = 12, PORTRAIT = 13, LENGTH = 14, ORIENT = 15, CONFIRM = 16, DISCARD = 17, ARROW_UP = 18, ARROW_DOWN = 19, ARROW_LEFT = 20, ARROW_RIGHT = 21, AGE = 22, RESOURCE = 50, CARD = 100 }

const BAR_H := 12
## Margines treści od lewej i prawej krawędzi ekranu. Zaokrąglone narożniki telefonów ucinają
## ok. 10 px logicznych przy samej górze i dole, a Android nie zgłasza ich jako strefy
## niebezpiecznej, więc margines jest stały; wycięcia (np. na kamerę) dokładają do niego.
const CORNER_INSET := 12
## Przycisk 48×16 px logicznych (po teście na telefonie mniejszy niż wcześniejsze 56×22; decyzja
## właściciela). Przy skali 6 to ok. 37 dp wysokości, mniej niż zalecane 48 dp, ale ponad
## minimum 12×12 px z CLAUDE.md.
const BUTTON_SIZE := Vector2(48, 16)
const BUTTON_GAP := 3
## Główna kolumna (tryb oglądania, #150): przyciski z ikoną zamiast napisu, żeby nie zasłaniały mapy.
## Nazwa pojawia się w dymku obok, póki palec trzyma przycisk.
const ICON_BUTTON_SIZE := Vector2(18, 16)
## Miejsce na FPS z prawej strony paska komunikatu (do testów wydajności na telefonie).
const FPS_WIDTH := 40
## Najszerszy komunikat, który mieści się w dolnym pasku obok FPS na ekranie 320 px.
const MESSAGE_MAX_WIDTH := 320 - 2 * CORNER_INSET - FPS_WIDTH
const CARD_LABELS: Array[String] = ["Ulepsz", "Rozbierz", "Zamknij"]
## Karta budynku rekrutacji ma czwarty przycisk Szkol przed Zamknij.
const RECRUIT_CARD_LABELS: Array[String] = ["Ulepsz", "Rozbierz", "Szkol", "Zamknij"]
## Karta Strażnicy (#177): z niej rusza się na fale samouczka (Oblężenie) i na zamki botów (Wyprawa),
## a Ranking pokazuje tabelę PvP (#27). Strażnica ma jeden poziom i nie da się jej rozebrać, więc nie
## ma Ulepsz ani Rozbierz.
const PVE_CARD_LABELS: Array[String] = ["Oblężenie", "Wyprawa", "Ranking", "Zamknij"]
## Karta Komendy umocnień (#199): Sprawdź / Domknij obok Ulepsz i Rozbierz.
const CHECK_LABEL := "Sprawdź"
const SEAL_LABEL := "Domknij"
const EXPEDITION_LABEL := "Wyprawa"
const RANKING_LABEL := "Ranking"
## Karta Targu (#408): sam Sklep i Zamknij (Targu nie da się ulepszyć ani rozebrać).
const SHOP_LABEL := "Sklep"
const ARMY_LABEL := "Wojsko"
const CANCEL_LABEL := "Anuluj"
## Rozbierz po pierwszym dotknięciu (#573), jak „Na pewno” przy anulowaniu w kolejce.
const DEMOLISH_CONFIRM_LABEL := "Na pewno"
## Przyciski odcinka wału i palisady w trybie budowy (#371).
const LENGTH_LABELS: Array[String] = ["1 kratka", "2 kratki", "3 kratki"]
const HORIZONTAL_LABEL := "Poziomo"
## Przyciski podglądu budowy (#509): zlecenie i zamknięcie podglądu.
const CONFIRM_LABEL := "Buduj"
const DISCARD_LABEL := "Anuluj"
## Strzałki podglądu: cel 12×12 px logicznych (minimum z CLAUDE.md), 2 px od ramki.
const ARROW_SIZE := 12
const ARROW_GAP := 2
## Kolejność celów podglądu przy szukaniu dotkniętego (strzałki, potem przyciski).
const PREVIEW_TARGETS: Array[int] = [Target.ARROW_UP, Target.ARROW_DOWN, Target.ARROW_LEFT, Target.ARROW_RIGHT,
		Target.CONFIRM, Target.DISCARD]
const VERTICAL_LABEL := "Pionowo"
const SIEGE_LABEL := "Oblężenie"
## Przycisk karty Dworu (#31): ekran generałów.
const GENERALS_LABEL := "Generał."
const ATTACK_LABEL := "Atak"
const DEFENCE_LABEL := "Obrona"
const QUEUE_LABEL := "Kolejka"
const SETTINGS_LABEL := "Ustawienia"
const GOAL_PREFIX := "Cel:"
const BUILD_LABEL := "Buduj"
const DONE_LABEL := "Gotowe"
const CHANGE_LABEL := "Zmień"
const RESEARCH_LABEL := "Badania"
## Komunikat w trybie oglądania i po dotknięciu wyszarzonego Oblężenia (bitwa dojdzie w #14).
const VIEW_MESSAGE := "Dotknij budynku albo wybierz Buduj"
const SIEGE_LATER_MESSAGE := "Wszystkie fale samouczka obronione"
const ICON_GAP := 2
const RESOURCE_GAP := 7

var economy: Economy
var message := ""
## Tryb budowy: w kolumnie Gotowe, Zmień i Anuluj zamiast przycisków trybów.
var building := false
## Wybrany rodzaj budynku (BuildingTypes.Kind), ustawia go panel budowy.
var selected_kind := 0
## Odcinek wału albo palisady (#371): długość 1..BuildConfig.SEGMENT_MAX i orientacja (pionowo w dół
## albo poziomo w prawo od dotkniętej kratki). Trzyma się do wyjścia z trybu budowy.
var segment_length := 1
var segment_vertical := false
## Epoki, od których można postawić wybrany budynek (BuildConfig.build_ages, #664, ADR 0064), i wybrana z nich.
## Ustawia je gra; przy więcej niż jednej epoce kolumna trybu budowy ma przycisk epoki, który je przełącza.
var build_ages: Array[int] = []
var build_age := -1
## Ramka podglądu budowy na ekranie (#509), w pikselach widoku; pusta: bez podglądu, strzałek i Buduj.
## Ustawia ją gra co klatkę z pozycji kamery.
var preview_frame := Rect2()
## Karta budynku: widoczna, gdy card_title nie jest pusty.
var card_title := ""
## Tekst z prawej strony karty, np. „poziom 2/5” albo „budowa 0:42”.
var card_status := ""
var card_can_upgrade := true
## Linia pod tytułem karty: koszt i czas ulepszenia albo informacja o maksymalnym poziomie.
var card_info := ""
## Fragmenty card_info na czerwono (brakujące surowce na ulepszenie).
var card_info_missing: PackedStringArray = []
## Linia „Wymaga: …” karty (wymagania następnego poziomu) i czy są spełnione; pusta: bez linii.
var card_needs := ""
var card_needs_ok := true
## Środkowy przycisk: Rozbierz, a dla budynku w kolejce Anuluj.
var card_cancel := false
var card_middle_enabled := true
## Rozbierz czeka na potwierdzenie (#573): drugie dotknięcie rozbiera, każda inna akcja odwołuje.
var demolish_confirm := false
## Karta budynku rekrutacji (z przyciskiem Szkol).
var card_recruit := false
## Karta Dworu (#31): przycisk rekrutacji to Generałowie (z card_recruit).
var card_generals := false
## Karta Strażnicy (z Oblężeniem i Wyprawą, #177).
var card_pve := false
## Karta Komendy umocnień (#199): Sprawdź i Domknij.
var card_seal := false
## Karta donżonu (#232): sam Zamknij, bo donżonu nie można ulepszyć ani rozebrać.
var card_plain := false
## Karta Targu (#408): Sklep i Zamknij.
var card_market := false
## Przycisk Sprawdź niedostępny (trwa odliczanie).
var card_check_disabled := false
## Przycisk Domknij niedostępny (brak wykrytych luk).
var card_seal_disabled := true
## Czas budowy w prawym górnym rogu; pusty, gdy kolejka stoi.
var queue_text := ""
## Czas do końca badania w prawym górnym rogu, np. „Bad. 0:42”; pusty, gdy nic się nie bada.
var research_text := ""
## Epoka i rok w prawym górnym rogu, np. „Epoka I · 550 r.”.
var age_text := ""
## Lewa i prawa granica treści w pikselach widoku (z marginesem narożników i wycięć).
var content_left := float(CORNER_INSET)
var content_right := 320.0 - CORNER_INSET
## Ekran na całą mapę (drzewko badań) przykrywa przyciski HUD i sam obsługuje dotyk.
var overlay := false
## Trwa bitwa (samouczek PvE #16): w kolumnie jest tylko Tempo, a dotknięcia mapy nic nie robią.
var battle := false
## Bieżący cel samouczka (#185), np. „Postaw Koszary”; pusty po 5. fali. Pokazuje się pod górnym
## paskiem, poza bitwą i ekranami na całą mapę.
var goal_text := ""
## Władca (Rulers) z portretem w okręgu w lewym górnym rogu (#228); pusty, dopóki gracz nie przejdzie
## onboardingu. Portret stoi pod paskiem celu i znika w bitwie i pod ekranami na całą mapę.
var ruler_id := ""
## Zlecenia budowy i szkolenia razem (licznik na przycisku Kolejka).
var queue_count := 0
## Nowe ataki na zamek od ostatniego obejrzenia Historii (#328): czerwona kropka nad Obroną.
var defence_alert := false
## Nowe wiadomości albo nagrody w poczcie władcy (#411): zwój w rogu portretu.
var mail_news := false
## Napis przycisku tempa, np. „Tempo ×2”.
var speed_label := "Tempo ×1"
## Przycisk do podświetlenia przez mini-samouczek (#251, TutorialHints): Target, przycisk karty jako
## CARD + CardButton, albo NONE.
var hint_target: int = Target.NONE

var _pressed: int = Target.NONE


func _process(_delta: float) -> void:
	var bounds := content_bounds(get_viewport_rect().size, safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()


# --- Układ -----------------------------------------------------------------------------------

## Granice treści dla widoku `view` i strefy bezpiecznej `safe` (w pikselach widoku; pusta, gdy
## system jej nie podaje): nigdy bliżej krawędzi niż CORNER_INSET.
static func content_bounds(view: Vector2, safe: Rect2) -> Vector2:
	var left := float(CORNER_INSET)
	var right := view.x - CORNER_INSET
	if safe.has_area():
		left = maxf(left, ceilf(safe.position.x))
		right = minf(right, floorf(safe.end.x))
	# zabezpieczenie przed nietypową strefą bezpieczną: prawa granica nigdy nie przed lewą
	right = maxf(right, left)
	return Vector2(left, right)


## Strefa bezpieczna ekranu przeliczona na piksele widoku `viewport` (pusta, gdy system jej nie
## podaje). Używają jej HUD i ekrany na całą mapę, żeby przyciski stały w tych samych miejscach.
static func safe_area_in_view(viewport: Viewport) -> Rect2:
	var window := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	return safe_area_to_view(DisplayServer.get_display_safe_area(), window, viewport.get_final_transform())


## Strefa bezpieczna `safe` (współrzędne pulpitu) w pikselach widoku: przycięta do okna `window`
## (też współrzędne pulpitu) i przesunięta do jego lewego górnego rogu, potem przez odwrotność
## `xform` widoku. Bez tego okno na drugim monitorze wypychało treść HUD-u poza widok.
## Pusta, gdy system strefy nie podaje albo nie ma ona części wspólnej z oknem.
static func safe_area_to_view(safe: Rect2i, window: Rect2i, xform: Transform2D) -> Rect2:
	if not safe.has_area() or not window.has_area():
		return Rect2()
	var inside := safe.intersection(window)
	if not inside.has_area():
		return Rect2()
	inside.position -= window.position
	return xform.affine_inverse() * Rect2(inside)


## Górna krawędź rzędu przycisków nad paskiem komunikatu.
static func row_y(view: Vector2) -> float:
	return view.y - BAR_H - BUTTON_SIZE.y - 4


## Prawy dolny róg (Zamknij na ekranach na całą mapę).
static func right_corner_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(Vector2(right - BUTTON_SIZE.x, row_y(view)), BUTTON_SIZE)


## Przycisk na lewo od prawego dolnego rogu (Badaj, Szkol, Postaw na ekranach na całą mapę).
static func research_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(Vector2(right - 2 * BUTTON_SIZE.x - BUTTON_GAP, row_y(view)), BUTTON_SIZE)


## Przycisk `i` kolumny przy prawej krawędzi, licząc od góry (pod górnym paskiem).
## `icons`: wąski przycisk z ikoną (główna kolumna, uses_icons).
static func column_rect(right: float, i: int, icons: bool = false) -> Rect2:
	var sz := ICON_BUTTON_SIZE if icons else BUTTON_SIZE
	return Rect2(Vector2(right - sz.x, BAR_H + 4 + i * (sz.y + BUTTON_GAP)), sz)


## Czy kolumna w tym trybie ma przyciski z ikonami (oglądanie zamku) zamiast napisów.
static func uses_icons(is_building: bool, in_battle: bool = false) -> bool:
	return not is_building and not in_battle


## Przyciski kolumny w danym trybie, od góry.
## Przy stawianiu wału albo palisady (`segment`, #371) pod nimi długość i orientacja odcinka, a gdy budynek
## można postawić od kilku epok (`age_switch`, #664), na końcu przycisk epoki.
static func column_targets(is_building: bool, in_battle: bool = false, segment: bool = false,
		age_switch: bool = false) -> Array[int]:
	if in_battle:
		return [Target.SPEED] as Array[int]
	if is_building:
		var out: Array[int] = [Target.DONE, Target.CHANGE, Target.CANCEL]
		if segment:
			out.append_array([Target.LENGTH, Target.ORIENT])
		if age_switch:
			out.append(Target.AGE)
		return out
	# Oblężenie i Atak (PvE) są na karcie Strażnicy (#177), PvP dostanie osobny budynek;
	# Ustawienia stoją osobno w prawym dolnym rogu (settings_rect, #661)
	return [Target.BUILD, Target.RESEARCH, Target.ARMY, Target.DEFENCE, Target.QUEUE] as Array[int]


## Ustawienia przy oglądaniu zamku (#661): ikona przy prawej granicy treści, w rzędzie nad paskiem
## komunikatu, z dala od przycisków trybów u góry kolumny.
static func settings_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(Vector2(right - ICON_BUTTON_SIZE.x, row_y(view)), ICON_BUTTON_SIZE)


## Czy widać Ustawienia w prawym dolnym rogu: tylko przy oglądaniu zamku, bez karty budynku i poza bitwą.
static func shows_settings(is_building: bool, card_open: bool, in_battle: bool) -> bool:
	return not is_building and not card_open and not in_battle


## Ikona (indeks PixelIcons.MENU) przycisku `t` z trybu oglądania; -1, gdy przycisk nie ma ikony.
static func menu_icon(t: int) -> int:
	return [Target.BUILD, Target.RESEARCH, Target.ARMY, Target.DEFENCE, Target.QUEUE, Target.SETTINGS].find(t)


## Przyciski karty (CardButton) od lewej: Ulepsz, Rozbierz, [Szkol,] Zamknij; Strażnica: Oblężenie,
## Wyprawa, Ranking, Zamknij; Komenda umocnień: Ulepsz, Rozbierz, Sprawdź, Domknij, Zamknij (#199);
## donżon: sam Zamknij (#232).
static func card_buttons(recruit: bool = false, pve: bool = false, seal: bool = false,
		plain: bool = false, market: bool = false) -> Array[int]:
	if market:
		return [CardButton.SHOP, CardButton.CLOSE] as Array[int]
	if plain:
		return [CardButton.CLOSE] as Array[int]
	if pve:
		return [CardButton.SIEGE, CardButton.ATTACK, CardButton.RANKING, CardButton.CLOSE] as Array[int]
	if seal:
		return [CardButton.UPGRADE, CardButton.DEMOLISH, CardButton.CHECK, CardButton.SEAL, CardButton.CLOSE] as Array[int]
	if recruit:
		return [CardButton.UPGRADE, CardButton.DEMOLISH, CardButton.RECRUIT, CardButton.CLOSE] as Array[int]
	return [CardButton.UPGRADE, CardButton.DEMOLISH, CardButton.CLOSE] as Array[int]


static func card_label(button: int) -> String:
	match button:
		CardButton.UPGRADE:
			return CARD_LABELS[0]
		CardButton.DEMOLISH:
			return CARD_LABELS[1]
		CardButton.RECRUIT:
			return RECRUIT_CARD_LABELS[2]
		CardButton.SIEGE:
			return SIEGE_LABEL
		CardButton.ATTACK:
			return EXPEDITION_LABEL
		CardButton.RANKING:
			return RANKING_LABEL
		CardButton.CHECK:
			return CHECK_LABEL
		CardButton.SEAL:
			return SEAL_LABEL
		CardButton.SHOP:
			return SHOP_LABEL
	return CARD_LABELS[2]


## Przyciski karty budynku, wyśrodkowane nad paskiem komunikatu.
static func card_rects(view: Vector2, recruit: bool = false, pve: bool = false, seal: bool = false,
		plain: bool = false, market: bool = false) -> Array[Rect2]:
	var n := card_buttons(recruit, pve, seal, plain, market).size()
	var total := n * BUTTON_SIZE.x + (n - 1) * BUTTON_GAP
	var x := floorf((view.x - total) / 2.0)
	var out: Array[Rect2] = []
	for i in n:
		out.append(Rect2(Vector2(x + i * (BUTTON_SIZE.x + BUTTON_GAP), row_y(view)), BUTTON_SIZE))
	return out


## Najmniejsza szerokość tła karty: dłuższe opisy łamią się na linie zamiast ucinać się „...”.
const CARD_MIN_W := 200


## Linie opisu karty: `info` złamane na szerokość `width`, a pod nim linie `needs` (card_needs_lines).
## Koszt „120 Dr” nie rozrywa się między liniami: liczba i skrót surowca łamią się razem.
static func card_lines(info: String, needs: String, width: int) -> PackedStringArray:
	var words := info.split(" ", false)
	var groups: PackedStringArray = []
	var i := 0
	while i < words.size():
		var w := words[i]
		var next := words[i + 1] if i + 1 < words.size() else ""
		if w.is_valid_int() and EconomyConfig.SHORT_NAMES.has(next.trim_suffix(",")):
			w += " " + next
			i += 1
		groups.append(w)
		i += 1
	var out: PackedStringArray = []
	var line := ""
	for g in groups:
		var cand := g if line.is_empty() else line + " " + g
		if line.is_empty() or PixelFont.text_width(cand) <= width:
			line = cand
		else:
			out.append(line)
			line = g
	if not line.is_empty():
		out.append(line)
	out.append_array(card_needs_lines(needs, width))
	return out


## Linie „Wymaga: …” karty (pusta tablica bez wymagań).
static func card_needs_lines(needs: String, width: int) -> PackedStringArray:
	return PixelFont.wrap(needs, width) if not needs.is_empty() else PackedStringArray()


## Tło karty z `lines` liniami opisu: tytuł, opis, przyciski; co najmniej CARD_MIN_W szerokie,
## wyśrodkowane nad przyciskami.
static func card_panel(view: Vector2, line_count: int, recruit: bool = false, pve: bool = false,
		seal: bool = false, plain: bool = false, market: bool = false) -> Rect2:
	var rects := card_rects(view, recruit, pve, seal, plain, market)
	var span := rects[-1].end.x - rects[0].position.x + 8
	var w := maxf(span, CARD_MIN_W)
	var top := rects[0].position.y - 13 - PixelFont.LINE * maxi(1, line_count) - 5
	return Rect2(floorf((view.x - w) / 2.0), top, w, rects[0].end.y + 4 - top)


## Przycisk karty (CardButton) na miejscu `i`.
static func card_button(i: int, recruit: bool, pve: bool = false, seal: bool = false, plain: bool = false,
		market: bool = false) -> int:
	return card_buttons(recruit, pve, seal, plain, market)[i]


## Cel pod punktem `p` w danym stanie interfejsu. Przyciski karty to CARD + CardButton.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, is_building: bool, card_open: bool,
		recruit_card: bool = false, in_battle: bool = false, pve_card: bool = false,
		seal_card: bool = false, plain_card: bool = false, market_card: bool = false, segment: bool = false,
		age_switch: bool = false) -> int:
	if card_open and not in_battle:
		var i := hit(card_rects(view, recruit_card, pve_card, seal_card, plain_card, market_card), p)
		return Target.CARD + card_button(i, recruit_card, pve_card, seal_card, plain_card, market_card) if i >= 0 \
				else Target.NONE
	if shows_settings(is_building, false, in_battle) and settings_rect(view, right).has_point(p):
		return Target.SETTINGS
	var targets := column_targets(is_building, in_battle, segment, age_switch)
	var icons := uses_icons(is_building, in_battle)
	for i in targets.size():
		if column_rect(right, i, icons).has_point(p):
			return targets[i]
	return Target.NONE


## Indeks prostokąta pod punktem albo -1.
static func hit(rects: Array[Rect2], p: Vector2) -> int:
	for i in rects.size():
		if rects[i].has_point(p):
			return i
	return -1


# --- Stan --------------------------------------------------------------------------------------

func show_card(title: String, status: String, can_upgrade: bool, cancel: bool, middle_enabled: bool) -> void:
	card_title = title
	card_status = status
	card_can_upgrade = can_upgrade
	card_cancel = cancel
	card_middle_enabled = middle_enabled
	if cancel or not middle_enabled:
		demolish_confirm = false


func hide_card() -> void:
	card_title = ""
	demolish_confirm = false


## Odwołuje czekającą rozbiórkę (#573), np. po zaznaczeniu innego budynku.
func cancel_demolish() -> void:
	demolish_confirm = false


## Pytanie na pasku przy pierwszym dotknięciu Rozbierz (#573); `cells` > 1 to odcinek wału lub palisady.
static func demolish_confirm_text(kind: int, level: int, cells: int) -> String:
	if cells > 1:
		return "Rozebrać cały odcinek (%d kratki)? Surowce nie wrócą" % cells
	return "Rozebrać %s? Surowce nie wrócą" % BuildingTypes.short_name_of(kind, level)


func is_card_open() -> bool:
	return not card_title.is_empty()


## Włącza albo wyłącza tryb budowy i powiadamia grę.
func set_building(on: bool) -> void:
	if building == on:
		return
	building = on
	if not on:
		segment_length = 1
		segment_vertical = false
	build_mode_changed.emit(on)


## Czy widać podgląd budowy ze strzałkami i Buduj (#509).
func shows_preview() -> bool:
	return building and not battle and not overlay and preview_frame.has_area()


## Prostokąt celu podglądu `t` dla ramki `frame` (piksele widoku). Strzałki stoją 2 px od środka boku
## ramki, a przy krawędzi ekranu przesuwają się do środka: w granicach treści [left, right], pod górnym
## paskiem i nad rzędem przycisków, a nad przyciskami Buduj i Anuluj podnoszą się ponad nie. Buduj
## i Anuluj stoją pionowo przy lewej granicy treści (#661): Anuluj w rzędzie nad paskiem komunikatu,
## Buduj tuż nad nim.
static func preview_rect(t: int, view: Vector2, left: float, right: float, frame: Rect2) -> Rect2:
	var a := float(ARROW_SIZE)
	var discard_y := row_y(view)
	var confirm_y := discard_y - BUTTON_SIZE.y - BUTTON_GAP
	if t == Target.CONFIRM or t == Target.DISCARD:
		return Rect2(Vector2(left, confirm_y if t == Target.CONFIRM else discard_y), BUTTON_SIZE)
	var c := (frame.position + frame.size * 0.5).floor()
	var at := Vector2.ZERO
	match t:
		Target.ARROW_UP:
			at = Vector2(c.x - a * 0.5, frame.position.y - ARROW_GAP - a)
		Target.ARROW_DOWN:
			at = Vector2(c.x - a * 0.5, frame.end.y + ARROW_GAP)
		Target.ARROW_LEFT:
			at = Vector2(frame.position.x - ARROW_GAP - a, c.y - a * 0.5)
		Target.ARROW_RIGHT:
			at = Vector2(frame.end.x + ARROW_GAP, c.y - a * 0.5)
		_:
			return Rect2()
	at.x = clampf(at.x, left, maxf(left, right - a))
	at.y = clampf(at.y, BAR_H, maxf(float(BAR_H), row_y(view) - a))
	# nad kolumną Buduj/Anuluj strzałka staje ponad nią, żeby nie zasłaniać przycisków
	if at.x < left + BUTTON_SIZE.x:
		at.y = maxf(float(BAR_H), minf(at.y, confirm_y - a))
	return Rect2(at.floor(), Vector2(a, a))


## Cel podglądu pod punktem `p` (strzałka, Buduj albo Anuluj) albo NONE.
static func preview_target_at(p: Vector2, view: Vector2, left: float, right: float, frame: Rect2) -> int:
	for t in PREVIEW_TARGETS:
		if preview_rect(t, view, left, right, frame).has_point(p):
			return t
	return Target.NONE


## Kierunek strzałki podglądu (Vector2i.ZERO dla innych celów).
static func arrow_dir(t: int) -> Vector2i:
	match t:
		Target.ARROW_UP:
			return Vector2i.UP
		Target.ARROW_DOWN:
			return Vector2i.DOWN
		Target.ARROW_LEFT:
			return Vector2i.LEFT
		Target.ARROW_RIGHT:
			return Vector2i.RIGHT
	return Vector2i.ZERO


## Czy w trybie budowy widać przyciski odcinka (wybrany wał albo palisada, #371).
func shows_segment() -> bool:
	return building and BuildingTypes.is_wall(selected_kind)


## Czy w trybie budowy widać przycisk epoki (#664): budynek staje od więcej niż jednej epoki.
func shows_age_switch() -> bool:
	return building and build_ages.size() > 1


## Następna epoka z build_ages po wybranej (po ostatniej pierwsza).
func next_build_age() -> void:
	if build_ages.is_empty():
		return
	build_age = build_ages[(build_ages.find(build_age) + 1) % build_ages.size()]


## Napis przycisku epoki, np. „Epoka III”.
static func age_label(age: int) -> String:
	return Ages.age_name(age)


## Długość odcinka do zlecenia: wybrana dla wału i palisady, 1 dla innych budynków.
func build_length() -> int:
	return segment_length if shows_segment() else 1


## Napis przycisku długości albo orientacji odcinka.
static func segment_label(t: int, length: int, vertical: bool) -> String:
	if t == Target.LENGTH:
		return LENGTH_LABELS[clampi(length, 1, LENGTH_LABELS.size()) - 1]
	return VERTICAL_LABEL if vertical else HORIZONTAL_LABEL


# --- Teksty ------------------------------------------------------------------------------------

## Czas w formacie m:ss albo h:mm:ss, zaokrąglony w górę do pełnej sekundy.
static func format_time(ms: int) -> String:
	@warning_ignore("integer_division")
	var s := (maxi(0, ms) + 999) / 1000
	@warning_ignore("integer_division")
	var h := s / 3600
	@warning_ignore("integer_division")
	var m := (s % 3600) / 60
	if h > 0:
		return "%d:%02d:%02d" % [h, m, s % 60]
	return "%d:%02d" % [m, s % 60]


## Koszt jako tekst, np. „120 Dr 40 Ka 40 Ży” (pomija zera).
static func cost_text(cost: Array[int]) -> String:
	var parts: PackedStringArray = []
	for res in cost.size():
		if cost[res] > 0:
			parts.append("%d %s" % [cost[res], EconomyConfig.SHORT_NAMES[res]])
	return " ".join(parts)


## Fragmenty tekstu kosztu, na które nie stać gracza, np. ["120 Dr"] (po teście na telefonie
## brakujące surowce są na czerwono). Format jak w cost_text.
static func missing_tokens(cost: Array[int], amounts: Array[int]) -> PackedStringArray:
	var out: PackedStringArray = []
	for res in cost.size():
		if cost[res] > 0 and res < amounts.size() and amounts[res] < cost[res]:
			out.append("%d %s" % [cost[res], EconomyConfig.SHORT_NAMES[res]])
	return out


## Rysuje tekst kolorem `col`, a fragmenty z `tokens` kolorem `hl` (każdy fragment raz, od lewej).
static func draw_highlighted(ci: CanvasItem, pos: Vector2, text: String, col: Color, tokens: PackedStringArray,
		hl: Color) -> void:
	var x := pos.x
	var rest := text
	while not rest.is_empty():
		var best := -1
		var token := ""
		for t in tokens:
			var i := rest.find(t)
			if i >= 0 and (best < 0 or i < best):
				best = i
				token = t
		if best < 0:
			PixelFont.draw_text(ci, Vector2(x, pos.y), rest, col)
			return
		var before := rest.substr(0, best)
		PixelFont.draw_text(ci, Vector2(x, pos.y), before, col)
		x += PixelFont.text_width(before) + (1 if not before.is_empty() else 0)
		PixelFont.draw_text(ci, Vector2(x, pos.y), token, hl)
		x += PixelFont.text_width(token) + 1
		rest = rest.substr(best + token.length())


## Liczby na pasku surowców (bez ikon). Pełny magazyn wyróżnia kolor liczby (bez dopisku,
## żeby pasek z czasem budowy oraz epoką i rokiem zmieścił się na ekranie 320 px).
static func resource_labels(amounts: Array[int]) -> Array[String]:
	var out: Array[String] = []
	for res in EconomyConfig.count():
		out.append("%d" % amounts[res])
	return out


## Lewe krawędzie ikon na pasku surowców, licząc od x = `left`, i na końcu prawa krawędź paska.
static func resource_layout(amounts: Array[int], left: int) -> Array[int]:
	var xs: Array[int] = []
	var x := left
	for label in resource_labels(amounts):
		xs.append(x)
		x += PixelIcons.RES_SIZE + ICON_GAP + PixelFont.text_width(label) + RESOURCE_GAP
	xs.append(x - RESOURCE_GAP)
	return xs


## Cele dotyku surowców na górnym pasku: od ikony do następnej ikony, na całą wysokość paska; ostatni
## kończy się na swojej liczbie, żeby nie wchodzić na napis kolejki z prawej.
static func resource_rects(amounts: Array[int], left: int) -> Array[Rect2]:
	var xs := resource_layout(amounts, left)
	var out: Array[Rect2] = []
	for i in xs.size() - 1:
		var end := xs[i + 1] if i + 1 < xs.size() - 1 else xs[-1] + 2
		out.append(Rect2(xs[i] - 2, 0, end - xs[i], BAR_H))
	return out


## Tekst w prawym górnym rogu: czas budowy i badania (jeśli trwają) oraz epoka i rok.
static func top_right_text(queue: String, age: String, research: String = "") -> String:
	var parts: PackedStringArray = []
	for part: String in [queue, research, age]:
		if not part.is_empty():
			parts.append(part)
	return "  ".join(parts)


# --- Dotyk -------------------------------------------------------------------------------------

func _target_at(p: Vector2) -> int:
	if overlay:
		return Target.NONE
	if economy != null:
		var res := hit(resource_rects(economy.amounts, int(content_left)), p)
		if res >= 0:
			return Target.RESOURCE + res
	if not battle and queue_text_rect(content_right, queue_text, research_text, age_text).has_point(p):
		return Target.QUEUE
	if shows_portrait() and portrait_rect(content_left, not goal_text.is_empty()).has_point(p):
		return Target.PORTRAIT
	if shows_preview():
		# kolumna trybu budowy ma pierwszeństwo przed strzałką przesuniętą pod nią
		var column := target_at(p, get_viewport_rect().size, content_left, content_right, building, false, false, battle, false,
				false, false, false, shows_segment(), shows_age_switch())
		if column != Target.NONE:
			return column
		return preview_target_at(p, get_viewport_rect().size, content_left, content_right, preview_frame)
	return target_at(p, get_viewport_rect().size, content_left, content_right, building, is_card_open(), card_recruit, battle, card_pve,
			card_seal, card_plain, card_market, shows_segment(), shows_age_switch())


## Prostokąt przycisku `t` (kolumna w danym trybie, Ustawienia w prawym dolnym rogu albo karta,
## CARD + CardButton); pusty, gdy go teraz nie widać.
static func target_rect(t: int, view: Vector2, left: float, right: float, is_building: bool, card_open: bool,
		recruit_card: bool = false, in_battle: bool = false, pve_card: bool = false,
		seal_card: bool = false, plain_card: bool = false, market_card: bool = false, segment: bool = false,
		age_switch: bool = false) -> Rect2:
	if t == Target.NONE:
		return Rect2()
	if card_open and not in_battle:
		if t < Target.CARD:
			return Rect2()
		var i := card_buttons(recruit_card, pve_card, seal_card, plain_card, market_card).find(t - Target.CARD)
		return card_rects(view, recruit_card, pve_card, seal_card, plain_card, market_card)[i] if i >= 0 else Rect2()
	if t == Target.SETTINGS:
		return settings_rect(view, right) if shows_settings(is_building, false, in_battle) else Rect2()
	var i := column_targets(is_building, in_battle, segment, age_switch).find(t)
	return column_rect(right, i, uses_icons(is_building, in_battle)) if i >= 0 else Rect2()


## Napis w prawym górnym rogu jako cel dotyku, który otwiera Kolejkę (#163): od lewego brzegu tekstu
## do końca epoki, na całą wysokość paska. Działa tylko wtedy, gdy coś się buduje (jest czas budowy);
## samo szkolenie albo badanie nie robi z paska celu, a Kolejkę otwiera wtedy przycisk w kolumnie.
static func queue_text_rect(right: float, queue: String, research: String, age: String) -> Rect2:
	if queue.is_empty():
		return Rect2()
	var w := PixelFont.text_width(top_right_text(queue, age, research))
	return Rect2(right - w - 2, 0, w + 2, BAR_H)


## Portret władcy (#228): okrąg PortraitArt.SIZE px przy lewej granicy treści, pod górnym paskiem,
## a gdy jest cel samouczka, pod jego paskiem.
static func portrait_rect(left: float, has_goal: bool) -> Rect2:
	var top := BAR_H + 2 + (12 if has_goal else 0)
	return Rect2(left, top, PortraitArt.SIZE, PortraitArt.SIZE)


## Zwój poczty (#411) w prawym dolnym rogu portretu, w całości w jego obrysie.
static func mail_badge_pos(portrait: Rect2) -> Vector2:
	return portrait.end - Vector2(PixelIcons.SIZE + 1, PixelIcons.SIZE + 1)


func shows_portrait() -> bool:
	return not ruler_id.is_empty() and not overlay and not battle


## Pasek celu samouczka (#185): pod górnym paskiem, od lewej granicy treści do kolumny przycisków.
static func goal_rect(left: float, right: float, icons: bool = true) -> Rect2:
	var w := ICON_BUTTON_SIZE.x if icons else BUTTON_SIZE.x
	return Rect2(left, BAR_H + 2, right - w - BUTTON_GAP - left, 10)


## Napis przycisku Kolejka: z liczbą zleceń budowy i szkolenia, gdy coś trwa.
static func queue_label(count: int) -> String:
	return QUEUE_LABEL if count <= 0 else "%s %d" % [QUEUE_LABEL, count]


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var t := _target_at(touch.position)
	if touch.pressed:
		_pressed = t
		if t != Target.NONE:
			get_viewport().set_input_as_handled()
		return
	# przycisk działa, gdy palec puszczono na tym samym przycisku, na którym go położono
	var was := _pressed
	_pressed = Target.NONE
	if was == Target.NONE:
		return
	get_viewport().set_input_as_handled()
	if t != was:
		return
	SoundFx.click()
	_activate(was)


func _activate(t: int) -> void:
	var confirmed := demolish_confirm and t == Target.CARD + CardButton.DEMOLISH
	demolish_confirm = false
	if t >= Target.RESOURCE and t < Target.CARD:
		resource_pressed.emit(t - Target.RESOURCE)
	elif t >= Target.CARD:
		match t - Target.CARD:
			CardButton.UPGRADE:
				upgrade_pressed.emit()
			CardButton.DEMOLISH:
				# Anuluj budynku w kolejce i nieaktywny przycisk bez potwierdzenia (gra sama odpowiada)
				if confirmed or card_cancel or not card_middle_enabled:
					demolish_pressed.emit()
				else:
					demolish_confirm = true
					demolish_armed.emit()
			CardButton.RECRUIT:
				recruit_pressed.emit()
			CardButton.CLOSE:
				card_closed.emit()
			CardButton.SIEGE:
				siege_pressed.emit()
			CardButton.ATTACK:
				attack_pressed.emit()
			CardButton.RANKING:
				ranking_pressed.emit()
			CardButton.SHOP:
				shop_pressed.emit()
			CardButton.CHECK:
				if not card_check_disabled:
					check_pressed.emit()
			CardButton.SEAL:
				if not card_seal_disabled:
					seal_pressed.emit()
	elif t == Target.BUILD:
		build_pressed.emit()
	elif t == Target.SPEED:
		speed_pressed.emit()
	elif t == Target.CHANGE:
		change_pressed.emit()
	elif t == Target.DONE or t == Target.CANCEL:
		set_building(false)
	elif t == Target.CONFIRM:
		preview_confirmed.emit()
	elif t == Target.DISCARD:
		preview_discarded.emit()
	elif arrow_dir(t) != Vector2i.ZERO:
		preview_moved.emit(arrow_dir(t))
	elif t == Target.LENGTH:
		segment_length = segment_length % BuildConfig.SEGMENT_MAX + 1
		segment_changed.emit()
	elif t == Target.ORIENT:
		segment_vertical = not segment_vertical
		segment_changed.emit()
	elif t == Target.AGE:
		next_build_age()
		build_age_changed.emit()
	elif t == Target.SIEGE:
		siege_pressed.emit()
	elif t == Target.RESEARCH:
		research_pressed.emit()
	elif t == Target.ARMY:
		army_pressed.emit()
	elif t == Target.ATTACK:
		attack_pressed.emit()
	elif t == Target.DEFENCE:
		defence_pressed.emit()
	elif t == Target.QUEUE:
		queue_pressed.emit()
	elif t == Target.SETTINGS:
		settings_pressed.emit()
	elif t == Target.PORTRAIT:
		portrait_pressed.emit()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	draw_rect(Rect2(0, 0, view.x, BAR_H), Color(Palette.SHADOW, 0.8))
	if economy != null:
		_draw_resources()
	PixelFont.draw_right(self, content_right, 1, top_right_text(queue_text, age_text, research_text), Palette.INK)

	if not goal_text.is_empty() and not overlay and not battle:
		var r := goal_rect(content_left, content_right, uses_icons(building, battle))
		draw_rect(r, Color(Palette.SHADOW, 0.7))
		PixelFont.draw_text(self, r.position + Vector2(2, 1), GOAL_PREFIX, Palette.THATCH[2])
		PixelFont.draw_text(self, r.position + Vector2(3 + PixelFont.text_width(GOAL_PREFIX) + 2, 1),
				ResearchPanel.fit_text(goal_text, int(r.size.x) - PixelFont.text_width(GOAL_PREFIX) - 8), Palette.INK)
	if shows_portrait():
		var pr := portrait_rect(content_left, not goal_text.is_empty())
		draw_texture(PortraitArt.ruler_texture(ruler_id), pr.position)
		if _pressed == Target.PORTRAIT:
			draw_texture(PortraitArt.ruler_texture(ruler_id), pr.position, Color(Palette.SHADOW, 0.4))
		if mail_news:
			PixelIcons.draw_scroll(self, mail_badge_pos(pr))
	if overlay:
		pass
	elif is_card_open() and not battle:
		_draw_card(view)
	else:
		if shows_preview():
			_draw_preview(view)
		if shows_settings(building, false, battle):
			_draw_icon_button(settings_rect(view, content_right), menu_icon(Target.SETTINGS), column_label(Target.SETTINGS),
					_pressed == Target.SETTINGS, 0)
		var targets := column_targets(building, battle, shows_segment(), shows_age_switch())
		var icons := uses_icons(building, battle)
		for i in targets.size():
			var label := speed_label if targets[i] == Target.SPEED else column_label(targets[i])
			if targets[i] == Target.LENGTH or targets[i] == Target.ORIENT:
				label = segment_label(targets[i], segment_length, segment_vertical)
			if targets[i] == Target.AGE:
				label = age_label(build_age)
			if targets[i] == Target.QUEUE:
				label = queue_label(queue_count)
			if icons:
				_draw_icon_button(column_rect(content_right, i, true), menu_icon(targets[i]), label, _pressed == targets[i],
						queue_count if targets[i] == Target.QUEUE else 0)
			else:
				_draw_button(column_rect(content_right, i), label, _pressed == targets[i], false)
			if targets[i] == Target.DEFENCE and defence_alert:
				draw_rect(alert_rect(column_rect(content_right, i, icons)), Palette.ACCENT)
	if not overlay:
		var hint := target_rect(hint_target, view, content_left, content_right, building, is_card_open(), card_recruit, battle,
				card_pve, card_seal, card_plain, card_market, shows_segment(), shows_age_switch())
		if shows_preview() and PREVIEW_TARGETS.has(hint_target):
			hint = preview_rect(hint_target, view, content_left, content_right, preview_frame)
		if hint.has_area():
			TutorialHints.draw_frame(self, hint, Time.get_ticks_msec())

	draw_rect(Rect2(0, view.y - BAR_H, view.x, BAR_H), Color(Palette.SHADOW, 0.6))
	PixelFont.draw_text(self, Vector2(content_left, view.y - BAR_H + 1), message, Palette.INK)
	PixelFont.draw_right(self, content_right, view.y - BAR_H + 1, "%d FPS" % Engine.get_frames_per_second(),
			Palette.WOOD[3])


## Strzałki wokół ramki podglądu oraz Buduj i Anuluj (#509) przy lewej krawędzi (#661).
func _draw_preview(view: Vector2) -> void:
	for t in PREVIEW_TARGETS:
		var r := preview_rect(t, view, content_left, content_right, preview_frame)
		if t == Target.CONFIRM or t == Target.DISCARD:
			_draw_button(r, CONFIRM_LABEL if t == Target.CONFIRM else DISCARD_LABEL, _pressed == t, false)
		else:
			draw_rect(r, Color(Palette.SHADOW, 0.9 if _pressed == t else 0.7))
			paint_arrow(self, r, arrow_dir(t), Palette.INK)


## Trójkąt strzałki w kierunku `dir`, wyśrodkowany w `r`, z pasków 1 px (bez obrotu i filtrowania).
static func paint_arrow(ci: CanvasItem, r: Rect2, dir: Vector2i, col: Color) -> void:
	var c := r.position + (r.size * 0.5).floor()
	for i in 4:
		# i = 0 to czubek; pasek ma 2i+1 px w poprzek kierunku
		var along := 2 - i
		if dir.x == 0:
			ci.draw_rect(Rect2(c.x - i - 1, c.y + along * dir.y - (1 if dir.y > 0 else 0), 2 * i + 2, 1), col)
		else:
			ci.draw_rect(Rect2(c.x + along * dir.x - (1 if dir.x > 0 else 0), c.y - i - 1, 1, 2 * i + 2), col)


## Kropka nowych ataków (#328): 4×4 w prawym górnym rogu przycisku `r`, nad ikoną.
static func alert_rect(r: Rect2) -> Rect2:
	return Rect2(r.end.x - 5, r.position.y + 1, 4, 4)


static func column_label(t: int) -> String:
	match t:
		Target.BUILD:
			return BUILD_LABEL
		Target.RESEARCH:
			return RESEARCH_LABEL
		Target.ARMY:
			return ARMY_LABEL
		Target.SIEGE:
			return SIEGE_LABEL
		Target.ATTACK:
			return ATTACK_LABEL
		Target.DEFENCE:
			return DEFENCE_LABEL
		Target.QUEUE:
			return QUEUE_LABEL
		Target.SETTINGS:
			return SETTINGS_LABEL
		Target.DONE:
			return DONE_LABEL
		Target.CHANGE:
			return CHANGE_LABEL
		Target.CANCEL:
			return CANCEL_LABEL
	return ""


func _draw_card(view: Vector2) -> void:
	var rects := card_rects(view, card_recruit, card_pve, card_seal, card_plain, card_market)
	var buttons := card_buttons(card_recruit, card_pve, card_seal, card_plain, card_market)
	var width := int(maxf(rects[-1].end.x - rects[0].position.x + 8, CARD_MIN_W)) - 8
	var lines := card_lines(card_info, card_needs, width)
	var panel := card_panel(view, lines.size(), card_recruit, card_pve, card_seal, card_plain, card_market)
	draw_rect(panel, Color(Palette.SHADOW, 0.85))
	PixelFont.draw_text(self, panel.position + Vector2(4, 3), card_title, Palette.INK)
	PixelFont.draw_right(self, panel.end.x - 4, panel.position.y + 3, card_status, Palette.THATCH[2])
	var needs_from := lines.size() - card_needs_lines(card_needs, width).size()
	for i in lines.size():
		var at := panel.position + Vector2(4, 13 + i * PixelFont.LINE)
		if i >= needs_from:
			PixelFont.draw_text(self, at, lines[i], Palette.VALID if card_needs_ok else Palette.ACCENT)
		else:
			draw_highlighted(self, at, lines[i], Palette.WOOD[3], card_info_missing, Palette.ACCENT)
	for i in rects.size():
		var button := buttons[i]
		var label := CANCEL_LABEL if button == CardButton.DEMOLISH and card_cancel else card_label(button)
		var confirming := button == CardButton.DEMOLISH and demolish_confirm
		if confirming:
			label = DEMOLISH_CONFIRM_LABEL
		if button == CardButton.RECRUIT and card_generals:
			label = GENERALS_LABEL
		var disabled := (button == CardButton.UPGRADE and not card_can_upgrade) \
				or (button == CardButton.DEMOLISH and not card_middle_enabled) \
				or (button == CardButton.CHECK and card_check_disabled) \
				or (button == CardButton.SEAL and card_seal_disabled)
		_draw_button(rects[i], label, _pressed == Target.CARD + button, disabled)
		if confirming:
			CastleView.draw_frame(self, Rect2i(rects[i]), Palette.ACCENT)


## Ikona 7×7 dołem na linii bazowej liter, obok liczba. Pełny magazyn świeci kolorem strzechy.
func _draw_resources() -> void:
	var labels := resource_labels(economy.amounts)
	var xs := resource_layout(economy.amounts, int(content_left))
	for res in labels.size():
		PixelIcons.draw_resource(self, Vector2(xs[res], 1 + PixelFont.icon_top(PixelIcons.RES_SIZE)), res)
		var col: Color = Palette.THATCH[2] if economy.is_full(res) else Palette.INK
		PixelFont.draw_text(self, Vector2(xs[res] + PixelIcons.RES_SIZE + ICON_GAP, 1), labels[res], col)


func _draw_button(r: Rect2, label: String, active: bool, disabled: bool) -> void:
	paint_button(self, r, label, active, disabled)


## Przycisk z ikoną: deska jak w paint_button, ikona pośrodku, liczba zleceń w czerwonej plakietce
## przy lewym dolnym rogu. Wciśnięty pokazuje swoją nazwę w dymku po lewej.
func _draw_icon_button(r: Rect2, icon: int, label: String, active: bool, count: int) -> void:
	paint_button(self, r, "", active, false)
	var at := r.position + ((r.size - Vector2(PixelIcons.MENU_SIZE, PixelIcons.MENU_SIZE)) / 2.0).floor()
	# ciemne okienko pod ikoną, żeby drewniane ikony odcinały się od deski
	draw_rect(Rect2(at - Vector2(2, 2), Vector2(PixelIcons.MENU_SIZE + 4, PixelIcons.MENU_SIZE + 4)),
			Color(Palette.SHADOW, 0.7))
	PixelIcons.draw_menu(self, at, icon)
	if count > 0:
		# najwyżej „9+”, żeby plakietka nie rosła w lewo nad mapę (review #191)
		var n := str(count) if count <= 9 else "9+"
		var w := PixelFont.text_width(n) + 2
		var badge := Rect2(r.position.x - w + 3, r.end.y - 8, w, 9)
		draw_rect(badge, Palette.ACCENT)
		PixelFont.draw_text(self, badge.position + Vector2(1, 0), n, Palette.INK)
	if active:
		var w := PixelFont.text_width(label) + 6
		var tip := Rect2(r.position.x - w - BUTTON_GAP, r.position.y, w, r.size.y)
		draw_rect(tip, Color(Palette.SHADOW, 0.85))
		PixelFont.draw_centered(self, tip, label, Palette.INK)


## Tło ekranu przyciemniającego zamek (Generałowie, Władca, Ustawienia): cały widok bez dolnego paska,
## żeby komunikat HUD-u był widoczny także pod otwartym ekranem (#318).
static func backdrop_rect(view: Vector2) -> Rect2:
	return Rect2(0, 0, view.x, view.y - BAR_H)


## Przycisk z desek: jaśniejszy, gdy wciśnięty; wyszarzony napis, gdy nieaktywny.
static func paint_button(ci: CanvasItem, r: Rect2, label: String, active: bool, disabled: bool) -> void:
	ci.draw_rect(r, Palette.WOOD[2] if active else Palette.WOOD[1])
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Palette.WOOD[3])
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Palette.WOOD[0])
	var col: Color = Palette.WOOD[0] if disabled else Palette.INK
	PixelFont.draw_centered(ci, r, label, col)
