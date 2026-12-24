class_name RulerTitles
extends RefCounted
## Zakładka „Tytuły” na ekranie „Wygląd władcy” (#1292, #1294, ADR 0208): wybór tytułu gracza z kolekcji (stan
## Skarbca). Po lewej podgląd: tarcza władcy jak w okienku władcy, a pod nią tytuł złotą linią (niezdobyty: warunek).
## Po prawej lista wierszy (PlayerTitles.rows): „Bez tytułu”, posiadane i szare niezdobyte ligowe z odznaką ligi.
## Tytuły specjalne widać dopiero po nadaniu. Gdy wierszy jest więcej niż ROWS, lista ma strony: ostatni wiersz
## ze strzałką przełącza na następną (po ostatniej wraca do pierwszej).
## Jasny wiersz to podgląd, zielony znak to wybór na serwerze. Dotknięcie posiadanego wiersza online wysyła wybór
## od razu (jedno żądanie, TreasuryNet.player_title_request) i do odpowiedzi blokuje listę; offline zmienia tylko
## podgląd. Niezdobyty wiersz pokazuje tylko warunek w podglądzie. Właściciel daje prostokąt treści (RulerLook.AREA).

enum Target { NONE = -1, ROW = 0, MORE = 99 }

const NONE_NAME := "Bez tytułu"
const ROW_H := 12
const ROW_GAP := 1
## Ile wierszy mieści lista w wysokości treści.
const ROWS := int((RulerLook.AREA.y + ROW_GAP) / (ROW_H + ROW_GAP))
## Wcięcie tekstu w wierszu.
const ROW_PAD := 4
const LINE_H := PixelFont.LINE

var state: TreasuryNet.State = null
## Władca, którego portret widać w podglądzie.
var ruler := Rulers.DEFAULT
var online := false
## Wybór w drodze: wiersze nie reagują.
var busy := false
## Błąd ostatniego wyboru; pusty: brak.
var notice := ""
## Podgląd: tytuł (-1 bez).
var focus := PlayerTitles.NONE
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
	page = 0
	var items := rows()
	if pages() > 1:
		for i in items.size():
			if items[i].x == focus:
				@warning_ignore("integer_division")
				page = i / (ROWS - 1)


## Tytuł na pokazie (-1: bez), tylko taki, który klient zna.
func shown() -> int:
	var t := state.shown_player_title() if state != null else PlayerTitles.NONE
	return t if PlayerTitles.valid(t) else PlayerTitles.NONE


## Wiersze listy: [id, posiadany] (PlayerTitles.rows); pusto bez stanu.
func rows() -> Array[Vector2i]:
	if state == null:
		return []
	return PlayerTitles.rows(state.player_titles)


func pages() -> int:
	return RulerLook.pages_for(rows().size(), ROWS)


## Wiersze na bieżącej stronie (wszystkie, gdy lista ma jedną stronę).
func page_rows() -> Array[Vector2i]:
	var items := rows()
	if pages() == 1:
		return items
	return items.slice(page * (ROWS - 1), (page + 1) * (ROWS - 1))


func owns(id: int) -> bool:
	return id == PlayerTitles.NONE or (state != null and state.player_titles.has(id))


## Linie podglądu pod tarczą: [tekst, kolor]. Posiadany tytuł złotą linią, niezdobyty szary z warunkiem, bez tytułu
## nic. Błąd wyboru albo brak gońca zastępuje podgląd.
func preview_lines() -> Array[Array]:
	if not notice.is_empty():
		return [[notice, Palette.ACCENT]]
	if not online and state != null:
		return [[Lang.t(TreasuryPanel.OFFLINE_TEXT), Palette.ACCENT]]
	if focus == PlayerTitles.NONE:
		return []
	if owns(focus):
		return [[PlayerTitles.title_name(focus), Palette.GOLD[1]]]
	return [[PlayerTitles.title_name(focus), Palette.WOOD[3]], [PlayerTitles.condition(focus), Palette.WOOD[3]]]


