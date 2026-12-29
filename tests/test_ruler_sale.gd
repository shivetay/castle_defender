extends TestCase
## Sprzedaż Jarla i Konunga (#1217, ADR 0192) oraz portretów Mieszka i Jana (#1357) w kliencie: oferta z katalogu zakupów, przebieg zakupu bez złota, zakładka
## Władcy z kafelkami i oknem, która istnieje tylko w czasie sprzedaży. Władcę przyznaje wyłącznie serwer.

const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(384, 180), Vector2(427, 180)]
const T := ShopPanel.Tab
const C := ShopPanel.CardState
const INTENT := "11111111-2222-4333-8444-555555555555"


func _row(ruler: String, extra: Dictionary = {}) -> Dictionary:
	var r := {"offer_id": 21 + Rulers.VIKINGS.find(ruler), "group_id": 12, "group_name": "Wikingowie", "group_icon": null, "slot": 1,
			"name": "Oferta", "icon": null, "product_id": "ruler_" + ruler, "gold": null, "weekly_limit": null, "weekly_used": 0,
			"ruler": ruler, "owned": false, "pending": false}
	r.merge(extra, true)
	return r


## Oferta portretu `letter` władcy; `second`: gracz ma już władcę i dostaje tańszy produkt.
func _portrait_row(ruler: String, letter: String, second: bool = false, extra: Dictionary = {}) -> Dictionary:
	var item := Rulers.portrait_item(ruler, BillingNet.PORTRAIT_LETTERS.find(letter))
	var r := _row(ruler, {"offer_id": 30 + item, "group_id": 13 + Rulers.CASTLE_RULERS.find(ruler),
			"product_id": "%s_%s_%s" % ["portrait" if second else "ruler", ruler, letter], "portrait": item % 2})
	r.merge(extra, true)
	return r


func _polish_rows() -> Array:
	return [_portrait_row(Rulers.MIESZKO, "a"), _portrait_row(Rulers.MIESZKO, "b"), _portrait_row(Rulers.JAN, "a"),
			_portrait_row(Rulers.JAN, "b")]


func _gold_row() -> Dictionary:
	return {"offer_id": 5, "group_id": 9, "group_name": "Skarbiec", "slot": 1, "name": "Mieszek", "product_id": "gold_150",
			"gold": 150, "weekly_limit": 6, "weekly_used": 0}


func _catalog(rows: Array, extra: Dictionary = {}) -> BillingNet.Catalog:
	var d := {"open": true, "google": true, "blocked": false, "season_used": 1000, "season_limit": 1000, "offers": rows}
	d.merge(extra, true)
	var c := BillingNet.parse_catalog(d)
	var prices: Dictionary[String, String] = {}
	for product in c.product_ids():
		prices[product] = "9,99 PLN" if product.begins_with(BillingNet.PORTRAIT_PRODUCT) else "19,99 PLN"
	c.set_prices(prices)
	return c


func _panel(rows: Array, extra: Dictionary = {}) -> ShopPanel:
	var p := ShopPanel.new()
	p.open(Economy.new(0))
	p.set_groups([] as Array[ShopNet.Group], true)
	p.google_linked = true
	p.set_paid(_catalog(rows, extra))
	p.select_tab(T.RULERS)
	return p


func _tap_tile(p: ShopPanel, i: int) -> void:
	var view := VIEWS[0]
	p.activate(p.target_at(RulerOfferCard.tile_rect(view, i, p.ruler_offers().size()).get_center(), view))


func test_offer_contract() -> bool:
	var o := BillingNet.offer_from(_row(Rulers.JARL, {"owned": true, "pending": true}))
	assert_eq([o.ruler, o.amount, o.product, o.name, o.owned, o.payment_pending], ["jarl", 0, "ruler_jarl", "Jarl", true, true], "oferta")
	for bad: Dictionary in [{"ruler": "konung"}, {"ruler": "wojewoda"}, {"product_id": "gold_50"}, {"ruler": ""}, {"offer_id": 0},
			{"product_id": "ruler_wojewoda", "ruler": "wojewoda"}]:
		assert_true(BillingNet.offer_from(_row(Rulers.JARL, bad)) == null, "zły wiersz %s" % bad)
	assert_true(BillingNet.offer_from(_row(Rulers.JARL, {"ruler": null})) == null, "produkt władcy bez władcy i złota")
	assert_eq(_catalog([_row(Rulers.KONUNG), _gold_row(), _row(Rulers.JARL)]).rulers(), Rulers.VIKINGS, "władcy na sprzedaż")
	var unpriced := _catalog([_row(Rulers.JARL)])
	unpriced.set_prices({} as Dictionary[String, String])
	assert_true(unpriced.rulers().is_empty(), "bez ceny z Google nic nie widać")
	var start := {"intent_id": INTENT, "product_id": "ruler_jarl", "account_id": "a".repeat(64), "gold": 0}
	assert_eq(BillingNet.parse_start(start).get("gold"), 0, "zgoda na władcę bez złota")
	start.erase("gold")
	assert_true(BillingNet.parse_start(start).is_empty(), "zgoda bez pola gold jest zła")
	return true


