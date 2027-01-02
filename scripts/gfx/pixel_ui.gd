class_name PixelUi
extends RefCounted
## Wspólny zestaw rysowania interfejsu (ADR 0065, skill `pixel-ui-design`): tokeny i prymitywy, z których
## HUD i panele składają przyciski, plakietki, dymki i tła. Panel nie rysuje własnej ramki ani przycisku
## obok zestawu. Funkcje są statyczne i bez stanu: dostają CanvasItem i prostokąt w całych pikselach.
## Kolory wyłącznie z Palette; przezroczystość tylko przez tokeny DIM_*.

## Przyciemnienia tła (Color(Palette.SHADOW, DIM_*)), od najlżejszego. Każda rola ma jeden token;
## nowa wartość dla istniejącej roli to błąd.
## Znacznik końca trasy na planie ataku.
const DIM_LIGHT := 0.6
## Pasek celu samouczka i podświetlenia pól na mapie planu ataku.
const DIM := 0.7
## Górny pasek surowców.
const DIM_BAR := 0.8
## Znak na ekranie tytułowym.
const DIM_CARD := 0.85
## Zablokowany kafel rozkazu na ekranie Ataku.
const DIM_PRESSED := 0.9
## Przyciemnienie portretu pod palcem.
const DIM_TINT := 0.4
## Wnętrze panelu i karty w ramce oraz tło ekranów na całą mapę.
const DIM_PANEL := 0.92
## Przyciemnienie mapy za wyskakującym okienkiem.
const DIM_BACKDROP := 0.6
## Ikona na nieaktywnym przycisku akcji (przezroczystość ikony, nie przyciemnienie tła).
const ICON_DISABLED_ALPHA := 0.4

## Odstęp dymka od przycisku.
const TIP_GAP := 3
## Kropka nowych ataków (#328).
const ALERT_SIZE := 4
## Plakietka z liczbą: wysokość i największa liczba pokazywana wprost (wyżej „9+”, review #191).
const BADGE_H := 9
const BADGE_MAX := 9
## Szerokość separatora pod tytułem ekranu.
const DIVIDER_W := 60

## Epoka, której materiał biorą panele i okienka bez własnego pola epoki (ustawia ją main.gd razem z
## Hud.age, jak SoundFx.current). To ustawienie wyglądu, nie stan gry: nie wpływa na symulację ani zapis.
static var theme_age := 0
## Dymki z nazwą pod wciśniętym przyciskiem z ikoną (#758): przełącznik Podpowiedzi w Ustawieniach (ustawia go main.gd
## z profilu telefonu). Też tylko wygląd.
static var tooltips := true


## Czy wciśnięty przycisk z ikoną pokazuje dymek z nazwą: przy włączonych Podpowiedziach zawsze, a przy wyłączonych
## tylko przycisk, który wskazuje ramka samouczka (`marked`), żeby gracz nie trafiał pierwszy raz na samą ikonę
## (zasada skilla pixel-ui-design, #758).
static func tip_shown(active: bool, marked: bool) -> bool:
	return active and (tooltips or marked)

## Grubość ramki panelu i karty: obrys, jasna listwa, ciemna listwa.
const PANEL_BORDER := 3
## Wysokość wstęgi z tytułem karty i jej wysunięcie nad górną krawędź panelu.
const RIBBON_H := 11
const RIBBON_RISE := 5
## Miejsce na ikonę przed tytułem na wstędze (ikona 12 px i odstęp).
const RIBBON_ICON_W := 14
## Wewnętrzny margines tekstu w panelu w ramce (ramka PANEL_BORDER i 4 px światła).
const PANEL_PAD := 7
## Zakładki (tab): aktywna wchodzi TAB_JOIN px w ramkę panelu, nieaktywna jest niższa o TAB_DROP px.
const TAB_JOIN := 2
const TAB_DROP := 2
## Jasna i ciemna listwa paska u góry i u dołu ekranu.
const BAR_EDGE := 2


