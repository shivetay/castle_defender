class_name ShopPanel
extends Node2D
## Sklep w Targu (#408) na przyciemnionym zamku, w ramkach epoki (#673): „Targ” na wstędze u góry, grupy ofert
## jedna pod drugą, każda jako rząd do 3 kart w ramce epoki z nazwą grupy na wstędze (nazwa oferty, ikona
## surowca, ilość i Odbierz jako główny przycisk w kolorze proporców). Po odbiorze karta odlicza odnowienie („2 h 15 min”), a gdy według telefonu surowiec
## nie zmieści się w magazynie, przycisk jest wyszarzony z napisem „Magazyn pełny” (rozstrzyga i tak serwer).
## Pakiet (#577) ma w rogu ikonę wozu i ilości w jednym wierszu, a „Magazyn pełny”, gdy nie zmieści się choć jeden
## surowiec. Skrócenie budowy ma ikonę klepsydry, a bez zlecenia w toku przycisk „Brak budowy”.
## Reklamy z nagrodą (#33, ADR 0074) to grupy pod zwykłymi ofertami (AdNet, flaga `ads`): przycisk „Obejrzyj 2/6”
## z licznikiem doby, „Limit na dziś” po wyczerpaniu limitu oferty albo łącznego, a przy ×2 bez surowca z panelu
## admina trzy przyciski wyboru surowca. Nagrodę pokazuje dopiero wynik z serwera (`ad_done`).
## Sklep działa tylko online: bez sieci albo przy błędzie pokazuje „Brak połączenia”. Grupy przewija się
## przeciągnięciem palca, po całej grupie, więc rysunek zostaje w całych pikselach.
## Generał ze sklepu (#599) ma podwójną kartę: portret po prawej, imię z funkcją, premię i przycisk „Kup 150 Zł”; generał,
## który już służy, ma przygaszone „Służy”, a oferty z epoki wyższej niż zamek sklep nie pokazuje (ADR 0052).

signal closed
signal claim_requested(offer_id: int)
## Reklama dla oferty (#33); `resource` -1: surowiec z oferty albo bez surowca.
signal ad_requested(offer_id: int, resource: int)

## CHOICE + surowiec (0..2): wybór surowca ×2 na karcie reklamy.
enum Target { NONE = -1, CHOICE = 10, CLOSE = 100, CARD = 1000 }
enum CardState { READY, COOLDOWN, FULL, BUSY, NO_BUILD, LIMIT, OWNED }

const TITLE := "Targ"
const CLAIM_LABEL := "Odbierz"
const CLOSE_LABEL := "Zamknij"
const NO_BUILD_LABEL := "Brak budowy"
const LIMIT_LABEL := "Limit na dziś"
const BUY_LABEL := "Kup %d Zł"
const OWNED_LABEL := "Służy"
## Ikona Kolejki w PixelIcons.MENU (klepsydra) na karcie skrócenia budowy.
const HOURGLASS_ICON := 4
const LOADING := "Wczytywanie ofert..."
const EMPTY := "Brak ofert, zajrzyj później"
## Wstęga „Targ” u góry ekranu (górna krawędź) i początek listy (górna krawędź wstęgi pierwszej grupy).
const TITLE_Y := 2
const LIST_TOP := 15
## Rząd kart grupy: wstęga z nazwą wystaje PixelUi.RIBBON_RISE px nad karty, między grupami GROUP_GAP px.
const CARD_H := 38
const GROUP_GAP := 3
const GROUP_H := PixelUi.RIBBON_RISE + CARD_H + GROUP_GAP
const CARD_W := 94
const CARD_GAP := 4
## Treść karty: od ramki PixelUi.PANEL_BORDER i 1 px światła; nazwa pod wstęgą grupy, ilość pod nazwą.
const CARD_PAD := PixelUi.PANEL_BORDER + 1
const CARD_TEXT_W := CARD_W - 2 * CARD_PAD
const NAME_Y := 7
const AMOUNT_Y := 15
## Przycisk na karcie: 86×12 px, ponad minimum 12×12 z CLAUDE.md.
const BUTTON_H := 12
## Przycisk wyboru surowca ×2 (#33): trzy po 28 px z odstępem 1 px w szerokości przycisku karty.
const CHOICE_W := 28
const CLOSE_SIZE := Vector2(76, 14)
## Przeciągnięcie o tyle pikseli przewija o jedną grupę.
const DRAG_STEP := 22

