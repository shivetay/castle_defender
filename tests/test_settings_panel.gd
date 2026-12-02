extends TestCase
## Ustawienia (#177): zębatka w kolumnie HUD-u zamiast ekranu startowego, język z zapowiedzią
## angielskiego, Zacznij od nowa z potwierdzeniem, układ na 320×180. PvE w karcie Strażnicy.

const VIEW := Vector2(320, 180)
const T := SettingsPanel.Target
const S := SettingsPanel.Screen
const K := BuildingTypes.Kind
const MAIN := preload("res://scripts/main.gd")
const C := preload("res://scripts/net/supabase_client.gd")


func test_buttons_and_targets() -> bool:
	assert_eq(SettingsPanel.targets(S.SETTINGS), [T.LANGUAGE, T.SOUND, T.TUTORIAL, T.NOTIFY, T.ACCOUNT, T.DISCORD, T.NEW_GAME, T.CLOSE] as Array[int], "ustawienia")
	assert_eq(SettingsPanel.targets(S.CONFIRM), [T.CONFIRM_YES, T.CONFIRM_NO] as Array[int], "potwierdzenie")
	var first := SettingsPanel.button_rects(VIEW, S.SETTINGS)[0].get_center()
	assert_eq(SettingsPanel.target_at(first, VIEW, S.SETTINGS), T.LANGUAGE, "na górze język")
	assert_eq(SettingsPanel.target_at(Vector2(4, 4), VIEW, S.SETTINGS), T.NONE, "tło to nie przycisk")
	return true


## Zacznij od nowa najpierw pyta; Nie wraca, Tak wysyła sygnał. Zamknij zamyka panel.
func test_new_game_needs_confirmation() -> bool:
	var m := SettingsPanel.new()
	var asked: Array[int] = [0]
	var shut: Array[int] = [0]
	m.new_game_requested.connect(func() -> void: asked[0] += 1)
	m.closed.connect(func() -> void: shut[0] += 1)
	m.open()
	m.activate(T.NEW_GAME)
	assert_eq(m.screen, S.CONFIRM, "pytanie o potwierdzenie")
	assert_eq(asked[0], 0, "jeszcze bez nowej gry")
	m.activate(T.CONFIRM_NO)
	assert_eq(m.screen, S.SETTINGS, "Nie wraca do ustawień")
	m.activate(T.NEW_GAME)
	m.activate(T.CONFIRM_YES)
	assert_eq(asked[0], 1, "Tak zaczyna od nowa")
	m.open()
	m.activate(T.CLOSE)
	assert_true(not m.visible and shut[0] == 1, "Zamknij zamyka panel")
	m.free()
	return true


## Powiadomienia (#30): osobny ekran z przełącznikami Ataki i Koniec budowy, Wróć do ustawień.
func test_notification_switches() -> bool:
	var m := SettingsPanel.new()
	var seen: Array[Array] = []
	m.push_changed.connect(func(a: bool, b: bool) -> void: seen.append([a, b]))
	m.open()
	m.activate(T.NOTIFY)
	assert_eq(m.screen, S.NOTIFY, "ekran powiadomień")
	assert_eq(m.hint, SettingsPanel.PUSH_UNAVAILABLE, "bez wtyczki podpowiedź")
	assert_eq(m.label(T.PUSH_ATTACKS), SettingsPanel.PUSH_ATTACKS_ON, "domyślnie ataki wł.")
	assert_eq(m.label(T.PUSH_BUILD), SettingsPanel.PUSH_BUILD_ON, "domyślnie budowa wł.")
	m.activate(T.PUSH_ATTACKS)
	assert_eq(m.label(T.PUSH_ATTACKS), SettingsPanel.PUSH_ATTACKS_OFF, "ataki wył.")
	m.activate(T.PUSH_BUILD)
	assert_eq(seen, [[false, true], [false, false]] as Array[Array], "sygnały z obu przełączników")
	m.activate(T.NOTIFY_BACK)
	assert_eq(m.screen, S.SETTINGS, "Wróć")
	m.push_available = true
	m.activate(T.NOTIFY)
	assert_eq(m.hint, "", "z wtyczką bez podpowiedzi")
	m.free()
	return true


