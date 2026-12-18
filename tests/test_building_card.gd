extends TestCase
## Karta budynku (#770): bez przycisków, które nigdy nie zadziałają (Ulepsz bez poziomów, Rozbierz przy
## budynkach unikalnych), bez Szkol na budynkach wojskowych, krzyżyk Zamknij na karcie Strażnicy i „?”
## z okienkiem jednostek budynku do epoki gracza. Na karcie wytwórcy „?” pokazuje odbiorców jego towarów (#803):
## jednostki z liczbą sztuk z kosztu szkolenia i wytwórców, którzy biorą towar jako półprodukt.

const MAIN := preload("res://scripts/main.gd")
const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const B := Hud.CardButton
const VIEW := Vector2(320, 180)
## Wszystkie układy karty: (pve, seal, plain, manor, no_demolish, veterans, scouts, show_all).
const LAYOUTS: Array = [
	[false, false, false, false, false, false, false, false], [true, false, false, false, false, false, false, false],
	[false, true, false, false, false, false, false, false], [false, false, true, false, false, false, false, false],
	[false, false, false, true, false, false, false, false], [false, false, false, true, true, false, false, false],
	[false, false, true, false, false, true, false, false], [false, false, false, false, false, true, false, false],
	[false, false, false, false, false, false, true, false],
	[false, false, false, false, false, false, false, true], [false, true, false, false, false, false, false, true],
]


func test_unique_building_has_no_demolish() -> bool:
	var manor := Hud.card_buttons(false, false, false, true, true)
	assert_eq(manor, [B.UPGRADE, B.GENERALS, B.STATS, B.CLOSE] as Array[int], "Dwór bez Rozbierz")
	assert_true(Hud.card_buttons(false, false, false, true).has(B.DEMOLISH),
			"Dwór w budowie: Anuluj na miejscu Rozbierz")
	assert_true(Hud.card_buttons().has(B.DEMOLISH), "zwykły budynek: Rozbierz")
	var rects := Hud.card_rects(VIEW, false, false, false, true, true)
	assert_eq(rects.size(), 4, "cztery przyciski")
	assert_eq(Hud.target_at(rects[1].get_center(), VIEW, 12, 308, false, true, false, false, false, false, false, false, false, true, true), Hud.Target.CARD + B.GENERALS, "drugi przycisk to Generałowie")
	return true


## Sama karta z Zamknij została tylko Zamkowi: Targ i gotowa Tablica otwierają swoje okna bez karty.
func test_only_keep_card_is_plain() -> bool:
	assert_true(MAIN.plain_card(K.KEEP, false), "Zamek: sam Zamknij")
	assert_true(not MAIN.plain_card(K.KEEP, true), "Zamek w budowie: Anuluj")
	for kind in BuildingTypes.Kind.values():
		if kind != K.KEEP:
			assert_true(not MAIN.plain_card(kind, false), "zwykła karta: %s" % BuildingTypes.name_of(kind))
	return true


func test_watchtower_close_is_icon() -> bool:
	var rects := Hud.card_rects(VIEW, true)
	var buttons := Hud.card_buttons(true)
	assert_eq(buttons[-1], B.CLOSE, "Zamknij na końcu")
	for r in rects:
		assert_eq(r.size, Hud.CARD_BUTTON_SIZE, "ikony w węższych przyciskach (#758)")
	for i in rects.size():
		assert_true(rects[i].size.x >= 12 and rects[i].size.y >= 12, "cel ≥ 12×12")
		assert_true(rects[i].position.x >= 12 and rects[i].end.x <= VIEW.x - 12, "w treści ekranu")
		if i > 0:
			assert_true(rects[i].position.x >= rects[i - 1].end.x, "bez nakładania")
	return true


