extends TestCase
## Reklamy z nagrodą w kliencie (#33, ADR 0074): oferty za reklamę z `ad_catalog` (rodzaje tylko za reklamę,
## limity doby), nonce i odczyt wyniku po SSV (nagroda tylko z serwera), okna ×2 w ekonomii (deterministyczne,
## offline, w zapisie), przebieg RewardedAds na atrapie wtyczki, karty Targu i przycisk Reklama w Kolejce.

const MIGRATION := "res://supabase/migrations/20261204170000_ad_rewards.sql"
## Migracja z łącznym limitem doby z panelu (ADR 0151).
const TOTAL_MIGRATION := "res://supabase/migrations/20270204100000_ad_settings.sql"
const EDGE := "res://supabase/functions/ad_reward/index.ts"
const PLUGIN := "res://tools/android/ads_plugin/src/main/java/com/shivetay/dunhold/ads/DunholdAds.kt"
const UID := "00000000-0000-0000-0000-0000000033a1"
const NONCE := "11111111-2222-4333-8444-555555555555"
const SESSION_PATH := "user://test_rewarded_ads_session.json"
const SYNC_PATH := "user://test_rewarded_ads_sync.json"
const NOW := 1_700_000_000_000
const MIN := 60 * 1000
const HOUR := 60 * MIN
const R := EconomyConfig.Res


## Atrapa wtyczki DunholdAds: te same metody i sygnały, wynik sterowany z testu.
class FakeAds:
	extends Object
	signal consent_finished(can_request: bool, error: String)
	signal ad_loaded
	signal ad_failed_to_load(code: int)
	signal ad_failed_to_show(code: int)
	signal reward_earned
	signal ad_closed(earned: bool)
	signal privacy_options_closed(error: String)
	signal consent_info_updated
	var consented := false
	var loaded := false
	var shown: Array = []
	var loads := 0
	var privacy_forms := 0
	var privacy_required := false
	var refreshes := 0

	func is_configured() -> bool:
		return true

	func can_request_ads() -> bool:
		return consented

	func request_consent() -> void:
		pass

	func is_loaded() -> bool:
		return loaded

	func load_rewarded() -> void:
		loads += 1

	func show_rewarded(user_id: String, custom_data: String) -> void:
		shown.append([user_id, custom_data])
		loaded = false

	func show_privacy_options() -> void:
		privacy_forms += 1

	func privacy_options_required() -> bool:
		return privacy_required

	func refresh_consent_info() -> void:
		refreshes += 1


func _row(offer: int, kind: int, extra: Dictionary) -> Dictionary:
	var r := {"group_id": 7, "group_name": "Reklamy", "sort_order": 100, "group_icon": null, "offer_id": offer,
			"slot": 1, "name": "", "icon": null, "kind": kind, "resource": null, "amount": null, "bundle": null,
			"build_minutes": null, "build_percent": null, "boost_minutes": null, "daily_limit": 6, "used_today": 0,
			"total_today": 2, "total_limit": 30, "day_ends_at": "2026-12-04T23:00:00+00:00",
			"server_now": "2026-12-04T20:00:00+00:00"}
	r.merge(extra, true)
	return r


func _online_client() -> SupabaseClient:
	SupabaseSession.clear(SESSION_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	c.fake_transport = true
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))
	c.sent_requests.clear()
	return c


# --- Oferty i kontrakt z serwerem -------------------------------------------------------------------

func test_ad_kinds_only_for_ads() -> bool:
	var pct := _row(1, ShopNet.Kind.BUILD_PERCENT, {"build_percent": 25, "build_minutes": 15})
	var boost := _row(2, ShopNet.Kind.BOOST, {"boost_minutes": 60})
	assert_true(ShopNet.offer_from(pct, 0) == null, "procent nie przechodzi w zwykłym sklepie")
	assert_true(ShopNet.offer_from(boost, 0) == null, "×2 nie przechodzi w zwykłym sklepie")
	var o := AdNet.offer_from(pct)
	assert_true(o != null and o.ad, "procent za reklamę")
	assert_eq([o.build_percent, o.build_minutes, o.daily_limit, o.used_today], [25, 15, 6, 0], "pola procentu")
	assert_eq(o.name, ShopNet.BUILD_PERCENT_NAME, "domyślna nazwa")
	var b := AdNet.offer_from(boost)
	assert_eq([b.kind, b.resource, b.boost_minutes], [ShopNet.Kind.BOOST, -1, 60], "×2 z wyborem surowca")
	assert_eq(AdNet.offer_from(_row(3, ShopNet.Kind.BOOST, {"boost_minutes": 60, "resource": 2})).resource, R.FOOD,
			"×2 z surowcem z oferty")
	for bad: Dictionary in [
		_row(4, ShopNet.Kind.BUILD_PERCENT, {"build_percent": 0, "build_minutes": 15}),
		_row(5, ShopNet.Kind.BUILD_PERCENT, {"build_percent": 101, "build_minutes": 15}),
		_row(6, ShopNet.Kind.BUILD_PERCENT, {"build_percent": 25, "build_minutes": 4}),
		_row(7, ShopNet.Kind.BOOST, {"boost_minutes": 4}),
		_row(8, ShopNet.Kind.BOOST, {"boost_minutes": 60, "resource": 3}),
		_row(9, ShopNet.Kind.RESOURCE, {"resource": 0, "amount": 100, "daily_limit": 0}),
		_row(10, ShopNet.Kind.RESOURCE, {"resource": 0, "amount": 100, "daily_limit": null}),
	]:
		assert_true(AdNet.offer_from(bad) == null, "zła oferta odrzucona: %s" % bad["offer_id"])
	var gold := AdNet.offer_from(_row(11, ShopNet.Kind.RESOURCE, {"resource": R.GOLD, "amount": 5_000_000, "used_today": 99}))
	assert_eq([gold.amount, gold.used_today], [5_000_000, 6], "złoto bez górnej granicy, licznik do limitu")
	return true


func test_catalog_counters_and_speedup() -> bool:
	var now := 1000
	var cat := AdNet.parse_catalog([
		_row(1, ShopNet.Kind.BUILD_PERCENT, {"build_percent": 25, "build_minutes": 15, "used_today": 6}),
		_row(2, ShopNet.Kind.BUILD, {"build_minutes": 30, "slot": 2, "daily_limit": 2, "used_today": 1}),
		_row(3, ShopNet.Kind.BOOST, {"boost_minutes": 60, "slot": 3}),
		"zły wiersz",
	], now)
	assert_eq(cat.groups.size(), 1, "jedna grupa")
	assert_eq(cat.groups[0].offers.size(), 3, "trzy oferty")
	assert_eq([cat.total_today, cat.total_limit], [2, 30], "liczniki doby")
	assert_eq(cat.day_ends_ms, now + 3 * HOUR, "koniec doby z czasów serwera")
	assert_eq(cat.speedup_offer().id, 2, "pierwsze skrócenie z wolnym limitem")
	cat.note_granted(2, 0)
	assert_eq([cat.groups[0].offers[1].used_today, cat.total_today], [2, 3], "licznik oferty i łączny")
	assert_true(cat.speedup_offer() == null, "oba skrócenia wyczerpane")
	cat.total_today = cat.total_limit
	assert_true(cat.total_used_up(), "łączny limit")
	assert_eq(AdNet.parse_catalog("x", now).groups.size(), 0, "zła odpowiedź")
	return true