## Portret (#1357): osiem produktów, wariant i władca z produktu muszą zgadzać się z wierszem.
func test_portrait_contract() -> bool:
	var o := BillingNet.offer_from(_portrait_row(Rulers.JAN, "b"))
	assert_eq([o.ruler, o.portrait, o.ruler_owned, o.product, o.name], ["jan", 1, false, "ruler_jan_b", "Jan III"], "pełny produkt")
	o = BillingNet.offer_from(_portrait_row(Rulers.MIESZKO, "a", true, {"owned": true}))
	assert_eq([o.ruler, o.portrait, o.ruler_owned, o.owned], ["mieszko", 0, true, true], "tańszy produkt")
	for bad: Dictionary in [{"portrait": 1}, {"portrait": null}, {"ruler": "jan"}, {"product_id": "ruler_mieszko"},
			{"product_id": "ruler_mieszko_c"}, {"product_id": "portrait_jarl_a", "ruler": "jarl"},
			{"product_id": "ruler_jarl_a", "ruler": "jarl"}, {"product_id": "gold_mieszko_a"}]:
		assert_true(BillingNet.offer_from(_portrait_row(Rulers.MIESZKO, "a", false, bad)) == null, "zły wiersz %s" % bad)
	assert_eq(_catalog(_polish_rows()).rulers(), [Rulers.MIESZKO, Rulers.JAN] as Array[String], "władcy na sprzedaż")
	assert_eq([BillingNet.ruler_title("ruler_jan_a"), BillingNet.ruler_title("portrait_jan_b")], ["Jan III", "Jan III, portret"], "nazwa zakupu")
	for code: String in BillingNet.PORTRAIT_TEXT:
		assert_true(BillingNet.text(code, "portrait_jan_b").contains("portret"), "portret: %s" % code)
	return true


## Cztery oferty na stronie; piąta przechodzi na drugą, a dotyk kafelka zawsze otwiera swoją ofertę.
func test_pages() -> bool:
	var view := VIEWS[0]
	var p := _panel(_polish_rows())
	p.scroll(1)
	assert_eq([p.ruler_page().size(), p.first], [4, 0], "cztery portrety: jedna strona bez strzałek")
	p.set_paid(_catalog(_polish_rows() + [_row(Rulers.JARL), _row(Rulers.KONUNG)]))
	p.scroll(1)
	assert_eq([p.ruler_page().size(), p.first], [2, 1], "sześć ofert: druga strona")
	var second := p.ruler_page()[1]
	p.activate(p.target_at(RulerOfferCard.tile_rect(view, 1, 2).get_center(), view))
	assert_true(p.confirm_pay == second, "kafelek z drugiej strony")
	p.activate(ShopPanel.Target.CONFIRM_CANCEL)
	p.set_paid(_catalog(_polish_rows()))
	assert_eq(p.first, 0, "mniej ofert: powrót na pierwszą stronę")
	p.free()
	return true


func test_texts_by_product() -> bool:
	for code: String in BillingNet.RULER_TEXT:
		assert_true(BillingNet.text(code, "ruler_jarl").contains("władca"), "władca: %s" % code)
		assert_true(BillingNet.text(code, "gold_150").contains("złoto"), "złoto: %s" % code)
	assert_eq(BillingNet.text("canceled", "ruler_jarl"), BillingNet.text("canceled"), "reszta wspólna")
	return true


func test_tab_only_on_sale() -> bool:
	var p := _panel([_gold_row()])
	assert_true(not p.rulers_on_sale(), "samo złoto: bez zakładki")
	p.set_paid(_catalog([_row(Rulers.JARL), _gold_row()]))
	p.select_tab(T.RULERS)
	assert_eq([p.rulers_on_sale(), p.ruler_offers().size()], [true, 1], "sprzedaż: zakładka z władcą, bez złota")
	p.set_paid(null)
	assert_eq(p.tab, T.RESOURCES, "koniec sprzedaży: zakładka znika")
	p.set_paid(_catalog([_row(Rulers.JARL)]))
	p.select_tab(T.RULERS)
	p.open(Economy.new(0))
	assert_eq(p.tab, T.RESOURCES, "nowe otwarcie czeka na katalog")
	p.open_merchant(Economy.new(0))
	p.set_paid(_catalog([_row(Rulers.JARL)]))
	assert_true(not p.rulers_on_sale(), "wóz kupca bez władców")
	p.free()
	return true


