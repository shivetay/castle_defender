extends TestCase
## Poborca podatkowy (#372, ADR 0090): budynek 2×2 od epoki I z technologią G28, jeden na zamek, bez poziomów, koszt
## jak Koszary. Za każdą pełną dobę do skrzyni wpada 1 zł × numer epoki zamku, najwyżej 7 dób. Doby liczy i złoto
## wypłaca serwer (`*_tax_collector.sql`, `tax_status`, `tax_claim`); telefon pokazuje skrzynię obok portretu władcy.

const K := BuildingTypes.Kind
const T0 := 1_700_000_000_000
const DAY := TaxCollector.DAY_MS
const MIGRATION := "res://supabase/migrations/20261207140000_tax_collector.sql"
const PGTAP := "res://supabase/tests/database/tax_collector_test.sql"
const EDGE := "res://supabase/functions/tax_claim/index.ts"


## Wolna kratka, na której stanie budynek `kind` (szukana spiralnie od środka, stała dla seeda).
func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _g28() -> Research:
	var r := Research.new()
	r.done["G28"] = true
	return r


func _castle() -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	var e := Economy.new(T0)
	for res in EconomyConfig.count():
		e.amounts[res] = 5000
	return {"grid": grid, "e": e}


# --- Budynek i technologia ---------------------------------------------------------------------

func test_building_table() -> bool:
	assert_eq(BuildingTypes.NAMES[K.TAX_COLLECTOR], "Poborca podatkowy", "nazwa")
	assert_eq(K.TAX_COLLECTOR, 47, "rodzaj 47, za Warsztatem machin (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.NAMES.size(), K.size(), "nazwa dla każdego rodzaju")
	assert_eq(BuildingTypes.SHORT_NAMES.size(), K.size(), "krótka nazwa dla każdego rodzaju")
	assert_eq(BuildingTypes.SIZES.size(), K.size(), "rozmiar dla każdego rodzaju")
	assert_eq(BuildingTypes.size_of(K.TAX_COLLECTOR), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.TAX_COLLECTOR), BuildingTypes.Category.ECONOMY, "zakładka Gospodarka")
	assert_true(BuildingTypes.BUILD_BAR.has(K.TAX_COLLECTOR), "na pasku budowy")
	assert_true(not BuildingTypes.has_levels(K.TAX_COLLECTOR), "bez poziomów")
	assert_true(BuildingTypes.one_per_castle(K.TAX_COLLECTOR), "jeden na zamek")
	assert_true(not BuildingTypes.is_unique(K.TAX_COLLECTOR), "stawia go gracz, można go rozebrać")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.TAX_COLLECTOR]) <= 57, "krótka nazwa mieści się na kafelku")
	assert_true(BuildPanel.DESCRIPTIONS.has(K.TAX_COLLECTOR), "opis w panelu budowy")
	return true


func test_cost_time_and_tech() -> bool:
	assert_eq(BuildConfig.cost(K.TAX_COLLECTOR, 1), BuildConfig.cost(K.BARRACKS, 1), "koszt jak Kwatery")
	assert_eq(BuildConfig.time_ms(K.TAX_COLLECTOR, 1), BuildConfig.time_ms(K.BARRACKS, 1), "czas jak Kwatery")
	assert_eq(BuildConfig.required_tech(K.TAX_COLLECTOR), "G28", "wymaga G28 Podatki")
	assert_true(not BuildConfig.is_unlocked(K.TAX_COLLECTOR, Research.new()), "bez G28 zablokowany")
	assert_true(BuildConfig.is_unlocked(K.TAX_COLLECTOR, _g28()), "z G28 odblokowany")
	assert_eq(BuildConfig.start_level(K.TAX_COLLECTOR), 1, "od epoki I")
	assert_eq(BuildConfig.max_level(K.TAX_COLLECTOR, Ages.MAX_TOTAL_LEVEL), 1, "tylko poziom 1")
	var row: Array = []
	for r: Array in TechTree.TECHS:
		if r[0] == "G28":
			row = r
	assert_eq(row.slice(1, 6), ["Podatki", TechTree.Branch.ECONOMY, 0, false, []], "G28: Gospodarka, epoka I, bez ★ i wymagań")
	return true


