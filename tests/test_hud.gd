extends TestCase
## HUD z #9: cele dotyku, rozkład przycisków w trybie oglądania i budowy, przewijanie paska
## budynków oraz epoka i rok.

const VIEW := Vector2(320, 180)
const WIDE := Vector2(400, 180)
const T := Hud.Target


func _bounds(view: Vector2) -> Vector2:
	return Hud.content_bounds(view, Rect2())


## Po teście na telefonie przyciski są mniejsze (decyzja właściciela), ale nie mniejsze niż
## minimum 12×12 px z CLAUDE.md, a napisy się mieszczą.
func test_touch_targets_are_big_enough() -> bool:
	assert_true(Hud.BUTTON_SIZE.y >= 12 and Hud.BUTTON_SIZE.x >= 12, "cel ≥ 12×12 px")
	assert_true(Hud.BUTTON_SIZE.y < 22, "mniejszy niż dawne 56×22")
	for label: String in [Hud.BUILD_LABEL, Hud.RESEARCH_LABEL, Hud.ARMY_LABEL, Hud.SIEGE_LABEL, Hud.ATTACK_LABEL, Hud.DEFENCE_LABEL, Hud.DONE_LABEL,
			Hud.CHANGE_LABEL, Hud.CANCEL_LABEL, "Zamknij", "Rozbierz", "Ulepsz", "Postaw", "Szkol", "Badaj"]:
		assert_true(PixelFont.text_width(label) <= Hud.BUTTON_SIZE.x - 2, "„%s” mieści się na przycisku" % label)
	return true


## Przyciski trybów w kolumnie przy prawej krawędzi, od góry, pod górnym paskiem i nad dolnym.
func test_column_buttons_stack_on_the_right() -> bool:
	for view: Vector2 in [VIEW, WIDE]:
		var b := _bounds(view)
		for building: bool in [false, true]:
			var n := Hud.column_targets(building).size()
			for i in n:
				var r := Hud.mode_column_rect(b.y, i, Hud.uses_icons(building))
				assert_eq(r.end.x, b.y, "przy prawej granicy treści")
				assert_true(r.position.y >= Hud.BAR_H, "pod górnym paskiem")
				assert_true(r.end.y <= view.y - Hud.BAR_H, "nad paskiem komunikatu")
				if i > 0:
					assert_true(r.position.y > Hud.mode_column_rect(b.y, i - 1, Hud.uses_icons(building)).end.y, "od góry, bez nakładania")
	assert_eq(Hud.column_targets(false), [T.BUILD, T.RESEARCH, T.ARMY, T.DEFENCE, T.QUEUE] as Array[int],
			"oglądanie: Buduj na górze, bez Ustawień (#661)")
	assert_eq(Hud.column_targets(true), [T.DONE, T.CHANGE, T.CANCEL] as Array[int], "budowa: Gotowe, Zmień i Anuluj")
	return true


func test_targets_follow_mode() -> bool:
	var b := _bounds(VIEW)
	# środki wąskich przycisków z ikonami leżą też na szerokich przyciskach trybu budowy
	var first := Hud.mode_column_rect(b.y, 0, true).get_center()
	var second := Hud.mode_column_rect(b.y, 1, true).get_center()
	var third := Hud.mode_column_rect(b.y, 2, true).get_center()
	var fourth := Hud.mode_column_rect(b.y, 3, true).get_center()
	assert_eq(Hud.target_at(first, VIEW, b.x, b.y, false, false), T.BUILD, "oglądanie: Buduj na górze (#661)")
	assert_eq(Hud.target_at(second, VIEW, b.x, b.y, false, false), T.RESEARCH, "oglądanie: Badania")
	assert_eq(Hud.target_at(third, VIEW, b.x, b.y, false, false), T.ARMY, "oglądanie: Wojsko")
	assert_eq(Hud.target_at(fourth, VIEW, b.x, b.y, false, false), T.DEFENCE, "oglądanie: Obrona (#19)")
	assert_eq(Hud.target_at(Hud.mode_column_rect(b.y, 4, true).get_center(), VIEW, b.x, b.y, false, false), T.QUEUE,
			"oglądanie: Kolejka")
	assert_eq(Hud.target_at(first, VIEW, b.x, b.y, true, false), T.DONE, "budowa: w tym samym miejscu Gotowe")
	assert_eq(Hud.target_at(second, VIEW, b.x, b.y, true, false), T.CHANGE, "budowa: Zmień")
	assert_eq(Hud.target_at(third, VIEW, b.x, b.y, true, false), T.CANCEL, "budowa: Anuluj")
	assert_eq(Hud.target_at(fourth, VIEW, b.x, b.y, true, false), T.NONE, "budowa: tylko trzy przyciski")
	assert_eq(Hud.target_at(Vector2(160, 90), VIEW, b.x, b.y, true, false), T.NONE, "mapa to nie przycisk")
	var card := Hud.card_rects(VIEW)
	assert_eq(Hud.target_at(card[1].get_center(), VIEW, b.x, b.y, false, true), T.CARD + 1, "karta: środkowy przycisk")
	assert_eq(Hud.target_at(first, VIEW, b.x, b.y, false, true), T.NONE, "przy otwartej karcie kolumna nie działa")
	return true


