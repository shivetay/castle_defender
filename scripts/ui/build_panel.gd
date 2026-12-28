class_name BuildPanel
extends Node2D
## Panel budowy na całą mapę (po teście na telefonie), w tym samym układzie co drzewko badań
## i Wojsko: u góry zakładki kategorii (Umocnienia, Gospodarka, Wytwórcy, Wojsko), pod nimi
## kafelki budynków, niżej szczegóły zaznaczonego: rozmiar, stan, koszt i czas budowy, wymagana
## technologia i co budynek daje. Postaw zamyka panel i włącza stawianie wybranego budynku na
## mapie, Zamknij wraca do mapy. Panel sam obsługuje dotyk. W zakładce Wytwórcy (#464) po lewej stoją
## podzakładki epok: kafelki pokazują tylko wytwórców wybranej epoki (BuildConfig.FIRST_AGE). Budynki
## i podzakładki epok wyższych niż epoka gracza są ukryte (#562, ADR 0052); w epoce I bez podzakładek.
## Budynek, który da się postawić od kilku epok (#664, ADR 0064), ma w dolnym rzędzie przełącznik epok I–IV:
## nazwa, kafelek, koszt i czas idą za wybraną epoką, a Postaw przekazuje ją do trybu budowy.
## Opis zaznaczonego budynku zaczyna się od liczby już stojących na mapie (#672, „Zbudowane: N”), poza
## elementami linii umocnień (UNCOUNTED_KINDS).
## Ostatnia, wąska zakładka z ikoną (#822, ADR 0109) to Trofea: kolekcja trofeów sezonu z serwera, kafelek na sezon.
## Postaw stawia trofeum bez kosztu i kolejki (main.gd); trofeum, które już stoi na zamku, ma Postaw wyłączone.

signal place_requested(kind: int, age: int)
## Postaw w zakładce Trofea (#822): trofeum Sezonu `season` w wariancie ligi `league`.
signal trophy_requested(season: int, league: int, place: int)
signal closed
## Potwierdzony zakup miejsca ponad limit rodzaju `kind` za złoto (#1025, ADR 0145).
signal slot_requested(kind: int)
## Pokaż (#1224): podświetlenie na mapie wszystkich budynków rodzaju `kind`.
signal show_requested(kind: int)

enum Target { NONE = -1, CLOSE = 1, PLACE = 2, BUY_SLOT = 3, SHOW = 4, BUILD_AGE = 50, TAB = 100, AGE_TAB = 150, TILE = 200 }

const TAB_Y := ResearchPanel.TAB_Y
const TAB_H := ResearchPanel.TAB_H
const GRID_Y := ResearchPanel.GRID_Y
const TILE_COLS := 4
## Najwięcej rzędów kafelków nad szczegółami, przy celu dotyku AGE_TAB_MIN_H (tile_cols, _row_fit).
const MAX_ROWS := 4
const TILE_H := ResearchPanel.TILE_H
const GAP := ResearchPanel.GAP
const DETAIL_Y := ResearchPanel.DETAIL_Y
const DETAIL_LINES := ResearchPanel.DETAIL_LINES
const LINE_STEP := PixelFont.LINE + 2
## Ramki paneli (#673): o tyle wychodzą poza treść; dół panelu kafelków, góra panelu szczegółów, wcięcie tekstu
## szczegółów od treści i pierwsza linia pod wstęgą.
const PANEL_OUT := 4
const GRID_BOTTOM := DETAIL_Y + 1
const DETAIL_TOP := GRID_BOTTOM + 6
const TEXT_IN := 3
const BODY_Y := 13
## Kłódka zablokowanego kafelka: odstęp od lewej krawędzi i miejsce, które zajmuje przed napisem.
const LOCK_IN := 3
const LOCK_W := LOCK_IN + PixelIcons.RES_SIZE + 1
## Podzakładki epok: kolumna przycisków I/II/III na lewo od kafelków, po jednym na rząd kafelków,
## tylko dla epok, które gracz osiągnął.
const AGE_TAB_W := 16
## Najniższa podzakładka epoki: cel dotyku co najmniej 12 px.
const AGE_TAB_MIN_H := 12
const AGE_TAB_CATEGORIES: Array[int] = [BuildingTypes.Category.PRODUCERS]
## Napis w pustej podzakładce epoki (np. epoka II nie ma jeszcze własnych wytwórców).
const EMPTY_AGE_LABEL := "Brak wytwórców tej epoki"
const PLACE_LABEL := "Postaw"
## Szerokość przycisku przełącznika epoki nowego budynku (#664, I/II/III/IV w dolnym rzędzie, bez napisu przed nim).
const BUILD_AGE_W := 18
const CLOSE_LABEL := "Zamknij"
## Limit budynków produkcji (#1025): przycisk zakupu miejsca ponad limit i okno potwierdzenia.
const LIMIT_LABEL := "Limit %d/%d"
const SLOT_LABEL := "Dokup, %d Zł"
const SLOT_TITLE := "Dokupić miejsce: %s?"
const SLOT_LINES: Array[String] = ["Limit +1 w każdej epoce, do końca sezonu.", "Najwyżej %d miejsca ponad limit na rodzaj."]
const SLOT_YES_LABEL := "Kup %d Zł"
const SLOT_BACK_LABEL := "Wróć"
## Wewnętrzny margines napisu przycisku zakupu miejsca (px z każdej strony).
const SLOT_PAD := 3
## Pokaż (#1224) w prawym górnym rogu szczegółów, jak „?” na karcie budynku: dolny rząd zajmują już epoki, Dokup,
## Postaw i Zamknij.
const SHOW_LABEL := "Pokaż"
const SHOW_H := 12
const SHOW_PAD := 4
## Zakładka Trofea (#822): za kategoriami budynków, wąska, z ikoną trofeum w kolorze ligi TROPHY_ICON_LEAGUE.
const TROPHY_TAB := 4
const TROPHY_TAB_W := 16
const TROPHY_ICON_LEAGUE := 4
## Rysunek trofeum na kafelku: odstęp od lewej krawędzi i miejsce przed napisem.
const TROPHY_IN := 3
const TROPHY_W := TROPHY_IN + 8 + 1
const TROPHY_EMPTY_TITLE := "Trofea sezonu"
const TROPHY_EMPTY_TEXT := "Trofeum dostajesz po sezonie z minimum udziału. Kolor zależy od ligi. Postawisz je na zamku z tej zakładki."
const TROPHY_TEXT := "Bez kosztu, staje od razu. Ozdoba: bez premii, nie jest celem ataku. Rozbiórka zwraca je do kolekcji."
const TROPHY_OWNED := "W kolekcji"
const TROPHY_PLACED := "Na zamku"
## Elementy linii umocnień bez licznika zbudowanych (#672, decyzja właścicielki): stawia się ich dużo kratka po kratce.
const UNCOUNTED_KINDS: Array[int] = [BuildingTypes.Kind.RAMPART, BuildingTypes.Kind.PALISADE, BuildingTypes.Kind.GATE,
		BuildingTypes.Kind.DRY_MOAT, BuildingTypes.Kind.WATER_MOAT, BuildingTypes.Kind.PLATFORM, BuildingTypes.Kind.STAKES,
		BuildingTypes.Kind.GLACIS]
