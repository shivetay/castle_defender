class_name TreasuryPanel
extends Node2D
## Skarbiec (#832) z okienka władcy: posiadane nagrody sezonowe na zakładkach Herby, Odznaki, Jednostki, Trofea,
## Władcy i Portret (ekran na całą mapę jak Ranking: wstęga przy lewym rogu panelu, zakładki po prawej). Kafelki
## pokazują tylko to, co gracz ma; dotknięty kafelek jest jasny, a ten na pokazie ma zielony znak. Pod listwą nazwa
## i opis dotkniętej nagrody, na dole podgląd „Inni widzą” (herb, odznaka, nick, tytuł z pokazu serwera) i przycisk:
## Wybierz albo Wybrany (herb, odznaka, proporzec, zestaw portretu), Ukryj albo Pokaż (tytuł), Postaw albo
## Na zamku (trofeum). Portret (#60, ADR 0157): wygląd bez zestawu i posiadane zestawy ligowe na tarczy z ramką.
## Władców i generałów tylko się ogląda. Zmianę zapisuje serwer (Edge Function `showcase`); offline kolekcja jest
## widoczna z pliku, a zmiana zablokowana. Trofeum stawia się przez zwykły tryb budowy (ADR 0109).

signal closed
## Wybór do wysłania (treść z TreasuryNet.*_request).
signal pick_requested(body: Dictionary)
## Postaw trofeum (#822): jak w panelu budowy.
signal trophy_requested(season: int, league: int, place: int)

enum Tab { CRESTS, BADGES, UNITS, TROPHIES, RULERS, PORTRAIT }
enum Target { NONE = -1, TAB = 0, TILE = 100, PREV = 200, NEXT = 201, ACTION = 202, CLOSE = 203 }

const TITLE := "Skarbiec"
const TAB_LABELS: Array[String] = ["Herby", "Odznaki", "Jednostki", "Trofea", "Władcy", "Portret"]
const CLOSE_LABEL := "Wróć"
const PICK_LABEL := "Wybierz"
const PICKED_LABEL := "Wybrany"
const HIDE_LABEL := "Ukryj"
const SHOW_LABEL := "Pokaż"
const PLACE_LABEL := "Postaw"
const PLACED_LABEL := "Na zamku"
const SHOWN_NOTE := " · przy nicku"
const OFFLINE_TEXT := "Zmiana wymaga gońca"
const LOADING_TEXT := "Wczytywanie skarbca..."
const NO_DATA_TEXT := "Skarbiec czeka na gońca"
const PREVIEW_LABEL := "Inni widzą:"
const RULER_NOTE := "Władcę wybierasz na starcie sezonu"
const GENERAL_NOTE := "Generałów wybierasz w Dworze"
## Zakładka Portret: nazwa i opis wyglądu bez zestawu, zestawu ligi i znak „na pokazie”.
const PLAIN_SET_NAME := "Bez zestawu"
const PLAIN_SET_TEXT := "Tarcza w barwach epoki%s"
const SET_NAME := "Zestaw ligi %s"
const SET_TEXT := "Tarcza i ramka portretu władcy%s"
const PORTRAIT_SHOWN_NOTE := " · na portrecie"
## Tarcza z portretem na kafelku władcy i zestawu: PortraitArt.SIZE i CREST_PAD px tarczy z każdej strony.
const RULER_CREST := Vector2(28, 33)
const CREST_PAD := Vector2(3, 3)
## Podgląd zestawu przy opisie (Ranking i HUD obok siebie): szerokość i wysokość.
const SET_PREVIEW := Vector2(RankingPanel.CREST_SIZE.x + 4 + PortraitArt.SIZE, RankingPanel.CREST_SIZE.y)
const EMPTY_TEXTS: Array[String] = [
	"Herb dostajesz po sezonie z minimum udziału.",
	"Odznakę ligi dostajesz po sezonie z minimum udziału.",
	"Jednostkę dziedzictwa dają najwyższe ligi sezonu.",
	"Trofeum dostajesz po sezonie z minimum udziału.",
	"",
	"Zestaw portretu dostajesz po sezonie z minimum udziału.",
]
## Komunikaty błędów zmiany (kod z Edge Function).
const ERROR_TEXTS := {
	"reward_not_owned": "Tej nagrody nie masz w kolekcji",
	SupabaseClient.NETWORK_ERROR: "Goniec nie dotarł do kancelarii",
}
const ERROR_TEXT := "Nie udało się zmienić wyboru"

