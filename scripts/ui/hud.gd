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
## - karta budynku: stan, koszt ulepszenia oraz Ulepsz, Rozbierz (Anuluj dla zlecenia; bez Rozbierz przy
##   budynkach, których nie da się rozebrać, #770), przy Dworze Generałowie i Statystyki, przy Strażnicy
##   Oblężenie, Wyprawa i Ranking, przy Komendzie umocnień Sprawdź i Domknij (#199), i Zamknij, wyśrodkowane
##   nad paskiem komunikatu; budynek z poziomami ma „?” w prawym górnym rogu (tabela poziomów, #1247).
## Pod portretem władcy okrągła pieczęć reklamy (#33): jedno dotknięcie od razu pokazuje reklamę z nagrodą.
## Dotknięcia przycisków nie trafiają do kamery. Gdy otwarty jest ekran
## na całą mapę (np. drzewko badań, `overlay`), HUD rysuje tylko górny i dolny pasek.
## Tu są układ (prostokąty), stan i dotyk; wygląd rysuje HudPainter zestawem PixelUi (ADR 0065).

signal build_pressed
signal change_pressed
signal build_mode_changed(building: bool)
## Zmiana długości albo orientacji odcinka wału/palisady w trybie budowy (#371).
signal segment_changed
## Przycisk orientacji przy Bastionie (#959): obrót grotu o 45° (build_facing ustawia gra).
signal facing_turned
## Zmiana epoki, od której staje nowy budynek w trybie budowy (#664, ADR 0064).
signal build_age_changed
## Podgląd budowy (#509): strzałka o kratkę w kierunku `dir`, Buduj i Anuluj podglądu.
signal preview_moved(dir: Vector2i)
signal preview_confirmed
signal preview_discarded
signal siege_pressed
signal speed_pressed
## Szybka bitwa (#260, ADR 0082): pierwsze dotknięcie Pomiń pyta o koszt (`skip_armed`), drugie pomija bitwę
## (`skip_pressed`). Przy braku złota dotknięcie daje tylko `skip_denied`.
signal skip_armed
signal skip_pressed
signal skip_denied
signal upgrade_pressed
signal demolish_pressed
## Pierwsze dotknięcie Rozbierz (#573): gra pokazuje pytanie, rozbiórka czeka na drugie dotknięcie.
signal demolish_armed
signal card_closed
signal research_pressed
signal army_pressed
## Generałowie z karty Dworu (#31).
signal generals_pressed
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
## Dotknięto skrzyni Poborcy podatkowego (#372) obok portretu: odbiór złota.
signal tax_pressed
## Dotknięto Daru władcy przy portrecie (#49).
signal gift_pressed
## Pieczęć reklamy pod portretem (#33): reklama z nagrodą od razu, za pierwszą wolną ofertę z katalogu.
signal ad_pressed
## Dotknięto „?” na karcie budynku (#770, #1247): okienko z tabelą poziomów i jednostkami albo odbiorcami.
signal help_pressed
## Statystyki z karty Dworu (#564): panel gospodarki, zbrojowni i wojska.
signal stats_pressed
## Kwatera weteranów z karty Donżonu (#817, ADR 0113): ekran Wojsko na jednostce dziedzictwa.
signal veterans_pressed
## Zwiady z karty Stanicy zwiadu: zwiad w drodze i raporty (ScoutPanel).
signal scouts_pressed
## Zniszczenia z karty Kasztelanii (#711): lista ruin po ataku.
signal damage_pressed
## Oko przy portrecie: okno nowego raportu zwiadu (ScoutNotice).
signal scout_news_pressed
## Reklama ochrony w rogu karty Magazynu (#638, ADR 0144).
signal guard_pressed
## Pokaż wszystkie na karcie budynku (#1224).
signal show_all_pressed
## Stawka podatku w lewym dolnym rogu karty Poborcy (#1037): `confirmed` przy drugim dotknięciu tej samej stawki
## (pierwsze tylko ją uzbraja, bo zmiana blokuje następną na 24 h).
signal tax_percent_pressed(percent: int, confirmed: bool)

enum CardButton { UPGRADE, DEMOLISH, GENERALS, CLOSE, SIEGE, ATTACK, CHECK, SEAL, RANKING, STATS, HELP, VETERANS,
		GUARD, TAX_0, TAX_5, TAX_10, SCOUTS, SHOW_ALL, DAMAGE }
## Cele dotyku: przyciski kolumny i przyciski karty.
enum Target { NONE = -1, SIEGE = 1, BUILD = 2, DONE = 3, RESEARCH = 4, ARMY = 5, CHANGE = 6, SPEED = 7, ATTACK = 8, DEFENCE = 9, QUEUE = 10, SETTINGS = 11, CANCEL = 12, PORTRAIT = 13, LENGTH = 14, ORIENT = 15, CONFIRM = 16, DISCARD = 17, ARROW_UP = 18, ARROW_DOWN = 19, ARROW_LEFT = 20, ARROW_RIGHT = 21, AGE = 22, SKIP = 23, TAX = 24, GIFT = 25, AD = 26, SCOUT_NEWS = 27, SHIELD = 28, RESOURCE = 50, CARD = 100 }

