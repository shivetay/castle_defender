extends TestCase
## Wynik ataku (#99): procent zniszczeń bez odcinków muru, 3 gwiazdki (brama, połowa zamku, donżon),
## łup ze skarbca zamku-bota, ten sam wynik dla tego samego przebiegu, zamek obrońcy bez strat
## po bitwie i okno wyniku na 320×180.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)


func _battle(army: Array, i: int = 0) -> Battle:
	var bot := BotRoster.generate(i)
	return Battle.create_squads(bot.grid, bot.objective, army, bot.defenders, bot.spawn,
			PixelCanvas.hash2(bot.seed_value, i, 0xa77) & 0x7fffffff)


## Silna armia zdobywa pierwszy zamek: wygrana daje gwiazdkę donżonu; ten sam przebieg, ten sam wynik.
func test_win_and_determinism() -> bool:
	var army := [[U.AXE_WARRIOR, 12], [U.ARCHER, 8]]
	var a := _battle(army)
	a.run()
	var ra := BattleResult.of(a)
	assert_true(ra.won, "silna armia wygrywa")
	assert_true(ra.stars[BattleResult.Star.KEEP], "gwiazdka za donżon")
	assert_true(ra.star_count() >= 1 and ra.percent > 0, "jest wynik")
	var b := _battle(army)
	b.run()
	var rb := BattleResult.of(b)
	assert_eq([rb.percent, rb.stars, rb.won], [ra.percent, ra.stars, ra.won], "ten sam przebieg, ten sam wynik")
	return true


## Przegrana bez szturmu: bez gwiazdki donżonu i bez wygranej.
func test_loss_has_no_keep_star() -> bool:
	var b := _battle([[U.PEASANT, 1]], 10)
	b.run()
	var r := BattleResult.of(b)
	assert_true(not r.won and not r.stars[BattleResult.Star.KEEP], "przegrana bez donżonu")
	return true


## Procent liczy budynki bez murów; gwiazdki: połowa przy 50%, brama przy zburzonej bramie albo
## atakującym na murze.
func test_percent_and_stars_rules() -> bool:
	var b := _battle([[U.AXE_WARRIOR, 1]])
	var buildings: Array[Battle.Structure] = []
	var walls := 0
	var gate: Battle.Structure = null
	for id: int in b.structures:
		var s: Battle.Structure = b.structures[id]
		if BuildingTypes.is_wall(s.kind):
			walls += 1
		else:
			buildings.append(s)
		if s.kind == K.GATE:
			gate = s
	assert_true(walls > 0 and gate != null, "zamek ma mury i bramę")
	var r := BattleResult.of(b)
	assert_eq(r.total, buildings.size(), "procent bez odcinków muru")
	assert_eq([r.percent, r.star_count()], [0, 0], "przed bitwą nic")
	for id: int in b.structures:
		if BuildingTypes.is_wall(b.structures[id].kind):
			b.structures[id].hp = 0
	assert_eq(BattleResult.of(b).percent, 0, "zburzone mury nie liczą się do procentu")
	var half := (buildings.size() + 1) / 2
	for k in half:
		buildings[k].hp = 0
	r = BattleResult.of(b)
	assert_eq(r.percent, half * 100 / buildings.size(), "procent zburzonych budynków")
	assert_true(r.stars[BattleResult.Star.HALF], "połowa zamku")
	gate.hp = gate.max_hp
	for f in b.fighters:
		f.climbed = false
	assert_true(not BattleResult.of(b).stars[BattleResult.Star.GATE], "brama cała: bez gwiazdki")
	gate.hp = 0
	assert_true(BattleResult.of(b).stars[BattleResult.Star.GATE], "zburzona brama")
	gate.hp = gate.max_hp
	b.fighters[0].climbed = true
	assert_true(BattleResult.of(b).stars[BattleResult.Star.GATE], "atakujący na murze")
	return true