## Materiał ramek w epoce `age` (ADR 0065): [ciemny, wypełnienie, jasna listwa, nit]. I drewno ze strzechą,
## II gont z kamieniem, III dachówka z wapieniem, IV łupek z szarym kamieniem, V cegła z piaskowcem (#956), VI łupek
## z ciepłym wapieniem (#1084). Tekst
## i statusy mają te same kolory w każdej epoce.
static func frame_ramp(age: int) -> Array[Color]:
	match clampi(age, 0, Ages.COUNT - 1):
		1:
			return [Palette.WOOD[0], Palette.SHINGLE[0], Palette.SHINGLE[2], Palette.STONE[2]]
		2:
			return [Palette.ROOF_TILE_RED[0], Palette.ROOF_TILE_RED[1], Palette.LIMESTONE[1], Palette.LIMESTONE[3]]
		3:
			return [Palette.SLATE[0], Palette.SLATE[1], Palette.GREY_STONE[1], Palette.GREY_STONE[3]]
		4:
			return [Palette.BRICK_RED[0], Palette.BRICK_RED[1], Palette.SANDSTONE[0], Palette.SANDSTONE[1]]
		5:
			return [Palette.SLATE_NAVY, Palette.AGE_VI_ACCENT, Palette.WARM_LIMESTONE[0], Palette.WARM_LIMESTONE[1]]
	return [Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[3], Palette.THATCH[2]]


## Ramka z obrysem SHADOW, listwami 1 px (jasna u góry i z lewej, ciemna u dołu i z prawej, odwrócone, gdy
## `active`) i nitem w lewym górnym rogu. `disabled`: ciemne wypełnienie bez listew.
static func frame(ci: CanvasItem, r: Rect2, age: int, active: bool = false, disabled: bool = false) -> void:
	var c := frame_ramp(age)
	ci.draw_rect(r, Palette.SHADOW)
	var inner := r.grow(-1)
	ci.draw_rect(inner, c[0] if disabled or active else c[1])
	if disabled:
		return
	var lit: Color = c[0] if active else c[2]
	var dark: Color = c[2] if active else c[0]
	ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), lit)
	ci.draw_rect(Rect2(inner.position, Vector2(1, inner.size.y)), lit)
	ci.draw_rect(Rect2(inner.position.x, inner.end.y - 1, inner.size.x, 1), dark)
	ci.draw_rect(Rect2(inner.end.x - 1, inner.position.y, 1, inner.size.y), dark)
	ci.draw_rect(Rect2(inner.position, Vector2.ONE), c[3])


## Wysokość ogonka dymka z wypowiedzią nad jego ramką.
const BUBBLE_TAIL := 4


## Dymek z wypowiedzią: ramka epoki `r` i ogonek w górę, z czubkiem w kolumnie `tip_x`.
static func speech_bubble(ci: CanvasItem, r: Rect2, tip_x: float, age: int) -> void:
	frame(ci, r, age)
	var c := frame_ramp(age)
	for i in BUBBLE_TAIL + 2:  # dwa ostatnie wiersze otwierają obrys i jasną listwę ramki
		var y := r.position.y - BUBBLE_TAIL + i
		if i < BUBBLE_TAIL:
			ci.draw_rect(Rect2(tip_x - i, y, 2 * i + 1, 1), Palette.SHADOW)
		var half := mini(i, BUBBLE_TAIL) - 1
		if half >= 0:
			ci.draw_rect(Rect2(tip_x - half, y, 2 * half + 1, 1), c[1])
			ci.draw_rect(Rect2(tip_x - half, y, 1, 1), c[2])


## Przycisk w ramce epoki: napis bez cienia, zawsze na środku (#673: cień i przesunięcie wciśniętego obciążały go
## w dół). Wciśnięty albo wybrany ma zamienione listwy i ciemne tło, nieaktywny ciemne tło i przygaszony napis.
static func framed_button(ci: CanvasItem, r: Rect2, label: String, age: int, active: bool, disabled: bool) -> void:
	frame(ci, r, age, active, disabled)
	PixelFont.draw_centered(ci, r, label, Palette.WOOD[2] if disabled else Palette.INK)


## Główny przycisk ekranu (#673, np. Atakuj): ramka epoki wypełniona kolorem proporca epoki.
static func accent_button(ci: CanvasItem, r: Rect2, label: String, age: int, active: bool) -> void:
	frame(ci, r, age, active)
	var fill: Color = Palette.FLAG_ACCENTS[clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1)]
	ci.draw_rect(r.grow(-2), fill)
	PixelFont.draw_centered(ci, r, label, Palette.INK)


## Główny przycisk reklamy z nagrodą (#33): jak accent_button, z ikoną odtwarzania przed napisem, całość na środku.
static func watch_button(ci: CanvasItem, r: Rect2, label: String, age: int, active: bool) -> void:
	accent_button(ci, r, "", age, active)
	var x := floorf(r.get_center().x - watch_button_width(label) / 2.0)
	PixelIcons.draw_play(ci, Vector2(x, floorf(r.get_center().y - PixelIcons.PLAY_SIZE / 2.0)))
	var text := Rect2(x + PixelIcons.PLAY_SIZE + PLAY_GAP, r.position.y, PixelFont.text_width(label), r.size.y)
	PixelFont.draw_centered(ci, text, label, Palette.INK)


