extends TestCase
## Sklep w Targu (#577, ADR 0053): pakiet zasobów („wóz”) i skrócenie budowy. Katalog i odbiór z serwera
## (niezaufane: pola typu, granice), stan kart (magazyn „wszystko albo nic”, „Brak budowy”), skrócenie zlecenia
## w toku bez przenoszenia nadmiaru na następne i liczby z migracji `*_shop_bundles_speedup.sql`.

const MIGRATION := "res://supabase/migrations/20261202140000_shop_bundles_speedup.sql"
const NOW := 1_000_000_000
const MIN := 60 * 1000
const T0 := 1_700_000_000_000
const K := BuildingTypes.Kind


func _row(offer: int, kind: int, extra: Dictionary) -> Dictionary:
	var r := {"group_id": 1, "group_name": "Wozy", "sort_order": 1, "offer_id": offer, "slot": 1, "name": "",
			"resource": null, "amount": null, "cooldown_minutes": 60, "kind": kind, "bundle": null, "build_minutes": null,
			"next_available_at": null, "server_now": "2026-12-02T12:00:00.000000+00:00"}
	r.merge(extra, true)
	return r


func test_bundle_offer_from_catalog() -> bool:
	var o := ShopNet.offer_from(_row(10, ShopNet.Kind.BUNDLE, {"bundle": [300, 200, 200, 0]}), NOW)
	assert_true(o != null, "pakiet z katalogu")
	assert_eq(o.kind, ShopNet.Kind.BUNDLE, "typ pakiet")
	assert_eq(o.bundle, [300, 200, 200, 0] as Array[int], "ilości pakietu")
	assert_eq(o.name, ShopNet.BUNDLE_NAME, "domyślna nazwa: Wóz z zapasami")
	var big := ShopNet.offer_from(_row(11, ShopNet.Kind.BUNDLE, {"bundle": [99999, 5, 0, 500]}), NOW)
	assert_eq(big.bundle, [99999, 5, 0, 500] as Array[int], "ilości bez górnych granic (#33)")
	assert_true(ShopNet.offer_from(_row(12, ShopNet.Kind.BUNDLE, {"bundle": [300, 0, 0, 0]}), NOW) == null,
			"pakiet z jednym surowcem odrzucony")
	assert_true(ShopNet.offer_from(_row(13, ShopNet.Kind.BUNDLE, {"bundle": [1, 2, 3]}), NOW) == null, "zły pakiet")
	assert_true(ShopNet.offer_from(_row(14, ShopNet.Kind.BUNDLE, {"bundle": "x"}), NOW) == null, "pakiet nie tablicą")
	return true


func test_build_offer_from_catalog() -> bool:
	var o := ShopNet.offer_from(_row(20, ShopNet.Kind.BUILD, {"build_minutes": 30}), NOW)
	assert_true(o != null, "skrócenie z katalogu")
	assert_eq(o.kind, ShopNet.Kind.BUILD, "typ skrócenie")
	assert_eq(o.build_minutes, 30, "minuty")
	assert_eq(o.name, ShopNet.BUILD_NAME, "domyślna nazwa: Skrócenie budowy")
	assert_eq(ShopNet.offer_from(_row(21, ShopNet.Kind.BUILD, {"build_minutes": 9999}), NOW).build_minutes,
			9999, "minuty bez górnej granicy (#33)")
	assert_true(ShopNet.offer_from(_row(22, ShopNet.Kind.BUILD, {"build_minutes": 2}), NOW) == null, "za mało minut")
	assert_true(ShopNet.offer_from(_row(23, 7, {"build_minutes": 30}), NOW) == null, "nieznany typ odrzucony")
	var res := ShopNet.offer_from(_row(24, ShopNet.Kind.RESOURCE, {"resource": 0, "amount": 100}), NOW)
	assert_eq(res.kind, ShopNet.Kind.RESOURCE, "bez typu albo typ 0: jeden surowiec jak dotąd")
	var legacy := _row(25, 0, {"resource": 1, "amount": 50})
	legacy.erase("kind")
	assert_eq(ShopNet.offer_from(legacy, NOW).amount, 50, "wiersz bez kolumny kind")
	return true