func test_language_path() -> bool:
	var m := SettingsPanel.new()
	assert_eq(m.label(T.LANGUAGE), "Język: polski", "domyślnie polski")
	m.activate(T.LANGUAGE)
	assert_eq(m.label(T.LANGUAGE), "Język: English", "wybór angielskiego")
	assert_eq(m.hint, SettingsPanel.ENGLISH_LATER, "angielski wkrótce")
	m.activate(T.LANGUAGE)
	assert_eq(m.label(T.LANGUAGE), "Język: polski", "z powrotem polski")
	m.free()
	return true


## Układ: cele ≥ 12×12, napisy mieszczą się na przyciskach i na 320 px, przyciski nad stopką.
func test_layout_fits_the_screen() -> bool:
	var m := SettingsPanel.new()
	for s: int in [S.SETTINGS, S.CONFIRM, S.CONFIRM_TUTORIAL, S.NOTIFY, S.ACCOUNT, S.CONFIRM_ACCOUNT]:
		var rects := SettingsPanel.button_rects(VIEW, s)
		var ts := SettingsPanel.targets(s)
		for i in rects.size():
			var r := rects[i]
			assert_true(r.size.x >= 12 and r.size.y >= 12, "cel ≥ 12×12")
			assert_true(r.position.x >= Hud.CORNER_INSET and r.end.x <= VIEW.x - Hud.CORNER_INSET, "w poziomie na ekranie")
			assert_true(r.end.y + 16 < VIEW.y - SettingsPanel.FOOTER_Y, "nad podpowiedzią i stopką")
			assert_true(PixelFont.text_width(m.label(ts[i])) <= r.size.x - 2, "„%s” mieści się" % m.label(ts[i]))
			if i > 0:
				assert_true(r.position.y > rects[i - 1].end.y, "bez nakładania")
	for t: String in [SettingsPanel.TITLE.to_upper(), SettingsPanel.CONFIRM_TEXT, SettingsPanel.TUTORIAL_CONFIRM_TEXT, SettingsPanel.ENGLISH_LATER,
			SettingsPanel.SOUND_ON, SettingsPanel.SOUND_OFF, SettingsPanel.OFFLINE_NOTE, SettingsPanel.version_text(),
			CommunityLink.OPENING, CommunityLink.FAILED, SettingsPanel.NOTIFY_TITLE.to_upper(),
			SettingsPanel.PUSH_UNAVAILABLE, SettingsPanel.ACCOUNT_TITLE.to_upper(), SettingsPanel.ACCOUNT_SWITCH_TEXT,
			SettingsPanel.ACCOUNT_SWITCH_WARNING, SettingsPanel.ACCOUNT_GUEST, SettingsPanel.ACCOUNT_LINKED,
			SettingsPanel.GOOGLE_UNAVAILABLE, SettingsPanel.GOOGLE_WAIT, SettingsPanel.footer_text(C.State.CONNECTING)]:
		assert_true(PixelFont.text_width(t) <= VIEW.x - 2 * Hud.CORNER_INSET, "„%s” mieści się na 320 px" % t)
	m.free()
	return true


## Kolumna HUD-u bez Oblężenia i Ataku, a zębatka Ustawień osobno w prawym dolnym rogu (#661).
func test_settings_button_in_hud_corner() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var targets := Hud.column_targets(false)
	assert_true(not targets.has(Hud.Target.SIEGE) and not targets.has(Hud.Target.ATTACK), "PvE poza kolumną")
	assert_true(not targets.has(Hud.Target.SETTINGS), "Ustawienia poza kolumną")
	var r := Hud.settings_rect(VIEW, b.y)
	assert_eq(Hud.target_at(r.get_center(), VIEW, b.x, b.y, false, false), Hud.Target.SETTINGS, "dotknięcie zębatki")
	assert_eq(Hud.column_label(Hud.Target.SETTINGS), "Ustawienia", "dymek z nazwą")
	return true