## Opisy budynków, których działania nie da się wyczytać z danych produkcji i rekrutacji.
const DESCRIPTIONS := {
	BuildingTypes.Kind.RAMPART: "Umocnienie z ziemi, łączy się z ostrokołem",
	BuildingTypes.Kind.PALISADE: "Umocnienie z bali, łączy się z wałem",
	BuildingTypes.Kind.GATE: "Przejście w linii umocnień",
	BuildingTypes.Kind.TOWER: "Strzela do atakujących (strzały ze zbrojowni)",
	BuildingTypes.Kind.ROUND_TOWER: "Odporniejsza, najpierw bije wroga pod murem; od epoki IV z działem (O11)",
	BuildingTypes.Kind.BASTION: "Pięciokątny wał z dwoma działami; kurtyna łączy się z nim tylko od szyi, grot obracasz przy stawianiu",
	BuildingTypes.Kind.RAVELIN: "Dzieło przed murem: póki stoi, kule słabiej biją pobliski Mur, Bramę i baszty",
	BuildingTypes.Kind.COVERED_WAY: "Przy fosie, od zewnątrz: 2 strzelców na kratce, strzały i kule biją ich słabiej",
	BuildingTypes.Kind.GLACIS: "Łagodny nasyp przed murem: kule nad nim rykoszetują, a wróg na nim jest odsłonięty",
	BuildingTypes.Kind.CASEMATE: "Sklepiona baszta z trzema działami; mangonela słabo ją kruszy",
	BuildingTypes.Kind.REDOUBT: "Szaniec przed murami: działo z własnym zapasem prochu",
	BuildingTypes.Kind.LUNETTE: "Szaniec przed murami: strzały i działo o większym zasięgu, grot sam patrzy od Dworu",
	BuildingTypes.Kind.MARKET: "Sklep z ofertami w zakładkach; pinezka przypina ofertę",
	BuildingTypes.Kind.FISHER: "Stawiany tylko tuż przy rzece",
	BuildingTypes.Kind.MILL: "Więcej żywności; przy rzece, od epoki II",
	BuildingTypes.Kind.ROPEMAKER: "Od epoki II; lina z lnu dla Taranu i Perriery",
	BuildingTypes.Kind.CHARCOAL_BURNER: "Od epoki III; węgiel idzie do Kopalni rudy",
	BuildingTypes.Kind.ORE_MINE: "Od epoki III; żelazo dla ciężkich jednostek",
	BuildingTypes.Kind.FORGE: "Od epoki III; broń z żelaza, bez żelaza stoi",
	BuildingTypes.Kind.ARMORER: "Od epoki III; pancerze z żelaza i skóry",
	BuildingTypes.Kind.CROSSBOW_WORKSHOP: "Od epoki III; kusze z drewna, żelaza i cięciwy",
	BuildingTypes.Kind.HERBALIST: "Od epoki III; zioła z żywności i opatrunki z lnu dla Cyrulika i Namiotu medyka",
	BuildingTypes.Kind.GUNSMITH: "Od epoki IV; hakownice, od V muszkiety i gwintówki, od VI karabiny",
	BuildingTypes.Kind.POWDER_HOUSE: "Od epoki IV; proch z węgla i saletry, wybucha",
	BuildingTypes.Kind.SALTPETRE_WORKS: "Od epoki IV; saletra na proch do Prochowni",
	BuildingTypes.Kind.FOUNDRY: "Od epoki V; podwaja żelazo z Kopalni rudy",
	BuildingTypes.Kind.WAREHOUSE: "Większy limit drewna, kamienia i żywności",
	BuildingTypes.Kind.DRY_MOAT: "Rów: wróg idzie w nim 2× wolniej",
	BuildingTypes.Kind.WATER_MOAT: "Taran nie przejedzie bez mostu, piechota 4× wolniej, a w wodzie mocniej obrywa od strzał i kul",
	BuildingTypes.Kind.SLUICE: "Od epoki IV, jedna na zamek, przy Fosie zalewowej: wróg w wodzie moczy proch i nie strzela",
	BuildingTypes.Kind.BARBICAN: "Od epoki IV, jeden na zamek, przed Bramą: zburzony staje się szyją, w której wróg zwalnia i traci HP",
	BuildingTypes.Kind.STAKES: "Rani konnicę wroga i spowalnia ją 2×; do II.5",
	BuildingTypes.Kind.PLATFORM: "Na wale: 2 łuczników z premią zasięgu",
	BuildingTypes.Kind.MOUND: "Stołp przy nim strzela dalej, strzelcy +1",
	BuildingTypes.Kind.SEAL_HOUSE: "Wskazuje luki w murach, ryzyko podkopu i zniszczenia po ataku",
	BuildingTypes.Kind.WELL: "Woda do gaszenia pożarów (zadanie obrony)",
	BuildingTypes.Kind.SIGNAL_TOWER: "Bada Specjalne; utrudnia wrogom zwiad",
	BuildingTypes.Kind.CHAPEL: "Morale załogi +1 za poziom; od II Kaplica (U3), szkoli Cyrulika",
	BuildingTypes.Kind.TAVERN: "Jedna na zamek; odwaga: załoga o złamanym morale walczy jeszcze chwilę",
	BuildingTypes.Kind.HOSPITAL: "Od epoki III, jeden na zamek; szkoli Namiot medyka. Od poziomu 16 wraca 30% rannych",
	BuildingTypes.Kind.CASEMATE_STORE: "Epoka VI, jeden na zamek; chroni od 70% zapasów przed łupem, z każdym poziomem więcej",
	BuildingTypes.Kind.HEADQUARTERS: "Epoka VI, jeden na zamek; szkoli Dobosza, Miniera i Pontoniera, bada Specjalne VI",
	BuildingTypes.Kind.SCOUT_HOUSE: "Tropiciele: zwiad z ekranu Wyprawy",
	BuildingTypes.Kind.DECOY_TOWER: "Makieta: w zwiadzie wygląda jak baszta, nie strzela; daje 2 fałszywe pułapki",
	BuildingTypes.Kind.SIEGE_WORKSHOP: "Jeden na zamek; machiny i większy limit pułapek",
	BuildingTypes.Kind.TAX_COLLECTOR: "Jeden na zamek; złoto co dobę, podatek kosztem morale",
	BuildingTypes.Kind.GOLD_MINE: "Jedna na zamek; złoto do skrzyni Poborcy, 3 poziomy na epokę",
	BuildingTypes.Kind.GOLD_FOUNDRY: "Od II, jedna na zamek; Kopalnia +1 Zł na cykl, od III Mennica (G32)",
	BuildingTypes.Kind.EXCHANGE: "Od IV, jeden na zamek; skrzynia złota na 10 dób, od V Bank (G15)",
	BuildingTypes.Kind.KEEP: "Cel ataku. Po nagrodzie za sezon ma Kwaterę weteranów na karcie",
	BuildingTypes.Kind.WATCHTOWER: "Oblężenie: 5 fal samouczka, potem fale bez końca z nagrodą",
	BuildingTypes.Kind.TROPHY: "Nagroda za sezon PvP, kolor ligi; ozdoba bez premii",
}

