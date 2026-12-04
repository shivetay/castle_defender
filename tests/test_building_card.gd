extends TestCase
## Karta budynku (#770): bez przycisków, które nigdy nie zadziałają (Ulepsz bez poziomów, Rozbierz przy
## budynkach unikalnych), bez Szkol na budynkach wojskowych, krzyżyk Zamknij na karcie Strażnicy i „?”
## z okienkiem jednostek budynku do epoki gracza.

const MAIN := preload("res://scripts/main.gd")
const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const B := Hud.CardButton
const VIEW := Vector2(320, 180)
const CARD_ICON_LABELS: Array[String] = ["Ulepsz", "Rozbierz", "Anuluj", "Na pewno", "Zamknij", "Statystyki",
		"Generałowie"]


func test_unique_building_has_no_demolish() -> bool:
	var manor := Hud.card_buttons(true, false, false, false, false, true, true)
	assert_eq(manor, [B.UPGRADE, B.RECRUIT, B.STATS, B.CLOSE] as Array[int], "Dwór bez Rozbierz")
	assert_true(Hud.card_buttons(true, false, false, false, false, true).has(B.DEMOLISH),
			"Dwór w budowie: Anuluj na miejscu Rozbierz")
	assert_true(Hud.card_buttons().has(B.DEMOLISH), "zwykły budynek: Rozbierz")
	var rects := Hud.card_rects(VIEW, true, false, false, false, false, true, true)
	assert_eq(rects.size(), 4, "cztery przyciski")
	assert_eq(Hud.target_at(rects[1].get_center(), VIEW, 12, 308, false, true, true, false, false, false, false,
			false, false, false, false, true, true), Hud.Target.CARD + B.RECRUIT, "drugi przycisk to Generałowie")
	return true


func test_notice_board_card_is_plain() -> bool:
	assert_true(MAIN.plain_card(K.NOTICE_BOARD, false), "Tablica: sam Zamknij")
	assert_true(not MAIN.plain_card(K.NOTICE_BOARD, true), "Tablica w budowie: Anuluj")
	for kind in BuildingTypes.Kind.values():
		if not BuildingTypes.has_levels(kind) and kind != K.WATCHTOWER and kind != K.MARKET:
			assert_true(MAIN.plain_card(kind, false), "bez poziomów, bez Ulepsz: %s" % BuildingTypes.name_of(kind))
	return true


func test_watchtower_close_is_icon() -> bool:
	var rects := Hud.card_rects(VIEW, false, true)
	var buttons := Hud.card_buttons(false, true)
	assert_eq(buttons[-1], B.CLOSE, "Zamknij na końcu")
	assert_eq(rects[-1].size, Hud.STATS_BUTTON_SIZE, "krzyżyk w węższym przycisku")
	assert_eq(rects[0].size, Hud.BUTTON_SIZE, "Oblężenie z napisem")
	for i in rects.size():
		assert_true(rects[i].size.x >= 12 and rects[i].size.y >= 12, "cel ≥ 12×12")
		assert_true(rects[i].position.x >= 12 and rects[i].end.x <= VIEW.x - 12, "w treści ekranu")
		if i > 0:
			assert_true(rects[i].position.x >= rects[i - 1].end.x, "bez nakładania")
	return true


## Ulepsz, Rozbierz, Generałowie i Zamknij to ikony na każdej karcie (#770); Sprawdź, Domknij, Sklep i przyciski
## Strażnicy mają napisy.
func test_icon_buttons() -> bool:
	for b in [B.UPGRADE, B.DEMOLISH, B.RECRUIT, B.CLOSE, B.STATS]:
		assert_true(Hud.card_icon(b), "ikona: %d" % b)
		assert_eq(Hud.card_button_size(b), Hud.STATS_BUTTON_SIZE, "węższy przycisk: %d" % b)
	for b in [B.SIEGE, B.ATTACK, B.RANKING, B.CHECK, B.SEAL, B.SHOP]:
		assert_true(not Hud.card_icon(b), "napis: %d" % b)
	assert_eq(PixelIcons.ACTION.size(), PixelIcons.ACTION_GENERALS + 1, "ikony Ulepsz, Rozbierz i Generałowie w atlasie")
	var rects := Hud.card_rects(VIEW, false, false, true)
	for i in rects.size():
		assert_true(rects[i].size.x >= 12 and rects[i].size.y >= 12, "cel ≥ 12×12")
		if i > 0:
			assert_true(rects[i].position.x >= rects[i - 1].end.x, "bez nakładania")
	# dymek najbardziej lewego przycisku (Ulepsz) zostaje na ekranie
	var left := Hud.card_rects(VIEW)[0]
	for label in CARD_ICON_LABELS:
		assert_true(left.position.x - PixelFont.text_width(label) - 8 - PixelUi.TIP_GAP >= 0, "dymek na ekranie")
	return true