## Każdy przycisk karty to ikona 12×12 w węższym przycisku (#770, #758): cele ≥ 12×12 w treści ekranu, bez
## nakładania, a dymek z nazwą (też Anuluj i Na pewno na miejscu Rozbierz) zostaje na ekranie.
func test_icon_buttons() -> bool:
	assert_eq(PixelIcons.ACTION.size(), PixelIcons.ACTION_VETERANS + 1, "ikony kart w atlasie")
	for icon: Array in PixelIcons.ACTION:
		assert_eq(icon.size(), PixelIcons.HUD_MENU_SIZE, "12 wierszy")
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.HUD_MENU_SIZE, "12 pikseli")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w LEGEND" % ch)
	for b in B.values():
		# „?”, pieczęć ochrony Magazynu (#638) i stawki podatku Poborcy (#1037) stoją w rogach karty, poza rzędem ikon
		if b in [B.UPGRADE, B.DEMOLISH, B.CLOSE, B.HELP, B.GUARD, B.TAX_0, B.TAX_5, B.TAX_10]:
			continue
		assert_true(HudPainter.CARD_ICONS.has(b), "ikona dla przycisku %d" % b)
	for l: Array in LAYOUTS:
		var buttons := Hud.card_buttons(l[0], l[1], l[2], l[3], l[4], l[5], l[6], l[7])
		var rects := Hud.card_rects(VIEW, l[0], l[1], l[2], l[3], l[4], l[5], l[6], l[7])
		for i in rects.size():
			assert_eq(rects[i].size, Hud.CARD_BUTTON_SIZE, "węższy przycisk %d" % buttons[i])
			assert_true(rects[i].position.x >= Hud.CORNER_INSET and rects[i].end.x <= VIEW.x - Hud.CORNER_INSET,
					"w treści ekranu")
			if i > 0:
				assert_true(rects[i].position.x >= rects[i - 1].end.x, "bez nakładania")
			var labels: Array[String] = [Hud.card_label(buttons[i])]
			if buttons[i] == B.DEMOLISH:
				labels.append_array([Lang.t(Hud.CANCEL_LABEL), Lang.t(Hud.DEMOLISH_CONFIRM_LABEL)])
			for label in labels:
				assert_true(rects[i].position.x - PixelFont.text_width(label) - 8 - PixelUi.TIP_GAP >= 0,
						"dymek „%s” na ekranie" % label)
	return true


func test_help_rect_in_card_corner() -> bool:
	var panel := Hud.card_panel(VIEW, 2)
	var help := Hud.card_help_rect(panel)
	assert_true(help.size.x >= 12 and help.size.y >= 12, "cel ≥ 12×12")
	assert_true(panel.grow(-PixelUi.PANEL_BORDER + 1).encloses(help), "w ramce karty")
	assert_true(help.end.x > panel.end.x - 20 and help.position.y < panel.position.y + 8, "prawy górny róg")
	for r in Hud.card_rects(VIEW):
		assert_true(not r.intersects(help), "nie zachodzi na przyciski")
	var status := "poziom 5/5, epoka IV"
	assert_true(panel.position.x + 5 + PixelFont.text_width("Strzelnica") + 8 + PixelFont.text_width(status)
			<= help.position.x - 3, "status mieści się obok „?”")
	return true


func test_unit_chains_up_to_player_age() -> bool:
	assert_eq(InfoPopup.unit_chains(K.ARCHERY_RANGE, 0), [[U.ARCHER]], "epoka I: Łucznik")
	assert_eq(InfoPopup.unit_chains(K.ARCHERY_RANGE, 1), [[U.ARCHER, U.REFLEX_ARCHER]], "epoka II: bez Kusznika")
	assert_eq(InfoPopup.unit_chains(K.ARCHERY_RANGE, 3), [[U.ARCHER, U.REFLEX_ARCHER], [U.CROSSBOWMAN, U.ARQUEBUSIER]],
			"epoka IV: dwa łańcuchy")
	assert_true(not InfoPopup.has_units(K.FORGE, 1), "Kuźnia w epoce II nic nie szkoli")
	assert_true(InfoPopup.has_units(K.FORGE, 2), "Kuźnia w epoce III: machiny")
	assert_true(not InfoPopup.has_units(K.LUMBER_HUT, 3), "Chata rębacza bez „?”")
	for age in Ages.COUNT:
		for chain: Array in InfoPopup.unit_chains(K.BARRACKS, age):
			for u: int in chain:
				assert_true(UnitTypes.age(u) <= age, "bez jednostek z późniejszych epok")
	return true