## Łup tylko po wygranej: połowę skarbca chroni magazyn, z reszty 20% przy 100% zniszczeń; ponowny
## atak daje połowę; magazyn gracza przyjmuje tylko do pojemności.
func test_loot() -> bool:
	var r := BattleResult.new()
	r.won = true
	r.percent = 100
	r.compute_loot(0, false)
	assert_eq(r.loot, [100, 100, 100, 2] as Array[int], "zamek 1, 100%")
	r.compute_loot(0, true)
	assert_eq(r.loot, [50, 50, 50, 1] as Array[int], "ponowny atak: połowa")
	r.percent = 50
	r.compute_loot(19, false)
	var s := BattleResult.stash(19)
	assert_eq(r.loot[0], s[0] / 2 * 20 / 100 * 50 / 100, "zamek 20, 50%")
	assert_true(BattleResult.stash(19)[0] > BattleResult.stash(0)[0], "bogatsze dalsze zamki")
	# wygrana przy małych zniszczeniach liczy się jak 50%, a przy większych jak faktyczny procent
	r.percent = 16
	r.won = true
	assert_eq(r.loot_percent(), BattleResult.WIN_LOOT_PERCENT, "szybka wygrana: jak 50%")
	r.compute_loot(0, false)
	assert_eq(r.loot[0], 50, "zamek 1: 50 drewna")
	r.percent = 80
	assert_eq(r.loot_percent(), 80, "większe zniszczenia: faktyczny procent")
	r.won = false
	r.percent = 90
	r.compute_loot(5, false)
	assert_eq(r.loot, [0, 0, 0, 0] as Array[int], "przegrana: bez łupu, nawet przy dużych zniszczeniach")
	var e := Economy.new(0)
	e.amounts[0] = e.capacity(0) - 10
	r.loot = [100, 0, 0, 0] as Array[int]
	assert_eq(r.apply_loot(e)[0], 10, "pełny magazyn przyjmuje tylko resztę")
	return true


## Odbudowa: bitwa działa na kopii, więc siatka zamku obrońcy po bitwie jest taka jak przed nią.
func test_defender_castle_is_intact_after_battle() -> bool:
	var bot := BotRoster.generate(3)
	var before := bot.grid.save_data()
	var b := Battle.create_squads(bot.grid, bot.objective, [[U.AXE_WARRIOR, 12], [U.ARCHER, 8]], bot.defenders,
			bot.spawn, 7)
	b.run()
	assert_true(b.winner != Battle.Winner.NONE, "bitwa się skończyła")
	# nawet całkiem zburzony zamek w bitwie nie zmienia siatki zamku
	for id: int in b.structures:
		b.structures[id].hp = 0
	assert_eq(BattleResult.of(b).percent, 100, "w bitwie wszystko padło")
	assert_eq(bot.grid.save_data(), before, "zamek po bitwie w pełnym stanie")
	return true


## Okno wyniku mieści się na 320×180, a wiersze mieszczą się w oknie (#673: pasek, kafelki celów, wiersze).
func test_panel_layout() -> bool:
	var p := ResultPanel.panel_rect(VIEW)
	assert_true(p.position.x >= Hud.CORNER_INSET and p.end.x <= VIEW.x - Hud.CORNER_INSET, "okno w poziomie")
	assert_true(p.position.y - PixelUi.RIBBON_RISE >= 0 and p.end.y <= VIEW.y, "okno ze wstęgą w pionie")
	var c := ResultPanel.close_rect(VIEW)
	assert_true(p.encloses(c) and c.size.x >= 12 and c.size.y >= 12, "Dalej w oknie, cel ≥ 12×12")
	var r := BattleResult.new()
	r.percent = 100
	r.stars = [true, true, true]
	r.won = true
	var got: Array[int] = [9999, 9999, 9999, 999]
	var lines := ResultPanel.lines(r, got, 99, "Odblokowany: 20. %s" % BotRoster.NAMES[19], false,
			"Atak ze zwiadem (100%)", 99, 999, 999)
	assert_eq(lines.size(), ResultPanel.MAX_LINES, "najdłuższy raport: zwiad, łup, polegli, straty bitwy, odblokowanie")
	var bottom := p.position.y + ResultPanel.LINES_Y + lines.size() * ResultPanel.LINE_STEP
	assert_true(bottom <= c.position.y, "wiersze nad przyciskiem (%d)" % int(bottom))
	for line: Array in lines:
		assert_true(ResultPanel.line_width(line) <= ResultPanel.TEXT_W, "„%s” mieści się" % ResultPanel.line_text(line))
	return true