func test_buy_from_window() -> bool:
	var view := VIEWS[0]
	var p := _panel([_row(Rulers.JARL), _row(Rulers.KONUNG)])
	var paid: Array = []
	p.pay_requested.connect(func(o: ShopNet.Offer) -> void: paid.append(o.product))
	_tap_tile(p, 1)
	assert_true(p.confirm_pay != null and p.confirm_pay.ruler == Rulers.KONUNG and paid.is_empty(), "kafelek otwiera okno")
	var inside := RulerOfferCard.window_rect(view).position + Vector2(20, 20)
	assert_eq(p.target_at(inside, view), ShopPanel.Target.NONE, "dotyk osady nic nie robi")
	p.activate(p.target_at(RulerOfferCard.cancel_rect(view).get_center(), view))
	assert_true(p.confirm_pay == null and paid.is_empty(), "Anuluj")
	_tap_tile(p, 1)
	p.activate(p.target_at(RulerOfferCard.buy_rect(view).get_center(), view))
	assert_eq([paid, p.paying], [["ruler_konung"], "ruler_konung"], "cena w oknie płaci mimo pełnego limitu złota")
	_tap_tile(p, 0)
	assert_true(p.confirm_pay == null, "w trakcie zakupu Targ czeka")
	p.free()
	return true


func test_login_and_states() -> bool:
	var view := VIEWS[0]
	var p := _panel([_row(Rulers.JARL)])
	p.google_linked = false
	var logins: Array = []
	p.login_requested.connect(func(o: ShopNet.Offer) -> void: logins.append(o.product))
	_tap_tile(p, 0)
	assert_true(p.confirm_pay != null and logins.is_empty(), "okno także bez konta Google")
	p.activate(p.target_at(RulerOfferCard.buy_rect(view).get_center(), view))
	assert_eq(logins, ["ruler_jarl"], "zapłata prosi o logowanie")
	p.pay_done("")
	p.google_linked = true
	p.ask_pay("ruler_jarl")
	assert_true(p.confirm_pay != null, "po logowaniu wraca okno")
	p.free()
	for c: Array in [[{"owned": true}, {}, C.OWNED, "Posiadasz", "already_owned"], [{"pending": true}, {}, C.PAYMENT, "W toku", "purchase_pending"],
			[{}, {"blocked": true}, C.BLOCKED, "Zablokowane", "purchases_blocked"],
			[{"owned": true}, {"blocked": true}, C.OWNED, "Posiadasz", "already_owned"]]:
		p = _panel([_row(Rulers.JARL, c[0] as Dictionary)], c[1] as Dictionary)
		var out: Array = []
		p.pay_requested.connect(func(o: ShopNet.Offer) -> void: out.append(o.product))
		p.long_text.connect(func(text: String) -> void: out.append(text))
		var o := p.ruler_offers()[0]
		assert_eq([p.pay_state(o), ShopPanel.button_label(p.pay_state(o), o, 0)], [c[2], c[3]], "stan %s" % c[3])
		_tap_tile(p, 0)
		p.activate(ShopPanel.Target.CONFIRM_BUY)
		assert_true(out.is_empty() and p.status == BillingNet.text(c[4] as String) or out == [BillingNet.text(c[4] as String)],
				"powód zamiast zapłaty: %s" % c[4])
		p.free()
	return true


