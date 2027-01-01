class_name RulerLook
extends RefCounted
## Wybór wyglądu władcy (#60, ADR 0158): zestaw portretu i ozdoba pod portretem z kolekcji gracza (stan Skarbca)
## z podglądem na żywo w rozmiarze okienka władcy (po lewej) i karty celu (pod kafelkami). Wspólny dla ekranu
## „Wygląd władcy” (RulerLookPanel), kroku „Wygląd” w onboardingu i strony „Wygląd” na ekranie „Nowy sezon”:
## właściciel daje prostokąt treści (AREA), przekazuje dotyk (target_at, tap) i rysuje (draw).
## Kafelki: wygląd bez zestawu i posiadane zestawy, które klient umie narysować; „bez ozdoby” i posiadane ozdoby.
## Zestawów (ligowe i ze sklepu, #1069) może być więcej niż mieści rząd: wtedy rząd ma strony po SET_ROW - 1 kafelków,
## a ostatni kafelek ze strzałką przełącza na następną stronę (po ostatniej wraca do pierwszej). Rząd ozdób działa
## tak samo (ORNAMENT_ROW, od ozdób wikingów #1212).
## Pod podglądem stoją dwa portrety władcy, gdy gracz ma oba (Mieszko I i Jan III, #1352, ADR 0238).
## Jasny kafelek to podgląd, zielony znak to wybór na serwerze. Dotknięcie kafelka online wysyła wybór od razu
## (jedno żądanie na zmianę, TreasuryNet.portrait_request, ornament_request albo
## ruler_portrait_request) i do odpowiedzi blokuje kafelki;
## offline zmienia tylko podgląd, a linia pod opisem mówi, że zmiana wymaga gońca. Bez zestawu i ozdoby w kolekcji
## zamiast kafelków krótkie wyjaśnienie, skąd się biorą.

enum Target { NONE = -1, SET = 0, MORE = 99, ORNAMENT = 100, MORE_ORNAMENTS = 199, VARIANT = 200 }

## Prostokąt treści: tyle px zajmuje komponent.
const AREA := Vector2(246, 102)
const SET_LABEL := "Zestaw"
const ORNAMENT_LABEL := "Ozdoba"
const PLAIN_SET_NAME := "Bez zestawu"
const SET_NAME := "Zestaw ligi %s"
const NO_ORNAMENT_NAME := "Bez ozdoby"
## Podpis kafelka bez ozdoby.
const NO_ORNAMENT_TILE := "Bez"
const EMPTY_LINES: Array[String] = [
	"Nie masz jeszcze zestawu ani ozdoby.",
	"Zestawy portretu dają ligi sezonu i sklep.",
	"Ozdoby są w sklepie albo w nagrodę od admina.",
]
const LINE_H := PixelFont.LINE
## Podglądy: tarcza okienka władcy i karty celu.
const RULER_CREST := RulerPanel.CREST_SIZE
const CARD_CREST := TargetPicker.CREST_SIZE
## Kolumna kafelków: na prawo od podglądu okienka władcy (szerokość ozdoby LARGE) i COLUMN_GAP px odstępu.
const COLUMN_GAP := 4
const COLUMN := PortraitOrnaments.LARGE.x + COLUMN_GAP
const SET_TILE := Vector2(20, 24)
## Ile kafelków zestawów mieści rząd obok podglądu.
const SET_ROW := int((AREA.x - COLUMN + TILE_GAP) / (SET_TILE.x + TILE_GAP))
const ORNAMENT_TILE := Vector2(38, 22)
## Ile kafelków ozdób mieści rząd obok podglądu.
const ORNAMENT_ROW := int((AREA.x - COLUMN + TILE_GAP) / (ORNAMENT_TILE.x + TILE_GAP))
const TILE_GAP := 2
## Kafelek portretu do wyboru: portret z ramką, jak na wyborze władcy.
const VARIANT_TILE := SeasonRulerPanel.PICK_SIZE
## Najwięcej linii opisu podglądu: nazwa zestawu i nazwa ozdoby.
const DETAIL_LINES: Array[int] = [2, 1]

## Znak „na serwerze” (zielony kwadrat z obrysem).
const MARK := 4

