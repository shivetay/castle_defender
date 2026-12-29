extends TestCase
## Wóz kupca (#268, ADR 0120): katalog wozu w czasie wizyty (odjazd z czasu serwera, cena i „kupione”), wizyta tylko
## z oknem flagi o obu końcach, panel Targu w trybie wozu (bez zakładek i pinezek, „Kup N Zł”, „Kupione”, po odjeździe
## pusto), oferta za reklamę (ADR 0174), wóz na Targu z celem dotyku i kontrakt z migracją.

const MIGRATION := "res://supabase/migrations/20261228100000_merchant_wagon.sql"
const ADS_MIGRATION := "res://supabase/migrations/20270227110000_merchant_ads.sql"
const NOW := 1_000_000_000
const SERVER_NOW := "2026-12-26T12:00:00+00:00"
const ENDS := "2026-12-26T14:00:00+00:00"
const HOUR := 3_600_000
## 2026-12-26T12:00:00Z
const NOON := 1_798_286_400_000


func _row(offer: int, slot: int, extra: Dictionary = {}) -> Dictionary:
	var r := {"group_id": 5, "group_name": "Wóz kupca", "offer_id": offer, "slot": slot, "name": "Drewno",
			"kind": ShopNet.Kind.RESOURCE, "resource": 0, "amount": 500, "price_gold": 100, "bought": false,
			"visit_ends_at": ENDS, "server_now": SERVER_NOW}
	r.merge(extra, true)
	return r


func _visit(rows: Array) -> ShopNet.Visit:
	return ShopNet.parse_merchant(rows, NOW)


func test_parse_visit() -> bool:
	var v := _visit([_row(1, 1), _row(2, 2, {"price_gold": null, "bought": true, "kind": ShopNet.Kind.BUNDLE,
			"resource": null, "amount": null, "bundle": [100, 100, 0, 0]})])
	assert_true(v != null, "wizyta z ofertami")
	assert_eq(v.leaves_at_ms, NOW + 2 * HOUR, "odjazd z czasu serwera")
	assert_eq(v.group.name, "Wóz kupca", "nazwa grupy")
	assert_eq(v.group.offers.size(), 2, "dwie oferty")
	assert_eq(v.group.offers[0].price_gold, 100, "cena drewna")
	assert_true(not v.group.offers[0].bought, "drewno jeszcze nie kupione")
	assert_eq(v.group.offers[1].price_gold, 0, "okazja bez ceny")
	assert_true(v.group.offers[1].bought, "okazja kupiona w tej wizycie")
	return true


func test_parse_no_visit() -> bool:
	assert_true(_visit([]) == null, "pusta odpowiedź: wozu nie ma")
	assert_true(ShopNet.parse_merchant({"error": "x"}, NOW) == null, "nie lista")
	assert_true(_visit([_row(1, 1, {"visit_ends_at": SERVER_NOW})]) == null, "wizyta właśnie minęła")
	assert_true(_visit([_row(1, 1, {"visit_ends_at": null})]) == null, "bez końca wizyty")
	assert_true(_visit([_row(1, 1, {"amount": 0})]) == null, "zła oferta jest pomijana")
	var many := _visit([_row(1, 1), _row(2, 2), _row(3, 3), _row(4, 3)])
	assert_eq(many.group.offers.size(), ShopNet.MAX_OFFERS, "najwyżej 3 oferty")
	var far := _visit([_row(1, 1, {"visit_ends_at": "2027-06-01T00:00:00+00:00"})])
	assert_eq(far.leaves_at_ms, NOW + ShopNet.MAX_VISIT_MS, "odjazd przycięty do 30 dni")
	var unnamed := _visit([_row(1, 1, {"group_name": ""})])
	assert_eq(unnamed.group.name, ShopNet.MERCHANT_NAME, "nazwa domyślna wozu")
	return true


func test_claim_with_price() -> bool:
	var c := ShopNet.parse_claim({"offer_id": 1, "kind": ShopNet.Kind.RESOURCE, "resource": 0, "amount": 500,
			"price_gold": 100, "claimed_at": SERVER_NOW, "next_available_at": ENDS})
	assert_eq(int(c["price_gold"]), 100, "cena w odpowiedzi")
	var free := ShopNet.parse_claim({"offer_id": 1, "kind": ShopNet.Kind.RESOURCE, "resource": 0, "amount": 500,
			"price_gold": null, "claimed_at": SERVER_NOW})
	assert_eq(int(free["price_gold"]), 0, "bez ceny")
	assert_true(ShopNet.error_text("bought") != ShopNet.error_text("nieznany"), "tekst błędu bought")
	return true