## Układ jak Ranking (#673): panel od PANEL_TOP do rzędu przycisków, zakładki na jego górnej krawędzi.
const PANEL_TOP := Hud.BAR_H + 15
const TAB_H := 12
## Ciaśniej niż w Rankingu: sześć zakładek (z Portretem, #60) mieści się obok wstęgi w 320 px.
const TAB_PAD := 6
const TAB_GAP := 2
## Kafelki: TILE px, TILE_GAP między nimi, pierwszy rząd TILE_TOP px pod górną krawędzią panelu.
const TILE := Vector2(36, 40)
const TILE_GAP := 3
const TILE_TOP := PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 3
## Wnętrze treści: tyle px od ramki panelu.
const INSET := 4
## Strzałki stron przy rzędzie kafelków, gdy wszystkie się nie mieszczą.
const ARROW_W := 12
## Herb na kafelku.
const CREST_TILE := Vector2(20, 24)
## Znak „na pokazie” w prawym górnym rogu kafelka.
const MARK := 4
const LINE_H := PixelFont.LINE

var state: TreasuryNet.State = null
## Trofea (sezon, liga, miejsce) z TrophyNet i sezony trofeów już na zamku.
var trophies: Array[Vector3i] = []
var placed_seasons: Array[int] = []
## Władcy do pokazania (Kasztelan i odblokowani) i posiadani generałowie (Generals.Kind).
var rulers: Array[String] = [Rulers.DEFAULT]
var generals: Array[int] = []
## Władca gracza: portret na kafelkach zakładki Portret.
var ruler := Rulers.DEFAULT
var nickname := ""
var online := false
## Żądanie w drodze: przyciski zmiany nieaktywne.
var busy := false
## Komunikat pod opisem (błąd zmiany); pusty: brak.
var notice := ""
var tab: int = Tab.CRESTS
var focus := 0
var page := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET
var _pressed: int = Target.NONE


func open(s: TreasuryNet.State, is_online: bool) -> void:
	state = s
	online = is_online
	busy = false
	notice = ""
	tab = Tab.CRESTS
	visible = true
	_pressed = Target.NONE
	_focus_shown()
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Nowy stan z serwera albo błąd zmiany (`error`; stan null zostawia poprzedni).
func set_state(s: TreasuryNet.State, error: String) -> void:
	busy = false
	notice = ""
	if s != null:
		state = s
		online = true
	elif not error.is_empty():
		notice = str(Lang.t(str(ERROR_TEXTS.get(error, Lang.t(ERROR_TEXT)))))
		if error == SupabaseClient.NETWORK_ERROR:
			online = false
	queue_redraw()


# --- Dane zakładek (bez rysowania, testy) ------------------------------------------------------

## Liczba kafelków zakładki `t`: odznaki z tytułem na końcu, władcy z generałami.
func item_count(t: int) -> int:
	match t:
		Tab.CRESTS:
			return state.crests.size() if state != null else 0
		Tab.BADGES:
			return (state.badges.size() + (1 if state.title.x > 0 else 0)) if state != null else 0
		Tab.UNITS:
			return state.legacy.size() if state != null else 0
		Tab.TROPHIES:
			return trophies.size()
		Tab.RULERS:
			return rulers.size() + generals.size()
		Tab.PORTRAIT:
			return portrait_items().size()
	return 0


## Kafelki zakładki Portret: wygląd bez zestawu (-1) i posiadane zestawy, które klient umie narysować; pusto
## bez zestawów.
func portrait_items() -> Array[int]:
	var out: Array[int] = []
	if state == null:
		return out
	for s in state.portrait_sets:
		if PortraitSets.valid(s):
			out.append(s)
	if not out.is_empty():
		out.push_front(PortraitSets.NONE)
	return out


