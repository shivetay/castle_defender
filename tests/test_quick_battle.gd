extends TestCase
## Szybka bitwa za złoto (#260, ADR 0082): pominięta bitwa daje ten sam wynik co obejrzana (ten sam seed
## i rozkazy), przycisk Pomiń pyta o koszt przed pobraniem złota, a wynik idzie do serwera z flagą `quick`.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const T := Hud.Target
const VIEW := Vector2(320, 180)
const SPAWN := Vector2i(32, 60)
const MAIN := "res://scripts/main.gd"


## Zamek z palisadą wokół Dworu i wieżą obok (jak w test_battle_effects).
func _battle() -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var r := grid.buildings[objective].grow(2)
	for x in range(r.position.x, r.end.x):
		for y: int in [r.position.y, r.end.y - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 2)
	for y in range(r.position.y + 1, r.end.y - 1):
		for x: int in [r.position.x, r.end.x - 1]:
			grid.place(Rect2i(x, y, 1, 1), K.PALISADE, 2)
	var c := grid.buildings[objective].position
	for dx in range(3, 12):
		if grid.place_kind(c + Vector2i(dx, 0), K.TOWER, 3) != 0:
			break
	return Battle.create_squads(grid, objective, [[U.AXE_WARRIOR, 8], [U.ARCHER, 4], [U.JAVELINEER, 3]],
			[[U.SHIELDBEARER, 3], [U.ARCHER, 3]], SPAWN, 42)


## Bitwa oglądana krok po kroku (jak BattleView z efektami) i ta sama bitwa pominięta po kilku sekundach
## kończą się tak samo: ten sam zwycięzca, tick, ocaleli i suma kontrolna.
func test_skipped_battle_matches_watched() -> bool:
	var watched := _battle()
	watched.record_fx = true
	while watched.winner == Battle.Winner.NONE:
		watched.step()
		watched.take_fx()
	var view := BattleView.new()
	view.battle = _battle()
	view.battle.record_fx = true
	for i in 3 * BattleConfig.TICK_HZ:
		view.battle.step()
	view.finish_now()
	var quick := view.battle
	assert_true(quick.winner != Battle.Winner.NONE, "pominięta bitwa ma zwycięzcę")
	assert_eq(quick.winner, watched.winner, "ten sam zwycięzca")
	assert_eq(quick.tick, watched.tick, "ten sam tick końca")
	assert_eq(quick.survivors(Battle.Side.ATTACKER), watched.survivors(Battle.Side.ATTACKER), "ci sami ocaleli")
	assert_eq(quick.checksum(), watched.checksum(), "ta sama suma kontrolna")
	assert_eq(BattleResult.of(quick).percent, BattleResult.of(watched).percent, "ten sam procent zniszczeń")
	assert_true(quick.take_fx().is_empty(), "bez zaległych efektów do pokazania")
	view.free()
	return true


## Skończonej bitwy nie da się pominąć drugi raz: finish_now niczego nie zmienia.
func test_finish_now_on_finished_battle_is_noop() -> bool:
	var view := BattleView.new()
	view.battle = _battle()
	view.finish_now()
	var tick := view.battle.tick
	view.finish_now()
	assert_eq(view.battle.tick, tick, "tick bez zmian")
	view.free()
	return true


## Pomiń stoi pod tempem tylko wtedy, gdy bitwę można pominąć; bez tego kolumna bitwy jak dotąd.
func test_skip_button_under_speed() -> bool:
	assert_eq(Hud.column_targets(false, true), [T.SPEED] as Array[int], "bez szybkiej bitwy samo tempo")
	assert_eq(Hud.column_targets(false, true, false, false, true), [T.SPEED, T.SKIP] as Array[int], "Pomiń pod tempem")
	assert_eq(Hud.column_targets(false, false, false, false, true), Hud.column_targets(false), "poza bitwą bez Pomiń")
	var b := Hud.content_bounds(VIEW, Rect2())
	var r := Hud.target_rect(T.SKIP, VIEW, b.x, b.y, false, false, false, true, false, false, false, false, false, false, true)
	assert_true(r.has_area(), "przycisk widać")
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku ≥ 12×12")
	assert_eq(Hud.target_at(r.get_center(), VIEW, b.x, b.y, false, false, false, true, false, false, false, false, false, false, true),
			T.SKIP, "dotknięcie trafia w Pomiń")
	assert_eq(Hud.target_rect(T.SKIP, VIEW, b.x, b.y, false, false, false, true), Rect2(), "ukryty bez szybkiej bitwy")
	for label: String in [Hud.skip_label(false), Hud.skip_label(true)]:
		assert_true(PixelFont.text_width(label) <= Hud.BUTTON_SIZE.x - 2, "„%s” mieści się na przycisku" % label)
	assert_eq(Hud.skip_label(true), "%d zł?" % BattleConfig.QUICK_BATTLE_GOLD, "pytanie z kosztem")
	assert_true(Hud.skip_confirm_text().contains("%d zł" % BattleConfig.QUICK_BATTLE_GOLD), "koszt widać przed potwierdzeniem")
	return true


