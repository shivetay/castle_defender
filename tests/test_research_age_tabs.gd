extends TestCase
## Podzakładki epok w drzewku badań (#619), jak na ekranie budowy (#562): od epoki II kolumna przycisków
## I … epoka gracza na lewo od kafelków, a kafelki gałęzi pokazują tylko technologie wybranej epoki.
## Dzięki temu każda gałąź mieści się w 3 rzędach także po technologiach epoki IV.

const VIEW := Vector2(320, 180)


func _panel(player_age: int, done: Array[String] = []) -> ResearchPanel:
	var p := ResearchPanel.new()
	p.research = Research.new()
	for c in done:
		p.research.done[c] = true
	p.age = player_age
	return p


func test_tabs_from_age_two() -> bool:
	assert_true(not ResearchPanel.has_age_tabs(0), "w epoce I bez podzakładek")
	for a in range(1, Ages.COUNT):
		assert_true(ResearchPanel.has_age_tabs(a), "podzakładki w epoce %d" % (a + 1))
		assert_eq(ResearchPanel.age_tab_rects(Hud.CORNER_INSET, a).size(), mini(a, ResearchPanel.last_tab_age()) + 1,
			"podzakładka na każdą osiągniętą epokę z technologiami")
	var b := Hud.content_bounds(VIEW, Rect2())
	assert_eq(ResearchPanel.grid_left(b.x, 0), b.x, "w epoce I kafelki od lewej krawędzi")
	assert_eq(ResearchPanel.grid_left(b.x, 3), b.x + BuildPanel.AGE_TAB_W + ResearchPanel.GAP, "kafelki za kolumną epok")
	assert_eq(ResearchPanel.age_tab_rects(b.x, 3), BuildPanel.age_tab_rects(b.x, 3), "te same przyciski co w budowie")
	return true


## Pięć podzakładek (epoka V, #957) nie mieści się jedna pod drugą przy 12 px, więc stoją w dwóch kolumnach
## wierszami (I II, III IV, V), każda co najmniej 12×12, bez nakładania; kafelki zaczynają się za obiema kolumnami.
func test_age_five_tabs_in_two_columns() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	assert_eq(BuildPanel.age_tab_columns(4), 1, "cztery epoki w jednej kolumnie")
	assert_eq(BuildPanel.age_tab_columns(5), 2, "pięć epok w dwóch kolumnach")
	var tabs := ResearchPanel.age_tab_rects(b.x, 4)
	assert_eq(tabs.size(), 5, "podzakładka na każdą epokę I–V")
	var room := Rect2(b.x, ResearchPanel.GRID_Y, b.y - b.x, ResearchPanel.DETAIL_Y - 2 - ResearchPanel.GRID_Y)
	for i in tabs.size():
		assert_true(tabs[i].size.x >= 12 and tabs[i].size.y >= 12, "podzakładka %d: cel dotyku 12×12" % (i + 1))
		assert_true(room.encloses(tabs[i]), "podzakładka %d nad szczegółami" % (i + 1))
		for j in range(i + 1, tabs.size()):
			assert_true(not tabs[i].intersects(tabs[j]), "podzakładki %d i %d się nie nakładają" % [i + 1, j + 1])
	assert_eq(tabs[1].position.y, tabs[0].position.y, "II obok I")
	assert_true(tabs[1].position.x > tabs[0].position.x, "II na prawo od I")
	assert_eq(tabs[4].position.x, tabs[0].position.x, "V w lewej kolumnie")
	var left := ResearchPanel.grid_left(b.x, 4)
	assert_eq(left, b.x + 2 * BuildPanel.AGE_TAB_W + 1 + ResearchPanel.GAP, "kafelki za dwiema kolumnami")
	for t in tabs:
		assert_true(t.end.x < left, "kafelki na prawo od podzakładek")
	return true


## Każda gałąź w każdej epoce mieści się w 3 rzędach kafelków nad szczegółami, z kolumną epok i bez niej.
func test_every_branch_and_age_fits() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	for player_age in Ages.COUNT:
		for branch in TechTree.BRANCH_NAMES.size():
			for tab in player_age + 1:
				var codes := ResearchPanel.codes_in(branch, tab, player_age)
				assert_true(codes.size() <= 3 * ResearchPanel.TILE_COLS, "%s, epoka %d: 3 rzędy" % [TechTree.BRANCH_NAMES[branch], tab + 1])
				var tiles := ResearchPanel.tile_rects(ResearchPanel.grid_left(b.x, player_age), b.y, codes.size())
				for i in tiles.size():
					assert_true(tiles[i].size.x >= 12 and tiles[i].size.y >= 12, "kafelek %s ≥ 12×12" % codes[i])
					assert_true(tiles[i].end.x <= b.y and tiles[i].end.y <= ResearchPanel.DETAIL_Y, "kafelek %s na ekranie" % codes[i])
					assert_true(PixelFont.text_width(codes[i]) <= tiles[i].size.x - 2, "kod %s mieści się" % codes[i])
	return true