## Własny zestaw portretu na pokazie (-1: bez), do portretów władców w Skarbcu.
func shown_set() -> int:
	return state.shown_portrait() if state != null else PortraitSets.NONE


## Czy kafelek `i` zakładki Odznaki to tytuł (za odznakami).
func is_title(i: int) -> bool:
	return state != null and state.title.x > 0 and i == state.badges.size()


## Czy kafelek `i` zakładki `t` jest teraz na pokazie (zielony znak).
func is_shown(t: int, i: int) -> bool:
	if state == null:
		return false
	match t:
		Tab.CRESTS:
			return i == state.shown_crest()
		Tab.BADGES:
			return not state.title_hidden if is_title(i) else i == state.shown_badge()
		Tab.UNITS:
			return i < state.legacy.size() and i == state.shown_legacy(state.legacy[i].y)
		Tab.PORTRAIT:
			var items := portrait_items()
			return i < items.size() and items[i] == shown_set()
	return false


## Podpis pod kafelkiem: sezon („S2”), „Tytuł”; władcy i generałowie bez podpisu.
func caption(t: int, i: int) -> String:
	match t:
		Tab.CRESTS:
			return "S%d" % state.crests[i].x
		Tab.BADGES:
			return Lang.t("Tytuł") if is_title(i) else "S%d" % state.badges[i].season
		Tab.UNITS:
			return "S%d" % state.legacy[i].x
		Tab.TROPHIES:
			return "S%d" % trophies[i].x
	return ""


## Nazwa i opis kafelka `i` zakładki `t`: [nazwa, opis].
func detail(t: int, i: int) -> PackedStringArray:
	if i < 0 or i >= item_count(t):
		return PackedStringArray()
	var shown := Lang.t(SHOWN_NOTE) if is_shown(t, i) else ""
	match t:
		Tab.CRESTS:
			var c := state.crests[i]
			return PackedStringArray([_upper_first(Lang.t(SeasonLadder.CRESTS[c.y])),
				Lang.t("Liga %s, Sezon %d%s") % [Lang.t(SeasonLadder.NAMES[c.y]), c.x, shown]])
		Tab.BADGES:
			if is_title(i):
				return PackedStringArray([title_word(state.title.y, true),
					Lang.t("Z Sezonu %d, do końca następnego%s") % [state.title.x, shown]])
			var b := state.badges[i]
			match b.kind:
				TreasuryNet.BadgeKind.LEAGUE:
					return PackedStringArray([Lang.t("Odznaka ligi %s") % Lang.t(SeasonLadder.NAMES_GEN[b.league]),
						Lang.t("Sezon %d%s") % [b.season, shown]])
				TreasuryNet.BadgeKind.PIONEER:
					return PackedStringArray([Lang.t("Odznaka Pionier"), Lang.t("Za Sezon %d%s") % [b.season, shown]])
			return PackedStringArray([Lang.t("Odznaka top 10 PvE"), Lang.t("%s, Sezon %d%s") % [TargetSearch.age_label(b.age),
				b.season, shown]])
		Tab.UNITS:
			var v := state.legacy[i]
			return PackedStringArray([Lang.t("%s, proporzec ligi %s") % [UnitTypes.unit_name(v.y), Lang.t(SeasonLadder.NAMES_GEN[v.z])],
				Lang.t("Sezon %d · Kwatera weteranów%s") % [v.x, shown]])
		Tab.TROPHIES:
			var tr := trophies[i]
			var where := Lang.t(BuildPanel.TROPHY_PLACED) if placed_seasons.has(tr.x) else Lang.t(BuildPanel.TROPHY_OWNED)
			var place := TrophyNet.place_name(tr.z)
			return PackedStringArray([TrophyNet.title(tr.x, tr.z), Lang.t("Liga %s%s · %s") % [TrophyNet.league_name(tr.y),
				", " + place if not place.is_empty() else "", where]])
		Tab.RULERS:
			if i < rulers.size():
				return PackedStringArray([Rulers.ruler_name(rulers[i]), Lang.t(RULER_NOTE)])
			return PackedStringArray([Lang.t(Generals.NAMES[generals[i - rulers.size()]]), Lang.t(GENERAL_NOTE)])
		Tab.PORTRAIT:
			var set_id := portrait_items()[i]
			var note := Lang.t(PORTRAIT_SHOWN_NOTE) if is_shown(t, i) else ""
			if set_id < 0:
				return PackedStringArray([Lang.t(PLAIN_SET_NAME), Lang.t(PLAIN_SET_TEXT) % note])
			return PackedStringArray([Lang.t(SET_NAME) % Lang.t(SeasonLadder.NAMES_GEN[set_id]), Lang.t(SET_TEXT) % note])
	return PackedStringArray()


