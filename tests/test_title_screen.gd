extends TestCase
## Ekran tytułowy Dunholm (#360): grafika z kodu i z palety, deterministyczna, logo i przyciski
## mieszczą się na 320×180, „Graj” zamyka ekran. Link do Discorda wspólny z Ustawieniami.
## Pod „Graj” ikony Google (konto) i Discord (#657).

const VIEW := Vector2(320, 180)
const WIDE := Vector2(400, 180)
const T := TitleScreen.Target


## Wszystkie piksele z palet: epoki I i II, ekranu tytułowego i UI (zasada 2 z CLAUDE.md).
func test_art_uses_only_palette_colors() -> bool:
	var allowed := {}
	for c: Color in Palette.AGE_I + Palette.AGE_II + Palette.TITLE + Palette.UI:
		allowed[c.to_rgba32()] = true
	var img := TitleArt.make_image(Vector2i(VIEW))
	var bad := 0
	for y in img.get_height():
		for x in img.get_width():
			if not allowed.has(img.get_pixel(x, y).to_rgba32()):
				bad += 1
	assert_eq(bad, 0, "piksele spoza palety")
	return true


func test_art_is_deterministic() -> bool:
	for v: Vector2 in [VIEW, WIDE]:
		var a := TitleArt.make_image(Vector2i(v))
		var b := TitleArt.make_image(Vector2i(v))
		assert_eq(a.get_size(), Vector2i(v), "rozmiar ekranu")
		assert_true(a.get_data() == b.get_data(), "ten sam rozmiar, te same piksele")
	return true


func test_layout_fits_the_screen() -> bool:
	for v: Vector2 in [VIEW, WIDE]:
		var logo := TitleArt.logo_rect(int(v.x))
		assert_true(logo.position.x >= Hud.CORNER_INSET and logo.end.x <= int(v.x) - Hud.CORNER_INSET, "logo mieści się")
		var rects := TitleScreen.button_rects(v)
		assert_eq(rects.size(), TitleScreen.targets().size(), "przycisk na cel")
		for i in rects.size():
			var r := rects[i]
			assert_true(r.size.x >= 12 and r.size.y >= 12, "cel ≥ 12×12")
			assert_true(r.position.x >= Hud.CORNER_INSET and r.end.x <= v.x - Hud.CORNER_INSET, "z dala od bocznych krawędzi")
			assert_true(r.end.y <= v.y - 12, "z dala od dolnej krawędzi")
			assert_true(r.position.y > logo.end.y, "pod logo")
			assert_eq(r.position, r.position.floor(), "całe piksele")
			assert_eq(TitleScreen.target_at(r.get_center(), v), TitleScreen.targets()[i], "dotknięcie przycisku")
			for j in range(i + 1, rects.size()):
				assert_true(not r.intersects(rects[j]), "bez nakładania")
		assert_true(PixelFont.text_width(TitleScreen.PLAY_LABEL) <= rects[0].size.x - 2, "„Graj” mieści się")
		assert_eq(TitleScreen.target_at(Vector2(2, 2), v), T.NONE, "tło to nie przycisk")
		# wersja w prawym dolnym rogu: wiersz od v.y - 10, prawy brzeg przy CORNER_INSET
		var version_w := PixelFont.text_width(SettingsPanel.version_text())
		var version := Rect2(v.x - Hud.CORNER_INSET - version_w, v.y - 10, version_w, 10)
		for r: Rect2 in rects:
			assert_true(not r.intersects(version), "bez kolizji z wersją")
	for t: String in [TitleArt.SUBTITLE, CommunityLink.OPENING, CommunityLink.FAILED]:
		assert_true(PixelFont.text_width(t) <= int(VIEW.x) - 2 * Hud.CORNER_INSET, "„%s” mieści się na 320 px" % t)
	return true