func test_visit_needs_both_window_ends() -> bool:
	var f := FeatureFlags.new()
	var row := {"key": ShopNet.MERCHANT_FLAG, "kind": "offer", "enabled": true, "starts_at": "2026-12-26T11:00:00Z",
			"ends_at": null, "metadata": {}}
	f.apply([row], NOON, 0)
	assert_true(f.is_active_at(ShopNet.MERCHANT_FLAG, NOON), "flaga aktywna")
	assert_true(not f.has_window(ShopNet.MERCHANT_FLAG), "bez końca okna to nie wizyta")
	row["ends_at"] = "2026-12-26T14:00:00Z"
	f.apply([row], NOON, 0)
	assert_true(f.has_window(ShopNet.MERCHANT_FLAG), "okno z oboma końcami")
	assert_true(not FeatureFlags.new().has_window(ShopNet.MERCHANT_FLAG), "bez wiersza nie ma okna")
	return true


func test_card_states() -> bool:
	var v := _visit([_row(1, 1), _row(2, 2, {"price_gold": null, "bought": true})])
	var wood := v.group.offers[0]
	var gift := v.group.offers[1]
	var none: Array[int] = [0, 0, 0, 0]
	var caps: Array[int] = [1000, 1000, 1000, 0]
	assert_eq(ShopPanel.card_state(wood, NOW, none, caps, 0), ShopPanel.CardState.READY, "do kupienia")
	assert_eq(ShopPanel.button_label(ShopPanel.CardState.READY, wood, NOW), "Kup 100 Zł", "cena na przycisku")
	assert_eq(ShopPanel.card_state(gift, NOW, none, caps, 0), ShopPanel.CardState.BOUGHT, "kupione w tej wizycie")
	assert_eq(ShopPanel.button_label(ShopPanel.CardState.BOUGHT, gift, NOW), ShopPanel.BOUGHT_LABEL, "Kupione")
	var full: Array[int] = [900, 0, 0, 0]
	assert_eq(ShopPanel.card_state(wood, NOW, full, caps, 0), ShopPanel.CardState.FULL, "magazyn jak w Targu")
	return true


func test_panel_merchant_mode() -> bool:
	var panel := ShopPanel.new()
	var now := ShopPanel._now_ms()
	panel.open_merchant(Economy.new(0))
	assert_true(panel.merchant and panel.loading, "tryb wozu czeka na katalog")
	var v := ShopNet.parse_merchant([_row(1, 1)], now)
	panel.set_merchant(v, true)
	assert_eq(panel.shown_groups().size(), 1, "jedna grupa wozu bez zakładek")
	var view := Vector2(320, 180)
	for t in panel.tab_rects(view):
		assert_eq(panel.target_at(t.get_center(), view), ShopPanel.Target.NONE, "bez zakładek")
	var card := ShopPanel.offer_rects(view, 0, panel.shown_groups()[0].offers)[0]
	assert_eq(panel.target_at(ShopPanel.pin_rect(card).get_center(), view), ShopPanel.Target.NONE, "bez pinezki")
	assert_eq(panel.target_at(ShopPanel.button_rect(card).get_center(), view), ShopPanel.Target.CARD + 1, "przycisk karty")
	var claimed: Array[int] = []
	panel.claim_requested.connect(func(id: int) -> void: claimed.append(id))
	panel.activate(ShopPanel.Target.CARD + 1)
	assert_eq(claimed, [1] as Array[int], "zakup idzie do serwera")
	panel.claim_done({"offer_id": 1, "kind": ShopNet.Kind.RESOURCE, "resource": 0, "amount": 500, "wait_ms": 0}, now)
	assert_true(panel.shown_groups()[0].offers[0].bought, "po zakupie: kupione")
	panel.activate(ShopPanel.Target.CARD + 1)
	assert_eq(claimed.size(), 1, "drugi raz nie kupuje")
	assert_eq(panel.status, ShopNet.error_text("bought"), "komunikat: już kupione")
	panel.leaves_at_ms = now - 1
	assert_true(panel.shown_groups().is_empty(), "po odjeździe pusto")
	assert_eq(panel.empty_text(), ShopPanel.LEFT, "wóz odjechał")
	panel.set_merchant(null, true)
	assert_true(panel.shown_groups().is_empty() and not panel.offline, "wozu nie ma")
	panel.open(Economy.new(0))
	assert_true(not panel.merchant, "zwykły Targ wyłącza tryb wozu")
	panel.set_merchant(v, true)
	assert_true(panel.groups.is_empty(), "katalog wozu nie trafia do Targu")
	panel.free()
	return true


