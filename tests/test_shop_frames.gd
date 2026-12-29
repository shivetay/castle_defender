extends TestCase
## Sklep w ramkach epoki (#673): wstęga „Targ”, grupy jako rzędy kart w ramce ze wstęgą nazwy, przyciski
## w ramce karty, strzałki przewijania i Zamknij bez nachodzenia na siebie.

const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(400, 180)]


func test_title_and_groups_fit_screen() -> bool:
	for view in VIEWS:
		var title := PixelUi.ribbon_rect(ShopPanel.title_owner(view), ShopPanel.TITLE, true)
		assert_true(title.position.y >= 0, "wstęga Targ w ekranie")
		var shown := ShopPanel.visible_groups(view.y)
		assert_eq(shown, 2, "dwie grupy naraz pod zakładkami (#860)")
		for row in shown:
			var r := ShopPanel.row_rect(view, row)
			var ribbon := PixelUi.ribbon_rect(r, "W".repeat(24))
			assert_eq(r.position, r.position.floor(), "rząd w całych pikselach")
			assert_true(r.position.x >= 12 and r.end.x <= view.x - 12, "karty z dala od krawędzi")
			assert_true(r.end.y <= ShopPanel.list_bottom(view), "rząd nad Zamknij")
			assert_true(ribbon.position.y >= title.end.y, "wstęga grupy pod wstęgą Targ")
			if row > 0:
				assert_true(ribbon.position.y >= ShopPanel.row_rect(view, row - 1).end.y, "wstęga pod poprzednim rzędem")
	return true


func test_card_content_inside_frame() -> bool:
	for view in VIEWS:
		for i in ShopNet.MAX_OFFERS:
			var card := ShopPanel.card_rect(view, 0, i)
			var inner := card.grow(-PixelUi.PANEL_BORDER)
			var button := ShopPanel.button_rect(card)
			var ribbon := PixelUi.ribbon_rect(ShopPanel.row_rect(view, 0), "W".repeat(24))
			assert_true(inner.encloses(button), "przycisk w ramce karty")
			assert_true(button.size.x >= 12 and button.size.y >= 12, "przycisk co najmniej 12×12")
			assert_true(card.position.y + ShopPanel.NAME_Y >= ribbon.end.y, "nazwa oferty pod wstęgą grupy")
			assert_true(card.position.y + ShopPanel.AMOUNT_Y + PixelFont.LINE <= button.position.y, "ilość nad przyciskiem")
			if i > 0:
				assert_true(not card.intersects(ShopPanel.card_rect(view, 0, i - 1)), "karty obok siebie")
	assert_true(ShopPanel.CARD_TEXT_W + 2 * ShopPanel.CARD_PAD <= ShopPanel.CARD_W, "tekst w karcie")
	return true


func test_cards_fill_row() -> bool:
	var wood := ShopNet.Offer.new()
	var general := ShopNet.Offer.new()
	general.kind = ShopNet.Kind.GENERAL
	for view in VIEWS:
		var full := ShopPanel.row_rect(view, 0)
		for offers: Array in [[wood], [wood, wood], [wood, wood, wood], [general], [general, wood], [general, general]]:
			var typed: Array[ShopNet.Offer] = []
			typed.assign(offers)
			var shown := ShopPanel.offer_rects(view, 0, typed).filter(func(r: Rect2) -> bool: return r.size.x > 0)
			assert_eq((shown[0] as Rect2).position, full.position, "pierwsza karta od lewej krawędzi rzędu")
			assert_eq((shown[-1] as Rect2).end, full.end, "ostatnia karta do prawej krawędzi rzędu")
			for i in shown.size():
				var card := shown[i] as Rect2
				var is_general := typed[i].kind == ShopNet.Kind.GENERAL
				var button := ShopPanel.button_rect(card, is_general)
				assert_eq(card, Rect2(card.position.floor(), card.size.floor()), "karta w całych pikselach")
				assert_true(card.grow(-PixelUi.PANEL_BORDER).encloses(button), "przycisk w ramce karty")
				if i > 0:
					assert_eq(card.position.x, (shown[i - 1] as Rect2).end.x + ShopPanel.CARD_GAP, "równy odstęp")
				if is_general:
					assert_true(button.end.x < ShopPanel.portrait_pos(card).x, "przycisk obok portretu")
				else:
					assert_eq(button.end.x, card.end.x - ShopPanel.CARD_PAD, "przycisk w szerokości karty")
		var pair := ShopPanel.offer_rects(view, 0, [wood, wood] as Array[ShopNet.Offer])
		assert_eq(pair[0].size, pair[1].size, "dwie oferty po połowie")
		for res in ShopNet.BOOST_RESOURCES:
			var choice := ShopPanel.choice_rect(pair[0], res)
			assert_eq(choice.size, choice.size.floor(), "wybór surowca w całych pikselach")
			assert_true(ShopPanel.button_rect(pair[0]).encloses(choice), "wybór surowca w przycisku")
	return true


