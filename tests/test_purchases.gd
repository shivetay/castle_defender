extends TestCase
## Zakupy złota w Google Play w kliencie (#894, ADR 0167): kontrakt Edge Function `purchase`, przebieg PlayPurchases na
## atrapie wtyczki (zgoda, zapłata, ponawianie, dokończenie po powrocie) i karty Targu. Złoto dolicza tylko serwer.

const MAIN := preload("res://scripts/main.gd")
const EDGE := "res://supabase/functions/purchase/index.ts"
const UID := "00000000-0000-0000-0000-000000000894"
const INTENT := "11111111-2222-4333-8444-555555555555"
const SESSION_PATH := "user://test_purchases_session.json"
const SYNC_PATH := "user://test_purchases_sync.json"
const OK := HTTPRequest.RESULT_SUCCESS
const Call := SupabaseClient.PurchaseCall


## Atrapa BillingClient: te same metody i sygnały, odpowiedzi Google podaje test.
class FakeBilling:
	extends Object
	signal connected
	signal connect_error(code: int, message: String)
	signal query_product_details_response(response: Dictionary)
	signal query_purchases_response(response: Dictionary)
	signal on_purchase_updated(response: Dictionary)
	var ready := true
	var connects := 0
	var price_queries := 0
	var purchase_queries := 0
	var ids: Array = []
	var bought: Array = []
	var flow_code := 0
	## BillingClient.ConnectionState: 0 rozłączony, 1 łączy się.
	var state := 0

	func start_connection() -> void:
		connects += 1

	func get_connection_state() -> int:
		return state

	func is_ready() -> bool:
		return ready

	func query_product_details(_products: PackedStringArray, _type: int) -> void:
		price_queries += 1

	func query_purchases(_type: int) -> void:
		purchase_queries += 1

	func set_obfuscated_account_id(id: String) -> void:
		ids.append(id)

	func set_obfuscated_profile_id(id: String) -> void:
		ids.append(id)

	func purchase(product: String) -> Dictionary:
		bought.append(product)
		return {"response_code": flow_code}


var _net: SupabaseClient
var _fake: FakeBilling
var _p: PlayPurchases
var _out: Array = []


func _row(offer: int, product: Variant, gold: Variant, extra: Dictionary = {}) -> Dictionary:
	var r := {"offer_id": offer, "group_id": 9, "group_name": "Skarbiec", "group_icon": null, "slot": 1, "name": "Mieszek",
			"icon": null, "product_id": product, "gold": gold, "weekly_limit": 6, "weekly_used": 0}
	r.merge(extra, true)
	return r


func _catalog(extra: Dictionary = {}) -> Dictionary:
	var d := {"open": true, "google": true, "blocked": false, "season_used": 100, "season_limit": 1000, "week_ends_in": 5,
			"offers": [_row(4, "gold_50", 50), _row(5, "gold_150", 150, {"slot": 2})]}
	d.merge(extra, true)
	return d


func _price(product: String, micros: int = 12_990_000) -> Dictionary:
	return {"product_id": product, "one_time_purchase_offer_details_list": [
			{"offer_id": null, "price_amount_micros": micros, "price_currency_code": "PLN"}]}


func _bought(product: String, token: String, state: int = BillingNet.STATE_PURCHASED) -> Dictionary:
	return {"response_code": 0, "purchases": [{"product_ids": [product], "purchase_token": token, "purchase_state": state}]}


func _setup() -> void:
	SupabaseSession.clear(SESSION_PATH)
	_net = SupabaseClient.new()
	_net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	_net.fake_transport = true
	_net.handle_auth(SupabaseClient.Call.SIGNUP, OK, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600, "user": {"id": UID, "is_anonymous": false},
	}))
	_net.sent_requests.clear()
	_fake = FakeBilling.new()
	_p = PlayPurchases.new()
	_p.setup(_net, _fake)
	_out = []
	_p.settled.connect(func(code: String, gold: int, own: bool, _product: String) -> void: _out.append([code, gold, own]))


func _free() -> void:
	_p.free()
	_net.free()
	_fake.free()
	SupabaseSession.clear(SESSION_PATH)