func test_start_poll_and_boost_parsing() -> bool:
	assert_eq(AdNet.start_request(12, -1), {"offer_id": 12}, "bez surowca")
	assert_eq(AdNet.start_request(12, 1), {"offer_id": 12, "resource": 1}, "z surowcem")
	assert_eq(AdNet.parse_start({"nonce": NONCE, "user_id": UID}), {"nonce": NONCE, "user_id": UID}, "nonce")
	assert_eq(AdNet.parse_start({"nonce": "x&select=*", "user_id": UID}), {}, "nonce nie UUID")
	assert_eq(AdNet.poll_path("x&or=(status.eq.granted)"), "", "nic spoza UUID w adresie")
	assert_true(AdNet.poll_path(NONCE).begins_with("/rest/v1/ad_rewards?nonce=eq.%s&select=" % NONCE), "adres odczytu")
	assert_eq(int(AdNet.parse_poll([{"status": "pending"}])["status"]), AdNet.Status.PENDING, "czeka")
	assert_eq(int(AdNet.parse_poll([])["status"]), AdNet.Status.UNKNOWN, "brak wiersza")
	var rej := AdNet.parse_poll([{"status": "rejected", "reason": "daily_limit"}])
	assert_eq([int(rej["status"]), rej["reason"]], [AdNet.Status.REJECTED, "daily_limit"], "odmowa z powodem")
	assert_eq(AdNet.parse_poll([{"status": "rejected", "reason": "<b>x</b>"}])["reason"], "", "zły powód pominięty")
	var build := AdNet.parse_poll([{"status": "granted", "shop_claims": {"kind": 3, "build_minutes": 31}}])
	assert_eq([int(build["status"]), int(build["claim"]["kind"]), int(build["claim"]["build_minutes"])],
			[AdNet.Status.GRANTED, ShopNet.Kind.BUILD_PERCENT, 31], "skrócenie procentowe jako policzone minuty")
	var boost := AdNet.parse_poll([{"status": "granted", "shop_claims": [{"kind": 4, "resource": 1, "boost_minutes": 60}]}])
	assert_eq([int(boost["claim"]["resource"]), int(boost["claim"]["boost_minutes"])], [R.STONE, 60], "okno ×2")
	assert_eq(ShopNet.reward_text(boost["claim"] as Dictionary), "×2 Ka 1 h", "tekst nagrody ×2")
	assert_eq(AdNet.claim_from({"kind": 4, "boost_minutes": 60}), {}, "×2 bez surowca w odbiorze")
	var res := AdNet.parse_poll([{"status": "granted", "shop_claims": {"kind": 0, "resource": 0, "amount": 700}}])
	assert_eq(int(res["claim"]["amount"]), 700, "przycięta przez serwer ilość")
	var windows := AdNet.parse_boosts([
		{"resource": 0, "starts_at": "2026-12-04T20:00:00+00:00", "ends_at": "2026-12-04T21:00:00+00:00"},
		{"resource": 3, "starts_at": "2026-12-04T20:00:00+00:00", "ends_at": "2026-12-04T21:00:00+00:00"},
		{"resource": 1, "starts_at": "2026-12-04T21:00:00+00:00", "ends_at": "2026-12-04T20:00:00+00:00"},
		{"resource": 2, "starts_at": null, "ends_at": "2026-12-04T21:00:00+00:00"},
	])
	assert_eq(windows.size(), 1, "tylko poprawne okno drewna")
	assert_eq(windows[0][2] - windows[0][1], HOUR, "godzina")
	return true


## Kody i liczby klienta zgodne z migracją i Edge Function.
func test_matches_server() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("f.key = '%s'" % AdNet.FLAG), "flaga ads w ad_start")
	var total_sql := FileAccess.get_file_as_string(TOTAL_MIGRATION)
	assert_true(total_sql.contains("daily_total_limit integer not null default %d" % AdNet.TOTAL_LIMIT), "łączny limit na start")
	assert_true(total_sql.contains("v_total >= v_total_limit then"), "ad_start liczy z ad_settings")
	assert_true(sql.contains("BOOST_MIN = %d" % ShopNet.BOOST_MIN), "najkrótsze okno")
	assert_true(sql.contains("kind between 0 and %d" % ShopNet.Kind.BOOST), "rodzaje ofert")
	for col: String in ["nonce uuid", "status text", "reason text", "resource smallint", "claim_id bigint references public.shop_claims"]:
		assert_true(sql.contains("add column " + col), "kolumna ad_rewards: %s" % col)
	for col: String in AdNet.POLL_SELECT.replace("(", ",").replace(")", "").split(","):
		assert_true(sql.contains(col), "kolumna z odczytu wyniku: %s" % col)
	var edge := FileAccess.get_file_as_string(EDGE)
	var start := edge.find("const ERRORS")
	var block := edge.substr(start, edge.find("};", start) - start)
	for line in block.split("\n"):
		var code := line.strip_edges().get_slice(":", 0)
		if code.is_valid_identifier() and code != "const":
			assert_true(AdNet.ERROR_TEXT.has(code), "tekst dla kodu %s" % code)
	assert_true(not FeatureFlags.default_for(AdNet.FLAG), "bez wiersza flagi reklamy są wyłączone")
	for code: String in AdNet.ERROR_TEXT:
		assert_true(PixelFont.text_width(AdNet.error_text(code)) <= 200, "komunikat %s mieści się" % code)
	return true


func test_client_ads_requests() -> bool:
	var net := _online_client()
	assert_true(net.load_ads(), "katalog")
	assert_true(not net.load_boosts(), "jedno żądanie reklam naraz")
	var loaded: Array = []
	var started: Array = []
	var polled: Array = []
	var boosts: Array = []
	net.ads_loaded.connect(func(c: AdNet.Catalog, ok: bool) -> void: loaded.append([c.groups.size(), ok]))
	net.ad_started.connect(func(s: Dictionary, e: String) -> void: started.append([s.get("nonce", ""), e]))
	net.ad_polled.connect(func(r: Dictionary, ok: bool) -> void: polled.append([r.get("status", -1), ok]))
	net.boosts_loaded.connect(func(b: Array[PackedInt64Array], ok: bool) -> void: boosts.append([b.size(), ok]))
	net.handle_ads(SupabaseClient.AdCall.CATALOG, HTTPRequest.RESULT_SUCCESS, 200,
			JSON.stringify([_row(1, ShopNet.Kind.BUILD, {"build_minutes": 30})]))
	assert_true(net.start_ad(1, -1), "nonce")
	assert_eq(net.sent_requests[-1]["path"], AdNet.START_PATH, "Edge Function ad_reward")
	assert_eq(net.sent_requests[-1]["body"], {"offer_id": 1}, "treść bez id gracza")
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 409, "{\"error\": \"daily_limit\"}")
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"nonce": NONCE, "user_id": UID}))
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 429, "{\"error\": \"too_many_pending\"}")
	assert_true(not net.poll_ad("zły"), "zły nonce nie idzie do sieci")
	assert_true(net.poll_ad(NONCE), "odczyt wyniku")
	assert_true(str(net.sent_requests[-1]["path"]).contains("nonce=eq." + NONCE), "nonce w adresie")
	net.handle_ads(SupabaseClient.AdCall.POLL, HTTPRequest.RESULT_SUCCESS, 200, "[{\"status\": \"pending\"}]")
	net.handle_ads(SupabaseClient.AdCall.POLL, HTTPRequest.RESULT_TIMEOUT, 0, "")
	assert_true(net.load_boosts(), "okna ×2")
	net.handle_ads(SupabaseClient.AdCall.BOOSTS, HTTPRequest.RESULT_SUCCESS, 200, "[]")
	assert_eq(loaded, [[1, true]], "katalog")
	assert_eq(started, [["", "daily_limit"], [NONCE, ""], ["", "too_many_pending"]], "nonce i odmowy")
	assert_eq(polled, [[AdNet.Status.PENDING, true], [-1, false]], "wynik i brak sieci")
	assert_eq(boosts, [[0, true]], "okna")
	assert_true(not net.is_ads_pending(), "nic nie czeka")
	net.free()
	return true


## Zegar telefonu przestawiony o 5 h w obie strony (LEKCJE, L9): godzinne okno ×2 daje dokładnie godzinę premii,
## tyle samo co przy dobrym zegarze i tyle, ile liczy serwer (`private.boost_overlap_ms`).
func test_boost_window_on_wrong_phone_clock() -> bool:
	for skew: int in [0, 5 * HOUR, -5 * HOUR]:
		var net := _online_client()
		var got: Array[PackedInt64Array] = []
		net.boosts_loaded.connect(func(b: Array[PackedInt64Array], _ok: bool) -> void: got.assign(b))
		@warning_ignore("integer_division")
		var server := (int(Time.get_unix_time_from_system()) - skew / 1000) * 1000
		var rows := [{"resource": R.WOOD, "starts_at": _iso(server), "ends_at": _iso(server + HOUR)}]
		assert_true(net.load_boosts(), "okna ×2")
		var headers := PackedStringArray(["Date: " + _http_date(server)])
		net._on_ads_completed(HTTPRequest.RESULT_SUCCESS, 200, headers, JSON.stringify(rows).to_utf8_buffer())
		net.free()
		var now := int(Time.get_unix_time_from_system() * 1000.0)
		var e := Economy.new(now - MIN)
		e.capacities.assign([1_000_000, 1_000_000, 1_000_000, 0])
		e.amounts.assign([0, 0, 0, 0])
		e.set_boosts(got)
		assert_eq(e.boosts.size(), 1, "okno trwa, zegar %d h" % [skew / HOUR])
		var left := e.boost_end_ms(R.WOOD, now) - now
		assert_true(absi(left - HOUR) <= 5000, "zostaje godzina, zegar %d h: %d ms" % [skew / HOUR, left])
		var rates: Array[int] = [3600, 0, 0, 0]
		e.update(now - MIN + 3 * HOUR, rates, rates)
		assert_eq(e.amounts[R.WOOD], 4 * 3600, "3 h produkcji i godzina premii, zegar %d h" % [skew / HOUR])
	return true