const PLAY_GAP := 2


## Szerokość treści watch_button: ikona, odstęp i napis.
static func watch_button_width(label: String) -> int:
	return PixelIcons.PLAY_SIZE + PLAY_GAP + PixelFont.text_width(label)


## Przycisk akcji 48×16 z ikoną 12×12 (PixelIcons.ACTION) zamiast napisu (#673): `accent` to główna akcja
## ekranu w kolorze proporca; wciśnięty pokazuje `label` w dymku po lewej (tip_shown, `marked`: wskazuje go
## ramka samouczka), nieaktywny przygasza ikonę.
static func action_button(ci: CanvasItem, r: Rect2, icon: int, label: String, age: int, active: bool,
		disabled: bool, accent: bool = false, marked: bool = false) -> void:
	frame(ci, r, age, active, disabled)
	if accent and not disabled:
		ci.draw_rect(r.grow(-2), Palette.FLAG_ACCENTS[clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1)])
	# bez przesunięcia wciśniętego: 12 px ikony w 16 px przycisku dotknęłoby dolnej listwy
	var at := icon_pos(r, PixelIcons.HUD_MENU_SIZE)
	PixelIcons.draw_action(ci, at, icon, Color(1, 1, 1, ICON_DISABLED_ALPHA) if disabled else Color.WHITE)
	if tip_shown(active, marked):
		framed_tooltip_left(ci, r, label, age)


## Przycisk z napisem, kosztem i ikoną surowca 7×7 za nim (np. „Losuj 5” i moneta, #673), całość na środku;
## `short` (brakuje surowca) rysuje sam koszt w ACCENT, jak w rzędzie „masz/trzeba”. Gdy całość się nie mieści,
## napis znika i zostaje koszt z ikoną (jak towary bez nazw w rzędzie kosztu).
static func cost_button(ci: CanvasItem, r: Rect2, label: String, cost: int, res: int, age: int, active: bool,
		disabled: bool, short: bool) -> void:
	frame(ci, r, age, active, disabled)
	label = cost_button_label(label, cost, r.size.x)
	var x := floorf(r.get_center().x - cost_button_width(label, cost) / 2.0)
	var y := floorf(r.get_center().y - PixelFont.LINE / 2.0) + (1.0 if active else 0.0)
	var col: Color = Palette.WOOD[2] if disabled else Palette.INK
	var head := label + " " if not label.is_empty() else ""
	PixelFont.draw_text(ci, Vector2(x, y), head, col)
	x += PixelFont.text_width(head)
	PixelFont.draw_text(ci, Vector2(x, y), str(cost), Palette.ACCENT if short else col)
	x += PixelFont.text_width(str(cost)) + COST_ICON_GAP
	PixelIcons.draw_resource(ci, Vector2(x, floorf(r.get_center().y - PixelIcons.RES_SIZE / 2.0) + (1.0 if active else 0.0)), res)


const COST_ICON_GAP := 2


## Przycisk z ikoną 7×7 zamiast napisu, za nią koszt i ikona surowca (np. dwie strzałki Losuj i moneta),
## całość na środku. `draw_icon` rysuje ikonę: dostaje lewy górny róg i kolor (przygaszony, gdy nieaktywny).
## `short` (brakuje surowca) rysuje koszt w ACCENT, jak cost_button.
static func icon_cost_button(ci: CanvasItem, r: Rect2, draw_icon: Callable, cost: int, res: int, age: int,
		active: bool, disabled: bool, short: bool) -> void:
	frame(ci, r, age, active, disabled)
	var x := floorf(r.get_center().x - icon_cost_width(cost) / 2.0)
	var dy := 1.0 if active else 0.0
	var icon_y := floorf(r.get_center().y - PixelIcons.RES_SIZE / 2.0) + dy
	draw_icon.call(Vector2(x, icon_y), Color(1, 1, 1, ICON_DISABLED_ALPHA) if disabled else Color.WHITE)
	x += PixelIcons.RES_SIZE + COST_ICON_GAP + 1
	var col: Color = Palette.WOOD[2] if disabled else Palette.INK
	PixelFont.draw_text(ci, Vector2(x, floorf(r.get_center().y - PixelFont.LINE / 2.0) + dy), str(cost),
			Palette.ACCENT if short else col)
	x += PixelFont.text_width(str(cost)) + COST_ICON_GAP
	PixelIcons.draw_resource(ci, Vector2(x, icon_y), res)


