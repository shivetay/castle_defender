extends TestCase
## Podświetlenie budynków jednego rodzaju (#1224): wybór budynków, przycisk na karcie i w panelu budowy, kamera.

const K := BuildingTypes.Kind
const B := Hud.CardButton
const VIEW := Vector2(320, 180)
const LEFT := 12.0
const RIGHT := 308.0


func _grid() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, 1)
	for i in 3:
		grid.place(grid.spot_around(grid.buildings[grid.manor_id()], K.LUMBER_HUT, 20), K.LUMBER_HUT, i)
	return grid


func test_ids_of_kind() -> bool:
	var grid := _grid()
	var ids := KindHighlight.ids_of(grid, K.LUMBER_HUT)
	assert_eq(ids.size(), 3, "trzy chaty, także plac budowy")
	for id in ids:
		assert_eq(grid.kinds[id], int(K.LUMBER_HUT), "sam wybrany rodzaj")
		assert_true(KindHighlight.bounds_of(grid, ids).encloses(Rect2(Vector2(grid.buildings[id].position * TerrainMap.CELL),
				Vector2(grid.buildings[id].size * TerrainMap.CELL))), "obszar obejmuje budynek")
	assert_true(KindHighlight.ids_of(grid, K.QUARRY).is_empty(), "nic nie stoi: pusto")
	assert_eq(KindHighlight.bounds_of(grid, []), Rect2(), "pusty obszar")
	return true


func test_wall_elements_are_not_shown() -> bool:
	for kind in BuildPanel.UNCOUNTED_KINDS:
		assert_true(not KindHighlight.can_show(kind), "bez pokazywania: %s" % BuildingTypes.name_of(kind))
	assert_true(KindHighlight.can_show(K.LUMBER_HUT) and KindHighlight.can_show(K.TOWER), "budynki i baszty tak")
	return true


func test_tag_text() -> bool:
	assert_eq(KindHighlight.tag_text(K.LUMBER_HUT, 3), "3", "poziom epoki I")
	assert_eq(KindHighlight.tag_text(K.LUMBER_HUT, 7), "II.2", "poziom epoki II")
	assert_eq(KindHighlight.tag_text(K.LUMBER_HUT, 0), "", "plac budowy bez poziomu")
	assert_eq(KindHighlight.tag_text(K.DECOY_TOWER, 1), "", "rodzaj bez poziomów")
	return true


func test_show_and_clear() -> bool:
	var h := KindHighlight.new()
	h.grid = _grid()
	assert_true(not h.is_active(), "na początku wyłączone")
	h.show_kind(K.LUMBER_HUT)
	h.refresh(50)
	assert_true(h.is_active(), "włączone")
	h.clear()
	assert_true(not h.is_active(), "wyłączone")
	h.free()
	return true


func test_card_button() -> bool:
	var buttons := Hud.card_buttons(false, false, false, false, false, false, false, true)
	assert_eq(buttons, [B.UPGRADE, B.DEMOLISH, B.SHOW_ALL, B.CLOSE] as Array[int], "lupa przed Zamknij")
	assert_true(not Hud.card_buttons().has(B.SHOW_ALL), "jedyny budynek rodzaju: bez lupy")
	var hud := Hud.new()
	hud.card_show_all = true
	hud.show_card("Chata", "", true, false, true)
	var rects := Hud.card_rects(VIEW, false, false, false, false, false, false, false, true)
	assert_eq(Hud.target_at(rects[2].get_center(), VIEW, LEFT, RIGHT, false, true, false, false, false, false, false, false,
			false, false, false, false, false, false, true), Hud.Target.CARD + B.SHOW_ALL, "dotyk trafia w lupę")
	var fired: Array[int] = []
	hud.show_all_pressed.connect(func() -> void: fired.append(1))
	hud._activate(Hud.Target.CARD + B.SHOW_ALL)
	assert_eq(fired.size(), 1, "sygnał")
	hud.free()
	return true


