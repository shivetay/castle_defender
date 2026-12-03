extends TestCase
## Badania w ramkach epoki (#673): zakładki na panelu kafelków, kafelki i podzakładki w jego ramce,
## znaczki stanu w rogach kafelka bez nachodzenia na kod, koszt jako rząd „masz/trzeba” z klepsydrą
## i okno doktryn w panelu szczegółów.

const VIEW := Vector2(320, 180)
const MARKS: Array = [ResearchPanel.CHECK_MARK, ResearchPanel.BUSY_MARK, ResearchPanel.LOCK_MARK]


func test_tabs_and_tiles_inside_grid_panel() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var grid := BuildPanel.grid_box(b.x, b.y)
	var inner := grid.grow(-PixelUi.PANEL_BORDER)
	for t in ResearchPanel.tab_rects(b.x, b.y):
		assert_eq(t.end.y, grid.position.y, "zakładka gałęzi stoi na panelu kafelków")
		assert_true(t.position.x >= grid.position.x and t.end.x <= grid.end.x, "zakładka w szerokości panelu")
	for player_age in Ages.COUNT:
		if ResearchPanel.has_age_tabs(player_age):
			for t in ResearchPanel.age_tab_rects(b.x, player_age):
				assert_true(inner.encloses(t), "podzakładka epoki w ramce panelu")
		var left := ResearchPanel.grid_left(b.x, player_age)
		for br in TechTree.BRANCH_NAMES.size():
			for tab_age in player_age + 1:
				var codes := ResearchPanel.codes_in(br, tab_age, player_age)
				for t in ResearchPanel.tile_rects(left, b.y, codes.size()):
					assert_true(inner.encloses(t), "kafelek gałęzi %d (epoka %d) w ramce panelu" % [br, player_age])
	return true


func test_details_panel_holds_lines_and_buttons() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var grid := BuildPanel.grid_box(b.x, b.y)
	var detail := BuildPanel.detail_box(VIEW, b.x, b.y)
	assert_true(detail.position.y >= grid.end.y, "szczegóły pod panelem kafelków")
	assert_true(detail.end.y <= VIEW.y - Hud.BAR_H, "szczegóły nad dolnym paskiem")
	var inner := detail.grow(-PixelUi.PANEL_BORDER)
	var start := ResearchPanel.start_rect(VIEW, b.y)
	var close := ResearchPanel.close_rect(VIEW, b.y)
	assert_true(inner.encloses(start) and inner.encloses(close), "Badaj i Zamknij w ramce")
	assert_true(not start.intersects(close), "przyciski osobno")
	# wiersz 0 to wstęga, pozostałe DETAIL_LINES - 1 linie idą od BODY_Y
	var body_end := detail.position.y + BuildPanel.BODY_Y \
			+ (ResearchPanel.DETAIL_LINES - 2) * ResearchPanel.LINE_STEP + PixelFont.LINE
	assert_true(body_end <= start.position.y, "linie opisu nad przyciskami")
	for p in ResearchPanel.picker_rects(b.x, b.y):
		assert_true(inner.encloses(p), "przycisk doktryny w ramce szczegółów")
		assert_true(p.end.y <= start.position.y, "okno doktryn nad przyciskami")
	return true


## Znaczki stanu w rogach: ptaszek i klepsydra w lewym górnym, kłódka w prawym dolnym, znacznik ★ w prawym
## górnym. Żaden nie wychodzi poza ramkę kafelka ani nie wchodzi na wyśrodkowany kod.
func test_marks_fit_tile_corners() -> bool:
	for rows: Array[String] in MARKS:
		assert_eq(rows.size(), 3, "znaczek ma 3 wiersze")
		for row in rows:
			assert_eq(row.length(), rows[0].length(), "wiersze znaczka równej długości")
	var b := Hud.content_bounds(VIEW, Rect2())
	var tile := ResearchPanel.tile_rects(ResearchPanel.grid_left(b.x, Ages.COUNT - 1), b.y, 1)[0]
	var widest := 0
	for code in TechTree.codes():
		widest = maxi(widest, PixelFont.text_width(code))
	var text_left := tile.position.x + floorf((tile.size.x - widest) / 2.0)
	var text_top := tile.position.y + floorf((tile.size.y - PixelFont.LINE) / 2.0)
	# tusz liter: CAP_H wierszy od CAP_TOP, bez odstępu za ostatnią literą
	var text := Rect2(text_left, text_top + PixelFont.CAP_TOP, widest - 1, PixelFont.CAP_H)
	var top_left := Rect2(tile.position + Vector2(1, 1), Vector2(ResearchPanel.CHECK_MARK[0].length(), 3))
	var busy := Rect2(tile.position + Vector2(1, 1), Vector2(ResearchPanel.BUSY_MARK[0].length(), 3))
	var lock := Rect2(Vector2(tile.end.x - 4, tile.end.y - 4), Vector2(ResearchPanel.LOCK_MARK[0].length(), 3))
	for m: Rect2 in [top_left, busy, lock]:
		assert_true(tile.encloses(m), "znaczek w kafelku")
		assert_true(not m.intersects(text), "znaczek nie wchodzi na najszerszy kod")
	return true


## Koszt zbadanej jeszcze technologii idzie jako osobna linia COST_LINE, którą panel rysuje rzędem
## „masz/trzeba”; rząd z klepsydrą i czasem mieści się w szerokości szczegółów.
func test_cost_line_is_requirement_row() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var width := int(b.y - b.x) - 2 * BuildPanel.TEXT_IN
	var r := Research.new()
	var amounts: Array[int] = []
	amounts.resize(EconomyConfig.START.size())
	var code_one := ""
	for code in TechTree.in_branch(0):
		if TechTree.age(code) == 0 and not TechTree.is_leveled(code) and TechTree.requires(code).is_empty():
			code_one = code
			break
	assert_true(not code_one.is_empty(), "jest jednopoziomowa technologia epoki I bez wymagań")
	var lines := ResearchPanel.detail_lines(r, code_one, 0, 0, width, amounts)
	var cost: Array = []
	for l: Array in lines:
		if l.size() > 4 and l[4] == ResearchPanel.COST_LINE:
			cost = l
	assert_true(not cost.is_empty(), "%s do zbadania ma linię kosztu" % code_one)
	r.done[code_one] = true
	for l: Array in ResearchPanel.detail_lines(r, code_one, 0, 0, width, amounts):
		assert_true(not (l.size() > 4 and l[4] == ResearchPanel.COST_LINE), "zbadana %s bez linii kosztu" % code_one)
	for code in TechTree.codes():
		var items := RecruitPanel.resource_items(r.cost_of(code), amounts)
		var row := RecruitPanel.requirement_row_width(items, false) \
				+ PixelFont.text_width(Hud.time_text(r.time_of(code))) + RecruitPanel.REQ_GAP
		assert_true(row <= width, "rząd kosztu %s mieści się (%d > %d)" % [code, row, width])
	return true