## Szerokość treści icon_cost_button: ikona, odstęp, koszt, odstęp i ikona surowca.
static func icon_cost_width(cost: int) -> int:
	return PixelIcons.RES_SIZE + COST_ICON_GAP + 1 + cost_button_width("", cost)


static func cost_button_width(label: String, cost: int) -> int:
	var text := (label + " " if not label.is_empty() else "") + str(cost)
	return PixelFont.text_width(text) + COST_ICON_GAP + PixelIcons.RES_SIZE


## Napis przycisku z kosztem w szerokości `width` (2 px powietrza z każdej strony) albo pusty, gdy się nie mieści.
static func cost_button_label(label: String, cost: int, width: float) -> String:
	return label if cost_button_width(label, cost) + 4 <= width else ""


## Przycisk z ikoną 12×12 (PixelIcons.HUD_MENU) w ramce epoki; liczba w plakietce przy lewym dolnym rogu,
## a wciśnięty pokazuje `label` w dymku po lewej (tip_shown, `marked`: wskazuje go ramka samouczka).
static func framed_icon_button(ci: CanvasItem, r: Rect2, icon: int, label: String, age: int, active: bool,
		count: int, marked: bool = false) -> void:
	frame(ci, r, age, active)
	var at := icon_pos(r, PixelIcons.HUD_MENU_SIZE) + (Vector2(0, 1) if active else Vector2.ZERO)
	PixelIcons.draw_hud_menu(ci, at, icon)
	if count > 0:
		count_badge(ci, r, count)
	if tip_shown(active, marked):
		framed_tooltip_left(ci, r, label, age)


## Dymek w ramce epoki z napisem `label` po lewej stronie przycisku `owner`.
static func framed_tooltip_left(ci: CanvasItem, owner: Rect2, label: String, age: int) -> void:
	var w := PixelFont.text_width(label) + 8
	var tip := Rect2(owner.position.x - w - TIP_GAP, owner.position.y + 2, w, owner.size.y - 4)
	frame(ci, tip, age)
	PixelFont.draw_centered(ci, tip, label, Palette.INK, true)


## Zakładka nad panelem: aktywna jasna, o TAB_JOIN px dłuższa w dół, przykrywa górną ramkę panelu pod nią;
## nieaktywna niższa o TAB_DROP px, ciemna, z przygaszonym napisem. Wciśnięta przesuwa napis o 1 px.
static func tab(ci: CanvasItem, r: Rect2, label: String, age: int, active: bool, pressed: bool) -> void:
	var c := frame_ramp(age)
	var at := r
	if active:
		var t := Rect2(r.position, r.size + Vector2(0, TAB_JOIN))
		ci.draw_rect(t, Palette.SHADOW)
		var inner := Rect2(t.position + Vector2.ONE, t.size - Vector2(2, 1))
		ci.draw_rect(inner, c[1])
		ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), c[2])
		ci.draw_rect(Rect2(inner.position, Vector2(1, inner.size.y)), c[2])
		ci.draw_rect(Rect2(inner.end.x - 1, inner.position.y, 1, inner.size.y), c[0])
		ci.draw_rect(Rect2(inner.position, Vector2.ONE), c[3])
	else:
		at = Rect2(r.position + Vector2(0, TAB_DROP), r.size - Vector2(0, TAB_DROP))
		frame(ci, at, age, false, true)
		ci.draw_rect(Rect2(at.position.x + 1, at.position.y + 1, at.size.x - 2, 1), c[1])
	if pressed:
		at.position.y += 1
	PixelFont.draw_centered(ci, at, label, Palette.INK if active else Palette.WOOD[3])