var research: Research
var economy: Economy
## Perk władcy (#32): Budowniczy skraca czas budowy w opisie tak jak w kolejce.
var ruler_perk: int = RulerPerks.Perk.NONE
## Władca zamku z perkiem (#872): Komes wydłuża budowę gospodarki, więc czas w opisie bierze go pod uwagę, a wiking nie
## stawia ostrokołu (#1213, is_ruler_locked).
var ruler := ""
## Epoka zamku: linia „Do:” wytwórcy pokazuje jednostki tej i wcześniejszych epok (#503), a kafelki
## i podzakładki tylko budynki do tej epoki (#562).
var age := 0
## Poziom Dworu (narastająco): do jego epoki sięga przełącznik epoki nowego budynku (BuildConfig.build_ages).
var manor_level := 1
## Epoka, od której stanie zaznaczony budynek (#664): domyślnie najwyższa dostępna, czyli epoka zamku.
var build_age := 0
var category := 0
var selected := BuildingTypes.Kind.RAMPART
## Wybrana podzakładka epoki (0 = I) w kategoriach z AGE_TAB_CATEGORIES.
var age_tab := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET
## Element do podświetlenia przez mini-samouczek (#251): Target (zakładka TAB + i, kafelek TILE + i) albo NONE.
var hint_target: int = Target.NONE
## Rodzaje budynków zamku (BuildGrid.kinds: id → rodzaj) do licznika zbudowanych (#672); ustawia main przy otwarciu.
var built_kinds: Dictionary[int, int] = {}
## Kolekcja trofeów sezonu (#822): (sezon, liga, miejsce zwycięzcy albo 0), najnowszy pierwszy (TrophyNet.parse);
## ustawia main.
var trophies: Array[Vector3i] = []
## Sezony trofeów, które już stoją na zamku (BuildGrid.trophies); ustawia main przy otwarciu.
var placed_seasons: Array[int] = []
## Zaznaczone trofeum w zakładce Trofea (indeks w `trophies`).
var trophy_pick := 0
## Miejsca ponad limit kupione za złoto (BuildQueue.building_slots, #1025); ustawia main przy otwarciu i po zakupie.
var building_slots: Dictionary[int, int] = {}
## Otwarte okno potwierdzenia zakupu miejsca ponad limit zaznaczonego budynku (#1025).
var slot_confirm := false

var _pressed: int = Target.NONE
## Rysunki trofeów (poziom rysunku BuildingArt.trophy_level → tekstura), robione raz.
static var _trophy_tex: Dictionary[int, ImageTexture] = {}


func open() -> void:
	visible = true
	_pressed = Target.NONE
	slot_confirm = false
	select(selected)


func close() -> void:
	visible = false
	closed.emit()


## Zaznacza `kind`; budynek z epoki wyższej niż epoka gracza (#562) zamienia na pierwszy widoczny
## w jego kategorii.
func select(kind: int) -> void:
	if kind == BuildingTypes.Kind.TROPHY:
		category = TROPHY_TAB
		return
	category = maxi(0, BuildingTypes.category(kind))
	if age_of(kind) > age:
		age_tab = 0
		_select_kind(shown_kinds(category, age_tab, age)[0])
		return
	_select_kind(kind)
	age_tab = age_of(kind) if has_age_tabs(category, age) else 0


## Zaznacza `kind` z domyślną epoką budowy (default_age).
func _select_kind(kind: int) -> void:
	selected = kind
	build_age = default_age(kind)
	slot_confirm = false


## Epoki, od których można postawić `kind` przy tym Dworze i badaniach (#664).
func build_ages(kind: int) -> Array[int]:
	return BuildConfig.build_ages(kind, manor_level, research, ruler)


## Czy otwarta jest zakładka Trofea.
func in_trophies() -> bool:
	return category == TROPHY_TAB


## Zaznaczone trofeum (sezon, liga, miejsce) albo (0, 0, 0), gdy kolekcja jest pusta.
func picked_trophy() -> Vector3i:
	return trophies[trophy_pick] if trophy_pick >= 0 and trophy_pick < trophies.size() else Vector3i.ZERO


## Czy Postaw w zakładce Trofea stawia zaznaczone trofeum: jest w kolekcji i jeszcze nie stoi na zamku.
func can_place_trophy() -> bool:
	var t := picked_trophy()
	return t.x > 0 and not placed_seasons.has(t.x)


## Czy Postaw stawia zaznaczony budynek: odblokowany i poniżej limitu (is_full; jak BuildQueue.Result.LIMIT
## i ONE_PER_CASTLE).
func can_place() -> bool:
	return BuildConfig.is_unlocked(selected, research) and not is_full(selected) and not is_ruler_locked(selected)


## Czy `kind` blokuje władca (#1213): wiking przed epoką III nie stawia muru. Kafelek przygaszony z kłódką, Postaw
## wyłączone, a tytuł podaje powód.
func is_ruler_locked(kind: int) -> bool:
	return build_ages(kind).is_empty() and Rulers.forbids(ruler, kind, BuildConfig.start_level(kind))


## Czy nowego budynku `kind` nie da się już postawić, bo doszedł do limitu (jedyny na zamek już stoi albo jest
## w budowie): kafelek przygaszony, Postaw wyłączone, licznik na czerwono.
func is_full(kind: int) -> bool:
	var limit := limit_of(kind)
	return limit > 0 and built_count(built_kinds, kind) >= limit


## Ile budynków `kind` stanie na zamku: 1 przy jedynym na zamek, inaczej BuildConfig.count_limit (-1 bez limitu).
func limit_of(kind: int) -> int:
	if BuildingTypes.one_per_castle(kind):
		return 1
	return BuildConfig.count_limit(kind, manor_level, int(building_slots.get(kind, 0)))


## Prawy napis wstęgi: przy rodzaju z limitem liczba stojących i limit („Limit 1/4”, #959, #1025), a bez limitu
## i przed badaniem state_text.
func title_state() -> String:
	if is_ruler_locked(selected):
		return Lang.t(BuildQueue.MESSAGES[BuildQueue.Result.VIKING_WALL])
	var limit := limit_of(selected)
	if limit <= 0 or not (BuildConfig.is_unlocked(selected, research) or is_full(selected)):
		return state_text(selected, research)
	return Lang.t(LIMIT_LABEL) % [built_count(built_kinds, selected), limit]


## Cena miejsca ponad limit zaznaczonego budynku, gdy doszedł do limitu i można je jeszcze dokupić, inaczej -1 (#1025).
func slot_price() -> int:
	if not is_full(selected) or not BuildConfig.has_building_slots(selected):
		return -1
	return BuildConfig.building_slot_price(int(building_slots.get(selected, 0)))


## Czy szczegóły mają Pokaż (#1224): rodzaj z licznikiem, którego coś stoi na zamku.
func shows_show() -> bool:
	return not in_trophies() and KindHighlight.can_show(selected) and built_count(built_kinds, selected) > 0


