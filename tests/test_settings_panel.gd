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
	assert_eq(SettingsPanel.targets(S.SETTINGS), [T.WIKI, T.LANGUAGE, T.SOUND, T.TUTORIAL, T.NOTIFY, T.ACCOUNT, T.DISCORD, T.TOOLTIPS, T.NEW_GAME, T.CLOSE] as Array[int], "ustawienia")
	assert_eq(SettingsPanel.targets(S.CONFIRM), [T.CONFIRM_YES, T.CONFIRM_NO] as Array[int], "potwierdzenie")
	var first := SettingsPanel.button_rects(VIEW, S.SETTINGS)[0].get_center()
	assert_eq(SettingsPanel.target_at(first, VIEW, S.SETTINGS), T.WIKI, "na górze Wiki (#803)")
	assert_eq(SettingsPanel.target_at(Vector2(4, 4), VIEW, S.SETTINGS), T.NONE, "tło to nie przycisk")
	return true


## Wiki (#803) wysyła sygnał do main, który chowa Ustawienia i otwiera WikiPanel.
func test_wiki_button() -> bool:
	var m := SettingsPanel.new()
	var asked: Array[int] = [0]
	m.wiki_requested.connect(func() -> void: asked[0] += 1)
	m.open()
	m.activate(T.WIKI)
	assert_eq(asked[0], 1, "Wiki")
	m.free()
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


## Powiadomienia (#30, #1013): osobny ekran z przełącznikami Ataki, Wóz kupca i Koniec budowy, Wróć do ustawień.
func test_notification_switches() -> bool:
	var m := SettingsPanel.new()
	var seen: Array[Array] = []
	m.push_changed.connect(func(a: bool, w: bool, b: bool) -> void: seen.append([a, w, b]))
	m.open()
	m.activate(T.NOTIFY)
	assert_eq(m.screen, S.NOTIFY, "ekran powiadomień")
	assert_eq(m.hint, SettingsPanel.PUSH_UNAVAILABLE, "bez wtyczki podpowiedź")
	assert_eq(m.label(T.PUSH_ATTACKS), SettingsPanel.PUSH_ATTACKS_ON, "domyślnie ataki wł.")
	assert_eq(m.label(T.PUSH_MERCHANT), SettingsPanel.PUSH_MERCHANT_ON, "domyślnie wóz kupca wł.")
	assert_eq(m.label(T.PUSH_BUILD), SettingsPanel.PUSH_BUILD_ON, "domyślnie budowa wł.")
	assert_true(SettingsPanel.targets(S.NOTIFY).has(T.PUSH_MERCHANT), "przełącznik wozu na ekranie powiadomień")
	m.activate(T.PUSH_ATTACKS)
	assert_eq(m.label(T.PUSH_ATTACKS), SettingsPanel.PUSH_ATTACKS_OFF, "ataki wył.")
	m.activate(T.PUSH_MERCHANT)
	assert_eq(m.label(T.PUSH_MERCHANT), SettingsPanel.PUSH_MERCHANT_OFF, "wóz kupca wył.")
	m.activate(T.PUSH_BUILD)
	assert_eq(seen, [[false, true, true], [false, false, true], [false, false, false]] as Array[Array],
			"sygnały z trzech przełączników")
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
	assert_eq(m.hint, SettingsPanel.RESTART_HINTS[1], "restart po angielsku")
	m.activate(T.LANGUAGE)
	assert_eq(m.label(T.LANGUAGE), "Język: polski", "z powrotem polski")
	assert_eq(m.hint, SettingsPanel.RESTART_HINTS[0], "restart po polsku")
	m.free()
	return true


