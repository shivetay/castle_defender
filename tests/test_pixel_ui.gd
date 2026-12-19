extends TestCase
## Zestaw UI (ADR 0065): tokeny przyciemnień i układ plakietki, kropki alertu i ikony w przycisku.


## Tokeny rosną od najlżejszego do najciemniejszego, więc każda rola ma inne przyciemnienie.
func test_dim_tokens_are_ordered_and_distinct() -> bool:
	var dims: Array[float] = [PixelUi.DIM_LIGHT, PixelUi.DIM, PixelUi.DIM_BAR, PixelUi.DIM_CARD, PixelUi.DIM_PRESSED]
	for i in range(1, dims.size()):
		assert_true(dims[i] > dims[i - 1], "token %d ciemniejszy od poprzedniego" % i)
	for d in dims:
		assert_true(d > 0.0 and d < 1.0, "przyciemnienie przezroczyste")
	return true


## Plakietka pokazuje liczbę wprost do 9, wyżej „9+”, i nie rośnie dalej w lewo nad mapę.
func test_badge_caps_at_nine() -> bool:
	assert_eq(PixelUi.badge_text(3), "3", "liczba wprost")
	assert_eq(PixelUi.badge_text(9), "9", "9 wprost")
	assert_eq(PixelUi.badge_text(12), "9+", "powyżej 9")
	var owner := Rect2(300, 40, 18, 16)
	assert_eq(PixelUi.badge_rect(owner, 120), PixelUi.badge_rect(owner, 10), "ta sama szerokość dla 10 i 120")
	var r := PixelUi.badge_rect(owner, 3)
	assert_true(r.end.x > owner.position.x, "plakietka zachodzi na przycisk")
	assert_eq(r.end.y, owner.end.y + 1, "przy dolnej krawędzi przycisku")
	return true


## Kropka alertu i ikona leżą w całości w przycisku, w całych pikselach.
func test_alert_and_icon_inside_owner() -> bool:
	var owner := Rect2(282, 16, Hud.ICON_BUTTON_SIZE.x, Hud.ICON_BUTTON_SIZE.y)
	var dot := PixelUi.alert_rect(owner)
	assert_true(owner.encloses(dot), "kropka w przycisku")
	assert_eq(dot.size, Vector2(PixelUi.ALERT_SIZE, PixelUi.ALERT_SIZE), "rozmiar kropki")
	var at := PixelUi.icon_pos(owner, PixelIcons.MENU_SIZE)
	assert_eq(at, at.floor(), "ikona w całych pikselach")
	assert_true(owner.encloses(Rect2(at, Vector2(PixelIcons.MENU_SIZE, PixelIcons.MENU_SIZE))), "ikona w przycisku")
	assert_eq(Hud.alert_rect(owner), dot, "Hud.alert_rect to nakładka na zestaw")
	return true


## Każda epoka ma własny materiał ramek (ADR 0065), a epoka spoza zakresu bierze najbliższą.
func test_frame_ramp_per_age() -> bool:
	var seen: Array = []
	for age in Ages.COUNT:
		var c := PixelUi.frame_ramp(age)
		assert_eq(c.size(), 4, "ciemny, wypełnienie, listwa, nit")
		assert_true(not seen.has(c[1]), "epoka %d ma inne wypełnienie" % age)
		seen.append(c[1])
	assert_eq(PixelUi.frame_ramp(-1), PixelUi.frame_ramp(0), "poniżej I to I")
	assert_eq(PixelUi.frame_ramp(99), PixelUi.frame_ramp(Ages.COUNT - 1), "powyżej ostatniej to ostatnia")
	return true


