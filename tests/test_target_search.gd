extends TestCase
## Dobór przeciwnika (#24): odpowiedź `find_targets`, czyszczenie danych od innych graczy,
## uzupełnianie botami do 3 celów, szacowany łup zgodny z serwerem i zapytanie w kliencie.

const UID := "00000000-0000-0000-0000-0000000000a1"
const B := "00000000-0000-0000-0000-0000000000b1"
const C := "00000000-0000-0000-0000-0000000000c1"
const D := "00000000-0000-0000-0000-0000000000d1"
const SESSION_PATH := "user://test_targets_session.json"
const SYNC_PATH := "user://test_targets_sync.json"
const MIGRATION := "res://supabase/migrations/20261119140714_match_targets.sql"
const STRENGTH_MIGRATION := "res://supabase/migrations/20261126200000_target_strength.sql"
const FUNCTION := "res://supabase/functions/find_targets/index.ts"


func _row(id: String, nickname: String = "Bolko", castle: String = "Gród Bolka") -> Dictionary:
	return {
		"player_id": id, "nickname": nickname, "castle_name": castle, "ruler": Rulers.DEFAULT,
		"age": 0, "rating": 1040, "map_seed": 777, "footprint": [[30, 30, 2, 2], [33, 30, 1, 1]],
		"loot": [50, 20, 0, 0], "strength": 250,
	}


func test_parse_player_row() -> bool:
	var list := TargetSearch.parse_response({"targets": [_row(B)]})
	assert_eq(list.size(), 1, "jeden gracz")
	var t := list[0]
	assert_true(not t.is_bot, "gracz, nie bot")
	assert_eq(t.player_id, B, "id")
	assert_eq(t.player_name, "Bolko", "imię")
	assert_eq(t.castle_name, "Gród Bolka", "nazwa zamku")
	assert_eq(t.ruler, Rulers.DEFAULT, "władca")
	assert_eq(t.rating, 1040, "ranking")
	assert_eq(t.map_seed, 777, "seed terenu")
	assert_eq(t.footprint, [Rect2i(34, 34, 2, 2), Rect2i(37, 34, 1, 1)] as Array[Rect2i], "zarys w kratkach mapy z pasem (#1364)")
	assert_eq(t.loot, [50, 20, 0, 0] as Array[int], "łup")
	assert_eq(t.key(), "gracz:" + B, "klucz cache")
	assert_eq(t.strength, 250, "siła obrony: dolna granica przedziału z serwera")
	return true


## Siła obrony z serwera (#293) jest niezaufana: tylko nieujemna liczba, przycięta i sprowadzona
## do granicy przedziału; brak albo zła wartość to „?” (-1).
func test_parse_strength() -> bool:
	assert_eq(TargetSearch.parse_strength(250), 250, "granica przedziału")
	assert_eq(TargetSearch.parse_strength(237.0), 200, "nie-granica wraca do granicy")
	assert_eq(TargetSearch.parse_strength(1e12), Strength.MAX_RANGE_LOW, "przycięta")
	assert_eq(TargetSearch.parse_strength(0), 0, "zero")
	for bad: Variant in [null, -50, "250", [250], true]:
		assert_eq(TargetSearch.parse_strength(bad), -1, "zła siła: %s" % str(bad))
	var old := _row(C)
	old.erase("strength")
	assert_eq(TargetSearch.parse_response({"targets": [old]})[0].strength, -1, "serwer bez siły: „?”")
	return true


## Serwer liczy siłę obrony z własnej kopii zamku i oddaje tylko dolną granicę przedziału (#293).
func test_server_returns_only_strength_range() -> bool:
	var sql := FileAccess.get_file_as_string(STRENGTH_MIGRATION)
	var ts := FileAccess.get_file_as_string(FUNCTION)
	assert_true(sql.contains("private.strength_range_low(private.defense_strength(c.data"), "przedział z kopii zamku")
	assert_true(sql.contains("grant execute on function public.match_targets(uuid) to service_role"), "match_targets tylko dla service_role")
	assert_true(ts.contains("strength: Number.isInteger(row.strength)"), "Edge Function oddaje przedział")
	return true