## Układ (#673): okienko w ramce epoki nad stopką, cele ≥ 12×12 w okienku, bez nakładania, nazwy mieszczą się
## obok ikony i lampki, Zamknij i Wróć w górnych rogach obok wstęgi.
func test_layout_fits_the_screen() -> bool:
	var m := SettingsPanel.new()
	for s: int in [S.SETTINGS, S.CONFIRM, S.CONFIRM_TUTORIAL, S.NOTIFY, S.ACCOUNT, S.CONFIRM_ACCOUNT, S.BUG_REPORT]:
		m.screen = s
		var box := SettingsPanel.confirm_rect(VIEW) if SettingsPanel.is_confirm(s) else SettingsPanel.box_rect(VIEW, s)
		assert_true(box.position.y - PixelUi.RIBBON_RISE >= 0 and box.end.y + 2 <= VIEW.y - SettingsPanel.FOOTER_Y,
				"okienko %d nad stopką" % s)
		assert_true(box.position.x >= Hud.CORNER_INSET and box.end.x <= VIEW.x - Hud.CORNER_INSET, "okienko %d w poziomie" % s)
		var inner := box.grow(-PixelUi.PANEL_BORDER)
		var ribbon := PixelUi.ribbon_rect(box, SettingsPanel.title_of(s), true)
		# z przyciskiem Prywatność reklam (ADR 0153): bez niego te same miejsca, o jedno mniej
		var rects := SettingsPanel.button_rects(VIEW, s, true)
		var ts := SettingsPanel.targets(s, true)
		var hint := SettingsPanel.hint_rect(VIEW, s)
		assert_true(inner.encloses(hint), "podpowiedź w okienku %d" % s)
		for i in rects.size():
			var r := rects[i]
			assert_true(r.size.x >= 12 and r.size.y >= 12, "cel ≥ 12×12")
			assert_true(inner.encloses(r), "%d: przycisk %d w ramce okienka" % [s, ts[i]])
			assert_true(not r.intersects(ribbon), "%d: przycisk %d obok wstęgi" % [s, ts[i]])
			assert_true(not r.intersects(hint), "%d: przycisk %d nad podpowiedzią" % [s, ts[i]])
			for j in range(i + 1, rects.size()):
				assert_true(not r.intersects(rects[j]), "%d: przyciski %d i %d osobno" % [s, ts[i], ts[j]])
			if SettingsPanel.CORNER_TARGETS.has(ts[i]) or ts[i] == T.BUG_FIELD:
				continue
			var text_w := PixelFont.text_width(m.button_name(ts[i]))
			var room := r.size.x - SettingsPanel.NAME_X - 4
			if m.toggle_state(ts[i]) >= 0:
				room -= SettingsPanel.LAMP + 3
			if ts[i] == T.LANGUAGE:
				room = SettingsPanel.flag_pos(r, 0).x - 3 - r.position.x - SettingsPanel.ICON_X - 3
			assert_true(text_w <= room, "„%s” mieści się" % m.button_name(ts[i]))
	var main := SettingsPanel.box_rect(VIEW, S.SETTINGS)
	var close := SettingsPanel.target_rect(VIEW, S.SETTINGS, T.CLOSE)
	assert_true(close.end.x >= main.end.x - PixelUi.PANEL_BORDER - SettingsPanel.CORNER_INSET, "Zamknij w prawym rogu")
	var back := SettingsPanel.target_rect(VIEW, S.NOTIFY, T.NOTIFY_BACK)
	assert_eq(back.position.x, SettingsPanel.box_rect(VIEW, S.NOTIFY).position.x + PixelUi.PANEL_BORDER + SettingsPanel.CORNER_INSET,
			"Wróć w lewym rogu")
	assert_eq(SettingsPanel.slot(S.SETTINGS, T.NEW_GAME, true), Vector2i(1, 4), "Zacznij od nowa osobno na dole drugiej kolumny")
	assert_eq(SettingsPanel.slot(S.SETTINGS, T.TOOLTIPS, true), Vector2i(1, 3), "Podpowiedzi nad Zacznij od nowa (#758)")
	for t: String in [SettingsPanel.TITLE.to_upper(), SettingsPanel.CONFIRM_TEXT, SettingsPanel.TUTORIAL_CONFIRM_TEXT, SettingsPanel.RESTART_HINTS[0], SettingsPanel.RESTART_HINTS[1],
			SettingsPanel.SOUND_ON, SettingsPanel.SOUND_OFF, SettingsPanel.TOOLTIPS_ON, SettingsPanel.TOOLTIPS_OFF,
			SettingsPanel.OFFLINE_NOTE, SettingsPanel.version_text(),
			CommunityLink.OPENING, CommunityLink.FAILED, SettingsPanel.NOTIFY_TITLE.to_upper(),
			SettingsPanel.PUSH_UNAVAILABLE, SettingsPanel.ACCOUNT_TITLE.to_upper(), SettingsPanel.ACCOUNT_SWITCH_TEXT,
			SettingsPanel.ACCOUNT_SWITCH_WARNING, SettingsPanel.ACCOUNT_GUEST, SettingsPanel.ACCOUNT_LINKED,
			SettingsPanel.GOOGLE_UNAVAILABLE, SettingsPanel.GOOGLE_WAIT, SettingsPanel.AD_PRIVACY_WAIT,
			SettingsPanel.AD_PRIVACY_SAVED, AdNet.error_text("privacy_not_required"), AdNet.error_text("privacy_unavailable"),
			Lang.t(SettingsPanel.AD_PRIVACY_AD_RUNNING), SettingsPanel.footer_text(C.State.CONNECTING)]:
		assert_true(PixelFont.text_width(t) <= SettingsPanel.WIDTH - 2 * PixelUi.PANEL_BORDER - 4, "„%s” mieści się w okienku" % t)
	for t: String in [SettingsPanel.CONFIRM_TEXT, SettingsPanel.TUTORIAL_CONFIRM_TEXT, SettingsPanel.TUTORIAL_WARNING, SettingsPanel.TUTORIAL_WARNING_UNKNOWN, SettingsPanel.ACCOUNT_SWITCH_TEXT,
			SettingsPanel.ACCOUNT_SWITCH_WARNING, SettingsPanel.RESET_WARNING, SettingsPanel.RESET_WAIT, SettingsPanel.RESET_OFFLINE,
			SettingsPanel.RESET_BUSY, SettingsPanel.RESET_ATTACK, SettingsPanel.RESET_LIMIT, SettingsPanel.RESET_UPDATE,
			SettingsPanel.RESET_FAILED]:
		assert_true(PixelFont.text_width(t) <= SettingsPanel.CONFIRM_WIDTH - 2 * PixelUi.PANEL_BORDER - 4,
				"„%s” mieści się w okienku potwierdzenia" % t)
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
	var card := Hud.card_rects(VIEW, true)
	assert_eq(card.size(), 4, "4 przyciski")
	assert_true(card[0].position.x >= b.x and card[-1].end.x <= b.y, "karta mieści się na 320 px")
	assert_eq(Hud.target_at(card[0].get_center(), VIEW, b.x, b.y, false, true, false, true),
			Hud.Target.CARD + Hud.CardButton.SIEGE, "pierwszy: Oblężenie")
	assert_eq(Hud.target_at(card[1].get_center(), VIEW, b.x, b.y, false, true, false, true),
			Hud.Target.CARD + Hud.CardButton.ATTACK, "drugi: Wyprawa")
	assert_eq(Hud.target_at(card[2].get_center(), VIEW, b.x, b.y, false, true, false, true),
			Hud.Target.CARD + Hud.CardButton.RANKING, "trzeci: Ranking")
	assert_eq(Hud.target_at(card[3].get_center(), VIEW, b.x, b.y, false, true, false, true),
			Hud.Target.CARD + Hud.CardButton.CLOSE, "czwarty: Zamknij")
	assert_true(PixelFont.text_width(MAIN.WATCHTOWER_INFO) <= Hud.card_text_width(card), "opis mieści się na karcie")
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


