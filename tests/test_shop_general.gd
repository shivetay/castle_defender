extends TestCase
## Generał ze sklepu (#599): oferta typu GENERAL z katalogu (rodzaj ze sklepu, cena w złocie), karta z portretem
## i „Kup N Zł” albo „Służy”, ukrycie ofert z wyższej epoki, zakup w zamku (złoto, limit 3, bez dubli).

const MAIN := preload("res://scripts/main.gd")
const NOW := 1_000_000_000


func _row(offer: int, general: int, price: int) -> Dictionary:
	return {"group_id": 1, "group_name": "Generałowie", "sort_order": 1, "offer_id": offer, "slot": 1,
			"name": "", "kind": ShopNet.Kind.GENERAL, "general": general, "price_gold": price,
			"cooldown_minutes": 60, "next_available_at": null, "server_now": "2026-12-04T12:00:00+00:00"}


func _offer(general: int, price: int) -> ShopNet.Offer:
	return ShopNet.offer_from(_row(7, general, price), NOW)


func test_general_offer_from_catalog() -> bool:
	var o := _offer(Generals.Kind.SEER, 150)
	assert_true(o != null, "oferta generała ze sklepu")
	assert_eq(o.kind, ShopNet.Kind.GENERAL, "typ GENERAL")
	assert_eq(o.general, Generals.Kind.SEER, "rodzaj")
	assert_eq(o.price_gold, 150, "cena")
	assert_eq(o.name, Generals.full_name(Generals.Kind.SEER), "pusta nazwa: imię i funkcja")
	assert_true(_offer(Generals.Kind.CHIEF, 150) == null, "zwykły generał nie jest na sprzedaż")
	assert_true(_offer(Generals.Kind.SEER, 0) == null, "cena co najmniej 1")
	assert_true(_offer(99, 150) == null, "nieznany rodzaj")
	return true


func test_general_claim_response() -> bool:
	var c := ShopNet.parse_claim({"offer_id": 7, "kind": ShopNet.Kind.GENERAL, "general": Generals.Kind.SEER,
			"price_gold": 150, "claimed_at": "2026-12-04T12:00:00+00:00", "next_available_at": null})
	assert_eq(int(c["general"]), Generals.Kind.SEER, "rodzaj w odpowiedzi")
	assert_eq(int(c["price_gold"]), 150, "cena w odpowiedzi")
	assert_eq(int(c["wait_ms"]), 0, "bez odnowienia")
	assert_true(ShopNet.reward_text(c).contains("Dain"), "tekst nagrody z imieniem")
	for code in ["age_locked", "already_owned", "roster_full", "no_gold", "season_reset_pending"]:
		assert_true(ShopNet.error_text(code) != ShopNet.error_text("nieznany"), "tekst błędu %s" % code)
	return true


func test_card_state_and_label() -> bool:
	var o := _offer(Generals.Kind.SEER, 150)
	var none: Array[int] = [0, 0, 0, 0]
	assert_eq(ShopPanel.card_state(o, NOW, none, none, 0), ShopPanel.CardState.READY, "do kupienia")
	assert_eq(ShopPanel.button_label(ShopPanel.CardState.READY, o, NOW), "Kup 150 Zł", "cena na przycisku")
	assert_eq(ShopPanel.card_state(o, NOW, none, none, 0, true, true), ShopPanel.CardState.OWNED, "już służy")
	assert_eq(ShopPanel.button_label(ShopPanel.CardState.OWNED, o, NOW), ShopPanel.OWNED_LABEL, "Służy")
	assert_eq(ShopPanel.card_state(o, NOW, none, none, 7), ShopPanel.CardState.BUSY, "czeka na serwer")
	return true


## Karta generała jest szersza niż zwykła, ale nie jest straganem: pinezka działa przy lewej ramce, gdzie jest narysowana.
func test_pin_on_general_card() -> bool:
	var view := Vector2(320, 180)
	var group := ShopNet.Group.new()
	group.id = 1
	group.offers.append(_offer(Generals.Kind.SEER, 150))
	var panel := ShopPanel.new()
	panel.open(Economy.new(0))
	panel.set_groups([group] as Array[ShopNet.Group], true)
	panel.select_tab(ShopPanel.Tab.GENERALS)
	var card := ShopPanel.offer_rects(view, 0, group.offers)[0]
	var icon := Rect2(ShopPanel.pin_icon_pos(card, true), Vector2(PixelIcons.PIN_SIZE, PixelIcons.PIN_SIZE))
	assert_eq(icon.position.x, card.position.x + ShopPanel.CARD_PAD, "pinezka przy lewej ramce")
	assert_eq(panel.target_at(icon.get_center(), view), ShopPanel.pin_target(group.offers[0].id), "dotyk pinezki generała")
	panel.free()
	return true


