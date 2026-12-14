extends TestCase
## Kosmetyka w Targu (#1069, ADR 0159): oferta kind 8 z katalogu (element, cena, `owned`), pomijanie złych
## i nieznanych elementów, odpowiedź odbioru, karta w Dekoracjach z podglądem, „Kup N Zł”, „Kupione” i „Załóż”,
## błędy zakupu i komunikat ceny zdjętej przez serwer.

const MAIN := preload("res://scripts/main.gd")
const NOW := 1_000_000_000
const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(400, 180)]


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
		_row(9, ShopNet.COSMETIC_SET, PortraitSets.SHOP_FIRST + PortraitSets.SHOP_COUNT),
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
	assert_eq(ShopPanel.offer_slots(s), 2, "podwójna karta")
	assert_eq(ShopPanel.card_state(s, NOW, none, none, 0), ShopPanel.CardState.READY, "do kupienia")
	assert_eq(ShopPanel.button_label(ShopPanel.CardState.READY, s, NOW), "Kup 250 Zł", "cena na przycisku")
	assert_eq(ShopPanel.card_state(s, NOW, none, none, 7), ShopPanel.CardState.BUSY, "czeka na serwer")
	s.owned = true
	assert_eq(ShopPanel.card_state(s, NOW, none, none, 0), ShopPanel.CardState.OWNED, "kupione")
	assert_eq(ShopPanel.button_label(ShopPanel.CardState.OWNED, s, NOW), ShopPanel.BOUGHT_LABEL, "Kupione, nie Służy")
	return true


## Karta: przycisk, „Załóż” i podgląd z ozdobą w ramce, bez nakładania, cele ≥ 12×12, napisy PL i EN mieszczą się.
func test_card_layout() -> bool:
	var s := _shop_set()
	var wood := ShopNet.Offer.new()
	for view in VIEWS:
		var rects := ShopPanel.offer_rects(view, 0, [s, wood] as Array[ShopNet.Offer])
		var card := rects[0]
		assert_eq(card.size.x, 2.0 * ShopPanel.CARD_W + ShopPanel.CARD_GAP, "kosmetyka na dwa miejsca")
		var inner := card.grow(-PixelUi.PANEL_BORDER)
		var button := ShopPanel.button_rect(card)
		var wear := ShopPanel.wear_rect(card)
		var crest := ShopPanel.crest_rect(card)
		var orn := PortraitOrnaments.rect_under(crest, PortraitOrnaments.CARD, PortraitOrnaments.CARD_DROP)
		assert_eq(crest.position, crest.position.floor(), "podgląd w całych pikselach")
		for r: Rect2 in [button, wear, crest, orn]:
			assert_true(inner.encloses(r), "%s w ramce karty" % str(r))
		for r: Rect2 in [button, wear]:
			assert_true(r.size.x >= 12 and r.size.y >= 12, "przycisk ≥ 12×12")
			assert_true(not r.intersects(crest), "przycisk obok podglądu")
		assert_true(not button.intersects(wear), "Kupione i Załóż obok siebie")
		assert_true(crest.position.x >= card.position.x + ShopPanel.CARD_PAD + ShopPanel.cosmetic_text_w(),
				"tekst nie wchodzi na podgląd")
		assert_true(not ShopPanel.pin_rect(card).intersects(crest), "pinezka obok podglądu")
		for locale: String in ["pl", "en"]:
			if locale == "en":
				Lang.load_translations()
			Lang.locale = locale
			assert_true(PixelFont.text_width(Lang.t(ShopPanel.WEAR_LABEL)) <= int(wear.size.x) - 4, "%s: Załóż" % locale)
			assert_true(PixelFont.text_width(Lang.t(ShopPanel.BOUGHT_LABEL)) <= int(button.size.x) - 4, "%s: Kupione" % locale)
			for label: String in [ShopPanel.COSMETIC_SET_LABEL, ShopPanel.COSMETIC_ORNAMENT_LABEL]:
				assert_true(PixelFont.text_width(Lang.t(label)) <= ShopPanel.cosmetic_text_w(), "%s: %s" % [locale, label])
			for id in PortraitSets.SHOP_COUNT:
				var n := Lang.t(PortraitSets.SHOP_NAMES[id])
				assert_true(PixelFont.text_width(n) <= ShopPanel.cosmetic_text_w() - ShopPanel.PIN_W, "%s: „%s”" % [locale, n])
			Lang.locale = "pl"
	return true


## Kupno: „Kup” wysyła zakup, odpowiedź daje „Kupione” i „Załóż”, który prosi o ekran „Wygląd władcy”; kupiona
## karta nie wysyła drugiego zakupu.
func test_buy_and_wear() -> bool:
	var s := _shop_set()
	var p := _panel([s] as Array[ShopNet.Offer])
	var claims: Array[int] = []
	var looks := [0]
	p.claim_requested.connect(func(id: int) -> void: claims.append(id))
	p.look_requested.connect(func() -> void: looks[0] += 1)
	var view := Vector2(320, 180)
	var card := ShopPanel.offer_rects(view, 0, p.shown_groups()[0].offers)[0]
	assert_eq(p.target_at(ShopPanel.wear_rect(card).get_center(), view), ShopPanel.Target.NONE, "przed zakupem bez Załóż")
	var buy := p.target_at(ShopPanel.button_rect(card).get_center(), view)
	assert_eq(buy, ShopPanel.Target.CARD + 7, "przycisk Kup")
	p.activate(buy)
	assert_eq(claims, [7] as Array[int], "zakup wysłany")
	p.claim_done({"offer_id": 7, "kind": ShopNet.Kind.COSMETIC, "price_gold": 250, "wait_ms": 0}, NOW)
	assert_true(s.owned and p.pending_offer == 0, "kupione")
	assert_true(p.status.begins_with(ShopPanel.BOUGHT_STATUS) and p.status.contains(s.name), "linia z nazwą")
	p.activate(buy)
	assert_eq(claims.size(), 1, "drugi raz bez zakupu")
	assert_eq(p.status, ShopNet.COSMETIC_OWNED, "już masz")
	var wear := p.target_at(ShopPanel.wear_rect(card).get_center(), view)
	assert_eq(wear, ShopPanel.Target.WEAR, "Załóż")
	p.activate(wear)
	assert_eq(looks[0], 1, "otwiera „Wygląd władcy”")
	p.free()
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
