extends TestCase
## Zestaw UI (ADR 0063): tokeny przyciemnień i układ plakietki, kropki alertu i ikony w przycisku.


## Tokeny rosną od najlżejszego do najciemniejszego, więc każda rola ma inne przyciemnienie.
func test_dim_tokens_are_ordered_and_distinct() -> bool:
	var dims: Array[float] = [PixelUi.DIM_LIGHT, PixelUi.DIM, PixelUi.DIM_BAR, PixelUi.DIM_CARD, PixelUi.DIM_PRESSED]
	for i in range(1, dims.size()):
		assert_true(dims[i] > dims[i - 1], "token %d ciemniejszy od poprzedniego" % i)
	for d in dims:
		assert_true(d > 0.0 and d < 1.0, "przyciemnienie przezroczyste")
	return true


## Plakietka pokazuje liczbę wprost do 9, wyżej „9+”, i nie rośnie dalej w lewo nad mapę.
func test_badge_caps_at_nine() -> bool:
	assert_eq(PixelUi.badge_text(3), "3", "liczba wprost")
	assert_eq(PixelUi.badge_text(9), "9", "9 wprost")
	assert_eq(PixelUi.badge_text(12), "9+", "powyżej 9")
	var owner := Rect2(300, 40, 18, 16)
	assert_eq(PixelUi.badge_rect(owner, 120), PixelUi.badge_rect(owner, 10), "ta sama szerokość dla 10 i 120")
	var r := PixelUi.badge_rect(owner, 3)
	assert_true(r.end.x > owner.position.x, "plakietka zachodzi na przycisk")
	assert_eq(r.end.y, owner.end.y + 1, "przy dolnej krawędzi przycisku")
	return true


## Kropka alertu i ikona leżą w całości w przycisku, w całych pikselach.
func test_alert_and_icon_inside_owner() -> bool:
	var owner := Rect2(282, 16, Hud.ICON_BUTTON_SIZE.x, Hud.ICON_BUTTON_SIZE.y)
	var dot := PixelUi.alert_rect(owner)
	assert_true(owner.encloses(dot), "kropka w przycisku")
	assert_eq(dot.size, Vector2(PixelUi.ALERT_SIZE, PixelUi.ALERT_SIZE), "rozmiar kropki")
	var at := PixelUi.icon_pos(owner, PixelIcons.MENU_SIZE)
	assert_eq(at, at.floor(), "ikona w całych pikselach")
	assert_true(owner.encloses(Rect2(at, Vector2(PixelIcons.MENU_SIZE, PixelIcons.MENU_SIZE))), "ikona w przycisku")
	assert_eq(Hud.alert_rect(owner), dot, "Hud.alert_rect to nakładka na zestaw")
	return true