## Odpowiedź bez nagłówka Date: okna zostają bez przeliczenia, zamiast przesunąć się o cały czas uniksowy.
func test_boost_window_without_server_date() -> bool:
	var windows: Array[PackedInt64Array] = [PackedInt64Array([R.WOOD, NOW, NOW + HOUR])]
	assert_eq(AdNet.to_phone_clock(windows, -1, NOW + 5 * HOUR), windows, "bez zmian")
	return true


func _iso(ms: int) -> String:
	@warning_ignore("integer_division")
	return Time.get_datetime_string_from_unix_time(ms / 1000) + "+00:00"


func _http_date(ms: int) -> String:
	@warning_ignore("integer_division")
	var d := Time.get_datetime_dict_from_unix_time(ms / 1000)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "Mon, %02d %s %d %02d:%02d:%02d GMT" % [d["day"], months[int(d["month"]) - 1], d["year"], d["hour"],
			d["minute"], d["second"]]


# --- Okna ×2 w ekonomii -----------------------------------------------------------------------------

func _economy() -> Economy:
	var e := Economy.new(NOW)
	e.capacities.assign([1_000_000, 1_000_000, 1_000_000, 0])
	e.amounts.assign([0, 0, 1000, 0])
	return e


func test_boost_doubles_only_its_resource() -> bool:
	var e := _economy()
	e.set_boosts([PackedInt64Array([R.WOOD, NOW + HOUR, NOW + 2 * HOUR])])
	var production: Array[int] = [100, 100, 100, 0]
	var net: Array[int] = [100, 100, 40, 0]  # żywność: 100 produkcji minus 60 utrzymania
	e.update(NOW + 3 * HOUR, net, production)
	assert_eq(e.amounts[R.WOOD], 400, "drewno: 3 h po 100 plus godzina okna ×2")
	assert_eq(e.amounts[R.STONE], 300, "kamień bez okna")
	assert_eq(e.boosts.size(), 0, "skończone okno usunięte")
	var f := _economy()
	f.set_boosts([PackedInt64Array([R.FOOD, NOW, NOW + HOUR])])
	f.update(NOW + HOUR, net, production)
	assert_eq(f.amounts[R.FOOD], 1000 + 40 + 100, "żywność: bilans plus produkcja raz jeszcze (bez podwójnego utrzymania)")
	var g := _economy()
	g.set_boosts([PackedInt64Array([R.WOOD, NOW, NOW + HOUR])])
	g.update(NOW + HOUR, net)
	assert_eq(g.amounts[R.WOOD], 100, "bez produkcji (stare wywołanie) okno nic nie zmienia")
	return true


## Ten sam wynik przy naliczaniu co minutę i jednym skokiem po powrocie (offline), z oknem w środku.
func test_boost_deterministic_and_offline() -> bool:
	var windows: Array[PackedInt64Array] = [PackedInt64Array([R.STONE, NOW + 7 * MIN, NOW + 67 * MIN]),
			PackedInt64Array([R.WOOD, NOW + 30 * MIN, NOW + 90 * MIN])]
	var production: Array[int] = [77, 133, 50, 0]
	var a := _economy()
	a.set_boosts(windows)
	var b := _economy()
	b.set_boosts(windows)
	for i in range(1, 181):
		a.update(NOW + i * MIN, production, production)
	b.update(NOW + 180 * MIN, production, production)
	assert_eq(a.amounts, b.amounts, "co minutę i jednym skokiem")
	assert_eq(b.amounts[R.STONE], 133 * 3 + 133, "kamień: 3 h plus godzina ×2")
	assert_eq(b.amounts[R.WOOD], 77 * 3 + 77, "drewno: 3 h plus godzina ×2")
	return true


func test_boost_saved_and_filtered() -> bool:
	var e := _economy()
	e.set_boosts([PackedInt64Array([R.WOOD, NOW, NOW + HOUR]), PackedInt64Array([R.GOLD, NOW, NOW + HOUR]),
			PackedInt64Array([R.STONE, NOW + HOUR, NOW]), PackedInt64Array([R.FOOD, NOW - 2 * HOUR, NOW - HOUR])])
	assert_eq(e.boosts.size(), 1, "tylko poprawne i trwające okno")
	assert_eq(e.boost_end_ms(R.WOOD, NOW + MIN), NOW + HOUR, "koniec okna")
	assert_eq(e.boost_end_ms(R.WOOD, NOW + HOUR), 0, "po końcu bez okna")
	var copy := Economy.new(NOW)
	copy.load_data(JSON.parse_string(JSON.stringify(e.save_data())) as Dictionary)
	assert_eq(copy.boosts.size(), 1, "okno w zapisie")
	assert_eq(copy.boost_end_ms(R.WOOD, NOW), NOW + HOUR, "okno po wczytaniu")
	var old := Economy.new(NOW)
	old.load_data({"amounts": [1, 2, 3, 4]})
	assert_eq(old.boosts.size(), 0, "stary zapis bez okien")
	return true


## Kolejka budowy nalicza produkcję z oknem ×2 (produkcja z budynków, utrzymanie armii bez zmian).
func test_queue_uses_boosts() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var q := BuildQueue.new()
	var e := Economy.new(NOW)
	e.amounts.assign([0, 0, 0, 0])
	var rates := Economy.rates(grid)
	e.set_boosts([PackedInt64Array([R.WOOD, NOW, NOW + HOUR])])
	q.update(NOW + HOUR, grid, e)
	assert_eq(e.amounts[R.WOOD], mini(2 * rates[R.WOOD], e.capacity(R.WOOD)), "drewno ×2 przez godzinę")
	assert_eq(e.amounts[R.STONE], mini(rates[R.STONE], e.capacity(R.STONE)), "kamień zwykle")
	return true


# --- Przebieg reklamy ----------------------------------------------------------------------------------

func _flow() -> Array:
	var net := _online_client()
	var plugin := FakeAds.new()
	var ads := RewardedAds.new()
	ads.setup(net, plugin)
	var done: Array = []
	ads.finished.connect(func(id: int, claim: Dictionary, error: String) -> void: done.append([id, claim, error]))
	return [net, plugin, ads, done]


func _free(flow: Array) -> void:
	(flow[2] as RewardedAds).free()
	(flow[1] as FakeAds).free()
	(flow[0] as SupabaseClient).free()


