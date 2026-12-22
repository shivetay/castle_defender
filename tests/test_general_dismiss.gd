extends TestCase
## Zwolnienie generała i rezerwa kupionych (#788, ADR 0093): zwykły znika na dobre, kupiony w sklepie idzie do
## rezerwy z poziomem, PD i perkiem, przywrócenie kosztuje Generals.RESTORE_GOLD; zapis rezerwy; panel
## z przyciskiem Zwolnij/Zdejmij, potwierdzeniem i Przywróć.

const G := Generals.Kind
const RES := Generals.Result


func _economy(gold: int) -> Economy:
	var e := Economy.new(0)
	e.amounts[EconomyConfig.Res.GOLD] = gold
	return e


func _general(kind: int, level: int = 1, xp: int = 0) -> Generals.General:
	var g := Generals.General.new()
	g.kind = kind
	g.level = level
	g.xp = xp
	return g


func test_dismiss_regular_is_gone() -> bool:
	var gs := Generals.new()
	var e := _economy(1000)
	gs.roster.append(_general(G.CHIEF, 2, 40))
	gs.set_attack(G.CHIEF)
	assert_eq(gs.dismiss(G.CHIEF), RES.OK, "zwolniony")
	assert_true(not gs.owns(G.CHIEF), "znika na dobre, bez rezerwy")
	assert_eq(gs.attack_kind, -1, "schodzi z dowództwa ataku")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 1000, "złoto nie wraca")
	assert_eq(gs.recruit(G.CHIEF, 0, e), RES.OK, "można zwerbować od nowa")
	assert_eq(gs.get_general(G.CHIEF).level, 1, "od poziomu 1")
	assert_eq(gs.get_general(G.CHIEF).xp, 0, "PD nie wracają")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 1000 - Generals.RECRUIT_GOLD, "ponowna rekrutacja płaci")
	assert_eq(gs.dismiss(G.HUNTSMAN), RES.UNKNOWN, "nie zwalnia generała, którego nie ma")
	return true


func test_shop_general_goes_to_reserve_and_back() -> bool:
	var gs := Generals.new()
	var seer := _general(G.SEER, 3, 25)
	seer.perk = Generals.Perk.CAREFUL
	gs.roster.append(seer)
	gs.set_attack(G.SEER)
	assert_eq(gs.dismiss(G.SEER), RES.OK, "zdjęty")
	assert_true(not gs.has_general(G.SEER), "nie służy")
	assert_true(gs.owns(G.SEER), "ale gracz go ma")
	assert_eq(gs.attack_kind, -1, "rezerwa nie dowodzi")
	assert_eq(gs.set_attack(G.SEER), -1, "nie da się go wybrać do ataku")
	assert_eq(gs.buy_problem(G.SEER, 150, _economy(1000)), RES.TAKEN, "nie kupisz drugi raz")
	assert_eq(gs.add_bought(G.SEER), RES.TAKEN, "bez dubla z rezerwy")
	for k in [G.CHIEF, G.HUNTSMAN, G.MOUND_BUILDER]:
		gs.roster.append(_general(k))
	assert_eq(gs.restore_problem(G.SEER, _economy(1000)), RES.FULL, "przywrócenie tylko na wolne miejsce")
	gs.dismiss(G.MOUND_BUILDER)
	assert_eq(gs.restore_problem(G.SEER, _economy(Generals.RESTORE_GOLD - 1)), RES.NO_GOLD, "za mało złota")
	assert_eq(gs.restore_problem(G.CHIEF, _economy(1000)), RES.NOT_RESERVED, "przywraca się tylko z rezerwy")
	var e := _economy(100)
	assert_eq(gs.restore(G.SEER, e), RES.OK, "przywrócony")
	assert_eq(e.amounts[EconomyConfig.Res.GOLD], 100 - Generals.RESTORE_GOLD, "za RESTORE_GOLD")
	var back := gs.get_general(G.SEER)
	assert_eq([back.level, back.xp, back.perk], [3, 25, Generals.Perk.CAREFUL], "z poziomem, PD i perkiem")
	assert_true(gs.reserve.is_empty(), "rezerwa pusta")
	return true