static func _upper_first(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Tytuł z ligi: „Złoty” albo „Cesarski” (`full`: „Tytuł Złoty”).
static func title_word(league: int, full: bool = false) -> String:
	var word := Lang.t("Cesarski") if league >= SeasonState.TOP_LEAGUE else Lang.t("Złoty")
	return Lang.t("Tytuł %s") % word if full else word


## Przycisk dla kafelka `i` zakładki `t`: [napis, czy aktywny]; pusty napis: bez przycisku.
func action(t: int, i: int) -> Array:
	if i < 0 or i >= item_count(t) or t == Tab.RULERS:
		return ["", false]
	if t == Tab.TROPHIES:
		var placed := placed_seasons.has(trophies[i].x)
		return [Lang.t(PLACED_LABEL) if placed else Lang.t(PLACE_LABEL), not placed]
	var can := online and not busy
	if t == Tab.BADGES and is_title(i):
		return [Lang.t(SHOW_LABEL) if state.title_hidden else Lang.t(HIDE_LABEL), can]
	if is_shown(t, i):
		return [Lang.t(PICKED_LABEL), false]
	return [Lang.t(PICK_LABEL), can]


## Treść żądania dla przycisku kafelka `i` zakładki `t` (pusta: Postaw trofeum albo brak zmiany).
func request(t: int, i: int) -> Dictionary:
	match t:
		Tab.CRESTS:
			return TreasuryNet.crest_request(state.crests[i].x)
		Tab.BADGES:
			if is_title(i):
				return TreasuryNet.title_request(not state.title_hidden)
			return TreasuryNet.badge_request(state.badges[i].kind, state.badges[i].season)
		Tab.UNITS:
			return TreasuryNet.pennant_request(state.legacy[i].x)
		Tab.PORTRAIT:
			return TreasuryNet.portrait_request(portrait_items()[i])
	return {}


## Linia pod opisem: błąd zmiany, a offline (przy nagrodach do wyboru) informacja o połączeniu.
func status_line() -> String:
	if not notice.is_empty():
		return notice
	if not online and tab != Tab.TROPHIES and tab != Tab.RULERS and item_count(tab) > 0:
		return Lang.t(OFFLINE_TEXT)
	return ""


func _focus_shown() -> void:
	focus = 0
	for i in item_count(tab):
		if is_shown(tab, i):
			focus = i
			break
	page = focus / per_page(content_left, content_right, item_count(tab))


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left, PANEL_TOP, right - left, Hud.row_y(view) - 3 - PANEL_TOP)


## Zakładki na górnej krawędzi panelu, wyrównane do jego prawego rogu (jak Ranking).
static func tab_rect(k: int, right: float) -> Rect2:
	var x := right - PixelUi.PANEL_BORDER
	for i in range(TAB_LABELS.size() - 1, k - 1, -1):
		x -= PixelFont.text_width(Lang.t(TAB_LABELS[i])) + TAB_PAD + (TAB_GAP if i < TAB_LABELS.size() - 1 else 0)
	return Rect2(x, PANEL_TOP - TAB_H, PixelFont.text_width(Lang.t(TAB_LABELS[k])) + TAB_PAD, TAB_H)


## Wnętrze treści panelu.
static func inner_rect(view: Vector2, left: float, right: float) -> Rect2:
	return panel_rect(view, left, right).grow(-PixelUi.PANEL_BORDER - INSET)