## #673: po wejściu w tryb budowy przyciski z napisem stoją w tych samych wierszach co ikony oglądania.
func test_build_column_aligned_with_icons() -> bool:
	var b := _bounds(VIEW)
	for i in Hud.column_targets(true, false, true).size():
		var icon := Hud.mode_column_rect(b.y, i, true)
		var text := Hud.mode_column_rect(b.y, i, false)
		assert_true(absf(icon.get_center().y - text.get_center().y) <= 1.0, "wiersz %d: ten sam środek" % i)
		assert_true(text.end.y <= VIEW.y - Hud.BAR_H, "wiersz %d nad paskiem komunikatu" % i)
	return true


## #661: Ustawienia stoją w prawym dolnym rogu, nad paskiem komunikatu, i działają tylko przy
## oglądaniu zamku: nie przy karcie, w trybie budowy ani w bitwie.
func test_settings_button_bottom_right() -> bool:
	for view: Vector2 in [VIEW, WIDE]:
		var b := _bounds(view)
		var r := Hud.settings_rect(view, b.y)
		assert_eq(r.end.x, b.y, "przy prawej granicy treści")
		assert_eq(r.size, Hud.ICON_BUTTON_SIZE, "ikona jak w kolumnie")
		assert_true(r.size.x >= 12 and r.size.y >= 12, "cel ≥ 12×12 px")
		assert_eq(r.end.y, view.y - Hud.BAR_H - 4, "nad paskiem komunikatu, w rzędzie przycisków")
		assert_true(r.position.x > view.x * 0.75 and r.position.y > view.y / 2.0, "prawy dolny róg")
		var last := Hud.mode_column_rect(b.y, Hud.column_targets(false).size() - 1, true)
		assert_true(last.end.y < r.position.y, "pod kolumną trybów, bez nakładania (#673)")
		assert_eq(Hud.target_rect(T.SETTINGS, view, b.x, b.y, false, false), r, "ramka samouczka na tym samym miejscu")
		assert_eq(Hud.target_at(r.get_center(), view, b.x, b.y, false, false), T.SETTINGS, "oglądanie: Ustawienia")
		assert_eq(Hud.target_at(r.get_center(), view, b.x, b.y, true, false), T.NONE, "w trybie budowy ich nie ma")
		assert_eq(Hud.target_at(r.get_center(), view, b.x, b.y, false, true), T.NONE, "przy karcie ich nie ma")
		assert_eq(Hud.target_at(r.get_center(), view, b.x, b.y, false, false, true), T.NONE, "w bitwie ich nie ma")
		assert_true(not Hud.target_rect(T.SETTINGS, view, b.x, b.y, false, true).has_area(), "przy karcie bez ramki")
		for i in Hud.column_targets(false).size():
			assert_true(not r.intersects(Hud.mode_column_rect(b.y, i, true)), "pod kolumną, bez nakładania")
		assert_eq(Hud.target_rect(T.BUILD, view, b.x, b.y, false, false), Hud.mode_column_rect(b.y, 0, true), "Buduj na górze kolumny")
	# każdy przycisk trybu oglądania ma swoją ikonę, bez względu na miejsce
	var icons: Array[int] = [Hud.menu_icon(T.SETTINGS)]
	for t in Hud.column_targets(false):
		icons.append(Hud.menu_icon(t))
	for i in icons.size():
		assert_true(icons[i] >= 0 and icons[i] < PixelIcons.MENU.size(), "ikona istnieje")
		assert_eq(icons.find(icons[i]), i, "każda ikona inna")
	assert_eq(Hud.menu_icon(T.BUILD), 0, "Buduj ma tę samą ikonę co przed #661")
	return true


func test_age_and_year_follow_manor() -> bool:
	assert_eq(Ages.year(0), 550, "epoka I zaczyna się w 550")
	assert_eq(Ages.label(0), "Epoka I · 550 r.", "napis")
	assert_eq(Ages.label_for_manor(5), "Epoka I · 550 r.", "rok epoki, nie poziomu Dworu (ADR 0123)")
	assert_eq(Hud.top_right_text("", "Epoka I · 550 r."), "Epoka I · 550 r.", "bez budowy tylko epoka")
	assert_eq(Hud.top_right_text("0:05", "Epoka I · 550 r."), "0:05  Epoka I · 550 r.", "z budową")
	return true


