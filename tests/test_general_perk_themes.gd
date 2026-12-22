extends TestCase
## Perki generałów według tematu i epoki (#1184, ADR 0178): lista rodzaju, płatna zmiana, perk spoza tematu znika,
## efekt każdego nowego perka w bitwie i determinizm.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const G := Generals.Kind
const P := Generals.Perk
const RES := Generals.Result
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)


func _general(kind: int, perk: int) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	g.level = Generals.PERK_LEVEL
	g.perk = perk
	return g


func _first(b: Battle, side: int, unit: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side and f.unit == unit:
			return f
	return null


## Donżon z bramą.
func _castle() -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var keep := grid.place(grid.keep_spot(64), K.KEEP, 1)
	var ring := grid.buildings[keep].grow(4)
	var gate := grid.place(Rect2i(ring.position.x + 4, ring.end.y - 1, 3, 1), K.GATE, 1)
	return {"grid": grid, "keep": keep, "gate": gate}


func _battle(castle: Dictionary, side: int = -1, general: Generals.General = null) -> Battle:
	var b := Battle.create_squads(castle["grid"], castle["keep"], [[U.AXE_WARRIOR, 4], [U.ARCHER, 3], [U.TREBUCHET, 1]],
			[[U.ARCHER, 3], [U.AXE_WARRIOR, 2], [U.BALLISTA, 1]], SPAWN, 7)
	if general != null:
		b.set_general(side, general)
	return b


func test_themes_cover_every_age() -> bool:
	assert_eq(Generals.KIND_THEME.size(), Generals.count(), "temat każdego rodzaju")
	assert_eq(Generals.THEME_PERKS.size(), Generals.THEME_NAMES.size(), "nazwa każdego tematu")
	assert_eq(Generals.PERK_DESC.size(), Generals.PERK_NAMES.size(), "opis każdego perka")
	var used := {}
	for perks: Array in Generals.THEME_PERKS:
		assert_eq(perks.map(func(p: int) -> int: return Generals.PERK_AGE[p]), [0, 1, 2, 3, 4], "po jednym na epokę I–V")
		for p: int in perks:
			used[p] = true
	assert_eq(used.size(), Generals.PERK_NAMES.size(), "każdy perk w jakimś temacie")
	for k in Generals.count():
		for age in 4:
			assert_eq(Generals.perks_for(k, age).size(), age + 1, "rodzaj %d w epoce %d" % [k, age])
	assert_eq(Generals.perks_for(G.MOUND_BUILDER, 5).size(), 5, "epoka VI jeszcze nic nie dokłada")
	return true


func test_first_perk_free_change_paid() -> bool:
	var gs := Generals.new()
	gs.roster.append(_general(G.CHIEF, P.NONE))
	var e := Economy.new(0)
	var gold := EconomyConfig.Res.GOLD
	e.amounts[gold] = Generals.PERK_CHANGE_GOLD + 10
	assert_eq(gs.choose_perk(G.CHIEF, P.FAST_MARCH, 3, e), RES.WRONG_THEME, "perk innego tematu")
	assert_true(not gs.can_change_perk(G.CHIEF, 1), "bez perka nie ma czego zmieniać")
	assert_eq(gs.choose_perk(G.CHIEF, P.HARDENED, 0, e), RES.OK, "pierwszy wybór")
	assert_eq(e.amounts[gold], Generals.PERK_CHANGE_GOLD + 10, "za darmo")
	assert_true(not gs.save_data().has("perk_changes"), "bez płatnych zmian bez klucza")
	assert_true(not gs.can_change_perk(G.CHIEF, 0), "w epoce I tylko jeden perk")
	assert_true(gs.can_change_perk(G.CHIEF, 1), "w epoce II jest na co zmienić")
	assert_eq(gs.choose_perk(G.CHIEF, P.INSPIRED, 1, e), RES.PERK_LOCKED, "perk epoki III")
	assert_eq(gs.choose_perk(G.CHIEF, P.CAREFUL, 1, e), RES.OK, "zmiana")
	assert_eq(e.amounts[gold], 10, "za PERK_CHANGE_GOLD")
	assert_eq(gs.choose_perk(G.CHIEF, P.HARDENED, 1, e), RES.NO_GOLD, "bez złota nie zmieni")
	assert_eq(gs.get_general(G.CHIEF).perk, P.CAREFUL, "perk zostaje")
	var back := Generals.new()
	back.load_data(JSON.parse_string(JSON.stringify(gs.save_data())) as Dictionary)
	assert_eq(back.perk_changes, 1, "licznik zmian przeżywa zapis")
	return true


func test_old_perk_outside_theme_is_dropped() -> bool:
	var gs := Generals.new()
	gs.load_data({"roster": [{"kind": G.MOUND_BUILDER, "level": 3, "xp": 5, "perk": P.FAST_MARCH},
			{"kind": G.HUNTSMAN, "level": 3, "perk": P.FAST_MARCH}]})
	assert_eq(gs.get_general(G.MOUND_BUILDER).perk, P.NONE, "Budowniczy traci Szybki marsz")
	assert_eq(gs.get_general(G.MOUND_BUILDER).level, 3, "poziom zostaje")
	assert_eq(gs.get_general(G.HUNTSMAN).perk, P.FAST_MARCH, "Łowczy go zachowuje")
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = 0
	assert_eq(gs.choose_perk(G.MOUND_BUILDER, P.STRONG_HOUSES, 0, e), RES.OK, "nowy wybór bez złota")
	return true


func test_panel_change_perk() -> bool:
	var gs := Generals.new()
	gs.roster.append(_general(G.CHIEF, P.HARDENED))
	assert_true(GeneralsPanel.row_label(gs, G.CHIEF, 0) != GeneralsPanel.PERK_CHANGE_LABEL, "w epoce I nie ma na co zmienić")
	assert_eq(GeneralsPanel.row_label(gs, G.CHIEF, 1), GeneralsPanel.PERK_CHANGE_LABEL, "w epoce II Zmień perk")
	assert_true(not GeneralsPanel.row_dimmed(gs, G.CHIEF, 1), "aktywny")
	var p := GeneralsPanel.new()
	p.generals = gs
	p.age = 1
	p.activate(GeneralsPanel.Target.ROW + G.CHIEF)
	assert_eq(p.screen, GeneralsPanel.Screen.PERKS, "otwiera wybór")
	var view := Vector2(320, 180)
	assert_eq(p.target_at(GeneralsPanel.perk_rect(view, 0).get_center(), view), GeneralsPanel.Target.NONE,
			"obecny perk nie reaguje")
	var careful := p.target_at(GeneralsPanel.perk_rect(view, 1).get_center(), view)
	assert_eq(careful, GeneralsPanel.Target.PERK + P.CAREFUL, "drugi perk do wyboru")
	var picked: Array[int] = []
	var dismissed: Array[int] = []
	p.perk_requested.connect(func(_k: int, perk: int, _slot: int) -> void: picked.append(perk))
	p.dismiss_requested.connect(func(k: int) -> void: dismissed.append(k))
	p.activate(careful)
	assert_eq(p.screen, GeneralsPanel.Screen.CONFIRM, "płatna zmiana pyta o zgodę")
	assert_true(picked.is_empty(), "bez zmiany przed zgodą")
	p.activate(GeneralsPanel.Target.CLOSE)
	assert_eq(p.screen, GeneralsPanel.Screen.PERKS, "Wróć do listy perków")
	p.activate(careful)
	p.activate(GeneralsPanel.Target.CONFIRM)
	assert_eq(picked, [P.CAREFUL] as Array[int], "zmiana po zgodzie")
	assert_true(dismissed.is_empty(), "zgoda na perk nie zwalnia generała")
	p.activate(GeneralsPanel.Target.DISMISS + G.CHIEF)
	p.activate(GeneralsPanel.Target.CONFIRM)
	assert_eq(dismissed, [G.CHIEF] as Array[int], "zwolnienie dalej działa")
	assert_eq(picked.size(), 1, "i nie zmienia perka")
	gs.get_general(G.CHIEF).perk = P.NONE
	p.activate(GeneralsPanel.Target.ROW + G.CHIEF)
	p.activate(GeneralsPanel.Target.PERK + P.HARDENED)
	assert_eq(picked[-1], P.HARDENED, "pierwszy, darmowy wybór bez pytania")
	assert_eq(p.screen, GeneralsPanel.Screen.LIST, "wraca na listę")
	p.free()
	Lang.load_translations()
	for loc: String in ["pl", "en"]:
		Lang.locale = loc
		for k in Generals.count():
			var one := Generals.new()
			one.roster.append(_general(k, Generals.perks_for(k, 0)[0]))
			assert_true(PixelFont.text_width(GeneralsPanel.perk_title(one, k)) <= 300, "tytuł %d (%s)" % [k, loc])
		for i in Generals.PERK_NAMES.size():
			var text := GeneralsPanel.perk_text(i)
			assert_true(PixelFont.text_width(text) <= int(GeneralsPanel.PERK_SIZE.x) - 4, "„%s” mieści się" % text)
			for line in GeneralsPanel.perk_confirm_texts(_general(G.CHIEF, i), i):
				assert_true(PixelFont.text_width(line) <= 300, "pytanie „%s” mieści się" % line)
	Lang.locale = "pl"
	return true


func test_health_perks() -> bool:
	var castle := _castle()
	var plain := _battle(castle)
	var b := _battle(castle, SIDE.ATTACKER, _general(G.CHIEF, P.HARDENED))
	var axe := _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
	assert_eq(axe.hp, UnitTypes.hp(U.AXE_WARRIOR) * Generals.HARDENED_HP_PERCENT / 100, "Zaprawieni: piechota")
	assert_eq(b.max_hp_of(axe), axe.hp, "pełna wytrzymałość")
	assert_eq(_first(b, SIDE.ATTACKER, U.ARCHER).hp, UnitTypes.hp(U.ARCHER), "łucznik bez premii")
	assert_eq(_first(b, SIDE.DEFENDER, U.AXE_WARRIOR).hp, UnitTypes.hp(U.AXE_WARRIOR), "wróg bez premii")
	var s := _battle(castle, SIDE.ATTACKER, _general(G.RAM_MASTER, P.STURDY_ENGINES))
	assert_eq(_first(s, SIDE.ATTACKER, U.TREBUCHET).hp,
			UnitTypes.hp(U.TREBUCHET) * Generals.STURDY_ENGINES_HP_PERCENT / 100, "Solidne machiny")
	var d := _battle(castle, SIDE.DEFENDER, _general(G.CASTELLAN, P.STRONG_HOUSES))
	var keep: Battle.Structure = d.structures[castle["keep"]]
	assert_eq(keep.max_hp, plain.structures[castle["keep"]].max_hp * Generals.STRONG_HOUSES_HP_PERCENT / 100, "Mocne domy")
	assert_eq(keep.hp, keep.max_hp, "od pełnej wytrzymałości")
	var gate: Battle.Structure = d.structures[castle["gate"]]
	assert_eq(gate.max_hp, plain.structures[castle["gate"]].max_hp * Generals.CASTELLAN_HP_PERCENT / 100,
			"brama tylko z perkiem głównym")
	return true


func test_damage_perks() -> bool:
	var castle := _castle()
	var p := _battle(castle, SIDE.ATTACKER, _general(G.HUNTSMAN, P.PURSUIT))
	var axe := _first(p, SIDE.ATTACKER, U.AXE_WARRIOR)
	assert_eq(p.perk_unit_percent(axe, _first(p, SIDE.DEFENDER, U.ARCHER)), Generals.PURSUIT_PERCENT, "Pościg w strzelca")
	assert_eq(p.perk_unit_percent(axe, _first(p, SIDE.DEFENDER, U.AXE_WARRIOR)), 100, "w piechotę bez zmian")
	var b := _battle(castle, SIDE.ATTACKER, _general(G.SIEGE_MASTER, P.BREACH))
	axe = _first(b, SIDE.ATTACKER, U.AXE_WARRIOR)
	assert_eq(b.perk_structure_percent(axe, b.structures[castle["gate"]]), Generals.BREACH_PERCENT, "Wyłom w bramę")
	assert_eq(b.perk_structure_percent(axe, b.structures[castle["keep"]]), 100, "donżon to nie umocnienie")
	var e := _battle(castle, SIDE.DEFENDER, _general(G.BOW_MASTER, P.SHARP_EYE))
	var archer := _first(e, SIDE.DEFENDER, U.ARCHER)
	assert_eq(e.perk_unit_percent(archer, _first(e, SIDE.ATTACKER, U.AXE_WARRIOR)), Generals.SHARP_EYE_PERCENT, "Celne oko")
	assert_eq(e.perk_unit_percent(_first(e, SIDE.DEFENDER, U.AXE_WARRIOR), archer), 100, "topornik bez premii")
	# mała premia nie znika w zaokrągleniu: suma rzutów słabego ataku (baszta 6, łucznik 7) rośnie
	for c: Array in [[6, Generals.WATCHFUL_TOWERS_PERCENT], [7, Generals.SHARP_EYE_PERCENT]]:
		var x := _battle(castle)
		var y := _battle(castle)
		var base := 0
		var boosted := 0
		for i in 1000:
			base += x._roll(int(c[0]))
			boosted += y._roll(int(c[0]), int(c[1]))
		assert_true(boosted * 100 > base * 102, "premia %d%%: %d → %d" % [int(c[1]), base, boosted])
	return true


func test_rate_perks() -> bool:
	var castle := _castle()
	var plain := _battle(castle)
	var q := _battle(castle, SIDE.ATTACKER, _general(G.CROSSBOW_MASTER, P.FULL_QUIVERS))
	var ticks := plain.reload_of(_first(plain, SIDE.ATTACKER, U.ARCHER))
	assert_eq(q.reload_of(_first(q, SIDE.ATTACKER, U.ARCHER)), ticks * 100 / Generals.FULL_QUIVERS_RATE_PERCENT, "Zapas strzał")
	assert_eq(q.reload_of(_first(q, SIDE.ATTACKER, U.AXE_WARRIOR)),
			plain.reload_of(_first(plain, SIDE.ATTACKER, U.AXE_WARRIOR)), "piechota bez zmian")
	for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
		var unit := U.TREBUCHET if side == SIDE.ATTACKER else U.BALLISTA
		var g := _battle(castle, side, _general(G.CASTELLAN, P.GUNNER))
		assert_eq(g.reload_of(_first(g, side, unit)),
				plain.reload_of(_first(plain, side, unit)) * 100 / Generals.GUNNER_RATE_PERCENT, "Artylerzysta, strona %d" % side)
	return true


func test_morale_perks() -> bool:
	var castle := _castle()
	var s := _battle(castle, SIDE.ATTACKER, _general(G.SEER, P.SONG))
	assert_eq(s.squad_morale(SIDE.ATTACKER, _first(s, SIDE.ATTACKER, U.AXE_WARRIOR).squad),
			BattleConfig.MORALE_START + Generals.SEER_MORALE + Generals.SONG_MORALE, "Pieśń")
	var c := _battle(castle, SIDE.ATTACKER, _general(G.HUNTSMAN, P.COLD_BLOOD))
	var squad := _first(c, SIDE.ATTACKER, U.AXE_WARRIOR).squad
	var axes: Array[Battle.Fighter] = []
	for f in c.fighters:
		if f.side == SIDE.ATTACKER and f.squad == squad:
			axes.append(f)
	var start := c.squad_morale(SIDE.ATTACKER, squad)
	c.tick = Generals.COLD_BLOOD_S * BattleConfig.TICK_HZ - 1
	c._hurt(axes[0], 100000)
	assert_eq(c.squad_morale(SIDE.ATTACKER, squad), start, "pierwsze 30 s bez utraty morale")
	c.tick += 1
	c._hurt(axes[1], 100000)
	assert_eq(c.squad_morale(SIDE.ATTACKER, squad), start - c.loss_morale(SIDE.ATTACKER, squad), "potem jak zwykle")
	return true


## Każdy perk po obu stronach: ten sam seed daje ten sam przebieg.
func test_deterministic() -> bool:
	var castle := _castle()
	for k: int in [G.CHIEF, G.HUNTSMAN, G.RAM_MASTER, G.CROSSBOW_MASTER, G.CASTELLAN, G.SEER]:
		for perk in Generals.perks_for(k, 3):
			for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
				var a := _battle(castle, side, _general(k, perk))
				var b := _battle(castle, side, _general(k, perk))
				a.run()
				b.run()
				assert_eq(b.checksum(), a.checksum(), "perk %d, strona %d" % [perk, side])
	return true