var economy: Economy
## Generałowie zamku i jego epoka (#599): generał ze sklepu, który już służy, i oferty z wyższej epoki.
var generals: Generals
var castle_age := 0
## Kolejka budowy zamku: skrócenie budowy działa tylko przy zleceniu w toku.
var queue: BuildQueue
var groups: Array[ShopNet.Group] = []
## Oferty za reklamę (#33) pod zwykłymi; null: reklamy niewidoczne (flaga `ads`, brak wtyczki albo sieci).
var ads: AdNet.Catalog
## Karta ×2, na której gracz wybiera surowiec (0: żadna).
var choosing_offer := 0
var loading := false
var offline := false
## Linia pod listą: wynik ostatniego odbioru albo błąd.
var status := ""
## Oferta, której odbiór czeka na serwer (0: żadna).
var pending_offer := 0
## Pierwsza widoczna grupa.
var first := 0
var _pressed: int = Target.NONE
var _drag := 0.0
var _dragged := false
var _tick_left := 0.0


func open(castle_economy: Economy, castle_queue: BuildQueue = null) -> void:
	economy = castle_economy
	queue = castle_queue
	groups = []
	ads = null
	choosing_offer = 0
	loading = true
	offline = false
	status = ""
	pending_offer = 0
	first = 0
	visible = true
	_pressed = Target.NONE
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Katalog z serwera (`shop_loaded`); `ok` = false: brak połączenia.
func set_groups(loaded: Array[ShopNet.Group], ok: bool) -> void:
	loading = false
	offline = not ok
	groups = for_age(loaded, castle_age)
	first = clampi(first, 0, max_first(shown_groups().size(), _view().y))
	queue_redraw()


## Oferty za reklamę z serwera (#33); null albo `ok` = false chowa sekcję reklam.
func set_ads(catalog: AdNet.Catalog, ok: bool) -> void:
	ads = catalog if ok else null
	first = clampi(first, 0, max_first(shown_groups().size(), _view().y))
	queue_redraw()


## Grupy na liście: zwykłe, a pod nimi reklamy.
func shown_groups() -> Array[ShopNet.Group]:
	var out: Array[ShopNet.Group] = groups.duplicate()
	if ads != null:
		out.append_array(ads.groups)
	return out


## Serwer przyznał nagrodę za reklamę: linia pod listą pokazuje nagrodę (liczniki doby podnosi
## AdNet.Catalog.note_granted).
func ad_done(claim: Dictionary) -> void:
	pending_offer = 0
	choosing_offer = 0
	status = "Odebrano: " + ShopNet.reward_text(claim) if not claim.is_empty() else "Odebrano nagrodę"
	queue_redraw()


## Reklama bez nagrody (kod z AdNet.ERROR_TEXT).
func ad_failed(error: String) -> void:
	pending_offer = 0
	choosing_offer = 0
	status = AdNet.error_text(error)
	queue_redraw()


## Brak sieci przy otwarciu albo odbiorze.
func show_offline() -> void:
	loading = false
	offline = true
	pending_offer = 0
	queue_redraw()


## Serwer przyjął odbiór: karta odlicza odnowienie od `now_ms`.
func claim_done(claim: Dictionary, now_ms: int) -> void:
	pending_offer = 0
	var o := find_offer(groups, int(claim.get("offer_id", 0)))
	if o != null:
		var wait := int(claim.get("wait_ms", 0))
		o.ready_at_ms = now_ms + wait if wait > 0 else 0
	status = "Odebrano: " + ShopNet.reward_text(claim)
	queue_redraw()


## Serwer odrzucił odbiór (kod z `shop_claim`).
func claim_failed(error: String) -> void:
	pending_offer = 0
	if error == SupabaseClient.NETWORK_ERROR:
		offline = true
	status = ShopNet.error_text(error)
	queue_redraw()


