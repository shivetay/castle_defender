extends TestCase
## Podatek Poborcy (#1037, ADR 0148): stawka 0 / +5 / +10% złota Poborcy, trzymana na serwerze (`*_tax_rate.sql`,
## Edge Function `tax_set`), zmiana raz na 24 h. Złoto: doby × stawka epoki × (100 + podatek) setnych, całe złote
## w dół, reszta setnych dalej. Każdy punkt to −1 morale załogi na start bitwy obrony; obrońca w PvP bierze stawkę
## z kopii zamku na serwerze, więc bitwa u atakującego, powtórka i weryfikacja liczą to samo.

const K := BuildingTypes.Kind
const SIDE := Battle.Side
const T0 := 1_700_000_000_000
const DAY := TaxCollector.DAY_MS
const REPLAY := preload("res://tests/test_replay.gd")
const MIGRATION := "res://supabase/migrations/20270127100000_tax_rate.sql"
const PGTAP := "res://supabase/tests/database/tax_rate_test.sql"
const EDGE := "res://supabase/functions/tax_set/index.ts"


# --- Złoto ---------------------------------------------------------------------------------------

func test_numbers() -> bool:
	assert_eq(TaxCollector.PERCENTS, [0, 5, 10] as Array[int], "stawki 0 / 5 / 10%")
	assert_eq(TaxCollector.MAX_PERCENT, 10, "najwyżej 10%")
	assert_eq(TaxCollector.CHANGE_COOLDOWN_MS, 24 * 3600 * 1000, "zmiana raz na 24 h")
	assert_eq(BattleConfig.TAX_MORALE_PER_PERCENT, 1, "punkt podatku to punkt morale")
	assert_eq([TaxCollector.percent_from(5), TaxCollector.percent_from(10.0), TaxCollector.percent_from(7),
			TaxCollector.percent_from("10"), TaxCollector.percent_from(null), TaxCollector.percent_from(-5)],
			[5, 10, 0, 0, 0, 0], "stawka z serwera: tylko znane liczby")
	return true


## Te same liczby co pgTAP `tax_rate_test.sql`.
func test_gold_matches_server() -> bool:
	assert_eq(TaxCollector.gold_cents(3, 0, 0), 300, "bez podatku: 3 zł")
	assert_eq(TaxCollector.gold_cents(3, 0, 10), 330, "+10%: 3,30 zł")
	assert_eq(TaxCollector.gold_cents(7, 3, 5), 2940, "+5% w epoce IV")
	assert_eq(TaxCollector.pending(2, 2, T0, 0, T0 + 3 * DAY + 2 * 3600 * 1000, 10), [5, 5, 30] as Array[int],
			"3 doby z +10%: 3 zł, 30 setnych dalej")
	assert_eq(TaxCollector.pending(0, 0, T0, 0, T0 + 7 * DAY + 2 * 3600 * 1000, 10, 30), [8, 7, 0] as Array[int],
			"7,70 + 0,30 = 8 zł: reszta nie przepada")
	assert_eq(TaxCollector.pending(0, 0, T0, 0, T0 + DAY, 5), [1, 1, 5] as Array[int], "1,05 zł: 1 zł i 5 setnych")
	assert_eq(TaxCollector.pending(0, 0, T0, 3, T0 + 2 * DAY, 0), [8, 2, 0] as Array[int], "bez podatku jak dotąd")
	return true


func test_parse_status_and_set() -> bool:
	var s := TaxNet.parse_status([{"gold": 5, "days": 5, "rate": 1, "next_in_s": 600, "tax_percent": 10,
			"tax_change_in_s": 3600}], 1000)
	assert_true(s != null, "wiersz z podatkiem")
	assert_eq([s.percent, s.change_in_s], [10, 3600], "stawka i blokada z serwera")
	assert_eq(s.change_ms(1000 + 600_000), 3_000_000, "odliczanie blokady")
	assert_eq(s.change_ms(1000 + 4_000_000), 0, "po blokadzie zero")
	var old := TaxNet.parse_status([{"gold": 2, "days": 2, "rate": 1, "next_in_s": 60}], 0)
	assert_eq([old.percent, old.change_ms(0)], [0, 0], "starszy serwer: bez podatku")
	assert_true(TaxNet.parse_status([{"gold": 2, "days": 2, "rate": 1, "tax_percent": 7}], 0) == null,
			"nieznana stawka odrzucona")
	assert_eq(TaxNet.GOLD_MAX, 80, "10 dób z Kantorem (#1040) po 6 zł z +10%, Bankiem +20% (#1041), G7 +2% (#449) i resztą setnych")
	assert_true(TaxNet.parse_status([{"gold": 47, "days": 7, "rate": 6, "tax_percent": 10}], 0) != null,
			"pełna skrzynia epoki VI z podatkiem mieści się w granicy")
	assert_eq(TaxNet.parse_set({"percent": 5, "changed_at": "2026-12-12T10:00:00Z"}), 5, "odpowiedź tax_set")
	assert_eq(TaxNet.parse_set({"percent": 7}), -1, "zła stawka w odpowiedzi")
	assert_eq(TaxNet.parse_set("x"), -1, "zła odpowiedź")
	assert_eq(TaxNet.error_text("tax_cooldown"), "Podatek zmienisz raz na 24 h", "komunikat blokady")
	return true