## Stragan: półka, stos, tekst, pinezka i przycisk mieszczą się w ramce i na siebie nie wchodzą.
func test_stall_layout() -> bool:
	var wood := ShopNet.Offer.new()
	for view in VIEWS:
		for offers: Array in [[wood], [wood, wood]]:
			var typed: Array[ShopNet.Offer] = []
			typed.assign(offers)
			for card in ShopPanel.offer_rects(view, 0, typed):
				var inner := card.grow(-PixelUi.PANEL_BORDER)
				var shelf := ShopPanel.shelf_rect(card)
				var text := ShopPanel.stall_text_rect(card)
				var button := ShopPanel.button_rect(card)
				assert_true(ShopPanel.is_stall(card) and inner.encloses(shelf) and inner.encloses(text), "w ramce %s" % card)
				assert_true(not shelf.intersects(text) and not shelf.intersects(button) and not text.intersects(button), "osobno %s" % card)
				assert_true(button.size.x >= ShopPanel.CARD_TEXT_W and button.size.y >= 12, "przycisk nie węższy niż na wąskiej karcie")
				assert_eq(button, Rect2(button.position.floor(), button.size.floor()), "przycisk w całych pikselach")
				var pin := ShopPanel.pin_rect(card)
				assert_true(card.encloses(pin) and not pin.intersects(button), "pinezka obok przycisku")
				for n in range(1, ShopPanel.PILE_MAX + 1):
					var at := ShopPanel.pile_positions(shelf, n)
					assert_eq(at.size(), n, "stos %d" % n)
					for p in at:
						assert_true(shelf.encloses(Rect2(p, Vector2(12, 12))) and p == p.floor(), "stos %d na półce: %s" % [n, p])
						assert_true(p.y >= PixelUi.ribbon_rect(card, "Dary").end.y, "stos %d pod wstęgą grupy: %s" % [n, p])
						assert_eq(at.count(p), 1, "każda sztuka w swoim miejscu")
	assert_true(not ShopPanel.is_stall(ShopPanel.card_rect(Vector2(320, 180), 0, 0)), "trzy w rzędzie bez zmian")
	return true


func test_pile_icons() -> bool:
	var o := ShopNet.Offer.new()
	var last := 0
	for amount: int in [10, 50, 100, 200, 500, 1000, 90000]:
		o.amount = amount
		var n := ShopPanel.pile_icons(o).size()
		assert_true(n >= last and n <= ShopPanel.PILE_MAX, "stos rośnie z ofertą: %d" % amount)
		last = n
	assert_eq(last, ShopPanel.PILE_MAX, "pełny stos")
	o.icon = 3
	assert_eq(ShopPanel.pile_icons(o)[0], 3, "ikona z panelu admina")
	o.icon = -1
	o.kind = ShopNet.Kind.BUNDLE
	o.bundle = [300, 200, 0, 50]
	var mix := ShopPanel.pile_icons(o)
	assert_eq(mix.size(), 6, "pakiet wypełnia półkę")
	assert_true(mix.has(8) and mix.has(9) and mix.has(0) and not mix.has(2), "po trochu z każdego surowca pakietu")
	for kind: int in ShopPanel.HOURGLASS_KINDS:
		o.kind = kind
		o.resource = -1
		assert_eq(ShopPanel.pile_icons(o).size(), 3, "oferta czasu %d" % kind)
	for i in PixelIcons.SHOP_ICONS.size():
		assert_true(PixelIcons.shop_icon_drop(i) <= PixelUi.SHELF_H, "ikona %d staje na półce" % i)
	for key in ShopPanel.PILE_KEYS:
		assert_true(PixelIcons.shop_icon_index(key) >= 0, "ikona %s" % key)
	return true