## Karta Strażnicy: tylko Oblężenie, Wyprawa, Ranking i Zamknij (jeden poziom, nie do rozebrania).
func test_watchtower_card() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var card := Hud.card_rects(VIEW, false, true)
	assert_eq(card.size(), 4, "4 przyciski")
	assert_true(card[0].position.x >= b.x and card[-1].end.x <= b.y, "karta mieści się na 320 px")
	assert_eq(Hud.target_at(card[0].get_center(), VIEW, b.x, b.y, false, true, false, false, true),
			Hud.Target.CARD + Hud.CardButton.SIEGE, "pierwszy: Oblężenie")
	assert_eq(Hud.target_at(card[1].get_center(), VIEW, b.x, b.y, false, true, false, false, true),
			Hud.Target.CARD + Hud.CardButton.ATTACK, "drugi: Wyprawa")
	assert_eq(Hud.target_at(card[2].get_center(), VIEW, b.x, b.y, false, true, false, false, true),
			Hud.Target.CARD + Hud.CardButton.RANKING, "trzeci: Ranking")
	assert_eq(Hud.target_at(card[3].get_center(), VIEW, b.x, b.y, false, true, false, false, true),
			Hud.Target.CARD + Hud.CardButton.CLOSE, "czwarty: Zamknij")
	assert_true(PixelFont.text_width(MAIN.WATCHTOWER_INFO) <= int(card[-1].end.x - card[0].position.x),
			"opis mieści się na karcie")
	for button in Hud.card_buttons(false, true):
		assert_true(PixelFont.text_width(Hud.card_label(button)) <= Hud.BUTTON_SIZE.x - 2, "„%s” mieści się" % Hud.card_label(button))
	return true


## Strażnica stoi od startu przy Dworze, jest jedna i nie da się jej rozebrać.
func test_watchtower_is_unique_and_placed_near_manor() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	var manor := grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, 1)
	grid.place(grid.keep_spot(WorldSeed.KEEP_MAX_RING), K.KEEP, 1)
	var spot := grid.watchtower_spot(grid.terrain.size)
	assert_true(spot.has_area(), "jest miejsce na Strażnicę")
	var id := grid.place(spot, K.WATCHTOWER, 1)
	assert_eq(grid.watchtower_id(), id, "Strażnica w siatce")
	assert_true(spot.grow(WorldSeed.KEEP_MAX_RING).intersects(grid.buildings[manor]), "blisko Dworu")
	assert_true(not spot.grow(1).intersects(grid.buildings[manor]) and not spot.grow(1).intersects(grid.buildings[grid.keep_id()]),
			"z kratką odstępu od Dworu i donżonu")
	assert_true(BuildingTypes.is_unique(K.WATCHTOWER), "jedna, nie do rozebrania")
	assert_true(not BuildingTypes.BUILD_BAR.has(K.WATCHTOWER), "nie ma jej na pasku budowy")
	assert_true(not BuildingArt.can_lean(K.WATCHTOWER), "własny kształt, bez przybudówki")
	var again := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	again.place(again.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, 1)
	again.place(again.keep_spot(WorldSeed.KEEP_MAX_RING), K.KEEP, 1)
	assert_eq(again.watchtower_spot(again.terrain.size), spot, "to samo miejsce dla seeda")
	assert_true(BuildingArt.make_image(K.WATCHTOWER, 1, 0).get_used_rect().has_area(), "rysunek Strażnicy")
	# jeden poziom (decyzja właścicielki): nie da się jej ulepszyć nawet przy Dworze 5
	assert_true(not BuildingTypes.has_levels(K.WATCHTOWER), "bez poziomów")
	assert_eq(BuildConfig.max_level(K.WATCHTOWER, BuildingTypes.MAX_LEVEL), 1, "najwyższy poziom 1")
	assert_eq(MAIN.upgrade_info(K.WATCHTOWER, 1, 5, false), MAIN.WATCHTOWER_INFO, "karta bez kosztu ulepszenia")
	assert_true(BuildingTypes.has_levels(K.BARRACKS), "inne budynki mają poziomy")
	assert_eq(BuildQueue.new().upgrade_hint(grid, id), BuildQueue.NO_LEVELS_HINT, "komunikat bez wymogu Dworu")
	return true