func test_claim_response_kinds() -> bool:
	var b := ShopNet.parse_claim({"offer_id": 10, "kind": 1, "resource": null, "amount": null, "bundle": [300, 200, 200, 10],
			"claimed_at": "2026-12-02T12:00:00+00:00", "next_available_at": "2026-12-02T13:00:00+00:00"})
	assert_eq(int(b["kind"]), ShopNet.Kind.BUNDLE, "odbiór pakietu")
	assert_eq(b["bundle"], [300, 200, 200, 10] as Array[int], "ilości pakietu")
	assert_eq(int(b["wait_ms"]), 3600000, "odnowienie")
	var s := ShopNet.parse_claim({"offer_id": 20, "kind": 2, "build_minutes": 30})
	assert_eq(int(s["kind"]), ShopNet.Kind.BUILD, "odbiór skrócenia")
	assert_eq(int(s["build_minutes"]), 30, "minuty")
	assert_true(ShopNet.parse_claim({"offer_id": 20, "kind": 2, "build_minutes": 0}).is_empty(), "złe minuty")
	assert_eq(ShopNet.error_text("no_build"), ShopNet.NO_BUILD_TEXT, "brak budowy")
	return true


func test_bundle_text_fits_card() -> bool:
	var width := ShopPanel.CARD_TEXT_W
	var top := width - PixelIcons.MENU_SIZE - 2
	assert_eq(ShopNet.bundle_lines([300, 200, 200, 0] as Array[int], width, top),
			PackedStringArray(["300 Dr 200 Ka 200 Ży"]), "przykład z ticketu w jednym wierszu")
	assert_eq(ShopNet.bundle_lines([2000, 2000, 2000, 0] as Array[int], width, top).size(), 1, "trzy pełne magazyny w wierszu")
	for raw: Array in [[2000, 2000, 2000, 100], [1500, 1250, 1999, 100], [1999, 1999, 1999, 99], [1999, 0, 0, 99]]:
		var bundle: Array[int] = Array(raw, TYPE_INT, &"", null)
		var lines := ShopNet.bundle_lines(bundle, width, top)
		assert_true(lines.size() <= 2, "najwyżej dwa wiersze")
		assert_true(PixelFont.text_width(lines[lines.size() - 1]) <= width, "dolny wiersz %s: %s" % [raw, lines])
		if lines.size() == 2:
			assert_true(PixelFont.text_width(lines[0]) <= top, "górny wiersz obok wozu %s: %s" % [raw, lines])
	assert_eq(ShopNet.compact(2000), "2k", "pełne tysiące")
	assert_eq(ShopNet.compact(1500), "1,5k", "tysiące z setkami")
	assert_eq(ShopNet.compact(300), "300", "mniej niż tysiąc bez skrótu")
	assert_eq(ShopNet.build_text(30), "-30 min", "skrócenie w minutach")
	assert_eq(ShopNet.build_text(90), "-1 h 30 min", "skrócenie w godzinach")
	assert_true(PixelFont.text_width(ShopNet.build_text(239)) <= width, "najdłuższe skrócenie mieści się")
	return true


func test_card_states_for_kinds() -> bool:
	var caps: Array[int] = [1000, 1000, 1000, 0]
	var wagon := ShopNet.Offer.new()
	wagon.id = 1
	wagon.kind = ShopNet.Kind.BUNDLE
	wagon.bundle = [300, 0, 300, 100] as Array[int]
	assert_eq(ShopPanel.card_state(wagon, NOW, [0, 0, 800, 99999] as Array[int], caps, 0), ShopPanel.CardState.FULL,
			"jeden surowiec się nie zmieści: cały pakiet nie")
	assert_eq(ShopPanel.card_state(wagon, NOW, [700, 1000, 700, 99999] as Array[int], caps, 0), ShopPanel.CardState.READY,
			"pełny kamień nie przeszkadza, bo pakiet go nie ma")
	var speed := ShopNet.Offer.new()
	speed.id = 2
	speed.kind = ShopNet.Kind.BUILD
	speed.build_minutes = 30
	var full: Array[int] = [1000, 1000, 1000, 0]
	assert_eq(ShopPanel.card_state(speed, NOW, full, caps, 0, true), ShopPanel.CardState.READY, "budowa trwa, magazyn bez znaczenia")
	assert_eq(ShopPanel.card_state(speed, NOW, full, caps, 0, false), ShopPanel.CardState.NO_BUILD, "nic się nie buduje")
	var button := ShopPanel.button_rect(ShopPanel.card_rect(Vector2(320, 180), 0, 0))
	var label := ShopPanel.button_label(ShopPanel.CardState.NO_BUILD, speed, NOW)
	assert_true(PixelFont.text_width(label) <= int(button.size.x) - 2, "napis Brak budowy mieści się")
	return true