## Opis skrócenia i ×2 mieści się za klepsydrą także na karcie na pół rzędu.
func test_stall_time_text_fits() -> bool:
	var pair := ShopPanel.offer_rects(Vector2(320, 180), 0, [ShopNet.Offer.new(), ShopNet.Offer.new()] as Array[ShopNet.Offer])
	var room := int(ShopPanel.stall_text_rect(pair[0]).size.x) - PixelIcons.MENU_SIZE - 2
	for text: String in [ShopNet.build_text(90), ShopNet.build_percent_text(25, 15), ShopNet.boost_text(2, 720), ShopNet.boost_text(-1, 60)]:
		assert_true(PixelFont.text_width(text) <= room, "%s (%d z %d)" % [text, PixelFont.text_width(text), room])
	return true


## Nazwy ofert (domyślne i z bazy) mieszczą się za pinezką, a pakiet z czterech surowców do 2000 sztuk w jednym
## wierszu, więc nie zabiera miejsca nazwie. Karta na cały rząd mieści też pięciocyfrowe ilości.
func test_stall_names_and_bundles_fit() -> bool:
	var pair := ShopPanel.offer_rects(Vector2(320, 180), 0, [ShopNet.Offer.new(), ShopNet.Offer.new()] as Array[ShopNet.Offer])
	var one := ShopPanel.offer_rects(Vector2(320, 180), 0, [ShopNet.Offer.new()] as Array[ShopNet.Offer])
	var was := Lang.locale
	Lang.load_translations()
	for card: Rect2 in [pair[0], one[0]]:
		var row := int(ShopPanel.stall_text_rect(card).size.x)
		var name_w := row - ShopPanel.PIN_W
		for lang: String in ["pl", "en"]:
			Lang.locale = lang
			for key: String in [ShopNet.BUNDLE_NAME, ShopNet.BUILD_NAME, ShopNet.BUILD_PERCENT_NAME, ShopNet.BOOST_NAME]:
				var text := Lang.t(key)
				assert_true(PixelFont.text_width(text) <= name_w, "%s (%d z %d)" % [text, PixelFont.text_width(text), name_w])
		for raw: Array in [[300, 200, 200, 50], [1500, 1500, 1500, 100], [1999, 1999, 1999, 99], [2000, 2000, 2000, 100]]:
			var bundle: Array[int] = []
			bundle.assign(raw)
			assert_eq(ShopNet.bundle_lines(bundle, row, name_w).size(), 1, "pakiet %s w jednym wierszu (%d px)" % [raw, row])
	Lang.locale = was
	var big: Array[int] = [12500, 12500, 12500, 150]
	var wide := int(ShopPanel.stall_text_rect(one[0]).size.x)
	assert_eq(ShopNet.bundle_lines(big, wide, wide - ShopPanel.PIN_W).size(), 1, "duży pakiet na cały rząd w jednym wierszu")
	return true


func test_arrows_and_close_apart() -> bool:
	for view in VIEWS:
		var close := ShopPanel.close_rect(view)
		var up := ShopPanel.arrow_up_rect(view)
		var down := ShopPanel.arrow_down_rect(view)
		var title := PixelUi.ribbon_rect(ShopPanel.title_owner(view), ShopPanel.TITLE, true)
		assert_true(not up.intersects(title), "strzałka w górę obok wstęgi Targ")
		assert_true(not down.intersects(close), "strzałka w dół obok Zamknij")
		assert_true(Hud.backdrop_rect(view).encloses(close) and Hud.backdrop_rect(view).encloses(down), "nad dolnym paskiem")
		assert_true(up.end.y <= ShopPanel.LIST_TOP, "strzałka w górę nad listą")
		assert_true(down.position.y >= ShopPanel.row_rect(view, ShopPanel.visible_groups(view.y) - 1).end.y,
				"strzałka w dół pod listą")
	return true