func test_flow_grants_only_after_server() -> bool:
	var f := _flow()
	var net := f[0] as SupabaseClient
	var plugin := f[1] as FakeAds
	var ads := f[2] as RewardedAds
	var done := f[3] as Array
	assert_true(ads.available(), "wtyczka gotowa")
	assert_true(ads.watch(5, R.STONE), "start")
	assert_eq(ads.step, RewardedAds.Step.CONSENT, "najpierw zgody")
	plugin.consent_finished.emit(true, "")
	assert_eq([ads.step, plugin.loads], [RewardedAds.Step.LOADING, 1], "wczytanie reklamy")
	assert_true(net.sent_requests.is_empty(), "nonce dopiero po wczytaniu reklamy")
	plugin.loaded = true
	plugin.ad_loaded.emit()
	assert_eq(net.sent_requests[-1]["body"], {"offer_id": 5, "resource": R.STONE}, "prośba o nonce z surowcem")
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"nonce": NONCE, "user_id": UID}))
	assert_eq(plugin.shown, [[UID, NONCE]], "reklama z id gracza i nonce dla SSV")
	plugin.reward_earned.emit()
	assert_true(done.is_empty(), "sygnał wtyczki nie daje nagrody")
	plugin.ad_closed.emit(true)
	assert_eq(ads.step, RewardedAds.Step.POLLING, "czeka na serwer")
	ads.start_polling(1000)
	ads.tick(1000)
	assert_true(str(net.sent_requests[-1]["path"]).contains(NONCE), "odczyt własnego wiersza")
	net.handle_ads(SupabaseClient.AdCall.POLL, HTTPRequest.RESULT_SUCCESS, 200, "[{\"status\": \"pending\"}]")
	ads.tick(1500)
	assert_eq(net.sent_requests.size(), 2, "kolejne pytanie dopiero po odstępie")
	ads.tick(1000 + AdNet.POLL_EVERY_MS)
	net.handle_ads(SupabaseClient.AdCall.POLL, HTTPRequest.RESULT_SUCCESS, 200,
			"[{\"status\": \"granted\", \"shop_claims\": {\"kind\": 4, \"resource\": 1, \"boost_minutes\": 60}}]")
	assert_eq(done.size(), 1, "jeden wynik")
	assert_eq([done[0][0], int(done[0][1]["kind"]), done[0][2]], [5, ShopNet.Kind.BOOST, ""], "nagroda z serwera")
	assert_true(not ads.busy(), "koniec próby")
	_free(f)
	return true


func test_flow_failures() -> bool:
	var f := _flow()
	var net := f[0] as SupabaseClient
	var plugin := f[1] as FakeAds
	var ads := f[2] as RewardedAds
	var done := f[3] as Array
	plugin.consented = true
	plugin.loaded = true
	ads.watch(5)
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 409, "{\"error\": \"daily_limit\"}")
	assert_eq(done[-1][2], "daily_limit", "odmowa nonce przed reklamą")
	assert_true(plugin.shown.is_empty(), "bez nonce nie ma reklamy")
	ads.watch(5)
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"nonce": NONCE, "user_id": UID}))
	plugin.ad_closed.emit(false)
	assert_eq(done[-1][2], "not_watched", "przerwana reklama bez nagrody")
	plugin.loaded = true
	ads.watch(5)
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"nonce": NONCE, "user_id": UID}))
	plugin.ad_closed.emit(true)
	ads.start_polling(0)
	ads.tick(0)
	net.handle_ads(SupabaseClient.AdCall.POLL, HTTPRequest.RESULT_SUCCESS, 200, "[{\"status\": \"rejected\", \"reason\": \"storage_full\"}]")
	assert_eq(done[-1][2], "storage_full", "odmowa serwera po SSV")
	plugin.loaded = true
	ads.watch(5)
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"nonce": NONCE, "user_id": UID}))
	plugin.ad_closed.emit(true)
	ads.start_polling(0)
	ads.tick(0)
	net.handle_ads(SupabaseClient.AdCall.POLL, HTTPRequest.RESULT_SUCCESS, 200, "[{\"status\": \"pending\"}]")
	ads.tick(AdNet.POLL_TIMEOUT_MS)
	assert_eq(done[-1][2], "timeout", "serwer nie potwierdził w czasie")
	plugin.consented = false
	ads.watch(5)
	plugin.consent_finished.emit(false, "")
	assert_eq(done[-1][2], "no_consent", "bez zgody")
	plugin.consented = true
	ads.watch(5)
	plugin.ad_failed_to_load.emit(3)
	assert_eq(done[-1][2], "no_ad:3", "brak reklamy z numerem AdMob")
	_free(f)
	var bare := RewardedAds.new()
	var got: Array = []
	bare.finished.connect(func(_id: int, _c: Dictionary, e: String) -> void: got.append(e))
	bare.setup(null, null)
	assert_true(not bare.available(), "bez wtyczki niedostępne")
	bare.watch(1)
	assert_eq(got, ["no_plugin"], "bez wtyczki od razu błąd")
	bare.free()
	return true


## Błędy Google (ADR 0164): nieudane pytanie o zgodę to nie odmowa gracza, komunikat ma numer, a raport błędów dostaje
## sam etap i numer. Wyłączone raporty niczego nie zbierają.
func test_google_errors() -> bool:
	var f := _flow()
	var net := f[0] as SupabaseClient
	var plugin := f[1] as FakeAds
	var ads := f[2] as RewardedAds
	var done := f[3] as Array
	net.error_logger = ErrorLogger.new()
	net._errors_pending = true  # wysyłka „w drodze”: raporty zostają w kolejce do sprawdzenia
	for error: String in ["consent_update:2", "consent_form:4"]:
		ads.watch(5)
		plugin.consent_finished.emit(false, error)
		assert_eq(done[-1][2], "consent_unavailable:" + error.get_slice(":", 1), "zgoda nie wczytana: %s" % error)
	ads.watch(5)
	plugin.consent_finished.emit(true, "consent_update:2")
	assert_eq(ads.step, RewardedAds.Step.LOADING, "zapisana zgoda wystarcza mimo błędu odświeżenia")
	plugin.ad_failed_to_load.emit(3)
	plugin.consented = true
	plugin.loaded = true
	ads.watch(5)
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"nonce": NONCE, "user_id": UID}))
	plugin.ad_failed_to_show.emit(1)
	assert_eq(done[-1][2], "no_ad:1", "błąd pokazu z numerem")
	var messages: Array[String] = []
	for e in net.error_logger.take_batch():
		messages.append(e.message)
		assert_eq([e.kind, e.stack], ["error", ""], "rodzaj z bazy, bez stosu")
	assert_eq(messages, ["DunholdAds consent_update:2", "DunholdAds consent_form:4", "DunholdAds load:3",
			"DunholdAds show:1"] as Array[String], "etap i numer, bez nonce i id gracza")
	ads.show_privacy_options()
	plugin.privacy_options_closed.emit("privacy_unavailable:2")
	plugin.privacy_options_closed.emit("privacy_not_required")
	plugin.privacy_options_closed.emit("")
	assert_eq(net.error_logger.take_batch().map(func(e: ErrorReports.Entry) -> String: return e.message),
			["DunholdAds privacy_unavailable:2"], "z Ustawień tylko błąd formularza")
	assert_eq(AdNet.error_text("privacy_unavailable:2"), AdNet.error_text("privacy_unavailable") + " (2)", "numer w Ustawieniach")
	assert_true(FileAccess.get_file_as_string(PLUGIN).contains(
			"SignalInfo(\"consent_finished\", Boolean::class.javaObjectType, String::class.java)"), "sygnał wtyczki jak w atrapie")
	net.error_logger.set_enabled(false)
	plugin.loaded = false
	ads.watch(5)
	plugin.ad_failed_to_load.emit(3)
	assert_eq(net.error_logger.pending(), 0, "wyłączone raporty")
	assert_eq(AdNet.error_text("no_ad:3"), AdNet.error_text("no_ad") + " (3)", "numer w komunikacie")
	assert_true(PixelFont.text_width(AdNet.error_text("consent_unavailable:-1")) <= 200, "komunikat z numerem mieści się")
	_free(f)
	return true


