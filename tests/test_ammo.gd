extends TestCase
## Amunicja obrońcy w bitwie (#504): bez strzał w zbrojowni wieże, donżon i łucznicy obrońcy strzelają
## o połowę wolniej, a bez bełtów Kusznicy. Liczy się stan zbrojowni na starcie (kopia zamku), bitwa
## towaru nie zużywa. Atakujący i zamki-boty strzelają w pełnym tempie. Ten sam seed daje ten sam przebieg.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const SPAWN := Vector2i(32, 60)
const PC := preload("res://tests/test_player_castle.gd")


func _battle() -> Battle:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	return Battle.create(grid, objective, {}, {}, SPAWN, 1)


func _fighter(b: Battle, side: int, unit: int) -> Battle.Fighter:
	var f := Battle.Fighter.new()
	f.side = side
	f.unit = unit
	f.hp = UnitTypes.hp(unit)
	b.fighters.append(f)
	return f


func _goods(arrows: int, bolts: int) -> Goods:
	var g := Goods.new()
	g.amounts[G.ARROW] = arrows
	g.amounts[G.BOLT] = bolts
	return g


func test_goods_fire_rates() -> bool:
	assert_eq(_goods(0, 0).bolt_fire_rate_percent(), GoodsConfig.NO_ARROWS_FIRE_PERCENT, "bez bełtów −50%")
	assert_eq(_goods(0, 1).bolt_fire_rate_percent(), 100, "z bełtami pełne tempo")
	assert_eq(_goods(0, 1).fire_rate_percent(), GoodsConfig.NO_ARROWS_FIRE_PERCENT, "bełty to nie strzały")
	assert_eq(_goods(1, 0).fire_rate_percent(), 100, "jedna strzała wystarcza")
	return true


## set_ammo czyta zbrojownię, a null (zamek-bot) zostawia pełne tempo.
func test_set_ammo_from_goods() -> bool:
	var b := _battle()
	assert_eq(b.arrow_fire_percent, 100, "domyślnie strzały")
	assert_eq(b.bolt_fire_percent, 100, "domyślnie bełty")
	b.set_ammo(_goods(0, 0))
	assert_eq(b.arrow_fire_percent, GoodsConfig.NO_ARROWS_FIRE_PERCENT, "pusta zbrojownia: strzały")
	assert_eq(b.bolt_fire_percent, GoodsConfig.NO_ARROWS_FIRE_PERCENT, "pusta zbrojownia: bełty")
	b.set_ammo(_goods(5, 0))
	assert_eq(b.arrow_fire_percent, 100, "strzały są")
	assert_eq(b.bolt_fire_percent, GoodsConfig.NO_ARROWS_FIRE_PERCENT, "bełtów brak")
	b.set_ammo(null)
	assert_eq(b.arrow_fire_percent, 100, "bot: pełne tempo strzał")
	assert_eq(b.bolt_fire_percent, 100, "bot: pełne tempo bełtów")
	return true


## Kara wydłuża przeładowanie tylko strzelcom obrońcy na danej amunicji; Kusznik bez bełtów co 4 s.
func test_reload_of_defender_ranged() -> bool:
	var b := _battle()
	var cd := BattleConfig.ATTACK_COOLDOWN_TICKS
	var archer := _fighter(b, Battle.Side.DEFENDER, U.ARCHER)
	var reflex := _fighter(b, Battle.Side.DEFENDER, U.REFLEX_ARCHER)
	var xbow := _fighter(b, Battle.Side.DEFENDER, U.CROSSBOWMAN)
	var javelin := _fighter(b, Battle.Side.DEFENDER, U.JAVELINEER)
	var axe := _fighter(b, Battle.Side.DEFENDER, U.AXE_WARRIOR)
	var enemy_archer := _fighter(b, Battle.Side.ATTACKER, U.ARCHER)
	var enemy_xbow := _fighter(b, Battle.Side.ATTACKER, U.CROSSBOWMAN)
	assert_eq(b.reload_of(archer), cd, "pełna zbrojownia: łucznik co 1 s")
	assert_eq(b.reload_of(xbow), 2 * cd, "pełna zbrojownia: kusznik co 2 s")
	b.set_ammo(_goods(0, 0))
	assert_eq(b.reload_of(archer), 2 * cd, "bez strzał łucznik co 2 s")
	assert_eq(b.reload_of(reflex), 2 * cd, "bez strzał strzelec refleksyjny co 2 s")
	assert_eq(b.reload_of(xbow), 4 * cd, "bez bełtów kusznik co 4 s")
	assert_eq(b.reload_of(javelin), cd, "oszczepnik bez kary")
	assert_eq(b.reload_of(axe), cd, "piechota bez kary")
	assert_eq(b.reload_of(enemy_archer), cd, "atakujący łucznik bez kary")
	assert_eq(b.reload_of(enemy_xbow), 2 * cd, "atakujący kusznik bez kary")
	b.set_ammo(_goods(10, 0))
	assert_eq(b.reload_of(archer), cd, "strzały są: łucznik normalnie")
	assert_eq(b.reload_of(xbow), 4 * cd, "bełtów brak: kusznik wolniej")
	b.set_ammo(_goods(0, 10))
	assert_eq(b.reload_of(archer), 2 * cd, "strzał brak: łucznik wolniej")
	assert_eq(b.reload_of(xbow), 2 * cd, "bełty są: kusznik normalnie")
	return true