func _reply(call: int, body: Dictionary, code: int = 200) -> void:
	_net.handle_purchase(call, OK, code, JSON.stringify(body))


## Katalog z cenami, potem „Kup” na `gold_150` do otwartego okna Google.
func _to_google() -> void:
	_p.refresh()
	_p.tick(0)
	_reply(Call.CATALOG, _catalog())
	_fake.query_product_details_response.emit({"response_code": 0, "product_details": [_price("gold_150")]})
	_p.buy(_p.catalog.find("gold_150"), 0)
	_reply(Call.START, {"intent_id": INTENT, "product_id": "gold_150", "account_id": "a".repeat(64), "gold": 150})


func _confirms() -> int:
	return _net.sent_requests.filter(func(r: Dictionary) -> bool: return r["call"] == Call.CONFIRM).size()


# --- Kontrakt ------------------------------------------------------------------------------------

func test_catalog_contract() -> bool:
	var c := BillingNet.parse_catalog(_catalog())
	assert_eq(c.product_ids(), PackedStringArray(["gold_50", "gold_150"]), "produkty w kolejności serwera")
	assert_eq([c.season_used, c.season_limit, c.blocked], [100, 1000, false], "limity")
	assert_true(c.priced_groups().is_empty(), "bez cen z Google nic nie widać")
	for data: Variant in [null, [], {}, _catalog({"open": false}), _catalog({"open": "true"}), _catalog({"offers": null})]:
		assert_true(BillingNet.parse_catalog(data).groups.is_empty(), "pusty katalog: %s" % str(data).left(40))
	for bad: Dictionary in [_row(0, "gold_50", 50), _row(1, "Gold 50", 50), _row(1, "_x", 50), _row(1, null, 50),
			_row(1, "gold_50", 0), _row(1, "gold_50", "50"), _row(1, "gold_50", 50, {"weekly_limit": 0})]:
		assert_true(BillingNet.offer_from(bad) == null, "zły wiersz %s" % bad)
	return true


func test_prices() -> bool:
	assert_eq(BillingNet.price_text(12_990_000, "PLN"), "12,99 PLN", "kwota i kod waluty")
	assert_eq(BillingNet.price_text(5_000_000, "PLN"), "5 PLN", "pełna kwota")
	assert_eq(BillingNet.price_text(1_050_000, "EUR"), "1,05 EUR", "zero w groszach")
	assert_eq(BillingNet.price_text(1_255_000, "KWD"), "1,255 KWD", "trzy miejsca")
	for bad: Array in [[0, "PLN"], [null, "PLN"], [5, null], [5_000_000, "zł"], [5_000_000, "pln"]]:
		assert_eq(BillingNet.price_text(bad[0], bad[1]), "", "zła cena %s" % str(bad))
	var promo := _price("gold_50", 4_990_000)
	(promo["one_time_purchase_offer_details_list"] as Array).push_front(
			{"offer_id": "promo", "price_amount_micros": 10_000, "price_currency_code": "PLN"})
	assert_eq(BillingNet.parse_prices({"product_details": [promo, "zły"]}), {"gold_50": "4,99 PLN"} as Dictionary[String, String],
			"cena podstawowa, nie promocja")
	return true


## Każda odmowa funkcji `purchase` ma swój tekst, a akcje zgadzają się z serwerem.
func _offer(id: int) -> ShopNet.Offer:
	var o := ShopNet.Offer.new()
	o.id = id
	return o