func test_card_texts() -> bool:
	var s := TaxNet.parse_status([{"gold": 5, "days": 5, "rate": 1, "tax_percent": 10, "tax_change_in_s": 86400}], 0)
	var free := TaxNet.parse_status([{"gold": 5, "days": 5, "rate": 1, "tax_percent": 0}], 0)
	assert_eq(TaxNet.tax_card_info(null, 0), "", "bez stanu bez linii")
	var texts: Array[String] = [TaxNet.tax_card_info(s, 0), TaxNet.tax_card_info(free, 0)]
	assert_true(texts[0].begins_with("Podatek +10%: morale załogi −10") and texts[0].contains("zmiana za"),
			"stawka, kara i blokada")
	assert_eq(texts[1], "Bez podatku: +5% / +10% złota za morale", "bez podatku: stawki z TaxCollector.PERCENTS")
	assert_eq(TaxCollector.cooldown_hours(), 24, "blokada w godzinach do tekstów")
	for t in texts:
		assert_true(PixelFont.text_width(t) <= 300, "„%s” mieści się w 320 px" % t)
	return true


# --- Bitwa ---------------------------------------------------------------------------------------

func _battle(percent: int, seed_value: int = 1) -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.tax_percent = percent
	grid.place(grid.manor_spot(64), K.MANOR, 3)
	grid.place(grid.keep_spot(WorldSeed.KEEP_MAX_RING), K.KEEP, 1)
	return Battle.for_castle_squads(grid, [[UnitTypes.Unit.AXE_WARRIOR, 6]], [[UnitTypes.Unit.AXE_WARRIOR, 6]],
			Vector2i(32, 60), seed_value)


func test_battle_morale() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	assert_eq(BattleConfig.tax_morale(null), 0, "bez siatki bez kary")
	for p: int in TaxCollector.PERCENTS:
		grid.tax_percent = p
		assert_eq(BattleConfig.tax_morale(grid), -p, "podatek %d%%: −%d" % [p, p])
	grid.tax_percent = 7
	assert_eq(BattleConfig.tax_morale(grid), 0, "nieznana stawka bez kary")
	grid.tax_percent = 10
	var r := Research.new()
	r.done["U1"] = true
	assert_eq(BattleConfig.defender_morale_bonus(r, grid), BattleConfig.MORALE_U1_DEFENDERS - 10, "Wiec +5, podatek −10")
	var plain := _battle(0)
	var taxed := _battle(10)
	assert_eq(taxed.squad_morale(SIDE.DEFENDER, 1), plain.squad_morale(SIDE.DEFENDER, 1) - 10,
			"+10%: załoga startuje z morale o 10 niższym")
	assert_eq(taxed.squad_morale(SIDE.ATTACKER, 1), plain.squad_morale(SIDE.ATTACKER, 1), "atakujący bez zmian")
	assert_eq(_battle(5).squad_morale(SIDE.DEFENDER, 1), plain.squad_morale(SIDE.DEFENDER, 1) - 5, "+5%: −5")
	return true


func test_battle_deterministic() -> bool:
	var a := REPLAY._trace(_battle(10, 7))
	assert_eq(REPLAY._trace(_battle(10, 7)), a, "ten sam seed i podatek: ten sam przebieg")
	return true