## Okienko mieści każdy budynek w każdej epoce: pozycje w szerokości treści, wiersze pod paskami HUD.
func test_unit_layout_fits() -> bool:
	var width := InfoPopup.WIDTH - 2 * InfoPopup.PAD
	var kinds := {}
	for u in UnitTypes.count():
		kinds[UnitTypes.building(u)] = true
	for kind: int in kinds:
		for age in Ages.COUNT:
			var layout := InfoPopup.unit_layout(InfoPopup.unit_chains(kind, age), width)
			assert_true(InfoPopup.unit_lines(InfoPopup.layout_rows(layout)) <= InfoPopup.max_lines(VIEW),
					"%s, epoka %d: wiersze się mieszczą" % [BuildingTypes.name_of(kind), age])
			for item: Array in layout:
				assert_true(int(item[1]) + InfoPopup.unit_width(int(item[0])) <= width,
						"%s mieści się w szerokości" % UnitTypes.unit_name(int(item[0])))
	var layout := InfoPopup.unit_layout([[U.ARCHER, U.REFLEX_ARCHER]], width)
	assert_eq(layout.size(), 2, "dwie pozycje")
	assert_true(bool((layout[1] as Array)[3]), "strzałka przed następcą")
	assert_eq(InfoPopup.units_title(K.ARCHERY_RANGE), "Plac łuczniczy: jednostki", "tytuł")
	return true


## Odbiorcy wytwórcy (#803): jednostki z towarami tego wytwórcy z kosztu szkolenia w epoce gracza.
func test_consumer_rows_units() -> bool:
	var I := InfoPopup.Item
	var bowyer := InfoPopup.consumer_rows(K.BOWYER, 0)
	assert_true(bowyer.has([I.UNIT, U.ARCHER, [[GoodsConfig.Good.BOW, 1]]]), "Łucznik bierze 1 Łuk")
	for row: Array in bowyer:
		assert_true(int(row[0]) != I.UNIT or UnitTypes.age(int(row[1])) == 0, "epoka I: bez późniejszych jednostek")
	var fletcher := InfoPopup.consumer_rows(K.FLETCHER, 0)
	var arrows := false
	for row: Array in fletcher:
		for g: Array in row[2] as Array:
			assert_true(int(g[0]) == GoodsConfig.Good.ARROW, "epoka I: Grotnik robi tylko strzały")
			arrows = arrows or (int(row[0]) == I.UNIT and int(g[1]) > 0)
	assert_true(arrows, "jednostka z liczbą strzał")
	assert_true(not InfoPopup.consumer_rows(K.FLETCHER, 3).is_empty(), "epoka IV: kule i bełty")
	assert_true(InfoPopup.consumer_rows(K.BARRACKS, 3).is_empty(), "Kwatery nie są wytwórcą")
	assert_true(InfoPopup.consumer_rows(K.LUMBER_HUT, 3).is_empty(), "Chata rębacza nie jest wytwórcą towarów")
	return true