## Ikony Ustawień i flagi języków (#673): wzory w rozmiarze, znaki z LEGEND, flaga na każdy język.
func test_settings_icons_and_flags() -> bool:
	assert_eq(PixelIcons.SETTINGS.size(), PixelIcons.SETTINGS_PRIVACY + 1, "ikona na każdą stałą")
	for icon: Array in PixelIcons.SETTINGS:
		assert_eq(icon.size(), PixelIcons.HUD_MENU_SIZE, "12 wierszy")
		for row: String in icon:
			assert_eq(row.length(), PixelIcons.HUD_MENU_SIZE, "12 pikseli")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w LEGEND" % ch)
	assert_eq(PixelIcons.FLAGS.size(), SettingsPanel.LANGUAGES.size(), "flaga na język")
	for flag: Array in PixelIcons.FLAGS:
		assert_eq(flag.size(), PixelIcons.FLAG_H, "wysokość flagi")
		for row: String in flag:
			assert_eq(row.length(), PixelIcons.FLAG_W, "szerokość flagi")
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w LEGEND" % ch)
	var m := SettingsPanel.new()
	assert_eq(m.icon_of(T.SOUND), PixelIcons.SETTINGS_SOUND_ON, "dźwięk wł.: róg z falami")
	m.activate(T.SOUND)
	assert_eq(m.icon_of(T.SOUND), PixelIcons.SETTINGS_SOUND_OFF, "dźwięk wył.: róg z krzyżykiem")
	assert_eq(m.toggle_state(T.SOUND), 0, "lampka zgaszona")
	m.free()
	return true