## Atak na gracza: stawka z kopii zamku (`attacks_tax` na serwerze), ta sama u atakującego, w powtórce i w workerze.
func _pvp(percent: Variant) -> Array:
	var plan := REPLAY._plan(REPLAY._keep_cell())
	var castle := REPLAY._castle(REPLAY._map_seed())
	if percent != null:
		castle["tax_percent"] = percent
	var footprint: Array = []
	var keep: Array = []
	for e: Variant in (castle["grid"] as Dictionary)["buildings"] as Array:
		var a := e as Array
		footprint.append([a[3], a[4], a[5], a[6]])
		if int(a[1]) == K.KEEP:
			keep = [a[3], a[4], a[5], a[6]]
	var start := AttackStart.parse_response({"id": REPLAY.ATTACK, "map_seed": REPLAY._map_seed(), "battle_seed": 4242,
			"defender_id": REPLAY.DEFENDER, "footprint": footprint, "keep": keep, "intel": {}})
	var pc := PlayerCastle.from_start(start, REPLAY.ARMY, 0, 1)
	var launch := AttackLaunch.parse_response(REPLAY._wire({"id": REPLAY.ATTACK, "castle": castle, "defense": {},
			"plan": plan.to_server(), "techs": [], "general": null, "ruler_perk": null}))
	assert_true(pc.apply_launch(launch), "kopia z launch_attack")
	var live := pc.create_battle()
	var trace := REPLAY._trace(live)
	var reply := {"id": REPLAY.ATTACK, "map_seed": REPLAY._map_seed(), "battle_seed": 4242, "castle": castle,
			"defense": {}, "army": REPLAY.ARMY, "plan": plan.to_server(), "techs": [], "general": null, "ruler_perk": null,
			"result": pc.result_of(live).to_server(), "loot": [0, 0, 0, 0], "finished_at": "2026-12-12T10:15:00+00:00"}
	var replay := BattleReplay.from_response(AttackReplay.parse_response(REPLAY._wire(reply)))
	assert_true(replay != null, "powtórka z odpowiedzi")
	var job := VerifyJob.verify(REPLAY._wire(reply))
	return [pc, trace, REPLAY._trace(replay.create_battle()), job]


func test_pvp_uses_server_rate() -> bool:
	var taxed := _pvp(10)
	var pc: PlayerCastle = taxed[0]
	assert_eq(pc.target.grid.tax_percent, 10, "stawka obrońcy z kopii zamku")
	var fresh := pc.create_battle()
	var plain := _pvp(null)
	assert_eq((plain[0] as PlayerCastle).target.grid.tax_percent, 0, "kopia bez klucza (starszy serwer): bez podatku")
	assert_eq(fresh.squad_morale(SIDE.DEFENDER, 1), (plain[0] as PlayerCastle).create_battle().squad_morale(SIDE.DEFENDER, 1) - 10,
			"załoga obrońcy z −10 morale")
	assert_eq(taxed[2], taxed[1], "powtórka u obrońcy: ten sam przebieg co u atakującego")
	assert_true(not (taxed[3] as Dictionary).has(VerifyJob.ERROR_KEY), "worker liczy bitwę")
	assert_eq((taxed[3] as Dictionary).get("checksum"), (taxed[1] as Array[int])[-1], "worker: ta sama suma kontrolna")
	assert_true(taxed[1] != plain[1], "podatek zmienia przebieg bitwy")
	assert_eq((_pvp(7)[0] as PlayerCastle).target.grid.tax_percent, 0, "nieznana stawka w kopii odpada")
	return true


# --- Interfejs -----------------------------------------------------------------------------------

## Stawki w lewym dolnym rogu karty Poborcy: cele 12×12, całe piksele, w ramce, bez zachodzenia na przyciski karty.
func test_card_tax_targets() -> bool:
	var view := Vector2(320, 180)
	var panel := Hud.card_panel(view, 3)
	var rects := Hud.card_tax_rects(panel)
	var buttons := Hud.card_rects(view)
	assert_eq(rects.size(), TaxCollector.PERCENTS.size(), "przycisk na każdą stawkę")
	for i in rects.size():
		var r := rects[i]
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku 12×12")
		assert_eq(r.position, r.position.floor(), "całe piksele")
		assert_true(r.position.x >= panel.position.x + PixelUi.PANEL_BORDER and r.end.y <= panel.end.y, "w ramce karty")
		assert_true(PixelFont.text_width(Hud.tax_label(TaxCollector.PERCENTS[i])) <= r.size.x - 2, "napis się mieści")
		assert_true(r.end.x < buttons[0].position.x, "nie zachodzi na przyciski karty")
		if i > 0:
			assert_true(r.position.x >= rects[i - 1].end.x, "stawki obok siebie")
	assert_eq([Hud.tax_label(0), Hud.tax_label(5), Hud.tax_label(10)], ["0%", "+5%", "+10%"], "napisy stawek")
	return true