## Grupy bez generałów ze sklepu z epoki wyższej niż `age` (ADR 0052); pusta grupa znika.
static func for_age(list: Array[ShopNet.Group], age: int) -> Array[ShopNet.Group]:
	var out: Array[ShopNet.Group] = []
	for g in list:
		var kept: Array[ShopNet.Offer] = []
		for o in g.offers:
			if o.kind != ShopNet.Kind.GENERAL or Generals.KIND_AGE[o.general] <= age:
				kept.append(o)
		if not kept.is_empty():
			g.offers = kept
			out.append(g)
	return out


static func find_offer(list: Array[ShopNet.Group], offer_id: int) -> ShopNet.Offer:
	for g in list:
		for o in g.offers:
			if o.id == offer_id:
				return o
	return null


## Stan karty: czeka na serwer, odnawia się, nie zmieści się w magazynie (według telefonu; pakiet: choć jeden
## surowiec), skrócenie bez zlecenia w toku (`building` = false) albo do odbioru.
static func card_state(o: ShopNet.Offer, now_ms: int, amounts: Array[int], caps: Array[int], pending: int,
		building: bool = true, owned: bool = false) -> int:
	if pending != 0 and o.id == pending:
		return CardState.BUSY
	if o.kind == ShopNet.Kind.GENERAL:
		# generał ze sklepu: raz, bez odnowienia; miejsce i złoto sprawdza main przed zakupem, a rozstrzyga serwer
		return CardState.OWNED if owned else CardState.READY
	if o.ad:
		return ad_card_state(o, amounts, caps, building)
	if o.ready_at_ms > now_ms:
		return CardState.COOLDOWN
	if o.kind == ShopNet.Kind.BUILD:
		return CardState.READY if building else CardState.NO_BUILD
	var gains: Array[int] = o.bundle
	if o.kind == ShopNet.Kind.RESOURCE:
		gains = [0, 0, 0, 0] as Array[int]
		gains[clampi(o.resource, 0, 3)] = o.amount
	for res in gains.size():
		if gains[res] > 0 and EconomyConfig.is_capped(res) and res < amounts.size() and res < caps.size() \
				and amounts[res] + gains[res] > caps[res]:
			return CardState.FULL
	return CardState.READY


## Stan karty reklamy (#33): limit doby oferty, skrócenie bez zlecenia w toku albo magazyn bez miejsca na żaden
## surowiec nagrody (serwer przycina ilość do miejsca, więc częściowo pełny magazyn nie blokuje reklamy). Łączny
## limit doby sprawdza `activate` z katalogu (AdNet.Catalog.total_used_up).
static func ad_card_state(o: ShopNet.Offer, amounts: Array[int], caps: Array[int], building: bool,
		total_used_up: bool = false) -> int:
	if total_used_up or o.used_today >= o.daily_limit:
		return CardState.LIMIT
	match o.kind:
		ShopNet.Kind.BUILD, ShopNet.Kind.BUILD_PERCENT:
			return CardState.READY if building else CardState.NO_BUILD
		ShopNet.Kind.BOOST:
			return CardState.READY
	var gains: Array[int] = o.bundle
	if o.kind == ShopNet.Kind.RESOURCE:
		gains = [0, 0, 0, 0] as Array[int]
		gains[clampi(o.resource, 0, 3)] = o.amount
	for res in gains.size():
		if gains[res] <= 0:
			continue
		if not EconomyConfig.is_capped(res) or res >= amounts.size() or res >= caps.size() or amounts[res] < caps[res]:
			return CardState.READY
	return CardState.FULL


## Napis przycisku karty w danym stanie.
static func button_label(state: int, o: ShopNet.Offer, now_ms: int) -> String:
	if o.ad and state == CardState.READY:
		return "%s %d/%d" % [AdNet.WATCH_LABEL, o.used_today, o.daily_limit]
	if o.kind == ShopNet.Kind.GENERAL and state == CardState.READY:
		return BUY_LABEL % o.price_gold
	match state:
		CardState.LIMIT:
			return LIMIT_LABEL
		CardState.COOLDOWN:
			return ShopNet.countdown(o.ready_at_ms - now_ms)
		CardState.FULL:
			return ShopNet.STORAGE_FULL
		CardState.BUSY:
			return "..."
		CardState.NO_BUILD:
			return NO_BUILD_LABEL
		CardState.OWNED:
			return OWNED_LABEL
	return CLAIM_LABEL


