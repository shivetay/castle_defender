extends TestCase
## Poziomy generała 4 i 5 i drugi perk dodatkowy (#1264, ADR 0222): bramka epoki, koszt z PvP, drugi perk z tego samego
## tematu, panel Generałowie, działanie obu perków w bitwie i zgodność z serwerem (migracja `*_general_levels_4_5.sql`).

const G := Generals.Kind
const P := Generals.Perk
const RES := Generals.Result
const T := GeneralsPanel.Target
const GOLD := EconomyConfig.Res.GOLD
const VIEW := Vector2(320, 180)
const MIGRATION := "res://supabase/migrations/20270531100000_general_levels_4_5.sql"


func _general(kind: int, level: int, perk: int = P.NONE, perk2: int = P.NONE) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	g.level = level
	g.perk = perk
	g.perk2 = perk2
	return g


func _with(g: Generals.General) -> Generals:
	var gs := Generals.new()
	gs.roster.append(g)
	return gs


func _rich() -> Economy:
	var e := Economy.new(0)
	e.amounts[GOLD] = 5000
	return e


func test_levels_wait_for_castle_age() -> bool:
	var e := _rich()
	for row: Array in [[3, 2, 3], [4, 3, 4]]:
		var level := int(row[0])
		var gs := _with(_general(G.CHIEF, level))
		gs.get_general(G.CHIEF).xp = Generals.XP_MAX
		gs.pvp_gold = 1000
		assert_eq(gs.promote(G.CHIEF, int(row[1]), e), RES.LEVEL_LOCKED, "poziom %d za wcześnie" % (level + 1))
		var gold := e.amounts[GOLD]
		assert_eq(gs.promote(G.CHIEF, int(row[2]), e), RES.OK, "poziom %d w swojej epoce" % (level + 1))
		assert_eq(gold - e.amounts[GOLD], Generals.LEVEL_GOLD[level + 1], "złoto ze skarbca")
		assert_eq(gs.pvp_gold, 1000 - Generals.LEVEL_GOLD[level + 1], "i z puli PvP")
		assert_eq(gs.get_general(G.CHIEF).xp, Generals.XP_MAX - Generals.LEVEL_XP[level + 1], "PD zużyte")
	var top := _with(_general(G.CHIEF, Generals.MAX_LEVEL))
	assert_eq(top.promote(G.CHIEF, 5, e), RES.MAX_LEVEL, "poziom 5 jest najwyższy")
	var poor := _with(_general(G.CHIEF, 3))
	assert_eq(poor.promote(G.CHIEF, 4, e), RES.NO_XP, "bez PD")
	poor.get_general(G.CHIEF).xp = Generals.LEVEL_XP[4]
	assert_eq(poor.promote(G.CHIEF, 4, e), RES.NO_PVP_GOLD, "tylko za złoto z PvP")
	assert_eq(poor.add_battle_xp(G.CHIEF, true), 0, "boty nie dają PD na poziom 4")
	assert_eq(Generals.LEVEL_XP.max(), Generals.XP_MAX, "PD rosną do kosztu najdroższego awansu")
	return true


func test_second_perk_same_theme_and_different() -> bool:
	var e := _rich()
	var gs := _with(_general(G.CHIEF, 4, P.HARDENED))
	assert_eq(gs.choose_perk(G.CHIEF, P.CAREFUL, 4, e, 1), RES.NO_PERK_YET, "poziom 4 nie daje drugiego perka")
	assert_eq(gs.get_general(G.CHIEF).empty_slot(), -1, "nic do wyboru")
	gs.get_general(G.CHIEF).level = 5
	assert_eq(gs.get_general(G.CHIEF).empty_slot(), 1, "poziom 5: drugie miejsce")
	assert_eq(gs.choose_perk(G.CHIEF, P.HARDENED, 4, e, 1), RES.PERK_SET, "nie dwa razy ten sam")
	assert_eq(gs.choose_perk(G.CHIEF, P.FAST_MARCH, 4, e, 1), RES.WRONG_THEME, "inny temat")
	var gold := e.amounts[GOLD]
	assert_eq(gs.choose_perk(G.CHIEF, P.CAREFUL, 4, e, 1), RES.OK, "wybór")
	assert_eq(e.amounts[GOLD], gold, "pierwszy wybór za darmo")
	assert_eq(gs.choose_perk(G.CHIEF, P.CAREFUL, 4, e, 0), RES.PERK_SET, "pierwsze miejsce nie weźmie drugiego perka")
	assert_eq(gs.choose_perk(G.CHIEF, P.INSPIRED, 4, e, 1), RES.OK, "zmiana drugiego")
	assert_eq(gold - e.amounts[GOLD], Generals.PERK_CHANGE_GOLD, "płatna")
	assert_eq(gs.perk_changes, 1, "w liczniku dla serwera")
	assert_eq(gs.get_general(G.CHIEF).perks(), [P.HARDENED, P.INSPIRED] as Array[int], "pierwszy bez zmian")
	return true


