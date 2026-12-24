extends TestCase
## start_attack (#166): map_seed terenu osobno od battle_seed; ten sam seed → ten sam teren.


func test_parse_keeps_map_seed_apart_from_battle_seed() -> bool:
	var ok := AttackStart.parse_response({
		"id": "a1", "map_seed": 1337, "battle_seed": 99, "bot_idx": 3,
	})
	assert_eq(ok["map_seed"], 1337, "seed terenu")
	assert_eq(ok["battle_seed"], 99, "seed bitwy")
	assert_true(ok["map_seed"] != ok["battle_seed"], "seedy są osobne wartościami")
	assert_eq(ok["bot_idx"], 3, "cel-bot")
	assert_true(AttackStart.parse_response({"map_seed": 1}).is_empty(), "bez battle_seed odrzucone")
	assert_true(AttackStart.parse_response({"battle_seed": 1}).is_empty(), "bez map_seed odrzucone")
	assert_true(AttackStart.parse_response({"map_seed": 0, "battle_seed": 1}).is_empty(), "map_seed 0")
	assert_eq(AttackStart.request_bot(2)["bot_idx"], 2, "żądanie na bota")
	assert_eq(AttackStart.request_player("u1")["defender_id"], "u1", "żądanie na gracza")
	return true


## Edge może zwrócić `"bot_idx": null` przy ataku na gracza — nie wolno ustawić bot_idx: 0.
func test_parse_ignores_json_null_target_fields() -> bool:
	var player := AttackStart.parse_response({
		"id": "p1", "map_seed": 42, "battle_seed": 7,
		"defender_id": "00000000-0000-0000-0000-00000000000b", "bot_idx": null, "keep": [10, 10, 2, 2],
	})
	assert_eq(player["defender_id"], "00000000-0000-0000-0000-00000000000b", "gracz-cel")
	assert_true(not player.has("bot_idx"), "null bot_idx nie daje fałszywego 0")
	var bot := AttackStart.parse_response({
		"id": "b1", "map_seed": 42, "battle_seed": 7, "bot_idx": 3, "defender_id": null,
	})
	assert_eq(bot["bot_idx"], 3, "bot-cel")
	assert_true(not bot.has("defender_id"), "null defender_id pominięty")
	var from_json: Variant = JSON.parse_string(
			'{"id":"j","map_seed":42,"battle_seed":7,"defender_id":"u","bot_idx":null,"keep":[10,10,2,2]}')
	var parsed := AttackStart.parse_response(from_json)
	assert_eq(parsed.get("defender_id", ""), "u", "JSON string")
	assert_true(not parsed.has("bot_idx"), "JSON null bot_idx pominięty")
	return true


func test_same_map_seed_same_terrain_independent_of_battle_seed() -> bool:
	var map_seed := BotRoster.seed_of(0)
	var a := AttackStart.terrain_map(map_seed)
	var b := AttackStart.terrain_map(map_seed)
	assert_eq(_tiles(a), _tiles(b), "ten sam map_seed → ten sam teren")
	assert_eq(_tiles(a), _tiles(TerrainMap.generate(WorldSeed.first_playable(map_seed))),
			"jak BotCastle: first_playable + generate")
	# battle_seed nie wchodzi do generatora terenu
	var battle_seed := 42
	assert_true(map_seed != battle_seed, "przykład: różne seedy")
	assert_true(_tiles(a) != _tiles(TerrainMap.generate(battle_seed)),
			"teren z map_seed ≠ teren z battle_seed")
	return true


func test_attacker_matches_defender_world_seed() -> bool:
	# obrońca trzyma w castles.map_seed swój world_seed (już grywalny)
	var defender_seed := WorldSeed.first_playable(9001)
	var defender := TerrainMap.generate(defender_seed)
	var attacker := AttackStart.terrain_map(defender_seed)
	assert_eq(_tiles(defender), _tiles(attacker), "atakujący odtwarza teren obrońcy")
	assert_eq(attacker.world_seed, defender_seed, "world_seed mapy = map_seed z serwera")
	return true


## Seedy zamków 0–19 sprzed #230 (z `*_init_pvp_schema.sql`): formuła seed_of się nie zmienia.
func test_bot_roster_seeds_match_database_rows() -> bool:
	var db: Array[int] = [
		1522671593, 1794635700, 2000785702, 786423411, 652894939, 955747868, 861633082,
		1900177340, 213453807, 136845175, 1460975256, 601804662, 1757690968, 563504191,
		821957311, 1990192917, 541277618, 797847133, 308247635, 2034701,
	]
	assert_eq(db.size(), BotRoster.COUNT_PER_AGE, "20 zamków epoki I")
	for i in db.size():
		assert_eq(BotRoster.seed_of(i), db[i], "bot %d: seed gry = seed w bazie" % i)
	return true