func test_edge_contract() -> bool:
	var edge := FileAccess.get_file_as_string(EDGE)
	var block := edge.get_slice("const ERRORS", 1).get_slice("};", 0)
	var codes := RegEx.create_from_string("(?m)^  ([a-z_]+): \\d+").search_all(block)
	assert_true(codes.size() >= 8, "kody z funkcji (%d)" % codes.size())
	for m in codes:
		assert_true(BillingNet.TEXT.has(m.get_string(1)), "tekst dla %s" % m.get_string(1))
	for req: Dictionary in [BillingNet.catalog_request(), BillingNet.start_request(_offer(4)), BillingNet.start_request(BillingNet.decoration_offer(ShopNet.COSMETIC_FLAG, 7)), BillingNet.confirm_request("gold_50", "t")]:
		var keys := edge.get_slice("  %s: new Set([" % req["action"], 1).get_slice("]", 0)
		for key: String in req:
			assert_true(keys.contains('"%s"' % key), "%s zna pole %s" % [req["action"], key])
	var fake := FakeBilling.new()
	var real := BillingClient.new()
	for m: String in ["start_connection", "get_connection_state", "is_ready", "query_product_details", "query_purchases", "purchase",
			"set_obfuscated_account_id", "set_obfuscated_profile_id"]:
		assert_true(real.has_method(m) and fake.has_method(m), "wtyczka ma %s" % m)
	for s: String in ["connected", "connect_error", "query_product_details_response", "query_purchases_response", "on_purchase_updated"]:
		assert_true(real.has_signal(s), "wtyczka ma sygnał %s" % s)
	fake.free()
	real.free()
	return true


# --- Przebieg ------------------------------------------------------------------------------------

func test_paid_purchase() -> bool:
	_setup()
	_to_google()
	assert_eq(_fake.ids, ["a".repeat(64), INTENT], "Google dostaje id konta i zgody z serwera")
	assert_eq(_fake.bought, ["gold_150"], "okno Google")
	assert_true(_p.covers_game() and not _p.buy(_p.catalog.find("gold_50"), 0), "drugie dotknięcie nic nie kupuje")
	_fake.on_purchase_updated.emit(_bought("gold_150", "tok"))
	assert_true(_out.is_empty(), "po zapłacie gra czeka na serwer")
	_p.tick(1)
	assert_eq(_net.sent_requests[-1]["body"], BillingNet.confirm_request("gold_150", "tok"), "token do serwera, bez ilości i ceny")
	_reply(Call.CONFIRM, {"status": "granted", "gold": 150})
	assert_eq(_out, [["granted", 150, true]], "wynik z serwera")
	assert_eq(_p.step, PlayPurchases.Step.IDLE, "Targ wolny")
	_fake.query_purchases_response.emit(_bought("gold_150", "tok"))
	_p.tick(100_000)
	assert_eq(_confirms(), 1, "rozliczony token nie idzie drugi raz")
	_free()
	return true


func test_refusals_and_cancel() -> bool:
	for code: String in ["weekly_limit", "season_limit", "purchases_blocked", "purchases_disabled"]:
		_setup()
		_p.buy(BillingNet.offer_from(_row(5, "gold_150", 150)), 0)
		_reply(Call.START, {"error": code}, 409)
		assert_eq(_out, [[code, 0, true]], "odmowa %s" % code)
		assert_true(_fake.bought.is_empty(), "bez zgody nie ma okna Google")
		_free()
	_setup()
	_p.buy(BillingNet.offer_from(_row(5, "gold_150", 150)), 0)
	_reply(Call.START, {"intent_id": INTENT, "product_id": "gold_150", "account_id": "a".repeat(64), "gold": 100})
	assert_eq(_out, [["offer_unavailable", 0, true]], "inna ilość niż w okienku: bez zapłaty")
	assert_true(_fake.bought.is_empty(), "okno Google zamknięte")
	_free()
	_setup()
	_to_google()
	_fake.on_purchase_updated.emit({"response_code": BillingNet.GOOGLE_CANCELED})
	assert_eq(_out, [["canceled", 0, true]], "anulowanie")
	_p.tick(1)
	assert_eq(_confirms(), 0, "nic nie idzie do serwera")
	_free()
	_setup()
	_to_google()
	_fake.on_purchase_updated.emit({"response_code": 3})
	assert_eq(_out, [["google:3", 0, true]], "błąd Google z numerem")
	assert_true(BillingNet.text("google:3").ends_with("(3)"), "numer dla gracza")
	_free()
	return true


