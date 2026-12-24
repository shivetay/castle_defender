extends TestCase
## Kosmetyka w Targu (#1069, ADR 0159): oferta kind 8 z katalogu (element, cena, `owned`), pomijanie złych
## i nieznanych elementów, odpowiedź odbioru, podgląd z ceną i kafelki w Dekoracjach (DecorShop, ADR 0241), „Załóż”,
## dekoracje za pieniądze (BillingNet), błędy zakupu i komunikat ceny zdjętej przez serwer.

const MAIN := preload("res://scripts/main.gd")
const NOW := 1_000_000_000
const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(400, 180)]
const VIEW := Vector2(320, 180)


func _row(offer: int, kind: Variant, item: Variant, price: Variant = 250, owned: Variant = false) -> Dictionary:
	return {"group_id": 1, "group_name": "Kosmetyka", "sort_order": 1, "offer_id": offer, "slot": 1, "name": "",
			"kind": ShopNet.Kind.COSMETIC, "price_gold": price, "cosmetic_kind": kind, "cosmetic_item": item,
			"owned": owned, "cooldown_minutes": 60, "next_available_at": null, "server_now": "2026-12-14T12:00:00+00:00"}


func _shop_set(item: int = 6, owned: bool = false) -> ShopNet.Offer:
	return ShopNet.offer_from(_row(7, ShopNet.COSMETIC_SET, item, 250, owned), NOW)


func _panel(offers: Array[ShopNet.Offer]) -> ShopPanel:
	var p := ShopPanel.new()
	var g := ShopNet.Group.new()
	g.id = 1
	g.name = "Kosmetyka"
	g.offers = offers
	p.open(Economy.new(0))
	p.set_groups([g] as Array[ShopNet.Group], true)
	p.select_tab(ShopPanel.Tab.DECOR)
	return p


## Katalog zakupów z dekoracjami za pieniądze i cenami z Google.
func _paid(owned_flags: Array = [], prices: Dictionary[String, String] = {"deco_banner": "9,99 zł", "deco_ornament": "4,99 zł", "deco_flag": "7,99 zł"},
		pending: bool = false) -> BillingNet.Catalog:
	var c := BillingNet.parse_catalog({"open": true, "google": true, "blocked": false, "offers": [], "decorations": [
		{"kind": "portrait_set", "product_id": "deco_banner", "items": [20, 40], "owned": [], "pending": false},
		{"kind": "portrait_ornament", "product_id": "deco_ornament", "items": [7], "owned": [], "pending": false},
		{"kind": "castle_flag", "product_id": "deco_flag", "items": range(0, 60), "owned": owned_flags, "pending": pending}]})
	c.set_prices(prices)
	return c


func test_offer_from_catalog() -> bool:
	var s := _shop_set(11, true)
	assert_true(s != null, "zestaw ze sklepu")
	assert_eq([s.kind, s.cosmetic_kind, s.cosmetic_item, s.price_gold, s.owned],
			[ShopNet.Kind.COSMETIC, ShopNet.COSMETIC_SET, 11, 250, true], "pola oferty")
	assert_eq(s.name, "Jaskółczy ogon, czerwień i biel", "pusta nazwa: nazwa z katalogu")
	var o := ShopNet.offer_from(_row(8, ShopNet.COSMETIC_ORNAMENT, 2, 150, null), NOW)
	assert_eq([o.cosmetic_kind, o.cosmetic_item, o.price_gold, o.owned], [ShopNet.COSMETIC_ORNAMENT, 2, 150, false],
			"ozdoba, owned null: nie ma")
	assert_eq(o.name, "Skrzyżowane trąby", "nazwa ozdoby")
	assert_eq(o.ready_at_ms, 0, "bez odnowienia")
	var named := _row(9, ShopNet.COSMETIC_SET, 6)
	named["name"] = "Tarcza z ogonem"
	assert_eq(ShopNet.offer_from(named, NOW).name, "Tarcza z ogonem", "nazwa z panelu admina")
	return true