func test_panel_claim_status_for_kinds() -> bool:
	var panel := ShopPanel.new()
	panel.open(Economy.new(0))
	panel.set_groups(ShopNet.parse_catalog([_row(10, ShopNet.Kind.BUNDLE, {"bundle": [300, 200, 0, 0]}),
			_row(20, ShopNet.Kind.BUILD, {"build_minutes": 30, "slot": 2})], NOW), true)
	panel.claim_done({"offer_id": 10, "kind": 1, "bundle": [300, 200, 0, 0] as Array[int], "wait_ms": 0}, NOW)
	assert_eq(panel.status, "Odebrano: +300 Dr +200 Ka", "komunikat pakietu")
	panel.claim_done({"offer_id": 20, "kind": 2, "build_minutes": 30, "wait_ms": 0}, NOW)
	assert_eq(panel.status, "Odebrano: -30 min budowy", "komunikat skrócenia")
	panel.free()
	return true


## Skrócenie przesuwa koniec zlecenia w toku, ale nie dalej niż do teraz: nadmiar nie przechodzi na następne.
func test_speed_up_shortens_only_current_order() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var c := grid.terrain.center()
	grid.place_kind(c, K.MANOR, Ages.LEVELS_PER_AGE)
	var tower := grid.place(grid.spot_near(c, K.TOWER, grid.terrain.size), K.TOWER, 4)
	var economy := Economy.new(T0)
	economy.amounts = [100000, 100000, 100000, 1000] as Array[int]
	var q := BuildQueue.new()
	assert_true(not q.speed_up(30 * MIN, T0), "pusta kolejka: nic do skrócenia")
	assert_eq(q.order_upgrade(grid, economy, tower, T0), BuildQueue.Result.OK, "Wieża 5")
	var head := q.orders[0]
	var finish := head.finish_ms()
	assert_true(head.duration_ms > 2 * MIN, "zlecenie dłuższe niż 2 min")
	assert_true(q.speed_up(MIN, T0), "skrócenie o minutę")
	assert_eq(head.finish_ms(), finish - MIN, "koniec minutę wcześniej")
	assert_true(q.speed_up(head.duration_ms * 10, T0 + MIN), "skrócenie ponad resztę czasu")
	assert_eq(head.finish_ms(), T0 + MIN, "koniec najwcześniej teraz")
	return true


## Liczby klienta to liczby z migracji (CHECK w bazie) i kody błędów z Edge Function.
func test_limits_match_migration() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("BUILD_MIN = %d" % ShopNet.BUILD_MIN), "minuty w opisie")
	assert_true(sql.contains("build_minutes between %d and " % ShopNet.BUILD_MIN), "minuty w CHECK")
	var ads := FileAccess.get_file_as_string("res://supabase/migrations/20261204170000_ad_rewards.sql")
	assert_true(ads.contains("build_minutes >= %d and (ad or build_minutes <= cooldown_minutes)" % ShopNet.BUILD_MIN),
			"od #33 bez górnej granicy minut, zwykła oferta nie dłużej niż odnowienie")
	assert_true(sql.contains("build_minutes <= cooldown_minutes"), "skrócenie nie dłuższe niż odnowienie")
	assert_true(sql.contains("BUNDLE_MIN_PARTS = %d" % ShopNet.BUNDLE_MIN_PARTS), "części pakietu w opisie")
	assert_true(sql.contains("::integer >= %d)" % ShopNet.BUNDLE_MIN_PARTS), "części pakietu w CHECK")
	assert_true(ads.contains("and 0 <= all (bundle)"), "pakiet od #33 tylko bez ujemnych ilości")
	assert_true(sql.contains("kind between 0 and %d" % ShopNet.Kind.BUILD), "typy ofert")
	assert_true(sql.contains("'no_build'"), "odmowa bez budowy")
	var edge := FileAccess.get_file_as_string("res://supabase/functions/shop_claim/index.ts")
	assert_true(edge.contains("no_build: 409"), "kod no_build w Edge Function")
	return true


func test_wagon_icon_is_square() -> bool:
	assert_eq(PixelIcons.WAGON.size(), PixelIcons.MENU_SIZE, "wóz 7 wierszy")
	for row: String in PixelIcons.WAGON:
		assert_eq(row.length(), PixelIcons.MENU_SIZE, "wóz 7 kolumn")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolory z legendy")
	return true