## Pierwsze dotknięcie pyta, drugie pomija; inna akcja odwołuje pytanie; bez złota tylko komunikat.
func test_skip_needs_second_tap() -> bool:
	var hud := Hud.new()
	var log: Array[String] = []
	hud.skip_armed.connect(func() -> void: log.append("armed"))
	hud.skip_pressed.connect(func() -> void: log.append("pressed"))
	hud.skip_denied.connect(func() -> void: log.append("denied"))
	hud.battle = true
	hud.skip_shown = true
	hud._activate(T.SKIP)
	assert_true(hud.skip_confirm, "czeka na drugie dotknięcie")
	hud._activate(T.SKIP)
	assert_eq(log, ["armed", "pressed"] as Array[String], "pytanie, potem pominięcie")
	assert_true(not hud.skip_confirm, "po pominięciu bez pytania")
	log.clear()
	hud._activate(T.SKIP)
	hud._activate(T.SPEED)
	hud._activate(T.SKIP)
	assert_eq(log, ["armed", "armed"] as Array[String], "tempo odwołuje pytanie")
	log.clear()
	hud.skip_confirm = false
	hud.skip_enabled = false
	hud._activate(T.SKIP)
	hud._activate(T.SKIP)
	assert_eq(log, ["denied", "denied"] as Array[String], "bez złota nic nie pomija")
	hud.free()
	return true


## Wynik szybkiej bitwy idzie z `quick: true`, a zwykły bez tego pola (stary kształt żądania).
func test_requests_carry_quick_flag() -> bool:
	var r := BattleResult.new()
	var alive: Array[int] = [3]
	var plain := AttackFinish.request("a", r, 1, alive)
	assert_true(not plain.has("quick"), "zwykły wynik bez flagi")
	assert_eq(AttackFinish.request("a", r, 1, alive, true).get("quick"), true, "szybki atak z flagą")
	assert_eq(WaveReport.finish_request("w", true), {"wave_id": "w", "won": true}, "zwykła fala bez flagi")
	assert_eq(WaveReport.finish_request("w", true, true), {"wave_id": "w", "won": true, "quick": true}, "szybka fala")
	var pve := PveReport.new()
	pve.begin(0, [[U.ARCHER, 3]])
	pve.on_started({"id": "x", "bot_idx": 0}, "")
	assert_eq(pve.finish(r, alive, true).get("quick"), true, "szybka wyprawa z flagą")
	return true


## Szybka fala czeka z wynikiem do 5,5 s po przyjęciu startu (serwer: wave_too_fast); przegrana, zwykły wynik
## i nieznany start idą od razu.
func test_quick_wave_waits_for_server_minimum() -> bool:
	var m: GDScript = load(MAIN)
	var won := {"wave_id": "w", "won": true, "quick": true}
	assert_eq(m.quick_wave_wait_ms(won, 1000, 2000), 4500, "czeka do 5,5 s po starcie")
	assert_eq(m.quick_wave_wait_ms(won, 1000, 7000), 0, "po 5,5 s od razu")
	assert_eq(m.quick_wave_wait_ms({"wave_id": "w", "won": false, "quick": true}, 1000, 2000), 0, "przegrana od razu")
	assert_eq(m.quick_wave_wait_ms({"wave_id": "w", "won": true}, 1000, 2000), 0, "zwykła fala od razu")
	assert_eq(m.quick_wave_wait_ms(won, -1, 2000), 0, "nieznany start: bez czekania")
	return true