## Zły wiersz znika z katalogu, reszta zostaje: nieznany rodzaj, id poza 0..255, element, którego klient nie umie
## narysować, brak ceny, oferta za reklamę.
func test_bad_rows_skipped() -> bool:
	var bad: Array[Dictionary] = [
		_row(2, "pennant", 0), _row(3, null, 6), _row(4, 6, 6), _row(5, ShopNet.COSMETIC_SET, -1),
		_row(6, ShopNet.COSMETIC_SET, 256), _row(7, ShopNet.COSMETIC_SET, "6"),
		_row(9, ShopNet.COSMETIC_SET, PortraitSets.TOTAL),
		_row(10, ShopNet.COSMETIC_ORNAMENT, PortraitOrnaments.COUNT), _row(11, ShopNet.COSMETIC_SET, 6, 0),
		_row(12, ShopNet.COSMETIC_SET, 6, null),
	]
	for r in bad:
		assert_true(ShopNet.offer_from(r, NOW) == null, "zły wiersz %s pominięty" % str(r["offer_id"]))
	var ad := _row(13, ShopNet.COSMETIC_SET, 6)
	var o := ShopNet.Offer.new()
	assert_true(not ShopNet._reward_into(o, ad, true), "kosmetyka nie za reklamę")
	var rows: Array = bad.duplicate()
	rows.append(_row(20, ShopNet.COSMETIC_SET, 15))
	var groups := ShopNet.parse_catalog(rows, NOW)
	assert_eq(groups.size(), 1, "grupa z dobrym wierszem")
	assert_eq(groups[0].offers.size(), 1, "tylko dobry wiersz")
	assert_eq(groups[0].offers[0].id, 20, "dobry wiersz")
	return true


## Odpowiedź `shop_claim` dla kind 8: kind i cena, bez pól elementu (kontrakt #1078).
func test_claim_response() -> bool:
	var c := ShopNet.parse_claim({"offer_id": 7, "kind": ShopNet.Kind.COSMETIC, "price_gold": 250, "resource": null,
			"amount": null, "claimed_at": "2026-12-14T12:00:00+00:00", "next_available_at": null})
	assert_eq([int(c["kind"]), int(c["price_gold"]), int(c["wait_ms"])], [ShopNet.Kind.COSMETIC, 250, 0], "odbiór")
	assert_eq(ShopNet.reward_text(c), ShopNet.COSMETIC_BOUGHT, "komunikat zakupu")
	assert_true(ShopNet.parse_claim({"offer_id": 7, "kind": ShopNet.Kind.COSMETIC}).is_empty(), "bez ceny: zła odpowiedź")
	for code in ["already_owned", "no_gold", "offer_unavailable"]:
		assert_true(ShopNet.error_text(code) != ShopNet.error_text("nieznany"), "tekst błędu %s" % code)
	return true


func test_card_state_and_labels() -> bool:
	var none: Array[int] = [0, 0, 0, 0]
	var s := _shop_set()
	assert_eq(ShopPanel.category(s), ShopPanel.Tab.DECOR, "zakładka Dekoracje")
	assert_eq(ShopPanel.card_state(s, NOW, none, none, 0), ShopPanel.CardState.READY, "do kupienia")
	assert_eq(ShopPanel.decor_label(ShopPanel.CardState.READY, s), "250 Zł", "cena pod podglądem")
	assert_eq(ShopPanel.card_state(s, NOW, none, none, 7), ShopPanel.CardState.BUSY, "czeka na serwer")
	assert_eq(ShopPanel.decor_label(ShopPanel.CardState.BUSY, s), "...", "w trakcie")
	s.owned = true
	assert_eq(ShopPanel.card_state(s, NOW, none, none, 0), ShopPanel.CardState.OWNED, "kupione")
	assert_eq(ShopPanel.decor_label(ShopPanel.CardState.OWNED, s), ShopPanel.WEAR_LABEL, "Załóż zamiast ceny")
	var g := ShopNet.Group.new()
	g.offers = [s] as Array[ShopNet.Offer]
	assert_true(ShopPanel.tab_groups([g] as Array[ShopNet.Group], ShopPanel.Tab.PINNED,
			[ShopPanel.pin_key(s)] as Array[int]).is_empty(), "kosmetyki nie przypina się")
	return true