func test_pending_then_paid() -> bool:
	_setup()
	_to_google()
	_fake.on_purchase_updated.emit(_bought("gold_150", "tok", BillingNet.STATE_PENDING))
	assert_eq(_out, [["pending", 0, true]], "płatność w toku odblokowuje Targ")
	_p.tick(1)
	assert_eq(_confirms(), 0, "przed zaksięgowaniem nic")
	_p.wake(50_000)
	assert_true(_fake.purchase_queries > 0, "powrót pyta Google o zakupy")
	_fake.query_purchases_response.emit(_bought("gold_150", "tok"))
	_net.handle_purchase(Call.CATALOG, OK, 200, JSON.stringify(_catalog()))
	_p.tick(50_001)
	_reply(Call.CONFIRM, {"status": "granted", "gold": 150})
	assert_eq(_out[-1], ["granted", 150, false], "dokończony zakup")
	_free()
	return true


## Serwer milczy po zapłacie: ponawianie, po SETTLE_MS „dotrze wkrótce” i wolny Targ, a po powrocie kolejna próba.
func test_settle_timeout_and_resume() -> bool:
	_setup()
	_to_google()
	_fake.on_purchase_updated.emit(_bought("gold_150", "tok"))
	var now := 0
	while _out.is_empty() and now < 60_000:
		_p.tick(now)
		if _net.sent_requests[-1]["call"] == Call.CONFIRM and _p._confirm_sent:
			_reply(Call.CONFIRM, {"error": "try_again"}, 503)
		now += 1000
	assert_eq(_out, [["later", 0, true]], "bez odpowiedzi: złoto dotrze wkrótce")
	assert_true(now > PlayPurchases.SETTLE_MS and now <= PlayPurchases.SETTLE_MS + 2000, "po 30 s (%d)" % now)
	assert_true(_confirms() >= 7 and _confirms() <= 9, "ponawia co 4 s (%d)" % _confirms())
	_fake.query_purchases_response.emit(_bought("gold_150", "tok"))
	if _p._catalog_due == false:
		_reply(Call.CATALOG, _catalog())
	_p.tick(now + 5000)
	_reply(Call.CONFIRM, {"status": "already", "gold": 150})
	assert_eq(_out[-1], ["already", 150, false], "złoto dały już powiadomienia Google")
	_free()
	return true


## Zapłata bez sieci: karta nie czeka bez końca, choć żądanie nigdy nie wyszło.
func test_offline_after_payment() -> bool:
	_setup()
	_to_google()
	_net._purchase_call = Call.CATALOG
	_fake.on_purchase_updated.emit(_bought("gold_150", "tok"))
	_p.tick(1000)
	_p.tick(1000 + PlayPurchases.SETTLE_MS)
	assert_eq(_out, [["later", 0, true]], "Targ wolny po 30 s")
	_free()
	return true


func test_other_account_told_once() -> bool:
	_setup()
	for token: String in ["a", "b"]:
		_fake.query_purchases_response.emit(_bought("gold_50", token))
		_p.tick(0)
		_reply(Call.CONFIRM, {"error": "wrong_account"}, 409)
	assert_eq(_out, [["wrong_account", 0, false]], "jeden komunikat na uruchomienie")
	_fake.query_purchases_response.emit(_bought("gold_50", "a"))
	_p.tick(0)
	assert_eq(_confirms(), 2, "bez ponawiania w kółko")
	_fake.query_purchases_response.emit(_bought("gold_50", "c"))
	_p.tick(0)
	_reply(Call.CONFIRM, {"status": "no_consent", "gold": 0})
	assert_eq(_out[-1], ["no_consent", 0, false], "nieprzyjęty: gracz wie o zwrocie")
	_free()
	return true