## Serwer sprawdza budowę i magazyn w kopii zamku (#929): świeże zlecenie idzie na serwer od razu, a nonce czeka na
## zapis zamku, najdłużej SYNC_TIMEOUT_MS. Bez niewysłanych zmian nonce idzie od razu (test_flow_grants_only_after_server).
func test_flow_waits_for_castle_sync() -> bool:
	var f := _flow()
	var net := f[0] as SupabaseClient
	var plugin := f[1] as FakeAds
	var ads := f[2] as RewardedAds
	var done := f[3] as Array
	net.sync_state.player_id = UID
	net.sync_state.revision = 5
	net.sync_state.nickname = "Mieszko"
	net.sync_castle(4242, SaveGame.FORMAT_VERSION, {"n": 1}, "Mieszko", true)
	assert_true(net.is_castle_unsent(), "zlecenie budowy jeszcze nie na serwerze")
	plugin.consented = true
	plugin.loaded = true
	ads.watch(5)
	assert_eq(ads.step, RewardedAds.Step.SYNCING, "reklama wczytana, czeka na zapis zamku")
	ads.tick(0)
	net.handle_castle_rest(SupabaseClient.CastleCall.GET, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify([{
		"map_seed": 4242, "save_version": SaveGame.FORMAT_VERSION, "revision": 5, "data": {"n": 0},
	}]))
	assert_eq(int(net.sent_requests[-1]["call"]), SupabaseClient.CastleCall.PUSH, "zamek idzie na serwer")
	ads.tick(100)
	assert_eq(ads.step, RewardedAds.Step.SYNCING, "zapis w drodze: dalej bez nonce")
	net.handle_castle_rest(SupabaseClient.CastleCall.PUSH, HTTPRequest.RESULT_SUCCESS, 200, "[{\"revision\": 6}]")
	assert_true(not net.is_castle_unsent(), "zamek na serwerze")
	ads.tick(200)
	assert_eq(ads.step, RewardedAds.Step.STARTING, "nonce po zapisie zamku")
	assert_eq(int((net.sent_requests[-1]["body"] as Dictionary)["offer_id"]), 5, "prośba o nonce")
	net.handle_ads(SupabaseClient.AdCall.START, HTTPRequest.RESULT_SUCCESS, 409, "{\"error\": \"daily_limit\"}")
	assert_eq(done[-1][2], "daily_limit", "koniec próby")
	# zapis nie dochodzi (poprzedni w drodze): po SYNC_TIMEOUT_MS nonce idzie mimo to, decyduje serwer
	net.sync_castle(4242, SaveGame.FORMAT_VERSION, {"n": 2}, "Mieszko", true)
	plugin.loaded = true
	ads.watch(5)
	assert_eq(ads.step, RewardedAds.Step.SYNCING, "znowu czeka")
	ads.tick(1000)
	ads.tick(1000 + RewardedAds.SYNC_TIMEOUT_MS - 1)
	assert_eq(ads.step, RewardedAds.Step.SYNCING, "przed końcem czasu bez nonce")
	ads.tick(1000 + RewardedAds.SYNC_TIMEOUT_MS)
	assert_eq(ads.step, RewardedAds.Step.STARTING, "po czasie nonce mimo to")
	_free(f)
	SaveGame.delete(SYNC_PATH)
	return true


# --- Targ i Kolejka -------------------------------------------------------------------------------------

func test_shop_cards_for_ads() -> bool:
	var amounts: Array[int] = [500, 0, 0, 0]
	var caps: Array[int] = [500, 500, 500, 0]
	var wood := AdNet.offer_from(_row(1, ShopNet.Kind.RESOURCE, {"resource": 0, "amount": 100}))
	var stone := AdNet.offer_from(_row(2, ShopNet.Kind.RESOURCE, {"resource": 1, "amount": 900}))
	var build := AdNet.offer_from(_row(3, ShopNet.Kind.BUILD_PERCENT, {"build_percent": 25, "build_minutes": 15, "used_today": 2}))
	var S := ShopPanel.CardState
	assert_eq(ShopPanel.card_state(wood, 0, amounts, caps, 0), S.FULL, "drewno bez miejsca: bez reklamy")
	assert_eq(ShopPanel.card_state(stone, 0, amounts, caps, 0), S.READY, "kamień ponad magazyn: serwer przytnie")
	assert_eq(ShopPanel.card_state(build, 0, amounts, caps, 0, false), S.NO_BUILD, "skrócenie bez budowy")
	assert_eq(ShopPanel.button_label(S.READY, build, 0), "Obejrzyj 2/6", "licznik na przycisku")
	build.used_today = 6
	assert_eq(ShopPanel.card_state(build, 0, amounts, caps, 0), S.LIMIT, "limit oferty")
	assert_eq(ShopPanel.button_label(S.LIMIT, build, 0), ShopPanel.LIMIT_LABEL, "napis limitu")
	for o: ShopNet.Offer in [build, AdNet.offer_from(_row(4, ShopNet.Kind.BOOST, {"boost_minutes": 60}))]:
		assert_true(PixelFont.text_width(ShopPanel.detail_text(o)) <= ShopPanel.CARD_TEXT_W, "opis mieści się: %s" % o.kind)
	assert_true(PixelUi.watch_button_width("%s %d/%d" % [AdNet.WATCH_LABEL, 99, 99]) <= ShopPanel.CARD_TEXT_W - 4,
			"przycisk z dużym licznikiem")
	return true


## Oferta za reklamę z odnowieniem (ADR 0202): „−4 h raz na 7 dni”. Katalog podaje odnowienie i powrót, nagroda
## od razu ustawia powrót, karta odlicza, Kolejka jej nie bierze, a przed reklamą okienko mówi, ile czasu przepadnie.
func test_weekly_build_offer() -> bool:
	var weekly := {"build_minutes": 240, "daily_limit": 1, "cooldown_minutes": 10080, "slot": 2}
	var now := 1000
	var cat := AdNet.parse_catalog([
		_row(1, ShopNet.Kind.BUILD, weekly),
		_row(2, ShopNet.Kind.BUILD, weekly.merged({"offer_id": 2, "ready_at": "2026-12-05T20:00:00+00:00"}, true)),
	], now)
	var free := cat.groups[0].offers[0]
	var waiting := cat.groups[0].offers[1]
	assert_eq([free.cooldown_minutes, free.ready_at_ms], [10080, 0], "bez ready_at: do wzięcia")
	assert_eq(waiting.ready_at_ms, now + 24 * HOUR, "powrót z czasów serwera")
	assert_true(cat.speedup_offer() == null, "Kolejka nie bierze oferty z odnowieniem")
	var S := ShopPanel.CardState
	var amounts: Array[int] = [0, 0, 0, 0]
	var caps: Array[int] = [500, 500, 500, 0]
	assert_eq(ShopPanel.card_state(free, now, amounts, caps, 0), S.READY, "gotowa")
	assert_eq(ShopPanel.button_label(S.READY, free, now), AdNet.WATCH_LABEL, "przycisk bez licznika doby")
	assert_eq(ShopPanel.card_state(waiting, now, amounts, caps, 0), S.COOLDOWN, "czeka na odnowienie")
	assert_eq(ShopPanel.button_label(S.COOLDOWN, waiting, now), ShopNet.countdown(24 * HOUR), "odliczanie na przycisku")
	assert_eq(ShopPanel.spent_ads(cat, now), [2] as Array[int], "czekająca oferta idzie na dół")
	cat.note_granted(1, now)
	assert_eq(free.ready_at_ms, now + 7 * 24 * HOUR, "nagroda: powrót za 7 dni")
	assert_eq(ShopPanel.card_state(free, now + HOUR, amounts, caps, 0), S.COOLDOWN, "po nagrodzie odlicza")
	free.used_today = 0  # nowa doba: katalog zeruje licznik doby
	assert_eq(ShopPanel.card_state(free, now + 7 * 24 * HOUR, amounts, caps, 0), S.READY, "po 7 dniach znowu")
	# przepadający czas: skrócenie o minuty z odnowieniem (wóz kupca: test_merchant_wagon), a okienko mieści się w szerokości
	assert_eq(ShopPanel.wasted_ms(free, 25 * MIN), 215 * MIN, "zostało 25 min: 3 h 35 min przepada")
	assert_eq(ShopPanel.wasted_ms(free, 5 * HOUR), 0, "zostało więcej niż 4 h: nic nie przepada")
	var daily := AdNet.offer_from(_row(3, ShopNet.Kind.BUILD, {"build_minutes": 240}))
	assert_eq(ShopPanel.wasted_ms(daily, 25 * MIN), 0, "oferta bez odnowienia bez okienka")
	for line in ShopPanel.waste_lines(25 * MIN):
		assert_true(PixelFont.text_width(line) <= int(ShopPanel.CONFIRM_SIZE.x) - 8, "linia okienka mieści się: %s" % line)
	return true