## Układ każdej podzakładki: podgląd z nazwą i przyciskiem po lewej, kafelki po prawej, wszystko w całych pikselach,
## bez nakładania, nad Zamknij; cele ≥ 12×12; nazwy i napisy PL i EN mieszczą się.
func test_decor_layout() -> bool:
	for view in VIEWS:
		var row := ShopPanel.row_rect(view, 0)
		var bottom := ShopPanel.list_bottom(view)
		var preview := DecorShop.preview_rect(view)
		var button := DecorShop.button_rect(view)
		var names := DecorShop.name_rect(view, DecorShop.NAME_LINES)
		var crest := DecorShop.crest_rect(view)
		assert_true(preview.grow(-PixelUi.PANEL_BORDER).encloses(button), "przycisk w ramce podglądu")
		assert_true(preview.encloses(crest) and names.position.y >= crest.end.y and names.end.y <= button.position.y,
				"tarcza, nazwa i przycisk jedno pod drugim")
		var orn := PortraitOrnaments.rect_under(crest, DecorShop.ORNAMENT, DecorShop.ORNAMENT_DROP)
		assert_true(preview.encloses(orn) and orn.end.y <= DecorShop.name_rect(view, 1).position.y, "ozdoba nad nazwą")
		assert_true(button.size.x >= 12 and button.size.y >= 12, "przycisk ≥ 12×12")
		assert_true(preview.end.y <= bottom, "podgląd nad Zamknij")
		for s in DecorShop.KINDS.size():
			var tab := DecorShop.sub_rect(view, s, DecorShop.KINDS.size())
			assert_true(tab.size.y >= 12 and tab.end.y < preview.position.y, "podzakładka %d nad treścią" % s)
			assert_true(tab.position.x >= row.position.x and tab.end.x <= row.end.x, "podzakładka %d w szerokości kart" % s)
			var tiles: Array[Rect2] = []
			for i in DecorShop.rows(view, s) * DecorShop.cols(view, s):
				tiles.append(DecorShop.tile_rect(view, s, i))
			assert_true(tiles.size() >= 20, "strona mieści co najmniej 20 elementów rodzaju %d" % s)
			for a in tiles.size():
				var t := tiles[a]
				assert_eq(t.position, t.position.floor(), "kafelek %d w całych pikselach" % a)
				assert_true(t.position.x > preview.end.x and t.end.x <= row.end.x, "kafelek %d na prawo od podglądu" % a)
				assert_true(t.end.y <= bottom, "kafelek %d nad Zamknij" % a)
				assert_true(t.size.x >= 12 and t.size.y >= 12, "cel dotyku")
				for b in range(a + 1, tiles.size()):
					assert_true(not t.intersects(tiles[b]), "kafelki %d i %d osobno" % [a, b])
	Lang.load_translations()
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		var w := int(DecorShop.button_rect(VIEW).size.x) - 4
		assert_true(PixelFont.text_width(Lang.t(ShopPanel.WEAR_LABEL)) <= w, "%s: Załóż" % locale)
		assert_true(PixelFont.text_width(Lang.t(ShopPanel.PRICE_LABEL) % 99999) <= w, "%s: cena" % locale)
		for label in DecorShop.LABELS:
			assert_true(PixelFont.text_width(Lang.t(label)) <= int(DecorShop.sub_rect(VIEW, 0, 3).size.x) - 4,
					"%s: podzakładka %s" % [locale, label])
		for kind in DecorShop.KINDS:
			for item in 256:
				var o := BillingNet.decoration_offer(kind, item)
				if o == null:
					continue
				var all := PixelFont.wrap(o.name, DecorShop.PREVIEW_W - 2 * PixelUi.PANEL_BORDER)
				assert_true(all.size() <= DecorShop.NAME_LINES, "%s: nazwa „%s” w dwóch liniach" % [locale, o.name])
				for line in all:
					assert_true(PixelFont.text_width(line) <= DecorShop.PREVIEW_W - 2 * PixelUi.PANEL_BORDER, "%s: „%s”" % [locale, line])
	Lang.locale = "pl"
	return true