## Półprodukty (#803): skóry i ścięgna z Chaty myśliwego biorą też inni wytwórcy, tylko ci postawialni w epoce gracza;
## wytwórcy stoją po jednostkach i nie mają liczby sztuk.
func test_consumer_rows_buildings() -> bool:
	var I := InfoPopup.Item
	var hunter := InfoPopup.consumer_rows(K.HUNTER, 0)
	assert_eq(hunter[0], [I.UNIT, U.TRACKER, [[GoodsConfig.Good.RAW_HIDE, 2]]], "Tropiciel bierze 2 Surowe skóry")
	var kinds: Array[int] = []
	for row: Array in hunter.slice(1):
		assert_eq(int(row[0]), I.BUILDING, "po jednostkach wytwórcy")
		kinds.append(int(row[1]))
		for g: Array in row[2] as Array:
			assert_eq(int(g[1]), 0, "bez liczby przy wytwórcy")
	assert_true(kinds.has(K.TANNERY) and kinds.has(K.BOWSTRING) and kinds.has(K.FLETCHER),
			"Garbarnia, Cięciwiarz, Grotnik")
	assert_true(not kinds.has(K.HUNTER), "bez siebie")
	assert_true(InfoPopup.consumer_rows(K.CHARCOAL_BURNER, 1).is_empty(), "epoka II: Mielerza jeszcze nie ma")
	var charcoal: Array[int] = []
	for row: Array in InfoPopup.consumer_rows(K.CHARCOAL_BURNER, 2):
		charcoal.append(int(row[1]))
	assert_true(charcoal.has(K.ORE_MINE) and not charcoal.has(K.POWDER_HOUSE), "epoka III: Kopalnia, bez Prochowni")
	assert_true(InfoPopup.has_help(K.HUNTER, 0), "„?” na karcie myśliwego")
	assert_true(InfoPopup.has_help(K.ARCHERY_RANGE, 0), "„?” na karcie Strzelnicy")
	assert_true(not InfoPopup.has_help(K.LUMBER_HUT, 3), "Chata rębacza bez „?”")
	assert_eq(InfoPopup.consumers_title(K.HUNTER), "Chata łowczego: odbiorcy", "tytuł")
	return true


## Okienko odbiorców mieści każdego wytwórcę w każdej epoce: pozycje w szerokości treści, wiersze pod paskami HUD.
func test_consumer_layout_fits() -> bool:
	var I := InfoPopup.Item
	var width := InfoPopup.WIDTH - 2 * InfoPopup.PAD
	for kind: int in GoodsConfig.PRODUCER_KINDS:
		for age in Ages.COUNT:
			var layout := InfoPopup.consumer_layout(InfoPopup.consumer_rows(kind, age), width)
			var where := "%s, epoka %d" % [BuildingTypes.name_of(kind), age]
			assert_true(InfoPopup.unit_lines(InfoPopup.consumer_layout_rows(layout)) <= InfoPopup.max_lines(VIEW),
					where + ": wiersze się mieszczą")
			# pozycje jednego wiersza idą od lewej i nie nachodzą na siebie, także w dwóch kolumnach (epoka VI, #1089)
			var ends := {}
			for item: Array in layout:
				var line := int(item[3])
				var icon := 0 if int(item[0]) == I.BUILDING else InfoPopup.UNIT_ICON_W if int(item[0]) == I.UNIT else InfoPopup.GOOD_ICON_W
				assert_true(int(item[2]) >= int(ends.get(line, 0)), where + ": %s nie wchodzi na poprzedni napis" % item[4])
				ends[line] = int(item[2]) + icon + PixelFont.text_width(str(item[4]))
				assert_true(int(ends[line]) <= width, where + ": %s mieści się" % item[4])
	return true


## Karta ruiny (#989): stopień zniszczenia, a przy budynku z produkcją surowców kara produkcji.
func test_ruin_card_info() -> bool:
	assert_eq(MAIN.ruin_card_info(K.TOWER, 70), "W odbudowie po ataku: zniszczony w 70%.", "wieża")
	assert_eq(MAIN.ruin_card_info(K.LUMBER_HUT, 40),
			"W odbudowie po ataku: zniszczony w 40%%. Produkcja %d%% do końca odbudowy." % Ruins.PRODUCTION_PERCENT,
			"chata drwala produkuje mniej")
	var lines := Hud.card_lines("Zniszczony.\nEpoka II: 120 Dr", "", 200)
	assert_eq(lines, PackedStringArray(["Zniszczony.", "Epoka II: 120 Dr"]), "ruina w osobnej linii nad opisem")
	return true