## Ile kafelków mieści się w rzędzie (bez strzałek, a gdy `count` się nie mieści, ze strzałkami).
static func per_page(left: float, right: float, count: int) -> int:
	var w := right - left - 2 * (PixelUi.PANEL_BORDER + INSET) + TILE_GAP
	var all := int(w / (TILE.x + TILE_GAP))
	if count <= all:
		return maxi(1, all)
	return maxi(1, int((w - 2 * (ARROW_W + TILE_GAP)) / (TILE.x + TILE_GAP)))


## Czy rząd ma strzałki stron.
static func has_arrows(left: float, right: float, count: int) -> bool:
	return count > per_page(left, right, count)


## Kafelek `slot` (0..per_page-1) na bieżącej stronie.
static func tile_rect(view: Vector2, left: float, right: float, count: int, slot: int) -> Rect2:
	var inner := inner_rect(view, left, right)
	var x := inner.position.x + (ARROW_W + TILE_GAP if has_arrows(left, right, count) else 0)
	return Rect2(x + slot * (TILE.x + TILE_GAP), PANEL_TOP + TILE_TOP, TILE.x, TILE.y)


static func prev_rect(view: Vector2, left: float, right: float) -> Rect2:
	var inner := inner_rect(view, left, right)
	return Rect2(inner.position.x, PANEL_TOP + TILE_TOP, ARROW_W, TILE.y)


static func next_rect(view: Vector2, left: float, right: float, count: int) -> Rect2:
	var last := tile_rect(view, left, right, count, per_page(left, right, count) - 1)
	return Rect2(last.end.x + TILE_GAP, PANEL_TOP + TILE_TOP, ARROW_W, TILE.y)


## Listwa pod kafelkami i pierwsza linia opisu.
static func rule_y() -> float:
	return PANEL_TOP + TILE_TOP + TILE.y + 4


static func detail_top() -> float:
	return rule_y() + 2 + 3


## Linia podglądu „Inni widzą” na dole panelu.
static func preview_rect(view: Vector2, left: float, right: float) -> Rect2:
	var inner := inner_rect(view, left, right)
	return Rect2(inner.position.x, inner.end.y - ShowcaseLine.CREST.y, inner.size.x, ShowcaseLine.CREST.y)


static func action_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


func target_at(p: Vector2, view: Vector2) -> int:
	for k in TAB_LABELS.size():
		if tab_rect(k, content_right).has_point(p):
			return Target.TAB + k
	if close_rect(view, content_right).has_point(p):
		return Target.CLOSE
	var count := item_count(tab)
	if not (action(tab, focus)[0] as String).is_empty() and action_rect(view, content_right).has_point(p):
		return Target.ACTION
	if has_arrows(content_left, content_right, count):
		if prev_rect(view, content_left, content_right).has_point(p):
			return Target.PREV
		if next_rect(view, content_left, content_right, count).has_point(p):
			return Target.NEXT
	var n := per_page(content_left, content_right, count)
	for slot in n:
		var i := page * n + slot
		if i < count and tile_rect(view, content_left, content_right, count, slot).has_point(p):
			return Target.TILE + i
	return Target.NONE