# --- Układ --------------------------------------------------------------------------------------

static func list_bottom(view: Vector2) -> float:
	return close_rect(view).position.y - 2


static func close_rect(view: Vector2) -> Rect2:
	var bottom := Hud.backdrop_rect(view).end.y
	return Rect2(Vector2(floorf((view.x - CLOSE_SIZE.x) / 2.0), bottom - CLOSE_SIZE.y - 2), CLOSE_SIZE)


## Ile grup mieści się w liście naraz (co najmniej 1); ostatnia grupa nie potrzebuje odstępu pod sobą.
static func visible_groups(view_h: float) -> int:
	var v := Vector2(320, view_h)
	return maxi(1, int((list_bottom(v) - LIST_TOP + GROUP_GAP) / GROUP_H))


## Najdalsza pierwsza grupa przy `count` grupach.
static func max_first(count: int, view_h: float) -> int:
	return maxi(0, count - visible_groups(view_h))


static func cards_left(view: Vector2) -> float:
	return floorf((view.x - row_width()) / 2.0)


static func row_width() -> float:
	return ShopNet.MAX_OFFERS * CARD_W + (ShopNet.MAX_OFFERS - 1) * CARD_GAP


## Rząd kart `row`-tej widocznej grupy (bez wstęgi nad nim).
static func row_rect(view: Vector2, row: int) -> Rect2:
	return Rect2(Vector2(cards_left(view), LIST_TOP + row * GROUP_H + PixelUi.RIBBON_RISE), Vector2(row_width(), CARD_H))


## Karta od miejsca `slot_index` (0..2) w `row`-tej widocznej grupie, na `slots` miejsc.
static func card_rect(view: Vector2, row: int, slot_index: int, slots: int = 1) -> Rect2:
	var r := row_rect(view, row)
	return Rect2(r.position + Vector2(slot_index * (CARD_W + CARD_GAP), 0),
			Vector2(slots * CARD_W + (slots - 1) * CARD_GAP, CARD_H))


## Ile miejsc w rzędzie zajmuje karta: generał ze sklepu (#599) dwa, żeby zmieścić portret i całą premię.
static func offer_slots(o: ShopNet.Offer) -> int:
	return 2 if o.kind == ShopNet.Kind.GENERAL else 1


## Karty ofert grupy po kolei; oferta, która nie mieści się już w rzędzie (ShopNet.MAX_OFFERS miejsc), dostaje pusty
## prostokąt i nie jest rysowana.
static func offer_rects(view: Vector2, row: int, offers: Array[ShopNet.Offer]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var slot := 0
	for o in offers:
		var n := offer_slots(o)
		if slot + n > ShopNet.MAX_OFFERS:
			out.append(Rect2())
			continue
		out.append(card_rect(view, row, slot, n))
		slot += n
	return out


## Przycisk karty, zawsze od lewej i szerokości zwykłej karty (na podwójnej karcie generała obok portretu).
static func button_rect(card: Rect2) -> Rect2:
	return Rect2(card.position + Vector2(CARD_PAD, CARD_H - CARD_PAD - BUTTON_H + 1), Vector2(CARD_TEXT_W, BUTTON_H))


## Portret generała ze sklepu (#599): prawy górny róg karty, od ramki.
static func portrait_pos(card: Rect2) -> Vector2:
	return card.position + Vector2(card.size.x - CARD_PAD - PortraitArt.SIZE, CARD_PAD)


## Szerokość tekstu karty generała (podwójnej, obok portretu).
static func general_text_w() -> int:
	return 2 * CARD_W + CARD_GAP - 2 * CARD_PAD - PortraitArt.SIZE - 2


## Ikona oferty z panelu admina (12×12): prawy górny róg karty, od wiersza nazwy.
static func shop_icon_pos(card: Rect2) -> Vector2:
	return card.position + Vector2(card.size.x - CARD_PAD - PixelIcons.HUD_MENU_SIZE, NAME_Y - 1)


## Szerokość nazwy oferty obok ikony w rogu (ikona z panelu 12×12, wóz albo klepsydra 7×7, przy samym surowcu
## bez ikony cała szerokość).
static func name_width(o: ShopNet.Offer) -> int:
	if o.icon >= 0:
		return CARD_TEXT_W - PixelIcons.HUD_MENU_SIZE - 2
	if o.kind != ShopNet.Kind.RESOURCE:
		return CARD_TEXT_W - PixelIcons.MENU_SIZE - 2
	return CARD_TEXT_W


## Wstęga „Targ”: wyśrodkowana u góry ekranu.
static func title_owner(view: Vector2) -> Rect2:
	return Rect2(0, TITLE_Y + PixelUi.RIBBON_RISE, view.x, 0)


## Strzałki przewijania: w górę obok wstęgi „Targ”, w dół obok Zamknij, przy prawym brzegu kart.
static func arrow_up_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(cards_left(view) + row_width() - 12, TITLE_Y), Vector2(12, PixelUi.RIBBON_H))