## Drugiego Poborcy nie da się postawić, także gdy pierwszy jest dopiero placem budowy.
func test_one_per_castle() -> bool:
	var c := _castle()
	var grid: BuildGrid = c["grid"]
	var queue := BuildQueue.new()
	var cell := _free_cell(grid, K.TAX_COLLECTOR)
	assert_eq(queue.check_build(grid, c["e"], cell, K.TAX_COLLECTOR, Research.new()), BuildQueue.Result.NEEDS_TECH,
			"bez G28 nie")
	assert_eq(queue.order_build(grid, c["e"], cell, K.TAX_COLLECTOR, T0, _g28()), BuildQueue.Result.OK, "plac budowy")
	var second := _free_cell(grid, K.TAX_COLLECTOR)
	assert_eq(queue.check_build(grid, c["e"], second, K.TAX_COLLECTOR, _g28()), BuildQueue.Result.ONE_PER_CASTLE,
			"drugi nie, gdy pierwszy w budowie")
	return true


## Panel budowy (#980): Postaw wyłączone, gdy Poborca już stoi albo jest placem budowy; kafelek zostaje do czytania.
func test_panel_place_off_when_built() -> bool:
	var panel := BuildPanel.new()
	panel.selected = K.TAX_COLLECTOR
	panel.research = _g28()
	assert_true(panel.can_place(), "bez Poborcy na zamku Postaw działa")
	panel.built_kinds = {1: K.MANOR, 2: K.TAX_COLLECTOR}
	assert_true(not panel.can_place(), "Poborca stoi albo w budowie: Postaw wyłączone")
	panel.selected = K.BARRACKS
	panel.built_kinds = {1: K.MANOR, 2: K.BARRACKS}
	assert_true(BuildConfig.is_unlocked(K.BARRACKS, panel.research) == panel.can_place(),
			"zwykły budynek: drugi egzemplarz bez ograniczenia")
	panel.free()
	return true


## Gotowy Poborca to poziom 1; plac budowy (0) nie liczy się do skrzyni.
func test_has_collector() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 1)
	assert_true(not TaxCollector.has_collector(grid), "bez Poborcy")
	var id := grid.place_kind(_free_cell(grid, K.TAX_COLLECTOR), K.TAX_COLLECTOR, 0)
	assert_true(not TaxCollector.has_collector(grid), "plac budowy nie")
	grid.levels[id] = 1
	assert_true(TaxCollector.has_collector(grid), "gotowy Poborca")
	return true


# --- Skrzynia ------------------------------------------------------------------------------------

func test_rate_by_age() -> bool:
	assert_eq([TaxCollector.rate(0), TaxCollector.rate(1), TaxCollector.rate(2), TaxCollector.rate(3)], [1, 2, 3, 4],
			"1 zł × numer epoki")
	assert_eq(TaxCollector.rate(5), 6, "docelowo epoka VI: 6 zł")
	return true


## Ten sam rachunek co `public.tax_status` w pgTAP: pełne doby, reszta doby nie liczy się, limit 7 dób razem
## z dobami zamkniętymi po starej stawce.
func test_pending_matches_server() -> bool:
	assert_eq(TaxCollector.pending(0, 0, T0, 0, T0 + 2 * DAY + 5 * 3600 * 1000), [2, 2, 0] as Array[int], "2 doby i 5 h: 2 zł")
	assert_eq(TaxCollector.pending(0, 0, T0, 0, T0 + DAY - 1), [0, 0, 0] as Array[int], "niepełna doba nic")
	assert_eq(TaxCollector.pending(2, 2, T0, 1, T0 + 10 * DAY + 3600 * 1000), [12, 7, 0] as Array[int],
			"2 doby po 1 zł i 5 po 2 zł do limitu")
	assert_eq(TaxCollector.pending(2, 1, -1, 1, T0 + 100 * DAY), [2, 1, 0] as Array[int], "zegar stoi: tylko zamknięte doby")
	assert_eq(TaxCollector.pending(0, 0, T0, 0, T0 - DAY), [0, 0, 0] as Array[int], "cofnięty zegar nic")
	assert_eq(TaxCollector.next_day_ms(T0, T0 + 2 * DAY + 5 * 3600 * 1000), 19 * 3600 * 1000, "następna doba za 19 h")
	assert_eq(TaxCollector.next_day_ms(-1, T0), 0, "zegar stoi")
	return true