func test_panel_button() -> bool:
	var panel := BuildPanel.new()
	panel.selected = K.LUMBER_HUT
	assert_true(not panel.shows_show(), "nic nie stoi: bez Pokaż")
	panel.built_kinds = {1: K.LUMBER_HUT}
	assert_true(panel.shows_show(), "stoi jedna: Pokaż")
	var shown: Array[int] = []
	panel.show_requested.connect(func(kind: int) -> void: shown.append(kind))
	panel._activate(BuildPanel.Target.SHOW)
	assert_eq(shown, [int(K.LUMBER_HUT)] as Array[int], "sygnał z rodzajem")
	assert_true(not panel.visible, "panel się chowa")
	panel.selected = K.PALISADE
	panel.built_kinds = {1: K.PALISADE}
	assert_true(not panel.shows_show(), "palisada bez Pokaż")
	panel.selected = K.LUMBER_HUT
	panel.category = BuildPanel.TROPHY_TAB
	assert_true(not panel.shows_show(), "Trofea bez Pokaż")
	panel.free()
	return true


## Pokaż mieści się w ramce szczegółów i nie zachodzi na tytuł, stan ani dolny rząd, po polsku i po angielsku.
func test_panel_button_fits() -> bool:
	var width := int(RIGHT - LEFT) - 2 * BuildPanel.TEXT_IN
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		if locale == "en":
			Lang.load_translations()
		var r := BuildPanel.show_rect(VIEW, LEFT, RIGHT)
		var box := BuildPanel.detail_box(VIEW, LEFT, RIGHT)
		assert_true(r.size.x >= 12 and r.size.y >= 12, "%s: cel ≥ 12×12" % locale)
		assert_true(box.encloses(r) and r.end.x <= box.end.x - PixelUi.PANEL_BORDER, "%s: w ramce" % locale)
		assert_true(not r.intersects(BuildPanel.close_rect(VIEW, RIGHT)), "%s: nad Zamknij" % locale)
		assert_true(PixelFont.text_width(Lang.t(BuildPanel.SHOW_LABEL)) <= r.size.x - 4, "%s: napis" % locale)
		var reserve := int(RIGHT - BuildPanel.TEXT_IN - r.position.x) + 3
		var state := Lang.t(BuildPanel.LIMIT_LABEL) % [12, 12]
		for kind: int in BuildingTypes.Kind.values():
			if not KindHighlight.can_show(kind) or BuildingTypes.category(kind) < 0:
				continue
			var title := BuildPanel.detail_lines(kind, null, null, width, RulerPerks.Perk.NONE, 0, 0, 1, "", state, reserve)[0] as Array
			var title_end := LEFT + BuildPanel.TEXT_IN + PixelFont.text_width(title[0] as String)
			assert_true(title_end <= r.position.x - 3 - PixelFont.text_width(state), "%s: „%s” obok stanu" % [locale, title[0]])
	Lang.locale = "pl"
	return true


func test_camera_shows_all() -> bool:
	var inset := Vector2(36, 18)
	var cam := PanZoomCamera.new()
	cam.view_size_override = VIEW
	cam.look_at_world(Vector2(256, 256))
	var start := cam.position
	cam.show_rect(Rect2(240, 240, 40, 40), inset)
	assert_eq(cam.position, start, "widać wszystko: kamera stoi")
	cam.show_rect(Rect2(200, 340, 40, 40), inset)
	assert_eq(cam.position, Vector2(220, 360), "poza widokiem: na środek")
	assert_eq(cam.zoom_level, 100, "mieści się: ten sam zoom")
	cam.show_rect(Rect2(100, 150, 300, 200), inset)
	assert_eq(cam.zoom_level, 50, "rozrzucone budynki: oddalenie")
	assert_eq(PanZoomCamera.fit_level(Vector2(9999, 9999), VIEW, 200), 50, "najwyżej do 0,5×")
	cam.free()
	return true
