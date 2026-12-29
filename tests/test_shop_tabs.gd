extends TestCase
## Zakładki kategorii Targu (#860): kategoria oferty z jej typu (Surowce, Złoto, Czas, Dekoracje, Generałowie), filtr grup
## (grupa mieszana pokazuje w zakładce tylko pasujące oferty), przypięte oferty gracza (zakładka z pinezką, najwyżej
## ShopPanel.MAX_PINS, zapis w profilu telefonu), zakładka przy otwarciu i układ zakładek i pinezek na 320×180.

const NOW := 1_000_000_000
const PROFILE := "user://test_shop_pins_profile.json"
const R := EconomyConfig.Res
const T := ShopPanel.Tab
const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(384, 180), Vector2(427, 180)]


func _row(group: int, offer: int, slot: int, extra: Dictionary) -> Dictionary:
	var r := {"group_id": group, "group_name": "Grupa %d" % group, "sort_order": group, "offer_id": offer,
			"slot": slot, "name": "Oferta %d" % offer, "resource": R.WOOD, "amount": 100, "cooldown_minutes": 60,
			"next_available_at": null, "server_now": "2026-12-07T12:00:00.000000+00:00"}
	r.merge(extra, true)
	return r


## Grupa 1: drewno, złoto i wóz; grupa 2: generał ze sklepu; grupa 3: skrócenie budowy.
func _catalog() -> Array[ShopNet.Group]:
	return ShopNet.parse_catalog([
		_row(1, 10, 1, {}),
		_row(1, 11, 2, {"resource": R.GOLD, "amount": 50}),
		_row(1, 12, 3, {"kind": ShopNet.Kind.BUNDLE, "resource": null, "amount": null, "bundle": [100, 100, 0, 0]}),
		_row(2, 20, 1, {"kind": ShopNet.Kind.GENERAL, "resource": null, "amount": null, "name": "",
				"general": Generals.Kind.SEER, "price_gold": 150}),
		_row(3, 30, 1, {"kind": ShopNet.Kind.BUILD, "resource": null, "amount": null, "build_minutes": 30}),
	], NOW)


func _ids(list: Array[ShopNet.Group]) -> Array:
	var out: Array = []
	for g in list:
		var ids: Array = []
		for o in g.offers:
			ids.append(o.id)
		out.append([g.id, ids])
	return out


func test_category_from_kind() -> bool:
	var list := _catalog()
	assert_eq(list.size(), 3, "katalog wczytany")
	var by_id := {}
	for g in list:
		for o in g.offers:
			by_id[o.id] = ShopPanel.category(o)
	assert_eq(by_id, {10: T.RESOURCES, 11: T.GOLD, 12: T.RESOURCES, 20: T.GENERALS, 30: T.TIME},
			"drewno i wóz w Surowcach, złoto w Złocie, skrócenie w Czasie, generał w Generałach")
	var percent := ShopNet.Offer.new()
	percent.kind = ShopNet.Kind.BUILD_PERCENT
	assert_eq(ShopPanel.category(percent), T.TIME, "skrócenie procentowe w Czasie")
	var boost := ShopNet.Offer.new()
	boost.kind = ShopNet.Kind.BOOST
	boost.resource = -1
	assert_eq(ShopPanel.category(boost), T.RESOURCES, "×2 zbiorów w Surowcach")
	var cosmetic := ShopNet.Offer.new()
	cosmetic.kind = ShopNet.Kind.COSMETIC
	assert_eq(ShopPanel.category(cosmetic), T.DECOR, "kosmetyka (kind 8) w Dekoracjach jak w panelu admina (#1069)")
	return true


