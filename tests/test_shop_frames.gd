extends TestCase
## Sklep w ramkach epoki (#673): wstęga „Targ”, grupy jako rzędy kart w ramce ze wstęgą nazwy, przyciski
## w ramce karty, strzałki przewijania i Zamknij bez nachodzenia na siebie.

const VIEWS: Array[Vector2] = [Vector2(320, 180), Vector2(400, 180)]


func test_title_and_groups_fit_screen() -> bool:
	for view in VIEWS:
		var title := PixelUi.ribbon_rect(ShopPanel.title_owner(view), ShopPanel.TITLE, true)
		assert_true(title.position.y >= 0, "wstęga Targ w ekranie")
		var shown := ShopPanel.visible_groups(view.y)
		assert_eq(shown, 2, "dwie grupy naraz pod zakładkami (#860)")
		for row in shown:
			var r := ShopPanel.row_rect(view, row)
			var ribbon := PixelUi.ribbon_rect(r, "W".repeat(24))
			assert_eq(r.position, r.position.floor(), "rząd w całych pikselach")
			assert_true(r.position.x >= 12 and r.end.x <= view.x - 12, "karty z dala od krawędzi")
			assert_true(r.end.y <= ShopPanel.list_bottom(view), "rząd nad Zamknij")
			assert_true(ribbon.position.y >= title.end.y, "wstęga grupy pod wstęgą Targ")
			if row > 0:
				assert_true(ribbon.position.y >= ShopPanel.row_rect(view, row - 1).end.y, "wstęga pod poprzednim rzędem")
	return true


func test_card_content_inside_frame() -> bool:
	for view in VIEWS:
		for i in ShopNet.MAX_OFFERS:
			var card := ShopPanel.card_rect(view, 0, i)
			var inner := card.grow(-PixelUi.PANEL_BORDER)
			var button := ShopPanel.button_rect(card)
			var ribbon := PixelUi.ribbon_rect(ShopPanel.row_rect(view, 0), "W".repeat(24))
			assert_true(inner.encloses(button), "przycisk w ramce karty")
			assert_true(button.size.x >= 12 and button.size.y >= 12, "przycisk co najmniej 12×12")
			assert_true(card.position.y + ShopPanel.NAME_Y >= ribbon.end.y, "nazwa oferty pod wstęgą grupy")
			assert_true(card.position.y + ShopPanel.AMOUNT_Y + PixelFont.LINE <= button.position.y, "ilość nad przyciskiem")
			if i > 0:
				assert_true(not card.intersects(ShopPanel.card_rect(view, 0, i - 1)), "karty obok siebie")
	assert_true(ShopPanel.CARD_TEXT_W + 2 * ShopPanel.CARD_PAD <= ShopPanel.CARD_W, "tekst w karcie")
	return true


func test_arrows_and_close_apart() -> bool:
	for view in VIEWS:
		var close := ShopPanel.close_rect(view)
		var up := ShopPanel.arrow_up_rect(view)
		var down := ShopPanel.arrow_down_rect(view)
		var title := PixelUi.ribbon_rect(ShopPanel.title_owner(view), ShopPanel.TITLE, true)
		assert_true(not up.intersects(title), "strzałka w górę obok wstęgi Targ")
		assert_true(not down.intersects(close), "strzałka w dół obok Zamknij")
		assert_true(Hud.backdrop_rect(view).encloses(close) and Hud.backdrop_rect(view).encloses(down), "nad dolnym paskiem")
		assert_true(up.end.y <= ShopPanel.LIST_TOP, "strzałka w górę nad listą")
		assert_true(down.position.y >= ShopPanel.row_rect(view, ShopPanel.visible_groups(view.y) - 1).end.y,
				"strzałka w dół pod listą")
	return true