## #657: sam „Graj” jako napis, pod nim w jednym rzędzie ikony Google i Discord, wyśrodkowane.
func test_icons_below_play() -> bool:
	assert_eq(TitleScreen.targets(), [T.PLAY, T.GOOGLE, T.DISCORD] as Array[int], "Graj, Google, Discord")
	for v: Vector2 in [VIEW, WIDE]:
		var rects := TitleScreen.button_rects(v)
		var play := rects[0]
		var google := rects[1]
		var discord := rects[2]
		assert_eq(google.size, TitleScreen.ICON_SIZE, "ikona Google")
		assert_eq(discord.size, TitleScreen.ICON_SIZE, "ikona Discord")
		assert_true(google.position.y >= play.end.y, "Google pod Graj")
		assert_eq(google.position.y, discord.position.y, "jeden rząd")
		assert_true(google.end.x < discord.position.x, "Google z lewej")
		assert_true(absf((google.position.x + discord.end.x) / 2.0 - play.get_center().x) <= 1.0, "rząd wyśrodkowany pod Graj")
		assert_true(absf(play.get_center().x - v.x / 2.0) <= 1.0, "Graj na środku")
	return true


## Ikony z kodu: piksele tylko z palety (z kolorami marek), deterministyczne, mieszczą się w przycisku.
func test_brand_icons() -> bool:
	var allowed := {}
	for c: Color in Palette.BRAND + Palette.UI:
		allowed[c.to_rgba32()] = true
	for icon in [BrandIcons.Icon.GOOGLE, BrandIcons.Icon.DISCORD, BrandIcons.Icon.CHECK]:
		var img := BrandIcons.make_image(icon)
		assert_true(img.get_width() <= TitleScreen.ICON_SIZE.x - 2 and img.get_height() <= TitleScreen.ICON_SIZE.y - 2, "ikona w przycisku")
		assert_true(img.get_data() == BrandIcons.make_image(icon).get_data(), "deterministyczna")
		var opaque := 0
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a == 0.0:
					continue
				opaque += 1
				assert_true(allowed.has(c.to_rgba32()), "piksel z palety")
		assert_true(opaque > 0, "ikona nie jest pusta")
	return true


## Ikona Google zamyka ekran i prosi o ekran konta w Ustawieniach (#657); znacznik po powiązaniu konta.
func test_google_opens_account() -> bool:
	var was := TitleScreen.shown_this_run
	var s := TitleScreen.new()
	var asked: Array[int] = [0]
	s.account_pressed.connect(func() -> void: asked[0] += 1)
	s.open()
	assert_true(not s.account_linked, "domyślnie bez konta")
	s.activate(T.GOOGLE)
	assert_true(not s.visible and asked[0] == 1, "Google zamyka ekran i otwiera konto")
	s.free()
	TitleScreen.shown_this_run = was
	var m := SettingsPanel.new()
	m.open_account()
	assert_true(m.visible and m.screen == SettingsPanel.Screen.ACCOUNT, "Ustawienia od razu na ekranie konta")
	assert_eq(m.hint, SettingsPanel.ACCOUNT_GUEST, "opis konta")
	m.free()
	return true


func test_discord_icon_opens_link() -> bool:
	var s := TitleScreen.new()
	var was := TitleScreen.shown_this_run
	s.open()
	s.activate(T.DISCORD)
	assert_true(s.visible, "Discord nie zamyka ekranu")
	assert_true(s.hint == CommunityLink.OPENING or s.hint == CommunityLink.FAILED, "komunikat o linku")
	s.free()
	TitleScreen.shown_this_run = was
	return true


func test_play_closes_and_marks_shown() -> bool:
	var was := TitleScreen.shown_this_run
	var s := TitleScreen.new()
	var played: Array[int] = [0]
	s.play_pressed.connect(func() -> void: played[0] += 1)
	s.open()
	assert_true(s.visible and TitleScreen.shown_this_run, "pokazany i zapamiętany na to uruchomienie")
	s.activate(T.PLAY)
	assert_true(not s.visible and played[0] == 1, "Graj zamyka ekran")
	s.free()
	TitleScreen.shown_this_run = was
	return true


func test_discord_link_in_settings() -> bool:
	assert_true(CommunityLink.DISCORD_URL.begins_with("https://discord.gg/"), "link zaproszenia Discord")
	assert_true(SettingsPanel.targets(SettingsPanel.Screen.SETTINGS).has(SettingsPanel.Target.DISCORD), "Discord w Ustawieniach")
	var m := SettingsPanel.new()
	assert_eq(m.label(SettingsPanel.Target.DISCORD), CommunityLink.LABEL, "napis")
	m.free()
	return true