func test_save_keeps_second_perk() -> bool:
	var g := _general(G.CHIEF, 5, P.HARDENED, P.CAREFUL)
	var back := Generals.general_from(JSON.parse_string(JSON.stringify(g.to_dict())))
	assert_eq(back.to_dict(), g.to_dict(), "oba perki po JSON")
	assert_eq(g.duplicate_general().perk2, P.CAREFUL, "i w kopii do bitwy")
	assert_true(not _general(G.CHIEF, 5, P.HARDENED).to_dict().has("perk2"), "bez drugiego perka zapis jak dawniej")
	for bad: Dictionary in [{"level": 4, "perk2": P.CAREFUL}, {"level": 5, "perk2": P.HARDENED}, {"level": 5, "perk2": P.FAST_MARCH},
			{"level": 5, "perk2": "x"}]:
		var d := {"kind": G.CHIEF, "perk": P.HARDENED}
		d.merge(bad)
		assert_eq(Generals.general_from(d).perk2, P.NONE, "zły drugi perk odpada: %s" % bad)
	return true


func test_both_perks_work_in_battle() -> bool:
	var g := _general(G.SEER, 5, P.SONG, P.CAREFUL)
	assert_true(g.has_perk(P.SONG) and g.has_perk(P.CAREFUL), "oba działają")
	assert_eq(Generals.start_morale(_general(G.SEER, 5, P.CAREFUL, P.SONG)), Generals.start_morale(g), "kolejność bez znaczenia")
	assert_true(not _general(G.SEER, 4, P.SONG, P.CAREFUL).has_perk(P.CAREFUL), "drugi dopiero od poziomu 5")
	return true


func test_panel_splits_train_and_perk() -> bool:
	var gs := _with(_general(G.CHIEF, 3, P.HARDENED))
	assert_true(not GeneralsPanel.splits(gs, G.CHIEF, 2), "epoka III: tylko zmiana perka")
	assert_eq(GeneralsPanel.row_label(gs, G.CHIEF, 2), GeneralsPanel.PERK_CHANGE_LABEL, "Zmień perk")
	assert_eq(GeneralsPanel.row_status(gs, G.CHIEF, 2), "Poz. 3 · PD 0 · poz. 4 od epoki IV", "na co czeka poziom 4")
	assert_true(GeneralsPanel.splits(gs, G.CHIEF, 3), "epoka IV: oba przyciski")
	var p := GeneralsPanel.new()
	p.open(gs, 3)
	p.tab = 0
	var trained: Array[int] = []
	p.promote_requested.connect(func(k: int) -> void: trained.append(k))
	var change := GeneralsPanel.change_button(VIEW, 0)
	var train := GeneralsPanel.train_button(VIEW, 0)
	assert_true(not change.intersects(train) and GeneralsPanel.row_button(VIEW, 0).encloses(change.merge(train)), "połowy obok siebie")
	for r: Rect2 in [change, train]:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_eq(p.target_at(train.get_center(), VIEW), T.ROW + G.CHIEF, "prawa połowa szkoli")
	assert_eq(p.target_at(change.get_center(), VIEW), T.CHANGE + G.CHIEF, "lewa zmienia perk")
	p.activate(T.ROW + G.CHIEF)
	assert_eq(trained, [G.CHIEF] as Array[int], "Wyszkol")
	p.activate(T.CHANGE + G.CHIEF)
	assert_eq(p.screen, GeneralsPanel.Screen.PERKS, "ekran perków")
	assert_true(GeneralsPanel.slot_rects(VIEW, gs.get_general(G.CHIEF)).is_empty(), "jedno miejsce: bez zakładek")
	p.free()
	return true