## Pieczęć reklamy na zamku (#33, ADR 0128): pierwsza oferta pieczęci (`seal`) do odebrania bez wyboru, w kolejności
## z admina. Oferty Targu nie idą do pieczęci, a łączny limit doby jej nie blokuje.
func test_quick_ad_offer() -> bool:
	var amounts: Array[int] = [500, 0, 0, 0]
	var caps: Array[int] = [500, 500, 500, 0]
	var seal := {"seal": true}
	var cat := AdNet.parse_catalog([
		_row(9, ShopNet.Kind.RESOURCE, {"resource": 3, "amount": 50, "group_id": 6}),
		_row(1, ShopNet.Kind.BOOST, seal.merged({"boost_minutes": 60})),
		_row(2, ShopNet.Kind.RESOURCE, seal.merged({"resource": 0, "amount": 100, "slot": 2})),
		_row(3, ShopNet.Kind.BUILD, seal.merged({"build_minutes": 30, "slot": 3})),
		_row(4, ShopNet.Kind.RESOURCE, seal.merged({"group_id": 8, "resource": 1, "amount": 100, "used_today": 6})),
		_row(5, ShopNet.Kind.BOOST, seal.merged({"group_id": 8, "boost_minutes": 60, "resource": 2, "slot": 2})),
	], 0)
	assert_eq(cat.groups.size(), 1, "Targ: tylko grupa bez ofert pieczęci")
	assert_eq(cat.groups[0].offers[0].id, 9, "złoto zostaje w Targu")
	assert_eq(cat.seal_offers.size(), 5, "oferty pieczęci osobno")
	assert_eq(ShopPanel.quick_ad_offer(cat, amounts, caps, true).id, 3,
			"bez ×2 do wyboru i drewna bez miejsca: skrócenie budowy, nie złoto z Targu")
	assert_eq(ShopPanel.quick_ad_offer(cat, amounts, caps, false).id, 5, "bez budowy: ×2 ze stałym surowcem")
	cat.seal_offers[4].used_today = 6
	assert_true(ShopPanel.quick_ad_offer(cat, amounts, caps, false) == null, "nic do obejrzenia, złoto z Targu nie")
	amounts[0] = 0
	assert_eq(ShopPanel.quick_ad_offer(cat, amounts, caps, false).id, 2, "drewno z miejscem w magazynie")
	cat.total_today = cat.total_limit
	assert_eq(ShopPanel.quick_ad_offer(cat, amounts, caps, true).id, 2, "łączny limit Targu nie blokuje pieczęci")
	assert_true(ShopPanel.quick_ad_offer(null, amounts, caps, true) == null, "bez katalogu")
	return true


## Reklama z pieczęci liczy się tylko do jej oferty: licznik oferty Targu i łączny limit stoją (ADR 0128).
func test_seal_grant_keeps_market_limits() -> bool:
	var cat := AdNet.parse_catalog([
		_row(1, ShopNet.Kind.RESOURCE, {"resource": 3, "amount": 50, "used_today": 1}),
		_row(2, ShopNet.Kind.RESOURCE, {"resource": 3, "amount": 50, "slot": 2, "seal": true}),
	], 0)
	cat.note_granted(2, 0)
	cat.note_granted(2, 0)
	assert_eq(cat.seal_offers[0].used_today, 2, "licznik pieczęci rośnie")
	assert_eq([cat.groups[0].offers[0].used_today, cat.total_today], [1, 2], "Targ i łączny limit bez zmian")
	cat.note_granted(1, 0)
	assert_eq([cat.groups[0].offers[0].used_today, cat.total_today], [2, 3], "reklama z Targu jak dawniej")
	return true


## Pieczęć stoi pod portretem w całych pikselach, ma cel dotyku co najmniej 12×12 i nie wchodzi na skrzynię ani dar.
func test_hud_ad_seal_rect() -> bool:
	for goal: bool in [false, true]:
		var portrait := Hud.portrait_rect(12, goal)
		var r := Hud.ad_rect(portrait)
		assert_eq(r.position, r.position.floor(), "całe piksele")
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku")
		assert_true(r.position.y >= portrait.end.y, "pod portretem")
		assert_true(not r.intersects(Hud.tax_rect(portrait)) and not r.intersects(Hud.gift_rect(portrait, true)),
				"obok skrzyni i daru")
	var hud := Hud.new()
	hud.ruler_id = "x"
	assert_true(not hud.shows_ad(), "domyślnie ukryta")
	hud.ad_seal = Hud.AdSeal.READY
	assert_true(hud.shows_ad(), "z reklamami widoczna")
	hud.battle = true
	assert_true(not hud.shows_ad(), "w bitwie ukryta")
	hud.free()
	assert_true(Hud.ad_glows(0) and not Hud.ad_glows(Hud.AD_GLOW_MS), "błysk na początku okresu")
	return true


func test_panel_total_limit() -> bool:
	var panel := ShopPanel.new()
	panel.open(_economy())
	var cat := AdNet.parse_catalog([_row(5, ShopNet.Kind.BUILD_PERCENT, {"build_percent": 25, "build_minutes": 15})], 0)
	var o := cat.groups[0].offers[0]
	panel.set_ads(cat, true)
	panel.queue = BuildQueue.new()
	assert_eq(panel.offer_state(o, 0), ShopPanel.CardState.NO_BUILD, "bez budowy")
	o.kind = ShopNet.Kind.BOOST
	assert_eq(panel.offer_state(o, 0), ShopPanel.CardState.READY, "do obejrzenia")
	cat.total_today = cat.total_limit
	assert_eq(panel.offer_state(o, 0), ShopPanel.CardState.LIMIT, "łączny limit doby")
	cat.total_today = 0
	cat.note_granted(999, 0)
	assert_eq(cat.total_today, 0, "reklama spoza katalogu (wóz kupca) nie podnosi licznika")
	cat.note_granted(5, 0)
	assert_eq(cat.total_today, 1, "reklama Targu podnosi licznik")
	panel.free()
	return true


func test_shop_panel_boost_choice() -> bool:
	var panel := ShopPanel.new()
	var e := _economy()
	panel.open(e)
	panel.set_groups([] as Array[ShopNet.Group], true)
	var cat := AdNet.parse_catalog([_row(4, ShopNet.Kind.BOOST, {"boost_minutes": 60}),
			_row(5, ShopNet.Kind.BUILD, {"build_minutes": 30, "slot": 2})], 0)
	panel.set_ads(cat, true)
	var asked: Array = []
	panel.ad_requested.connect(func(id: int, res: int) -> void: asked.append([id, res]))
	panel.activate(ShopPanel.Target.CARD + 4)
	assert_eq(panel.choosing_offer, 4, "×2 bez surowca: wybór")
	assert_true(asked.is_empty(), "reklama dopiero po wyborze")
	var view := Vector2(320, 180)
	var card := ShopPanel.offer_rects(view, 0, panel.shown_groups()[0].offers)[0]
	assert_eq(panel.target_at(ShopPanel.choice_rect(card, R.FOOD).get_center(), view), ShopPanel.Target.CHOICE + R.FOOD,
			"przycisk żywności")
	assert_true(ShopPanel.choice_rect(card, 2).end.x <= ShopPanel.button_rect(card).end.x, "wybór w szerokości przycisku")
	panel.activate(ShopPanel.Target.CHOICE + R.FOOD)
	assert_eq(asked, [[4, R.FOOD]], "reklama z wybranym surowcem")
	assert_eq(panel.pending_offer, 4, "karta czeka")
	panel.activate(ShopPanel.Target.CARD + 5)
	assert_eq(asked.size(), 1, "druga reklama nie startuje w trakcie")
	panel.ad_failed("not_watched")
	panel.select_tab(ShopPanel.Tab.TIME)
	panel.activate(ShopPanel.Target.CARD + 5)
	assert_eq(asked[-1], [5, -1], "skrócenie bez wyboru")
	cat.note_granted(5, 0)
	panel.ad_done(5, {"kind": ShopNet.Kind.BUILD, "build_minutes": 30})
	assert_eq(panel.status, "Odebrano: -30 min budowy", "nagroda pod listą")
	cat.total_today = cat.total_limit
	panel.activate(ShopPanel.Target.CARD + 5)
	assert_eq(asked.size(), 2, "łączny limit: bez reklamy")
	assert_eq(panel.status, AdNet.error_text("total_limit"), "komunikat limitu")
	panel.set_ads(null, false)
	assert_eq(panel.shown_groups().size(), 0, "reklamy schowane")
	panel.free()
	return true