## Trzy oferty wozu: pierwsza na cały rząd, dwie pod nią po połowie, obie dotykalne; mniej ofert zostaje w jednym rzędzie.
func test_three_offers_in_two_rows() -> bool:
	var view := Vector2(320, 180)
	var panel := ShopPanel.new()
	panel.open_merchant(Economy.new(0))
	panel.set_merchant(ShopNet.parse_merchant([_row(1, 1), _row(2, 2), _row(3, 3)], ShopPanel._now_ms()), true)
	var rows := panel.shown_groups()
	assert_eq(rows.map(func(g: ShopNet.Group) -> int: return g.offers.size()), [1, 2], "jedna nad dwiema")
	assert_eq([rows[0].name, rows[1].name], ["Wóz kupca", ""], "nazwa tylko nad pierwszym rzędem")
	assert_true(ShopPanel.visible_groups(view.y) >= 2, "oba rzędy bez przewijania")
	var wide := ShopPanel.offer_rects(view, 0, rows[0].offers)
	var small := ShopPanel.offer_rects(view, 1, rows[1].offers)
	assert_eq(wide[0].size.x, ShopPanel.row_width(), "pierwsza na całą szerokość")
	assert_true(small[0].size == small[1].size and small[0].size.x < wide[0].size.x, "dwie mniejsze równe")
	assert_eq(panel.target_at(ShopPanel.button_rect(wide[0]).get_center(), view), ShopPanel.Target.CARD + 1, "przycisk pierwszej")
	for i in 2:
		assert_eq(panel.target_at(ShopPanel.button_rect(small[i]).get_center(), view), ShopPanel.Target.CARD + 2 + i, "przycisk %d" % (i + 2))
	panel.set_merchant(ShopNet.parse_merchant([_row(1, 1), _row(2, 2)], ShopPanel._now_ms()), true)
	assert_eq(panel.shown_groups().size(), 1, "dwie oferty: jeden rząd")
	panel.set_merchant(ShopNet.parse_merchant([_row(1, 1)], ShopPanel._now_ms()), true)
	assert_eq(panel.shown_groups().size(), 1, "jedna oferta: jeden rząd")
	panel.free()
	return true


## Skrócenie z wozu za reklamę: gdy budowie zostało mniej, najpierw okienko, a reklama dopiero po zgodzie.
func test_build_ad_warns_about_waste() -> bool:
	var panel := ShopPanel.new()
	panel.open_merchant(Economy.new(0), BuildQueue.new())
	panel.ads_on = true
	var v := ShopNet.parse_merchant([_row(1, 1, {"ad": true, "price_gold": null, "kind": ShopNet.Kind.BUILD,
			"resource": null, "amount": null, "build_minutes": 120})], ShopPanel._now_ms())
	panel.set_merchant(v, true)
	var o := v.group.offers[0]
	assert_eq(ShopPanel.wasted_ms(o, HOUR / 3), 100 * 60 * 1000, "zostało 20 min: 1 h 40 min przepada")
	assert_eq(ShopPanel.wasted_ms(o, 3 * HOUR), 0, "zostało więcej niż 2 h: nic nie przepada")
	var asked: Array = []
	panel.ad_requested.connect(func(id: int, _res: int) -> void: asked.append(id))
	var order := BuildQueue.Order.new()
	order.duration_ms = HOUR / 3
	order.start_ms = ShopPanel._now_ms()
	panel.queue.orders.append(order)
	panel.activate(ShopPanel.Target.CARD + 1)
	assert_true(panel.confirm_offer == 1 and asked.is_empty(), "najpierw okienko")
	panel.activate(ShopPanel.Target.CONFIRM_CANCEL)
	assert_true(panel.confirm_offer == 0 and asked.is_empty(), "Anuluj: bez reklamy")
	panel.activate(ShopPanel.Target.CARD + 1)
	panel.activate(ShopPanel.Target.CONFIRM_BUY)
	assert_eq(asked, [1], "reklama po zgodzie")
	panel.ad_failed("not_watched")
	order.duration_ms = 3 * HOUR
	panel.activate(ShopPanel.Target.CARD + 1)
	assert_true(panel.confirm_offer == 0 and asked == [1, 1], "czasu wystarcza: reklama bez okienka")
	panel.ad_failed("not_watched")
	order.duration_ms = HOUR / 3
	panel.activate(ShopPanel.Target.CARD + 1)
	panel.leaves_at_ms = ShopPanel._now_ms() - 1
	panel._process(0.0)
	assert_eq(panel.confirm_offer, 0, "odjazd wozu zamyka okienko")
	panel.activate(ShopPanel.Target.CARD + 1)
	assert_eq(asked.size(), 2, "po odjeździe bez reklamy")
	panel.free()
	return true