func test_google_edge_cases() -> bool:
	_setup()
	_to_google()
	_fake.on_purchase_updated.emit({"response_code": BillingNet.GOOGLE_OWNED})
	assert_true(_out.is_empty() and _fake.purchase_queries == 1, "gra najpierw pyta o niedokończony zakup")
	_fake.query_purchases_response.emit({"response_code": 0, "purchases": []})
	_p.tick(1)
	assert_eq(_out, [["owned", 0, true]], "Google go nie oddało: spróbuj za chwilę")
	_free()
	_setup()
	_to_google()
	_p.tick(1_000_000)
	assert_true(_out.is_empty(), "otwarte okno Google nie ma limitu czasu")
	_p.wake(1_000_000)
	_p.tick(1_000_000 + PlayPurchases.PAY_RETURN_MS)
	assert_eq(_out, [["google", 0, true]], "po powrocie bez wyniku Targ się odblokowuje")
	_fake.on_purchase_updated.emit(_bought("gold_150", "late"))
	assert_eq(_p._queue.size(), 1, "spóźniony wynik i tak się rozliczy")
	_free()
	_setup()
	_fake.ready = false
	var before := _fake.connects
	_fake.connect_error.emit(3, "x")
	assert_eq(_fake.connects, before, "bez pętli połączeń po błędzie")
	_free()
	return true


## Lista zakupów po powrocie wyprzedza sygnał zapłaty: wynik i tak odblokowuje Targ, a token idzie raz.
func test_query_before_purchase_signal() -> bool:
	_setup()
	_to_google()
	_p.wake(0)
	_fake.query_purchases_response.emit(_bought("gold_150", "tok"))
	_reply(Call.CATALOG, _catalog())
	_p.tick(1)
	_reply(Call.CONFIRM, {"status": "granted", "gold": 150})
	_fake.on_purchase_updated.emit(_bought("gold_150", "tok"))
	_p.tick(100_000)
	assert_eq(_out, [["granted", 150, true]], "jeden wynik")
	assert_eq([_p.step, _confirms()], [PlayPurchases.Step.IDLE, 1], "Targ wolny, token raz")
	_free()
	return true


## Niedokończony zakup blokuje następny: gracz dostaje w Targu wynik tamtego zakupu, także drugi raz (L8).
func test_owned_shows_old_result() -> bool:
	for c: Array in [[{"error": "wrong_account"}, 409, "wrong_account"], [{"status": "no_consent", "gold": 0}, 200, "no_consent"],
			[{"status": "already", "gold": 150}, 200, "owned"], [{"status": "granted", "gold": 150}, 200, "granted"]]:
		_setup()
		_fake.query_purchases_response.emit(_bought("gold_150", "old"))
		_p.tick(0)
		_reply(Call.CONFIRM, {"error": "wrong_account"}, 409)
		_out.clear()
		_to_google()
		_fake.on_purchase_updated.emit({"response_code": BillingNet.GOOGLE_OWNED})
		assert_true(not _p.busy_product().is_empty(), "karta czeka na wynik")
		_fake.query_purchases_response.emit(_bought("gold_150", "old"))
		_reply(Call.CATALOG, _catalog())
		_p.tick(1)
		_reply(Call.CONFIRM, c[0] as Dictionary, c[1] as int)
		assert_eq(_out.size(), 1, "jeden wynik %s" % c[2])
		assert_eq([_out[0][0], _out[0][2]], [c[2], true], "wynik starego zakupu %s" % c[2])
		_free()
	_setup()
	_to_google()
	_fake.on_purchase_updated.emit({"response_code": BillingNet.GOOGLE_OWNED})
	_p.tick(5)
	_p.tick(5 + PlayPurchases.PAY_RETURN_MS)
	assert_eq(_out, [["owned", 0, true]], "Google milczy: Targ się odblokowuje")
	_free()
	return true