const BOT_MIGRATIONS: Array[String] = [
	"res://supabase/migrations/20261118050444_init_pvp_schema.sql",
	"res://supabase/migrations/20261127130000_bot_castles_per_age.sql",
	"res://supabase/migrations/20261202100000_bot_castles_age_three.sql",
	"res://supabase/migrations/20261205120000_bot_castles_age_four.sql",
	"res://supabase/migrations/20270118100000_age_five_bots_and_waves.sql",
	"res://supabase/migrations/20270616100000_age_six_bots_and_waves.sql",
]


## Wiersze `bot_castles` po wszystkich migracjach (#230, #433, #608, #966, #1092): każdy zamek BotRoster ma wiersz z tą samą
## nazwą, seedem i epoką (20 na epokę), a zamki 15–19 przeszły do epoki I.
func test_bot_roster_matches_migrations() -> bool:
	var row := RegEx.create_from_string("\\((\\d+), '([^']+)', (\\d+), (\\d+)\\)")
	var to_age := RegEx.create_from_string(
			"update public\\.bot_castles set age = (\\d+) where idx between (\\d+) and (\\d+)")
	var rows := {}
	for path in BOT_MIGRATIONS:
		var sql := FileAccess.get_file_as_string(path)
		assert_true(not sql.is_empty(), "migracja %s" % path)
		for m in row.search_all(sql):
			rows[int(m.get_string(1))] = [m.get_string(2), int(m.get_string(3)), int(m.get_string(4))]
		for m in to_age.search_all(sql):
			for idx in range(int(m.get_string(2)), int(m.get_string(3)) + 1):
				(rows[idx] as Array)[2] = int(m.get_string(1))
	assert_eq(rows.size(), BotRoster.COUNT, "120 wierszy")
	for i in BotRoster.COUNT:
		var r: Array = rows.get(i, ["", -1, -1])
		assert_eq(r[0], BotRoster.NAMES[i], "bot %d: nazwa" % i)
		assert_eq(r[1], BotRoster.seed_of(i), "bot %d: seed" % i)
		assert_eq(r[2], BotRoster.age_of(i), "bot %d: epoka" % i)
	return true


func _tiles(map: TerrainMap) -> Array:
	var out: Array = []
	for y in map.size:
		var row: Array = []
		for x in map.size:
			row.append(map.get_tile(Vector2i(x, y)))
		out.append(row)
	return out


## #561: błąd serwera przy starcie ataku ma inny komunikat niż brak połączenia.
func test_server_error_message_is_not_network() -> bool:
	var server := AttackStart.error_message(SupabaseClient.SERVER_ERROR)
	assert_eq(server, "Kancelaria nie przyjęła ataku. Spróbuj później", "błąd serwera")
	assert_eq(AttackStart.error_message(SupabaseClient.NETWORK_ERROR), "Goniec nie dotarł. Spróbuj później",
			"brak sieci zostaje")
	assert_true(server != AttackStart.error_message(SupabaseClient.NETWORK_ERROR), "różne komunikaty")
	return true


## Odmowy „cel niedostępny” szarzeją kartę celu; inne (tarcza, doba, armia, sieć) jej nie ruszają.
func test_target_gone_codes() -> bool:
	for code: String in ["target_out_of_range", "target_not_found", "defense_invalid"]:
		assert_true(AttackStart.target_gone(code), code)
		assert_eq(AttackStart.error_message(code), "Ten cel jest już niedostępny. Szukaj jeszcze raz", code)
	for code: String in ["target_shielded", "target_busy", "target_recent", "army_not_owned",
			SupabaseClient.NETWORK_ERROR, SupabaseClient.SERVER_ERROR, ""]:
		assert_true(not AttackStart.target_gone(code), code)
	return true


## #639: koniec sezonu ma własny komunikat, który mieści się w pasku.
func test_season_closing_message() -> bool:
	var msg := AttackStart.error_message(AttackStart.SEASON_CLOSING)
	assert_true(msg != AttackStart.error_message("nieznany"), "własny komunikat")
	assert_true(PixelFont.text_width(msg) <= 320 - 8, "komunikat mieści się")
	return true


## #813: zamek czekający na zerowanie sezonu ma własny komunikat, który mieści się w pasku.
func test_season_reset_pending_message() -> bool:
	var msg := AttackStart.error_message(AttackStart.SEASON_RESET_PENDING)
	assert_true(msg != AttackStart.error_message("nieznany"), "własny komunikat")
	assert_true(msg != AttackStart.error_message(AttackStart.SEASON_CLOSING), "inny niż zamykanie sezonu")
	assert_true(PixelFont.text_width(msg) <= 320 - 8, "komunikat mieści się")
	return true
