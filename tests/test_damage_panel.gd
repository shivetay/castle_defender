extends TestCase
## Zniszczenia z karty Kasztelanii (#711): lista ruin po ataku PvP, nagłówek z czasem całej odbudowy, dotyk wiersza
## pokazuje budynek, a układ mieści się w 320×180.

@warning_ignore_start("integer_division")

const K := BuildingTypes.Kind
const B := Hud.CardButton
const T0 := 1_700_000_000_000
const HOUR := 3600 * 1000
const VIEW := Vector2(320, 180)
const LEFT := 12.0
const RIGHT := 308.0


## Zamek z `kinds` na pierwszych wolnych miejscach; zwraca [siatka, id w kolejności `kinds`].
func _castle(kinds: Array[int]) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var ids: Array[int] = []
	for kind in kinds:
		ids.append(_place(grid, kind))
	return [grid, ids]


func _place(grid: BuildGrid, kind: int) -> int:
	var size := BuildingTypes.size_of(kind)
	for y in range(2, grid.terrain.size - 4):
		for x in range(2, grid.terrain.size - 4):
			var r := Rect2i(Vector2i(x, y), size)
			if grid.can_place(r):
				grid.place(r, kind, 1)
				return grid.building_at(r.position)
	return 0


func test_rows_and_summary() -> bool:
	var castle := _castle([K.PALISADE, K.LUMBER_HUT, K.TOWER] as Array[int])
	var grid := castle[0] as BuildGrid
	var ids := castle[1] as Array[int]
	var ruins := Ruins.new()
	assert_true(DamagePanel.rows(ruins, grid, null, T0).is_empty(), "bez ataku pusto")
	assert_eq(DamagePanel.summary(ruins, T0), "Zamek cały", "nic nie jest zniszczone")
	ruins.add([ids[0], ids[2]] as Array[int], T0, 0)
	ruins.add([ids[1]] as Array[int], T0 - HOUR / 2, 0)
	var rows := DamagePanel.rows(ruins, grid, null, T0)
	var order: Array[int] = []
	for row in rows:
		order.append(int(row["id"]))
	assert_eq(order, [ids[1], ids[2], ids[0]] as Array[int], "najpierw budynki, najbliższe odbudowy, mury na końcu")
	assert_eq(rows[0]["name"], "Chata rębacza", "nazwa")
	assert_eq(rows[0]["percent"], "zniszczony w 50%", "stopień zniszczenia")
	assert_eq(rows[0]["time"], Hud.format_time(HOUR / 2), "czas do odbudowy")
	assert_eq(DamagePanel.summary(ruins, T0), "Ruiny: 3, zamek cały za %s" % Hud.format_time(HOUR), "liczy najdłuższą")
	assert_eq(DamagePanel.rows(ruins, grid, null, T0 + HOUR / 2).size(), 2, "odbudowana chata znika")
	assert_eq(DamagePanel.summary(ruins, T0 + HOUR), "Zamek cały", "po odbudowie")
	return true


func test_card_button() -> bool:
	assert_eq(Hud.card_buttons(false, true), [B.UPGRADE, B.DEMOLISH, B.CHECK, B.SEAL, B.DAMAGE, B.CLOSE] as Array[int],
			"Zniszczenia przed Zamknij")
	assert_true(not Hud.card_buttons().has(B.DAMAGE), "inne karty bez Zniszczeń")
	var at := Hud.card_rects(VIEW, false, true)[4].get_center()
	assert_eq(Hud.target_at(at, VIEW, LEFT, RIGHT, false, true, false, false, true), Hud.Target.CARD + B.DAMAGE,
			"dotyk trafia w Zniszczenia")
	return true


func test_layout_and_touch() -> bool:
	var inner := RankingPanel.panel_rect(VIEW, LEFT, RIGHT).grow(-PixelUi.PANEL_BORDER)
	var fit := DamagePanel.rows_fit(VIEW)
	assert_true(fit >= 5, "co najmniej 5 wierszy na stronie")
	for slot in fit:
		var r := DamagePanel.row_rect(LEFT, RIGHT, slot)
		assert_true(inner.encloses(r) and r.size.y >= 12, "wiersz %d: w panelu, cel ≥ 12 px" % slot)
		assert_eq(DamagePanel.target_at(r.get_center(), VIEW, LEFT, RIGHT, fit, 0), DamagePanel.Target.ROW + slot, "dotyk wiersza")
	var second := DamagePanel.row_rect(LEFT, RIGHT, 1).get_center()
	assert_eq(DamagePanel.target_at(second, VIEW, LEFT, RIGHT, 1, 0), DamagePanel.Target.PANEL, "puste miejsce listy")
	assert_eq(DamagePanel.target_at(second, VIEW, LEFT, RIGHT, fit + 1, fit), DamagePanel.Target.PANEL, "ostatnia strona ma 1 wiersz")
	var more := DamagePanel.more_rect(VIEW, RIGHT).get_center()
	assert_eq(DamagePanel.target_at(more, VIEW, LEFT, RIGHT, fit, 0), DamagePanel.Target.NONE, "bez Dalej, gdy się mieści")
	assert_eq(DamagePanel.target_at(more, VIEW, LEFT, RIGHT, fit + 1, 0), DamagePanel.Target.MORE, "Dalej")
	return true