## Lista podzakładki: najpierw za pieniądze, po nich za złoto; przewijanie po rzędzie, wybór kafelka do podglądu.
func test_paid_first_then_gold() -> bool:
	var p := ShopPanel.new()
	var rows: Array = []
	for i in 5:
		var r := _row(10 + i, ShopNet.COSMETIC_SET, 6 + i)
		r["group_id"] = 1 + i / 3
		r["slot"] = 1 + i % 3
		rows.append(r)
	p.open(Economy.new(0))
	p.set_groups(ShopNet.parse_catalog(rows, NOW), true)
	p.select_tab(ShopPanel.Tab.DECOR)
	assert_true(p.grid_mode(), "Dekoracje mają kafelki")
	assert_eq(p.shown_subs(), [0] as Array[int], "bez katalogu Google tylko rodzaj z elementami za złoto")
	p.set_paid(_paid([], {"deco_banner": "9,99 zł"}))
	assert_eq(p.shown_subs(), [0] as Array[int], "rodzaj bez ceny z Google się nie pokazuje")
	p.set_paid(_paid([3]))
	assert_eq(p.shown_subs(), [0, 1, 2] as Array[int], "wszystkie rodzaje")
	var items: Array[int] = []
	for o in p.decor_offers(0):
		items.append(o.cosmetic_item)
	assert_eq(items, [20, 40, 6, 7, 8, 9, 10] as Array[int], "za pieniądze, potem złoto z obu grup")
	assert_eq(p.selected_item().cosmetic_item, 20, "podgląd: pierwszy")
	var t := p.target_at(DecorShop.tile_rect(VIEW, 0, 3).get_center(), VIEW)
	assert_eq(t, ShopPanel.Target.TILE + 3, "dotknięcie kafelka")
	p.activate(t)
	assert_eq(p.selected_item().cosmetic_item, 7, "wybrany w podglądzie")
	assert_eq(p.target_at(DecorShop.button_rect(VIEW).get_center(), VIEW), ShopPanel.Target.CARD + 11, "cena w złocie")
	var flags := p.target_at(DecorShop.sub_rect(VIEW, 2, 3).get_center(), VIEW)
	assert_eq(flags, ShopPanel.Target.SUB + 2, "podzakładka flag")
	p.activate(flags)
	assert_eq(p.active_sub(), 2, "flagi zamku")
	p.scroll(99)
	assert_true(p.first > 0 and p.first == p._max_first(), "nie dalej niż ostatni rząd")
	var last := DecorShop.cols(VIEW, 2) * p.first
	assert_eq(p.target_at(DecorShop.tile_rect(VIEW, 2, 0).get_center(), VIEW), ShopPanel.Target.TILE + last, "kafelek po przewinięciu")
	p.activate(ShopPanel.Target.SUB + 0)
	assert_eq([p.first, p.selected_item().cosmetic_item], [0, 7], "podzakładka od góry, wybór zostaje")
	p.select_tab(ShopPanel.Tab.RESOURCES)
	assert_true(not p.grid_mode(), "inne zakładki bez kafelków dekoracji")
	p.free()
	return true


## Dekoracja za pieniądze: jeden produkt na rodzaj, więc kupno trafia w wybrany element; posiadana ma „Załóż”,
## a płatność w toku wstrzymuje cały rodzaj.
func test_buy_with_money() -> bool:
	var p := _panel([] as Array[ShopNet.Offer])
	p.google_linked = true
	p.set_paid(_paid([3]))
	var asked: Array[String] = []
	var looks: Array[String] = []
	p.pay_requested.connect(func(o: ShopNet.Offer) -> void: asked.append(o.pay_key()))
	p.look_requested.connect(func(kind: String) -> void: looks.append(kind))
	p.activate(ShopPanel.Target.SUB + 2)
	p.activate(ShopPanel.Target.TILE + 5)
	var button := DecorShop.button_rect(VIEW).get_center()
	p.activate(p.target_at(button, VIEW))
	assert_eq(p.confirm_pay.pay_key(), "deco_flag:5", "okienko tej flagi")
	var lines := p.pay_lines(p.confirm_pay)
	assert_eq([lines[0], lines[1]], [CastleFlags.name_of(5), "Kupić za 7,99 zł?"], "nazwa i cena")
	p.activate(p.target_at(ShopPanel.confirm_buy_rect(VIEW).get_center(), VIEW))
	assert_eq(asked, ["deco_flag:5"] as Array[String], "zakup wybranej flagi")
	assert_eq(p.decor_state(p.selected_item()), ShopPanel.CardState.BUSY, "czeka tylko ona")
	p.activate(ShopPanel.Target.TILE + 6)
	assert_eq(p.decor_state(p.selected_item()), ShopPanel.CardState.READY, "inna flaga tego produktu nie czeka")
	p.pay_done("")
	p.activate(ShopPanel.Target.TILE + 3)
	assert_eq(p.target_at(button, VIEW), ShopPanel.Target.WEAR, "posiadana: Załóż")
	p.activate(ShopPanel.Target.WEAR)
	assert_eq(looks, [ShopNet.COSMETIC_FLAG] as Array[String], "otwiera wybór flagi")
	p.set_paid(_paid([3], {"deco_flag": "7,99 zł"}, true))
	p.activate(ShopPanel.Target.TILE + 5)
	assert_eq(p.decor_state(p.selected_item()), ShopPanel.CardState.PAYMENT, "płatność za inną flagę w toku")
	p.free()
	return true