func activate(t: int) -> void:
	var count := item_count(tab)
	var n := per_page(content_left, content_right, count)
	if t == Target.CLOSE:
		close()
	elif t >= Target.TAB and t < Target.TAB + TAB_LABELS.size():
		tab = t - Target.TAB
		notice = ""
		_focus_shown()
	elif t == Target.PREV:
		page = maxi(0, page - 1)
	elif t == Target.NEXT:
		page = mini((count - 1) / n, page + 1)
	elif t >= Target.TILE and t < Target.PREV:
		focus = t - Target.TILE
		notice = ""
	elif t == Target.ACTION:
		var a := action(tab, focus)
		if not (a[1] as bool):
			return
		if tab == Tab.TROPHIES:
			var tr := trophies[focus]
			visible = false
			trophy_requested.emit(tr.x, tr.y, tr.z)
			return
		busy = true
		notice = ""
		pick_requested.emit(request(tab, focus))
	queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if bounds.x != content_left or bounds.y != content_right:
		content_left = bounds.x
		content_right = bounds.y
		queue_redraw()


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


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, ta)
	for k in TAB_LABELS.size():
		PixelUi.tab(self, tab_rect(k, content_right), Lang.t(TAB_LABELS[k]), ta, k == tab, _pressed == Target.TAB + k)
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta)
	var inner := inner_rect(view, content_left, content_right)
	var count := item_count(tab)
	if state == null and tab != Tab.TROPHIES and tab != Tab.RULERS:
		PixelFont.draw_centered(self, inner, Lang.t(LOADING_TEXT) if online else Lang.t(NO_DATA_TEXT), Palette.WOOD[3])
	elif count == 0:
		PixelFont.draw_centered(self, inner, Lang.t(EMPTY_TEXTS[tab]), Palette.WOOD[3])
	else:
		_draw_tiles(view, count)
		PixelUi.divider_line(self, inner.position.x, inner.end.x, rule_y())
		var lines := detail(tab, focus)
		var y := detail_top()
		var text_w := int(inner.size.x)
		if tab == Tab.PORTRAIT:
			text_w -= int(SET_PREVIEW.x) + 4
			_draw_set_preview(Vector2(inner.end.x - SET_PREVIEW.x, y), portrait_items()[focus])
		for j in lines.size():
			PixelFont.draw_text(self, Vector2(inner.position.x, y), PixelFont._fit(lines[j], text_w),
					Palette.INK if j == 0 else Palette.WOOD[3])
			y += LINE_H
		var status := status_line()
		if not status.is_empty():
			PixelFont.draw_text(self, Vector2(inner.position.x, y), PixelFont._fit(status, text_w),
					Palette.ACCENT)
	if state != null:
		_draw_preview(preview_rect(view, content_left, content_right))
	var a := action(tab, focus)
	if not (a[0] as String).is_empty():
		var r := action_rect(view, content_right)
		if a[1] as bool:
			PixelUi.accent_button(self, r, a[0] as String, ta, _pressed == Target.ACTION)
		else:
			PixelUi.framed_button(self, r, a[0] as String, ta, false, true)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)


func _draw_tiles(view: Vector2, count: int) -> void:
	var ta := PixelUi.theme_age
	var n := per_page(content_left, content_right, count)
	if has_arrows(content_left, content_right, count):
		PixelUi.framed_arrow_button(self, prev_rect(view, content_left, content_right), Vector2i.LEFT, ta,
				_pressed == Target.PREV)
		PixelUi.framed_arrow_button(self, next_rect(view, content_left, content_right, count), Vector2i.RIGHT, ta,
				_pressed == Target.NEXT)
	for slot in n:
		var i := page * n + slot
		if i >= count:
			break
		var r := tile_rect(view, content_left, content_right, count, slot)
		PixelUi.panel(self, r, ta, i == focus)
		_draw_item(r, i)
		var cap := caption(tab, i)
		if not cap.is_empty():
			PixelFont.draw_centered(self, Rect2(r.position.x, r.end.y - LINE_H - 2, r.size.x, LINE_H), cap,
					Palette.INK if i == focus else Palette.WOOD[3])
		if is_shown(tab, i):
			var m := Rect2(r.end.x - MARK - 3, r.position.y + 3, MARK, MARK)
			draw_rect(m, Palette.SHADOW)
			draw_rect(m.grow(-1), Palette.VALID)


