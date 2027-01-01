extends TestCase
## Tabela poziomów z „?” na karcie budynku (#1247): wiersze epoki, te same liczby co w grze, układ w 320×180.

const K := BuildingTypes.Kind
const VIEW := Vector2(320, 180)
const WIDTH := InfoPopup.WIDTH - 2 * InfoPopup.PAD


func _castle(manor_level: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(grid.spot_around(Rect2i(grid.terrain.center(), Vector2i.ONE), K.MANOR, 20).position, K.MANOR, manor_level)
	return grid


func _table(kind: int, level: int, grid: BuildGrid) -> LevelInfo.Table:
	return LevelInfo.table(kind, level, grid, null, [] as Array[int])


func _texts(t: LevelInfo.Table, head: String) -> Array[String]:
	var out: Array[String] = []
	for row: Array in t.rows:
		out.append((row[t.heads.find(head)] as LevelInfo.Cell).text)
	return out


## Wiersze: cała epoka i pierwszy poziom następnej; budynek złota po 3, Częstokół do ostatniego, Dwór po epokach.
func test_levels_shown() -> bool:
	assert_eq(LevelInfo.levels(K.LUMBER_HUT, 2), [1, 2, 3, 4, 5, 6] as Array[int], "epoka I")
	assert_eq(LevelInfo.levels(K.LUMBER_HUT, 6), [6, 7, 8, 9, 10, 11] as Array[int], "pierwszy poziom epoki II")
	assert_eq(LevelInfo.levels(K.LUMBER_HUT, 30), [26, 27, 28, 29, 30] as Array[int], "koniec gry")
	assert_eq(LevelInfo.levels(K.GOLD_MINE, 5), [4, 5, 6, 7] as Array[int], "budynek złota: 3 poziomy na epokę")
	assert_eq(LevelInfo.levels(K.STAKES, 7), [6, 7, 8, 9, 10] as Array[int], "Częstokół kończy się na II.5")
	assert_eq(LevelInfo.levels(K.MANOR, 10), [5, 10, 15, 20, 25, 30] as Array[int], "Dwór: poziom na epokę")
	return true


func test_numbers_match_game() -> bool:
	var grid := _castle(5)
	var hut := _table(K.LUMBER_HUT, 2, grid)
	assert_eq(_texts(hut, "Daje").slice(0, 3), ["+54/h", "+81/h", "+108/h"] as Array[String], "produkcja")
	assert_eq(hut.now, 1, "obecny wiersz")
	assert_eq(hut.next, 2, "następny wiersz")
	assert_eq(_texts(hut, "Poziom"), ["1", "2 teraz", "3 dalej", "4", "5", "II.1"] as Array[String], "poziomy")
	assert_eq(_texts(hut, "Wytrzymałość")[2], str(BattleConfig.building_hp(K.LUMBER_HUT, 3)), "wytrzymałość jak w bitwie")
	assert_eq(_table(K.TOWER, 1, grid).heads, PackedStringArray(["Poziom", "Wytrzymałość"]), "baszta: sama wytrzymałość")
	assert_eq(_texts(_table(K.BARRACKS, 1, grid), "Armia").slice(0, 2), ["+4", "+8"] as Array[String], "miejsca Kwater")
	assert_eq(_texts(_table(K.WATER_MOAT, 11, grid), "Obrażenia"), ["+10%", "+11%", "+12%", "+13%", "+14%", "+15%"] as Array[String],
			"Fosa zalewowa: premia strzał i kul (#1271)")
	assert_eq(_texts(_table(K.SLUICE, 16, grid), "Mokry proch").slice(0, 3), ["3.0 s", "3.2 s", "3.4 s"] as Array[String],
			"Śluza: jak długo schnie proch (#1273)")
	var manor := _table(K.MANOR, 5, grid)
	assert_eq(manor.next, 1, "Dwór: następna epoka")
	assert_eq(_texts(manor, "Armia")[0], "+%d" % RecruitmentConfig.manor_army(5), "armia Dworu")
	assert_eq(_texts(manor, "Załoga")[0], str(RecruitmentConfig.garrison_capacity(grid)), "garnizon Dworu")
	assert_eq(_texts(manor, "Pułapki")[0], str(TrapConfig.limit_for(grid)), "pułapki Dworu")
	assert_eq(_table(K.LUMBER_HUT, 30, grid).next, -1, "na końcu bez następnego")
	return true


## Przepis z progiem poziomu: przed nim „-”, od niego sztuki na godzinę. Skupienie produkcji zmienia liczby jak w grze.
func test_recipe_unlocked_by_level() -> bool:
	var grid := _castle(5)
	var t := _table(K.BOWYER, 2, grid)
	var reflex: Array[String] = []
	for row: Array in t.rows:
		for cell: LevelInfo.Cell in row:
			if cell.icon_kind == Hud.OUTPUT_GOOD and cell.icon == GoodsConfig.Good.REFLEX_BOW:
				reflex.append(cell.text)
	assert_eq(reflex.slice(0, 3), ["-", "-", "2"] as Array[String], "łuk refleksyjny od poziomu 3")
	var goods := Goods.new(0)
	assert_eq(_texts(LevelInfo.table(K.BOWYER, 5, grid, null, goods.focus), "Daje/h"), _texts(_table(K.BOWYER, 5, grid), "Daje/h"),
			"równe wagi to zwykłe tempo")
	goods.set_focus(GoodsConfig.recipes_of("bowyer")[1], 0)
	assert_eq(_texts(LevelInfo.table(K.BOWYER, 5, grid, null, goods.focus), "Daje/h")[2], "8", "cała moc na zwykłym łuku")
	return true


func test_research_raises_production() -> bool:
	var grid := _castle(5)
	var research := Research.new()
	research.done["G1"] = true
	var t := LevelInfo.table(K.LUMBER_HUT, 2, grid, research, [] as Array[int])
	@warning_ignore("integer_division")
	var expected := 81 * research.production_percent(EconomyConfig.Res.WOOD) / 100
	assert_true(expected > 81, "G1 podnosi drewno")
	assert_eq(_texts(t, "Daje")[1], "+%d/h" % expected, "jak w rzędzie „Daje:” karty")
	return true


func test_no_table_without_effect() -> bool:
	for kind in [K.KEEP, K.MARKET, K.WATCHTOWER, K.TAX_COLLECTOR, K.TROPHY]:
		assert_true(not BuildingTypes.has_levels(kind), BuildingTypes.name_of(kind))
	for kind: int in K.values():
		if BuildingTypes.has_levels(kind):
			assert_true(_table(kind, BuildConfig.start_level(kind), _castle(5)).heads.size() >= 2,
					"%s: jest co pokazać" % BuildingTypes.name_of(kind))
	return true


## Każda tabela w każdej epoce i języku mieści się w okienku, a z kolumn odpada najwyżej wytrzymałość.
func test_tables_fit() -> bool:
	Lang.load_translations()
	for lang: String in ["pl", "en"]:
		Lang.locale = lang
		TranslationServer.set_locale(lang)
		for age in Ages.COUNT:
			var grid := _castle(Ages.total_level(age, 5))
			for kind: int in K.values():
				if not BuildingTypes.has_levels(kind) or int(BuildConfig.FIRST_AGE.get(kind, 0)) > age:
					continue
				var level := mini(BuildConfig.max_level(kind, Ages.MAX_TOTAL_LEVEL), BuildConfig.max_level(kind, grid.manor_level()))
				if kind == K.MANOR:
					level = grid.manor_level()
				var t := _table(kind, level, grid)
				var cols := InfoPopup.level_columns(t, WIDTH)
				var where := "%s, %s, epoka %d" % [lang, BuildingTypes.name_of(kind), age + 1]
				assert_true(cols.size() >= t.heads.size() - 1, where + ": odpada najwyżej jedna kolumna")
				if cols.size() < t.heads.size():
					assert_eq(t.heads[-1], Lang.t(LevelInfo.HP_HEAD), where + ": odpada wytrzymałość")
				for i in cols.size():
					var end := cols[i] + InfoPopup.level_column_width(t, i)
					assert_true(end <= (cols[i + 1] if i + 1 < cols.size() else WIDTH), where + ": kolumna %d" % i)
				_check_tabs(kind, age, t, where)
	Lang.locale = "pl"
	TranslationServer.set_locale("pl")
	return true


func _check_tabs(kind: int, age: int, t: LevelInfo.Table, where: String) -> void:
	assert_true(InfoPopup.level_lines(t) <= InfoPopup.max_lines(VIEW), where + ": wiersze")
	var tabs := InfoPopup.help_tabs(kind, age)
	if tabs.size() < 2:
		return
	var box := InfoPopup.tabbed_rect(VIEW, InfoPopup.max_lines(VIEW))
	assert_true(box.end.y <= VIEW.y, where + ": okienko na ekranie")
	var first := InfoPopup.tab_rect(box, tabs, 0)
	assert_true(first.position.y >= 0 and first.size.x >= 12 and first.size.y >= 12, where + ": zakładka")
	assert_true(first.end.x <= InfoPopup.tab_rect(box, tabs, 1).position.x, where + ": zakładki obok siebie")
	for title: String in [BuildingTypes.name_of(kind), BuildingLook.both_names(kind, Rulers.JARL) if BuildingLook.VIKING_NAMES.has(kind) else "",
			BuildingLook.both_names(kind, Rulers.MIESZKO) if BuildingLook.MIESZKO_NAMES.has(kind) else "",
			BuildingLook.both_names(kind, Rulers.JAN) if BuildingLook.JAN_NAMES.has(kind) else "",
			BuildingLook.both_names(kind, Rulers.SALADYN) if BuildingLook.DESERT_NAMES.has(kind) else "",
			BuildingLook.both_names(kind, Rulers.MOLAY) if BuildingLook.CRUSADER_NAMES.has(kind) else "",
			BuildingLook.both_names(kind, Rulers.NOBUNAGA) if BuildingLook.JAPAN_NAMES.has(kind) else ""]:
		assert_true(PixelUi.ribbon_rect(box, title).end.x <= first.position.x, "%s: tytuł „%s” obok zakładek" % [where, title])


## Dotknięcie zakładki przełącza treść, a każde inne zamyka okienko.
func test_open_help_tabs() -> bool:
	var popup := InfoPopup.new()
	popup.open_help(K.BARRACKS, 2, _castle(5), null, [] as Array[int])
	assert_eq(popup.tab, InfoPopup.Tab.LEVELS, "otwiera się na poziomach")
	assert_true(popup.levels != null and not popup.units.is_empty(), "obie treści")
	popup.open_help(K.LUMBER_HUT, 2, _castle(5), null, [] as Array[int])
	assert_true(popup.tabs.is_empty() and popup.units.is_empty(), "jedna treść: bez zakładek")
	popup.open("Drewno", PackedStringArray(["Zapas: 1"]))
	assert_true(popup.levels == null, "zwykły tekst bez tabeli")
	popup.free()
	return true