func test_panel_second_perk_slot() -> bool:
	var gs := _with(_general(G.CHIEF, 5, P.HARDENED))
	assert_eq(GeneralsPanel.row_label(gs, G.CHIEF, 4), "Wybierz perk", "drugi perk do wyboru")
	var p := GeneralsPanel.new()
	p.open(gs, 4)
	var picked: Array = []
	p.perk_requested.connect(func(_k: int, perk: int, slot: int) -> void: picked.append([perk, slot]))
	p.activate(T.ROW + G.CHIEF)
	assert_eq(p.perk_slot, 1, "otwiera wolne miejsce")
	assert_eq(p.target_at(GeneralsPanel.perk_rect(VIEW, 0).get_center(), VIEW), T.NONE, "perk z pierwszego miejsca nie reaguje")
	p.activate(T.PERK + P.CAREFUL)
	assert_eq(picked, [[P.CAREFUL, 1]], "wybór na drugie miejsce bez pytania")
	gs.get_general(G.CHIEF).perk2 = P.CAREFUL
	assert_eq(GeneralsPanel.row_label(gs, G.CHIEF, 4), GeneralsPanel.PERK_CHANGE_LABEL, "potem Zmień perk")
	p.activate(T.ROW + G.CHIEF)
	assert_eq(p.perk_slot, 0, "zmiana zaczyna od pierwszego miejsca")
	var slots := GeneralsPanel.slot_rects(VIEW, gs.get_general(G.CHIEF))
	assert_eq(slots.size(), 2, "dwie zakładki")
	assert_true(slots[1].end.y <= GeneralsPanel.ROW_Y, "nad listą perków")
	p.activate(p.target_at(slots[1].get_center(), VIEW))
	assert_eq(p.perk_slot, 1, "druga zakładka")
	p.activate(T.PERK + P.INSPIRED)
	assert_eq(p.screen, GeneralsPanel.Screen.CONFIRM, "płatna zmiana pyta")
	p.activate(T.CONFIRM)
	assert_eq(picked[-1], [P.INSPIRED, 1], "zmienia drugie miejsce")
	p.free()
	return true


## Napisy mieszczą się po polsku i angielsku, a dymek generała z dwoma perkami na ekranie.
func test_texts_fit() -> bool:
	Lang.load_translations()
	var b := Hud.content_bounds(VIEW, Rect2())
	var card := AttackPanel.card_rect(b.x)
	for loc: String in ["pl", "en"]:
		Lang.locale = loc
		assert_true(PixelFont.text_width(Lang.t(GeneralsPanel.PERK_HALF_LABEL)) <= GeneralsPanel.PERK_HALF_W - 4, "Perk (%s)" % loc)
		assert_true(PixelFont.text_width(Lang.t(GeneralsPanel.TRAIN_LABEL)) <= int(GeneralsPanel.train_button(VIEW, 0).size.x) - 4,
				"Wyszkol (%s)" % loc)
		for level: int in [3, 4]:
			var g := _general(G.CHIEF, level)
			g.xp = Generals.XP_MAX
			for age: int in [2, 4]:
				var text := GeneralsPanel.row_status(_with(g), G.CHIEF, age)
				assert_true(PixelFont.text_width(text) <= GeneralsPanel.text_w(VIEW), "„%s” mieści się" % text)
		for k in Generals.count():
			var perks := Generals.perks_for(k, 5)
			for i in perks.size():
				var gs := _with(_general(k, 5, perks[i], perks[(i + 1) % perks.size()]))
				var bubble := GeneralCard.bubble_rect(card, GeneralCard.lines(gs, k, "").size(), true)
				assert_true(Rect2(Vector2.ZERO, VIEW).encloses(bubble), "dymek rodzaju %d (%s)" % [k, loc])
	Lang.locale = "pl"
	return true


## KONTRAKT: koszty, epoki, granica PD i poziom drugiego perka jak na serwerze.
func test_generals_levels_match_server() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var rows: Array[String] = []
	for l in range(2, Generals.MAX_LEVEL + 1):
		var format := "(%d, %d::bigint, %d::bigint, %d)" if l == 2 else "(%d, %d, %d, %d)"
		rows.append(format % [l, Generals.LEVEL_XP[l], Generals.LEVEL_GOLD[l], Generals.LEVEL_AGE[l]])
	assert_true(sql.contains("  values %s\n" % ", ".join(rows)), "general_levels: %s" % ", ".join(rows))
	assert_true(sql.contains("private.json_int(e -> 'xp', 0, %d)" % Generals.XP_MAX), "granica PD")
	assert_true(sql.contains("private.json_int(e -> 'level', 1, %d)" % Generals.MAX_LEVEL), "najwyższy poziom")
	assert_true(sql.contains("if v_level >= %d then" % Generals.PERK2_LEVEL), "poziom drugiego perka")
	assert_true(sql.contains("v_step.level >= %d" % (Generals.PVE_LEVEL + 1)), "od tego poziomu tylko PvP")
	return true