func test_reserve_save_roundtrip() -> bool:
	var gs := Generals.new()
	gs.roster.append(_general(G.CHIEF))
	assert_true(not gs.save_data().has("reserve"), "pusta rezerwa bez klucza, jak zapis serwera")
	gs.reserve.append(_general(G.SEER, 2, 10))
	var d := gs.save_data()
	assert_eq(d["reserve"], [{"kind": G.SEER, "level": 2, "xp": 10, "perk": -1}], "rezerwa w zapisie")
	var loaded := Generals.new()
	assert_eq(loaded.load_data(d), 0, "nic nie pominięte")
	assert_eq(loaded.reserved(G.SEER).level, 2, "rezerwa z zapisu")
	d["reserve"] = [{"kind": G.CHIEF}, {"kind": G.HUNTSMAN}, {"kind": G.SEER}, {"kind": G.SEER}, "x"]
	assert_eq(loaded.load_data(d), 4, "zwykły, już służący, dubel i zły wpis pominięte")
	assert_eq(loaded.reserve.size(), 1, "w rezerwie tylko kupiony")
	return true


func test_panel_dismiss_confirm_and_restore() -> bool:
	var view := Vector2(320, 180)
	var gs := Generals.new()
	gs.roster.append(_general(G.CHIEF))
	gs.reserve.append(_general(G.SEER, 2, 10))
	var p := GeneralsPanel.new()
	p.open(gs, 0)
	var asked: Array[int] = []
	p.dismiss_requested.connect(func(k: int) -> void: asked.append(k))
	var restored: Array[int] = []
	p.restore_requested.connect(func(k: int) -> void: restored.append(k))
	var chief_row := Generals.kinds_in_age(0).find(G.CHIEF)
	var seer_row := Generals.kinds_in_age(0).find(G.SEER)
	assert_eq(p.target_at(GeneralsPanel.dismiss_button(view, chief_row).get_center(), view),
			GeneralsPanel.Target.DISMISS + G.CHIEF, "Zwolnij pod przyciskiem służącego")
	assert_eq(p.target_at(GeneralsPanel.dismiss_button(view, seer_row).get_center(), view),
			GeneralsPanel.Target.NONE, "generał w rezerwie bez Zwolnij")
	p.activate(GeneralsPanel.Target.DISMISS + G.CHIEF)
	assert_eq(p.screen, GeneralsPanel.Screen.CONFIRM, "najpierw potwierdzenie")
	assert_true(asked.is_empty(), "bez zwolnienia przed potwierdzeniem")
	assert_eq(p.target_at(GeneralsPanel.confirm_back_rect(view).get_center(), view), GeneralsPanel.Target.CLOSE, "Wróć")
	p.activate(GeneralsPanel.Target.CLOSE)
	assert_eq(p.screen, GeneralsPanel.Screen.LIST, "Wróć wraca do listy")
	p.activate(GeneralsPanel.Target.DISMISS + G.CHIEF)
	assert_eq(p.target_at(GeneralsPanel.confirm_rect(view).get_center(), view), GeneralsPanel.Target.CONFIRM,
			"dotyk potwierdzenia")
	p.activate(GeneralsPanel.Target.CONFIRM)
	assert_eq(asked, [G.CHIEF] as Array[int], "zwolnienie po potwierdzeniu")
	assert_eq(p.screen, GeneralsPanel.Screen.LIST, "z powrotem na liście")
	assert_eq(GeneralsPanel.row_label(gs, G.SEER, 0), GeneralsPanel.RESTORE_LABEL % Generals.RESTORE_GOLD, "Przywróć")
	assert_eq(GeneralsPanel.row_status(gs, G.SEER, 0), "W rezerwie · Poz. 2 · PD 10", "stan rezerwy")
	p.activate(GeneralsPanel.Target.ROW + G.SEER)
	assert_eq(restored, [G.SEER] as Array[int], "przycisk wiersza przywraca")
	for k in [G.CHIEF, G.HUNTSMAN]:
		gs.roster.append(_general(k + 1))
	assert_eq(GeneralsPanel.row_label(gs, G.SEER, 0), "Limit 3/3", "przy pełnym składzie Limit")
	assert_true(GeneralsPanel.row_dimmed(gs, G.SEER, 0), "przygaszony")
	p.free()
	return true