## Konto Google (#292): ekran ze stanem konta i logowaniem, bez wylogowania.
func test_account_screen() -> bool:
	var m := SettingsPanel.new()
	var asked: Array[int] = [0]
	m.google_requested.connect(func() -> void: asked[0] += 1)
	m.open()
	m.activate(T.ACCOUNT)
	assert_eq(m.screen, S.ACCOUNT, "ekran konta")
	assert_eq(SettingsPanel.targets(S.ACCOUNT),
			[T.GOOGLE_SIGN_IN, T.ERROR_REPORTS, T.BUG_REPORT, T.ACCOUNT_BACK] as Array[int],
			"logowanie, raporty błędów, Zgłoś błąd (#452) i Wróć")
	assert_eq(m.hint, SettingsPanel.ACCOUNT_GUEST, "gość: zamek tylko na tym telefonie")
	m.activate(T.GOOGLE_SIGN_IN)
	assert_eq(asked[0], 0, "bez wtyczki nie pyta Google")
	assert_eq(m.hint, SettingsPanel.GOOGLE_UNAVAILABLE, "podpowiedź o Androidzie")
	m.google_available = true
	m.activate(T.GOOGLE_SIGN_IN)
	assert_eq(asked[0], 1, "z wtyczką prosi o logowanie")
	assert_true(m.google_busy and m.hint == SettingsPanel.GOOGLE_WAIT, "czeka na Google")
	m.activate(T.GOOGLE_SIGN_IN)
	assert_eq(asked[0], 1, "w trakcie drugi raz nie pyta")
	m.show_google_result(GoogleAuth.Result.CANCELED, false)
	assert_true(not m.google_busy, "po odpowiedzi znowu można")
	assert_eq(m.hint, GoogleAuth.message(GoogleAuth.Result.CANCELED), "komunikat")
	m.show_google_result(GoogleAuth.Result.CANCELED, false, "TYPE_USER_CANCELED 16")
	assert_eq(m.hint, "Logowanie anulowane (16)", "komunikat z kodem błędu z wtyczki")
	m.show_google_result(GoogleAuth.Result.LINKED, true)
	assert_eq(m.label(T.GOOGLE_SIGN_IN), SettingsPanel.GOOGLE_CHANGE, "po połączeniu: zmiana konta")
	m.activate(T.ACCOUNT_BACK)
	m.activate(T.ACCOUNT)
	assert_eq(m.hint, SettingsPanel.ACCOUNT_LINKED, "połączone konto")
	m.free()
	return true


## Na koncie Google jest inny zamek: pytanie, Tak wczytuje, Nie zostawia zamek z telefonu.
func test_account_switch_question() -> bool:
	var m := SettingsPanel.new()
	var answers: Array[bool] = []
	m.account_switch_answered.connect(func(yes: bool) -> void: answers.append(yes))
	m.open()
	m.activate(T.ACCOUNT)
	m.google_available = true
	m.activate(T.GOOGLE_SIGN_IN)
	m.ask_account_switch()
	assert_eq(m.screen, S.CONFIRM_ACCOUNT, "pytanie")
	assert_eq(m.head(), SettingsPanel.ACCOUNT_SWITCH_TEXT, "nagłówek")
	assert_eq(m.hint, SettingsPanel.ACCOUNT_SWITCH_WARNING, "ostrzeżenie")
	assert_eq(m.label(T.CONFIRM_YES), SettingsPanel.ACCOUNT_SWITCH_YES, "Tak, wczytaj")
	m.activate(T.CONFIRM_NO)
	assert_eq(m.screen, S.ACCOUNT, "Nie wraca do konta")
	assert_true(not m.google_busy, "można spróbować znowu")
	m.ask_account_switch()
	m.activate(T.CONFIRM_YES)
	assert_eq(answers, [false, true] as Array[bool], "odpowiedzi")
	# zamknięcie panelu przy otwartym pytaniu to „Nie”
	m.ask_account_switch()
	m.close()
	assert_eq(answers, [false, true, false] as Array[bool], "zamknięcie odrzuca")
	m.free()
	return true


## Stopka w jednej linii: stan sieci i wersja (#292, miejsce na ósmy przycisk).
func test_footer_in_one_line() -> bool:
	for s: int in [C.State.DISABLED, C.State.CONNECTING, C.State.ONLINE, C.State.OFFLINE]:
		var t := SettingsPanel.footer_text(s)
		assert_true(t.begins_with(SettingsPanel.net_note(s)) and t.ends_with(SettingsPanel.version_text()), "stan i wersja")
		assert_true(PixelFont.text_width(t) <= 320 - 2 * Hud.CORNER_INSET, "„%s” mieści się" % t)
	return true
