extends TestCase
## Okno przed falą Oblężenia (#753): tytuł z numerem fali (po samouczku z epoką wroga), wróg i skład fali, nagroda
## (albo „tylko z siecią”, a po samouczku „brak”),
## mieszczenie się w panelu, „Zacznij” startuje falę, a „Wróć” niczego nie startuje.

const U := UnitTypes.Unit


func test_texts() -> bool:
	assert_eq(SiegePrompt.title_text(0), "Oblężenie: fala 1/%d" % PveWaves.COUNT, "tytuł")
	assert_eq(SiegePrompt.enemy_text(0), "Wróg: 3 jednostki", "fala 1")
	assert_eq(SiegePrompt.enemy_text(1), "Wróg: 5 jednostek", "fala 2")
	assert_eq(SiegePrompt.units_word(1), "jednostka", "1")
	assert_eq(SiegePrompt.units_word(22), "jednostki", "22")
	assert_eq(SiegePrompt.units_word(12), "jednostek", "12")
	assert_eq(SiegePrompt.army_text(2), "3 %s, 2 %s" % [UnitTypes.unit_name(U.PEASANT), UnitTypes.unit_name(U.AXE_WARRIOR)],
			"skład fali 3")
	var reward := PveWaves.reward(2)
	assert_eq(SiegePrompt.reward_text(reward), "Nagroda: " + Hud.cost_text(reward), "nagroda")
	assert_eq(SiegePrompt.reward_text([] as Array[int]), SiegePrompt.OFFLINE_REWARD, "bez sieci")
	return true


## Fale po samouczku (ADR 0103, ADR 0104): numer bez liczby fal, epoka wroga w tytule, nagroda z towarami.
func test_endless_texts() -> bool:
	var six := PveWaves.COUNT
	assert_eq(SiegePrompt.title_text(six), "Oblężenie: fala 6 (wróg epoki I)", "fala 6")
	assert_eq(SiegePrompt.title_text(six + 21), "Oblężenie: fala 27 (wróg epoki II)", "fala 27")
	var lines := SiegePrompt.content_lines(six, [] as Array[int], PveWaves.goods_reward(six))
	assert_eq(lines[lines.size() - 1], SiegePrompt.OFFLINE_REWARD, "bez sieci bez nagrody i bez towarów")
	var reward := PveWaves.reward(six)
	lines = SiegePrompt.content_lines(six, reward, PveWaves.goods_reward(six))
	assert_true(" ".join(lines).contains("Towary: po 4 Surowe skóry"), "towary z nagrodą: 20 wrogów / 5")
	assert_eq(SiegePrompt.goods_text({}), "", "bez towarów")
	assert_eq(SiegePrompt.content_lines(0, [] as Array[int])[-1], SiegePrompt.OFFLINE_REWARD, "samouczek bez sieci")
	return true


func test_fits() -> bool:
	var view := Vector2(320, 180)
	var w := int(SiegePrompt.SIZE.x) - 2 * PixelUi.PANEL_PAD
	var button_top := SiegePrompt.start_rect(view).position.y - SiegePrompt.panel_rect(view).position.y
	var waves: Array[int] = []
	for wave in PveWaves.COUNT + 120:
		waves.append(wave)
	waves.append(PveWaves.MAX_WAVE)
	for wave in waves:
		assert_true(PixelFont.text_width(SiegePrompt.title_text(wave)) <= w, "tytuł fali %d" % (wave + 1))
		var lines := SiegePrompt.content_lines(wave, PveWaves.reward(wave), PveWaves.goods_reward(wave))
		assert_true(lines.size() <= 2 + SiegePrompt.MAX_ARMY_LINES + SiegePrompt.MAX_GOODS_LINES, "linie fali %d" % (wave + 1))
		assert_true(SiegePrompt.TEXT_TOP + lines.size() * PixelFont.LINE <= button_top, "tekst nad przyciskami")
		for line in lines:
			assert_true(PixelFont.text_width(line) <= w, "„%s” mieści się" % line)
	for r: Rect2 in [SiegePrompt.start_rect(view), SiegePrompt.back_rect(view)]:
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel ≥ 12×12")
		assert_true(r.position.x >= Hud.CORNER_INSET and r.end.x <= view.x - Hud.CORNER_INSET, "z dala od krawędzi")
	for t: String in [SiegePrompt.START_LABEL, SiegePrompt.BACK_LABEL]:
		assert_true(PixelFont.text_width(t) <= SiegePrompt.BUTTON.x - 2, "„%s” mieści się" % t)
	return true


func test_choose() -> bool:
	var view := Vector2(320, 180)
	var p := SiegePrompt.new()
	var started: Array[int] = []
	p.confirmed.connect(func() -> void: started.append(1))
	p.open(0, PveWaves.reward(0))
	assert_true(p.visible, "otwarte")
	p.choose(SiegePrompt.BACK)
	assert_true(not p.visible, "Wróć zamyka")
	assert_eq(started.size(), 0, "Wróć nie startuje fali")
	p.open(0, [] as Array[int])
	p.choose(SiegePrompt.START)
	assert_true(not p.visible, "Zacznij zamyka")
	assert_eq(started.size(), 1, "Zacznij startuje falę")
	assert_eq(SiegePrompt.target_at(SiegePrompt.start_rect(view).get_center(), view), SiegePrompt.START, "Zacznij")
	assert_eq(SiegePrompt.target_at(SiegePrompt.back_rect(view).get_center(), view), SiegePrompt.BACK, "Wróć")
	assert_eq(SiegePrompt.target_at(Vector2(2, 2), view), -1, "tło")
	p.free()
	return true