## Panel (karta, okienko) w ramce epoki: obrys, jasna i ciemna listwa, ciemne wnętrze DIM_PANEL,
## nity w czterech rogach. `active` (wybrana karta, np. cel Wyprawy): obrys INK i jasne wnętrze
## w kolorze wypełnienia ramki, więc tekst na niej rysuje się w INK.
static func panel(ci: CanvasItem, r: Rect2, age: int, active: bool = false) -> void:
	var c := frame_ramp(age)
	ci.draw_rect(r, Palette.INK if active else Palette.SHADOW)
	ci.draw_rect(r.grow(-1), c[2])
	ci.draw_rect(r.grow(-2), c[0])
	if active:
		ci.draw_rect(r.grow(-PANEL_BORDER), c[1])
	else:
		dim(ci, r.grow(-PANEL_BORDER), DIM_PANEL)
	for p: Vector2 in [r.position + Vector2(1, 1), Vector2(r.end.x - 2, r.position.y + 1),
			Vector2(r.position.x + 1, r.end.y - 2), r.end - Vector2(2, 2)]:
		ci.draw_rect(Rect2(p, Vector2.ONE), c[3])


## Tarcza herbowa (widok władcy, #673): prosta góra i boki, od CREST_SHOULDER wysokości dół zwęża się
## łukiem do ostrza. Obrys SHADOW, jasna i ciemna listwa materiału epoki, pole w kolorze proporców epoki
## z jaśniejszym pasem na lewym brzegu (światło z lewej góry) i nity w górnych rogach.
const CREST_SHOULDER := 0.5


## Połowa szerokości tarczy `r` w wierszu `y` (od 0 u góry), w całych pikselach.
static func crest_half(r: Rect2, y: int) -> int:
	var half := r.size.x / 2.0
	var straight := floorf(r.size.y * CREST_SHOULDER)
	if y < straight:
		return int(half)
	var t := (y - straight + 1.0) / (r.size.y - straight)
	return maxi(0, int(floorf(half * (1.0 - t * t))))


static func _crest_rows(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var cx := floorf(r.get_center().x)
	for y in int(r.size.y):
		var half := crest_half(r, y)
		if half > 0:
			ci.draw_rect(Rect2(cx - half, r.position.y + y, 2 * half, 1), col)


static func crest(ci: CanvasItem, r: Rect2, age: int) -> void:
	var c := frame_ramp(age)
	var field: Color = Palette.FLAG_ACCENTS[clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1)]
	_crest_rows(ci, r, Palette.SHADOW)
	_crest_rows(ci, r.grow(-1), c[2])
	_crest_rows(ci, r.grow(-2), c[0])
	var inner := r.grow(-3)
	_crest_rows(ci, inner, field)
	var cx := floorf(inner.get_center().x)
	for y in int(inner.size.y):
		var half := crest_half(inner, y)
		if half > 1:
			ci.draw_rect(Rect2(cx - half, inner.position.y + y, 1, 1), Color(Palette.INK, DIM_TINT))
			ci.draw_rect(Rect2(cx + half - 1, inner.position.y + y, 1, 1), Color(Palette.SHADOW, DIM_TINT))
	for p: Vector2 in [r.position + Vector2(1, 1), Vector2(r.end.x - 2, r.position.y + 1)]:
		ci.draw_rect(Rect2(p, Vector2.ONE), c[3])


## Herb gracza (#832, ADR 0108) w prostokącie `r` w kształcie tarczy jak `crest`: ramka epoki, pole w kolorze
## sezonu `season` (Palette.SEASON_CRESTS cyklicznie) i godło ligi `league` w jej kolorze (Palette.LEAGUES):
## Drewniana gładki, Kamienna pas, Żelazna krzyż, Stalowa szachownica, Złota korona, Cesarska orzeł.
## Rozmiar dowolny (kafelek Skarbca, mały herb przy nicku); godło liczy się z wnętrza tarczy.
static func season_crest(ci: CanvasItem, r: Rect2, league: int, season: int, age: int) -> void:
	var c := frame_ramp(age)
	_crest_rows(ci, r, Palette.SHADOW)
	_crest_rows(ci, r.grow(-1), c[2])
	var field := r.grow(-2)
	var cols := Palette.SEASON_CRESTS
	_crest_rows(ci, field, cols[posmod(maxi(season, 1) - 1, cols.size())])
	if league < 0 or league >= Palette.LEAGUES.size():
		return
	var mark: Color = Palette.LEAGUES[league]
	var cx := int(floorf(field.get_center().x))
	var w := int(field.size.x)
	var h := int(field.size.y)
	var top := int(field.position.y)
	var unit := maxi(1, w / 6)
	match league:
		1:
			_crest_band(ci, field, top + h * 2 / 5, maxi(1, h / 5), mark)
		2:
			_crest_band(ci, field, top + h * 2 / 5, unit, mark)
			ci.draw_rect(Rect2(cx - unit / 2, top, unit, h - 1), mark)
		3:
			var cell := maxi(1, w / 5)
			for y in h:
				var half := crest_half(field, y)
				for x in range(cx - half, cx + half):
					if (floori(float(x - cx + w) / cell) + floori(float(y) / cell)) % 2 == 0:
						ci.draw_rect(Rect2(x, top + y, 1, 1), mark)
		4:
			var cw := maxi(3, w / 2 + (1 - w / 2 % 2))
			var ch := maxi(2, h / 4)
			var x0 := cx - cw / 2
			var y0 := top + h / 5
			ci.draw_rect(Rect2(x0, y0 + ch / 2, cw, ch - ch / 2 + 1), mark)
			for x in [x0, cx, x0 + cw - 1]:
				ci.draw_rect(Rect2(x, y0, 1, ch / 2 + 1), mark)
		5:
			var y0 := top + h / 6
			var bw := maxi(1, w / 6)
			ci.draw_rect(Rect2(cx - bw / 2, y0, bw, h / 2), mark)
			ci.draw_rect(Rect2(cx - w / 3, y0 + h / 8, 2 * (w / 3), maxi(1, h / 8)), mark)
			ci.draw_rect(Rect2(cx - w / 3, y0 + h / 8, maxi(1, w / 8), maxi(1, h / 5)), mark)
			ci.draw_rect(Rect2(cx + w / 3 - maxi(1, w / 8), y0 + h / 8, maxi(1, w / 8), maxi(1, h / 5)), mark)
	# blask na lewej krawędzi pola
	for y in h:
		var half := crest_half(field, y)
		if half > 1:
			ci.draw_rect(Rect2(cx - half, top + y, 1, 1), Color(Palette.INK, DIM_TINT))