var state: TreasuryNet.State = null
## Władca, którego portret widać w podglądzie.
var ruler := Rulers.DEFAULT
var online := false
## Wybór w drodze: kafelki nie reagują.
var busy := false
## Błąd ostatniego wyboru; pusty: brak.
var notice := ""
## Podgląd: zestaw (-1 bez) i ozdoba (-1 bez).
var focus_set := PortraitSets.NONE
var focus_ornament := PortraitOrnaments.NONE
## Podgląd: wygląd władcy (0: pierwszy).
var focus_variant := 0
## Strona rzędu zestawów (0: pierwsza), gdy zestawów jest więcej niż SET_ROW.
var set_page := 0
## Strona rzędu ozdób, gdy ozdób jest więcej niż ORNAMENT_ROW.
var ornament_page := 0


func open(s: TreasuryNet.State, is_online: bool) -> void:
	state = s
	online = is_online
	busy = false
	notice = ""
	reset_focus()


## Nowy stan z serwera albo błąd (`error`; stan null zostawia poprzedni). Błąd pokazuje się tylko po własnym
## wyborze, a podgląd wraca do tego, co jest na serwerze.
func set_state(s: TreasuryNet.State, error: String) -> void:
	if s != null:
		state = s
		online = true
		busy = false
		notice = ""
		reset_focus()
	elif busy and not error.is_empty():
		busy = false
		notice = str(Lang.t(str(TreasuryPanel.ERROR_TEXTS.get(error, TreasuryPanel.ERROR_TEXT))))
		if error == SupabaseClient.NETWORK_ERROR:
			online = false
		reset_focus()


func reset_focus() -> void:
	focus_set = shown_set()
	focus_ornament = shown_ornament()
	focus_variant = shown_variant()
	set_page = page_of(set_items(), focus_set, SET_ROW)
	ornament_page = page_of(ornament_items(), focus_ornament, ORNAMENT_ROW)


## Zestaw na pokazie (-1: bez), tylko taki, który klient umie narysować.
func shown_set() -> int:
	var s := state.shown_portrait() if state != null else PortraitSets.NONE
	return s if PortraitSets.valid(s) else PortraitSets.NONE


## Ozdoba na pokazie (-1: bez), tylko taka, którą klient umie narysować.
func shown_ornament() -> int:
	var o := state.shown_ornament() if state != null else PortraitOrnaments.NONE
	return o if PortraitOrnaments.valid(o) else PortraitOrnaments.NONE


## Wygląd władcy na pokazie (0: pierwszy), tylko taki, który klient umie narysować.
func shown_variant() -> int:
	return state.variant(ruler) if state != null else 0


## Ile portretów do wyboru stoi pod podglądem: 0, gdy władca ma jeden wygląd albo gracz nie ma wszystkich.
func variant_tiles() -> int:
	var n := PortraitArt.variants(ruler)
	if n < 2 or state == null:
		return 0
	for i in n:
		if not state.ruler_portraits.has(Rulers.portrait_item(ruler, i)):
			return 0
	return n


## Czy jest coś do wyboru (zestaw albo ozdoba w kolekcji).
func has_items() -> bool:
	return state != null and state.has_look()


## Kafelki zestawów: bez zestawu (-1) i posiadane, które klient umie narysować; pusto bez kolekcji.
func set_items() -> Array[int]:
	var out: Array[int] = []
	if not has_items():
		return out
	out.append(PortraitSets.NONE)
	for s in state.portrait_sets:
		if PortraitSets.valid(s):
			out.append(s)
	return out


## Ile stron ma rząd `row` kafelków z `count` elementami: jedna, gdy wszystkie się mieszczą; inaczej ostatni kafelek
## to strzałka.
static func pages_for(count: int, row: int) -> int:
	return 1 if count <= row else ceili(count / float(row - 1))


## Strona rzędu `row`, na której leży `item` z listy `items`.
static func page_of(items: Array[int], item: int, row: int) -> int:
	if pages_for(items.size(), row) == 1:
		return 0
	@warning_ignore("integer_division")
	return maxi(0, items.find(item)) / (row - 1)


func set_pages() -> int:
	return pages_for(set_items().size(), SET_ROW)


func ornament_pages() -> int:
	return pages_for(ornament_items().size(), ORNAMENT_ROW)


## Zestawy na bieżącej stronie rzędu (wszystkie, gdy rząd ma jedną stronę).
func page_sets() -> Array[int]:
	var items := set_items()
	if set_pages() == 1:
		return items
	return items.slice(set_page * (SET_ROW - 1), (set_page + 1) * (SET_ROW - 1))


## Kafelki ozdób: bez ozdoby (-1) i posiadane, które klient umie narysować; pusto bez kolekcji.
func ornament_items() -> Array[int]:
	var out: Array[int] = []
	if not has_items():
		return out
	out.append(PortraitOrnaments.NONE)
	for o in state.portrait_ornaments:
		if PortraitOrnaments.valid(o):
			out.append(o)
	return out


