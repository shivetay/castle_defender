extends TestCase
## Ostrzeżenie przed atakiem na gracza w czasie ochrony nowego gracza (#1124, ADR 0166).

const VIEW := Vector2(320, 180)


## Gra bez sceny: armia i zapis są podstawione, reszta startu ataku idzie prawdziwym kodem.
class Game:
	extends "res://scripts/main.gd"
	func _attack_army() -> Array:
		return [[UnitTypes.Unit.PEASANT, 1]]
	func _attack_ids() -> Array[int]:
		return [1]
	func _attack_front() -> int:
		return 1
	func _attack_sizes() -> Array[int]:
		return []
	func _save() -> void:
		pass


func test_choose_and_layout() -> bool:
	var w := AttackWarning.new()
	var got: Array[int] = []
	w.confirmed.connect(func() -> void: got.append(1))
	w.open(3600)
	assert_eq(w.lines[0], AttackWarning.ENDS_LINE, "ochrona trwa")
	w.choose(AttackWarning.BACK)
	assert_true(not w.visible and got.is_empty(), "Wróć zamyka i niczego nie startuje")
	w.open(NewcomerNet.UNKNOWN)
	assert_eq(w.lines[0], AttackWarning.MAY_END_LINE, "bez odpowiedzi serwera ostrożnie")
	w.choose(AttackWarning.ATTACK)
	assert_true(not w.visible and got.size() == 1, "Atakuj potwierdza")
	w.free()
	assert_eq(AttackWarning.target_at(AttackWarning.attack_rect(VIEW).get_center(), VIEW), AttackWarning.ATTACK, "Atakuj")
	assert_eq(AttackWarning.target_at(AttackWarning.back_rect(VIEW).get_center(), VIEW), AttackWarning.BACK, "Wróć")
	assert_eq(AttackWarning.target_at(Vector2(2, 2), VIEW), -1, "tło")
	var before := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for t: String in [AttackWarning.TITLE, AttackWarning.ENDS_LINE, AttackWarning.MAY_END_LINE, AttackWarning.AFTER_LINE]:
			assert_true(PixelFont.text_width(Lang.t(t)) <= int(AttackWarning.SIZE.x) - 2 * PixelUi.PANEL_PAD, "„%s” mieści się" % Lang.t(t))
	Lang.locale = before
	return true


func test_game_asks_before_player_attack() -> bool:
	var game := Game.new()
	game.hud = Hud.new()
	game.attack_warning = AttackWarning.new()
	game.target_picker = TargetPicker.new()
	game.net = SupabaseClient.new()
	game.net.fake_transport = true
	game.net.state = SupabaseClient.State.ONLINE
	game.net.session = SupabaseSession.new()
	game.net.session.user_id = "a"
	var target := TargetSearch.Target.new()
	target.player_id = "b"
	game._newcomer_left = 3600
	game._on_player_target(target)
	assert_true(game.attack_warning.visible, "chroniony gracz najpierw potwierdza")
	game.attack_warning.choose(AttackWarning.BACK)
	assert_eq(_starts(game.net), 0, "Wróć nie zaczyna ataku na serwerze")
	game._on_player_target(target, true)
	assert_eq(_starts(game.net), 1, "po zgodzie atak rusza")
	assert_true(not game.attack_warning.visible, "bez drugiego pytania")
	game.net.handle_attack(SupabaseClient.AttackCall.START, HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	game._starting = false
	game._newcomer_left = 0
	game._on_player_target(target)
	assert_eq(_starts(game.net), 2, "bez ochrony atak rusza od razu")
	assert_true(not game.attack_warning.visible, "bez ochrony nie pyta")
	game.net.free()
	game.target_picker.free()
	game.attack_warning.free()
	game.hud.free()
	game.free()
	return true


func _starts(net: SupabaseClient) -> int:
	return net.sent_requests.filter(func(r: Dictionary) -> bool: return r["path"] == AttackStart.PATH).size()