## Obrazek kafelka `i` w ramce `r`.
func _draw_item(r: Rect2, i: int) -> void:
	var top := r.position + Vector2(floorf((r.size.x - CREST_TILE.x) / 2.0), 4)
	match tab:
		Tab.CRESTS:
			var c := state.crests[i]
			PixelUi.season_crest(self, Rect2(top, CREST_TILE), c.y, c.x, PixelUi.theme_age)
		Tab.BADGES:
			if is_title(i):
				var word := title_word(state.title.y)
				PixelFont.draw_centered(self, Rect2(r.position.x, r.position.y + 10, r.size.x, LINE_H), word,
						Palette.LEAGUES[state.title.y], true)
			else:
				var b := state.badges[i]
				var at := (r.position + Vector2((r.size.x - PixelIcons.LEAGUE_BADGE_SIZE.x) / 2.0, 10)).floor()
				PixelIcons.draw_badge(self, at, b.kind, b.league)
		Tab.UNITS:
			var v := state.legacy[i]
			_draw_pennant(r.position + Vector2(floorf(r.size.x / 2.0) - 4, 5), v.z)
			PixelIcons.draw_unit(self, r.position + Vector2(floorf(r.size.x / 2.0) - 2, 21), v.y)
		Tab.TROPHIES:
			var tr := trophies[i]
			var tex := BuildPanel.trophy_texture(tr.y, tr.z)
			var size := tex.get_size()
			draw_texture(tex, (r.position + Vector2((r.size.x - size.x) / 2.0, r.size.y - LINE_H - 3 - size.y)).floor())
		Tab.RULERS:
			var crest := Rect2(r.position + Vector2(floorf((r.size.x - RULER_CREST.x) / 2.0), 3), RULER_CREST)
			if i < rulers.size():
				_draw_ruler(crest, rulers[i], shown_set())
			else:
				PixelUi.crest(self, crest, PixelUi.theme_age)
				draw_texture(PortraitArt.general_texture(generals[i - rulers.size()]), crest.position + CREST_PAD)
		Tab.PORTRAIT:
			var crest := Rect2(r.position + Vector2(floorf((r.size.x - RULER_CREST.x) / 2.0), 3), RULER_CREST)
			_draw_ruler(crest, ruler, portrait_items()[i])


## Podgląd zestawu `set_id` przy opisie: tarcza z portretem jak w Rankingu i sam portret z ramką jak na HUD-zie.
func _draw_set_preview(at: Vector2, set_id: int) -> void:
	PortraitSets.draw_shield(self, Rect2(at, RankingPanel.CREST_SIZE), set_id, PixelUi.theme_age)
	draw_texture(PortraitSets.portrait_texture(ruler, set_id), at + Vector2(1, 0))
	draw_texture(PortraitSets.portrait_texture(ruler, set_id), at + Vector2(SET_PREVIEW.x - PortraitArt.SIZE, 1))


## Portret władcy `ruler` na tarczy `crest` w zestawie `set_id` (PortraitSets; -1 bez zestawu).
func _draw_ruler(crest: Rect2, ruler: String, set_id: int) -> void:
	PortraitSets.draw_shield(self, crest, set_id, PixelUi.theme_age)
	draw_texture(PortraitSets.portrait_texture(ruler, set_id), crest.position + CREST_PAD)


## Proporzec jednostki dziedzictwa w kolorze ligi `league` (jak na Donżonie, BuildingArt.draw_veteran_banner):
## drzewce 1×14 i płat 8×6 zwężający się w prawo.
func _draw_pennant(at: Vector2, league: int) -> void:
	draw_rect(Rect2(at, Vector2(1, 14)), Palette.WOOD[0])
	for y in 6:
		var w := 8 - absi(y * 2 - 5) / 2 * 2
		draw_rect(Rect2(at.x + 1, at.y + y, w, 1), Palette.LEAGUE_SHADES[league] if y >= 3 else Palette.LEAGUES[league])


## Podgląd „Inni widzą”: nick z nagrodami z pokazu serwera, tak jak w Rankingu i na karcie celu (ShowcaseLine).
func _draw_preview(r: Rect2) -> void:
	PixelFont.draw_text(self, Vector2(r.position.x, r.position.y + ShowcaseLine.CREST_RISE), Lang.t(PREVIEW_LABEL),
			Palette.WOOD[3])
	var x := r.position.x + PixelFont.text_width(Lang.t(PREVIEW_LABEL)) + 4
	ShowcaseLine.draw(self, Vector2(x, r.position.y + ShowcaseLine.CREST_RISE), Showcase.parse(state.showcase), nickname,
			int(r.end.x - x), Palette.INK)