## Ozdoby na bieżącej stronie rzędu (wszystkie, gdy rząd ma jedną stronę).
func page_ornaments() -> Array[int]:
	var items := ornament_items()
	if ornament_pages() == 1:
		return items
	return items.slice(ornament_page * (ORNAMENT_ROW - 1), (ornament_page + 1) * (ORNAMENT_ROW - 1))


static func set_title(set_id: int) -> String:
	if not PortraitSets.valid(set_id):
		return Lang.t(PLAIN_SET_NAME)
	if PortraitSets.is_shop(set_id):
		return Lang.t(PortraitSets.SHOP_NAMES[set_id - PortraitSets.SHOP_FIRST])
	if PortraitSets.is_viking(set_id):
		return Lang.t(PortraitSets.VIKING_NAMES[set_id - PortraitSets.VIKING_FIRST])
	if PortraitSets.is_polish(set_id):
		return Lang.t(PortraitSets.POLISH_NAMES[set_id - PortraitSets.MIESZKO_SET])
	if PortraitSets.is_paid(set_id):
		return Lang.t(PaidBanners.name_of(set_id - PortraitSets.PAID_FIRST))
	if PortraitSets.is_tester(set_id):
		return Lang.t(TesterLooks.SET_NAMES[set_id - PortraitSets.TESTER_FIRST])
	if PortraitSets.is_desert(set_id):
		return Lang.t(DesertLooks.SET_NAMES[set_id - PortraitSets.DESERT_FIRST])
	if PortraitSets.is_crusader(set_id):
		return Lang.t(CrusaderLooks.SET_NAMES[set_id - PortraitSets.CRUSADER_FIRST])
	if PortraitSets.is_japan(set_id):
		return Lang.t(JapanLooks.SET_NAMES[set_id - PortraitSets.JAPAN_FIRST])
	return Lang.t(SET_NAME) % Lang.t(SeasonLadder.NAMES_GEN[set_id])


static func ornament_title(ornament: int) -> String:
	if not PortraitOrnaments.valid(ornament):
		return Lang.t(NO_ORNAMENT_NAME)
	return Lang.t(PortraitOrnaments.name_of(ornament))


## Opis podglądu: zestaw i ozdoba (nazwa zestawu ze sklepu może zająć dwie linie, DETAIL_LINES).
func detail_lines() -> PackedStringArray:
	return PackedStringArray([set_title(focus_set), ornament_title(focus_ornament)])


## Linia pod opisem: błąd wyboru, a offline informacja, że zmiana wymaga gońca.
func status_line() -> String:
	if not notice.is_empty():
		return notice
	if not online and has_items():
		return Lang.t(TreasuryPanel.OFFLINE_TEXT)
	return ""


## Dotknięcie celu `t`: podgląd kafelka, a online i gdy to zmiana, treść żądania wyboru (pusta: bez żądania).
## Strzałka rzędu tylko zmienia stronę.
func tap(t: int) -> Dictionary:
	if t == Target.MORE:
		set_page = (set_page + 1) % set_pages()
		return {}
	if t == Target.MORE_ORNAMENTS:
		ornament_page = (ornament_page + 1) % ornament_pages()
		return {}
	if busy:
		return {}
	var body := {}
	if t >= Target.VARIANT:
		if t - Target.VARIANT >= variant_tiles():
			return {}
		focus_variant = t - Target.VARIANT
		if focus_variant != shown_variant():
			body = TreasuryNet.ruler_portrait_request(ruler, focus_variant)
	elif t >= Target.ORNAMENT:
		var items := page_ornaments()
		if t - Target.ORNAMENT >= items.size():
			return {}
		focus_ornament = items[t - Target.ORNAMENT]
		if focus_ornament != shown_ornament():
			body = TreasuryNet.ornament_request(focus_ornament)
	elif t >= Target.SET:
		var items := page_sets()
		if t - Target.SET >= items.size():
			return {}
		focus_set = items[t - Target.SET]
		if focus_set != shown_set():
			body = TreasuryNet.portrait_request(focus_set)
	notice = ""
	if not online or body.is_empty():
		return {}
	busy = true
	return body


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

## Tarcza podglądu w rozmiarze okienka władcy: w lewej kolumnie, nad ozdobą.
static func ruler_crest_rect(area: Rect2) -> Rect2:
	return Rect2(area.position + Vector2((PortraitOrnaments.LARGE.x - RULER_CREST.x) / 2.0, 0), RULER_CREST)