func test_tab_groups_filter_offers() -> bool:
	var list := _catalog()
	var none: Array[int] = []
	assert_eq(_ids(ShopPanel.tab_groups(list, T.RESOURCES, none)), [[1, [10, 12]]],
			"Surowce: grupa mieszana tylko z pasującymi ofertami")
	assert_eq(_ids(ShopPanel.tab_groups(list, T.GOLD, none)), [[1, [11]]], "Złoto")
	assert_eq(_ids(ShopPanel.tab_groups(list, T.TIME, none)), [[3, [30]]], "Czas")
	assert_eq(_ids(ShopPanel.tab_groups(list, T.GENERALS, none)), [[2, [20]]], "Generałowie")
	assert_true(ShopPanel.tab_groups(list, T.DECOR, none).is_empty(), "Dekoracje na razie puste")
	var mixed := ShopPanel.tab_groups(list, T.GOLD, none)[0]
	assert_eq(mixed.name, "Grupa 1", "ta sama nazwa grupy")
	assert_eq(list[0].offers.size(), 3, "filtr nie zmienia katalogu")
	assert_true(mixed.offers[0] == list[0].offers[1], "ta sama oferta (odliczanie po odbiorze)")
	var pins: Array[int] = [30, 11]
	assert_eq(_ids(ShopPanel.tab_groups(list, T.PINNED, pins)), [[1, [11]], [3, [30]]],
			"Przypięte w kolejności katalogu")
	return true


func test_pin_key_separates_ads() -> bool:
	var shop := ShopNet.Offer.new()
	shop.id = 4
	var ad := ShopNet.Offer.new()
	ad.id = 4
	ad.ad = true
	assert_eq(ShopPanel.pin_key(shop), 4, "oferta sklepu: id")
	assert_eq(ShopPanel.pin_key(ad), -4, "reklama: ujemne id, bez kolizji z ofertą sklepu")
	for key: int in [1, 4, 2000, 999999, -1, -4, -2000, -999999]:
		var t := ShopPanel.pin_target(key)
		assert_true(t < ShopPanel.Target.PIN, "cel pinezki %d poniżej PIN" % key)
		assert_eq(ShopPanel.pin_from_target(t), key, "klucz %d z celu" % key)
	assert_true(ShopPanel.pin_target(4) != ShopPanel.pin_target(-4), "sklep i reklama o tym samym id: różne cele")
	return true


func test_pin_ad_card() -> bool:
	var panel := ShopPanel.new()
	panel.open(Economy.new(0))
	panel.set_groups([] as Array[ShopNet.Group], true)
	var ads := AdNet.parse_catalog([{"group_id": 7, "group_name": "Reklamy", "sort_order": 100, "offer_id": 2004,
			"slot": 1, "name": "", "kind": ShopNet.Kind.BUILD, "build_minutes": 30, "daily_limit": 6, "used_today": 0,
			"total_today": 0, "total_limit": 30, "day_ends_at": "2026-12-07T23:00:00+00:00",
			"server_now": "2026-12-07T20:00:00+00:00"}], 0)
	panel.set_ads(ads, true)
	var asked: Array = []
	panel.claim_requested.connect(func(id: int) -> void: asked.append(id))
	panel.ad_requested.connect(func(id: int, res: int) -> void: asked.append([id, res]))
	panel.select_tab(T.TIME)
	var view := Vector2(320, 180)
	var card := ShopPanel.offer_rects(view, 0, panel.shown_groups()[0].offers)[0]
	var t := panel.target_at(ShopPanel.pin_rect(card).get_center(), view)
	assert_eq(t, ShopPanel.pin_target(-2004), "dotyk pinezki reklamy")
	panel.activate(t)
	assert_eq(panel.pins, [-2004] as Array[int], "reklama przypięta ujemnym kluczem")
	assert_true(asked.is_empty(), "pinezka nie odbiera i nie startuje reklamy")
	panel.activate(ShopPanel.Target.TAB + T.PINNED)
	assert_eq(_ids(panel.shown_groups()), [[7, [2004]]], "reklama w Przypiętych")
	panel.activate(t)
	assert_true(panel.pins.is_empty() and asked.is_empty(), "odpięta, dalej bez odbioru")
	panel.free()
	return true


