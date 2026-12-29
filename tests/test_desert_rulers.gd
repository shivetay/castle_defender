extends TestCase
## Władcy pustyni Saladyn i Al-Mansur (#1405, ADR 0250): identyfikatory jak na serwerze, wybór do nowego zamku jak
## u wikingów, ostrokół dozwolony.

const MIGRATION := "res://supabase/migrations/20270708100000_desert_rulers.sql"
const EDGE := "res://supabase/functions/rulers/index.ts"
const VIEW := Vector2(320, 180)


func _state(extra: Dictionary = {}) -> RulerNet.State:
	var d := {"now": 1_800_000_000, "vikings": ["mansur", "saladyn"], "castle": null, "new_castle": true}
	d.merge(extra, true)
	return RulerNet.parse_state(d)


func test_ids_match_server() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var edge := FileAccess.get_file_as_string(EDGE)
	assert_eq(Rulers.CASTLE_RULERS.slice(7), Rulers.DESERT, "na końcu katalogu")
	assert_true(sql.contains("array['%s']" % "', '".join(Rulers.CASTLE_RULERS)), "kolejność w migracji")
	for id in Rulers.DESERT:
		var at := Rulers.CASTLE_RULERS.find(id)
		assert_true(sql.contains("('ruler', %d, 'Władcy', 'Władcy pustyni', '%s'" % [at, Rulers.NAMES[id]]), "%s: katalog" % id)
		assert_true(edge.contains("\"%s\"" % id), "%s: Edge Function" % id)
		assert_true(Rulers.is_known(id) and Rulers.is_castle_ruler(id), "%s znany" % id)
		assert_true(not Rulers.is_viking(id) and not Rulers.is_seasonal(id) and not Rulers.is_tester(id), "%s osobno" % id)
		assert_eq(Rulers.portrait_item(id, 0), -1, "%s: jeden portret, bez numeru" % id)
	return true


func test_palisade_allowed() -> bool:
	for id in Rulers.DESERT:
		for level: int in [1, 10, 11]:
			assert_true(not Rulers.forbids(id, BuildingTypes.Kind.PALISADE, level), "%s stawia ostrokół %d" % [id, level])
	return true


func test_state_and_choices() -> bool:
	var s := _state()
	assert_eq(s.new_castle_choices(), [Rulers.DEFAULT] + Rulers.DESERT, "wybór do nowego zamku w stałej kolejności")
	assert_eq(s.choices(), [Rulers.DEFAULT] as Array[String], "na starcie sezonu ich nie ma")
	s = _state({"castle": "saladyn", "new_castle": false})
	assert_eq(s.castle, Rulers.SALADYN, "władca zamku")
	assert_true(s.viking_choices().is_empty(), "w trakcie zamku bez wyboru")
	return true


## Ekran nowego zamku: wybór wymaga serwera, a nazwy mieszczą się w obu językach.
func test_new_castle_screen() -> bool:
	var p := NewSeasonPanel.new()
	p.open_new_castle(_state())
	for id in Rulers.DESERT:
		p.selected = id
		assert_true(p.needs_server(), "%s tylko z serwerem" % id)
	p.free()
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id in Rulers.DESERT:
			assert_true(PixelFont.text_width(Rulers.ruler_name(id)) <= NewSeasonPanel.text_width(), "%s: nazwa %s" % [locale, id])
	Lang.locale = "en"
	assert_eq(Rulers.ruler_name(Rulers.SALADYN), "Saladin", "nazwa po angielsku")
	Lang.locale = was
	return true


## Gracz ze wszystkimi władcami: rząd mieści się w panelu, a każdy portret da się dotknąć i jego twarz jest odsłonięta.
func test_full_row_fits() -> bool:
	var box := NewSeasonPanel.box_rect(VIEW).grow(-PixelUi.PANEL_BORDER)
	for count in range(1, Rulers.CASTLE_RULERS.size() + 2):
		var rects := NewSeasonPanel.pick_rects(VIEW, count)
		for i in count:
			assert_true(box.encloses(rects[i]), "%d portretów: %d w panelu" % [count, i])
			assert_eq(SeasonRulerPanel.pick_index(rects, rects[i].get_center()), i, "%d portretów: dotyk %d" % [count, i])
			if i > 0:
				assert_true(rects[i].position.x >= rects[i - 1].end.x - 2, "%d portretów: %d nie zasłania twarzy" % [count, i])
				assert_eq(SeasonRulerPanel.pick_index(rects, rects[i].position), i, "%d portretów: na zakładce wygrywa prawy" % count)
	assert_eq(SeasonRulerPanel.pick_index(NewSeasonPanel.pick_rects(VIEW, 3), Vector2.ZERO), -1, "poza rzędem")
	return true