static func arrow_down_rect(view: Vector2) -> Rect2:
	var c := close_rect(view)
	return Rect2(Vector2(cards_left(view) + row_width() - 12, c.position.y + 1), Vector2(12, 12))


## Trzy przyciski wyboru surowca ×2 (drewno, kamień, żywność) w miejscu przycisku karty; każdy 28×12.
static func choice_rect(card: Rect2, res: int) -> Rect2:
	var b := button_rect(card)
	return Rect2(b.position + Vector2(res * (CHOICE_W + 1), 0), Vector2(CHOICE_W, BUTTON_H))


## Cel dotyku: przycisk karty (CARD + id oferty), wybór surowca ×2 (CHOICE + surowiec) albo Zamknij.
func target_at(p: Vector2, view: Vector2) -> int:
	if close_rect(view).has_point(p):
		return Target.CLOSE
	if loading or offline:
		return Target.NONE
	var list := shown_groups()
	var shown := visible_groups(view.y)
	for row in shown:
		var gi := first + row
		if gi >= list.size():
			break
		var g := list[gi]
		var rects := offer_rects(view, row, g.offers)
		for i in g.offers.size():
			var card := rects[i]
			if card.size.x <= 0:
				continue
			if g.offers[i].id == choosing_offer:
				for res in ShopNet.BOOST_RESOURCES:
					if choice_rect(card, res).has_point(p):
						return Target.CHOICE + res
				continue
			if button_rect(card).has_point(p):
				return Target.CARD + g.offers[i].id
	return Target.NONE


func activate(t: int) -> void:
	if t == Target.CLOSE:
		close()
		return
	if pending_offer != 0:
		return
	if t >= Target.CHOICE and t < Target.CHOICE + ShopNet.BOOST_RESOURCES and choosing_offer != 0:
		var id := choosing_offer
		choosing_offer = 0
		pending_offer = id
		status = ""
		queue_redraw()
		ad_requested.emit(id, t - Target.CHOICE)
		return
	if t < Target.CARD:
		return
	var o := find_offer(shown_groups(), t - Target.CARD)
	choosing_offer = 0
	if o == null:
		return
	var now := _now_ms()
	var st := card_state(o, now, _amounts(), _caps(), pending_offer, _building(), _owned(o))
	if st == CardState.OWNED:
		status = ShopNet.error_text("already_owned")
		queue_redraw()
		return
	if o.ad and st == CardState.READY and ads != null and ads.total_used_up():
		st = CardState.LIMIT
	if st == CardState.LIMIT:
		status = AdNet.error_text("total_limit" if o.used_today < o.daily_limit else "daily_limit")
		queue_redraw()
		return
	if o.ad and st == CardState.READY:
		if o.kind == ShopNet.Kind.BOOST and o.resource < 0:
			choosing_offer = o.id
			status = "Wybierz surowiec"
			queue_redraw()
			return
		pending_offer = o.id
		status = ""
		queue_redraw()
		ad_requested.emit(o.id, -1)
		return
	if st == CardState.FULL or st == CardState.NO_BUILD:
		status = ShopNet.STORAGE_FULL if st == CardState.FULL else ShopNet.NO_BUILD_TEXT
		queue_redraw()
		return
	if st != CardState.READY:
		return
	pending_offer = o.id
	status = ""
	queue_redraw()
	claim_requested.emit(o.id)