func test_panel_dismiss_layout_and_texts() -> bool:
	var long_name := 0
	for k in Generals.count():
		if Generals.full_name(k).length() > Generals.full_name(long_name).length():
			long_name = k
	for view in [Vector2(320, 180), Vector2(400, 180)]:
		var close := GeneralsPanel.close_rect(view)
		for i in 4:
			var row := Rect2(Vector2(GeneralsPanel.LEFT, GeneralsPanel.ROW_Y + i * GeneralsPanel.ROW_H),
					Vector2(view.x - 2 * GeneralsPanel.LEFT, GeneralsPanel.ROW_H))
			var main := GeneralsPanel.row_button(view, i)
			var dismiss := GeneralsPanel.dismiss_button(view, i)
			assert_true(row.encloses(dismiss), "Zwolnij w wierszu %d" % i)
			assert_true(not main.intersects(dismiss), "dwa przyciski %d jeden pod drugim" % i)
			assert_true(dismiss.size.y >= 12, "Zwolnij %d co najmniej 12 px" % i)
			assert_true(not dismiss.intersects(close), "Zwolnij %d nie na Zamknij" % i)
		var ok := GeneralsPanel.confirm_rect(view)
		var back := GeneralsPanel.confirm_back_rect(view)
		assert_true(not ok.intersects(back), "potwierdzenie obok Wróć")
		assert_true(Hud.backdrop_rect(view).encloses(ok) and Hud.backdrop_rect(view).encloses(back), "przyciski na tle")
		var portrait_end := GeneralsPanel.CONFIRM_PORTRAIT_Y + PortraitArt.SIZE
		assert_true(portrait_end <= GeneralsPanel.CONFIRM_Y, "portret nad pytaniem")
		for k in [long_name, G.SEER]:
			for t in GeneralsPanel.confirm_texts(k):
				assert_true(PixelFont.text_width(t) <= int(view.x) - 2 * GeneralsPanel.LEFT, "mieści się: %s" % t)
	for label in [GeneralsPanel.DISMISS_LABEL, GeneralsPanel.RESERVE_LABEL,
			GeneralsPanel.RESTORE_LABEL % Generals.RESTORE_GOLD]:
		assert_true(PixelFont.text_width(label) <= int(GeneralsPanel.BUTTON_SIZE.x) - 4, "napis %s mieści się" % label)
	assert_eq(GeneralsPanel.dismiss_label(G.CHIEF), GeneralsPanel.DISMISS_LABEL, "zwykły: Zwolnij")
	assert_eq(GeneralsPanel.dismiss_label(G.SEER), GeneralsPanel.RESERVE_LABEL, "kupiony: Zdejmij")
	assert_true(PixelFont.text_width(GeneralsPanel.RESERVE_STATUS % [3, 300]) <= GeneralsPanel.text_w(Vector2(320, 180)),
			"stan rezerwy mieści się")
	for k in Generals.count():
		for text in ["%s zwolniony", "%s w rezerwie", "Wraca do służby: %s"]:
			assert_true(PixelFont.text_width(text % Generals.full_name(k)) <= Hud.MESSAGE_MAX_WIDTH,
					"komunikat %s dla %d" % [text, k])
	return true