## Główna kolumna (#150): wąskie przyciski z ikoną, każdy cel ≥ 12×12 px, ikona na każdy przycisk
## i pasek celu sięga do samej kolumny.
func test_icon_column_is_narrow() -> bool:
	var b := _bounds(VIEW)
	assert_true(Hud.ICON_BUTTON_SIZE.x >= 12 and Hud.ICON_BUTTON_SIZE.y >= 12, "cel ≥ 12×12 px")
	assert_true(Hud.ICON_BUTTON_SIZE.x < Hud.BUTTON_SIZE.x / 2, "kolumna węższa niż połowa dawnej")
	assert_eq(PixelIcons.MENU.size(), Hud.column_targets(false).size() + 1, "ikona dla każdego przycisku i Ustawień")
	for icon: Array in PixelIcons.MENU:
		assert_eq(icon.size(), PixelIcons.MENU_SIZE, "7 wierszy")
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.MENU_SIZE, "7 znaków w wierszu")
	assert_true(Hud.uses_icons(false) and not Hud.uses_icons(true) and not Hud.uses_icons(false, true),
			"ikony tylko przy oglądaniu zamku")
	assert_eq(Hud.goal_rect(b.x, b.y).end.x, b.y - Hud.ICON_BUTTON_SIZE.x - Hud.BUTTON_GAP, "pasek celu do kolumny")
	assert_eq(Hud.target_at(Vector2(b.y - Hud.ICON_BUTTON_SIZE.x - 2, Hud.mode_column_rect(b.y, 0).get_center().y), VIEW, b.x, b.y, false, false),
			T.NONE, "obok wąskiego przycisku jest już mapa")
	return true


## #318: ekrany Generałowie, Władca i Ustawienia przyciemniają widok tylko do dolnego paska, więc
## komunikat (np. po „Wyszkol” generała) jest widoczny, a ich przyciski mieszczą się nad paskiem.
func test_backdrop_leaves_message_bar_visible() -> bool:
	for view: Vector2 in [VIEW, WIDE]:
		var r := Hud.backdrop_rect(view)
		assert_eq(r.position, Vector2.ZERO, "tło od lewego górnego rogu")
		assert_eq(r.size.x, view.x, "tło na całą szerokość")
		assert_eq(r.end.y, view.y - Hud.BAR_H, "tło kończy się nad dolnym paskiem")
		var bottom: Array[Rect2] = [GeneralsPanel.close_rect(view), GeneralsPanel.back_rect(view, Generals.perks_for(0, 3).size()),
				RulerPanel.close_rect(RulerPanel.box_rect(view, 2, 2)), RulerPanel.mail_rect(RulerPanel.box_rect(view, 2, 2)), MailPanel.close_rect(view, true), MailPanel.claim_rect(view)]
		for s: int in [SettingsPanel.Screen.SETTINGS, SettingsPanel.Screen.CONFIRM, SettingsPanel.Screen.NOTIFY,
				SettingsPanel.Screen.ACCOUNT]:
			bottom.append_array(SettingsPanel.button_rects(view, s))
		bottom.append(Rect2(0, view.y - SettingsPanel.FOOTER_Y, view.x, 10))  # stopka w jednej linii (#292)
		for b: Rect2 in bottom:
			assert_true(r.encloses(b), "przycisk %s nad dolnym paskiem" % b)
	return true


## Rozbiórka z potwierdzeniem (#573): pierwsze dotknięcie Rozbierz tylko pyta, drugie rozbiera.
func test_demolish_needs_second_tap() -> bool:
	var hud := Hud.new()
	var log: Array[String] = []
	hud.demolish_pressed.connect(func() -> void: log.append("rozbierz"))
	hud.demolish_armed.connect(func() -> void: log.append("pytanie"))
	hud.show_card("Wieża", "", true, false, true)
	var demolish := T.CARD + Hud.CardButton.DEMOLISH
	hud._activate(demolish)
	assert_eq(log, ["pytanie"] as Array[String], "pierwsze dotknięcie tylko pyta")
	assert_true(hud.demolish_confirm, "przycisk czeka na potwierdzenie")
	hud._activate(demolish)
	assert_eq(log, ["pytanie", "rozbierz"] as Array[String], "drugie dotknięcie rozbiera")
	assert_true(not hud.demolish_confirm, "po rozbiórce bez potwierdzenia")
	hud.free()
	return true