## Dotknięcie celu `t`: podgląd wiersza, a online i gdy to zmiana posiadanego tytułu, treść żądania wyboru (pusta:
## bez żądania). Strzałka tylko zmienia stronę.
func tap(t: int) -> Dictionary:
	if t == Target.MORE:
		page = (page + 1) % pages()
		return {}
	if busy or t < Target.ROW:
		return {}
	var items := page_rows()
	if t - Target.ROW >= items.size():
		return {}
	focus = items[t - Target.ROW].x
	notice = ""
	if not owns(focus) or focus == shown() or not online:
		return {}
	busy = true
	return TreasuryNet.player_title_request(focus)


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func row_rect(area: Rect2, i: int) -> Rect2:
	var x := RulerLook.column_x(area)
	return Rect2(x, area.position.y + i * (ROW_H + ROW_GAP), area.end.x - x, ROW_H)


## Podgląd tytułu: w lewej kolumnie, pod tarczą i ozdobą.
static func preview_rect(area: Rect2) -> Rect2:
	var top := RulerLook.ruler_crest_rect(area).end.y + PortraitOrnaments.LARGE_DROP + 2
	return Rect2(area.position.x, top, PortraitOrnaments.LARGE.x, area.end.y - top)


func target_at(p: Vector2, area: Rect2) -> int:
	for i in page_rows().size():
		if row_rect(area, i).has_point(p):
			return Target.ROW + i
	if pages() > 1 and row_rect(area, ROWS - 1).has_point(p):
		return Target.MORE
	return Target.NONE


# --- Rysowanie ---------------------------------------------------------------------------------

## Komponent w prostokącie `area`; `pressed` to cel pod palcem (Target); `set_id` i `ornament` to wygląd tarczy.
func draw(ci: CanvasItem, area: Rect2, pressed: int, set_id: int, ornament: int) -> void:
	var age := PixelUi.theme_age
	RulerLook.draw_ruler_crest(ci, RulerLook.ruler_crest_rect(area), ruler, set_id, ornament,
			state.portrait_variant if state != null else 0, age)
	if state == null:
		var wait := TreasuryPanel.LOADING_TEXT if online else TreasuryPanel.NO_DATA_TEXT
		PixelFont.draw_centered(ci, RulerLook.column_rect(area), Lang.t(wait), Palette.WOOD[3])
		return
	var preview := preview_rect(area)
	var y := preview.position.y
	for entry: Array in preview_lines():
		for part in PixelFont.wrap(str(entry[0]), int(preview.size.x), 2):
			if y + LINE_H > preview.end.y + 1:
				break
			PixelFont.draw_centered(ci, Rect2(preview.position.x, y, preview.size.x, LINE_H), part, entry[1] as Color)
			y += LINE_H
	var items := page_rows()
	for i in items.size():
		_row(ci, row_rect(area, i), items[i], age, items[i].x == focus or pressed == Target.ROW + i)
	if pages() > 1:
		var r := row_rect(area, ROWS - 1)
		PixelUi.panel(ci, r, age, pressed == Target.MORE)
		PixelUi.arrow(ci, r, Vector2i.RIGHT, Palette.INK)


func _row(ci: CanvasItem, r: Rect2, item: Vector2i, age: int, active: bool) -> void:
	var id := item.x
	var owned := item.y == 1
	if owned:
		PixelUi.panel(ci, r, age, active)
	else:
		ci.draw_rect(r, Palette.INK if active else Palette.SHADOW)
		ci.draw_rect(r.grow(-1), PixelUi.frame_ramp(age)[0])
	var right := r.end.x - ROW_PAD
	if PlayerTitles.is_league(id):
		var badge := Vector2(right - PixelIcons.LEAGUE_BADGE_SIZE.x, r.position.y + 2)
		PixelIcons.draw_league_badge(ci, badge, id)
		right = badge.x - 2
	if id == shown() and owned:
		right -= RulerLook.MARK
		var m := Rect2(right, r.position.y + (ROW_H - RulerLook.MARK) / 2.0, RulerLook.MARK, RulerLook.MARK)
		ci.draw_rect(m, Palette.SHADOW)
		ci.draw_rect(m.grow(-1), Palette.VALID)
		right -= 2
	var label := Lang.t(NONE_NAME) if id == PlayerTitles.NONE else PlayerTitles.title_name(id)
	var col := Palette.INK if owned else Palette.WOOD[3]
	var x := r.position.x + ROW_PAD
	PixelFont.draw_text(ci, Vector2(x, r.position.y + 2), PixelFont._fit(label, int(right - x)), col)