## Kupno za złoto: cena pod podglądem wysyła zakup, odpowiedź daje „Załóż” w tym miejscu, który prosi o ekran „Wygląd władcy”;
## kupiony element nie wysyła drugiego zakupu.
func test_buy_and_wear() -> bool:
	var s := _shop_set()
	var p := _panel([s] as Array[ShopNet.Offer])
	var claims: Array[int] = []
	var looks: Array[String] = []
	p.claim_requested.connect(func(id: int) -> void: claims.append(id))
	p.look_requested.connect(func(kind: String) -> void: looks.append(kind))
	var view := VIEW
	var button := DecorShop.button_rect(view).get_center()
	var buy := p.target_at(button, view)
	assert_eq(buy, ShopPanel.Target.CARD + 7, "przycisk ceny")
	p.activate(buy)
	assert_true(claims.is_empty() and p.confirm_offer == 7, "cena najpierw pyta")
	p.activate(p.target_at(ShopPanel.confirm_buy_rect(view).get_center(), view))
	assert_eq(claims, [7] as Array[int], "Kup wysyła zakup")
	assert_eq(p.confirm_offer, 0, "okienko zamknięte")
	p.claim_done({"offer_id": 7, "kind": ShopNet.Kind.COSMETIC, "price_gold": 250, "wait_ms": 0}, NOW)
	assert_true(s.owned and p.pending_offer == 0, "kupione")
	assert_true(p.status.begins_with(ShopPanel.BOUGHT_STATUS) and p.status.contains(s.name), "linia z nazwą")
	p.activate(buy)
	assert_eq(claims.size(), 1, "drugi raz bez zakupu")
	assert_eq(p.status, ShopNet.COSMETIC_OWNED, "już masz")
	var wear := p.target_at(button, view)
	assert_eq(wear, ShopPanel.Target.WEAR, "Załóż w miejscu ceny")
	p.activate(wear)
	assert_eq(looks, [ShopNet.COSMETIC_SET] as Array[String], "otwiera „Wygląd władcy”")
	p.free()
	return true


## Potwierdzenie: Anuluj i dotknięcie poza okienkiem nic nie kupują, a pod okienko nic nie przechodzi.
func test_confirm_cancel() -> bool:
	var p := _panel([_shop_set()] as Array[ShopNet.Offer])
	var claims: Array[int] = []
	p.claim_requested.connect(func(id: int) -> void: claims.append(id))
	var view := Vector2(320, 180)
	var close := ShopPanel.close_rect(view).get_center()
	var button := DecorShop.button_rect(view).get_center()
	p.activate(p.target_at(button, view))
	assert_eq(p.target_at(ShopPanel.confirm_cancel_rect(view).get_center(), view), ShopPanel.Target.CONFIRM_CANCEL, "Anuluj")
	for at: Vector2 in [button, close, Vector2(2, 2)]:
		assert_eq(p.target_at(at, view), ShopPanel.Target.CONFIRM_OUTSIDE, "poza okienkiem %s" % at)
	p.activate(ShopPanel.Target.CONFIRM_CANCEL)
	assert_true(claims.is_empty() and p.confirm_offer == 0, "Anuluj zamyka bez zakupu")
	assert_eq(p.target_at(close, view), ShopPanel.Target.CLOSE, "po zamknięciu Zamknij znów działa")
	p.activate(p.target_at(button, view))
	p.activate(p.target_at(button, view))
	assert_true(claims.is_empty() and p.confirm_offer == 0, "dotknięcie poza okienkiem zamyka bez zakupu")
	p.free()
	return true


