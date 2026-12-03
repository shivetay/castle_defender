extends TestCase
## Plan ataku w ramkach epoki (#673): karta generała w lewym górnym rogu z pustą ramką portretu i czterema
## liniami, Atakuj odsunięty od przycisków rozkazu, a kafelek oddziału ma znacznik stanu rozkazu.

const U := UnitTypes.Unit
const M := AttackPlan.Manoeuvre
const VIEW := Vector2(320, 180)


func test_card_holds_portrait_and_lines() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var card := AttackPanel.card_rect(b.x)
	var inner := card.grow(-PixelUi.PANEL_BORDER)
	assert_true(card.position.y >= Hud.BAR_H, "karta pod górnym paskiem")
	assert_true(card.end.x < Hud.column_rect(b.y, 0).position.x, "karta obok kolumny przycisków")
	assert_true(card.end.y < AttackPanel.panel_rect(VIEW, b.x, b.y).position.y, "karta nad dolnym panelem")
	assert_true(inner.encloses(AttackPanel.portrait_rect(b.x)), "portret w ramce karty")
	for i in 4:
		var line := Rect2(AttackPanel.card_line(b.x, i), Vector2(AttackPanel.card_text_w(b.x), PixelFont.LINE))
		assert_true(inner.encloses(line), "linia %d w ramce karty" % i)
		assert_true(not line.intersects(AttackPanel.portrait_rect(b.x)), "linia %d obok portretu" % i)
	assert_eq(AttackPanel.target_at(AttackPanel.portrait_rect(b.x).get_center(), VIEW, b.x, b.y, 2),
			AttackPanel.Target.GENERAL, "dotknięcie karty wybiera generała")
	return true


func test_card_texts_fit() -> bool:
	var w := AttackPanel.card_text_w(Hud.CORNER_INSET)
	assert_eq(AttackPanel.card_name(null), AttackPanel.NO_GENERAL, "bez generałów")
	assert_eq(AttackPanel.card_name(Generals.new()), AttackPanel.NO_GENERAL, "pusty dwór")
	assert_true(PixelFont.text_width(AttackPanel.NO_GENERAL) <= w, "„Bez generała” mieści się")
	for name: String in Generals.SHORT_NAMES:
		assert_true(PixelFont.text_width("%s, poz. 10" % name) <= w, "„%s” mieści się na karcie" % name)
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
## (Wóz bez trasy) nie barwi innych oddziałów.
func test_order_state() -> bool:
	var plan := AttackPlan.new()
	var units: Array[int] = [U.AXE_WARRIOR, U.PEASANT, U.WAGON]
	AttackPlanner.fit_plan(plan, 3, units)
	var o1 := plan.order_for(1)
	o1.target = Vector2i(10, 10)
	var age := Ages.COUNT - 1
	assert_eq(AttackPanel.order_state(o1, 3, age, null, units), 1, "z celem: gotowy")
	var o2 := plan.order_for(2)
	o2.target = AttackPlan.NO_TARGET
	assert_eq(AttackPanel.order_state(o2, 3, age, null, units), 0, "bez celu: bez znacznika")
	assert_eq(AttackPanel.order_state(plan.order_for(3), 3, age, null, units), -1, "Wóz bez trasy: problem")
	o2.manoeuvre = M.BREACH
	assert_eq(AttackPanel.order_state(o2, 3, age, null, units), -1, "Wyłom bez celu: problem")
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