## Przewinięcie o `steps` grup (dodatnie: w dół listy).
func scroll(steps: int) -> void:
	first = clampi(first + steps, 0, max_first(shown_groups().size(), _view().y))
	queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		get_viewport().set_input_as_handled()
		_drag += drag.relative.y
		while absf(_drag) >= DRAG_STEP:
			# palec w górę (ujemny ruch) pokazuje dalsze grupy
			scroll(1 if _drag < 0.0 else -1)
			_drag += DRAG_STEP if _drag < 0.0 else -DRAG_STEP
			_dragged = true
			_pressed = Target.NONE
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, _view())
	if touch.pressed:
		_pressed = t
		_drag = 0.0
		_dragged = false
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	queue_redraw()
	if not _dragged and was != Target.NONE and t == was:
		SoundFx.click()
		activate(was)


func _process(delta: float) -> void:
	if not visible:
		return
	# odliczanie zmienia się co minutę; odświeżenie co sekundę wystarcza
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = 1.0
		queue_redraw()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := _view()
	PixelUi.screen_backdrop(self, Hud.backdrop_rect(view))
	PixelUi.ribbon(self, title_owner(view), TITLE, PixelUi.theme_age, true)
	var list := Rect2(0, LIST_TOP, view.x, list_bottom(view) - LIST_TOP)
	if offline:
		PixelFont.draw_centered(self, list, ShopNet.NO_CONNECTION, Palette.ACCENT)
	elif loading:
		PixelFont.draw_centered(self, list, LOADING, Palette.INK)
	elif shown_groups().is_empty():
		PixelFont.draw_centered(self, list, EMPTY, Palette.INK)
	else:
		_draw_groups(view)
	if not status.is_empty() and not offline:
		var col := Palette.VALID if status.begins_with("Odebrano") else Palette.INK if status == "Wybierz surowiec" \
				else Palette.ACCENT
		PixelFont.draw_right(self, close_rect(view).position.x - 4, close_rect(view).position.y + 3,
				PixelFont._fit(status, int(close_rect(view).position.x) - 8), col)
	Hud.paint_button(self, close_rect(view), CLOSE_LABEL, _pressed == Target.CLOSE, false)


func _draw_groups(view: Vector2) -> void:
	var now := _now_ms()
	var amounts := _amounts()
	var caps := _caps()
	var shown := visible_groups(view.y)
	var building := _building()
	var list := shown_groups()
	var used_up := ads != null and ads.total_used_up()
	for row in shown:
		var gi := first + row
		if gi >= list.size():
			break
		var g := list[gi]
		var rects := offer_rects(view, row, g.offers)
		for i in g.offers.size():
			var o := g.offers[i]
			if rects[i].size.x <= 0:
				continue
			var st := card_state(o, now, amounts, caps, pending_offer, building, _owned(o))
			if o.ad and used_up and st == CardState.READY:
				st = CardState.LIMIT
			_draw_card(rects[i], o, st, now)
		PixelUi.ribbon(self, row_rect(view, row), PixelFont._fit(g.name, CARD_W * 2), PixelUi.theme_age, false, -1, g.icon)
	# strzałki przewijania, gdy są grupy poza widokiem
	if first > 0:
		PixelUi.arrow(self, arrow_up_rect(view), Vector2i.UP, Palette.INK)
	if first < max_first(list.size(), view.y):
		PixelUi.arrow(self, arrow_down_rect(view), Vector2i.DOWN, Palette.INK)