## Liczba epok przełącznika budowy zaznaczonego budynku; w zakładce Trofea bez przełącznika.
func _age_count() -> int:
	return 0 if in_trophies() else build_ages(selected).size()


## Domyślna epoka budowy `kind`: najwyższa dostępna (epoka zamku), a bez dostępnych epoka rodzaju.
func default_age(kind: int) -> int:
	var ages := build_ages(kind)
	return int(ages.back()) if not ages.is_empty() else age_of(kind)


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()


# --- Układ -----------------------------------------------------------------------------------

## Zakładki kategorii budynków, a za nimi przy prawej krawędzi wąska zakładka Trofea (indeks TROPHY_TAB, #822).
static func tab_rects(left: float, right: float) -> Array[Rect2]:
	var n := BuildingTypes.CATEGORY_NAMES.size()
	var w := floorf((right - left - TROPHY_TAB_W - n * GAP) / n)
	var out: Array[Rect2] = []
	for i in n:
		out.append(Rect2(left + i * (w + GAP), TAB_Y, w, TAB_H))
	out.append(Rect2(right - TROPHY_TAB_W, TAB_Y, TROPHY_TAB_W, TAB_H))
	return out


## Czy kategoria `cat` ma podzakładki epok u gracza w epoce `player_age`: dopiero od epoki II (#562).
static func has_age_tabs(cat: int, player_age: int = Ages.COUNT - 1) -> bool:
	return AGE_TAB_CATEGORIES.has(cat) and player_age >= 1


## Epoka, od której budynek wchodzi do gry (0 = I).
static func age_of(kind: int) -> int:
	return int(BuildConfig.FIRST_AGE.get(kind, 0))


## Rodzaje na kafelkach kategorii `cat` u gracza w epoce `player_age`: bez budynków wyższych epok
## (#562, ADR 0052), a w kategorii z podzakładkami tylko budynki epoki `age`.
static func shown_kinds(cat: int, age: int, player_age: int = Ages.COUNT - 1) -> Array[int]:
	var tabs := has_age_tabs(cat, player_age)
	var out: Array[int] = []
	for kind in BuildingTypes.in_category(cat):
		if age_of(kind) <= player_age and (not tabs or age_of(kind) == age):
			out.append(kind)
	return out


## Lewa krawędź kafelków: w kategorii z podzakładkami za kolumną przycisków epok.
static func grid_left(left: float, cat: int, player_age: int = Ages.COUNT - 1) -> float:
	return left + age_tabs_width(player_age) + GAP if has_age_tabs(cat, player_age) else left


## Szerokość kolumny podzakładek epok: AGE_TAB_W, a przy dwóch kolumnach (age_tab_columns) dwa razy AGE_TAB_W
## z odstępem 1 px.
static func age_tabs_width(player_age: int = Ages.COUNT - 1, last_age: int = last_tab_age()) -> float:
	var cols := age_tab_columns(clampi(player_age, 0, last_age) + 1)
	return cols * AGE_TAB_W + (cols - 1)


## Liczba kolumn dla `n` podzakładek: jedna, gdy mieszczą się jedna pod drugą przy AGE_TAB_MIN_H z odstępem 1 px
## (cztery epoki), inaczej dwie (pięć epok, #957).
static func age_tab_columns(n: int) -> int:
	return 1 if n * AGE_TAB_MIN_H + (n - 1) <= _age_tab_room() else 2


static func _age_tab_room() -> int:
	return DETAIL_Y - 2 - GRID_Y


## Wysokość i odstęp (x, y) jednego z `rows` rzędów nad szczegółami: TILE_H i GAP, a gdy się nie mieszczą, niżej
## z odstępem 1 px, ale nie niżej niż AGE_TAB_MIN_H. Cztery rzędy ma kategoria Umocnienia od epoki VI (#1085).
static func _row_fit(rows: int) -> Vector2i:
	var room := _age_tab_room()
	if rows * TILE_H + (rows - 1) * GAP <= room:
		return Vector2i(TILE_H, GAP)
	@warning_ignore("integer_division")
	return Vector2i(maxi(AGE_TAB_MIN_H, (room - (rows - 1)) / rows), 1)


## Podzakładki osiągniętych epok: I … `player_age`, ale nie dalej niż `last_age` (epoka bez budynków nie ma pustej
## podzakładki, #956), jedna pod drugą nad szczegółami. Gdy nie mieszczą się w wysokości kafelka z odstępem GAP
## (cztery epoki, #607), są niższe, z odstępem 1 px, ale nie niższe niż AGE_TAB_MIN_H (cel dotyku 12×12). Pięć epok
## (#957) nie mieści się nawet tak, więc stoją w dwóch kolumnach wierszami: I II, III IV, V (age_tab_columns).
static func age_tab_rects(left: float, player_age: int = Ages.COUNT - 1, last_age: int = last_tab_age()) -> Array[Rect2]:
	var n := clampi(player_age, 0, last_age) + 1
	var cols := age_tab_columns(n)
	@warning_ignore("integer_division")
	var rows := (n + cols - 1) / cols
	var fit := _row_fit(rows)
	var out: Array[Rect2] = []
	for i in n:
		@warning_ignore("integer_division")
		var row := i / cols
		out.append(Rect2(left + (i % cols) * (AGE_TAB_W + 1), GRID_Y + row * (fit.x + fit.y), AGE_TAB_W, fit.x))
	return out


## Ostatnia epoka, od której wchodzi któryś budynek kategorii z podzakładkami (od Odlewni dział, #960, epoka V;
## epoka bez budynków nie ma podzakładki, #956).
static func last_tab_age() -> int:
	var last := 0
	for cat in AGE_TAB_CATEGORIES:
		for kind in BuildingTypes.in_category(cat):
			last = maxi(last, age_of(kind))
	return last


## Napis podzakładki: numer epoki rzymski („I”, „II”, „III”).
static func age_tab_label(age: int) -> String:
	return Ages.age_name(age).get_slice(" ", 1)


## Kolumny kafelków: TILE_COLS, a gdy `count` budynków nie mieści się w MAX_ROWS rzędach (Umocnienia w epoce VI ze Śluzą,
## #1273), o jedną więcej.
static func tile_cols(count: int) -> int:
	return TILE_COLS if count <= TILE_COLS * MAX_ROWS else TILE_COLS + 1


## Kafelki budynków po tile_cols w rzędzie; gdy rzędów jest więcej niż trzy, są niższe (_row_fit).
static func tile_rects(left: float, right: float, count: int) -> Array[Rect2]:
	var cols := tile_cols(count)
	var w := floorf((right - left - (cols - 1) * GAP) / cols)
	@warning_ignore("integer_division")
	var fit := _row_fit((count + cols - 1) / cols)
	var out: Array[Rect2] = []
	for i in count:
		@warning_ignore("integer_division")
		var row := i / cols
		out.append(Rect2(left + (i % cols) * (w + GAP), GRID_Y + row * (fit.x + fit.y), w, fit.x))
	return out