## W prawdziwej bitwie łucznicy obrońcy bez strzał zadają mniej obrażeń w tym samym czasie.
func test_battle_without_arrows_hurts_less() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var dealt: Array[int] = []
	for g: Goods in [_goods(50, 50), _goods(0, 0)]:
		var b := Battle.create(grid, objective, {U.SHIELDBEARER: 8}, {U.ARCHER: 6}, SPAWN, 9)
		b.set_ammo(g)
		b.run(1800)
		var lost := 0
		for f in b.fighters:
			if f.side == Battle.Side.ATTACKER:
				lost += UnitTypes.hp(f.unit) - maxi(0, f.hp)
		dealt.append(lost)
	assert_true(dealt[0] > dealt[1], "ze strzałami więcej obrażeń (%s)" % str(dealt))
	return true


## Bitwa na zamku gracza bierze amunicję z kopii zamku obrońcy (launch_attack / attack_replay).
func test_player_castle_uses_defender_goods() -> bool:
	var pc := PlayerCastle.from_start(PC._start(), PC.ARMY, 0)
	var launch := PC._launch()
	var castle := launch["castle"] as Dictionary
	castle["goods"] = {"amounts": [] as Array}
	assert_true(pc.apply_launch(launch), "kopia bez towarów")
	var empty := pc.create_battle()
	assert_eq(empty.arrow_fire_percent, GoodsConfig.NO_ARROWS_FIRE_PERCENT, "bez strzał w kopii")
	assert_eq(empty.bolt_fire_percent, GoodsConfig.NO_ARROWS_FIRE_PERCENT, "bez bełtów w kopii")
	var amounts: Array = []
	amounts.resize(GoodsConfig.Good.size())
	amounts.fill(0)
	amounts[G.ARROW] = 30
	amounts[G.BOLT] = 20
	var pc2 := PlayerCastle.from_start(PC._start(), PC.ARMY, 0)
	var launch2 := PC._launch()
	(launch2["castle"] as Dictionary)["goods"] = {"amounts": amounts}
	assert_true(pc2.apply_launch(launch2), "kopia ze strzałami")
	var full := pc2.create_battle()
	assert_eq(full.arrow_fire_percent, 100, "strzały z kopii")
	assert_eq(full.bolt_fire_percent, 100, "bełty z kopii")
	return true


## Ta sama zbrojownia i ten sam seed: identyczny przebieg; bitwa nie zmienia zbrojowni.
func test_deterministic_and_no_consumption() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var objective := grid.place(grid.manor_spot(64), K.MANOR, 3)
	var g := _goods(0, 3)
	var sums: Array[int] = []
	for i in 3:
		var b := Battle.create(grid, objective, {U.AXE_WARRIOR: 6}, {U.ARCHER: 3, U.CROSSBOWMAN: 3}, SPAWN, 21)
		b.set_ammo(g)
		b.run()
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam przebieg 1")
	assert_eq(sums[0], sums[2], "ten sam przebieg 2")
	assert_eq(g.amounts[G.BOLT], 3, "bełty nie zużyte")
	assert_eq(g.amounts[G.ARROW], 0, "strzały bez zmian")
	return true


## Ostrzeżenie w zbrojowni: strzały zawsze, bełty od epoki III; mieści się w szerokości szczegółów.
func test_armory_warning() -> bool:
	assert_eq(RecruitPanel.ammo_warning(_goods(5, 5), true), "", "zapas jest: bez ostrzeżenia")
	assert_eq(RecruitPanel.ammo_warning(_goods(0, 5), true), RecruitPanel.NO_ARROWS_WARNING, "brak strzał")
	assert_eq(RecruitPanel.ammo_warning(_goods(5, 0), true), RecruitPanel.NO_BOLTS_WARNING, "brak bełtów")
	assert_eq(RecruitPanel.ammo_warning(_goods(5, 0), false), "", "przed epoką III bełty się nie liczą")
	assert_eq(RecruitPanel.ammo_warning(_goods(0, 0), true), RecruitPanel.NO_AMMO_WARNING, "brak obu")
	assert_eq(RecruitPanel.ammo_warning(null, true), "", "bez zbrojowni")
	for text: String in [RecruitPanel.NO_ARROWS_WARNING, RecruitPanel.NO_BOLTS_WARNING, RecruitPanel.NO_AMMO_WARNING]:
		assert_true(PixelFont.text_width(text) <= 200, "„%s” w 200 px" % text)
	var lines := RecruitPanel.stock_lines(_goods(0, 4), 200, RecruitPanel.DETAIL_LINES - 1, true)
	assert_eq(lines[0][0], RecruitPanel.NO_ARROWS_WARNING, "ostrzeżenie na górze")
	assert_true(lines.size() <= RecruitPanel.DETAIL_LINES - 1, "mieści się w szczegółach")
	return true
