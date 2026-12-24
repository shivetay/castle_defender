extends TestCase
## Obrona w ramkach epoki (#673): dolny panel trzyma opis i kafelki nad paskiem komunikatu i pod kolumną
## przycisków, dotknięcie panelu poza kafelkami nie idzie do mapy, a pułapki mają koszt „masz/trzeba”,
## który mieści się obok nazwy i stanu, i napis kafelka obok kłódki.

const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)


func test_bottom_panel_holds_description_and_tiles() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var panel := DefensePanel.panel_rect(VIEW, b.x, b.y)
	var inner := panel.grow(-PixelUi.PANEL_BORDER)
	assert_true(inner.encloses(AttackPanel.info_rect(VIEW, b.x, b.y)), "opis w ramce panelu")
	var fit := DefensePanel.tiles_shown(b.x, b.y, 6)
	for slot in fit:
		assert_true(inner.encloses(DefensePanel.tile_rect(VIEW, b.x, slot)), "kafelek %d w ramce panelu" % slot)
	for k in TrapConfig.count():
		assert_true(inner.encloses(DefensePanel.tile_rect(VIEW, b.x, k)), "kafelek pułapki %d w ramce" % k)
	assert_true(panel.end.y <= VIEW.y - Hud.BAR_H, "panel nad paskiem komunikatu")
	for traps in [false, true]:
		for i in DefensePanel.column(traps).size():
			assert_true(Hud.column_rect(b.y, i).end.y < panel.position.y, "kolumna nad panelem")
	return true


func test_panel_taps_do_not_reach_map() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var panel := DefensePanel.panel_rect(VIEW, b.x, b.y)
	var info := AttackPanel.info_rect(VIEW, b.x, b.y)
	assert_eq(DefensePanel.target_at(info.get_center(), VIEW, b.x, b.y, 3, 0), DefensePanel.Target.PANEL,
			"dotknięcie opisu zostaje w panelu")
	assert_eq(DefensePanel.target_at(DefensePanel.tile_rect(VIEW, b.x, 0).get_center(), VIEW, b.x, b.y, 3, 0),
			DefensePanel.Target.SQUAD, "kafelek dalej wybiera oddział")
	assert_eq(DefensePanel.target_at(Vector2(panel.get_center().x, panel.position.y - 2), VIEW, b.x, b.y, 3, 0),
			DefensePanel.Target.NONE, "nad panelem mapa")
	var p := DefensePanel.new()
	var army := [[U.PEASANT, 2]]
	var ids: Array[int] = [1]
	p.open(DefensePlan.new(), army, ids)
	p.activate(DefensePanel.Target.PANEL)
	assert_eq(p.selected, 0, "panel nic nie zmienia")
	assert_true(not p.trap_mode, "i nie przełącza trybu")
	p.free()
	return true


## Koszt pułapki to surowce z TrapConfig.COST i towary z GOODS_COST, „masz” z gospodarki i magazynu.
func test_trap_items_have_and_need() -> bool:
	var e := Economy.new(0)
	var g := Goods.new(0)
	for k in TrapConfig.count():
		var items := DefensePanel.trap_items(k, e, g)
		var res := 0
		var goods := 0
		for item: Array in items:
			if item[0]:
				res += 1
				assert_eq(int(item[3]), int(TrapConfig.COST[k][int(item[1])]), "pułapka %d: koszt surowca" % k)
				assert_eq(int(item[2]), e.amounts[int(item[1])], "pułapka %d: masz z gospodarki" % k)
			else:
				goods += 1
				assert_eq(int(item[3]), int((TrapConfig.GOODS_COST[k] as Dictionary)[int(item[1])]), "pułapka %d: towar" % k)
		var nonzero := 0
		for c: int in TrapConfig.COST[k]:
			if c > 0:
				nonzero += 1
		assert_eq(res, nonzero, "pułapka %d: każdy surowiec kosztu" % k)
		assert_eq(goods, (TrapConfig.GOODS_COST[k] as Dictionary).size(), "pułapka %d: każdy towar" % k)
	return true


## Opis pułapki: nazwa, rząd kosztu (z nazwami towarów albo bez, gdy się nie mieszczą) i stan po prawej.
func test_trap_line_and_tiles_fit() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var info := AttackPanel.info_rect(VIEW, b.x, b.y)
	var e := Economy.new(0)
	var g := Goods.new(0)
	var state_w := maxi(PixelFont.text_width("zablokowana"), PixelFont.text_width("20/20"))
	for k in TrapConfig.count():
		var room := int(info.size.x) - 4 - PixelFont.text_width(TrapConfig.NAMES[k]) - 2 * DefensePanel.TRAP_GAP - state_w
		var row := RecruitPanel.requirement_row_width(DefensePanel.trap_items(k, e, g), false)
		assert_true(row <= room, "pułapka %d: koszt mieści się (%d > %d)" % [k, row, room])
		var tile := DefensePanel.tile_rect(VIEW, b.x, k)
		var name_left := DefensePanel.TILE_IN + PixelIcons.RES_SIZE + 1
		assert_true(name_left + PixelFont.text_width(TrapConfig.SHORT_NAMES[k]) <= tile.size.x - DefensePanel.TILE_IN,
				"„%s” mieści się obok kłódki" % TrapConfig.SHORT_NAMES[k])
	return true