## Pierwsze dotknięcie stawki ją uzbraja, drugie potwierdza; inne dotknięcie odwołuje.
func test_card_tax_confirm() -> bool:
	var hud := Hud.new()
	var got: Array = []
	hud.tax_percent_pressed.connect(func(p: int, c: bool) -> void: got.append([p, c]))
	hud.card_tax = 0
	var t10 := Hud.Target.CARD + Hud.CardButton.TAX_10
	hud._activate(t10)
	assert_eq(got[0], [10, false], "pierwsze dotknięcie bez potwierdzenia")
	hud.card_tax_armed = 10
	hud._activate(t10)
	assert_eq(got[1], [10, true], "drugie dotknięcie potwierdza")
	hud.card_tax_armed = 10
	hud._activate(Hud.Target.CARD + Hud.CardButton.TAX_5)
	assert_eq(got[2], [5, false], "inna stawka nie potwierdza")
	assert_eq(hud.card_tax_armed, -1, "każde dotknięcie zdejmuje uzbrojenie")
	hud.free()
	return true


func test_stats_and_wiki() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.tax_percent = 10
	var parts := StatsPanel.morale_parts(grid, Research.new(), null, null)
	assert_true(parts.has(["Podatek +10%", -10]), "Statystyki: linia podatku")
	assert_eq(StatsPanel.morale(parts), BattleConfig.MORALE_START - 10, "morale załogi z podatkiem")
	var body := " ".join(WikiText.building_body(K.TAX_COLLECTOR))
	assert_true(body.contains("0% / +5% / +10%") and body.contains("(+10% to -10)") and body.contains("po 24 h"),
			"Wiki: hasło Poborcy z podatkiem")
	assert_true(BuildPanel.DESCRIPTIONS[K.TAX_COLLECTOR].contains("podatek"), "opis w panelu budowy")
	return true


# --- Sieć i serwer -------------------------------------------------------------------------------

func test_client_sets_rate() -> bool:
	var session_path := "user://test_tax_rate_session.json"
	SupabaseSession.clear(session_path)
	var net := SupabaseClient.new()
	net.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), session_path, "user://test_tax_rate_sync.json")
	net.flags_path = "user://test_tax_rate_flags.json"
	net.fake_transport = true
	net.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": "00000000-0000-0000-0000-000000001037", "is_anonymous": true},
	}))
	var got: Array = []
	net.tax_percent_set.connect(func(p: int, e: String) -> void: got.append([p, e]))
	net.tax_requests.clear()
	assert_true(not net.set_tax_percent(7), "zła stawka nie wychodzi z telefonu")
	assert_true(net.set_tax_percent(10), "zmiana wysłana")
	assert_eq(net.tax_requests[0]["path"], TaxNet.SET_PATH, "przez tax_set")
	assert_eq(JSON.parse_string(net.tax_requests[0]["body"]), {"percent": 10.0}, "treść: sama stawka")
	net.handle_tax(SupabaseClient.TaxCall.SET, HTTPRequest.RESULT_SUCCESS, 200,
			JSON.stringify({"percent": 10, "changed_at": "2026-12-12T10:00:00Z"}))
	assert_eq(got[0], [10, ""], "nowa stawka z serwera")
	assert_true(net.set_tax_percent(5), "kolejne żądanie")
	net.handle_tax(SupabaseClient.TaxCall.SET, HTTPRequest.RESULT_SUCCESS, 429, JSON.stringify({"error": "tax_cooldown"}))
	assert_eq(got[1], [-1, "tax_cooldown"], "blokada 24 h z serwera")
	net.free()
	SupabaseSession.clear(session_path)
	SaveGame.delete("user://test_tax_rate_sync.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_tax_rate_flags.json"))
	return true


func test_server_knows_tax_rate() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("check (tax_percent in (0, 5, 10))") and sql.contains("p_percent not in (0, 5, 10)"),
			"stawki jak TaxCollector.PERCENTS")
	assert_true(sql.contains("* (100 + coalesce(p_percent, 0))"), "złoto w setnych z podatkiem")
	assert_true(sql.contains("interval '86400 seconds'") and TaxCollector.CHANGE_COOLDOWN_MS == 86400 * 1000,
			"blokada 24 h")
	assert_true(sql.contains("grant execute on function public.set_tax_percent(uuid, integer) to service_role;")
			and not sql.contains("grant execute on function public.set_tax_percent(uuid, integer) to authenticated"),
			"zmiana tylko przez serwer")
	assert_true(sql.contains("jsonb_build_object('tax_percent'") and sql.contains("before insert on public.attacks"),
			"stawka obrońcy w kopii zamku przy starcie ataku")
	assert_true(FileAccess.file_exists(PGTAP), "testy pgTAP")
	var edge := FileAccess.get_file_as_string(EDGE)
	assert_true(edge.contains("admin.rpc(\"set_tax_percent\", { p_player: playerId, p_percent: b.percent })"),
			"Edge Function bierze gracza z tokenu")
	assert_true(edge.contains("const ALLOWED_KEYS = new Set([\"percent\"]);") and edge.contains("new Set([0, 5, 10])"),
			"Edge Function przyjmuje tylko stawkę")
	return true