## Pasek zniszczeń i 3 kafelki celów stoją między wstęgą a listwą, w oknie i bez nakładania (#673).
func test_panel_bar_and_goals() -> bool:
	var p := ResultPanel.panel_rect(VIEW, 1)
	var bar := ResultPanel.bar_rect(p)
	assert_true(p.encloses(bar), "pasek w oknie")
	assert_true(bar.position.y >= p.position.y + ResultPanel.RESULT_Y + PixelFont.LINE, "pasek pod linią wyniku")
	var r := BattleResult.new()
	r.percent = 100
	assert_true(PixelFont.text_width(ResultPanel.destruction_text(r)) <= bar.size.x - 4, "procent w pasku")
	assert_eq(ResultPanel.bar_fill(bar, 0).size.x, 0.0, "0%: pusty pasek")
	assert_eq(ResultPanel.bar_fill(bar, 100).size.x, bar.size.x - 4, "100%: pełny pasek w ramce")
	assert_true(ResultPanel.bar_fill(bar, 50).size.x < ResultPanel.bar_fill(bar, 51).size.x + 1, "rośnie z procentem")
	var prev := Rect2()
	for i in 3:
		var g := ResultPanel.goal_rect(p, i)
		assert_true(p.encloses(g), "kafelek %d w oknie" % i)
		assert_true(g.position.y >= bar.end.y, "kafelek %d pod paskiem" % i)
		assert_true(g.end.y <= p.position.y + ResultPanel.RULE_Y, "kafelek %d nad listwą" % i)
		assert_true(PixelFont.text_width(BattleResult.STAR_NAMES[i]) <= g.size.x - 4, "nazwa celu %d w kafelku" % i)
		if i > 0:
			assert_true(g.position.x > prev.end.x, "kafelki %d i %d się nie stykają" % [i - 1, i])
		prev = g
	assert_true(ResultPanel.RULE_Y + 2 <= ResultPanel.LINES_Y, "listwa nad wierszami")
	assert_true(not ((ResultPanel as Script).get_script_constant_map() as Dictionary).has("SWORDS"),
			"bez skrzyżowanych mieczy (#580), cele to kafelki")
	return true


## Wiersze raportu: łup zawsze, puste wiersze znikają, polegli i ranni w jednym wierszu, ikona mapy tylko przy
## odblokowanym zamku.
func test_panel_rows() -> bool:
	var r := BattleResult.new()
	var none: Array[int] = [0, 0, 0, 0]
	var short := ResultPanel.lines(r, none, 0, "")
	assert_eq(short.size(), 1, "sam łup")
	assert_eq(ResultPanel.line_text(short[0]), "Łup: brak", "pusty łup")
	var both := ResultPanel.lines(r, none, 4, "", false, "", 2)
	assert_eq(both.size(), 2, "polegli i ranni w jednym wierszu")
	assert_eq(ResultPanel.line_text(both[1]), "Polegli: 4  Ranni wrócili: 2", "dwie części")
	assert_eq(((both[1][1] as Array)[0] as Array)[1], Palette.ACCENT, "polegli na czerwono")
	assert_eq(((both[1][1] as Array)[1] as Array)[1], Palette.VALID, "ranni na zielono")
	var unlock := ResultPanel.lines(r, none, 0, BotPicker.unlock_text(3))
	assert_eq(int(unlock[1][0]), PixelIcons.ACTION_MAP, "odblokowanie z mapą kampanii")
	var note := ResultPanel.lines(r, none, 0, VerifyWait.BOT_PENDING_NOTE)
	assert_eq(int(note[1][0]), -1, "notka kronikarza bez mapy")
	assert_eq(int(ResultPanel.lines(r, none, 0, BotPicker.unlock_text(3), true)[1][0]), -1, "u obrońcy bez mapy")
	r.won = true
	assert_true(ResultPanel.good_for(r, false) and not ResultPanel.good_for(r, true), "wygrana atakującego")
	return true