## Kafelek wyglądu `i` z `count`: rząd na środku lewej kolumny, pod ozdobą podglądu, przy dolnym brzegu treści.
static func variant_tile_rect(area: Rect2, i: int, count: int) -> Rect2:
	var span := count * VARIANT_TILE.x + (count - 1) * SeasonRulerPanel.PICK_GAP
	var x := area.position.x + floorf((PortraitOrnaments.LARGE.x - span) / 2.0)
	return Rect2(Vector2(x + i * (VARIANT_TILE.x + SeasonRulerPanel.PICK_GAP), area.end.y - VARIANT_TILE.y), VARIANT_TILE)


static func column_x(area: Rect2) -> float:
	return area.position.x + COLUMN


static func set_label_y(area: Rect2) -> float:
	return area.position.y


static func set_tile_rect(area: Rect2, i: int) -> Rect2:
	return Rect2(column_x(area) + i * (SET_TILE.x + TILE_GAP), set_label_y(area) + LINE_H + 1, SET_TILE.x, SET_TILE.y)


static func ornament_label_y(area: Rect2) -> float:
	return set_tile_rect(area, 0).end.y + 2


static func ornament_tile_rect(area: Rect2, i: int) -> Rect2:
	return Rect2(column_x(area) + i * (ORNAMENT_TILE.x + TILE_GAP), ornament_label_y(area) + LINE_H + 1,
			ORNAMENT_TILE.x, ORNAMENT_TILE.y)


## Tarcza podglądu w rozmiarze karty celu: pod kafelkami ozdób, ozdoba CARD mieści się w kolumnie.
static func card_crest_rect(area: Rect2) -> Rect2:
	var x := column_x(area) + (PortraitOrnaments.CARD.x - CARD_CREST.x) / 2.0
	return Rect2(x, ornament_tile_rect(area, 0).end.y + 2, CARD_CREST.x, CARD_CREST.y)


## Opis podglądu: na prawo od tarczy karty celu, do prawego brzegu treści.
static func detail_rect(area: Rect2) -> Rect2:
	var x := column_x(area) + PortraitOrnaments.CARD.x + COLUMN_GAP
	var top := card_crest_rect(area).position.y + 1
	return Rect2(x, top, area.end.x - x, area.end.y - top)


## Tekst zamiast kafelków (wczytywanie, pusta kolekcja): kolumna kafelków.
static func column_rect(area: Rect2) -> Rect2:
	return Rect2(column_x(area), area.position.y, area.end.x - column_x(area), area.size.y)


func target_at(p: Vector2, area: Rect2) -> int:
	for i in page_sets().size():
		if set_tile_rect(area, i).has_point(p):
			return Target.SET + i
	if set_pages() > 1 and set_tile_rect(area, SET_ROW - 1).has_point(p):
		return Target.MORE
	for i in page_ornaments().size():
		if ornament_tile_rect(area, i).has_point(p):
			return Target.ORNAMENT + i
	if ornament_pages() > 1 and ornament_tile_rect(area, ORNAMENT_ROW - 1).has_point(p):
		return Target.MORE_ORNAMENTS
	for i in variant_tiles():
		if variant_tile_rect(area, i, variant_tiles()).has_point(p):
			return Target.VARIANT + i
	return Target.NONE


# --- Rysowanie ---------------------------------------------------------------------------------

## Tarcza z portretem 2× i ozdobą pod nią jak w okienku władcy (RulerPanel).
static func draw_ruler_crest(ci: CanvasItem, crest: Rect2, ruler_id: String, set_id: int, ornament: int,
		variant: int, age: int) -> void:
	PortraitSets.draw_shield(ci, crest, set_id, age)
	PortraitOrnaments.draw_under(ci, crest, ornament, PortraitOrnaments.LARGE, PortraitOrnaments.LARGE_DROP, set_id, age)
	ci.draw_texture_rect(PortraitSets.portrait_texture(ruler_id, set_id, variant), RulerPanel.portrait_in(crest), false)


## Tarcza z portretem i ozdobą pod nią jak na karcie celu (TargetPicker).
static func draw_card_crest(ci: CanvasItem, crest: Rect2, ruler_id: String, set_id: int, ornament: int,
		variant: int, age: int) -> void:
	PortraitSets.draw_shield(ci, crest, set_id, age)
	PortraitOrnaments.draw_under(ci, crest, ornament, PortraitOrnaments.CARD, PortraitOrnaments.CARD_DROP, set_id, age)
	ci.draw_texture(PortraitSets.portrait_texture(ruler_id, set_id, variant), TargetPicker.portrait_at(crest))