func _ad_row(group: int, offer: int, used: int, extra: Dictionary = {}) -> Dictionary:
	var r := _row(group, offer, 1, {"daily_limit": 2, "used_today": used, "total_today": 0, "total_limit": 30,
			"day_ends_at": "2026-12-07T23:00:00+00:00"})
	r.merge(extra, true)
	return r


## Reklamy stoją nad darmowymi, a grupa wyczerpana przy otwarciu pod nimi; do zamknięcia Targu nic nie skacze.
func test_ads_on_top() -> bool:
	var now := ShopPanel._now_ms()
	var panel := ShopPanel.new()
	panel.tab = T.RESOURCES
	panel.open(Economy.new(0))
	panel.set_groups(_catalog(), true)
	var ads := AdNet.parse_catalog([_ad_row(7, 70, 2), _ad_row(8, 80, 1)], now)
	panel.set_ads(ads, true)
	var order := [[8, [80]], [1, [10, 12]], [7, [70]]]
	assert_eq(_ids(panel.shown_groups()), order, "wolna reklama na górze, wyczerpana pod darmowymi")
	ads.note_granted(80, now)
	assert_eq(_ids(panel.shown_groups()), order, "po ostatniej reklamie karty zostają na miejscu")
	panel.set_ads(AdNet.parse_catalog([_ad_row(7, 70, 2), _ad_row(8, 80, 2)], now), true)
	assert_eq(_ids(panel.shown_groups()), order, "odświeżony katalog nie przestawia kart")
	panel.open(Economy.new(0))
	panel.set_groups(_catalog(), true)
	panel.set_ads(ads, true)
	assert_eq(_ids(panel.shown_groups()), [[1, [10, 12]], [7, [70]], [8, [80]]], "nowe otwarcie: obie na dole")
	panel.free()
	return true


func test_spent_ads() -> bool:
	var now := 1_000
	var ads := AdNet.parse_catalog([_ad_row(7, 70, 2), _ad_row(8, 80, 1)], now)
	assert_eq(ShopPanel.spent_ads(ads, now), [70] as Array[int], "limit oferty")
	assert_eq(ShopPanel.spent_ads(ads, ads.day_ends_ms), [] as Array[int], "katalog z poprzedniej doby: od zera")
	ads.total_today = ads.total_limit
	assert_eq(ShopPanel.spent_ads(ads, now), [70, 80] as Array[int], "łączny limit")
	var list: Array[ShopNet.Group] = ads.groups.duplicate()
	var pack := ShopNet.Group.new()
	var gold := ShopNet.Offer.new()
	gold.product = "gold_50"
	pack.id = 9
	pack.offers = [gold] as Array[ShopNet.Offer]
	list.append_array(_catalog().slice(0, 1))
	list.append(pack)
	var ids := ShopPanel.spent_below(list, [70] as Array[int]).map(func(g: ShopNet.Group) -> int: return g.id)
	assert_eq(ids, [8, 1, 7, 9], "wyczerpana pod darmowymi, nad paczkami za pieniądze")
	return true


func test_start_tab() -> bool:
	var list := _catalog()
	assert_eq(ShopPanel.start_tab(list, [] as Array[int]), T.RESOURCES, "bez pinów: Surowce")
	assert_eq(ShopPanel.start_tab(list, [999] as Array[int]), T.RESOURCES, "pin spoza katalogu: Surowce")
	assert_eq(ShopPanel.start_tab(list, [20] as Array[int]), T.PINNED, "przypięta oferta w katalogu: Przypięte")
	return true


