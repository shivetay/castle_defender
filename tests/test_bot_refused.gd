extends TestCase
## Odmowa startu wyprawy na zamek-bota (L25): po `bot_locked` i `rate_limited` gra nie rozgrywa bitwy lokalnie,
## bo wygrana odblokowałaby zamek tylko na telefonie, a następny start znów dostałby `bot_locked`.


## Gra bez sceny: bitwa i otwarcie planu są tylko zapisane, odpowiedź startu idzie prawdziwym kodem.
class Game:
	extends "res://scripts/main.gd"
	var battles := 0
	var opened: Array[int] = []
	func _save() -> void:
		pass
	func _begin_battle(_b: Battle) -> void:
		battles += 1
	func _local_bot_battle(_bot: BotCastle, _army: Array) -> Battle:
		return null
	func _open_attack(index: int) -> void:
		opened.append(index)


func test_locked_bot_returns_to_server_target() -> bool:
	var game := _waiting_game(1)
	game._on_player_attack_started({"bots_beaten": 0}, AttackStart.BOT_LOCKED)
	assert_eq(game.battles, 0, "bitwa z zablokowanym zamkiem nie rusza")
	assert_eq(game.bots_beaten, 0, "postęp z serwera")
	assert_eq(game.opened, [0] as Array[int], "plan na zamku z postępu serwera")
	assert_eq(game.hud.message, AttackStart.error_message(AttackStart.BOT_LOCKED), "powód odmowy")
	assert_true(not game._bot_waiting and game._pve.is_idle(), "można zacząć od nowa")
	_free_game(game)
	return true


func test_rate_limited_keeps_the_plan() -> bool:
	var game := _waiting_game(1)
	game._on_player_attack_started({}, AttackStart.RATE_LIMITED)
	assert_eq(game.battles, 0, "bitwa ponad limitem nie rusza")
	assert_eq(game.bots_beaten, 1, "postęp bez zmian")
	assert_true(game.opened.is_empty(), "plan zostaje na ekranie")
	assert_eq(game.hud.message, AttackStart.error_message(AttackStart.RATE_LIMITED), "powód odmowy")
	assert_true(not game._bot_waiting and game._pve.is_idle(), "można zacząć od nowa")
	_free_game(game)
	return true


## Gracz wyszedł z planu przed odpowiedzią: plan nie otwiera się sam.
func test_locked_after_leaving_plan() -> bool:
	var game := _waiting_game(1)
	game.attack_panel.visible = false
	game._on_player_attack_started({"bots_beaten": 0}, AttackStart.BOT_LOCKED)
	assert_eq(game.battles, 0, "bez bitwy")
	assert_true(game.opened.is_empty(), "bez planu")
	assert_eq(game.attack_target, 0, "cel z postępu serwera")
	_free_game(game)
	return true


## Brak sieci i błąd serwera: wyprawa idzie lokalnie jak dotąd (ADR 0016).
func test_other_errors_still_battle_locally() -> bool:
	for error: String in [SupabaseClient.NETWORK_ERROR, SupabaseClient.SERVER_ERROR]:
		var game := _waiting_game(1)
		game._on_player_attack_started({}, error)
		assert_eq(game.battles, 1, "bitwa lokalna po: %s" % error)
		_free_game(game)
	return true


## Brak odpowiedzi w PveReport.START_WAIT_S: wyprawa rusza lokalnie raz, a spóźniona odmowa jej nie rusza.
func test_timeout_battles_locally_once() -> bool:
	var game := _waiting_game(1)
	game._bot_start_serial = 2
	game._on_bot_start_timeout(1)
	assert_eq(game.battles, 0, "zegar poprzedniego startu nic nie robi")
	game._on_bot_start_timeout(2)
	assert_eq(game.battles, 1, "bitwa lokalna po czasie")
	game._on_player_attack_started({"bots_beaten": 0}, AttackStart.BOT_LOCKED)
	assert_eq(game.battles, 1, "spóźniona odmowa nie zaczyna drugiej bitwy")
	assert_true(game.opened.is_empty(), "spóźniona odmowa nie otwiera planu")
	assert_true(not game._bot_late, "spóźniona odpowiedź zużyta")
	_free_game(game)
	return true


## Gracz z `target` zdobytymi zamkami czeka na start wyprawy na zamek `target`.
func _waiting_game(target: int) -> Game:
	var game := Game.new()
	game.hud = Hud.new()
	game.attack_panel = AttackPanel.new()
	game.attack_panel.visible = true
	game.planner = AttackPlanner.new()
	game.planner.bot = BotCastle.generate(target)
	game.planner.bot.index = target
	game.bots_beaten = target
	game.attack_target = target
	game._pve.begin(target, [[UnitTypes.Unit.AXE_WARRIOR, 10]])
	game._bot_waiting = true
	return game


func _free_game(game: Game) -> void:
	game.planner.free()
	game.attack_panel.free()
	game.hud.free()
	game.free()