## Pomiń tylko w bitwie przez serwer, poza powtórką i samouczkiem, i tylko w trwającej bitwie.
func test_quick_only_online_outside_tutorial_and_replay() -> bool:
	var m: GDScript = load(MAIN)
	assert_true(m.can_quick(true, false, false, true), "bitwa przez serwer")
	assert_true(not m.can_quick(false, false, false, true), "bez serwera nie")
	assert_true(not m.can_quick(true, true, false, true), "w powtórce nie")
	assert_true(not m.can_quick(true, false, true, true), "w samouczku nie")
	assert_true(not m.can_quick(true, false, false, false), "po końcu bitwy nie")
	return true


## Portret generała strony gracza w bitwie (#597): pod Tempem, Pomiń schodzi pod portret, nic na siebie nie
## nachodzi, portret nie łapie dotyku, a bez generała kolumna zostaje jak dotąd.
func test_general_portrait_under_speed() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var tempo := Hud.target_rect(T.SPEED, VIEW, b.x, b.y, false, false, false, true, false, false, false, false, false,
			false, true, false, false, true)
	var portrait := Hud.battle_portrait_rect(b.y)
	var skip := Hud.target_rect(T.SKIP, VIEW, b.x, b.y, false, false, false, true, false, false, false, false, false,
			false, true, false, false, true)
	assert_eq(portrait.size, GeneralCard.MEDAL, "medalion generała")
	assert_true(portrait.position.y >= tempo.end.y, "portret pod Tempem")
	assert_eq(portrait.end.x, b.y, "przy prawej krawędzi treści")
	assert_true(not portrait.intersects(tempo) and not portrait.intersects(skip), "portret nie nachodzi na przyciski")
	assert_true(skip.position.y >= portrait.end.y, "Pomiń pod portretem")
	assert_true(skip.end.y < VIEW.y - Hud.BAR_H, "Pomiń nad dolnym paskiem")
	assert_eq(Hud.target_at(skip.get_center(), VIEW, b.x, b.y, false, false, false, true, false, false, false, false, false,
			false, true, false, false, true), T.SKIP, "dotknięcie trafia w Pomiń pod portretem")
	assert_eq(Hud.target_at(portrait.get_center(), VIEW, b.x, b.y, false, false, false, true, false, false, false, false,
			false, false, true, false, false, true), T.NONE, "portret bez dotyku")
	assert_eq(Hud.target_rect(T.SKIP, VIEW, b.x, b.y, false, false, false, true, false, false, false, false, false, false,
			true), Hud.mode_column_rect(b.y, 1), "bez generała Pomiń jak dotąd")
	var hud := Hud.new()
	hud.battle = true
	assert_true(not hud.shows_battle_portrait(), "bez generała bez portretu")
	hud.battle_general = Generals.Kind.CHIEF
	assert_true(hud.shows_battle_portrait(), "z generałem portret")
	hud.battle = false
	assert_true(not hud.shows_battle_portrait(), "poza bitwą bez portretu")
	hud.free()
	return true


## Generał strony gracza z bitwy (#597): atakujący albo obrońca, a strona bez generała daje -1.
func test_general_kind_of_battle_side() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), BuildingTypes.Kind.MANOR, 3)
	var b := Battle.create_squads(grid, objective, [[UnitTypes.Unit.AXE_WARRIOR, 2]], [], Vector2i(32, 60), 1)
	assert_eq(Hud.general_kind_of(b, Battle.Side.ATTACKER), -1, "bez generała")
	var g := Generals.General.new()
	g.kind = Generals.Kind.HUNTSMAN
	b.set_general(Battle.Side.ATTACKER, g)
	assert_eq(Hud.general_kind_of(b, Battle.Side.ATTACKER), Generals.Kind.HUNTSMAN, "generał ataku")
	assert_eq(Hud.general_kind_of(b, Battle.Side.DEFENDER), -1, "obrońca bez komendanta")
	assert_eq(Hud.general_kind_of(null, Battle.Side.ATTACKER), -1, "bez bitwy")
	return true