## Poziomy pas `height` px od wiersza `y` przez całą szerokość tarczy `field`.
static func _crest_band(ci: CanvasItem, field: Rect2, y: int, height: int, col: Color) -> void:
	var cx := floorf(field.get_center().x)
	for dy in height:
		var half := crest_half(field, y - int(field.position.y) + dy)
		if half > 0:
			ci.draw_rect(Rect2(cx - half, y + dy, 2 * half, 1), col)


## Wstęga z tytułem w kolorze proporców epoki, wysunięta nad górną krawędź panelu `owner`: przy jego lewym
## rogu (karta budynku) albo wyśrodkowana (`centered`, okienka). Z `icon` (PixelIcons.BATTLE) albo `shop_icon`
## (PixelIcons.SHOP_ICONS, grupy sklepu) przed tytułem stoi ikona 12×12, wystająca 1 px nad wstęgę.
static func ribbon_rect(owner: Rect2, title: String, centered: bool = false, icon: int = -1,
		shop_icon: int = -1) -> Rect2:
	var w := PixelFont.text_width(title) + 12 + (RIBBON_ICON_W if icon >= 0 or shop_icon >= 0 else 0)
	var x := floorf(owner.position.x + (owner.size.x - w) / 2.0) if centered else owner.position.x + 6
	return Rect2(x, owner.position.y - RIBBON_RISE, w, RIBBON_H)


static func ribbon(ci: CanvasItem, owner: Rect2, title: String, age: int, centered: bool = false,
		icon: int = -1, shop_icon: int = -1) -> void:
	var r := ribbon_rect(owner, title, centered, icon, shop_icon)
	ci.draw_rect(r, Palette.SHADOW)
	ci.draw_rect(r.grow(-1), Palette.FLAG_ACCENTS[clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1)])
	ci.draw_rect(Rect2(r.position.x + 1, r.end.y - 2, r.size.x - 2, 1), Color(Palette.SHADOW, DIM))
	var text_x := 6.0
	if icon >= 0:
		PixelIcons.draw_battle(ci, r.position + Vector2(3, -1), icon)
		text_x += RIBBON_ICON_W
	elif shop_icon >= 0:
		PixelIcons.draw_shop(ci, r.position + Vector2(3, -1), shop_icon)
		text_x += RIBBON_ICON_W
	PixelFont.draw_text(ci, r.position + Vector2(text_x, 1), title, Palette.INK, true)


## Tytuł `title` w kolorze `col` wyśrodkowany w `r`, z ikoną `icon` (PixelIcons.BATTLE) po obu stronach.
static func title_with_icons(ci: CanvasItem, r: Rect2, title: String, col: Color, icon: int) -> void:
	PixelFont.draw_centered(ci, r, title, col, true)
	var half := floorf(PixelFont.text_width(title) / 2.0)
	var cx := floorf(r.get_center().x)
	var y := floorf(r.get_center().y - PixelIcons.HUD_MENU_SIZE / 2.0)
	PixelIcons.draw_battle(ci, Vector2(cx - half - 4 - PixelIcons.HUD_MENU_SIZE, y), icon)
	PixelIcons.draw_battle(ci, Vector2(cx + half + 4, y), icon)