## Wóz: najpierw oferty za reklamę, w obrębie rodzaju kolejność serwera.
func test_ads_first() -> bool:
	var panel := ShopPanel.new()
	panel.open_merchant(Economy.new(0))
	panel.set_merchant(ShopNet.parse_merchant([_row(1, 1), _row(2, 2), _row(3, 3, {"ad": true, "price_gold": null})],
			ShopPanel._now_ms()), true)
	var ids: Array = []
	for g in panel.shown_groups():
		for o in g.offers:
			ids.append(o.id)
	assert_eq(ids, [3, 1, 2], "reklama pierwsza")
	panel.free()
	return true


## Oferta wozu za reklamę (ADR 0174): „Obejrzyj” bez licznika, poza limitami doby Targu, raz na wizytę, a bez reklam
## „Niedostępne”.
func test_ad_offer() -> bool:
	var panel := ShopPanel.new()
	var now := ShopPanel._now_ms()
	var view := Vector2(320, 180)
	panel.open_merchant(Economy.new(0))
	var v := ShopNet.parse_merchant([_row(1, 1, {"ad": true, "price_gold": null, "resource": 3, "amount": 40}),
			_row(2, 2, {"ad": false})], now)
	panel.set_merchant(v, true)
	var o := v.group.offers[0]
	assert_true(o.ad and not v.group.offers[1].ad, "znacznik reklamy z katalogu")
	var asked: Array = []
	panel.ad_requested.connect(func(id: int, res: int) -> void: asked.append([id, res]))
	panel.claim_requested.connect(func(id: int) -> void: asked.append(id))
	assert_eq(panel.offer_state(o, now), ShopPanel.CardState.NO_ADS, "bez reklam: niedostępne")
	panel.activate(ShopPanel.Target.CARD + 1)
	assert_true(asked.is_empty(), "bez reklam nic nie idzie do serwera")
	assert_eq(panel.status, AdNet.error_text("ads_disabled"), "powód pod listą")
	panel.ads_on = true
	var used_up := AdNet.Catalog.new()
	used_up.total_today = used_up.total_limit
	panel.set_ads(used_up, true)
	assert_eq(panel.offer_state(o, now), ShopPanel.CardState.READY, "łączny limit Targu nie dotyczy wozu")
	assert_eq(ShopPanel.button_label(ShopPanel.CardState.READY, o, now), AdNet.WATCH_LABEL, "Obejrzyj bez licznika")
	var button := ShopPanel.button_rect(ShopPanel.card_rect(view, 0, 0))
	assert_true(PixelFont.text_width(ShopPanel.NO_ADS_LABEL) <= int(button.size.x) - 2, "Niedostępne mieści się")
	panel.activate(ShopPanel.Target.CARD + 1)
	assert_eq(asked, [[1, -1]], "dotknięcie prosi o reklamę, nie o zakup")
	panel.ad_failed("not_watched")
	assert_eq(panel.offer_state(o, now), ShopPanel.CardState.READY, "przerwana reklama: można znowu")
	panel.ad_done(1, {"kind": ShopNet.Kind.RESOURCE, "resource": 3, "amount": 40})
	assert_eq(panel.offer_state(o, now), ShopPanel.CardState.BOUGHT, "po nagrodzie odebrane w tej wizycie")
	assert_eq(ShopPanel.button_label(ShopPanel.CardState.BOUGHT, o, now), ShopPanel.TAKEN_LABEL, "Odebrane, nie Kupione")
	assert_true(not v.group.offers[1].bought, "druga oferta nietknięta")
	panel.free()
	return true