func test_queue_panel_ad_button() -> bool:
	var view := Vector2(320, 180)
	var right := 320.0 - Hud.CORNER_INSET
	var ad := QueuePanel.ad_rect(view, right)
	assert_true(ad.position.x >= Hud.CORNER_INSET + 70, "Reklama nie wchodzi na tekst kolejki")
	assert_true(not ad.intersects(QueuePanel.buy_rect(view, right)), "obok zakupu miejsca")
	assert_eq(QueuePanel.target_at(ad.get_center(), view, Hud.CORNER_INSET, right, QueuePanel.Tab.BUILDINGS, 1, 0, false, false, true),
			QueuePanel.Target.AD, "dotknięcie Reklamy")
	assert_eq(QueuePanel.target_at(ad.get_center(), view, Hud.CORNER_INSET, right, QueuePanel.Tab.BUILDINGS, 0, 0, false, false, true),
			QueuePanel.Target.NONE, "bez budowy bez przycisku")
	assert_eq(QueuePanel.target_at(ad.get_center(), view, Hud.CORNER_INSET, right, QueuePanel.Tab.BUILDINGS, 1, 0, false, false, false),
			QueuePanel.Target.NONE, "bez oferty bez przycisku")
	return true


## Prywatność reklam (ADR 0153): stan zgód UMP odświeża się co uruchomienie bez formularza, a przycisk w Ustawieniach
## jest tylko, gdy UMP mówi REQUIRED. Ponowna ocena po odświeżeniu, po formularzu przy pierwszej reklamie i po
## formularzu z Ustawień (sygnał privacy_updated albo privacy_finished).
func test_privacy_status() -> bool:
	var plain := RewardedAds.new()
	plain.setup(null, null)
	plain.refresh_privacy()
	assert_true(not plain.privacy_required(), "bez wtyczki bez przycisku")
	plain.free()
	var fake := FakeAds.new()
	var ads := RewardedAds.new()
	ads.setup(null, fake)
	var updates: Array[int] = [0]
	ads.privacy_updated.connect(func() -> void: updates[0] += 1)
	assert_true(not ads.privacy_required(), "nie wymagane")
	fake.privacy_required = true
	assert_true(ads.privacy_required(), "wymagane według UMP")
	ads.refresh_privacy()
	assert_eq(fake.refreshes, 1, "odświeżenie stanu zgód")
	assert_eq([fake.privacy_forms, fake.loads, ads.step], [0, 0, RewardedAds.Step.IDLE],
			"odświeżenie bez formularza, bez reklamy i bez próby")
	fake.consent_info_updated.emit()
	assert_eq(updates[0], 1, "stan po odświeżeniu")
	fake.consent_finished.emit(false, "")
	assert_eq(updates[0], 2, "stan po formularzu przy pierwszej reklamie, także bez trwającej próby")
	ads.free()
	fake.free()
	return true


## Prywatność reklam z Ustawień (#33): formularz UMP z wtyczki, ale nie w trakcie reklamy ani bez wtyczki.
func test_privacy_options() -> bool:
	var plain := RewardedAds.new()
	plain.setup(null, null)
	assert_true(not plain.show_privacy_options(), "bez wtyczki nic")
	plain.free()
	var fake := FakeAds.new()
	var ads := RewardedAds.new()
	ads.setup(null, fake)
	assert_true(ads.show_privacy_options(), "formularz z wtyczki")
	assert_eq(fake.privacy_forms, 1, "jeden formularz")
	ads.step = RewardedAds.Step.SHOWING
	assert_true(not ads.show_privacy_options(), "nie w trakcie reklamy")
	assert_eq(fake.privacy_forms, 1, "bez drugiego formularza")
	# wynik formularza z wtyczki idzie dalej, żeby gracz nie został bez reakcji (#945)
	var results: Array[String] = []
	ads.privacy_finished.connect(func(error: String) -> void: results.append(error))
	for code: String in ["", "privacy_not_required", "privacy_unavailable"]:
		fake.privacy_options_closed.emit(code)
	assert_eq(results, ["", "privacy_not_required", "privacy_unavailable"] as Array[String], "kody wyniku formularza")
	for code: String in results.slice(1):
		assert_true(AdNet.ERROR_TEXT.has(code), "tekst dla kodu %s" % code)
	ads.free()
	fake.free()
	return true


## Reklama i formularz zgód zasłaniają grę od startu do końca (ADR 0155: wtedy gra nie zmienia ikony).
func test_covers_game() -> bool:
	var fake := FakeAds.new()
	var ads := RewardedAds.new()
	ads.setup(null, fake)
	assert_true(not ads.covers_game(), "bez reklamy nic nie zasłania")
	for s: int in RewardedAds.Step.values():
		ads.step = s
		assert_eq(ads.covers_game(), s != RewardedAds.Step.IDLE, "krok %d" % s)
	ads.step = RewardedAds.Step.IDLE
	assert_true(ads.show_privacy_options(), "formularz zgód")
	assert_true(ads.covers_game(), "formularz zasłania grę")
	fake.privacy_options_closed.emit("")
	assert_true(not ads.covers_game(), "po zamknięciu formularza już nie")
	ads.free()
	fake.free()
	return true


# --- Nagrody PvP: talon na zwiad i ochrona magazynu (#636, #638, ADR 0144) ------------------------------

const PVP_MIGRATION := "res://supabase/migrations/20270121100000_ad_scout_and_guard.sql"
const SCOUT_EDGE := "res://supabase/functions/scout/index.ts"


func test_pvp_kinds_only_for_ads() -> bool:
	var voucher := _row(6, ShopNet.Kind.SCOUT_VOUCHER, {"daily_limit": 3})
	var guard := _row(7, ShopNet.Kind.WAREHOUSE_GUARD, {"daily_limit": 1})
	assert_true(ShopNet.offer_from(voucher, 0) == null, "talon nie przechodzi w zwykłym sklepie")
	assert_true(ShopNet.offer_from(guard, 0) == null, "ochrona nie przechodzi w zwykłym sklepie")
	assert_eq(AdNet.offer_from(voucher).name, ShopNet.SCOUT_VOUCHER_NAME, "domyślna nazwa talonu")
	assert_eq(AdNet.offer_from(guard).name, ShopNet.WAREHOUSE_GUARD_NAME, "domyślna nazwa ochrony")
	return true


## Talon i ochrona nie trafiają do Targu, a stan nagród (talon czeka, koniec ochrony) idzie z katalogu.
func test_pvp_offers_outside_market() -> bool:
	var now := 1000
	var cat := AdNet.parse_catalog([
		_row(1, ShopNet.Kind.RESOURCE, {"resource": 3, "amount": 50, "voucher_ready": true,
				"guard_ends_at": "2026-12-04T22:00:00+00:00"}),
		_row(6, ShopNet.Kind.SCOUT_VOUCHER, {"slot": 2, "daily_limit": 3, "used_today": 1}),
		_row(7, ShopNet.Kind.WAREHOUSE_GUARD, {"slot": 3, "daily_limit": 1}),
	], now)
	assert_eq(cat.groups[0].offers.size(), 1, "Targ bez talonu i ochrony")
	assert_eq([cat.scout_offer.id, cat.guard_offer.id], [6, 7], "oferty nagród PvP osobno")
	assert_true(cat.voucher_ready, "talon czeka")
	assert_eq(cat.guard_left_ms(now), 2 * HOUR, "ochrona do końca z czasów serwera")
	assert_eq(cat.scout_ad(), AdNet.PvpAd.ACTIVE, "talon czeka: bez reklamy")
	assert_eq(cat.guard_ad(now), AdNet.PvpAd.ACTIVE, "ochrona trwa")
	assert_eq(cat.guard_ad(now + 2 * HOUR), AdNet.PvpAd.READY, "po ochronie reklama")
	assert_eq([cat.kind_of(6), cat.kind_of(7), cat.kind_of(1)],
			[ShopNet.Kind.SCOUT_VOUCHER, ShopNet.Kind.WAREHOUSE_GUARD, -1], "rodzaj nagrody PvP po id oferty")
	var far := AdNet.parse_catalog([_row(7, ShopNet.Kind.WAREHOUSE_GUARD,
			{"daily_limit": 1, "guard_ends_at": "2026-12-09T20:00:00+00:00"})], now)
	assert_eq(far.guard_left_ms(now), AdNet.GUARD_HOURS * HOUR, "ochrona najwyżej GUARD_HOURS")
	var market := AdNet.parse_catalog([_row(1, ShopNet.Kind.RESOURCE, {"resource": 3, "amount": 50})], now)
	assert_eq([market.scout_ad(), market.guard_ad(now)], [AdNet.PvpAd.HIDDEN, AdNet.PvpAd.HIDDEN], "bez ofert ukryte")
	return true