## Okienko mieści się w liście, przyciski ≥12×12 w ramce, a nazwa i pytanie mieszczą się po polsku i angielsku.
func test_confirm_layout() -> bool:
	for view: Vector2 in [Vector2(320, 180), Vector2(400, 180), Vector2(320, 240)]:
		var box := ShopPanel.confirm_rect(view)
		assert_true(box.position.y >= ShopPanel.LIST_TOP and box.end.y <= ShopPanel.list_bottom(view), "w liście %s" % view)
		assert_eq(box.position, box.position.floor(), "całe piksele")
		var inner := box.grow(-PixelUi.PANEL_BORDER)
		for r: Rect2 in [ShopPanel.confirm_buy_rect(view), ShopPanel.confirm_cancel_rect(view)]:
			assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku %s" % r)
			assert_true(inner.encloses(r), "przycisk w ramce %s" % r)
		assert_true(not ShopPanel.confirm_buy_rect(view).intersects(ShopPanel.confirm_cancel_rect(view)), "rozłączne")
	var text_w := int(ShopPanel.CONFIRM_SIZE.x) - 2 * (PixelUi.PANEL_BORDER + 2)
	var was := Lang.locale
	Lang.load_translations()
	for lang: String in ["pl", "en"]:
		Lang.locale = lang
		for item in range(PortraitSets.SHOP_FIRST, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT):
			var o := _shop_set(item)
			o.price_gold = 9999
			for line in ShopPanel.confirm_lines(o):
				assert_true(PixelFont.text_width(line) <= text_w, "%s mieści się: %s" % [lang, line])
		for label: String in [ShopPanel.CONFIRM_BUY_LABEL, ShopPanel.CONFIRM_CANCEL_LABEL]:
			assert_true(PixelFont.text_width(Lang.t(label)) <= int(ShopPanel.CONFIRM_BUTTON.x) - 4, "%s napis %s" % [lang, label])
	Lang.locale = "en"
	assert_eq(ShopPanel.confirm_lines(_shop_set())[1], "Buy for 250 Gd?", "pytanie po angielsku")
	Lang.locale = was
	assert_eq(ShopPanel.confirm_lines(_shop_set())[1], "Kupić za 250 Zł?", "pytanie z ceną")
	return true


## Błędy: `already_owned` daje „Kupione” (np. element od admina), brak złota i zniknięta oferta tylko komunikat.

func test_claim_errors() -> bool:
	var s := _shop_set()
	var p := _panel([s] as Array[ShopNet.Offer])
	for code in ["no_gold", "offer_unavailable"]:
		p.pending_offer = 7
		p.claim_failed(code)
		assert_eq(p.status, ShopNet.error_text(code), "komunikat %s" % code)
		assert_true(not s.owned and p.pending_offer == 0, "%s: dalej do kupienia" % code)
	p.pending_offer = 7
	p.claim_failed("already_owned")
	assert_true(s.owned, "już ma: Kupione")
	assert_eq(p.status, ShopNet.COSMETIC_OWNED, "komunikat o kosmetyce, nie o generale")
	p.free()
	return true


## Cenę zdejmuje serwer jako stratę w `loot_applied`: gra zamienia prefiks straty na „Za wygląd: ”.
func test_paid_message() -> bool:
	var text := MAIN.loot_message([0, 0, 0, -250] as Array[int])
	assert_true(text.begins_with(MAIN.LOSS_PREFIX), "cena to strata z serwera")
	var paid: String = MAIN.COSMETIC_PAID_PREFIX + text.substr(MAIN.LOSS_PREFIX.length())
	assert_eq(paid, "Za wygląd: -250 Zł", "komunikat zakupu")
	assert_true(PixelFont.text_width(paid) <= Hud.MESSAGE_MAX_WIDTH, "mieści się w pasku")
	return true