func test_help_rect_in_card_corner() -> bool:
	var panel := Hud.card_panel(VIEW, 2)
	var help := Hud.card_help_rect(panel)
	assert_true(help.size.x >= 12 and help.size.y >= 12, "cel ≥ 12×12")
	assert_true(panel.grow(-PixelUi.PANEL_BORDER + 1).encloses(help), "w ramce karty")
	assert_true(help.end.x > panel.end.x - 20 and help.position.y < panel.position.y + 8, "prawy górny róg")
	for r in Hud.card_rects(VIEW):
		assert_true(not r.intersects(help), "nie zachodzi na przyciski")
	var status := "poziom 5/5, epoka IV"
	assert_true(panel.position.x + 5 + PixelFont.text_width("Strzelnica") + 8 + PixelFont.text_width(status)
			<= help.position.x - 3, "status mieści się obok „?”")
	return true


func test_unit_chains_up_to_player_age() -> bool:
	assert_eq(InfoPopup.unit_chains(K.ARCHERY_RANGE, 0), [[U.ARCHER]], "epoka I: Łucznik")
	assert_eq(InfoPopup.unit_chains(K.ARCHERY_RANGE, 1), [[U.ARCHER, U.REFLEX_ARCHER]], "epoka II: bez Kusznika")
	assert_eq(InfoPopup.unit_chains(K.ARCHERY_RANGE, 3), [[U.ARCHER, U.REFLEX_ARCHER], [U.CROSSBOWMAN, U.ARQUEBUSIER]],
			"epoka IV: dwa łańcuchy")
	assert_true(not InfoPopup.has_units(K.FORGE, 1), "Kuźnia w epoce II nic nie szkoli")
	assert_true(InfoPopup.has_units(K.FORGE, 2), "Kuźnia w epoce III: machiny")
	assert_true(not InfoPopup.has_units(K.LUMBER_HUT, 3), "Chata drwala bez „?”")
	for age in Ages.COUNT:
		for chain: Array in InfoPopup.unit_chains(K.BARRACKS, age):
			for u: int in chain:
				assert_true(UnitTypes.age(u) <= age, "bez jednostek z późniejszych epok")
	return true


## Okienko mieści każdy budynek w każdej epoce: pozycje w szerokości treści, wiersze pod paskami HUD.
func test_unit_layout_fits() -> bool:
	var width := InfoPopup.WIDTH - 2 * InfoPopup.PAD
	var kinds := {}
	for u in UnitTypes.count():
		kinds[UnitTypes.building(u)] = true
	for kind: int in kinds:
		for age in Ages.COUNT:
			var layout := InfoPopup.unit_layout(InfoPopup.unit_chains(kind, age), width)
			assert_true(InfoPopup.unit_lines(InfoPopup.layout_rows(layout)) <= InfoPopup.max_lines(VIEW),
					"%s, epoka %d: wiersze się mieszczą" % [BuildingTypes.name_of(kind), age])
			for item: Array in layout:
				assert_true(int(item[1]) + InfoPopup.unit_width(int(item[0])) <= width,
						"%s mieści się w szerokości" % UnitTypes.unit_name(int(item[0])))
	var layout := InfoPopup.unit_layout([[U.ARCHER, U.REFLEX_ARCHER]], width)
	assert_eq(layout.size(), 2, "dwie pozycje")
	assert_true(bool((layout[1] as Array)[3]), "strzałka przed następcą")
	assert_eq(InfoPopup.units_title(K.ARCHERY_RANGE), "Strzelnica: jednostki", "tytuł")
	return true
