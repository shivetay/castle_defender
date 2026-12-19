extends TestCase
## Nazwy i ikony jednostek u wikinga (#1214, ADR 0192): siedem jednostek z własną nazwą i ikoną u Jarla i Konunga, reszta
## i inni władcy bez zmian, obie nazwy na karcie i w Wiki, cele samouczka, szerokości po polsku i po angielsku.

const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)


func _reset() -> void:
	UnitLook.own_ruler = ""
	Lang.locale = "pl"


func test_names_follow_ruler() -> bool:
	for ruler: String in Rulers.VIKINGS:
		UnitLook.own_ruler = ruler
		assert_eq(UnitLook.own_name(U.GAMBESON_WARRIOR), "Huskarl", "%s: nazwa" % ruler)
		assert_eq(UnitLook.own_short(U.HALBERDIER), "Wareg", "%s: skrót" % ruler)
		assert_eq(UnitLook.own_full_name(U.GAMBESON_WARRIOR), "Huskarl (Drużynnik)", "%s: karta" % ruler)
		assert_eq(UnitLook.own_full_name(U.ARCHER), "Łucznik", "%s: jednostka bez wikińskiej nazwy" % ruler)
	for ruler: String in ["", Rulers.DEFAULT] + Rulers.SEASONAL:
		UnitLook.own_ruler = ruler
		for unit in UnitTypes.count():
			assert_eq(UnitLook.own_name(unit), UnitTypes.unit_name(unit), "„%s”: zwykła nazwa" % ruler)
			assert_eq(UnitLook.own_short(unit), Lang.short(UnitTypes.SHORT_NAMES[unit]), "„%s”: zwykły skrót" % ruler)
			assert_eq(UnitLook.own_full_name(unit), UnitTypes.unit_name(unit), "„%s”: karta z jedną nazwą" % ruler)
	_reset()
	return true


## Każda jednostka z nazwą ma ikonę 5×5 z legendy, inną niż wszystkie zwykłe i wikińskie.
func test_icons() -> bool:
	assert_eq(PixelIcons.VIKING_UNITS.keys(), UnitLook.VIKING_NAMES.keys(), "ikona do każdej nazwy")
	var seen := {}
	for rows: Array in PixelIcons.UNITS + PixelIcons.VIKING_UNITS.values():
		seen[rows] = true
		assert_eq(rows.size(), PixelIcons.SIZE, "5 wierszy")
		for row: String in rows:
			assert_eq(row.length(), PixelIcons.SIZE, "wiersz „%s” ma 5 znaków" % row)
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w legendzie" % ch)
	assert_eq(seen.size(), UnitTypes.count() + UnitLook.VIKING_NAMES.size(), "każda ikona jest inna")
	return true


## Styl idzie za właścicielem oddziału, a nie za patrzącym: bitwa zna władcę każdej strony.
func test_style_per_side() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.ruler = Rulers.KONUNG
	var keep := grid.place(grid.manor_spot(64), BuildingTypes.Kind.MANOR, 1)
	var b := Battle.create_squads(grid, keep, [[U.AXE_WARRIOR, 2]], [[U.AXE_WARRIOR, 2]], Vector2i(32, 60), 1)
	assert_true(UnitLook.is_restyled(U.AXE_WARRIOR, b.ruler_of(Battle.Side.DEFENDER)), "obrońca wiking")
	assert_true(not UnitLook.is_restyled(U.AXE_WARRIOR, b.ruler_of(Battle.Side.ATTACKER)), "atakujący zwykły")
	b.set_ruler(Battle.Side.ATTACKER, Rulers.JARL)
	assert_true(UnitLook.is_restyled(U.AXE_WARRIOR, b.ruler_of(Battle.Side.ATTACKER)), "atakujący wiking")
	return true


func test_widths() -> bool:
	Lang.load_translations()
	UnitLook.own_ruler = Rulers.JARL
	var bounds := Hud.content_bounds(VIEW, Rect2())
	var width := int(bounds.y - bounds.x) - 2 * RecruitPanel.TEXT_IN
	var tile := int(RecruitPanel.tile_rects(bounds.x, bounds.y, 1)[0].size.x)
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for unit: int in UnitLook.VIKING_NAMES:
			var short := UnitLook.own_short(unit)
			var short_w := PixelFont.text_width(short)
			assert_true(short_w <= QueuePanel.TITLE_W, "%s: kolejka „%s”" % [locale, short])
			assert_true(short_w + RecruitPanel.TILE_NAME_IN + RecruitPanel.COUNT_IN + PixelFont.text_width("999") <= tile,
					"%s: kafelek „%s”" % [locale, short])
			assert_true(PixelFont.text_width(UnitLook.own_full_name(unit)) <= width, "%s: karta „%s”" % [locale, short])
	_reset()
	return true


func test_tutorial_goals() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var changed := 0
	for g: Array in TutorialGoals.GOALS:
		grid.ruler = ""
		assert_eq(TutorialGoals.goal_text(g, grid), g[4] as String, "zwykły władca: cel bez zmian")
		if int(g[1]) != TutorialGoals.Check.UNIT:
			continue
		grid.ruler = Rulers.JARL
		var text := TutorialGoals.goal_text(g, grid)
		assert_eq(text != g[4], UnitLook.VIKING_NAMES.has(int(g[2])), "„%s” u wikinga" % text)
		if text != g[4]:
			changed += 1
			assert_true(text.contains("%d %s" % [int(g[3]), UnitLook.VIKING_NAMES[int(g[2])]]), "„%s”: liczba i nazwa" % text)
	assert_eq(changed, TutorialGoals.VIKING_UNIT_TEXTS.size(), "każdy tekst wikinga ma swój cel")
	return true