func test_parse_status() -> bool:
	var s := TaxNet.parse_status([{"gold": 3, "days": 3, "cap_days": 7, "rate": 1, "next_in_s": 600,
			"server_now": "2026-12-04T10:00:00Z"}], 1000)
	assert_true(s != null, "poprawny wiersz")
	assert_eq([s.gold, s.days, s.rate, s.next_in_s], [3, 3, 1, 600], "liczby z serwera")
	assert_eq(s.next_ms(1000 + 100_000), 500_000, "odliczanie od chwili odpowiedzi")
	assert_eq(s.next_ms(1000 + 900_000), 0, "po czasie zero, nie ujemne")
	var full := TaxNet.parse_status([{"gold": 7, "days": 7, "rate": 1, "next_in_s": null}], 0)
	assert_true(full.is_full() and full.next_ms(0) == -1, "pełna skrzynia bez odliczania")
	assert_true(TaxNet.parse_status([], 0) == null, "bez wiersza: zamek bez skrzyni")
	assert_true(TaxNet.parse_status([{"gold": 9999, "days": 3, "rate": 1}], 0) == null, "złoto ponad limit odrzucone")
	assert_true(TaxNet.parse_status([{"gold": 3, "days": 11, "rate": 1}], 0) == null, "doby ponad limit z Kantorem odrzucone")
	assert_true(TaxNet.parse_status("zły", 0) == null, "zła odpowiedź")
	assert_eq(TaxNet.GOLD_MAX, 80, "10 dób z Kantorem (#1040) po 6 zł (epoka VI) z podatkiem +10% (#1037) Bankiem +20% (#1041) i G7 +2% (#449)")
	return true


func test_parse_claim() -> bool:
	assert_eq(TaxNet.parse_claim({"gold": 12, "days": 7, "claimed_at": "2026-12-04T10:00:00Z"}),
			{"gold": 12, "days": 7}, "odbiór")
	assert_eq(TaxNet.parse_claim({"gold": 0, "days": 0}), {}, "zero złota to błąd")
	assert_eq(TaxNet.parse_claim({"gold": 2000, "days": 7}), {}, "ponad limit to błąd")
	assert_eq(TaxNet.error_text("tax_empty"), "Skrzynia jest pusta", "komunikat pustej skrzyni")
	return true


func test_card_texts_fit() -> bool:
	var s := TaxNet.parse_status([{"gold": 3, "days": 3, "rate": 2, "next_in_s": 3600}], 0)
	var full := TaxNet.parse_status([{"gold": 42, "days": 7, "rate": 6, "next_in_s": null}], 0)
	var texts: Array[String] = [TaxNet.card_info(s, 2, 0, true), TaxNet.card_info(full, 6, 0, true),
			TaxNet.card_info(null, 4, 0, true), TaxNet.card_info(null, 4, 0, false)]
	assert_true(texts[0].begins_with("W skrzyni 3 Zł") and texts[0].contains("+2 Zł za"), "stan i odliczanie")
	for t in texts:
		assert_true(PixelFont.text_width(t) <= 300, "„%s” mieści się w 320 px" % t)
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.card_output(K.TAX_COLLECTOR, 1, null, 2), [[Hud.OUTPUT_RES, EconomyConfig.Res.GOLD, "+3/24 h"]],
			"karta: złoto na dobę w epoce III")
	assert_eq(main.card_output(K.TAX_COLLECTOR, 0, null, 2), [], "plac budowy nic")
	return true


## Skrzynia stoi tuż obok portretu, cel dotyku co najmniej 12×12, z dala od krawędzi ekranu.
func test_chest_target() -> bool:
	var portrait := Hud.portrait_rect(8.0, false)
	var r := Hud.tax_rect(portrait)
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku 12×12")
	assert_eq(r.position, r.position.floor(), "całe piksele")
	assert_true(r.position.x > portrait.end.x and r.position.x - portrait.end.x <= 3, "tuż na prawo od portretu")
	assert_true(r.position.y >= portrait.position.y and r.end.y <= portrait.end.y, "na wysokości portretu")
	assert_true(PixelIcons.CHEST_SIZE <= int(r.size.x), "ikona mieści się w celu")
	return true


## Rysunek w kodzie: plac budowy i gotowy budynek, ten sam obraz dla tych samych danych.
func test_art_is_drawn_and_deterministic() -> bool:
	for level in [0, 1]:
		var a := BuildingArt.make_image(K.TAX_COLLECTOR, level, BuildingTypes.State.INTACT)
		var b := BuildingArt.make_image(K.TAX_COLLECTOR, level, BuildingTypes.State.INTACT)
		assert_true(not a.is_invisible(), "poziom %d narysowany" % level)
		assert_eq(a.get_data(), b.get_data(), "poziom %d deterministyczny" % level)
	return true


# --- Sieć ----------------------------------------------------------------------------------------