## Dane pochodzą od innych graczy: złe wiersze odpadają, reszta jest przycinana.
func test_parse_rejects_and_cleans_untrusted_rows() -> bool:
	var bad_id := _row("nie-uuid")
	var no_seed := _row(C)
	no_seed["map_seed"] = 0
	var no_castle := _row(D, "Ala", "<b>")
	var weird := _row(B, "Ala<script>", "  Bardzo   długa nazwa zamku  ")
	weird["ruler"] = "smok"
	weird["rating"] = 1e12
	weird["age"] = -3
	weird["footprint"] = [[1, 1, 2, 2], [60, 60, 10, 10], ["x", 1, 1, 1], [1, 1, 0, 1], 5, [2, 2, 1]]
	weird["loot"] = [-5, "7", 1e9]
	var list := TargetSearch.parse_response({"targets": [bad_id, no_seed, no_castle, weird, _row(B)]})
	assert_eq(list.size(), 1, "zostaje jeden poprawny wiersz, bez duplikatu id")
	var t := list[0]
	assert_eq(t.player_name, "Gracz", "imię ze znakami spoza fontu zastępuje „Gracz”")
	assert_eq(t.castle_name, "Bardzo długa naz", "nazwa zamku oczyszczona i przycięta do 16 znaków")
	assert_eq(t.ruler, Rulers.DEFAULT, "nieznany władca to domyślny")
	assert_eq(t.rating, TargetSearch.MAX_RATING, "ranking przycięty")
	assert_eq(t.age, 0, "epoka przycięta")
	assert_eq(t.footprint, [Rect2i(5, 5, 2, 2)] as Array[Rect2i], "zarys tylko w mapie i z liczb")
	assert_eq(t.loot, [0, 0, TargetSearch.MAX_LOOT, 0] as Array[int], "łup: liczby, 0..MAX, 4 surowce")
	assert_true(TargetSearch.parse_response(null).is_empty(), "null")
	assert_true(TargetSearch.parse_response({"targets": "x"}).is_empty(), "targets nie tablicą")
	var many: Array = [_row(B), _row(C), _row(D), _row("00000000-0000-0000-0000-0000000000e1")]
	assert_eq(TargetSearch.parse_response({"targets": many}).size(), TargetSearch.COUNT, "najwyżej 3")
	return true


## Kryterium #24: 3 cele, braki uzupełniają odblokowane boty (#386: nowy gracz ma ich mniej).
func test_always_three_targets() -> bool:
	var none: Array[TargetSearch.Target] = []
	for beaten in [2, 5, BotRoster.COUNT - 1, BotRoster.COUNT, 99]:
		var list := TargetSearch.fill(none, beaten)
		assert_eq(list.size(), 3, "3 boty przy %d zdobytych" % beaten)
		var seen := {}
		for t in list:
			assert_true(t.is_bot, "sam bot")
			assert_true(t.bot_idx >= 0 and t.bot_idx < BotRoster.COUNT, "numer bota w zakresie")
			seen[t.bot_idx] = true
		assert_eq(seen.size(), 3, "3 różne boty")
	var players := TargetSearch.parse_response({"targets": [_row(B), _row(C)]})
	var mixed := TargetSearch.fill(players, 4)
	assert_eq(mixed.size(), 3, "2 graczy + 1 bot")
	assert_true(not mixed[0].is_bot and not mixed[1].is_bot and mixed[2].is_bot, "najpierw gracze")
	assert_eq(mixed[2].bot_idx, 4, "bot: bieżący cel kampanii")
	var full := TargetSearch.fill(TargetSearch.parse_response({"targets": [_row(B), _row(C), _row(D)]}), 0)
	for t in full:
		assert_true(not t.is_bot, "3 graczy: bez botów")
	return true


## Boty: bieżący cel, potem zdobyte od najmłodszego; zablokowanych nie ma (#386, ADR 0015).
func test_bot_order_is_deterministic() -> bool:
	assert_eq(TargetSearch.bot_indices(5, 3), [5, 4, 3] as Array[int], "bieżący i zdobyte")
	assert_eq(TargetSearch.bot_indices(0, 3), [0] as Array[int], "nowy gracz: tylko pierwszy zamek")
	assert_eq(TargetSearch.bot_indices(1, 3), [1, 0] as Array[int], "jeden zdobyty")
	assert_eq(TargetSearch.bot_indices(150, 3), [119, 118, 117] as Array[int], "wszystkie zdobyte")
	assert_eq(TargetSearch.bot_indices(3, 0), [] as Array[int], "brak wolnych miejsc")
	var a := TargetSearch.bot_target(7)
	assert_eq(a.castle_name, BotRoster.NAMES[7], "nazwa z listy botów")
	assert_eq(a.map_seed, BotRoster.seed_of(7), "seed z listy botów")
	assert_eq(a.key(), "bot:7", "klucz cache")
	assert_true(not a.footprint.is_empty(), "bot ma zarys budynków")
	var fresh := BotRoster.generate(7)
	assert_eq(a.footprint.size(), fresh.grid.buildings.size(), "zarys z wygenerowanego zamku")
	assert_eq(TargetSearch.bot_target(7), a, "bot z cache")
	return true


## Szacowany łup: bot ze skarbca jak po wygranej z minimalnym procentem; gracz 5 procent zapasów,
## liczone na serwerze (ten sam procent w migracji).
func test_loot_estimate_matches_server() -> bool:
	assert_eq(BattleResult.loot_estimate_percent(), 5, "5 procent zapasów")
	var r := BattleResult.new()
	r.won = true
	r.percent = 0
	r.compute_loot(3, false)
	assert_eq(BattleResult.estimate_bot_loot(3), r.loot, "bot: łup wygranej z WIN_LOOT_PERCENT")
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja match_targets jest w projekcie")
	var p := BattleResult.loot_estimate_percent()
	assert_true(sql.contains("LOOT_ESTIMATE_PERCENT = %d" % p), "znacznik procentu w migracji")
	assert_true(sql.contains("* %d / 100" % p), "ten sam procent w obliczeniu SQL")
	return true