func test_row_shows_building() -> bool:
	var castle := _castle([K.LUMBER_HUT] as Array[int])
	var id := (castle[1] as Array[int])[0]
	var ruins := Ruins.new()
	ruins.add([id] as Array[int], T0, 0)
	var panel := DamagePanel.new()
	var shown: Array[int] = []
	panel.focus_requested.connect(func(building: int) -> void: shown.append(building))
	panel.open(ruins, castle[0] as BuildGrid, null, Economy.new(T0), T0)
	panel.activate(DamagePanel.Target.PANEL)
	assert_true(panel.visible and shown.is_empty(), "dotyk panelu nic nie robi")
	panel.activate(DamagePanel.Target.ROW)
	assert_eq(shown, [id] as Array[int], "wiersz pokazuje budynek")
	assert_true(not panel.visible, "i zamyka ekran")
	panel.free()
	return true


func test_paging() -> bool:
	assert_eq(DamagePanel.page_start(0, 5, 12), 0, "początek")
	assert_eq(DamagePanel.page_start(10, 5, 8), 5, "lista się skróciła: ostatnia strona")
	assert_eq(DamagePanel.page_start(5, 5, 0), 0, "pusta lista")
	return true


## Każda nazwa budynku, także wikińska (#1215), mieści się obok procentu i najdłuższego czasu, po polsku i po angielsku.
func test_texts_fit() -> bool:
	Lang.load_translations()
	var r := DamagePanel.row_rect(LEFT, RIGHT, 0)
	for code: String in ["pl", "en"]:
		Lang.locale = code
		for text: String in [DamagePanel.TITLE, DamagePanel.INTACT, DamagePanel.SUMMARY, DamagePanel.PERCENT, DamagePanel.REBUILD_LABEL,
				"Ruiny odbudowane za %d Zł", "Za mało złota na odbudowę"]:
			assert_true(Lang.has_en(text), "EN dla „%s”" % text)
		assert_eq(PixelUi.cost_button_label(Lang.t(DamagePanel.REBUILD_LABEL), Ruins.rebuild_gold(Ages.COUNT - 1), DamagePanel.REBUILD_W),
				Lang.t(DamagePanel.REBUILD_LABEL), "%s: napis odbudowy mieści się z ceną" % code)
		var percent := PixelFont.text_width(Lang.t(DamagePanel.PERCENT) % 100)
		var time := PixelFont.text_width(Hud.format_time(6 * HOUR - 1))
		assert_true(DamagePanel.PERCENT_X + percent + DamagePanel.TEXT_GAP <= r.size.x - 3 - time, "%s: procent i czas" % code)
		for ruler: String in [Rulers.DEFAULT, Rulers.JARL]:
			UnitLook.own_ruler = ruler
			for kind in BuildingTypes.count():
				for level: int in [1, 6, 11, 16, 21, 26]:
					var building := BuildingLook.own_name(kind, null, level)
					assert_true(3 + PixelFont.text_width(building) + DamagePanel.TEXT_GAP <= DamagePanel.PERCENT_X,
							"%s: „%s” mieści się" % [code, building])
	UnitLook.own_ruler = ""
	Lang.locale = "pl"
	return true


## „Odbuduj od razu” (ADR 0255): tylko przy ruinach, obok Dalej i Wróć, bez nachodzenia; dotyk wysyła sygnał raz.
func test_rebuild_button() -> bool:
	var r := DamagePanel.rebuild_rect(VIEW, LEFT)
	assert_true(r.size.y >= 12 and not r.intersects(DamagePanel.more_rect(VIEW, RIGHT))
			and not r.intersects(DamagePanel.close_rect(VIEW, RIGHT)), "osobny przycisk")
	assert_eq(DamagePanel.target_at(r.get_center(), VIEW, LEFT, RIGHT, 1, 0), DamagePanel.Target.REBUILD, "dotyk przy ruinach")
	assert_eq(DamagePanel.target_at(r.get_center(), VIEW, LEFT, RIGHT, 0, 0), DamagePanel.Target.NONE, "bez ruin nie ma przycisku")
	var panel := DamagePanel.new()
	var got: Array[int] = []
	panel.rebuild_requested.connect(func() -> void: got.append(1))
	panel.open(Ruins.new(), BuildGrid.new(TerrainMap.generate(1337)), null, Economy.new(T0), T0)
	panel.activate(DamagePanel.Target.REBUILD)
	assert_eq(got.size(), 1, "sygnał")
	assert_true(panel.visible, "ekran zostaje")
	panel.free()
	return true