## Nagroda PvP po SSV: licznik oferty rośnie, łączny limit stoi (poza AD_DAILY_TOTAL), talon czeka, ochrona trwa GUARD_HOURS.
func test_pvp_grant_state() -> bool:
	var now := 5000
	var cat := AdNet.parse_catalog([_row(6, ShopNet.Kind.SCOUT_VOUCHER, {"daily_limit": 3}),
			_row(7, ShopNet.Kind.WAREHOUSE_GUARD, {"slot": 2, "daily_limit": 1})], 0)
	assert_eq([cat.scout_ad(), cat.guard_ad(now)], [AdNet.PvpAd.READY, AdNet.PvpAd.READY], "do obejrzenia")
	cat.note_granted(6, now)
	assert_eq([cat.scout_offer.used_today, cat.total_today, cat.voucher_ready], [1, 2, true], "talon poza łącznym limitem")
	assert_eq(cat.scout_ad(), AdNet.PvpAd.ACTIVE, "talon czeka na zwiad")
	cat.use_voucher()
	assert_eq(cat.scout_ad(), AdNet.PvpAd.READY, "zwiad zużył talon")
	cat.scout_offer.used_today = 3
	assert_eq(cat.scout_ad(), AdNet.PvpAd.SPENT, "limit doby talonu")
	cat.note_granted(7, now)
	assert_eq([cat.guard_offer.used_today, cat.total_today], [1, 2], "ochrona poza łącznym limitem")
	assert_eq(cat.guard_left_ms(now), AdNet.GUARD_HOURS * HOUR, "ochrona od nagrody")
	assert_eq(cat.guard_ad(now + AdNet.GUARD_HOURS * HOUR), AdNet.PvpAd.SPENT, "po ochronie limit doby")
	return true


## Liczby nagród PvP te same w grze i na serwerze (znaczniki w migracji), kody odmów z tekstem.
func test_pvp_constants_match_server() -> bool:
	var sql := FileAccess.get_file_as_string(PVP_MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("GUARD_PROTECTED_PERCENT = %d" % AdNet.GUARD_PROTECTED_PERCENT), "ochrona w komentarzu")
	assert_true(sql.contains("then array[%d, %d]" % [BattleResult.PROTECTED_PERCENT, AdNet.GUARD_PROTECTED_PERCENT]),
			"ochrona w end_attack")
	assert_true(sql.contains("then %d else %d end" % [AdNet.GUARD_PROTECTED_PERCENT, BattleResult.PROTECTED_PERCENT]),
			"ochrona w attack_loot")
	assert_true(sql.contains("GUARD_HOURS = %d" % AdNet.GUARD_HOURS), "czas ochrony w komentarzu")
	assert_true(sql.contains("interval '%d hours'" % AdNet.GUARD_HOURS), "czas ochrony w kodzie SQL")
	var cost := ScoutConfig.COST_PER_SCOUT
	assert_true(sql.contains("SCOUT_COST = %s" % str(cost)), "koszt zwiadu w komentarzu")
	assert_true(sql.contains("array[%d, %d, %d * v_sent, %d * v_sent]" % [cost[0], cost[1], cost[2], cost[3]]),
			"zwrot kosztu zwiadu z talonem")
	assert_true(sql.contains("kind = %d" % ShopNet.Kind.SCOUT_VOUCHER) and sql.contains("kind = %d" % ShopNet.Kind.WAREHOUSE_GUARD),
			"rodzaje ofert jak ShopNet.Kind")
	var edge := FileAccess.get_file_as_string(EDGE)
	for code: String in ["voucher_waiting", "protection_active", "protection_better"]:
		assert_true(edge.contains(code + ": 409"), "kod %s w ad_reward" % code)
		assert_true(AdNet.ERROR_TEXT.has(code), "tekst dla kodu %s" % code)
	assert_true(FileAccess.get_file_as_string(SCOUT_EDGE).contains("voucher: row.voucher === true"), "scout oddaje talon")
	return true


## Reklama talonu w Wyprawie stoi nad przyciskiem czasu zwiadu (#636): całe piksele, cel 12×12, bez kolizji.
func test_target_picker_scout_ad() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := 320.0 - Hud.CORNER_INSET
	var r := TargetPicker.scout_ad_rect(view, left)
	assert_eq(r.position, r.position.floor(), "całe piksele")
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku")
	var time := TargetPicker.scout_time_rect(view, left)
	assert_true(r.end.y <= time.position.y and r.position.x >= time.position.x and r.end.x <= time.end.x,
			"nad przyciskiem czasu")
	for other: Rect2 in [TargetPicker.refresh_rect(view, left), TargetPicker.scout_rect(view, left, true),
			TargetPicker.bots_rect(view, left), TargetPicker.plan_rect(view, right)]:
		assert_true(not r.intersects(other), "bez kolizji z %s" % other)
	for card: Rect2 in TargetPicker.card_rects(left, right):
		assert_true(not r.intersects(card), "pod kartami")
	assert_true(r.position.y >= TargetPicker.SCOUT_Y + 2 * (PixelFont.LINE + 1), "pod liniami zwiadu")
	var p := r.get_center()
	assert_eq(TargetPicker.target_at(p, view, left, right, true, true), TargetPicker.Target.SCOUT_AD, "dotknięcie reklamy")
	assert_eq(TargetPicker.target_at(p, view, left, right, true, false), TargetPicker.Target.NONE, "bez reklamy nic")
	assert_eq(TargetPicker.target_at(p, view, left, right, false, true), TargetPicker.Target.NONE, "przed Zwiadem nic")
	var picker := TargetPicker.new()
	var asked: Array[int] = []
	picker.scout_ad_requested.connect(func() -> void: asked.append(1))
	picker.scout_ad = AdNet.PvpAd.READY
	picker._activate(TargetPicker.Target.SCOUT_AD)
	assert_eq(asked.size(), 1, "reklama talonu")
	assert_true(picker.shows_scout_ad() == false, "przed Zwiadem ukryta")
	picker.scout_time_open = true
	assert_true(picker.shows_scout_ad(), "po Zwiadzie widoczna")
	picker.scout_ad = AdNet.PvpAd.ACTIVE
	assert_true(not picker.shows_scout_ad(), "talon czeka: bez reklamy")
	picker.free()
	return true


## Ikona reklamy ochrony w prawym dolnym rogu karty Magazynu (#638): całe piksele, cel 12×12, w ramce, obok przycisków.
func test_hud_card_guard() -> bool:
	var view := Vector2(320, 180)
	var hud := Hud.new()
	hud.card_title = "Magazyn"
	var panel := hud.card_panel_now(view)
	var r := Hud.card_guard_rect(panel)
	assert_eq(r.position, r.position.floor(), "całe piksele")
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku")
	var inner := panel.grow(-PixelUi.PANEL_BORDER)
	assert_true(inner.encloses(r), "w ramce karty")
	assert_true(r.end.x > panel.end.x - 24 and r.end.y > panel.end.y - 24, "w prawym dolnym rogu")
	# czas ochrony stoi w tym samym miejscu, wyrównany do prawej
	var timer := Rect2(r.end.x - PixelFont.text_width(Lang.t("Ochrona %s") % "7:59:59"), r.position.y,
			PixelFont.text_width(Lang.t("Ochrona %s") % "7:59:59"), r.size.y)
	for b: Rect2 in Hud.card_rects(view):
		assert_true(not b.intersects(r) and not b.intersects(timer), "nie zasłania przycisków karty")
	assert_true(not hud.shows_card_guard(), "domyślnie ukryta")
	hud.card_guard = AdNet.PvpAd.READY
	assert_true(hud.shows_card_guard(), "z ofertą widoczna")
	hud.card_guard = AdNet.PvpAd.ACTIVE
	assert_true(not hud.shows_card_guard(), "w trakcie ochrony czas zamiast ikony")
	hud.card_guard = AdNet.PvpAd.SPENT
	hud.battle = true
	assert_true(not hud.shows_card_guard(), "w bitwie ukryta")
	hud.free()
	return true