## Bez podzakładek (epoka I) gałąź to wszystkie technologie do epoki gracza; z nimi tylko epoka podzakładki.
func test_codes_in() -> bool:
	for code in ResearchPanel.codes_in(TechTree.Branch.ATTACK, 0, 0):
		assert_eq(TechTree.age(code), 0, "%s z epoki I" % code)
	var four := ResearchPanel.codes_in(TechTree.Branch.ATTACK, 3, 3)
	assert_eq(four, ["A24", "A52", "A53", "A54", "A55", "A13", "A14", "A25", "A65"] as Array[String], "Atak w podzakładce IV")
	assert_true(ResearchPanel.codes_in(TechTree.Branch.ATTACK, 0, 3).has("A60"), "perk Zdobywca w podzakładce I")
	assert_true(not ResearchPanel.codes_in(TechTree.Branch.ATTACK, 2, 3).has("A1"), "A1 nie w podzakładce III")
	assert_eq(ResearchPanel.codes_in(TechTree.Branch.UTILITY, 3, 3), ["U8", "U17"] as Array[String], "Użyteczne w podzakładce IV (#609, #644)")
	assert_true(ResearchPanel.codes_in(TechTree.Branch.SPECIAL, 4, 4).is_empty(), "Specjalne nie mają epoki V")
	assert_true(ResearchPanel.codes_in(TechTree.Branch.SPECIAL, 3, 3).is_empty(), "Specjalne nie mają technologii epoki IV (S8 wypadła)")
	return true


func test_targets() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var T := ResearchPanel.Target
	var ages := ResearchPanel.age_tab_rects(b.x, 3)
	for i in ages.size():
		assert_eq(ResearchPanel.target_at(ages[i].get_center(), VIEW, b.x, b.y, 5, false, 3), T.AGE_TAB + i, "podzakładka %d" % i)
	var tiles := ResearchPanel.tile_rects(ResearchPanel.grid_left(b.x, 3), b.y, 5)
	assert_eq(ResearchPanel.target_at(tiles[4].get_center(), VIEW, b.x, b.y, 5, false, 3), T.TILE + 4, "kafelek za kolumną epok")
	assert_eq(ResearchPanel.target_at(ages[0].get_center(), VIEW, b.x, b.y, 5), T.TILE, "w epoce I tam pierwszy kafelek")
	return true


## Otwarcie pokazuje epokę gracza, zaznaczenie kafelka przełącza jego epokę, a podzakładka swoje technologie.
func test_panel_switches_ages() -> bool:
	var p := _panel(3)
	p.open()
	assert_eq(p.age_tab, 3, "otwarcie w epoce gracza")
	assert_eq(p.shown_codes(p.branch), ["A24", "A52", "A53", "A54", "A55", "A13", "A14", "A25", "A65"] as Array[String], "Atak epoki IV")
	assert_eq(p.selected, "A24", "zaznaczona pierwsza technologia epoki")
	p.select("A1")
	assert_eq(p.age_tab, 0, "A1 przełącza na epokę I")
	p._activate(ResearchPanel.Target.AGE_TAB + 2)
	assert_eq(p.age_tab, 2, "podzakładka III")
	assert_eq(TechTree.age(p.selected), 2, "zaznaczona technologia epoki III")
	p._activate(ResearchPanel.Target.TAB + TechTree.Branch.UTILITY)
	p._activate(ResearchPanel.Target.AGE_TAB + 3)
	assert_eq(p.shown_codes(p.branch), ["U8", "U17"] as Array[String], "Użyteczne epoki IV (#609, #644)")
	assert_eq(p.selected, "U8", "zaznaczone Chorągwie")
	p._activate(ResearchPanel.Target.TAB + TechTree.Branch.ATTACK)
	assert_eq(p.selected, "A24", "powrót do Ataku w epoce IV")
	p.free()
	var five := _panel(4)
	five.open()
	five._activate(ResearchPanel.Target.TAB + TechTree.Branch.SPECIAL)
	five._activate(ResearchPanel.Target.AGE_TAB + 4)
	assert_true(five.shown_codes(five.branch).is_empty(), "Specjalne bez epoki V")
	assert_eq(five.selected, "", "w pustej podzakładce nic nie jest zaznaczone")
	assert_true(five.links_of(five.selected, true).is_empty() and five.links_of(five.selected, false).is_empty(),
			"bez zaznaczenia zakładki nie mają znaczników powiązań")
	five.free()
	var first := _panel(0)
	first.open()
	assert_eq(first.age_tab, 0, "epoka I bez podzakładek")
	assert_true(first.shown_codes(TechTree.Branch.ATTACK).has("A1"), "Atak epoki I")
	first.free()
	return true