## Panel kafelków pod zakładkami (#673): od dołu zakładek do szczegółów, z ramką PANEL_OUT px poza treścią.
static func grid_box(left: float, right: float) -> Rect2:
	return Rect2(left - PANEL_OUT, TAB_Y + TAB_H, right - left + 2 * PANEL_OUT, GRID_BOTTOM - TAB_Y - TAB_H)


## Panel szczegółów z nazwą budynku na wstędze: od DETAIL_TOP do dolnego paska, z Postaw i Zamknij w środku.
static func detail_box(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left - PANEL_OUT, DETAIL_TOP, right - left + 2 * PANEL_OUT, view.y - Hud.BAR_H - DETAIL_TOP)


## Postaw i Zamknij w prawym dolnym rogu panelu szczegółów, 2 px nad jego dolną ramką.
static func close_rect(view: Vector2, right: float) -> Rect2:
	var y := view.y - Hud.BAR_H - PixelUi.PANEL_BORDER - 2 - Hud.BUTTON_SIZE.y
	return Rect2(Vector2(right - TEXT_IN - Hud.BUTTON_SIZE.x, y), Hud.BUTTON_SIZE)


static func place_rect(view: Vector2, right: float) -> Rect2:
	var r := close_rect(view, right)
	return Rect2(r.position - Vector2(Hud.BUTTON_SIZE.x + Hud.BUTTON_GAP, 0), r.size)


## Dokup (#1025, miejsce ponad limit) na lewo od Postaw, w rzędzie Postaw i Zamknij, szerokie na napis z ceną `price`. Napis
## jest krótki, bo obok stoją przyciski wszystkich epok (build_age_rects).
static func slot_rect(view: Vector2, right: float, price: int) -> Rect2:
	var r := place_rect(view, right)
	var w := PixelFont.text_width(slot_label(price)) + 2 * SLOT_PAD
	return Rect2(Vector2(r.position.x - Hud.BUTTON_GAP - w, r.position.y), Vector2(w, r.size.y))


## Pokaż (#1224) w prawym górnym rogu panelu szczegółów, na wysokości wstęgi z nazwą.
static func show_rect(view: Vector2, left: float, right: float) -> Rect2:
	var box := detail_box(view, left, right)
	var w := PixelFont.text_width(Lang.t(SHOW_LABEL)) + 2 * SHOW_PAD
	return Rect2(box.end.x - PixelUi.PANEL_BORDER - w, box.position.y + 2, w, SHOW_H)


## Napis przycisku zakupu miejsca ponad limit za `price` zł.
static func slot_label(price: int) -> String:
	return Lang.t(SLOT_LABEL) % price