func test_card_layout() -> bool:
	var seer := _offer(Generals.Kind.SEER, 150)
	var wood := ShopNet.Offer.new()
	for view in [Vector2(320, 180), Vector2(400, 180)]:
		var rects := ShopPanel.offer_rects(view, 0, [seer, wood, wood] as Array[ShopNet.Offer])
		var card := rects[0]
		assert_eq(card.size.x, 2.0 * ShopPanel.CARD_W + ShopPanel.CARD_GAP, "generał na dwa miejsca")
		assert_eq(rects[1], ShopPanel.card_rect(view, 0, 2), "zwykła oferta na trzecim miejscu")
		assert_eq(rects[2].size.x, 0.0, "oferta ponad rząd pominięta")
		assert_true(card.end.x <= ShopPanel.row_rect(view, 0).end.x, "karta generała w rzędzie")
		var inner := card.grow(-PixelUi.PANEL_BORDER)
		var button := ShopPanel.button_rect(card, true)
		var portrait := Rect2(ShopPanel.portrait_pos(card), Vector2(PortraitArt.SIZE, PortraitArt.SIZE))
		assert_true(inner.encloses(button), "przycisk w ramce")
		assert_true(inner.encloses(portrait), "portret w ramce")
		assert_true(not button.intersects(portrait), "przycisk obok portretu")
		assert_true(PixelFont.text_width("Kup 9999 Zł") <= int(button.size.x) - 2, "cena mieści się")
		assert_true(portrait.position.x >= card.position.x + ShopPanel.CARD_PAD + ShopPanel.general_text_w(),
				"tekst nie wchodzi na portret")
	for k in Generals.Kind.size():
		if Generals.is_shop(k):
			assert_true(PixelFont.text_width(Generals.MAIN_PERKS[k]) <= ShopPanel.general_text_w(), "cała premia %d" % k)
			assert_true(PixelFont.text_width(Generals.full_name(k)) <= ShopPanel.general_text_w() - ShopPanel.PIN_W,
					"całe imię za pinezką %d" % k)
	return true


func test_higher_age_offers_hidden() -> bool:
	var g := ShopNet.Group.new()
	g.offers = [_offer(Generals.Kind.SEER, 150)] as Array[ShopNet.Offer]
	assert_eq(ShopPanel.for_age([g] as Array[ShopNet.Group], 0).size(), 1, "Wieszcz z epoki I widoczny")
	return true


func test_buy_and_add() -> bool:
	var gens := Generals.new()
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 100
	assert_eq(gens.buy_problem(Generals.Kind.SEER, 150, e), Generals.Result.NO_GOLD, "za mało złota")
	e.amounts[EconomyConfig.Res.GOLD] = 200
	assert_eq(gens.buy_problem(Generals.Kind.SEER, 150, e), Generals.Result.OK, "da się kupić")
	assert_eq(gens.add_bought(Generals.Kind.SEER), Generals.Result.OK, "dopisany")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 200, "cenę zdejmuje serwer (loot_applied), a nie telefon")
	assert_true(gens.has_general(Generals.Kind.SEER), "służy")
	assert_eq(gens.buy_problem(Generals.Kind.SEER, 150, e), Generals.Result.TAKEN, "drugi raz nie")
	assert_eq(gens.add_bought(Generals.Kind.SEER), Generals.Result.TAKEN, "bez dubla")
	assert_eq(gens.add_bought(Generals.Kind.CHIEF), Generals.Result.UNKNOWN, "zwykły nie z Targu")
	var full := Generals.new()
	for k in [Generals.Kind.CHIEF, Generals.Kind.HUNTSMAN, Generals.Kind.MOUND_BUILDER]:
		var g := Generals.General.new()
		g.kind = k
		full.roster.append(g)
	assert_eq(full.buy_problem(Generals.Kind.SEER, 150, e), Generals.Result.FULL, "limit 3")
	assert_eq(full.add_bought(Generals.Kind.SEER), Generals.Result.FULL, "nie ponad limit")
	return true


## Cenę zdejmuje serwer jako stratę w `loot_applied` (poprawka #599): komunikat ma prefiks straty, który gra zamienia
## na „Za generała: ”, i mieści się w pasku.
func test_paid_message() -> bool:
	var text := MAIN.loot_message([0, 0, 0, -150] as Array[int])
	assert_true(text.begins_with(MAIN.LOSS_PREFIX), "cena to strata z serwera")
	var paid: String = MAIN.GENERAL_PAID_PREFIX + text.substr(MAIN.LOSS_PREFIX.length())
	assert_eq(paid, "Za generała: -150 Zł", "komunikat zakupu")
	assert_true(PixelFont.text_width(paid) <= Hud.MESSAGE_MAX_WIDTH, "mieści się w pasku")
	return true