func test_failed_catalog_keeps_packs() -> bool:
	_setup()
	_to_google()
	_fake.on_purchase_updated.emit({"response_code": BillingNet.GOOGLE_CANCELED})
	_p.tick(1)
	_net.handle_purchase(Call.CATALOG, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	assert_true(_p.catalog != null and not _p.catalog.priced_groups().is_empty(), "brak sieci nie chowa paczek")
	_p.refresh()
	_p.tick(2)
	_reply(Call.CATALOG, {"open": false, "offers": []})
	assert_true(_p.catalog == null, "serwer nie sprzedaje: paczek nie ma")
	_free()
	return true


## Zaległy token z odpowiedzią w drodze nie wydłuża czekania na nowy zakup ponad SETTLE_MS.
func test_old_token_does_not_delay_new() -> bool:
	_setup()
	_fake.query_purchases_response.emit(_bought("gold_50", "old"))
	_p.refresh()
	_p.tick(0)
	_p.refresh()
	_reply(Call.CONFIRM, {"error": "try_again"}, 503)
	_p.tick(1)
	_reply(Call.CATALOG, _catalog())
	_fake.query_product_details_response.emit({"response_code": 0, "product_details": [_price("gold_150")]})
	_p.buy(_p.catalog.find("gold_150"), 2)
	_reply(Call.START, {"intent_id": INTENT, "product_id": "gold_150", "account_id": "a".repeat(64), "gold": 150})
	_p.tick(5000)
	assert_true(_p._confirm_sent, "stary token w drodze")
	_fake.on_purchase_updated.emit(_bought("gold_150", "new"))
	_p.tick(6000)
	_reply(Call.CONFIRM, {"error": "try_again"}, 503)
	_p.tick(6001)
	assert_eq((_net.sent_requests[-1]["body"] as Dictionary).get("purchase_token"), "new", "po odpowiedzi idzie nowy zakup")
	_reply(Call.CONFIRM, {"error": "try_again"}, 503)
	_p.tick(6000 + PlayPurchases.SETTLE_MS)
	assert_eq(_out, [["later", 0, true]], "Targ wolny po 30 s od zapłaty")
	_free()
	return true


func test_no_second_connection_while_connecting() -> bool:
	_setup()
	_fake.ready = false
	_fake.state = BillingClient.ConnectionState.CONNECTING
	var before := _fake.connects
	_p.wake(0)
	assert_eq(_fake.connects, before, "łączy się: bez drugiej próby")
	_fake.state = BillingClient.ConnectionState.DISCONNECTED
	_p.wake(0)
	assert_eq(_fake.connects, before + 1, "rozłączony: łączy od nowa")
	_free()
	return true


# --- Targ ----------------------------------------------------------------------------------------

func _panel(extra: Dictionary = {}) -> ShopPanel:
	var p := ShopPanel.new()
	p.open(Economy.new(0))
	var free := ShopNet.parse_catalog([{"group_id": 1, "group_name": "Dary", "offer_id": 1, "slot": 1, "name": "Złoto",
			"kind": 0, "resource": EconomyConfig.Res.GOLD, "amount": 5}], 0)
	p.set_groups(free, true)
	var ads := AdNet.Catalog.new()
	var ad_group := ShopNet.Group.new()
	var ad := ShopNet.Offer.new()
	ad.id = 5  # to samo id co paczka gold_150: reklamy mają osobną tabelę
	ad.ad = true
	ad.daily_limit = 2
	ad.resource = EconomyConfig.Res.GOLD
	ad.amount = 5
	ad_group.offers = [ad] as Array[ShopNet.Offer]
	ads.groups = [ad_group] as Array[ShopNet.Group]
	p.set_ads(ads, true)
	var c := BillingNet.parse_catalog(_catalog(extra))
	c.set_prices({"gold_50": "4,99 PLN", "gold_150": "12,99 PLN"} as Dictionary[String, String])
	p.google_linked = true
	p.set_paid(c)
	p.select_tab(ShopPanel.Tab.GOLD)
	return p


func _pack_at(p: ShopPanel, i: int, view: Vector2) -> Vector2:
	p.first = 2
	return ShopPanel.button_rect(ShopPanel.offer_rects(view, 0, p.shown_groups()[2].offers)[i]).get_center()


func test_panel_buys_after_consent() -> bool:
	var p := _panel()
	var paid: Array = []
	var other: Array = []
	p.pay_requested.connect(func(o: ShopNet.Offer) -> void: paid.append(o.product))
	p.ad_requested.connect(func(id: int, _r: int) -> void: other.append(id))
	p.claim_requested.connect(func(id: int) -> void: other.append(id))
	var view := Vector2(320, 180)
	assert_eq(p.shown_groups().size(), 3, "reklamy, darmowe, a paczki na końcu")
	var at := _pack_at(p, 1, view)
	p.activate(p.target_at(at, view))
	assert_true(p.confirm_pay != null and paid.is_empty(), "cena otwiera okienko")
	p.activate(ShopPanel.Target.CONFIRM_OUTSIDE)
	assert_true(p.confirm_pay == null and paid.is_empty(), "dotknięcie poza okienkiem anuluje")
	p.activate(p.target_at(at, view))
	p.activate(p.target_at(ShopPanel.confirm_buy_rect(view, ShopPanel.PAY_SIZE).get_center(), view))
	assert_eq(paid, ["gold_150"], "Kup")
	p.activate(p.target_at(at, view))
	p.activate(ShopPanel.Target.CARD + 1)
	assert_true(p.confirm_pay == null and paid.size() == 1 and other.is_empty(), "w trakcie zakupu Targ czeka")
	p.pay_done(BillingNet.text("canceled"))
	assert_true(p.paying.is_empty(), "po wyniku wolny")
	assert_true(ShopPanel.tab_groups(p.all_groups(), ShopPanel.Tab.PINNED, [5, 4] as Array[int]).is_empty(), "paczek nie przypina się")
	p.free()
	return true


func test_panel_login_and_limits() -> bool:
	var view := Vector2(320, 180)
	var p := _panel()
	p.google_linked = false
	var logins: Array = []
	p.login_requested.connect(func(o: ShopNet.Offer) -> void: logins.append(o.product))
	p.activate(p.target_at(_pack_at(p, 0, view), view))
	assert_true(logins == ["gold_50"] and p.confirm_pay == null, "bez konta Google: logowanie, bez okienka")
	p.activate(p.target_at(_pack_at(p, 0, view), view))
	assert_eq(logins.size(), 1, "drugie dotknięcie nie zaczyna drugiego logowania")
	p.pay_done("")
	p.google_linked = true
	p.ask_pay("gold_50")
	assert_true(p.confirm_pay != null, "po logowaniu wraca okienko")
	p.free()
	var week := [_row(4, "gold_50", 50, {"weekly_used": 6})]
	for c: Array in [[{"blocked": true}, "purchases_blocked"], [{"season_used": 951}, "season_limit"], [{"offers": week}, "weekly_limit"]]:
		p = _panel(c[0] as Dictionary)
		var told: Array = []
		p.long_text.connect(func(text: String) -> void: told.append(text))
		p.activate(p.target_at(_pack_at(p, 0, view), view))
		assert_eq(told + [p.status], [BillingNet.text(c[1] as String), ""], "cały powód w okienku %s" % c[1])
		p.ask_pay("gold_50")
		assert_true(p.confirm_pay == null, "bez okienka przy %s" % c[1])
		p.free()
	p = _panel({"season_used": 950})
	p.ask_pay("gold_50")
	assert_true(p.confirm_pay != null, "równo do limitu wolno")
	p.set_paid(null)
	assert_true(p.confirm_pay == null and p.shown_groups().size() == 2, "katalog zniknął: okienko też")
	p.free()
	return true


## Wynik zakupu: krótki w linii stanu w całości, długi w okienku. Wóz kupca nie czeka na zakup z Targu.
func test_result_readable_and_merchant_free() -> bool:
	var was := Lang.locale
	Lang.load_translations()
	for lang: String in ["pl", "en"]:
		Lang.locale = lang
		for code: String in BillingNet.TEXT:
			var p := _panel()
			var told: Array = []
			p.long_text.connect(func(text: String) -> void: told.append(text))
			p.pay_done(BillingNet.text(code))
			if told.is_empty():
				assert_true(PixelFont.text_width(p.status) <= ShopPanel.status_width(Vector2(320, 180)), "%s %s w linii" % [lang, code])
			else:
				assert_eq(told, [BillingNet.text(code)], "%s %s w okienku" % [lang, code])
				assert_true(InfoPopup.wrapped(PackedStringArray([told[0]])).size() <= 4, "%s %s mieści się" % [lang, code])
			p.free()
	Lang.locale = was
	var m := _panel()
	m.paying = "gold_50"
	m.open_merchant(Economy.new(0))
	assert_true(m.paying.is_empty(), "wóz kupca nie jest zablokowany")
	m.pay_done("Zakup anulowany")
	assert_true(m.status.is_empty(), "wynik z Targu nie trafia do wozu")
	m.free()
	return true


## „Zakup dotarł” tylko przy dokładnie tym złocie, na które gra czeka.
func test_purchase_label_matches_gold() -> bool:
	assert_true(MAIN.is_purchase_gold([0, 0, 0, 150] as Array[int], 150), "kupione złoto")
	for c: Array in [[[200, 0, 0, 0], 150], [[200, 0, 0, 150], 150], [[0, 0, 0, 40], 150], [[0, 0, 0, 150], 0]]:
		var got: Array[int] = []
		got.assign(c[0] as Array)
		assert_true(not MAIN.is_purchase_gold(got, c[1] as int), "zwykły łup %s" % str(c))
	return true


func test_texts_and_layout_fit() -> bool:
	var was := Lang.locale
	Lang.load_translations()
	var view := Vector2(320, 180)
	var p := _panel({"season_used": 850})
	p.season = SeasonState.new()
	p.season.has_season = true
	p.season.running = true
	p.season.now_s = 1000
	p.season.ends_at = 1000 + 28 * 86400 + 60
	p.season.received_ms = Time.get_ticks_msec()
	var box := ShopPanel.confirm_rect(view, ShopPanel.PAY_SIZE)
	assert_true(box.position.y >= ShopPanel.LIST_TOP and box.end.y <= ShopPanel.list_bottom(view), "okienko w liście")
	assert_true(ShopPanel.confirm_buy_rect(view, ShopPanel.PAY_SIZE).position.y
			>= box.position.y + PixelUi.PANEL_BORDER + 4 + 3 * (PixelFont.LINE + 2), "trzy linie nad przyciskami")
	for lang: String in ["pl", "en"]:
		Lang.locale = lang
		var o := p.paid.find("gold_150")
		o.price_text = "12999,99 HUF"
		for line in p.pay_lines(o):
			assert_true(PixelFont.text_width(line) <= int(box.size.x) - 2 * (PixelUi.PANEL_BORDER + 2), "%s: %s" % [lang, line])
		for st: int in [ShopPanel.CardState.READY, ShopPanel.CardState.WEEK_LIMIT, ShopPanel.CardState.SEASON_LIMIT, ShopPanel.CardState.BLOCKED]:
			var label := ShopPanel.button_label(st, o, 0)
			assert_true(PixelFont.text_width(label) <= ShopPanel.CARD_TEXT_W - 4, "%s przycisk: %s" % [lang, label])
		for code: String in BillingNet.TEXT:
			if code != "wrong_account":
				assert_true(PixelFont.text_width(BillingNet.text(code)) <= Hud.MESSAGE_MAX_WIDTH, "%s pasek: %s" % [lang, BillingNet.text(code)])
	Lang.locale = was
	assert_eq(p.pay_lines(p.paid.find("gold_50"))[1], "Złoto przepadnie z końcem sezonu: za 28 dni", "koniec sezonu")
	p.season = null
	assert_eq(p.pay_lines(p.paid.find("gold_50"))[1], "Złoto przepadnie z końcem sezonu", "bez sezonu bez liczby dni")
	assert_eq([ShopPanel.season_left(86400), ShopPanel.season_left(3600)], ["1 dzień", "1 h"], "ostatnie dni")
	p.free()
	return true


## Telefon nie dopisuje złota: wynik zakupu tylko zapisuje zamek, a kwota przychodzi w `loot_applied`.
func test_gold_only_from_server() -> bool:
	for path: String in ["res://scripts/net/play_purchases.gd", "res://scripts/net/billing_net.gd"]:
		assert_true(not FileAccess.get_file_as_string(path).contains("economy"), "%s bez zapasów" % path.get_file())
	var body := FileAccess.get_file_as_string("res://scripts/main.gd").get_slice("func _on_purchase_settled", 1).get_slice("\nfunc ", 0)
	assert_true(not body.contains("economy.") and body.contains("net.flush()"), "tylko zapis zamku")
	return true