const BAR_H := 12
## Bok skrzyni Poborcy obok portretu (#372): najmniejszy cel dotyku 12×12.
const TAX_SIZE := 12.0
## Tarcza ochrony przed atakiem (#1234) tuż na prawo od portretu; odstępy w rzędzie przy portrecie i dymku od portretu.
const SHIELD_SIZE := Vector2(14, 16)
const ROW_GAP := 2
## Margines tekstu w dymku tarczy.
const SHIELD_TIP_PAD := Vector2(5, 4)
## Pieczęć reklamy (#33): okrąg PixelIcons.AD_SEAL_SIZE pod portretem, odstęp od portretu i rytm błysku pierścienia.
const AD_GAP := 3
const AD_GLOW_PERIOD_MS := 1600
const AD_GLOW_MS := 400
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
const ICON_BUTTON_SIZE := Vector2(20, 20)
## Miejsce na FPS z prawej strony paska komunikatu (do testów wydajności na telefonie).
const FPS_WIDTH := 40
## Najszerszy komunikat, który mieści się w dolnym pasku obok FPS na ekranie 320 px.
const MESSAGE_MAX_WIDTH := 320 - 2 * CORNER_INSET - FPS_WIDTH
const CARD_LABELS: Array[String] = ["Ulepsz", "Rozbierz", "Zamknij"]
## „?” w prawym górnym rogu karty budynku (#770): kwadrat 12×12 (minimum celu z CLAUDE.md).
const HELP_LABEL := "?"
const HELP_SIZE := 12
## Kwatera weteranów (#817, ADR 0113): przycisk w rzędzie karty Donżonu, zaraz przed X, u gracza z odblokowaną
## jednostką dziedzictwa (ikona hełmu, #758); rząd zostaje wyśrodkowany.
const VETERANS_LABEL := "Kwatera weteranów"
## Karta Komendy umocnień (#199): Sprawdź / Domknij obok Ulepsz i Rozbierz.
const CHECK_LABEL := "Sprawdź"
const SEAL_LABEL := "Domknij"
const EXPEDITION_LABEL := "Wyprawa"
const RANKING_LABEL := "Ranking"
## Statystyki Dworu (#564): ikona wykresu.
const STATS_LABEL := "Statystyki"
## Pokaż wszystkie (#1224): podświetla na mapie budynki tego samego rodzaju (KindHighlight); ikona lupy.
const SHOW_ALL_LABEL := "Pokaż wszystkie"
## Przycisk karty budynku (#564, #770, #758): sama ikona 12×12, nazwa w dymku po wciśnięciu (PixelUi.action_button).
const CARD_BUTTON_SIZE := Vector2(20, 16)
## Odstęp rzędu przycisków od dolnej krawędzi karty (card_panel) i pieczęci ochrony od prawej ramki.
const CARD_ROW_BOTTOM := 4
const CARD_GUARD_MARGIN := 2
## Przyciski stawki podatku na karcie Poborcy (#1037): napis i po 2 px z każdej strony, co najmniej 12 px szerokości
## (cel dotyku), wysokość jak przyciski karty, 1 px przerwy.
const CARD_TAX_PAD := 2
const CARD_TAX_GAP := 1
const ARMY_LABEL := "Wojsko"
const CANCEL_LABEL := "Anuluj"
## Szybka bitwa (#260): napis przycisku i pytanie po pierwszym dotknięciu (z kosztem w złocie).
const SKIP_LABEL := "Pomiń"
const SKIP_CONFIRM_LABEL := "%d Zł?"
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
## Przycisk karty Dworu (#31): ekran generałów; od #770 ikona buławy, pełna nazwa w dymku.
const GENERALS_LABEL := "Generałowie"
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
## Grot Bastionu (#959, BuildingTypes.Facing) wybrany przyciskiem orientacji; -1: grot od Dworu (BuildGrid.default_facing).
## Ustawia go gra po facing_turned; zeruje się z innym rodzajem i po wyjściu z trybu budowy.
var build_facing := -1
## Napis przycisku orientacji przy Bastionie, zanim gracz obróci grot.
const FACING_AUTO_LABEL := "Od Dworu"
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
## Co budynek daje (#673), nad card_info: pozycje [OUTPUT_RES albo OUTPUT_GOOD, surowiec albo towar, napis],
## np. [OUTPUT_RES, Res.WOOD, "+60/h"]; pusta: bez rzędu „Daje:”.
var card_output: Array = []
## Linia „Wymaga: …” karty (wymagania następnego poziomu) i czy są spełnione; pusta: bez linii.
var card_needs := ""
var card_needs_ok := true
## Środkowy przycisk: Rozbierz, a dla budynku w kolejce Anuluj.
var card_cancel := false
var card_middle_enabled := true
## Rozbierz czeka na potwierdzenie (#573): drugie dotknięcie rozbiera, każda inna akcja odwołuje.
var demolish_confirm := false
## Karta bez Rozbierz (#770): budynek, którego nie da się rozebrać (BuildingTypes.is_unique), poza budową
## w toku (wtedy środkowy przycisk to Anuluj).
var card_no_demolish := false
## „?” na karcie (#770): budynek ma tabelę poziomów (#1247), jednostki z epoki gracza albo odbiorców (#803).
var card_help := false
## Karta Dworu (#31, #564): Generałowie i Statystyki.
var card_generals := false
## Karta Strażnicy (z Oblężeniem i Wyprawą, #177).
var card_pve := false
## Karta Komendy umocnień (#199): Sprawdź i Domknij.
var card_seal := false
## Karta donżonu (#232): sam Zamknij, bo donżonu nie można ulepszyć ani rozebrać.
var card_plain := false
## Przycisk Kwatery weteranów pod opisem karty Donżonu (#817): tylko z odblokowaną jednostką dziedzictwa.
var card_veterans := false
## Gotowa Stanica zwiadu: przycisk Zwiady (też w trakcie ulepszania).
var card_scouts := false
## Karta rodzaju, którego stoi więcej (#1224): przycisk Pokaż wszystkie.
var card_show_all := false
## Raport zwiadu czeka na decyzję gracza (Scouting.unseen_report): oko przy portrecie.
var scout_news := false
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
## Epoka gracza (0 = I): materiał ramek i przycisków (PixelUi.frame_ramp, ADR 0065).
var age := 0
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
## Zestaw portretu na pokazie (#60, ADR 0157): ramka portretu (PortraitSets), bez tarczy; -1: bez zestawu.
var portrait_set := -1
## Wygląd władcy na pokazie (#1352, PortraitArt.variants); 0: pierwszy.
var portrait_variant := 0
## Ochrona przed atakiem (#1234): tarcza przy portrecie stoi, dopóki trwa. Main podaje tu stan z serwera.
var attack_shield := AttackShield.new()
## Czy dymek tarczy jest otwarty; dotknięcie tarczy albo dymku go przełącza, a każde inne zamyka.
var shield_open := false
## Zlecenia budowy, szkolenia i badań razem (licznik na przycisku Kolejka).
var queue_count := 0
## Nowe ataki na zamek od ostatniego obejrzenia Historii (#328): czerwona kropka nad Obroną.
var defence_alert := false
## Nowe wiadomości albo nagrody w poczcie władcy (#411): zwój w rogu portretu.
var mail_news := false
## Złoto w skrzyni Poborcy podatkowego według serwera (#372, ADR 0090); od 1 zł skrzynia stoi obok portretu.
var tax_gold := 0
## Dar władcy (#49, ADR 0119): 0 ukryty (offline, brak statusu), 1 widoczny, 2 dar czeka (czerwona kropka).
var gift := 0
## Pieczęć reklamy (#33): AdSeal.HIDDEN bez reklam (flaga `ads`, wtyczka, katalog, oferta pieczęci), READY z wolną ofertą (błyszczy),
## SPENT przygaszona, gdy na dziś nie ma oferty do obejrzenia.
enum AdSeal { HIDDEN, READY, SPENT }
var ad_seal: int = AdSeal.HIDDEN
## Reklama ochrony magazynu w prawym dolnym rogu karty Magazynu (#638, AdNet.PvpAd): pieczęć przy READY i SPENT, a w trakcie ochrony
## (ACTIVE) czas do jej końca (`card_guard_text`).
var card_guard: int = AdNet.PvpAd.HIDDEN
var card_guard_text := ""
## Podatek na karcie Poborcy (#1037): bieżąca stawka z serwera (TaxCollector.PERCENTS) albo -1, gdy przycisków nie ma
## (inna karta, brak stanu z serwera); `card_tax_locked`: trwa blokada 24 h; `card_tax_armed`: stawka czekająca
## na drugie dotknięcie (-1: żadna).
var card_tax := -1
var card_tax_locked := false
var card_tax_armed := -1
## Napis przycisku tempa, np. „Tempo ×2”.
var speed_label := Lang.t("Tempo ×1")
## Generał strony gracza w bitwie (#597, Generals.Kind; -1: bez generała): portret w lewym górnym rogu.
var battle_general := -1
## Okrzyk generała (BattleShout) w dymku pod medalionem; pusty: cisza.
var battle_shout := ""
## Oddziały strony gracza w bitwie (Battle.squad_tally): rząd obok generała, odświeżany co klatkę przez Main.
var battle_squads: Array[Vector3i] = []
## Strona gracza w bitwie (Battle.Side): kolor ramek oddziałów na polu.
var battle_side := Battle.Side.ATTACKER
## Władca strony gracza w bitwie (Battle.ruler_of): u wikinga oddziały mają własne ikony (#1214).
var battle_ruler := ""
## Szybka bitwa (#260): przycisk Pomiń pod tempem (tylko bitwa przez serwer, poza samouczkiem i powtórką),
## czy gracza na nią stać i czy czeka na drugie dotknięcie.
var skip_shown := false
var skip_enabled := true
var skip_confirm := false
## Przycisk do podświetlenia przez mini-samouczek (#251, TutorialHints): Target, przycisk karty jako
## CARD + CardButton, albo NONE.
var hint_target: int = Target.NONE