func _draw_card(r: Rect2, o: ShopNet.Offer, state: int, now_ms: int) -> void:
	PixelUi.panel(self, r, PixelUi.theme_age)
	var name_at := r.position + Vector2(CARD_PAD, NAME_Y)
	var row := r.position + Vector2(CARD_PAD, AMOUNT_Y)
	if o.icon >= 0 and o.kind != ShopNet.Kind.GENERAL:
		# ikona z panelu admina (#673) w prawym górnym rogu zamiast ikony typu; generał ma tam portret
		PixelIcons.draw_shop(self, shop_icon_pos(r), o.icon)
	match o.kind:
		ShopNet.Kind.GENERAL:
			var owned := state == CardState.OWNED
			draw_texture(PortraitArt.general_texture(o.general), portrait_pos(r), Color.WHITE if owned or state == CardState.READY \
					or state == CardState.BUSY else Palette.LOCKED[1])
			PixelFont.draw_text(self, name_at, PixelFont._fit(o.name, general_text_w()), Palette.INK)
			PixelFont.draw_text(self, row, PixelFont._fit(Generals.MAIN_PERKS[o.general], general_text_w()), Palette.THATCH[2])
		ShopNet.Kind.BUNDLE, ShopNet.Kind.BUILD, ShopNet.Kind.BUILD_PERCENT, ShopNet.Kind.BOOST:
			# ikona typu w prawym górnym rogu, nazwa obok niej
			var corner := r.position + Vector2(r.size.x - CARD_PAD - PixelIcons.MENU_SIZE, NAME_Y)
			if o.icon < 0 and o.kind == ShopNet.Kind.BUNDLE:
				PixelIcons.draw_wagon(self, corner)
			elif o.icon < 0:
				PixelIcons.draw_menu(self, corner, HOURGLASS_ICON)
			var top := name_width(o)
			var lines := ShopNet.bundle_lines(o.bundle, CARD_TEXT_W, top) if o.kind == ShopNet.Kind.BUNDLE \
					else PackedStringArray([detail_text(o)])
			# pakiet w dwóch wierszach zajmuje miejsce nazwy (ikona wozu zostaje)
			if lines.size() == 2:
				PixelFont.draw_text(self, name_at, PixelFont._fit(lines[0], top), Palette.THATCH[2])
			else:
				PixelFont.draw_text(self, name_at, PixelFont._fit(o.name, top), Palette.INK)
			PixelFont.draw_text(self, row, PixelFont._fit(lines[lines.size() - 1], CARD_TEXT_W), Palette.THATCH[2])
		_:
			PixelFont.draw_text(self, name_at, PixelFont._fit(o.name, name_width(o)), Palette.INK)
			PixelIcons.draw_resource(self, row + Vector2(0, PixelFont.icon_top(PixelIcons.RES_SIZE)), o.resource)
			PixelFont.draw_text(self, row + Vector2(PixelIcons.RES_SIZE + 2, 0), "+%d" % o.amount, Palette.THATCH[2])
	if o.id == choosing_offer:
		for res in ShopNet.BOOST_RESOURCES:
			var c := choice_rect(r, res)
			Hud.paint_button(self, c, "", _pressed == Target.CHOICE + res, false)
			PixelIcons.draw_resource(self, c.position + ((c.size - Vector2(PixelIcons.RES_SIZE, PixelIcons.RES_SIZE)) / 2.0).floor(), res)
		return
	var button := button_rect(r)
	var label := button_label(state, o, now_ms)
	var pressed := _pressed == Target.CARD + o.id
	if state == CardState.READY:
		PixelUi.accent_button(self, button, label, PixelUi.theme_age, pressed)
	else:
		Hud.paint_button(self, button, label, pressed, true)


## Wiersz pod nazwą dla skrócenia i ×2: „-30 min”, „-25% min 15 min”, „×2 Dr 1 h”.
static func detail_text(o: ShopNet.Offer) -> String:
	match o.kind:
		ShopNet.Kind.BUILD_PERCENT:
			return ShopNet.build_percent_text(o.build_percent, o.build_minutes)
		ShopNet.Kind.BOOST:
			return ShopNet.boost_text(o.resource, o.boost_minutes)
	return ShopNet.build_text(o.build_minutes)


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)


func _amounts() -> Array[int]:
	return economy.amounts if economy != null else [] as Array[int]


## Czy w kolejce coś się buduje (bez kolejki, np. w testach: tak; rozstrzyga i tak serwer).
func _building() -> bool:
	return queue == null or not queue.orders.is_empty()


## Czy generał z oferty już służy w zamku albo czeka w rezerwie (#788).
func _owned(o: ShopNet.Offer) -> bool:
	return o.kind == ShopNet.Kind.GENERAL and generals != null and generals.owns(o.general)


func _caps() -> Array[int]:
	return economy.capacities if economy != null else [] as Array[int]


static func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)