func test_ads_match_migration() -> bool:
	var sql := FileAccess.get_file_as_string(ADS_MIGRATION)
	assert_true(sql.contains("merchant_catalog(p_ads boolean default false)"), "argument katalogu")
	assert_eq(ShopNet.merchant_request(), {"p_ads": true}, "gra prosi o oferty za reklamę")
	var edge := FileAccess.get_file_as_string("res://supabase/functions/ad_reward/index.ts")
	assert_true(edge.contains("bought: 409") and AdNet.ERROR_TEXT.has("bought"), "ad_reward i gra znają bought")
	return true


func test_title_and_leaves_fit() -> bool:
	assert_true(PixelFont.text_width(ShopPanel.MERCHANT_TITLE) <= ShopPanel.row_width(), "wstęga mieści nazwę")
	var text := ShopPanel.LEAVES % ShopNet.countdown(29 * 24 * HOUR + 23 * HOUR)
	assert_true(PixelFont.text_width(text) <= ShopPanel.leaves_rect(Vector2(320, 180)).size.x, "odjazd mieści się")
	return true


func test_wagon_on_market() -> bool:
	for seed in [1337, 7, 42]:
		var grid := BuildGrid.new(TerrainMap.generate(seed))
		assert_eq(AmbientView.wagon_spot(grid), Vector2i(-1, -1), "bez Targu nie ma wozu")
		assert_true(not AmbientView.wagon_rect(grid).has_area(), "bez Targu bez celu dotyku")
		assert_true(grid.place_market(), "Targ stoi")
		var market := Rect2(grid.buildings[grid.market_id()])
		market = Rect2(market.position * TerrainMap.CELL, market.size * TerrainMap.CELL)
		var at := AmbientView.wagon_spot(grid)
		assert_true(market.encloses(Rect2(Vector2(at), Vector2(AmbientView.WAGON_SIZE))), "wóz stoi na Targu")
		var hit := AmbientView.wagon_rect(grid)
		assert_true(hit.size.x >= 12 and hit.size.y >= 12, "cel dotyku co najmniej 12×12")
		assert_true(hit.encloses(Rect2(Vector2(at), Vector2(AmbientView.WAGON_SIZE))), "cel obejmuje wóz")
		assert_eq(AmbientView.wagon_spot(grid), at, "to samo miejsce przy tym samym zamku")
	return true


func test_client_handles_merchant() -> bool:
	var net := SupabaseClient.new()
	var loaded: Array = []
	net.merchant_loaded.connect(func(v: ShopNet.Visit, ok: bool) -> void:
		loaded.append([v.group.offers.size() if v != null else -1, ok]))
	net.handle_shop(SupabaseClient.ShopCall.MERCHANT, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify([_row(1, 1)]))
	net.handle_shop(SupabaseClient.ShopCall.MERCHANT, HTTPRequest.RESULT_SUCCESS, 200, "[]")
	net.handle_shop(SupabaseClient.ShopCall.MERCHANT, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_eq(loaded, [[1, true], [-1, true], [-1, false]], "wizyta, brak wozu, brak sieci")
	assert_true(not net.load_merchant(), "bez połączenia katalog wozu się nie wczytuje")
	assert_true(not net.is_merchant_here(), "bez flagi wozu nie ma")
	net.free()
	return true


## Klient i migracja: ścieżka katalogu, flaga, kolumny katalogu, błąd `bought` i cena tylko w wozie.
func test_matches_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("create function public.merchant_catalog()"), "katalog wozu")
	assert_true(ShopNet.MERCHANT_PATH.ends_with("/merchant_catalog"), "ścieżka katalogu")
	assert_true(sql.contains("f.key = '%s'" % ShopNet.MERCHANT_FLAG), "flaga wizyty")
	assert_true(sql.contains("f.starts_at is not null and f.ends_at is not null"), "wizyta z oboma końcami okna")
	for col in ["bought boolean", "visit_ends_at timestamptz", "price_gold integer"]:
		assert_true(sql.contains(col), "kolumna %s" % col)
	assert_true(sql.contains("raise exception 'bought'") and ShopNet.ERROR_TEXT.has("bought"), "błąd bought")
	assert_true(sql.contains("price_merchant_only"), "cena tylko w wozie")
	var edge := FileAccess.get_file_as_string("res://supabase/functions/shop_claim/index.ts")
	assert_true(edge.contains("bought: 409"), "shop_claim zna bought")
	return true