## Pasek u góry (`top`) albo u dołu ekranu: przyciemnienie DIM_BAR z listwą epoki od strony mapy.
static func screen_bar(ci: CanvasItem, r: Rect2, top: bool, age: int) -> void:
	dim(ci, r, DIM_BAR)
	var lit: Color = frame_ramp(age)[2]
	var y := r.end.y - BAR_EDGE if top else r.position.y
	ci.draw_rect(Rect2(r.position.x, y, r.size.x, 1), lit if top else Palette.SHADOW)
	ci.draw_rect(Rect2(r.position.x, y + 1, r.size.x, 1), Palette.SHADOW if top else lit)


## Przycisk-strzałka w ramce epoki.
static func framed_arrow_button(ci: CanvasItem, r: Rect2, dir: Vector2i, age: int, active: bool) -> void:
	frame(ci, r, age, active)
	arrow(ci, Rect2(r.position + (Vector2(0, 1) if active else Vector2.ZERO), r.size), dir, Palette.INK)


## Krzyżyk Zamknij 7×7 w `col` (domyślnie INK) na środku przycisku `r` (okienka w ramkach epoki, #658, #673;
## czerwony to Anuluj zlecenia w Kolejce).
static func close_cross(ci: CanvasItem, r: Rect2, col: Color = Palette.INK) -> void:
	var at := (r.position + (r.size - Vector2(7, 7)) / 2.0).floor()
	for i in 7:
		ci.draw_rect(Rect2(at + Vector2(i, i), Vector2.ONE), col)
		ci.draw_rect(Rect2(at + Vector2(6 - i, i), Vector2.ONE), col)


## Przycisk Zamknij kart budynków (#770): deski zbite na krzyż (PixelIcons.ACTION_CLOSE); wciśnięty pokazuje
## `label` w dymku po lewej.
static func close_icon_button(ci: CanvasItem, r: Rect2, label: String, age: int, active: bool,
		marked: bool = false) -> void:
	action_button(ci, r, PixelIcons.ACTION_CLOSE, label, age, active, false, false, marked)


## Mały kwadratowy przycisk z jednym znakiem (np. „?” na karcie budynku, #770); wciśnięty przesuwa znak o 1 px.
static func glyph_button(ci: CanvasItem, r: Rect2, glyph: String, age: int, active: bool) -> void:
	frame(ci, r, age, active)
	PixelFont.draw_centered(ci, Rect2(r.position + (Vector2(0, 1) if active else Vector2.ZERO), r.size), glyph,
			Palette.INK)


## Znaczek z wierszy pikseli („X” zapalony, np. ResearchPanel.CHECK_MARK) lewym górnym rogiem w `at`.
static func mark(ci: CanvasItem, at: Vector2, rows: Array[String], col: Color) -> void:
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "X":
				ci.draw_rect(Rect2(at.x + x, at.y + y, 1, 1), col)


## Prostokąt przyciemnienia `alpha` (token DIM_*).
static func dim(ci: CanvasItem, r: Rect2, alpha: float) -> void:
	ci.draw_rect(r, Color(Palette.SHADOW, alpha))


## Lewy górny róg ikony `size`×`size` wyśrodkowanej w `r`.
static func icon_pos(r: Rect2, size: int) -> Vector2:
	return r.position + ((r.size - Vector2(size, size)) / 2.0).floor()


## Tekst plakietki: liczba albo „9+”, żeby plakietka nie rosła w lewo nad mapę.
static func badge_text(count: int) -> String:
	return str(count) if count <= BADGE_MAX else "%d+" % BADGE_MAX


## Prostokąt plakietki z liczbą `count` przy lewym dolnym rogu przycisku `owner`.
static func badge_rect(owner: Rect2, count: int) -> Rect2:
	var w := PixelFont.text_width(badge_text(count)) + 2
	return Rect2(owner.position.x - w + 3, owner.end.y - 8, w, BADGE_H)