## Prywatność reklam (#33, ADR 0153): przycisk z tarczą tylko, gdy UMP go wymaga; bez niego Podpowiedzi i Zacznij
## od nowa idą w górę drugiej kolumny bez dziury.
func test_ad_privacy_button_only_when_required() -> bool:
	var hidden := SettingsPanel.targets(S.SETTINGS)
	assert_true(not hidden.has(T.AD_PRIVACY), "domyślnie bez przycisku")
	assert_eq(SettingsPanel.targets(S.SETTINGS, true), [T.WIKI, T.LANGUAGE, T.SOUND, T.TUTORIAL, T.NOTIFY, T.ACCOUNT,
			T.DISCORD, T.AD_PRIVACY, T.TOOLTIPS, T.NEW_GAME, T.CLOSE] as Array[int], "z przyciskiem pod Discordem")
	assert_eq(SettingsPanel.slot(S.SETTINGS, T.AD_PRIVACY, true), Vector2i(1, 2), "pod Discordem")
	assert_eq(SettingsPanel.slot(S.SETTINGS, T.TOOLTIPS, true), Vector2i(1, 3), "Podpowiedzi pod nim")
	assert_eq(SettingsPanel.slot(S.SETTINGS, T.NEW_GAME, true), Vector2i(1, 4), "Zacznij od nowa na dole")
	assert_eq(SettingsPanel.slot(S.SETTINGS, T.TOOLTIPS), Vector2i(1, 2), "bez przycisku Podpowiedzi w górę")
	assert_eq(SettingsPanel.slot(S.SETTINGS, T.NEW_GAME), Vector2i(1, 3), "i Zacznij od nowa zaraz pod nimi")
	assert_eq(SettingsPanel.row_count(S.SETTINGS), 5, "okienko bez zmiany wysokości (pierwsza kolumna)")
	var spot := SettingsPanel.target_rect(VIEW, S.SETTINGS, T.AD_PRIVACY, true).get_center()
	assert_eq(SettingsPanel.target_at(spot, VIEW, S.SETTINGS, true), T.AD_PRIVACY, "dotknięcie przycisku")
	assert_eq(SettingsPanel.target_at(spot, VIEW, S.SETTINGS), T.TOOLTIPS, "bez przycisku tam są Podpowiedzi")
	var m := SettingsPanel.new()
	assert_eq(m.button_name(T.AD_PRIVACY), SettingsPanel.AD_PRIVACY, "nazwa")
	assert_eq(m.icon_of(T.AD_PRIVACY), PixelIcons.SETTINGS_PRIVACY, "ikona tarczy")
	m.free()
	return true