## Przyciski przełącznika epoki nowego budynku (#664) w dolnym rzędzie panelu szczegółów, od lewego
## marginesu tekstu; po jednym na `count` epok. Przy jednej epoce przełącznika nie ma (pusta tablica).
static func build_age_rects(view: Vector2, left: float, right: float, count: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if count <= 1:
		return out
	# w rzędzie Postaw i Zamknij, w ramce panelu szczegółów (#673)
	var x := left + TEXT_IN
	var y := close_rect(view, right).position.y
	for i in count:
		out.append(Rect2(x + i * (BUILD_AGE_W + GAP), y, BUILD_AGE_W, Hud.BUTTON_SIZE.y))
	return out


## Prostokąt elementu `t` przy pokazanej kategorii `shown`, podzakładce epoki `age`, epoce gracza
## `player_age` i `age_count` epokach budowy zaznaczonego budynku; pusty, gdy go nie ma.
## `tile_count`: liczba kafelków, gdy nie wynika z kategorii (zakładka Trofea, #822); −1: z shown_kinds.
static func target_rect(t: int, view: Vector2, left: float, right: float, shown: int, age: int = 0,
		player_age: int = Ages.COUNT - 1, age_count: int = 0, tile_count: int = -1) -> Rect2:
	if t == Target.CLOSE:
		return close_rect(view, right)
	if t == Target.PLACE:
		return place_rect(view, right)
	if t >= Target.BUILD_AGE and t < Target.TAB:
		var builds := build_age_rects(view, left, right, age_count)
		return builds[t - Target.BUILD_AGE] if t - Target.BUILD_AGE < builds.size() else Rect2()
	if t >= Target.TILE:
		var count := tile_count if tile_count >= 0 else shown_kinds(shown, age, player_age).size()
		var tiles := tile_rects(grid_left(left, shown, player_age), right, count)
		return tiles[t - Target.TILE] if t - Target.TILE < tiles.size() else Rect2()
	if t >= Target.AGE_TAB:
		if not has_age_tabs(shown, player_age):
			return Rect2()
		var ages := age_tab_rects(left, player_age)
		return ages[t - Target.AGE_TAB] if t - Target.AGE_TAB < ages.size() else Rect2()
	if t >= Target.TAB:
		var tabs := tab_rects(left, right)
		return tabs[t - Target.TAB] if t - Target.TAB < tabs.size() else Rect2()
	return Rect2()


static func target_at(p: Vector2, view: Vector2, left: float, right: float, shown: int, age: int = 0,
		player_age: int = Ages.COUNT - 1, age_count: int = 0, tile_count: int = -1) -> int:
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if place_rect(view, right).has_point(p):
		return Target.PLACE
	var build_age_hit := Hud.hit(build_age_rects(view, left, right, age_count), p)
	if build_age_hit >= 0:
		return Target.BUILD_AGE + build_age_hit
	var tab := Hud.hit(tab_rects(left, right), p)
	if tab >= 0:
		return Target.TAB + tab
	if has_age_tabs(shown, player_age):
		var age_hit := Hud.hit(age_tab_rects(left, player_age), p)
		if age_hit >= 0:
			return Target.AGE_TAB + age_hit
	var count := tile_count if tile_count >= 0 else shown_kinds(shown, age, player_age).size()
	var tile := Hud.hit(tile_rects(grid_left(left, shown, player_age), right, count), p)
	if tile >= 0:
		return Target.TILE + tile
	return Target.NONE


# --- Teksty ------------------------------------------------------------------------------------

## Co budynek daje, z danych gry: produkcja surowca, towary wytwórcy z jednostkami, do których idą
## (do epoki `current_age`, #503; półprodukt bez jednostek: wytwórcy, którzy go biorą), szkolone jednostki i opis z DESCRIPTIONS. `level`: poziom startowy
## z wybranej epoki (#664); produkcja, pojemność i zużycie liczą się od niego (#841). 0: start rodzaju.
static func describe(kind: int, current_age: int = 0, level: int = 0) -> String:
	var lv := level if level > 0 else BuildConfig.start_level(kind)
	var parts: PackedStringArray = []
	if EconomyConfig.BUILDING_PRODUCTION.has(kind):
		var prod: Array = EconomyConfig.BUILDING_PRODUCTION[kind]
		var rates: Array = prod[1]
		parts.append("+%d %s/h" % [int(rates[clampi(lv, 1, rates.size()) - 1]), EconomyConfig.SHORT_NAMES[int(prod[0])]])
	if kind == BuildingTypes.Kind.WAREHOUSE:
		parts.append(Lang.t("+%d pojemności") % EconomyConfig.WAREHOUSE_CAPACITY[
				clampi(lv, 1, EconomyConfig.WAREHOUSE_CAPACITY.size()) - 1])
	var producer: String = GoodsConfig.PRODUCER_KINDS.get(kind, "")
	if not producer.is_empty():
		var goods: PackedStringArray = []
		for row: Array in GoodsConfig.RECIPES:
			if row[0] == producer:
				for good: int in row[5] as Dictionary:
					var name := Lang.t(GoodsConfig.NAMES[good])
					# ten sam towar z innego przepisu (np. strzały z żelaznym grotem, #465) już jest na liście
					if goods.has(name):
						continue
					if int(row[1]) > 1:
						name += " " + Lang.t("(poz. %s)") % Ages.short_level(int(row[1]))
					if not goods.has(name):
						goods.append(name)
		parts.append(Lang.t("Robi:") + " " + ", ".join(goods))
		var fed: PackedStringArray = []
		for u in TechLinks.units_fed_by(kind):
			if UnitTypes.age(u) <= current_age:
				fed.append(UnitLook.own_short(u))
		if not fed.is_empty():
			parts.append(Lang.t("Do:") + " " + ", ".join(fed))
		else:
			# półprodukt (skóra, len): bez jednostek karta mówi, którzy wytwórcy go biorą
			var makers: PackedStringArray = []
			for row: Array in InfoPopup.consumer_rows(kind, current_age):
				if int(row[0]) == InfoPopup.Item.BUILDING:
					makers.append(BuildingTypes.name_of(int(row[1])))
			if not makers.is_empty():
				parts.append(Lang.t("Dla:") + " " + ", ".join(makers))
		var usage := input_usage(kind, lv)
		if not usage.is_empty():
			parts.append(Lang.t("Zużywa:") + " " + usage)
	var units := RecruitPanel.units_for(kind)
	if not units.is_empty():
		var names: PackedStringArray = []
		for u in units:
			names.append(UnitLook.own_short(u))
		parts.append(Lang.t("Szkoli:") + " " + ", ".join(names))
	if DESCRIPTIONS.has(kind):
		parts.append(Lang.t(DESCRIPTIONS[kind] as String))
	return ". ".join(parts)


## Zużycie wejść wytwórcy nowej epoki (#462) na poziomie `level` (0: pierwszy poziom rodzaju; wybrana epoka,
## #841), np. „51 Dr/h”, żeby gracz wiedział, skąd znika drewno. Wytwórcy epoki I mają małe zużycie i opis
## bez tej linii (pusty napis).
static func input_usage(kind: int, level: int = 0) -> String:
	var producer: String = GoodsConfig.PRODUCER_KINDS.get(kind, "")
	if producer.is_empty() or BuildConfig.start_level(kind) <= 1:
		return ""
	if level <= 0:
		level = BuildConfig.start_level(kind)
	var res_use: Array[int] = []
	res_use.resize(EconomyConfig.count())
	var goods_use: Array[int] = []
	goods_use.resize(GoodsConfig.count())
	for recipe in GoodsConfig.RECIPES.size():
		var row: Array = GoodsConfig.RECIPES[recipe]
		if row[0] != producer:
			continue
		var cph := GoodsConfig.cycles_per_hour(recipe, level)
		for res: int in row[3] as Dictionary:
			res_use[res] += int(row[3][res]) * cph
		for good: int in row[4] as Dictionary:
			goods_use[good] += int(row[4][good]) * cph
	var parts: PackedStringArray = []
	for res in res_use.size():
		if res_use[res] > 0:
			parts.append("%d %s/h" % [res_use[res], EconomyConfig.SHORT_NAMES[res]])
	for good in goods_use.size():
		if goods_use[good] > 0:
			parts.append("%d %s/h" % [goods_use[good], Lang.t(GoodsConfig.NAMES[good]).to_lower()])
	return ", ".join(parts)


## Stan budynku w panelu: „dostępny” albo co go blokuje.
static func state_text(kind: int, r: Research) -> String:
	if BuildConfig.is_unlocked(kind, r):
		return Lang.t("dostępny")
	return Lang.t("zbadaj %s") % BuildConfig.required_tech(kind)


## Napis kafelka: krótka nazwa budynku na poziomie startowym `level` (np. „Mur” od epoki III, #664).
static func tile_label(kind: int, level: int) -> String:
	return BuildingLook.own_short(kind, level)


## Czy napis `label` mieści się obok kłódki na kafelku szerokości `width`.
static func lock_fits(label: String, width: float) -> bool:
	return PixelFont.text_width(label) <= width - LOCK_W - 1


## Liczba budynków rodzaju `kind` w `kinds` (BuildGrid.kinds), z placami budowy i ruinami (#672).
static func built_count(kinds: Dictionary[int, int], kind: int) -> int:
	var n := 0
	for k: int in kinds.values():
		if k == kind:
			n += 1
	return n


## Czy szczegóły `kind` pokazują licznik zbudowanych: nie dla elementów linii umocnień (#672).
static func shows_count(kind: int) -> bool:
	return not UNCOUNTED_KINDS.has(kind)


## Linie szczegółów [tekst, kolor, tekst z prawej], zawinięte do `width` px, najwyżej DETAIL_LINES:
## nazwa z rozmiarem i stanem, koszt z czasem, wymagana technologia, opis. `level`: poziom startowy
## z wybranej epoki (#664); nazwa, koszt (suma poziomów od startu rodzaju) i czas (poziom wejścia ×2, #950) idą za nim. 0: start rodzaju.
## `built`: liczba już zbudowanych na początku opisu (#672, „Zbudowane: N”); −1 bez licznika.
## `title_reserve`: szerokość przycisku Pokaż (#1224) na prawo od stanu w tytule.
static func detail_lines(kind: int, r: Research, e: Economy, width: int,
		perk: int = RulerPerks.Perk.NONE, current_age: int = 0, level: int = 0, built: int = -1, ruler: String = "",
		shown_state: String = "", title_reserve: int = 0) -> Array:
	var out: Array = []
	var lv := level if level > 0 else BuildConfig.start_level(kind)
	var size := BuildingTypes.size_of(kind)
	var title := "%s (%d×%d)" % [BuildingLook.own_full_name(kind, r, lv), size.x, size.y]
	var state := shown_state if not shown_state.is_empty() else state_text(kind, r)
	out.append([ResearchPanel.fit_text(title, width - title_reserve - PixelFont.text_width(state) - 6), Palette.INK, state])
	var cost := BuildConfig.new_cost(kind, lv)
	var missing := Hud.missing_tokens(cost, e.amounts) if e != null else PackedStringArray()
	var cost_line := Lang.t("Koszt: %s, %s") % [Hud.cost_text(cost), Hud.time_text(
			BuildQueue.time_ms(BuildConfig.new_time_ms(kind, lv), kind, perk, ruler, BuildConfig.time_cut(r)))]
	for l in PixelFont.wrap(cost_line, width, 2):
		# brakujące surowce na czerwono (4. pole: fragmenty do wyróżnienia)
		out.append([l, Palette.INK, "", missing])
	var tech := BuildConfig.required_tech(kind)
	if not tech.is_empty():
		var done := r != null and r.is_done(tech)
		out.append([ResearchPanel.fit_text(Lang.t("Wymaga: %s %s") % [tech, TechTree.tech_name(tech)], width),
				Palette.VALID if done else Palette.ACCENT, ""])
	var room := DETAIL_LINES - out.size()
	if room > 0:
		var text := describe(kind, current_age, lv)
		if built >= 0:
			text = Lang.t("Zbudowane: %d") % built + (". " + text if not text.is_empty() else "")
		for l in PixelFont.wrap(text, width, room):
			out.append([l, Palette.THATCH[2], ""])
	return out


## Napis kafelka trofeum Sezonu `season`.
static func trophy_label(season: int) -> String:
	return Lang.t("Sezon %d") % SeasonNumbers.shown(season)


## Linie szczegółów trofeum `t` (sezon, liga, miejsce) jak detail_lines: tytuł na wstędze ze stanem (w kolekcji albo
## na zamku), liga (u zwycięzcy z miejscem, #877) i opis, zawinięte do `width` px. Pusta kolekcja (`t.x` = 0): jak
## zdobyć trofeum.
static func trophy_lines(t: Vector3i, placed: bool, width: int) -> Array:
	var out: Array = []
	if t.x <= 0:
		out.append([Lang.t(TROPHY_EMPTY_TITLE), Palette.INK, ""])
		for l in PixelFont.wrap(Lang.t(TROPHY_EMPTY_TEXT), width, DETAIL_LINES - 1):
			out.append([l, Palette.THATCH[2], ""])
		return out
	out.append([TrophyNet.title(t.x, t.z), Palette.INK, Lang.t(TROPHY_PLACED) if placed else Lang.t(TROPHY_OWNED)])
	if t.z > 0:
		out.append([Lang.t("%s w top 4, liga: %s") % [TrophyNet.place_name(t.z), TrophyNet.league_name(t.y)], Palette.INK, ""])
	else:
		out.append([Lang.t("Liga: %s") % TrophyNet.league_name(t.y), Palette.INK, ""])
	for l in PixelFont.wrap(Lang.t(TROPHY_TEXT), width, DETAIL_LINES - 2):
		out.append([l, Palette.THATCH[2], ""])
	return out


## Rysunek trofeum ligi `league` (`place` > 0: trofeum zwycięzcy, #877) jak na mapie (BuildingArt.trophy_level),
## robiony raz.
static func trophy_texture(league: int, place: int = 0) -> ImageTexture:
	var level := BuildingArt.trophy_level(league, place)
	if not _trophy_tex.has(level):
		_trophy_tex[level] = ImageTexture.create_from_image(BuildingArt.make_image(BuildingTypes.Kind.TROPHY, level,
				BuildingTypes.State.INTACT))
	return _trophy_tex[level]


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
	var t := _target_at(touch.position)
	if touch.pressed:
		_pressed = t
		return
	var was := _pressed
	_pressed = Target.NONE
	if was != Target.NONE and t == was:
		SoundFx.click()
		_activate(was)


## Element pod punktem `p`: w oknie zakupu miejsca (#1025) tylko Kup (PLACE) i Wróć (CLOSE), poza nim też Dokup.
func _target_at(p: Vector2) -> int:
	var view := get_viewport_rect().size
	if slot_confirm:
		if place_rect(view, content_right).has_point(p):
			return Target.PLACE
		return Target.CLOSE if close_rect(view, content_right).has_point(p) else Target.NONE
	if shows_show() and show_rect(view, content_left, content_right).has_point(p):
		return Target.SHOW
	var price := slot_price() if not in_trophies() else -1
	if price >= 0 and slot_rect(view, content_right, price).has_point(p):
		return Target.BUY_SLOT
	return target_at(p, view, content_left, content_right, category, age_tab, age, _age_count(),
			trophies.size() if in_trophies() else -1)


func _activate(t: int) -> void:
	if slot_confirm:
		slot_confirm = false
		if t == Target.PLACE and slot_price() >= 0:
			slot_requested.emit(selected)
		return
	if t == Target.BUY_SLOT:
		slot_confirm = true
		return
	if t == Target.SHOW:
		visible = false
		show_requested.emit(selected)
		return
	if in_trophies() and t >= Target.TILE:
		trophy_pick = t - Target.TILE
	elif in_trophies() and t == Target.PLACE:
		if can_place_trophy():
			visible = false
			var pick := picked_trophy()
			trophy_requested.emit(pick.x, pick.y, pick.z)
	elif t == Target.TAB + TROPHY_TAB:
		category = TROPHY_TAB
		trophy_pick = 0
	elif t >= Target.TILE:
		_select_kind(shown_kinds(category, age_tab, age)[t - Target.TILE])
	elif t >= Target.AGE_TAB:
		age_tab = t - Target.AGE_TAB
		var kinds := shown_kinds(category, age_tab, age)
		if not kinds.is_empty():
			_select_kind(kinds[0])
	elif t >= Target.TAB:
		category = t - Target.TAB
		age_tab = 0
		_select_kind(shown_kinds(category, age_tab, age)[0])
	elif t >= Target.BUILD_AGE:
		var ages := build_ages(selected)
		if t - Target.BUILD_AGE < ages.size():
			build_age = ages[t - Target.BUILD_AGE]
	elif t == Target.PLACE:
		if can_place():
			visible = false
			place_requested.emit(selected, build_age)
	elif t == Target.CLOSE:
		close()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var theme := PixelUi.theme_age
	PixelUi.panel(self, grid_box(content_left, content_right), theme)
	var tabs := tab_rects(content_left, content_right)
	for i in tabs.size():
		var name := Lang.t(BuildingTypes.CATEGORY_NAMES[i]) if i < TROPHY_TAB else ""
		PixelUi.tab(self, tabs[i], name, theme, i == category, _pressed == Target.TAB + i)
	var icon := tabs[TROPHY_TAB]
	draw_texture(trophy_texture(TROPHY_ICON_LEAGUE), (icon.position + (icon.size - Vector2(8, 8)) / 2.0).floor())
	if in_trophies():
		_draw_trophies(view, theme)
		return
	if has_age_tabs(category, age):
		var age_tabs := age_tab_rects(content_left, age)
		for i in age_tabs.size():
			PixelUi.framed_button(self, age_tabs[i], age_tab_label(i), theme, i == age_tab or _pressed == Target.AGE_TAB + i, false)
	var kinds := shown_kinds(category, age_tab, age)
	var left := grid_left(content_left, category, age)
	if kinds.is_empty():
		PixelFont.draw_text(self, Vector2(left, GRID_Y + 3), Lang.t(EMPTY_AGE_LABEL), Palette.THATCH[2])
	var tiles := tile_rects(left, content_right, kinds.size())
	for i in kinds.size():
		var locked := not BuildConfig.is_unlocked(kinds[i], research) or is_ruler_locked(kinds[i])
		var full := is_full(kinds[i])
		var on := kinds[i] == selected or _pressed == Target.TILE + i
		var tile_age := build_age if kinds[i] == selected else default_age(kinds[i])
		var label := tile_label(kinds[i], BuildConfig.age_start_level(kinds[i], tile_age))
		if not locked and not full:
			PixelUi.framed_button(self, tiles[i], label, theme, on, false)
			continue
		# zablokowany albo przy limicie: przygaszony; bez badania z kłódką przy lewej krawędzi i napisem w reszcie kafelka
		# (w pięciu kolumnach najdłuższy napis nie mieści się obok kłódki, wtedy jest bez niej)
		var r := tiles[i]
		PixelUi.frame(self, r, theme, on, not on)
		var text := r
		if locked and lock_fits(label, r.size.x):
			PixelIcons.draw_lock(self, r.position + Vector2(LOCK_IN, floorf((r.size.y - PixelIcons.RES_SIZE) / 2.0)))
			text = Rect2(r.position.x + LOCK_W, r.position.y, r.size.x - LOCK_W, r.size.y)
		PixelFont.draw_centered(self, text, label, Palette.INK if on else Palette.WOOD[2], on)
	var box := detail_box(view, content_left, content_right)
	PixelUi.panel(self, box, theme)
	if slot_confirm:
		_draw_slot_confirm(view, box, theme)
		return
	var x := content_left + TEXT_IN
	var show := show_rect(view, content_left, content_right)
	# stan w tytule kończy się przed Pokaż (#1224)
	var state_right := show.position.x - 3 if shows_show() else content_right - TEXT_IN
	var lines := detail_lines(selected, research, economy, int(content_right - content_left) - 2 * TEXT_IN, ruler_perk, age,
			BuildConfig.age_start_level(selected, build_age),
			built_count(built_kinds, selected) if shows_count(selected) else -1, ruler, title_state(),
			int(content_right - TEXT_IN - state_right))
	var y := box.position.y + BODY_Y
	for i in lines.size():
		var l: Array = lines[i]
		if i == 0:
			PixelUi.ribbon(self, box, l[0] as String, theme)
			PixelFont.draw_right(self, state_right, box.position.y + 4, l[2] as String,
					Palette.ACCENT if is_full(selected) else Palette.THATCH[2], true)
			continue
		var tokens: PackedStringArray = l[3] if l.size() > 3 else PackedStringArray()
		Hud.draw_highlighted(self, Vector2(x, y), l[0] as String, l[1] as Color, tokens, Palette.ACCENT)
		if not (l[2] as String).is_empty():
			PixelFont.draw_right(self, content_right - TEXT_IN, y, l[2] as String, Palette.THATCH[2])
		y += LINE_STEP
	if shows_show():
		Hud.paint_button(self, show, Lang.t(SHOW_LABEL), _pressed == Target.SHOW, false)
	var ages := build_ages(selected)
	var age_rects := build_age_rects(view, content_left, content_right, ages.size())
	for i in age_rects.size():
		PixelUi.framed_button(self, age_rects[i], age_tab_label(ages[i]), theme,
				ages[i] == build_age or _pressed == Target.BUILD_AGE + i, false)
	var price := slot_price()
	if price >= 0:
		Hud.paint_button(self, slot_rect(view, content_right, price), slot_label(price), _pressed == Target.BUY_SLOT,
				economy != null and economy.amounts[EconomyConfig.Res.GOLD] < price)
	Hud.paint_button(self, place_rect(view, content_right), Lang.t(PLACE_LABEL), _pressed == Target.PLACE, not can_place())
	Hud.paint_button(self, close_rect(view, content_right), Lang.t(CLOSE_LABEL), _pressed == Target.CLOSE, false)
	var hint := target_rect(hint_target, view, content_left, content_right, category, age_tab, age, ages.size())
	if hint.has_area():
		TutorialHints.draw_frame(self, hint, Time.get_ticks_msec())


## Tytuł i linie okna zakupu miejsca ponad limit rodzaju `kind` (#1025): na ile i jak długo działa.
static func slot_confirm_lines(kind: int) -> Array[String]:
	return [Lang.t(SLOT_TITLE) % BuildingTypes.name_of(kind), Lang.t(SLOT_LINES[0]),
			Lang.t(SLOT_LINES[1]) % BuildConfig.MAX_BUILDING_SLOTS]


## Okno potwierdzenia zakupu miejsca (#1025) w panelu szczegółów: pytanie na wstędze, skutki, Kup za cenę i Wróć.
func _draw_slot_confirm(view: Vector2, box: Rect2, theme: int) -> void:
	var texts := slot_confirm_lines(selected)
	PixelUi.ribbon(self, box, texts[0], theme)
	var y := box.position.y + BODY_Y
	for i in range(1, texts.size()):
		for l in PixelFont.wrap(texts[i], int(content_right - content_left) - 2 * TEXT_IN, 2):
			PixelFont.draw_text(self, Vector2(content_left + TEXT_IN, y), l, Palette.THATCH[2])
			y += LINE_STEP
	Hud.paint_button(self, place_rect(view, content_right), Lang.t(SLOT_YES_LABEL) % maxi(slot_price(), 0),
			_pressed == Target.PLACE, false)
	Hud.paint_button(self, close_rect(view, content_right), Lang.t(SLOT_BACK_LABEL), _pressed == Target.CLOSE, false)


## Zakładka Trofea (#822): kafelek na trofeum z kolekcji (rysunek w kolorze ligi i sezon), niżej szczegóły
## zaznaczonego i Postaw, wyłączone, gdy trofeum już stoi na zamku albo kolekcja jest pusta.
func _draw_trophies(view: Vector2, theme: int) -> void:
	var tiles := tile_rects(content_left, content_right, trophies.size())
	for i in trophies.size():
		var r := tiles[i]
		var on := i == trophy_pick or _pressed == Target.TILE + i
		PixelUi.frame(self, r, theme, on)
		draw_texture(trophy_texture(trophies[i].y, trophies[i].z), r.position + Vector2(TROPHY_IN, floorf((r.size.y - 8) / 2.0)))
		var text := Rect2(r.position.x + TROPHY_W, r.position.y, r.size.x - TROPHY_W, r.size.y)
		PixelFont.draw_centered(self, text, trophy_label(trophies[i].x), Palette.INK, on)
	var box := detail_box(view, content_left, content_right)
	PixelUi.panel(self, box, theme)
	var pick := picked_trophy()
	var lines := trophy_lines(pick, placed_seasons.has(pick.x), int(content_right - content_left) - 2 * TEXT_IN)
	var y := box.position.y + BODY_Y
	for i in lines.size():
		var l: Array = lines[i]
		if i == 0:
			PixelUi.ribbon(self, box, l[0] as String, theme)
			PixelFont.draw_right(self, content_right - TEXT_IN, box.position.y + 4, l[2] as String, Palette.THATCH[2], true)
			continue
		PixelFont.draw_text(self, Vector2(content_left + TEXT_IN, y), l[0] as String, l[1] as Color)
		y += LINE_STEP
	Hud.paint_button(self, place_rect(view, content_right), Lang.t(PLACE_LABEL), _pressed == Target.PLACE, not can_place_trophy())
	Hud.paint_button(self, close_rect(view, content_right), Lang.t(CLOSE_LABEL), _pressed == Target.CLOSE, false)
