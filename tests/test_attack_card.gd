extends TestCase
## Plan ataku w ramkach epoki (#673): medalion generała w lewym górnym rogu (okrąg z plakietką imienia, #597)
## i trzy linie obok na półprzezroczystym pasku, dymek premii z przyciskiem Zmień, Atakuj odsunięty od przycisków rozkazu, a kafelek
## oddziału ma znacznik stanu rozkazu.

const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const VIEW := Vector2(320, 180)


func test_card_holds_portrait_and_lines() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var card := AttackPanel.card_rect(b.x)
	assert_true(card.position.y >= Hud.BAR_H, "karta pod górnym paskiem")
	assert_true(card.end.x < Hud.column_rect(b.y, 0).position.x, "karta obok kolumny przycisków")
	assert_true(card.end.y < AttackPanel.panel_rect(VIEW, b.x, b.y).position.y, "karta nad dolnym panelem")
	var slot := AttackPanel.portrait_rect(b.x)
	assert_true(card.encloses(slot), "medalion w karcie")
	for i in 3:
		var line := Rect2(AttackPanel.card_line(b.x, i), Vector2(AttackPanel.card_text_w(b.x), PixelFont.LINE))
		assert_true(card.encloses(line), "linia %d w karcie" % i)
		assert_true(not line.intersects(slot), "linia %d obok medalionu" % i)
	var medal := GeneralCard.medal_rect(slot)
	var circle := Rect2(GeneralCard.circle_pos(medal), Vector2(GeneralCard.CIRCLE, GeneralCard.CIRCLE))
	var plate := GeneralCard.plate_rect(medal)
	assert_true(slot.encloses(medal), "medalion w miejscu portretu")
	assert_true(medal.encloses(circle) and medal.encloses(plate), "okrąg i plakietka w medalionie")
	assert_true(plate.intersects(circle), "plakietka na dolnym brzegu okręgu")
	assert_true(plate.end.y > circle.end.y, "plakietka wystaje pod okrąg")
	for name: String in Generals.GIVEN_NAMES + [GeneralCard.NONE_NAME]:
		assert_true(PixelFont.text_width(name) <= int(plate.size.x) - 2, "„%s” mieści się na plakietce" % name)
	assert_true(slot.size.x >= 12 and slot.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_eq(AttackPanel.target_at(slot.get_center(), VIEW, b.x, b.y, 2),
			AttackPanel.Target.GENERAL, "dotknięcie medalionu otwiera dymek")
	assert_eq(AttackPanel.target_at(AttackPanel.card_line(b.x, 0) + Vector2(2, 2), VIEW, b.x, b.y, 2),
			AttackPanel.Target.PANEL, "reszta karty nic nie robi i nie idzie do mapy")
	return true


## Dymek premii (#597): linie generała, „Atak bez generała” albo prośba o werbunek; mieści się na ekranie,
## a Zmień przełącza generała ataku i zostawia dymek otwarty.
func test_bubble_shows_bonuses_and_changes_general() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var gs := Generals.new()
	assert_eq(GeneralCard.lines(gs, -1, AttackPanel.NO_GENERAL), [GeneralCard.NO_ROSTER] as Array[String], "bez generałów")
	assert_true(not GeneralCard.can_change(gs), "bez generałów bez Zmień")
	var chief := Generals.General.new()
	chief.kind = Generals.Kind.CHIEF
	chief.level = 3
	chief.perk = Generals.Perk.HARDENED
	gs.roster.append(chief)
	assert_eq(GeneralCard.lines(gs, -1, AttackPanel.NO_GENERAL), [AttackPanel.NO_GENERAL] as Array[String], "bez wybranego")
	var lines := GeneralCard.lines(gs, Generals.Kind.CHIEF, AttackPanel.NO_GENERAL)
	assert_eq(lines, ["Aren, Wódz drużyny, poz. 3", "Specjalizacja: atak", Generals.MAIN_PERKS[0],
			"Zaprawieni: Piechota +8% życia"] as Array[String], "premie generała")
	var panel := AttackPanel.new()
	panel.generals = gs
	panel.activate(AttackPanel.Target.GENERAL)
	assert_true(panel.bubble, "okrąg otwiera dymek")
	panel.activate(AttackPanel.Target.CHANGE)
	assert_eq(gs.attack_kind, Generals.Kind.CHIEF, "Zmień wybiera kolejnego generała")
	assert_true(panel.bubble, "dymek zostaje otwarty")
	panel.activate(AttackPanel.Target.CHANGE)
	assert_eq(gs.attack_kind, -1, "po ostatnim znów bez generała")
	panel.free()
	for j in Generals.count() * 4:  # każdy generał z każdym perkiem swojego tematu
		@warning_ignore("integer_division")
		var k := j / 4
		var g := Generals.new()
		var gen := Generals.General.new()
		gen.kind = k
		gen.level = Generals.MAX_LEVEL
		gen.perk = Generals.perks_for(k, 3)[j % 4]
		g.roster.append(gen)
		g.attack_kind = k
		var box := AttackPanel.bubble_rect(b.x, g)
		assert_true(Rect2(Vector2.ZERO, VIEW).encloses(box), "dymek %d na ekranie" % k)
		assert_true(box.end.x < Hud.column_rect(b.y, 0).position.x, "dymek %d obok kolumny przycisków" % k)
		var change := GeneralCard.change_rect(box)
		for i in GeneralCard.lines(g, k, AttackPanel.NO_GENERAL).size():
			var text := GeneralCard.lines(g, k, AttackPanel.NO_GENERAL)[i]
			assert_true(PixelFont.text_width(text) <= GeneralCard.line_w(), "„%s” mieści się w dymku" % text)
			var line := Rect2(GeneralCard.line_pos(box, i), Vector2(GeneralCard.line_w(), PixelFont.LINE))
			assert_true(not line.intersects(change), "linia %d nad przyciskiem Zmień" % i)
		assert_true(box.grow(-PixelUi.PANEL_BORDER).encloses(change), "Zmień w dymku")
	return true


func test_card_texts_fit() -> bool:
	var w := AttackPanel.card_text_w(Hud.CORNER_INSET)
	assert_eq(GeneralCard.short_name(null, -1), GeneralCard.NONE_NAME, "bez generałów")
	assert_eq(GeneralCard.short_name(Generals.new(), 0), GeneralCard.NONE_NAME, "pusty dwór")
	for text: String in ["Bez zwiadu", "Zwiad nieudany", "Zwiad 100%", "Zwiad: część"]:
		assert_true(PixelFont.text_width(text) + AttackPanel.CARD_ICON_W <= w, "„%s” z ikoną mieści się" % text)
	return true


func test_attack_button_set_apart() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var attack := AttackPanel.COLUMN.find(AttackPanel.Target.ATTACK)
	var above := AttackPanel.column_button_rect(b.y, attack - 1)
	var r := AttackPanel.column_button_rect(b.y, attack)
	assert_eq(r.position.y - above.end.y, Hud.column_rect(b.y, attack).position.y - Hud.column_rect(b.y, attack - 1).end.y
			+ AttackPanel.ATTACK_GAP, "Atakuj odsunięty o ATTACK_GAP")
	var last := AttackPanel.column_button_rect(b.y, AttackPanel.COLUMN.size() - 1)
	assert_true(last.end.y < AttackPanel.panel_rect(VIEW, b.x, b.y).position.y, "Wróć nad dolnym panelem")
	assert_eq(AttackPanel.target_at(r.get_center(), VIEW, b.x, b.y, 2), AttackPanel.Target.ATTACK, "dotknięcie Atakuj")
	return true


## Stan na kafelku: gotowy z celem, bez celu nic, problem oddziału na czerwono, a reguła całego planu
## (tu Wyłom bez celu) nie barwi innych oddziałów.
func test_order_state() -> bool:
	var plan := AttackPlan.new()
	var units: Array[int] = [U.AXE_WARRIOR, U.PEASANT, U.AXE_WARRIOR]
	AttackPlanner.fit_plan(plan, 3, units)
	var o1 := plan.order_for(1)
	o1.target = Vector2i(10, 10)
	var age := Ages.COUNT - 1
	assert_eq(AttackPanel.order_state(o1, 3, age, null, units), 1, "z celem: gotowy")
	var o2 := plan.order_for(2)
	o2.target = AttackPlan.NO_TARGET
	assert_eq(AttackPanel.order_state(o2, 3, age, null, units), 0, "bez celu: bez znacznika")
	o2.manoeuvre = M.BREACH
	assert_eq(AttackPanel.order_state(o2, 3, age, null, units), -1, "Wyłom bez celu: problem")
	assert_eq(AttackPanel.order_state(o1, 3, age, null, units), 1, "cudzy problem nie barwi oddziału")
	assert_eq(AttackPanel.order_state(null, 3, age, null, units), 0, "bez rozkazu")
	assert_eq(AttackPanel.order_state(o1, 3, age, null, units), AttackPanel.order_state(o1, 3, age, null, units),
			"ten sam plan, ten sam stan")
	return true


## Opis w dolnym panelu ma nazwę jednostki wybranego oddziału i mieści się obok startu i odwrotu.
func test_info_title_names_unit() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var info := AttackPanel.info_rect(VIEW, b.x, b.y)
	var o := AttackPlan.Order.new()
	o.squad = 1
	assert_eq(AttackPanel.info_title(o, [[U.AXE_WARRIOR, 8]]), "1. %s: %s" % [UnitTypes.SHORT_NAMES[U.AXE_WARRIOR],
			AttackPlan.MANOEUVRE_NAMES[o.manoeuvre]], "numer, jednostka i manewr")
	assert_eq(AttackPanel.info_title(o, []), "1. %s" % AttackPlan.MANOEUVRE_NAMES[o.manoeuvre], "bez oddziału: sam manewr")
	o.squad = 9
	o.escort = 9
	o.start = AttackPlan.Start.AFTER_SQUAD
	o.start_value = 9
	o.retreat_percent = 100
	var army := []
	for i in 9:
		army.append([U.AXE_WARRIOR, 1])
	for u in UnitTypes.count():
		army[8] = [u, 99]
		for m in AttackPlan.MANOEUVRE_NAMES.size():
			o.manoeuvre = m
			var left := PixelFont.text_width(AttackPanel.info_title(o, army))
			var right := PixelFont.text_width(AttackPanel.info_right(o, int(info.size.x) - AttackPanel.INFO_GAP - left))
			assert_true(left + right + AttackPanel.INFO_GAP <= info.size.x, "„%s” obok startu i odwrotu (%d > %d)"
					% [AttackPanel.info_title(o, army), left + right + AttackPanel.INFO_GAP, info.size.x])
	assert_eq(AttackPanel.info_right(o, 1000), AttackPlanner.describe(o)[1], "gdy jest miejsce: pełny napis")
	return true