func test_age_label() -> bool:
	assert_eq(TargetSearch.age_label(0), "Epoka I", "epoka I")
	assert_eq(TargetSearch.age_label(1), "Epoka II", "epoka II")
	assert_eq(TargetSearch.age_label(-1), "Epoka I", "przycięta")
	return true


func _client() -> SupabaseClient:
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	var c := SupabaseClient.new()
	c.setup(SupabaseConfig.parse(JSON.stringify({
		"url": "https://abc.supabase.co", "publishable_key": "sb_publishable_test123",
	})), SESSION_PATH, SYNC_PATH)
	c.fake_transport = true
	return c


func _online(c: SupabaseClient) -> void:
	c.handle_auth(SupabaseClient.Call.SIGNUP, HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({
		"access_token": "t1", "refresh_token": "r1", "expires_in": 3600,
		"user": {"id": UID, "is_anonymous": true},
	}))


func test_client_find_targets() -> bool:
	var c := _client()
	var got: Array = []
	c.targets_found.connect(func(list: Array[TargetSearch.Target], ok: bool, limited: bool) -> void:
		got.append([list, ok, limited]))
	assert_true(not c.find_targets(), "bez sesji nie szuka")
	_online(c)
	assert_true(c.find_targets(), "online szuka")
	assert_true(c.find_targets(), "drugie szukanie czeka na pierwsze")
	c.handle_targets(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"targets": [_row(B)]}))
	assert_eq(got.size(), 1, "jedna odpowiedź")
	assert_true(got[0][1] as bool, "ok")
	assert_eq((got[0][0] as Array).size(), 1, "jeden gracz")
	c.find_targets()
	c.handle_targets(HTTPRequest.RESULT_SUCCESS, 500, "{}")
	assert_true(not (got[1][1] as bool), "błąd serwera: ok false")
	assert_true((got[1][0] as Array).is_empty(), "bez graczy")
	assert_true(not (got[1][2] as bool), "500 to nie limit")
	c.find_targets()
	c.handle_targets(HTTPRequest.RESULT_SUCCESS, 429, "{}")
	assert_true(not (got[2][1] as bool) and got[2][2] as bool, "429: limit szukań")
	got.remove_at(2)
	c.find_targets()
	c.handle_targets(HTTPRequest.RESULT_SUCCESS, 200, "to nie json")
	assert_true(got[2][1] as bool, "zła treść: ok, ale bez graczy")
	assert_true((got[2][0] as Array).is_empty(), "bez graczy")
	SupabaseSession.clear(SESSION_PATH)
	SaveGame.delete(SYNC_PATH)
	c.free()
	return true


## #562 (ADR 0052): cele-boty tylko do epoki gracza; kampania czeka na przejście, gdy następny cel
## jest z wyższej epoki.
func test_bots_only_up_to_player_age() -> bool:
	var per := BotRoster.COUNT_PER_AGE
	assert_eq(TargetSearch.bot_indices(per, 3, 0), [per - 1, per - 2, per - 3] as Array[int],
			"epoka I po zdobyciu całej epoki I: bez bota epoki II")
	assert_eq(TargetSearch.bot_indices(per, 3, 1), [per, per - 1, per - 2] as Array[int], "epoka II: cel z epoki II")
	assert_eq(TargetSearch.bot_indices(99, 3, 1), [2 * per - 1, 2 * per - 2, 2 * per - 3] as Array[int],
			"epoka II: bez epoki III")
	assert_eq(TargetSearch.bot_indices(99, 3, 2), [59, 58, 57] as Array[int], "epoka III: bez epoki IV")
	assert_eq(TargetSearch.bot_indices(99, 3, 3), [79, 78, 77] as Array[int], "epoka IV: bez epoki V")
	assert_eq(TargetSearch.bot_indices(150, 3, 4), [99, 98, 97] as Array[int], "epoka V: bez epoki VI")
	assert_eq(TargetSearch.bot_indices(150, 3, 5), [119, 118, 117] as Array[int], "epoka VI: wszystkie")
	assert_eq(TargetSearch.bot_indices(5, 3, 0), [5, 4, 3] as Array[int], "w trakcie epoki I bez zmian")
	for t in TargetSearch.fill([] as Array[TargetSearch.Target], 99, 0):
		assert_eq(BotRoster.age_of(t.bot_idx), 0, "lista celów epoki I: same boty epoki I")
	assert_true(BotRoster.waits_for_age(per, 0), "kampania czeka na epokę II")
	assert_eq(BotRoster.wait_text(per, 0), "Kolejne zamki od epoki II", "komunikat")
	assert_true(not BotRoster.waits_for_age(per, 1), "w epoce II nie czeka")
	assert_true(not BotRoster.waits_for_age(5, 0), "w trakcie epoki I nie czeka")
	assert_true(not BotRoster.waits_for_age(BotRoster.COUNT, 2), "wszystkie zdobyte: nie czeka")
	assert_eq(BotRoster.wait_text(5, 0), "", "bez komunikatu")
	return true