## Dotknięcie: „Otwieram formularz...” w podpowiedzi, kolejne dotknięcia czekają; wynik formularza (zapis, błąd,
## trwająca reklama) też w podpowiedzi Ustawień, bo `hud.message` jest pod okienkiem.
func test_ad_privacy_feedback_in_hint() -> bool:
	var m := SettingsPanel.new()
	var asks: Array[int] = [0]
	m.ad_privacy_requested.connect(func() -> void: asks[0] += 1)
	m.ad_privacy_shown = true
	m.open()
	m.activate(T.AD_PRIVACY)
	assert_eq([asks[0], m.hint], [1, SettingsPanel.AD_PRIVACY_WAIT], "formularz w drodze")
	m.activate(T.AD_PRIVACY)
	assert_eq([asks[0], m.hint], [1, SettingsPanel.AD_PRIVACY_WAIT], "drugie dotknięcie nic nie wysyła")
	m.show_ad_privacy_result(SettingsPanel.AD_PRIVACY_SAVED)
	assert_eq([m.hint, m.ad_privacy_busy], [SettingsPanel.AD_PRIVACY_SAVED, false], "wybór zapisany")
	m.activate(T.AD_PRIVACY)
	assert_eq(asks[0], 2, "po wyniku można znowu")
	m.show_ad_privacy_result(AdNet.error_text("privacy_unavailable"))
	assert_eq(m.hint, AdNet.error_text("privacy_unavailable"), "błąd w podpowiedzi")
	assert_eq(m.screen, S.SETTINGS, "zostaje na głównym ekranie")
	m.free()
	return true


## Podpowiedzi (#758): przełącznik z lampką i ikoną dymku, sygnał dla main.gd; profil telefonu pamięta wybór.
func test_tooltips_switch() -> bool:
	var m := SettingsPanel.new()
	var got: Array[bool] = []
	m.tooltips_changed.connect(func(on: bool) -> void: got.append(on))
	assert_eq(m.icon_of(T.TOOLTIPS), PixelIcons.SETTINGS_TOOLTIPS, "ikona dymku")
	assert_eq(m.toggle_state(T.TOOLTIPS), 1, "domyślnie włączone")
	assert_eq(m.button_name(T.TOOLTIPS), "Podpowiedzi", "nazwa bez stanu")
	m.activate(T.TOOLTIPS)
	assert_eq(got, [false] as Array[bool], "wyłączone")
	assert_eq(m.toggle_state(T.TOOLTIPS), 0, "lampka zgaszona")
	assert_eq(m.label(T.TOOLTIPS), SettingsPanel.TOOLTIPS_OFF, "napis ze stanem")
	m.activate(T.TOOLTIPS)
	assert_eq(got, [false, true] as Array[bool], "znowu włączone")
	m.free()
	var path := "user://test_tooltips_profile.json"
	PlayerProfile.delete(path)
	assert_true(PlayerProfile.read_tooltips(path), "bez profilu włączone")
	assert_eq(PlayerProfile.write_tooltips(path, false), OK, "zapis")
	assert_true(not PlayerProfile.read_tooltips(path), "wyłączone po restarcie")
	assert_true(PlayerProfile.DEVICE_KEYS.has("tooltips"), "ustawienie telefonu, zostaje po utracie konta")
	PlayerProfile.delete(path)
	return true


## Bramka dymku (#758): bez wciśnięcia nigdy; przy wyłączonych Podpowiedziach dymek ma tylko przycisk wskazany ramką
## samouczka, żeby gracz nie trafiał pierwszy raz na samą ikonę.
func test_tooltip_gate() -> bool:
	var was := PixelUi.tooltips
	PixelUi.tooltips = true
	assert_true(PixelUi.tip_shown(true, false), "włączone: dymek po wciśnięciu")
	assert_true(not PixelUi.tip_shown(false, true), "bez wciśnięcia bez dymku")
	PixelUi.tooltips = false
	assert_true(not PixelUi.tip_shown(true, false), "wyłączone: bez dymku")
	assert_true(PixelUi.tip_shown(true, true), "wyłączone, ale wskazany przez samouczek: dymek")
	assert_true(not PixelUi.tip_shown(false, true), "wyłączone, bez wciśnięcia: bez dymku")
	PixelUi.tooltips = was
	return true