## Ikony 12×12 kolumny HUD-u: tyle samo co ikon menu, wzory 12×12 ze znaków legendy.
func test_hud_menu_icons_are_12px() -> bool:
	assert_eq(PixelIcons.HUD_MENU.size(), PixelIcons.MENU.size(), "ikona dla każdego przycisku menu")
	for icon: Array in PixelIcons.HUD_MENU:
		assert_eq(icon.size(), PixelIcons.HUD_MENU_SIZE, "12 wierszy")
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.HUD_MENU_SIZE, "12 kolumn")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w legendzie" % ch)
	var img := PixelIcons.make_atlas(PixelIcons.HUD_MENU, PixelIcons.HUD_MENU_SIZE)
	assert_eq(img.get_size(), Vector2i(PixelIcons.HUD_MENU_SIZE * PixelIcons.HUD_MENU.size(), PixelIcons.HUD_MENU_SIZE),
			"atlas w jednym rzędzie")
	return true


## Ikona 12×12 mieści się w przycisku kolumny razem z ramką i przesunięciem po wciśnięciu.
func test_icon_fits_framed_button() -> bool:
	var owner := Rect2(Vector2(288, 16), Hud.ICON_BUTTON_SIZE)
	var at := PixelUi.icon_pos(owner, PixelIcons.HUD_MENU_SIZE)
	var icon := Rect2(at + Vector2(0, 1), Vector2(PixelIcons.HUD_MENU_SIZE, PixelIcons.HUD_MENU_SIZE))
	assert_true(owner.grow(-2).encloses(icon), "ikona wewnątrz ramki także wciśnięta")
	return true


## Wstęga z tytułem karty zaczyna się w panelu i wystaje ponad niego o RIBBON_RISE.
func test_ribbon_sits_on_panel_edge() -> bool:
	var panel := Rect2(60, 100, 200, 60)
	var r := PixelUi.ribbon_rect(panel, "Tartak poz. 2")
	assert_eq(r.position.y, panel.position.y - PixelUi.RIBBON_RISE, "wysunięta nad panel")
	assert_true(r.position.x > panel.position.x and r.end.x < panel.end.x, "w poziomie w panelu")
	return true


## Okienka (#673): wstęga z tytułem stoi pośrodku górnej krawędzi i nie wychodzi poza panel w poziomie.
func test_centered_ribbon_on_popup() -> bool:
	var box := Rect2(50, 60, 220, 60)
	var r := PixelUi.ribbon_rect(box, "Powiadomienia", true)
	assert_true(absf(r.get_center().x - box.get_center().x) <= 1.0, "wyśrodkowana")
	assert_eq(r.position.y, box.position.y - PixelUi.RIBBON_RISE, "na górnej krawędzi")
	assert_true(r.position.x > box.position.x and r.end.x < box.end.x, "w obrębie panelu")
	assert_eq(r.position, r.position.floor(), "w całych pikselach")
	return true


## Panele bez własnego pola epoki biorą materiał z PixelUi.theme_age; domyślnie epoka I.
func test_theme_age_defaults_to_first_age() -> bool:
	var saved := PixelUi.theme_age
	PixelUi.theme_age = 0
	assert_eq(PixelUi.frame_ramp(PixelUi.theme_age), PixelUi.frame_ramp(0), "epoka I")
	PixelUi.theme_age = saved
	return true


## Ikony bitwy 12×12 (#673): miecz, tarcza i korona ze znaków legendy; wstęga z ikoną robi na nią miejsce.
func test_battle_icons_and_ribbon_icon() -> bool:
	assert_eq(PixelIcons.BATTLE.size(), 4, "miecz, tarcza, korona i list")
	for icon: Array in PixelIcons.BATTLE:
		assert_eq(icon.size(), PixelIcons.HUD_MENU_SIZE, "12 wierszy")
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.HUD_MENU_SIZE, "12 kolumn")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w legendzie" % ch)
	var box := Rect2(50, 60, 220, 60)
	var plain := PixelUi.ribbon_rect(box, "Atak na zamek", true)
	var with_icon := PixelUi.ribbon_rect(box, "Atak na zamek", true, PixelIcons.BATTLE_SHIELD)
	assert_eq(with_icon.size.x, plain.size.x + PixelUi.RIBBON_ICON_W, "miejsce na ikonę")
	assert_true(absf(with_icon.get_center().x - box.get_center().x) <= 1.0, "nadal wyśrodkowana")
	return true