## Online: stan skrzyni idzie po połączeniu, potem co REFRESH_S; po odbiorze od razu od nowa.
func test_client_refreshes_and_claims() -> bool:
	var session_path := "user://test_tax_session.json"
	SupabaseSession.clear(session_path)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), session_path, "user://test_tax_sync.json")
	net.flags_path = "user://test_tax_flags.json"
	net.fake_transport = true
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000000372", "is_anonymous": true},
	}))
	var loaded: Array = []
	net.tax_loaded.connect(func(s: TaxNet.Status, ok: bool) -> void: loaded.append([s, ok]))
	var claimed: Array = []
	net.tax_claimed.connect(func(c: Dictionary, e: String) -> void: claimed.append([c, e]))
	net.tax_requests.clear()
	net._process(0.0)
	assert_eq(net.tax_requests.size(), 1, "po połączeniu jedno pobranie stanu")
	assert_eq(net.tax_requests[0]["path"], TaxNet.STATUS_PATH, "stan z tax_status")
	net.handle_tax(SupabaseClient.TaxCall.STATUS, HTTPRequest.RESULT_SUCCESS, 200,
			JSON.stringify([{"gold": 2, "days": 2, "rate": 1, "next_in_s": 60}]))
	assert_eq((loaded[0][0] as TaxNet.Status).gold, 2, "stan dotarł")
	net._process(0.0)
	assert_eq(net.tax_requests.size(), 1, "świeży stan: bez ponownego pobrania")
	assert_true(net.claim_tax(), "odbiór wysłany")
	assert_eq(net.tax_requests[1]["path"], TaxNet.CLAIM_PATH, "odbiór przez tax_claim")
	assert_true(not net.claim_tax(), "drugi odbiór czeka na pierwszy")
	net.handle_tax(SupabaseClient.TaxCall.CLAIM, HTTPRequest.RESULT_SUCCESS, 200,
			JSON.stringify({"gold": 2, "days": 2, "claimed_at": "2026-12-04T10:00:00Z"}))
	assert_eq(claimed[0], [{"gold": 2, "days": 2}, ""], "złoto z serwera")
	net._process(0.0)
	assert_eq(net.tax_requests.size(), 3, "po odbiorze stan od nowa")
	net.handle_tax(SupabaseClient.TaxCall.STATUS, HTTPRequest.RESULT_SUCCESS, 200, "[]")
	assert_true(loaded[1][0] == null and loaded[1][1], "zamek bez skrzyni")
	assert_true(net.claim_tax(), "pusty odbiór wysłany")
	net.handle_tax(SupabaseClient.TaxCall.CLAIM, HTTPRequest.RESULT_SUCCESS, 409, JSON.stringify({"error": "tax_empty"}))
	assert_eq(claimed[1][1], "tax_empty", "pusta skrzynia")
	net.free()
	SupabaseSession.clear(session_path)
	SaveGame.delete("user://test_tax_sync.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_tax_flags.json"))
	return true


# --- Serwer --------------------------------------------------------------------------------------

func test_server_knows_tax_collector() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("\"%d\": %s}" % [K.TAX_COLLECTOR, str(BuildConfig.BASE_COST[K.TAX_COLLECTOR])]),
			"koszt w `private.build_cost`")
	assert_true(sql.contains("\"%d\": \"G28\"}" % K.TAX_COLLECTOR), "G28 w `private.locked_new_building`")
	assert_true(sql.contains("where b.kind = %d) > 1 then" % K.TAX_COLLECTOR), "drugi Poborca to `bad_building`")
	assert_true(sql.contains("when b.kind in (23, 33, 45, %d) then 1" % K.TAX_COLLECTOR), "bez poziomów na serwerze")
	assert_true(sql.contains("b.kind = %d and b.level >= 1" % K.TAX_COLLECTOR), "zegar od gotowego Poborcy")
	assert_true(sql.contains("TAX_CAP_DAYS = %d" % TaxCollector.CAP_DAYS), "limit dób w komentarzu")
	assert_true(sql.contains("greatest(7 - coalesce(p_banked_days, 0), 0)"), "limit dób w funkcji")
	assert_true(sql.contains("select greatest(coalesce(p_age, 0), 0) + 1"), "stawka: epoka + 1")
	assert_true(sql.contains("/ 86400") and TaxCollector.DAY_MS == 86400 * 1000, "doba 24 h")
	assert_true(sql.contains("(select t.paid from public.castle_tax t where t.player_id = p_player)"),
			"wypłaty w pokryciu złota")
	assert_true(sql.contains("grant execute on function public.claim_tax(uuid) to service_role;")
			and not sql.contains("grant execute on function public.claim_tax(uuid) to authenticated"),
			"odbiór tylko przez serwer")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP")
	var edge := FileAccess.get_file_as_string(EDGE)
	assert_true(edge.contains("admin.rpc(\"claim_tax\", { p_player: playerId })"), "Edge Function bierze gracza z tokenu")
	assert_true(edge.contains("const ALLOWED_KEYS = new Set<string>();"), "Edge Function bez pól od klienta")
	return true
