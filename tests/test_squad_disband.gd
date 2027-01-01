extends TestCase
## Rozwiązywanie oddziału (Recruitment.disband, ADR 0253): wyszkolone jednostki wybranego oddziału odchodzą bez zwrotu
## kosztu, szkolone zostają w kolejce, a licznik `disbanded` idzie do zapisu dla serwera. Przy stratach czekających na
## serwer nic się nie rozwiązuje.

const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)


func _grid() -> BuildGrid:
	return BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))


func _order(r: Recruitment, squad_id: int) -> void:
	var o := Recruitment.Order.new()
	o.unit = U.SHIELDBEARER
	o.building_id = 1
	o.squad_id = squad_id
	o.duration_ms = 1000
	o.start_ms = 0
	r.orders.append(o)


func test_disbands_only_chosen_squad() -> bool:
	var r := Recruitment.new()
	var a := r.add_squad(U.SHIELDBEARER, 10)
	var b := r.add_squad(U.SHIELDBEARER, 4)
	r.add_squad(U.ARCHER, 6)
	assert_true(r.can_disband(U.SHIELDBEARER), "da się rozwiązać")
	assert_eq(r.disband(a), Recruitment.Result.OK, "wynik rozwiązania")
	assert_eq(r.squad(a), null, "oddział zniknął")
	assert_eq(r.squad(b).count, 4, "drugi oddział tego rodzaju zostaje")
	assert_eq(r.army_size(), 10, "ubyło 10 miejsc")
	assert_eq(r.disbanded, {U.SHIELDBEARER: 10}, "licznik dla serwera")
	r.disband(b)
	assert_eq(r.disbanded, {U.SHIELDBEARER: 14}, "licznik rośnie")
	return true


func test_training_stays_and_joins_squad() -> bool:
	var r := Recruitment.new()
	var a := r.add_squad(U.SHIELDBEARER, 5)
	_order(r, a)
	assert_eq(r.disband(a), Recruitment.Result.OK, "wynik rozwiązania")
	assert_eq(r.disbanded, {U.SHIELDBEARER: 5}, "szkolona jednostka nie liczy się jako rozwiązana")
	assert_eq(r.pending_for(a), 1, "zlecenie zostaje")
	assert_eq(r.disband(a), Recruitment.Result.NOTHING_TO_DISBAND, "nie ma już kogo odesłać")
	r.update(1000)
	assert_eq(r.squad(a).count, 1, "po szkoleniu jednostka jest w tym oddziale")
	return true


func test_nothing_to_disband() -> bool:
	var r := Recruitment.new()
	var tent := r.add_squad(U.MEDIC_TENT, 1)
	assert_true(not r.can_disband(U.SHIELDBEARER), "bez oddziału")
	for id: int in [Recruitment.NEW_SQUAD, 99, tent]:
		assert_eq(r.disband(id), Recruitment.Result.NOTHING_TO_DISBAND, "oddział %d" % id)
	assert_eq(r.disbanded, {}, "licznik bez zmian")
	return true


func test_pending_losses_block_disband() -> bool:
	var r := Recruitment.new()
	var a := r.add_squad(U.SHIELDBEARER, 8)
	r.apply_losses_held("atak", [a] as Array[int], [6] as Array[int], 0)
	assert_true(not r.can_disband(U.SHIELDBEARER), "nie rozwiązuje")
	assert_eq(r.disband(a), Recruitment.Result.LOSSES_PENDING, "wynik rozwiązania")
	assert_eq(r.squad(a).count, 6, "oddział bez zmian")
	return true


func test_counter_survives_save_and_reaches_server() -> bool:
	var r := Recruitment.new()
	r.disband(r.add_squad(U.SHIELDBEARER, 7))
	var json: Dictionary = JSON.parse_string(JSON.stringify(r.save_data()))
	assert_eq(Recruitment.server_data(json)["disbanded"], {str(U.SHIELDBEARER): 7.0}, "licznik w zapisie na serwer")
	var back := Recruitment.new()
	back.load_data(json, _grid(), 0)
	assert_eq(back.disbanded, {U.SHIELDBEARER: 7}, "licznik po wczytaniu")
	back.load_data({"disbanded": {"-1": 3, "x": 2, "9999": 1, "0": "5", "1": -4, str(U.MEDIC_TENT): 2}}, _grid(), 0)
	assert_eq(back.disbanded, {}, "złe wpisy pominięte")
	back.load_data({"disbanded": "x"}, _grid(), 0)
	assert_eq(back.disbanded, {}, "zły kształt pominięty")
	return true


func test_button_and_confirm_layout() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	for merge: bool in [false, true]:
		for split: bool in [false, true]:
			var r := RecruitPanel.disband_rect(b.y, merge, split)
			var rects := RecruitPanel.squad_rects(b.x, b.y, 10, merge, split, true)
			assert_true(rects.size() >= 4, "Nowy i co najmniej 3 oddziały")
			assert_true(rects[-1].end.x <= r.position.x, "oddziały nie zachodzą na Rozwiąż")
			assert_true(not (merge and r.intersects(RecruitPanel.merge_rect(b.y))), "obok Połącz")
			assert_true(not (split and r.intersects(RecruitPanel.split_rect(b.y, merge))), "obok Podziel")
			assert_eq(RecruitPanel.target_at(r.get_center(), VIEW, b.x, b.y, 13, 2, 0, merge, split, true),
					RecruitPanel.Target.DISBAND, "dotknięcie Rozwiąż")
	var yes := RecruitPanel.confirm_rect(VIEW)
	var back := RecruitPanel.back_rect(VIEW)
	assert_true(not yes.intersects(back) and yes.end.y < Hud.row_y(VIEW) + Hud.BUTTON_SIZE.y, "przyciski potwierdzenia")
	assert_eq(RecruitPanel.confirm_target_at(yes.get_center(), VIEW), RecruitPanel.Target.CONFIRM, "potwierdzenie")
	assert_eq(RecruitPanel.confirm_target_at(back.get_center(), VIEW), RecruitPanel.Target.BACK, "powrót")
	assert_eq(RecruitPanel.confirm_target_at(Vector2(5, 5), VIEW), RecruitPanel.Target.NONE, "reszta nie reaguje")
	return true


func test_texts_fit() -> bool:
	Lang.load_translations()
	for lang: String in ["pl", "en"]:
		Lang.locale = lang
		assert_true(PixelFont.text_width(Lang.t(RecruitPanel.DISBAND_LABEL)) <= RecruitPanel.SQUAD_W - 4, "napis Rozwiąż (%s)" % lang)
		for unit in UnitTypes.count():
			if UnitTypes.is_support(unit):
				continue
			var r := Recruitment.new()
			var id := r.add_squad(unit, RecruitmentConfig.squad_size(unit))
			_order(r, id)
			var texts := RecruitPanel.confirm_texts(r, id)
			assert_eq(texts.size(), 4, "pytanie, dwa skutki i szkolenie")
			for line in texts:
				assert_true(PixelFont.text_width(line) <= int(VIEW.x) - 2 * Hud.CORNER_INSET, "%s: %s" % [lang, line])
	Lang.locale = "pl"
	return true