## Okienka bitwy dopasowują wysokość do tekstu (#673): krótki raport nie zostawia pustego pasa nad przyciskiem,
## najdłuższy nadal mieści się w oknie. Tekst okienka informacji stoi z dala od ramki.
func test_popups_fit_their_text() -> bool:
	var view := Vector2(320, 180)
	for n: int in [1, 3, ResultPanel.MAX_LINES]:
		var p := ResultPanel.panel_rect(view, n)
		var last := p.position.y + ResultPanel.LINES_Y + n * ResultPanel.LINE_STEP
		var button := ResultPanel.close_rect(view, n)
		assert_true(last <= button.position.y, "%d linii nad przyciskiem" % n)
		assert_true(button.position.y - last <= ResultPanel.BUTTON_GAP, "%d linii: bez pustego pasa" % n)
		assert_true(p.end.y <= view.y - Hud.BAR_H, "%d linii: okno nad paskiem" % n)
	assert_eq(ResultPanel.panel_rect(view).size, ResultPanel.SIZE, "domyślnie najwyższe okno")
	for n in DefenseNotice.MAX_LINES:
		var count := n + 1
		var p := DefenseNotice.panel_rect(view, count)
		var last := p.position.y + DefenseNotice.TEXT_Y + count * PixelFont.LINE
		var gap := DefenseNotice.ok_rect(view, count).position.y - last
		assert_eq(gap, float(DefenseNotice.TEXT_GAP), "%d linii: stały odstęp od przycisków" % count)
		assert_eq(DefenseNotice.target_at(DefenseNotice.ok_rect(view, count).get_center(), view, count),
				DefenseNotice.OK, "%d linii: trafienie OK" % count)
	assert_eq(DefenseNotice.panel_rect(view).size, DefenseNotice.SIZE, "domyślnie najwyższe okienko")
	assert_true(InfoPopup.PAD >= PixelUi.PANEL_BORDER + 6, "tekst informacji z dala od ramki")
	return true


## Każdy znak z ikoną w tekście to jeden token 7×7 z własnym wzorem ze znaków legendy.
func test_text_marks_have_icons() -> bool:
	assert_eq(PixelFont.MARKS.size(), PixelIcons.TEXT_MARKS.size(), "ikona dla każdego znaku")
	for i in PixelFont.MARKS.size():
		assert_eq(PixelFont.text_width(PixelFont.MARKS[i]), PixelIcons.RES_SIZE, "szerokość ikony %d" % i)
		var rows: Array = PixelIcons.TEXT_MARKS[i]
		assert_eq(rows.size(), PixelIcons.RES_SIZE, "wiersze ikony %d" % i)
		for row: String in rows:
			assert_eq(row.length(), PixelIcons.RES_SIZE, "szerokość wiersza ikony %d" % i)
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak %s w legendzie" % ch)
	return true


## Klepsydra przy czasie (#673): znak TIME_MARK to jeden token o szerokości ikony 7×7.
func test_hourglass_in_text() -> bool:
	var text := Hud.time_text(450000)
	assert_eq(text, PixelFont.TIME_MARK + Hud.format_time(450000), "klepsydra przed czasem")
	var toks := PixelFont.tokens(text)
	assert_eq(toks[0], PixelFont.TIME_MARK, "jeden token klepsydry")
	assert_eq(PixelFont.token_width(toks[0]), PixelIcons.RES_SIZE, "szerokość ikony")
	assert_eq(PixelFont.text_width(text), PixelIcons.RES_SIZE + 1 + PixelFont.text_width(Hud.format_time(450000)), "szerokość tekstu")
	return true