## Straty z bitwy (#992): BattleResult.of liczy poległych obu stron, okno pokazuje je w jednym wierszu z perspektywy
## gracza (u obrońcy odwrotnie), a bez strat wiersza nie ma.
func test_casualties() -> bool:
	var b := Battle.new()
	for spec: Array in [[Battle.Side.ATTACKER, 0], [Battle.Side.ATTACKER, 0], [Battle.Side.ATTACKER, 5],
			[Battle.Side.DEFENDER, 0], [Battle.Side.DEFENDER, 3]]:
		var f := Battle.Fighter.new()
		f.side = int(spec[0])
		f.hp = int(spec[1])
		b.fighters.append(f)
	var r := BattleResult.of(b)
	assert_eq(r.attackers_killed, 2, "polegli atakujący")
	assert_eq(r.defenders_killed, 1, "polegli obrońcy")
	assert_eq(r.to_server().keys(), ["won", "percent", "stars"], "serwer strat nie dostaje")
	var none: Array[int] = [0, 0, 0, 0]
	var rows := ResultPanel.lines(r, none, 0, "", false, "", 0, 7, 3)
	assert_eq(rows.size(), 2, "łup i straty")
	assert_eq(ResultPanel.line_text(rows[1]), "Zabici wrogowie: 7  Stracone jednostki: 3", "zabici i straceni")
	assert_eq(((rows[1][1] as Array)[0] as Array)[1], Palette.VALID, "zabici na zielono")
	assert_eq(((rows[1][1] as Array)[1] as Array)[1], Palette.ACCENT, "straceni na czerwono")
	assert_eq(ResultPanel.lines(r, none, 0, "", false, "", 0, 0, 0).size(), 1, "bez strat bez wiersza")
	var panel := ResultPanel.new()
	panel.show_result(r, [], 0, "")
	assert_eq([panel.killed, panel.lost], [1, 2], "atakujący: zabici obrońcy, straceni atakujący")
	panel.show_defense(BattleResult.new(), [], "", -1, r)
	assert_eq([panel.killed, panel.lost], [2, 1], "obrońca: zabici atakujący, straceni obrońcy")
	panel.show_defense(BattleResult.new(), [])
	assert_eq([panel.killed, panel.lost], [0, 0], "raport obrony bez powtórki bez strat")
	panel.free()
	return true


## Portret generała strony gracza w oknie wyniku (#597): w lewym górnym rogu treści, obok wyniku i paska, które
## przesuwają się w prawo; nie nachodzi na pasek ani na cele, a bez generała układ zostaje jak dotąd.
func test_result_window_general_portrait() -> bool:
	var view := Vector2(320, 180)
	for count in range(1, ResultPanel.MAX_LINES + 1):
		var p := ResultPanel.panel_rect(view, count)
		var portrait := ResultPanel.portrait_rect(p)
		var bar := ResultPanel.bar_rect(p, true)
		assert_true(p.encloses(portrait), "portret w oknie")
		assert_true(not portrait.intersects(bar), "portret nie nachodzi na pasek")
		assert_true(not portrait.intersects(ResultPanel.result_rect(p, true)), "ani na wynik")
		for i in 3:
			assert_true(not portrait.intersects(ResultPanel.goal_rect(p, i)), "ani na cel %d" % i)
		assert_eq(bar.end.x, ResultPanel.bar_rect(p).end.x, "pasek kończy się tam, gdzie bez generała")
		assert_true(PixelFont.text_width("Zniszczenia: 100%") <= bar.size.x - 4, "napis zniszczeń mieści się")
		assert_eq(ResultPanel.result_rect(p).position.x, p.position.x + ResultPanel.PAD, "bez generała jak dotąd")
	var panel := ResultPanel.new()
	var r := BattleResult.new()
	panel.show_result(r, [], 0, "", "", 0, Generals.Kind.CHIEF)
	assert_eq(panel.general, Generals.Kind.CHIEF, "generał ataku")
	panel.show_result(r, [], 0, "")
	assert_eq(panel.general, -1, "kolejny wynik bez generała")
	panel.show_defense(r, [], "", Generals.Kind.MOUND_BUILDER)
	assert_eq(panel.general, Generals.Kind.MOUND_BUILDER, "komendant w raporcie obrony")
	panel.free()
	return true


## Przyczyna końca bitwy (#1155): wynik niesie ją z symulacji; wygrana to donżon, porażka to polegli, odwrót albo czas.
func test_end_reason_from_battle() -> bool:
	var win := _battle([[U.AXE_WARRIOR, 12], [U.ARCHER, 8]])
	win.run()
	var rw := BattleResult.of(win)
	assert_eq(rw.end_reason, win.end_reason, "wygrana: przyczyna z bitwy")
	assert_true(rw.end_reason in [Battle.EndReason.DESTROYED, Battle.EndReason.CAPTURED], "wygrana przez donżon")
	var loss := _battle([[U.PEASANT, 1]], 10)
	loss.run()
	var rl := BattleResult.of(loss)
	assert_eq(rl.end_reason, loss.end_reason, "porażka: przyczyna z bitwy")
	assert_true(rl.end_reason in [Battle.EndReason.ATTACKERS_DEAD, Battle.EndReason.ATTACKERS_ROUTED,
			Battle.EndReason.TIME_LIMIT], "porażka: polegli, odwrót albo czas")
	assert_eq(BattleResult.new().end_reason, Battle.EndReason.NONE, "wynik spoza bitwy (serwer) bez przyczyny")
	return true