var _pressed: int = Target.NONE


func _process(_delta: float) -> void:
	var bounds := content_bounds(get_viewport_rect().size, safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	if shield_open and not shows_shield():
		shield_open = false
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
## Wiersze ikon kolumny przy oglądaniu zamku (Buduj, Badania, Wojsko, Obrona, Kolejka): tyle przycisków
## z napisem stoi w tych samych wierszach co ikony.
const ICON_ROWS := 5


static func column_rect(right: float, i: int, icons: bool = false) -> Rect2:
	var sz := ICON_BUTTON_SIZE if icons else BUTTON_SIZE
	return Rect2(Vector2(right - sz.x, BAR_H + 4 + i * (sz.y + BUTTON_GAP)), sz)


## Medalion generała strony gracza w bitwie (#597, GeneralCard): w lewym górnym rogu treści, na wysokości Tempa,
## żeby po prawej zostały tylko Tempo i Pomiń. Bez dotyku.
static func battle_portrait_rect(left: float) -> Rect2:
	return Rect2(Vector2(left, mode_column_top(0)), GeneralCard.MEDAL)


## Plakietka oddziału w rzędzie obok generała: ramka z ikoną jednostki (PixelIcons.SIZE + 2) i liczba fontem 8 px.
const SQUAD_BADGE := PixelIcons.SIZE + 2
const SQUAD_CHIP_H := SQUAD_BADGE + 2
## Odstęp między plakietkami oddziałów i od medalionu generała.
const SQUAD_GAP := 3


## Napis plakietki oddziału `squad` (Battle.squad_tally): żywi, a rezerwa, która nie weszła, z plusem.
static func squad_text(squad: Vector3i) -> String:
	return ("+%d" if squad.z == Battle.SquadState.RESERVE else "%d") % squad.y


## Plakietki oddziałów w rzędzie (bez dotyku): obok medalionu generała (`general`), a bez niego od lewej krawędzi
## treści, na wysokości Tempa. Plakietka, która dosięgłaby Tempa (`right`: prawa krawędź treści), schodzi do
## następnego wiersza (przy wielu falach armia ma więcej oddziałów niż mieści jeden rząd).
static func squad_rects(left: float, right: float, general: bool, squads: Array[Vector3i]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var start := left + (GeneralCard.MEDAL.x + SQUAD_GAP if general else 0.0)
	var limit := mode_column_rect(right, 0).position.x - SQUAD_GAP
	var x := start
	var y := mode_column_top(0)
	for sq in squads:
		var w := SQUAD_BADGE + 2 + PixelFont.text_width(squad_text(sq)) + 1
		if x > start and x + w > limit:
			x = start
			y += SQUAD_CHIP_H + 1
		out.append(Rect2(x, y, w, SQUAD_CHIP_H))
		x += w + SQUAD_GAP
	return out


## Dymek okrzyku `text` pod medalionem `medal` i pod ostatnim wierszem plakietek oddziałów `chips`, od lewej krawędzi
## medalionu, z miejscem na ogonek (PixelUi.BUBBLE_TAIL).
static func shout_rect(medal: Rect2, chips: Array[Rect2], text: String) -> Rect2:
	var bottom := medal.end.y
	for chip in chips:
		bottom = maxf(bottom, chip.end.y)
	return Rect2(Vector2(medal.position.x, bottom + PixelUi.BUBBLE_TAIL),
			Vector2(PixelFont.text_width(text), PixelFont.LINE) + 2 * SHIELD_TIP_PAD)


## Czy rząd oddziałów jest widoczny: w bitwie bez nakładki, gdy strona gracza ma oddziały.
func shows_battle_squads() -> bool:
	return battle and not overlay and not battle_squads.is_empty()


## Rodzaj generała strony `side` w bitwie `b` albo -1 (#597).
static func general_kind_of(b: Battle, side: int) -> int:
	if b == null or not b.generals.has(side):
		return -1
	return b.generals[side].kind


## Przycisk `i` kolumny trybów HUD-u: przyciski z ikoną i z napisem mają ten sam skok
## (ICON_BUTTON_SIZE.y + BUTTON_GAP), a przycisk z napisem stoi pośrodku swojego miejsca, więc po wejściu
## w tryb budowy Gotowe, Zmień i Anuluj są w tych samych wierszach co ikony (#673). Ekrany Ataku i Obrony
## mają własne kolumny z napisami i używają column_rect. Przyciski z napisem poza wierszami ikon (np. Epoka
## przy odcinku wału, #664) stoją ciasno, BUTTON_GAP pod poprzednim, żeby zmieścić się nad dolnym rzędem.
static func mode_column_rect(right: float, i: int, icons: bool = false) -> Rect2:
	var sz := ICON_BUTTON_SIZE if icons else BUTTON_SIZE
	if not icons and i >= ICON_ROWS:
		var prev := mode_column_rect(right, i - 1)
		return Rect2(Vector2(right - sz.x, prev.end.y + BUTTON_GAP), sz)
	return Rect2(Vector2(right - sz.x, mode_column_top(i, icons)), sz)


## Górna krawędź wiersza `i` kolumny trybów (wiersze ikon, ICON_ROWS), niezależna od strony ekranu: z niej
## mode_column_rect i medalion generała po lewej (battle_portrait_rect).
static func mode_column_top(i: int, icons: bool = false) -> float:
	var sz := ICON_BUTTON_SIZE if icons else BUTTON_SIZE
	return BAR_H + 4 + i * (ICON_BUTTON_SIZE.y + BUTTON_GAP) + floorf((ICON_BUTTON_SIZE.y - sz.y) / 2.0)


## Czy kolumna w tym trybie ma przyciski z ikonami (oglądanie zamku) zamiast napisów.
static func uses_icons(is_building: bool, in_battle: bool = false) -> bool:
	return not is_building and not in_battle


## Przyciski kolumny w danym trybie, od góry.
## Przy stawianiu wału albo palisady (`segment`, #371) pod nimi długość i orientacja odcinka, a gdy budynek
## można postawić od kilku epok (`age_switch`, #664), na końcu przycisk epoki. Budynek 3×2 (`rotate`, #368)
## ma pod Anuluj sam przycisk orientacji.
## W bitwie pod tempem stoi Pomiń szybkiej bitwy (`skip`, #260).
static func column_targets(is_building: bool, in_battle: bool = false, segment: bool = false,
		age_switch: bool = false, skip: bool = false, rotate: bool = false) -> Array[int]:
	if in_battle:
		var battle_targets: Array[int] = [Target.SPEED]
		if skip:
			battle_targets.append(Target.SKIP)
		return battle_targets
	if is_building:
		var out: Array[int] = [Target.DONE, Target.CHANGE, Target.CANCEL]
		if segment:
			out.append_array([Target.LENGTH, Target.ORIENT])
		elif rotate:
			out.append(Target.ORIENT)
		if age_switch:
			out.append(Target.AGE)
		return out
	# Oblężenie i Atak (PvE) są na karcie Strażnicy (#177), PvP dostanie osobny budynek;
	# Ustawienia stoją osobno w prawym dolnym rogu (settings_rect, #661)
	return [Target.BUILD, Target.RESEARCH, Target.ARMY, Target.DEFENCE, Target.QUEUE] as Array[int]


## Ustawienia przy oglądaniu zamku (#661): ikona przy prawej granicy treści, w rzędzie nad paskiem
## komunikatu, z dala od przycisków trybów u góry kolumny.
static func settings_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(Vector2(right - ICON_BUTTON_SIZE.x, view.y - BAR_H - ICON_BUTTON_SIZE.y - 4), ICON_BUTTON_SIZE)


## Czy widać Ustawienia w prawym dolnym rogu: tylko przy oglądaniu zamku, bez karty budynku i poza bitwą.
static func shows_settings(is_building: bool, card_open: bool, in_battle: bool) -> bool:
	return not is_building and not card_open and not in_battle


## Ikona (indeks PixelIcons.MENU) przycisku `t` z trybu oglądania; -1, gdy przycisk nie ma ikony.
static func menu_icon(t: int) -> int:
	return [Target.BUILD, Target.RESEARCH, Target.ARMY, Target.DEFENCE, Target.QUEUE, Target.SETTINGS].find(t)


## Przyciski karty (CardButton) od lewej: Ulepsz, Rozbierz, Zamknij; Strażnica: Oblężenie,
## Wyprawa, Ranking, Zamknij; Komenda umocnień: Ulepsz, Rozbierz, Sprawdź, Domknij, Zniszczenia, Zamknij (#199, #711);
## donżon: sam Zamknij (#232); Dwór: Ulepsz, Rozbierz, Generałowie, Statystyki, Zamknij (#564);
## Stanica zwiadu: Ulepsz, Rozbierz, Zwiady, Zamknij.
## `no_demolish` (#770) usuwa Rozbierz z karty budynku, którego nie da się rozebrać, a `show_all` (#1224) dokłada
## Pokaż wszystkie, gdy na zamku stoi więcej budynków tego rodzaju.
static func card_buttons(pve: bool = false, seal: bool = false, plain: bool = false, manor: bool = false,
		no_demolish: bool = false, veterans: bool = false, scouts: bool = false, show_all: bool = false) -> Array[int]:
	var out := _card_buttons(pve, seal, plain, manor)
	if no_demolish:
		out.erase(CardButton.DEMOLISH)
	if scouts:
		out.insert(out.find(CardButton.CLOSE), CardButton.SCOUTS)
	if show_all:
		out.insert(out.find(CardButton.CLOSE), CardButton.SHOW_ALL)
	if veterans:
		out.insert(out.find(CardButton.CLOSE), CardButton.VETERANS)  # Kwatera weteranów (#817) zaraz przed X
	return out


static func _card_buttons(pve: bool, seal: bool, plain: bool, manor: bool) -> Array[int]:
	if plain:
		return [CardButton.CLOSE] as Array[int]
	if pve:
		return [CardButton.SIEGE, CardButton.ATTACK, CardButton.RANKING, CardButton.CLOSE] as Array[int]
	if seal:
		return [CardButton.UPGRADE, CardButton.DEMOLISH, CardButton.CHECK, CardButton.SEAL, CardButton.DAMAGE,
				CardButton.CLOSE] as Array[int]
	if manor:
		return [CardButton.UPGRADE, CardButton.DEMOLISH, CardButton.GENERALS, CardButton.STATS, CardButton.CLOSE] as Array[int]
	return [CardButton.UPGRADE, CardButton.DEMOLISH, CardButton.CLOSE] as Array[int]


static func card_label(button: int) -> String:
	match button:
		CardButton.UPGRADE:
			return Lang.t(CARD_LABELS[0])
		CardButton.DEMOLISH:
			return Lang.t(CARD_LABELS[1])
		CardButton.GENERALS:
			return Lang.t(GENERALS_LABEL)
		CardButton.HELP:
			return HELP_LABEL
		CardButton.SIEGE:
			return Lang.t(SIEGE_LABEL)
		CardButton.ATTACK:
			return Lang.t(EXPEDITION_LABEL)
		CardButton.RANKING:
			return Lang.t(RANKING_LABEL)
		CardButton.CHECK:
			return Lang.t(CHECK_LABEL)
		CardButton.SEAL:
			return Lang.t(SEAL_LABEL)
		CardButton.STATS:
			return Lang.t(STATS_LABEL)
		CardButton.VETERANS:
			return Lang.t(VETERANS_LABEL)
		CardButton.SHOW_ALL:
			return Lang.t(SHOW_ALL_LABEL)
		CardButton.SCOUTS:
			return Lang.t(ScoutPanel.TITLE)
		CardButton.DAMAGE:
			return Lang.t(DamagePanel.TITLE)
	return Lang.t(CARD_LABELS[2])


## Przyciski karty budynku, wyśrodkowane nad paskiem komunikatu.
static func card_rects(view: Vector2, pve: bool = false, seal: bool = false, plain: bool = false,
		manor: bool = false, no_demolish: bool = false, veterans: bool = false, scouts: bool = false, show_all: bool = false) -> Array[Rect2]:
	var buttons := card_buttons(pve, seal, plain, manor, no_demolish, veterans, scouts, show_all)
	var total := buttons.size() * CARD_BUTTON_SIZE.x + (buttons.size() - 1) * BUTTON_GAP
	var x := floorf((view.x - total) / 2.0)
	var out: Array[Rect2] = []
	for _b in buttons:
		out.append(Rect2(Vector2(x, row_y(view)), CARD_BUTTON_SIZE))
		x += CARD_BUTTON_SIZE.x + BUTTON_GAP
	return out


## Najmniejsza szerokość tła karty: dłuższe opisy łamią się na linie zamiast ucinać się „...”.
const CARD_MIN_W := 200


## Rząd „Daje:” na karcie (#673): ikona surowca 7×7 albo towaru 5×5, za nią napis.
const OUTPUT_RES := 0
const OUTPUT_GOOD := 1
const OUTPUT_LABEL := "Daje:"
## Odstęp ikony od napisu i między pozycjami rzędu „Daje:”.
const OUTPUT_ICON_GAP := 2
const OUTPUT_GAP := 6


static func output_icon_size(item: Array) -> int:
	return PixelIcons.RES_SIZE if int(item[0]) == OUTPUT_RES else PixelIcons.SIZE


## Szerokość pozycji rzędu „Daje:”: ikona, odstęp i napis.
static func output_item_width(item: Array) -> int:
	return output_icon_size(item) + OUTPUT_ICON_GAP + PixelFont.text_width(item[2] as String)


## Pozycje `output` rozłożone w rzędy szerokości `width`, za napisem OUTPUT_LABEL (kolejne rzędy z tym samym
## wcięciem): tablica rzędów, każdy to tablica pozycji. Pusta, gdy budynek nic nie daje.
static func card_output_rows(output: Array, width: int) -> Array:
	var rows: Array = []
	var indent := PixelFont.text_width(Lang.t(OUTPUT_LABEL)) + OUTPUT_GAP
	var row: Array = []
	var x := indent
	for item: Array in output:
		var w := output_item_width(item)
		if not row.is_empty() and x + w > width:
			rows.append(row)
			row = []
			x = indent
		row.append(item)
		x += w + OUTPUT_GAP
	if not row.is_empty():
		rows.append(row)
	return rows


## Linie opisu karty: `info` złamane na szerokość `width`, a pod nim linie `needs` (card_needs_lines).
## Koszt „120 Dr” nie rozrywa się między liniami: liczba i skrót surowca łamią się razem. „\n” zaczyna nowy
## akapit od nowej linii (zdanie o ruinie nad opisem ulepszenia, #989).
static func card_lines(info: String, needs: String, width: int) -> PackedStringArray:
	var out: PackedStringArray = []
	for paragraph in info.split("\n", false):
		var words := paragraph.split(" ", false)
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
static func card_panel(view: Vector2, line_count: int, pve: bool = false, seal: bool = false,
		plain: bool = false, manor: bool = false, no_demolish: bool = false, veterans: bool = false,
		scouts: bool = false, show_all: bool = false) -> Rect2:
	var rects := card_rects(view, pve, seal, plain, manor, no_demolish, veterans, scouts, show_all)
	var span := rects[-1].end.x - rects[0].position.x + 8
	var w := maxf(span, CARD_MIN_W)
	var top := rects[0].position.y - 13 - PixelFont.LINE * maxi(1, line_count) - 5
	return Rect2(floorf((view.x - w) / 2.0), top, w, rects[0].end.y + CARD_ROW_BOTTOM - top)


## Przycisk karty (CardButton) na miejscu `i`.
static func card_button(i: int, pve: bool = false, seal: bool = false, plain: bool = false,
		manor: bool = false, no_demolish: bool = false, veterans: bool = false, scouts: bool = false, show_all: bool = false) -> int:
	return card_buttons(pve, seal, plain, manor, no_demolish, veterans, scouts, show_all)[i]


## „?” karty (#770) w prawym górnym rogu panelu `panel`, w ramce, na wysokości statusu.
static func card_help_rect(panel: Rect2) -> Rect2:
	return Rect2(panel.end.x - PixelUi.PANEL_BORDER - HELP_SIZE, panel.position.y + 2, HELP_SIZE, HELP_SIZE)


## Szerokość tekstu karty (opis, „Daje:”) przy jej przyciskach.
static func card_text_width(rects: Array[Rect2]) -> int:
	return int(maxf(rects[-1].end.x - rects[0].position.x + 8, CARD_MIN_W)) - 8


## Tło otwartej karty: rozmiar z bieżącego opisu, rzędu „Daje:” i przycisków (to samo rysuje HudPainter).
func card_panel_now(view: Vector2) -> Rect2:
	var width := card_text_width(card_rects(view, card_pve, card_seal, card_plain,
			card_generals, card_no_demolish, card_veterans, card_scouts, card_show_all))
	var count := card_output_rows(card_output, width).size() + card_lines(card_info, card_needs, width).size()
	return card_panel(view, count, card_pve, card_seal, card_plain, card_generals,
			card_no_demolish, card_veterans, card_scouts, card_show_all)


## Cel pod punktem `p` w danym stanie interfejsu. Przyciski karty to CARD + CardButton.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, is_building: bool, card_open: bool,
		in_battle: bool = false, pve_card: bool = false, seal_card: bool = false, plain_card: bool = false,
		segment: bool = false, age_switch: bool = false, skip: bool = false, manor_card: bool = false,
		no_demolish: bool = false,
		veterans: bool = false, rotate: bool = false,
		scouts: bool = false, show_all: bool = false) -> int:
	if card_open and not in_battle:
		var i := hit(card_rects(view, pve_card, seal_card, plain_card, manor_card,
				no_demolish, veterans, scouts, show_all), p)
		return Target.CARD + card_button(i, pve_card, seal_card, plain_card, manor_card,
				no_demolish, veterans, scouts, show_all) if i >= 0 else Target.NONE
	if shows_settings(is_building, false, in_battle) and settings_rect(view, right).has_point(p):
		return Target.SETTINGS
	var targets := column_targets(is_building, in_battle, segment, age_switch, skip, rotate)
	var icons := uses_icons(is_building, in_battle)
	for i in targets.size():
		if mode_column_rect(right, i, icons).has_point(p):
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
	card_tax_armed = -1


## Odwołuje czekającą rozbiórkę (#573), np. po zaznaczeniu innego budynku.
func cancel_demolish() -> void:
	demolish_confirm = false


## Pytanie na pasku przy pierwszym dotknięciu Rozbierz (#573); `cells` > 1 to odcinek wału lub palisady,
## a `lost_traps` > 0 to pułapki ponad limit bez tego budynku (#1120).
static func demolish_confirm_text(kind: int, level: int, cells: int, lost_traps: int = 0) -> String:
	if kind == BuildingTypes.Kind.TROPHY:
		return Lang.t("Zdjąć trofeum? Wróci do kolekcji")
	if cells > 1:
		return Lang.t("Rozebrać cały odcinek (%d kratki)? Surowce nie wrócą") % cells
	if lost_traps > 0:
		return Lang.t("Rozebrać %s? Pułapek mniej: %d") % [BuildingLook.own_short(kind, level), lost_traps]
	return Lang.t("Rozebrać %s? Surowce nie wrócą") % BuildingLook.own_short(kind, level)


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
		build_facing = -1
	build_mode_changed.emit(on)


## Czy widać siatkę budowy (#667, ADR 0068): tylko w trybie budowy na własnym zamku, bez bitwy
## i bez nakładki na całą mapę. Plan ataku i podgląd cudzego zamku rysuje AttackPlanner bez siatki.
static func build_grid_visible(is_building: bool, in_battle: bool, has_overlay: bool) -> bool:
	return is_building and not in_battle and not has_overlay


func shows_build_grid() -> bool:
	return build_grid_visible(building, battle, overlay)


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


## Czy w trybie budowy widać przyciski odcinka (wybrane umocnienie z BuildingTypes.has_segments, #371, #665).
func shows_segment() -> bool:
	return building and BuildingTypes.has_segments(selected_kind)


## Wybiera rodzaj do postawienia. Inny rodzaj niż dotąd (np. po Zmień w trwającym trybie budowy) zaczyna
## od odcinka jednej kratki i orientacji poziomej (#368).
func select_build_kind(kind: int) -> void:
	if kind != selected_kind:
		segment_length = 1
		segment_vertical = false
		build_facing = -1
	selected_kind = kind


## Czy w trybie budowy widać sam przycisk orientacji: wybrany budynek 3×2 obraca się do 2×3 (#368), a Bastion obraca
## grot (#959).
func shows_rotate() -> bool:
	return building and (BuildingTypes.can_rotate(selected_kind) or BuildingTypes.has_facing(selected_kind))


## Napis przycisku orientacji: przy budynku 3×2 jego rozmiar w kratkach („3×2”, „2×3”, #368), przy Bastionie strona
## grotu („Pd-Wsch”) albo Od Dworu przed pierwszym obrotem (#959), przy odcinku Poziomo albo Pionowo.
func orient_label() -> String:
	if BuildingTypes.has_facing(selected_kind):
		return Lang.t(FACING_AUTO_LABEL) if build_facing < 0 else Lang.t(BuildingTypes.FACING_NAMES[build_facing])
	if BuildingTypes.can_rotate(selected_kind):
		var s := BuildingTypes.placed_size(selected_kind, segment_vertical)
		return "%d×%d" % [s.x, s.y]
	return segment_label(Target.ORIENT, segment_length, segment_vertical)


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


## Długość odcinka do zlecenia: wybrana przy BuildingTypes.has_segments, 1 dla innych budynków.
func build_length() -> int:
	return segment_length if shows_segment() else 1


## Napis przycisku długości albo orientacji odcinka.
static func segment_label(t: int, length: int, vertical: bool) -> String:
	if t == Target.LENGTH:
		return Lang.t(LENGTH_LABELS[clampi(length, 1, LENGTH_LABELS.size()) - 1])
	return Lang.t(VERTICAL_LABEL) if vertical else Lang.t(HORIZONTAL_LABEL)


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
## Czas budowy z klepsydrą przed nim (#673), np. „⧗7:30”; PixelFont rysuje znak jako ikonę.
static func time_text(ms: int) -> String:
	return PixelFont.TIME_MARK + format_time(ms)


## Polegli w pasku komunikatu po fali (#164), a ranni, którzy wrócili do oddziałów (#108), w dopisku „(+N)”:
## pełne „ranni: N” nie mieści się obok nagrody.
static func fallen_text(fallen: int, healed: int) -> String:
	var text := Lang.t("polegli: %d") % fallen
	return text + " (+%d)" % healed if healed > 0 else text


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


## Ile każdego surowca brakuje do kosztu `cost` przy zapasie `amounts` (0, gdy starcza), do cost_text,
## np. „Brakuje na zwiad: 10 Ży 15 Zł”.
static func shortfall(cost: Array[int], amounts: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for res in cost.size():
		out.append(maxi(0, cost[res] - (amounts[res] if res < amounts.size() else 0)))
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
	if shows_shield() and (shield_rect(portrait_now()).has_point(p) or (shield_open and shield_tip_now().has_point(p))):
		return Target.SHIELD
	if shows_portrait() and portrait_now().has_point(p):
		return Target.PORTRAIT
	if shows_tax() and tax_rect(row_now()).has_point(p):
		return Target.TAX
	if shows_gift() and gift_rect(row_now(), shows_tax()).has_point(p):
		return Target.GIFT
	if shows_scout_news() and scout_news_rect(row_now(), shows_tax(), shows_gift()).has_point(p):
		return Target.SCOUT_NEWS
	if shows_ad() and ad_rect(portrait_now()).has_point(p):
		return Target.AD
	if shows_preview():
		# kolumna trybu budowy ma pierwszeństwo przed strzałką przesuniętą pod nią
		var column := target_at(p, get_viewport_rect().size, content_left, content_right, building, false, battle, false,
				false, false, shows_segment(), shows_age_switch(), false, false, false, false, shows_rotate())
		if column != Target.NONE:
			return column
		return preview_target_at(p, get_viewport_rect().size, content_left, content_right, preview_frame)
	var view := get_viewport_rect().size
	if shows_card_guard() and card_guard_rect(card_panel_now(view)).has_point(p):
		return Target.CARD + CardButton.GUARD
	if shows_card_tax():
		var tax := hit(card_tax_rects(card_panel_now(view)), p)
		if tax >= 0:
			return Target.CARD + CardButton.TAX_0 + tax
	if card_help and is_card_open() and not battle and card_help_rect(card_panel_now(view)).has_point(p):
		return Target.CARD + CardButton.HELP
	return target_at(p, view, content_left, content_right, building, is_card_open(), battle, card_pve,
			card_seal, card_plain, shows_segment(), shows_age_switch(), skip_shown, card_generals,
			card_no_demolish, card_veterans, shows_rotate(), card_scouts, card_show_all)


## Prostokąt przycisku `t` (kolumna w danym trybie, Ustawienia w prawym dolnym rogu albo karta,
## CARD + CardButton); pusty, gdy go teraz nie widać.
static func target_rect(t: int, view: Vector2, left: float, right: float, is_building: bool, card_open: bool,
		in_battle: bool = false, pve_card: bool = false, seal_card: bool = false, plain_card: bool = false,
		segment: bool = false, age_switch: bool = false, skip: bool = false, manor_card: bool = false,
		no_demolish: bool = false,
		veterans: bool = false, rotate: bool = false,
		scouts: bool = false, show_all: bool = false) -> Rect2:
	if t == Target.NONE:
		return Rect2()
	if card_open and not in_battle:
		if t < Target.CARD:
			return Rect2()
		var i := card_buttons(pve_card, seal_card, plain_card, manor_card, no_demolish, veterans, scouts, show_all) \
				.find(t - Target.CARD)
		return card_rects(view, pve_card, seal_card, plain_card, manor_card,
				no_demolish, veterans, scouts, show_all)[i] if i >= 0 else Rect2()
	if t == Target.SETTINGS:
		return settings_rect(view, right) if shows_settings(is_building, false, in_battle) else Rect2()
	var i := column_targets(is_building, in_battle, segment, age_switch, skip, rotate).find(t)
	return mode_column_rect(right, i, uses_icons(is_building, in_battle)) if i >= 0 else Rect2()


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


## Portret na ekranie teraz.
func portrait_now() -> Rect2:
	return portrait_rect(content_left, not goal_text.is_empty())


## Tarcza ochrony (#1234) na prawo od portretu, na wysokości jego środka.
static func shield_rect(portrait: Rect2) -> Rect2:
	return Rect2(Vector2(portrait.end.x + ROW_GAP, portrait.position.y + floorf((portrait.size.y - SHIELD_SIZE.y) / 2)),
			SHIELD_SIZE)


## Portret poszerzony o tarczę: od niego układa się reszta rzędu (skrzynia, dar, oko).
static func with_shield(portrait: Rect2) -> Rect2:
	return portrait.grow_side(SIDE_RIGHT, ROW_GAP + SHIELD_SIZE.x)


## Początek rzędu przy portrecie teraz: za tarczą, gdy stoi.
func row_now() -> Rect2:
	return with_shield(portrait_now()) if shows_shield() else portrait_now()


## Tarczę widać razem z portretem, dopóki serwer potwierdza ochronę.
func shows_shield() -> bool:
	return shows_portrait() and attack_shield.is_active(Time.get_ticks_msec())


## Wiersze dymku tarczy: tytuł i czas do końca ochrony.
func shield_lines() -> PackedStringArray:
	return [Lang.t(AttackShield.TITLE), attack_shield.text(Time.get_ticks_msec())]


## Dymek tarczy z wierszami `lines` pod portretem, od lewej krawędzi tarczy.
static func shield_tip_rect(portrait: Rect2, lines: PackedStringArray) -> Rect2:
	var w := 0
	for line in lines:
		w = maxi(w, PixelFont.text_width(line))
	return Rect2(Vector2(shield_rect(portrait).position.x, portrait.end.y + ROW_GAP),
			Vector2(w, lines.size() * PixelFont.LINE) + 2 * SHIELD_TIP_PAD)


func shield_tip_now() -> Rect2:
	return shield_tip_rect(portrait_now(), shield_lines())


## Skrzynia Poborcy (#372, ADR 0090): cel dotyku 12×12 tuż na prawo od portretu, na wysokości jego środka.
static func tax_rect(portrait: Rect2) -> Rect2:
	return Rect2(portrait.end.x + 2, portrait.position.y + floorf((portrait.size.y - TAX_SIZE) / 2), TAX_SIZE, TAX_SIZE)


## Skrzynię widać razem z portretem, gdy czeka w niej co najmniej 1 zł.
func shows_tax() -> bool:
	return shows_portrait() and tax_gold > 0


## Dar władcy (#49): cel 12×12 na prawo od portretu, za skrzynią Poborcy, gdy ta stoi.
static func gift_rect(portrait: Rect2, tax_shown: bool) -> Rect2:
	var r := tax_rect(portrait)
	if tax_shown:
		r.position.x += TAX_SIZE + 2
	return r


## Dar widać razem z portretem, gdy telefon zna status daru z serwera.
func shows_gift() -> bool:
	return shows_portrait() and gift > 0


## Oko nowego raportu zwiadu: cel 12×12 na prawo od portretu, za skrzynią Poborcy i darem, gdy stoją.
static func scout_news_rect(portrait: Rect2, tax_shown: bool, gift_shown: bool) -> Rect2:
	var r := gift_rect(portrait, tax_shown)
	if gift_shown:
		r.position.x += TAX_SIZE + 2
	return r


## Oko widać razem z portretem, dopóki gracz nie zaatakuje celu albo nie odrzuci raportu.
func shows_scout_news() -> bool:
	return shows_portrait() and scout_news


## Pieczęć reklamy (#33): okrąg pod portretem, wyśrodkowany na nim (cel dotyku 16×16).
static func ad_rect(portrait: Rect2) -> Rect2:
	var size := float(PixelIcons.AD_SEAL_SIZE)
	return Rect2(portrait.position.x + floorf((portrait.size.x - size) / 2), portrait.end.y + AD_GAP, size, size)


## Reklama ochrony magazynu (#638): pieczęć w prawym dolnym rogu w ramce karty `panel`, w rzędzie przycisków
## (cel 16×16); w trakcie ochrony w tym samym miejscu stoi jej czas.
static func card_guard_rect(panel: Rect2) -> Rect2:
	var size := float(PixelIcons.AD_SEAL_SIZE)
	return Rect2(panel.end.x - PixelUi.PANEL_BORDER - CARD_GUARD_MARGIN - size, panel.end.y - CARD_ROW_BOTTOM - size,
			size, size)


## Napis przycisku stawki podatku (#1037): „0%”, „+5%”, „+10%”.
static func tax_label(percent: int) -> String:
	return "0%" if percent <= 0 else "+%d%%" % percent


## Przyciski stawek podatku (TaxCollector.PERCENTS) w lewym dolnym rogu w ramce karty `panel` (#1037), w rzędzie
## przycisków karty, od lewej: 0%, +5%, +10%.
static func card_tax_rects(panel: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var x := panel.position.x + PixelUi.PANEL_BORDER + CARD_GUARD_MARGIN
	var y := panel.end.y - CARD_ROW_BOTTOM - CARD_BUTTON_SIZE.y
	for p: int in TaxCollector.PERCENTS:
		var w := maxf(PixelFont.text_width(tax_label(p)) + 2 * CARD_TAX_PAD, 12.0)
		out.append(Rect2(x, y, w, CARD_BUTTON_SIZE.y))
		x += w + CARD_TAX_GAP
	return out


## Przyciski podatku widać na otwartej karcie Poborcy poza bitwą, gdy telefon zna stawkę z serwera.
func shows_card_tax() -> bool:
	return is_card_open() and not battle and card_tax >= 0


## Pieczęć ochrony widać na otwartej karcie poza bitwą, gdy reklamę da się obejrzeć albo limit doby minął.
func shows_card_guard() -> bool:
	return is_card_open() and not battle and (card_guard == AdNet.PvpAd.READY or card_guard == AdNet.PvpAd.SPENT)


## Pieczęć widać razem z portretem, gdy gra pokazuje reklamy.
func shows_ad() -> bool:
	return shows_portrait() and ad_seal != AdSeal.HIDDEN


## Czy pierścień pieczęci błyszczy w chwili `ticks_ms` (tylko wygląd; krótki błysk co AD_GLOW_PERIOD_MS).
static func ad_glows(ticks_ms: int) -> bool:
	return ticks_ms % AD_GLOW_PERIOD_MS < AD_GLOW_MS


## Portret generała w lewym górnym rogu (#597): w bitwie z generałem strony gracza.
func shows_battle_portrait() -> bool:
	return battle and not overlay and battle_general >= 0


## Pasek celu samouczka (#185): pod górnym paskiem, od lewej granicy treści do kolumny przycisków.
static func goal_rect(left: float, right: float, icons: bool = true) -> Rect2:
	var w := ICON_BUTTON_SIZE.x if icons else BUTTON_SIZE.x
	return Rect2(left, BAR_H + 2, right - w - BUTTON_GAP - left, 10)


## Napis przycisku Kolejka: z liczbą zleceń budowy, szkolenia i badań, gdy coś trwa.
static func queue_label(count: int) -> String:
	return Lang.t(QUEUE_LABEL) if count <= 0 else "%s %d" % [Lang.t(QUEUE_LABEL), count]


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var t := _target_at(touch.position)
	if touch.pressed:
		_pressed = t
		if t != Target.SHIELD:
			shield_open = false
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
	var skip_confirmed := skip_confirm and t == Target.SKIP
	skip_confirm = false
	var tax_confirmed := card_tax_armed >= 0 \
			and t == Target.CARD + CardButton.TAX_0 + TaxCollector.PERCENTS.find(card_tax_armed)
	card_tax_armed = -1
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
			CardButton.GENERALS:
				generals_pressed.emit()
			CardButton.CLOSE:
				card_closed.emit()
			CardButton.SIEGE:
				siege_pressed.emit()
			CardButton.ATTACK:
				attack_pressed.emit()
			CardButton.RANKING:
				ranking_pressed.emit()
			CardButton.STATS:
				stats_pressed.emit()
			CardButton.HELP:
				help_pressed.emit()
			CardButton.VETERANS:
				veterans_pressed.emit()
			CardButton.SCOUTS:
				scouts_pressed.emit()
			CardButton.DAMAGE:
				damage_pressed.emit()
			CardButton.SHOW_ALL:
				show_all_pressed.emit()
			CardButton.GUARD:
				guard_pressed.emit()
			CardButton.TAX_0, CardButton.TAX_5, CardButton.TAX_10:
				tax_percent_pressed.emit(TaxCollector.PERCENTS[t - Target.CARD - CardButton.TAX_0], tax_confirmed)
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
	elif t == Target.SKIP:
		if not skip_enabled:
			skip_denied.emit()
		elif skip_confirmed:
			skip_pressed.emit()
		else:
			skip_confirm = true
			skip_armed.emit()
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
	elif t == Target.ORIENT and BuildingTypes.has_facing(selected_kind):
		facing_turned.emit()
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
	elif t == Target.SHIELD:
		shield_open = not shield_open
	elif t == Target.TAX:
		tax_pressed.emit()
	elif t == Target.GIFT:
		gift_pressed.emit()
	elif t == Target.SCOUT_NEWS:
		scout_news_pressed.emit()
	elif t == Target.AD:
		ad_pressed.emit()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	HudPainter.paint(self)


## Cel pod palcem (do rysowania stanu wciśnięcia w HudPainter); NONE, gdy nic nie jest wciśnięte.
func pressed_target() -> int:
	return _pressed


## Kropka nowych ataków (#328) w prawym górnym rogu przycisku `r` (PixelUi.alert_rect).
static func alert_rect(r: Rect2) -> Rect2:
	return PixelUi.alert_rect(r)


## Napis przycisku szybkiej bitwy (#260): Pomiń, a po pierwszym dotknięciu koszt w złocie z pytajnikiem.
static func skip_label(confirm: bool) -> String:
	return Lang.t(SKIP_CONFIRM_LABEL) % BattleConfig.QUICK_BATTLE_GOLD if confirm else Lang.t(SKIP_LABEL)


## Pytanie na pasku po pierwszym dotknięciu Pomiń (#260).
static func skip_confirm_text() -> String:
	return Lang.t("Pominąć bitwę za %d Zł? Dotknij jeszcze raz") % BattleConfig.QUICK_BATTLE_GOLD


## Komunikat, gdy gracza nie stać na szybką bitwę (#260).
static func skip_denied_text() -> String:
	return Lang.t("Za mało złota: szybka bitwa kosztuje %d Zł") % BattleConfig.QUICK_BATTLE_GOLD


static func column_label(t: int) -> String:
	match t:
		Target.BUILD:
			return Lang.t(BUILD_LABEL)
		Target.RESEARCH:
			return Lang.t(RESEARCH_LABEL)
		Target.ARMY:
			return Lang.t(ARMY_LABEL)
		Target.SIEGE:
			return Lang.t(SIEGE_LABEL)
		Target.ATTACK:
			return Lang.t(ATTACK_LABEL)
		Target.DEFENCE:
			return Lang.t(DEFENCE_LABEL)
		Target.QUEUE:
			return Lang.t(QUEUE_LABEL)
		Target.SETTINGS:
			return Lang.t(SETTINGS_LABEL)
		Target.DONE:
			return Lang.t(DONE_LABEL)
		Target.CHANGE:
			return Lang.t(CHANGE_LABEL)
		Target.CANCEL:
			return Lang.t(CANCEL_LABEL)
		Target.SKIP:
			return Lang.t(SKIP_LABEL)
	return ""


## Tło ekranu przyciemniającego zamek (Generałowie, Władca, Ustawienia): cały widok bez dolnego paska,
## żeby komunikat HUD-u był widoczny także pod otwartym ekranem (#318).
static func backdrop_rect(view: Vector2) -> Rect2:
	return Rect2(0, 0, view.x, view.y - BAR_H)


## Przycisk paneli i okienek w ramce epoki motywu (PixelUi.framed_button, PixelUi.theme_age, #673).
static func paint_button(ci: CanvasItem, r: Rect2, label: String, active: bool, disabled: bool) -> void:
	PixelUi.framed_button(ci, r, label, PixelUi.theme_age, active, disabled)