## Każda inna akcja odwołuje czekającą rozbiórkę i budynek zostaje (#573).
func test_other_actions_cancel_demolish() -> bool:
	var hud := Hud.new()
	var demolished := [0]
	hud.demolish_pressed.connect(func() -> void: demolished[0] += 1)
	var demolish := T.CARD + Hud.CardButton.DEMOLISH
	for other: int in [T.CARD + Hud.CardButton.CLOSE, T.CARD + Hud.CardButton.UPGRADE, T.QUEUE, T.SETTINGS]:
		hud.show_card("Wieża", "", true, false, true)
		hud._activate(demolish)
		hud._activate(other)
		assert_true(not hud.demolish_confirm, "cel %d odwołuje" % other)
		hud.show_card("Wieża", "", true, false, true)
		hud._activate(demolish)
		assert_eq(demolished[0], 0, "po odwołaniu znów tylko pytanie (cel %d)" % other)
		hud.cancel_demolish()
	hud._activate(demolish)
	hud.hide_card()
	assert_true(not hud.demolish_confirm, "zamknięcie karty odwołuje")
	hud.show_card("Wieża", "", true, false, true)
	hud._activate(demolish)
	hud.cancel_demolish()
	hud._activate(demolish)
	assert_eq(demolished[0], 0, "dotknięcie mapy (cancel_demolish) odwołuje")
	hud.free()
	return true


## Anuluj budynku w kolejce zwraca surowce, więc działa od razu, bez pytania (#573, poza zakresem).
func test_queue_cancel_skips_confirmation() -> bool:
	var hud := Hud.new()
	var pressed := [0]
	hud.demolish_pressed.connect(func() -> void: pressed[0] += 1)
	hud.show_card("Wieża", "", false, true, true)
	hud._activate(T.CARD + Hud.CardButton.DEMOLISH)
	assert_eq(pressed[0], 1, "Anuluj od razu")
	assert_true(not hud.demolish_confirm, "bez czekania")
	hud.free()
	return true


## Pytanie i napis mieszczą się w pasku i na przycisku (#573).
func test_demolish_confirm_text_fits() -> bool:
	const K := BuildingTypes.Kind
	assert_eq(Hud.demolish_confirm_text(K.TOWER, 1, 1), "Rozebrać %s? Surowce nie wrócą" % BuildingTypes.SHORT_NAMES[K.TOWER],
			"pojedynczy budynek")
	assert_true(Hud.demolish_confirm_text(K.PALISADE, 1, 3).contains("odcinek (3 kratki)"), "odcinek")
	for kind in BuildingTypes.SHORT_NAMES.size():
		for level: int in [1, 15]:
			var msg := Hud.demolish_confirm_text(kind, level, 1)
			assert_true(PixelFont.text_width(msg) <= Hud.MESSAGE_MAX_WIDTH, "„%s” mieści się w pasku" % msg)
	for cells in range(2, BuildConfig.SEGMENT_MAX + 1):
		var seg := Hud.demolish_confirm_text(K.RAMPART, 1, cells)
		assert_true(PixelFont.text_width(seg) <= Hud.MESSAGE_MAX_WIDTH, "„%s” mieści się w pasku" % seg)
	assert_true(PixelFont.text_width(Hud.DEMOLISH_CONFIRM_LABEL) <= Hud.BUTTON_SIZE.x - 2, "„Na pewno” na przycisku")
	return true


## Strefa bezpieczna jest we współrzędnych pulpitu. Okno na drugim monitorze (na prawo od głównego)
## nie może wypchnąć treści HUD-u poza widok: przelicza się ją względem okna.
func test_safe_area_on_second_monitor_stays_in_view() -> bool:
	var scale := Transform2D.IDENTITY.scaled(Vector2(4, 4))
	var window := Rect2i(1920, 0, 1280, 720)
	var safe := Hud.safe_area_to_view(Rect2i(1920, 0, 1920, 1040), window, scale)
	assert_eq(safe, Rect2(0, 0, 320, 180), "strefa przycięta do okna, w pikselach widoku")
	var b := Hud.content_bounds(VIEW, safe)
	assert_eq(b, _bounds(VIEW), "granice jak bez strefy bezpiecznej")
	return true


## Wcięcie (notch) z lewej strony okna zostaje uwzględnione po przeliczeniu.
func test_safe_area_inset_relative_to_window() -> bool:
	var scale := Transform2D.IDENTITY.scaled(Vector2(4, 4))
	var window := Rect2i(100, 50, 1280, 720)
	var safe := Hud.safe_area_to_view(Rect2i(100 + 80, 50, 1200, 720), window, scale)
	assert_eq(safe, Rect2(20, 0, 300, 180), "wcięcie 80 px okna to 20 px widoku")
	assert_eq(Hud.content_bounds(VIEW, safe).x, 20.0, "lewa granica za wcięciem")
	return true


## Strefa rozłączna z oknem (np. inny monitor) jest ignorowana.
func test_safe_area_outside_window_is_ignored() -> bool:
	var safe := Hud.safe_area_to_view(Rect2i(-1920, 0, 1920, 1080), Rect2i(0, 0, 1280, 720), Transform2D.IDENTITY)
	assert_true(not safe.has_area(), "brak części wspólnej z oknem")
	return true