## Wóz przeżył, a walczący polegli (review #1159): bitwa kończy się jako odwrót (wóz nie walczy), ale nikt nie
## uciekał, więc okno wyniku mówi „wszyscy polegli”. Bez wozu ta sama armia też ginie cała.
func test_end_reason_wagon_survivor() -> bool:
	var b := _battle([[U.PEASANT, 2], [U.WAGON, 1]], 10)
	b.run()
	assert_eq(b.end_reason, Battle.EndReason.ATTACKERS_ROUTED, "symulacja: bez walczących to odwrót")
	assert_eq(BattleResult.of(b).end_reason, Battle.EndReason.ATTACKERS_DEAD, "okno: walczący polegli, został wóz")
	var plain := _battle([[U.PEASANT, 2]], 10)
	plain.run()
	assert_eq(BattleResult.of(plain).end_reason, Battle.EndReason.ATTACKERS_DEAD, "bez wozu: wszyscy polegli")
	return true


## Linia wyniku z przyczyną (#1155), z perspektywy atakującego i obrońcy; bez przyczyny sam wynik.
func test_result_line_with_reason() -> bool:
	var r := BattleResult.new()
	var e := Battle.EndReason
	var cases := [
		[false, e.ATTACKERS_ROUTED, false, "Porażka · wojsko w odwrocie (morale)"],
		[false, e.TIME_LIMIT, false, "Porażka · koniec czasu (3:00)"],
		[false, e.ATTACKERS_DEAD, false, "Porażka · wszyscy polegli"],
		[true, e.DESTROYED, false, "Zwycięstwo · donżon zburzony"],
		[true, e.CAPTURED, false, "Zwycięstwo · donżon zdobyty"],
		[false, e.ATTACKERS_ROUTED, true, "Zwycięstwo · wróg w odwrocie"],
		[false, e.TIME_LIMIT, true, "Zwycięstwo · wróg nie zdążył (3:00)"],
		[false, e.ATTACKERS_DEAD, true, "Zwycięstwo · wróg wybity"],
		[true, e.DESTROYED, true, "Porażka · donżon zburzony"],
		[true, e.CAPTURED, true, "Porażka · donżon zdobyty"],
		[false, e.NONE, false, "Porażka"],
		[true, e.NONE, true, "Porażka"],
	]
	var p := ResultPanel.panel_rect(VIEW)
	var room := ResultPanel.result_rect(p, true).size.x
	for c: Array in cases:
		r.won = c[0]
		var text := ResultPanel.result_text(r, int(c[1]), bool(c[2]))
		assert_eq(text, c[3] as String, "linia wyniku")
		assert_true(PixelFont.text_width(text) <= room, "mieści się obok generała: %s" % text)
	Lang.load_translations()
	Lang.locale = "en"
	for c: Array in cases:
		r.won = c[0]
		var en := ResultPanel.result_text(r, int(c[1]), bool(c[2]))
		assert_true(PixelFont.text_width(en) <= room, "EN mieści się obok generała: %s" % en)
	r.won = false
	assert_eq(ResultPanel.result_text(r, Battle.EndReason.TIME_LIMIT, false), "Defeat · time ran out (3:00)", "EN z czasem")
	Lang.locale = "pl"
	return true


## Okno wyniku bierze przyczynę z wyniku ataku, a raport obrony z powtórki, tylko gdy zgadza się z serwerem (#1155).
func test_panel_reason() -> bool:
	var panel := ResultPanel.new()
	var r := BattleResult.new()
	r.end_reason = Battle.EndReason.TIME_LIMIT
	panel.show_result(r, [], 0, "")
	assert_eq(panel.reason, Battle.EndReason.TIME_LIMIT, "atak: przyczyna z wyniku")
	var server := BattleResult.new()
	panel.show_defense(server, [], "", -1, r)
	assert_eq(panel.reason, Battle.EndReason.TIME_LIMIT, "obrona: przyczyna z powtórki")
	panel.show_defense(server, [], "Kronikarz: inny przebieg", -1, r)
	assert_eq(panel.reason, Battle.EndReason.NONE, "powtórka niezgodna: bez przyczyny")
	panel.show_defense(server, [])
	assert_eq(panel.reason, Battle.EndReason.NONE, "bez powtórki: bez przyczyny")
	panel.free()
	return true
