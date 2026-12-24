class_name RulerFlags
extends RefCounted
## Zakładka „Flaga” na ekranie „Wygląd władcy” (#1069, ADR 0241): wybór flagi zamku z kolekcji (stan Skarbca). Po lewej
## podgląd flagi z nazwą, po prawej kafelki: „Bez” i posiadane flagi, które klient umie narysować. Gdy nie mieszczą się
## na stronie, ostatni kafelek ze strzałką przełącza na następną (jak RulerLook). Jasny kafelek to podgląd, zielony znak
## to wybór na serwerze. Dotknięcie online wysyła wybór od razu (TreasuryNet.castle_flag_request) i do odpowiedzi
## blokuje kafelki; offline zmienia tylko podgląd. Właściciel daje prostokąt treści (RulerLook.AREA).

enum Target { NONE = -1, TILE = 0, MORE = 99 }

const NONE_NAME := "Bez flagi"
const EMPTY_LINES: Array[String] = [
	"Nie masz jeszcze flagi zamku.",
	"Flagi kupisz w Targu, w zakładce Dekoracje. Flaga stoi na Dworze i widzą ją inni gracze.",
]
const TILE := DecorShop.TILES[2]
const GAP := 2
const ZOOM := 3

var state: TreasuryNet.State = null
var online := false
## Wybór w drodze: kafelki nie reagują.
var busy := false
## Błąd ostatniego wyboru; pusty: brak.
var notice := ""
## Podgląd: flaga (-1 bez).
var focus := CastleFlags.NONE
var page := 0


func open(s: TreasuryNet.State, is_online: bool) -> void:
	state = s
	online = is_online
	busy = false
	notice = ""
	reset_focus()


## Nowy stan z serwera albo błąd (`error`; stan null zostawia poprzedni), jak RulerLook.set_state.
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
	focus = shown()
	page = RulerLook.page_of(items(), focus, per_page())


## Flaga na pokazie (-1: bez), tylko taka, którą klient umie narysować.
func shown() -> int:
	var f := state.shown_castle_flag() if state != null else CastleFlags.NONE
	return f if CastleFlags.valid(f) else CastleFlags.NONE


## Kafelki: bez flagi (-1) i posiadane; pusto bez kolekcji.
func items() -> Array[int]:
	var out: Array[int] = []
	if state == null:
		return out
	for f in state.castle_flags:
		if CastleFlags.valid(f):
			out.append(f)
	if not out.is_empty():
		out.push_front(CastleFlags.NONE)
	return out


static func cols() -> int:
	return int((RulerLook.AREA.x - RulerLook.COLUMN + GAP) / (TILE.x + GAP))


static func per_page() -> int:
	return cols() * int((RulerLook.AREA.y + GAP) / (TILE.y + GAP))


func pages() -> int:
	return RulerLook.pages_for(items().size(), per_page())


func page_items() -> Array[int]:
	if pages() == 1:
		return items()
	return items().slice(page * (per_page() - 1), (page + 1) * (per_page() - 1))


## Dotknięcie celu `t`: podgląd kafelka, a online i gdy to zmiana, treść żądania wyboru (pusta: bez żądania).
func tap(t: int) -> Dictionary:
	if t == Target.MORE:
		page = (page + 1) % pages()
		return {}
	var list := page_items()
	if busy or t < Target.TILE or t >= list.size():
		return {}
	focus = list[t]
	notice = ""
	if focus == shown() or not online:
		return {}
	busy = true
	return TreasuryNet.castle_flag_request(focus)


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func tile_rect(area: Rect2, i: int) -> Rect2:
	@warning_ignore("integer_division")
	var cell := Vector2(i % cols(), i / cols())
	return Rect2(Vector2(RulerLook.column_x(area), area.position.y) + cell * (TILE + Vector2(GAP, GAP)), TILE)


static func preview_rect(area: Rect2) -> Rect2:
	var size := Vector2(CastleFlags.SIZE * ZOOM)
	return Rect2(area.position + Vector2(floorf((PortraitOrnaments.LARGE.x - size.x) / 2.0), 4), size)


## Nazwa flagi albo komunikat pod podglądem.
static func text_rect(area: Rect2) -> Rect2:
	var top := preview_rect(area).end.y + 4
	return Rect2(area.position.x, top, PortraitOrnaments.LARGE.x, area.end.y - top)


func target_at(p: Vector2, area: Rect2) -> int:
	for i in page_items().size():
		if tile_rect(area, i).has_point(p):
			return Target.TILE + i
	if pages() > 1 and tile_rect(area, per_page() - 1).has_point(p):
		return Target.MORE
	return Target.NONE


# --- Rysowanie ---------------------------------------------------------------------------------

func _caption() -> String:
	if not notice.is_empty():
		return notice
	if not online:
		return Lang.t(TreasuryPanel.OFFLINE_TEXT)
	return Lang.t(CastleFlags.name_of(focus)) if CastleFlags.valid(focus) else Lang.t(NONE_NAME)


## Komponent w prostokącie `area`; `pressed` to cel pod palcem (Target).
func draw(ci: CanvasItem, area: Rect2, pressed: int) -> void:
	var age := PixelUi.theme_age
	if state == null:
		PixelFont.draw_centered(ci, area, Lang.t(TreasuryPanel.LOADING_TEXT if online else TreasuryPanel.NO_DATA_TEXT),
				Palette.WOOD[3])
		return
	var list := page_items()
	if list.is_empty():
		var y := area.position.y
		for line in EMPTY_LINES:
			for part in PixelFont.wrap(Lang.t(line), int(area.size.x)):
				PixelFont.draw_text(ci, Vector2(area.position.x, y), part, Palette.WOOD[3])
				y += PixelFont.LINE
			y += 2
		return
	if CastleFlags.valid(focus):
		ci.draw_texture_rect(CastleFlags.texture(focus), preview_rect(area), false)
	var box := text_rect(area)
	var y := box.position.y
	var col := Palette.INK if notice.is_empty() and online else Palette.ACCENT
	for part in PixelFont.wrap(_caption(), int(box.size.x), int(box.size.y / PixelFont.LINE)):
		PixelFont.draw_centered(ci, Rect2(box.position.x, y, box.size.x, PixelFont.LINE), part, col)
		y += PixelFont.LINE
	for i in list.size():
		var r := tile_rect(area, i)
		var active := list[i] == focus or pressed == Target.TILE + i
		PixelUi.panel(ci, r, age, active)
		if CastleFlags.valid(list[i]):
			ci.draw_texture(CastleFlags.texture(list[i]), (r.get_center() - Vector2(CastleFlags.SIZE) / 2.0).floor())
		else:
			PixelFont.draw_centered(ci, r, Lang.t(RulerLook.NO_ORNAMENT_TILE), Palette.INK if active else Palette.WOOD[3])
		if list[i] == shown():
			RulerLook._mark(ci, r.end - Vector2(RulerLook.MARK + 2, RulerLook.MARK + 2))
	if pages() > 1:
		RulerLook._more_tile(ci, tile_rect(area, per_page() - 1), age, pressed == Target.MORE)