func test_panel_tabs_and_pins() -> bool:
	var panel := ShopPanel.new()
	var saved: Array = []
	panel.pins_changed.connect(func(p: Array[int]) -> void: saved.append(p.duplicate()))
	panel.open(Economy.new(0))
	panel.set_groups(_catalog(), true)
	assert_eq(panel.tab, T.RESOURCES, "pierwsze otwarcie bez pinów: Surowce")
	assert_eq(_ids(panel.shown_groups()), [[1, [10, 12]]], "lista Surowców")
	panel.activate(ShopPanel.Target.TAB + T.GOLD)
	assert_eq(panel.tab, T.GOLD, "dotknięcie zakładki")
	assert_eq(_ids(panel.shown_groups()), [[1, [11]]], "lista Złota")
	panel.activate(ShopPanel.Target.TAB + T.TIME)
	assert_eq(_ids(panel.shown_groups()), [[3, [30]]], "lista Czasu")
	panel.activate(ShopPanel.Target.TAB + T.GOLD)
	panel.activate(ShopPanel.pin_target(11))
	assert_eq(panel.pins, [11] as Array[int], "przypięte")
	assert_eq(saved, [[11]], "zapis pinów")
	panel.activate(ShopPanel.Target.TAB + T.PINNED)
	assert_eq(_ids(panel.shown_groups()), [[1, [11]]], "zakładka Przypięte")
	panel.activate(ShopPanel.pin_target(11))
	assert_true(panel.pins.is_empty(), "odpięte")
	assert_true(panel.shown_groups().is_empty(), "pusta zakładka Przypięte")
	assert_eq(panel.empty_text(), ShopPanel.EMPTY_PINNED, "podpowiedź pinezki")
	panel.activate(ShopPanel.Target.TAB + T.DECOR)
	assert_eq(panel.empty_text(), ShopPanel.EMPTY_TAB, "pusta kategoria")
	# drugie otwarcie w tej samej sesji: ostatnia zakładka
	panel.close()
	panel.open(Economy.new(0))
	panel.set_groups(_catalog(), true)
	assert_eq(panel.tab, T.DECOR, "Targ pamięta zakładkę")
	panel.free()
	return true


func test_panel_opens_on_pinned() -> bool:
	var panel := ShopPanel.new()
	panel.pins = [20] as Array[int]
	panel.open(Economy.new(0))
	panel.set_groups(_catalog(), true)
	assert_eq(panel.tab, T.PINNED, "przypięta oferta: start na Przypiętych")
	panel.free()
	return true


func test_pin_limit() -> bool:
	var panel := ShopPanel.new()
	panel.open(Economy.new(0))
	panel.set_groups(_catalog(), true)
	panel.pins = [1, 2, 3, 4, 5, 6] as Array[int]
	panel.activate(ShopPanel.pin_target(10))
	assert_eq(panel.pins.size(), ShopPanel.MAX_PINS, "najwyżej MAX_PINS")
	assert_true(not panel.pins.has(10), "siódmy pin nie wchodzi")
	assert_eq(panel.status, ShopPanel.PINS_FULL % ShopPanel.MAX_PINS, "komunikat limitu")
	panel.free()
	return true


func test_pins_in_profile() -> bool:
	PlayerProfile.delete(PROFILE)
	assert_true(PlayerProfile.read_shop_pins(PROFILE).is_empty(), "bez profilu: bez pinów")
	assert_eq(PlayerProfile.write_shop_pins(PROFILE, [12, -4] as Array[int]), OK, "zapis")
	assert_eq(PlayerProfile.read_shop_pins(PROFILE), [12, -4] as Array[int], "odczyt po restarcie")
	SaveGame.write(PROFILE, {"shop_pins": [1, 1, 0, "x", 2.0, 3, 4, 5, 6, 7, 8]})
	assert_eq(PlayerProfile.read_shop_pins(PROFILE), [1, 2, 3, 4, 5, 6] as Array[int],
			"niepoprawne, zera i duble odpadają, najwyżej MAX_PINS")
	SaveGame.write(PROFILE, {"shop_pins": "zepsute"})
	assert_true(PlayerProfile.read_shop_pins(PROFILE).is_empty(), "zepsute pole: bez pinów")
	PlayerProfile.write_shop_pins(PROFILE, [7] as Array[int])
	PlayerProfile.reset_account(PROFILE)
	assert_eq(PlayerProfile.read_shop_pins(PROFILE), [7] as Array[int], "piny należą do telefonu, nie do konta")
	PlayerProfile.delete(PROFILE)
	return true