func test_layout_and_texts_fit() -> bool:
	var was := Lang.locale
	Lang.load_translations()
	for view in VIEWS:
		var close := ShopPanel.close_rect(view)
		for count: int in [1, 2, RulerOfferCard.PER_PAGE]:
			for i in count:
				var tile := RulerOfferCard.tile_rect(view, i, count)
				assert_true(tile.position.y >= ShopPanel.LIST_TOP and tile.end.y <= close.position.y, "kafelek nad Zamknij")
				assert_true(tile.position.x >= ShopPanel.cards_left(view) and tile.encloses(RulerOfferCard.tile_button_rect(tile)), "kafelek")
		var box := RulerOfferCard.window_rect(view)
		assert_true(Rect2(Vector2.ZERO, view).encloses(box), "okno na ekranie")
		var buy := RulerOfferCard.buy_rect(view)
		var cancel := RulerOfferCard.cancel_rect(view)
		assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(buy.merge(cancel)) and not buy.intersects(cancel), "przyciski w oknie")
		assert_true(buy.size.x >= 12 and buy.size.y >= 12, "cel dotyku")
		assert_true(RulerOfferCard.INFO_Y + box.position.y >= box.position.y + RulerOfferCard.SCENE_AT.y + RulerScene.SIZE.y + 2, "tekst pod osadą")
		assert_true(box.position.y + RulerOfferCard.INFO_Y + 2 * RulerOfferCard.INFO_STEP + PixelFont.LINE <= buy.position.y, "tekst nad przyciskami")
	assert_true(RulerOfferCard.SCENE_AT.x + RulerScene.SIZE.x < RulerOfferCard.SIDE_X, "osada obok perka")
	for lang: String in ["pl", "en"]:
		Lang.locale = lang
		var tabs := ShopPanel.tab_rects(VIEWS[0], true)
		assert_eq(tabs.size(), T.size(), "wszystkie zakładki")
		assert_true(tabs[-1].end.x <= ShopPanel.cards_left(VIEWS[0]) + ShopPanel.row_width(), "%s zakładki w rzędzie" % lang)
		for i in range(1, tabs.size()):
			assert_true(PixelFont.text_width(Lang.t(ShopPanel.TAB_LABELS[i])) <= int(tabs[i].size.x) - 4, "%s zakładka %d" % [lang, i])
			assert_true(tabs[i].position.x >= tabs[i - 1].end.x, "zakładki obok siebie")
		var no_rulers := ShopPanel.tab_rects(VIEWS[0])
		for i in range(1, no_rulers.size()):
			assert_true(PixelFont.text_width(Lang.t(ShopPanel.TAB_LABELS[i])) <= int(no_rulers[i].size.x) - 4, "%s bez Władców: zakładka %d" % [lang, i])
		var side := int(RulerOfferCard.WINDOW.x) - RulerOfferCard.SIDE_X - PixelUi.PANEL_BORDER
		for ruler: String in Rulers.VIKINGS + [Rulers.MIESZKO, Rulers.JAN]:
			assert_true(PixelFont.text_width(Rulers.ruler_name(ruler)) <= int(RulerOfferCard.TILE.x) - 6, "nazwa %s" % ruler)
			assert_eq(Rulers.innate_perk(ruler).split(", ").size(), 2, "%s plus i minus %s" % [lang, ruler])
			for line in RulerOfferCard.perk_lines(ruler):
				assert_true(PixelFont.text_width(line) <= side, "%s: %s" % [lang, line])
		for line in RulerOfferCard.INFO + RulerOfferCard.INFO_PORTRAIT + RulerOfferCard.INFO_SECOND:
			assert_true(PixelFont.text_width(Lang.t(line)) <= int(RulerOfferCard.WINDOW.x) - 16, "%s: %s" % [lang, line])
			assert_true(lang == "pl" or Lang.t(line) != line, "tłumaczenie: %s" % line)
		for label: String in ["12999,99 HUF", Lang.t("Posiadasz"), Lang.t("W toku"), Lang.t("Zablokowane")]:
			assert_true(PixelFont.text_width(label) <= int(RulerOfferCard.tile_button_rect(Rect2(Vector2.ZERO, RulerOfferCard.TILE)).size.x) - 2,
					"%s przycisk: %s" % [lang, label])
		for code: String in BillingNet.RULER_TEXT:
			assert_true(PixelFont.text_width(BillingNet.text(code, "ruler_jarl")) <= Hud.MESSAGE_MAX_WIDTH, "%s pasek %s" % [lang, code])
		for code: String in BillingNet.PORTRAIT_TEXT:
			assert_true(PixelFont.text_width(BillingNet.text(code, "portrait_jan_a")) <= Hud.MESSAGE_MAX_WIDTH, "%s pasek portretu %s" % [lang, code])
	Lang.locale = was
	return true


func test_village_is_complete_and_stable() -> bool:
	for ruler in Rulers.CASTLE_RULERS:
		var g := RulerScene.village(ruler)
		var walls := 2 * (RulerScene.CELLS.x + RulerScene.CELLS.y) - 4 - RulerScene.GATE.size.x
		assert_eq(g.buildings.size(), walls + 1 + RulerScene.BUILDINGS.size(), "każdy budynek stoi")
		assert_eq([g.ruler, g.buildings], [ruler, RulerScene.village(ruler).buildings], "ta sama osada")
		for id: int in g.buildings:
			assert_true(not Rulers.forbids(ruler, g.kinds[id], g.levels[id]), "bez budynków zakazanych władcy")
	return true


## Władcę przyznaje serwer: po zakupie gra tylko pobiera stan władców.
func test_ruler_only_from_server() -> bool:
	var body := FileAccess.get_file_as_string("res://scripts/main.gd").get_slice("func _on_purchase_settled", 1).get_slice("\nfunc ", 0)
	assert_true(body.contains("net.load_rulers()") and not body.contains("vikings"), "stan władców z serwera")
	return true
