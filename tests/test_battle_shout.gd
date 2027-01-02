extends TestCase
## Okrzyki generała w ataku (BattleShout): start, przejście na donżon w KEEP_FIRST_S i odwrót, każdy raz na bitwę.

const U := UnitTypes.Unit
const M := BattleShout.Moment
const SHOW := BattleShout.SHOW_MS


func _shown(second: int, retreating: bool = false, capturing: bool = false) -> BattleView.Shown:
	var s := BattleView.Shown.new()
	s.tick = second * BattleConfig.TICK_HZ
	s.retreating = retreating
	s.capturing = capturing
	return s


func test_start_shout_lasts_show_ms() -> bool:
	var shout := BattleShout.new()
	assert_eq(shout.update(_shown(0), 5000), M.START, "na starcie")
	assert_eq(shout.update(_shown(2), 5000 + SHOW - 1), M.START, "jeszcze widać")
	assert_eq(shout.update(_shown(3), 5000 + SHOW), M.NONE, "po SHOW_MS znika")
	assert_eq(shout.update(_shown(50), 60000), M.NONE, "nie wraca")
	return true


func test_keep_shout_when_troops_turn_to_the_keep() -> bool:
	var shout := BattleShout.new()
	shout.update(_shown(0), 0)
	assert_eq(shout.update(_shown(BattleConfig.KEEP_FIRST_S - 1), 50000), M.NONE, "sekundę wcześniej cisza")
	assert_eq(shout.update(_shown(BattleConfig.KEEP_FIRST_S), 51000), M.KEEP, "w tej samej chwili co symulacja")
	assert_eq(shout.update(_shown(BattleConfig.KEEP_FIRST_S + 5), 51000 + SHOW), M.NONE, "raz na bitwę")
	return true


func test_retreat_shout_near_the_time_limit() -> bool:
	var last := BattleConfig.TIME_LIMIT_S - BattleShout.LAST_S
	var shout := BattleShout.new()
	shout.update(_shown(0), 0)
	shout.update(_shown(BattleConfig.KEEP_FIRST_S), 10000)
	assert_eq(shout.update(_shown(last - 1), 50000), M.NONE, "przed końcówką cisza")
	assert_eq(shout.update(_shown(last, false, true), 50000), M.NONE, "przy zdobywaniu donżonu bez odwrotu")
	assert_eq(shout.update(_shown(last + 1), 51000), M.RETREAT, "zdobywanie przerwane: odwrót")
	assert_eq(shout.update(_shown(last + 5), 51000 + SHOW), M.NONE, "raz na bitwę")
	return true


## Odwrót przerywa wcześniejszy okrzyk, a po nim „na donżon” już nie pada.
func test_rout_shouts_retreat_and_silences_the_rest() -> bool:
	var shout := BattleShout.new()
	shout.update(_shown(0), 0)
	assert_eq(shout.update(_shown(1, true), 1000), M.RETREAT, "od razu, zamiast okrzyku na start")
	assert_eq(shout.update(_shown(BattleConfig.KEEP_FIRST_S), 90000), M.NONE, "po odwrocie nie ma szturmu na donżon")
	return true


func test_no_shout_after_the_end() -> bool:
	var s := _shown(0)
	s.winner = Battle.Winner.ATTACKER
	assert_eq(BattleShout.new().update(s, 0), M.NONE, "po końcu bitwy cisza")
	return true


## Odwrót w widoku: większość oddziałów na polu wycofana, a żadna rezerwa nie czeka.
func test_snapshot_knows_mass_rout() -> bool:
	var bot := BotRoster.generate(0)
	var b := Battle.create_squads(bot.grid, bot.objective, [[U.PEASANT, 3], [U.PEASANT, 3], [U.PEASANT, 3]], bot.defenders,
			bot.spawn, 7)
	assert_true(not (BattleView.snapshot(b).retreating), "na starcie nikt się nie wycofuje")
	b.morale[Battle._squad_key(Battle.Side.ATTACKER, 1)] = 0
	assert_true(not (BattleView.snapshot(b).retreating), "1 z 3 to nie większość")
	b.morale[Battle._squad_key(Battle.Side.ATTACKER, 2)] = 0
	assert_true(BattleView.snapshot(b).retreating, "2 z 3")
	b._waiting[3] = []
	assert_true(not (BattleView.snapshot(b).retreating), "rezerwa jeszcze wejdzie")
	b._waiting.erase(3)
	assert_true(not (BattleView.snapshot(b).capturing), "nikt nie zdobywa")
	b.capture_ticks = 1
	assert_true(BattleView.snapshot(b).capturing, "trwa zdobywanie")
	return true


## Ten sam generał woła zawsze tak samo, a oba warianty są w użyciu i mają tłumaczenie.
func test_texts_are_fixed_per_general_and_translated() -> bool:
	assert_eq(BattleShout.text(M.NONE, 0), "", "cisza")
	assert_eq(BattleShout.text(M.START, -1), "", "bez generała")
	for moment: int in [M.START, M.KEEP, M.RETREAT]:
		var used := {}
		for kind in Generals.count():
			used[BattleShout.text(moment, kind)] = true
			assert_eq(BattleShout.text(moment, kind), BattleShout.text(moment, kind), "stały tekst")
		assert_eq(used.size(), 2, "dwa warianty")
		for line: String in used:
			assert_true(Lang.has_en(line), "EN: %s" % line)
	return true


## Dymek pod medalionem: na ekranie, bez nachodzenia na medalion, rząd oddziałów i Tempo, po polsku i po angielsku.
func test_bubble_fits_and_covers_nothing() -> bool:
	var bounds := Hud.content_bounds(Vector2(320, 180), Rect2())
	var medal := Hud.battle_portrait_rect(bounds.x)
	Lang.load_translations()
	for count: int in [1, 8, 18, 27]:
		var squads: Array[Vector3i] = []
		for i in count:
			squads.append(Vector3i(U.PEASANT, 10, Battle.SquadState.RESERVE))
		var chips := Hud.squad_rects(bounds.x, bounds.y, true, squads)
		for locale: String in ["pl", "en"]:
			Lang.locale = locale
			for moment: int in [M.START, M.KEEP, M.RETREAT]:
				for kind: int in [0, 1]:
					var line := BattleShout.text(moment, kind)
					var r := Hud.shout_rect(medal, chips, line)
					assert_true(r.position.x >= bounds.x and r.end.x <= bounds.y and r.end.y <= 180 - Hud.BAR_H, "na ekranie: %s" % line)
					assert_true(r.size.x >= PixelFont.text_width(line) + 4, "tekst się mieści: %s" % line)
					var whole := r.grow_side(SIDE_TOP, PixelUi.BUBBLE_TAIL)
					assert_true(not (whole.intersects(medal)), "medalion odsłonięty")
					assert_true(not (whole.intersects(Hud.mode_column_rect(bounds.y, 0))), "Tempo odsłonięte")
					for chip in chips:
						assert_true(not (whole.intersects(chip)), "oddziały odsłonięte")
	Lang.locale = "pl"
	return true