## Czerwona plakietka z liczbą zleceń przy lewym dolnym rogu przycisku `owner`.
static func count_badge(ci: CanvasItem, owner: Rect2, count: int) -> void:
	var badge := badge_rect(owner, count)
	ci.draw_rect(badge.grow(1), Palette.SHADOW)
	ci.draw_rect(badge, Palette.ACCENT)
	PixelFont.draw_text(ci, badge.position + Vector2(1, 0), badge_text(count), Palette.INK)


## Kropka alertu ALERT_SIZE×ALERT_SIZE w prawym górnym rogu przycisku `owner`, nad ikoną.
static func alert_rect(owner: Rect2) -> Rect2:
	return Rect2(owner.end.x - ALERT_SIZE - 1, owner.position.y + 1, ALERT_SIZE, ALERT_SIZE)


static func alert_dot(ci: CanvasItem, owner: Rect2) -> void:
	var r := alert_rect(owner)
	ci.draw_rect(r.grow(1), Palette.SHADOW)
	ci.draw_rect(r, Palette.ACCENT)


## Trójkąt strzałki w kierunku `dir`, wyśrodkowany w `r`, z pasków 1 px (bez obrotu i filtrowania).
static func arrow(ci: CanvasItem, r: Rect2, dir: Vector2i, col: Color) -> void:
	var c := r.position + (r.size * 0.5).floor()
	for i in 4:
		# i = 0 to czubek; pasek ma 2i+1 px w poprzek kierunku
		var along := 2 - i
		if dir.x == 0:
			ci.draw_rect(Rect2(c.x - i - 1, c.y + along * dir.y - (1 if dir.y > 0 else 0), 2 * i + 2, 1), col)
		else:
			ci.draw_rect(Rect2(c.x + along * dir.x - (1 if dir.x > 0 else 0), c.y - i - 1, 1, 2 * i + 2), col)


## Wyskakujące okienko: przyciemniona mapa i panel `box` w ramce epoki motywu, a z `title` wyśrodkowana
## wstęga z tytułem (i ikoną `icon` z PixelIcons.BATTLE) na górnej krawędzi.
static func popup(ci: CanvasItem, view: Vector2, box: Rect2, title: String = "", icon: int = -1) -> void:
	dim(ci, Rect2(Vector2.ZERO, view), DIM_BACKDROP)
	panel(ci, box, theme_age)
	if not title.is_empty():
		ribbon(ci, box, title, theme_age, true, icon)


## Tło ekranu na całą mapę (Badania, Wojsko, Kolejka, Ustawienia…): przyciemnienie DIM_PANEL i przygaszona
## listwa epoki u dołu, nad paskiem komunikatu.
static func screen_backdrop(ci: CanvasItem, r: Rect2) -> void:
	dim(ci, r, DIM_PANEL)
	var lit: Color = frame_ramp(theme_age)[2]
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(lit, DIM))


## Listwa przez całą szerokość treści od `left` do `right` na wysokości `y`: jasna linia epoki i cień pod nią,
## dzieli panel na części (kafelki i szczegóły w Wojsku, #673).
static func divider_line(ci: CanvasItem, left: float, right: float, y: float) -> void:
	var lit: Color = frame_ramp(theme_age)[2]
	ci.draw_rect(Rect2(left, y, right - left, 1), lit)
	ci.draw_rect(Rect2(left, y + 1, right - left, 1), Palette.SHADOW)


## Separator pod tytułem ekranu: listwa epoki z cieniem i nitami na końcach, wyśrodkowana na `center_x`.
static func divider(ci: CanvasItem, center_x: float, y: float) -> void:
	var c := frame_ramp(theme_age)
	var x := floorf(center_x - DIVIDER_W / 2.0)
	ci.draw_rect(Rect2(x, y, DIVIDER_W, 1), c[2])
	ci.draw_rect(Rect2(x, y + 1, DIVIDER_W, 1), Palette.SHADOW)
	ci.draw_rect(Rect2(x - 2, y, 1, 1), c[3])
	ci.draw_rect(Rect2(x + DIVIDER_W + 1, y, 1, 1), c[3])


## Półka na towar (Targ): ciemne wnętrze straganu i deska SHELF_H px z materiału epoki na dole.
const SHELF_H := 3


static func shelf(ci: CanvasItem, r: Rect2, age: int) -> void:
	var ramp := frame_ramp(age)
	ci.draw_rect(r, Palette.SHADOW)
	ci.draw_rect(Rect2(r.position.x, r.end.y - SHELF_H, r.size.x, SHELF_H), ramp[1])
	ci.draw_rect(Rect2(r.position.x, r.end.y - SHELF_H, r.size.x, 1), ramp[2])