func test_tab_layout_fits() -> bool:
	for view in VIEWS:
		var tabs := ShopPanel.tab_rects(view)
		assert_eq(tabs.size(), T.RULERS, "zakładka na kategorię, bez Władców poza sprzedażą (#1217)")
		var title := PixelUi.ribbon_rect(ShopPanel.title_owner(view), ShopPanel.TITLE, true)
		var row := ShopPanel.row_rect(view, 0)
		var first_ribbon := PixelUi.ribbon_rect(row, "W".repeat(24))
		for i in tabs.size():
			var r := tabs[i]
			assert_true(r.size.x >= 12 and r.size.y >= 14, "cel dotyku zakładki %d" % i)
			assert_true(r.position.y >= title.end.y, "zakładka pod wstęgą Targ")
			assert_true(r.end.y + PixelUi.TAB_JOIN <= first_ribbon.position.y, "zakładka nad pierwszą grupą")
			assert_true(r.position.x >= row.position.x and r.end.x <= row.end.x, "w szerokości kart")
			if i > 0:
				assert_true(r.position.x >= tabs[i - 1].end.x, "zakładki obok siebie")
				assert_true(PixelFont.text_width(ShopPanel.TAB_LABELS[i]) <= int(r.size.x) - 4, "napis %d mieści się" % i)
		assert_true(not ShopPanel.arrow_up_rect(view).intersects(tabs[tabs.size() - 1]), "strzałka w górę nad zakładkami")
	assert_true(ShopPanel.visible_groups(180) >= 2, "co najmniej 2 grupy naraz pod zakładkami")
	return true


func test_pin_on_card_layout() -> bool:
	var view := Vector2(320, 180)
	for slot in ShopNet.MAX_OFFERS:
		var card := ShopPanel.card_rect(view, 0, slot)
		var pin := ShopPanel.pin_rect(card)
		assert_true(pin.size.x >= 12 and pin.size.y >= 12, "cel pinezki 12×12")
		assert_true(card.encloses(pin), "pinezka w karcie")
		assert_true(not pin.intersects(ShopPanel.button_rect(card)), "pinezka nad przyciskiem")
		var glyph := Rect2(ShopPanel.pin_icon_pos(card), Vector2(PixelIcons.PIN_SIZE, PixelIcons.PIN_SIZE))
		assert_true(pin.encloses(glyph), "ikona w celu dotyku")
		var ribbon := PixelUi.ribbon_rect(ShopPanel.row_rect(view, 0), "W".repeat(24))
		assert_true(not glyph.intersects(ribbon), "ikona pod wstęgą grupy")
		assert_true(glyph.end.x <= card.position.x + ShopPanel.name_left(), "nazwa za pinezką")
	var panel := ShopPanel.new()
	panel.open(Economy.new(0))
	panel.set_groups(_catalog(), true)
	var first := ShopPanel.offer_rects(view, 0, panel.shown_groups()[0].offers)[0]
	assert_eq(panel.target_at(ShopPanel.pin_rect(first).get_center(), view), ShopPanel.pin_target(10), "dotyk pinezki")
	assert_eq(panel.target_at(ShopPanel.button_rect(first).get_center(), view), ShopPanel.Target.CARD + 10,
			"przycisk karty dalej działa")
	var tabs := ShopPanel.tab_rects(view)
	assert_eq(panel.target_at(tabs[T.GENERALS].get_center(), view), ShopPanel.Target.TAB + T.GENERALS, "dotyk zakładki")
	panel.free()
	return true