## Komponent w prostokącie `area`; `pressed` to cel pod palcem (Target).
func draw(ci: CanvasItem, area: Rect2, pressed: int) -> void:
	var age := PixelUi.theme_age
	draw_ruler_crest(ci, ruler_crest_rect(area), ruler, focus_set, focus_ornament, focus_variant, age)
	var column := column_rect(area)
	if state == null:
		var wait := TreasuryPanel.LOADING_TEXT if online else TreasuryPanel.NO_DATA_TEXT
		PixelFont.draw_centered(ci, column, Lang.t(wait), Palette.WOOD[3])
		return
	if not has_items():
		var y := column.position.y
		for line in EMPTY_LINES:
			for part in PixelFont.wrap(Lang.t(line), int(column.size.x)):
				PixelFont.draw_text(ci, Vector2(column.position.x, y), part, Palette.WOOD[3])
				y += LINE_H
			y += 2
		return
	for i in variant_tiles():
		var r := variant_tile_rect(area, i, variant_tiles())
		PixelUi.frame(ci, r, age, i == focus_variant or pressed == Target.VARIANT + i)
		ci.draw_texture(PortraitArt.ruler_texture(ruler, i), r.position + Vector2(2, 2))
		if i == shown_variant():
			_mark(ci, r.end - Vector2(MARK + 2, MARK + 2))
	PixelFont.draw_text(ci, Vector2(column.position.x, set_label_y(area)), Lang.t(SET_LABEL), Palette.THATCH[2])
	var sets := page_sets()
	for i in sets.size():
		var r := set_tile_rect(area, i)
		PixelUi.panel(ci, r, age, sets[i] == focus_set or pressed == Target.SET + i)
		PortraitSets.draw_shield(ci, r.grow(-PixelUi.PANEL_BORDER), sets[i], age)
		if sets[i] == shown_set():
			_mark(ci, Vector2(r.end.x - MARK - 2, r.end.y - MARK - 2))
	if set_pages() > 1:
		_more_tile(ci, set_tile_rect(area, SET_ROW - 1), age, pressed == Target.MORE)

	PixelFont.draw_text(ci, Vector2(column.position.x, ornament_label_y(area)), Lang.t(ORNAMENT_LABEL), Palette.THATCH[2])
	var ornaments := page_ornaments()
	for i in ornaments.size():
		var r := ornament_tile_rect(area, i)
		var active := ornaments[i] == focus_ornament or pressed == Target.ORNAMENT + i
		PixelUi.panel(ci, r, age, active)
		if PortraitOrnaments.valid(ornaments[i]):
			PortraitOrnaments.draw_centered(ci, r, ornaments[i], PortraitOrnaments.TILE, focus_set, age)
		else:
			PixelFont.draw_centered(ci, r, Lang.t(NO_ORNAMENT_TILE), Palette.INK if active else Palette.WOOD[3])
		if ornaments[i] == shown_ornament():
			_mark(ci, Vector2(floorf(r.get_center().x - MARK / 2.0), r.position.y + 2))
	if ornament_pages() > 1:
		_more_tile(ci, ornament_tile_rect(area, ORNAMENT_ROW - 1), age, pressed == Target.MORE_ORNAMENTS)
	draw_card_crest(ci, card_crest_rect(area), ruler, focus_set, focus_ornament, focus_variant, age)
	var detail := detail_rect(area)
	var y := detail.position.y
	var lines := detail_lines()
	for j in lines.size():
		for part in PixelFont.wrap(lines[j], int(detail.size.x), DETAIL_LINES[j]):
			PixelFont.draw_text(ci, Vector2(detail.position.x, y), part, Palette.INK if j == 0 else Palette.WOOD[3])
			y += LINE_H
	var status := status_line()
	var room := int((detail.end.y - y) / LINE_H)
	if not status.is_empty() and room > 0:
		for part in PixelFont.wrap(status, int(detail.size.x), mini(2, room)):
			PixelFont.draw_text(ci, Vector2(detail.position.x, y), part, Palette.ACCENT)
			y += LINE_H


## Kafelek ze strzałką na następną stronę rzędu.
static func _more_tile(ci: CanvasItem, r: Rect2, age: int, is_pressed: bool) -> void:
	PixelUi.panel(ci, r, age, is_pressed)
	PixelUi.arrow(ci, r, Vector2i.RIGHT, Palette.INK)


static func _mark(ci: CanvasItem, at: Vector2) -> void:
	var m := Rect2(at, Vector2(MARK, MARK))
	ci.draw_rect(m, Palette.SHADOW)
	ci.draw_rect(m.grow(-1), Palette.VALID)
